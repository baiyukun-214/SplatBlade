extends RefCounted

const SIGIL := preload("res://shaders/spell_sigil.gdshader")
const CURRENT := preload("res://shaders/storm_current.gdshader")
const Sun := preload("res://scripts/SunFeather.gd")
const Prayer := preload("res://scripts/PrayerVfx.gd")
const Guard := preload("res://scripts/VanguardVfx.gd")
const Sword := preload("res://scripts/SwordVfx.gd")
const SKY := Color("70eaff")
const LILAC := Color("ad8aff")
const AMBER := Color("ffaf48")
const JADE := Color("6bffd1")

## A rising leader draws the eye from Lyra to the head of the bolt.
static func draw_thunder(vfx: Node3D, origin: Vector3, feet: Vector3, duration: float) -> void:
	var staff := origin + Vector3.UP*1.23 + origin.direction_to(feet)*.41
	var cloud := feet + Vector3.UP*2.68
	_seal(vfx,staff,SKY,5,duration+.19,1.32)
	_current(vfx,staff,cloud,duration,false)
	_seal(vfx,cloud,LILAC,0,duration+.30,2.16)

static func _seal(vfx: Node3D, center: Vector3, tint: Color, kind: int, duration: float, diameter: float) -> void:
	var visual := MeshInstance3D.new()
	visual.name = "SpellSigil"
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind==2:
		var shell := CylinderMesh.new()
		shell.top_radius = diameter*0.50
		shell.bottom_radius = diameter*0.43
		shell.height = 1.52
		shell.radial_segments = 18
		shell.cap_top = false
		shell.cap_bottom = false
		visual.mesh = shell
	else:
		var plane := QuadMesh.new()
		plane.size = Vector2.ONE*diameter
		visual.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = SIGIL
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("age",0.)
	visual.material_override = mat
	vfx.add_child(visual)
	visual.global_position = center
	var camera := vfx.get_viewport().get_camera_3d()
	if camera and kind!=2: visual.global_basis = camera.global_basis
	var anim := visual.create_tween().set_parallel()
	anim.tween_property(mat,"shader_parameter/age",1.,duration)
	anim.tween_property(visual,"scale",Vector3.ONE,duration*0.42).from(Vector3.ONE*0.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if kind in [1,2]:
		anim.tween_property(visual,"global_position",center+Vector3.UP*(0.74 if kind==1 else 0.25),duration)
	anim.chain().tween_callback(visual.queue_free)

# A three-strand bolt authored in world space. Join each pair of sections
# with shared edge positions so the halo stays continuous at sharp turns.
static func _current(vfx: Node3D, start: Vector3, end: Vector3, duration: float, relay: bool) -> void:
	var camera := vfx.get_viewport().get_camera_3d()
	if not camera or start.distance_squared_to(end)<0.01:return
	var side := (end-start).cross(camera.global_basis.z).normalized()
	if side.is_zero_approx(): side = camera.global_basis.x
	var reach := minf(1.,start.distance_to(end)*0.42)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 14 if relay else 22
	for lane: int in [-1,0,1]:
		var previous := start
		var width := side*(0.185 if lane==0 else 0.083)
		for step in range(1,steps+1):
			var t := float(step)/steps
			var arch := sin(t*PI)*reach
			var fork := float(lane)*(0.42+0.22*sin(t*TAU+lane))
			var kink := sin(2.41*step+lane)*0.135 + sin(4.83*step)*0.067
			var next := start.lerp(end,t) + arch*(side*(fork+kink) + Vector3.UP*(0.52 if relay else 0.98))
			for index: int in [0,1,2,2,1,3]:
				var tip: bool = index >= 2
				var edge: int = index % 2
				mesh.set_uv(Vector2(t if tip else float(step-1)/steps,edge))
				mesh.add_vertex((next if tip else previous)+width*(2*edge-1))
			previous = next
	var stream := MeshInstance3D.new()
	stream.name = "StormCurrent"
	stream.mesh = mesh.commit()
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = CURRENT
	mat.set_shader_parameter("head",0.)
	mat.set_shader_parameter("glow",SKY if relay else Color("8471ff"))
	stream.material_override = mat
	vfx.add_child(stream,true)
	stream.global_transform = Transform3D.IDENTITY
	var tw := stream.create_tween()
	tw.tween_property(mat,"shader_parameter/head",1.06,duration)
	tw.tween_property(mat,"shader_parameter/head",2.22,0.28)
	tw.tween_callback(stream.queue_free)

# Run inside each battlefield's existing windup. No extra turn delay, no
# damage here and no RNG use that could change the next combat roll.
static func prime(vfx: Hd2dCombatVfx, kind: String, origin: Vector3, targets: Array[Dictionary], duration: float) -> void:
	if targets.is_empty():return
	var primary: Vector3 = targets[0].unit.node.global_position
	if kind=="orbit":
		Sword.draw_moon(vfx,origin,primary,duration)
	elif kind in ["hearth","bastion"]:
		Guard.prime(vfx,origin,targets,duration,kind=="hearth")
	elif kind=="beacon":
		Prayer.light(vfx,origin,primary,duration)
	elif kind=="veil":
		Prayer.spread(vfx,targets,duration)
	elif kind=="pierce":
		Sun.draw(vfx,origin,primary,duration)
	elif kind=="storm":
		_seal(vfx,origin+Vector3.UP*0.97,SKY,10,duration+0.18,2.52)
		_current(vfx,origin+Vector3.UP*1.1,primary+Vector3.UP*0.9,duration,false)
	elif kind=="glyph":
		# Each marked enemy receives a separate descending seal, even at
		# different elevations. Rotate in the horizontal plane above its head.
		for link: Dictionary in targets:
			var feet: Vector3 = link.unit.node.global_position
			var seal := MeshInstance3D.new()
			seal.name = "ThunderStamp"
			seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE*(2.56 if feet==primary else 1.68)
			seal.mesh = quad
			var mat := ShaderMaterial.new()
			mat.shader = SIGIL
			mat.set_shader_parameter("kind",9)
			mat.set_shader_parameter("age",0.)
			mat.set_shader_parameter("tint",AMBER)
			seal.material_override = mat
			vfx.add_child(seal,true)
			seal.global_position = feet+Vector3.UP*2.42
			seal.rotation.x = -PI*0.5
			var descend := seal.create_tween().set_parallel()
			descend.tween_property(mat,"shader_parameter/age",1.,duration+0.21)
			descend.tween_property(seal,"scale",Vector3.ONE,duration*0.52).from(Vector3.ONE*0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			descend.tween_property(seal,"global_position",feet+Vector3.UP*0.12,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			descend.chain().tween_callback(seal.queue_free)

static func relay(vfx: Hd2dCombatVfx, source: Vector3, end: Vector3) -> void:
	_current(vfx,source+Vector3.UP*0.9,end+Vector3.UP*0.85,0.085,true)
	_seal(vfx,end+Vector3.UP*0.85,SKY,10,0.38,1.86)

static func jump(vfx: Hd2dCombatVfx, source: Vector3, end: Vector3) -> void:
	var from := source+Vector3.UP*0.90
	var to := end+Vector3.UP*0.73
	vfx._spawn_3d_lightning_bolt(from,to,SKY,0.054,0.34,false)
	vfx._spawn_3d_shockwave_ring(end,SKY,0.12,0.80,0.23)

static func shield(vfx: Hd2dCombatVfx, feet: Vector3, kind := "ward") -> void:
	if kind in ["hearth","bastion"]:
		Guard.guard(vfx,feet,kind=="hearth")
		return
	var tint: Color = LILAC if kind=="veil" else JADE
	_seal(vfx,feet+Vector3.UP*0.73,tint,2,0.72,1.52)
	vfx._spawn_3d_rune_circle(feet,tint,1.76,0.58,35.)

static func echo(vfx: Hd2dCombatVfx, kind: String, origin: Vector3, feet: Vector3) -> void:
	var point := feet+Vector3.UP*0.86
	match kind:
		"pierce":
			_seal(vfx,point,AMBER,7,0.43,1.83)
		"orbit":
			Sword.moon_echo(vfx,origin,feet)
		"glyph":
			_seal(vfx,point,AMBER,9,0.56,1.87)
		"rime":
			_outcrop(vfx,feet,true,0.74)
			_seal(vfx,point,SKY,6,0.52,1.65)
			vfx._spawn_3d_shockwave_ring(feet,SKY,0.67,0.13,0.34)
		"fault":
			vfx._spawn_ground_crack(feet,AMBER,1.54,0.57)
			_seal(vfx,point,AMBER,3,0.42,1.4)

static func cast(vfx: Hd2dCombatVfx, kind: String, origin: Vector3, feet: Vector3) -> void:
	var center := feet+Vector3.UP*0.83
	match kind:
		"storm":
			_seal(vfx,center,LILAC,10,0.60,3.12)
			vfx._spawn_3d_shockwave_ring(feet,SKY,0.12,1.24,0.32)
		"glyph":
			_seal(vfx,center,AMBER,9,0.71,2.72)
			vfx._spawn_3d_rune_circle(feet,LILAC,2.68,0.56,-48.)
			vfx._spawn_rising_aura_particles(feet,AMBER,Color("ffedac"),12,0.48)
		"beacon":
			_seal(vfx,center+Vector3.UP*.46,AMBER,1,0.65,2.12)
			vfx._spawn_rising_aura_particles(feet,AMBER,JADE,9,0.52)
		"veil":
			_seal(vfx,center+Vector3.UP*0.49,JADE,1,0.63,2.22)
			vfx._spawn_3d_rune_circle(feet,LILAC,2.88,0.56,-29.)
		"fault":
			vfx._spawn_ground_crack(feet,AMBER,2.87,0.66)
			vfx._spawn_debris(feet,Color("934330"),AMBER,15)
			_outcrop(vfx,feet,false,1.0)
			for side: float in [-1.,1.]:
				vfx._spawn_3d_slash_arc(center,Color("e03b22"),AMBER,1.28,Vector3(22,20,side*54.),0.24)
		"bastion":
			vfx._spawn_3d_shockwave_ring(origin,SKY,0.45,1.55,0.31)
			vfx._spawn_ground_crack(feet,SKY,1.42,0.42)
		"pierce":
			_seal(vfx,center,AMBER,7,0.51,2.28)
			vfx._spawn_rising_aura_particles(feet,AMBER,Color("ffffcf"),10,0.43)
		"rime":
			_outcrop(vfx,feet,true,1.)
			_seal(vfx,center,SKY,6,0.62,2.52)
			vfx._spawn_3d_rune_circle(feet,LILAC,2.92,0.62,-54.)
		"chain":
			jump(vfx,origin,feet)
			vfx._spawn_3d_lightning_bolt(feet+Vector3.UP*3.9,center,LILAC,0.084,0.38,false)
		"brand":
			_seal(vfx,center,AMBER,0,0.69,2.67)
			for i in 3:
				var angle := i*TAU/3.
				var tip := center+Vector3(cos(angle)*1.2,2.3,sin(angle)*1.2)
				vfx._spawn_3d_lightning_bolt(tip,center,AMBER,0.07,0.37,false)
			vfx._spawn_3d_light_pillar(feet,AMBER,0.20,3.2,0.29)
		"ward":
			vfx._spawn_3d_shockwave_ring(feet,JADE,0.17,1.86,0.36)
		"rescue":
			_seal(vfx,center,JADE,1,0.68,2.65)
			vfx._spawn_rising_aura_particles(feet,JADE,Color("fffec0"),17,0.54)
			vfx._spawn_3d_rune_circle(feet,AMBER,1.64,0.52,68.)
		"breach":
			vfx._spawn_ground_crack(feet,Color("ff632b"),2.46,0.64)
			vfx._spawn_debris(feet,Color("87443a"),AMBER,12)
			for angle: float in [-48.,48.]:
				vfx._spawn_3d_slash_arc(center,Color("f44618"),AMBER,1.06,Vector3(18,22,angle),0.31)
		"rally":
			var start := origin+Vector3.UP*0.45
			_seal(vfx,center,Color("ff8c43"),3,0.62,2.24)
			for i in 3:
				var p := start.lerp(feet,float(i)/3.)
				vfx._spawn_3d_shockwave_ring(p,AMBER,0.18,0.60,0.23+i*0.06)
		"snipe":
			_seal(vfx,center,AMBER,4,0.56,2.68)
			_feather(vfx,origin+Vector3.UP*0.93,center)
		"bind":
			_ice_clasp(vfx,feet)
			vfx._spawn_3d_rune_circle(feet,SKY,2.05,0.55,-56.)

# Each cluster is one opaque mesh. Vary silhouette and colour by facet
# so the ice keeps a dark edge on snow and the rock reads against the furnace.
static func _facet(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, base: Color, tip: Color) -> void:
	mesh.set_color(base)
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.set_color(tip)
	mesh.add_vertex(c)

static func _outcrop(vfx: Node3D, feet: Vector3, frost: bool, strength: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := [Color("122463"),Color("3869db"),Color("148cbd"),Color("22317d"),Color("94eeff")] if frost else [Color("2f1427"),Color("90311d"),Color("562028"),Color("4b1520"),Color("ea5b28")]
	var edge := Color("89faff") if frost else Color("ffd480")
	var cam := vfx.get_viewport().get_camera_3d()
	var facing := cam.global_basis.z if cam else Vector3.BACK
	facing.y = 0.
	facing = facing.normalized()
	var count := 9 if frost else 12
	for i in count:
		var angle := (i+0.21)*TAU/count
		var axis := facing.rotated(Vector3.UP,angle)
		var side := Vector3.UP.cross(axis)
		var back := clampf(1.-maxf(0.,axis.dot(facing))*0.78,0.22,1.)
		var height := (1.19+0.31*(i%3))*back
		var radius := 0.17 if frost else 0.15+0.055*(i%3)
		if not frost:
			height *= 0.33+0.14*((i*7)%5)
		var root := axis*(0.59 if frost else 0.50+0.18*(i%3))
		var lean := axis*(0.34 if frost else 0.34+0.09*(i%4))*back
		var shoulder := root+(Vector3.UP*height+lean)*(0.53 if frost else 0.36+0.09*(i%3))
		var top := root+Vector3.UP*height+lean+side*(0.085 if frost else 0.13*sin(i*2.35))
		for j in 5:
			var u := side.rotated(Vector3.UP,TAU*j/5.)*radius
			var v := side.rotated(Vector3.UP,TAU*(j+1)/5.)*radius
			var face: Color = sides[(j+i*2)%5]
			var glint := edge if j==1 else face.lightened(0.15)
			if not frost and j!=1:
				glint = face.lerp(Color("ec6527"),0.31)
			_facet(mesh,root+u,root+v,shoulder+u,face.darkened(0.34),face)
			_facet(mesh,shoulder+u,shoulder+v,root+v,face,face.darkened(0.34))
			_facet(mesh,shoulder+u,shoulder+v,top,glint,edge if frost or j==1 else Color("ff8d38"))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	var ridge := MeshInstance3D.new()
	ridge.name = "RimeSpines" if frost else "FaultRidge"
	ridge.mesh = mesh.commit()
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ridge.material_override = mat
	vfx.add_child(ridge,true)
	ridge.global_position = feet+Vector3.UP*0.02
	var rise := ridge.create_tween()
	var scale := Vector3(0.8+0.2*strength,strength,0.8+0.2*strength)
	rise.tween_property(ridge,"scale",scale,0.15 if frost else 0.10).from(Vector3(0.63,0.025,0.63)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_property(ridge,"scale",Vector3(1.03,0.01,1.03),0.18).set_delay(0.26 if frost else 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rise.tween_callback(ridge.queue_free)

# Short-lived, faceted frost points grow at different heights around the victim.
static func _ice_clasp(vfx: Node3D, feet: Vector3) -> void:
	var root := Node3D.new()
	root.name = "FrostClasp"
	vfx.add_child(root)
	root.global_position = feet
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.
	mesh.bottom_radius = 0.18
	mesh.height = 1.
	mesh.radial_segments = 5
	for i in 8:
		var angle := i*TAU/8.
		var axis := Vector3(cos(angle),0.,sin(angle))
		var length := (0.72 + 0.60*float(i%3)/2.)*(0.70 if axis.z>0 else 1.)
		var spike := MeshInstance3D.new()
		spike.mesh = mesh
		spike.material_override = _glint(SKY if i%2==0 else Color("7794ff"))
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(spike)
		spike.position = axis*0.53+Vector3.UP*length*0.44
		spike.rotate(Vector3.UP.cross(axis),0.36)
		var tw := spike.create_tween()
		tw.tween_property(spike,"scale",Vector3(1.,length,1.),0.13).from(Vector3.ONE*0.02).set_delay(i*0.014).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(spike,"scale",Vector3.ONE*0.01,0.22).set_delay(0.21)
	root.create_tween().tween_interval(0.71).finished.connect(root.queue_free)

static func _glint(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color*0.7
	mat.roughness = 0.65
	return mat

static func _feather(vfx: Node3D, start: Vector3, end: Vector3) -> void:
	var aim := start.direction_to(end)
	var length := start.distance_to(end)
	if length<0.1:return
	var root := Node3D.new()
	root.name = "SunFeather"
	vfx.add_child(root)
	root.global_position = end
	root.look_at(end+aim,Vector3.UP)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.035,0.026,length)
	for i in range(-1,2):
		var feather := MeshInstance3D.new()
		feather.mesh = streak
		feather.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		feather.material_override = _glint(AMBER if i!=0 else Color("fffaca"))
		root.add_child(feather)
		feather.position.z = length*0.5
		feather.position.y = i*0.084
		feather.rotation.x = i*0.018
	var fade := root.create_tween()
	fade.tween_property(root,"scale",Vector3(0.04,3.2,0.09),0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_callback(root.queue_free)
