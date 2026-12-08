extends CanvasLayer

# Global HD-2D Party Roster, Blacksmith Forge & Save Overlay
# Press [Tab] or [I] anytime to open/close the Expedition Camp & Forge Menu.

var _root: Control
var _gold_lbl: Label
var _quest_lbl: Label
var _status_lbl: Label
var _cards_box: VBoxContainer
var _font: Font
var _portraits: Dictionary = {}
var _is_open: bool = false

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
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_TAB or ke.physical_keycode == KEY_I:
				toggle_menu()
				get_viewport().set_input_as_handled()
			elif _is_open and ke.physical_keycode == KEY_ESCAPE:
				toggle_menu()
				get_viewport().set_input_as_handled()

func toggle_menu() -> void:
	_is_open = not _is_open
	_root.visible = _is_open
	if _is_open:
		_refresh_ui()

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
	frame.offset_left = -560
	frame.offset_right = 560
	frame.offset_top = -385
	frame.offset_bottom = 385
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.05, 0.10, 0.96), Color(0.92, 0.74, 0.42, 0.90), 2))
	_root.add_child(frame)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 12)
	frame.add_child(main_v)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	main_v.add_child(header)
	var title: Label = _make_lbl("◆  碎 星 旅 团  ·  编 队 与 熔 炉 强 化", 26, Color(1.0, 0.88, 0.50, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_gold_lbl = _make_lbl("星币：240 G", 22, Color(1.0, 0.84, 0.36, 1.0))
	header.add_child(_gold_lbl)

	_quest_lbl = _make_lbl("", 16, Color(0.88, 0.86, 0.80, 0.94))
	main_v.add_child(_quest_lbl)

	# Scrollable Party Cards Container (supports 5+ heroes cleanly)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_cards_box)

	# Footer Actions (BGM Toggle / Save / Close)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 10)
	main_v.add_child(foot)

	_status_lbl = _make_lbl("提示：强化后的武器属性立即生效 · [F9] 可随时开关 BGM", 15, Color(0.76, 0.88, 1.0, 0.92))
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_status_lbl)

	var btn_bgm: Button = _make_btn("♪ 音乐开关 [F9]")
	btn_bgm.pressed.connect(func() -> void:
		var bgm: Node = get_node_or_null("/root/BgmManager")
		if bgm != null and bgm.has_method("toggle_mute"):
			var is_muted: bool = bool(bgm.call("toggle_mute"))
			var tname: String = str(bgm.call("get_current_track_label"))
			_status_lbl.text = ("♪ BGM 已静音" if is_muted else "♪ 正在播放：" + tname)
	)
	foot.add_child(btn_bgm)

	var btn_wild: Button = _make_btn("⚔ 前往野外探索 [F7]")
	btn_wild.pressed.connect(func() -> void:
		toggle_menu()
		get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
	)
	foot.add_child(btn_wild)

	var btn_auto: Button = _make_btn("✦ 自动存档：开")
	btn_auto.pressed.connect(func() -> void:
		GameState.autosave_enabled = not GameState.autosave_enabled
		btn_auto.text = "✦ 自动存档：开" if GameState.autosave_enabled else "✦ 自动存档：关"
		_status_lbl.text = "✦ 自动存档已开启（切图、检查点、战斗结算、锻造、每 60 秒自动保存）" if GameState.autosave_enabled else "✦ 已暂停自动存档（仍可随时手动保存）"
	)
	foot.add_child(btn_auto)

	var btn_save: Button = _make_btn("◆ 手动保存")
	btn_save.pressed.connect(func() -> void:
		GameState.save_game()
		_status_lbl.text = "✓ 已手动保存至本地存档！"
	)
	foot.add_child(btn_save)

	var btn_close: Button = _make_btn("关闭 [Tab]")
	btn_close.pressed.connect(toggle_menu)
	foot.add_child(btn_close)

func _refresh_ui() -> void:
	var mats: Dictionary = GameState.materials
	var pact_lv: int = GameState.dragon_pact_level
	var pact_txt: String = ("龙契 Lv." + str(pact_lv)) if pact_lv > 0 else "龙契未觉醒(野外挑战星龙解锁)"
	_gold_lbl.text = "星币：" + str(GameState.gold) + "G  ·  星陨铁×" + str(mats.get("star_iron", 0)) + "  龙鳞×" + str(mats.get("dragon_scale", 0)) + "  霜晶×" + str(mats.get("frost_core", 0))
	_quest_lbl.text = "当前主线：" + GameState.get_active_objective() + "\n🐉 龙契状态：" + pact_txt
	var bgm: Node = get_node_or_null("/root/BgmManager")
	var auto_str: String = ("  ·  上次自动存档：" + GameState.last_autosave_time) if GameState.last_autosave_time != "" else "  ·  自动存档已就绪"
	if bgm != null and bgm.has_method("get_current_track_label"):
		var tname: String = str(bgm.call("get_current_track_label"))
		_status_lbl.text = "♪ 配乐：" + tname + (" [静音]" if bool(bgm.get("muted")) else "") + auto_str

	for c: Node in _cards_box.get_children():
		c.queue_free()

	for id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not GameState.party.has(id):
			continue
		var h: Dictionary = GameState.party[id]
		if not bool(h["recruited"]):
			continue
		_cards_box.add_child(_build_hero_row(h))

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
	var btn_forge: Button = _make_btn("★ 锻造强化 (" + str(cost) + "G)" if wlv < 5 else "★ 已锻至巅峰")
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

func _make_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(180, 42)
	b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.80, 1.0))
	b.add_theme_font_size_override("font_size", 17)
	if _font != null:
		b.add_theme_font_override("font", _font)
	return b
