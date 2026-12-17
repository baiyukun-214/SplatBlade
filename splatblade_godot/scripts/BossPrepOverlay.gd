extends Control
class_name BossPrepOverlay

## Reusable pre-battle confirmation card at boss / encounter gates.
## Guarantees:
## - Default focus always lands on the safe "返回整备" option (never Enter Battle)
## - Key-release + debounce guard prevents held/repeated interact keys from triggering battle
## - Pre-battle save runs before launch; on write failure offers retry or explicit unsaved proceed
## - Esc, right-click, and touch back leave cleanly without spending supports or locking choices

signal battle_confirmed
signal closed

const Art := preload("res://scripts/ExpeditionArt.gd")
const STORY_FACE := preload("res://assets/fonts/pixel_story.tres")

const CARD_SIZE := Vector2(1180.0, 612.0)

var _card := Control.new()
var _title_lbl: Label
var _sub_lbl: Label
var _hint_lbl: Label
var _party_lbl: Label
var _support_lbl: Label
var _save_lbl: Label
var _error_lbl: Label
var _portrait_tex: Texture2D
var _accent := Color("f08b53")
var _save_reason := "首领战前"
var _danger_tag := "首领遭遇"
var _enter_caption := "进入战斗"
var _save_failed := false
var _armed := false
var _open_guard_left := 0.0
var _require_key_release := false
var _fade: Tween
var _entry := ""
var _ranger_guest := false
var _routes: Array[Button] = []
const ROUTES := ["north", "south"]
const ENTRY_HELP := {
	"north": "北栈桥 · 巡逻已离开。艾什从高台出发，走一格就能升北笼。",
	"south": "南泵房 · 旧轨已露出。艾什从南侧出发，走两格就能升南笼。",
	"center": "中路入场 · 推车引开巡逻或开启水阀，可以从侧翼接近金盘。"
}

var btn_skills: Button
var btn_prep: Button
var btn_cancel: Button
var btn_enter: Button
var btn_force_enter: Button

func _ready() -> void:
	name = "BossPrepOverlay"
	hide()
	# The card already has a dedicated save line. Keep the mobile autosave
	# toast off the portrait when returning from the skill tree.
	visibility_changed.connect(func() -> void:
		if MobileTouchOverlay.mobile_active: GameState.route_save_notice(is_visible_in_tree())
	)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_card.size = CARD_SIZE
	_card.draw.connect(_draw_card)
	add_child(_card)

	_title_lbl = _make_label(Rect2(400, 44, 740, 58), 38, Art.IVORY, false)
	_sub_lbl = _make_label(Rect2(400, 104, 740, 38), 23, Art.GOLD, false)

	_hint_lbl = _make_label(Rect2(422, 168, 696, 118), 24, Art.IVORY, true)
	_party_lbl = _make_label(Rect2(416, 308, 708, 42), 22, Art.MINT, false)
	_support_lbl = _make_label(Rect2(416, 354, 708, 60), 23, Art.GOLD, true)
	_save_lbl = _make_label(Rect2(402, 424, 738, 34), 21, Color("d4e5ee"), false)
	_error_lbl = _make_label(Rect2(402, 456, 738, 34), 21, Color("ff9782"), false)
	_error_lbl.hide()

	btn_prep = _make_btn(Rect2(400, 498, 144, 88), "装备", false)
	btn_prep.name = "PrepButton"
	btn_prep.pressed.connect(_edit_loadout.bind("equip"))

	btn_skills = _make_btn(Rect2(556, 498, 152, 88), "战技树", false)
	btn_skills.name = "SkillTreeButton"
	btn_skills.pressed.connect(_edit_loadout.bind("skills"))

	btn_cancel = _make_btn(Rect2(720, 498, 166, 88), "继续探索", false)
	btn_cancel.name = "ExploreButton"
	btn_cancel.pressed.connect(_on_cancel_pressed)

	btn_enter = _make_btn(Rect2(898, 498, 242, 88), "进入战斗", true)
	btn_enter.name = "EnterBattleButton"
	btn_enter.pressed.connect(_on_enter_pressed)

	btn_force_enter = _make_btn(Rect2(720, 498, 166, 88), "不存档继续", false)
	btn_force_enter.name = "UnsavedProceedButton"
	btn_force_enter.hide()
	btn_force_enter.pressed.connect(_on_force_enter_pressed)

	for i in 2:
		var choice := _make_btn(Rect2(40, 382 + 100*i, 316, 90), "", false)
		choice.name = "Approach_" + ROUTES[i]
		choice.pressed.connect(_choose_route.bind(ROUTES[i]))
		choice.hide()
		_routes.append(choice)
	resized.connect(_layout)
	_layout()
	GameState.register_exploration_modal(self)

func _make_label(rect: Rect2, px: int, color: Color, wrap: bool) -> Label:
	var lbl := Label.new()
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.add_theme_font_override("font", STORY_FACE if wrap else Art.FACE)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("line_spacing", 8 if wrap else 3)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP if wrap else VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	if wrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(lbl)
	return lbl

func _make_btn(rect: Rect2, caption: String, danger: bool) -> Button:
	var btn := Button.new()
	btn.position = rect.position
	btn.size = rect.size
	btn.text = caption
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", Art.FACE)
	btn.add_theme_font_size_override("font_size", 26)
	btn.add_theme_color_override("font_color", Art.INK if danger else Art.IVORY)
	btn.add_theme_color_override("font_hover_color", Art.INK if danger else Art.GOLD)
	btn.add_theme_color_override("font_pressed_color", Art.INK)
	btn.add_theme_color_override("font_focus_color", Art.INK if danger else Art.GOLD)
	btn.add_theme_stylebox_override("normal", _style(Color("f0bd6e") if danger else Color("122a3cf0"), Color("fff2c8") if danger else Color("d8b882cc"), 2))
	btn.add_theme_stylebox_override("hover", _style(Color("ffe098") if danger else Color("1f4258f6"), Color("fff6d2"), 2))
	btn.add_theme_stylebox_override("pressed", _style(Art.GOLD, Art.IVORY, 2))
	btn.add_theme_stylebox_override("focus", _style(Color("f5c578") if danger else Color("1a364bf0"), Color("fff4c2"), 2))
	_card.add_child(btn)
	return btn

func _style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.border_width_bottom = bw + 1
	st.set_corner_radius_all(7)
	st.shadow_color = Color("02081082")
	st.shadow_size = 4
	st.shadow_offset = Vector2(0, 2)
	return st

func _choose_route(route: String) -> void:
	_entry = route
	_support_lbl.text = ENTRY_HELP[route]
	var available := GameState.rescue_entries()
	var st := GameState.depths_state
	if route == "north" and st.lights_cut:
		_support_lbl.text = "北栈桥 · 巡照灯已熄。艾什从高台出发，走一格就能升北笼。"
	if st.fitter_safe:
		_support_lbl.text = "南侧便桥已架好 · 艾什从桥头出发，一格升南笼。" if route == "south" else "艾什走一格升北笼。维修工架起便桥，巴尔多走一格升南笼。"
	for i in 2:
		var button := _routes[i]
		var path: String = ROUTES[i]
		var label := "北栈桥" if i == 0 else "南泵房"
		button.visible = true
		button.disabled = not available.has(path)
		if button.disabled:
			button.text = "推车或断灯" if i == 0 else "南路需排水"
		else:
			button.text = ("已选  " if route == path else "改走  ") + label
		var active := path == route
		button.add_theme_color_override("font_color", Art.GOLD if active else Art.IVORY)
		button.add_theme_color_override("font_disabled_color", Color("abbaC8"))
		button.add_theme_stylebox_override("normal", _style(Color("533b21") if active else Color("14283b"), Art.GOLD if active else Color("668399"), 2))

func open(config: Dictionary) -> void:
	_title_lbl.text = str(config.get("title", "前方高危遭遇"))
	_sub_lbl.text = str(config.get("subtitle", "战前整备与确认"))
	_hint_lbl.text = str(config.get("hint", "请检查队伍装备与回复状态后再推进。"))
	_support_lbl.text = str(config.get("support", "当前无额外机关支援"))
	_danger_tag = str(config.get("tag", "首领遭遇"))
	_enter_caption = str(config.get("enter_label", "进入战斗"))
	_save_reason = str(config.get("save_reason", _title_lbl.text + "前"))
	_accent = config.get("accent", Color("f08b53"))
	var p_path := str(config.get("portrait", ""))
	_portrait_tex = load(p_path) as Texture2D if (p_path != "" and ResourceLoader.exists(p_path)) else null

	_ranger_guest = config.get("ranger",false)
	_entry = ""
	for button in _routes:
		button.hide()
	if config.get("rescue", false):
		_choose_route(GameState.rescue_entry())
	_refresh_party_and_save_status()
	_save_failed = false
	_error_lbl.hide()
	btn_cancel.show()
	btn_force_enter.hide()
	btn_enter.text = _enter_caption

	# Key-release & debounce protection against accidental battle start
	_armed = false
	_open_guard_left = 0.22
	_require_key_release = Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER)

	show()
	_card.queue_redraw()
	_layout()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.16).from(0.0)
	# Always default focus onto the SAFE "装备" option
	btn_prep.grab_focus()

func _refresh_party_and_save_status() -> void:
	var recruited := 0
	var total_power := 0
	var injured := 0
	for id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not _entry.is_empty():
			if id == "luna":
				continue
		elif not (_ranger_guest and id=="luna") and not bool(GameState.party.get(id, {}).get("recruited", false)):
			continue
		recruited += 1
		total_power += GameState.get_hero_power(id)
		var max_hp := GameState.get_hero_max_hp(id)
		if int(GameState.party[id].get("cur_hp", max_hp)) < max_hp:
			injured += 1
	var hp_note := "全队满状态" if injured == 0 else ("⚠ %d 人未满血，可先在石碑回复" % injured)
	_party_lbl.text = "出战 %d 人  ·  战力 %d  ·  %s" % [recruited, total_power, hp_note]
	var t_note := GameState.last_autosave_time if not GameState.last_autosave_time.is_empty() else (GameState.last_manual_save_time if not GameState.last_manual_save_time.is_empty() else "尚未记录")
	_save_lbl.text = "最近存档：%s   ·   确认入场前将自动保存当前配装与选择" % t_note

func is_armed() -> bool:
	return _armed

func _process(delta: float) -> void:
	if not visible:
		return
	if _open_guard_left > 0.0:
		_open_guard_left = maxf(0.0, _open_guard_left - delta)
	if _require_key_release:
		var still_held := Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER)
		if not still_held:
			_require_key_release = false
	if _open_guard_left <= 0.0 and not _require_key_release:
		_armed = true

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			_on_cancel_pressed()
			return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_on_cancel_pressed()
				return
			# Block Enter/Space/F from firing EnterBattle while guard is active
			if not _armed and ke.physical_keycode in [KEY_F, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
				return

func _edit_loadout(tab: String) -> void:
	if not visible:
		return
	hide()
	PartyMenuOverlay.open_from_prep(tab)
	await PartyMenuOverlay.menu_closed
	_refresh_party_and_save_status()
	_armed = false
	_open_guard_left = 0.22
	show()
	_layout()
	(btn_skills if tab == "skills" else btn_prep).grab_focus()

func _on_cancel_pressed() -> void:
	if not visible:
		return
	hide()
	closed.emit()

func _on_enter_pressed() -> void:
	if not visible or not _armed:
		return
	var previous := str(GameState.depths_state.get("rescue_entry", ""))
	if not _entry.is_empty():
		GameState.depths_state.rescue_entry = _entry
	var saved_ok := GameState.save_pre_battle_snapshot(_save_reason)
	if not saved_ok:
		if not _entry.is_empty():
			GameState.depths_state.rescue_entry = previous
		_save_failed = true
		_error_lbl.text = "⚠ 战前存档写入失败（旧档已保留）。可重试存档，或明确选择不存档继续。"
		_error_lbl.show()
		btn_enter.text = "重试存档入场"
		btn_cancel.hide()
		btn_force_enter.show()
		btn_prep.grab_focus()
		return
	hide()
	battle_confirmed.emit()

func _on_force_enter_pressed() -> void:
	if not visible or not _armed or not _save_failed:
		return
	if not _entry.is_empty():
		GameState.depths_state.rescue_entry = _entry
	hide()
	battle_confirmed.emit()

func _layout() -> void:
	var safe := Rect2(Vector2.ZERO, size)
	var pad := Vector2(48.0, 44.0)
	var max_scale := 1.0
	if MobileTouchOverlay.mobile_active:
		safe.position.x += MobileTouchOverlay._pad_left
		safe.size -= Vector2(MobileTouchOverlay._pad_left + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
		pad = Vector2(18.0, 16.0)
		max_scale = 1.08
	var k := minf(max_scale, minf((safe.size.x - pad.x) / CARD_SIZE.x, (safe.size.y - pad.y) / CARD_SIZE.y))
	_card.scale = Vector2.ONE * maxf(0.1, k)
	_card.position = (safe.position + (safe.size - CARD_SIZE * k) * 0.5).round()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050c17d4"))

func _draw_card() -> void:
	Art.plate(_card, Rect2(Vector2.ZERO, CARD_SIZE), Color("0a1826fc"), _accent, 22.0)
	# Left boss silhouette / portrait frame
	var left_rect := Rect2(26, 26, 344, 560)
	Art.wash(_card, left_rect, Color("14263af4"), Color("07101bf8"), true)
	if _portrait_tex != null:
		var tw := float(_portrait_tex.get_width())
		var th := float(_portrait_tex.get_height())
		var art_bottom := left_rect.end.y if _entry.is_empty() else 382.0
		var sc := minf((left_rect.size.x - 24.0) / maxf(1.0, tw), (art_bottom - 108.0) / maxf(1.0, th))
		var ds := Vector2(tw * sc, th * sc)
		var dp := Vector2(left_rect.position.x + (left_rect.size.x - ds.x) * 0.5, art_bottom - ds.y - 16.0)
		_card.draw_texture_rect(_portrait_tex, Rect2(dp, ds), false)
	_card.draw_rect(left_rect, Color(_accent, 0.78), false, 2.0)
	_card.draw_rect(left_rect.grow(-5.0), Color(_accent, 0.28), false, 1.0)
	# Danger tag pill top-left
	var pill := Rect2(44, 42, 174, 42)
	_card.draw_rect(pill, Color(_accent, 0.28), true)
	_card.draw_rect(pill, _accent, false, 1.8)
	Art.caption(_card, _danger_tag, pill, 22, _accent, HORIZONTAL_ALIGNMENT_CENTER)
	# Right mechanism tip box
	var tip_box := Rect2(400, 156, 740, 138)
	_card.draw_rect(tip_box, Color("112537f0"), true)
	_card.draw_rect(Rect2(400, 156, 5, 138), _accent, true)
	_card.draw_rect(tip_box, Color(Art.BRASS, 0.58), false, 1.2)
	# Party & support card
	var stat_box := Rect2(400, 304, 740, 114)
	_card.draw_rect(stat_box, Color("0e2131ea"), true)
	_card.draw_rect(stat_box, Color("c8a66e60"), false, 1.0)
	Art.wash(_card, Rect2(400, 492, 740, 2), Art.BRASS, Color("be975b20"))
