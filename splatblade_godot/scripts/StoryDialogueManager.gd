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

# UI Nodes built programmatically for clean modularity
var _chronicle_root: Control
var _map_bg: TextureRect
var _chronicle_tag: Label
var _chronicle_text: Label
var _chronicle_hint: Label

var _letterbox_top: ColorRect
var _letterbox_bot: ColorRect
var _dialogue_root: Control
var _portrait_left: TextureRect
var _portrait_right: TextureRect
var _speaker_label: Label
var _body_label: Label
var _next_hint: Label
var _map_zoom_time := 0.0

func _ready() -> void:
	layer = 20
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

func _build_ui() -> void:
	# --- 1. Grand Worldbuilding Chronicle Overlay ---
	_chronicle_root = Control.new()
	_chronicle_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chronicle_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_chronicle_root)

	var dark_bg := ColorRect.new()
	dark_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark_bg.color = Color(0.03, 0.03, 0.06, 1.0)
	_chronicle_root.add_child(dark_bg)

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
	_chronicle_root.add_child(_map_bg)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.02, 0.02, 0.05, 0.36)
	_chronicle_root.add_child(vignette)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -520
	vbox.offset_right = 520
	vbox.offset_top = -130
	vbox.offset_bottom = 130
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	_chronicle_root.add_child(vbox)

	_chronicle_tag = Label.new()
	_chronicle_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chronicle_tag.add_theme_color_override("font_color", Color(0.92, 0.78, 0.48, 0.92))
	_chronicle_tag.add_theme_font_size_override("font_size", 22)
	if font_resource != null:
		_chronicle_tag.add_theme_font_override("font", font_resource)
	vbox.add_child(_chronicle_tag)

	_chronicle_text = Label.new()
	_chronicle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chronicle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chronicle_text.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88, 1.0))
	_chronicle_text.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.9))
	_chronicle_text.add_theme_constant_override("outline_size", 3)
	_chronicle_text.add_theme_constant_override("line_spacing", 12)
	_chronicle_text.add_theme_font_size_override("font_size", 32)
	if font_resource != null:
		_chronicle_text.add_theme_font_override("font", font_resource)
	vbox.add_child(_chronicle_text)

	_chronicle_hint = Label.new()
	_chronicle_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_chronicle_hint.offset_left = -380
	_chronicle_hint.offset_right = -48
	_chronicle_hint.offset_top = -64
	_chronicle_hint.offset_bottom = -28
	_chronicle_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chronicle_hint.text = "点击或按 Space 继续  ·  Esc 跳过序幕"
	_chronicle_hint.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66, 0.78))
	_chronicle_hint.add_theme_font_size_override("font_size", 17)
	if font_resource != null:
		_chronicle_hint.add_theme_font_override("font", font_resource)
	_chronicle_root.add_child(_chronicle_hint)

	# --- 2. Cinematic Letterbox + Portrait Dialogue Overlay ---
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
	_portrait_left.offset_left = 72
	_portrait_left.offset_right = 472
	_portrait_left.offset_top = -590
	_portrait_left.offset_bottom = -190
	_portrait_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dialogue_root.add_child(_portrait_left)

	_portrait_right = TextureRect.new()
	_portrait_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_portrait_right.offset_left = -472
	_portrait_right.offset_right = -72
	_portrait_right.offset_top = -590
	_portrait_right.offset_bottom = -190
	_portrait_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_right.flip_h = true
	_dialogue_root.add_child(_portrait_right)

	var dialog_panel := PanelContainer.new()
	dialog_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialog_panel.offset_left = 140
	dialog_panel.offset_right = -140
	dialog_panel.offset_top = -235
	dialog_panel.offset_bottom = -42
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.09, 0.88)
	style.border_color = Color(0.88, 0.74, 0.46, 0.75)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	style.shadow_color = Color(0, 0, 0, 0.65)
	style.shadow_size = 16
	dialog_panel.add_theme_stylebox_override("panel", style)
	_dialogue_root.add_child(dialog_panel)

	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 10)
	dialog_panel.add_child(dbox)

	_speaker_label = Label.new()
	_speaker_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52, 1.0))
	_speaker_label.add_theme_font_size_override("font_size", 25)
	if font_resource != null:
		_speaker_label.add_theme_font_override("font", font_resource)
	dbox.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89, 1.0))
	_body_label.add_theme_constant_override("line_spacing", 8)
	_body_label.add_theme_font_size_override("font_size", 23)
	if font_resource != null:
		_body_label.add_theme_font_override("font", font_resource)
	dbox.add_child(_body_label)

	_next_hint = Label.new()
	_next_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_hint.text = "▼ 继续"
	_next_hint.add_theme_color_override("font_color", Color(0.94, 0.80, 0.50, 0.88))
	_next_hint.add_theme_font_size_override("font_size", 16)
	if font_resource != null:
		_next_hint.add_theme_font_override("font", font_resource)
	dbox.add_child(_next_hint)

func _hide_all() -> void:
	_chronicle_root.visible = false
	_dialogue_root.visible = false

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
		tw.tween_property(_chronicle_root, "modulate:a", 1.0, 0.75)
		_show_chronicle_line()
	elif not _dialogue_lines.is_empty():
		_begin_dialogue_phase()
	else:
		sequence_finished.emit()

func _show_chronicle_line() -> void:
	var src: Array = _epilogue_lines if _phase == 3 else _chronicle_lines
	var item: Dictionary = src[_index]
	_chronicle_tag.text = "◆  " + str(item.get("chapter_tag", "")) + "  ◆"
	_full_text = str(item.get("text", ""))
	_chronicle_text.text = _full_text
	_chronicle_text.visible_characters = 0
	_visible_chars = 0.0
	_typing = true

func _begin_dialogue_phase() -> void:
	_phase = 2
	_index = 0
	_portrait_left.texture = null
	_portrait_right.texture = null
	var tw := create_tween()
	if _chronicle_root.visible:
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.7)
		tw.tween_callback(func(): _chronicle_root.visible = false)
	tw.tween_callback(func():
		_dialogue_root.visible = true
		_dialogue_root.modulate.a = 0.0
		_show_dialogue_line()
	)
	tw.tween_property(_dialogue_root, "modulate:a", 1.0, 0.45)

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
	if side == "left":
		if tex != null:
			_portrait_left.texture = tex
		_portrait_left.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_portrait_right.modulate = Color(0.55, 0.55, 0.62, 0.72) if _portrait_right.texture != null else Color(1, 1, 1, 0)
	else:
		if tex != null:
			_portrait_right.texture = tex
		_portrait_right.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_portrait_left.modulate = Color(0.55, 0.55, 0.62, 0.72) if _portrait_left.texture != null else Color(1, 1, 1, 0)

func _process(delta: float) -> void:
	if _phase == 0:
		return
	if _phase == 1 or _phase == 3:
		_map_zoom_time += delta
		var sc: float = 1.04 + sin(_map_zoom_time * 0.12) * 0.04
		_map_bg.scale = Vector2(sc, sc)
	if _typing:
		var is_chron: bool = (_phase == 1 or _phase == 3)
		var speed: float = 28.0 if is_chron else 40.0
		_visible_chars += delta * speed
		var target_lbl: Label = _chronicle_text if is_chron else _body_label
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
		click_advance = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	var advance: bool = event.is_action_pressed("ui_accept") or click_advance
	if not advance:
		return
	get_viewport().set_input_as_handled()

	var is_chron: bool = (_phase == 1 or _phase == 3)
	if _typing:
		var target_lbl: Label = _chronicle_text if is_chron else _body_label
		target_lbl.visible_characters = -1
		_typing = false
		if _phase == 2:
			_next_hint.visible = true
		return

	_index += 1
	if _phase == 1:
		if _index < _chronicle_lines.size():
			_show_chronicle_line()
		else:
			_begin_dialogue_phase()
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
	var tw := create_tween()
	if _chronicle_root.visible:
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.45)
	if _dialogue_root.visible:
		tw.tween_property(_dialogue_root, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		_hide_all()
		sequence_finished.emit()
	)
