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
	# Pre-compile all VFX shaders & GPUParticles3D pipelines at boot to prevent first-swing frame hitch!
	call_deferred("_warmup_gpu_pipelines")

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

func play_basic_slash(target_pos: Vector3) -> void:
	_play_strip(BASIC_SLASH, target_pos + Vector3.UP * 0.92, 2.6)
	_flash(target_pos, Color("#ffe3a4"), 3.2, 3.6)

func play_shatter_slash(target_pos: Vector3) -> void:
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 0.98, 3.4)
	_spawn_ground_crack(target_pos, Color(1.0, 0.56, 0.16), 2.55, 2.4)
	_spawn_debris(target_pos, Color(0.52, 0.44, 0.36), Color(1.0, 0.72, 0.28), 18)
	_flash(target_pos, Color("#ffbe61"), 7.4, 5.2)

func play_azure_thunder(caster_pos: Vector3, target_pos: Vector3) -> void:
	_play_strip(AZURE_THUNDER, target_pos + Vector3.UP * 0.10, 3.6, GROUND_OFFSET_PX)
	_spawn_ground_crack(target_pos, Color(0.45, 0.86, 1.0), 2.75, 2.6)
	_spawn_debris(target_pos, Color(0.32, 0.36, 0.48), Color(0.55, 0.90, 1.0), 22)
	_flash(caster_pos, Color("#78c8ff"), 1.6, 2.2)
	_flash(target_pos, Color("#a0d9ff"), 8.0, 5.4)

func play_starlight_heal(target_pos: Vector3) -> void:
	_play_strip(STARLIGHT_HEAL, target_pos + Vector3.UP * 0.10, 2.95, GROUND_OFFSET_PX)
	_flash(target_pos, Color("#8bffbf"), 3.7, 3.6)

func play_hit_impact(target_pos: Vector3) -> void:
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 0.90, 2.4)
	_flash(target_pos, Color("#fff0c3"), 0.85, 1.6)

func play_ultimate_ash(target_pos: Vector3) -> void:
	# Multi-wave colossal golden star-cleave + double molten floor rupture
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 1.10, 4.6)
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 1.00, 3.6)
	_spawn_ground_crack(target_pos, Color(1.0, 0.65, 0.18), 3.6, 3.4)
	_spawn_debris(target_pos, Color(0.56, 0.44, 0.34), Color(1.0, 0.82, 0.34), 32)
	_flash(target_pos, Color("#ffd166"), 11.5, 8.5)
	var tw: Tween = create_tween()
	tw.tween_interval(0.14)
	tw.tween_callback(func() -> void:
		_play_strip(SHATTER_SLASH, target_pos + Vector3(0.35, 1.15, 0.0), 4.2)
		_flash(target_pos, Color("#fff2b2"), 9.0, 7.5)
	)

func play_ultimate_lyra(caster_pos: Vector3, targets: Array[Vector3]) -> void:
	_flash(caster_pos, Color("#78c8ff"), 4.2, 4.5)
	for i: int in range(targets.size()):
		var pos: Vector3 = targets[i]
		var tw: Tween = create_tween()
		tw.tween_interval(float(i) * 0.12)
		tw.tween_callback(func() -> void:
			_play_strip(AZURE_THUNDER, pos + Vector3.UP * 0.12, 4.4, GROUND_OFFSET_PX)
			_spawn_ground_crack(pos, Color(0.45, 0.88, 1.0), 3.4, 3.2)
			_spawn_debris(pos, Color(0.30, 0.36, 0.50), Color(0.62, 0.94, 1.0), 26)
			_flash(pos, Color("#a8e2ff"), 10.5, 7.5)
		)

func play_ultimate_mia(allies: Array[Vector3]) -> void:
	for pos: Vector3 in allies:
		_play_strip(STARLIGHT_HEAL, pos + Vector3.UP * 0.12, 3.8, GROUND_OFFSET_PX)
		_spawn_debris(pos, Color(0.55, 1.0, 0.72), Color(1.0, 0.94, 0.62), 16)
		_flash(pos, Color("#98ffca"), 6.2, 5.5)

func play_ultimate_baldo(target_pos: Vector3) -> void:
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 0.95, 4.8)
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 0.85, 4.0)
	_spawn_ground_crack(target_pos, Color(1.0, 0.36, 0.08), 4.2, 3.6)
	_spawn_debris(target_pos, Color(0.42, 0.30, 0.24), Color(1.0, 0.54, 0.14), 38)
	_flash(target_pos, Color("#ff6b24"), 12.5, 9.0)

func play_boss_cleave(target_pos: Vector3) -> void:
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 1.05, 4.4)
	_spawn_ground_crack(target_pos, Color(0.75, 0.22, 0.95), 3.4, 3.0)
	_spawn_debris(target_pos, Color(0.28, 0.22, 0.38), Color(0.95, 0.36, 0.58), 28)
	_flash(target_pos, Color("#e048ff"), 10.5, 7.5)

func play_frost_arrow(caster_pos: Vector3, target_pos: Vector3) -> void:
	_play_strip(AZURE_THUNDER, target_pos + Vector3.UP * 0.15, 3.2, GROUND_OFFSET_PX)
	_spawn_ground_crack(target_pos, Color(0.55, 0.92, 1.0), 2.4, 2.2)
	_spawn_debris(target_pos, Color(0.75, 0.92, 1.0), Color(0.45, 0.86, 1.0), 20)
	_flash(caster_pos, Color("#8ce4ff"), 2.0, 2.4)
	_flash(target_pos, Color("#b8f0ff"), 7.8, 5.0)

func play_dragon_summon(center_pos: Vector3, enemy_positions: Array[Vector3], ally_positions: Array[Vector3]) -> void:
	# Giant Astral Dragon Valhara descends from the heavens, unleashes starlight dragon breath
	# across all enemies, and bathes all allies in golden Dragon-Aegis buff aura!
	var dragon_tex: Texture2D = load("res://assets/sprites/dragon_astral_valhara.png") as Texture2D if ResourceLoader.exists("res://assets/sprites/dragon_astral_valhara.png") else null
	if dragon_tex != null:
		var dragon: Sprite3D = Sprite3D.new()
		dragon.texture = dragon_tex
		dragon.pixel_size = 0.0175 # ~6.7 meters tall imposing sky dragon!
		dragon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		dragon.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		dragon.shaded = false
		dragon.modulate = Color(1.18, 1.24, 1.35, 0.0)
		dragon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dragon)
		var sky_start: Vector3 = center_pos + Vector3(-2.5, 11.5, -5.5)
		var sky_hover: Vector3 = center_pos + Vector3(0.0, 4.6, -4.2)
		var sky_exit: Vector3 = center_pos + Vector3(3.0, 12.5, -6.5)
		dragon.global_position = sky_start

		var dlight: OmniLight3D = OmniLight3D.new()
		dlight.light_color = Color(0.55, 0.92, 1.0)
		dlight.light_energy = 14.0
		dlight.omni_range = 24.0
		dragon.add_child(dlight)

		var dtw: Tween = dragon.create_tween()
		dtw.set_parallel(true)
		dtw.tween_property(dragon, "global_position", sky_hover, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		dtw.tween_property(dragon, "modulate:a", 1.0, 0.30)
		dtw.chain().tween_property(dragon, "scale", Vector3(1.12, 1.12, 1.12), 0.16)
		dtw.tween_property(dragon, "scale", Vector3.ONE, 0.22)
		dtw.tween_interval(0.55)
		dtw.set_parallel(true)
		dtw.tween_property(dragon, "global_position", sky_exit, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dtw.tween_property(dragon, "modulate:a", 0.0, 0.44)
		dtw.chain().tween_callback(dragon.queue_free)

	# Dragon Breath impact cascade on all enemies
	for i: int in range(enemy_positions.size()):
		var pos: Vector3 = enemy_positions[i]
		var tw: Tween = create_tween()
		tw.tween_interval(0.32 + float(i) * 0.10)
		tw.tween_callback(func() -> void:
			_play_strip(AZURE_THUNDER, pos + Vector3.UP * 0.15, 4.8, GROUND_OFFSET_PX)
			_play_strip(SHATTER_SLASH, pos + Vector3.UP * 1.1, 4.2)
			_spawn_ground_crack(pos, Color(0.42, 0.90, 1.0), 3.8, 3.6)
			_spawn_debris(pos, Color(0.36, 0.44, 0.62), Color(1.0, 0.88, 0.42), 30)
			_flash(pos, Color("#8ce8ff"), 12.5, 9.0)
		)

	# Golden Dragon-Aegis Buff Aura on all allies
	for apos: Vector3 in ally_positions:
		var atw: Tween = create_tween()
		atw.tween_interval(0.42)
		atw.tween_callback(func() -> void:
			_play_strip(STARLIGHT_HEAL, apos + Vector3.UP * 0.12, 3.8, GROUND_OFFSET_PX)
			_flash(apos, Color("#ffe070"), 7.0, 5.5)
		)

func play_checkpoint_restore(world_pos: Vector3) -> void:
	_play_strip(STARLIGHT_HEAL, world_pos + Vector3.UP * 0.12, 4.2, GROUND_OFFSET_PX)
	_spawn_debris(world_pos, Color(0.65, 0.94, 1.0), Color(1.0, 0.92, 0.56), 24)
	_flash(world_pos, Color("#a8f0ff"), 8.5, 7.5)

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
		p.lifetime = 0.52 if is_spark else 0.65

		var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 85.0
		pm.initial_velocity_min = 3.2 if is_spark else 2.4
		pm.initial_velocity_max = 6.5 if is_spark else 4.8
		pm.gravity = Vector3(0.0, -14.0, 0.0)
		pm.scale_min = 0.7
		pm.scale_max = 1.4
		p.process_material = pm

		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(0.11, 0.11) if is_spark else Vector2(0.16, 0.16)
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
		free_tw.tween_interval(0.9)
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
	decay.tween_property(light, "light_energy", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	decay.tween_callback(light.queue_free)
