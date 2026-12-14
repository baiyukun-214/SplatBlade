extends "res://scripts/IronworksGeometry.gd"

## Common shore materials, firs and the observatory seen from both sides of the lake.
const SURFACE := preload("res://shaders/hd2d_frost_surface.gdshader")
const VISTA := preload("res://shaders/hd2d_frost_vista.gdshader")

var _timber := _surface("wood_plank", "895d4a", 0.39)
var _oak := _surface("wood_plank", "c3916b", 0.47)
var _dark := _surface("", "402f35")
var _wall := _surface("stone_wall", "b6acaa", 0.27)
var _rock_mat := _surface("stone_wall", "626578", 0.3)
var _iron := _surface("", "293b51")
var _brass := _surface("", "c28f50")
var _powder := _surface("", "d0e2f2")
var _blue := _surface("", "8dabca")
var _firs: Array[ArrayMesh] = []
var _window := _glow("ffae53", 1.06)
var _ice_light := _glow("53f1ef", 1.2)
var _ice_rock := _surface("", "54c4d4")
var _road := ShaderMaterial.new()
var _ice := ShaderMaterial.new()
var _cylinders := {}
var _drift := SphereMesh.new()
var _beacon := Node3D.new()
var _lanterns: Array[OmniLight3D] = []
var _time := 0.0

func _prepare_lake(seed_value: int) -> void:
	_rng.seed = seed_value
	_road.shader = SURFACE
	_ice.shader = SURFACE
	_ice.set_shader_parameter("ice", true)
	_drift.radial_segments = 12
	_drift.rings = 5
	_drift.material = _powder
	_brass.metallic = 0.48
	_ice_rock.emission_enabled = true
	_ice_rock.emission = Color("197390")
	_ice_rock.emission_energy_multiplier = 0.5
	for i in 5:
		_rock_meshes.append(shale_mesh(_rng, _rock_mat))
	for i in 4:
		_firs.append(_fir_mesh())

func _animate_lake(delta: float) -> void:
	_time += delta
	_beacon.rotation.y = _time * 0.48
	for i in _lanterns.size():
		_lanterns[i].light_energy = 2.04 + sin(5.1*_time+i)*0.11

func _cylinder(p: Vector3, radius: float, height: float, mat: Material, taper := 1.0, sides := 12, tilt := 0.0) -> void:
	var key := Vector3i(mat.get_instance_id() & 0x7fffffff, roundi(taper*100), sides)
	if not _cylinders.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = taper
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = sides
		mesh.material = mat
		_cylinders[key] = mesh
	_add(_cylinders[key],Transform3D(Basis(Vector3.FORWARD,tilt).scaled_local(Vector3(radius,height,radius)),p))

func _snow(p: Vector3, size: Vector3) -> void:
	_add(_drift, Transform3D(Basis.from_scale(size), p))

func _light(p: Vector3, tint: Color, reach: float, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = p
	add_child(lamp)
	return lamp

func _horizon() -> void:
	var sky := MeshInstance3D.new()
	var globe := SphereMesh.new()
	globe.radius = 96.0
	globe.height = 192.0
	var mat := ShaderMaterial.new()
	mat.shader = VISTA
	mat.set_shader_parameter("mountain",preload("res://assets/textures/cg/cg_act2_frostlake_arrival.jpg"))
	globe.material = mat
	sky.name = "AuroraRange"
	sky.mesh = globe
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	var lake := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(159,145)
	sheet.material = _ice
	lake.mesh = sheet
	lake.position.y = -0.52
	lake.name = "FrozenLake"
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lake)
	for i in 44:
		var x := _rng.randf_range(-41,41)
		var z := _rng.randf_range(-43,-10.8)
		var r := _rng.randf_range(0.38,2.1)
		_cylinder(Vector3(x,-0.54,z),r,0.29,_ice_rock,0.83,7)
		_cylinder(Vector3(x,-0.384,z),r*0.86,0.055,_powder,0.78,7)
	_block(Vector3(0,-.43,-48.2),Vector3(106.,.95,9.7),_blue)
	for i in 154:
		var p := Vector3(_rng.randf_range(-54,54),-0.83,_rng.randf_range(-53,-40))
		_rock(p,Vector3(3.28,1.22,2.21))
		_snow(p+Vector3.UP*.95,Vector3(5.7,.8,3.2))
		_fir(p + Vector3.UP * 0.81, _rng.randf_range(1.9,4.7))

func _lamp(p: Vector3) -> void:
	_cylinder(p,0.126,0.34,_window,1.17,6)
	_cylinder(p+Vector3.UP*0.24,0.226,0.17,_iron,0.24,6)
	_cylinder(p+Vector3.UP*0.39,0.017,0.24,_iron)
	_cylinder(p-Vector3.UP*0.195,0.16,0.068,_brass,1.18,6)
	for i in 4:
		var angle := PI*0.5*i+PI/4
		_block(p + Vector3(sin(angle),0,cos(angle))*0.137,Vector3(0.025,0.38,0.025),_iron)
	_lanterns.append(_light(p+Vector3.DOWN*0.16,Color("ffad57"),4.82,2.1))

func _fir(p: Vector3, h: float) -> void:
	_cylinder(p + Vector3.UP*h*.3, h*.029, h*.65, _dark, .51, 7)
	var basis := Basis(Vector3.UP,_rng.randf_range(0,TAU)).scaled_local(Vector3(1.14,1.,1.14)*h)
	_add(_firs[_rng.randi_range(0,_firs.size()-1)],Transform3D(basis,p))

func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(a)
	if (b-a).cross(c-a).y > 0:
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(b)
		st.add_vertex(c)

func _fir_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	st.set_material(mat)
	# A crown of drooping sprays. Each branch has its own snow ridge and tips.
	for tier in 10:
		var y := .26+tier*.079
		var count := 12-tier/2
		for j in count:
			var a := TAU*j/count+tier*2.4+_rng.randf_range(-.13,.13)
			var size := (.265-tier*.023)*_rng.randf_range(.71,1.17)
			var axis := Vector3(sin(a),0,cos(a))
			var cross := Vector3(axis.z,0,-axis.x)
			var root := Vector3.UP*(y+.073)
			var tip := root+axis*size-Vector3.UP*(size*.56+.056)
			var spine := root.lerp(tip,.72)+Vector3.UP*.024
			var hue := Color("103340").lerp(Color("234a49"), _rng.randf())
			var cap := Color("6f97ac").lerp(Color("e0f0ff"), _rng.randf())
			for sign_x: float in [-1.,1.]:
				var edge := spine+cross*(size*.34+.007)*sign_x-Vector3.UP*.044
				_facet(st,root,edge,tip,hue)
				_facet(st,root,spine,edge,cap)
				_facet(st,tip,spine,edge,cap.darkened(.15))
				for k in 3:
					var branch := root.lerp(edge,.47+.19*k)
					var end := branch+axis*size*.31+cross*size*.17*sign_x-Vector3.UP*.061
					_facet(st,branch,spine,end,hue)
					_facet(st,branch,spine,end.lerp(spine,.27)+Vector3.UP*.009,cap.darkened(.22))
	st.generate_normals()
	return st.commit()

func _observatory(tower: Vector3) -> void:
	# Fractured island, stairs and a bronze armillary above the old watch.
	for i in 32:
		var a := TAU*i/32
		var d := Vector3(sin(a),0,cos(a))
		if d.z > .935: continue
		var p := tower + d*_rng.randf_range(2.7,4.0) - Vector3.UP*.67
		var h := _rng.randf_range(.7,1.85)
		_rock(p,Vector3(1.43,h,1.12))
		_snow(p+Vector3.UP*h,Vector3(1.78,.42,1.39))
		_cylinder(p+d*.96+Vector3.UP*h*.45,.62,h*1.23,_ice_rock,.13,5,_rng.randf_range(-.55,.55))
	_cylinder(tower+Vector3.UP*.28,3.82,1.74,_rock_mat,.91,16)
	_cylinder(tower+Vector3.UP*1.18,3.49,.16,_powder,.94,16)
	for i in 16:
		var a := float(i)*.205-1.63
		var d := Vector3(sin(a),0,cos(a))
		var base := tower+d*1.86+Vector3.UP*(3.13+.142*i)
		_add(_wall,Transform3D(Basis(Vector3.UP,a).scaled_local(Vector3(.46,.14,.688)),base))
		if i%2==0: _beam(base+d*.26,base+d*.26+Vector3.UP*.47,.048,_brass)
		var next := Vector3(sin(a+.205),0,cos(a+.205))
		_beam(base+d*.26+Vector3.UP*.47,base+next*2.12-d*1.86+Vector3.UP*.612,.049,_brass)
	_cylinder(tower+Vector3.UP*3.49,1.83,4.83,_wall,.76,18)
	for y: float in [1.34,1.61,3.81,5.33,5.74,6.0]:
		var r := (1.99-.092*(y-1.35)) if y<5.4 else 1.89
		_cylinder(tower+Vector3.UP*y,r,.15,_rock_mat if y<5.6 else _brass,1.,18)
	for i in 10:
		var a := TAU*i/10
		var d := Vector3(sin(a),0,cos(a))
		_beam(tower+d*2.01+Vector3.UP*1.05,tower+d*1.59+Vector3.UP*3.62,.245,_rock_mat)
		_beam(tower+d*1.62+Vector3.UP*4.05,tower+d*1.54+Vector3.UP*4.81,.125,_window)
		_beam(tower+d*1.46+Vector3.UP*5.27,tower+d*1.86+Vector3.UP*5.73,.17,_iron)
		_beam(tower+d*1.48+Vector3.UP*5.92,tower+d*1.48+Vector3.UP*7.04,.123,_iron)
		for j in 7:
			var from := j*PI/14.
			var to := (j+1)*PI/14.
			_beam(tower+d*cos(from)*1.48+Vector3.UP*(7.04+1.21*sin(from)),tower+d*cos(to)*1.48+Vector3.UP*(7.04+1.21*sin(to)),.084,_brass)
	_cylinder(tower+Vector3.UP*7.04,1.59,.126,_brass,1.,18)
	_cylinder(tower+Vector3.UP*8.45,.194,.86,_brass,.04,8)
	_block(tower+Vector3(0,2.02,1.81),Vector3(1.,1.7,.21),_dark)
	for i in 12:
		var a := PI*i/12
		var b := PI*(i+1)/12
		var lintel := tower+Vector3(0,2.78,1.97)
		_beam(lintel+Vector3(cos(a),sin(a),0)*.56,lintel+Vector3(cos(b),sin(b),0)*.56,.17,_brass)
	for i in 15:
		_block(tower+Vector3(0,1.36-i*.121,2.41+i*.29),Vector3(1.56,.17,.32),_blue)
	for side: float in [-1.,1.]:
		_beam(tower+Vector3(side*.89,1.72,2.26),tower+Vector3(side*.89,-.19,6.71),.23,_blue)
		_block(tower+Vector3(side*.57,2.04,1.82),Vector3(.18,1.69,.28),_brass)
		_lamp(tower+Vector3(side*1.13,2.38,2.23))
	_light(tower+Vector3(-3.2,5.4,4.06),Color("badbff"),10.,4.15)
	_flush(self)
	add_child(_beacon)
	_beacon.name = "TowerOrrery"
	_beacon.position = tower + Vector3.UP*6.84
	for side: float in [-1.,1.]:
		_cylinder(Vector3.UP*.34*side,.398,.68,_ice_light,0.0,5,PI if side<0 else 0.)
		for j in 36:
			var a := j*TAU/36.
			var b := (j+1)*TAU/36.
			_beam(Vector3(cos(a),sin(a)*.63,side*sin(a)*.81)*1.17,Vector3(cos(b),sin(b)*.63,side*sin(b)*.81)*1.17,.054,_brass)
	_flush(_beacon)
	_light(_beacon.position,Color("61eaff"),6.8,3.1)
