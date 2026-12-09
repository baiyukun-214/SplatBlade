extends CanvasLayer

# Global HD-2D Expedition Menu:
# - Tab 1: Party Roster & Blacksmith Forge ([Tab])
# - Tab 2: Expedition Backpack / Inventory ([B] or [I]) with Category Filters, Icon Grid,
#   Detail Inspector, Use Consumables, Dragon Pact Upgrade & Sell for Gold.
# Top header displays ONLY core currency (Gold) + primary forging material (Star Iron).

var _root: Control
var _gold_lbl: Label
var _quest_lbl: Label
var _status_lbl: Label
var _tab_party_btn: Button
var _tab_bag_btn: Button
var _party_panel: Control
var _bag_panel: Control
var _cards_box: VBoxContainer

# Backpack UI nodes
var _bag_grid: GridContainer
var _bag_filter_btns: Dictionary = {}
var _bag_category: String = "all" # "all" | "material" | "consumable" | "key"
var _selected_item_id: String = "star_iron"
var _detail_icon: TextureRect
var _detail_name: Label
var _detail_meta: Label
var _detail_desc: Label
var _btn_use_item: Button
var _btn_sell_item: Button

var _font: Font
var _portraits: Dictionary = {}
var _icon_cache: Dictionary = {}
var _is_open: bool = false
var _active_tab: String = "party" # "party" | "bag"

func _ready() -> void:
	layer = 30
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font
	for id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
	_build_ui()
	_root.visible = false

func _unhandled_input(event: InputEvent) -> void:
	var cur: Node = get_tree().current_scene
	if cur != null and cur.scene_file_path.ends_with("title_screen.tscn"):
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_TAB:
				if _is_open and _active_tab == "party":
					toggle_menu()
				else:
					open_tab("party")
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_B or ke.physical_keycode == KEY_I:
				if _is_open and _active_tab == "bag":
					toggle_menu()
				else:
					open_tab("bag")
				get_viewport().set_input_as_handled()
			elif _is_open and ke.physical_keycode == KEY_ESCAPE:
				toggle_menu()
				get_viewport().set_input_as_handled()

func open_tab(tab_name: String) -> void:
	_active_tab = tab_name
	_is_open = true
	_root.visible = true
	_refresh_ui()

func toggle_menu() -> void:
	_is_open = not _is_open
	_root.visible = _is_open
	if _is_open:
		_refresh_ui()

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

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.05, 0.78)
	_root.add_child(bg)

	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -575
	frame.offset_right = 575
	frame.offset_top = -390
	frame.offset_bottom = 390
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.055, 0.095, 0.96), Color(0.92, 0.74, 0.42, 0.92), 2))
	_root.add_child(frame)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 10)
	frame.add_child(main_v)

	# Header: Core Currency (Gold) + Primary Material (Star Iron) ONLY
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	main_v.add_child(header)
	var title: Label = _make_lbl("❖  碎 星 旅 团  ·  远 征 行 囊", 25, Color(1.0, 0.88, 0.52, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_gold_lbl = _make_lbl("星币：240 G   ·   星陨铁 ×2", 20, Color(1.0, 0.86, 0.42, 1.0))
	header.add_child(_gold_lbl)

	# Top Tab Switcher Row ([Tab] Party vs [B] Backpack)
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	main_v.add_child(tab_row)
	_tab_party_btn = _make_btn("⚔  编队与熔炉锻造 [Tab]", 220, 38)
	_tab_bag_btn = _make_btn("🎒  远征背包 [B]", 200, 38)
	_tab_party_btn.pressed.connect(func() -> void: open_tab("party"))
	_tab_bag_btn.pressed.connect(func() -> void: open_tab("bag"))
	tab_row.add_child(_tab_party_btn)
	tab_row.add_child(_tab_bag_btn)

	_quest_lbl = _make_lbl("", 14, Color(0.86, 0.85, 0.80, 0.92))
	_quest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tab_row.add_child(_quest_lbl)

	# Body Container switching between Party Panel & Backpack Panel
	var body: Control = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(body)

	# --- PANEL 1: Party Roster & Forge ---
	_party_panel = ScrollContainer.new()
	_party_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(_party_panel)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 10)
	_party_panel.add_child(_cards_box)

	# --- PANEL 2: Expedition Backpack ---
	_bag_panel = VBoxContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bag_panel.add_theme_constant_override("separation", 10)
	body.add_child(_bag_panel)

	# Category filter bar
	var f_row: HBoxContainer = HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 8)
	_bag_panel.add_child(f_row)
	var filter_defs: Array = [
		["all", "全部物品"],
		["material", "锻造素材"],
		["consumable", "补给消耗"],
		["key", "贵重珍品"],
	]
	for fd: Array in filter_defs:
		var cat_id: String = str(fd[0])
		var fb: Button = _make_btn(str(fd[1]), 124, 34)
		fb.pressed.connect(func() -> void:
			_bag_category = cat_id
			_refresh_bag_view()
		)
		_bag_filter_btns[cat_id] = fb
		f_row.add_child(fb)

	# Split layout: Left = Scrollable Item Grid, Right = Selected Item Inspector
	var bag_split: HBoxContainer = HBoxContainer.new()
	bag_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_split.add_theme_constant_override("separation", 14)
	_bag_panel.add_child(bag_split)

	var grid_scroll: ScrollContainer = ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_stretch_ratio = 1.45
	bag_split.add_child(grid_scroll)

	_bag_grid = GridContainer.new()
	_bag_grid.columns = 3
	_bag_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_grid.add_theme_constant_override("h_separation", 10)
	_bag_grid.add_theme_constant_override("v_separation", 10)
	grid_scroll.add_child(_bag_grid)

	# Right Inspector Card
	var detail_card: PanelContainer = PanelContainer.new()
	detail_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_card.size_flags_stretch_ratio = 0.85
	detail_card.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.085, 0.14, 0.94), Color(0.76, 0.62, 0.36, 0.78), 1))
	bag_split.add_child(detail_card)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail_card.add_child(dv)

	var d_top: HBoxContainer = HBoxContainer.new()
	d_top.add_theme_constant_override("separation", 14)
	dv.add_child(d_top)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(76, 76)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_top.add_child(_detail_icon)
	var d_titles: VBoxContainer = VBoxContainer.new()
	d_titles.alignment = BoxContainer.ALIGNMENT_CENTER
	d_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_top.add_child(d_titles)
	_detail_name = _make_lbl("", 22, Color(1.0, 0.90, 0.56, 1.0))
	_detail_meta = _make_lbl("", 14, Color(0.72, 0.88, 1.0, 0.92))
	d_titles.add_child(_detail_name)
	d_titles.add_child(_detail_meta)

	_detail_desc = _make_lbl("", 16, Color(0.92, 0.90, 0.86, 0.95))
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(_detail_desc)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	dv.add_child(act_row)
	_btn_use_item = _make_btn("使用物品", 150, 40)
	_btn_use_item.pressed.connect(func() -> void:
		var msg: String = GameState.use_bag_item(_selected_item_id)
		_status_lbl.text = msg
		_refresh_ui()
	)
	_btn_sell_item = _make_btn("出售换星币", 150, 40)
	_btn_sell_item.pressed.connect(func() -> void:
		var msg: String = GameState.sell_bag_item(_selected_item_id)
		_status_lbl.text = msg
		_refresh_ui()
	)
	act_row.add_child(_btn_use_item)
	act_row.add_child(_btn_sell_item)

	# Footer Actions (BGM Toggle / Wilderness / AutoSave / Save / Close)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	main_v.add_child(foot)

	_status_lbl = _make_lbl("提示：[Tab] 编队锻造 · [B] 远征背包 · [F9] 音乐开关", 14, Color(0.76, 0.88, 1.0, 0.92))
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_status_lbl)

	var btn_bgm: Button = _make_btn("♪ 音乐 [F9]", 122, 38)
	btn_bgm.pressed.connect(func() -> void:
		var bgm: Node = get_node_or_null("/root/BgmManager")
		if bgm != null and bgm.has_method("toggle_mute"):
			var is_muted: bool = bool(bgm.call("toggle_mute"))
			var tname: String = str(bgm.call("get_current_track_label"))
			_status_lbl.text = ("♪ BGM 已静音" if is_muted else "♪ 正在播放：" + tname)
	)
	foot.add_child(btn_bgm)

	var btn_wild: Button = _make_btn("⚔ 野外探索 [F7]", 148, 38)
	btn_wild.pressed.connect(func() -> void:
		toggle_menu()
		get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
	)
	foot.add_child(btn_wild)

	var btn_auto: Button = _make_btn("✦ 自动存档：开", 142, 38)
	btn_auto.pressed.connect(func() -> void:
		GameState.autosave_enabled = not GameState.autosave_enabled
		btn_auto.text = "✦ 自动存档：开" if GameState.autosave_enabled else "✦ 自动存档：关"
		_status_lbl.text = "✦ 自动存档已开启" if GameState.autosave_enabled else "✦ 已暂停自动存档"
	)
	foot.add_child(btn_auto)

	var btn_save: Button = _make_btn("◆ 手动保存", 118, 38)
	btn_save.pressed.connect(func() -> void:
		GameState.save_game()
		_status_lbl.text = "✓ 已手动保存至本地存档！"
	)
	foot.add_child(btn_save)

	var btn_close: Button = _make_btn("关闭 [Esc]", 112, 38)
	btn_close.pressed.connect(toggle_menu)
	foot.add_child(btn_close)

func _refresh_ui() -> void:
	# Header shows ONLY core currency (Gold) + primary material (Star Iron)
	var iron_cnt: int = GameState.get_item_count("star_iron")
	_gold_lbl.text = "星币：" + str(GameState.gold) + " G   ·   主材 星陨铁 ×" + str(iron_cnt)

	var pact_lv: int = GameState.dragon_pact_level
	var pact_txt: String = ("🐉 龙契 Lv." + str(pact_lv)) if pact_lv > 0 else "🐉 龙契未觉醒"
	_quest_lbl.text = pact_txt + "   |   " + GameState.get_scene_label()

	_party_panel.visible = (_active_tab == "party")
	_bag_panel.visible = (_active_tab == "bag")
	_tab_party_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0) if _active_tab == "party" else Color(0.72, 0.74, 0.80, 0.85))
	_tab_bag_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0) if _active_tab == "bag" else Color(0.72, 0.74, 0.80, 0.85))

	if _active_tab == "party":
		_refresh_party_view()
	else:
		_refresh_bag_view()

func _refresh_party_view() -> void:
	for c: Node in _cards_box.get_children():
		c.queue_free()

	for id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not GameState.party.has(id):
			continue
		var h: Dictionary = GameState.party[id]
		if not bool(h["recruited"]):
			continue
		_cards_box.add_child(_build_hero_row(h))

func _refresh_bag_view() -> void:
	for cid: String in _bag_filter_btns.keys():
		var b: Button = _bag_filter_btns[cid] as Button
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0) if cid == _bag_category else Color(0.74, 0.78, 0.84, 0.86))

	for c: Node in _bag_grid.get_children():
		c.queue_free()

	var ordered_ids: Array[String] = ["star_iron", "dragon_scale", "frost_core", "stardew_vial", "starlight_tea", "forge_roast", "starberry", "astral_compass"]
	var visible_ids: Array[String] = []
	for item_id: String in ordered_ids:
		var meta: Dictionary = GameState.ITEM_CATALOG.get(item_id, {}) as Dictionary
		if meta.is_empty():
			continue
		var cat: String = str(meta.get("category", "material"))
		if _bag_category != "all" and cat != _bag_category:
			continue
		var cnt: int = GameState.get_item_count(item_id)
		# Always show core materials even if 0; hide depleted consumables
		if cnt <= 0 and cat != "material":
			continue
		visible_ids.append(item_id)
		_bag_grid.add_child(_build_bag_slot(item_id, meta, cnt))

	if not visible_ids.is_empty() and not (visible_ids.has(_selected_item_id)):
		_selected_item_id = visible_ids[0]
	_refresh_item_detail()

func _rarity_color(rarity: String) -> Color:
	if rarity == "epic":
		return Color(0.56, 0.92, 1.0, 0.95)
	if rarity == "rare":
		return Color(1.0, 0.84, 0.40, 0.92)
	return Color(0.68, 0.74, 0.82, 0.78)

func _category_label(cat: String) -> String:
	if cat == "material":
		return "锻造素材"
	if cat == "consumable":
		return "补给消耗"
	return "贵重珍品"

func _build_bag_slot(item_id: String, meta: Dictionary, cnt: int) -> PanelContainer:
	var is_sel: bool = (item_id == _selected_item_id)
	var r_col: Color = _rarity_color(str(meta.get("rarity", "common")))
	var slot: PanelContainer = PanelContainer.new()
	slot.custom_minimum_size = Vector2(180, 84)
	slot.add_theme_stylebox_override("panel", _make_style(
		Color(0.14, 0.13, 0.22, 0.96) if is_sel else Color(0.09, 0.085, 0.14, 0.90),
		Color(1.0, 0.92, 0.56, 1.0) if is_sel else r_col,
		2 if is_sel else 1
	))

	var btn: Button = Button.new()
	btn.flat = true
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func() -> void:
		_selected_item_id = item_id
		_refresh_bag_view()
	)
	slot.add_child(btn)

	var h: HBoxContainer = HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	slot.add_child(h)

	var ic: TextureRect = TextureRect.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.custom_minimum_size = Vector2(52, 52)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = _load_icon(str(meta.get("icon", "")))
	h.add_child(ic)

	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)

	var nm: Label = _make_lbl(str(meta.get("name", item_id)), 16, r_col)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var qty: Label = _make_lbl("持有 ×" + str(cnt), 13, Color(0.92, 0.92, 0.94, 0.92) if cnt > 0 else Color(0.55, 0.56, 0.60, 0.72))
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	v.add_child(qty)
	return slot

func _refresh_item_detail() -> void:
	var meta: Dictionary = GameState.ITEM_CATALOG.get(_selected_item_id, {}) as Dictionary
	if meta.is_empty():
		_detail_name.text = "空行囊"
		_detail_meta.text = ""
		_detail_desc.text = "当前分类下暂无物品。"
		_detail_icon.texture = null
		_btn_use_item.disabled = true
		_btn_sell_item.disabled = true
		return

	var cnt: int = GameState.get_item_count(_selected_item_id)
	var cat: String = str(meta.get("category", "material"))
	var price: int = int(meta.get("sell_price", 0))
	_detail_icon.texture = _load_icon(str(meta.get("icon", "")))
	_detail_name.text = str(meta.get("name", _selected_item_id))
	_detail_meta.text = _category_label(cat) + "  ·  持有 ×" + str(cnt) + (("  ·  售价 " + str(price) + "G") if price > 0 else "  ·  不可出售")
	_detail_desc.text = str(meta.get("desc", ""))

	if cat == "consumable":
		_btn_use_item.text = "✦ 使用补给"
		_btn_use_item.disabled = (cnt <= 0)
	elif _selected_item_id == "dragon_scale":
		var need: int = maxi(1, GameState.dragon_pact_level) * 2
		_btn_use_item.text = "🐉 强化龙契 (×" + str(need) + ")"
		_btn_use_item.disabled = (cnt < need or not bool(GameState.flags.get("dragon_pact_unlocked", false)) or GameState.dragon_pact_level >= 5)
	else:
		_btn_use_item.text = "不可直接使用"
		_btn_use_item.disabled = true

	_btn_sell_item.text = ("出售 + " + str(price) + "G") if price > 0 else "不可出售"
	_btn_sell_item.disabled = (price <= 0 or cnt <= 0)

func _build_hero_row(h: Dictionary) -> PanelContainer:
	var id: String = str(h["id"])
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.09, 0.16, 0.92), Color(0.68, 0.56, 0.36, 0.72), 1))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	var pic: TextureRect = TextureRect.new()
	pic.custom_minimum_size = Vector2(84, 84)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _portraits.get(id, null) as Texture2D
	row.add_child(pic)

	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	var wlv: int = int(h["weapon_level"])
	var w_tag: String = str(h["weapon_name"]) + ((" +" + str(wlv)) if wlv > 0 else "")
	var hp_val: int = GameState.get_hero_max_hp(id)
	var atk_val: int = GameState.get_hero_atk(id)
	var next_exp: int = int(h["level"]) * 120

	info.add_child(_make_lbl(str(h["name"]) + "  ·  " + str(h["role"]) + "   Lv." + str(h["level"]) + "  (EXP " + str(h["exp"]) + "/" + str(next_exp) + ")", 20, Color(1.0, 0.90, 0.56, 1.0)))
	info.add_child(_make_lbl("最大 HP " + str(hp_val) + "   ·   攻击力 " + str(atk_val) + "   ·   武器：" + w_tag + "   ·   饰品：" + str(h["relic_name"]), 15, Color(0.92, 0.90, 0.86, 0.96)))
	info.add_child(_make_lbl(str(h["skill_desc"]), 14, Color(0.72, 0.82, 0.96, 0.90)))

	# Baldo's Forge Upgrade Button
	var cost: int = GameState.get_forge_cost(id)
	var btn_forge: Button = _make_btn("★ 锻造强化 (" + str(cost) + "G)" if wlv < 5 else "★ 已锻至巅峰", 180, 42)
	btn_forge.disabled = (wlv >= 5 or GameState.gold < cost)
	btn_forge.pressed.connect(func() -> void:
		if GameState.forge_upgrade_weapon(id):
			_status_lbl.text = "★ 巴尔多熔炉锻造成功！" + str(h["name"]) + "的【" + str(h["weapon_name"]) + "】强化至 +" + str(GameState.party[id]["weapon_level"]) + "（攻击+4、HP+8）！"
			_refresh_ui()
	)
	row.add_child(btn_forge)
	return card

func _make_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(5)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _make_btn(txt: String, min_w: int = 160, min_h: int = 38) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.80, 1.0))
	b.add_theme_font_size_override("font_size", 15)
	if _font != null:
		b.add_theme_font_override("font", _font)
	return b
