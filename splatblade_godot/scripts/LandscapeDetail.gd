extends "res://scripts/IronworksGeometry.gd"

## Small repeated architectural pieces are submitted in material batches.
var metal := _surface("", "293444")
var bronze := _surface("", "b58449")
var gold := _surface("", "e5b978")
var timber := _surface("wood_plank", "8d6b51", .4)
var amber := _glow("ffab47", 3.8)
var opal := _glow("76ede9", 1.55)
var _rounds := {}
var _cloth := {}

func _disc(p: Vector3, r: float, height: float, m: Material, sides := 16, taper := 1.) -> void:
	var key := Vector3i(m.get_instance_id() & 0x7fffffff,sides,roundi(taper*100))
	if not _rounds.has(key):
		var mesh := CylinderMesh.new()
		mesh.height = 1.
		mesh.top_radius = taper
		mesh.bottom_radius = 1.
		mesh.radial_segments = sides
		mesh.material = m
		_rounds[key] = mesh
	_add(_rounds[key],Transform3D(Basis.from_scale(Vector3(r,height,r)),p))

func _arc(p: Vector3, r: float, width: float, mat: Material, start := 0., span := TAU, flat := false, segments := 48) -> void:
	for i in segments:
		var a := start+span*i/segments
		var b := start+span*(i+1)/segments
		var v := Vector3.BACK if flat else Vector3.UP
		_beam(p+r*(Vector3.RIGHT*cos(a)+v*sin(a)),p+r*(Vector3.RIGHT*cos(b)+v*sin(b)),width,mat)

func _swag(a: Vector3, b: Vector3, drop: float, mat: Material, cord := .028, lights := 0) -> void:
	var last := a
	var count := maxi(10,lights+1)
	for i in range(1,count+1):
		var t := float(i)/count
		var p := a.lerp(b,t)+Vector3.DOWN*4.*drop*t*(1.-t)
		_beam(last,p,cord,mat)
		if i<=lights:
			_disc(p+Vector3.DOWN*.055,.034,.11,metal,6)
			_disc(p+Vector3.DOWN*.16,.075,.13,amber,8,.86)
			_disc(p+Vector3.DOWN*.235,.066,.035,bronze,8)
		last = p

func _pennant(top: Vector3, w: float, h: float, tint: String) -> void:
	if not _cloth.has(tint):
		var cloth := PlaneMesh.new()
		cloth.orientation = PlaneMesh.FACE_Z
		cloth.size = Vector2.ONE
		cloth.subdivide_width = 9
		cloth.subdivide_depth = 11
		var fabric := ShaderMaterial.new()
		fabric.shader = preload("res://shaders/wayfarer_cloth.gdshader")
		fabric.set_shader_parameter("dye",Color(tint))
		fabric.set_shader_parameter("phase",float(_cloth.size()))
		cloth.material = fabric
		_cloth[tint] = cloth
	_add(_cloth[tint],Transform3D(Basis.from_scale(Vector3(w,h,w)),top-Vector3.UP*h*.5))
	_block(top,Vector3(w+.21,.059,.061),bronze)

func _bulb(p: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 21.
	light.distance_fade_length = 6.
	add_child(light)

func _lantern(p: Vector3, k: float, mat: Material) -> void:
	_disc(p,.145*k,.37*k,mat,8)
	for side: float in [-1.,1.]:
		_disc(p+Vector3.UP*side*.2*k,.174*k,.069*k,metal,8)
		for z: float in [-1.,1.]:
			_block(p+Vector3(side,0,z)*.103*k,Vector3(.022,.39,.022)*k,bronze)
	_disc(p+Vector3.UP*.31*k,.246*k,.17*k,metal,8,.19)
	_disc(p+Vector3.UP*.42*k,.043*k,.084*k,gold,8)

func _plume(p: Vector3, radius: float, height: float, tint: Color) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.,.48,1.])
	gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.46),Color.TRANSPARENT])
	var texture := GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	texture.gradient = gradient
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = tint
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*radius
	quad.material = m
	var smoke := ParticleProcessMaterial.new()
	smoke.direction = Vector3(.32,1.,.04)
	smoke.spread = 9.
	smoke.initial_velocity_min = height*.25
	smoke.initial_velocity_max = height*.32
	smoke.gravity = Vector3(.18,0.,0.)
	smoke.scale_min = .87
	smoke.scale_max = 1.24
	var curve := Curve.new()
	curve.max_value = 2.
	curve.add_point(Vector2(0.,.25))
	curve.add_point(Vector2(1.,1.85))
	var size_curve := CurveTexture.new()
	size_curve.curve = curve
	smoke.scale_curve = size_curve
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.,.15,1.])
	fade.colors = PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color.TRANSPARENT])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	smoke.color_ramp = ramp
	var plume := GPUParticles3D.new()
	plume.amount = 14
	plume.position = p
	plume.lifetime = 3.6
	plume.preprocess = 3.6
	plume.fixed_fps = 20
	plume.process_material = smoke
	plume.draw_pass_1 = quad
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.visibility_aabb = AABB(Vector3(-radius,-radius,-radius),Vector3(radius*3.+height,height+radius*2.,radius*2.))
	add_child(plume)
