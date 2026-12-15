extends Hd2dCombatVfx

## Local choreography for the mine. The battle manager awaits the same tween
## that draws the projectile, so timing never depends on a second wall clock.
const TRAIL := preload("res://shaders/hd2d_mine_trail.gdshader")
enum Strike { BLADE, AXE, SHIELD, HAMMER, CAPTAIN, BOLT, HEX, STAR, LIGHT, FIRE, HEAL, THUNDER, FROST, SHARD }
const TINT := {
	Strike.FROST: Color("57fff9"), Strike.SHARD: Color("afa3ff"),
	Strike.BLADE: Color("84daff"), Strike.AXE: Color("ff874b"),
	Strike.SHIELD: Color("c1def9"), Strike.HAMMER: Color("ff9b36"),
	Strike.CAPTAIN: Color("ff5142"), Strike.BOLT: Color("ffc150"),
	Strike.HEX: Color("c481ff"), Strike.STAR: Color("5ccdff"),
	Strike.LIGHT: Color("ffdd87"), Strike.FIRE: Color("ff6627"),
	Strike.HEAL: Color("84ffc3"), Strike.THUNDER: Color("60c9ff")
}

static func strike_for(stem: String, skill: bool) -> Strike:
	match stem:
		"hero_luna", "enemy_frost_scout": return Strike.FROST
		"enemy_aurora_mage", "boss_frost_warden": return Strike.SHARD
		"hero_baldo", "boss_lava_colossus": return Strike.HAMMER
		"hero_lyra": return Strike.THUNDER if skill else Strike.STAR
		"hero_mia": return Strike.HEAL if skill else Strike.LIGHT
		"enemy_mine_captain", "boss_kain": return Strike.CAPTAIN
		"enemy_mine_axe": return Strike.AXE
		"enemy_mine_shield", "enemy_iron_heavy": return Strike.SHIELD
		"enemy_mine_bow", "enemy_astral_crossbow": return Strike.BOLT
		"enemy_mine_seer", "enemy_spy_mage", "enemy_crystal_fiend": return Strike.HEX
		"enemy_lava_slime": return Strike.FIRE
	return Strike.BLADE

static func is_arrow(kind: Strike) -> bool:
	return kind in [Strike.BOLT, Strike.FROST]

static func has_flight(kind: Strike) -> bool:
	return is_arrow(kind) or kind in [Strike.SHARD, Strike.HEX, Strike.STAR, Strike.LIGHT, Strike.FIRE]

func windup(origin: Vector3, kind: Strike, duration: float) -> void:
	var tint: Color = TINT[kind]
	if kind in [Strike.SHARD, Strike.HEX, Strike.STAR, Strike.LIGHT, Strike.THUNDER, Strike.HEAL]:
		_spawn_3d_rune_circle(origin, tint, 1.58, duration + 0.18, 49.0)
		_flash(origin, tint, 1.7, 2.0)
	elif kind in [Strike.HAMMER, Strike.SHIELD, Strike.CAPTAIN]:
		_spawn_3d_shockwave_ring(origin, tint, 0.18, 0.69, duration)

func fire(source: Vector3, feet: Vector3, kind: Strike) -> void:
	var tint: Color = TINT[kind]
	var magic := not is_arrow(kind)
	var dest := feet + Vector3.UP * 0.82
	var travel := maxf(0.01, source.distance_to(dest))
	var duration := clampf(travel * (0.063 if magic else 0.048), 0.15, 0.34)
	var lift := clampf(travel * (0.21 if magic else 0.082), 0.08, 1.16)
	var mat := ShaderMaterial.new()
	mat.shader = TRAIL
	mat.set_shader_parameter("displacement", dest - source)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("lift", lift)
	mat.set_shader_parameter("span", clampf(1.92 / travel, 0.32, 0.88))
	mat.set_shader_parameter("width", 0.23 if magic else 0.112)
	mat.set_shader_parameter("magic", magic)
	var strip := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.subdivide_width = 36
	strip.mesh = mesh
	strip.material_override = mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.custom_aabb = AABB(Vector3.ZERO, dest - source).abs().grow(lift + 0.35)
	strip.name = "MineTrail"
	add_child(strip)
	strip.global_position = source
	var glint := Sprite3D.new()
	glint.texture = _spark_tex
	glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glint.pixel_size = 0.055 if magic else 0.032
	glint.modulate = tint * 1.9
	glint.modulate.a = 1.0
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.add_child(glint)
	var flight := strip.create_tween()
	flight.tween_method(func(t: float) -> void:
		mat.set_shader_parameter("travel", t)
		glint.position = (dest - source) * t + Vector3.UP * (4.0 * lift * t * (1.0 - t))
	, 0.0, 1.0, duration)
	await flight.finished
	glint.hide()
	var decay := strip.create_tween()
	decay.tween_method(func(t: float) -> void: mat.set_shader_parameter("fade", t), 1.0, 0.0, 0.11)
	decay.tween_callback(strip.queue_free)

func contact(origin: Vector3, feet: Vector3, kind: Strike, skill: bool) -> void:
	var tint: Color = TINT[kind]
	var dir := origin.direction_to(feet)
	var center := feet + Vector3.UP * 0.82
	var bearing := rad_to_deg(atan2(dir.x, dir.z))
	match kind:
		Strike.THUNDER:
			play_azure_thunder(origin, feet)
			return
		Strike.HEAL:
			play_starlight_heal(feet)
			return
		Strike.HAMMER, Strike.SHIELD:
			var radius := 1.58 if skill else 0.94
			_spawn_3d_shockwave_ring(feet, tint, 0.16, radius, 0.32)
			_spawn_debris(feet, Color("67595a"), tint, 13 if skill else 6)
			if kind == Strike.HAMMER:
				_spawn_ground_crack(feet, tint, radius * 1.35, 0.85)
		Strike.AXE, Strike.BLADE, Strike.CAPTAIN:
			var tilt := -56.0 if kind == Strike.AXE else 19.0
			var size := 2.74 if skill or kind == Strike.CAPTAIN else 2.10
			_spawn_3d_slash_arc(center - dir * 0.25, tint, Color("fff3d4"), size, Vector3(tilt, bearing, -23.0), 0.23)
			if skill:
				_play_strip(SHATTER_SLASH, center, 2.56)
		Strike.SHARD, Strike.STAR, Strike.HEX, Strike.FIRE, Strike.LIGHT:
			_spawn_3d_shockwave_ring(feet, tint, 0.18, 0.88, 0.28)
			if kind == Strike.HEX:
				_spawn_3d_lightning_bolt(center + Vector3(0.39, 0.61, 0.08), feet, tint, 0.065, 0.19, false)
	_flash(feet, tint, 2.8 if skill else 1.85, 2.45)
	_sparks(center, dir, tint, 14 if skill else 9)

func furnace_cross(center: Vector3) -> void:
	# The floor marks draw the hit area. Leave the actors and numbers visible.
	_ensure_procedural_textures()
	var pivot := center + Vector3.UP * 0.88
	_spawn_3d_slash_arc(pivot, Color("fa244f"), Color("ffcea6"), 3.70, Vector3(17, 6, -41), 0.28)
	_spawn_3d_slash_arc(pivot, Color("c02fbb"), Color("ff99ba"), 3.45, Vector3(-16, -12, 43), 0.37)
	_spawn_3d_light_pillar(center, Color("ef2155"), 0.23, 3.9, 0.34)
	_spawn_ground_crack(center, Color("e63458"), 1.55, 1.1)
	_spawn_debris(center, Color("473145"), Color("ff7158"), 22)
	_flash(center, Color("ff375e"), 4.2, 3.35)

func seal_break(point: Vector3) -> void:
	_spawn_3d_shockwave_ring(point,Color("74e7da"),0.28,1.48,0.33)
	_sparks(point, Vector3.UP, Color("ffcca3"), 17)

func cross_flare(feet: Vector3, direction: Vector3) -> void:
	var forward := Vector3(direction.x,0,direction.z).normalized()
	for side in [-1,1]:
		var edge: Vector3 = feet + forward * 0.4 + Vector3.UP.cross(forward) * side * 0.17
		_spawn_3d_light_pillar(edge,Color("ff6549"),0.085,1.24,0.26)
	_sparks(feet + Vector3.UP*0.29,forward,Color("ffb85b"),8)

func landing(feet: Vector3) -> void:
	_spawn_3d_shockwave_ring(feet, Color("ffb966"), 0.14, 1.10, 0.28)
	_spawn_debris(feet, Color("847069"), Color("ffaf57"), 9)

func defeat(feet: Vector3) -> void:
	_spawn_rising_aura_particles(feet, Color("ffad62"), Color("fff4c0"), 15, 0.48)

func critical_burst(feet: Vector3) -> void:
	play_crit_burst(feet)
	_sparks(feet + Vector3.UP * 0.92, Vector3.UP, Color("fff092"), 14)

func _sparks(center: Vector3, direction: Vector3, tint: Color, count: int) -> void:
	# Thin slivers scatter mostly along the incoming blow, in a plane facing
	# the current camera so that front-to-back attacks still have a silhouette.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var axes := camera.global_basis
	var spread := Node3D.new()
	add_child(spread)
	spread.global_transform = Transform3D(axes, center + axes.z * 0.45)
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.049, 0.28, 0.032)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(tint.r * 2.2, tint.g * 2.2, tint.b * 2.2)
	mesh.material = mat
	var scatter := spread.create_tween().set_parallel()
	for i in count:
		var theta := i * 2.4
		var offset := Vector3(cos(theta), sin(theta), 0) + Vector3.RIGHT * axes.x.dot(direction) * 0.47
		var chip := MeshInstance3D.new()
		chip.mesh = mesh
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chip.rotation.z = atan2(-offset.x, offset.y)
		chip.position = offset * 0.11
		spread.add_child(chip)
		var life := 0.19 + (i % 4) * 0.033
		scatter.tween_property(chip, "position", offset * (0.58 + 0.12 * (i % 5)), life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		scatter.tween_property(chip, "scale", Vector3.ONE * 0.02, life)
	scatter.chain().tween_callback(spread.queue_free)
