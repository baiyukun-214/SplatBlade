extends "res://scripts/IronworksGeometry.gd"
class_name RedIronFurnaceBossBuilder

# Act I Finale Boss Arena: Red Iron Furnace Core (红铁熔炉核心)
# 10x6 3-tier elevation tactical arena surrounded by a roaring molten iron caldera,
# with hazardous Lava Vent tiles (extra -10 burn damage on knockback/turn start)
# and a towering Ancient Astral-Furnace Conduit looming behind the arena.

const GRID_W: int = 10
const GRID_H: int = 6
const CELL_SIZE: float = 1.48
const ORIGIN_X: float = -6.66
const ORIGIN_Z: float = -3.70
const STEP_HEIGHT: float = 0.90

# Elevation map: West altar (Level 2) for Captain Kain, central magma bridge (Level 0/1),
# East iron walkway (Level 1) for the party.
const ELEVATION_MAP: Array = [
	[2, 2, 1, 1, 0, 0, 1, 1, 1, 1], # z=0
	[2, 2, 2, 1, 1, 0, 0, 1, 1, 1], # z=1
	[2, 2, 1, 1, 1, 1, 0, 0, 1, 1], # z=2
	[2, 2, 1, 1, 1, 1, 0, 0, 1, 1], # z=3
	[2, 2, 2, 1, 1, 0, 0, 1, 1, 1], # z=4
	[2, 2, 1, 1, 0, 0, 1, 1, 1, 1], # z=5
]

# Lava Vent hazard cells (superheated grate tiles that deal -10 burn damage!)
const LAVA_CELLS: Array[Vector2i] = [
	Vector2i(4, 0), Vector2i(5, 0),
	Vector2i(5, 1), Vector2i(6, 2),
	Vector2i(6, 3), Vector2i(5, 4),
	Vector2i(4, 5), Vector2i(5, 5),
]

static func get_cell_elevation(cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
		return 0
	var row: Array = ELEVATION_MAP[cell.y]
	return int(row[cell.x])

static func is_lava_cell(cell: Vector2i) -> bool:
	return cell in LAVA_CELLS

static func elevation_to_y(elev: int) -> float:
	return float(elev) * STEP_HEIGHT

static func grid_to_world(cell: Vector2i) -> Vector3:
	var elev: int = get_cell_elevation(cell)
	return Vector3(
		ORIGIN_X + float(cell.x) * CELL_SIZE,
		elevation_to_y(elev),
		ORIGIN_Z + float(cell.y) * CELL_SIZE
	)

const MELT := preload("res://shaders/hd2d_furnace_melt.gdshader")
const CORE := Vector3(-5.35, 3.19, -6.14)
const FRACTURES: Array[Vector2i] = [Vector2i(3, 1), Vector2i(3, 4), Vector2i(4, 2), Vector2i(4, 3)]

var _steel := _surface("", "374050")
var _iron := _surface("", "22242f")
var _gold := _surface("", "c38a4d")
var _trim := _surface("", "89644f")
var _basalt := _surface("stone_wall", "504b52", 0.31)
var _paving := _surface("stone_cobble", "868086", 0.28)
var _altar := _surface("stone_cobble", "ac9581", 0.27)
var _ember := _glow("ff641e", 2.2)
var _fracture_heat := _glow("ff4612",1.52)
var _vent := _glow("ff4612", 1.52)
var _slit := _glow("e64b20", 0.43)
var _spark := _glow("ffc25b", 3.0)
var _seal := _glow("76deff", 2.1)
var _pool := ShaderMaterial.new()
var _pour := ShaderMaterial.new()
var _walls := Node3D.new()
var _wheel := Node3D.new()
var _iris := Node3D.new()
var _lids: Dictionary = {}
var _pulse: OmniLight3D
var _time := 0.0
var _speed := 0.23

func _ready() -> void:
	_rng.seed = 6116
	for metal in [_steel, _iron, _trim, _gold]:
		metal.metallic = 0.48
		metal.roughness = 0.54
	for i in 5:
		_rock_meshes.append(shale_mesh(_rng, _basalt))
	_pool.shader = MELT
	_pour.shader = MELT
	_pour.set_shader_parameter("pour", true)
	_block(Vector3(0,-2.95,0), Vector3(68,0.24,62), _pool)
	_deck()
	_build_pit()
	_flush(self)
	_walls.name = "SiphonHall"
	add_child(_walls)
	_back_wall()
	_flush(_walls)
	var machinery := preload("res://scripts/IronworksMachinery.gd").new()
	_walls.add_child(machinery)
	machinery.install(true)
	_conduit()
	for cell in FRACTURES:
		# The grate is physically present under a pair of cast-iron covers.
		var plates: Array[Node3D] = []
		for side: float in [-1.0, 1.0]:
			var plate := Node3D.new()
			plate.name = "PressurePlate"
			add_child(plate)
			plate.position = grid_to_world(cell) + Vector3.RIGHT * 0.35 * side
			_block(Vector3(0,-0.035,0), Vector3(0.683,0.07,1.37), _steel)
			for z: float in [-0.53,0.53]:
				_block(Vector3(0,0.006,z), Vector3(0.65,0.012,0.045), _trim)
				_block(Vector3(0.24 * side,0.016,z), Vector3(0.07,0.018,0.07), _gold)
			_flush(plate)
			plates.append(plate)
		_lids[cell] = plates

func _process(delta: float) -> void:
	_time += delta
	_wheel.rotation.z += delta * _speed
	_iris.rotation.z -= delta * _speed * 0.72
	_pulse.light_energy = 2.0 + sin(_time * 3.2) * 0.26
	var camera := get_viewport().get_camera_3d()
	if camera:
		_walls.visible = camera.global_basis.z.z > -0.04

func _lamp(pos: Vector3, color: Color, reach: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	add_child(light)
	return light

func _deck() -> void:
	for z in GRID_H:
		for x in GRID_W:
			var cell := Vector2i(x,z)
			var p := grid_to_world(cell)
			var h := 3.0 + p.y
			_block(p - Vector3.UP * (h + 0.22) * 0.5, Vector3(1.473,h - 0.22,1.473), _basalt)
			# Sink the backing plate along with the grate so it never hides the heat.
			var inset := 0.076 if cell in FRACTURES else 0.0
			_block(p - Vector3.UP * (0.16 + inset), Vector3(1.48,0.13,1.48), _iron)
			if cell in LAVA_CELLS or cell in FRACTURES:
				var heat:=_vent if cell in LAVA_CELLS else _fracture_heat
				_block(p - Vector3.UP * (0.082 + inset), Vector3(1.34,0.072,1.34), heat)
				for i in 7:
					_block(p + Vector3((i-3)*0.196, -0.051-inset, 0), Vector3(0.113,0.10,1.36), _iron)
				for side: float in [-1.0,1.0]:
					_block(p + Vector3(0,-0.022-inset,side*0.58), Vector3(1.38,0.049,0.085), _trim)
					_block(p + Vector3(side*0.649,-0.017-inset,0), Vector3(0.046,0.035,1.26), heat)
			else:
				var stone := _altar if get_cell_elevation(cell) == 2 else _paving
				_block(p - Vector3.UP * 0.054, Vector3(1.459,0.108,1.459), stone)
			for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var adj := cell + d
				var outside := not Rect2i(0,0,GRID_W,GRID_H).has_point(adj)
				if not outside and get_cell_elevation(adj) >= get_cell_elevation(cell):
					continue
				var face := Vector3(d.x,0,d.y)
				var side := Vector3(-d.y,0,d.x)
				var lip := p + face * 0.74 - Vector3.UP * 0.082
				_beam(lip - side*0.74, lip + side*0.74, 0.17, _trim)
				_beam(lip - side*0.74 + face*0.083, lip + side*0.74 + face*0.083, 0.052, _gold)
				var post := lip - side * 0.58
				var length := h if outside else 0.78
				_block(post - Vector3.UP * length * 0.5, Vector3(0.17,length,0.17), _steel)
				_block(post + face*0.10, Vector3.ONE*0.09, _gold)
				if outside:
					var foot := post - Vector3.UP * 1.52
					_beam(foot, lip + side*0.62 - Vector3.UP*0.25, 0.12, _iron)
					_beam(foot - side*0.16, foot + side*1.32, 0.15, _steel)
					for i in 4:
						_block(lip + side * ((i-1.5)*0.21) + face*0.04 - Vector3.UP*0.76, Vector3(0.063,0.65,0.063), _slit)
				else:
					for j in 3:
						var tread := lip + face * (0.07 + 0.072*j) - Vector3.UP * (0.18 + 0.238*j)
						_beam(tread - side*0.38,tread + side*0.38,0.12,_steel)
						_beam(tread - side*0.38 + face*0.062,tread + side*0.38 + face*0.062,0.026,_gold)
	# Brass bands in the stone trace the circular seal under Kain.
	for radius: float in [0.99,1.07]:
		for i in 40:
			var a := TAU*i/40
			var b := TAU*(i+1)/40
			var center := grid_to_world(Vector2i(1,2)) + Vector3.UP*0.016
			_beam(center + Vector3(cos(a),0,sin(a))*radius, center + Vector3(cos(b),0,sin(b))*radius, 0.026,_gold)

func _build_pit() -> void:
	for sign_x: float in [-1.0,1.0]:
		for j in 36:
			var z := _rng.randf_range(-10,9)
			var x := _rng.randf_range(9.7,14.0)
			var h := _rng.randf_range(1.1,4.6) if x < 11.2 else _rng.randf_range(2.0,7.0)
			_rock(Vector3(sign_x*x,-3.3,z),Vector3(1.36,h,1.51))
		_lamp(Vector3(sign_x*7.5,0.36,-0.8),Color("ff6833"),6.2,2.2)
		_lamp(Vector3(sign_x*8.8,3.8,2.4),Color("9bace4"),6.1,1.28)
		for i in 5:
			var anchor := Vector3(sign_x*(7.56 + 0.04*i),-1.04,3.78-i*1.91)
			_beam(anchor,anchor + Vector3(sign_x*3.6,0.0,0),0.4,_iron)
			for j in 7:
				_block(anchor + Vector3(sign_x*j*0.54,0,0),Vector3(0.082,0.49,0.49),_trim)
	for i in 25:
		_rock(Vector3(_rng.randf_range(-12,12),-3.5,_rng.randf_range(6.4,8.6)),Vector3(1.3,_rng.randf_range(0.6,2.85),1.06))
	_lamp(Vector3(0,-0.54,5.3),Color("ff6d35"),7.2,2.8)

func _back_wall() -> void:
	_block(Vector3(0,1,-9.2),Vector3(48,15,1),_basalt)
	for i in 11:
		var x := (i-5)*3.23
		var pier := Vector3(x,1.55,-7.30)
		_block(pier,Vector3(0.72,13,0.91),_basalt)
		for y: float in [-1.6,0.95,3.76,5.30]:
			_block(pier + Vector3.UP*y,Vector3(0.89,0.22,1.12),_trim)
			_block(pier + Vector3(0,y,0.62),Vector3.ONE*0.14,_gold)
		for j in 11:
			var a := PI*j/11.0
			var b := PI*(j+1)/11.0
			var ctr := pier + Vector3(1.615,0.72,0)
			_beam(ctr+Vector3(cos(a),sin(a),0)*1.57, ctr+Vector3(cos(b),sin(b),0)*1.57,0.39,_steel)
		# Recessed vents sit below the arch. Keep the pour as the brightest strip.
		for j in 7:
			var rise := 0.82 - absf(j-3) * 0.19
			_block(pier + Vector3(0.77+j*0.28,-1.73+rise*0.5,-0.78),Vector3(0.073,3.42+rise,0.18),_slit)
		for y: float in [-0.37,-1.57]:
			_block(pier + Vector3(1.61,y,-0.53),Vector3(2.72,0.13,0.22),_trim)
		if i%2==1:
			_block(pier + Vector3(1.59,0.53,-0.14),Vector3(1.70,0.51,1.18),_iron)
			_block(pier + Vector3(1.59,-2.21,0.32),Vector3(1.30,5.12,0.23),_pour)
			_lamp(pier + Vector3(1.59,-0.15,1.10),Color("ff713c"),5.2,2.8)
	for y: float in [3.96,4.37]:
		_block(Vector3(0,y,-6.75),Vector3(38,0.33,0.34),_iron)
		for i in 27:
			_block(Vector3(i*1.4-18.2,y,-6.75),Vector3(0.15,0.44,0.46),_trim)
	for side: float in [-1.0,1.0]:
		for j in 4:
			var pos := Vector3(side*(8.43+j*0.43),1.66,-4.5+j*0.65)
			_block(pos,Vector3(0.35,10.6,0.37),_iron)
			for k in 6:
				_block(pos + Vector3.UP*(k*1.48-3.45), Vector3(0.44,0.15,0.49),_trim)
	_lamp(Vector3(3.9,3.3,-4.2),Color("7ba6ec"),7.0,1.65)

func _conduit() -> void:
	# Two independently geared rims around a suspended octahedral crystal.
	for disc in [_wheel, _iris]:
		_walls.add_child(disc)
		disc.position = CORE
		var outer: bool = disc == _wheel
		var radius := 1.93 if outer else 1.34
		for i in 48:
			var a := TAU*i/48.0
			var b := TAU*(i+1)/48.0
			var arm := Vector3(cos(a),sin(a),0)
			var next := Vector3(cos(b),sin(b),0)
			_beam(arm*radius,next*radius,0.24 if outer else 0.115,_gold if outer else _trim)
			_beam(arm*(radius-0.14),next*(radius-0.14),0.035,_ember if outer else _seal)
			if i%2==0:
				_beam(arm*(radius+0.05),arm*(radius+0.29),0.135,_trim if outer else _gold)
			if i%6==0:
				_beam(arm*(radius-0.35),arm*(radius+0.13),0.14,_steel)
				_block(arm*radius + Vector3.BACK*0.14,Vector3.ONE*0.122,_spark if outer else _seal)
		_flush(disc)
	for sign_y: float in [-1.0,1.0]:
		for j in 4:
			var axis := Vector3(cos(j*PI/2),0,sin(j*PI/2))
			_beam(CORE + Vector3.UP*sign_y*1.07, CORE + axis*0.65,0.065,_gold)
		var half := CylinderMesh.new()
		half.radial_segments = 6
		half.height = 0.95
		half.top_radius = 0 if sign_y>0 else 0.52
		half.bottom_radius = 0 if sign_y<0 else 0.52
		half.material = _seal
		_add(half, Transform3D(Basis.IDENTITY,CORE+Vector3.UP*sign_y*0.475))
	for s: float in [-1.0,1.0]:
		_beam(CORE+Vector3(s*1.63,1.21,0),CORE+Vector3(s*3.74,5.9,-0.36),0.12,_trim)
	_flush(_walls)
	_pulse = _lamp(CORE + Vector3.BACK*0.88,Color("62cfff"),6.8,2.0)

func quench_grates() -> void:
	var cool:=create_tween().set_parallel()
	cool.tween_property(_vent,"emission",Color("52ede7"),.36)
	cool.tween_property(_vent,"albedo_color",Color("296e83"),.36)
	cool.tween_property(_vent,"emission_energy_multiplier",.83,.36)

func overload() -> void:
	_speed = 1.15
	_pulse.light_color = Color("fb537d")
	_seal.emission = Color("ff3060")
	_seal.albedo_color = Color("e8346c")
	for m in [_pool,_pour]:
		m.set_shader_parameter("heat",1.0)

func rupture(cell: Vector2i) -> void:
	if not _lids.has(cell):
		return
	for plate: Node3D in _lids[cell]:
		var start := plate.position
		var side := signf(start.x - grid_to_world(cell).x)
		var flight := plate.create_tween()
		flight.tween_method(func(t: float) -> void:
			plate.position = start + Vector3(side*t*0.76, 3.4*t - 4.5*t*t, 0.23*t)
			plate.rotation = Vector3(t*1.24,0.0,-side*t*3.6)
		, 0.0,1.0,0.56)
		flight.tween_callback(plate.queue_free)
	_lids.erase(cell)

func shut_down() -> void:
	create_tween().tween_property(self, "_speed", 0.0, 1.2)
	_pulse.light_color = Color("79bac4")
	_seal.emission = Color("6982a0")
	_seal.albedo_color = Color("536576")
	_seal.emission_energy_multiplier = 0.35
	for m in [_pool, _pour]:
		m.set_shader_parameter("heat", 0.0)
