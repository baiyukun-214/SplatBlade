extends RefCounted
## Mia's lamp travels with the cast. Group protection unfurls from the chosen
## companion, branching only to recipients already locked by the preview.
const STREAM := preload("res://shaders/ward_song.gdshader")

static func _panel(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	mesh.set_color(tint)
	for point: Vector3 in [a,b,c,a,c,d]:
		mesh.add_vertex(point)

static func _lantern() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [Vector2(.025,-.61),Vector2(.10,-.41),Vector2(.33,-.32),
		Vector2(.28,-.22),Vector2(.30,.23),Vector2(.4,.28),Vector2(.135,.43),Vector2(.015,.62)]
	var paint := [Color("ffe795"),Color("6d3739"),Color("ffb73b"),Color("ffef92"),
		Color("ffd255"),Color("6d3739"),Color("ffd255")]
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6.)
		var b := a.rotated(Vector3.UP,TAU/6.)
		for k in 7:
			var lo: Vector2 = rings[k]
			var hi: Vector2 = rings[k+1]
			var tint: Color = paint[k].darkened(.16 if i%2==0 else 0.)
			_panel(mesh,a*lo.x+Vector3.UP*lo.y,b*lo.x+Vector3.UP*lo.y,b*hi.x+Vector3.UP*hi.y,a*hi.x+Vector3.UP*hi.y,tint)
		var edge := a*.309
		var side := a.cross(Vector3.UP)
		_panel(mesh,edge-side*.031-Vector3.UP*.24,edge+side*.031-Vector3.UP*.24,
			edge+side*.031+Vector3.UP*.25,edge-side*.031+Vector3.UP*.25,Color("704041"))
		var mid := (a+b)*.158
		var vane := (b-a)*.074
		_panel(mesh,mid+Vector3.UP*.18,mid+vane,mid-Vector3.UP*.18,mid-vane,Color("ffffff"))
	return mesh.commit()

static func light(vfx: Node3D, origin: Vector3, target: Vector3, duration: float) -> void:
	var lamp := MeshInstance3D.new()
	lamp.name = "VotiveLamp"
	lamp.mesh = _lantern()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lamp.material_override = mat
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx.add_child(lamp,true)
	var from := origin+Vector3.UP*1.25
	var to := target+Vector3.UP*2.34
	lamp.global_position = from
	var travel := lamp.create_tween().set_parallel()
	travel.tween_method(func(t: float) -> void:
		lamp.global_position = from.lerp(to,t)+Vector3.UP*(sin(PI*t)*.86)
		lamp.rotation.y = 2.8*t
	,0.,1.,duration)
	travel.tween_property(lamp,"scale",Vector3.ONE,duration*.63).from(Vector3.ONE*.18)
	travel.chain().tween_property(lamp,"scale",Vector3.ONE*.01,.21).set_delay(.16)
	travel.chain().tween_callback(lamp.queue_free)

static func spread(vfx: Node3D, targets: Array[Dictionary], duration: float) -> void:
	var center: Vector3 = targets[0].unit.node.global_position + Vector3.UP*1.56
	for i in range(1,targets.size()):
		var tip: Vector3 = targets[i].unit.node.global_position + Vector3.UP*.85
		var line := MeshInstance3D.new()
		line.name = "PrayerRibbon"
		var sheet := QuadMesh.new()
		sheet.subdivide_width = 21
		line.mesh = sheet
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.custom_aabb = AABB(Vector3.ZERO,tip-center).abs().grow(1.55)
		var mat := ShaderMaterial.new()
		mat.shader = STREAM
		mat.set_shader_parameter("path",tip-center)
		mat.set_shader_parameter("head",0.)
		line.material_override = mat
		vfx.add_child(line,true)
		line.global_transform = Transform3D(Basis.IDENTITY,center)
		var sing := line.create_tween()
		sing.tween_property(mat,"shader_parameter/head",1.,duration)
		sing.tween_property(mat,"shader_parameter/head",2.,.24)
		sing.tween_callback(line.queue_free)
