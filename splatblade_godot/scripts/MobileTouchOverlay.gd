extends CanvasLayer

# Global Compact Gilded HD-2D HUD + Dynamic Floating Compass Joystick for SplatBlade (碎星远征)
# Registered as Autoload "MobileTouchOverlay" in project.godot.
# Mobile-first ergonomic scaling for iPhone landscape & 1080p desktop. Phones lay the canvas out on
# about 1773x818 (display/window/stretch/scale.mobile), where 24px type reads as roughly 11.5pt.
# - Top-Left: Party plate (3 round portraits with name / HP / SP, the purse underneath); a tap opens 编队
# - Top-Right: Location and the whole objective on one plate (a tap folds it to a tag), then 4 menu medallions (88px)
# - Bottom-Left (touch/F10): Dynamic Floating Bronze Compass Joystick (hidden when untouched, spawns at finger)
# - Bottom-Right (touch/F10): [互动] (108px) + hold-to-sprint [疾跑] (90px), kept clear of the town minimap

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

var _party_box: Control
var _hero_hp_bars: Dictionary = {}
var _hero_sp_bars: Dictionary = {}
var _currency_lbl: Label

var _right_box: VBoxContainer
var _objective_panel: PanelContainer
var _quest_lbl: Label
var _location_lbl: Label
var _quest_collapsed: bool = false
var _quest_full_text: String = ""

var _btn_interact: Button
var _btn_sprint: Button
var _btn_context_skip: Button
var _warp_root: Control
var _font: Font
var _circle_shader: Shader
var _medallion_clip_shader: Shader

## Width the objective text may use before it folds onto its second line.
const OBJECTIVE_WIDTH: float = 560.0

var _pad_left: float = 34.0
var _pad_right: float = 34.0
var _pad_bottom: float = 28.0
var _hud_refresh_accum: float = 0.0

func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font

	_circle_shader = Shader.new()
	_circle_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float dist = length(d);
	if (dist > 0.5) discard;
	vec4 c = texture(TEXTURE, UV);
	float rim = smoothstep(0.44, 0.495, dist);
	c.rgb = mix(c.rgb, vec3(0.95, 0.78, 0.42), rim * 0.65);
	COLOR = c;
}
"""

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

	# 1A. Top-left party plate: the three heroes and the purse at a glance. Tapping it opens 编队.
	_party_box = PanelContainer.new()
	_party_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_party_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_box.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.05, 0.085, 0.80), Color(0.88, 0.72, 0.38, 0.72), 1, 14, 14, 10))
	_hud_layer.add_child(_party_box)

	var party_rows: VBoxContainer = VBoxContainer.new()
	party_rows.add_theme_constant_override("separation", 7)
	party_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_box.add_child(party_rows)

	var portraits_row: HBoxContainer = HBoxContainer.new()
	portraits_row.add_theme_constant_override("separation", 16)
	portraits_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_rows.add_child(portraits_row)

	var hero_defs: Array = [
		["ash", "艾什", "res://assets/portraits/portrait_ash.png"],
		["lyra", "莱拉", "res://assets/portraits/portrait_lyra.png"],
		["mia", "米娅", "res://assets/portraits/portrait_mia.png"],
	]
	for hd: Array in hero_defs:
		portraits_row.add_child(_make_compact_portrait(str(hd[0]), str(hd[1]), str(hd[2])))

	var purse_rule: ColorRect = ColorRect.new()
	purse_rule.color = Color(0.88, 0.72, 0.38, 0.26)
	purse_rule.custom_minimum_size = Vector2(0, 1)
	purse_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_rows.add_child(purse_rule)

	_currency_lbl = Label.new()
	_currency_lbl.text = "● 星币 240 G      ✦ 星陨铁 ×2"
	_currency_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58, 1.0))
	_currency_lbl.add_theme_font_size_override("font_size", 24)
	if _font != null:
		_currency_lbl.add_theme_font_override("font", _font)
	party_rows.add_child(_currency_lbl)
	_add_tap_overlay(_party_box, func() -> void: _open_menu_tab("party"))

	# 1B. Top-right: where we are and what to do next on one readable plate, then the menu.
	# The plate is the quest entry itself, so the tracker never truncates and needs no extra button.
	_right_box = VBoxContainer.new()
	_right_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_right_box.add_theme_constant_override("separation", 12)
	_right_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_right_box)

	_objective_panel = PanelContainer.new()
	_objective_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_style: StyleBoxFlat = _make_style(Color(0.05, 0.05, 0.085, 0.80), Color(0.88, 0.72, 0.38, 0.72), 1, 12, 16, 8)
	_objective_panel.add_theme_stylebox_override("panel", plate_style)
	_right_box.add_child(_objective_panel)

	var objective_rows: VBoxContainer = VBoxContainer.new()
	objective_rows.add_theme_constant_override("separation", 3)
	objective_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.add_child(objective_rows)

	_location_lbl = Label.new()
	_location_lbl.text = "当前位置 · 边境石桥"
	_location_lbl.add_theme_color_override("font_color", Color(0.70, 0.84, 0.86, 0.96))
	_location_lbl.add_theme_font_size_override("font_size", 24)
	if _font != null:
		_location_lbl.add_theme_font_override("font", _font)
	objective_rows.add_child(_location_lbl)

	_quest_lbl = Label.new()
	_quest_lbl.text = "⚑ 任务"
	_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64, 1.0))
	_quest_lbl.add_theme_font_size_override("font_size", 28)
	if _font != null:
		_quest_lbl.add_theme_font_override("font", _font)
	objective_rows.add_child(_quest_lbl)
	_add_tap_overlay(_objective_panel, func() -> void:
		_quest_collapsed = not _quest_collapsed
		_refresh_hud_data()
	)

	var icon_row: HBoxContainer = HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_END
	icon_row.add_theme_constant_override("separation", 8)
	icon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	_right_box.add_child(icon_row)

	icon_row.add_child(_make_circle_menu_btn("res://assets/ui/hud_icon_bag.png", "囊", "背包", func() -> void: _open_menu_tab("bag")))
	icon_row.add_child(_make_circle_menu_btn("res://assets/ui/hud_icon_party.png", "队", "编队", func() -> void: _open_menu_tab("party")))
	icon_row.add_child(_make_circle_menu_btn("res://assets/ui/hud_icon_forge.png", "锻", "装备", func() -> void: _open_menu_tab("equip")))
	icon_row.add_child(_make_circle_menu_btn("res://assets/ui/hud_icon_warp.png", "传", "传送", func() -> void:
		_warp_root.visible = not _warp_root.visible
	))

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

	_btn_interact = _make_medallion_action_btn("res://assets/ui/hud_icon_interact.png", "互动", 108)
	_btn_interact.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_interact.pressed.connect(func() -> void: _emit_key(KEY_F))
	_explore_touch_layer.add_child(_btn_interact)

	_btn_sprint = _make_medallion_action_btn("res://assets/ui/hud_icon_sprint.png", "疾跑", 90)
	_btn_sprint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_sprint.button_down.connect(func() -> void: virtual_sprint = true)
	_btn_sprint.button_up.connect(func() -> void: virtual_sprint = false)
	_explore_touch_layer.add_child(_btn_sprint)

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
	_btn_context_skip.add_theme_stylebox_override("normal", plate_style)
	_btn_context_skip.add_theme_stylebox_override("hover", plate_style)
	_btn_context_skip.add_theme_stylebox_override("pressed", plate_style)
	_btn_context_skip.pressed.connect(func() -> void: _emit_key(KEY_ESCAPE))
	_root.add_child(_btn_context_skip)

	# --- 3. Quick-Warp & Utility Drawer ---
	_warp_root = Control.new()
	_warp_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp_root.visible = false
	_root.add_child(_warp_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.74)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_warp_root.visible = false
	)
	_warp_root.add_child(dim)

	var wp: PanelContainer = PanelContainer.new()
	wp.set_anchors_preset(Control.PRESET_CENTER)
	wp.offset_left = -420
	wp.offset_right = 420
	wp.offset_top = -290
	wp.offset_bottom = 290
	wp.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.055, 0.10, 0.96), Color(0.92, 0.74, 0.40, 0.92), 2, 10, 20, 16))
	_warp_root.add_child(wp)

	var wv: VBoxContainer = VBoxContainer.new()
	wv.add_theme_constant_override("separation", 12)
	wp.add_child(wv)

	var wtitle: Label = Label.new()
	wtitle.text = "❖  地点传送与调试"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wtitle.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52, 1.0))
	wtitle.add_theme_font_size_override("font_size", 28)
	if _font != null:
		wtitle.add_theme_font_override("font", _font)
	wv.add_child(wtitle)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wv.add_child(grid)

	var destinations: Array = [
		["红铁镇（主城）", "res://scenes/world/act1_red_iron_town.tscn"],
		["下层矿道战棋", "res://scenes/world/act1_red_iron_mine.tscn"],
		["熔炉 Boss 战", "res://scenes/world/act1_furnace_boss.tscn"],
		["霜冻之湖渡口", "res://scenes/world/act2_frostlake_village.tscn"],
		["冰湖战棋", "res://scenes/world/act2_frostlake_battle.tscn"],
		["苍穹裂谷（野外/古龙）", "res://scenes/world/act_wilderness_frontier.tscn"],
	]
	for item: Array in destinations:
		var dest_path: String = str(item[1])
		var db: Button = _make_drawer_btn(str(item[0]))
		db.pressed.connect(func() -> void:
			_warp_root.visible = false
			virtual_move = Vector2.ZERO
			virtual_sprint = false
			joystick_touch_idx = -1
			get_tree().change_scene_to_file(dest_path)
		)
		grid.add_child(db)

	# Developer shortcuts for device testing, kept apart from the destinations above.
	var b_respawn: Button = _make_drawer_btn("调试 · ↻ 刷新荒原野怪")
	b_respawn.pressed.connect(func() -> void:
		_warp_root.visible = false
		_emit_key(KEY_R)
	)
	var b_mute: Button = _make_drawer_btn("调试 · ♪ 开关 BGM 静音")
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

## One hero on the party plate: round portrait, then name, HP and SP stacked beside it.
func _make_compact_portrait(hero_id: String, uname: String, tex_path: String) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var ring: PanelContainer = PanelContainer.new()
	ring.custom_minimum_size = Vector2(70, 70)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.07, 0.11, 0.94), Color(0.92, 0.76, 0.40, 0.95), 2, 35, 3, 3))
	hb.add_child(ring)

	var tr_rect: TextureRect = TextureRect.new()
	tr_rect.custom_minimum_size = Vector2(64, 64)
	tr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(tex_path):
		tr_rect.texture = load(tex_path) as Texture2D
	var smat: ShaderMaterial = ShaderMaterial.new()
	smat.shader = _circle_shader
	tr_rect.material = smat
	ring.add_child(tr_rect)

	var stats: VBoxContainer = VBoxContainer.new()
	stats.add_theme_constant_override("separation", 5)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(stats)

	var nl: Label = Label.new()
	nl.text = uname
	nl.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78, 0.98))
	nl.add_theme_font_size_override("font_size", 24)
	if _font != null:
		nl.add_theme_font_override("font", _font)
	stats.add_child(nl)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(108, 10)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.show_percentage = false
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.add_theme_stylebox_override("background", _make_flat_bar(Color(0.12, 0.12, 0.16, 0.92)))
	hp_bar.add_theme_stylebox_override("fill", _make_flat_bar(Color(0.28, 0.84, 0.44, 1.0)))
	stats.add_child(hp_bar)
	_hero_hp_bars[hero_id] = hp_bar

	var sp_bar: ProgressBar = ProgressBar.new()
	sp_bar.custom_minimum_size = Vector2(108, 7)
	sp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_bar.show_percentage = false
	sp_bar.max_value = 4
	sp_bar.value = 4
	sp_bar.add_theme_stylebox_override("background", _make_flat_bar(Color(0.10, 0.12, 0.18, 0.92)))
	sp_bar.add_theme_stylebox_override("fill", _make_flat_bar(Color(0.32, 0.72, 0.98, 1.0)))
	stats.add_child(sp_bar)
	_hero_sp_bars[hero_id] = sp_bar

	return hb

func _open_menu_tab(tab_name: String) -> void:
	var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
	if pm != null and pm.has_method("open_tab"):
		pm.call("open_tab", tab_name)

## A transparent button stretched over a plate, so the whole plate is one touch target.
func _add_tap_overlay(parent: Control, callback: Callable) -> void:
	var tap: Button = Button.new()
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for state_name in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(state_name, empty)
	tap.pressed.connect(callback)
	parent.add_child(tap)

func _make_circle_menu_btn(icon_path: String, fallback_glyph: String, caption: String, cb: Callable) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var has_tex: bool = ResourceLoader.exists(icon_path)
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(88, 88)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if has_tex:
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
		b.button_down.connect(func() -> void: tr_ic.modulate = Color(1.18, 1.12, 0.95, 1.0))
		b.button_up.connect(func() -> void: tr_ic.modulate = Color.WHITE)
	else:
		b.text = fallback_glyph
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
		b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.88, 1.0))
		b.add_theme_font_size_override("font_size", 28)
		if _font != null:
			b.add_theme_font_override("font", _font)
		var st: StyleBoxFlat = _make_style(Color(0.08, 0.075, 0.12, 0.90), Color(0.88, 0.72, 0.38, 0.94), 2, 38, 0, 0)
		var pr: StyleBoxFlat = _make_style(Color(0.24, 0.19, 0.11, 0.96), Color(1.0, 0.92, 0.56, 1.0), 2, 38, 0, 0)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", pr)
		b.add_theme_stylebox_override("pressed", pr)
	b.pressed.connect(cb)
	vb.add_child(b)

	var lbl: Label = Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.78, 0.98))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_font_size_override("font_size", 22)
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	vb.add_child(lbl)
	return vb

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

	_party_box.offset_left = _pad_left
	_party_box.offset_top = 18.0
	_right_box.offset_right = -_pad_right
	_right_box.offset_left = -(_pad_right + OBJECTIVE_WIDTH + 32.0)
	_right_box.offset_top = 18.0
	_btn_context_skip.offset_right = -_pad_right
	_btn_context_skip.offset_left = -(_pad_right + 136.0)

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
	# Allow desktop preview of mobile floating joystick & touch buttons via F10
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F10:
			mobile_active = not mobile_active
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
			# Left-half invisible dynamic touch zone (avoids top-left portraits & notch)
			var in_left_zone: bool = st.position.x >= _pad_left * 0.5 and st.position.x <= vp_sz.x * 0.48 and st.position.y >= 175.0 and st.position.y <= vp_sz.y - 12.0
			if joystick_touch_idx == -1 and in_left_zone:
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

func _refresh_hud_data() -> void:
	_currency_lbl.text = "● 星币 " + str(GameState.gold) + " G      ✦ 星陨铁 ×" + str(GameState.get_item_count("star_iron"))
	for hid: String in ["ash", "lyra", "mia"]:
		if GameState.party.has(hid):
			var max_hp: int = GameState.get_hero_max_hp(hid)
			var cur_hp: int = int(GameState.party[hid].get("cur_hp", max_hp))
			var cur_sp: int = int(GameState.party[hid].get("cur_sp", 4))
			if _hero_hp_bars.has(hid):
				var hb: ProgressBar = _hero_hp_bars[hid] as ProgressBar
				hb.max_value = max_hp
				hb.value = clampi(cur_hp, 0, max_hp)
			if _hero_sp_bars.has(hid):
				var sb: ProgressBar = _hero_sp_bars[hid] as ProgressBar
				sb.value = clampi(cur_sp, 0, 4)

	var current_scene: Node = get_tree().current_scene
	if _location_lbl != null and current_scene != null:
		_location_lbl.text = "当前位置 · " + GameState.get_scene_label(current_scene.scene_file_path)
	if _quest_lbl == null:
		return
	# The whole objective stays readable (up to two lines); a tap folds it to a tag.
	_quest_full_text = GameState.get_active_objective()
	if _quest_collapsed:
		_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		_quest_lbl.custom_minimum_size = Vector2.ZERO
		_quest_lbl.text = "⚑ 任务 ▸"
	else:
		_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_quest_lbl.custom_minimum_size = Vector2(OBJECTIVE_WIDTH, 0)
		_quest_lbl.text = "⚑ " + _quest_full_text

func _process(delta: float) -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		_hud_layer.visible = false
		_explore_touch_layer.visible = false
		_btn_context_skip.visible = false
		return

	var hero: Hd2dHeroController = cur.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
	var map_modal_open: bool = false
	for mm: Node in get_tree().get_nodes_in_group("town_minimap_modal"):
		if mm != null and mm.has_method("is_modal_open") and bool(mm.call("is_modal_open")):
			map_modal_open = true
			break
	var menu_open: bool = (pm != null and bool(pm.get("_is_open"))) or map_modal_open
	var is_title: bool = cur.scene_file_path.ends_with("title_screen.tscn") or (cur.scene_file_path.ends_with("m0_border_bridge.tscn") and hero != null and not hero.input_enabled and not hero.in_tactics)
	var in_tactics: bool = (hero != null and hero.in_tactics) or cur.scene_file_path.contains("battle") or cur.scene_file_path.contains("mine") or cur.scene_file_path.contains("boss")
	var in_explore: bool = (hero != null and hero.input_enabled and not in_tactics and not menu_open)

	# Show gilded HUD during exploration scenes (hide on title, menus, and tactics)
	_hud_layer.visible = in_explore and not is_title and not _warp_root.visible
	_explore_touch_layer.visible = mobile_active and in_explore and not _warp_root.visible
	_btn_context_skip.visible = mobile_active and (not in_explore) and (not is_title) and (not menu_open) and (not _warp_root.visible)
	if _btn_context_skip.visible and in_tactics:
		var bridge := cur.get_node_or_null("BridgeTacticsManager") as BridgeTacticsManager
		if bridge != null:
			# Movement has its own return button. Target selection still needs a touch cancel.
			_btn_context_skip.visible = bridge.state == BridgeTacticsManager.BattleState.PLAYER_TARGET
	_btn_context_skip.text = "取消" if in_tactics else "跳过 ▸"

	# Position enlarged [互动] (108px) and [疾跑] (90px) cleanly left of enlarged 196px minimap with zero bottom clipping
	var map_unlocked: bool = bool(GameState.flags.get("red_iron_map_unlocked", false)) or bool(GameState.flags.get("baldo_met", false))
	var right_shift: float = 228.0 if (cur.scene_file_path.ends_with("act1_red_iron_town.tscn") and map_unlocked) else 0.0
	_btn_sprint.offset_right = -(_pad_right + right_shift + 9.0)
	_btn_sprint.offset_left = -(_pad_right + right_shift + 99.0)
	_btn_sprint.offset_bottom = -(_pad_bottom + 14.0)
	_btn_sprint.offset_top = -(_pad_bottom + 104.0)

	_btn_interact.offset_right = -(_pad_right + right_shift)
	_btn_interact.offset_left = -(_pad_right + right_shift + 108.0)
	_btn_interact.offset_bottom = -(_pad_bottom + 116.0)
	_btn_interact.offset_top = -(_pad_bottom + 224.0)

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
		_refresh_hud_data()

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

func _make_flat_bar(col: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(3)
	return s

func _make_drawer_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(340, 56)
	b.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.44, 1.0))
	b.add_theme_font_size_override("font_size", 23)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st_n: StyleBoxFlat = _make_style(Color(0.10, 0.11, 0.16, 0.95), Color(0.76, 0.60, 0.30, 0.88), 2, 8, 14, 8)
	var st_h: StyleBoxFlat = _make_style(Color(0.20, 0.16, 0.10, 0.98), Color(1.0, 0.84, 0.44, 1.0), 2, 8, 14, 8)
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	return b

func _make_medallion_action_btn(icon_path: String, fallback_txt: String, diameter: int) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(diameter, diameter)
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
