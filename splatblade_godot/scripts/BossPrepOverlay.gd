extends Control
class_name BossPrepOverlay

## Reusable pre-battle confirmation card at boss / encounter gates.
## Guarantees:
## - Default focus always lands on the safe "返回整备" option (never Enter Battle)
## - Key-release + debounce guard prevents held/repeated interact keys from triggering battle
## - Pre-battle save runs before launch; on write failure offers retry or explicit unsaved proceed
## - Esc, right-click, and touch back leave cleanly without spending supports or locking choices

signal battle_confirmed
signal prep_requested
signal closed

const Art := preload("res://scripts/ExpeditionArt.gd")
const STORY_FACE := preload("res://assets/fonts/pixel_story.tres")

const CARD_SIZE := Vector2(1140.0, 588.0)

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

var btn_prep: Button
var btn_cancel: Button
var btn_enter: Button
var btn_force_enter: Button

func _ready() -> void:
	name = "BossPrepOverlay"
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_card.size = CARD_SIZE
	_card.draw.connect(_draw_card)
	add_child(_card)

	_title_lbl = _make_label(Rect2(396, 56, 700, 56), 36, Art.IVORY, false)
	_sub_lbl = _make_label(Rect2(396, 114, 700, 34), 20, Art.GOLD, false)

	_hint_lbl = _make_label(Rect2(416, 174, 662, 110), 21, Art.IVORY, true)
	_party_lbl = _make_label(Rect2(400, 304, 694, 40), 19, Art.MINT, false)
	_support_lbl = _make_label(Rect2(400, 348, 694, 58), 20, Art.GOLD, true)
	_save_lbl = _make_label(Rect2(400, 412, 694, 34), 19, Art.MUTED, false)
	_error_lbl = _make_label(Rect2(400, 444, 694, 34), 19, Color("ff8a75"), false)
	_error_lbl.hide()

	btn_prep = _make_btn(Rect2(398, 492, 212, 64), "返回整备", false)
	btn_prep.name = "PrepButton"
	btn_prep.pressed.connect(_on_prep_pressed)

	btn_cancel = _make_btn(Rect2(624, 492, 212, 64), "继续探索", false)
	btn_cancel.name = "ExploreButton"
	btn_cancel.pressed.connect(_on_cancel_pressed)

	btn_enter = _make_btn(Rect2(852, 492, 242, 64), "进入战斗", true)
	btn_enter.name = "EnterBattleButton"
	btn_enter.pressed.connect(_on_enter_pressed)

	btn_force_enter = _make_btn(Rect2(624, 492, 212, 64), "不存档继续", false)
	btn_force_enter.name = "UnsavedProceedButton"
	btn_force_enter.hide()
	btn_force_enter.pressed.connect(_on_force_enter_pressed)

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
	btn.add_theme_font_size_override("font_size", 23)
	btn.add_theme_color_override("font_color", Art.INK if danger else Art.IVORY)
	btn.add_theme_color_override("font_hover_color", Art.INK if danger else Art.GOLD)
	btn.add_theme_color_override("font_pressed_color", Art.INK)
	btn.add_theme_color_override("font_focus_color", Art.INK if danger else Art.GOLD)
	btn.add_theme_stylebox_override("normal", _style(Color("f0b768") if danger else Color("122838eb"), Color("fff0c2") if danger else Color("c8aa79bb"), 2 if danger else 1))
	btn.add_theme_stylebox_override("hover", _style(Color("ffd98c") if danger else Color("1f3f54f5"), Color("fff6d2"), 2))
	btn.add_theme_stylebox_override("pressed", _style(Art.GOLD, Art.IVORY, 2))
	btn.add_theme_stylebox_override("focus", _style(Color("f5c578") if danger else Color("1a364bf0"), Color("fff4c2"), 2))
	_card.add_child(btn)
	return btn

func _style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.set_corner_radius_all(3)
	return st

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
	# Always default focus onto the SAFE "返回整备" option
	btn_prep.grab_focus()

func _refresh_party_and_save_status() -> void:
	var recruited := 0
	var total_power := 0
	var injured := 0
	for id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not bool(GameState.party.get(id, {}).get("recruited", false)):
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

func _on_prep_pressed() -> void:
	if not visible:
		return
	hide()
	prep_requested.emit()

func _on_cancel_pressed() -> void:
	if not visible:
		return
	hide()
	closed.emit()

func _on_enter_pressed() -> void:
	if not visible or not _armed:
		return
	var saved_ok := GameState.save_pre_battle_snapshot(_save_reason)
	if not saved_ok:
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
	hide()
	battle_confirmed.emit()

func _layout() -> void:
	var safe := Rect2(Vector2.ZERO, size)
	if MobileTouchOverlay.mobile_active:
		safe.position.x += MobileTouchOverlay._pad_left
		safe.size -= Vector2(MobileTouchOverlay._pad_left + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
	var k := minf(1.0, minf((safe.size.x - 48.0) / CARD_SIZE.x, (safe.size.y - 44.0) / CARD_SIZE.y))
	_card.scale = Vector2.ONE * maxf(0.1, k)
	_card.position = (safe.position + (safe.size - CARD_SIZE * k) * 0.5).round()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050c17cc"))

func _draw_card() -> void:
	Art.plate(_card, Rect2(Vector2.ZERO, CARD_SIZE), Color("0b1826fc"), _accent, 22.0)
	# Left boss silhouette / portrait frame
	var left_rect := Rect2(26, 26, 336, 536)
	Art.wash(_card, left_rect, Color("132234f2"), Color("07101bf8"), true)
	if _portrait_tex != null:
		var tw := float(_portrait_tex.get_width())
		var th := float(_portrait_tex.get_height())
		var sc := minf((left_rect.size.x - 24.0) / maxf(1.0, tw), (left_rect.size.y - 84.0) / maxf(1.0, th))
		var ds := Vector2(tw * sc, th * sc)
		var dp := Vector2(left_rect.position.x + (left_rect.size.x - ds.x) * 0.5, left_rect.end.y - ds.y - 16.0)
		_card.draw_texture_rect(_portrait_tex, Rect2(dp, ds), false)
	_card.draw_rect(left_rect, Color(_accent, 0.65), false, 1.5)
	# Danger tag pill top-left
	var pill := Rect2(44, 42, 162, 38)
	_card.draw_rect(pill, Color(_accent, 0.24), true)
	_card.draw_rect(pill, _accent, false, 1.5)
	Art.caption(_card, _danger_tag, pill, 20, _accent, HORIZONTAL_ALIGNMENT_CENTER)
	# Right mechanism tip box
	var tip_box := Rect2(396, 164, 698, 128)
	_card.draw_rect(tip_box, Color("112436e8"), true)
	_card.draw_rect(Rect2(396, 164, 4, 128), _accent, true)
	_card.draw_rect(tip_box, Color(Art.BRASS, 0.48), false, 1.0)
	Art.wash(_card, Rect2(396, 476, 698, 2), Art.BRASS, Color("be975b20"))
