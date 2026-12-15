extends CanvasLayer

# One continuous expedition folio. Layout coordinates live in a 1600 × 900
# reference frame. The backdrop fills the viewport, even on an ultrawide display.
const Focus := preload("res://scripts/CombatFocus.gd")
const Journal := preload("res://scripts/PartyJournal.gd")
const PAGE_SIZE := Vector2(1600, 900)
const GOLD := Color("eac589")
const IVORY := Color("fff1d4")
const MIST := Color("b9cbd0")
const INK := Color("0c1c27")
const LINE := Color("b9a78366")
const JADE := Color("82e0c3")
const CORAL := Color("ff9983")
const TABS := {"equip": "装备", "skills": "战技", "party": "旅团", "bag": "背包"}
const CATEGORIES := {"all": "全部", "material": "素材", "consumable": "补给", "key": "珍品"}
const SLOTS := ["weapon", "armor", "relic"]
const STATS := {"hp":"生命", "atk":"攻击", "def":"防御", "spd":"速度", "crit":"暴击"}
const PER_PAGE := 4

class Astrolabe extends Control:
	var tint: Color
	func _init(accent: Color) -> void:
		tint = accent
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := c.x * 0.90
		for radius: float in [0.61, 0.82, 0.87, 1.0]:
			draw_arc(c, r * radius, 0, TAU, 128, Color(tint, 0.52 if radius == 0.87 else 0.25), 1.2, true)
		for i in 72:
			var v := Vector2.from_angle(i * TAU / 72.0)
			var p := c + v * r
			draw_line(p, p - v * r * (0.115 if i % 6 == 0 else 0.04), Color(tint, 0.55), 1.3, true)
			if i % 9 == 0:
				var across := v.orthogonal() * r * 0.04
				draw_colored_polygon([p - v * r * 0.14, p + across, p + v * r * 0.095, p - across], tint)
			if i % 12 == 0:
				draw_line(c + v * r * 0.82, c + v.rotated(TAU / 3.0) * r * 0.82, Color(tint, 0.22), 1.0, true)

var _root: Control
var _page: Control
var _status_lbl: Label
var _masthead: Label
var _notice := ""
var _is_open := false
var _active_tab := "equip"
var _equip_hero_id := "ash"
var _equip_slot := "weapon"
var _equip_page := 0
var _equip_list_box: VBoxContainer
var _hovered_equip_id := ""
var _gear_id := ""
var _preview: Control
var _gear_detail: Control
var _bag_category := "all"
var _selected_item_id := "star_iron"
var _bag_page := 0
var _bag_grid: GridContainer
var _pending_sale := ""
var _font: Font = preload("res://assets/fonts/pixel_ui.tres")
var _story_font: Font = preload("res://assets/fonts/pixel_story.tres")
var _sfx: SfxManager
var _icon_cache := {}
var _gloss_style_cache := {}
var _entry_tween: Tween
var _touch := false
var _notes: Array[Dictionary] = []
var _note_index := -1

func _ready() -> void:
	layer = 30
	_sfx = SfxManager.new()
	add_child(_sfx)
	_root = Control.new()
	_root.name = "Expedition"
	_root.hide()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.register_exploration_modal(_root)
	GameState.save_notice_changed.connect(_show_notice)
	_root.visibility_changed.connect(func() -> void: GameState.route_save_notice(_root.visible))
	_root.resized.connect(_fit_page)

func _show_notice(message: String) -> void:
	_notice = message
	if not is_instance_valid(_masthead): return
	_masthead.text = "碎星远征" if message.is_empty() else message
	_masthead.add_theme_font_size_override("font_size", 34 if message.is_empty() else 20)

func _fit_page() -> void:
	if _page == null:
		return
	# The page already has a 54 px gutter and room below the last line.
	var available := _root.size
	var origin := Vector2.ZERO
	var design := PAGE_SIZE
	if _touch:
		origin.x = MobileTouchOverlay._pad_left
		available -= Vector2(origin.x + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
		design -= Vector2(108, 6)
	var ratio := maxf(.01, minf(available.x / design.x, available.y / design.y))
	_page.scale = Vector2.ONE * ratio
	_page.position = (origin + (available - Vector2(PAGE_SIZE.x, design.y) * ratio) * .5).round()

func _build_ui() -> void:
	var vista := _image(_root, _load_icon("res://assets/textures/bg_bridge_twilight_vista.png"), Rect2())
	vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vista.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wash := _gradient(_root, Rect2(), Color("071522e8"), Color("081625b0"), false)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := _gradient(_root, Rect2(), Color("101f2c18"), Color("06141af5"), true)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = _place(_root, Control.new(), Rect2(Vector2.ZERO, PAGE_SIZE))
	_fit_page()

func _place(parent: Control, node: Control, rect: Rect2) -> Control:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	return node

func _clear(node: Control) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _image(parent: Control, tex: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = tex
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(parent, image, rect)
	return image

func _gradient(parent: Control, rect: Rect2, a: Color, b: Color, vertical := false, radial := false) -> TextureRect:
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([a, b])
	gradient.width = 160 if radial else (1 if vertical else 128)
	gradient.height = 160 if radial else (128 if vertical else 1)
	gradient.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	if radial:
		gradient.fill = GradientTexture2D.FILL_RADIAL
		gradient.fill_from = Vector2(0.5, 0.5)
		gradient.fill_to = Vector2(1.0, 0.5)
	var tex := _image(parent, gradient, rect)
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	return tex

func _line(parent: Control, x: float, y: float, w: float, h := 1.0, tint := LINE) -> void:
	var stripe := ColorRect.new()
	stripe.color = tint
	_place(parent, stripe, Rect2(x, y, w, h))

func _text(parent: Control, value: String, rect: Rect2, px := 22, tint := IVORY, alignment := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", _story_font if (wrap and px <= 26) else _font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_constant_override("line_spacing", 7 if wrap else 3)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(parent, label, rect)
	return label

func _style(fill: Color, border: Color, width := 1) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = fill
	panel.border_color = border
	panel.set_border_width_all(width)
	panel.set_corner_radius_all(3)
	return panel

func _button(parent: Control, id: String, title: String, rect: Rect2, action: Callable, kind := "row", px := 22) -> Button:
	var b := Button.new()
	b.name = id
	b.text = title
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", INK if kind == "primary" else IVORY)
	b.add_theme_color_override("font_hover_color", INK if kind == "primary" else IVORY)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK if kind == "primary" else IVORY)
	b.add_theme_color_override("font_disabled_color", Color("abb5b3"))
	b.add_theme_stylebox_override("hover", _style(Color("ffe0a7") if kind == "primary" else Color("294653"), GOLD))
	b.add_theme_stylebox_override("pressed", _style(GOLD, IVORY))
	b.add_theme_stylebox_override("disabled", _style(Color("14202a88"), Color("87969355")))
	b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("fff1b7"), 2))
	_skin(b, kind)
	_place(parent, b, rect)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(action)
	return b

func _skin(b: Button, kind: String) -> void:
	match kind:
		"primary": b.add_theme_stylebox_override("normal", _style(GOLD, IVORY))
		"plain": b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		"selected": b.add_theme_stylebox_override("normal", _style(Color("574631ec"), GOLD, 2))
		"action": b.add_theme_stylebox_override("normal", _style(Color("102836cd"), Color("cbad7eab")))
		_: b.add_theme_stylebox_override("normal", _style(Color("0c202cd9"), Color("819a9e70")))

func _dial(parent: Control, center: Vector2, diameter: float, tint: Color) -> void:
	var extent := Vector2.ONE * diameter
	_gradient(parent, Rect2(center - extent * 0.71, extent * 1.42), Color(tint, 0.32), Color(tint, 0.0), false, true)
	var dial := _place(parent, Astrolabe.new(GOLD), Rect2(center - extent * 0.5, extent))
	dial.pivot_offset = extent * 0.5
	dial.create_tween().set_loops().tween_property(dial, "rotation", TAU, 130.0).from(0.0)

func _portrait(hid: String) -> Texture2D:
	return _load_icon("res://assets/portraits/portrait_" + hid + ".png")

func _sprite(parent: Control, hid: String, rect: Rect2, face_left := false) -> void:
	var sprite := _image(parent, _load_icon("res://assets/sprites/hero_" + hid + ".png"), rect)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.flip_h = face_left
	var sheet := _load_icon("res://assets/sprites/hero_" + hid + "_combat_idle.png")
	if sheet == null or sheet.get_width() <= sheet.get_height():
		return
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	var side := sheet.get_height()
	frame.region = Rect2(0, 0, side, side)
	sprite.texture = frame
	var idle := sprite.create_tween().set_loops()
	for i in floori(float(sheet.get_width()) / side):
		idle.tween_callback(func() -> void: frame.region = Rect2(i * side, 0, side, side))
		idle.tween_interval(0.22)

func _touch_layout() -> bool:
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		return true
	var touch_ui: Node = get_node_or_null("/root/MobileTouchOverlay")
	return touch_ui != null and bool(touch_ui.get("mobile_active"))

func _get_recruited_ids() -> Array[String]:
	var ids: Array[String] = []
	for hid: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if GameState.party.has(hid) and bool(GameState.party[hid]["recruited"]):
			ids.append(hid)
	return ids

func _can_open() -> bool:
	if _is_open:
		return true
	if GameState.exploration_blocked():
		return false
	var scene := get_tree().current_scene
	var hero := scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController if scene else null
	return hero != null and hero.input_enabled and not hero.in_tactics

func _input(event: InputEvent) -> void:
	# Tab is also Godot's focus-next shortcut. Resolve it before a focused button.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB and _can_open():
		if _is_open and _active_tab == "party":
			toggle_menu()
		else:
			open_tab("party")
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path.ends_with("title_screen.tscn"):
		return
	if _is_open and get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		var first := _page.get_node("Tab_" + _active_tab) as Button
		first.grab_focus()
	elif _is_open and event.is_action_pressed("ui_cancel"):
		if not _pending_sale.is_empty():
			_pending_sale = ""
			_refresh_ui()
		else:
			toggle_menu()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		var tabs := {KEY_C: "equip", KEY_I: "bag", KEY_B: "bag"}
		if key in tabs and _can_open():
			if _is_open and tabs[key] == _active_tab:
				toggle_menu()
			else:
				open_tab(tabs[key])
		elif _is_open and _active_tab == "party" and key in [KEY_PAGEUP, KEY_PAGEDOWN]:
			_turn_note(-1 if key == KEY_PAGEUP else 1)
		elif _is_open and _active_tab in ["party", "equip", "skills"] and key in [KEY_Q, KEY_E]:
			_cycle_hero(-1 if key == KEY_Q else 1)
		elif _is_open and _active_tab == "equip" and key == KEY_F:
			_forge(_equip_hero_id)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()

func open_tab(tab_name: String) -> void:
	if not _can_open() or not TABS.has(tab_name):
		return
	_touch = _touch_layout()
	if _page == null:
		_build_ui()
	_fit_page()
	var entering := not _is_open
	if entering or _active_tab != tab_name:
		_note_index = -1
	_is_open = true
	_root.show()
	_active_tab = tab_name
	_gear_id = ""
	_pending_sale = ""
	_equip_page = -1
	_refresh_ui()
	if entering:
		_sfx.play_menu_open()
		if _entry_tween != null:
			_entry_tween.kill()
		_entry_tween = create_tween()
		_entry_tween.tween_property(_root, "modulate:a", 1.0, 0.16).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_sfx.play_ui_move()

func toggle_menu() -> void:
	if not _is_open:
		open_tab(_active_tab)
		return
	_is_open = false
	_root.hide()
	_sfx.play_ui_move()
	_clear(_page)

func _refresh_ui(message := "", focus_name := "") -> void:
	_clear(_page)
	_hovered_equip_id = ""
	var heroes := _get_recruited_ids()
	if _equip_hero_id not in heroes and not heroes.is_empty():
		_equip_hero_id = heroes[0]
	_line(_page, 54, 92, 1492)
	_line(_page, 54, 832, 1492)
	_place(_page, CrestEmblemIcon.new(), Rect2(59, 26, 46, 46))
	_masthead = _text(_page, "", Rect2(122, 10, 282, 76), 34, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_show_notice(_notice)
	var x := 417
	for id: String in TABS:
		var chosen := id == _active_tab
		var b := _button(_page, "Tab_" + id, TABS[id], Rect2(x, 17, 166, 70), open_tab.bind(id), "plain", 27)
		if chosen:
			b.add_theme_color_override("font_color", GOLD)
			_gradient(b, Rect2(0, 2, 166, 68), Color("ffcf7500"), Color("ffcf7527"), true)
			_line(b, 12, 73, 142, 3, GOLD)
		x += 171
	_text(_page, "%d  星币" % GameState.gold, Rect2(1112, 20, 168, 56), 23, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_image(_page, _load_bag_item_icon(GameState.ITEM_CATALOG.star_iron), Rect2(1300, 30, 36, 36))
	_text(_page, "× %d" % GameState.get_item_count("star_iron"), Rect2(1342, 20, 72, 56), 22)
	_button(_page, "Close", "返回", Rect2(1433, 21, 111, 54), toggle_menu, "action")
	_status_lbl = _text(_page, message, Rect2(60, 837, 904, 52), 20, JADE)
	var hint := ""
	match _active_tab:
		"bag":
			_build_bag()
			hint = "B 背包"
		"party":
			_build_party(heroes)
			hint = "Q / E 切换角色" + ("   PgUp / PgDn 翻页" if _notes.size() > 1 else "")
		"equip", "skills":
			_hero_panel(heroes)
			if _active_tab == "equip":
				_build_gear()
				hint = "Q / E 切换角色   F 强化"
			else:
				_build_skills()
				hint = "Q / E 切换角色"
	if not _touch:
		_text(_page, hint + "   Esc 返回", Rect2(968, 838, 576, 50), 19, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	if focus_name != "":
		var target := _page.find_child(focus_name, true, false) as Button
		if target != null and not target.disabled:
			target.grab_focus()

func _cycle_hero(direction: int) -> void:
	var ids := _get_recruited_ids()
	if ids.size() > 1:
		_select_hero(ids[posmod(ids.find(_equip_hero_id) + direction, ids.size())])

func _select_hero(hid: String) -> void:
	_equip_hero_id = hid
	_note_index = -1
	open_tab(_active_tab)

func _hero_panel(heroes: Array[String]) -> void:
	var h: Dictionary = GameState.party[_equip_hero_id]
	var accent := _hero_accent(_equip_hero_id)
	var x := 286 - heroes.size() * 41
	for hid in heroes:
		var b := _button(_page, "Hero_" + hid, "", Rect2(x, 123, 72, 72), _select_hero.bind(hid), "selected" if hid == _equip_hero_id else "row")
		_image(b, _portrait(hid), Rect2(3, 2, 66, 68))
		x += 82
	_dial(_page, Vector2(276, 428), 459, accent)
	_image(_page, _portrait(_equip_hero_id), Rect2(58, 202, 436, 436))
	_gradient(_page, Rect2(57, 522, 438, 127), Color("0a1b2600"), Color("0a1b26ff"), true)
	_line(_page, 60, 649, 432, 1, GOLD)
	_text(_page, h.name, Rect2(65, 652, 256, 67), 42)
	_text(_page, "Lv. %d" % h.level, Rect2(282, 660, 201, 50), 28, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(_page, h.role, Rect2(66, 717, 242, 40), 23, accent)
	var goal := int(h.level) * 120
	_text(_page, "经验   %d / %d" % [h.exp, goal], Rect2(243, 717, 238, 40), 20, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_page, 66, 769, 414, 5, Color("3a4b55"))
	_line(_page, 66, 769, 414 * float(h.exp) / goal, 5, GOLD)
	_text(_page, _pact_label(), Rect2(66, 783, 414, 36), 19, MIST)
	_line(_page, 518, 129, 1, 678)

func _pact_label() -> String:
	return "龙契   Lv. %d" % GameState.dragon_pact_level if GameState.dragon_pact_level > 0 else "龙契尚未觉醒"

func _forge(hid: String, use_iron: bool = false) -> void:
	if GameState.forge_upgrade_weapon(hid, use_iron):
		_sfx.play_anvil_forge()
		var tag := "星铁强化至" if use_iron else "强化至"
		_refresh_ui("%s  ·  %s +%d      攻击 +4    生命 +8" % [GameState.party[hid].name, tag, GameState.party[hid].weapon_level])
	else:
		_status_lbl.text = "强化已满级" if GameState.party[hid].weapon_level >= 5 else ("星币或星陨铁不足" if use_iron else "星币不足")

func _forge_button(parent: Control, hid: String, rect: Rect2) -> void:
	var cost := GameState.get_forge_cost(hid)
	var capped: bool = GameState.party[hid].weapon_level >= 5
	var b := _button(parent, "Forge_" + hid, "强化已满级" if capped else "强化   %d 星币" % cost, rect, _forge.bind(hid, false), "action", 21)
	b.disabled = capped or GameState.gold < cost

func _turn_note(delta: int) -> void:
	if _notes.size() < 2:
		return
	_note_index = posmod(_note_index + delta, _notes.size())
	_sfx.play_ui_move()
	_refresh_ui("", "Next" if delta > 0 else "Previous")

func _build_party(heroes: Array[String]) -> void:
	var hid := _equip_hero_id
	var h: Dictionary = GameState.party[hid]
	var accent := _hero_accent(hid)
	_notes = Journal.entries(hid)
	_note_index = _notes.size() - 1 if _note_index < 0 else mini(_note_index, _notes.size() - 1)
	var note := _notes[_note_index]
	var total := 0
	for member in heroes:
		total += GameState.get_hero_power(member)
	_text(_page, "同行者", Rect2(61, 119, 164, 60), 32)
	_text(_page, "共 %d 人" % heroes.size(), Rect2(228, 126, 127, 49), 21, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_page, 59, 185, 297)
	for i in heroes.size():
		var id := heroes[i]
		var chosen := id == hid
		var tint := _hero_accent(id)
		var hero: Dictionary = GameState.party[id]
		var b := _button(_page, "Hero_" + id, "", Rect2(58, 200 + i * 102, 300, 94), _select_hero.bind(id), "plain")
		_gradient(b, Rect2(0, 0, 300, 94), Color(tint, .34 if chosen else .065), Color(tint, .05 if chosen else 0.))
		if chosen:
			_line(b, 0, 0, 4, 94, tint)
			_line(b, 0, 93, 296, 1, Color(tint, .65))
		_image(b, _portrait(id), Rect2(7, 3, 94, 90))
		_text(b, hero.name, Rect2(113, 5, 121, 49), 27, tint if chosen else IVORY)
		_text(b, "Lv.%d" % hero.level, Rect2(231, 9, 58, 40), 19, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(b, hero.role, Rect2(114, 49, 178, 38), 20, MIST)
	_line(_page, 59, 729, 297)
	_text(_page, "旅团战力", Rect2(60, 742, 162, 58), 23, MIST)
	_text(_page, str(total), Rect2(209, 739, 144, 60), 34, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

	# Keep the character and the two sides of the dial clear of the controls.
	_dial(_page, Vector2(659, 410), 566, accent)
	var portrait := _portrait(hid)
	if note.mood != "" and hid != "luna":
		var expression := _load_icon("res://assets/portraits/portrait_%s_%s.png" % [hid, note.mood])
		if expression: portrait = expression
	var art := _image(_page, portrait, Rect2(378, 137, 562, 562))
	art.name = "JournalPortrait"
	_gradient(_page, Rect2(376, 518, 566, 186), Color("0a1b2600"), Color("0a1b26ff"), true)
	_line(_page, 393, 701, 532, 1, accent)
	_text(_page, h.name, Rect2(405, 605, 320, 89), 60)
	_text(_page, h.role, Rect2(683, 627, 230, 61), 26, accent, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(_page, "Lv. %d" % h.level, Rect2(400, 717, 166, 54), 30, GOLD)
	var goal := int(h.level) * 120
	_text(_page, "经验   %d / %d" % [h.exp, goal], Rect2(605, 718, 308, 54), 22, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_page, 400, 782, 514, 5, Color("334751"))
	_line(_page, 400, 782, 514 * clampf(float(h.exp) / goal, 0., 1.), 5, accent)

	_text(_page, "个人战力   %d" % GameState.get_hero_power(hid), Rect2(976, 120, 315, 55), 30)
	_text(_page, _pact_label(), Rect2(1268, 123, 269, 53), 22, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_page, 978, 185, 559)
	var values := [GameState.get_hero_max_hp(hid), GameState.get_hero_atk(hid), GameState.get_hero_def(hid), GameState.get_hero_spd(hid), GameState.get_hero_crit(hid)]
	for i in STATS.size():
		var x := 966 + i * 117
		_text(_page, STATS.values()[i], Rect2(x, 200, 111, 41), 21, MIST, HORIZONTAL_ALIGNMENT_CENTER)
		_text(_page, str(values[i]), Rect2(x, 237, 111, 57), 33, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
		if i > 0: _line(_page, x - 3, 208, 1, 76)
	_gradient(_page, Rect2(965, 319, 581, 278), Color("0b202de5"), Color("162c3aa8"))
	_line(_page, 966, 319, 3, 278, accent)
	_text(_page, "随行手记", Rect2(993, 331, 238, 50), 22, accent)
	_pager(Vector2(1312, 327), _note_index, _notes.size(), _turn_note)
	_text(_page, note.title, Rect2(993, 380, 530, 54), 30).name = "JournalTitle"
	var body := _text(_page, note.body, Rect2(994, 442, 526, 139), 23, IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	body.name = "JournalBody"
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_constant_override("line_spacing", 6)
	var weapon := GameState.get_hero_equipped_id(hid, "weapon")
	var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(weapon, {})
	_image(_page, _load_icon(meta.get("icon", "")), Rect2(975, 624, 77, 77))
	_text(_page, meta.get("name", "未装备"), Rect2(1065, 614, 277, 50), 24)
	_text(_page, "强化  +%d" % h.weapon_level, Rect2(1066, 662, 224, 37), 19, GOLD)
	_forge_button(_page, hid, Rect2(1331, 633, 205, 60))
	_line(_page, 978, 718, 557)
	_button(_page, "Loadout_" + hid, "查看装备", Rect2(976, 744, 275, 63), open_tab.bind("equip"), "primary", 24)
	_button(_page, "Skills_" + hid, "查看战技", Rect2(1264, 744, 273, 63), open_tab.bind("skills"), "action", 24)

func _build_skills() -> void:
	_text(_page, "战技与奥义", Rect2(564, 124, 590, 58), 32)
	_sprite(_page, _equip_hero_id, Rect2(1396, 113, 112, 112))
	var in_rift := get_tree().current_scene.scene_file_path.ends_with("act_wilderness_frontier.tscn")
	if in_rift:
		var caption := "裂谷不使用个人奥义。缔结龙契后，任意队员可消耗 2 SP 召唤古龙，每战一次。"
		if GameState.flags.get("dragon_pact_unlocked", false):
			caption = "龙契每战一次，任意队员消耗 2 SP。全体回复 %d 生命、1 SP，并获得龙威。" % (40 if GameState.flags.get("rift_beacon", "") == "lantern" else 25)
		_text(_page, caption, Rect2(562, 763, 972, 52), 21, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true).name = "RiftPact"
	var hid := _equip_hero_id
	_text(_page, Focus.describe(GameState.get_hero_spd(hid), GameState.get_hero_crit(hid), GameState.get_hero_def(hid)), Rect2(564, 179, 820, 46), 21, JADE)
	var y := 233
	for skill in GameState.get_hero_skills(_equip_hero_id):
		var ult := str(skill.cost).contains("奥义")
		var accent := GOLD if ult else JADE
		_gradient(_page, Rect2(560, y, 964, 246), Color("162d3bee"), Color("09192599"))
		_line(_page, 560, y, 3, 246, accent)
		_dial(_page, Vector2(692, y + 123), 206, accent)
		_image(_page, _load_icon(skill.icon), Rect2(636, y + 67, 112, 112))
		_text(_page, ("奥义   ·   裂谷外" if in_rift else "奥义") if ult else "战技", Rect2(831, y + 33, 260, 38), 21, accent)
		_text(_page, str(skill.cost).get_slice("◆", 0) + " SP", Rect2(1265, y + 35, 210, 38), 25, accent, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(_page, skill.name, Rect2(831, y + 79, 645, 53), 36)
		_text(_page, skill.desc, Rect2(833, y + 142, 646, 74), 23, MIST, HORIZONTAL_ALIGNMENT_LEFT, true)
		y += 276
	_status_lbl.text = "专注满 100 的那次攻击伤害 +35%。治疗、奥义和龙契不消耗专注。"

func _build_gear() -> void:
	_text(_page, "当前装备", Rect2(556, 119, 285, 52), 29)
	if _status_lbl.text.is_empty():
		_status_lbl.text = "每 6 防御抵扣 1 点直击伤害。速度 ×3 为初始专注，普攻与攻击战技积累 10 + 暴击值。"
	var h: Dictionary = GameState.party[_equip_hero_id]
	_text(_page, "强化  +%d" % h.weapon_level, Rect2(800, 123, 166, 45), 22, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	for index in SLOTS.size():
		var slot: String = SLOTS[index]
		var item := GameState.get_hero_equipped_id(_equip_hero_id, slot)
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(item, {})
		var selected := slot == _equip_slot
		var b := _button(_page, "Slot_" + slot, "", Rect2(555, 185 + index * 98, 422, 88), _choose_slot.bind(slot), "selected" if selected else "row")
		_image(b, _load_icon(meta.get("icon", "")), Rect2(16, 11, 66, 66))
		_text(b, _slot_label(slot), Rect2(103, 7, 284, 31), 18, GOLD if selected else MIST)
		_text(b, meta.get("name", "未装备"), Rect2(103, 37, 284, 43), 26)
		if selected:
			_line(b, 0, 4, 4, 80, GOLD)
	_preview = _place(_page, Control.new(), Rect2(555, 491, 422, 239))
	var plan := GameState.get_forge_iron_plan(_equip_hero_id)
	var capped: bool = int(GameState.party[_equip_hero_id].weapon_level) >= 5
	if not capped and int(plan.iron_use) > 0:
		_button(_page, "Auto", "一键配装", Rect2(555, 747, 134, 59), _auto_equip, "action", 20)
		var fb := _button(_page, "Forge_" + _equip_hero_id, "强化 %d" % int(plan.full_gold), Rect2(697, 747, 136, 59), _forge.bind(_equip_hero_id, false), "action", 19)
		fb.disabled = GameState.gold < int(plan.full_gold)
		var ib := _button(_page, "IronForge_" + _equip_hero_id, "星铁 %d+%d铁" % [int(plan.gold_cost), int(plan.iron_use)], Rect2(841, 747, 138, 59), _forge.bind(_equip_hero_id, true), "primary", 18)
		ib.disabled = GameState.gold < int(plan.gold_cost)
	else:
		_button(_page, "Auto", "一键配装", Rect2(555, 747, 186, 59), _auto_equip, "action")
		_forge_button(_page, _equip_hero_id, Rect2(752, 747, 225, 59))
	_line(_page, 1009, 129, 1, 678)
	var available: Array[String] = []
	for eid in GameState.owned_equipment:
		if GameState.EQUIPMENT_CATALOG.get(eid, {}).get("slot") == _equip_slot:
			available.append(eid)
	var worn := GameState.get_hero_equipped_id(_equip_hero_id, _equip_slot)
	if _equip_page < 0 and worn in available:
		_equip_page = floori(float(available.find(worn)) / PER_PAGE)
	var pages := maxi(1, ceili(float(available.size()) / PER_PAGE))
	_equip_page = clampi(_equip_page, 0, pages - 1)
	var options := available.slice(_equip_page * PER_PAGE, (_equip_page + 1) * PER_PAGE)
	if not options.has(_gear_id):
		_gear_id = worn if options.has(worn) else (options[0] if not options.is_empty() else "")
	_text(_page, "军械库", Rect2(1042, 119, 246, 52), 29)
	_pager(Vector2(1323, 119), _equip_page, pages, _turn_gear_page)
	_equip_list_box = VBoxContainer.new()
	_equip_list_box.add_theme_constant_override("separation", 9)
	_place(_page, _equip_list_box, Rect2(1042, 185, 496, 373))
	for eid in options:
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG[eid]
		var holder := GameState.get_equipment_owner(eid)
		var label := "空闲" if holder == "" else ("已装备" if holder == _equip_hero_id else str(GameState.party[holder].name) + "持有")
		var b := _button(_equip_list_box, "Gear_" + eid, "", Rect2(), _choose_gear.bind(eid), "selected" if _gear_id == eid else "row")
		b.custom_minimum_size.y = 85
		_image(b, _load_icon(meta.icon), Rect2(15, 10, 65, 65))
		_text(b, meta.name, Rect2(96, 7, 285, 42), 25)
		_text(b, _rarity_label(meta.rarity), Rect2(97, 46, 194, 31), 18, _rarity_color(meta.rarity))
		_text(b, label, Rect2(305, 14, 168, 55), 20, GOLD if eid == worn else MIST, HORIZONTAL_ALIGNMENT_RIGHT)
		b.focus_entered.connect(_inspect_gear.bind(eid))
		if not _touch:
			b.mouse_entered.connect(_inspect_gear.bind(eid))
			b.mouse_exited.connect(_inspect_gear.bind(_gear_id))
	_gear_detail = _place(_page, Control.new(), Rect2(1042, 568, 496, 168))
	_inspect_gear(_gear_id)
	var owner := GameState.get_equipment_owner(_gear_id) if _gear_id != "" else ""
	var caption := "装备  ·  " + str(GameState.EQUIPMENT_CATALOG.get(_gear_id, {}).get("name", ""))
	if owner == _equip_hero_id:
		caption = "已装备"
	elif owner != "":
		caption = "从%s处调配给%s" % [GameState.party[owner].name, h.name]
	var apply := _button(_page, "Apply", caption, Rect2(1042, 747, 496, 59), _equip.bind(_gear_id), "primary")
	apply.disabled = _gear_id == "" or owner == _equip_hero_id

func _pager(origin: Vector2, page: int, pages: int, turn: Callable) -> void:
	if pages <= 1:
		return
	_button(_page, "Previous", "‹", Rect2(origin, Vector2(58, 52)), turn.bind(-1), "action", 33)
	_text(_page, "%d / %d" % [page + 1, pages], Rect2(origin + Vector2(58, 0), Vector2(99, 52)), 21, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_button(_page, "Next", "›", Rect2(origin + Vector2(157, 0), Vector2(58, 52)), turn.bind(1), "action", 33)

func _choose_slot(slot: String) -> void:
	_equip_slot = slot
	_equip_page = -1
	_gear_id = ""
	_sfx.play_ui_move()
	_refresh_ui("", "Slot_" + slot)

func _turn_gear_page(delta: int) -> void:
	var count := 0
	for eid in GameState.owned_equipment:
		if GameState.EQUIPMENT_CATALOG.get(eid, {}).get("slot") == _equip_slot:
			count += 1
	_equip_page = posmod(_equip_page + delta, maxi(1, ceili(float(count) / PER_PAGE)))
	_refresh_ui("", "Next" if delta > 0 else "Previous")

func _choose_gear(eid: String) -> void:
	_gear_id = eid
	_sfx.play_ui_move()
	_refresh_ui("", "Gear_" + eid)

func _inspect_gear(eid: String) -> void:
	if not is_instance_valid(_preview) or not _preview.is_inside_tree() or not is_instance_valid(_gear_detail):
		return
	_hovered_equip_id = eid
	_clear(_preview)
	_clear(_gear_detail)
	var id := _equip_hero_id
	var change := GameState.preview_equip_delta(id, eid)
	var stats := {"hp":GameState.get_hero_max_hp(id), "atk":GameState.get_hero_atk(id), "def":GameState.get_hero_def(id), "spd":GameState.get_hero_spd(id), "crit":GameState.get_hero_crit(id)}
	_text(_preview, "角色属性", Rect2(3, 0, 169, 43), 24)
	_text(_preview, "当前", Rect2(170, 0, 100, 42), 19, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(_preview, "装备后", Rect2(291, 0, 122, 42), 19, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_preview, 0, 44, 422)
	var y := 50
	for key: String in STATS:
		var current := int(stats[key])
		var projected := current + int(change[key])
		if key == "crit":
			projected = clampi(projected, 0, 95)
		_text(_preview, STATS[key], Rect2(5, y, 148, 36), 21, MIST)
		_text(_preview, str(current), Rect2(152, y, 115, 36), 22, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
		var color := JADE if projected > current else (CORAL if projected < current else MIST)
		var sign := "▲ " if projected > current else ("▼ " if projected < current else "")
		_text(_preview, sign + str(projected), Rect2(276, y, 137, 36), 22, color, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 36
	if eid == "":
		_text(_gear_detail, "暂无可用装备", Rect2(0, 5, 496, 60))
		return
	var gear: Dictionary = GameState.EQUIPMENT_CATALOG[eid]
	_text(_gear_detail, gear.name, Rect2(2, 0, 492, 39), 25, GOLD)
	_text(_gear_detail, _format_equip_stats(gear).replace(" | ", "  "), Rect2(2, 43, 494, 37), 18)
	var lines := PackedStringArray()
	var before := [Focus.opening(stats.spd), Focus.gain(stats.crit), Focus.armor(stats.def)]
	var after := [Focus.opening(stats.spd + change.spd), Focus.gain(clampi(stats.crit + change.crit, 0, 95)), Focus.armor(stats.def + change.def)]
	for i in 3:
		var label: String = ["开场", "每击", "减伤"][i]
		lines.append(label + (" %d" % after[i] if before[i] == after[i] else " %d→%d" % [before[i],after[i]]))
	var effects := _text(_gear_detail, "   ".join(lines), Rect2(2, 77, 490, 38), 19, JADE)
	effects.name = "FocusDelta"
	var owner := GameState.get_equipment_owner(eid)
	if owner != "" and owner != id:
		_text(_gear_detail, "调配后，%s将卸下这件装备" % GameState.party[owner].name, Rect2(2, 116, 490, 46), 20, CORAL)
	else:
		_text(_gear_detail, gear.desc, Rect2(2, 112, 490, 58), 17, MIST, HORIZONTAL_ALIGNMENT_LEFT, true)

func _equip(eid: String) -> void:
	if eid not in GameState.owned_equipment:
		return
	_sfx.play_ui_confirm()
	_refresh_ui(GameState.equip_item(_equip_hero_id, eid), "Gear_" + eid)

func _auto_equip() -> void:
	_sfx.play_ui_confirm()
	_gear_id = ""
	_equip_page = -1
	_refresh_ui(GameState.auto_equip_best(_equip_hero_id))

func _build_bag() -> void:
	var items: Array[String] = []
	var total := 0
	for id: String in GameState.ITEM_CATALOG:
		var meta: Dictionary = GameState.ITEM_CATALOG[id]
		if _bag_category != "all" and meta.category != _bag_category:
			continue
		var count := GameState.get_item_count(id)
		if count > 0:
			total += count
			items.append(id)
	var x := 60
	for key: String in CATEGORIES:
		var chosen := key == _bag_category
		var b := _button(_page, "Filter_" + key, CATEGORIES[key], Rect2(x, 125, 126, 55), _filter_bag.bind(key), "plain", 24)
		if chosen:
			_line(b, 12, 54, 102, 2, GOLD)
			b.add_theme_color_override("font_color", GOLD)
		x += 136
	_text(_page, "%d 种   ·   %d 件" % [items.size(), total], Rect2(622, 124, 227, 55), 21, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_page, 889, 127, 1, 678)
	if items.is_empty():
		_selected_item_id = ""
		_text(_page, "暂未收集这类物品", Rect2(60, 390, 788, 83), 27, MIST, HORIZONTAL_ALIGNMENT_CENTER)
		_dial(_page, Vector2(1215, 412), 330, GOLD)
		_image(_page, _load_icon("res://assets/ui/hud_icon_bag.png"), Rect2(1143, 340, 144, 144))
		return
	const LIMIT := 12
	var pages := ceili(float(items.size()) / LIMIT)
	_bag_page = clampi(_bag_page, 0, pages - 1)
	var visible_items := items.slice(_bag_page * LIMIT, (_bag_page + 1) * LIMIT)
	if visible_items.size() <= 8:
		_travel_vignette()
	if _selected_item_id not in visible_items:
		_selected_item_id = visible_items[0]
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 4
	_bag_grid.add_theme_constant_override("h_separation", 14)
	_bag_grid.add_theme_constant_override("v_separation", 15)
	_place(_page, _bag_grid, Rect2(60, 214, 792, 528))
	for id: String in visible_items:
		var item: Dictionary = GameState.ITEM_CATALOG[id]
		var selected := _selected_item_id == id
		var b := _button(_bag_grid, "Item_" + id, "", Rect2(), _select_item.bind(id), "selected" if selected else "row")
		b.custom_minimum_size = Vector2(187, 165)
		var color := _rarity_color(item.rarity)
		_gradient(b, Rect2(13, 2, 160, 143), Color(color, 0.19), Color(color, 0), false, true)
		_image(b, _load_bag_item_icon(item), Rect2(43, 15, 101, 101))
		_text(b, "×%d" % GameState.get_item_count(id), Rect2(111, 6, 65, 31), 19, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(b, item.name, Rect2(3, 119, 181, 36), 21, IVORY if selected else color, HORIZONTAL_ALIGNMENT_CENTER)
		_line(b, 62, 162, 63, 2, color)
	_pager(Vector2(636, 753), _bag_page, pages, _turn_bag_page.bind(pages))
	_build_item_detail()

func _travel_vignette() -> void:
	var vista := _image(_page, _load_icon("res://assets/textures/bg_bridge_twilight_vista.png"), Rect2(43, 563, 823, 252))
	vista.stretch_mode = TextureRect.STRETCH_SCALE
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/hd2d_expedition_vista.gdshader")
	vista.material = material
	var heroes := _get_recruited_ids()
	for i in heroes.size():
		var x := 410.0 + (float(i) - (heroes.size() - 1) * 0.5) * 85.0
		var y := 680.0 + 4.0 * sin(i * 1.3)
		_gradient(_page, Rect2(x - 5, y + 68, 100, 27), Color("000000e0"), Color("00000000"), false, true)
		_sprite(_page, heroes[i], Rect2(x, y, 90, 90), i >= 2)
	if heroes.has("mia"):
		var lantern_x := 377.0 + (heroes.find("mia") - (heroes.size() - 1) * 0.5) * 85.0
		var halo := _gradient(_page, Rect2(lantern_x, 658, 156, 149), Color("ffb75350"), Color("ffb75300"), false, true)
		var flicker := halo.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		flicker.tween_property(halo, "modulate:a", 0.52, 0.59)
		flicker.tween_property(halo, "modulate:a", 1.0, 0.93)

func _filter_bag(category: String) -> void:
	_bag_category = category
	_bag_page = 0
	_pending_sale = ""
	_sfx.play_ui_move()
	_refresh_ui("", "Filter_" + category)

func _select_item(id: String) -> void:
	_selected_item_id = id
	_pending_sale = ""
	_sfx.play_ui_move()
	_refresh_ui("", "Item_" + id)

func _turn_bag_page(delta: int, pages: int) -> void:
	_bag_page = posmod(_bag_page + delta, pages)
	_pending_sale = ""
	_refresh_ui("", "Next" if delta > 0 else "Previous")

func _build_item_detail() -> void:
	var meta: Dictionary = GameState.ITEM_CATALOG[_selected_item_id]
	var count := GameState.get_item_count(_selected_item_id)
	var price := int(meta.sell_price)
	var accent := _rarity_color(meta.rarity)
	var panel := _place(_page, Control.new(), Rect2(932, 115, 606, 703))
	_dial(panel, Vector2(303, 105), 210, accent)
	_image(panel, _load_bag_item_icon(meta), Rect2(232, 34, 142, 142))
	_text(panel, CATEGORIES[meta.category] + "   /   " + _rarity_label(meta.rarity), Rect2(1, 8, 205, 37), 20, accent)
	_text(panel, "持有  × %d" % count, Rect2(405, 8, 201, 37), 20, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(panel, meta.name, Rect2(0, 210, 606, 53), 36, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_text(panel, meta.epithet, Rect2(0, 265, 606, 35), 19, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_line(panel, 9, 315, 590)
	_text(panel, meta.desc, Rect2(6, 323, 599, 100), 21, IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	for index in 2:
		var y := 423 + index * 38
		_text(panel, "用途" if index == 0 else "来源", Rect2(6, y, 72, 38), 20, GOLD)
		_text(panel, meta.usage_short if index == 0 else meta.obtain_short, Rect2(81, y, 524, 38), 19, MIST)
	if not str(meta.get("banter_quote", "")).is_empty():
		_gradient(panel, Rect2(0, 511, 606, 102), Color("243f4bdf"), Color("213a4482"))
		_image(panel, _portrait(meta.banter_speaker), Rect2(0, 519, 94, 94))
		_text(panel, meta.banter_name, Rect2(104, 515, 498, 30), 18, GOLD)
		_text(panel, meta.banter_quote, Rect2(104, 544, 492, 63), 18, MIST, HORIZONTAL_ALIGNMENT_LEFT, true)
	if _pending_sale == _selected_item_id:
		_button(panel, "CancelSale", "取消", Rect2(0, 632, 188, 59), _cancel_sale, "action")
		_button(panel, "ConfirmSale", "确认出售一件    +%d 星币" % price, Rect2(202, 632, 404, 59), _sell_item, "primary")
		return
	if price > 0:
		_button(panel, "Sell", "出售   +%d 星币" % price, Rect2(0, 632, 245, 59), _ask_sale, "action")
	else:
		_text(panel, "不可出售", Rect2(5, 632, 240, 59), 20, MIST)
	if meta.category == "consumable":
		_button(panel, "Use", "使用一份", Rect2(257, 632, 349, 59), _use_item, "primary")
	elif _selected_item_id == "dragon_scale":
		var need := maxi(1, GameState.dragon_pact_level) * 2
		var pact := _button(panel, "Use", "强化龙契   × %d" % need, Rect2(257, 632, 349, 59), _use_item, "primary")
		pact.disabled = count < need or not GameState.flags.get("dragon_pact_unlocked", false) or GameState.dragon_pact_level >= 5
		if GameState.dragon_pact_level >= 5:
			pact.text = "龙契已满级"
		elif not GameState.flags.get("dragon_pact_unlocked", false):
			pact.text = "龙契尚未觉醒"
	elif _selected_item_id == "molten_core":
		var crafted := "rel_molten_ward" in GameState.owned_equipment
		var wb := _button(panel, "Use", "熔核护符已锻造" if crafted else "锻造熔核护符(1核+2铁)", Rect2(257, 632, 349, 59), _use_item, "primary", 20)
		wb.disabled = crafted or count < 1 or GameState.get_item_count("star_iron") < 2
	elif _selected_item_id == "frost_core":
		var crafted_f := "rel_frost_ward" in GameState.owned_equipment
		var fb2 := _button(panel, "Use", "霜晶护符已锻造" if crafted_f else "锻造霜晶护符(2核+2铁)", Rect2(257, 632, 349, 59), _use_item, "primary", 20)
		fb2.disabled = crafted_f or count < 2 or GameState.get_item_count("star_iron") < 2
	else:
		_text(panel, "随身珍品" if meta.category == "key" else "旅团素材", Rect2(284, 632, 318, 59), 21, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

func _ask_sale() -> void:
	_pending_sale = _selected_item_id
	_refresh_ui("出售后将从背包移除一件%s" % GameState.ITEM_CATALOG[_pending_sale].name, "CancelSale")

func _cancel_sale() -> void:
	_pending_sale = ""
	_refresh_ui("", "Sell")

func _sell_item() -> void:
	if _pending_sale != _selected_item_id or _pending_sale.is_empty():
		return
	_pending_sale = ""
	_sfx.play_ui_confirm()
	_refresh_ui(GameState.sell_bag_item(_selected_item_id))

func _use_item() -> void:
	_sfx.play_ui_confirm()
	_refresh_ui(GameState.use_bag_item(_selected_item_id))

func _load_icon(path: String) -> Texture2D:
	if path == "":
		return null
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		_icon_cache[path] = tex
		return tex
	return null

func _hero_accent(hid: String) -> Color:
	if hid == "ash":
		return Color(0.98, 0.82, 0.44, 1.0)
	if hid == "lyra":
		return Color(0.56, 0.84, 1.0, 1.0)
	if hid == "mia":
		return Color(0.52, 0.94, 0.72, 1.0)
	if hid == "baldo":
		return Color(1.0, 0.64, 0.36, 1.0)
	return Color(0.76, 0.88, 1.0, 1.0)

func _slot_label(slot: String) -> String:
	if slot == "weapon":
		return "主手武器"
	if slot == "armor":
		return "护甲防具"
	return "星辉饰品"

func _rarity_label(rarity: String) -> String:
	if rarity == "epic":
		return "史诗"
	if rarity == "rare":
		return "稀有"
	return "普通"

func _rarity_color(rarity: String) -> Color:
	if rarity == "epic":
		return Color(0.76, 0.60, 1.0, 0.98)
	if rarity == "rare":
		return Color(0.44, 0.84, 1.0, 0.98)
	return Color(0.94, 0.82, 0.50, 0.94)

func _rarity_pill_bg(rarity: String) -> Color:
	if rarity == "epic":
		return Color(0.28, 0.14, 0.44, 0.95)
	if rarity == "rare":
		return Color(0.10, 0.28, 0.44, 0.95)
	return Color(0.22, 0.18, 0.10, 0.95)

func _format_equip_stats(meta: Dictionary) -> String:
	var parts: Array[String] = []
	var atk_v: int = int(meta.get("atk", 0))
	var hp_v: int = int(meta.get("hp", 0))
	var def_v: int = int(meta.get("def", 0))
	var spd_v: int = int(meta.get("spd", 0))
	var crit_v: int = int(meta.get("crit", 0))
	if atk_v != 0:
		parts.append("攻击 " + ("+" if atk_v > 0 else "") + str(atk_v))
	if hp_v != 0:
		parts.append("生命 " + ("+" if hp_v > 0 else "") + str(hp_v))
	if def_v != 0:
		parts.append("防御 " + ("+" if def_v > 0 else "") + str(def_v))
	if spd_v != 0:
		parts.append("速度 " + ("+" if spd_v > 0 else "") + str(spd_v))
	if crit_v != 0:
		parts.append("暴击 " + ("+" if crit_v > 0 else "") + str(crit_v))
	return " | ".join(parts) if not parts.is_empty() else "无额外加成"

func _load_bag_item_icon(meta: Dictionary) -> Texture2D:
	var px_path: String = str(meta.get("pixel_icon", ""))
	if px_path != "" and ResourceLoader.exists(px_path):
		return _load_icon(px_path)
	return _load_icon(str(meta.get("icon", "")))

func _rarity_stars(r: String) -> String:
	if r == "epic":
		return "★★★★★"
	if r == "rare":
		return "★★★★"
	return "★★★"


# Shared artwork primitives used by tools/design_sheets.gd.
class OrnateStarFrame extends Control:
	var gold_color: Color = Color(0.94, 0.80, 0.48, 0.90)
	var draw_stars: bool = true
	var draw_flourish: bool = true
	var inset: float = 5.0

	func _init(stars: bool = true, ins: float = 5.0, flourish: bool = true) -> void:
		draw_stars = stars
		inset = ins
		draw_flourish = flourish
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw_eight_star(c: Vector2, r_outer: float, r_inner: float, col: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(16):
			var ang: float = float(i) * (TAU / 16.0)
			var r: float = r_outer if (i % 2 == 0) else r_inner
			pts.append(c + Vector2(cos(ang), sin(ang)) * r)
		draw_colored_polygon(pts, col)

	func _draw_corner_flourish(origin: Vector2, sx: float, sy: float, col: Color) -> void:
		var c_bright: Color = Color(1.0, 0.93, 0.68, minf(1.0, col.a + 0.14))
		var c_soft: Color = Color(col.r, col.g, col.b, col.a * 0.62)
		# Stepped ornate filigree L-bracket with subtle beveled corner & inner scroll diamond
		var outer_pts: PackedVector2Array = PackedVector2Array([
			origin + Vector2(sx * 0.0, sy * 24.0),
			origin + Vector2(sx * 0.0, sy * 6.0),
			origin + Vector2(sx * 6.0, sy * 0.0),
			origin + Vector2(sx * 24.0, sy * 0.0),
		])
		draw_polyline(outer_pts, c_bright, 1.8, true)
		var inner_pts: PackedVector2Array = PackedVector2Array([
			origin + Vector2(sx * 5.0, sy * 19.0),
			origin + Vector2(sx * 5.0, sy * 5.0),
			origin + Vector2(sx * 19.0, sy * 5.0),
		])
		draw_polyline(inner_pts, c_soft, 1.1, true)
		# Delicate filigree scroll curls hugging the corner
		draw_arc(origin + Vector2(sx * 12.0, sy * 12.0), 5.5, 0.0, TAU, 16, Color(col.r, col.g, col.b, col.a * 0.38), 1.0, true)
		var d_c: Vector2 = origin + Vector2(sx * 12.0, sy * 12.0)
		var d: PackedVector2Array = PackedVector2Array([
			d_c + Vector2(0.0, -3.2), d_c + Vector2(3.2, 0.0), d_c + Vector2(0.0, 3.2), d_c + Vector2(-3.2, 0.0)
		])
		draw_colored_polygon(d, c_bright)
		# Tiny accent dots along arms
		draw_circle(origin + Vector2(sx * 28.0, sy * 0.0), 1.7, c_soft)
		draw_circle(origin + Vector2(sx * 0.0, sy * 28.0), 1.7, c_soft)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 30.0:
			return
		var i: float = inset
		# Outer delicate hairline + inner inset double hairline
		draw_rect(Rect2(i, i, w - i * 2.0, h - i * 2.0), Color(gold_color.r, gold_color.g, gold_color.b, 0.44), false, 1.2)
		draw_rect(Rect2(i + 4.0, i + 4.0, w - (i + 4.0) * 2.0, h - (i + 4.0) * 2.0), Color(gold_color.r, gold_color.g, gold_color.b, 0.16), false, 1.0)
		# Top & bottom subtle center highlight sheen
		draw_line(Vector2(w * 0.28, i), Vector2(w * 0.72, i), Color(1.0, 0.95, 0.78, 0.48), 1.4, true)
		draw_line(Vector2(w * 0.34, h - i), Vector2(w * 0.66, h - i), Color(1.0, 0.92, 0.70, 0.28), 1.1, true)
		if draw_flourish:
			_draw_corner_flourish(Vector2(i, i), 1.0, 1.0, gold_color)
			_draw_corner_flourish(Vector2(w - i, i), -1.0, 1.0, gold_color)
			_draw_corner_flourish(Vector2(i, h - i), 1.0, -1.0, gold_color)
			_draw_corner_flourish(Vector2(w - i, h - i), -1.0, -1.0, gold_color)
		if draw_stars:
			for pt: Vector2 in [
				Vector2(i + 12.0, i + 12.0),
				Vector2(w - i - 12.0, i + 12.0),
				Vector2(i + 12.0, h - i - 12.0),
				Vector2(w - i - 12.0, h - i - 12.0),
			]:
				_draw_eight_star(pt, 7.2, 2.2, Color(1.0, 0.93, 0.66, 0.94))

# --- Radiant Golden Uplight Column & Rising Stardust over the Rune Stone Pedestal ---
class PedestalAuraColumn extends Control:
	var accent_color: Color = Color(1.0, 0.86, 0.44, 1.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw_ellipse_fill(c: Vector2, rx: float, ry: float, col: Color, segs: int = 44) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var ang: float = float(i) * (TAU / float(segs))
			pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 40.0:
			return
		var cx: float = w * 0.5
		var base_y: float = h * 0.648
		var rx: float = w * 0.27
		var ry: float = rx * 0.28

		# Warm golden glow pooling across the stone rune surface
		_draw_ellipse_fill(Vector2(cx, base_y), rx * 1.25, ry * 1.25, Color(1.0, 0.82, 0.36, 0.14))
		_draw_ellipse_fill(Vector2(cx, base_y - 2.0), rx * 0.90, ry * 0.88, Color(1.0, 0.90, 0.54, 0.24))
		_draw_ellipse_fill(Vector2(cx, base_y - 3.0), rx * 0.54, ry * 0.52, Color(1.0, 0.96, 0.78, 0.30))

		# Layered upward-tapering warm holy light beam cradling the pixel sprite
		for step_i: int in range(6):
			var f: float = float(step_i) / 5.0
			var y0: float = base_y - f * (h * 0.21)
			var y1: float = y0 - (h * 0.045)
			var hw0: float = rx * (0.86 - f * 0.22)
			var hw1: float = rx * (0.80 - f * 0.24)
			var alpha: float = 0.11 * (1.0 - f * 0.72)
			var poly: PackedVector2Array = PackedVector2Array([
				Vector2(cx - hw0, y0), Vector2(cx + hw0, y0),
				Vector2(cx + hw1, y1), Vector2(cx - hw1, y1),
			])
			draw_colored_polygon(poly, Color(accent_color.r, accent_color.g, accent_color.b, alpha))

		# Crisp floating golden rune motes ascending around the pixel hero
		var motes: Array = [
			Vector2(-0.62, -0.05), Vector2(0.58, -0.08), Vector2(-0.38, -0.15),
			Vector2(0.42, -0.17), Vector2(-0.18, -0.22), Vector2(0.24, -0.25),
			Vector2(-0.52, -0.11), Vector2(0.66, -0.03), Vector2(0.05, -0.28),
		]
		for mp: Vector2 in motes:
			var pos: Vector2 = Vector2(cx + mp.x * rx * 1.15, base_y + mp.y * h)
			draw_circle(pos, 3.6, Color(1.0, 0.86, 0.44, 0.20))
			draw_circle(pos, 1.6, Color(1.0, 0.96, 0.76, 0.85))

# --- Top-Left Starburst Crest Emblem beside "碎星远征" ---
class CrestEmblemIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(32, 32)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(c, r + 2.0, Color(1.0, 0.84, 0.42, 0.14))
		draw_circle(c, r * 0.82, Color(0.09, 0.13, 0.22, 0.95))
		draw_arc(c, r, 0.0, TAU, 32, Color(0.98, 0.84, 0.48, 0.94), 1.6, true)
		draw_arc(c, r * 0.72, 0.0, TAU, 24, Color(0.96, 0.82, 0.48, 0.42), 1.0, true)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(16):
			var ang: float = float(i) * (TAU / 16.0)
			var rad: float = r * (0.96 if i % 2 == 0 else 0.34)
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, Color(1.0, 0.92, 0.62, 0.98))
		draw_circle(c, r * 0.22, Color(0.18, 0.30, 0.48, 0.95))
		draw_circle(c, r * 0.12, Color(1.0, 0.96, 0.80, 1.0))

class SlotCompassWatermark extends Control:
	var active: bool = false

	func _init(is_active: bool = false) -> void:
		active = is_active
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 80.0 or h < 40.0:
			return
		var c: Vector2 = Vector2(w - 50.0, h * 0.5)
		var r: float = minf(h * 0.44, 34.0)
		var col: Color = Color(1.0, 0.88, 0.50, 0.32) if active else Color(0.76, 0.82, 0.92, 0.10)
		var col_hi: Color = Color(1.0, 0.95, 0.72, 0.68) if active else Color(0.82, 0.86, 0.94, 0.18)
		if active:
			draw_circle(c, r * 1.45, Color(1.0, 0.82, 0.36, 0.09))
			draw_circle(c, r * 0.92, Color(1.0, 0.88, 0.50, 0.14))
			draw_circle(c, r * 0.44, Color(1.0, 0.96, 0.78, 0.24))
		draw_arc(c, r, 0.0, TAU, 36, col, 1.1, true)
		draw_arc(c, r * 0.64, 0.0, TAU, 28, Color(col.r, col.g, col.b, col.a * 0.72), 0.9, true)
		for k: int in range(8):
			var ang: float = float(k) * (TAU / 8.0)
			var len_r: float = r * (1.26 if k % 2 == 0 else 0.82)
			draw_line(c, c + Vector2(cos(ang), sin(ang)) * len_r, col_hi if k % 2 == 0 else col, 1.3 if k % 2 == 0 else 0.8, true)
		draw_circle(c, 3.2, col_hi)
		# Radiant 4-point star diamond indicator on the left edge when active
		if active:
			var lp: Vector2 = Vector2(2.0, h * 0.5)
			draw_circle(lp, 9.0, Color(1.0, 0.86, 0.44, 0.22))
			var d: PackedVector2Array = PackedVector2Array([
				lp + Vector2(0.0, -7.5), lp + Vector2(7.5, 0.0), lp + Vector2(0.0, 7.5), lp + Vector2(-7.5, 0.0)
			])
			draw_colored_polygon(d, Color(1.0, 0.94, 0.66, 1.0))

# --- Centered Astrolabe Halo for Relic Inspector & Party Cards ---
class AstrolabeStageBackdrop extends Control:
	var center_ratio: Vector2 = Vector2(0.5, 0.5)
	var radius_scale: float = 0.44
	var accent_color: Color = Color(0.96, 0.82, 0.46, 1.0)
	var draw_horizon: bool = true

	func _init(c_ratio: Vector2 = Vector2(0.5, 0.5), r_scale: float = 0.44, accent: Color = Color(0.96, 0.82, 0.46, 1.0), horizon: bool = true) -> void:
		center_ratio = c_ratio
		radius_scale = r_scale
		accent_color = accent
		draw_horizon = horizon
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c: Vector2 = Vector2(size.x * center_ratio.x, size.y * center_ratio.y)
		var r: float = minf(size.x, size.y) * radius_scale
		if r < 14.0:
			return
		draw_circle(c, r + 12.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.06))
		draw_circle(c, r + 3.0, Color(0.04, 0.06, 0.11, 0.84))
		draw_arc(c, r, 0.0, TAU, 56, Color(accent_color.r, accent_color.g, accent_color.b, 0.78), 1.6, true)
		draw_arc(c, r - 6.0, 0.0, TAU, 56, Color(accent_color.r, accent_color.g, accent_color.b, 0.28), 1.0, true)
		for k: int in range(12):
			var ang: float = float(k) * (TAU / 12.0)
			var major: bool = (k % 3 == 0)
			var p0: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r - (6.0 if major else 3.5))
			var p1: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r + (5.0 if major else 2.0))
			draw_line(p0, p1, Color(1.0, 0.92, 0.62, 0.85 if major else 0.36), 1.5 if major else 1.0, true)
		if draw_horizon:
			var gy: float = size.y - 6.0
			draw_line(Vector2(14.0, gy), Vector2(size.x - 14.0, gy), Color(accent_color.r, accent_color.g, accent_color.b, 0.30), 1.2, true)

# --- Golden Crown Badge drawn atop the active Hero Portrait Tab ---
class CrownBadge extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(26, 14)

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var by: float = size.y - 1.0
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 10.0, by),
			Vector2(cx - 12.0, by - 9.0),
			Vector2(cx - 5.0, by - 5.0),
			Vector2(cx, by - 12.0),
			Vector2(cx + 5.0, by - 5.0),
			Vector2(cx + 12.0, by - 9.0),
			Vector2(cx + 10.0, by),
		])
		draw_colored_polygon(pts, Color(1.0, 0.88, 0.44, 1.0))
		draw_polyline(pts, Color(0.55, 0.36, 0.10, 0.90), 1.0, true)

# --- Gloss Highlight for Progress Bars ---
class GlossBarOverlay extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 4.0:
			return
		draw_rect(Rect2(2.0, 1.0, w - 4.0, h * 0.44), Color(1.0, 1.0, 1.0, 0.24), true)

func _make_filigree_ninepatch(large: bool = true) -> Control:
	var tex_path: String = "res://assets/ui/ui_frame_gold_filigree.png" if large else "res://assets/ui/ui_frame_gold_filigree_sm.png"
	var tex: Texture2D = _load_icon(tex_path)
	if tex == null:
		return OrnateStarFrame.new(large, 6.0)
	var np: NinePatchRect = NinePatchRect.new()
	np.texture = tex
	np.draw_center = false
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pm: int = 132 if large else 83
	np.patch_margin_left = pm
	np.patch_margin_right = pm
	np.patch_margin_top = pm
	np.patch_margin_bottom = pm
	np.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	np.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	return np

func _make_gloss_box_style(top_col: Color, bot_col: Color, border_col: Color, corner_r: int, bw: float, pad_x: int, pad_y: int, right_col: Color, horiz_mix: float, gloss_str: float, flat_bottom: bool = false) -> StyleBoxTexture:
	var key: String = "%s_%s_%s_%d_%.1f_%d_%d_%s_%.2f_%.2f_%s" % [
		top_col.to_html(), bot_col.to_html(), border_col.to_html(),
		corner_r, bw, pad_x, pad_y, right_col.to_html(), horiz_mix, gloss_str, str(flat_bottom)
	]
	if _gloss_style_cache.has(key):
		return _gloss_style_cache[key] as StyleBoxTexture

	var sz: int = 64
	var half: float = float(sz) * 0.5
	var rad: float = clampf(float(corner_r), 2.0, 22.0)
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var b_hi: Color = border_col.lightened(0.24)
	var b_lo: Color = border_col.darkened(0.22)

	for py: int in range(sz):
		var v: float = float(py) / float(sz - 1)
		for px: int in range(sz):
			var u: float = float(px) / float(sz - 1)
			var use_rad: float = 0.0 if (flat_bottom and py > sz - 10) else rad
			var qx: float = absf((float(px) + 0.5) - half) - (half - 1.5 - use_rad)
			var qy: float = absf((float(py) + 0.5) - half) - (half - 1.5 - use_rad)
			var d: float = Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - use_rad
			if flat_bottom and py >= sz - 2:
				d = minf(d, -bw - 1.0)

			if d > 1.0:
				img.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))
				continue

			var outer_a: float = clampf(0.5 - d, 0.0, 1.0)
			if d > -bw:
				var bcol: Color = b_hi.lerp(b_lo, v)
				bcol.a *= outer_a
				img.set_pixel(px, py, bcol)
			else:
				var c: Color = top_col.lerp(bot_col, smoothstep(0.0, 1.0, v))
				if horiz_mix > 0.001:
					c = c.lerp(right_col, smoothstep(0.18, 1.0, u) * horiz_mix)
				# Glossy top specular sheen & crisp top rim highlight
				var top_sheen: float = exp(-v * 5.8) * gloss_str
				var inner_rim: float = smoothstep(-bw - 3.2, -bw - 0.5, d) * (1.0 - smoothstep(0.25, 0.65, v)) * gloss_str * 0.85
				var bot_shade: float = smoothstep(0.72, 1.0, v) * 0.18
				var r_val: float = clampf(c.r + top_sheen * 0.95 + inner_rim * 1.0 - bot_shade * c.r, 0.0, 1.0)
				var g_val: float = clampf(c.g + top_sheen * 0.90 + inner_rim * 0.95 - bot_shade * c.g, 0.0, 1.0)
				var b_val: float = clampf(c.b + top_sheen * 0.78 + inner_rim * 0.82 - bot_shade * c.b, 0.0, 1.0)
				img.set_pixel(px, py, Color(r_val, g_val, b_val, c.a * outer_a))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var sbt: StyleBoxTexture = StyleBoxTexture.new()
	sbt.texture = tex
	var m: float = clampf(rad + bw + 2.0, 10.0, 24.0)
	sbt.texture_margin_left = m
	sbt.texture_margin_right = m
	sbt.texture_margin_top = m
	sbt.texture_margin_bottom = 4.0 if flat_bottom else m
	sbt.content_margin_left = float(pad_x)
	sbt.content_margin_right = float(pad_x)
	sbt.content_margin_top = float(pad_y)
	sbt.content_margin_bottom = float(pad_y)
	_gloss_style_cache[key] = sbt
	return sbt

func _make_progress_bar(fill_col: Color, h: int) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(96, h)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.11, 0.96)
	bg.border_color = Color(0.82, 0.68, 0.38, 0.72)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	pb.add_child(GlossBarOverlay.new())
	return pb
