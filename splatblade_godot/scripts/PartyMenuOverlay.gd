extends CanvasLayer

# Global HD-2D Expedition Menu:
# - Tab 1: Party Roster & Blacksmith Forge ([Tab])
# - Tab 2: Expedition Backpack / Inventory ([B] or [I]) with Category Filters, Icon Grid,
#   Detail Inspector, Use Consumables, Dragon Pact Upgrade & Sell for Gold.
# Mobile-first iPhone readability scale (1440x900 centered frame, 20-32px typography, 48-54px touch targets).

var _root: Control
var _gold_lbl: Label
var _quest_lbl: Label
var _status_lbl: Label
var _tab_party_btn: Button
var _tab_equip_btn: Button
var _tab_bag_btn: Button
var _party_panel: Control
var _equip_panel: VBoxContainer
var _bag_panel: Control
var _cards_box: VBoxContainer

# Equipment Tab UI nodes
var _equip_hero_id: String = "ash"
var _equip_slot: String = "weapon" # "weapon" | "armor" | "relic"
var _equip_hero_bar: HBoxContainer
var _equip_hero_pic: TextureRect
var _equip_hero_title: Label
var _equip_hero_stats: Label
var _equip_slots_box: VBoxContainer
var _equip_forge_btn: Button
var _equip_list_title: Label
var _equip_list_box: VBoxContainer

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
var _active_tab: String = "party" # "party" | "equip" | "bag"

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
	frame.anchor_left = 0.13
	frame.anchor_right = 0.87
	frame.anchor_top = 0.10
	frame.anchor_bottom = 0.90
	frame.offset_left = 0
	frame.offset_right = 0
	frame.offset_top = 0
	frame.offset_bottom = 0
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.055, 0.095, 0.96), Color(0.92, 0.74, 0.42, 0.92), 2))
	_root.add_child(frame)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 10)
	frame.add_child(main_v)

	# Header: Core Currency (Gold) + Primary Material (Star Iron) ONLY
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	main_v.add_child(header)
	var title: Label = _make_lbl("❖  碎星旅团 · 远征行囊", 28, Color(1.0, 0.88, 0.52, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_gold_lbl = _make_lbl("星币：240 G  ·  星陨铁 ×2", 24, Color(1.0, 0.86, 0.42, 1.0))
	header.add_child(_gold_lbl)

	# Top Tab Switcher Row (Party / Equipment / Backpack)
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	main_v.add_child(tab_row)
	_tab_party_btn = _make_btn("◆ 编队总览", 168, 46)
	_tab_equip_btn = _make_btn("❖ 装备配置", 168, 46)
	_tab_bag_btn = _make_btn("✦ 远征背包", 168, 46)
	_tab_party_btn.pressed.connect(func() -> void: open_tab("party"))
	_tab_equip_btn.pressed.connect(func() -> void: open_tab("equip"))
	_tab_bag_btn.pressed.connect(func() -> void: open_tab("bag"))
	tab_row.add_child(_tab_party_btn)
	tab_row.add_child(_tab_equip_btn)
	tab_row.add_child(_tab_bag_btn)

	_quest_lbl = _make_lbl("", 21, Color(0.86, 0.85, 0.80, 0.92))
	_quest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tab_row.add_child(_quest_lbl)

	# Body Container switching between Party, Equipment & Backpack Panels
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

	# --- PANEL 1.5: Dedicated Equipment Configuration Page ---
	_equip_panel = VBoxContainer.new()
	_equip_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_equip_panel.add_theme_constant_override("separation", 10)
	body.add_child(_equip_panel)

	_equip_hero_bar = HBoxContainer.new()
	_equip_hero_bar.add_theme_constant_override("separation", 10)
	_equip_panel.add_child(_equip_hero_bar)

	var eq_split: HBoxContainer = HBoxContainer.new()
	eq_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	eq_split.add_theme_constant_override("separation", 14)
	_equip_panel.add_child(eq_split)

	# Left: Hero Summary + 3 Interactive Equipment Slots + Direct Forge Button
	var eq_left: PanelContainer = PanelContainer.new()
	eq_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_left.size_flags_stretch_ratio = 1.0
	eq_left.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.085, 0.14, 0.94), Color(0.76, 0.62, 0.36, 0.78), 1))
	eq_split.add_child(eq_left)

	var eq_lv: VBoxContainer = VBoxContainer.new()
	eq_lv.add_theme_constant_override("separation", 10)
	eq_left.add_child(eq_lv)

	var eq_head: HBoxContainer = HBoxContainer.new()
	eq_head.add_theme_constant_override("separation", 14)
	eq_lv.add_child(eq_head)
	_equip_hero_pic = TextureRect.new()
	_equip_hero_pic.custom_minimum_size = Vector2(76, 76)
	_equip_hero_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_equip_hero_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	eq_head.add_child(_equip_hero_pic)
	var eq_ht: VBoxContainer = VBoxContainer.new()
	eq_ht.alignment = BoxContainer.ALIGNMENT_CENTER
	eq_ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_head.add_child(eq_ht)
	_equip_hero_title = _make_lbl("", 24, Color(1.0, 0.90, 0.56, 1.0))
	_equip_hero_stats = _make_lbl("", 20, Color(0.76, 0.90, 1.0, 0.96))
	eq_ht.add_child(_equip_hero_title)
	eq_ht.add_child(_equip_hero_stats)

	_equip_slots_box = VBoxContainer.new()
	_equip_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_equip_slots_box.add_theme_constant_override("separation", 8)
	eq_lv.add_child(_equip_slots_box)

	_equip_forge_btn = _make_btn("★ 熔炉强化当前武器", 220, 46)
	_equip_forge_btn.pressed.connect(func() -> void:
		if GameState.forge_upgrade_weapon(_equip_hero_id):
			var hname: String = str(GameState.party[_equip_hero_id]["name"])
			_status_lbl.text = "★ 熔炉锻造成功！" + hname + "武器强化至 +" + str(GameState.party[_equip_hero_id]["weapon_level"]) + "（攻击+4、HP+8）"
			_refresh_ui()
	)
	eq_lv.add_child(_equip_forge_btn)

	# Right: Owned Armory List for Selected Slot
	var eq_right: PanelContainer = PanelContainer.new()
	eq_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_right.size_flags_stretch_ratio = 1.25
	eq_right.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.08, 0.13, 0.92), Color(0.68, 0.56, 0.34, 0.72), 1))
	eq_split.add_child(eq_right)

	var eq_rv: VBoxContainer = VBoxContainer.new()
	eq_rv.add_theme_constant_override("separation", 8)
	eq_right.add_child(eq_rv)

	_equip_list_title = _make_lbl("可选装备列表", 22, Color(1.0, 0.88, 0.52, 1.0))
	eq_rv.add_child(_equip_list_title)

	var eq_scroll: ScrollContainer = ScrollContainer.new()
	eq_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	eq_rv.add_child(eq_scroll)

	_equip_list_box = VBoxContainer.new()
	_equip_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_list_box.add_theme_constant_override("separation", 8)
	eq_scroll.add_child(_equip_list_box)

	# --- PANEL 2: Expedition Backpack ---
	_bag_panel = VBoxContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bag_panel.add_theme_constant_override("separation", 12)
	body.add_child(_bag_panel)

	# Category filter bar
	var f_row: HBoxContainer = HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 10)
	_bag_panel.add_child(f_row)
	var filter_defs: Array = [
		["all", "全部物品"],
		["material", "锻造素材"],
		["consumable", "补给消耗"],
		["key", "贵重珍品"],
	]
	for fd: Array in filter_defs:
		var cat_id: String = str(fd[0])
		var fb: Button = _make_btn(str(fd[1]), 156, 46)
		fb.pressed.connect(func() -> void:
			_bag_category = cat_id
			_refresh_bag_view()
		)
		_bag_filter_btns[cat_id] = fb
		f_row.add_child(fb)

	# Split layout: Left = Scrollable Item Grid, Right = Selected Item Inspector
	var bag_split: HBoxContainer = HBoxContainer.new()
	bag_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_split.add_theme_constant_override("separation", 16)
	_bag_panel.add_child(bag_split)

	var grid_scroll: ScrollContainer = ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_stretch_ratio = 1.35
	bag_split.add_child(grid_scroll)

	_bag_grid = GridContainer.new()
	_bag_grid.columns = 2
	_bag_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_grid.add_theme_constant_override("h_separation", 10)
	_bag_grid.add_theme_constant_override("v_separation", 10)
	grid_scroll.add_child(_bag_grid)

	# Right Inspector Card
	var detail_card: PanelContainer = PanelContainer.new()
	detail_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_card.size_flags_stretch_ratio = 0.90
	detail_card.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.085, 0.14, 0.94), Color(0.76, 0.62, 0.36, 0.78), 1))
	bag_split.add_child(detail_card)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail_card.add_child(dv)

	var d_top: HBoxContainer = HBoxContainer.new()
	d_top.add_theme_constant_override("separation", 14)
	dv.add_child(d_top)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(78, 78)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_top.add_child(_detail_icon)
	var d_titles: VBoxContainer = VBoxContainer.new()
	d_titles.alignment = BoxContainer.ALIGNMENT_CENTER
	d_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_top.add_child(d_titles)
	_detail_name = _make_lbl("", 26, Color(1.0, 0.90, 0.56, 1.0))
	_detail_meta = _make_lbl("", 21, Color(0.72, 0.88, 1.0, 0.92))
	d_titles.add_child(_detail_name)
	d_titles.add_child(_detail_meta)

	_detail_desc = _make_lbl("", 22, Color(0.92, 0.90, 0.86, 0.95))
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(_detail_desc)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	dv.add_child(act_row)
	_btn_use_item = _make_btn("使用物品", 160, 46)
	_btn_use_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_use_item.pressed.connect(func() -> void:
		var msg: String = GameState.use_bag_item(_selected_item_id)
		_status_lbl.text = msg
		_refresh_ui()
	)
	_btn_sell_item = _make_btn("出售换星币", 160, 46)
	_btn_sell_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

	_status_lbl = _make_lbl("轻触标签切换编队与背包", 20, Color(0.76, 0.88, 1.0, 0.92))
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_status_lbl)

	var btn_bgm: Button = _make_btn("♪ 音乐", 104, 44)
	btn_bgm.pressed.connect(func() -> void:
		var bgm: Node = get_node_or_null("/root/BgmManager")
		if bgm != null and bgm.has_method("toggle_mute"):
			var is_muted: bool = bool(bgm.call("toggle_mute"))
			var tname: String = str(bgm.call("get_current_track_label"))
			_status_lbl.text = ("♪ BGM 已静音" if is_muted else "♪ 正在播放：" + tname)
	)
	foot.add_child(btn_bgm)

	var btn_wild: Button = _make_btn("◆ 野外", 104, 44)
	btn_wild.pressed.connect(func() -> void:
		toggle_menu()
		get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
	)
	foot.add_child(btn_wild)

	var btn_auto: Button = _make_btn("✦ 自动存档：开", 164, 44)
	btn_auto.pressed.connect(func() -> void:
		GameState.autosave_enabled = not GameState.autosave_enabled
		btn_auto.text = "✦ 自动存档：开" if GameState.autosave_enabled else "✦ 自动存档：关"
		_status_lbl.text = "✦ 自动存档已开启" if GameState.autosave_enabled else "✦ 已暂停自动存档"
	)
	foot.add_child(btn_auto)

	var btn_save: Button = _make_btn("◆ 保存", 104, 44)
	btn_save.pressed.connect(func() -> void:
		GameState.save_game()
		_status_lbl.text = "✓ 已手动保存至本地存档！"
	)
	foot.add_child(btn_save)

	var btn_close: Button = _make_btn("关 闭", 104, 44)
	btn_close.pressed.connect(toggle_menu)
	foot.add_child(btn_close)

func _refresh_ui() -> void:
	var iron_cnt: int = GameState.get_item_count("star_iron")
	_gold_lbl.text = "星币：" + str(GameState.gold) + " G   ·   主材 星陨铁 ×" + str(iron_cnt)

	var pact_lv: int = GameState.dragon_pact_level
	var pact_txt: String = ("✦ 龙契 Lv." + str(pact_lv)) if pact_lv > 0 else "✦ 龙契未觉醒"
	_quest_lbl.text = pact_txt + "   |   " + GameState.get_scene_label()

	_party_panel.visible = (_active_tab == "party")
	_equip_panel.visible = (_active_tab == "equip")
	_bag_panel.visible = (_active_tab == "bag")
	_tab_party_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0) if _active_tab == "party" else Color(0.72, 0.74, 0.80, 0.85))
	_tab_equip_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0) if _active_tab == "equip" else Color(0.72, 0.74, 0.80, 0.85))
	_tab_bag_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0) if _active_tab == "bag" else Color(0.72, 0.74, 0.80, 0.85))

	if _active_tab == "party":
		_refresh_party_view()
	elif _active_tab == "equip":
		_refresh_equip_view()
	else:
		_refresh_bag_view()

func _slot_label(slot: String) -> String:
	if slot == "weapon":
		return "主手武器"
	if slot == "armor":
		return "护甲防具"
	return "星辉饰品"

func _format_equip_stats(meta: Dictionary) -> String:
	var parts: Array[String] = []
	var atk_v: int = int(meta.get("atk", 0))
	var hp_v: int = int(meta.get("hp", 0))
	var def_v: int = int(meta.get("def", 0))
	if atk_v > 0:
		parts.append("攻击 +" + str(atk_v))
	if hp_v > 0:
		parts.append("HP +" + str(hp_v))
	if def_v > 0:
		parts.append("防御 +" + str(def_v))
	return " · ".join(parts) if not parts.is_empty() else "无额外加成"

func _refresh_equip_view() -> void:
	if not GameState.party.has(_equip_hero_id) or not bool(GameState.party[_equip_hero_id]["recruited"]):
		_equip_hero_id = "ash"

	for c: Node in _equip_hero_bar.get_children():
		c.queue_free()
	for hid: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not GameState.party.has(hid) or not bool(GameState.party[hid]["recruited"]):
			continue
		var h: Dictionary = GameState.party[hid]
		var is_cur: bool = (hid == _equip_hero_id)
		var hb: Button = _make_btn(str(h["name"]) + " · " + str(h["role"]), 196, 42)
		hb.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56, 1.0) if is_cur else Color(0.76, 0.78, 0.84, 0.88))
		if is_cur:
			hb.add_theme_stylebox_override("normal", _make_style(Color(0.22, 0.17, 0.10, 0.98), Color(1.0, 0.86, 0.44, 1.0), 2))
		hb.pressed.connect(func() -> void:
			_equip_hero_id = hid
			_refresh_equip_view()
		)
		_equip_hero_bar.add_child(hb)

	var cur_h: Dictionary = GameState.party[_equip_hero_id]
	_equip_hero_pic.texture = _portraits.get(_equip_hero_id, null) as Texture2D
	_equip_hero_title.text = str(cur_h["name"]) + " · " + str(cur_h["role"]) + "  Lv." + str(cur_h["level"])
	_equip_hero_stats.text = "HP " + str(GameState.get_hero_max_hp(_equip_hero_id)) + "   ·   攻击 " + str(GameState.get_hero_atk(_equip_hero_id)) + "   ·   防御 " + str(GameState.get_hero_def(_equip_hero_id))

	for c: Node in _equip_slots_box.get_children():
		c.queue_free()
	for slot: String in ["weapon", "armor", "relic"]:
		var eid: String = GameState.get_hero_equipped_id(_equip_hero_id, slot)
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
		var is_sel: bool = (slot == _equip_slot)
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_style(
			Color(0.16, 0.14, 0.22, 0.96) if is_sel else Color(0.08, 0.08, 0.13, 0.90),
			Color(1.0, 0.88, 0.48, 1.0) if is_sel else Color(0.56, 0.46, 0.28, 0.72),
			2 if is_sel else 1
		))
		var click_b: Button = Button.new()
		click_b.flat = true
		click_b.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_b.pressed.connect(func() -> void:
			_equip_slot = slot
			_refresh_equip_view()
		)
		card.add_child(click_b)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var ic: TextureRect = TextureRect.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.custom_minimum_size = Vector2(52, 52)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = _load_icon(str(meta.get("icon", ""))) if not meta.is_empty() else null
		row.add_child(ic)

		var tv: VBoxContainer = VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tv)
		var wlv: int = int(cur_h.get("weapon_level", 0))
		var title_str: String = _slot_label(slot) + "：" + (str(meta.get("name", "未装备")) if not meta.is_empty() else "未装备")
		if slot == "weapon" and wlv > 0 and not meta.is_empty():
			title_str += " +" + str(wlv)
		var l1: Label = _make_lbl(title_str, 21, Color(1.0, 0.90, 0.56, 1.0) if not meta.is_empty() else Color(0.62, 0.64, 0.70, 0.80))
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l2: Label = _make_lbl(_format_equip_stats(meta) if not meta.is_empty() else "点击右侧军械库选择装备", 18, Color(0.76, 0.86, 0.96, 0.90))
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(l1)
		tv.add_child(l2)
		_equip_slots_box.add_child(card)

	var cost: int = GameState.get_forge_cost(_equip_hero_id)
	var cur_wlv: int = int(cur_h.get("weapon_level", 0))
	_equip_forge_btn.text = ("★ 熔炉强化武器 (" + str(cost) + "G)") if cur_wlv < 5 else "★ 武器已锻至巅峰"
	_equip_forge_btn.disabled = (cur_wlv >= 5 or GameState.gold < cost)

	_equip_list_title.text = "✦ 可选" + _slot_label(_equip_slot) + "（点击一键换装）"
	for c: Node in _equip_list_box.get_children():
		c.queue_free()
	var cur_eq_id: String = GameState.get_hero_equipped_id(_equip_hero_id, _equip_slot)
	for eid: String in GameState.owned_equipment:
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
		if meta.is_empty() or str(meta.get("slot", "")) != _equip_slot:
			continue
		var owner_id: String = GameState.get_equipment_owner(eid)
		var is_mine: bool = (eid == cur_eq_id)
		var r_col: Color = _rarity_color(str(meta.get("rarity", "common")))

		var item_card: PanelContainer = PanelContainer.new()
		item_card.add_theme_stylebox_override("panel", _make_style(
			Color(0.15, 0.14, 0.22, 0.96) if is_mine else Color(0.09, 0.09, 0.14, 0.90),
			Color(1.0, 0.90, 0.50, 1.0) if is_mine else r_col,
			2 if is_mine else 1
		))
		var irow: HBoxContainer = HBoxContainer.new()
		irow.add_theme_constant_override("separation", 12)
		item_card.add_child(irow)

		var iic: TextureRect = TextureRect.new()
		iic.custom_minimum_size = Vector2(54, 54)
		iic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		iic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		iic.texture = _load_icon(str(meta.get("icon", "")))
		irow.add_child(iic)

		var iv: VBoxContainer = VBoxContainer.new()
		iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		iv.alignment = BoxContainer.ALIGNMENT_CENTER
		irow.add_child(iv)
		var owner_tag: String = ""
		if is_mine:
			owner_tag = "  [当前已装备]"
		elif owner_id != "" and GameState.party.has(owner_id):
			owner_tag = "  [" + str(GameState.party[owner_id]["name"]) + "装备中]"
		iv.add_child(_make_lbl(str(meta.get("name", eid)) + owner_tag, 21, r_col))
		iv.add_child(_make_lbl(_format_equip_stats(meta), 18, Color(0.86, 0.90, 0.96, 0.92)))

		var act_btn: Button = _make_btn("卸下" if is_mine else "装备", 96, 42)
		act_btn.pressed.connect(func() -> void:
			if is_mine:
				_status_lbl.text = GameState.unequip_slot(_equip_hero_id, _equip_slot)
			else:
				_status_lbl.text = GameState.equip_item(_equip_hero_id, eid)
			_refresh_ui()
		)
		irow.add_child(act_btn)
		_equip_list_box.add_child(item_card)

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
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.custom_minimum_size = Vector2(260, 92)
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
	h.add_theme_constant_override("separation", 12)
	slot.add_child(h)

	var ic: TextureRect = TextureRect.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.custom_minimum_size = Vector2(64, 64)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = _load_icon(str(meta.get("icon", "")))
	h.add_child(ic)

	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)

	var nm: Label = _make_lbl(str(meta.get("name", item_id)), 24, r_col)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var qty: Label = _make_lbl("持有 ×" + str(cnt), 22, Color(0.92, 0.92, 0.94, 0.92) if cnt > 0 else Color(0.55, 0.56, 0.60, 0.72))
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
		_btn_use_item.text = "✦ 强化龙契 (×" + str(need) + ")"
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
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)

	var pic: TextureRect = TextureRect.new()
	pic.custom_minimum_size = Vector2(104, 104)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _portraits.get(id, null) as Texture2D
	row.add_child(pic)

	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)

	var wlv: int = int(h["weapon_level"])
	var w_tag: String = str(h["weapon_name"]) + ((" +" + str(wlv)) if wlv > 0 else "")
	var hp_val: int = GameState.get_hero_max_hp(id)
	var atk_val: int = GameState.get_hero_atk(id)
	var next_exp: int = int(h["level"]) * 120

	info.add_child(_make_lbl(str(h["name"]) + "  ·  " + str(h["role"]) + "   Lv." + str(h["level"]) + "  (EXP " + str(h["exp"]) + "/" + str(next_exp) + ")", 26, Color(1.0, 0.90, 0.56, 1.0)))
	info.add_child(_make_lbl("最大 HP " + str(hp_val) + "   ·   攻击力 " + str(atk_val) + "   ·   武器：" + w_tag + "   ·   饰品：" + str(h["relic_name"]), 23, Color(0.92, 0.90, 0.86, 0.96)))
	info.add_child(_make_lbl(str(h["skill_desc"]), 23, Color(0.72, 0.82, 0.96, 0.90)))

	# Baldo's Forge Upgrade Button
	var cost: int = GameState.get_forge_cost(id)
	var btn_forge: Button = _make_btn("★ 锻造强化 (" + str(cost) + "G)" if wlv < 5 else "★ 已锻至巅峰", 230, 54)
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
	s.set_corner_radius_all(8)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _make_btn(txt: String, min_w: int = 180, min_h: int = 48) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.84, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.44, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.48, 0.48, 0.52, 0.72))
	b.add_theme_font_size_override("font_size", 22)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st_n: StyleBoxFlat = _make_style(Color(0.11, 0.12, 0.18, 0.96), Color(0.76, 0.60, 0.30, 0.86), 2)
	var st_h: StyleBoxFlat = _make_style(Color(0.22, 0.17, 0.10, 0.98), Color(1.0, 0.84, 0.44, 1.0), 2)
	var st_d: StyleBoxFlat = _make_style(Color(0.08, 0.08, 0.11, 0.72), Color(0.32, 0.30, 0.28, 0.55), 1)
	for s: StyleBoxFlat in [st_n, st_h, st_d]:
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 6
		s.content_margin_bottom = 6
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	b.add_theme_stylebox_override("disabled", st_d)
	return b
