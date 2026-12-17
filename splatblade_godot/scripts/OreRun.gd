extends "res://scripts/IronworksGeometry.gd"
## One dispatch, one board-local wagon. The settlement checks the run tag before
## paying. Nothing about the wagon, damage or timer is stored in the save.
const Art := preload("res://scripts/ExpeditionArt.gd")
const Board := preload("res://scripts/RedIronMineBuilder.gd")
const ID := "act1_ore_run"
const BILL := {
	"flag":"ore_train_delivered","title":"护送星铁号","tag":"守车",
	"gold":320,"exp":230,"materials":{"star_iron":3}
}
const START := Vector2i(6,3)
const VENT := Vector2i(5,4)
const LENGTH := 3
const LIMIT := 4
const DANGER := Color("ff9071")
const AQUA := Color("8ff7de")
var cell := START
var hull := 2
var capacity := 2
var steps := 0
var wagon := Node3D.new()
var grate := Node3D.new()
var vent_resolved := false
var axles: Array[Node3D] = []
var lamps: Array[MeshInstance3D] = []
var arrows: Array[Node3D] = []
var _panel := Control.new()
var _status := ""
var _round := 1
var _clear := false
var _lit: Material
var _dark: Material

static func armor() -> int:
	return 3 if GameState.flags.get("shaft_rail_cleared",false) else 2

static func adjacent(a: Vector2i,b: Vector2i) -> bool:
	var d := (a-b).abs()
	return d.x+d.y==1

func install(hud: Control) -> void:
	name = "OreRun"
	hull = armor()
	capacity = hull
	_build_wagon()
	wagon.position = Board.grid_to_world(cell)
	for i in LENGTH:
		var arrow := Node3D.new()
		arrow.position = Board.grid_to_world(START+Vector2i.LEFT*(i+1))
		add_child(arrow)
		arrows.append(arrow)
		for z in [-1.,1.]:
			_beam(Vector3(-0.34,0.105,0),Vector3(0.085,0.105,z*0.30),0.082,_lit)
			_beam(Vector3(0.065,0.105,0),Vector3(0.34,0.105,z*0.19),0.048,_lit)
			_block(Vector3(0,0.115,z*0.455),Vector3(0.76,0.04,0.062),_lit)
		_flush(arrow)
	# Warn before departure. Standing on the red grate shuts it for this run.
	grate.name = "SouthVent"
	grate.position = Board.grid_to_world(VENT)
	add_child(grate)
	var alert := _glow("fa512b",2.2)
	for side in [-1.,1.]:
		_block(Vector3(side*0.49,0.14,0),Vector3(0.064,0.03,1.05),alert)
		_block(Vector3(0,0.14,side*0.49),Vector3(0.94,0.03,0.064),alert)
		_beam(Vector3(side*0.31,0.14,0.31),Vector3(-side*0.31,0.14,-0.31),0.086,alert)
	_flush(grate)
	_panel.name = "TrainStatus"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_panel)
	_panel.size = Vector2(414,124)
	_panel.draw.connect(_paint)
	hud.resized.connect(_layout)
	_layout()

func _layout() -> void:
	var hud := _panel.get_parent() as Control
	var factor := minf(1.,hud.size.x/1810.)
	_panel.scale = Vector2.ONE*factor
	_panel.position = Vector2(hud.size.x-maxf(32.,MobileTouchOverlay._pad_right)-_panel.size.x*factor,24.)

func _paint() -> void:
	var ink := AQUA if _clear else Art.GOLD
	if hull==0 or _round==LIMIT and not _clear:ink = DANGER
	Art.plate(_panel,Rect2(Vector2.ZERO,_panel.size),Color("0b1626f5"),ink,12.)
	Art.caption(_panel,"星铁号   %d / %d"%[steps,LENGTH],Rect2(20,5,208,47),26,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(_panel,"第 %d / %d 轮"%[_round,LIMIT],Rect2(241,5,152,47),23,ink,HORIZONTAL_ALIGNMENT_RIGHT)
	Art.caption(_panel,"车甲",Rect2(19,49,63,29),21,Art.MUTED)
	for i in capacity:
		var w := 303./capacity
		_panel.draw_rect(Rect2(87+i*w,57,w-6,13),(DANGER if hull==1 else AQUA) if i<hull else Color("483a41"))
	Art.caption(_panel,_status,Rect2(16,78,382,37),23,ink)

# The next cell must be empty. The driver can walk on either side or behind.
func refresh(units: Array, round_number: int) -> void:
	_round = round_number
	var guard := false
	var block := ""
	for u: Dictionary in units:
		if not u.alive:continue
		if u.cell==cell+Vector2i.LEFT:block = u.team
		if u.team=="player" and adjacent(u.cell,cell):guard = true
	_clear = guard and block.is_empty()
	if hull<=0:_status = "车甲破裂"
	elif steps==LENGTH:_status = "矿车已经到站"
	elif block=="enemy":_status = "敌人堵轨 · 击退或消灭"
	elif block=="player":_status = "队友挡路 · 让开金箭头"
	elif not guard:_status = "停驶 · 派一人贴车护送"
	else:_status = "就绪 · 回合末向西行驶"
	if steps==0 and _clear:
		_status = "就绪 · 可占红叉封住虫巢"
		for u: Dictionary in units:
			if u.alive and u.cell==VENT:
				_status = "就绪 · 虫巢已封住"
	for i in arrows.size():
		arrows[i].visible = i>=steps
		arrows[i].scale = Vector3.ONE*(1. if i==steps else 0.58)
	_panel.queue_redraw()

func damage() -> void:
	hull = maxi(0,hull-1)
	lamps[hull].material_override = _dark
	_panel.queue_redraw()
	var knock := wagon.create_tween()
	knock.tween_property(wagon,"rotation:x",0.12,0.06)
	knock.tween_property(wagon,"rotation:x",-0.05,0.09)
	knock.tween_property(wagon,"rotation:x",0.,0.13)
	await knock.finished

func advance(units: Array, round_number: int) -> void:
	refresh(units,round_number)
	if _clear and steps<LENGTH:
		steps+=1
		cell+=Vector2i.LEFT
		arrows[steps-1].hide()
		var travel := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		travel.tween_property(wagon,"position",Board.grid_to_world(cell),0.64)
		for axle in axles:
			travel.tween_property(axle,"rotation:z",Board.CELL_SIZE/0.195,0.64).as_relative()
		await travel.finished
		refresh(units,round_number)
	else:
		await get_tree().create_timer(0.40).timeout

func _wheel(parent: Node3D, pos: Vector3, radius: float, width: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 14
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.material = mat
	var rim := MeshInstance3D.new()
	rim.mesh = mesh
	parent.add_child(rim)
	rim.position = pos
	rim.rotation.x = PI/2.

func _build_wagon() -> void:
	_rng.seed = 57431
	wagon.name = "StarIronExpress"
	add_child(wagon)
	var oak := _surface("wood_plank","ad704a",0.95)
	oak.uv1_world_triplanar = false
	var iron := _surface("","353741")
	var brass := _surface("","cc8441")
	var ore := _surface("","6698b8")
	_lit = _glow("ffca56",2.7)
	_dark = iron
	for sign_x: float in [-1.,1.]:
		var axle := Node3D.new()
		wagon.add_child(axle)
		_build_axle(axle,sign_x,iron,brass)
		for row in 3:
			_block(Vector3(sign_x*(0.48+row*0.034),0.54+row*0.154,0),Vector3(0.09,0.141,0.89),oak)
		for sign_z: float in [-1.,1.]:
			var edge := Vector3(sign_x*0.49,0.43,0.44*sign_z)
			_beam(edge,edge+Vector3(sign_x*0.12,0.53,sign_z*0.06),0.096,iron)
			for y in [0.51,0.85]:
				_block(Vector3(sign_x*(0.51+(y-0.51)*0.22),y,sign_z*0.514),Vector3.ONE*0.067,brass)
	for side: float in [-1.,1.]:
		for row in 3:
			_block(Vector3(0,0.54+row*0.154,side*(0.38+row*0.032)),Vector3(1.03+row*0.07,0.145,0.086),oak)
		_block(Vector3(0,0.952,side*0.469),Vector3(1.32,0.088,0.094),brass)
		_block(Vector3(side*0.6,0.952,0),Vector3(0.095,0.088,0.88),brass)
	_block(Vector3(0,0.413,0),Vector3(1.19,0.112,0.99),iron)
	for i in 4:_rock_meshes.append(shale_mesh(_rng,ore if i%2 else iron))
	for i in 15:
		var piece: ArrayMesh = _rock_meshes[_rng.randi_range(0,3)]
		var high := 0.46 if i>=12 else _rng.randf_range(0.19,0.38)
		var scale_by := Vector3(_rng.randf_range(0.13,0.22),high,0.15)
		var at := Vector3(i%4*0.25-0.38,0.83,floorf(i/4.)*0.23-0.22)
		if i>=12:at = Vector3((i-13)*0.213,0.89,_rng.randf_range(-0.1,0.1))
		at.x += _rng.randf_range(-0.06,0.06)
		_add(piece,Transform3D(Basis(Vector3.UP,i*1.6).scaled_local(scale_by),at))
	_flush(wagon)
	for i in capacity:
		var lamp := MeshInstance3D.new()
		var bulb := BoxMesh.new()
		bulb.size = Vector3(0.15,0.13,0.078)
		lamp.mesh = bulb
		lamp.material_override = _lit
		wagon.add_child(lamp)
		lamp.position = Vector3((i-(capacity-1)*0.5)*0.244,0.71,0.51)
		lamps.append(lamp)

func _build_axle(axle: Node3D, sign_x: float, iron: Material, brass: Material) -> void:
	axles.append(axle)
	axle.position = Vector3(sign_x*0.38,0.229,0)
	_wheel(axle,Vector3.ZERO,0.054,0.94,iron)
	for z: float in [-1.,1.]:
		_wheel(axle,Vector3(0,0,z*0.415),0.195,0.115,iron)
		_wheel(axle,Vector3(0,0,z*0.48),0.089,0.049,brass)
		_block(Vector3(0,0,z*0.51),Vector3(0.038,0.28,0.024),brass)
	_flush(axle)
