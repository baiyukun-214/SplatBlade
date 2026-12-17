extends CanvasLayer

## Shared exploration perimeter and safe-area-aware touch controls.

var virtual_move: Vector2 = Vector2.ZERO
var virtual_sprint: bool = false
var joystick_touch_idx: int = -1
var mobile_active: bool = false

var _root: Control
var _hud_layer: Control
var _explore_touch_layer: Control
var _joy_canvas: Control
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 78.0

var _perimeter := preload("res://scripts/FieldPerimeter.gd").new()
var _btn_interact: Button
var _btn_sprint: Button
var _btn_context_skip: Button
var _zoom_bar: VBoxContainer
var _warp_root := preload("res://scripts/JourneyAtlas.gd").new()
var _font: Font
var _medallion_clip_shader: Shader

var _pad_left: float = 34.0
var _pad_right: float = 34.0
var _pad_bottom: float = 28.0
var _hud_refresh_accum: float = 0.0

func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font

	_medallion_clip_shader = Shader.new()
	_medallion_clip_shader.code = """
shader_type canvas_item;
void fragment() {
	float dist = length(UV - vec2(0.5));
	float alpha_mask = 1.0 - smoothstep(0.445, 0.465, dist);
	if (alpha_mask <= 0.01) discard;
	vec4 c = texture(TEXTURE, UV);
	c.a *= alpha_mask;
	COLOR = c;
}
"""

	mobile_active = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	_build_ui()
	get_viewport().size_changed.connect(_apply_safe_area_layout)
	_apply_safe_area_layout()

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- 1. Gilded Perimeter HUD (Visible on both desktop & mobile during exploration) ---
	_hud_layer = Control.new()
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_layer)

	_hud_layer.add_child(_perimeter)
	_perimeter.destination.connect(func(tab: String):
		if tab=="routes": _open_routes()
		else: _open_menu_tab(tab)
	)
	_hud_layer.visibility_changed.connect(func():
		if _hud_layer.is_visible_in_tree(): _perimeter.refresh()
		else: _perimeter.close_drawer()
	)

	# --- 2. Exploration Touch Layer (Dynamic Floating Joystick + Ergonomic Action Buttons) ---
	_explore_touch_layer = Control.new()
	_explore_touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_explore_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_explore_touch_layer)

	_joy_canvas = Control.new()
	_joy_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_joy_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_canvas.draw.connect(_draw_floating_joystick)
	_explore_touch_layer.add_child(_joy_canvas)

	_btn_interact = _make_medallion_action_btn("res://assets/ui/hud_icon_interact.png", "互动", 122)
	_btn_interact.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_interact.pressed.connect(func() -> void: _emit_key(KEY_F))
	_explore_touch_layer.add_child(_btn_interact)

	_btn_sprint = _make_medallion_action_btn("res://assets/ui/hud_icon_sprint.png", "疾跑", 98)
	_btn_sprint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_sprint.button_down.connect(func() -> void: virtual_sprint = true)
	_btn_sprint.button_up.connect(func() -> void: virtual_sprint = false)
	_explore_touch_layer.add_child(_btn_sprint)

	# One-hand camera zoom pill for mobile (left-mid safe margin, clear of top portraits, forecast cards, and bottom dock)
	_zoom_bar = VBoxContainer.new()
	_zoom_bar.name = "TouchZoomBar"
	_zoom_bar.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_zoom_bar.add_theme_constant_override("separation", 10)
	_zoom_bar.visible = false
	_root.add_child(_zoom_bar)
	var btn_zin := _make_zoom_btn("＋", "拉近视角")
	btn_zin.pressed.connect(func() -> void: _nudge_camera_zoom(-0.14))
	var btn_zout := _make_zoom_btn("－", "拉远视角")
	btn_zout.pressed.connect(func() -> void: _nudge_camera_zoom(0.14))
	_zoom_bar.add_child(btn_zin)
	_zoom_bar.add_child(btn_zout)

	# Contextual Skip / Cancel button (shown during dialogue or battle)
	_btn_context_skip = Button.new()
	_btn_context_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_context_skip.offset_left = -168
	_btn_context_skip.offset_right = -32
	_btn_context_skip.offset_top = 18
	_btn_context_skip.offset_bottom = 64
	_btn_context_skip.text = "跳过 ▸"
	_btn_context_skip.visible = false
	_btn_context_skip.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64, 0.98))
	_btn_context_skip.add_theme_font_size_override("font_size", 24)
	if _font != null:
		_btn_context_skip.add_theme_font_override("font", _font)
	var plate_style := _make_style(Color("101c28ec"),Color("bc9157"),1,6,16,9)
	_btn_context_skip.add_theme_stylebox_override("normal", plate_style)
	_btn_context_skip.add_theme_stylebox_override("hover", plate_style)
	_btn_context_skip.add_theme_stylebox_override("pressed", plate_style)
	_btn_context_skip.pressed.connect(func() -> void: _emit_key(KEY_ESCAPE))
	_root.add_child(_btn_context_skip)

	_root.add_child(_warp_root)

func _open_routes() -> void:
	if not GameState.exploration_blocked() and _hud_layer.visible:
		_warp_root.open()

func _open_menu_tab(tab_name: String) -> void:
	var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
	if pm != null and pm.has_method("open_tab"):
		pm.call("open_tab", tab_name)

func _apply_safe_area_layout() -> void:
	var screen_sz: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	_pad_left = 34.0
	_pad_right = 34.0
	_pad_bottom = 26.0
	if mobile_active and screen_sz.x > 0 and screen_sz.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		var scale_x: float = (vp_sz.x if vp_sz.x > 100.0 else 1920.0) / float(screen_sz.x)
		var scale_y: float = (vp_sz.y if vp_sz.y > 100.0 else 1080.0) / float(screen_sz.y)
		_pad_left = maxf(46.0, float(safe.position.x) * scale_x + 14.0)
		_pad_right = maxf(46.0, float(screen_sz.x - (safe.position.x + safe.size.x)) * scale_x + 14.0)
		_pad_bottom = maxf(30.0, float(screen_sz.y - (safe.position.y + safe.size.y)) * scale_y + 12.0)

	_warp_root.layout()
	_perimeter.safe_area(_pad_left,_pad_right,_pad_bottom)
	_btn_context_skip.offset_right = -_pad_right
	_btn_context_skip.offset_left = -(_pad_right + 136.0)
	if _zoom_bar != null:
		_zoom_bar.offset_left = _pad_left
		_zoom_bar.offset_right = _pad_left + 62.0
		_zoom_bar.offset_top = -132.0
		_zoom_bar.offset_bottom = -2.0

func _nudge_camera_zoom(delta_scale: float) -> void:
	var cur := get_tree().current_scene
	if cur == null:
		return
	var rig := cur.find_child("*CameraRig*", true, false)
	if rig == null:
		for ch in cur.get_children():
			if ch is Hd2dCameraRig:
				rig = ch
				break
	if rig != null and rig.has_method("step_zoom"):
		rig.call("step_zoom", delta_scale)

func _emit_key(keycode: Key) -> void:
	var ev_down: InputEventKey = InputEventKey.new()
	ev_down.physical_keycode = keycode
	ev_down.keycode = keycode
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	var ev_up: InputEventKey = InputEventKey.new()
	ev_up.physical_keycode = keycode
	ev_up.keycode = keycode
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

# Track the whole contact sequence before GUI controls can consume one of the
# fingers. A pinch stays a pinch even when the first finger lifts over the HUD.
const DRAG_THRESHOLD := 24.0
var _contacts: Dictionary = {}
var _gesture_moved := false
var _tap_release: InputEventScreenTouch

func _track_contact(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_tap_release = null
		if event.pressed:
			if _contacts.is_empty():
				_gesture_moved = false
			else:
				_gesture_moved = true
			_contacts[event.index] = event.position
		elif _contacts.has(event.index):
			var origin: Vector2 = _contacts[event.index]
			_contacts.erase(event.index)
			if not event.canceled and not _gesture_moved and event.position.distance_to(origin) < DRAG_THRESHOLD:
				_tap_release = event
	elif event is InputEventScreenDrag and _contacts.has(event.index):
		if event.position.distance_to(_contacts[event.index]) >= DRAG_THRESHOLD:
			_gesture_moved = true

func is_finger_down(index: int) -> bool:
	return _contacts.has(index)

func is_grid_tap(event: InputEventScreenTouch) -> bool:
	return event == _tap_release

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_contacts.clear()
		_tap_release = null
		joystick_touch_idx = -1
		virtual_move = Vector2.ZERO
		virtual_sprint = false

func _input(event: InputEvent) -> void:
	_track_contact(event)
	if _warp_root.visible: return
	if _hud_layer.visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode!=KEY_F10:
		match event.physical_keycode:
			KEY_T: _open_routes()
			KEY_H: _perimeter.toggle_orders()
			KEY_M:
				if not _perimeter.chart.visible: return
				_perimeter.toggle_map()
			_: return
		get_viewport().set_input_as_handled()
		return
	# Allow desktop preview of mobile floating joystick & touch buttons via F10
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F10:
			mobile_active = not mobile_active
			_apply_safe_area_layout()
			if not mobile_active:
				virtual_move = Vector2.ZERO
				virtual_sprint = false
				joystick_touch_idx = -1
				_joy_canvas.queue_redraw()
			return

	if not mobile_active or not _explore_touch_layer.visible or _warp_root.visible:
		return

	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			# A wide prompt extends into the dynamic joystick's half of the screen.
			var prompt := get_tree().get_first_node_in_group("field_interaction") as Control
			if prompt and prompt.is_visible_in_tree():
				if prompt.get_global_rect().has_point(st.position):
					return
				var cycle := prompt.get_node_or_null("CycleTarget") as Control
				if cycle and cycle.visible and cycle.get_global_rect().has_point(st.position):
					return
			if _zoom_bar != null and _zoom_bar.is_visible_in_tree() and _zoom_bar.get_global_rect().grow(10.0).has_point(st.position):
				return
			# Left-half invisible dynamic touch zone (avoids top-left portraits & notch)
			var in_left_zone: bool = st.position.x >= _pad_left * 0.5 and st.position.x <= vp_sz.x * 0.48 and st.position.y >= 175.0 and st.position.y <= vp_sz.y - 12.0
			if joystick_touch_idx == -1 and in_left_zone:
				_perimeter.close_drawer()
				joystick_touch_idx = st.index
				_joy_origin = Vector2(
					clampf(st.position.x, _pad_left + _joy_radius, vp_sz.x * 0.46),
					clampf(st.position.y, 185.0 + _joy_radius, vp_sz.y - _pad_bottom - _joy_radius)
				)
				_joy_knob = Vector2.ZERO
				virtual_move = Vector2.ZERO
				_joy_canvas.queue_redraw()
				get_viewport().set_input_as_handled()
		else:
			if st.index == joystick_touch_idx:
				joystick_touch_idx = -1
				_joy_knob = Vector2.ZERO
				virtual_move = Vector2.ZERO
				_joy_canvas.queue_redraw()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == joystick_touch_idx:
			var delta_v: Vector2 = sd.position - _joy_origin
			var dist: float = delta_v.length()
			if dist > _joy_radius:
				delta_v = delta_v.normalized() * _joy_radius
			_joy_knob = delta_v
			var norm: Vector2 = delta_v / _joy_radius
			virtual_move = Vector2.ZERO if norm.length() < 0.14 else norm
			_joy_canvas.queue_redraw()
			get_viewport().set_input_as_handled()

func _draw_floating_joystick() -> void:
	# Completely hidden when untouched! Only renders while finger is held in left touch zone.
	if joystick_touch_idx == -1:
		return
	var c: Vector2 = _joy_origin
	var r: float = _joy_radius
	_joy_canvas.draw_circle(c, r + 8.0, Color(0.05, 0.045, 0.08, 0.42))
	_joy_canvas.draw_arc(c, r + 6.0, 0.0, TAU, 36, Color(0.92, 0.76, 0.42, 0.78), 2.5)
	_joy_canvas.draw_arc(c, r * 0.46, 0.0, TAU, 24, Color(0.88, 0.74, 0.44, 0.30), 1.4)
	var tick_col: Color = Color(0.96, 0.82, 0.46, 0.78)
	for dir_v: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		_joy_canvas.draw_line(c + dir_v * (r - 5.0), c + dir_v * (r + 12.0), tick_col, 2.5)
	var kp: Vector2 = c + _joy_knob
	_joy_canvas.draw_circle(kp, 32.0, Color(0.96, 0.82, 0.44, 0.24))
	_joy_canvas.draw_circle(kp, 24.0, Color(0.94, 0.82, 0.50, 0.90))
	_joy_canvas.draw_arc(kp, 24.0, 0.0, TAU, 24, Color(1.0, 0.96, 0.80, 0.96), 2.2)

func _process(delta: float) -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		_hud_layer.visible = false
		_explore_touch_layer.visible = false
		_btn_context_skip.visible = false
		return

	var hero: Hd2dHeroController = cur.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	var menu_open := GameState.exploration_blocked()
	var is_title: bool = cur.scene_file_path.ends_with("title_screen.tscn") or (cur.scene_file_path.ends_with("m0_border_bridge.tscn") and hero != null and not hero.input_enabled and not hero.in_tactics)
	var in_tactics: bool = (hero != null and hero.in_tactics) or cur.scene_file_path.contains("battle") or cur.scene_file_path.contains("mine") or cur.scene_file_path.contains("boss")
	var in_explore: bool = (hero != null and hero.input_enabled and not in_tactics and not menu_open)

	# Show gilded HUD during exploration scenes (hide on title, menus, and tactics)
	var story_mgr: Node = cur.get_node_or_null("StoryDialogueManager")
	var story_phase: int = int(story_mgr.get("_phase")) if story_mgr != null else 0
	var story_owns_skip: bool = story_phase in [1, 2, 3]
	var in_live_dolly: bool = (story_phase == 4)
	_hud_layer.visible = in_explore and not is_title and not _warp_root.visible
	_explore_touch_layer.visible = mobile_active and in_explore and not _warp_root.visible
	if _zoom_bar != null:
		var camera_free := not in_tactics or not get_tree().has_group("battle_camera_locked")
		_zoom_bar.visible = mobile_active and ((in_explore and _perimeter.menu_open) or in_tactics) and camera_free and (not is_title) and (not menu_open) and (not _warp_root.visible) and (not story_owns_skip) and (not in_live_dolly)
	_btn_context_skip.visible = mobile_active and ((in_live_dolly) or ((not in_explore) and (not is_title) and (not menu_open) and (not _warp_root.visible) and (not story_owns_skip)))
	# Battle controls provide their own cancel action. Keep this corner free for the boss and retreat.
	if in_tactics: _btn_context_skip.hide()
	_btn_context_skip.text = "跳过 ▸"

	# FieldHud supplies the context-sensitive button. Keep the legacy F action
	# available for scenes with their own interaction UI.
	_btn_interact.visible = get_tree().get_first_node_in_group("field_interaction") == null
	# Position enlarged [互动] (122px) and [疾跑] (98px) cleanly left of enlarged 196px minimap with zero bottom clipping
	var map_unlocked: bool = bool(GameState.flags.get("red_iron_map_unlocked", false)) or bool(GameState.flags.get("baldo_met", false))
	var right_shift: float = 236.0 if (cur.scene_file_path.ends_with("act1_red_iron_town.tscn") and map_unlocked) else 0.0
	_btn_sprint.offset_right = -(_pad_right + right_shift + 12.0)
	_btn_sprint.offset_left = -(_pad_right + right_shift + 110.0)
	_btn_sprint.offset_bottom = -(_pad_bottom + 14.0)
	_btn_sprint.offset_top = -(_pad_bottom + 112.0)

	_btn_interact.offset_right = -(_pad_right + right_shift)
	_btn_interact.offset_left = -(_pad_right + right_shift + 122.0)
	_btn_interact.offset_bottom = -(_pad_bottom + 126.0)
	_btn_interact.offset_top = -(_pad_bottom + 248.0)

	if _perimeter.chart.visible:
		var shift := _perimeter.chart.size.x+18.
		_btn_sprint.offset_left = -_pad_right-shift-110.
		_btn_sprint.offset_right = -_pad_right-shift-12.
		_btn_interact.offset_left = -_pad_right-shift-122.
		_btn_interact.offset_right = -_pad_right-shift
	if not _explore_touch_layer.visible:
		if joystick_touch_idx != -1:
			joystick_touch_idx = -1
			_joy_knob = Vector2.ZERO
			virtual_move = Vector2.ZERO
			_joy_canvas.queue_redraw()
		virtual_sprint = false

	_hud_refresh_accum += delta
	if _hud_layer.visible and _hud_refresh_accum >= 0.25:
		_hud_refresh_accum = 0.0
		_perimeter.refresh()

func _make_style(bg: Color, border: Color, bw: int, rad: int, pad_h: int = 8, pad_v: int = 5) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

func _make_zoom_btn(symbol: String, tip: String) -> Button:
	var b := Button.new()
	b.text = symbol
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(60, 60)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _font != null:
		b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", Color("fff1cf"))
	b.add_theme_color_override("font_hover_color", Color("ffe090"))
	b.add_theme_color_override("font_pressed_color", Color("0c1929"))
	var st_n := _make_style(Color(0.06, 0.12, 0.19, 0.86), Color(0.88, 0.74, 0.44, 0.86), 2, 12, 2, 2)
	var st_p := _make_style(Color(0.94, 0.78, 0.44, 0.96), Color(1.0, 0.96, 0.82, 1.0), 2, 12, 2, 2)
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_n)
	b.add_theme_stylebox_override("pressed", st_p)
	return b

func _make_medallion_action_btn(icon_path: String, fallback_txt: String, diameter: int) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if ResourceLoader.exists(icon_path):
		b.text = ""
		b.flat = true
		var tr_ic: TextureRect = TextureRect.new()
		tr_ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr_ic.texture = load(icon_path) as Texture2D
		tr_ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var m_mat: ShaderMaterial = ShaderMaterial.new()
		m_mat.shader = _medallion_clip_shader
		tr_ic.material = m_mat
		b.add_child(tr_ic)
		# Crisp readable Chinese badge pill at bottom of medallion so players recognize action immediately
		var tag_bg := PanelContainer.new()
		tag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tag_bg.offset_left = 10.0
		tag_bg.offset_right = -10.0
		tag_bg.offset_top = -34.0
		tag_bg.offset_bottom = 2.0
		tag_bg.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.09, 0.15, 0.94), Color(0.95, 0.80, 0.46, 0.95), 2, 10, 4, 2))
		b.add_child(tag_bg)
		var tag_lbl := Label.new()
		tag_lbl.text = fallback_txt
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _font != null:
			tag_lbl.add_theme_font_override("font", _font)
		tag_lbl.add_theme_font_size_override("font_size", 22)
		tag_lbl.add_theme_color_override("font_color", Color("fff4d6"))
		tag_bg.add_child(tag_lbl)
		b.button_down.connect(func() -> void: tr_ic.modulate = Color(1.22, 1.14, 0.92, 1.0))
		b.button_up.connect(func() -> void: tr_ic.modulate = Color.WHITE)
	else:
		b.text = fallback_txt
		b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68, 1.0))
		b.add_theme_font_size_override("font_size", 24)
		if _font != null:
			b.add_theme_font_override("font", _font)
		var st: StyleBoxFlat = _make_style(Color(0.10, 0.09, 0.12, 0.88), Color(0.94, 0.78, 0.40, 0.95), 2, diameter / 2, 2, 2)
		var pr: StyleBoxFlat = _make_style(Color(0.26, 0.20, 0.11, 0.96), Color(1.0, 0.94, 0.60, 1.0), 3, diameter / 2, 2, 2)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", pr)
	return b
