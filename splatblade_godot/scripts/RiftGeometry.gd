extends "res://scripts/LandscapeDetail.gd"

## The altar and the arena share a sky, a broken meridian and the same stonework.
var slate := _surface("stone_wall","596379",.19)
var marble := _surface("stone_wall","ccc2a2",.28)
var dark := _surface("stone_wall","323c55",.22)
var paving := ShaderMaterial.new()
var verdigris := _surface("", "277079")
var _back: Node3D
var _dial: Node3D
var cloud_layer := ShaderMaterial.new()

func _heavens() -> void:
	var world:=get_parent().get_node("WorldEnvironment") as WorldEnvironment
	var env:=world.environment.duplicate() as Environment
	env.sky=Sky.new()
	var horizon:=ShaderMaterial.new()
	horizon.shader=preload("res://shaders/rift_horizon.gdshader")
	env.sky.sky_material=horizon
	world.environment=env
	_rng.seed = 7113
	paving.shader = preload("res://shaders/weathered_limestone.gdshader")
	paving.set_shader_parameter("grit",preload("res://assets/textures/stone_wall_albedo.png"))
	paving.set_shader_parameter("tint",Color("73767d"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(260,260)
	cloud_layer.shader = preload("res://shaders/rift_clouds.gdshader")
	plane.material = cloud_layer
	_add(plane,Transform3D(Basis.IDENTITY,Vector3(0,-9.,0)))
	for i in 5:
		_rock_meshes.append(shale_mesh(_rng,slate if i%2==0 else dark))
	# Higher and lower islands break the horizon at different distances.
	for i in 42:
		var a := TAU*i/42.
		var d := _rng.randf_range(27.,53.)
		var p := Vector3(cos(a)*d,_rng.randf_range(-7.,3.),sin(a)*d)
		var r := _rng.randf_range(.72,3.65)
		_island(p,r)
		if i%3==0:
			_pillar(p,r*.34,r*1.65,true)
	for i in 26:
		var p := Vector3(_rng.randf_range(-26.,26.),_rng.randf_range(-7.,-2.3),_rng.randf_range(-19.,12.))
		_island(p,_rng.randf_range(.18,.92))
	_flush(self)

func _island(p: Vector3, r: float) -> void:
	_disc(p-Vector3.UP*.22*r,r,.42*r,slate,8,1.13)
	for j in 7:
		var a := TAU*j/7.
		var q := p+Vector3(cos(a),0,sin(a))*r*.67
		_rock(q-Vector3.UP*.13*r,Vector3(.51,-_rng.randf_range(.84,2.26),.53)*r)
	_disc(p-Vector3.UP*r,r*.05,1.91*r,dark,7,17.)
	_disc(p,.71*r,.12*r,verdigris,8)
	_disc(p-Vector3.UP*.354*r,r*1.04,.044*r,bronze,8)

func _pillar(p: Vector3, r: float, h: float, broken := false) -> void:
	_disc(p+Vector3.UP*.16,r*1.6,.33,dark,8)
	_disc(p+Vector3.UP*.39,r*1.35,.16,bronze,8)
	_disc(p+Vector3.UP*h*.5,r,h,marble,12,.84)
	for i in 8:
		var v := Vector3(cos(i*PI/4.),0,sin(i*PI/4.))
		_beam(p+v*r*.99+Vector3.UP*.47,p+v*r*.85+Vector3.UP*(h-.13),r*.108,bronze)
	for y: float in [.62,h*.72,h-.12]:
		_disc(p+Vector3.UP*y,r*1.01,.11,bronze,12)
	if broken:
		_rock(p+Vector3.UP*(h-.23),Vector3(r,.44,r))
	else:
		_disc(p+Vector3.UP*h,r*1.3,.28,verdigris,8)
		_disc(p+Vector3.UP*(h+.2),r*1.45,.14,gold,8)
		_disc(p+Vector3.UP*(h+.62),r*.72,.8,opal,6,.03)
		_pennant(p+Vector3(0,h-.13,r*1.09),r*1.48,h*.58,"17586b")

func _meridian(center: Vector3, r: float) -> void:
	_back = Node3D.new()
	_back.name = "Meridian"
	add_child(_back)
	for i in 32:
		if i in [5,6,17,22,23,24,25,26,28,29]:continue
		var theta := i*TAU/32.
		var p := center+Vector3(cos(theta),sin(theta),0)*r
		_add(marble,Transform3D(Basis(Vector3.BACK,theta).scaled_local(Vector3(.68,r*.19,.82)),p))
		_add(verdigris,Transform3D(Basis(Vector3.BACK,theta).scaled_local(Vector3(.4,r*.18,.87)),p))
		_add(gold,Transform3D(Basis(Vector3.BACK,theta).scaled_local(Vector3(.22,.22,.94)),p))
	_arc(center,r-.43,.105,bronze)
	_arc(center,r-.58,.041,opal)
	_flush(_back)
	_dial = Node3D.new()
	_dial.position = center
	_back.add_child(_dial)
	_arc(Vector3.ZERO,r-.84,.052,gold)
	for i in 48:
		var a := TAU*i/48.
		var v := Vector3(cos(a),sin(a),0)
		_beam(v*(r-.81),v*(r-(1.27 if i%4==0 else 1.01)),.052,opal if i%4==0 else bronze)
	_flush(_dial)

func _process(delta: float) -> void:
	_dial.rotate_z(delta*.079)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_back.visible = camera.global_basis.z.z > -.16

func _rim(p: Vector3, length: float, along_x: bool) -> void:
	var step := Vector3.RIGHT if along_x else Vector3.BACK
	var n := maxi(1,roundi(length/1.23))
	for i in n:
		var loc := p+step*(length*((i+.5)/n-.5))
		_block(loc,Vector3(length/n-.022,.23,.32) if along_x else Vector3(.32,.23,length/n-.022),marble)
	_beam(p-step*length*.5-Vector3.UP*.204,p+step*length*.5-Vector3.UP*.204,.12,bronze)
	for k in 2:
		var q := p+step*(k-.5)*(length-.29)
		_disc(q,.29,.47,slate,8)
		_disc(q+Vector3.UP*.26,.28,.085,gold,8)
		_lantern(q+Vector3.UP*.55,.93,amber)

func _veins(p: Vector3, tint: Material, size: float) -> void:
	for j in 10:
		var offset := Vector3(_rng.randf_range(-1.,1.),0,_rng.randf_range(-.54,.54))*size
		var h := _rng.randf_range(.25,1.24)*size
		_rock(p+offset,Vector3(.38,h*.44,.4))
		_disc(p+offset+Vector3.UP*h*.59,.21*size,h,verdigris if tint==opal else bronze,5,.036)
		_disc(p+offset+Vector3.UP*h*.88,.103*size,h*.54,tint,5,.04)
