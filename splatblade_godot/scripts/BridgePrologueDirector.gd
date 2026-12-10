extends Node
class_name BridgePrologueDirector

# Commercial Live-Engine Cold Entry Director for m0_border_bridge:
# 1. Smoothly dollies Camera3D from east-facing rain-bridge vista (framing DistantCapital) to HeroAsh
# 2. Launches 3 real-time 3D Crimson Signal Flares in the eastern night sky with particle trails + dynamic red light
# 3. Reveals the gilded Prologue Chapter Title Card (auto-fades, zero click needed)
# 4. Runs Ash / Lyra / Mia onto the west bridgehead before triggering the tight 2-line dialogue
# 5. Triggers Mia's warm golden Ember Lantern 3D light pulse during her line
# 6. Displays Ash's non-blocking Walk & Talk bark as the player takes their first steps west

var _camera_rig: Hd2dCameraRig
var _hero: Hd2dHeroController
var _party_root: Node3D
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _font: Font

var _overlay_layer: CanvasLayer
var _title_box: VBoxContainer
var _title_main: Label
var _title_line: ColorRect
var _title_sub: Label

var _bark_panel: PanelContainer
var _bark_speaker: Label
var _bark_body: Label
var _bark_tween: Tween

var _walk_bark_armed := false
var _walk_bark_trigger_x := -1.15
var _walk_bark_speaker := "艾什"
var _walk_bark_text := ""
var _live_entry_running := false
var _tex_flare_core: ImageTexture
var _tex_soft_puff: ImageTexture

func setup(cam: Hd2dCameraRig, hero: Hd2dHeroController, party: Node3D, story: StoryDialogueManager) -> void:
	_camera_rig = cam
	_hero = hero
	_party_root = party
	_story_mgr = story
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font

	_sfx = SfxManager.new()
	add_child(_sfx)
	_build_overlay_ui()

	if _story_mgr != null:
		_story_mgr.chronicle_finished.connect(_on_chronicle_finished)
		_story_mgr.dialogue_fx_requested.connect(_on_dialogue_fx_requested)

func _build_overlay_ui() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 18
	add_child(_overlay_layer)

	# --- Prologue Chapter Title Card (auto-revealed during live 3D dolly) ---
	_title_box = VBoxContainer.new()
	_title_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title_box.offset_left = -460
	_title_box.offset_right = 460
	_title_box.offset_top = 148
	_title_box.offset_bottom = 310
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override("separation", 10)
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.visible = false
	_overlay_layer.add_child(_title_box)

	_title_main = Label.new()
	_title_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_main.add_theme_color_override("font_color", Color(0.99, 0.94, 0.80, 1.0))
	_title_main.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.08, 0.92))
	_title_main.add_theme_constant_override("outline_size", 4)
	_title_main.add_theme_font_size_override("font_size", 54)
	if _font != null:
		_title_main.add_theme_font_override("font", _font)
	_title_box.add_child(_title_main)

	var line_holder := CenterContainer.new()
	line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_child(line_holder)

	_title_line = ColorRect.new()
	_title_line.custom_minimum_size = Vector2(460.0, 2.0)
	_title_line.color = Color(0.96, 0.80, 0.44, 0.92)
	_title_line.pivot_offset = Vector2(230.0, 1.0)
	_title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_holder.add_child(_title_line)

	_title_sub = Label.new()
	_title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_sub.add_theme_color_override("font_color", Color(0.90, 0.80, 0.62, 0.90))
	_title_sub.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.88))
	_title_sub.add_theme_constant_override("outline_size", 2)
	_title_sub.add_theme_font_size_override("font_size", 20)
	if _font != null:
		_title_sub.add_theme_font_override("font", _font)
	_title_box.add_child(_title_sub)

	# --- Non-blocking Walk & Talk Bark Banner ---
	_bark_panel = PanelContainer.new()
	_bark_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bark_panel.offset_left = -460
	_bark_panel.offset_right = 460
	_bark_panel.offset_top = -172
	_bark_panel.offset_bottom = -64
	_bark_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0.04, 0.04, 0.08, 0.82)
	bstyle.border_color = Color(0.92, 0.78, 0.48, 0.68)
	bstyle.border_width_left = 3
	bstyle.border_width_top = 1
	bstyle.border_width_right = 1
	bstyle.border_width_bottom = 1
	bstyle.set_corner_radius_all(6)
	bstyle.content_margin_left = 24
	bstyle.content_margin_right = 24
	bstyle.content_margin_top = 12
	bstyle.content_margin_bottom = 12
	_bark_panel.add_theme_stylebox_override("panel", bstyle)
	_bark_panel.visible = false
	_overlay_layer.add_child(_bark_panel)

	var bvbox := VBoxContainer.new()
	bvbox.add_theme_constant_override("separation", 4)
	bvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_panel.add_child(bvbox)

	_bark_speaker = Label.new()
	_bark_speaker.add_theme_color_override("font_color", Color(1.0, 0.86, 0.50, 0.98))
	_bark_speaker.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_bark_speaker.add_theme_font_override("font", _font)
	bvbox.add_child(_bark_speaker)

	_bark_body = Label.new()
	_bark_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark_body.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 1.0))
	_bark_body.add_theme_font_size_override("font_size", 24)
	if _font != null:
		_bark_body.add_theme_font_override("font", _font)
	bvbox.add_child(_bark_body)

func _on_chronicle_finished(story_data: Dictionary) -> void:
	if _live_entry_running:
		return
	_live_entry_running = true

	# Ensure rain ambience is active (in case player fast-forwarded before L-Cut)
	if BgmManager != null:
		BgmManager.start_ambience("rain_bridge", 1.2)
		BgmManager.duck_bgm(-2.5, 1.0)

	# Arm Walk & Talk bark for when player takes their first steps after dialogue
	if story_data.has("walk_bark") and typeof(story_data["walk_bark"]) == TYPE_DICTIONARY:
		var wb: Dictionary = story_data["walk_bark"]
		_walk_bark_armed = true
		_walk_bark_trigger_x = float(wb.get("trigger_x", -1.15))
		_walk_bark_speaker = str(wb.get("speaker", "艾什"))
		_walk_bark_text = str(wb.get("text", ""))

	var live_cfg: Dictionary = story_data.get("live_entry", {})
	var dolly_dur: float = float(live_cfg.get("dolly_duration", 4.8))
	var flares_count: int = int(live_cfg.get("flares_count", 3))
	var title_at: float = float(live_cfg.get("title_card_at", 2.1))
	var run_in_at: float = float(live_cfg.get("party_run_in_at", 2.3))

	var title_str: String = str(story_data.get("title", "序章 · 边境石桥"))
	var sub_str: String = str(story_data.get("subtitle_en", "PROLOGUE  ·  THE BORDER BRIDGE"))

	# Position party slightly east so they jog onto the bridgehead during the dolly
	var ash_final_pos: Vector3 = _hero.global_position if _hero != null else Vector3(-0.8, 0.0, 0.25)
	var lyra_node: Node3D = _party_root.get_node_or_null("HeroLyra") as Node3D if _party_root != null else null
	var mia_node: Node3D = _party_root.get_node_or_null("HeroMia") as Node3D if _party_root != null else null
	var lyra_final: Vector3 = lyra_node.global_position if lyra_node != null else Vector3(-2.3, 0.0, -0.25)
	var mia_final: Vector3 = mia_node.global_position if mia_node != null else Vector3(-3.7, 0.0, 0.3)

	if _hero != null:
		_hero.input_enabled = false
		_hero.global_position = ash_final_pos + Vector3(3.2, 0.0, 0.0)
	if lyra_node != null:
		lyra_node.global_position = lyra_final + Vector3(3.2, 0.0, 0.0)
	if mia_node != null:
		mia_node.global_position = mia_final + Vector3(3.2, 0.0, 0.0)

	# Start east-facing elevated camera framing DistantCapital + wet bridge + river
	var rest_pose: Dictionary = _camera_rig.get_explore_rest_pose() if _camera_rig != null else {"pos": Vector3(-0.8, 5.2, 11.8), "look": Vector3(-0.8, 1.35, 0.25)}
	# Compute rest pose relative to Ash's FINAL arrival position
	var end_look: Vector3 = ash_final_pos + Vector3(0.0, 1.35, 0.0)
	var end_pos: Vector3 = rest_pose["pos"] - (rest_pose["look"] - end_look)
	var start_pos := Vector3(11.8, 6.4, 14.5)
	var start_look := Vector3(8.5, 4.4, -22.0)

	if _camera_rig != null:
		_camera_rig.start_cinematic_override(start_pos, start_look)
		var cam_tw := create_tween()
		cam_tw.tween_method(
			func(t: float) -> void:
				var p: Vector3 = start_pos.lerp(end_pos, t)
				var l: Vector3 = start_look.lerp(end_look, t)
				_camera_rig.set_cinematic_pose(p, l),
			0.0,
			1.0,
			dolly_dur
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	# Schedule 3 real-time Crimson Signal Flares in the distant eastern skyline
	for i: int in range(flares_count):
		var delay: float = 0.55 + float(i) * 0.52
		get_tree().create_timer(delay).timeout.connect(_spawn_crimson_flare.bind(i))

	# Schedule Prologue Chapter Title Card reveal
	get_tree().create_timer(title_at).timeout.connect(_show_title_card.bind(title_str, sub_str))

	# Schedule party jog-in onto bridgehead
	get_tree().create_timer(run_in_at).timeout.connect(func() -> void:
		var run_tw := create_tween().set_parallel(true)
		if _hero != null:
			run_tw.tween_property(_hero, "global_position", ash_final_pos, 1.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if lyra_node != null:
			run_tw.tween_property(lyra_node, "global_position", lyra_final, 1.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if mia_node != null:
			run_tw.tween_property(mia_node, "global_position", mia_final, 1.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)

	# Hand over smoothly to the 2-line arrival dialogue right as dolly finishes
	get_tree().create_timer(dolly_dur + 0.15).timeout.connect(func() -> void:
		if _camera_rig != null:
			_camera_rig.end_cinematic_override()
		_live_entry_running = false
		if _story_mgr != null:
			_story_mgr.resume_dialogue_phase()
	)

func _ensure_vfx_textures() -> void:
	if _tex_flare_core == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y: int in range(128):
			for x: int in range(128):
				var dx: float = (float(x) + 0.5 - 64.0) / 64.0
				var dy: float = (float(y) + 0.5 - 64.0) / 64.0
				var r2: float = dx * dx + dy * dy
				var r: float = sqrt(r2)
				var hot_core: float = exp(-r2 * 30.0)
				var inner_glow: float = exp(-r2 * 7.5)
				var outer_bloom: float = exp(-r2 * 2.4) * 0.55
				var streak_h: float = exp(-absf(dy) * 34.0) * exp(-absf(dx) * 3.0) * 0.72
				var streak_v: float = exp(-absf(dx) * 34.0) * exp(-absf(dy) * 4.2) * 0.52
				var lum: float = clampf(hot_core + inner_glow * 0.85 + outer_bloom + streak_h + streak_v, 0.0, 1.0)
				var edge_fade: float = smoothstep(1.0, 0.78, r)
				var col_r: float = clampf(1.0, 0.0, 1.0)
				var col_g: float = clampf(hot_core * 0.96 + inner_glow * 0.34 + streak_h * 0.45, 0.0, 1.0)
				var col_b: float = clampf(hot_core * 0.82 + inner_glow * 0.18 + streak_h * 0.25, 0.0, 1.0)
				img.set_pixel(x, y, Color(col_r, col_g, col_b, lum * edge_fade))
		_tex_flare_core = ImageTexture.create_from_image(img)

	if _tex_soft_puff == null:
		var pimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in range(64):
			for x: int in range(64):
				var dx: float = (float(x) + 0.5 - 32.0) / 32.0
				var dy: float = (float(y) + 0.5 - 32.0) / 32.0
				var r: float = sqrt(dx * dx + dy * dy)
				var a: float = smoothstep(1.0, 0.08, r)
				a = a * a * 0.85
				pimg.set_pixel(x, y, Color(1.0, 0.88, 0.88, a))
		_tex_soft_puff = ImageTexture.create_from_image(pimg)

func _spawn_crimson_flare(idx: int) -> void:
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		return

	_ensure_vfx_textures()
	if _sfx != null:
		_sfx.play_flare_launch()

	var x_offsets: Array[float] = [5.2, 9.6, 14.0]
	var z_offsets: Array[float] = [-29.0, -34.0, -27.5]
	var drift_x: Array[float] = [-1.4, 0.6, 1.6]
	var base_pos := Vector3(x_offsets[idx % x_offsets.size()], 0.4, z_offsets[idx % z_offsets.size()])
	var apex_pos := base_pos + Vector3(drift_x[idx % drift_x.size()], 10.6 + float(idx) * 1.0, randf_range(-1.0, 1.0))
	var ctrl_pos := base_pos.lerp(apex_pos, 0.52) + Vector3(-drift_x[idx % drift_x.size()] * 0.65, 3.2, 0.0)
	var fall_pos := apex_pos + Vector3(drift_x[idx % drift_x.size()] * 0.55 - 1.2, -3.4, 0.4)

	var flare_root := Node3D.new()
	scene_root.add_child(flare_root)
	flare_root.global_position = base_pos

	# 1. Luminous pyrotechnic starburst flare core (replaces plain solid red SphereMesh!)
	var core_sprite := Sprite3D.new()
	core_sprite.texture = _tex_flare_core
	core_sprite.pixel_size = 0.024
	core_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	core_sprite.shaded = false
	core_sprite.modulate = Color(1.35, 0.48, 0.42, 1.0)
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	core_mat.albedo_texture = _tex_flare_core
	core_mat.albedo_color = Color(1.0, 0.45, 0.38, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.24, 0.18, 1.0)
	core_mat.emission_energy_multiplier = 3.6
	core_sprite.material_override = core_mat
	flare_root.add_child(core_sprite)

	# 2. Elongated blazing comet streak tail during ascent
	var streak_sprite := Sprite3D.new()
	streak_sprite.texture = _tex_flare_core
	streak_sprite.pixel_size = 0.022
	streak_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	streak_sprite.position = Vector3(0.0, -1.1, 0.0)
	streak_sprite.scale = Vector3(0.42, 2.35, 1.0)
	var streak_mat := core_mat.duplicate() as StandardMaterial3D
	streak_mat.albedo_color = Color(1.0, 0.36, 0.24, 0.82)
	streak_mat.emission_energy_multiplier = 2.4
	streak_sprite.material_override = streak_mat
	flare_root.add_child(streak_sprite)

	# 3. Hot crimson-gold spark trail (textured radial embers + smooth color/scale gradient)
	var spark_trail := GPUParticles3D.new()
	spark_trail.amount = 52
	spark_trail.lifetime = 1.25
	var sp_mat := ParticleProcessMaterial.new()
	sp_mat.direction = Vector3(0.0, -1.0, 0.0)
	sp_mat.spread = 26.0
	sp_mat.initial_velocity_min = 0.9
	sp_mat.initial_velocity_max = 2.8
	sp_mat.gravity = Vector3(-0.35, -2.2, 0.0)
	sp_mat.damping_min = 0.8
	sp_mat.damping_max = 1.6
	sp_mat.scale_min = 0.45
	sp_mat.scale_max = 1.15
	var spark_grad := Gradient.new()
	spark_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	spark_grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.72, 1.0),
		Color(1.0, 0.32, 0.22, 0.92),
		Color(0.85, 0.12, 0.14, 0.48),
		Color(0.40, 0.05, 0.08, 0.0),
	])
	var spark_grad_tex := GradientTexture1D.new()
	spark_grad_tex.gradient = spark_grad
	sp_mat.color_ramp = spark_grad_tex
	spark_trail.process_material = sp_mat
	var sp_quad := QuadMesh.new()
	sp_quad.size = Vector2(0.55, 0.55)
	var sp_draw := StandardMaterial3D.new()
	sp_draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_draw.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sp_draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_draw.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sp_draw.vertex_color_use_as_albedo = true
	sp_draw.albedo_texture = _tex_flare_core
	sp_quad.material = sp_draw
	spark_trail.draw_pass_1 = sp_quad
	flare_root.add_child(spark_trail)

	# 4. Illuminated crimson-tinted wispy smoke plume drifting in gorge wind
	var smoke_trail := GPUParticles3D.new()
	smoke_trail.amount = 28
	smoke_trail.lifetime = 2.4
	var sm_mat := ParticleProcessMaterial.new()
	sm_mat.direction = Vector3(-0.35, 0.22, 0.0)
	sm_mat.spread = 32.0
	sm_mat.initial_velocity_min = 0.45
	sm_mat.initial_velocity_max = 1.25
	sm_mat.gravity = Vector3(-0.25, 0.18, 0.0)
	sm_mat.scale_min = 0.75
	sm_mat.scale_max = 1.85
	var smoke_grad := Gradient.new()
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	smoke_grad.colors = PackedColorArray([
		Color(0.68, 0.22, 0.24, 0.34),
		Color(0.36, 0.16, 0.22, 0.22),
		Color(0.18, 0.12, 0.20, 0.0),
	])
	var smoke_grad_tex := GradientTexture1D.new()
	smoke_grad_tex.gradient = smoke_grad
	sm_mat.color_ramp = smoke_grad_tex
	smoke_trail.process_material = sm_mat
	var sm_quad := QuadMesh.new()
	sm_quad.size = Vector2(1.45, 1.45)
	var sm_draw := StandardMaterial3D.new()
	sm_draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_draw.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm_draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_draw.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm_draw.vertex_color_use_as_albedo = true
	sm_draw.albedo_texture = _tex_soft_puff
	sm_quad.material = sm_draw
	smoke_trail.draw_pass_1 = sm_quad
	flare_root.add_child(smoke_trail)

	# 5. Dynamic crimson sky light washing over wet bridge cobblestones & river
	var sky_light := OmniLight3D.new()
	sky_light.light_color = Color(1.0, 0.24, 0.18, 1.0)
	sky_light.light_energy = 0.0
	sky_light.omni_range = 75.0
	flare_root.add_child(sky_light)

	# 6. Curved quadratic Bezier ascent -> explosive apex starburst -> slow parachute drift fall
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(t: float) -> void:
		var u: float = 1.0 - t
		flare_root.global_position = u * u * base_pos + 2.0 * u * t * ctrl_pos + t * t * apex_pos
		var pulse: float = 0.92 + 0.16 * sin(t * 36.0)
		core_sprite.scale = Vector3.ONE * pulse
	, 0.0, 1.0, 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sky_light, "light_energy", 5.4, 0.95).set_trans(Tween.TRANS_SINE)
	tw.tween_property(streak_mat, "albedo_color:a", 0.0, 1.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Apex detonation: radial cascading crimson starburst + expanding flash halo
	tw.chain().tween_callback(func() -> void:
		if _camera_rig != null:
			_camera_rig.shake(0.11, 0.20)
		streak_sprite.visible = false

		# Radial firework burst of 72 glowing gravity-driven sparks
		var burst := GPUParticles3D.new()
		burst.one_shot = true
		burst.explosiveness = 0.95
		burst.amount = 72
		burst.lifetime = 1.85
		var b_mat := ParticleProcessMaterial.new()
		b_mat.direction = Vector3(0.0, 0.2, 0.0)
		b_mat.spread = 180.0
		b_mat.initial_velocity_min = 4.2
		b_mat.initial_velocity_max = 10.5
		b_mat.gravity = Vector3(-0.4, -4.6, 0.0)
		b_mat.damping_min = 1.8
		b_mat.damping_max = 3.2
		b_mat.scale_min = 0.42
		b_mat.scale_max = 1.15
		b_mat.color_ramp = spark_grad_tex
		burst.process_material = b_mat
		var b_quad := QuadMesh.new()
		b_quad.size = Vector2(0.62, 0.62)
		b_quad.material = sp_draw
		burst.draw_pass_1 = b_quad
		flare_root.add_child(burst)
		burst.emitting = true

		# Expanding soft crimson shockwave halo
		var halo := Sprite3D.new()
		halo.texture = _tex_flare_core
		halo.pixel_size = 0.025
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		var h_mat := core_mat.duplicate() as StandardMaterial3D
		h_mat.albedo_color = Color(1.0, 0.36, 0.28, 0.92)
		h_mat.emission_energy_multiplier = 4.2
		halo.material_override = h_mat
		halo.scale = Vector3(0.6, 0.6, 0.6)
		flare_root.add_child(halo)
		var htw := create_tween().set_parallel(true)
		htw.tween_property(halo, "scale", Vector3(5.8, 5.8, 5.8), 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		htw.tween_property(h_mat, "albedo_color:a", 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		htw.chain().tween_callback(halo.queue_free)
	)

	# Flash peak then slow flickering parachute descent & fadeout
	tw.chain().tween_property(core_sprite, "scale", Vector3(2.4, 2.4, 2.4), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sky_light, "light_energy", 8.8, 0.16)
	tw.chain().tween_property(flare_root, "global_position", fall_pos, 2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(core_sprite, "scale", Vector3(0.15, 0.15, 0.15), 2.7).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(core_mat, "albedo_color:a", 0.0, 2.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sky_light, "light_energy", 0.0, 2.7).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func() -> void:
		spark_trail.emitting = false
		smoke_trail.emitting = false
	)
	tw.chain().tween_interval(1.2)
	tw.chain().tween_callback(flare_root.queue_free)

func _show_title_card(main_text: String, sub_text: String) -> void:
	_title_main.text = main_text
	_title_sub.text = sub_text
	_title_box.visible = true
	_title_box.modulate.a = 0.0
	_title_line.scale.x = 0.02

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_title_box, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_title_line, "scale:x", 1.0, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.65)
	tw.chain().tween_property(_title_box, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func() -> void: _title_box.visible = false)

func _on_dialogue_fx_requested(fx_id: String, _speaker: String) -> void:
	if fx_id == "ember_lantern_pulse":
		_play_mia_ember_pulse()

func _play_mia_ember_pulse() -> void:
	if _party_root == null:
		return
	var mia_node: Node3D = _party_root.get_node_or_null("HeroMia") as Node3D
	if mia_node == null:
		return

	var pulse_root := Node3D.new()
	pulse_root.position = Vector3(0.0, 0.65, 0.15)
	mia_node.add_child(pulse_root)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.34, 1.0)
	light.light_energy = 0.0
	light.omni_range = 7.5
	pulse_root.add_child(light)

	# Expanding golden resonance ring on the bridge stone
	var ring_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.50
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.albedo_color = Color(1.0, 0.84, 0.42, 0.88)
	torus.material = rmat
	ring_mi.mesh = torus
	ring_mi.position = Vector3(0.0, -0.55, 0.0)
	ring_mi.scale = Vector3(0.35, 0.35, 0.35)
	pulse_root.add_child(ring_mi)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(light, "light_energy", 5.8, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring_mi, "scale", Vector3(3.4, 0.5, 3.4), 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 1.15).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(light, "light_energy", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(pulse_root.queue_free)

func dismiss_walk_bark() -> void:
	if _bark_tween != null:
		_bark_tween.kill()
		_bark_tween = null
	if _bark_panel != null:
		_bark_panel.visible = false
		_bark_panel.modulate.a = 0.0

func _process(_delta: float) -> void:
	if _bark_panel != null and _bark_panel.visible:
		var in_combat: bool = (_hero != null and _hero.in_tactics)
		var in_story: bool = (_story_mgr != null and _story_mgr._phase != 0)
		if in_combat or in_story:
			dismiss_walk_bark()
	if not _walk_bark_armed or _hero == null or not _hero.input_enabled:
		return
	if _hero.global_position.x <= _walk_bark_trigger_x:
		_walk_bark_armed = false
		_show_walk_bark(_walk_bark_speaker, _walk_bark_text)

func _show_walk_bark(speaker: String, text: String) -> void:
	if text == "":
		return
	dismiss_walk_bark()
	_bark_speaker.text = "◆ " + speaker
	_bark_body.text = text
	_bark_panel.visible = true
	_bark_panel.modulate.a = 0.0
	if _sfx != null:
		_sfx.play_turn_chime()
	_bark_tween = create_tween()
	_bark_tween.tween_property(_bark_panel, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	_bark_tween.tween_interval(4.2)
	_bark_tween.tween_property(_bark_panel, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
	_bark_tween.tween_callback(func() -> void:
		_bark_panel.visible = false
		_bark_panel.modulate.a = 0.0
	)
