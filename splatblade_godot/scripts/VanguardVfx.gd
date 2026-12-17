extends RefCounted
## Ash turns the heat of his cut into a mantle. Baldo unfolds a linked
## shield wall. Only allies in the combat plan receive a physical plate.
const GUARD := preload("res://shaders/forge_guard.gdshader")
const RIBBON := preload("res://shaders/sword_ribbon.gdshader")

static func _surface(vfx: Node3D, label: String, mesh: Mesh, shader: Shader, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material_override = mat
	vfx.add_child(node,true)
	node.global_position = pos
	return node

static func guard(vfx: Node3D, feet: Vector3, forge: bool) -> void:
	var quad := QuadMesh.new()
	quad.subdivide_width = 23
	var shield := _surface(vfx,"HearthMantle" if forge else "Rampart",quad,GUARD,feet+Vector3.UP*.32)
	shield.custom_aabb = AABB(Vector3(-1.4,-.1,-1.4),Vector3(2.8,2.,2.8))
	var mat := shield.material_override as ShaderMaterial
	mat.set_shader_parameter("age",0.)
	mat.set_shader_parameter("quiet",GameState.low_flash)
	mat.set_shader_parameter("forge",forge)
	var camera := vfx.get_viewport().get_camera_3d()
	if camera:
		var front := camera.global_basis.z
		shield.rotation.y = atan2(front.x,front.z)
	var tw := shield.create_tween()
	tw.tween_property(mat,"shader_parameter/age",1.,.69).from(0.)
	tw.tween_callback(shield.queue_free)

# Each path consists of two tapered strands converging along the same axis.
# Knights recall heat from the cut. Guardians link the actual recipients.
static func _link(vfx: Node3D, start: Vector3, end: Vector3, forge: bool, time: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (end-start).cross(Vector3.UP).normalized()
	for lane: float in [-1.,1.]:
		var prev := start
		for i in range(1,17):
			var t := float(i)/16.
			var bend := sin(PI*t)
			var p := start.lerp(end,t) + bend*(Vector3.UP*(.6 if forge else .26) + side*.35*lane)
			var edge := Vector3.UP*(.14 if forge else .092)
			for k: int in [0,1,2,2,1,3]:
				mesh.set_uv(Vector2(t if k>=2 else float(i-1)/16.,k%2))
				mesh.add_vertex((p if k>=2 else prev)+edge*(k%2*2-1))
			prev=p
	var ribbon := _surface(vfx,"CoalTrail" if forge else "GuardLink",mesh.commit(),RIBBON,start)
	ribbon.global_transform = Transform3D.IDENTITY
	var mat := ribbon.material_override as ShaderMaterial
	mat.set_shader_parameter("fade",0.)
	mat.set_shader_parameter("tint",Color("ff6923") if forge else Color("51cdff"))
	var tw := ribbon.create_tween()
	tw.tween_property(mat,"shader_parameter/fade",.39 if GameState.low_flash else .86,time).from(.0)
	tw.tween_property(mat,"shader_parameter/fade",0.,.22)
	tw.tween_callback(ribbon.queue_free)

static func prime(vfx: Node3D, origin: Vector3, targets: Array[Dictionary], time: float, forge: bool) -> void:
	if forge:
		_link(vfx,targets[0].unit.node.global_position+Vector3.UP*.38,origin+Vector3.UP*.92,true,time)
		return
	# The first entry is the struck enemy, the second Baldo.
	for i in range(2,targets.size()):
		_link(vfx,origin+Vector3.UP*.65,targets[i].unit.node.global_position+Vector3.UP*.65,false,time)
