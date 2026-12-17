extends CanvasLayer

signal menu_closed

# One continuous expedition folio. Layout coordinates live in a 1600 × 900
# reference frame. The backdrop fills the viewport, even on an ultrawide display.
const TouchPages := preload("res://scripts/PartyTouchPages.gd")
const Focus := preload("res://scripts/CombatFocus.gd")
const Journal := preload("res://scripts/PartyJournal.gd")
const PAGE_SIZE := Vector2(1600, 900)
const GOLD := Color("f2cf8d")
const IVORY := Color("fff5e0")
const MIST := Color("dceaf0")
const INK := Color("091722")
const LINE := Color("c8a97478")
const JADE := Color("8be8cc")
const CORAL := Color("ffa089")
const CARD_BG := Color("0b1c2ae8")
const CARD_HI := Color("132a3cf2")
const CARD_BORDER := Color("c6a46c88")
const TABS := {"equip": "装备", "skills": "战技", "party": "旅团", "bag": "背包"}
const CATEGORIES := {"all": "全部", "material": "素材", "consumable": "补给", "key": "珍品"}
const SLOTS := ["weapon", "armor", "relic"]
const STATS := {"hp":"生命", "atk":"攻击", "def":"防御", "spd":"速度", "crit":"暴击"}
const PER_PAGE := 4

class FolioFrame extends Control:
	var frame_rect := Rect2(34, 8, 1532, 882)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _oct(r: Rect2, k: float) -> PackedVector2Array:
		var p := r.position
		var q := r.end
		return PackedVector2Array([
			p + Vector2(k, 0), Vector2(q.x - k, p.y), Vector2(q.x, p.y + k),
			q - Vector2(0, k), q - Vector2(k, 0), Vector2(p.x + k, q.y),
			Vector2(p.x, q.y - k), p + Vector2(0, k), p + Vector2(k, 0)
		])

	func _star4(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r * 0.28, -r * 0.28),
			c + Vector2(r, 0), c + Vector2(r * 0.28, r * 0.28),
			c + Vector2(0, r), c + Vector2(-r * 0.28, r * 0.28),
			c + Vector2(-r, 0), c + Vector2(-r * 0.28, -r * 0.28)
		])
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var r := frame_rect
		# Outer soft shadow & deep velvet ledger plate
		draw_colored_polygon(_oct(r.grow(5.0), 22.0), Color("020810a8"))
		draw_colored_polygon(_oct(r, 18.0), Color("081521f4"))
		# Top header banner plate
		var hdr := Rect2(r.position.x + 12.0, r.position.y + 8.0, r.size.x - 24.0, 82.0)
		draw_rect(hdr, Color("0f2334eb"), true)
		draw_line(Vector2(hdr.position.x + 14.0, hdr.end.y), Vector2(hdr.end.x - 14.0, hdr.end.y), Color("d8b778aa"), 2.0, true)
		draw_line(Vector2(hdr.position.x + 48.0, hdr.end.y + 4.0), Vector2(hdr.end.x - 48.0, hdr.end.y + 4.0), Color("c8a66e44"), 1.0, true)
		# Bottom status tray
		var ftr := Rect2(r.position.x + 12.0, 826.0, r.size.x - 24.0, 52.0)
		draw_rect(ftr, Color("06111be0"), true)
		draw_line(Vector2(ftr.position.x + 14.0, ftr.position.y), Vector2(ftr.end.x - 14.0, ftr.position.y), Color("c8a66e77"), 1.4, true)
		# Ornate double beveled gold border
		draw_polyline(_oct(r, 18.0), Color("dfb976cc"), 2.2, true)
		draw_polyline(_oct(r.grow(-6.0), 14.0), Color("c8a46b48"), 1.1, true)
		# Top & bottom sheen highlights
		draw_line(Vector2(r.position.x + 160.0, r.position.y + 1.0), Vector2(r.end.x - 160.0, r.position.y + 1.0), Color("fff0c866"), 1.5, true)
		draw_line(Vector2(r.position.x + 220.0, r.end.y - 1.0), Vector2(r.end.x - 220.0, r.end.y - 1.0), Color("f0ce8c40"), 1.2, true)
		# Corner gold four-point stars
		for pt: Vector2 in [
			Vector2(r.position.x + 22.0, r.position.y + 22.0),
			Vector2(r.end.x - 22.0, r.position.y + 22.0),
			Vector2(r.position.x + 22.0, r.end.y - 22.0),
			Vector2(r.end.x - 22.0, r.end.y - 22.0),
		]:
			_star4(pt, 7.5, Color("f6d998d8"))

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
var _show_forms := false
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
var _portrait_pixel_shader: Shader = preload("res://shaders/hd2d_ui_portrait_pixel.gdshader")
var _portrait_mat_large: ShaderMaterial
var _portrait_mat_small: ShaderMaterial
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
	_root.resized.connect(_resize_folio)

func _resize_folio() -> void:
	_fit_page()
	if _is_open and _touch:
		_refresh_ui()

func _show_notice(message: String) -> void:
	_notice = message
	if not is_instance_valid(_masthead): return
	var caption := "碎星远征" if message.is_empty() else message
	if _touch and message.begins_with("已存档   ·   "):
		var width := _masthead.get_theme_font("font").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
		if width > _masthead.size.x-4.:
			caption = message.trim_prefix("已存档   ·   ")+"已保存"
	_masthead.text = caption
	_masthead.add_theme_font_size_override("font_size", 35 if message.is_empty() else 22)

func _fit_page() -> void:
	if _page == null:
		return
	var available := _root.size
	var origin := Vector2.ZERO
	if _touch:
		origin.x = MobileTouchOverlay._pad_left
		available -= Vector2(origin.x + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
		var ratio_m := maxf(0.01, minf(available.x / 1120., available.y / 690.))
		_page.scale = Vector2.ONE * ratio_m
		_page.size = Vector2(clampf(floorf(available.x / ratio_m), 1120., 1640.), 690.)
		_page.position = (origin + (available - _page.size * ratio_m) * 0.5).round()
		return
	_page.size = PAGE_SIZE
	var ratio := maxf(0.01, minf(available.x / PAGE_SIZE.x, available.y / PAGE_SIZE.y))
	_page.scale = Vector2.ONE * ratio
	_page.position = ((available - PAGE_SIZE * ratio) * 0.5).round()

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

func _text(parent: Control, value: String, rect: Rect2, px := 24, tint := IVORY, alignment := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", _story_font if (wrap and px <= 28) else _font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color("030a12cc"))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_constant_override("line_spacing", 7 if wrap else 3)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(parent, label, rect)
	return label

func _card(parent: Control, rect: Rect2, fill := CARD_BG, border := CARD_BORDER, accent_edge := Color.TRANSPARENT, corner := 8) -> Panel:
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.border_color = border
	st.set_border_width_all(1)
	st.border_width_top = 2
	st.set_corner_radius_all(corner)
	st.shadow_color = Color("02081078")
	st.shadow_size = 5
	st.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", st)
	_place(parent, p, rect)
	_gradient(p, Rect2(2, 2, maxf(1.0, rect.size.x - 4.0), minf(34.0, rect.size.y * 0.35)), Color("9fd6e614"), Color("9fd6e600"), true)
	if accent_edge.a > 0.01:
		_line(p, 0, corner, 4, maxf(2.0, rect.size.y - corner * 2.0), accent_edge)
	return p

func _pill(parent: Control, caption: String, rect: Rect2, bg: Color, border: Color, fg := IVORY, px := 20) -> Label:
	var box := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(int(minf(rect.size.y * 0.45, 14.0)))
	box.add_theme_stylebox_override("panel", st)
	_place(parent, box, rect)
	return _text(box, caption, Rect2(Vector2.ZERO, rect.size), px, fg, HORIZONTAL_ALIGNMENT_CENTER)

func _bar(parent: Control, rect: Rect2, ratio: float, fill_col: Color) -> void:
	var track := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("07121cf2")
	st.border_color = Color("c8a46c88")
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	track.add_theme_stylebox_override("panel", st)
	_place(parent, track, rect)
	var fw := maxf(0.0, (rect.size.x - 4.0) * clampf(ratio, 0.0, 1.0))
	if fw >= 3.0:
		var fill := Panel.new()
		var fst := StyleBoxFlat.new()
		fst.bg_color = fill_col
		fst.set_corner_radius_all(3)
		fill.add_theme_stylebox_override("panel", fst)
		_place(track, fill, Rect2(2, 2, fw, rect.size.y - 4.0))
		fill.add_child(GlossBarOverlay.new())

func _style(fill: Color, border: Color, width := 1, corner := 7, shadow := true) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = fill
	panel.border_color = border
	panel.set_border_width_all(width)
	panel.border_width_bottom = width + 1
	panel.set_corner_radius_all(corner)
	if shadow:
		panel.shadow_color = Color("02081082")
		panel.shadow_size = 4
		panel.shadow_offset = Vector2(0, 2)
	return panel

func _button(parent: Control, id: String, title: String, rect: Rect2, action: Callable, kind := "row", px := 24) -> Button:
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
	b.add_theme_color_override("font_disabled_color", Color("95a8ae"))
	b.add_theme_stylebox_override("hover", _style(Color("ffe2a6") if kind == "primary" else Color("1d3c50f5"), GOLD, 2))
	b.add_theme_stylebox_override("pressed", _style(GOLD, IVORY, 2, 7, false))
	b.add_theme_stylebox_override("disabled", _style(Color("0e1b26aa"), Color("6c808655"), 1, 7, false))
	b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("fff3c4"), 2, 7, false))
	_skin(b, kind)
	_place(parent, b, rect)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(action)
	return b

func _skin(b: Button, kind: String) -> void:
	match kind:
		"primary": b.add_theme_stylebox_override("normal", _style(Color("f0c778"), Color("fff2ca"), 2))
		"plain": b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		"tab": b.add_theme_stylebox_override("normal", _style(Color("0c2030c8"), Color("8ca5ae58"), 1, 8, false))
		"tab_active": b.add_theme_stylebox_override("normal", _style(Color("3f3321f2"), GOLD, 2, 8))
		"selected": b.add_theme_stylebox_override("normal", _style(Color("453723f2"), GOLD, 2))
		"action": b.add_theme_stylebox_override("normal", _style(Color("122c3ee8"), Color("d7b884cc"), 2))
		_: b.add_theme_stylebox_override("normal", _style(Color("0e2332e4"), Color("7f9ea880"), 1))

func _dial(parent: Control, center: Vector2, diameter: float, tint: Color) -> void:
	var extent := Vector2.ONE * diameter
	_gradient(parent, Rect2(center - extent * 0.71, extent * 1.42), Color(tint, 0.32), Color(tint, 0.0), false, true)
	var dial := _place(parent, Astrolabe.new(GOLD), Rect2(center - extent * 0.5, extent))
	dial.pivot_offset = extent * 0.5
	dial.create_tween().set_loops().tween_property(dial, "rotation", TAU, 130.0).from(0.0)

func _portrait(hid: String) -> Texture2D:
	return _load_icon("res://assets/portraits/portrait_" + hid + ".png")

func _portrait_material(large: bool) -> ShaderMaterial:
	if large:
		if _portrait_mat_large == null:
			_portrait_mat_large = ShaderMaterial.new()
			_portrait_mat_large.shader = _portrait_pixel_shader
			_portrait_mat_large.set_shader_parameter("pixel_resolution", 104.0)
			_portrait_mat_large.set_shader_parameter("color_levels", 22.0)
			_portrait_mat_large.set_shader_parameter("dither_strength", 0.024)
		return _portrait_mat_large
	if _portrait_mat_small == null:
		_portrait_mat_small = ShaderMaterial.new()
		_portrait_mat_small.shader = _portrait_pixel_shader
		_portrait_mat_small.set_shader_parameter("pixel_resolution", 54.0)
		_portrait_mat_small.set_shader_parameter("color_levels", 24.0)
		_portrait_mat_small.set_shader_parameter("dither_strength", 0.018)
	return _portrait_mat_small

func _portrait_image(parent: Control, tex: Texture2D, rect: Rect2, large := true) -> TextureRect:
	var img := _image(parent, tex, rect)
	img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	img.material = _portrait_material(large)
	return img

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
		if GameState.party.has(hid) and (bool(GameState.party[hid]["recruited"]) or (_active_tab=="skills" and preload("res://scripts/SkillPaths.gd").can_prepare(hid))):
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
	_show_tab(tab_name)

# The encounter keeps control of the hero while its card is hidden.
func open_from_prep(tab_name: String) -> void:
	if tab_name in ["skills", "equip"] and not _is_open:
		_show_tab(tab_name)

func _show_tab(tab_name: String) -> void:
	_touch = _touch_layout()
	if _page == null:
		_build_ui()
	_fit_page()
	var entering := not _is_open
	if entering or _active_tab != tab_name:
		_show_forms = false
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
	menu_closed.emit()

func _refresh_ui(message := "", focus_name := "") -> void:
	_clear(_page)
	_hovered_equip_id = ""
	var heroes := _get_recruited_ids()
	if _equip_hero_id not in heroes and not heroes.is_empty():
		_equip_hero_id = heroes[0]
	if _touch:
		TouchPages.new(self).render(heroes, message)
		return
	_place(_page, FolioFrame.new(), Rect2(Vector2.ZERO, PAGE_SIZE))
	_place(_page, CrestEmblemIcon.new(), Rect2(58, 25, 50, 50))
	_masthead = _text(_page, "", Rect2(118, 14, 288, 74), 35, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_show_notice(_notice)
	var x := 416
	for id: String in TABS:
		var chosen := id == _active_tab
		var b := _button(_page, "Tab_" + id, TABS[id], Rect2(x, 18, 158, 66), open_tab.bind(id), "tab_active" if chosen else "tab", 29)
		if chosen:
			b.add_theme_color_override("font_color", GOLD)
			_gradient(b, Rect2(2, 2, 154, 62), Color("ffcf7506"), Color("ffcf7528"), true)
			_line(b, 18, 61, 122, 3, GOLD)
		x += 168
	# Resource pill tray
	_pill(_page, "%d 星币" % GameState.gold, Rect2(1096, 23, 184, 54), Color("0a1926ec"), Color("d8b77899"), GOLD, 24)
	var iron_tray := Panel.new()
	var ist := StyleBoxFlat.new()
	ist.bg_color = Color("0a1926ec")
	ist.border_color = Color("89b8cc88")
	ist.set_border_width_all(1)
	ist.set_corner_radius_all(14)
	iron_tray.add_theme_stylebox_override("panel", ist)
	_place(_page, iron_tray, Rect2(1290, 23, 122, 54))
	_image(iron_tray, _load_bag_item_icon(GameState.ITEM_CATALOG.star_iron), Rect2(12, 9, 36, 36))
	_text(iron_tray, "×%d" % GameState.get_item_count("star_iron"), Rect2(52, 0, 62, 54), 24, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_button(_page, "Close", "返回", Rect2(1424, 21, 120, 58), toggle_menu, "action", 25)
	_status_lbl = _text(_page, message, Rect2(80, 830, 1440 if _touch else 930, 46), 21, JADE)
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
		_text(_page, hint + "   Esc 返回", Rect2(980, 830, 544, 46), 21, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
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
	_card(_page, Rect2(50, 110, 472, 706), CARD_BG, CARD_BORDER, Color.TRANSPARENT, 10)
	var x := 286 - heroes.size() * 42
	for hid: String in heroes:
		var sel: bool = (hid == _equip_hero_id)
		var b := _button(_page, "Hero_" + hid, "", Rect2(x, 126, 74, 74), _select_hero.bind(hid), "selected" if sel else "row")
		_portrait_image(b, _portrait(hid), Rect2(4, 3, 66, 68), false)
		if sel:
			_place(b, CrownBadge.new(), Rect2(24, -10, 26, 14))
		x += 84
	_dial(_page, Vector2(286, 412), 420, accent)
	_portrait_image(_page, _portrait(_equip_hero_id), Rect2(76, 206, 420, 420), true)
	_gradient(_page, Rect2(64, 504, 444, 134), Color("0a1a2800"), Color("0a1a28f6"), true)
	_card(_page, Rect2(64, 626, 444, 176), Color("0d2030ea"), Color(accent, 0.72), accent, 9)
	_text(_page, h.name, Rect2(82, 634, 240, 56), 42, IVORY)
	_pill(_page, "Lv. %d" % h.level, Rect2(374, 642, 116, 40), Color("3c2f1ce8"), GOLD, GOLD, 23)
	_text(_page, h.role, Rect2(82, 692, 196, 36), 24, accent)
	var goal := int(h.level) * 120
	_text(_page, "经验 %d/%d" % [h.exp, goal], Rect2(276, 692, 214, 36), 22, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(_page, Rect2(82, 736, 408, 12), float(h.exp) / float(goal), accent)
	_text(_page, _pact_label(), Rect2(82, 758, 408, 34), 21, GOLD)

func _pact_label() -> String:
	return "龙契   Lv. %d" % GameState.dragon_pact_level if GameState.dragon_pact_level > 0 else "龙契尚未觉醒"

func _toggle_forms() -> void:
	_show_forms = not _show_forms
	_refresh_ui()

func _switch_path(id: String, specialize := false) -> void:
	if preload("res://scripts/SkillPaths.gd").select(_equip_hero_id,id,specialize):
		_refresh_ui()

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
	var b := _button(parent, "Forge_" + hid, "强化已满级" if capped else "强化  %d星币" % cost, rect, _forge.bind(hid, false), "action", 22)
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
	# Left roster ledger card
	_card(_page, Rect2(50, 110, 326, 706), CARD_BG, CARD_BORDER, Color.TRANSPARENT, 10)
	_text(_page, "同行者", Rect2(68, 120, 156, 52), 30, IVORY)
	_pill(_page, "共 %d 人" % heroes.size(), Rect2(252, 127, 108, 38), Color("163042e8"), Color("c8a66e88"), GOLD, 21)
	_line(_page, 66, 178, 294, 1.5, LINE)
	for i in heroes.size():
		var id := heroes[i]
		var chosen := id == hid
		var tint := _hero_accent(id)
		var hero: Dictionary = GameState.party[id]
		var b := _button(_page, "Hero_" + id, "", Rect2(62, 190 + i * 102, 302, 94), _select_hero.bind(id), "selected" if chosen else "row")
		_gradient(b, Rect2(2, 2, 298, 90), Color(tint, 0.28 if chosen else 0.08), Color(tint, 0.02))
		_line(b, 0, 8, 5, 78, tint if chosen else Color(tint, 0.45))
		_card(b, Rect2(12, 7, 80, 80), Color("091622e0"), tint if chosen else Color("8ba4ae66"), Color.TRANSPARENT, 6)
		_portrait_image(b, _portrait(id), Rect2(14, 9, 76, 76), false)
		_text(b, hero.name, Rect2(104, 10, 118, 42), 28, tint if chosen else IVORY)
		_pill(b, "Lv.%d" % hero.level, Rect2(222, 13, 70, 32), Color("0a1824e0"), tint if chosen else Color("8ca4ae66"), GOLD if chosen else MIST, 19)
		_text(b, hero.role, Rect2(104, 52, 188, 34), 22, MIST)
	_card(_page, Rect2(62, 718, 302, 84), CARD_HI, Color("d8b77899"), GOLD, 9)
	_text(_page, "旅团战力", Rect2(80, 728, 138, 64), 24, MIST)
	_text(_page, str(total), Rect2(204, 724, 144, 70), 38, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

	# Center hero portrait stage
	_dial(_page, Vector2(666, 396), 544, accent)
	var portrait := _portrait(hid)
	if note.mood != "" and hid != "luna":
		var expression := _load_icon("res://assets/portraits/portrait_%s_%s.png" % [hid, note.mood])
		if expression: portrait = expression
	var art := _portrait_image(_page, portrait, Rect2(396, 126, 540, 540), true)
	art.name = "JournalPortrait"
	_gradient(_page, Rect2(392, 496, 548, 152), Color("09182600"), Color("091826f6"), true)
	_card(_page, Rect2(392, 616, 548, 200), Color("0c1e2deb"), Color(accent, 0.72), accent, 10)
	_text(_page, h.name, Rect2(416, 626, 290, 74), 52, IVORY)
	_pill(_page, h.role, Rect2(716, 644, 204, 44), Color("11293ae8"), Color(accent, 0.80), accent, 23)
	_line(_page, 414, 706, 504, 1.5, Color(accent, 0.45))
	_text(_page, "Lv. %d" % h.level, Rect2(416, 716, 166, 46), 30, GOLD)
	var goal := int(h.level) * 120
	_text(_page, "经验   %d / %d" % [h.exp, goal], Rect2(604, 718, 314, 44), 23, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(_page, Rect2(416, 774, 502, 14), float(h.exp) / float(goal), accent)

	# Right column: power banner + 5 stat tiles + journal scroll + weapon forge + actions
	_card(_page, Rect2(958, 110, 590, 72), CARD_HI, CARD_BORDER, GOLD, 9)
	_text(_page, "个人战力   %d" % GameState.get_hero_power(hid), Rect2(978, 114, 316, 64), 30, IVORY)
	_pill(_page, _pact_label(), Rect2(1312, 124, 220, 44), Color("392b18e8"), GOLD, GOLD, 22)
	var values := [GameState.get_hero_max_hp(hid), GameState.get_hero_atk(hid), GameState.get_hero_def(hid), GameState.get_hero_spd(hid), GameState.get_hero_crit(hid)]
	var stat_tints := [JADE, Color("ffba70"), Color("7dc9ff"), Color("b8f09c"), GOLD]
	for i in STATS.size():
		var sx := 958 + i * 120
		var tile := _card(_page, Rect2(sx, 194, 110, 104), CARD_BG, CARD_BORDER, Color.TRANSPARENT, 8)
		_line(tile, 16, 2, 78, 3, stat_tints[i])
		_text(tile, STATS.values()[i], Rect2(4, 12, 102, 34), 22, MIST, HORIZONTAL_ALIGNMENT_CENTER)
		_text(tile, str(values[i]), Rect2(4, 44, 102, 52), 34, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	# Journal parchment-dark card (JournalBody.end.y = 426 + 158 = 584 <= 598)
	_card(_page, Rect2(958, 312, 590, 286), Color("0e2231f2"), Color(accent, 0.78), accent, 10)
	_pill(_page, "随行手记", Rect2(984, 326, 134, 38), Color(accent, 0.18), Color(accent, 0.78), accent, 21)
	_pager(Vector2(1312, 322), _note_index, _notes.size(), _turn_note)
	_text(_page, note.title, Rect2(984, 374, 542, 48), 30, GOLD).name = "JournalTitle"
	var body := _text(_page, note.body, Rect2(984, 426, 542, 158), 25, IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	body.name = "JournalBody"
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_constant_override("line_spacing", 6)
	# Equipped weapon & forge card
	_card(_page, Rect2(958, 610, 590, 114), CARD_BG, CARD_BORDER, GOLD, 10)
	var weapon := GameState.get_hero_equipped_id(hid, "weapon")
	var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(weapon, {})
	_card(_page, Rect2(976, 626, 82, 82), Color("081520f2"), Color("d8b778aa"), Color.TRANSPARENT, 8)
	_image(_page, _load_icon(meta.get("icon", "")), Rect2(981, 631, 72, 72))
	_text(_page, meta.get("name", "未装备"), Rect2(1072, 620, 246, 48), 26, IVORY)
	_pill(_page, "强化  +%d" % h.weapon_level, Rect2(1072, 672, 136, 36), Color("3c2d19e8"), GOLD, GOLD, 21)
	_forge_button(_page, hid, Rect2(1324, 635, 210, 64))
	_button(_page, "Loadout_" + hid, "查看装备", Rect2(958, 742, 288, 68), open_tab.bind("equip"), "primary", 26)
	_button(_page, "Skills_" + hid, "查看战技", Rect2(1260, 742, 288, 68), open_tab.bind("skills"), "action", 26)

func _build_skills() -> void:
	_text(_page, "战技与奥义", Rect2(548, 114, 590, 52), 34, IVORY)
	_card(_page, Rect2(1396, 110, 150, 118), CARD_HI, CARD_BORDER, Color.TRANSPARENT, 10)
	_sprite(_page, _equip_hero_id, Rect2(1415, 113, 112, 112))
	var in_rift := get_tree().current_scene.scene_file_path.ends_with("act_wilderness_frontier.tscn")
	if in_rift:
		var caption := "裂谷不使用个人奥义。缔结龙契后，任意队员可消耗 2 SP 召唤古龙，每战一次。"
		if GameState.flags.get("dragon_pact_unlocked", false):
			caption = "龙契每战一次，任意队员消耗 2 SP。全体回复 %d 生命、1 SP，并获得龙威。" % (40 if GameState.flags.get("rift_beacon", "") == "lantern" else 25)
		_card(_page, Rect2(544, 760, 1002, 56), Color("292112eb"), Color("eac58999"), GOLD, 8)
		_text(_page, caption, Rect2(562, 762, 970, 52), 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true).name = "RiftPact"
	var hid := _equip_hero_id
	_card(_page, Rect2(544, 174, 836, 52), Color("0d2730ee"), Color(JADE, 0.55), JADE, 8)
	_text(_page, Focus.describe(GameState.get_hero_spd(hid), GameState.get_hero_crit(hid), GameState.get_hero_def(hid)), Rect2(564, 176, 804, 48), 22, JADE)
	var y := 240
	for skill in GameState.get_hero_skills(_equip_hero_id):
		var ult := str(skill.cost).contains("奥义")
		var accent := GOLD if ult else JADE
		_card(_page, Rect2(544, y, 1002, 246), Color("112636f2") if not ult else Color("241f18f2"), Color(accent, 0.72), accent, 12)
		_dial(_page, Vector2(674, y + 123), 204, accent)
		_image(_page, _load_icon(skill.icon), Rect2(616, y + 65, 116, 116))
		_pill(_page, ("奥义 · 裂谷外" if in_rift else "奥义") if ult else "战技", Rect2(812, y + 26, 168 if (ult and in_rift) else 108, 38), Color(accent, 0.18), accent, accent, 21)
		_pill(_page, str(skill.cost).get_slice("◆", 0) + " SP", Rect2(1378, y + 24, 142, 42), Color("0a1824ec"), accent, accent, 24)
		_text(_page, skill.name, Rect2(812, y + 72, 706, 56), 38, IVORY)
		_line(_page, 812, y + 132, 702, 1.5, Color(accent, 0.35))
		_text(_page, skill.desc, Rect2(812, y + 140, 708, 92), 25, IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
		y += 264
	_status_lbl.text = "专注满 100 的那次攻击伤害 +35%。治疗、奥义和龙契不消耗专注。"

func _gear_listing() -> Dictionary:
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
	return {"worn": worn, "options": options, "pages": pages}

func _build_gear() -> void:
	_text(_page, "当前装备", Rect2(548, 116, 250, 50), 30, IVORY)
	if _status_lbl.text.is_empty():
		_status_lbl.text = "每 6 防御抵扣 1 点直击伤害。速度 ×3 为初始专注，普攻与攻击战技积累 10 + 暴击值。"
	var h: Dictionary = GameState.party[_equip_hero_id]
	_pill(_page, "强化  +%d" % h.weapon_level, Rect2(836, 122, 146, 40), Color("3c2d19e8"), GOLD, GOLD, 22)
	for index in SLOTS.size():
		var slot: String = SLOTS[index]
		var item := GameState.get_hero_equipped_id(_equip_hero_id, slot)
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(item, {})
		var selected := slot == _equip_slot
		var rcol := _rarity_color(str(meta.get("rarity", "common")))
		var b := _button(_page, "Slot_" + slot, "", Rect2(544, 180 + index * 98, 440, 88), _choose_slot.bind(slot), "selected" if selected else "row")
		b.add_child(SlotCompassWatermark.new(selected))
		_line(b, 0, 8, 5, 72, GOLD if selected else rcol)
		_card(b, Rect2(14, 10, 68, 68), Color("081520f2"), GOLD if selected else Color(rcol, 0.78), Color.TRANSPARENT, 7)
		_image(b, _load_icon(meta.get("icon", "")), Rect2(18, 14, 60, 60))
		_text(b, _slot_label(slot), Rect2(96, 8, 284, 30), 20, GOLD if selected else MIST)
		_text(b, meta.get("name", "未装备"), Rect2(96, 38, 302, 42), 27, IVORY)
	_preview = _place(_page, Control.new(), Rect2(544, 480, 440, 252))
	var plan := GameState.get_forge_iron_plan(_equip_hero_id)
	var capped: bool = int(GameState.party[_equip_hero_id].weapon_level) >= 5
	if not capped and int(plan.iron_use) > 0:
		_button(_page, "Auto", "一键配装", Rect2(544, 746, 138, 64), _auto_equip, "action", 21)
		var fb := _button(_page, "Forge_" + _equip_hero_id, "强化 %d" % int(plan.full_gold), Rect2(690, 746, 142, 64), _forge.bind(_equip_hero_id, false), "action", 20)
		fb.disabled = GameState.gold < int(plan.full_gold)
		var ib := _button(_page, "IronForge_" + _equip_hero_id, "星铁 %d+%d铁" % [int(plan.gold_cost), int(plan.iron_use)], Rect2(840, 746, 144, 64), _forge.bind(_equip_hero_id, true), "primary", 19)
		ib.disabled = GameState.gold < int(plan.gold_cost)
	else:
		_button(_page, "Auto", "一键配装", Rect2(544, 746, 196, 64), _auto_equip, "action", 24)
		_forge_button(_page, _equip_hero_id, Rect2(752, 746, 232, 64))
	var listing := _gear_listing()
	var pages: int = listing.pages
	var options: Array = listing.options
	var worn: String = listing.worn
	_text(_page, "军械库", Rect2(1018, 116, 240, 50), 30, IVORY)
	_pager(Vector2(1312, 118), _equip_page, pages, _turn_gear_page)
	_equip_list_box = VBoxContainer.new()
	_equip_list_box.add_theme_constant_override("separation", 8)
	_place(_page, _equip_list_box, Rect2(1014, 180, 534, 372))
	for eid: String in options:
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG[eid]
		var holder := GameState.get_equipment_owner(eid)
		var label := "空闲" if holder == "" else ("已装备" if holder == _equip_hero_id else str(GameState.party[holder].name) + "持有")
		var rcol := _rarity_color(str(meta.rarity))
		var sel: bool = (_gear_id == eid)
		var b := _button(_equip_list_box, "Gear_" + eid, "", Rect2(), _choose_gear.bind(eid), "selected" if sel else "row")
		b.custom_minimum_size.y = 87
		b.add_child(SlotCompassWatermark.new(sel))
		_line(b, 0, 8, 5, 71, rcol)
		_card(b, Rect2(14, 10, 67, 67), Color("081520f2"), Color(rcol, 0.85), Color.TRANSPARENT, 7)
		_image(b, _load_icon(meta.icon), Rect2(18, 14, 59, 59))
		_text(b, meta.name, Rect2(96, 8, 280, 40), 26, IVORY)
		_pill(b, _rarity_label(meta.rarity), Rect2(96, 50, 78, 28), _rarity_pill_bg(meta.rarity), rcol, rcol, 18)
		_pill(b, label, Rect2(376, 25, 142, 36), Color("3c2d19e8") if eid == worn else Color("0d202ee0"), GOLD if eid == worn else Color("8aa6b066"), GOLD if eid == worn else MIST, 20)
		b.focus_entered.connect(_inspect_gear.bind(eid))
		if not _touch:
			b.mouse_entered.connect(_inspect_gear.bind(eid))
			b.mouse_exited.connect(_inspect_gear.bind(_gear_id))
	_gear_detail = _place(_page, Control.new(), Rect2(1014, 562, 534, 174))
	_inspect_gear(_gear_id)
	var owner := GameState.get_equipment_owner(_gear_id) if _gear_id != "" else ""
	var caption := "装备  ·  " + str(GameState.EQUIPMENT_CATALOG.get(_gear_id, {}).get("name", ""))
	if owner == _equip_hero_id:
		caption = "已装备"
	elif owner != "":
		caption = "从%s处调配给%s" % [GameState.party[owner].name, h.name]
	var apply := _button(_page, "Apply", caption, Rect2(1014, 746, 534, 64), _equip.bind(_gear_id), "primary", 25)
	apply.disabled = _gear_id == "" or owner == _equip_hero_id

func _pager(origin: Vector2, page: int, pages: int, turn: Callable) -> void:
	if pages <= 1:
		return
	_button(_page, "Previous", "‹", Rect2(origin, Vector2(60, 48)), turn.bind(-1), "action", 34)
	_pill(_page, "%d / %d" % [page + 1, pages], Rect2(origin + Vector2(66, 3), Vector2(90, 42)), Color("091724eb"), Color("c8a66e88"), GOLD, 22)
	_button(_page, "Next", "›", Rect2(origin + Vector2(162, 0), Vector2(60, 48)), turn.bind(1), "action", 34)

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
	_card(_preview, Rect2(0, 0, 440, 252), CARD_BG, CARD_BORDER, Color.TRANSPARENT, 10)
	_text(_preview, "角色属性", Rect2(16, 8, 168, 40), 25, IVORY)
	_text(_preview, "当前", Rect2(182, 8, 106, 40), 21, MIST, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(_preview, "装备后", Rect2(300, 8, 124, 40), 21, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(_preview, 14, 50, 412, 1.5, LINE)
	var y := 56
	for key: String in STATS:
		var current := int(stats[key])
		var projected := current + int(change[key])
		if key == "crit":
			projected = clampi(projected, 0, 95)
		if projected != current:
			_line(_preview, 14, y + 2, 412, 34, Color(JADE if projected > current else CORAL, 0.10))
		_text(_preview, STATS[key], Rect2(18, y, 144, 37), 23, MIST)
		_text(_preview, str(current), Rect2(164, y, 124, 37), 24, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
		var color := JADE if projected > current else (CORAL if projected < current else MIST)
		var sign := "▲ " if projected > current else ("▼ " if projected < current else "")
		_text(_preview, sign + str(projected), Rect2(290, y, 134, 37), 24, color, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 37
	if eid == "":
		_card(_gear_detail, Rect2(0, 0, 534, 174), CARD_HI, CARD_BORDER, Color.TRANSPARENT, 10)
		_text(_gear_detail, "暂无可用装备", Rect2(18, 56, 498, 60), 24, MIST, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var gear: Dictionary = GameState.EQUIPMENT_CATALOG[eid]
	var rcol := _rarity_color(str(gear.get("rarity", "common")))
	_card(_gear_detail, Rect2(0, 0, 534, 174), CARD_HI, Color(rcol, 0.72), rcol, 10)
	_text(_gear_detail, gear.name, Rect2(18, 8, 372, 38), 26, GOLD)
	_pill(_gear_detail, _rarity_label(str(gear.get("rarity", "common"))), Rect2(436, 11, 82, 30), _rarity_pill_bg(str(gear.get("rarity", "common"))), rcol, rcol, 18)
	var stat_str := _format_equip_stats(gear).replace(" | ", "  ")
	var stat_px := 18 if stat_str.length() > 26 else 20
	_text(_gear_detail, stat_str, Rect2(16, 46, 506, 34), stat_px, IVORY)
	var lines := PackedStringArray()
	var before := [Focus.opening(stats.spd), Focus.gain(stats.crit), Focus.armor(stats.def)]
	var after := [Focus.opening(stats.spd + change.spd), Focus.gain(clampi(stats.crit + change.crit, 0, 95)), Focus.armor(stats.def + change.def)]
	for i in 3:
		var label: String = ["开场", "每击", "减伤"][i]
		lines.append(label + (" %d" % after[i] if before[i] == after[i] else " %d→%d" % [before[i], after[i]]))
	var effects := _text(_gear_detail, "   ".join(lines), Rect2(18, 80, 498, 34), 21, JADE)
	effects.name = "FocusDelta"
	var owner := GameState.get_equipment_owner(eid)
	if owner != "" and owner != id:
		_text(_gear_detail, "调配后，%s将卸下这件装备" % GameState.party[owner].name, Rect2(18, 118, 498, 46), 22, CORAL)
	else:
		_text(_gear_detail, gear.desc, Rect2(18, 114, 498, 54), 20, MIST, HORIZONTAL_ALIGNMENT_LEFT, true)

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

func _bag_listing(limit: int) -> Dictionary:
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
	var pages := maxi(1, ceili(float(items.size()) / limit))
	_bag_page = clampi(_bag_page, 0, pages - 1)
	var visible_items := items.slice(_bag_page * limit, (_bag_page + 1) * limit)
	if _selected_item_id not in visible_items:
		_selected_item_id = "" if visible_items.is_empty() else visible_items[0]
		_pending_sale = ""
	return {"items": items, "total": total, "visible": visible_items, "pages": pages}

func _build_bag() -> void:
	var listing := _bag_listing(12)
	var items: Array = listing.items
	var total: int = listing.total
	var x := 54
	for key: String in CATEGORIES:
		var chosen := key == _bag_category
		var b := _button(_page, "Filter_" + key, CATEGORIES[key], Rect2(x, 120, 130, 56), _filter_bag.bind(key), "tab_active" if chosen else "tab", 25)
		if chosen:
			_line(b, 16, 51, 98, 3, GOLD)
			b.add_theme_color_override("font_color", GOLD)
		x += 140
	_pill(_page, "%d 种 · %d 件" % [items.size(), total], Rect2(648, 126, 220, 44), Color("0a1926ec"), Color("8ba8b280"), MIST, 22)
	if items.is_empty():
		_selected_item_id = ""
		_card(_page, Rect2(54, 198, 814, 530), CARD_BG, CARD_BORDER, Color.TRANSPARENT, 12)
		_text(_page, "暂未收集这类物品", Rect2(54, 412, 814, 72), 29, MIST, HORIZONTAL_ALIGNMENT_CENTER)
		_card(_page, Rect2(906, 114, 642, 698), CARD_BG, CARD_BORDER, Color.TRANSPARENT, 12)
		_dial(_page, Vector2(1227, 418), 330, GOLD)
		_image(_page, _load_icon("res://assets/ui/hud_icon_bag.png"), Rect2(1155, 346, 144, 144))
		return
	var pages: int = listing.pages
	var visible_items: Array = listing.visible
	if visible_items.size() <= 8:
		_travel_vignette()
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 4
	_bag_grid.add_theme_constant_override("h_separation", 14)
	_bag_grid.add_theme_constant_override("v_separation", 14)
	_place(_page, _bag_grid, Rect2(54, 198, 814, 530))
	for id: String in visible_items:
		var item: Dictionary = GameState.ITEM_CATALOG[id]
		var selected := _selected_item_id == id
		var b := _button(_bag_grid, "Item_" + id, "", Rect2(), _select_item.bind(id), "selected" if selected else "row")
		b.custom_minimum_size = Vector2(193, 167)
		var color := _rarity_color(item.rarity)
		_gradient(b, Rect2(14, 4, 165, 140), Color(color, 0.24 if selected else 0.16), Color(color, 0), false, true)
		_image(b, _load_bag_item_icon(item), Rect2(44, 16, 104, 104))
		_pill(b, "×%d" % GameState.get_item_count(id), Rect2(118, 7, 66, 30), Color("07131ef0"), GOLD if selected else Color(color, 0.8), IVORY, 20)
		_text(b, item.name, Rect2(4, 120, 185, 38), 23, IVORY if selected else color, HORIZONTAL_ALIGNMENT_CENTER)
		_line(b, 50, 161, 93, 3, color)
	_pager(Vector2(646, 746), _bag_page, pages, _turn_bag_page.bind(pages))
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
	var accent := _rarity_color(meta.rarity)
	var panel := _place(_page, Control.new(), Rect2(906, 114, 642, 698))
	_card(panel, Rect2(0, 0, 642, 698), CARD_BG, Color(accent, 0.72), Color.TRANSPARENT, 12)
	_dial(panel, Vector2(321, 104), 204, accent)
	_image(panel, _load_bag_item_icon(meta), Rect2(251, 34, 140, 140))
	_pill(panel, CATEGORIES[meta.category] + " · " + _rarity_label(meta.rarity), Rect2(20, 16, 174, 38), _rarity_pill_bg(meta.rarity), accent, accent, 21)
	_pill(panel, "持有 ×%d" % count, Rect2(486, 16, 136, 38), Color("3c2d19e8"), GOLD, GOLD, 21)
	_text(panel, meta.name, Rect2(18, 200, 606, 52), 36, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_text(panel, meta.epithet, Rect2(18, 252, 606, 36), 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_line(panel, 24, 296, 594, 1.5, LINE)
	_text(panel, meta.desc, Rect2(24, 304, 594, 96), 24, IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	for index in 2:
		var y := 406 + index * 42
		_pill(panel, "用途" if index == 0 else "来源", Rect2(22, y + 3, 68, 32), Color("163042e8"), Color("c8a66e88"), GOLD, 19)
		_text(panel, meta.usage_short if index == 0 else meta.obtain_short, Rect2(98, y, 526, 38), 20, MIST)
	if not str(meta.get("banter_quote", "")).is_empty():
		_card(panel, Rect2(20, 496, 602, 114), Color("142c3ceb"), Color("d7b88488"), GOLD, 9)
		_portrait_image(panel, _portrait(meta.banter_speaker), Rect2(28, 507, 92, 92), false)
		_text(panel, meta.banter_name, Rect2(130, 502, 480, 32), 21, GOLD)
		_text(panel, meta.banter_quote, Rect2(130, 534, 480, 70), 21, IVORY, HORIZONTAL_ALIGNMENT_LEFT, true)
	_item_actions(panel, Rect2(20, 622, 602, 62))

func _item_actions(panel: Control, rect: Rect2) -> void:
	var meta: Dictionary = GameState.ITEM_CATALOG[_selected_item_id]
	var count := GameState.get_item_count(_selected_item_id)
	var price := int(meta.sell_price)
	var first := Rect2(rect.position, Vector2(190 if _pending_sale != "" else 212, rect.size.y))
	var second := Rect2(first.end.x + 12, rect.position.y, rect.end.x - first.end.x - 12, rect.size.y)
	if _pending_sale == _selected_item_id:
		_button(panel, "CancelSale", "取消", first, _cancel_sale, "action", 27 if _touch else 24)
		_button(panel, "ConfirmSale", "确认出售一件   +%d星币" % price, second, _sell_item, "primary", 27 if _touch else 24)
		return
	if price > 0:
		_button(panel, "Sell", "出售  +%d星币" % price, first, _ask_sale, "action", 27 if _touch else 23)
	else:
		_text(panel, "不可出售", first, 27 if _touch else 22, MIST)
	if meta.category == "consumable":
		_button(panel, "Use", "使用一份", second, _use_item, "primary", 27 if _touch else 25)
	elif _selected_item_id == "dragon_scale":
		var need := maxi(1, GameState.dragon_pact_level) * 2
		var pact := _button(panel, "Use", "强化龙契  ×%d" % need, second, _use_item, "primary", 27 if _touch else 25)
		pact.disabled = count < need or not GameState.flags.get("dragon_pact_unlocked", false) or GameState.dragon_pact_level >= 5
		if GameState.dragon_pact_level >= 5:
			pact.text = "龙契已满级"
		elif not GameState.flags.get("dragon_pact_unlocked", false):
			pact.text = "龙契尚未觉醒"
	elif _selected_item_id == "molten_core":
		var crafted := "rel_molten_ward" in GameState.owned_equipment
		var wb := _button(panel, "Use", "熔核护符已锻造" if crafted else "锻造熔核护符(1核+2铁)", second, _use_item, "primary", 27 if _touch else 22)
		wb.disabled = crafted or count < 1 or GameState.get_item_count("star_iron") < 2
	elif _selected_item_id == "frost_core":
		var crafted_f := "rel_frost_ward" in GameState.owned_equipment
		var fb2 := _button(panel, "Use", "霜晶护符已锻造" if crafted_f else "锻造霜晶护符(2核+2铁)", second, _use_item, "primary", 27 if _touch else 22)
		fb2.disabled = crafted_f or count < 2 or GameState.get_item_count("star_iron") < 2
	else:
		_text(panel, "随身珍品" if meta.category == "key" else "旅团素材", second, 27 if _touch else 23, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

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
