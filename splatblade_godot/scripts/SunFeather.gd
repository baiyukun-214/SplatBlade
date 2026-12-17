extends RefCounted
## One quad for each successive section of the shot. The same tween drives
## the projectile and contact so the back row never flashes before arrival.
const TRAIL := preload("res://shaders/sun_feather.gdshader")

static func _paint(vfx: Node3D, start: Vector3, end: Vector3, bow: bool, duration: float) -> Tween:
	var mesh := MeshInstance3D.new()
	mesh.name = "SunBow" if bow else "SunFeather"
	mesh.mesh = QuadMesh.new()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.custom_aabb = AABB(Vector3.ZERO,end-start).abs().grow(2.0 if bow else 0.6)
	var mat := ShaderMaterial.new()
	mat.shader = TRAIL
	mat.set_shader_parameter("path",end-start)
	mat.set_shader_parameter("draw_bow",bow)
	mat.set_shader_parameter("phase",0.)
	mat.set_shader_parameter("fade",1.)
	mesh.material_override = mat
	vfx.add_child(mesh,true)
	mesh.global_transform = Transform3D(Basis.IDENTITY,start)
	var flight := mesh.create_tween()
	flight.tween_property(mat,"shader_parameter/phase",1.,duration)
	flight.finished.connect(func() -> void:
		var decay := mesh.create_tween()
		decay.tween_property(mat,"shader_parameter/fade",0.,0.16 if bow else 0.23)
		decay.tween_callback(mesh.queue_free)
	)
	return flight

static func draw(vfx: Node3D, origin: Vector3, goal: Vector3, duration: float) -> void:
	var start := origin+Vector3.UP*0.91
	var tip := goal+Vector3.UP*0.84
	_paint(vfx,start+start.direction_to(tip)*0.49,tip,true,duration)

static func fire(vfx: Node3D, origin: Vector3, goal: Vector3, echo := false) -> void:
	var start := origin+Vector3.UP*0.84
	var tip := goal+Vector3.UP*0.84
	if not echo: start += start.direction_to(tip)*0.43
	var duration := clampf(start.distance_to(tip)*0.048,0.09 if echo else 0.15,0.14 if echo else 0.34)
	await _paint(vfx,start,tip,false,duration).finished
