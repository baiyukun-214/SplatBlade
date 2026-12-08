extends CanvasLayer
class_name TownMinimapOverlay

# HD-2D Live Bottom-Right Antique-Brass Minimap + Click / [M] Expandable Interactive Full Town Map
# Features:
#   - Layered cartographic terrain (terraced guild steps, curbed cobblestone boulevard, circular forge plaza, autumn maple groves)
#   - Pitched-roof architectural footprints with drop shadows & animated golden highlights for enterable interiors
#   - Ornate brass corner filigree, subtle map grid, and compass rose
#   - Real-time district name readout + directional player beacon + color-coded quest/chest/door markers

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
var _district_lbl: Label
var _full_root: Control
var _full_canvas: Control
var _is_expanded: bool = false
var _pulse: float = 0.0
var _last_hero_pos: Vector3 = Vector3.ZERO
var _hero_heading: Vector2 = Vector2(1.0, 0.0)

func setup(hero: Node3D, npcs: Array[Dictionary], pickups: Array[Dictionary], chests: Array[Dictionary], doors: Array[Dictionary], font_res: Font) -> void:
	_hero = hero
	_npcs = npcs
	_pickups = pickups
	_chests = chests
	_doors = doors
	_font = font_res
	if _hero != null:
		_last_hero_pos = _hero.global_position

func _ready() -> void:
	layer = 16
	if _font == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font
	_build_minimap_ui()
	_build_fullmap_ui()

func _process(delta: float) -> void:
	_pulse += delta
	if _hero != null:
		var delta_pos: Vector3 = _hero.global_position - _last_hero_pos
		if Vector2(delta_pos.x, delta_pos.z).length_squared() > 0.0004:
			_hero_heading = Vector2(delta_pos.x, delta_pos.z).normalized()
		_last_hero_pos = _hero.global_position
		if _district_lbl != null:
			_district_lbl.text = _get_district_name(_hero.global_position)
	if _mini_canvas != null and _mini_panel.visible:
		_mini_canvas.queue_redraw()
	if _full_canvas != null and _is_expanded:
		_full_canvas.queue_redraw()

func _get_district_name(p: Vector3) -> String:
	if p.z > 5.8:
		return "南岸 · 枫林步道"
	if p.z < -7.2:
		return "北区 · 锻造高台"
	if p.x < -9.5:
		return "西区 · 矿石集市"
	if p.x > 9.5:
		return "东区 · 旅店工坊"
	return "中央 · 大熔炉广场"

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
	_mini_panel.offset_left = -332
	_mini_panel.offset_right = -20
	_mini_panel.offset_top = -222
	_mini_panel.offset_bottom = -18
	_mini_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.055, 0.085, 0.94), Color(0.86, 0.68, 0.36, 0.92), 2))
	add_child(_mini_panel)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_mini_panel.add_child(v)

	# Ornate top header
	var hdr: HBoxContainer = HBoxContainer.new()
	v.add_child(hdr)
	var t: Label = _make_lbl("❖ 红铁镇", 14, Color(1.0, 0.88, 0.54, 1.0))
	hdr.add_child(t)
	_district_lbl = _make_lbl("中央 · 大熔炉广场", 12, Color(0.84, 0.82, 0.76, 0.92))
	_district_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_district_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hdr.add_child(_district_lbl)

	# Map viewport with subtle inner bezel
	var map_bezel: PanelContainer = PanelContainer.new()
	map_bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bezel_style: StyleBoxFlat = StyleBoxFlat.new()
	bezel_style.bg_color = Color(0.04, 0.04, 0.06, 1.0)
	bezel_style.border_color = Color(0.55, 0.44, 0.25, 0.72)
	bezel_style.set_border_width_all(1)
	bezel_style.set_corner_radius_all(3)
	bezel_style.set_content_margin_all(2)
	map_bezel.add_theme_stylebox_override("panel", bezel_style)
	v.add_child(map_bezel)

	_mini_canvas = Control.new()
	_mini_canvas.custom_minimum_size = Vector2(284, 134)
	_mini_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mini_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mini_canvas.draw.connect(func() -> void: _draw_map(_mini_canvas, false))
	_mini_canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				toggle_full_map()
	)
	map_bezel.add_child(_mini_canvas)

	# Compact footer bar with legend dots & expand cue
	var ftr: HBoxContainer = HBoxContainer.new()
	v.add_child(ftr)
	var mini_leg: Label = _make_lbl("金框 可进  ·  ！任务  ·  ◆ 宝箱", 11, Color(0.78, 0.76, 0.72, 0.86))
	mini_leg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ftr.add_child(mini_leg)
	var hint: Label = _make_lbl("[M] 展开", 11, Color(1.0, 0.86, 0.48, 0.95))
	ftr.add_child(hint)

func _build_fullmap_ui() -> void:
	_full_root = Control.new()
	_full_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_root.visible = false
	add_child(_full_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.80)
	_full_root.add_child(dim)

	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -540
	frame.offset_right = 540
	frame.offset_top = -355
	frame.offset_bottom = 355
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.055, 0.09, 0.97), Color(0.92, 0.74, 0.40, 0.94), 2))
	_full_root.add_child(frame)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	frame.add_child(mv)

	# Title row
	var title_row: HBoxContainer = HBoxContainer.new()
	mv.add_child(title_row)
	var title: Label = _make_lbl("❖  红铁镇全区舆图  ·  四大街区与事件标记", 23, Color(1.0, 0.88, 0.52, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var btn_close: Button = _make_btn("关闭 [M / Esc]")
	btn_close.pressed.connect(toggle_full_map)
	title_row.add_child(btn_close)

	# Large interactive map canvas inside brass bezel
	var full_bezel: PanelContainer = PanelContainer.new()
	full_bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fb_style: StyleBoxFlat = StyleBoxFlat.new()
	fb_style.bg_color = Color(0.04, 0.04, 0.06, 1.0)
	fb_style.border_color = Color(0.68, 0.54, 0.30, 0.82)
	fb_style.set_border_width_all(1)
	fb_style.set_corner_radius_all(4)
	fb_style.set_content_margin_all(3)
	full_bezel.add_theme_stylebox_override("panel", fb_style)
	mv.add_child(full_bezel)

	_full_canvas = Control.new()
	_full_canvas.custom_minimum_size = Vector2(1000, 446)
	_full_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_canvas.draw.connect(func() -> void: _draw_map(_full_canvas, true))
	full_bezel.add_child(_full_canvas)

	# Legend row
	var legend: Label = _make_lbl("图例：  ➤ 你的朝向与位置    亮金屋顶 可进入室内    暗石屋顶 民居    金！主线    青！支线    金？可交付    ◆ 隐藏宝箱", 14, Color(0.90, 0.87, 0.80, 0.94))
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

func _draw_roof_building(canvas: Control, center: Vector2, w: float, h: float, enterable: bool, expanded: bool) -> void:
	var half: Vector2 = Vector2(w * 0.5, h * 0.5)
	var r: Rect2 = Rect2(center - half, Vector2(w, h))
	# Drop shadow
	var sh_off: Vector2 = Vector2(3.0, 3.0) if expanded else Vector2(1.8, 1.8)
	canvas.draw_rect(Rect2(r.position + sh_off, r.size), Color(0.01, 0.01, 0.02, 0.60), true)

	if enterable:
		# Subtle golden aura pulse for enterable interiors
		var aura_a: float = 0.24 + 0.14 * sin(_pulse * 3.4)
		canvas.draw_rect(r.grow(3.0 if expanded else 1.8), Color(1.0, 0.80, 0.30, aura_a), true)
		# Warm gilded roof slopes
		canvas.draw_rect(r, Color(0.56, 0.36, 0.16, 0.98), true)
		canvas.draw_rect(Rect2(r.position, Vector2(w, h * 0.48)), Color(0.72, 0.49, 0.22, 0.98), true)
		# Ridge line & bright brass outline
		canvas.draw_line(Vector2(r.position.x + 1.5, center.y), Vector2(r.end.x - 1.5, center.y), Color(1.0, 0.92, 0.62, 0.90), 1.6 if expanded else 1.1)
		canvas.draw_rect(r, Color(1.0, 0.86, 0.44, 0.98), false, 1.8 if expanded else 1.2)
	else:
		# Muted slate-stone pitched roof
		canvas.draw_rect(r, Color(0.17, 0.18, 0.23, 0.94), true)
		canvas.draw_rect(Rect2(r.position, Vector2(w, h * 0.48)), Color(0.23, 0.24, 0.30, 0.94), true)
		canvas.draw_line(Vector2(r.position.x + 1.5, center.y), Vector2(r.end.x - 1.5, center.y), Color(0.36, 0.38, 0.46, 0.65), 1.0)
		canvas.draw_rect(r, Color(0.38, 0.38, 0.46, 0.55), false, 1.0)

func _draw_corner_filigree(canvas: Control, sz: Vector2, expanded: bool) -> void:
	var pad: float = 7.0 if expanded else 4.0
	var arm: float = 18.0 if expanded else 9.0
	var col: Color = Color(0.92, 0.74, 0.38, 0.72)
	var lw: float = 1.6 if expanded else 1.1
	# Top-left
	canvas.draw_line(Vector2(pad, pad), Vector2(pad + arm, pad), col, lw)
	canvas.draw_line(Vector2(pad, pad), Vector2(pad, pad + arm), col, lw)
	# Top-right
	canvas.draw_line(Vector2(sz.x - pad, pad), Vector2(sz.x - pad - arm, pad), col, lw)
	canvas.draw_line(Vector2(sz.x - pad, pad), Vector2(sz.x - pad, pad + arm), col, lw)
	# Bottom-left
	canvas.draw_line(Vector2(pad, sz.y - pad), Vector2(pad + arm, sz.y - pad), col, lw)
	canvas.draw_line(Vector2(pad, sz.y - pad), Vector2(pad, sz.y - pad - arm), col, lw)
	# Bottom-right
	canvas.draw_line(Vector2(sz.x - pad, sz.y - pad), Vector2(sz.x - pad - arm, sz.y - pad), col, lw)
	canvas.draw_line(Vector2(sz.x - pad, sz.y - pad), Vector2(sz.x - pad, sz.y - pad - arm), col, lw)

func _draw_compass_rose(canvas: Control, sz: Vector2, expanded: bool) -> void:
	var r: float = 16.0 if expanded else 9.0
	var c: Vector2 = Vector2(sz.x - (30.0 if expanded else 18.0), 30.0 if expanded else 18.0)
	canvas.draw_circle(c, r + 2.0, Color(0.05, 0.05, 0.08, 0.65))
	canvas.draw_arc(c, r, 0.0, TAU, 24, Color(0.88, 0.72, 0.40, 0.68), 1.1)
	# North pointer (gold)
	var n_tri: PackedVector2Array = PackedVector2Array([c + Vector2(0.0, -r * 0.92), c + Vector2(-r * 0.28, 0.0), c + Vector2(r * 0.28, 0.0)])
	canvas.draw_colored_polygon(n_tri, Color(1.0, 0.84, 0.42, 0.95))
	# South pointer (muted)
	var s_tri: PackedVector2Array = PackedVector2Array([c + Vector2(0.0, r * 0.82), c + Vector2(-r * 0.24, 0.0), c + Vector2(r * 0.24, 0.0)])
	canvas.draw_colored_polygon(s_tri, Color(0.55, 0.56, 0.64, 0.75))
	if _font != null and expanded:
		canvas.draw_string(_font, c + Vector2(-5.0, -r - 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.88, 0.52, 0.95))

func _draw_map(canvas: Control, expanded: bool) -> void:
	var sz: Vector2 = canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# 1. Warm Obsidian-Parchment Cartographic Backdrop
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.085, 0.082, 0.115, 1.0), true)

	# 2. North Elevated Guild Terrace (Z < -7.5) with stone retaining wall & stairs
	var n_bot: float = _world_to_map(Vector3(0.0, 0.0, -7.5), sz).y
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, n_bot)), Color(0.13, 0.115, 0.165, 0.96), true)
	canvas.draw_line(Vector2(0.0, n_bot), Vector2(sz.x, n_bot), Color(0.56, 0.48, 0.38, 0.60), 2.0 if expanded else 1.2)
	canvas.draw_line(Vector2(0.0, n_bot + 2.0), Vector2(sz.x, n_bot + 2.0), Color(0.02, 0.02, 0.04, 0.55), 1.5)

	# 3. South Maple Garden Terraced Parkland (Z > 6.2)
	var g_top: float = _world_to_map(Vector3(0.0, 0.0, 6.2), sz).y
	canvas.draw_rect(Rect2(Vector2(0.0, g_top), Vector2(sz.x, sz.y - g_top)), Color(0.11, 0.18, 0.135, 0.92), true)
	canvas.draw_line(Vector2(0.0, g_top), Vector2(sz.x, g_top), Color(0.42, 0.50, 0.36, 0.45), 1.2)

	# Subtle cartographic grid lines
	var grid_col: Color = Color(0.88, 0.78, 0.56, 0.055)
	var cols: int = 8 if expanded else 6
	var rows: int = 5 if expanded else 4
	for gx: int in range(1, cols):
		var xx: float = sz.x * float(gx) / float(cols)
		canvas.draw_line(Vector2(xx, 0.0), Vector2(xx, sz.y), grid_col, 1.0)
	for gy: int in range(1, rows):
		var yy: float = sz.y * float(gy) / float(rows)
		canvas.draw_line(Vector2(0.0, yy), Vector2(sz.x, yy), grid_col, 1.0)

	# 4. Curbed Cobblestone Roads & Central Circular Great Forge Plaza
	var rd_l: Vector2 = _world_to_map(Vector3(-33.0, 0.0, -0.7), sz)
	var rd_r: Vector2 = _world_to_map(Vector3(33.0, 0.0, 2.1), sz)
	var ew_rect: Rect2 = Rect2(rd_l, rd_r - rd_l)
	var ns_t: Vector2 = _world_to_map(Vector3(-1.5, 0.0, -5.2), sz)
	var ns_b: Vector2 = _world_to_map(Vector3(1.5, 0.0, 10.2), sz)
	var ns_rect: Rect2 = Rect2(ns_t, ns_b - ns_t)
	var plaza_c: Vector2 = _world_to_map(Vector3(0.0, 0.0, 0.7), sz)
	var plaza_r: float = 46.0 if expanded else 16.0

	# Road curb border (dark stone edge)
	canvas.draw_rect(ew_rect.grow(1.5), Color(0.46, 0.36, 0.26, 0.55), true)
	canvas.draw_rect(ns_rect.grow(1.5), Color(0.46, 0.36, 0.26, 0.55), true)
	canvas.draw_circle(plaza_c, plaza_r + 2.0, Color(0.55, 0.42, 0.28, 0.65))
	# Warm brick cobblestone fill
	canvas.draw_rect(ew_rect, Color(0.28, 0.20, 0.16, 0.96), true)
	canvas.draw_rect(ns_rect, Color(0.28, 0.20, 0.16, 0.96), true)
	canvas.draw_circle(plaza_c, plaza_r, Color(0.32, 0.23, 0.18, 0.98))
	canvas.draw_arc(plaza_c, plaza_r * 0.68, 0.0, TAU, 28, Color(0.76, 0.58, 0.36, 0.32), 1.2)

	# Autumn maple canopy clusters along the South Maple Garden
	var trees: Array = [
		Vector3(-28.0, 0.0, 9.2), Vector3(-21.0, 0.0, 8.8), Vector3(-13.5, 0.0, 9.6), Vector3(-6.8, 0.0, 8.6),
		Vector3(6.8, 0.0, 8.6), Vector3(13.8, 0.0, 9.5), Vector3(20.5, 0.0, 8.8), Vector3(28.0, 0.0, 9.4),
	]
	var tr_r: float = 11.0 if expanded else 4.2
	for idx: int in range(trees.size()):
		var tp: Vector2 = _world_to_map(trees[idx] as Vector3, sz)
		var leaf_col: Color = Color(0.68, 0.26, 0.16, 0.78) if idx % 2 == 0 else Color(0.78, 0.44, 0.18, 0.78)
		canvas.draw_circle(tp + Vector2(1.5, 1.5), tr_r, Color(0.02, 0.04, 0.02, 0.45))
		canvas.draw_circle(tp, tr_r, leaf_col)
		canvas.draw_circle(tp + Vector2(-tr_r * 0.25, -tr_r * 0.25), tr_r * 0.55, Color(0.92, 0.62, 0.28, 0.45))

	# 5. Architectural Pitched-Roof Footprints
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
	var bw: float = 32.0 if expanded else 11.5
	var bh: float = 20.0 if expanded else 7.2
	for bp: Vector3 in scenic_bldgs:
		_draw_roof_building(canvas, _world_to_map(bp, sz), bw, bh, false, expanded)
	for ep: Vector3 in enterable_bldgs:
		_draw_roof_building(canvas, _world_to_map(ep, sz), bw * 1.14, bh * 1.14, true, expanded)

	# Great Forge molten hearth glow
	var forge_p: Vector2 = _world_to_map(Vector3(-1.8, 0.0, -4.6), sz)
	var glow_r: float = (18.0 if expanded else 7.5) + sin(_pulse * 3.8) * (2.5 if expanded else 1.0)
	canvas.draw_circle(forge_p, glow_r, Color(1.0, 0.42, 0.10, 0.26))
	canvas.draw_circle(forge_p, 10.0 if expanded else 4.5, Color(1.0, 0.50, 0.14, 0.96))
	canvas.draw_circle(forge_p, 5.0 if expanded else 2.2, Color(1.0, 0.90, 0.48, 1.0))

	# District titles on expanded map
	if expanded and _font != null:
		canvas.draw_string(_font, _world_to_map(Vector3(-26.5, 0.0, 4.4), sz), "西区 · 矿石集市", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.96, 0.88, 0.68, 0.78))
		canvas.draw_string(_font, _world_to_map(Vector3(-5.2, 0.0, 4.4), sz), "中央 · 大熔炉广场", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.86, 0.50, 0.86))
		canvas.draw_string(_font, _world_to_map(Vector3(13.5, 0.0, 4.4), sz), "东区 · 旅店与蒸汽工坊", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.96, 0.88, 0.68, 0.78))
		canvas.draw_string(_font, _world_to_map(Vector3(-6.2, 0.0, 12.6), sz), "南岸 · 枫林步道与星莓花园", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.72, 0.95, 0.74, 0.86))

	# 6. Enterable Building Doorways (Gold-trimmed chevron badge)
	for dr: Dictionary in _doors:
		var dp: Vector2 = _world_to_map(dr["pos"] as Vector3, sz)
		var r: float = 7.5 if expanded else 3.8
		var tri: PackedVector2Array = PackedVector2Array([dp + Vector2(0.0, -r), dp + Vector2(-r, r * 0.75), dp + Vector2(r, r * 0.75)])
		canvas.draw_circle(dp, r * 1.1, Color(0.04, 0.04, 0.07, 0.75))
		canvas.draw_colored_polygon(tri, Color(1.0, 0.82, 0.30, 0.98))
		if expanded and _font != null:
			canvas.draw_string(_font, dp + Vector2(-42.0, -14.0), "[可进] " + str(dr["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.92, 0.56, 1.0))

	# 7. Unopened Hidden Treasure Chests (Outlined Gold Diamonds)
	for ch: Dictionary in _chests:
		if bool(ch.get("opened", false)):
			continue
		var cnode: Node3D = ch["node"] as Node3D
		var cp: Vector2 = _world_to_map(cnode.global_position, sz)
		var r: float = 7.0 if expanded else 3.6
		var dia: PackedVector2Array = PackedVector2Array([cp + Vector2(0.0, -r), cp + Vector2(r, 0.0), cp + Vector2(0.0, r), cp + Vector2(-r, 0.0)])
		canvas.draw_circle(cp, r * 1.15, Color(0.05, 0.04, 0.02, 0.80))
		canvas.draw_colored_polygon(dia, Color(1.0, 0.88, 0.32, 1.0))
		if expanded and _font != null:
			canvas.draw_string(_font, cp + Vector2(10.0, 5.0), "◆ " + str(ch["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.90, 0.44, 0.96))

	# 8. Side Quest World Pickups (Pulsing Starlight Dots)
	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		if not pnode.visible:
			continue
		var pp: Vector2 = _world_to_map(pnode.global_position, sz)
		var pr: float = (5.5 if expanded else 3.0) + sin(_pulse * 5.0) * 1.1
		canvas.draw_circle(pp, pr + 2.0, Color(0.28, 0.90, 0.72, 0.30))
		canvas.draw_circle(pp, pr, Color(0.54, 0.98, 0.82, 0.98))
		if expanded and _font != null:
			canvas.draw_string(_font, pp + Vector2(10.0, 5.0), "✦ " + str(pk["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.60, 0.98, 0.84, 0.96))

	# 9. NPCs & Quest (! / ?) Signal Markers with dark outline ring
	for npc: Dictionary in _npcs:
		var nnode: Node3D = npc["node"] as Node3D
		var np: Vector2 = _world_to_map(nnode.global_position, sz)
		var qid: String = str(npc["quest_id"])
		var st: String = GameState.get_quest_status(qid) if qid != "" else ""
		var dot_col: Color = Color(0.76, 0.82, 0.90, 0.88)
		var sym: String = ""
		if qid == "mq_mine" and st != "completed":
			dot_col = Color(1.0, 0.84, 0.24, 1.0)
			sym = "！"
		elif qid != "" and st == "available":
			dot_col = Color(0.42, 0.90, 1.0, 1.0)
			sym = "！"
		elif qid != "" and st == "ready":
			dot_col = Color(1.0, 0.92, 0.34, 1.0)
			sym = "？"
		var nr: float = 5.2 if expanded else 2.8
		canvas.draw_circle(np, nr + 1.4, Color(0.03, 0.03, 0.06, 0.85))
		canvas.draw_circle(np, nr, dot_col)
		if sym != "" and _font != null:
			var fsz: int = 20 if expanded else 13
			canvas.draw_string(_font, np + Vector2(-5.0, -9.0 if expanded else -4.0), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, dot_col)
		if expanded and _font != null:
			canvas.draw_string(_font, np + Vector2(9.0, 5.0), str(npc["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.94, 0.88, 0.95))

	# 10. Player Directional Beacon (White-Gold Arrow + Pulse Halo)
	if _hero != null:
		var hp: Vector2 = _world_to_map(_hero.global_position, sz)
		var ring_r: float = (12.0 if expanded else 6.8) + sin(_pulse * 5.2) * (2.4 if expanded else 1.4)
		canvas.draw_arc(hp, ring_r, 0.0, TAU, 24, Color(1.0, 0.94, 0.64, 0.72), 1.6)
		var fwd: Vector2 = _hero_heading.normalized()
		var side: Vector2 = Vector2(-fwd.y, fwd.x)
		var tip_len: float = 9.0 if expanded else 5.5
		var wing_w: float = 5.5 if expanded else 3.4
		var arrow: PackedVector2Array = PackedVector2Array([
			hp + fwd * tip_len,
			hp - fwd * (tip_len * 0.55) + side * wing_w,
			hp - fwd * (tip_len * 0.25),
			hp - fwd * (tip_len * 0.55) - side * wing_w,
		])
		canvas.draw_circle(hp, tip_len * 0.72, Color(0.02, 0.02, 0.05, 0.70))
		canvas.draw_colored_polygon(arrow, Color(1.0, 0.98, 0.86, 1.0))

	# 11. Ornate Brass Corner Filigree & Compass Rose
	_draw_corner_filigree(canvas, sz, expanded)
	_draw_compass_rose(canvas, sz, expanded)

func _make_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(6)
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
