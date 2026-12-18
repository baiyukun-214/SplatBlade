extends Control
class_name TitleScreenController

# 《碎星远征》独立电影级动态标题页主控：
# - M1 中轴极简无框古典排版（零黑盒、零原生白色焦点框）
# - 2.5D 鼠标视差 + 呼吸微缩放 + 推镜向中央边境石桥云雾转场
# - 键盘 ↑↓ / W S / Enter / Space 与鼠标悬停/点击无缝联动

@export var key_art_texture: Texture2D
@export var depth_map_texture: Texture2D
@export var logo_texture: Texture2D
@export var font_resource: Font
@export var living_canvas_shader: Shader
@export var logo_glint_shader: Shader
@export var storm_rain_shader: Shader

@onready var _stage_pivot: Control = $StagePivot
@onready var _key_art_rect: TextureRect = $StagePivot/KeyArtRect
@onready var _fx_layer: TitleFxLayer = $StagePivot/FxLayer
@onready var _storm_rain_rect: ColorRect = $StagePivot/StormRainOverlay
@onready var _ui_layer: Control = $UiLayer
@onready var _menu_mist: TextureRect = $UiLayer/MenuBackdropMist
@onready var _title_header: Control = $UiLayer/TitleHeader
@onready var _astrolabe: TitleAstrolabeCanvas = $UiLayer/TitleHeader/Astrolabe
@onready var _logo_tex: TextureRect = $UiLayer/TitleHeader/LogoTex
@onready var _menu_box: VBoxContainer = $UiLayer/MenuContainer
@onready var _save_hint_lbl: Label = $UiLayer/SaveHintLabel
@onready var _footer_left: Label = $UiLayer/FooterLeft
@onready var _footer_right: Label = $UiLayer/FooterRight
@onready var _transition_curtain: ColorRect = $TransitionCurtain

const TITLE_CG_VIDEO_PATH: String = "res://assets/videos/title_opening_cg.ogv"
const TITLE_CG_END_FRAME_PATH: String = "res://assets/textures/title_cg_end_frame.png"

var _sfx: SfxManager
var _time: float = 0.0
var _parallax_3d: Vector2 = Vector2.ZERO
var _test_parallax_locked: bool = false
var _transitioning: bool = false
var _cg_mode: bool = false
var _cg_playing: bool = false
var _cg_settled: bool = false
var _cg_settle_blend: float = 0.0
var _cg_video: VideoStreamPlayer

# 移动端真机体感状态（静止不触发，仅在晃动超过防抖死区时激活 3D 视差）
var _is_mobile: bool = false
var _has_neutral_grav: bool = false
var _neutral_grav: Vector3 = Vector3.ZERO
var _filtered_grav: Vector3 = Vector3.ZERO
var _prev_filtered_grav: Vector3 = Vector3.ZERO
var _mobile_motion_hold: float = 0.0
var _mobile_target_parallax: Vector2 = Vector2.ZERO

const DEPTH_STRENGTH: float = 0.042
const FOCUS_DEPTH: float = 0.52

const MOBILE_GYRO_DEADZONE: float = 0.16
const MOBILE_GRAV_DELTA_DEADZONE: float = 0.032
const MOBILE_TILT_DEADZONE: float = 0.055
const MOBILE_TILT_RANGE: float = 0.36
const MOBILE_HOLD_SEC: float = 0.85

var _menu_items: Array[Dictionary] = []
var _selected_idx: int = 0
var _has_save: bool = false
var _replay_btn: Button
var _effects_btn: Button
var _cutin_btn: Button

const COL_NORMAL := Color(0.95, 0.92, 0.84, 0.94)
const COL_DISABLED := Color(0.62, 0.60, 0.58, 0.42)
const COL_SELECTED := Color(1.0, 0.93, 0.66, 1.0)
const COL_GOLD_LINE := Color(0.95, 0.80, 0.46, 0.96)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_is_mobile = OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")

	_sfx = SfxManager.new()
	_sfx.name = "TitleSfx"
	add_child(_sfx)

	_setup_textures_and_shaders()
	_setup_mist_backdrop()
	_setup_menu_rows()
	_setup_replay_button()
	_setup_footer_labels()

	_update_pivots()
	resized.connect(_update_pivots)

	# 电影感黑幕缓揭 + 标题与菜单优雅浮现
	_play_intro_sequence()

func _setup_textures_and_shaders() -> void:
	_stage_pivot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ui_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_key_art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_cg_mode = false
	if ResourceLoader.exists(TITLE_CG_VIDEO_PATH) and ResourceLoader.exists(TITLE_CG_END_FRAME_PATH):
		var cg_stream: VideoStream = load(TITLE_CG_VIDEO_PATH) as VideoStream
		var end_tex: Texture2D = load(TITLE_CG_END_FRAME_PATH) as Texture2D
		if cg_stream != null and end_tex != null:
			_cg_mode = true
			_key_art_rect.texture = end_tex
			_key_art_rect.material = null
			_key_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_cg_video = VideoStreamPlayer.new()
			_cg_video.name = "TitleCgVideo"
			_cg_video.set_anchors_preset(Control.PRESET_FULL_RECT)
			_cg_video.expand = true
			_cg_video.loop = false
			_cg_video.volume_db = -80.0
			_cg_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cg_video.stream = cg_stream
			_stage_pivot.add_child(_cg_video)
			_stage_pivot.move_child(_cg_video, _key_art_rect.get_index() + 1)
			_cg_video.finished.connect(_on_title_cg_finished)
			_cg_video.play()
			_cg_playing = true
			_cg_settled = false
			_cg_settle_blend = 0.0

	if not _cg_mode:
		if key_art_texture != null:
			_key_art_rect.texture = key_art_texture
		if living_canvas_shader != null:
			var mat := ShaderMaterial.new()
			mat.shader = living_canvas_shader
			if depth_map_texture != null:
				mat.set_shader_parameter("depth_map", depth_map_texture)
			mat.set_shader_parameter("depth_strength", DEPTH_STRENGTH)
			mat.set_shader_parameter("focus_depth", FOCUS_DEPTH)
			_key_art_rect.material = mat

	if storm_rain_shader != null:
		var rmat := ShaderMaterial.new()
		rmat.shader = storm_rain_shader
		_storm_rain_rect.material = rmat

	if logo_texture != null:
		_logo_tex.texture = logo_texture
	_logo_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if logo_glint_shader != null:
		var lmat := ShaderMaterial.new()
		lmat.shader = logo_glint_shader
		_logo_tex.material = lmat

	# 重新绑定 FxLayer 材质引用，确保它拿到刚刚赋值的 ShaderMaterial
	_fx_layer._ready()
	_fx_layer.set_cg_trio_mode(_cg_mode)
	if _cg_mode:
		# CG 播放期间关闭定格人物锚点光效（避免空天漂浮），仅留微弱雨丝与全屏飘散微粒；定格后柔和浮现
		_fx_layer.set_cg_trio_anchor_alpha(0.0)
		_fx_layer.modulate.a = 0.55
		_storm_rain_rect.modulate.a = 0.45

func _on_title_cg_finished() -> void:
	_cg_playing = false
	_cg_settled = true
	var tw := create_tween().set_parallel(true)
	if _cg_video != null:
		tw.tween_property(_cg_video, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void:
			if _cg_video != null:
				_cg_video.visible = false
		)
	tw.tween_property(_fx_layer, "modulate:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(_fx_layer.set_cg_trio_anchor_alpha, 0.0, 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_storm_rain_rect, "modulate:a", 0.88, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _setup_mist_backdrop() -> void:
	# 在 M1 无框菜单背后铺一层柔和径向墨蓝透明羽化，无任何盒边感，只为提升字迹对比度
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	grad.colors = PackedColorArray([
		Color(0.03, 0.05, 0.12, 0.64),
		Color(0.03, 0.05, 0.12, 0.30),
		Color(0.03, 0.05, 0.12, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 512
	gtex.height = 256
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	_menu_mist.texture = gtex
	_menu_mist.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _get_game_state() -> Node:
	return get_node_or_null("/root/GameState")

func _setup_menu_rows() -> void:
	GameState.trial_session=false
	var gs: Node = _get_game_state()
	_has_save = (gs != null and bool(gs.call("has_save")))
	var save_summary: String = str(gs.call("get_latest_save_summary")) if _has_save else ""

	var defs: Array[Dictionary] = [
		{"id": "continue", "label": "继  续  旅  途", "enabled": _has_save},
		{"id": "new", "label": "新  的  远  征", "enabled": true},
		{"id": "quit", "label": "退  出  游  戏", "enabled": true},
	]

	if OS.has_feature("steam_demo"):
		defs.insert(2,{"id":"trial","label":"苍穹裂谷 · 独立试炼","enabled":true})
		_menu_box.add_theme_constant_override("separation",12)
		if _cg_mode:
			_menu_box.offset_top = 582.0
			_menu_box.offset_bottom = 914.0
			_save_hint_lbl.offset_top = 926.0
			_save_hint_lbl.offset_bottom = 966.0
			_menu_mist.offset_top = 552.0
			_menu_mist.offset_bottom = 990.0
		else:
			_menu_box.offset_top=414.
			_menu_box.offset_bottom=746.
			_save_hint_lbl.offset_top=762.
			_save_hint_lbl.offset_bottom=802.
	elif _cg_mode:
		# 三人团标题 CG 构图：将菜单整体下移至暗色水洼礁石区，完整露出米娅上半身与黄铜提灯
		_menu_box.offset_top = 638.0
		_menu_box.offset_bottom = 892.0
		_save_hint_lbl.offset_top = 908.0
		_save_hint_lbl.offset_bottom = 950.0
		_menu_mist.offset_top = 605.0
		_menu_mist.offset_bottom = 980.0
	var row_style_normal := StyleBoxFlat.new()
	row_style_normal.bg_color = Color(0.035, 0.062, 0.125, 0.82)
	row_style_normal.border_color = Color(0.84, 0.72, 0.46, 0.34)
	row_style_normal.set_border_width_all(1)
	row_style_normal.set_corner_radius_all(3)
	var row_style_hover := StyleBoxFlat.new()
	row_style_hover.bg_color = Color(0.085, 0.145, 0.245, 0.90)
	row_style_hover.border_color = Color(1.0, 0.88, 0.54, 0.96)
	row_style_hover.set_border_width_all(2)
	row_style_hover.set_corner_radius_all(3)
	var row_style_selected := StyleBoxFlat.new()
	row_style_selected.bg_color = Color(0.105, 0.175, 0.295, 0.94)
	row_style_selected.border_color = Color(1.0, 0.91, 0.60, 1.0)
	row_style_selected.set_border_width_all(2)
	row_style_selected.set_corner_radius_all(3)
	var row_style_disabled := StyleBoxFlat.new()
	row_style_disabled.bg_color = Color(0.03, 0.05, 0.11, 0.34)
	row_style_disabled.border_color = Color(0.62, 0.60, 0.58, 0.18)
	row_style_disabled.set_border_width_all(1)
	row_style_disabled.set_corner_radius_all(3)
	for idx: int in range(defs.size()):
		var cfg: Dictionary = defs[idx]
		var enabled: bool = bool(cfg["enabled"])

		var row := Control.new()
		row.custom_minimum_size = Vector2(560.0, 74.0)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_menu_box.add_child(row)

		# 宽大易触控按钮（底板先加，星剑指针与流金底线叠在上方清晰可见）
		var btn := Button.new()
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.text = str(cfg["label"])
		btn.flat = false
		btn.disabled = not enabled
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
		if font_resource != null:
			btn.add_theme_font_override("font", font_resource)
		btn.add_theme_font_size_override("font_size", 32)
		btn.add_theme_color_override("font_color", COL_NORMAL if enabled else COL_DISABLED)
		btn.add_theme_color_override("font_hover_color", COL_SELECTED)
		btn.add_theme_color_override("font_pressed_color", COL_SELECTED)
		btn.add_theme_color_override("font_focus_color", COL_SELECTED)
		btn.add_theme_color_override("font_disabled_color", COL_DISABLED)
		btn.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.09, 0.96))
		btn.add_theme_constant_override("outline_size", 4)
		btn.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.08, 0.92))
		btn.add_theme_constant_override("shadow_offset_x", 0)
		btn.add_theme_constant_override("shadow_offset_y", 2)
		btn.add_theme_constant_override("shadow_outline_size", 3)

		btn.add_theme_stylebox_override("normal", row_style_normal)
		btn.add_theme_stylebox_override("hover", row_style_hover)
		btn.add_theme_stylebox_override("pressed", row_style_selected)
		btn.add_theme_stylebox_override("hover_pressed", row_style_selected)
		btn.add_theme_stylebox_override("focus", row_style_selected)
		btn.add_theme_stylebox_override("disabled", row_style_disabled)

		btn.mouse_entered.connect(_on_row_hovered.bind(idx))
		btn.pressed.connect(_activate_index.bind(idx))
		row.add_child(btn)

		# 左侧精致星剑指针 (自绘控件，置于按钮上方)
		var pointer := _SwordPointer.new()
		pointer.position = Vector2(36.0, 0.0)
		pointer.size = Vector2(54.0, 74.0)
		pointer.modulate.a = 0.0
		row.add_child(pointer)

		# 底部居中渐隐细金流光底线 (置于按钮上方)
		var underline := ColorRect.new()
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		underline.color = COL_GOLD_LINE
		underline.position = Vector2(280.0, 65.0)
		underline.size = Vector2(0.0, 2.0)
		underline.modulate.a = 0.0
		row.add_child(underline)

		_menu_items.append({
			"id": str(cfg["id"]),
			"enabled": enabled,
			"row": row,
			"btn": btn,
			"pointer": pointer,
			"underline": underline,
			"style_normal": row_style_normal,
			"style_selected": row_style_selected,
			"tween": null,
		})

	if _has_save and save_summary != "":
		_save_hint_lbl.text = "当前存档 · " + save_summary
		_save_hint_lbl.visible = true
	else:
		_save_hint_lbl.text = "独立试炼与主线分开保存" if OS.has_feature("steam_demo") else "未检测到旅途存档"
		_save_hint_lbl.visible = true
		_save_hint_lbl.modulate.a = 0.95

	if font_resource != null:
		_save_hint_lbl.add_theme_font_override("font", font_resource)

	_selected_idx = 0 if _has_save else 1
	_apply_selection_visuals(true)

func _setup_replay_button() -> void:
	_replay_btn = Button.new()
	_replay_btn.name = "ReplayPrologueBtn"
	_replay_btn.text = "✦  回看序章"
	_replay_btn.focus_mode = Control.FOCUS_NONE
	_replay_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_replay_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_replay_btn.offset_left = 40.0
	_replay_btn.offset_right = 236.0
	_replay_btn.offset_top = -64.0
	_replay_btn.offset_bottom = -18.0
	if font_resource != null:
		_replay_btn.add_theme_font_override("font", font_resource)
	_replay_btn.add_theme_font_size_override("font_size", 21)
	_replay_btn.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70, 0.92))
	_replay_btn.add_theme_color_override("font_hover_color", COL_SELECTED)
	_replay_btn.add_theme_color_override("font_pressed_color", COL_SELECTED)
	var st_n := StyleBoxFlat.new()
	st_n.bg_color = Color(0.035, 0.062, 0.125, 0.72)
	st_n.border_color = Color(0.84, 0.72, 0.46, 0.46)
	st_n.set_border_width_all(1)
	st_n.set_corner_radius_all(4)
	var st_h := StyleBoxFlat.new()
	st_h.bg_color = Color(0.095, 0.160, 0.275, 0.90)
	st_h.border_color = Color(1.0, 0.90, 0.58, 0.98)
	st_h.set_border_width_all(2)
	st_h.set_corner_radius_all(4)
	_replay_btn.add_theme_stylebox_override("normal", st_n)
	_replay_btn.add_theme_stylebox_override("hover", st_h)
	_replay_btn.add_theme_stylebox_override("pressed", st_h)
	_replay_btn.pressed.connect(_start_prologue_replay)
	_ui_layer.add_child(_replay_btn)
	_cutin_btn = _replay_btn.duplicate(0) as Button
	_cutin_btn.name = "UltimateCutinBtn"
	_ui_layer.add_child(_cutin_btn)
	_cutin_btn.offset_left = 248.0
	_cutin_btn.offset_right = 444.0
	_cutin_btn.pressed.connect(_cycle_cutin)
	_refresh_cutin()
	if MobileTouchOverlay.mobile_active:
		_effects_btn = _replay_btn.duplicate(0) as Button
		_effects_btn.name = "LowFlashBtn"
		_ui_layer.add_child(_effects_btn)
		_effects_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_effects_btn.pressed.connect(_toggle_effects)
		_refresh_effects()
		_cutin_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)

func _cycle_cutin() -> void:
	if _transitioning:
		return
	if GameState.set_cutin_mode((GameState.cutin_mode + 1) % GameState.CutinMode.size()):
		_refresh_cutin()
	else:
		_cutin_btn.text = "保存失败 · 重试"

func _refresh_cutin() -> void:
	_cutin_btn.text = "奥义  ·  " + ["完整", "精简", "关闭"][GameState.cutin_mode]
	_cutin_btn.add_theme_color_override("font_color", COL_SELECTED)

func _toggle_effects() -> void:
	if _transitioning:return
	if GameState.set_low_flash(not GameState.low_flash):
		_refresh_effects()
	else:
		_effects_btn.text = "保存失败 · 重试"

func _refresh_effects() -> void:
	_effects_btn.text = "低闪光  ·  开" if GameState.low_flash else "低闪光  ·  关"
	_effects_btn.add_theme_color_override("font_color",Color("8aebe3") if GameState.low_flash else COL_SELECTED)

func _setup_footer_labels() -> void:
	# 玩家可见标题页不展示版本号 / 开发脚注
	_footer_left.visible = false
	_footer_left.text = ""
	if font_resource != null:
		_footer_right.add_theme_font_override("font", font_resource)
	if _effects_btn:
		_footer_right.hide()
	else:
		_footer_right.text = "↑↓ 选择   ·   Enter 确认   ·   R 回看序章   ·   F9 静音"

func _play_intro_sequence() -> void:
	_transition_curtain.visible = true
	_transition_curtain.color = Color(0.02, 0.03, 0.07, 1.0)
	_title_header.modulate.a = 0.0
	_menu_box.modulate.a = 0.0
	_menu_mist.modulate.a = 0.0
	_save_hint_lbl.modulate.a = 0.0
	if _replay_btn != null:
		_replay_btn.modulate.a = 0.0

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_transition_curtain, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_header, "modulate:a", 1.0, 0.44).set_delay(0.06).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_menu_mist, "modulate:a", 1.0, 0.36).set_delay(0.10).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_menu_box, "modulate:a", 1.0, 0.36).set_delay(0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_save_hint_lbl, "modulate:a", 0.94 if _has_save else 0.62, 0.34).set_delay(0.16)
	if _replay_btn != null:
		tw.tween_property(_replay_btn, "modulate:a", 1.0, 0.34).set_delay(0.18)
	tw.tween_property(_cutin_btn, "modulate:a", 1.0, 0.34).from(0.0).set_delay(0.18)
	if _effects_btn:
		tw.tween_property(_effects_btn, "modulate:a", 1.0, 0.34).from(0.).set_delay(.18)

func _update_pivots() -> void:
	if not _transitioning:
		_stage_pivot.pivot_offset = size * 0.5
	if not _effects_btn:return
	var bottom := MobileTouchOverlay._pad_bottom
	for btn: Button in [_replay_btn,_effects_btn]:
		btn.offset_top = -bottom-76.
		btn.offset_bottom = -bottom
		btn.add_theme_font_size_override("font_size",26)
	_replay_btn.offset_left = MobileTouchOverlay._pad_left
	_replay_btn.offset_right = _replay_btn.offset_left+220.
	_effects_btn.offset_right = -MobileTouchOverlay._pad_right
	_effects_btn.offset_left = _effects_btn.offset_right-220.
	_cutin_btn.offset_left = _effects_btn.offset_left
	_cutin_btn.offset_right = _effects_btn.offset_right
	_cutin_btn.offset_bottom = _effects_btn.offset_top - 10.0
	_cutin_btn.offset_top = _cutin_btn.offset_bottom - 76.0
	_cutin_btn.add_theme_font_size_override("font_size", 26)
	_save_hint_lbl.offset_bottom = size.y-bottom-12.
	_save_hint_lbl.offset_top = _save_hint_lbl.offset_bottom-48.
	_save_hint_lbl.offset_left = -276.
	_save_hint_lbl.offset_right = 276.
	_save_hint_lbl.add_theme_font_size_override("font_size",25)
	_menu_box.add_theme_constant_override("separation",12)
	_menu_box.offset_bottom = _save_hint_lbl.offset_top-12.
	_menu_box.offset_top = _menu_box.offset_bottom - (86.*_menu_items.size()-12.)
	_menu_mist.offset_top = _menu_box.offset_top-30.
	_menu_mist.offset_bottom = size.y-bottom

func _process(delta: float) -> void:
	_time += delta
	if _transitioning:
		return

	var norm := Vector2.ZERO
	if not _test_parallax_locked:
		if _is_mobile:
			_step_mobile_motion_parallax(delta)
		else:
			var vp_size: Vector2 = get_viewport_rect().size
			var m_pos: Vector2 = get_viewport().get_mouse_position()
			if vp_size.x > 1.0 and vp_size.y > 1.0:
				norm = Vector2(
					clampf((m_pos.x / vp_size.x) - 0.5, -0.5, 0.5),
					clampf((m_pos.y / vp_size.y) - 0.5, -0.5, 0.5)
				)
			# PC 端自动 3D 立体缓慢摇摆 + 鼠标精细视差微调
			var auto_orbit := Vector2(sin(_time * 0.52) * 0.58, sin(_time * 0.34) * 0.28)
			var mouse_part := Vector2(norm.x * 0.85, norm.y * 0.55)
			var target_3d := Vector2(
				clampf(auto_orbit.x + mouse_part.x, -1.0, 1.0),
				clampf(auto_orbit.y + mouse_part.y, -1.0, 1.0)
			)
			_parallax_3d = _parallax_3d.lerp(target_3d, 1.0 - exp(-5.0 * delta))

	if _cg_mode:
		if _cg_settled:
			_cg_settle_blend = move_toward(_cg_settle_blend, 1.0, delta * 0.85)
		# 播放中保持稳定构图；定格尾帧后平滑切入电影级呼吸缩放 + 轻手持风感晃动（严控在 1.06 过扫边距内不露黑边）
		var hold_scale: float = 1.045 + (0.018 + 0.009 * sin(_time * 0.55)) * _cg_settle_blend
		_stage_pivot.scale = Vector2(hold_scale, hold_scale)
		var sway_auto := Vector2(
			sin(_time * 0.62) * 10.0 + sin(_time * 1.43) * 3.5,
			cos(_time * 0.48) * 6.5 + sin(_time * 1.17) * 2.5
		)
		var sway_input: Vector2 = (
			Vector2(-_parallax_3d.x * 14.0, -_parallax_3d.y * 8.0)
			if _is_mobile
			else Vector2(-norm.x * 16.0, -norm.y * 10.0)
		)
		var target_pos: Vector2 = (sway_auto + sway_input) * _cg_settle_blend
		target_pos = Vector2(clampf(target_pos.x, -26.0, 26.0), clampf(target_pos.y, -15.0, 15.0))
		_stage_pivot.position = _stage_pivot.position.lerp(target_pos, 1.0 - exp(-4.5 * delta))
	else:
		# 手机真机静止时不附加额外呼吸缩放，PC 端保持极柔和呼吸感
		var breath_scale: float = 1.060 if _is_mobile else (1.060 + 0.005 * sin(_time * 0.42))
		_stage_pivot.scale = Vector2(breath_scale, breath_scale)
		_stage_pivot.position = Vector2.ZERO

	var key_mat := _key_art_rect.material as ShaderMaterial
	if key_mat != null:
		key_mat.set_shader_parameter("parallax_offset", _parallax_3d)
	if _fx_layer != null:
		_fx_layer.set_parallax_state(_parallax_3d, DEPTH_STRENGTH, FOCUS_DEPTH)

func _sample_device_gravity() -> Vector3:
	var g: Vector3 = Input.get_gravity()
	if g.length() < 0.5:
		g = Input.get_accelerometer()
	if g.length() < 0.5:
		return Vector3.ZERO
	return g.normalized()

func _map_landscape_tilt(delta_g: Vector3) -> Vector2:
	var orient: DisplayServer.ScreenOrientation = DisplayServer.screen_get_orientation()
	if orient == DisplayServer.SCREEN_LANDSCAPE:
		return Vector2(-delta_g.y, delta_g.x + delta_g.z * 0.35)
	elif orient == DisplayServer.SCREEN_REVERSE_LANDSCAPE:
		return Vector2(delta_g.y, -delta_g.x + delta_g.z * 0.35)
	return Vector2(delta_g.x, -delta_g.y + delta_g.z * 0.35)

func _step_mobile_motion_parallax(delta: float) -> void:
	var g_norm: Vector3 = _sample_device_gravity()
	var gyro_mag: float = Input.get_gyroscope().length()

	if g_norm.length() < 0.1:
		_parallax_3d = _parallax_3d.lerp(Vector2.ZERO, 1.0 - exp(-5.0 * delta))
		return

	if not _has_neutral_grav:
		_has_neutral_grav = true
		_neutral_grav = g_norm
		_filtered_grav = g_norm
		_prev_filtered_grav = g_norm
		_parallax_3d = Vector2.ZERO
		return

	_prev_filtered_grav = _filtered_grav
	_filtered_grav = _filtered_grav.lerp(g_norm, 1.0 - exp(-14.0 * delta)).normalized()
	var grav_delta: float = _filtered_grav.distance_to(_prev_filtered_grav)

	# 只有真实晃动或旋转超过防抖死区才触发视差
	if gyro_mag > MOBILE_GYRO_DEADZONE or grav_delta > MOBILE_GRAV_DELTA_DEADZONE:
		_mobile_motion_hold = MOBILE_HOLD_SEC

	if _mobile_motion_hold > 0.0:
		_mobile_motion_hold = maxf(0.0, _mobile_motion_hold - delta)
		var tilt: Vector2 = _map_landscape_tilt(_filtered_grav - _neutral_grav)
		var tilt_len: float = tilt.length()
		if tilt_len > MOBILE_TILT_DEADZONE:
			var active_mag: float = clampf((tilt_len - MOBILE_TILT_DEADZONE) / MOBILE_TILT_RANGE, 0.0, 1.0)
			_mobile_target_parallax = tilt.normalized() * active_mag
		else:
			_mobile_target_parallax = Vector2.ZERO
		_parallax_3d = _parallax_3d.lerp(_mobile_target_parallax, 1.0 - exp(-8.5 * delta))
	else:
		# 静止无晃动：平滑回正并缓慢适应当前自然握持角度
		_mobile_target_parallax = Vector2.ZERO
		_parallax_3d = _parallax_3d.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
		if _parallax_3d.length() < 0.03:
			_neutral_grav = _neutral_grav.lerp(_filtered_grav, 1.0 - exp(-1.5 * delta)).normalized()

func set_test_parallax(offset: Vector2) -> void:
	_test_parallax_locked = true
	_parallax_3d = Vector2(clampf(offset.x, -1.0, 1.0), clampf(offset.y, -1.0, 1.0))
	var key_mat := _key_art_rect.material as ShaderMaterial
	if key_mat != null:
		key_mat.set_shader_parameter("parallax_offset", _parallax_3d)
	if _fx_layer != null:
		_fx_layer.set_parallax_state(_parallax_3d, DEPTH_STRENGTH, FOCUS_DEPTH)

func _on_row_hovered(idx: int) -> void:
	if _transitioning or idx < 0 or idx >= _menu_items.size():
		return
	if not bool(_menu_items[idx]["enabled"]):
		return
	if _selected_idx != idx:
		_selected_idx = idx
		if _sfx != null:
			_sfx.play_ui_move()
		_apply_selection_visuals(false)

func _apply_selection_visuals(instant: bool) -> void:
	for i: int in range(_menu_items.size()):
		var item: Dictionary = _menu_items[i]
		var enabled: bool = bool(item["enabled"])
		var is_sel: bool = (i == _selected_idx) and enabled
		var btn: Button = item["btn"] as Button
		var pointer: Control = item["pointer"] as Control
		var underline: ColorRect = item["underline"] as ColorRect

		var old_tw: Tween = item["tween"] as Tween
		if old_tw != null:
			old_tw.kill()

		var target_col: Color = COL_SELECTED if is_sel else (COL_NORMAL if enabled else COL_DISABLED)
		var target_ptr_a: float = 1.0 if is_sel else 0.0
		var target_ptr_x: float = 36.0 if is_sel else 24.0
		var target_line_a: float = 0.95 if is_sel else 0.0
		var target_line_w: float = 340.0 if is_sel else 0.0
		var target_line_x: float = 110.0 if is_sel else 280.0
		var style_sel: StyleBoxFlat = item.get("style_selected") as StyleBoxFlat
		var style_nrm: StyleBoxFlat = item.get("style_normal") as StyleBoxFlat
		if style_sel != null and style_nrm != null and enabled:
			btn.add_theme_stylebox_override("normal", style_sel if is_sel else style_nrm)

		if instant:
			btn.position.x = 0.0
			btn.add_theme_color_override("font_color", target_col)
			pointer.position.x = target_ptr_x
			pointer.modulate.a = target_ptr_a
			underline.modulate.a = target_line_a
			underline.size.x = target_line_w
			underline.position.x = target_line_x
		else:
			btn.add_theme_color_override("font_color", target_col)
			var tw := create_tween().set_parallel(true)
			tw.tween_property(pointer, "position:x", target_ptr_x, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(pointer, "modulate:a", target_ptr_a, 0.12)
			tw.tween_property(underline, "modulate:a", target_line_a, 0.14)
			tw.tween_property(underline, "size:x", target_line_w, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(underline, "position:x", target_line_x, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			item["tween"] = tw

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("capture_benchmark"):
		_capture_manual_screenshot()
		return

	if _transitioning:
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_UP or ke.physical_keycode == KEY_W:
				_move_selection(-1)
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_DOWN or ke.physical_keycode == KEY_S:
				_move_selection(1)
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_ENTER or ke.physical_keycode == KEY_KP_ENTER or ke.physical_keycode == KEY_SPACE:
				_activate_index(_selected_idx)
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_R:
				_start_prologue_replay()
				get_viewport().set_input_as_handled()

func _move_selection(dir: int) -> void:
	var count: int = _menu_items.size()
	for step: int in range(1, count + 1):
		var cand: int = posmod(_selected_idx + dir * step, count)
		if bool(_menu_items[cand]["enabled"]):
			if cand != _selected_idx:
				_selected_idx = cand
				if _sfx != null:
					_sfx.play_ui_move()
				_apply_selection_visuals(false)
			return

func _start_prologue_replay() -> void:
	if _transitioning:
		return
	_transitioning = true
	if _cg_video != null and _cg_video.is_playing():
		_cg_video.stop()
	if _sfx != null:
		_sfx.play_start_expedition()
	var gs: Node = _get_game_state()
	if gs != null:
		gs.set("prologue_replay_only", true)
		gs.set("pending_prologue_intro", true)
	_stage_pivot.pivot_offset = Vector2(size.x * 0.495, size.y * 0.605)
	_transition_curtain.color = Color(0.012, 0.014, 0.028, 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ui_layer, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_stage_pivot, "scale", Vector2(1.22, 1.22), 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_transition_curtain, "color", Color(0.012, 0.012, 0.024, 1.0), 0.38).set_delay(0.12).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://scenes/world/m0_border_bridge.tscn")
	)

func _activate_index(idx: int) -> void:
	if _transitioning or idx < 0 or idx >= _menu_items.size():
		return
	var item: Dictionary = _menu_items[idx]
	if not bool(item["enabled"]):
		return

	var act_id: String = str(item["id"])
	if act_id == "quit":
		_transitioning=true
		BgmManager.release_audio()
		await get_tree().create_timer(.2,true,false,true).timeout
		get_tree().quit()
		return

	_transitioning = true
	if _cg_video != null and _cg_video.is_playing():
		_cg_video.stop()
	if _sfx != null:
		_sfx.play_start_expedition()

	var target_scene: String = "res://scenes/world/m0_border_bridge.tscn"
	var gs: Node = _get_game_state()
	if act_id == "new":
		if gs != null:
			gs.call("reset_new_game", true)
			gs.call("mark_session_started")
			gs.set("prologue_replay_only", false)
			gs.set("pending_prologue_intro", true)
	elif act_id=="trial":
		GameState.prologue_replay_only = false
		GameState.enter_trial_session()
		target_scene=GameState.current_scene
	elif act_id == "continue":
		if gs != null and bool(gs.call("has_save")) and bool(gs.call("load_game")):
			gs.set("prologue_replay_only", false)
			gs.set("pending_prologue_intro", false)
			var resume_sc: String = str(gs.call("get_safe_resume_scene"))
			if resume_sc != "" and ResourceLoader.exists(resume_sc):
				target_scene = resume_sc

	# 利落推镜向中央边境石桥，不拖泥带水，保持音画平滑衔接
	_stage_pivot.pivot_offset = Vector2(size.x * 0.495, size.y * 0.605)
	_transition_curtain.color = Color(0.012, 0.014, 0.028, 0.0)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_ui_layer, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_ui_layer, "position:y", -18.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_stage_pivot, "scale", Vector2(1.24, 1.24), 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_stage_pivot, "position", Vector2.ZERO, 0.46).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_transition_curtain, "color", Color(0.012, 0.012, 0.024, 1.0), 0.42).set_delay(0.14).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func() -> void:
		get_tree().change_scene_to_file(target_scene)
	)

func get_fx_layer() -> TitleFxLayer:
	return _fx_layer

func _capture_manual_screenshot() -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "res://captures/title_" + str(Time.get_ticks_msec()) + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	print("[Title Capture] Saved ", path)

class _SwordPointer extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cy: float = size.y * 0.5
		var tip := Vector2(size.x - 6.0, cy)
		var hilt := Vector2(18.0, cy)
		var pommel := Vector2(7.0, cy)
		var col_gold := Color(1.0, 0.92, 0.64, 0.95)
		var col_glow := Color(1.0, 0.82, 0.42, 0.38)
		# 光晕
		draw_line(pommel, tip, col_glow, 6.5, true)
		# 剑身三角菱刃
		var blade := PackedVector2Array([
			hilt + Vector2(0.0, -4.8),
			tip,
			hilt + Vector2(0.0, 4.8),
		])
		draw_colored_polygon(blade, col_gold)
		# 剑格与剑柄
		draw_line(hilt + Vector2(0.0, -9.5), hilt + Vector2(0.0, 9.5), col_gold, 2.5, true)
		draw_line(pommel, hilt, col_gold, 2.8, true)
		draw_circle(pommel, 3.2, col_gold)
