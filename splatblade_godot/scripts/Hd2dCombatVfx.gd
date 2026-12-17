extends Node3D
class_name Hd2dCombatVfx

const FRAME_SIZE: int = 128
const FRAME_SECONDS: float = 1.0 / 18.0
const GROUND_OFFSET_PX: float = 36.0
const BASIC_SLASH: Texture2D = preload("res://assets/vfx/vfx_basic_slash.png")
const SHATTER_SLASH: Texture2D = preload("res://assets/vfx/vfx_shatter_slash.png")
const AZURE_THUNDER: Texture2D = preload("res://assets/vfx/vfx_azure_thunder.png")
const STARLIGHT_HEAL: Texture2D = preload("res://assets/vfx/vfx_starlight_heal.png")
const HIT_IMPACT: Texture2D = preload("res://assets/vfx/vfx_hit_impact.png")
const CRACK_SHADER: Shader = preload("res://shaders/hd2d_ground_crack.gdshader")
const BOLT_SHADER: Shader = preload("res://shaders/hd2d_lightning_bolt.gdshader")
const RING_SHADER: Shader = preload("res://shaders/hd2d_shockwave_ring.gdshader")

var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}
var _rune_tex: Texture2D
var _crescent_tex: Texture2D
var _pillar_fade_tex: Texture2D
var _spark_tex: Texture2D
var _screen_flash_rect: ColorRect

func _ready() -> void:
	for sheet: Texture2D in [BASIC_SLASH, SHATTER_SLASH, AZURE_THUNDER, STARLIGHT_HEAL, HIT_IMPACT]:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_texture = sheet
		material.albedo_color = Color(1.24, 1.24, 1.24, 1.0)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.render_priority = 2
		_materials[sheet] = material
	_ensure_procedural_textures()
	# Pre-compile all VFX shaders & GPUParticles3D pipelines at boot to prevent first-swing frame hitch!
	call_deferred("_warmup_gpu_pipelines")

func _ensure_procedural_textures() -> void:
	if _rune_tex == null:
		_rune_tex = _build_rune_ring_tex()
	if _crescent_tex == null:
		_crescent_tex = _build_crescent_slash_tex()
	if _pillar_fade_tex == null:
		_pillar_fade_tex = _build_pillar_fade_tex()
	if _spark_tex == null:
		_spark_tex = _build_spark_tex()

func _build_rune_ring_tex() -> Texture2D:
	# 128x128 crisp concentric astral magic circle (outer ring, inner geometric star, ticks)
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = float(sz - 1) * 0.5
	for py: int in range(sz):
		for px: int in range(sz):
			var dx: float = (float(px) - c) / c
			var dy: float = (float(py) - c) / c
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 0.99:
				continue
			var ang: float = atan2(dy, dx)
			var a: float = 0.0
			# Outer sharp ring + soft glow
			a = maxf(a, clampf(1.0 - absf(r - 0.90) / 0.045, 0.0, 1.0))
			a = maxf(a, clampf(1.0 - absf(r - 0.78) / 0.025, 0.0, 1.0) * 0.85)
			# Inner ring
			a = maxf(a, clampf(1.0 - absf(r - 0.44) / 0.030, 0.0, 1.0) * 0.78)
			# 12 radial rune ticks between r=0.78 and r=0.90
			if r >= 0.77 and r <= 0.91:
				var tick: float = absf(sin(ang * 12.0))
				if tick > 0.92:
					a = maxf(a, 0.95)
			# 6-pointed star / hexagram lines inside r=0.78
			if r <= 0.78:
				var s1: float = absf(cos(ang * 3.0) * r - 0.36)
				var s2: float = absf(sin(ang * 3.0) * r - 0.36)
				if s1 < 0.026 or s2 < 0.026:
					a = maxf(a, 0.72)
			# Soft radial core bloom
			a = maxf(a, pow(maxf(0.0, 1.0 - r / 0.50), 2.4) * 0.34)
			if a > 0.01:
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _build_crescent_slash_tex() -> Texture2D:
	# 128x128 razor-sharp sweeping 3D crescent blade arc
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = float(sz - 1) * 0.5
	for py: int in range(sz):
		for px: int in range(sz):
			var dx: float = (float(px) - c) / c
			var dy: float = (float(py) - c) / c
			var r_out: float = sqrt(dx * dx + dy * dy)
			var r_in: float = sqrt((dx + 0.24) * (dx + 0.24) + dy * dy)
			if r_out <= 0.96 and r_in >= 0.72 and dx > -0.35:
				var edge_out: float = clampf((0.96 - r_out) / 0.08, 0.0, 1.0)
				var edge_in: float = clampf((r_in - 0.72) / 0.16, 0.0, 1.0)
				var tip_fade: float = clampf((dx + 0.35) / 0.45, 0.0, 1.0)
				var alpha: float = pow(edge_out * edge_in * tip_fade, 0.75)
				var hot: float = clampf(pow(edge_out * edge_in, 0.5) * 1.2, 0.0, 1.0)
				img.set_pixel(px, py, Color(1.0, 0.96 + 0.04 * hot, 0.88 + 0.12 * hot, clampf(alpha, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _build_pillar_fade_tex() -> Texture2D:
	# Vertical alpha gradient fading smoothly at top and base, with subtle vertical energy streaks
	var img: Image = Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for py: int in range(64):
		var fy: float = float(py) / 63.0
		var v_fade: float = sin(fy * PI) * pow(fy, 0.55)
		for px: int in range(32):
			var fx: float = float(px) / 31.0
			var streak: float = 0.68 + 0.32 * sin(fx * TAU * 4.0)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, clampf(v_fade * streak, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _build_spark_tex() -> Texture2D:
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for py: int in range(16):
		for px: int in range(16):
			var d: float = absf(float(px) - 7.5) + absf(float(py) - 7.5)
			var a: float = clampf(pow(maxf(0.0, 1.0 - d / 7.5), 1.5), 0.0, 1.0)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)

func _warmup_gpu_pipelines() -> void:
	var warmup_root: Node3D = Node3D.new()
	warmup_root.position = Vector3(0.0, -40.0, 0.0)
	add_child(warmup_root)

	# 1. Warmup crack shader
	var crack: MeshInstance3D = MeshInstance3D.new()
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(0.1, 0.1)
	crack.mesh = quad
	var cmat: ShaderMaterial = ShaderMaterial.new()
	cmat.shader = CRACK_SHADER
	crack.material_override = cmat
	warmup_root.add_child(crack)

	# 2. Warmup GPUParticles3D compute pipeline
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = 2
	p.one_shot = true
	p.lifetime = 0.05
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	p.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = dmat
	p.draw_pass_1 = q
	warmup_root.add_child(p)
	p.emitting = true

	# 3. Warmup VFX Sprite3D materials
	for sheet: Texture2D in [BASIC_SLASH, SHATTER_SLASH, HIT_IMPACT]:
		var sp: Sprite3D = Sprite3D.new()
		sp.texture = sheet
		sp.hframes = 8
		sp.pixel_size = 0.001
		sp.material_override = _materials[sheet]
		warmup_root.add_child(sp)

	# 4. Warmup Label3D MSDF glyph rasterizer & OmniLight3D shader cluster (avoids first-hit hitch)
	var lbl: Label3D = Label3D.new()
	lbl.text = "-18!+30"
	lbl.font_size = 58
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.scale = Vector3(0.01, 0.01, 0.01)
	warmup_root.add_child(lbl)

	var light: OmniLight3D = OmniLight3D.new()
	light.light_energy = 0.05
	light.omni_range = 1.0
	warmup_root.add_child(light)

	# 5. Warmup the lightning ribbon and the shockwave ring (both are shader meshes)
	warmup_root.add_child(_bolt_instance(Vector3(0.3, -35.5, 0.0), Vector3(0.0, -39.5, 0.0), 0.3, Color(0.4, 0.86, 1.0), 1))
	warmup_root.add_child(_ring_instance(0.2))

	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(warmup_root):
		warmup_root.queue_free()

# ==============================================================================
#  ULTIMATE BEAT-1 CHARGE AURA & AFTERIMAGE HELPERS
# ==============================================================================

func play_ult_charge_aura(caster_pos: Vector3, primary_col: Color, accent_col: Color, duration: float = 0.72, ground_only: bool = false) -> void:
	_ensure_procedural_textures()
	if ground_only:
		_spawn_3d_rune_circle(caster_pos, primary_col, 1.85, duration + 0.12, 100.0)
		_spawn_3d_shockwave_ring(caster_pos, accent_col, 1.65, 0.55, duration * 0.72, 0.08)
		_spawn_rising_aura_particles(caster_pos, primary_col, accent_col, 10, duration)
		return
	# 1. Rotating 3D astral rune circle beneath caster
	_spawn_3d_rune_circle(caster_pos, primary_col, 2.75, duration + 0.25, 220.0)
	# 2. Vertical rising aura shroud cylinder
	_spawn_3d_light_pillar(caster_pos, primary_col, 0.72, 4.4, duration + 0.12)
	# 3. Contracting-then-expanding energy ring
	_spawn_3d_shockwave_ring(caster_pos, accent_col, 2.2, 0.45, duration * 0.65, 0.18)
	# 4. Ascending starlight embers
	_spawn_rising_aura_particles(caster_pos, primary_col, accent_col, 28, duration)
	# 5. Dynamic swelling OmniLight3D
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = primary_col
	light.light_energy = 0.4
	light.omni_range = 5.5
	add_child(light)
	light.global_position = caster_pos + Vector3.UP * 1.1
	var ltw: Tween = light.create_tween()
	ltw.tween_property(light, "light_energy", 6.8, duration * 0.75).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	ltw.tween_property(light, "light_energy", 0.0, 0.25)
	ltw.tween_callback(light.queue_free)

func spawn_afterimage(sprite_node: Sprite3D, world_pos: Vector3, tint: Color, duration: float = 0.30) -> void:
	if sprite_node == null or sprite_node.texture == null:
		return
	var ghost: Sprite3D = Sprite3D.new()
	ghost.texture = sprite_node.texture
	ghost.hframes = sprite_node.hframes
	ghost.vframes = sprite_node.vframes
	ghost.frame = sprite_node.frame
	ghost.flip_h = sprite_node.flip_h
	ghost.pixel_size = sprite_node.pixel_size
	ghost.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ghost.shaded = false
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.modulate = Color(tint.r, tint.g, tint.b, 0.19 if GameState.low_flash else 0.47)
	add_child(ghost)
	ghost.global_position = world_pos + Vector3(0.0, sprite_node.position.y, 0.0)
	var tw: Tween = ghost.create_tween().set_parallel(true)
	tw.tween_property(ghost, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", Vector3(1.12, 1.06, 1.12), duration)
	tw.chain().tween_callback(ghost.queue_free)

# ==============================================================================
#  REGULAR SKILLS & BASIC ATTACKS (UPGRADED WITH 3D VOLUME)
# ==============================================================================

func play_basic_slash(target_pos: Vector3) -> void:
	_play_strip(BASIC_SLASH, target_pos + Vector3.UP * 0.92, 2.6)
	_flash(target_pos, Color("#ffe3a4"), 3.2, 3.6)

func play_shatter_slash(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 0.98, 3.6)
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 0.95, Color(1.0, 0.72, 0.24), Color(1.0, 0.96, 0.78), 2.5, Vector3(16.0, 0.0, -28.0), 0.28)
	_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.74, 0.28), 0.35, 2.45, 0.36, 0.14)
	_spawn_ground_crack(target_pos, Color(1.0, 0.56, 0.16), 2.65, 2.4)
	_spawn_debris(target_pos, Color(0.52, 0.44, 0.36), Color(1.0, 0.72, 0.28), 20)
	_flash(target_pos, Color("#ffbe61"), 7.8, 5.4)

func play_azure_thunder(caster_pos: Vector3, target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	var azure: Color = Color(0.40, 0.86, 1.0)
	var strike: Vector3 = target_pos + Vector3.UP * 0.12
	# Keep the bright core narrower than the victim. Two fine branches
	# split from the same point above the head and meet the floor beside it.
	var fork := target_pos + Vector3.UP*2.68
	_spawn_3d_lightning_bolt(target_pos + Vector3(1.1, 9.6, -.32),fork,Color("9588ff"),.078,.32,false)
	_spawn_3d_lightning_bolt(fork,strike,azure,.076,.37)
	var side := caster_pos.direction_to(target_pos).cross(Vector3.UP).normalized()
	for sign_x: float in [-1.,1.]:
		_spawn_3d_lightning_bolt(fork,strike+side*.38+Vector3.RIGHT*(sign_x*.87),Color("968bff"),.025,.25,false)
	# 2. Current crawling away from the impact point.
	for i: int in 3:
		var azimuth: float = randf_range(0.0, TAU)
		var reach: float = randf_range(0.9, 1.5)
		_spawn_3d_lightning_bolt(strike, strike + Vector3(cos(azimuth) * reach, 0.05, sin(azimuth) * reach), Color(0.62, 0.93, 1.0), 0.036, 0.26, false)
	# 3. Shock ring, fissure and sparks.
	_spawn_3d_shockwave_ring(target_pos, Color(0.36, 0.66, 1.0), .30, 1.84, .38)
	_spawn_ground_crack(target_pos, Color(0.45, 0.86, 1.0), 2.26, .91)
	_spawn_debris(target_pos, Color(0.32, 0.36, 0.48), Color(0.62, 0.93, 1.0), 14)
	_flash(caster_pos, Color("#78c8ff"), .82, 2.4)

func play_starlight_heal(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_rune_circle(target_pos, Color(0.44, 1.0, 0.72), 1.95, 0.82, -160.0)
	_spawn_3d_light_pillar(target_pos, Color(0.54, 1.0, 0.78), 0.52, 3.6, 0.62)
	_play_strip(STARLIGHT_HEAL, target_pos + Vector3.UP * 0.10, 2.95, GROUND_OFFSET_PX)
	_flash(target_pos, Color("#8bffbf"), 4.2, 3.8)

func play_hit_impact(target_pos: Vector3) -> void:
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 0.90, 2.4)
	_flash(target_pos, Color("#fff0c3"), 0.95, 1.8)

func play_crit_burst(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_shockwave_ring(target_pos + Vector3.UP * 0.08, Color(1.0, 0.90, 0.42), 0.24, 2.35, 0.30, 0.12)
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 0.96, Color(1.0, 0.86, 0.38), Color(1.0, 0.99, 0.88), 2.35, Vector3(14.0, 22.0, -32.0), 0.22)
	_spawn_debris(target_pos, Color(0.86, 0.72, 0.44), Color(1.0, 0.94, 0.62), 14)
	_flash(target_pos, Color("#ffe88a"), 4.6, 4.2)

func play_hammer_smash(target_pos: Vector3, heavy: bool = false) -> void:
	_ensure_procedural_textures()
	var radius: float = 2.25 if heavy else 1.55
	_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.62, 0.22), 0.22, radius, 0.34, 0.16)
	_spawn_ground_crack(target_pos, Color(1.0, 0.54, 0.18), radius * 1.18, 1.4 if heavy else 0.9)
	_spawn_debris(target_pos, Color(0.46, 0.38, 0.34), Color(1.0, 0.72, 0.30), 18 if heavy else 10)
	_flash(target_pos, Color("#ffaa48"), 5.6 if heavy else 3.4, 4.6 if heavy else 3.2)

func play_holy_arc(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 0.95, Color(1.0, 0.88, 0.46), Color(1.0, 0.98, 0.86), 2.15, Vector3(-18.0, 12.0, 24.0), 0.24)
	_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.90, 0.56), 0.20, 1.38, 0.28, 0.10)
	_flash(target_pos, Color("#ffec9e"), 3.2, 3.0)

func play_star_bolt(caster_pos: Vector3, target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_rune_circle(caster_pos, Color(0.48, 0.86, 1.0), 1.25, 0.34, 65.0)
	_spawn_3d_lightning_bolt(caster_pos + Vector3.UP * 1.15, target_pos + Vector3.UP * 0.85, Color(0.46, 0.86, 1.0), 0.055, 0.22, false)
	_spawn_3d_shockwave_ring(target_pos, Color(0.56, 0.90, 1.0), 0.18, 1.35, 0.26, 0.10)
	_flash(target_pos, Color("#8ce0ff"), 3.0, 3.0)

# ==============================================================================
#  ULTIMATE SIGNATURE 3D CHOREOGRAPHY
# ==============================================================================

func play_ultimate_ash(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	# 1. Colossal diagonal 3D Meteor Star-Beam plunging from the heavens
	_spawn_3d_meteor_beam(target_pos + Vector3(3.4, 9.5, -1.6), target_pos + Vector3.UP * 0.12, Color(1.0, 0.76, 0.24), 0.42)
	# 2. Towering golden star-eruption pillar at impact point
	_spawn_3d_light_pillar(target_pos, Color(1.0, 0.80, 0.30), 1.15, 7.6, 0.72)
	# 3. Intersecting 3D Golden X-Slash crescent blades
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 1.15, Color(1.0, 0.78, 0.26), Color(1.0, 0.98, 0.84), 4.4, Vector3(18.0, 12.0, -34.0), 0.36)
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 1.15, Color(1.0, 0.56, 0.18), Color(1.0, 0.94, 0.72), 4.1, Vector3(-14.0, -14.0, 38.0), 0.40)
	# 4. Double expanding 3D shockwave rings + rune crater
	_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.84, 0.34), 0.45, 4.6, 0.48, 0.22)
	_spawn_3d_rune_circle(target_pos, Color(1.0, 0.74, 0.24), 3.6, 0.95, 140.0)
	# 5. Classic HD-2D sprite strips + molten fissure + debris
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 1.15, 4.9)
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 1.00, 3.9)
	_spawn_ground_crack(target_pos, Color(1.0, 0.65, 0.18), 4.2, 3.8)
	_spawn_debris(target_pos, Color(0.56, 0.44, 0.34), Color(1.0, 0.86, 0.36), 44)
	_flash(target_pos, Color("#ffd166"), 14.0, 10.0)

	# Secondary aftershock wave + horizontal finisher crescent
	var tw: Tween = create_tween()
	tw.tween_interval(0.14)
	tw.tween_callback(func() -> void:
		_spawn_3d_slash_arc(target_pos + Vector3.UP * 1.05, Color(1.0, 0.90, 0.42), Color(1.0, 1.0, 0.92), 4.8, Vector3(72.0, 0.0, 0.0), 0.34)
		_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.58, 0.16), 0.60, 5.4, 0.52, 0.18)
		_play_strip(SHATTER_SLASH, target_pos + Vector3(0.35, 1.15, 0.0), 4.4)
		_flash(target_pos, Color("#fff2b2"), 10.5, 8.5)
	)

func play_ultimate_lyra(caster_pos: Vector3, targets: Array[Vector3]) -> void:
	begin_lyra_ultimate(caster_pos, targets)
	for index in targets.size():
		var tween := create_tween()
		tween.tween_callback(play_lyra_ultimate_strike.bind(targets[index])).set_delay(index * 0.11)

func begin_lyra_ultimate(caster_pos: Vector3, targets: Array[Vector3]) -> void:
	_ensure_procedural_textures()
	_flash(caster_pos, Color("#78c8ff"), 5.5, 5.5)
	_spawn_3d_light_pillar(caster_pos, Color(0.40, 0.86, 1.0), 0.62, 8.5, 0.55)

	# Compute center of enemy formation to summon a giant overhead Celestial Thunder Sigil
	var center: Vector3 = caster_pos
	if not targets.is_empty():
		center = Vector3.ZERO
		for p: Vector3 in targets:
			center += p
		center /= float(targets.size())
	var sky_sigil_pos: Vector3 = Vector3(center.x, 7.2, center.z)
	_spawn_3d_rune_circle(sky_sigil_pos, Color(0.45, 0.92, 1.0), 6.2, 1.35, -180.0)

func play_lyra_ultimate_strike(pos: Vector3) -> void:
	# Two jagged bolts from the overhead sky sigil down onto each enemy, then the eruption.
	var bolt_top: Vector3 = Vector3(pos.x + randf_range(-0.6, 0.6), 7.2, pos.z + randf_range(-0.4, 0.4))
	_spawn_3d_lightning_bolt(bolt_top, pos + Vector3.UP * 0.12, Color(0.46, 0.92, 1.0), 0.19, 0.46)
	_spawn_3d_lightning_bolt(bolt_top + Vector3(0.45, 0.0, 0.25), pos + Vector3.UP * 0.15, Color(0.90, 0.98, 1.0), 0.075, 0.34, false)
	_spawn_3d_light_pillar(pos, Color(0.38, 0.86, 1.0), 0.78, 7.4, 0.46)
	_spawn_3d_shockwave_ring(pos, Color(0.50, 0.94, 1.0), 0.35, 3.4, 0.44)
	_spawn_ground_crack(pos, Color(0.45, 0.88, 1.0), 3.6, 3.4)
	_spawn_debris(pos, Color(0.30, 0.36, 0.50), Color(0.62, 0.94, 1.0), 30)
	_flash(pos + Vector3(0.0, 3.6, 0.0), Color("#9fd8ff"), 0.9, 6.5)
	_flash(pos, Color("#c9ecff"), 3.0, 4.2)
	_screen_flash(Color(0.62, 0.84, 1.0), 0.07, 0.22)

func play_ultimate_mia(allies: Array[Vector3]) -> void:
	for index in allies.size():
		var tween := create_tween()
		tween.tween_callback(play_mia_ultimate_blessing.bind(allies[index])).set_delay(index * 0.09)

func play_bridge_lyra_release(caster_pos: Vector3) -> void:
	_flash(caster_pos, Color("#88becc"), 0.65, 1.35)

func play_bridge_lyra_strike(feet: Vector3) -> void:
	var start := feet + Vector3(randf_range(-0.30, 0.30), 2.85, -0.18)
	var end := feet + Vector3.UP * 0.16
	_spawn_3d_lightning_bolt(start, end, Color("#9ed7ed"), 0.044, 0.19)
	_spawn_3d_shockwave_ring(feet, Color("#73bbcb"), 0.12, 0.65, 0.24, 0.06)
	_flash(feet, Color("#9acbe3"), 0.85, 1.55)

func play_mine_thunder_strike(feet: Vector3) -> void:
	# Keep the flash local to each platform so adjacent targets remain readable.
	var source := feet + Vector3(0.48, 5.1, -0.52)
	_spawn_3d_lightning_bolt(source, feet + Vector3.UP * 0.16, Color("9ae7ff"), 0.105, 0.32, false)
	_spawn_3d_shockwave_ring(feet, Color("3688bf"), 0.12, 0.85, 0.30, 0.09)
	_spawn_ground_crack(feet, Color("82cdff"), 1.30, 0.62)
	_flash(feet + Vector3.UP * 0.76, Color("91eaff"), 2.9, 2.7)

func play_bridge_mia_blessing(feet: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_rune_circle(feet, Color("#acd8b0"), 1.56, 0.68, 52.0)
	_spawn_rising_aura_particles(feet, Color("#77b9a0"), Color("#e2cd99"), 5, 0.54)
	_flash(feet, Color("#b4d9b7"), 0.54, 1.22)

func play_mia_ultimate_blessing(pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_rune_circle(pos, Color(0.52, 1.0, 0.76), 2.85, 1.25, 120.0)
	_spawn_3d_rune_circle(pos + Vector3.UP * 0.04, Color(1.0, 0.90, 0.52), 2.05, 1.15, -180.0)
	_spawn_3d_light_pillar(pos, Color(0.64, 1.0, 0.82), 0.88, 6.8, 0.95)
	_spawn_3d_shockwave_ring(pos, Color(1.0, 0.92, 0.56), 0.40, 3.2, 0.55, 0.16)
	_spawn_rising_aura_particles(pos, Color(0.54, 1.0, 0.78), Color(1.0, 0.94, 0.60), 24, 0.85)
	_play_strip(STARLIGHT_HEAL, pos + Vector3.UP * 0.12, 4.0, GROUND_OFFSET_PX)
	_flash(pos, Color("#98ffca"), 7.8, 6.5)

func play_ultimate_baldo(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 1.0, Color(1.0, 0.40, 0.12), Color(1.0, 0.88, 0.52), 4.5, Vector3(22.0, 0.0, -24.0), 0.36)
	_spawn_3d_shockwave_ring(target_pos, Color("da571d"), 0.42, 3.12, 0.48)
	_spawn_3d_light_pillar(target_pos, Color("ff7929"), 0.36, 2.85, 0.34)
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 0.82, 3.1)
	_spawn_ground_crack(target_pos, Color(1.0, 0.36, 0.08), 4.2, 3.6)
	_spawn_debris(target_pos, Color(0.42, 0.30, 0.24), Color(1.0, 0.54, 0.14), 38)
	_flash(target_pos, Color("#ff6b24"), 4.5, 5.0)

func play_boss_cleave(target_pos: Vector3) -> void:
	# A short double cut on the contact plane. Leave the victim and damage readable.
	var stroke := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.8, 2.85)
	stroke.mesh = quad
	stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/kain_judgment.gdshader")
	ink.render_priority = 4
	ink.set_shader_parameter("strength", 0.53 if GameState.low_flash else 0.9)
	stroke.material_override = ink
	add_child(stroke)
	stroke.global_position = target_pos + Vector3.UP * 0.91
	var tw := stroke.create_tween()
	tw.tween_method(func(t: float) -> void: ink.set_shader_parameter("phase",t), 0.0, 1.0, 0.37)
	tw.tween_callback(stroke.queue_free)
	_spawn_3d_shockwave_ring(target_pos, Color("e13351"), 0.34, 1.72, 0.32)
	_spawn_ground_crack(target_pos, Color("be283f"), 1.85, 1.1)
	_spawn_debris(target_pos, Color("482335"), Color("ff9060"), 12)
	_flash(target_pos, Color("ff3858"), 3.2, 3.5)

func play_frost_arrow(caster_pos: Vector3, target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_shockwave_ring(target_pos, Color(0.55, 0.92, 1.0), 0.30, 2.4, 0.35, 0.14)
	_play_strip(AZURE_THUNDER, target_pos + Vector3.UP * 0.15, 3.2, GROUND_OFFSET_PX)
	_spawn_ground_crack(target_pos, Color(0.55, 0.92, 1.0), 2.4, 2.2)
	_spawn_debris(target_pos, Color(0.75, 0.92, 1.0), Color(0.45, 0.86, 1.0), 20)
	_flash(caster_pos, Color("#8ce4ff"), 2.0, 2.4)
	_flash(target_pos, Color("#b8f0ff"), 7.8, 5.0)

func play_star_breath(mouth: Vector3, feet: Vector3, intense := false) -> void:
	_ensure_procedural_textures()
	var tint := Color("ffa358") if intense else Color("61dcff")
	var end := feet + Vector3.UP * .5
	_spawn_3d_lightning_bolt(mouth,end,tint,.115,.32)
	_spawn_3d_shockwave_ring(feet,tint,.22,2.1,.35,.09)
	_spawn_debris(feet,tint,Color("fff6c8"),12)
	_flash(mouth,tint,2.25,2.2)

func play_dragon_summon(center_pos: Vector3, enemy_positions: Array[Vector3], ally_positions: Array[Vector3], hit: Callable, beacon := "") -> void:
	_ensure_procedural_textures()
	var dragon: AstralDragon3D = AstralDragon3D.new()
	dragon.dragon_scale = .84
	dragon.facing = -.67
	dragon.hover_height = 0.0
	add_child(dragon)
	var sky_start: Vector3 = center_pos + Vector3(-5.0, 12.5, -7.5)
	var sky_hover: Vector3 = center_pos + Vector3(.6, 2.68, -.96)
	var sky_exit: Vector3 = center_pos + Vector3(6.0, 13.5, -8.5)
	dragon.global_position = sky_start
	dragon.play_roar(1.3)

	var dtw: Tween = dragon.create_tween()
	dtw.tween_property(dragon, "global_position", sky_hover, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	dtw.tween_interval(0.75)
	dtw.tween_property(dragon, "global_position", sky_exit, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dtw.tween_callback(dragon.queue_free)

	const Crossing := preload("res://scripts/RiftPactVfx.gd")
	var crossing: Crossing
	if beacon in ["flare","lantern"]:
		crossing=Crossing.new()
		add_child(crossing)
		crossing.play(dragon,enemy_positions,ally_positions,beacon=="flare")
	for i: int in range(enemy_positions.size()):
		var pos: Vector3 = enemy_positions[i]
		var tw: Tween = create_tween()
		tw.tween_interval(0.46 + float(i) * 0.10)
		tw.tween_callback(func() -> void:
			hit.call(i)
			if crossing:
				crossing.impact(i)
				var tint:=Color("ff872e") if beacon=="flare" else Color("63f3ee")
				_spawn_3d_shockwave_ring(pos,tint,.24,2.21,.37)
				_spawn_debris(pos,Color("3b3852"),tint,7 if GameState.low_flash else 17)
				_flash(pos,tint,4.,4.1)
				return
			_spawn_3d_lightning_bolt(dragon.mouth_position(), pos + Vector3.UP * 0.15, Color(0.45, 0.92, 1.0), 0.18, 0.40)
			_spawn_3d_shockwave_ring(pos, Color(0.46, 0.92, 1.0), 0.40, 3.6, 0.45, 0.18)
			_play_strip(AZURE_THUNDER, pos + Vector3.UP * 0.15, 4.8, GROUND_OFFSET_PX)
			_play_strip(SHATTER_SLASH, pos + Vector3.UP * 1.1, 4.2)
			_spawn_ground_crack(pos, Color(0.42, 0.90, 1.0), 3.8, 3.6)
			_spawn_debris(pos, Color(0.36, 0.44, 0.62), Color(1.0, 0.88, 0.42), 30)
			_flash(pos, Color("#8ce8ff"), 12.5, 9.0)
		)

	for apos: Vector3 in ally_positions:
		var atw: Tween = create_tween()
		atw.tween_interval(0.46)
		atw.tween_callback(func() -> void:
			if crossing:
				if beacon=="flare": _spawn_3d_rune_circle(apos,Color("ffc671"),1.86,.72,70.)
				else: _flash(apos,Color("69eace"),2.8,2.74)
				return
			_spawn_3d_rune_circle(apos, Color(1.0, 0.88, 0.44), 2.4, 1.0, 140.0)
			_play_strip(STARLIGHT_HEAL, apos + Vector3.UP * 0.12, 3.8, GROUND_OFFSET_PX)
			_flash(apos, Color("#ffe070"), 7.0, 5.5)
		)

func play_checkpoint_restore(world_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_rune_circle(world_pos, Color(0.65, 0.96, 1.0), 3.0, 1.1, 130.0)
	_play_strip(STARLIGHT_HEAL, world_pos + Vector3.UP * 0.12, 4.2, GROUND_OFFSET_PX)
	_spawn_debris(world_pos, Color(0.65, 0.94, 1.0), Color(1.0, 0.92, 0.56), 24)
	_flash(world_pos, Color("#a8f0ff"), 8.5, 7.5)

# ==============================================================================
#  TRUE 3D VOLUMETRIC & SCULPTURAL VFX PRIMITIVES
# ==============================================================================

func _spawn_3d_rune_circle(feet: Vector3, col: Color, size_m: float, duration: float, spin_deg: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _rune_tex
	mat.albedo_color = Color(col.r, col.g, col.b, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 1
	mi.material_override = mat
	add_child(mi)
	mi.global_position = Vector3(feet.x, feet.y + 0.065, feet.z)
	mi.scale = Vector3(0.25, 1.0, 0.25)

	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, minf(0.22, duration * 0.30)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.95, 0.14)
	tw.tween_property(mi, "rotation_degrees:y", spin_deg, duration)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.38).set_delay(duration * 0.62)
	tw.chain().tween_callback(mi.queue_free)

## A soft shock ring sweeping out over the floor: a hot leading edge with a glowing disc behind it.
func _spawn_3d_shockwave_ring(feet: Vector3, col: Color, start_r: float, end_r: float, duration: float, _height: float = 0.16) -> void:
	var mi: MeshInstance3D = _ring_instance(end_r)
	var mat: ShaderMaterial = mi.material_override as ShaderMaterial
	mat.set_shader_parameter(&"ring_color", Vector3(col.r, col.g, col.b))
	add_child(mi)
	mi.global_position = Vector3(feet.x, feet.y + 0.035, feet.z)

	var start: float = clampf(start_r / maxf(end_r, 0.001), 0.0, 0.95)
	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"ring_pos", v), start, 1.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"ring_width", v), 0.22, 0.06, duration)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"fill_gain", v), 0.16, 0.0, duration * 0.45)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"fade", v), 1.0, 0.0, duration * 0.7).set_delay(duration * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

func _ring_instance(radius: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(radius, radius) * 2.06
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = RING_SHADER
	mi.material_override = mat
	return mi

func _spawn_3d_slash_arc(center: Vector3, col: Color, core_col: Color, radius: float, rot_deg: Vector3, duration: float) -> void:
	var pivot: Node3D = Node3D.new()
	add_child(pivot)
	pivot.global_position = center
	pivot.rotation_degrees = rot_deg

	# Outer colored blade aura + inner hot core
	for layer: int in range(2):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var pm: PlaneMesh = PlaneMesh.new()
		var sz: float = radius * (1.0 if layer == 0 else 0.78)
		pm.size = Vector2(sz, sz)
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = _crescent_tex
		var c: Color = col if layer == 0 else core_col
		mat.albedo_color = Color(c.r, c.g, c.b, 0.96)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.render_priority = 3 + layer
		mi.material_override = mat
		mi.position.y = float(layer) * 0.03
		pivot.add_child(mi)
		var ftw: Tween = mi.create_tween()
		ftw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.65).set_delay(duration * 0.35)

	pivot.scale = Vector3(0.42, 0.42, 0.42)
	var start_y: float = rot_deg.y - 68.0
	var end_y: float = rot_deg.y + 74.0
	pivot.rotation_degrees.y = start_y
	var tw: Tween = pivot.create_tween().set_parallel(true)
	tw.tween_property(pivot, "rotation_degrees:y", end_y, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(pivot, "scale", Vector3(1.18, 1.18, 1.18), duration * 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(pivot.queue_free)

func _spawn_3d_light_pillar(feet: Vector3, col: Color, radius: float, height: float, duration: float) -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	root.global_position = feet

	for layer: int in range(2):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		var r_mul: float = 1.0 if layer == 0 else 0.46
		cyl.top_radius = radius * r_mul * 0.82
		cyl.bottom_radius = radius * r_mul
		cyl.height = height
		cyl.radial_segments = 20
		cyl.cap_top = false
		cyl.cap_bottom = false
		mi.mesh = cyl
		mi.position.y = height * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = _pillar_fade_tex
		var c: Color = col if layer == 0 else Color(1.0, 0.98, 0.92)
		mat.albedo_color = Color(c.r, c.g, c.b, 0.68 if layer == 0 else 0.82)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		root.add_child(mi)
		var ltw: Tween = mi.create_tween()
		ltw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.60).set_delay(duration * 0.40)

	root.scale = Vector3(0.35, 0.25, 0.35)
	var tw: Tween = root.create_tween().set_parallel(true)
	tw.tween_property(root, "scale", Vector3(1.15, 1.0, 1.15), minf(0.18, duration * 0.30)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector3(0.18, 1.15, 0.18), duration * 0.55).set_delay(duration * 0.45)
	tw.tween_property(root, "rotation_degrees:y", 180.0, duration)
	tw.chain().tween_callback(root.queue_free)

func _spawn_3d_meteor_beam(sky_start: Vector3, ground_end: Vector3, col: Color, duration: float) -> void:
	var vec: Vector3 = ground_end - sky_start
	var dist: float = vec.length()
	if dist < 0.1:
		return
	var beam_root: Node3D = Node3D.new()
	add_child(beam_root)
	beam_root.global_position = (sky_start + ground_end) * 0.5
	beam_root.look_at(ground_end, Vector3.UP)
	beam_root.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	for layer: int in range(2):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.52 if layer == 0 else 0.20
		cyl.bottom_radius = 0.24 if layer == 0 else 0.10
		cyl.height = dist
		cyl.radial_segments = 16
		cyl.cap_top = false
		cyl.cap_bottom = false
		mi.mesh = cyl
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var c: Color = col if layer == 0 else Color(1.0, 0.99, 0.92)
		mat.albedo_color = Color(c.r, c.g, c.b, 0.72 if layer == 0 else 0.95)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		beam_root.add_child(mi)
		var mtw: Tween = mi.create_tween()
		mtw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.68).set_delay(duration * 0.32)

	beam_root.scale = Vector3(1.4, 1.0, 1.4)
	var tw: Tween = beam_root.create_tween()
	tw.tween_property(beam_root, "scale", Vector3(0.08, 1.0, 0.08), duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(beam_root.queue_free)

## One lightning flash between two points: a white-hot core with a coloured halo, a few branches,
## and a re-strike flicker in a second shape. thickness is roughly the halo's half-width / 3.
func _spawn_3d_lightning_bolt(sky_pos: Vector3, ground_pos: Vector3, col: Color, thickness: float, duration: float, with_light: bool = true) -> void:
	var half_width: float = maxf(0.11, thickness * 3.1)
	var seed_value: int = randi()
	var root: Node3D = Node3D.new()
	add_child(root)
	var shown: MeshInstance3D = _bolt_instance(sky_pos, ground_pos, half_width, col, seed_value)
	if GameState.low_flash:
		# Keep the target and the path. No second shape, flicker gap or pulse light.
		root.name = "SteadyBolt"
		root.add_child(shown)
		var steady := root.create_tween()
		steady.tween_property(shown.material_override,"shader_parameter/energy",.52,duration*.20).from(.08)
		steady.tween_property(shown.material_override,"shader_parameter/energy",0.,duration*.80)
		steady.tween_callback(root.queue_free)
		return
	var restrike: MeshInstance3D = _bolt_instance(sky_pos, ground_pos, half_width * 0.86, col, seed_value + 7919)
	restrike.visible = false
	var mat: ShaderMaterial = shown.material_override as ShaderMaterial
	restrike.material_override = mat
	root.add_child(shown)
	root.add_child(restrike)

	# on / other shape / on / dark gap / on, then the afterglow runs out.
	var beat: float = duration / 0.40
	var tw: Tween = root.create_tween()
	tw.tween_interval(0.055 * beat)
	tw.tween_callback(func() -> void:
		shown.hide()
		restrike.show()
	)
	tw.tween_interval(0.055 * beat)
	tw.tween_callback(func() -> void:
		shown.show()
		restrike.hide()
	)
	tw.tween_interval(0.075 * beat)
	tw.tween_callback(shown.hide)
	tw.tween_interval(0.045 * beat)
	tw.tween_callback(shown.show)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"energy", v), 1.0, 0.0, 0.17 * beat).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)

	# Every extra omni light costs fill rate on the mobile renderer, so only the main bolt
	# carries one; floor arcs and the second shape of an ultimate share it.
	if not with_light:
		return
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = col.lightened(0.45)
	light.omni_range = 2.6 + half_width * 2.0
	add_child(light)
	light.global_position = ground_pos + Vector3.UP * 0.75
	var light_tw: Tween = light.create_tween()
	light_tw.tween_property(light, "light_energy", 2.3, 0.02)
	light_tw.tween_property(light, "light_energy", 0.8, 0.055 * beat)
	light_tw.tween_property(light, "light_energy", 1.9, 0.02)
	light_tw.tween_property(light, "light_energy", 0.0, duration * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	light_tw.tween_callback(light.queue_free)

func _bolt_instance(sky: Vector3, ground: Vector3, half_width: float, col: Color, seed_value: int) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _build_bolt_mesh(sky, ground, half_width, seed_value)
	# Vertices are in world space so the ribbon shader can face the camera on its own.
	mi.top_level = true
	mi.custom_aabb = AABB(sky.min(ground) - Vector3.ONE * (half_width + 1.1), (sky.max(ground) - sky.min(ground)) + Vector3.ONE * (half_width * 2.0 + 2.2))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = BOLT_SHADER
	mat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 1.0).lerp(col, 0.15))
	mat.set_shader_parameter(&"glow_color", col)
	mat.set_shader_parameter(&"energy", 1.0)
	mi.material_override = mat
	return mi

func _build_bolt_mesh(sky: Vector3, ground: Vector3, half_width: float, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var span: float = sky.distance_to(ground)
	var jitter: float = clampf(span * 0.11, 0.06, 0.95)
	var positions := PackedVector3Array()
	var tangents := PackedVector3Array()
	var uvs := PackedVector2Array()
	var extras := PackedVector2Array()
	var indices := PackedInt32Array()
	var trunk: PackedVector3Array = _jagged_path(sky, ground, jitter, 4, rng)
	_append_ribbon(positions, tangents, uvs, extras, indices, trunk, half_width, half_width, 1.0, true)
	# Branches peel off the upper and middle part of the bolt and thin out as they fall.
	for _b: int in (3 if span > 3.0 else 1):
		var at: int = rng.randi_range(2, trunk.size() - 6)
		var origin: Vector3 = trunk[at]
		var azimuth: float = rng.randf_range(0.0, TAU)
		var reach: float = span * rng.randf_range(0.16, 0.30)
		var tip: Vector3 = origin + Vector3(cos(azimuth) * reach * 0.75, -reach, sin(azimuth) * reach * 0.75)
		var branch: PackedVector3Array = _jagged_path(origin, tip, jitter * 0.42, 2, rng)
		_append_ribbon(positions, tangents, uvs, extras, indices, branch, half_width * 0.46, half_width * 0.05, 0.72, false)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = extras
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Midpoint displacement: a few large kinks with finer jitter inside them, the way a bolt breaks up.
func _jagged_path(from: Vector3, to: Vector3, amplitude: float, levels: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	var points: PackedVector3Array = [from, to]
	var current: float = amplitude
	for _level: int in levels:
		var refined: PackedVector3Array = [points[0]]
		for i: int in points.size() - 1:
			refined.append(points[i].lerp(points[i + 1], 0.5) + _side_offset(points[i + 1] - points[i], current, rng))
			refined.append(points[i + 1])
		points = refined
		current *= 0.52
	return points

func _side_offset(direction: Vector3, radius: float, rng: RandomNumberGenerator) -> Vector3:
	var across: Vector3 = direction.cross(Vector3.UP)
	if across.length() < 0.05:
		across = direction.cross(Vector3.RIGHT)
	across = across.normalized()
	var diagonal: Vector3 = direction.normalized().cross(across)
	var angle: float = rng.randf_range(0.0, TAU)
	return (across * cos(angle) + diagonal * sin(angle)) * radius * rng.randf_range(0.18, 1.0)

func _append_ribbon(positions: PackedVector3Array, tangents: PackedVector3Array, uvs: PackedVector2Array, extras: PackedVector2Array, indices: PackedInt32Array, points: PackedVector3Array, width_start: float, width_end: float, brightness: float, pointed_start: bool) -> void:
	var count: int = points.size()
	var base: int = positions.size()
	var length: float = 0.0
	var lengths: PackedFloat32Array = [0.0]
	for i: int in range(1, count):
		length += points[i].distance_to(points[i - 1])
		lengths.append(length)
	length = maxf(length, 0.001)
	for i: int in count:
		var tangent: Vector3
		if i == 0:
			tangent = points[1] - points[0]
		elif i == count - 1:
			tangent = points[count - 1] - points[count - 2]
		else:
			tangent = points[i + 1] - points[i - 1]
		var along: float = lengths[i] / length
		var width: float = lerpf(width_start, width_end, along)
		if pointed_start:
			# The trunk leaves the sky in a point and lands with most of its width.
			width *= smoothstep(0.0, 0.06, along) * (0.55 + 0.45 * smoothstep(1.0, 0.90, along))
		for side: float in [-1.0, 1.0]:
			positions.append(points[i])
			tangents.append(tangent.normalized())
			uvs.append(Vector2(side, along))
			extras.append(Vector2(width, brightness))
	for i: int in count - 1:
		var a: int = base + i * 2
		indices.append_array(PackedInt32Array([a, a + 1, a + 3, a, a + 3, a + 2]))

## A breath of light over the whole view, as when lightning fills the sky. peak is the additive
## alpha at its brightest.
func _screen_flash(tint: Color, peak: float, duration: float) -> void:
	if GameState.low_flash:return
	if _screen_flash_rect == null:
		var layer := CanvasLayer.new()
		layer.name = "VfxScreenFlash"
		# Just under the battle HUD (layer 15) so labels and forecast stay crisp.
		layer.layer = 14
		add_child(layer)
		_screen_flash_rect = ColorRect.new()
		_screen_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_screen_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_screen_flash_rect.material = mat
		_screen_flash_rect.color = Color(tint.r, tint.g, tint.b, 0.0)
		layer.add_child(_screen_flash_rect)
	var rect: ColorRect = _screen_flash_rect
	rect.color = Color(tint.r, tint.g, tint.b, 0.0)
	var tw: Tween = rect.create_tween()
	tw.tween_property(rect, "color:a", peak, 0.02)
	tw.tween_property(rect, "color:a", peak * 0.35, duration * 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rect, "color:a", peak * 0.7, 0.03)
	tw.tween_property(rect, "color:a", 0.0, duration * 0.57).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _spawn_rising_aura_particles(feet: Vector3, col_a: Color, col_b: Color, count: int, duration: float) -> void:
	for idx: int in range(2):
		var p: GPUParticles3D = GPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.25
		p.amount = maxi(6, count / 2)
		p.lifetime = duration
		var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_height = 0.2
		pm.emission_ring_radius = 1.15 if idx == 0 else 0.75
		pm.emission_ring_inner_radius = 0.35
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 14.0
		pm.initial_velocity_min = 2.6
		pm.initial_velocity_max = 5.4
		pm.gravity = Vector3(0.0, 1.4, 0.0)
		p.process_material = pm

		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(0.14, 0.28) if idx == 0 else Vector2(0.12, 0.12)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = _spark_tex
		var c: Color = col_a if idx == 0 else col_b
		mat.albedo_color = Color(c.r, c.g, c.b, 0.94)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = mat
		p.draw_pass_1 = q

		add_child(p)
		p.global_position = feet + Vector3.UP * 0.15
		p.emitting = true
		var ftw: Tween = p.create_tween()
		ftw.tween_interval(duration + 0.55)
		ftw.tween_callback(p.queue_free)

func _spawn_ground_crack(feet: Vector3, glow_col: Color, size_m: float, hold_sec: float) -> void:
	var crack: MeshInstance3D = MeshInstance3D.new()
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(size_m, size_m)
	crack.mesh = quad
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = CRACK_SHADER
	mat.set_shader_parameter(&"crack_glow_color", Vector3(glow_col.r, glow_col.g, glow_col.b))
	mat.set_shader_parameter(&"intensity", 1.35)
	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"seed_offset", randf() * 10.0)
	crack.material_override = mat

	add_child(crack)
	crack.global_position = Vector3(feet.x, feet.y + 0.055, feet.z)
	crack.rotation_degrees.y = randf_range(0.0, 360.0)
	crack.scale = Vector3(0.35, 1.0, 0.35)

	var tw: Tween = crack.create_tween()
	tw.tween_property(crack, "scale", Vector3.ONE, 0.11).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"intensity", v), 1.35, 0.35, hold_sec * 0.55)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"fade", v), 1.0, 0.0, hold_sec * 0.45)
	tw.tween_callback(crack.queue_free)

func _spawn_debris(feet: Vector3, rock_col: Color, spark_col: Color, count: int) -> void:
	_ensure_procedural_textures()
	for is_spark: bool in [false, true]:
		var p: GPUParticles3D = GPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = maxi(1,count/2) if GameState.low_flash else count
		p.lifetime = 0.56 if is_spark else 0.68

		var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 85.0
		pm.initial_velocity_min = 3.4 if is_spark else 2.4
		pm.initial_velocity_max = 7.2 if is_spark else 5.2
		pm.gravity = Vector3(0.0, -14.0, 0.0)
		pm.scale_min = 0.7
		pm.scale_max = 1.45
		p.process_material = pm

		# Sparks are soft glowing motes, rocks are small dark chips; both fade out of existence.
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(0.085, 0.085) if is_spark else Vector2(0.11, 0.11)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = spark_col if is_spark else rock_col
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if is_spark:
			mat.albedo_texture = _spark_tex
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = mat
		p.draw_pass_1 = q
		var fade_ramp := Gradient.new()
		fade_ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		fade_ramp.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
		var fade_tex := GradientTexture1D.new()
		fade_tex.gradient = fade_ramp
		pm.color_ramp = fade_tex
		pm.scale_min = 0.55 if is_spark else 0.75
		pm.scale_max = 1.1 if is_spark else 1.35

		add_child(p)
		p.global_position = Vector3(feet.x, feet.y + 0.12, feet.z)
		p.emitting = true
		var free_tw: Tween = p.create_tween()
		free_tw.tween_interval(0.95)
		free_tw.tween_callback(p.queue_free)

func _play_strip(sheet: Texture2D, anchor_pos: Vector3, width_m: float, y_offset_px: float = 0.0) -> void:
	var sprite: Sprite3D = Sprite3D.new()
	sprite.texture = sheet
	sprite.hframes = roundi(float(sheet.get_width()) / float(FRAME_SIZE))
	sprite.pixel_size = width_m / float(FRAME_SIZE)
	sprite.offset.y = y_offset_px
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.material_override = _materials[sheet]
	add_child(sprite)
	sprite.global_position = anchor_pos
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		sprite.global_position += anchor_pos.direction_to(camera.global_position) * 0.22

	var animation: Tween = sprite.create_tween()
	for next_frame: int in range(1, sprite.hframes):
		animation.tween_interval(FRAME_SECONDS)
		animation.tween_callback(sprite.set_frame.bind(next_frame))
	animation.tween_interval(FRAME_SECONDS)
	animation.tween_callback(sprite.queue_free)

func _flash(feet: Vector3, tint: Color, energy: float, radius: float) -> void:
	if GameState.low_flash:return
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)
	light.global_position = feet + Vector3.UP * 0.95
	var decay: Tween = light.create_tween()
	decay.tween_property(light, "light_energy", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	decay.tween_callback(light.queue_free)
