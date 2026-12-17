extends RefCounted
## Open arcs swept in a local plane. Each blade follows the actor and target
## positions captured on release. Only the travelling wave delays contact.
const RIBBON := preload("res://shaders/sword_ribbon.gdshader")
const ICE := Color("41cfff")
const FIRE := Color("ff6538")
const HONEY := Color("ffbd55")

## Two crescents wheel in opposite planes and meet at the sword tip.
static func draw_moon(vfx: Node3D, origin: Vector3, goal: Vector3, time: float) -> void:
	var axis := Vector3(goal.x-origin.x,0.,goal.z-origin.z).normalized()
	if axis.is_zero_approx():axis=Vector3.RIGHT
	var center := origin+Vector3.UP*.97
	for side: float in [-1.,1.]:
		var blade := _blade(vfx,center,axis*side,.73*side,1.47,ICE if side>0. else Color("957bff"),1.65)
		blade.name="MoonDraw"
		var tw:=blade.create_tween().set_parallel()
		tw.tween_property(blade,"rotation:y",side*PI,time).set_trans(Tween.TRANS_SINE)
		tw.tween_property(blade,"global_position",center+axis*.54,time)
		tw.tween_property(blade,"scale",Vector3.ONE*.20,time*.53).set_delay(time*.47)
		tw.tween_property(blade.material_override,"shader_parameter/fade",.44 if GameState.low_flash else .94,time*.40).from(0.)
		tw.chain().tween_callback(blade.queue_free)

## Every hit gets a radial slice centred on its own elevation.
static func moon_echo(vfx: Node3D, origin: Vector3, feet: Vector3) -> void:
	var axis := Vector3(feet.x-origin.x,0.,feet.z-origin.z).normalized()
	if axis.is_zero_approx():axis=Vector3.RIGHT
	var point := feet+Vector3.UP*.83
	var edge:=_blade(vfx,point-axis*.94,axis,.67,1.46,Color("84a4ff"),1.53)
	edge.name="MoonEcho"
	var spin:=edge.create_tween().set_parallel()
	spin.tween_property(edge,"global_position",point-axis*.47+Vector3.UP*.22,.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	spin.tween_property(edge,"rotation:y",1.62,.28)
	spin.tween_property(edge.material_override,"shader_parameter/fade",0.,.22).from(.46 if GameState.low_flash else .96).set_delay(.12)
	spin.chain().tween_callback(edge.queue_free)

## The three points fold in during Ash's existing windup, then break
## towards the struck unit. No extra delay before the damage frame.
static func draw_star(vfx: Node3D, origin: Vector3, forward: Vector3, duration: float) -> void:
	var point := origin + Vector3.UP * .87 + forward * .44
	for i in 3:
		var tilt := TAU * i / 3. + .48
		var outward := forward.cross(Vector3.UP).rotated(forward,tilt)
		var blade := _blade(vfx,point - forward*.69 + outward*.53,forward,tilt,1.03,HONEY,.89)
		blade.name = "StarGather"
		var tw := blade.create_tween().set_parallel()
		tw.tween_property(blade,"global_position",point-forward*.29,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(blade,"scale",Vector3.ONE*.28,duration)
		tw.tween_property(blade.material_override,"shader_parameter/fade",.88,duration).from(0.)
		tw.chain().tween_callback(blade.queue_free)

static func shatter(vfx: Hd2dCombatVfx, feet: Vector3, forward: Vector3) -> void:
	var hit := feet + Vector3.UP*.87
	var blade := _blade(vfx,hit-forward*1.37,forward,1.08,1.61,HONEY,1.42)
	_fly(blade,hit-forward*.12,.17)
	# Faceted rays fan out on the far side of the blade. One mesh, one draw.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := forward.cross(Vector3.UP)
	for i in 13:
		var axis := side.rotated(forward, i*2.4)
		var flight := (forward + axis*(.44+.16*(i%4))).normalized()
		var edge := flight.cross(axis) * (.035+.013*(i%3))
		var stem := flight*(.18+.17*(i%4))
		var tip := flight*(1.34+.34*(i%3))
		var ridge := stem.lerp(tip,.44)
		for sign_f: float in [-1.,1.]:
			mesh.set_color(Color(HONEY,0.))
			mesh.add_vertex(stem)
			mesh.set_color(HONEY if sign_f>0. else FIRE)
			mesh.add_vertex(ridge + edge*sign_f)
			mesh.set_color(Color("fff6ba"))
			mesh.add_vertex(tip)
	var rays := MeshInstance3D.new()
	rays.name = "StarSplinters"
	rays.mesh = mesh.commit()
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rays.material_override = mat
	vfx.add_child(rays)
	rays.global_position = hit
	var sweep := rays.create_tween().set_parallel()
	sweep.tween_property(rays,"scale",Vector3.ONE*1.29,.29).from(Vector3.ONE*.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sweep.tween_property(mat,"albedo_color:a",0.,.19).set_delay(.10)
	sweep.chain().tween_callback(rays.queue_free)
	vfx._spawn_3d_shockwave_ring(feet,HONEY,.12,1.47,.33)
	vfx._spawn_ground_crack(feet,FIRE,2.02,.74)
	vfx._spawn_debris(feet,Color("635041"),HONEY,13)
	vfx._flash(feet,HONEY,2.4,2.7)

static func _blade(vfx: Node3D, center: Vector3, forward: Vector3, tilt: float, radius: float, tint: Color, span: float) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var across := forward.cross(Vector3.UP).normalized().rotated(forward, tilt)
	for i in 33:
		var t := float(i) / 32.
		var theta := lerpf(-span, span, t)
		var axis := cos(theta)*forward + sin(theta)*across
		for edge in 2:
			mesh.set_uv(Vector2(t,edge))
			mesh.add_vertex(axis * radius * (1.0 - edge*0.43*sin(PI*t)))
	var blade := MeshInstance3D.new()
	blade.name = "SwordRibbon"
	blade.mesh = mesh.commit()
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = RIBBON
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("fade",1.0)
	blade.material_override = material
	vfx.add_child(blade)
	blade.global_position = center
	return blade

static func _fly(blade: MeshInstance3D, finish: Vector3, time: float) -> Tween:
	var travel := blade.create_tween().set_parallel()
	travel.tween_property(blade,"global_position",finish,time)
	travel.tween_property(blade,"scale",Vector3.ONE,time).from(Vector3.ONE*0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var release := blade.create_tween()
	release.tween_interval(time*0.78)
	release.tween_property(blade.material_override,"shader_parameter/fade",0.,0.16).from(1.)
	release.tween_callback(blade.queue_free)
	return travel

static func _stream(vfx: Node3D, start: Vector3, end: Vector3, tint: Color, duration: float, returning: bool) -> void:
	var cam := vfx.get_viewport().get_camera_3d()
	if cam == null: return
	var curve := SurfaceTool.new()
	curve.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := (end-start).cross(cam.global_basis.z).normalized()
	if across.is_zero_approx(): across = cam.global_basis.x
	var normal := across.cross((end-start).normalized())
	for lane in 3:
		var previous := start
		for step in range(1,25):
			var t := float(step)/24.
			var angle := (lane/3.+t*0.86)*TAU
			var radius := sin(t*PI) * (0.89 if returning else 0.58)
			var curl := across*sin(angle)+normal*cos(angle)
			var tip := start.lerp(end,t) + curl*radius
			if returning: tip.y += 0.50*sin(t*PI)
			var width := (tip-previous).cross(cam.global_basis.z).normalized()*0.20
			for corner in [0,1,2,1,3,2]:
				var front: bool = corner >= 2
				var side: int = corner % 2
				curve.set_uv(Vector2(t if front else float(step-1)/24.,side))
				curve.add_vertex((tip if front else previous)+width*(2*side-1))
			previous = tip
	var trail := MeshInstance3D.new()
	trail.name = "SwordStream"
	trail.mesh = curve.commit()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sword_stream.gdshader")
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("head",0.)
	trail.material_override = mat
	vfx.add_child(trail)
	trail.global_transform = Transform3D.IDENTITY
	var flight := trail.create_tween()
	flight.tween_property(mat,"shader_parameter/head",1.0,duration)
	flight.tween_property(mat,"shader_parameter/head",1.65,0.23)
	flight.tween_callback(trail.queue_free)

static func cast(vfx: Hd2dCombatVfx, id: String, origin: Vector3, goal: Vector3) -> void:
	var flat := Vector3(goal.x-origin.x,0.,goal.z-origin.z).normalized()
	if flat.is_zero_approx(): flat = Vector3.RIGHT
	var start := origin + Vector3.UP*0.87
	var hit := goal + Vector3.UP*0.88
	if id in ["gale","orbit"]:
		# The crescent's leading edge touches the victim on the damage frame.
		var time := clampf(start.distance_to(hit)*0.06,0.15,0.28)
		_stream(vfx,start,hit,ICE,time,false)
		var blade := _blade(vfx,start-flat*0.43,flat,1.15,1.68,ICE,1.39)
		var echo := _blade(vfx,start-flat*0.49,flat,-0.63,1.13,Color("957bff"),1.45)
		_fly(echo,hit-flat*1.13,time)
		await _fly(blade,hit-flat*1.58,time).finished
		vfx._spawn_3d_shockwave_ring(goal,ICE,0.11,1.05,0.31)
		if id=="gale":
			for sign_y: float in [-1.,1.]:
				var edge := _blade(vfx,hit-flat*0.66,flat,sign_y*0.81,1.14,ICE,1.20)
				_fly(edge,hit+flat*0.54,0.13)
		else:
			# Opposing crescents carry the cut around the initial target.
			for side: float in [-1.,1.]:
				var sweep := _blade(vfx,hit,flat*side,0.19,1.76,ICE if side>0 else Color("957bff"),1.56)
				var turn := sweep.create_tween()
				turn.tween_property(sweep,"rotation:y",PI*1.23,0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_fly(sweep,hit+Vector3.UP*0.22,0.32)
		vfx._flash(goal,ICE,2.3,2.8)
	elif id=="hearth":
		var blade := _blade(vfx,hit+Vector3.UP*0.52-flat*0.61,flat,1.42,1.34,FIRE,1.61)
		_fly(blade,hit-flat*0.46-Vector3.UP*0.58,0.14)
		vfx._spawn_ground_crack(goal,HONEY,1.40,0.44)
		vfx._spawn_rising_aura_particles(origin,HONEY,FIRE,9,0.63)
	else:
		# A descending flame and a gold wake folding back to the caster.
		var blade := _blade(vfx,hit-flat*0.62+Vector3.UP*0.52,flat,1.42,1.23,FIRE,1.65)
		_fly(blade,hit-flat*0.48-Vector3.UP*0.58,0.14)
		_stream(vfx,hit,start,HONEY,0.28,true)
		vfx._spawn_ground_crack(goal,FIRE,1.36,0.56)
		vfx._spawn_3d_rune_circle(origin,HONEY,1.98,0.53,54.)
		for side: float in [-1.,1.]:
			var curl := _blade(vfx,hit,-flat,side*0.41,0.89,HONEY,1.53)
			_fly(curl,start+flat*0.32+Vector3.UP*0.14,0.28)
		vfx._spawn_rising_aura_particles(origin,HONEY,Color("fff2b9"),13,0.44)
		vfx._flash(origin,FIRE,2.4,2.4)
