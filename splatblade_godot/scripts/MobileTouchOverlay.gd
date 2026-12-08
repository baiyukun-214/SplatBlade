extends CanvasLayer

# Global iOS / Mobile Touch Controls & Safe-Area Quick Bar for SplatBlade (碎星远征)
# Registered as Autoload "MobileTouchOverlay" in project.godot.
# Auto-activates on iOS / Android / touchscreen devices (press [F10] on desktop to preview).
# Provides:
#   - Left-thumb 360-degree analog Virtual Joystick (feeds Hd2dHeroController.gd)
#   - Right-thumb Primary Interact Button (synthesizes KEY_F for NPCs, chests, doors, veins, battles)
#   - Top-center Safe-Area Quick Bar: [背包] [编队] [传送/功能] (replaces Tab/B/F1-F9/R on iPhone)

var virtual_move: Vector2 = Vector2.ZERO
var joystick_touch_idx: int = -1
var mobile_active: bool = false

var _root: Control
var _explore_layer: Control
var _top_bar: PanelContainer
var _joy_area: Control
var _joy_center: Vector2 = Vector2(100.0, 100.0)
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 72.0
var _btn_interact: Button
var _warp_root: Control
var _font: Font

func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font

	mobile_active = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	_build_ui()
	_apply_safe_area_layout()
	_root.visible = mobile_active

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- 1. Top-Center Compact Quick Bar (Backpack / Party / Warp Drawer) ---
	_top_bar = PanelContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_bar.offset_left = -215
	_top_bar.offset_right = 215
	_top_bar.offset_top = 14
	_top_bar.offset_bottom = 64
	_top_bar.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.055, 0.10, 0.86), Color(0.88, 0.72, 0.38, 0.85), 1, 22))
	_root.add_child(_top_bar)

	var th: HBoxContainer = HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", 8)
	_top_bar.add_child(th)

	var b_bag: Button = _make_pill_btn("🎒 背包")
	b_bag.pressed.connect(func() -> void:
		var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
		if pm != null and pm.has_method("open_tab"):
			pm.call("open_tab", "bag")
	)
	var b_party: Button = _make_pill_btn("⚔ 编队")
	b_party.pressed.connect(func() -> void:
		var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
		if pm != null and pm.has_method("open_tab"):
			pm.call("open_tab", "party")
	)
	var b_warp: Button = _make_pill_btn("🧭 传送/功能")
	b_warp.pressed.connect(func() -> void:
		_warp_root.visible = not _warp_root.visible
	)
	th.add_child(b_bag)
	th.add_child(b_party)
	th.add_child(b_warp)

	# --- 2. Exploration Touch Layer (Virtual Joystick + Right Interact Button) ---
	_explore_layer = Control.new()
	_explore_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_explore_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_explore_layer)

	_joy_area = Control.new()
	_joy_area.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_area.offset_left = 48
	_joy_area.offset_right = 278
	_joy_area.offset_top = -270
	_joy_area.offset_bottom = -40
	_joy_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_area.draw.connect(_draw_joystick)
	_explore_layer.add_child(_joy_area)

	_btn_interact = Button.new()
	_btn_interact.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_interact.offset_left = -158
	_btn_interact.offset_right = -48
	_btn_interact.offset_top = -158
	_btn_interact.offset_bottom = -48
	_btn_interact.text = "互动\n[F]"
	_btn_interact.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68, 1.0))
	_btn_interact.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
	_btn_interact.add_theme_font_size_override("font_size", 20)
	if _font != null:
		_btn_interact.add_theme_font_override("font", _font)
	var btn_st: StyleBoxFlat = _make_style(Color(0.14, 0.11, 0.08, 0.86), Color(1.0, 0.84, 0.42, 0.96), 2, 55)
	var btn_pr: StyleBoxFlat = _make_style(Color(0.32, 0.24, 0.12, 0.95), Color(1.0, 0.94, 0.62, 1.0), 3, 55)
	_btn_interact.add_theme_stylebox_override("normal", btn_st)
	_btn_interact.add_theme_stylebox_override("hover", btn_st)
	_btn_interact.add_theme_stylebox_override("pressed", btn_pr)
	_btn_interact.pressed.connect(func() -> void: _emit_key(KEY_F))
	_explore_layer.add_child(_btn_interact)

	# --- 3. Mobile Quick-Warp & Utility Drawer ---
	_warp_root = Control.new()
	_warp_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp_root.visible = false
	_root.add_child(_warp_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.72)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_warp_root.visible = false
	)
	_warp_root.add_child(dim)

	var wp: PanelContainer = PanelContainer.new()
	wp.set_anchors_preset(Control.PRESET_CENTER)
	wp.offset_left = -360
	wp.offset_right = 360
	wp.offset_top = -240
	wp.offset_bottom = 240
	wp.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.055, 0.10, 0.96), Color(0.92, 0.74, 0.40, 0.92), 2, 8))
	_warp_root.add_child(wp)

	var wv: VBoxContainer = VBoxContainer.new()
	wv.add_theme_constant_override("separation", 10)
	wp.add_child(wv)

	var wtitle: Label = Label.new()
	wtitle.text = "❖  移动端快捷传送与功能"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wtitle.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52, 1.0))
	wtitle.add_theme_font_size_override("font_size", 22)
	if _font != null:
		wtitle.add_theme_font_override("font", _font)
	wv.add_child(wtitle)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wv.add_child(grid)

	var destinations: Array = [
		["🏘 红铁镇 (主城)", "res://scenes/world/act1_red_iron_town.tscn"],
		["⛏ 下层矿道战棋", "res://scenes/world/act1_red_iron_mine.tscn"],
		["🔥 熔炉 Boss 战", "res://scenes/world/act1_furnace_boss.tscn"],
		["❄ 霜冻之湖渡口", "res://scenes/world/act2_frostlake_village.tscn"],
		["⚔ 冰湖战棋", "res://scenes/world/act2_frostlake_battle.tscn"],
		["🐉 苍穹裂谷 (野外/古龙)", "res://scenes/world/act_wilderness_frontier.tscn"],
	]
	for item: Array in destinations:
		var dest_path: String = str(item[1])
		var db: Button = _make_drawer_btn(str(item[0]))
		db.pressed.connect(func() -> void:
			_warp_root.visible = false
			virtual_move = Vector2.ZERO
			joystick_touch_idx = -1
			get_tree().change_scene_to_file(dest_path)
		)
		grid.add_child(db)

	var b_respawn: Button = _make_drawer_btn("↻ 刷新荒原野怪")
	b_respawn.pressed.connect(func() -> void:
		_warp_root.visible = false
		_emit_key(KEY_R)
	)
	var b_mute: Button = _make_drawer_btn("♪ 开关 BGM 静音")
	b_mute.pressed.connect(func() -> void:
		var bgm: Node = get_node_or_null("/root/BgmManager")
		if bgm != null and bgm.has_method("toggle_mute"):
			bgm.call("toggle_mute")
		_warp_root.visible = false
	)
	grid.add_child(b_respawn)
	grid.add_child(b_mute)

	var b_close: Button = _make_drawer_btn("关闭面板")
	b_close.pressed.connect(func() -> void: _warp_root.visible = false)
	wv.add_child(b_close)

func _apply_safe_area_layout() -> void:
	# Account for iPhone Dynamic Island / Notch (left/right in landscape) & Home Indicator (bottom)
	var screen_sz: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var pad_left: float = 54.0
	var pad_right: float = 54.0
	var pad_bottom: float = 34.0
	if screen_sz.x > 0 and screen_sz.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var scale_x: float = 1920.0 / float(screen_sz.x)
		var scale_y: float = 1080.0 / float(screen_sz.y)
		pad_left = maxf(48.0, float(safe.position.x) * scale_x + 16.0)
		pad_right = maxf(48.0, float(screen_sz.x - (safe.position.x + safe.size.x)) * scale_x + 16.0)
		pad_bottom = maxf(34.0, float(screen_sz.y - (safe.position.y + safe.size.y)) * scale_y + 12.0)

	_joy_area.offset_left = pad_left
	_joy_area.offset_right = pad_left + 224.0
	_joy_area.offset_bottom = -pad_bottom
	_joy_area.offset_top = -(pad_bottom + 224.0)
	_joy_center = Vector2(112.0, 112.0)

	_btn_interact.offset_right = -pad_right
	_btn_interact.offset_left = -(pad_right + 112.0)
	_btn_interact.offset_bottom = -(pad_bottom + 10.0)
	_btn_interact.offset_top = -(pad_bottom + 122.0)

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

func _input(event: InputEvent) -> void:
	# Allow desktop testing with F10
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F10:
			mobile_active = not mobile_active
			_root.visible = mobile_active
			if not mobile_active:
				virtual_move = Vector2.ZERO
				joystick_touch_idx = -1
			return

	if not mobile_active or not _explore_layer.visible or _warp_root.visible:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pt: Vector2 = _joy_area.get_global_transform_with_canvas().affine_inverse() * st.position
		var joy_rect: Rect2 = Rect2(Vector2(-30.0, -30.0), _joy_area.size + Vector2(60.0, 60.0))
		if st.pressed:
			if joystick_touch_idx == -1 and joy_rect.has_point(local_pt):
				joystick_touch_idx = st.index
				_update_joystick(local_pt)
				get_viewport().set_input_as_handled()
		else:
			if st.index == joystick_touch_idx:
				joystick_touch_idx = -1
				_joy_knob = Vector2.ZERO
				virtual_move = Vector2.ZERO
				_joy_area.queue_redraw()
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == joystick_touch_idx:
			var local_pt: Vector2 = _joy_area.get_global_transform_with_canvas().affine_inverse() * sd.position
			_update_joystick(local_pt)
			get_viewport().set_input_as_handled()

func _update_joystick(local_pt: Vector2) -> void:
	var delta_v: Vector2 = local_pt - _joy_center
	var dist: float = delta_v.length()
	if dist > _joy_radius:
		delta_v = delta_v.normalized() * _joy_radius
	_joy_knob = delta_v
	var norm: Vector2 = delta_v / _joy_radius
	if norm.length() < 0.14:
		virtual_move = Vector2.ZERO
	else:
		virtual_move = norm
	_joy_area.queue_redraw()

func _draw_joystick() -> void:
	# Soft obsidian-brass virtual analog ring
	_joy_area.draw_circle(_joy_center, _joy_radius + 8.0, Color(0.04, 0.04, 0.08, 0.42))
	_joy_area.draw_arc(_joy_center, _joy_radius + 6.0, 0.0, TAU, 36, Color(0.92, 0.76, 0.42, 0.65), 2.2)
	_joy_area.draw_arc(_joy_center, _joy_radius * 0.48, 0.0, TAU, 24, Color(0.88, 0.78, 0.56, 0.20), 1.2)
	# Glowing thumbstick knob
	var kp: Vector2 = _joy_center + _joy_knob
	_joy_area.draw_circle(kp, 32.0, Color(0.96, 0.82, 0.44, 0.25))
	_joy_area.draw_circle(kp, 24.0, Color(0.96, 0.86, 0.56, 0.86))
	_joy_area.draw_arc(kp, 24.0, 0.0, TAU, 24, Color(1.0, 0.96, 0.80, 0.95), 2.0)

func _process(_delta: float) -> void:
	if not mobile_active:
		return
	var cur: Node = get_tree().current_scene
	if cur == null:
		_explore_layer.visible = false
		_top_bar.visible = false
		return

	var hero: Hd2dHeroController = cur.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
	var menu_open: bool = (pm != null and bool(pm.get("_is_open")))
	var in_explore: bool = (hero != null and hero.input_enabled and not hero.in_tactics and not menu_open)

	# Hide top bar on title screen (when bridge has hero input_enabled == false before start)
	var is_title: bool = (cur.scene_file_path.ends_with("m0_border_bridge.tscn") and hero != null and not hero.input_enabled and not hero.in_tactics)
	_top_bar.visible = (not is_title) and (not menu_open)
	_explore_layer.visible = in_explore

	# In Red Iron Town, lift Interact button above the Bottom-Right Minimap so they never overlap!
	if cur.scene_file_path.ends_with("act1_red_iron_town.tscn"):
		_btn_interact.offset_bottom = -236.0
		_btn_interact.offset_top = -348.0
	else:
		_btn_interact.offset_bottom = -44.0
		_btn_interact.offset_top = -156.0

	if not in_explore and joystick_touch_idx != -1:
		joystick_touch_idx = -1
		_joy_knob = Vector2.ZERO
		virtual_move = Vector2.ZERO
		_joy_area.queue_redraw()

func _make_style(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _make_pill_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.flat = true
	b.custom_minimum_size = Vector2(118, 36)
	b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
	b.add_theme_font_size_override("font_size", 16)
	if _font != null:
		b.add_theme_font_override("font", _font)
	return b

func _make_drawer_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(280, 48)
	b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	b.add_theme_font_size_override("font_size", 18)
	if _font != null:
		b.add_theme_font_override("font", _font)
	return b
