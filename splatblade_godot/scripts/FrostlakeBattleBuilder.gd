extends "res://scripts/FrostlakeGeometry.gd"
class_name FrostlakeBattleBuilder

## The approach to the observatory. All tile tops, picks and unit feet share
## the same three elevations. Only exposed edges acquire a fracture face.
const TOWER := Vector3(0.0, 0, -10.85)
const GRID_W: int = 10
const GRID_H: int = 6
const CELL_SIZE: float = 1.46
const ORIGIN_X: float = -6.57
const ORIGIN_Z: float = -3.65
const STEP_HEIGHT: float = 0.88

# Level 0 = Frozen Lake surface, Level 1 = Snowbank shelf, Level 2 = Glacier sniper ridge
const ELEVATION_MAP: Array = [
	[2, 2, 1, 0, 0, 0, 0, 1, 2, 2],
	[2, 1, 0, 0, 0, 0, 0, 0, 1, 2],
	[1, 1, 0, 0, 0, 0, 0, 0, 1, 1],
	[1, 0, 0, 0, 0, 0, 0, 0, 1, 1],
	[1, 0, 0, 0, 1, 1, 0, 0, 1, 2],
	[0, 0, 0, 0, 1, 1, 0, 0, 1, 2],
]

static func get_cell_elevation(cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
		return 0
	var row: Array = ELEVATION_MAP[cell.y]
	return int(row[cell.x])

static func is_ice_cell(cell: Vector2i) -> bool:
	return get_cell_elevation(cell) == 0

static func elevation_to_y(elev: int) -> float:
	return float(elev) * STEP_HEIGHT

static func grid_to_world(cell: Vector2i) -> Vector3:
	var elev: int = get_cell_elevation(cell)
	return Vector3(
		ORIGIN_X + float(cell.x) * CELL_SIZE,
		elevation_to_y(elev),
		ORIGIN_Z + float(cell.y) * CELL_SIZE
	)

var _scenery: Array[Dictionary] = []
var _shelf := ShaderMaterial.new()
var _response: Tween
var _angle := -PI*.5

func answer_knocks(west: bool) -> void:
	if _response: _response.kill()
	_response = create_tween()
	for i in 3:
		_response.tween_method(_pulse,0.,1.,.12)
		_response.tween_method(_pulse,1.,0.,.34)
	var target := -PI if west else -PI*.5-TAU/48.
	_response.parallel().tween_method(func(a: float) -> void:
		_angle = a
		_shelf.set_shader_parameter("needle", a)
	, _angle, target, .82).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _pulse(amount: float) -> void:
	_shelf.set_shader_parameter("answer", amount)


func _ready() -> void:
	_prepare_lake(9053)
	_horizon()
	_flush(self)
	_build_shelves()
	_archipelago()
	_flush(self)
	# The tower is built in world coordinates, including its lights and orrery.
	var first := get_child_count()
	_observatory(TOWER)
	var wrecks := preload("res://scripts/LakeRemains.gd").new()
	add_child(wrecks)
	wrecks.shoals()
	var watch := Node3D.new()
	watch.name = "WatchIsland"
	for child in get_children().slice(first):
		remove_child(child)
		watch.add_child(child)
	add_child(watch)
	_scenery.append({"node":watch, "center":TOWER})
	for side: float in [-1., 1.]:
		_shoreline(side)
		_waymark(Vector3(side*3.18, -.34, -5.16))
		_waymark(Vector3(side*7.88, -.38, 4.43))
	_flush(self)

func _process(delta: float) -> void:
	_animate_lake(delta)
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	# Cut away tall silhouettes on the near bank when the player orbits.
	var near := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
	for group in _scenery:
		var center: Vector3 = group.center
		group.node.visible = near.dot(center) < 2.8 or absf(cam.global_basis.x.dot(center)) > 8.6

func _build_shelves() -> void:
	var cliff := SurfaceTool.new()
	cliff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := _surface("", "ffffff")
	face.vertex_color_use_as_albedo = true
	face.vertex_color_is_srgb = true
	face.cull_mode = BaseMaterial3D.CULL_DISABLED
	cliff.set_material(face)
	_shelf.shader = SURFACE
	_shelf.set_shader_parameter("ice", true)
	_shelf.set_shader_parameter("dial", true)
	var snow := ShaderMaterial.new()
	snow.shader = SURFACE
	snow.set_shader_parameter("snowbank", true)
	for z in GRID_H:
		for x in GRID_W:
			var cell := Vector2i(x,z)
			var p := grid_to_world(cell)
			_block(p - Vector3.UP*.045, Vector3(CELL_SIZE,.09,CELL_SIZE), _shelf if is_ice_cell(cell) else snow)
			for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var other := cell + dir
				var outer := not Rect2i(0,0,GRID_W,GRID_H).has_point(other)
				var floor_y := -.65 if outer else grid_to_world(other).y
				if floor_y >= p.y: continue
				var normal := Vector3(dir.x,0,dir.y)
				_fracture(cliff, p + normal*CELL_SIZE*.5, normal, p.y-floor_y, outer)
	cliff.generate_normals()
	var walls := MeshInstance3D.new()
	walls.name = "FractureFaces"
	walls.mesh = cliff.commit()
	add_child(walls)
	_flush(self)

func _fracture(st: SurfaceTool, p: Vector3, normal: Vector3, depth: float, outer: bool) -> void:
	var tangent := normal.cross(Vector3.UP)
	var prev: Array[Vector3] = []
	var size := 0.49 if outer else 0.104
	for i in 7:
		var axis := p + tangent * CELL_SIZE * (i/6.0-.5)
		var f := 0.0 if i == 0 or i == 6 else _rng.randf_range(.25,1.)
		var brow := axis + normal * (.012+f*size)
		var lip := _rng.randf_range(.11,.19)
		var row: Array[Vector3] = [axis, brow - Vector3.UP*.04, brow - Vector3.UP*lip,
			brow-normal*.013-Vector3.UP*(lip+.046), axis + normal*f*size*.76 - Vector3.UP*depth*.76,
			axis + normal*(f*size+.055) - Vector3.UP*depth]
		if i:
			var ice := Color("195875").lerp(Color("52c8d8"),_rng.randf())
			var bands := [Color("c2dbef"),Color("8bbad9"),Color("74e1ef"),ice,ice.darkened(.38)]
			for j in 5:
				var tint: Color = bands[j]
				_facet(st,prev[j],prev[j+1],row[j],tint)
				_facet(st,row[j],prev[j+1],row[j+1],tint.darkened(.065))
		if f > .35 and p.y > .1:
			_cylinder(brow+normal*.018-Vector3.UP*.18,.013,_rng.randf_range(.22,.49),_blue,3.6,5)
		prev = row

func _archipelago() -> void:
	for i in 114:
		var p := Vector3(_rng.randf_range(-15,15),-.49,_rng.randf_range(-11,13))
		if absf(p.x)<7.98 and absf(p.z)<5.4: continue
		var r := _rng.randf_range(.14,.91)
		_cylinder(p,r,.18,_ice_rock,.83,6)
		_cylinder(p+Vector3.UP*.096,r*.85,.056,_powder,.81,6)

func _shoreline(side: float) -> void:
	for i in 15:
		var z := -12.0+i*1.25
		var x := 9.7 + sin(z*.45)*.73 + _rng.randf_range(-.19,.35)
		if z < -5.5: x -= (-5.5-z)*.52
		var p := Vector3(x*side,-.77,z)
		var h := _rng.randf_range(.77,1.83)
		_rock(p,Vector3(2.08,h,1.58))
		_snow(p+Vector3.UP*(h*.80),Vector3(3.36,.76,2.83))
		for j in 3:
			var q := p+Vector3(-1.41*side,.42,_rng.randf_range(-.94,.94))
			_cylinder(q,.34,_rng.randf_range(.88,2.16),_ice_rock,.06,5,_rng.randf_range(-.74,.74))
		_flush(self)
		for j in 2:
			var base := p+Vector3(side*j*.72,h*.83,-j*.54)
			_fir(base,_rng.randf_range(2.3,5.96) if z<1.2 else _rng.randf_range(1.5,3.25))
		var grove := Node3D.new()
		add_child(grove)
		_flush(grove)
		_scenery.append({"node":grove,"center":p})

func _waymark(p: Vector3) -> void:
	_cylinder(p, .49, .56, _rock_mat, .84, 8)
	_cylinder(p+Vector3.UP*.31, .47, .108, _powder, .94, 8)
	_cylinder(p+Vector3.UP*.74, .161, .94, _iron, .7, 8)
	for y: float in [.47,1.14]:
		_cylinder(p+Vector3.UP*y, .205,.076,_brass,1.,8)
	_lamp(p+Vector3.UP*1.43)
