extends CanvasLayer
class_name StoryDialogueManager

signal sequence_finished

@export var font_resource: Font

var _chronicle_lines: Array = []
var _dialogue_lines: Array = []
var _epilogue_lines: Array = []
var _phase := 0 # 0=idle, 1=chronicle, 2=dialogue, 3=epilogue_chronicle
var _index := 0
var _full_text := ""
var _visible_chars := 0.0
var _typing := false
var _portraits: Dictionary = {}
var _cg_cache: Dictionary = {}
var _sfx: SfxManager

# --- 1. Chronicle / Manga Storyboard Layer ---
var _chronicle_root: Control
var _cg_stage: Control
var _map_bg: TextureRect
var _cg_bg: TextureRect
var _cg_vignette: ColorRect
var _cg_letterbox_top: ColorRect
var _cg_letterbox_bot: ColorRect
var _chronicle_center_box: VBoxContainer
var _chronicle_tag: Label
var _chronicle_text: Label
var _cg_subtitle_panel: PanelContainer
var _cg_tag_lbl: Label
var _cg_sub_lbl: Label
var _chronicle_hint: Label
var _btn_skip: Button

# Camera-movement (Ken Burns) state
var _has_active_cg := false
var _cam_preset := "breathe"
var _cam_time := 0.0
var _cam_duration := 9.0
var _cam_start_scale := 1.04
var _cam_end_scale := 1.14
var _cam_start_offset := Vector2.ZERO
var _cam_end_offset := Vector2.ZERO

# Screen Shake & Flash Overlay
var _flash_rect: ColorRect
var _shake_intensity := 0.0
var _shake_decay := 36.0
var _shake_rng := RandomNumberGenerator.new()

# --- 2. Cinematic Letterbox + Portrait Dialogue Layer ---
var _letterbox_top: ColorRect
var _letterbox_bot: ColorRect
var _dialogue_root: Control
var _portrait_left: TextureRect
var _portrait_right: TextureRect
var _speaker_label: Label
var _body_label: Label
var _next_hint: Label

func _ready() -> void:
	layer = 20
	_shake_rng.randomize()
	_sfx = SfxManager.new()
	add_child(_sfx)
	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_load_portraits()
	_build_ui()
	_hide_all()

func _load_portraits() -> void:
	for id: String in ["ash", "lyra", "mia", "baldo", "wagner", "gareth", "kain", "luna", "dragon", "martha", "atie", "lorin"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		var sp_fallback: String = "res://assets/sprites/npc_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
		elif ResourceLoader.exists(sp_fallback):
			_portraits[id] = load(sp_fallback) as Texture2D

func _resolve_cg_texture(cg_id: String) -> Texture2D:
	if cg_id == "":
		return null
	if _cg_cache.has(cg_id):
		return _cg_cache[cg_id] as Texture2D
	var candidates: Array[String] = [
		"res://assets/textures/cg/" + cg_id + ".jpg",
		"res://assets/textures/cg/" + cg_id + ".png",
		"res://assets/textures/cg/" + cg_id + ".webp",
		"res://assets/textures/" + cg_id + ".jpg",
		"res://assets/textures/" + cg_id + ".png",
	]
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				_cg_cache[cg_id] = tex
				return tex
	return null

func _build_ui() -> void:
	# --- 1. Grand Worldbuilding Chronicle & Manga Storyboard Overlay ---
	_chronicle_root = Control.new()
	_chronicle_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chronicle_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_chronicle_root)

	var dark_bg := ColorRect.new()
	dark_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark_bg.color = Color(0.02, 0.02, 0.04, 1.0)
	_chronicle_root.add_child(dark_bg)

	# Clipped stage for Ken Burns camera pan/zoom & screen shake
	_cg_stage = Control.new()
	_cg_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_stage.clip_contents = true
	_chronicle_root.add_child(_cg_stage)

	_map_bg = TextureRect.new()
	_map_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map_bg.modulate = Color(0.92, 0.88, 0.82, 0.68)
	if ResourceLoader.exists("res://assets/textures/aethelan-world-map.webp"):
		_map_bg.texture = load("res://assets/textures/aethelan-world-map.webp") as Texture2D
	if ResourceLoader.exists("res://shaders/hd2d_world_map_fx.gdshader"):
		var map_mat := ShaderMaterial.new()
		map_mat.shader = load("res://shaders/hd2d_world_map_fx.gdshader") as Shader
		_map_bg.material = map_mat
	_cg_stage.add_child(_map_bg)

	_cg_bg = TextureRect.new()
	_cg_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cg_bg.visible = false
	_cg_stage.add_child(_cg_bg)

	_cg_vignette = ColorRect.new()
	_cg_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_vignette.color = Color(0.02, 0.02, 0.05, 0.36)
	_cg_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chronicle_root.add_child(_cg_vignette)

	# Cinema letterbox bars for Manga CG mode
	_cg_letterbox_top = ColorRect.new()
	_cg_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cg_letterbox_top.offset_bottom = 64
	_cg_letterbox_top.color = Color(0.015, 0.015, 0.03, 0.96)
	_cg_letterbox_top.visible = false
	_chronicle_root.add_child(_cg_letterbox_top)

	_cg_letterbox_bot = ColorRect.new()
	_cg_letterbox_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cg_letterbox_bot.offset_top = -236
	_cg_letterbox_bot.color = Color(0.015, 0.015, 0.03, 0.90)
	_cg_letterbox_bot.visible = false
	_chronicle_root.add_child(_cg_letterbox_bot)

	# Classic centered chronicle container (used when no CG is assigned)
	_chronicle_center_box = VBoxContainer.new()
	_chronicle_center_box.set_anchors_preset(Control.PRESET_CENTER)
	_chronicle_center_box.offset_left = -640
	_chronicle_center_box.offset_right = 640
	_chronicle_center_box.offset_top = -170
	_chronicle_center_box.offset_bottom = 170
	_chronicle_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_chronicle_center_box.add_theme_constant_override("separation", 24)
	_chronicle_root.add_child(_chronicle_center_box)

	_chronicle_tag = Label.new()
	_chronicle_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chronicle_tag.add_theme_color_override("font_color", Color(0.92, 0.78, 0.48, 0.94))
	_chronicle_tag.add_theme_font_size_override("font_size", 30)
	if font_resource != null:
		_chronicle_tag.add_theme_font_override("font", font_resource)
	_chronicle_center_box.add_child(_chronicle_tag)

	_chronicle_text = Label.new()
	_chronicle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chronicle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chronicle_text.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88, 1.0))
	_chronicle_text.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.92))
	_chronicle_text.add_theme_constant_override("outline_size", 4)
	_chronicle_text.add_theme_constant_override("line_spacing", 14)
	_chronicle_text.add_theme_font_size_override("font_size", 38)
	if font_resource != null:
		_chronicle_text.add_theme_font_override("font", font_resource)
	_chronicle_center_box.add_child(_chronicle_text)

	# Cinema bottom subtitle band (used when Manga CG is active — mobile-readable 32px)
	_cg_subtitle_panel = PanelContainer.new()
	_cg_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cg_subtitle_panel.offset_left = 72
	_cg_subtitle_panel.offset_right = -72
	_cg_subtitle_panel.offset_top = -224
	_cg_subtitle_panel.offset_bottom = -42
	var sub_style := StyleBoxFlat.new()
	sub_style.bg_color = Color(0.03, 0.03, 0.06, 0.84)
	sub_style.border_color = Color(0.90, 0.76, 0.46, 0.62)
	sub_style.border_width_top = 2
	sub_style.set_corner_radius_all(6)
	sub_style.content_margin_left = 34
	sub_style.content_margin_right = 34
	sub_style.content_margin_top = 16
	sub_style.content_margin_bottom = 16
	_cg_subtitle_panel.add_theme_stylebox_override("panel", sub_style)
	_cg_subtitle_panel.visible = false
	_chronicle_root.add_child(_cg_subtitle_panel)

	var sub_vbox := VBoxContainer.new()
	sub_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_vbox.add_theme_constant_override("separation", 8)
	_cg_subtitle_panel.add_child(sub_vbox)

	_cg_tag_lbl = Label.new()
	_cg_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cg_tag_lbl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.50, 0.98))
	_cg_tag_lbl.add_theme_font_size_override("font_size", 28)
	if font_resource != null:
		_cg_tag_lbl.add_theme_font_override("font", font_resource)
	sub_vbox.add_child(_cg_tag_lbl)

	_cg_sub_lbl = Label.new()
	_cg_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cg_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cg_sub_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.91, 1.0))
	_cg_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.95))
	_cg_sub_lbl.add_theme_constant_override("outline_size", 4)
	_cg_sub_lbl.add_theme_constant_override("line_spacing", 10)
	_cg_sub_lbl.add_theme_font_size_override("font_size", 32)
	if font_resource != null:
		_cg_sub_lbl.add_theme_font_override("font", font_resource)
	sub_vbox.add_child(_cg_sub_lbl)

	_chronicle_hint = Label.new()
	_chronicle_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_chronicle_hint.offset_left = -460
	_chronicle_hint.offset_right = -44
	_chronicle_hint.offset_top = -38
	_chronicle_hint.offset_bottom = -8
	_chronicle_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chronicle_hint.text = "点击画面继续  ·  Esc 跳过"
	_chronicle_hint.add_theme_color_override("font_color", Color(0.86, 0.80, 0.68, 0.88))
	_chronicle_hint.add_theme_font_size_override("font_size", 24)
	if font_resource != null:
		_chronicle_hint.add_theme_font_override("font", font_resource)
	_chronicle_root.add_child(_chronicle_hint)

	# Touch-friendly Skip button (top-right, ideal for iPhone/iPad)
	_btn_skip = Button.new()
	_btn_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_skip.offset_left = -184
	_btn_skip.offset_right = -32
	_btn_skip.offset_top = 14
	_btn_skip.offset_bottom = 62
	_btn_skip.text = "跳过 ⏭"
	var skip_style := StyleBoxFlat.new()
	skip_style.bg_color = Color(0.08, 0.08, 0.12, 0.84)
	skip_style.border_color = Color(0.88, 0.74, 0.46, 0.78)
	skip_style.set_border_width_all(2)
	skip_style.set_corner_radius_all(8)
	_btn_skip.add_theme_stylebox_override("normal", skip_style)
	_btn_skip.add_theme_color_override("font_color", Color(0.98, 0.90, 0.72, 0.98))
	_btn_skip.add_theme_font_size_override("font_size", 26)
	if font_resource != null:
		_btn_skip.add_theme_font_override("font", font_resource)
	_btn_skip.pressed.connect(_finish_all)
	_chronicle_root.add_child(_btn_skip)

	# --- 2. Cinematic Letterbox + Portrait Dialogue Overlay (Mobile-First Readable Layout) ---
	_dialogue_root = Control.new()
	_dialogue_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_dialogue_root)

	_letterbox_top = ColorRect.new()
	_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_letterbox_top.offset_bottom = 58
	_letterbox_top.color = Color(0.02, 0.02, 0.04, 0.94)
	_dialogue_root.add_child(_letterbox_top)

	_letterbox_bot = ColorRect.new()
	_letterbox_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_letterbox_bot.offset_top = -58
	_letterbox_bot.color = Color(0.02, 0.02, 0.04, 0.94)
	_dialogue_root.add_child(_letterbox_bot)

	_portrait_left = TextureRect.new()
	_portrait_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_portrait_left.offset_left = 36
	_portrait_left.offset_right = 676
	_portrait_left.offset_top = -890
	_portrait_left.offset_bottom = -250
	_portrait_left.pivot_offset = Vector2(320.0, 640.0)
	_portrait_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dialogue_root.add_child(_portrait_left)

	_portrait_right = TextureRect.new()
	_portrait_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_portrait_right.offset_left = -676
	_portrait_right.offset_right = -36
	_portrait_right.offset_top = -890
	_portrait_right.offset_bottom = -250
	_portrait_right.pivot_offset = Vector2(320.0, 640.0)
	_portrait_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_right.flip_h = true
	_dialogue_root.add_child(_portrait_right)

	var dialog_panel := PanelContainer.new()
	dialog_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialog_panel.offset_left = 88
	dialog_panel.offset_right = -88
	dialog_panel.offset_top = -304
	dialog_panel.offset_bottom = -34
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.045, 0.085, 0.94)
	style.border_color = Color(0.90, 0.76, 0.46, 0.86)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 40
	style.content_margin_right = 40
	style.content_margin_top = 22
	style.content_margin_bottom = 20
	style.shadow_color = Color(0, 0, 0, 0.72)
	style.shadow_size = 18
	dialog_panel.add_theme_stylebox_override("panel", style)
	_dialogue_root.add_child(dialog_panel)

	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 12)
	dialog_panel.add_child(dbox)

	_speaker_label = Label.new()
	_speaker_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52, 1.0))
	_speaker_label.add_theme_font_size_override("font_size", 34)
	if font_resource != null:
		_speaker_label.add_theme_font_override("font", font_resource)
	dbox.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 1.0))
	_body_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.90))
	_body_label.add_theme_constant_override("outline_size", 2)
	_body_label.add_theme_constant_override("line_spacing", 10)
	_body_label.add_theme_font_size_override("font_size", 32)
	if font_resource != null:
		_body_label.add_theme_font_override("font", font_resource)
	dbox.add_child(_body_label)

	_next_hint = Label.new()
	_next_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_hint.text = "▼ 点击继续"
	_next_hint.add_theme_color_override("font_color", Color(0.96, 0.82, 0.50, 0.92))
	_next_hint.add_theme_font_size_override("font_size", 26)
	if font_resource != null:
		_next_hint.add_theme_font_override("font", font_resource)
	dbox.add_child(_next_hint)

	# --- 3. Full-Screen Lightning / Starlight Flash Overlay ---
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

func _hide_all() -> void:
	_chronicle_root.visible = false
	_dialogue_root.visible = false
	_flash_rect.color.a = 0.0
	_shake_intensity = 0.0

func start_story(json_path: String) -> void:
	if not FileAccess.file_exists(json_path):
		push_warning("Story file not found: " + json_path)
		sequence_finished.emit()
		return
	var raw := FileAccess.get_file_as_string(json_path)
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		sequence_finished.emit()
		return

	_chronicle_lines = data.get("chronicle", [])
	_dialogue_lines = data.get("dialogue", [])
	_epilogue_lines = data.get("epilogue_chronicle", [])
	_index = 0
	if not _chronicle_lines.is_empty():
		_phase = 1
		_chronicle_root.visible = true
		_chronicle_root.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_chronicle_root, "modulate:a", 1.0, 0.70)
		_show_chronicle_line()
	elif not _dialogue_lines.is_empty():
		_begin_dialogue_phase()
	else:
		sequence_finished.emit()

func _configure_camera_motion(preset: String) -> void:
	_cam_preset = preset
	_cam_time = 0.0
	_cam_duration = 8.5
	match preset:
		"pan_right_zoom":
			_cam_start_scale = 1.14
			_cam_end_scale = 1.22
			_cam_start_offset = Vector2(46.0, 0.0)
			_cam_end_offset = Vector2(-46.0, -10.0)
		"push_in_fast":
			_cam_duration = 5.5
			_cam_start_scale = 1.06
			_cam_end_scale = 1.26
			_cam_start_offset = Vector2(0.0, 26.0)
			_cam_end_offset = Vector2(0.0, -28.0)
		"pull_out_epic":
			_cam_duration = 7.0
			_cam_start_scale = 1.24
			_cam_end_scale = 1.05
			_cam_start_offset = Vector2(0.0, -14.0)
			_cam_end_offset = Vector2(0.0, 8.0)
		"pan_up_zoom":
			_cam_start_scale = 1.12
			_cam_end_scale = 1.22
			_cam_start_offset = Vector2(0.0, 44.0)
			_cam_end_offset = Vector2(0.0, -34.0)
		"pan_left_zoom":
			_cam_start_scale = 1.16
			_cam_end_scale = 1.24
			_cam_start_offset = Vector2(-52.0, -12.0)
			_cam_end_offset = Vector2(44.0, 14.0)
		"slow_push_center":
			_cam_duration = 9.0
			_cam_start_scale = 1.04
			_cam_end_scale = 1.18
			_cam_start_offset = Vector2(0.0, 4.0)
			_cam_end_offset = Vector2(0.0, -8.0)
		_:
			_cam_start_scale = 1.04
			_cam_end_scale = 1.10
			_cam_start_offset = Vector2.ZERO
			_cam_end_offset = Vector2.ZERO

func _trigger_item_fx(item: Dictionary) -> void:
	var flash_kind: String = str(item.get("flash", ""))
	if flash_kind != "":
		var col := Color(1.0, 1.0, 1.0, 0.82)
		match flash_kind:
			"crimson":
				col = Color(0.95, 0.18, 0.22, 0.72)
			"cyan":
				col = Color(0.52, 0.88, 1.0, 0.78)
			"gold":
				col = Color(1.0, 0.86, 0.45, 0.76)
		_flash_rect.color = col
		var ftw := create_tween()
		ftw.tween_property(_flash_rect, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var shake_val: float = float(item.get("shake", 0.0))
	if shake_val > 0.0:
		_shake_intensity = maxf(_shake_intensity, shake_val)

	var sfx_kind: String = str(item.get("sfx", ""))
	if sfx_kind != "" and _sfx != null:
		match sfx_kind:
			"thunder":
				_sfx.play_thunder()
			"slash":
				_sfx.play_slash()
			"boom":
				_sfx.play_boom()
			"cutin":
				_sfx.play_ultimate_cutin()
			"heal":
				_sfx.play_heal()
			"chime":
				_sfx.play_turn_chime()

func _show_chronicle_line() -> void:
	var src: Array = _epilogue_lines if _phase == 3 else _chronicle_lines
	var item: Dictionary = src[_index]
	var tag_str: String = "◆  " + str(item.get("chapter_tag", "")) + "  ◆"
	_full_text = str(item.get("text", ""))
	_visible_chars = 0.0
	_typing = true

	var cg_id: String = str(item.get("cg", ""))
	var cg_tex: Texture2D = _resolve_cg_texture(cg_id)
	var cam_preset: String = str(item.get("cam", "breathe"))
	_configure_camera_motion(cam_preset)

	if cg_tex != null:
		_has_active_cg = true
		_map_bg.visible = false
		_cg_bg.visible = true
		_cg_bg.texture = cg_tex
		_cg_bg.modulate = Color(1.0, 1.0, 1.0, 0.0)
		var cg_tw := create_tween()
		cg_tw.tween_property(_cg_bg, "modulate:a", 1.0, 0.55)
		_cg_vignette.color = Color(0.01, 0.01, 0.03, 0.14)
		_cg_letterbox_top.visible = true
		_cg_letterbox_bot.visible = true
		_chronicle_center_box.visible = false
		_cg_subtitle_panel.visible = true
		_cg_tag_lbl.text = tag_str
		_cg_sub_lbl.text = _full_text
		_cg_sub_lbl.visible_characters = 0
	else:
		_has_active_cg = false
		_cg_bg.visible = false
		_map_bg.visible = true
		# Apply subtle tint if a CG was requested but not yet imported on disk
		var fallback_tint: String = str(item.get("tint", ""))
		match fallback_tint:
			"crimson":
				_map_bg.modulate = Color(0.95, 0.52, 0.48, 0.72)
			"cyan":
				_map_bg.modulate = Color(0.58, 0.84, 0.98, 0.72)
			"dark":
				_map_bg.modulate = Color(0.55, 0.56, 0.68, 0.65)
			_:
				_map_bg.modulate = Color(0.92, 0.88, 0.82, 0.68)
		_cg_vignette.color = Color(0.02, 0.02, 0.05, 0.36)
		_cg_letterbox_top.visible = false
		_cg_letterbox_bot.visible = false
		_cg_subtitle_panel.visible = false
		_chronicle_center_box.visible = true
		_chronicle_tag.text = tag_str
		_chronicle_text.text = _full_text
		_chronicle_text.visible_characters = 0

	_trigger_item_fx(item)

func _begin_dialogue_phase() -> void:
	_phase = 2
	_index = 0
	_portrait_left.texture = null
	_portrait_right.texture = null
	var tw := create_tween()
	if _chronicle_root.visible:
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.65)
		tw.tween_callback(func(): _chronicle_root.visible = false)
	tw.tween_callback(func():
		_dialogue_root.visible = true
		_dialogue_root.modulate.a = 0.0
		_show_dialogue_line()
	)
	tw.tween_property(_dialogue_root, "modulate:a", 1.0, 0.42)

func _show_dialogue_line() -> void:
	var item: Dictionary = _dialogue_lines[_index]
	_speaker_label.text = "◆ " + str(item.get("speaker", ""))
	_full_text = str(item.get("text", ""))
	_body_label.text = _full_text
	_body_label.visible_characters = 0
	_visible_chars = 0.0
	_typing = true
	_next_hint.visible = false

	var pid: String = str(item.get("portrait", ""))
	var side: String = str(item.get("side", "left"))
	var tex: Texture2D = _portraits.get(pid, null)
	var focus_tw := create_tween().set_parallel(true)
	if side == "left":
		if tex != null:
			_portrait_left.texture = tex
		_portrait_left.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_portrait_right.modulate = Color(0.55, 0.55, 0.62, 0.72) if _portrait_right.texture != null else Color(1, 1, 1, 0)
		focus_tw.tween_property(_portrait_left, "scale", Vector2(1.04, 1.04), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		focus_tw.tween_property(_portrait_right, "scale", Vector2(0.95, 0.95), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		if tex != null:
			_portrait_right.texture = tex
		_portrait_right.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_portrait_left.modulate = Color(0.55, 0.55, 0.62, 0.72) if _portrait_left.texture != null else Color(1, 1, 1, 0)
		focus_tw.tween_property(_portrait_right, "scale", Vector2(1.04, 1.04), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		focus_tw.tween_property(_portrait_left, "scale", Vector2(0.95, 0.95), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_trigger_item_fx(item)

func _active_chronicle_label() -> Label:
	return _cg_sub_lbl if _has_active_cg else _chronicle_text

func _process(delta: float) -> void:
	if _phase == 0:
		return

	# Update screen shake
	if _shake_intensity > 0.1:
		var ox: float = _shake_rng.randf_range(-_shake_intensity, _shake_intensity)
		var oy: float = _shake_rng.randf_range(-_shake_intensity, _shake_intensity)
		if _phase == 1 or _phase == 3:
			_cg_stage.position = Vector2(ox, oy)
		else:
			_dialogue_root.position = Vector2(ox, oy)
		_shake_intensity = maxf(0.0, _shake_intensity - _shake_decay * delta)
	else:
		_cg_stage.position = Vector2.ZERO
		_dialogue_root.position = Vector2.ZERO

	# Update Ken Burns camera movement on active visual layer
	if _phase == 1 or _phase == 3:
		_cam_time += delta
		var active_rect: TextureRect = _cg_bg if _has_active_cg else _map_bg
		active_rect.pivot_offset = active_rect.size * 0.5
		if _cam_preset == "breathe":
			var sc: float = 1.05 + sin(_cam_time * 0.18) * 0.04
			active_rect.scale = Vector2(sc, sc)
			active_rect.position = Vector2.ZERO
		else:
			var t: float = clampf(_cam_time / maxf(_cam_duration, 0.1), 0.0, 1.0)
			# Smooth ease-out curve for cinematic feel
			var eased: float = 1.0 - pow(1.0 - t, 2.2)
			var sc: float = lerpf(_cam_start_scale, _cam_end_scale, eased)
			active_rect.scale = Vector2(sc, sc)
			active_rect.position = _cam_start_offset.lerp(_cam_end_offset, eased)

	if _typing:
		var is_chron: bool = (_phase == 1 or _phase == 3)
		var speed: float = 28.0 if is_chron else 42.0
		_visible_chars += delta * speed
		var target_lbl: Label = _active_chronicle_label() if is_chron else _body_label
		if int(_visible_chars) >= _full_text.length():
			target_lbl.visible_characters = -1
			_typing = false
			if _phase == 2:
				_next_hint.visible = true
		else:
			target_lbl.visible_characters = int(_visible_chars)

func _input(event: InputEvent) -> void:
	if _phase == 0:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish_all()
		return
	var click_advance: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			# Let the Skip button handle its own click
			if _chronicle_root.visible and _btn_skip.visible and _btn_skip.get_global_rect().has_point(mb.position):
				return
			click_advance = true
	var advance: bool = event.is_action_pressed("ui_accept") or click_advance
	if not advance:
		return
	get_viewport().set_input_as_handled()

	var is_chron: bool = (_phase == 1 or _phase == 3)
	if _typing:
		var target_lbl: Label = _active_chronicle_label() if is_chron else _body_label
		target_lbl.visible_characters = -1
		_typing = false
		if _phase == 2:
			_next_hint.visible = true
		return

	_index += 1
	if _phase == 1:
		if _index < _chronicle_lines.size():
			_show_chronicle_line()
		elif not _dialogue_lines.is_empty():
			_begin_dialogue_phase()
		else:
			_finish_all()
	elif _phase == 2:
		if _index < _dialogue_lines.size():
			_show_dialogue_line()
		elif not _epilogue_lines.is_empty():
			_begin_epilogue_chronicle()
		else:
			_finish_all()
	elif _phase == 3:
		if _index < _epilogue_lines.size():
			_show_chronicle_line()
		else:
			_finish_all()

func _begin_epilogue_chronicle() -> void:
	_phase = 3
	_index = 0
	var tw := create_tween()
	if _dialogue_root.visible:
		tw.tween_property(_dialogue_root, "modulate:a", 0.0, 0.5)
		tw.tween_callback(func(): _dialogue_root.visible = false)
	tw.tween_callback(func():
		_chronicle_root.visible = true
		_chronicle_root.modulate.a = 0.0
		_show_chronicle_line()
	)
	tw.tween_property(_chronicle_root, "modulate:a", 1.0, 0.6)

func _finish_all() -> void:
	_phase = 0
	_shake_intensity = 0.0
	_cg_stage.position = Vector2.ZERO
	_dialogue_root.position = Vector2.ZERO
	var tw := create_tween()
	if _chronicle_root.visible:
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.45)
	if _dialogue_root.visible:
		tw.tween_property(_dialogue_root, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		_hide_all()
		sequence_finished.emit()
	)
