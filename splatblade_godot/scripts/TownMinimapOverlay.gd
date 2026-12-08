extends CanvasLayer
class_name TownMinimapOverlay

# HD-2D Live Bottom-Right Minimap + Click / [M] Expandable Interactive Full Town Map
# Draws real-time district layout, building footprints, player position, and color-coded markers:
#   - Gold !  : Main Quest NPC
#   - Cyan !  : Available Side Quest NPC
#   - Gold ?  : Ready-to-Turn-In Quest NPC
#   - Amber ^ : Enterable Building Interior
#   - Gold <> : Unopened Hidden Treasure Chest
#   - Sparkle : Side Quest World Pickup

const WORLD_MIN_X: float = -34.0
const WORLD_MAX_X: float = 34.0
const WORLD_MIN_Z: float = -12.0
const WORLD_MAX_Z: float = 14.0

var _hero: Node3D
var _npcs: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _font: Font

var _mini_panel: PanelContainer
var _mini_canvas: Control
var _full_root: Control
var _full_canvas: Control
var _is_expanded: bool = false
var _pulse: float = 0.0

func setup(hero: Node3D, npcs: Array[Dictionary], pickups: Array[Dictionary], chests: Array[Dictionary], doors: Array[Dictionary], font_res: Font) -> void:
	_hero = hero
	_npcs = npcs
	_pickups = pickups
	_chests = chests
	_doors = doors
	_font = font_res

func _ready() -> void:
	layer = 16
	if _font == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font
	_build_minimap_ui()
	_build_fullmap_ui()

func _process(delta: float) -> void:
	_pulse += delta
	if _mini_canvas != null and _mini_panel.visible:
		_mini_canvas.queue_redraw()
	if _full_canvas != null and _is_expanded:
		_full_canvas.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_M:
				toggle_full_map()
				get_viewport().set_input_as_handled()
			elif _is_expanded and ke.physical_keycode == KEY_ESCAPE:
				toggle_full_map()
				get_viewport().set_input_as_handled()

func toggle_full_map() -> void:
	_is_expanded = not _is_expanded
	_full_root.visible = _is_expanded
	_mini_panel.visible = not _is_expanded

func _build_minimap_ui() -> void:
	_mini_panel = PanelContainer.new()
	_mini_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mini_panel.offset_left = -296
	_mini_panel.offset_right = -24
	_mini_panel.offset_top = -184
	_mini_panel.offset_bottom = -22
	_mini_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.05, 0.09, 0.90), Color(0.92, 0.72, 0.38, 0.85), 2))
	add_child(_mini_panel)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_mini_panel.add_child(v)

	var hdr: HBoxContainer = HBoxContainer.new()
	v.add_child(hdr)
	var t: Label = _make_lbl("◆ 红铁镇小地图", 14, Color(1.0, 0.88, 0.52, 1.0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	var hint: Label = _make_lbl("点击 / [M] 放大", 12, Color(0.80, 0.84, 0.92, 0.88))
	hdr.add_child(hint)

	_mini_canvas = Control.new()
	_mini_canvas.custom_minimum_size = Vector2(246, 118)
	_mini_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mini_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mini_canvas.draw.connect(func() -> void: _draw_map(_mini_canvas, false))
	_mini_canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				toggle_full_map()
	)
	v.add_child(_mini_canvas)

func _build_fullmap_ui() -> void:
	_full_root = Control.new()
	_full_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_root.visible = false
	add_child(_full_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.78)
	_full_root.add_child(dim)

	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -520
	frame.offset_right = 520
	frame.offset_top = -345
	frame.offset_bottom = 345
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.05, 0.10, 0.96), Color(0.95, 0.76, 0.42, 0.92), 2))
	_full_root.add_child(frame)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	frame.add_child(mv)

	# Title row
	var tr: HBoxContainer = HBoxContainer.new()
	mv.add_child(tr)
	var title: Label = _make_lbl("◆  红铁镇全区地图  ·  四大街区与事件标记", 24, Color(1.0, 0.88, 0.50, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(title)
	var btn_close: Button = _make_btn("关闭 [M / Esc]")
	btn_close.pressed.connect(toggle_full_map)
	tr.add_child(btn_close)

	# Large interactive map canvas
	_full_canvas = Control.new()
	_full_canvas.custom_minimum_size = Vector2(980, 440)
	_full_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_canvas.draw.connect(func() -> void: _draw_map(_full_canvas, true))
	mv.add_child(_full_canvas)

	# Legend row
	var legend: Label = _make_lbl("图例：  ● 你的位置    亮金框▲ 可进入建筑    灰暗块 不可进民居    金！主线    青！支线    金？可交付    ★ 隐藏宝箱", 14, Color(0.90, 0.88, 0.82, 0.94))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(legend)

	# Fast-Travel Landmark Buttons
	var ft_row: HBoxContainer = HBoxContainer.new()
	ft_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ft_row.add_theme_constant_override("separation", 10)
	mv.add_child(ft_row)
	ft_row.add_child(_make_lbl("快速传送：", 15, Color(1.0, 0.86, 0.48, 1.0)))

	var landmarks: Array = [
		["大熔炉广场", Vector3(0.6, 0.0, 2.2)],
		["西区矿石集市", Vector3(-16.0, 0.0, 0.8)],
		["东区旅店工坊", Vector3(16.0, 0.0, 0.8)],
		["南岸枫林步道", Vector3(0.5, 0.0, 7.6)],
	]
	for lm: Array in landmarks:
		var b: Button = _make_btn(str(lm[0]))
		var dest: Vector3 = lm[1] as Vector3
		b.pressed.connect(func() -> void:
			if _hero != null:
				_hero.global_position = dest
			toggle_full_map()
		)
		ft_row.add_child(b)

	var btn_mine: Button = _make_btn("★ 潜入下层矿道 [F3]")
	btn_mine.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
	)
	ft_row.add_child(btn_mine)

func _world_to_map(wpos: Vector3, sz: Vector2) -> Vector2:
	var nx: float = clampf((wpos.x - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X), 0.03, 0.97)
	var nz: float = clampf((wpos.z - WORLD_MIN_Z) / (WORLD_MAX_Z - WORLD_MIN_Z), 0.05, 0.95)
	return Vector2(nx * sz.x, nz * sz.y)

func _draw_map(canvas: Control, expanded: bool) -> void:
	var sz: Vector2 = canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# 1. Parchment-indigo dark map backdrop
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.08, 0.12, 1.0), true)

	# 2. South Maple Garden green band (Z > 6.2)
	var g_top: float = _world_to_map(Vector3(0.0, 0.0, 6.2), sz).y
	canvas.draw_rect(Rect2(Vector2(0.0, g_top), Vector2(sz.x, sz.y - g_top)), Color(0.14, 0.22, 0.16, 0.90), true)

	# 3. North Elevated Guild Terrace band (Z < -7.5)
	var n_bot: float = _world_to_map(Vector3(0.0, 0.0, -7.5), sz).y
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, n_bot)), Color(0.14, 0.12, 0.19, 0.95), true)

	# 4. Main Red-Brick East-West Boulevard & Plaza Crossroads
	var rd_l: Vector2 = _world_to_map(Vector3(-32.0, 0.0, -0.6), sz)
	var rd_r: Vector2 = _world_to_map(Vector3(32.0, 0.0, 2.0), sz)
	canvas.draw_rect(Rect2(rd_l, rd_r - rd_l), Color(0.32, 0.22, 0.18, 0.92), true)
	var ns_t: Vector2 = _world_to_map(Vector3(-1.4, 0.0, 0.6), sz)
	var ns_b: Vector2 = _world_to_map(Vector3(1.4, 0.0, 9.6), sz)
	canvas.draw_rect(Rect2(ns_t, ns_b - ns_t), Color(0.32, 0.22, 0.18, 0.92), true)

	# 5. Building Footprints: Muted Slate = Non-Enterable Scenic; Lit Gold = Enterable Interior!
	var scenic_bldgs: Array = [
		Vector3(-30.6, 0.0, -5.6), Vector3(-24.2, 0.0, -6.0), Vector3(-8.8, 0.0, -5.8),
		Vector3(30.8, 0.0, -5.6), Vector3(1.8, 0.0, -10.8), Vector3(-19.5, 0.0, -11.0),
		Vector3(-10.5, 0.0, -11.0), Vector3(12.2, 0.0, -11.0), Vector3(21.2, 0.0, -11.0),
		Vector3(-25.5, 0.0, 12.2), Vector3(24.5, 0.0, 12.2),
	]
	var enterable_bldgs: Array = [
		Vector3(-15.5, 0.0, -5.8),
		Vector3(15.4, 0.0, -5.8),
		Vector3(24.6, 0.0, -6.0),
	]
	var bw: float = 28.0 if expanded else 9.0
	var bh: float = 18.0 if expanded else 6.0
	for bp: Vector3 in scenic_bldgs:
		var mp: Vector2 = _world_to_map(bp, sz)
		canvas.draw_rect(Rect2(mp - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh)), Color(0.18, 0.19, 0.25, 0.90), true)
		canvas.draw_rect(Rect2(mp - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh)), Color(0.40, 0.42, 0.50, 0.48), false, 1.0)
	for ep: Vector3 in enterable_bldgs:
		var mp: Vector2 = _world_to_map(ep, sz)
		var e_rect: Rect2 = Rect2(mp - Vector2(bw * 0.56, bh * 0.56), Vector2(bw * 1.12, bh * 1.12))
		canvas.draw_rect(e_rect, Color(0.68, 0.46, 0.18, 0.98), true)
		canvas.draw_rect(e_rect, Color(1.0, 0.88, 0.42, 1.0), false, 2.0 if expanded else 1.4)

	# Great Forge molten hearth icon
	var forge_p: Vector2 = _world_to_map(Vector3(-1.8, 0.0, -4.6), sz)
	canvas.draw_circle(forge_p, 11.0 if expanded else 5.0, Color(1.0, 0.46, 0.14, 0.95))

	# District titles on expanded map
	if expanded and _font != null:
		canvas.draw_string(_font, _world_to_map(Vector3(-25.0, 0.0, 4.2), sz), "西区 · 矿石集市", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.86, 0.66, 0.75))
		canvas.draw_string(_font, _world_to_map(Vector3(-4.5, 0.0, 4.2), sz), "中央 · 大熔炉广场", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.84, 0.48, 0.82))
		canvas.draw_string(_font, _world_to_map(Vector3(14.0, 0.0, 4.2), sz), "东区 · 旅店与蒸汽工坊", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.86, 0.66, 0.75))
		canvas.draw_string(_font, _world_to_map(Vector3(-5.0, 0.0, 12.6), sz), "南岸 · 枫林步道与星莓花园", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.68, 0.95, 0.72, 0.82))

	# 6. Enterable Building Doorways (Amber triangles)
	for dr: Dictionary in _doors:
		var dp: Vector2 = _world_to_map(dr["pos"] as Vector3, sz)
		var r: float = 8.0 if expanded else 4.0
		var tri: PackedVector2Array = PackedVector2Array([dp + Vector2(0.0, -r), dp + Vector2(-r, r * 0.8), dp + Vector2(r, r * 0.8)])
		canvas.draw_colored_polygon(tri, Color(1.0, 0.78, 0.28, 0.98))
		if expanded and _font != null:
			canvas.draw_string(_font, dp + Vector2(-42.0, -14.0), "[可进] " + str(dr["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.92, 0.54, 1.0))

	# 7. Unopened Hidden Treasure Chests (Gold diamonds)
	for ch: Dictionary in _chests:
		if bool(ch.get("opened", false)):
			continue
		var cnode: Node3D = ch["node"] as Node3D
		var cp: Vector2 = _world_to_map(cnode.global_position, sz)
		var r: float = 7.0 if expanded else 3.5
		var dia: PackedVector2Array = PackedVector2Array([cp + Vector2(0.0, -r), cp + Vector2(r, 0.0), cp + Vector2(0.0, r), cp + Vector2(-r, 0.0)])
		canvas.draw_colored_polygon(dia, Color(1.0, 0.88, 0.30, 1.0))
		if expanded and _font != null:
			canvas.draw_string(_font, cp + Vector2(10.0, 5.0), "★ " + str(ch["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.90, 0.42, 0.95))

	# 8. Side Quest World Pickups (Sparkling dots)
	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		if not pnode.visible:
			continue
		var pp: Vector2 = _world_to_map(pnode.global_position, sz)
		var pr: float = (6.0 if expanded else 3.2) + sin(_pulse * 5.0) * 1.2
		canvas.draw_circle(pp, pr, Color(0.45, 0.96, 0.76, 0.98))
		if expanded and _font != null:
			canvas.draw_string(_font, pp + Vector2(10.0, 5.0), "✦ " + str(pk["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.56, 0.98, 0.82, 0.96))

	# 9. NPCs & Quest (! / ?) Signal Markers
	for npc: Dictionary in _npcs:
		var nnode: Node3D = npc["node"] as Node3D
		var np: Vector2 = _world_to_map(nnode.global_position, sz)
		var qid: String = str(npc["quest_id"])
		var st: String = GameState.get_quest_status(qid) if qid != "" else ""
		var dot_col: Color = Color(0.75, 0.82, 0.92, 0.90)
		var sym: String = ""
		if qid == "mq_mine" and st != "completed":
			dot_col = Color(1.0, 0.84, 0.22, 1.0)
			sym = "！"
		elif qid != "" and st == "available":
			dot_col = Color(0.36, 0.88, 1.0, 1.0)
			sym = "！"
		elif qid != "" and st == "ready":
			dot_col = Color(1.0, 0.90, 0.30, 1.0)
			sym = "？"
		canvas.draw_circle(np, 5.5 if expanded else 3.0, dot_col)
		if sym != "" and _font != null:
			var fsz: int = 20 if expanded else 14
			canvas.draw_string(_font, np + Vector2(-5.0, -8.0 if expanded else -4.0), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, dot_col)
		if expanded and _font != null:
			canvas.draw_string(_font, np + Vector2(8.0, 5.0), str(npc["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.94, 0.88, 0.95))

	# 10. Player Position (Glowing White-Gold Pulse)
	if _hero != null:
		var hp: Vector2 = _world_to_map(_hero.global_position, sz)
		var ring_r: float = (10.0 if expanded else 5.5) + sin(_pulse * 6.0) * 2.0
		canvas.draw_arc(hp, ring_r, 0.0, TAU, 20, Color(1.0, 0.96, 0.72, 0.85), 1.8)
		canvas.draw_circle(hp, 5.5 if expanded else 3.5, Color(1.0, 1.0, 1.0, 1.0))

func _make_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(5)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _make_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(124, 34)
	b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.82, 1.0))
	b.add_theme_font_size_override("font_size", 15)
	if _font != null:
		b.add_theme_font_override("font", _font)
	return b
