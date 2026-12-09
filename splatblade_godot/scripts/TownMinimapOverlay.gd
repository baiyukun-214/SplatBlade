extends CanvasLayer
class_name TownMinimapOverlay

# Compact Circular 2.2x Zoomed Antique Parchment Minimap + 0.38s Unfurling Scroll Full Map
# Synced to the Expanded 6-District Red Iron Town (96m x 40m: North Guild Terrace + Canal + Lakeside Pier)

const WORLD_MIN_X: float = -52.0
const WORLD_MAX_X: float = 52.0
const WORLD_MIN_Z: float = -15.0
const WORLD_MAX_Z: float = 25.0
const MINI_SIZE: float = 154.0
const MINI_ZOOM: float = 2.2

var _hero: Node3D
var _npcs: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _font: Font

var _mini_root: Control
var _mini_canvas: Control
var _expand_btn: Button
var _district_pill: Label

var _full_root: Control
var _scroll_frame: Control
var _full_canvas: Control
var _tutorial_root: Control
var _scroll_tween: Tween

var _is_expanded: bool = false
var _map_unlocked: bool = false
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
	_map_unlocked = bool(GameState.flags.get("red_iron_map_unlocked", false)) or bool(GameState.flags.get("baldo_met", false))
	_build_minimap_ui()
	_build_fullmap_ui()
	_build_tutorial_ui()
	_mini_root.visible = _map_unlocked

func unlock_map_with_tutorial() -> void:
	if _map_unlocked:
		return
	_map_unlocked = true
	GameState.flags["red_iron_map_unlocked"] = true
	if GameState.get_item_count("red_iron_map") <= 0:
		GameState.set_item_count("red_iron_map", 1)
	GameState.save_game()
	_mini_root.visible = true
	_tutorial_root.visible = true
	_tutorial_root.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_tutorial_root, "modulate:a", 1.0, 0.24)

func _process(delta: float) -> void:
	_pulse += delta
	if _hero != null:
		var delta_pos: Vector3 = _hero.global_position - _last_hero_pos
		if Vector2(delta_pos.x, delta_pos.z).length_squared() > 0.0004:
			_hero_heading = Vector2(delta_pos.x, delta_pos.z).normalized()
		_last_hero_pos = _hero.global_position
		if _district_pill != null:
			_district_pill.text = _get_district_name(_hero.global_position)
	if _mini_canvas != null and _mini_root.visible:
		_mini_canvas.queue_redraw()
	if _full_canvas != null and _is_expanded:
		_full_canvas.queue_redraw()

func _get_district_name(p: Vector3) -> String:
	if p.z > 15.8:
		return "河畔 · 老码头与星莓园"
	if p.z > 5.8:
		return "南岸 · 枫林运河步道"
	if p.z < -7.2:
		return "北区 · 自由同盟高台"
	if p.x < -12.0:
		return "西区 · 矿石集市"
	if p.x > 12.0:
		return "东区 · 旅店与工坊"
	return "中央 · 大熔炉广场"

func _unhandled_input(event: InputEvent) -> void:
	if not _map_unlocked:
		return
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
	if not _map_unlocked:
		return
	if _scroll_tween != null:
		_scroll_tween.kill()
	_is_expanded = not _is_expanded
	if _is_expanded:
		_mini_root.visible = false
		_full_root.visible = true
		_scroll_frame.pivot_offset = _scroll_frame.size * 0.5
		_scroll_frame.scale = Vector2(0.06, 1.0)
		_scroll_frame.modulate.a = 0.0
		_scroll_tween = create_tween().set_parallel(true)
		_scroll_tween.tween_property(_scroll_frame, "scale:x", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_scroll_tween.tween_property(_scroll_frame, "modulate:a", 1.0, 0.22)
	else:
		_scroll_frame.pivot_offset = _scroll_frame.size * 0.5
		_scroll_tween = create_tween().set_parallel(true)
		_scroll_tween.tween_property(_scroll_frame, "scale:x", 0.06, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_scroll_tween.tween_property(_scroll_frame, "modulate:a", 0.0, 0.22)
		_scroll_tween.chain().tween_callback(func() -> void:
			_full_root.visible = false
			_mini_root.visible = _map_unlocked
		)

func _build_minimap_ui() -> void:
	_mini_root = Control.new()
	_mini_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mini_root.offset_left = -(MINI_SIZE + 26.0)
	_mini_root.offset_right = -22.0
	_mini_root.offset_top = -(MINI_SIZE + 42.0)
	_mini_root.offset_bottom = -18.0
	_mini_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mini_root)

	_mini_canvas = Control.new()
	_mini_canvas.position = Vector2(0.0, 0.0)
	_mini_canvas.size = Vector2(MINI_SIZE, MINI_SIZE)
	_mini_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mini_canvas.draw.connect(_draw_circular_minimap)
	_mini_canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				toggle_full_map()
	)
	_mini_root.add_child(_mini_canvas)

	_expand_btn = Button.new()
	_expand_btn.position = Vector2(MINI_SIZE - 26.0, 2.0)
	_expand_btn.size = Vector2(26.0, 26.0)
	_expand_btn.text = "⤢"
	_expand_btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
	_expand_btn.add_theme_font_size_override("font_size", 13)
	var ex_st: StyleBoxFlat = _make_style(Color(0.14, 0.11, 0.08, 0.94), Color(0.92, 0.76, 0.40, 0.96), 1, 13)
	_expand_btn.add_theme_stylebox_override("normal", ex_st)
	_expand_btn.add_theme_stylebox_override("hover", ex_st)
	_expand_btn.add_theme_stylebox_override("pressed", ex_st)
	_expand_btn.pressed.connect(toggle_full_map)
	_mini_root.add_child(_expand_btn)

	_district_pill = _make_lbl("中央 · 大熔炉广场", 11, Color(0.98, 0.90, 0.68, 0.96))
	_district_pill.position = Vector2(-12.0, MINI_SIZE + 4.0)
	_district_pill.size = Vector2(MINI_SIZE + 24.0, 18.0)
	_district_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mini_root.add_child(_district_pill)

func _build_fullmap_ui() -> void:
	_full_root = Control.new()
	_full_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_root.visible = false
	add_child(_full_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.04, 0.78)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			toggle_full_map()
	)
	_full_root.add_child(dim)

	_scroll_frame = Control.new()
	_scroll_frame.set_anchors_preset(Control.PRESET_CENTER)
	_scroll_frame.offset_left = -470
	_scroll_frame.offset_right = 470
	_scroll_frame.offset_top = -295
	_scroll_frame.offset_bottom = 295
	_full_root.add_child(_scroll_frame)

	for side_x: float in [-18.0, 938.0]:
		var roller: Panel = Panel.new()
		roller.position = Vector2(side_x, -10.0)
		roller.size = Vector2(20.0, 610.0)
		roller.add_theme_stylebox_override("panel", _make_style(Color(0.32, 0.20, 0.11, 1.0), Color(0.86, 0.68, 0.34, 0.96), 2, 8))
		_scroll_frame.add_child(roller)

	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.84, 0.75, 0.58, 0.98), Color(0.46, 0.30, 0.16, 0.98), 3, 6))
	_scroll_frame.add_child(frame)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	frame.add_child(mv)

	var title_row: HBoxContainer = HBoxContainer.new()
	mv.add_child(title_row)
	var title: Label = _make_lbl("❖  红铁镇手绘舆图  ·  六大街区与快速传送", 20, Color(0.20, 0.12, 0.06, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var btn_close: Button = _make_btn("收起卷轴 [M]")
	btn_close.pressed.connect(toggle_full_map)
	title_row.add_child(btn_close)

	var full_bezel: PanelContainer = PanelContainer.new()
	full_bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fb_style: StyleBoxFlat = _make_style(Color(0.80, 0.70, 0.52, 1.0), Color(0.48, 0.34, 0.18, 0.88), 2, 4)
	fb_style.set_content_margin_all(2)
	full_bezel.add_theme_stylebox_override("panel", fb_style)
	mv.add_child(full_bezel)

	_full_canvas = Control.new()
	_full_canvas.custom_minimum_size = Vector2(880, 390)
	_full_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_canvas.draw.connect(func() -> void: _draw_full_parchment_map(_full_canvas))
	full_bezel.add_child(_full_canvas)

	var legend: Label = _make_lbl("图例：  ➤ 你的位置    棕金屋顶 可进室内    蓝带 星莓运河与木桥    ！任务    ◆ 隐藏宝箱", 13, Color(0.24, 0.16, 0.08, 0.95))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(legend)

	var ft_row: HBoxContainer = HBoxContainer.new()
	ft_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ft_row.add_theme_constant_override("separation", 6)
	mv.add_child(ft_row)
	ft_row.add_child(_make_lbl("传送：", 13, Color(0.26, 0.15, 0.06, 1.0)))

	var landmarks: Array = [
		["大熔炉广场", Vector3(0.6, 0.0, 2.2)],
		["北区高台", Vector3(1.8, 1.85, -9.2)],
		["西区集市", Vector3(-24.0, 0.0, 0.8)],
		["东区工坊", Vector3(24.0, 0.0, 0.8)],
		["南岸步道", Vector3(0.5, 0.0, 8.6)],
		["星莓老码头", Vector3(-8.5, 0.0, 18.8)],
	]
	for lm: Array in landmarks:
		var b: Button = _make_btn(str(lm[0]))
		b.custom_minimum_size = Vector2(102, 30)
		var dest: Vector3 = lm[1] as Vector3
		b.pressed.connect(func() -> void:
			if _hero != null:
				_hero.global_position = dest
			toggle_full_map()
		)
		ft_row.add_child(b)

func _build_tutorial_ui() -> void:
	_tutorial_root = Control.new()
	_tutorial_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tutorial_root.visible = false
	add_child(_tutorial_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.72)
	_tutorial_root.add_child(dim)

	var card: PanelContainer = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -260
	card.offset_right = 260
	card.offset_top = -148
	card.offset_bottom = 148
	card.add_theme_stylebox_override("panel", _make_style(Color(0.88, 0.80, 0.64, 0.98), Color(0.48, 0.30, 0.14, 0.98), 3, 8))
	_tutorial_root.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var h: Label = _make_lbl("✦ 获得关键道具【红铁镇手绘舆图】", 19, Color(0.32, 0.16, 0.04, 1.0))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)

	var body: Label = _make_lbl(
		"巴尔多将红铁镇的手绘羊皮舆图交给了你（已收入背包）：\n\n" +
		"• 右下角现已解锁【局部缩放罗盘小地图】，实时显示周边街区、可进入店铺与任务标记。\n" +
		"• 点击小地图或右上角 ⤢（键盘按 M）可展开完整羊皮卷轴，并直接快速传送至六大街区。",
		14, Color(0.20, 0.13, 0.07, 0.96)
	)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)

	var ok_btn: Button = _make_btn("收好舆图 · 继续探索")
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_btn.pressed.connect(func() -> void: _tutorial_root.visible = false)
	vb.add_child(ok_btn)

func _world_to_mini(wpos: Vector3, center_px: Vector2) -> Vector2:
	var hero_p: Vector3 = _hero.global_position if _hero != null else Vector3.ZERO
	var px_per_meter: float = 3.8 * MINI_ZOOM * 0.5
	return center_px + Vector2((wpos.x - hero_p.x) * px_per_meter, (wpos.z - hero_p.z) * px_per_meter)

func _world_to_full(wpos: Vector3, sz: Vector2) -> Vector2:
	var nx: float = clampf((wpos.x - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X), 0.03, 0.97)
	var nz: float = clampf((wpos.z - WORLD_MIN_Z) / (WORLD_MAX_Z - WORLD_MIN_Z), 0.05, 0.95)
	return Vector2(nx * sz.x, nz * sz.y)

func _draw_circular_minimap() -> void:
	var sz: Vector2 = _mini_canvas.size
	var c: Vector2 = sz * 0.5
	var rad: float = minf(sz.x, sz.y) * 0.5 - 4.0

	_mini_canvas.draw_circle(c, rad + 3.0, Color(0.14, 0.10, 0.06, 0.94))
	_mini_canvas.draw_circle(c, rad, Color(0.84, 0.76, 0.60, 0.96))
	_mini_canvas.draw_circle(c, rad - 4.0, Color(0.88, 0.80, 0.64, 0.96))

	var clip_r: float = rad - 6.0

	# South Starberry Canal water ribbon
	var canal_y: float = _world_to_mini(Vector3(0.0, 0.0, 13.8), c).y
	if absf(canal_y - c.y) < clip_r:
		var hw: float = sqrt(maxf(0.0, clip_r * clip_r - (canal_y - c.y) * (canal_y - c.y)))
		_mini_canvas.draw_line(Vector2(c.x - hw, canal_y), Vector2(c.x + hw, canal_y), Color(0.28, 0.52, 0.64, 0.82), 18.0)

	# Main Boulevard, Promenade, and Lakeside Road
	for road_z: float in [-9.4, 0.6, 8.8, 18.8]:
		var ry: float = _world_to_mini(Vector3(0.0, 0.0, road_z), c).y
		if absf(ry - c.y) < clip_r:
			var half_w: float = sqrt(maxf(0.0, clip_r * clip_r - (ry - c.y) * (ry - c.y)))
			var rw: float = 12.0 if road_z == 0.6 else 8.0
			_mini_canvas.draw_line(Vector2(c.x - half_w, ry), Vector2(c.x + half_w, ry), Color(0.56, 0.44, 0.30, 0.72), rw + 2.5)
			_mini_canvas.draw_line(Vector2(c.x - half_w, ry), Vector2(c.x + half_w, ry), Color(0.76, 0.66, 0.50, 0.95), rw)

	# Canal Bridges on minimap
	for bx: float in [-18.0, 0.0, 18.0]:
		var bp: Vector2 = _world_to_mini(Vector3(bx, 0.0, 13.8), c)
		if bp.distance_to(c) < clip_r - 4.0:
			_mini_canvas.draw_rect(Rect2(bp - Vector2(6.0, 10.0), Vector2(12.0, 20.0)), Color(0.56, 0.38, 0.22, 0.96), true)

	# Enterable Buildings
	var enterable_bldgs: Array = [
		[Vector3(-15.5, 0.0, -5.8), "锻"],
		[Vector3(15.4, 0.0, -5.8), "酒"],
		[Vector3(24.6, 0.0, -6.0), "工"],
		[Vector3(1.8, 1.85, -12.4), "盟"],
	]
	for eb: Array in enterable_bldgs:
		var p: Vector2 = _world_to_mini(eb[0] as Vector3, c)
		if p.distance_to(c) < clip_r - 6.0:
			var r: Rect2 = Rect2(p - Vector2(10.0, 6.5), Vector2(20.0, 13.0))
			_mini_canvas.draw_rect(r, Color(0.58, 0.34, 0.14, 0.96), true)
			_mini_canvas.draw_rect(r, Color(0.98, 0.82, 0.36, 1.0), false, 1.3)
			if _font != null:
				_mini_canvas.draw_string(_font, p + Vector2(-5.0, 4.0), str(eb[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.95, 0.78, 1.0))

	# Great Forge molten badge
	var fp: Vector2 = _world_to_mini(Vector3(-1.8, 0.0, -4.6), c)
	if fp.distance_to(c) < clip_r - 4.0:
		_mini_canvas.draw_circle(fp, 7.2 + sin(_pulse * 4.0) * 1.2, Color(0.96, 0.38, 0.10, 0.42))
		_mini_canvas.draw_circle(fp, 4.2, Color(0.95, 0.42, 0.12, 0.98))

	# Chests & Quest NPCs
	for ch: Dictionary in _chests:
		if bool(ch.get("opened", false)):
			continue
		var cp: Vector2 = _world_to_mini((ch["node"] as Node3D).global_position, c)
		if cp.distance_to(c) < clip_r - 3.0:
			_mini_canvas.draw_circle(cp, 3.6, Color(0.32, 0.18, 0.04, 0.9))
			_mini_canvas.draw_circle(cp, 2.4, Color(1.0, 0.84, 0.24, 1.0))

	for npc: Dictionary in _npcs:
		var qid: String = str(npc.get("quest_id", ""))
		if qid == "":
			continue
		var np: Vector2 = _world_to_mini((npc["node"] as Node3D).global_position, c)
		if np.distance_to(c) < clip_r - 4.0:
			var st: String = GameState.get_quest_status(qid)
			var col: Color = Color(0.86, 0.52, 0.08, 1.0) if qid == "mq_mine" else (Color(0.14, 0.56, 0.72, 1.0) if st == "available" else Color(0.88, 0.62, 0.10, 1.0))
			if st != "completed":
				_mini_canvas.draw_circle(np, 3.8, Color(0.18, 0.10, 0.04, 0.9))
				_mini_canvas.draw_circle(np, 2.6, col)

	# Center Player Vision Cone + Golden Arrow
	var fwd: Vector2 = _hero_heading.normalized()
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var cone: PackedVector2Array = PackedVector2Array([
		c,
		c + fwd * 25.0 + side * 13.0,
		c + fwd * 25.0 - side * 13.0,
	])
	_mini_canvas.draw_colored_polygon(cone, Color(1.0, 0.84, 0.32, 0.28))

	var arrow: PackedVector2Array = PackedVector2Array([
		c + fwd * 7.5,
		c - fwd * 4.5 + side * 4.6,
		c - fwd * 2.0,
		c - fwd * 4.5 - side * 4.6,
	])
	_mini_canvas.draw_circle(c, 5.2, Color(0.18, 0.11, 0.04, 0.85))
	_mini_canvas.draw_colored_polygon(arrow, Color(1.0, 0.92, 0.44, 1.0))

	_mini_canvas.draw_arc(c, rad, 0.0, TAU, 48, Color(0.46, 0.30, 0.14, 0.95), 3.0)
	_mini_canvas.draw_arc(c, rad + 1.5, 0.0, TAU, 48, Color(0.92, 0.76, 0.40, 0.95), 1.8)
	var n_pos: Vector2 = Vector2(c.x, c.y - rad)
	_mini_canvas.draw_circle(n_pos, 9.0, Color(0.14, 0.10, 0.07, 0.96))
	_mini_canvas.draw_arc(n_pos, 9.0, 0.0, TAU, 16, Color(0.94, 0.78, 0.42, 0.96), 1.4)
	if _font != null:
		_mini_canvas.draw_string(_font, n_pos + Vector2(-4.5, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.90, 0.54, 1.0))

func _draw_full_parchment_map(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# Parchment paper base
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.86, 0.78, 0.62, 1.0), true)

	# North Guild Terrace
	var n_bot: float = _world_to_full(Vector3(0.0, 0.0, -7.8), sz).y
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, n_bot)), Color(0.76, 0.68, 0.54, 0.95), true)
	canvas.draw_line(Vector2(0.0, n_bot), Vector2(sz.x, n_bot), Color(0.44, 0.30, 0.18, 0.85), 2.2)

	# South Lakeside Starberry Parkland
	var park_top: float = _world_to_full(Vector3(0.0, 0.0, 16.4), sz).y
	canvas.draw_rect(Rect2(Vector2(0.0, park_top), Vector2(sz.x, sz.y - park_top)), Color(0.72, 0.76, 0.54, 0.88), true)

	# South Starberry Canal
	var c_top: float = _world_to_full(Vector3(0.0, 0.0, 11.4), sz).y
	var c_bot: float = _world_to_full(Vector3(0.0, 0.0, 16.2), sz).y
	canvas.draw_rect(Rect2(Vector2(0.0, c_top), Vector2(sz.x, c_bot - c_top)), Color(0.26, 0.52, 0.64, 0.86), true)
	# 3 Arched Canal Bridges
	for bx: float in [-18.0, 0.0, 18.0]:
		var bp: Vector2 = _world_to_full(Vector3(bx, 0.0, 13.8), sz)
		canvas.draw_rect(Rect2(Vector2(bp.x - 10.0, c_top - 2.0), Vector2(20.0, c_bot - c_top + 4.0)), Color(0.56, 0.38, 0.22, 0.98), true)
	# Fishing Pier
	var pier_p: Vector2 = _world_to_full(Vector3(-8.5, 0.0, 15.4), sz)
	canvas.draw_rect(Rect2(pier_p - Vector2(9.0, 8.0), Vector2(18.0, 16.0)), Color(0.56, 0.38, 0.22, 0.98), true)

	# Roads & Plaza
	for rz: Array in [[-46.0, 46.0, -0.7, 2.1], [-38.0, 38.0, 7.6, 9.8], [-35.0, 35.0, 17.8, 19.8]]:
		var rl: Vector2 = _world_to_full(Vector3(float(rz[0]), 0.0, float(rz[2])), sz)
		var rr: Vector2 = _world_to_full(Vector3(float(rz[1]), 0.0, float(rz[3])), sz)
		var rrect: Rect2 = Rect2(rl, rr - rl)
		canvas.draw_rect(rrect.grow(1.5), Color(0.46, 0.34, 0.22, 0.72), true)
		canvas.draw_rect(rrect, Color(0.75, 0.65, 0.49, 0.98), true)

	var plaza_c: Vector2 = _world_to_full(Vector3(0.0, 0.0, 0.7), sz)
	canvas.draw_circle(plaza_c, 30.0, Color(0.70, 0.58, 0.42, 0.98))
	canvas.draw_arc(plaza_c, 30.0, 0.0, TAU, 32, Color(0.46, 0.32, 0.18, 0.75), 1.5)

	# Enterable Doorways
	for dr: Dictionary in _doors:
		var c: Vector2 = _world_to_full(dr["pos"] as Vector3, sz)
		var r: Rect2 = Rect2(c - Vector2(14.0, 8.5), Vector2(28.0, 17.0))
		canvas.draw_rect(r, Color(0.62, 0.36, 0.14, 0.98), true)
		canvas.draw_rect(r, Color(0.96, 0.76, 0.28, 1.0), false, 1.6)
		if _font != null:
			canvas.draw_string(_font, c + Vector2(-34.0, -12.0), str(dr["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.32, 0.14, 0.04, 1.0))

	# Great Forge
	var fp: Vector2 = _world_to_full(Vector3(-1.8, 0.0, -4.6), sz)
	canvas.draw_circle(fp, 12.0, Color(0.96, 0.42, 0.12, 0.35))
	canvas.draw_circle(fp, 6.5, Color(0.92, 0.36, 0.08, 0.98))

	# District titles
	if _font != null:
		canvas.draw_string(_font, _world_to_full(Vector3(-8.0, 0.0, -10.0), sz), "北区 · 自由同盟高台 (+1.85m)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.32, 0.18, 0.06, 0.94))
		canvas.draw_string(_font, _world_to_full(Vector3(-42.0, 0.0, 4.5), sz), "西区 · 矿石集市", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.30, 0.18, 0.08, 0.92))
		canvas.draw_string(_font, _world_to_full(Vector3(-6.0, 0.0, 4.5), sz), "中央 · 大熔炉广场", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.38, 0.16, 0.04, 0.96))
		canvas.draw_string(_font, _world_to_full(Vector3(24.0, 0.0, 4.5), sz), "东区 · 旅店与工坊", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.30, 0.18, 0.08, 0.92))
		canvas.draw_string(_font, _world_to_full(Vector3(-12.0, 0.0, 21.8), sz), "河畔 · 星莓花园与老码头", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.16, 0.34, 0.14, 0.96))

	# Chests & Quest NPCs
	for ch: Dictionary in _chests:
		if bool(ch.get("opened", false)):
			continue
		var cp: Vector2 = _world_to_full((ch["node"] as Node3D).global_position, sz)
		canvas.draw_circle(cp, 5.5, Color(0.32, 0.18, 0.04, 0.95))
		canvas.draw_circle(cp, 3.8, Color(1.0, 0.84, 0.24, 1.0))

	for npc: Dictionary in _npcs:
		var qid: String = str(npc.get("quest_id", ""))
		var np: Vector2 = _world_to_full((npc["node"] as Node3D).global_position, sz)
		var st: String = GameState.get_quest_status(qid) if qid != "" else ""
		if qid != "" and st != "completed":
			canvas.draw_circle(np, 5.0, Color(0.20, 0.10, 0.04, 0.95))
			canvas.draw_circle(np, 3.4, Color(0.95, 0.56, 0.08, 1.0) if qid == "mq_mine" else Color(0.12, 0.54, 0.72, 1.0))
			if _font != null:
				canvas.draw_string(_font, np + Vector2(7.0, 4.0), str(npc["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.22, 0.12, 0.06, 0.96))

	if _hero != null:
		var hp: Vector2 = _world_to_full(_hero.global_position, sz)
		canvas.draw_arc(hp, 10.0 + sin(_pulse * 4.5) * 2.0, 0.0, TAU, 24, Color(0.76, 0.42, 0.06, 0.85), 2.0)
		canvas.draw_circle(hp, 5.5, Color(0.22, 0.10, 0.04, 0.95))
		canvas.draw_circle(hp, 3.8, Color(1.0, 0.90, 0.36, 1.0))

func _make_style(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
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
	b.custom_minimum_size = Vector2(110, 30)
	b.add_theme_color_override("font_color", Color(0.24, 0.13, 0.05, 1.0))
	b.add_theme_color_override("font_hover_color", Color(0.12, 0.06, 0.02, 1.0))
	b.add_theme_font_size_override("font_size", 13)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st: StyleBoxFlat = _make_style(Color(0.92, 0.84, 0.66, 0.96), Color(0.52, 0.34, 0.16, 0.95), 1, 6)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	return b
