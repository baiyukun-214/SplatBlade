extends Control
class_name CheckpointMenuOverlay

## Interactive Astral Checkpoint sanctuary overlay:
## - Restore full HP & SP + Save (shows actual HP/SP recovered and timestamp)
## - Save Only (independent manual save)
## - Adjust Party & Gear (opens PartyMenuOverlay)
## - Optional Relic Crafting (when at Shift Office / bench)

signal closed
signal open_party_requested

const Art := preload("res://scripts/ExpeditionArt.gd")
const STORY_FACE := preload("res://assets/fonts/pixel_story.tres")

const PANEL_SIZE := Vector2(820.0, 566.0)

var _panel := Control.new()
var _title_lbl: Label
var _status_lbl: Label
var _time_lbl: Label
var _cp_name := "星辉石碑"
var _show_craft := false
var _craft_relic_id := "rel_molten_ward"
var _fade: Tween

var btn_rest: Button
var btn_save: Button
var btn_gear: Button
var btn_craft_molten: Button
var btn_close: Button

func _ready() -> void:
	name = "CheckpointMenuOverlay"
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_panel.size = PANEL_SIZE
	_panel.draw.connect(_draw_panel)
	add_child(_panel)

	_title_lbl = _make_label(Rect2(108, 28, 640, 50), 36, Art.IVORY)
	_time_lbl = _make_label(Rect2(108, 80, 668, 36), 22, Art.GOLD)
	_status_lbl = _make_label(Rect2(60, 144, 700, 74), 24, Art.MINT, true)

	btn_rest = _make_btn(Rect2(48, 240, 352, 74), "回复全队并存档", true)
	btn_rest.name = "RestAndSave"
	btn_rest.pressed.connect(_on_rest_save)

	btn_save = _make_btn(Rect2(420, 240, 352, 74), "仅存档", false)
	btn_save.name = "SaveOnly"
	btn_save.pressed.connect(_on_save_only)

	btn_gear = _make_btn(Rect2(48, 332, 352, 74), "调整装备与强化", false)
	btn_gear.name = "AdjustGear"
	btn_gear.pressed.connect(_on_adjust_gear)

	btn_craft_molten = _make_btn(Rect2(420, 332, 352, 74), "锻造 · 熔核抗蚀护符", false)
	btn_craft_molten.name = "CraftMoltenWard"
	btn_craft_molten.pressed.connect(_on_craft_molten)

	btn_close = _make_btn(Rect2(256, 456, 308, 70), "离开石碑", false)
	btn_close.name = "LeaveCheckpoint"
	btn_close.pressed.connect(_close)

	resized.connect(_layout)
	_layout()
	GameState.register_exploration_modal(self)

func _make_label(rect: Rect2, px: int, color: Color, wrap: bool = false) -> Label:
	var lbl := Label.new()
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.add_theme_font_override("font", STORY_FACE if wrap else Art.FACE)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("line_spacing", 7 if wrap else 3)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	if wrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(lbl)
	return lbl

func _make_btn(rect: Rect2, caption: String, primary: bool) -> Button:
	var btn := Button.new()
	btn.position = rect.position
	btn.size = rect.size
	btn.text = caption
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", Art.FACE)
	btn.add_theme_font_size_override("font_size", 25)
	btn.add_theme_color_override("font_color", Art.INK if primary else Art.IVORY)
	btn.add_theme_color_override("font_hover_color", Art.INK if primary else Art.GOLD)
	btn.add_theme_color_override("font_pressed_color", Art.INK)
	btn.add_theme_color_override("font_focus_color", Art.INK if primary else Art.GOLD)
	btn.add_theme_color_override("font_disabled_color", Color("8f9ea4"))
	btn.add_theme_stylebox_override("normal", _style(Art.GOLD if primary else Color("122a3cf0"), Art.IVORY if primary else Color("d8b882cc"), 2))
	btn.add_theme_stylebox_override("hover", _style(Color("ffe2a4") if primary else Color("204157f5"), Color("fff6d2"), 2))
	btn.add_theme_stylebox_override("pressed", _style(Art.GOLD, Art.IVORY, 2))
	btn.add_theme_stylebox_override("disabled", _style(Color("111e29aa"), Color("6c7c8255"), 1))
	btn.add_theme_stylebox_override("focus", _style(Color("f5c578") if primary else Color("1a364bf0"), Color("fff4c2"), 2))
	_panel.add_child(btn)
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

func open(cp_name: String, allow_craft: bool = false, intro_note: String = "", craft_relic_id: String = "rel_molten_ward") -> void:
	_cp_name = cp_name
	_show_craft = allow_craft
	_craft_relic_id = craft_relic_id
	_title_lbl.text = cp_name
	_status_lbl.text = intro_note if not intro_note.is_empty() else "暖灯光亮起。这里没有敌人与机关伤害，可以安心休整、存档并整理配装。"
	_refresh_meta()
	show()
	_layout()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.14).from(0.0)
	btn_rest.grab_focus()

func _refresh_meta() -> void:
	var t_note := GameState.last_manual_save_time if not GameState.last_manual_save_time.is_empty() else (GameState.last_autosave_time if not GameState.last_autosave_time.is_empty() else "暂无本次记录")
	if _show_craft and _craft_relic_id == "rel_frost_ward":
		_time_lbl.text = "最新保存：%s   ·   霜晶核 ×%d   ·   星陨铁 ×%d" % [t_note, GameState.get_item_count("frost_core"), GameState.get_item_count("star_iron")]
	else:
		_time_lbl.text = "最新保存：%s   ·   星币 %d   ·   星陨铁 ×%d" % [t_note, GameState.gold, GameState.get_item_count("star_iron")]
	btn_craft_molten.visible = _show_craft
	if _show_craft:
		btn_gear.size.x = 352.0
		if _craft_relic_id == "rel_frost_ward":
			if "rel_frost_ward" in GameState.owned_equipment:
				btn_craft_molten.text = "霜晶御寒护符（已锻造）"
				btn_craft_molten.disabled = true
			else:
				var ok_frost := GameState.get_item_count("frost_core") >= 2 and GameState.get_item_count("star_iron") >= 2
				btn_craft_molten.text = "锻造霜晶护符（2核+2铁）"
				btn_craft_molten.disabled = not ok_frost
		else:
			if "rel_molten_ward" in GameState.owned_equipment:
				btn_craft_molten.text = "熔核抗蚀护符（已锻造）"
				btn_craft_molten.disabled = true
			else:
				var ok_mat := GameState.get_item_count("molten_core") >= 1 and GameState.get_item_count("star_iron") >= 2
				btn_craft_molten.text = "锻造熔核护符（1核+2铁）"
				btn_craft_molten.disabled = not ok_mat
	else:
		btn_gear.size.x = 724.0

func _on_rest_save() -> void:
	var res := GameState.restore_and_save_at_checkpoint(_cp_name)
	if bool(res.ok):
		var hp_g := int(res.hp_healed)
		var sp_g := int(res.sp_healed)
		var heal_desc := ("回复 HP +%d · SP +%d" % [hp_g, sp_g]) if (hp_g > 0 or sp_g > 0) else "全队状态本已满盈"
		_status_lbl.add_theme_color_override("font_color", Art.MINT)
		_status_lbl.text = "✦ %s · 已独立存档（%s），保留当前材料、捷径与已采矿点。" % [heal_desc, str(res.time)]
	else:
		_status_lbl.add_theme_color_override("font_color", Color("ff8a75"))
		_status_lbl.text = "⚠ 存档写入失败，旧存档仍完整保留。请检查磁盘后重试。"
	_refresh_meta()

func _on_save_only() -> void:
	var res := GameState.save_manual_checkpoint(_cp_name)
	if bool(res.ok):
		_status_lbl.add_theme_color_override("font_color", Art.MINT)
		_status_lbl.text = "✦ 已完成独立存档（%s），队伍位置、材料与机关进度已记录。" % str(res.time)
	else:
		_status_lbl.add_theme_color_override("font_color", Color("ff8a75"))
		_status_lbl.text = "⚠ 存档写入失败，旧存档仍完整保留。请重试。"
	_refresh_meta()

func _on_adjust_gear() -> void:
	hide()
	open_party_requested.emit()

func _on_craft_molten() -> void:
	var res := GameState.craft_ward_relic(_craft_relic_id)
	_status_lbl.add_theme_color_override("font_color", Art.GOLD if bool(res.ok) else Color("ff8a75"))
	_status_lbl.text = str(res.message)
	_refresh_meta()

func _close() -> void:
	if not visible:
		return
	hide()
	closed.emit()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			_close()
			return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()

func _layout() -> void:
	var safe := Rect2(Vector2.ZERO, size)
	var pad := Vector2(48.0, 44.0)
	var max_scale := 1.0
	if MobileTouchOverlay.mobile_active:
		safe.position.x += MobileTouchOverlay._pad_left
		safe.size -= Vector2(MobileTouchOverlay._pad_left + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
		pad = Vector2(18.0, 16.0)
		max_scale = 1.08
	var k := minf(max_scale, minf((safe.size.x - pad.x) / PANEL_SIZE.x, (safe.size.y - pad.y) / PANEL_SIZE.y))
	_panel.scale = Vector2.ONE * maxf(0.1, k)
	_panel.position = (safe.position + (safe.size - PANEL_SIZE * k) * 0.5).round()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050c17cc"))

func _draw_panel() -> void:
	Art.plate(_panel, Rect2(Vector2.ZERO, PANEL_SIZE), Color("0a1a28fc"), Art.GOLD, 22.0)
	Art.compass(_panel, Vector2(64, 70), 34.0, Art.BRASS)
	Art.star(_panel, Vector2(64, 70), 19.0, Art.GOLD)
	Art.wash(_panel, Rect2(44, 126, 732, 2), Art.BRASS, Color("be975b20"))
	var note_box := Rect2(48, 138, 724, 86)
	_panel.draw_rect(note_box, Color("102436f0"), true)
	_panel.draw_rect(Rect2(48, 138, 5, 86), Art.MINT, true)
	_panel.draw_rect(note_box, Color("c8a66e66"), false, 1.2)
	Art.wash(_panel, Rect2(44, 430, 732, 2), Art.BRASS, Color("be975b20"))
