extends Node3D

## Visual response only. RiftTrial owns the knock, the interruption and the
## shared once-per-round charge. All three passes die with this battle.
const EFFECT := preload("res://shaders/rift_response.gdshader")
var _surfaces: Array[ShaderMaterial] = []

func play(start: Vector3, crest: Vector3, chime: bool, interrupted: bool) -> void:
	name = "BellResponse"
	if chime:
		var seal := PlaneMesh.new()
		seal.size = Vector2.ONE * 3.55
		_layer(seal,start+Vector3.UP*.16,1)
		var ribbon := ImmediateMesh.new()
		var side := start.direction_to(crest).cross(Vector3.UP).normalized()
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for strand: int in [-1,0,1]:
			var previous := start
			for i in 33:
				var t := i/32.
				var lift := sin(t*PI)
				var p: Vector3 = start.lerp(crest,t) + Vector3.UP*(.18 + lift*(1.19+strand*.56))
				p += side*strand*lift*1.08*cos(t*TAU)
				if i>0:
					for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
						ribbon.surface_set_uv(Vector2((i-1+uv.x)/32.,uv.y))
						ribbon.surface_add_vertex((previous if uv.x==0 else p)+Vector3.UP*(uv.y-.5)*(.61 if strand==0 else .32))
				previous = p
		ribbon.surface_end()
		_layer(ribbon,Vector3.ZERO,0)
	if interrupted:
		var burst := QuadMesh.new()
		burst.size = Vector2.ONE*5.7
		var ring := _layer(burst,crest,2)
		var cam := get_viewport().get_camera_3d()
		if cam:
			ring.global_basis = cam.global_basis.orthonormalized()
			ring.global_position += ring.global_basis.z*1.26
	var tween := create_tween()
	tween.tween_method(_animate,0. if chime else .36,1.,.82 if chime else .49)
	tween.tween_callback(queue_free)

func _animate(t: float) -> void:
	for mat in _surfaces:
		mat.set_shader_parameter("age",t)

func _layer(mesh: Mesh, at: Vector3, pass_id: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = EFFECT
	mat.set_shader_parameter("pass_id",pass_id)
	mat.set_shader_parameter("quiet",GameState.low_flash)
	mat.render_priority = 5
	_surfaces.append(mat)
	var part := MeshInstance3D.new()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh = mesh
	part.material_override = mat
	add_child(part)
	part.global_position = at
	return part
