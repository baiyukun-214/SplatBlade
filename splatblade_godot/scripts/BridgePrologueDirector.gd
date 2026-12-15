extends Node
class_name BridgePrologueDirector

# The east wall sends two signals. The west watchtower answers across the party's route.
const EAST_SHOT_POS := Vector3(3.0, 3.1, 16.0)
const EAST_SHOT_LOOK := Vector3(4.2, 3.9, -16.0)
const WEST_SHOT_POS := Vector3(0.6, 4.0, 18.0)
const WEST_SHOT_LOOK := Vector3(-8.8, 4.9, -6.0)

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

var _live_entry_running := false
var _entry_tweens: Array[Tween] = []
var _entry_animators: Array[TacticsSpriteAnimator] = []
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

	# Short frameless line over the live scene as Ash recognises the reply.
	_bark_panel = PanelContainer.new()
	_bark_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bark_panel.offset_left = -320
	_bark_panel.offset_right = 320
	_bark_panel.offset_top = -126
	_bark_panel.offset_bottom = -72
	_bark_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0.02, 0.024, 0.045, 0.46)
	bstyle.border_color = Color(0.92, 0.78, 0.48, 0.35)
	bstyle.border_width_left = 2
	bstyle.border_width_top = 0
	bstyle.border_width_right = 0
	bstyle.border_width_bottom = 0
	bstyle.set_corner_radius_all(4)
	bstyle.content_margin_left = 18
	bstyle.content_margin_right = 18
	bstyle.content_margin_top = 8
	bstyle.content_margin_bottom = 8
	_bark_panel.add_theme_stylebox_override("panel", bstyle)
	_bark_panel.visible = false
	_overlay_layer.add_child(_bark_panel)

	var bhbox := HBoxContainer.new()
	bhbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bhbox.add_theme_constant_override("separation", 10)
	bhbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_panel.add_child(bhbox)

	_bark_speaker = Label.new()
	_bark_speaker.add_theme_color_override("font_color", Color(1.0, 0.86, 0.50, 0.98))
	_bark_speaker.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.03, 0.94))
	_bark_speaker.add_theme_constant_override("outline_size", 4)
	_bark_speaker.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_bark_speaker.add_theme_font_override("font", _font)
	bhbox.add_child(_bark_speaker)

	_bark_body = Label.new()
	_bark_body.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_bark_body.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.03, 0.96))
	_bark_body.add_theme_constant_override("outline_size", 4)
	_bark_body.add_theme_font_size_override("font_size", 23)
	if _font != null:
		_bark_body.add_theme_font_override("font", _font)
	bhbox.add_child(_bark_body)

func _on_chronicle_finished(story_data: Dictionary) -> void:
	if _live_entry_running:
		return
	_live_entry_running = true

	# Ensure rain ambience is active (in case player fast-forwarded before L-Cut)
	if BgmManager != null:
		BgmManager.start_ambience("rain_bridge", 1.2)
		BgmManager.duck_bgm(-2.5, 1.0)

	if _hero == null or _camera_rig == null or _party_root == null:
		_finish_live_entry()
		return
	var lyra := _party_root.get_node("HeroLyra") as Node3D
	var mia := _party_root.get_node("HeroMia") as Node3D
	var live_cfg: Dictionary = story_data["live_entry"]
	var second_at := float(live_cfg["second_signal_at"])
	var reply_at := float(live_cfg["reply_at"])
	var title_at := float(live_cfg["title_card_at"])
	var arrival := _hero.global_position
	var rest := _camera_rig.get_explore_rest_pose()
	_hero.input_enabled = false
	# While input is locked the exploration controller still moves the followers.
	# Stage the whole party here, then seed their follow path at their final marks.
	_hero.set_process(false)
	_camera_rig.start_cinematic_override(EAST_SHOT_POS, EAST_SHOT_LOOK)
	var pan := create_tween()
	_entry_tweens.append(pan)
	pan.tween_interval(second_at + 0.30)
	pan.tween_method(_pan_camera.bind(EAST_SHOT_POS, EAST_SHOT_LOOK, WEST_SHOT_POS, WEST_SHOT_LOOK),
			0.0, 1.0, reply_at - second_at - 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_interval(1.22)
	pan.tween_method(_pan_camera.bind(WEST_SHOT_POS, WEST_SHOT_LOOK, rest["pos"], rest["look"]),
			0.0, 1.0, title_at - reply_at).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_interval(1.35)

	var entry := create_tween().set_parallel(true)
	_entry_tweens.append(entry)
	var ash_anim := _stage_runner(_hero, "hero_ash", arrival, entry, second_at + 0.24)
	var lyra_anim := _stage_runner(lyra, "hero_lyra", arrival + Vector3(1.2, 0.0, -0.35), entry, second_at + 0.52)
	var mia_anim := _stage_runner(mia, "hero_mia", arrival + Vector3(1.55, 0.0, 0.38), entry, second_at + 0.64)
	# Lyra looks back towards the first launch. Ash turns across Mia's path on the second.
	entry.tween_callback(lyra_anim.play_walk.bind(Vector3.RIGHT)).set_delay(0.90)
	entry.tween_callback(func() -> void:
		ash_anim.play_action(Vector3.RIGHT, false)
		ash_anim.set_action_frame(1)
	).set_delay(second_at + 0.25)
	entry.tween_callback(func() -> void:
		mia_anim.play_walk(Vector3.LEFT)
		mia_anim.play_idle()
		ash_anim.play_walk(Vector3.LEFT)
		ash_anim.play_idle()
	).set_delay(reply_at + 0.40)
	entry.tween_callback(_spawn_crimson_flare.bind(0)).set_delay(float(live_cfg["first_signal_at"]))
	entry.tween_callback(_spawn_crimson_flare.bind(1)).set_delay(second_at)
	entry.tween_callback(_spawn_crimson_flare.bind(2)).set_delay(reply_at)
	entry.tween_callback(_show_entry_line.bind(str(live_cfg["reply_line"]))).set_delay(reply_at + 0.76)
	entry.tween_callback(_show_title_card.bind(str(story_data["title"]), str(story_data["subtitle_en"]))).set_delay(title_at)
	pan.tween_callback(func() -> void: _entry_tweens.erase(pan))
	pan.tween_callback(_finish_live_entry)

func _pan_camera(t: float, from_pos: Vector3, from_look: Vector3, to_pos: Vector3, to_look: Vector3) -> void:
	_camera_rig.set_cinematic_pose(from_pos.lerp(to_pos, t), from_look.lerp(to_look, t))

func _stage_runner(actor: Node3D, stem: String, mark: Vector3, entry: Tween, duration: float) -> TacticsSpriteAnimator:
	var animator := TacticsSpriteAnimator.new(actor.get_node("Sprite3D") as Sprite3D, stem, Vector3.LEFT)
	_entry_animators.append(animator)
	animator.play_walk(Vector3.LEFT * 3.0)
	actor.global_position = mark + Vector3(3.4, 0.0, 0.0)
	entry.tween_property(actor, "global_position", mark, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	entry.tween_callback(animator.play_idle).set_delay(duration)
	return animator

func _finish_live_entry() -> void:
	# The dolly can be cut short (skip, automated checks). Stop its tweens so none of them
	# keeps steering the camera or walking the party after the hand-off.
	var cut_short := false
	for tween: Tween in _entry_tweens:
		if tween.is_valid():
			tween.kill()
			cut_short = true
	_entry_tweens.clear()
	for animator in _entry_animators:
		animator.restore_exploration()
	_entry_animators.clear()
	if cut_short:
		# Nothing is left to show or clear the dolly's own captions.
		dismiss_walk_bark()
		_title_box.visible = false
	if _hero != null:
		_hero.reseed_follower_trail()
		_hero.set_process(true)
	if _camera_rig != null:
		_camera_rig.end_cinematic_override()
	_live_entry_running = false
	if _story_mgr != null:
		_story_mgr.resume_dialogue_phase()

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
	var scene_root := _party_root.get_parent()
	if scene_root == null:
		return

	_ensure_vfx_textures()

	# Third launch is at the lantern parapet of WestHighland's watchtower.
	var launches := [Vector3(6.1, 1.2, -32.5), Vector3(11.5, 2.0, -31.0), Vector3(-15.2, 7.25, -2.0)]
	var rises := [Vector3(-0.70, 8.0, 0.0), Vector3(-0.90, 9.1, 0.0), Vector3(-0.45, 4.0, 0.0)]
	var base_pos: Vector3 = launches[idx]
	_sfx.play_flare_launch(idx == 2, base_pos)
	var apex_pos: Vector3 = base_pos + rises[idx]
	var fall_pos := apex_pos + Vector3(-0.6, -1.0, 0.0)

	var flare_root := Node3D.new()
	flare_root.name = "WatchtowerReply" if idx == 2 else "CapitalSignal%d" % (idx + 1)
	scene_root.add_child(flare_root)
	flare_root.global_position = base_pos

	# Luminous core, narrow tail and a short world-space trail.
	var core_sprite := Sprite3D.new()
	core_sprite.texture = _tex_flare_core
	core_sprite.pixel_size = 0.015 if idx == 2 else 0.021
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
	streak_sprite.pixel_size = core_sprite.pixel_size
	streak_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	streak_sprite.position = Vector3(0.0, -0.48, 0.0)
	streak_sprite.scale = Vector3(0.16, 1.25, 1.0)
	var streak_mat := core_mat.duplicate() as StandardMaterial3D
	streak_mat.albedo_color = Color(1.0, 0.36, 0.24, 0.82)
	streak_mat.emission_energy_multiplier = 2.4
	streak_sprite.material_override = streak_mat
	flare_root.add_child(streak_sprite)

	# 3. Hot crimson-gold spark trail (textured radial embers + smooth color/scale gradient)
	var spark_trail := GPUParticles3D.new()
	spark_trail.amount = 11
	spark_trail.lifetime = 0.58
	spark_trail.local_coords = false
	var sp_mat := ParticleProcessMaterial.new()
	sp_mat.direction = Vector3(0.0, -1.0, 0.0)
	sp_mat.spread = 26.0
	sp_mat.initial_velocity_min = 0.9
	sp_mat.initial_velocity_max = 1.45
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
	sp_quad.size = Vector2(0.30, 0.30)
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
	smoke_trail.amount = 7
	smoke_trail.lifetime = 1.1
	smoke_trail.local_coords = false
	var sm_mat := ParticleProcessMaterial.new()
	sm_mat.direction = Vector3(-0.35, 0.22, 0.0)
	sm_mat.spread = 32.0
	sm_mat.initial_velocity_min = 0.45
	sm_mat.initial_velocity_max = 1.25
	sm_mat.gravity = Vector3(-0.25, 0.18, 0.0)
	sm_mat.scale_min = 0.75
	sm_mat.scale_max = 1.15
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
	sm_quad.size = Vector2(0.58, 0.58)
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

	# The nearby reply also lights the tower and water.
	var sky_light := OmniLight3D.new()
	sky_light.light_color = Color(1.0, 0.24, 0.18, 1.0)
	sky_light.light_energy = 0.0
	sky_light.omni_range = 18.0 if idx == 2 else 11.0
	sky_light.shadow_enabled = false
	flare_root.add_child(sky_light)

	# Keep a single bright point aloft; only the ascending trail sheds embers.
	var tw := flare_root.create_tween().set_parallel(true)
	tw.tween_property(flare_root, "global_position", apex_pos, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sky_light, "light_energy", 3.2 if idx == 2 else 2.1, 0.60)
	tw.tween_property(streak_mat, "albedo_color:a", 0.0, 0.72)
	tw.chain().tween_callback(func() -> void:
		spark_trail.emitting = false
		smoke_trail.emitting = false
		streak_sprite.hide()
	)
	tw.chain().tween_property(flare_root, "global_position", fall_pos, 1.35).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(core_sprite, "scale", Vector3.ONE * 0.40, 0.83).set_delay(0.52)
	tw.parallel().tween_property(core_mat, "albedo_color:a", 0.0, 0.83).set_delay(0.52)
	tw.parallel().tween_property(sky_light, "light_energy", 0.0, 1.35)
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

func _unhandled_input(event: InputEvent) -> void:
	if not _live_entry_running:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish_live_entry()

func _process(delta: float) -> void:
	for animator in _entry_animators:
		animator.update(delta, get_viewport().get_camera_3d())

func _show_entry_line(text: String) -> void:
	dismiss_walk_bark()
	_bark_speaker.text = "艾什："
	_bark_body.text = text
	_bark_panel.visible = true
	_bark_panel.modulate.a = 0.0
	_bark_tween = create_tween()
	_bark_tween.tween_property(_bark_panel, "modulate:a", 1.0, 0.22)
	_bark_tween.tween_interval(1.85)
	_bark_tween.tween_property(_bark_panel, "modulate:a", 0.0, 0.30)
	_bark_tween.tween_callback(_bark_panel.hide)
