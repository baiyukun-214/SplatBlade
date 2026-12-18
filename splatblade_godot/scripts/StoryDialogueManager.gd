extends CanvasLayer
class_name StoryDialogueManager

signal sequence_finished
signal chronicle_finished(story_data: Dictionary)
signal lcut_ambience_requested(track_id: String, fade_sec: float)
signal dialogue_fx_requested(fx_id: String, speaker: String)

@export var font_resource: Font
const STORY_FONT: Font = preload("res://assets/fonts/pixel_story.tres")

class _SkipRingControl extends Control:
	var progress: float = 0.0:
		set(v):
			progress = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.42
		draw_arc(center, radius, 0.0, TAU, 36, Color(0.88, 0.76, 0.48, 0.25), 2.5, true)
		if progress > 0.01:
			draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 42, Color(1.0, 0.88, 0.52, 0.98), 3.2, true)

var _story_data: Dictionary = {}
var _chronicle_lines: Array = []
var _dialogue_lines: Array = []
var _epilogue_lines: Array = []
var _phase := 0 # 0=idle, 1=chronicle, 2=dialogue, 3=epilogue_chronicle, 4=paused_for_live_entry
var _index := 0
var _full_text := ""
var _visible_chars := 0.0
var _typing := false
var _portraits: Dictionary = {}
var _cg_cache: Dictionary = {}
var _sfx: SfxManager

# --- Commercial Auto-Paced Cinema State ---
var _auto_paced := false
var _beat_elapsed := 0.0
var _beat_duration := 0.0
var _beat_video_driven := false
var _beat_video_finished := false
var _beat_mute_bgm := false
var _beat_last_line_at := -99.0
var _beat_timed_lines: Array = []
var _beat_line_idx := -1
var _beat_lcut_triggered := false
var _beat_lcut_lead := 0.0
var _beat_lcut_track := ""
var _beat_style := "legacy" # "epigraph" | "cinema_sub" | "legacy"
var _sub_fade_tween: Tween
var _epigraph_tween: Tween

# Hold-to-skip state (0.75s hold on Esc or Skip button prevents accidental skips)
const SKIP_HOLD_SEC: float = 0.75
var _skip_hold_time := 0.0
var _skip_btn_held := false

# --- 1. Chronicle / Cinema Storyboard Layer ---
var _chronicle_root: Control
var _cg_stage: Control
var _map_bg: TextureRect
var _cg_prev_bg: TextureRect
var _cg_bg: TextureRect
var _cg_video: VideoStreamPlayer
var _cg_video_active := false
var _cg_prev_tween: Tween
var _cg_video_fade: Tween
var _cg_bg_fade: Tween
var _cg_vignette: ColorRect
var _cg_letterbox_top: TextureRect
var _cg_letterbox_bot: TextureRect

# Legacy / Epigraph centered container
var _chronicle_center_box: VBoxContainer
var _chronicle_tag: Label
var _chronicle_text: Label

# Frameless bottom overlay for legacy JSON chapters (no heavy black panel)
var _cg_subtitle_panel: VBoxContainer
var _cg_tag_lbl: Label
var _cg_sub_lbl: Label

# Commercial Cinema Subtitle Layer (clean letterbox typography, zero heavy box)
var _cinema_sub_holder: Control
var _cinema_sub_lbl: Label
var _cinema_era_lbl: Label

# Hold-to-skip HUD (bottom-right discreet pill + golden ring)
var _skip_pill: HBoxContainer
var _skip_ring: _SkipRingControl
var _skip_label: Label
var _btn_skip: Button
var _chronicle_hint: Label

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
const Stage := preload("res://scripts/DialogueStage.gd")
var _dialogue_root: Stage
var _phase_fade: Tween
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
	_apply_safe_layout()
	get_viewport().size_changed.connect(_apply_safe_layout)
	_hide_all()
	# The story owns both the advancing tap and its controls, including on touch.
	GameState.register_exploration_modal(_dialogue_root)
	GameState.register_exploration_modal(_chronicle_root)
	_dialogue_root.skip.pressed.connect(_finish_all)

const PORTRAIT_EMOTIONS: Array[String] = ["neutral", "smile", "surprised", "angry", "sad", "determined"]

func _load_portraits() -> void:
	for id: String in ["ash", "lyra", "mia", "baldo", "wagner", "gareth", "kain", "luna", "dragon", "martha", "atie", "lorin", "guard_wounded"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		var sp_fallback: String = "res://assets/sprites/npc_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
		elif ResourceLoader.exists(sp_fallback):
			_portraits[id] = load(sp_fallback) as Texture2D
		for emo: String in PORTRAIT_EMOTIONS:
			var ep: String = "res://assets/portraits/portrait_" + id + "_" + emo + ".png"
			if ResourceLoader.exists(ep):
				_portraits[id + "_" + emo] = load(ep) as Texture2D

func _infer_emotion(text: String, explicit_emo: String) -> String:
	if explicit_emo != "":
		return explicit_emo
	if text.contains("？!") or text.contains("！？") or text.contains("什么") or text.contains("怎么会") or text.contains("小心") or text.contains("快看"):
		return "surprised"
	if text.contains("混蛋") or text.contains("闭嘴") or text.contains("绝不") or text.contains("住手") or text.contains("叛徒") or text.contains("跪伏") or text.contains("找死"):
		return "angry"
	if text.contains("对不起") or text.contains("抱歉") or text.contains("撑住") or text.contains("别死") or text.contains("好痛") or text.contains("害怕") or text.contains("哭"):
		return "sad"
	if text.contains("放心") or text.contains("太好了") or text.contains("哈哈") or text.contains("呵呵") or text.contains("微笑") or text.contains("欢迎"):
		return "smile"
	if text.contains("走吧") or text.contains("迎战") or text.contains("突围") or text.contains("守住") or text.contains("拔剑") or text.contains("开始") or text.contains("必须"):
		return "determined"
	return "neutral"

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

func _resolve_chronicle_video(cg_id: String) -> VideoStream:
	if cg_id == "":
		return null
	var path: String = "res://assets/videos/" + cg_id + ".ogv"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as VideoStream

func _layout_chronicle_video() -> void:
	if _cg_video == null:
		return
	var stage_size: Vector2 = _cg_stage.size
	if stage_size.x <= 1.0 or stage_size.y <= 1.0:
		stage_size = get_viewport().get_visible_rect().size
	var vw := 1280.0
	var vh := 720.0
	var vtex: Texture2D = _cg_video.get_video_texture()
	if vtex != null and vtex.get_width() > 0 and vtex.get_height() > 0:
		vw = float(vtex.get_width())
		vh = float(vtex.get_height())
	var cover: float = maxf(stage_size.x / vw, stage_size.y / vh)
	var draw_size := Vector2(vw * cover, vh * cover)
	_cg_video.size = draw_size
	_cg_video.position = (stage_size - draw_size) * 0.5
	_cg_video.scale = Vector2.ONE

func _stop_chronicle_video() -> void:
	if _cg_video == null:
		return
	if _cg_video.is_playing():
		_cg_video.stop()
	_cg_video.visible = false
	_cg_video_active = false

func _build_ui() -> void:
	# --- 1. Grand Worldbuilding Chronicle & Commercial Cinema Overlay ---
	_chronicle_root = Control.new()
	_chronicle_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chronicle_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_chronicle_root)

	var dark_bg := ColorRect.new()
	dark_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark_bg.color = Color(0.012, 0.012, 0.024, 1.0)
	_chronicle_root.add_child(dark_bg)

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

	_cg_prev_bg = TextureRect.new()
	_cg_prev_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_prev_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_prev_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cg_prev_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_prev_bg.visible = false
	_cg_stage.add_child(_cg_prev_bg)

	_cg_bg = TextureRect.new()
	_cg_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cg_bg.visible = false
	_cg_stage.add_child(_cg_bg)

	_cg_video = VideoStreamPlayer.new()
	_cg_video.expand = true
	_cg_video.loop = false
	_cg_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_video.visible = false
	_cg_video.finished.connect(_on_chronicle_video_finished)
	_cg_stage.add_child(_cg_video)

	_cg_vignette = ColorRect.new()
	_cg_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_vignette.color = Color(0.02, 0.02, 0.05, 0.36)
	_cg_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chronicle_root.add_child(_cg_vignette)

	# Soft top & bottom gradient scrims so full 16:9 CG artwork stays unobstructed
	var top_grad := Gradient.new()
	top_grad.colors = PackedColorArray([Color(0.01, 0.012, 0.025, 0.56), Color(0.01, 0.012, 0.025, 0.0)])
	var top_grad_tex := GradientTexture2D.new()
	top_grad_tex.gradient = top_grad
	top_grad_tex.fill_from = Vector2(0.5, 0.0)
	top_grad_tex.fill_to = Vector2(0.5, 1.0)
	top_grad_tex.width = 4
	top_grad_tex.height = 64

	_cg_letterbox_top = TextureRect.new()
	_cg_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cg_letterbox_top.offset_bottom = 76
	_cg_letterbox_top.texture = top_grad_tex
	_cg_letterbox_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_letterbox_top.visible = false
	_chronicle_root.add_child(_cg_letterbox_top)

	var bot_grad := Gradient.new()
	bot_grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	bot_grad.colors = PackedColorArray([
		Color(0.012, 0.014, 0.028, 0.0),
		Color(0.012, 0.014, 0.028, 0.34),
		Color(0.012, 0.014, 0.028, 0.78)
	])
	var bot_grad_tex := GradientTexture2D.new()
	bot_grad_tex.gradient = bot_grad
	bot_grad_tex.fill_from = Vector2(0.5, 0.0)
	bot_grad_tex.fill_to = Vector2(0.5, 1.0)
	bot_grad_tex.width = 4
	bot_grad_tex.height = 128

	_cg_letterbox_bot = TextureRect.new()
	_cg_letterbox_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cg_letterbox_bot.offset_top = -225
	_cg_letterbox_bot.texture = bot_grad_tex
	_cg_letterbox_bot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_letterbox_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_letterbox_bot.visible = false
	_chronicle_root.add_child(_cg_letterbox_bot)

	# Centered container (used by Cold Open Epigraph & legacy map-chronicle)
	_chronicle_center_box = VBoxContainer.new()
	_chronicle_center_box.set_anchors_preset(Control.PRESET_CENTER)
	_chronicle_center_box.offset_left = -660
	_chronicle_center_box.offset_right = 660
	_chronicle_center_box.offset_top = -170
	_chronicle_center_box.offset_bottom = 170
	_chronicle_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_chronicle_center_box.add_theme_constant_override("separation", 24)
	_chronicle_root.add_child(_chronicle_center_box)

	_chronicle_tag = Label.new()
	_chronicle_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chronicle_tag.add_theme_color_override("font_color", Color(0.92, 0.78, 0.48, 0.94))
	_chronicle_tag.add_theme_font_size_override("font_size", 28)
	if font_resource != null:
		_chronicle_tag.add_theme_font_override("font", font_resource)
	_chronicle_center_box.add_child(_chronicle_tag)

	_chronicle_text = Label.new()
	_chronicle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chronicle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chronicle_text.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	_chronicle_text.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.90))
	_chronicle_text.add_theme_constant_override("outline_size", 3)
	_chronicle_text.add_theme_constant_override("line_spacing", 18)
	_chronicle_text.add_theme_font_size_override("font_size", 36)
	_chronicle_text.add_theme_font_override("font", STORY_FONT)
	_chronicle_center_box.add_child(_chronicle_text)

	# Commercial Cinema Subtitle Layer (clean floating text over soft bottom gradient, raised for mobile safe area)
	_cinema_sub_holder = Control.new()
	_cinema_sub_holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cinema_sub_holder.offset_top = -205
	_cinema_sub_holder.offset_bottom = -64
	_cinema_sub_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_sub_holder.visible = false
	_chronicle_root.add_child(_cinema_sub_holder)

	_cinema_sub_lbl = Label.new()
	_cinema_sub_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema_sub_lbl.offset_left = 220
	_cinema_sub_lbl.offset_right = -240
	_cinema_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinema_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_cinema_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cinema_sub_lbl.add_theme_color_override("font_color", Color(0.99, 0.97, 0.92, 1.0))
	_cinema_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.92))
	_cinema_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	_cinema_sub_lbl.add_theme_constant_override("outline_size", 3)
	_cinema_sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_cinema_sub_lbl.add_theme_constant_override("line_spacing", 12)
	_cinema_sub_lbl.add_theme_font_size_override("font_size", 32)
	_cinema_sub_lbl.add_theme_font_override("font", STORY_FONT)
	_cinema_sub_holder.add_child(_cinema_sub_lbl)

	# Discreet top-left golden-gray era footnote (keeps bottom edge clean)
	_cinema_era_lbl = Label.new()
	_cinema_era_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_cinema_era_lbl.offset_left = 40
	_cinema_era_lbl.offset_right = 560
	_cinema_era_lbl.offset_top = 22
	_cinema_era_lbl.offset_bottom = 56
	_cinema_era_lbl.add_theme_color_override("font_color", Color(0.92, 0.82, 0.60, 0.86))
	_cinema_era_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.03, 0.92))
	_cinema_era_lbl.add_theme_constant_override("outline_size", 3)
	_cinema_era_lbl.add_theme_font_size_override("font_size", 21)
	if font_resource != null:
		_cinema_era_lbl.add_theme_font_override("font", font_resource)
	_cinema_era_lbl.visible = false
	_chronicle_root.add_child(_cinema_era_lbl)

	# Frameless floating subtitles for legacy chapters (no heavy box blocking CG, raised for mobile safe area)
	_cg_subtitle_panel = VBoxContainer.new()
	_cg_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cg_subtitle_panel.offset_left = 200
	_cg_subtitle_panel.offset_right = -220
	_cg_subtitle_panel.offset_top = -300
	_cg_subtitle_panel.offset_bottom = -64
	_cg_subtitle_panel.alignment = BoxContainer.ALIGNMENT_END
	_cg_subtitle_panel.add_theme_constant_override("separation", 6)
	_cg_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_subtitle_panel.visible = false
	_chronicle_root.add_child(_cg_subtitle_panel)

	_cg_tag_lbl = Label.new()
	_cg_tag_lbl.visible = false
	_cg_subtitle_panel.add_child(_cg_tag_lbl)

	_cg_sub_lbl = Label.new()
	_cg_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cg_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cg_sub_lbl.add_theme_color_override("font_color", Color(0.99, 0.97, 0.92, 1.0))
	_cg_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.92))
	_cg_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	_cg_sub_lbl.add_theme_constant_override("outline_size", 3)
	_cg_sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_cg_sub_lbl.add_theme_constant_override("line_spacing", 12)
	_cg_sub_lbl.add_theme_font_size_override("font_size", 32)
	_cg_sub_lbl.add_theme_font_override("font", STORY_FONT)
	_cg_subtitle_panel.add_child(_cg_sub_lbl)

	_chronicle_hint = Label.new()
	_chronicle_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_chronicle_hint.offset_left = -460
	_chronicle_hint.offset_right = -52
	_chronicle_hint.offset_top = -62
	_chronicle_hint.offset_bottom = -30
	_chronicle_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chronicle_hint.text = "点击画面继续  ·  Esc 跳过"
	_chronicle_hint.add_theme_color_override("font_color", Color(0.86, 0.80, 0.68, 0.72))
	_chronicle_hint.add_theme_font_size_override("font_size", 22)
	if font_resource != null:
		_chronicle_hint.add_theme_font_override("font", font_resource)
	_chronicle_root.add_child(_chronicle_hint)

	# Hold-to-skip indicator pill (bottom-right for auto-paced cinema mode)
	_skip_pill = HBoxContainer.new()
	_skip_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_pill.offset_left = -330
	_skip_pill.offset_right = -48
	_skip_pill.offset_top = -70
	_skip_pill.offset_bottom = -30
	_skip_pill.alignment = BoxContainer.ALIGNMENT_END
	_skip_pill.add_theme_constant_override("separation", 10)
	_skip_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_pill.visible = false
	_chronicle_root.add_child(_skip_pill)

	_skip_ring = _SkipRingControl.new()
	_skip_ring.custom_minimum_size = Vector2(28, 28)
	_skip_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_pill.add_child(_skip_ring)

	_skip_label = Label.new()
	_skip_label.text = "按住跳过" if OS.has_feature("mobile") else "长按 Esc / 按住跳过"
	_skip_label.add_theme_color_override("font_color", Color(0.86, 0.78, 0.60, 0.68))
	_skip_label.add_theme_font_size_override("font_size", 18)
	if font_resource != null:
		_skip_label.add_theme_font_override("font", font_resource)
	_skip_pill.add_child(_skip_label)

	# Touch-friendly Skip button (top-right: tap in legacy mode, hold in auto-paced mode)
	_btn_skip = Button.new()
	_btn_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_skip.offset_left = -188
	_btn_skip.offset_right = -32
	_btn_skip.offset_top = 18
	_btn_skip.offset_bottom = 64
	_btn_skip.text = "跳过 ⏭"
	var skip_style := StyleBoxFlat.new()
	skip_style.bg_color = Color(0.06, 0.06, 0.10, 0.64)
	skip_style.border_color = Color(0.88, 0.74, 0.46, 0.56)
	skip_style.set_border_width_all(1)
	skip_style.set_corner_radius_all(8)
	_btn_skip.add_theme_stylebox_override("normal", skip_style)
	_btn_skip.add_theme_color_override("font_color", Color(0.96, 0.88, 0.70, 0.88))
	_btn_skip.add_theme_font_size_override("font_size", 22)
	if font_resource != null:
		_btn_skip.add_theme_font_override("font", font_resource)
	_btn_skip.button_down.connect(_on_skip_btn_down)
	_btn_skip.button_up.connect(_on_skip_btn_up)
	_chronicle_root.add_child(_btn_skip)

	# --- 2. Cinematic Letterbox + Portrait Dialogue Overlay ---
	_dialogue_root = Stage.new()
	add_child(_dialogue_root)
	_portrait_left = _dialogue_root.left
	_portrait_right = _dialogue_root.right
	_speaker_label = _dialogue_root.speaker
	_body_label = _dialogue_root.body
	_next_hint = _dialogue_root.hint

	# --- 3. Full-Screen Lightning / Starlight Flash Overlay ---
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

func _apply_safe_layout() -> void:
	var pad_l: float = maxf(40.0, MobileTouchOverlay._pad_left)
	var pad_r: float = maxf(32.0, MobileTouchOverlay._pad_right)
	var pad_b: float = maxf(26.0, MobileTouchOverlay._pad_bottom)
	var sub_side: float = maxf(160.0, pad_l + 120.0)
	if _cinema_era_lbl != null:
		_cinema_era_lbl.offset_left = pad_l
		_cinema_era_lbl.offset_right = pad_l + 520.0
	if _cinema_sub_holder != null:
		_cinema_sub_holder.offset_bottom = -(pad_b + 38.0)
		_cinema_sub_holder.offset_top = -(pad_b + 186.0)
	if _cinema_sub_lbl != null:
		_cinema_sub_lbl.offset_left = sub_side
		_cinema_sub_lbl.offset_right = -sub_side
	if _cg_subtitle_panel != null:
		_cg_subtitle_panel.offset_left = sub_side
		_cg_subtitle_panel.offset_right = -sub_side
		_cg_subtitle_panel.offset_bottom = -(pad_b + 38.0)
		_cg_subtitle_panel.offset_top = -(pad_b + 276.0)
	if _btn_skip != null:
		_btn_skip.offset_right = -pad_r
		_btn_skip.offset_left = -(pad_r + 156.0)
	if _skip_pill != null:
		_skip_pill.offset_right = -(pad_r + 12.0)
		_skip_pill.offset_left = -(pad_r + 294.0)
		_skip_pill.offset_bottom = -(pad_b + 4.0)
		_skip_pill.offset_top = -(pad_b + 44.0)
	if _chronicle_hint != null:
		_chronicle_hint.offset_right = -(pad_r + 12.0)
		_chronicle_hint.offset_bottom = -(pad_b + 4.0)
		_chronicle_hint.offset_top = -(pad_b + 36.0)

func _stash_previous_cg_for_dissolve() -> void:
	if _cg_prev_bg == null:
		return
	if _cg_prev_tween != null and _cg_prev_tween.is_valid():
		_cg_prev_tween.kill()
	var prev_tex: Texture2D = null
	if _cg_video_active and _cg_video != null:
		var vtex := _cg_video.get_video_texture()
		if vtex != null:
			var vimg := vtex.get_image()
			if vimg != null and not vimg.is_empty():
				prev_tex = ImageTexture.create_from_image(vimg)
	if prev_tex == null and _cg_bg != null and _cg_bg.visible and _cg_bg.texture != null and _cg_bg.modulate.a > 0.15:
		prev_tex = _cg_bg.texture
		_cg_prev_bg.scale = _cg_bg.scale
		_cg_prev_bg.position = _cg_bg.position
		_cg_prev_bg.pivot_offset = _cg_bg.pivot_offset
	else:
		_cg_prev_bg.scale = Vector2.ONE
		_cg_prev_bg.position = Vector2.ZERO
	if prev_tex != null:
		_cg_prev_bg.texture = prev_tex
		_cg_prev_bg.visible = true
		_cg_prev_bg.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_cg_prev_tween = create_tween()
		_cg_prev_tween.tween_interval(0.32)
		_cg_prev_tween.tween_property(_cg_prev_bg, "modulate:a", 0.0, 0.34).set_trans(Tween.TRANS_SINE)
		_cg_prev_tween.tween_callback(func() -> void:
			_cg_prev_bg.visible = false
			_cg_prev_bg.texture = null
		)
	else:
		_cg_prev_bg.visible = false
		_cg_prev_bg.texture = null

func _kill_chronicle_tweens() -> void:
	for tw: Tween in [_cg_prev_tween, _cg_video_fade, _cg_bg_fade, _sub_fade_tween, _epigraph_tween]:
		if tw != null and tw.is_valid():
			tw.kill()

func _pulse_skip_hint() -> void:
	if _skip_pill == null or not _skip_pill.visible:
		return
	_skip_pill.modulate = Color(1.18, 1.12, 0.96, 1.0)
	var tw := create_tween()
	tw.tween_property(_skip_pill, "modulate", Color(1.0, 1.0, 1.0, 0.88), 0.55).set_trans(Tween.TRANS_SINE)

func _hide_all() -> void:
	_stop_chronicle_video()
	_kill_chronicle_tweens()
	if _cg_prev_bg != null:
		_cg_prev_bg.visible = false
		_cg_prev_bg.texture = null
	_chronicle_root.visible = false
	_dialogue_root.visible = false
	_flash_rect.color.a = 0.0
	_shake_intensity = 0.0
	_skip_hold_time = 0.0
	_skip_btn_held = false
	if _skip_ring != null:
		_skip_ring.progress = 0.0

func _on_skip_btn_down() -> void:
	if _auto_paced and _phase == 1:
		_skip_btn_held = true
		_pulse_skip_hint()
	else:
		_finish_all()

func _on_skip_btn_up() -> void:
	_skip_btn_held = false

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

	_story_data = data
	_auto_paced = bool(data.get("auto_paced", false))
	_chronicle_lines = data.get("chronicle", [])
	_dialogue_lines = data.get("dialogue", [])
	# Branch text lives beside the scene it changes. Older saves keep the shared script.
	if data.has("bridge_reply_lines"):
		var extra: Array=data.bridge_reply_lines.get(str(GameState.flags.get("bridge_reply","")),[])
		_dialogue_lines=extra+_dialogue_lines
	if data.has("rescue_entries"):
		var entry: String = GameState.rescue_entry()
		var key := "dark" if entry == "north" and GameState.depths_state.lights_cut else entry
		_dialogue_lines = data.rescue_entries.get(key, []) + _dialogue_lines
		if GameState.depths_state.fitter_safe:
			_dialogue_lines = data.get("fitter_lines", []) + _dialogue_lines
		if GameState.depths_state.get("pipe_answered", false):
			_dialogue_lines = data.get("pipe_reply", []) + _dialogue_lines
	if data.has("crew_lines"):
		var crew_key:=str(clampi(int(GameState.flags.get("mine_early_crews",0)),0,2))
		_dialogue_lines=data.crew_lines.get(crew_key,[])+_dialogue_lines
	if data.has("counter_lines"):
		var counter := str(GameState.flags.get("kain_counter",""))
		_dialogue_lines = data.counter_lines.get(counter,[]) + _dialogue_lines
	if data.has("shift_lines"):
		_dialogue_lines = data.shift_lines.get(GameState.shift_tag(), []) + _dialogue_lines
	if data.has("ice_passage"):
		var passage := preload("res://scripts/IcePassage.gd")
		var track := "rubbing" if passage.read_chart() else passage.choice()
		_dialogue_lines = data.ice_passage.get(track,[]) + _dialogue_lines
	if data.has("lake_lines"):
		var tone:=str(GameState.flags.get("lake_tone",""))
		_dialogue_lines=data.lake_lines.get(tone,[])+_dialogue_lines
	if data.has("skiff_lines"):
		var gift:=str(GameState.flags.get("rift_skiff",""))
		_dialogue_lines=_dialogue_lines+data.skiff_lines.get(gift,[])
	_epilogue_lines = data.get("epilogue_chronicle", [])
	_index = 0
	_skip_hold_time = 0.0
	_skip_btn_held = false

	var opening_bgm: String = str(data.get("opening_bgm", ""))
	if opening_bgm != "" and BgmManager != null:
		BgmManager.duck_bgm(0.0, 0.4)
		BgmManager.play_track(opening_bgm, 1.0)

	if not _chronicle_lines.is_empty():
		_phase = 1
		_chronicle_root.visible = true
		_chronicle_root.modulate.a = 0.0
		_chronicle_hint.visible = not _auto_paced
		_skip_pill.visible = _auto_paced
		_btn_skip.text = "按住跳过" if _auto_paced else "跳过 ⏭"
		var tw := create_tween()
		tw.tween_property(_chronicle_root, "modulate:a", 1.0, 0.55)
		_show_chronicle_line()
	elif not _dialogue_lines.is_empty():
		_begin_dialogue_phase()
	else:
		sequence_finished.emit()

func resume_dialogue_phase() -> void:
	if _phase != 4:
		return
	if not _dialogue_lines.is_empty():
		_begin_dialogue_phase()
	else:
		_finish_all()

func _configure_camera_motion(preset: String, duration_override: float = 0.0) -> void:
	_cam_preset = preset
	_cam_time = 0.0
	_cam_duration = duration_override if duration_override > 0.5 else 8.5
	match preset:
		"pan_right_zoom":
			_cam_start_scale = 1.03
			_cam_end_scale = 1.10
			_cam_start_offset = Vector2(24.0, 0.0)
			_cam_end_offset = Vector2(-24.0, -6.0)
		"push_in_fast":
			if duration_override <= 0.5:
				_cam_duration = 5.5
			_cam_start_scale = 1.02
			_cam_end_scale = 1.13
			_cam_start_offset = Vector2(0.0, 12.0)
			_cam_end_offset = Vector2(0.0, -14.0)
		"pull_out_epic":
			if duration_override <= 0.5:
				_cam_duration = 7.0
			_cam_start_scale = 1.11
			_cam_end_scale = 1.01
			_cam_start_offset = Vector2(0.0, -8.0)
			_cam_end_offset = Vector2(0.0, 4.0)
		"pan_up_zoom":
			_cam_start_scale = 1.04
			_cam_end_scale = 1.10
			_cam_start_offset = Vector2(0.0, 20.0)
			_cam_end_offset = Vector2(0.0, -16.0)
		"pan_left_zoom":
			_cam_start_scale = 1.04
			_cam_end_scale = 1.10
			_cam_start_offset = Vector2(-26.0, -6.0)
			_cam_end_offset = Vector2(22.0, 6.0)
		"slow_push_center":
			if duration_override <= 0.5:
				_cam_duration = 8.0
			_cam_start_scale = 1.01
			_cam_end_scale = 1.08
			_cam_start_offset = Vector2(0.0, 2.0)
			_cam_end_offset = Vector2(0.0, -4.0)
		_:
			_cam_start_scale = 1.01
			_cam_end_scale = 1.05
			_cam_start_offset = Vector2.ZERO
			_cam_end_offset = Vector2.ZERO

func _trigger_item_fx(item: Dictionary) -> void:
	var flash_kind: String = str(item.get("flash", ""))
	if flash_kind != "" and not GameState.low_flash:
		var col := Color(1.0, 1.0, 1.0, 0.78)
		match flash_kind:
			"crimson":
				col = Color(0.95, 0.18, 0.22, 0.58)
			"cyan":
				col = Color(0.52, 0.88, 1.0, 0.62)
			"gold":
				col = Color(1.0, 0.86, 0.45, 0.64)
		_flash_rect.color = col
		var ftw := create_tween()
		ftw.tween_property(_flash_rect, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var shake_val: float = float(item.get("shake", 0.0))
	if shake_val > 0.0 and not GameState.low_flash:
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
			"crystal_crack":
				_sfx.play_crystal_crack()
			"crystal_shatter":
				_sfx.play_crystal_shatter()
			"flare_launch":
				_sfx.play_flare_launch()
			"rail_signal":
				_sfx.play_rail_signal()
			"ember_pulse":
				_sfx.play_ember_pulse()

func _show_chronicle_line() -> void:
	var src: Array = _epilogue_lines if _phase == 3 else _chronicle_lines
	var item: Dictionary = src[_index]
	var next_style: String = str(item.get("style", "legacy"))
	var next_cg_id: String = str(item.get("cg", ""))
	if next_style != "epigraph" and next_cg_id != "":
		_stash_previous_cg_for_dissolve()
	elif _cg_prev_bg != null:
		_cg_prev_bg.visible = false
		_cg_prev_bg.texture = null
	_stop_chronicle_video()
	_apply_safe_layout()

	_beat_elapsed = 0.0
	_beat_duration = float(item.get("auto_duration", 0.0))
	_beat_video_driven = bool(item.get("video_driven", false))
	_beat_video_finished = false
	_beat_mute_bgm = bool(item.get("mute_bgm", false))
	_beat_last_line_at = -99.0
	if _beat_mute_bgm and BgmManager != null:
		BgmManager.duck_bgm(-80.0, 0.45)
	_beat_timed_lines = item.get("lines", [])
	_beat_line_idx = -1
	_beat_lcut_triggered = false
	_beat_lcut_lead = 0.0
	_beat_lcut_track = ""
	if item.has("l_cut_ambience") and typeof(item["l_cut_ambience"]) == TYPE_DICTIONARY:
		var lcut: Dictionary = item["l_cut_ambience"]
		_beat_lcut_lead = float(lcut.get("lead_sec", 2.0))
		_beat_lcut_track = str(lcut.get("track", ""))

	_beat_style = str(item.get("style", "legacy"))
	var cg_id: String = str(item.get("cg", ""))
	var cg_tex: Texture2D = _resolve_cg_texture(cg_id)
	var cam_preset: String = str(item.get("cam", "breathe"))
	_configure_camera_motion(cam_preset, _beat_duration)

	# Reset visual layers cleanly
	_cinema_sub_holder.visible = false
	_cinema_era_lbl.visible = false
	_cg_subtitle_panel.visible = false
	_chronicle_center_box.visible = false

	if _beat_style == "epigraph":
		# Cold open: obsidian screen, centered serif epigraph, pure alpha fade (no typewriter)
		_has_active_cg = false
		_map_bg.visible = false
		_cg_bg.visible = false
		_cg_vignette.color = Color(0.0, 0.0, 0.0, 0.0)
		_cg_letterbox_top.visible = false
		_cg_letterbox_bot.visible = false
		_chronicle_center_box.visible = true
		_chronicle_tag.visible = false
		_full_text = str(item.get("text", ""))
		_chronicle_text.text = _full_text
		_chronicle_text.visible_characters = -1
		_typing = false

		_chronicle_text.pivot_offset = _chronicle_text.size * 0.5
		_chronicle_text.modulate.a = 0.0
		_chronicle_text.scale = Vector2(0.97, 0.97)
		if _epigraph_tween != null:
			_epigraph_tween.kill()
		var hold_t: float = maxf(1.2, _beat_duration - 1.6)
		_epigraph_tween = create_tween()
		_epigraph_tween.set_parallel(true)
		_epigraph_tween.tween_property(_chronicle_text, "modulate:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE)
		_epigraph_tween.tween_property(_chronicle_text, "scale", Vector2(1.02, 1.02), maxf(2.6, _beat_duration - 0.5)).set_trans(Tween.TRANS_SINE)
		_epigraph_tween.chain().tween_interval(hold_t * 0.45)
		_epigraph_tween.chain().tween_property(_chronicle_text, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE)
		_trigger_item_fx(item)
		return

	if _beat_style == "cinema_sub":
		# Commercial cinema subtitle mode: 2.39:1 letterbox, clean phrase-by-phrase fade, discreet era footnote
		_typing = false
		_cg_letterbox_top.visible = true
		_cg_letterbox_bot.visible = true
		_cinema_sub_holder.visible = true
		_cinema_sub_lbl.text = ""
		_cinema_sub_lbl.modulate.a = 0.0

		var era_note: String = str(item.get("era_note", ""))
		if era_note != "":
			_cinema_era_lbl.text = "—  " + era_note
			_cinema_era_lbl.visible = true
			_cinema_era_lbl.modulate.a = 0.0
			var era_tw := create_tween()
			era_tw.tween_property(_cinema_era_lbl, "modulate:a", 1.0, 0.7)

		var video_stream: VideoStream = _resolve_chronicle_video(cg_id)
		if cg_tex != null:
			_has_active_cg = true
			_map_bg.visible = false
			_cg_bg.visible = true
			_cg_bg.texture = cg_tex
			if _cg_bg_fade != null and _cg_bg_fade.is_valid():
				_cg_bg_fade.kill()
			if _cg_prev_bg != null and _cg_prev_bg.visible:
				_cg_bg.modulate = Color(1.0, 1.0, 1.0, 0.0)
				_cg_bg_fade = create_tween()
				_cg_bg_fade.tween_property(_cg_bg, "modulate:a", 1.0, 0.52).set_trans(Tween.TRANS_SINE)
			else:
				_cg_bg.modulate = Color(1.0, 1.0, 1.0, 0.0 if video_stream == null else 1.0)
				if video_stream == null:
					_cg_bg_fade = create_tween()
					_cg_bg_fade.tween_property(_cg_bg, "modulate:a", 1.0, 0.52).set_trans(Tween.TRANS_SINE)
			_cg_vignette.color = Color(0.01, 0.01, 0.03, 0.14)
		else:
			_has_active_cg = false
			_cg_bg.visible = false
			_map_bg.visible = true
			_cg_vignette.color = Color(0.02, 0.02, 0.05, 0.36)

		if video_stream != null:
			_cg_video.stream = video_stream
			_cg_video.loop = false
			_cg_video.visible = true
			_cg_video.modulate = Color(1.0, 1.0, 1.0, 0.0)
			_cg_video_active = true
			_layout_chronicle_video()
			_cg_video.play()
			if _cg_video_fade != null and _cg_video_fade.is_valid():
				_cg_video_fade.kill()
			_cg_video_fade = create_tween()
			_cg_video_fade.tween_property(_cg_video, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE)
			_cg_bg.scale = Vector2.ONE
			_cg_bg.position = Vector2.ZERO

		if _beat_timed_lines.is_empty():
			var fallback_txt: String = str(item.get("text", ""))
			if fallback_txt != "":
				_show_cinema_sub_phrase(fallback_txt)

		if _cg_video_active and item.has("sfx"):
			var fx_item: Dictionary = item.duplicate()
			fx_item.erase("sfx")
			_trigger_item_fx(fx_item)
		else:
			_trigger_item_fx(item)
		return

	# --- Legacy Chronicle Mode (backward compatible with act2 / aftermath JSONs) ---
	var raw_tag: String = str(item.get("chapter_tag", ""))
	var tag_str: String = "◆  " + raw_tag + "  ◆" if raw_tag != "" else ""
	_full_text = str(item.get("text", ""))
	_visible_chars = 0.0
	_typing = true
	_chronicle_tag.visible = true
	_chronicle_text.modulate.a = 1.0
	_chronicle_text.scale = Vector2.ONE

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
		_cg_subtitle_panel.visible = true
		if raw_tag != "":
			_cinema_era_lbl.text = "—  " + raw_tag
			_cinema_era_lbl.visible = true
			_cinema_era_lbl.modulate.a = 1.0
		_cg_tag_lbl.visible = false
		_cg_sub_lbl.text = _full_text
		_cg_sub_lbl.visible_characters = 0
		var video_stream: VideoStream = _resolve_chronicle_video(cg_id)
		if video_stream != null:
			_cg_video.stream = video_stream
			_cg_video.loop = false
			_cg_video.visible = true
			_cg_video_active = true
			_layout_chronicle_video()
			_cg_video.play()
			_cg_bg.scale = Vector2.ONE
			_cg_bg.position = Vector2.ZERO
	else:
		_has_active_cg = false
		_cg_bg.visible = false
		_map_bg.visible = true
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
		_chronicle_center_box.visible = true
		_chronicle_tag.text = tag_str
		_chronicle_text.text = _full_text
		_chronicle_text.visible_characters = 0

	if _cg_video_active and item.has("sfx"):
		var fx_item: Dictionary = item.duplicate()
		fx_item.erase("sfx")
		_trigger_item_fx(fx_item)
	else:
		_trigger_item_fx(item)

func _set_cinema_era_note(era_note: String) -> void:
	if era_note == "":
		return
	var formatted := "—  " + era_note
	if _cinema_era_lbl.visible and _cinema_era_lbl.text == formatted:
		return
	var tw := create_tween()
	if _cinema_era_lbl.visible and _cinema_era_lbl.modulate.a > 0.05:
		tw.tween_property(_cinema_era_lbl, "modulate:a", 0.0, 0.28)
	tw.tween_callback(func() -> void:
		_cinema_era_lbl.text = formatted
		_cinema_era_lbl.visible = true
	)
	tw.tween_property(_cinema_era_lbl, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)

func _show_cinema_sub_phrase(phrase: String) -> void:
	if _sub_fade_tween != null:
		_sub_fade_tween.kill()
	_sub_fade_tween = create_tween()
	if _cinema_sub_lbl.modulate.a > 0.05:
		_sub_fade_tween.tween_property(_cinema_sub_lbl, "modulate:a", 0.0, 0.25)
	if phrase == "":
		_sub_fade_tween.tween_callback(func() -> void: _cinema_sub_lbl.text = "")
		return
	_sub_fade_tween.tween_callback(func() -> void:
		_cinema_sub_lbl.text = phrase
		_cinema_sub_lbl.position.y = 8.0
	)
	_sub_fade_tween.tween_property(_cinema_sub_lbl, "modulate:a", 1.0, 0.48).set_trans(Tween.TRANS_SINE)
	_sub_fade_tween.parallel().tween_property(_cinema_sub_lbl, "position:y", 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_chronicle_video_finished() -> void:
	_beat_video_finished = true
	if _phase == 1 and _auto_paced and _beat_video_driven:
		var all_lines_shown: bool = _beat_timed_lines.is_empty() or _beat_line_idx >= _beat_timed_lines.size() - 1
		if all_lines_shown and (_beat_elapsed - _beat_last_line_at >= 2.6 or _beat_timed_lines.is_empty()):
			_advance_chronicle_beat()

func _advance_chronicle_beat() -> void:
	_index += 1
	if _phase == 1:
		if _index < _chronicle_lines.size():
			_show_chronicle_line()
		else:
			_on_chronicle_phase_complete()
	elif _phase == 3:
		if _index < _epilogue_lines.size():
			_show_chronicle_line()
		else:
			_finish_all()

func _on_chronicle_phase_complete() -> void:
	_stop_chronicle_video()
	if _story_data.has("live_entry"):
		# Fade out chronicle overlay and pause while BridgePrologueDirector runs the live 3D bridge dolly + flares
		_phase = 4
		var tw := create_tween()
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			_chronicle_root.visible = false
			chronicle_finished.emit(_story_data)
		)
	elif not _dialogue_lines.is_empty():
		_begin_dialogue_phase()
	else:
		_finish_all()

# A skip during the dissolve must cancel queued lines, camera cues and audio.
func _new_phase_fade() -> Tween:
	if _phase_fade != null and _phase_fade.is_valid():
		_phase_fade.kill()
	_phase_fade = create_tween()
	return _phase_fade

func _begin_dialogue_phase() -> void:
	_stop_chronicle_video()
	_phase = 2
	_index = 0
	_dialogue_root.reset()
	if BgmManager != null:
		BgmManager.duck_bgm(-3.5, 0.65)
	var tw := _new_phase_fade()
	if _chronicle_root.visible:
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.60)
		tw.tween_callback(func(): _chronicle_root.visible = false)
	tw.tween_callback(func():
		_dialogue_root.visible = true
		_dialogue_root.modulate.a = 0.0
		# Taps that land during the fade-in above must not skip lines that were never shown.
		_index = 0
		_show_dialogue_line()
	)
	tw.tween_property(_dialogue_root, "modulate:a", 1.0, 0.38)

func _show_dialogue_line() -> void:
	var item: Dictionary = _dialogue_lines[_index]
	var speaker: String = str(item.get("speaker", ""))
	_full_text = str(item.get("text", ""))
	_visible_chars = 0.0
	_typing = true
	var pid: String = str(item.get("portrait", ""))
	var emo: String = _infer_emotion(_full_text, str(item.get("emotion", item.get("mood", ""))))
	var side: String = str(item.get("side", "left"))
	var tex: Texture2D = _portraits.get(pid + "_" + emo, _portraits.get(pid, null)) as Texture2D
	_dialogue_root.present(speaker,_full_text,tex,side,_index+1,_dialogue_lines.size())
	_trigger_item_fx(item)
	var fx_id: String = str(item.get("fx", ""))
	if fx_id != "":
		dialogue_fx_requested.emit(fx_id, speaker)

func _active_chronicle_label() -> Label:
	return _cg_sub_lbl if _has_active_cg else _chronicle_text

func _process(delta: float) -> void:
	if _phase == 0 or _phase == 4:
		return

	# Hold-to-skip ring update for auto-paced chronicle mode
	if _phase == 1 and _auto_paced:
		var holding_skip: bool = _skip_btn_held or Input.is_action_pressed("ui_cancel")
		if holding_skip:
			_skip_hold_time += delta
			_skip_ring.progress = _skip_hold_time / SKIP_HOLD_SEC
			if _skip_hold_time >= SKIP_HOLD_SEC:
				_skip_hold_time = 0.0
				_skip_btn_held = false
				if _sfx != null:
					_sfx.play_ui_confirm()
				_finish_all()
				return
		elif _skip_hold_time > 0.0:
			_skip_hold_time = maxf(0.0, _skip_hold_time - delta * 2.5)
			_skip_ring.progress = _skip_hold_time / SKIP_HOLD_SEC

	# Screen shake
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

	if _cg_video_active:
		_layout_chronicle_video()

	# Ken Burns camera movement on static CG/map layers
	if (_phase == 1 or _phase == 3) and not _cg_video_active and _beat_style != "epigraph":
		_cam_time += delta
		var active_rect: TextureRect = _cg_bg if _has_active_cg else _map_bg
		active_rect.pivot_offset = active_rect.size * 0.5
		if _cam_preset == "breathe":
			var sc: float = 1.02 + sin(_cam_time * 0.16) * 0.02
			active_rect.scale = Vector2(sc, sc)
			active_rect.position = Vector2.ZERO
		else:
			var t: float = clampf(_cam_time / maxf(_cam_duration, 0.1), 0.0, 1.0)
			var eased: float = 1.0 - pow(1.0 - t, 2.2)
			var sc: float = lerpf(_cam_start_scale, _cam_end_scale, eased)
			active_rect.scale = Vector2(sc, sc)
			active_rect.position = _cam_start_offset.lerp(_cam_end_offset, eased)

	# Auto-paced chronicle timeline (timed subtitles + L-Cut ambience + auto advance)
	if _phase == 1 and _auto_paced:
		if _beat_video_driven and _cg_video_active and _cg_video.is_playing():
			var vpos: float = _cg_video.stream_position
			_beat_elapsed = vpos if vpos > 0.01 else (_beat_elapsed + delta)
		else:
			_beat_elapsed += delta
		if not _beat_timed_lines.is_empty():
			var next_idx: int = _beat_line_idx + 1
			if next_idx < _beat_timed_lines.size():
				var entry: Dictionary = _beat_timed_lines[next_idx]
				if _beat_elapsed >= float(entry.get("t", 0.0)):
					_beat_line_idx = next_idx
					_beat_last_line_at = _beat_elapsed
					if entry.has("era_note"):
						_set_cinema_era_note(str(entry.get("era_note", "")))
					_show_cinema_sub_phrase(str(entry.get("text", "")))
		if not _beat_lcut_triggered and _beat_lcut_track != "" and _beat_duration > 0.0:
			if _beat_elapsed >= maxf(0.2, _beat_duration - _beat_lcut_lead):
				_beat_lcut_triggered = true
				lcut_ambience_requested.emit(_beat_lcut_track, _beat_lcut_lead)
				if BgmManager != null:
					BgmManager.start_ambience(_beat_lcut_track, _beat_lcut_lead)
		var all_lines_shown: bool = _beat_timed_lines.is_empty() or _beat_line_idx >= _beat_timed_lines.size() - 1
		if _beat_video_driven and _beat_video_finished and all_lines_shown and (_beat_elapsed - _beat_last_line_at >= 2.6):
			_advance_chronicle_beat()
			return
		if _beat_duration > 0.0 and _beat_elapsed >= _beat_duration:
			if not _beat_video_driven or not _cg_video_active or not _cg_video.is_playing():
				_advance_chronicle_beat()
				return

	if _phase == 2 and _dialogue_root._history.visible:
		return
	# Legacy / Dialogue typewriter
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
	if _phase == 2 and _dialogue_root.visible and _dialogue_root.intercept(event):
		return
	if _phase == 0 or _phase == 4:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _phase == 1 and _auto_paced:
			# Handled via hold-to-skip in _process so single Esc tap never skips accidentally
			_pulse_skip_hint()
			return
		_finish_all()
		return

	var click_advance: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _chronicle_root.visible and _btn_skip.visible and _btn_skip.get_global_rect().has_point(mb.position):
				return
			click_advance = true
	var advance: bool = event.is_action_pressed("ui_accept") or click_advance
	if not advance:
		return
	get_viewport().set_input_as_handled()

	if (_phase == 2 and not _dialogue_root.visible) or (_phase == 3 and not _chronicle_root.visible):
		return

	# In auto-paced cinema mode, keep video-driven CG locked to its soundtrack (use Hold-to-Skip)
	if _phase == 1 and _auto_paced:
		if _beat_video_driven and _cg_video_active:
			_pulse_skip_hint()
			return
		if not _beat_timed_lines.is_empty() and _beat_line_idx + 1 < _beat_timed_lines.size():
			_beat_line_idx += 1
			var entry: Dictionary = _beat_timed_lines[_beat_line_idx]
			_beat_elapsed = maxf(_beat_elapsed, float(entry.get("t", 0.0)))
			_show_cinema_sub_phrase(str(entry.get("text", "")))
		else:
			if not _beat_lcut_triggered and _beat_lcut_track != "":
				_beat_lcut_triggered = true
				lcut_ambience_requested.emit(_beat_lcut_track, 1.4)
				if BgmManager != null:
					BgmManager.start_ambience(_beat_lcut_track, 1.4)
			_advance_chronicle_beat()
		return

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
		else:
			_on_chronicle_phase_complete()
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
	var tw := _new_phase_fade()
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
	if _phase == 0:
		return
	_stop_chronicle_video()
	_kill_chronicle_tweens()
	_skip_hold_time = 0.0
	_skip_btn_held = false
	if _skip_ring != null:
		_skip_ring.progress = 0.0
	_phase = 0
	_shake_intensity = 0.0
	_cg_stage.position = Vector2.ZERO
	_dialogue_root.position = Vector2.ZERO
	if BgmManager != null:
		BgmManager.duck_bgm(0.0, 0.8)
	var tw := _new_phase_fade()
	if _chronicle_root.visible:
		tw.tween_property(_chronicle_root, "modulate:a", 0.0, 0.45)
	if _dialogue_root.visible:
		tw.tween_property(_dialogue_root, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		_hide_all()
		sequence_finished.emit()
	)

func _exit_tree() -> void:
	_stop_chronicle_video()
	if _cg_prev_tween != null and _cg_prev_tween.is_valid():
		_cg_prev_tween.kill()
	if _cg_bg_fade != null and _cg_bg_fade.is_valid():
		_cg_bg_fade.kill()
	if _cg_video_fade != null and _cg_video_fade.is_valid():
		_cg_video_fade.kill()
	if _cg_prev_bg != null:
		_cg_prev_bg.texture = null
