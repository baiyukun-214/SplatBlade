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

var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}
var _rune_tex: Texture2D
var _crescent_tex: Texture2D
var _pillar_fade_tex: Texture2D
var _spark_tex: Texture2D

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
	ghost.modulate = Color(tint.r, tint.g, tint.b, 0.78)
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
	_spawn_3d_lightning_bolt(target_pos + Vector3(0.4, 8.8, -0.3), target_pos + Vector3.UP * 0.15, Color(0.42, 0.88, 1.0), 0.14, 0.34)
	_spawn_3d_shockwave_ring(target_pos, Color(0.46, 0.90, 1.0), 0.30, 2.55, 0.38, 0.16)
	_play_strip(AZURE_THUNDER, target_pos + Vector3.UP * 0.10, 3.6, GROUND_OFFSET_PX)
	_spawn_ground_crack(target_pos, Color(0.45, 0.86, 1.0), 2.75, 2.6)
	_spawn_debris(target_pos, Color(0.32, 0.36, 0.48), Color(0.55, 0.90, 1.0), 24)
	_flash(caster_pos, Color("#78c8ff"), 1.8, 2.4)
	_flash(target_pos, Color("#a0d9ff"), 8.6, 5.8)

func play_starlight_heal(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_rune_circle(target_pos, Color(0.44, 1.0, 0.72), 1.95, 0.82, -160.0)
	_spawn_3d_light_pillar(target_pos, Color(0.54, 1.0, 0.78), 0.52, 3.6, 0.62)
	_play_strip(STARLIGHT_HEAL, target_pos + Vector3.UP * 0.10, 2.95, GROUND_OFFSET_PX)
	_flash(target_pos, Color("#8bffbf"), 4.2, 3.8)

func play_hit_impact(target_pos: Vector3) -> void:
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 0.90, 2.4)
	_flash(target_pos, Color("#fff0c3"), 0.95, 1.8)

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
	# True 3D jagged lightning bolts from the overhead sky sigil down to each enemy!
	var bolt_top: Vector3 = Vector3(pos.x + randf_range(-0.6, 0.6), 7.2, pos.z + randf_range(-0.4, 0.4))
	_spawn_3d_lightning_bolt(bolt_top, pos + Vector3.UP * 0.12, Color(0.46, 0.92, 1.0), 0.19, 0.42)
	_spawn_3d_lightning_bolt(bolt_top + Vector3(0.45, 0.0, 0.25), pos + Vector3.UP * 0.15, Color(0.86, 0.98, 1.0), 0.10, 0.34)
	_spawn_3d_light_pillar(pos, Color(0.38, 0.86, 1.0), 0.78, 7.4, 0.46)
	_spawn_3d_shockwave_ring(pos, Color(0.50, 0.94, 1.0), 0.35, 3.4, 0.44, 0.18)
	_play_strip(AZURE_THUNDER, pos + Vector3.UP * 0.12, 4.6, GROUND_OFFSET_PX)
	_spawn_ground_crack(pos, Color(0.45, 0.88, 1.0), 3.6, 3.4)
	_spawn_debris(pos, Color(0.30, 0.36, 0.50), Color(0.62, 0.94, 1.0), 28)
	_flash(pos, Color("#a8e2ff"), 12.0, 8.2)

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
	_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.46, 0.12), 0.50, 4.8, 0.50, 0.24)
	_spawn_3d_light_pillar(target_pos, Color(1.0, 0.44, 0.14), 1.1, 6.2, 0.60)
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 0.95, 4.8)
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 0.85, 4.0)
	_spawn_ground_crack(target_pos, Color(1.0, 0.36, 0.08), 4.2, 3.6)
	_spawn_debris(target_pos, Color(0.42, 0.30, 0.24), Color(1.0, 0.54, 0.14), 38)
	_flash(target_pos, Color("#ff6b24"), 12.5, 9.0)

func play_boss_cleave(target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	# Giant intersecting 3D Crimson-Violet X-Slash + shockwave ring
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 1.10, Color(0.96, 0.18, 0.28), Color(1.0, 0.72, 0.78), 4.2, Vector3(15.0, 10.0, -36.0), 0.34)
	_spawn_3d_slash_arc(target_pos + Vector3.UP * 1.10, Color(0.76, 0.16, 0.94), Color(1.0, 0.68, 0.96), 3.9, Vector3(-16.0, -12.0, 38.0), 0.38)
	_spawn_3d_shockwave_ring(target_pos, Color(1.0, 0.24, 0.34), 0.40, 3.8, 0.46, 0.20)
	_spawn_3d_light_pillar(target_pos, Color(0.92, 0.18, 0.34), 0.82, 5.8, 0.52)
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 1.05, 4.6)
	_spawn_ground_crack(target_pos, Color(0.90, 0.20, 0.42), 3.6, 3.2)
	_spawn_debris(target_pos, Color(0.28, 0.22, 0.38), Color(1.0, 0.34, 0.46), 32)
	_flash(target_pos, Color("#ff3858"), 12.0, 8.5)

func play_frost_arrow(caster_pos: Vector3, target_pos: Vector3) -> void:
	_ensure_procedural_textures()
	_spawn_3d_shockwave_ring(target_pos, Color(0.55, 0.92, 1.0), 0.30, 2.4, 0.35, 0.14)
	_play_strip(AZURE_THUNDER, target_pos + Vector3.UP * 0.15, 3.2, GROUND_OFFSET_PX)
	_spawn_ground_crack(target_pos, Color(0.55, 0.92, 1.0), 2.4, 2.2)
	_spawn_debris(target_pos, Color(0.75, 0.92, 1.0), Color(0.45, 0.86, 1.0), 20)
	_flash(caster_pos, Color("#8ce4ff"), 2.0, 2.4)
	_flash(target_pos, Color("#b8f0ff"), 7.8, 5.0)

func play_dragon_summon(center_pos: Vector3, enemy_positions: Array[Vector3], ally_positions: Array[Vector3]) -> void:
	_ensure_procedural_textures()
	var dragon: AstralDragon3D = AstralDragon3D.new()
	dragon.dragon_scale = 1.45
	dragon.hover_height = 0.0
	add_child(dragon)
	var sky_start: Vector3 = center_pos + Vector3(-5.0, 12.5, -7.5)
	var sky_hover: Vector3 = center_pos + Vector3(0.0, 4.2, -4.5)
	var sky_exit: Vector3 = center_pos + Vector3(6.0, 13.5, -8.5)
	dragon.global_position = sky_start
	dragon.play_roar(1.3)

	var dtw: Tween = dragon.create_tween()
	dtw.tween_property(dragon, "global_position", sky_hover, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	dtw.tween_interval(0.75)
	dtw.tween_property(dragon, "global_position", sky_exit, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dtw.tween_callback(dragon.queue_free)

	for i: int in range(enemy_positions.size()):
		var pos: Vector3 = enemy_positions[i]
		var tw: Tween = create_tween()
		tw.tween_interval(0.32 + float(i) * 0.10)
		tw.tween_callback(func() -> void:
			_spawn_3d_lightning_bolt(sky_hover, pos + Vector3.UP * 0.15, Color(0.45, 0.92, 1.0), 0.18, 0.40)
			_spawn_3d_shockwave_ring(pos, Color(0.46, 0.92, 1.0), 0.40, 3.6, 0.45, 0.18)
			_play_strip(AZURE_THUNDER, pos + Vector3.UP * 0.15, 4.8, GROUND_OFFSET_PX)
			_play_strip(SHATTER_SLASH, pos + Vector3.UP * 1.1, 4.2)
			_spawn_ground_crack(pos, Color(0.42, 0.90, 1.0), 3.8, 3.6)
			_spawn_debris(pos, Color(0.36, 0.44, 0.62), Color(1.0, 0.88, 0.42), 30)
			_flash(pos, Color("#8ce8ff"), 12.5, 9.0)
		)

	for apos: Vector3 in ally_positions:
		var atw: Tween = create_tween()
		atw.tween_interval(0.42)
		atw.tween_callback(func() -> void:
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

func _spawn_3d_shockwave_ring(feet: Vector3, col: Color, start_r: float, end_r: float, duration: float, height: float = 0.16) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.84
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 10
	mi.mesh = torus
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = mat
	add_child(mi)
	mi.global_position = Vector3(feet.x, feet.y + height, feet.z)
	mi.scale = Vector3(start_r, 0.28, start_r)

	var tw: Tween = mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(end_r, 0.12, end_r), duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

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

func _spawn_3d_lightning_bolt(sky_pos: Vector3, ground_pos: Vector3, col: Color, thickness: float, duration: float) -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	var segs: int = 8
	var pts: Array[Vector3] = []
	for i: int in range(segs + 1):
		var u: float = float(i) / float(segs)
		var p: Vector3 = sky_pos.lerp(ground_pos, u)
		if i > 0 and i < segs:
			var jitter: float = sin(u * PI) * 0.65
			p += Vector3(randf_range(-jitter, jitter), 0.0, randf_range(-jitter * 0.6, jitter * 0.6))
		pts.append(p)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.98)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	for i: int in range(segs):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg_len: float = a.distance_to(b)
		if seg_len < 0.02:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = thickness * 0.55
		cyl.bottom_radius = thickness * 0.72
		cyl.height = seg_len + 0.06
		cyl.radial_segments = 6
		mi.mesh = cyl
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = (a + b) * 0.5
		mi.look_at(b, Vector3.FORWARD if absf((b - a).normalized().y) > 0.95 else Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var tw: Tween = root.create_tween()
	tw.tween_interval(duration * 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)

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
	for is_spark: bool in [false, true]:
		var p: GPUParticles3D = GPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = count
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

		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(0.12, 0.12) if is_spark else Vector2(0.16, 0.16)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = spark_col if is_spark else rock_col
		if is_spark:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = mat
		p.draw_pass_1 = q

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
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)
	light.global_position = feet + Vector3.UP * 0.95
	var decay: Tween = light.create_tween()
	decay.tween_property(light, "light_energy", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	decay.tween_callback(light.queue_free)
