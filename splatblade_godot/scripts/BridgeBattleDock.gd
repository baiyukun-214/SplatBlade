extends Control
## Bottom panels for the bridge battle. Atlas regions contain only enamel, edging and emblems.

const ART := preload("res://assets/ui/bridge_battle_dock.png")
const PORTRAIT_MASK := preload("res://shaders/bridge_status_portrait.gdshader")
const COMMANDS := Rect2(2, 2, 1062, 188)
const MOVEMENT := Rect2(2, 194, 914, 168)
const STATUS := Rect2(2, 367, 498, 193)
const FRAME := Rect2(920, 367, 144, 193)
const SELECTION := Rect2(920, 195, 149, 151)
const CONFIRM := Rect2(505, 367, 281, 68)
const BRIGHT := Color("fff1d5")
const GOLD := Color("dfc690")
const MINT := Color("b7ebed")

var actor_card: Control
var commands: Control
var movement: Control
var result_slot := Control.new()
var buttons: Dictionary = {}
var confirm_move: Button
var cancel_move: Button

var _canvas := Control.new()
var _backplate := NinePatchRect.new()
var _division := ColorRect.new()
var _actor_name: Label
var _role: Label
var _portrait: TextureRect
var _portrait_material := ShaderMaterial.new()
var _hp_text: Label
var _hp_fill: ColorRect
var _sp_text: Label
var _gems: Array[TextureRect] = []
var _skill_text: Label
var _skill_icon: TextureRect
var _ult_text: Label
var _ult_status: Label
var _ult_icon: TextureRect
var _distance: Label
var _focus_style: StyleBoxTexture
var _transparent := StyleBoxEmpty.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_backplate.name = "DockFrame"
	_backplate.texture = ART
	_backplate.region_rect = FRAME
	_backplate.patch_margin_left = 40
	_backplate.patch_margin_right = 40
	_backplate.patch_margin_top = 36
	_backplate.patch_margin_bottom = 36
	_backplate.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_child(_backplate)
	_division.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_division.color = Color("9d997da8")
	_division.position = Vector2(STATUS.size.x, 25)
	_division.size = Vector2(1.5, STATUS.size.y - 51)
	_canvas.add_child(_division)
	_focus_style = StyleBoxTexture.new()
	_focus_style.texture = _piece(SELECTION)
	_build_actor_card()
	_build_commands()
	_build_movement()
	result_slot.name = "ImpactResult"
	result_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_slot.size = Vector2(551, 138)
	result_slot.hide()
	_canvas.add_child(result_slot)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	# Keep the same type size across modes. Size the common frame to its current contents.
	var factor := clampf(minf(size.x / (STATUS.size.x + COMMANDS.size.x + 96.0), size.y / 1080.0), 0.05, 1.0)
	var group_width := STATUS.size.x
	for panel: Control in [commands, movement, result_slot]:
		panel.position = Vector2(STATUS.size.x, (STATUS.size.y - panel.size.y) * 0.5)
		if panel.visible:
			group_width += panel.size.x
	_backplate.size = Vector2(group_width, STATUS.size.y)
	_division.visible = group_width > STATUS.size.x
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = Vector2((size.x - group_width * factor) * 0.5, size.y - (STATUS.size.y + 27.0) * factor)

func _piece(region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = ART
	atlas.region = region
	atlas.filter_clip = true
	return atlas

func _image(parent: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.position = rect.position
	view.size = rect.size
	parent.add_child(view)
	return view

func _plate(node_name: String, region: Rect2) -> Control:
	var view := _image(_canvas, _piece(region), Rect2(Vector2.ZERO, region.size))
	view.name = node_name
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	return view

func _label(parent: Control, caption: String, rect: Rect2, px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", col)
	label.clip_text = true
	parent.add_child(label)
	return label

func _button(parent: Control, node_name: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state_name in ["normal", "disabled", "pressed", "hover", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state_name, _transparent)
	parent.add_child(button)
	return button

func _build_actor_card() -> void:
	actor_card = _plate("ActiveUnit", STATUS)
	actor_card.pivot_offset = Vector2(0, STATUS.size.y)
	_portrait = _image(actor_card, null, Rect2(-3, -10, 198, 179))
	_portrait_material.shader = PORTRAIT_MASK
	_portrait.material = _portrait_material
	_actor_name = _label(actor_card, "", Rect2(188, 7, 268, 54), 40, BRIGHT)
	_role = _label(actor_card, "", Rect2(294, 22, 177, 41), 21, Color("d1c4a9"))
	_label(actor_card, "HP", Rect2(188, 68, 55, 43), 23, Color("c8d3c4"))
	_hp_text = _label(actor_card, "", Rect2(260, 66, 198, 44), 28, BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	var track := ColorRect.new()
	track.color = Color("465259")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.position = Vector2(188, 110)
	track.size = Vector2(270, 7)
	actor_card.add_child(track)
	_hp_fill = ColorRect.new()
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_fill.color = Color("b5caa6")
	track.add_child(_hp_fill)
	_label(actor_card, "SP", Rect2(188, 124, 55, 44), 23, MINT)
	_sp_text = _label(actor_card, "", Rect2(349, 122, 109, 45), 28, MINT, HORIZONTAL_ALIGNMENT_RIGHT)

func _build_commands() -> void:
	commands = _plate("Commands", COMMANDS)
	var keys := ["move", "attack", "skill", "wait"]
	var names := ["移动", "普攻", "技能", "待机"]
	for i in keys.size():
		var btn := _button(commands, keys[i], Rect2(24 + 163 * i, 16, 149, 151))
		buttons[keys[i]] = btn
		for state_name in ["hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(state_name, _focus_style)
		_label(btn, str(i + 1), Rect2(15, 10, 34, 33), 20, Color("c8b790"))
		var icon := _image(btn, _piece(Rect2(505 + 87 * i, 440, 83, 70)), Rect2(35, 14, 83, 70))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var label := _label(btn, names[i], Rect2(2, 86, 145, 54), 30, BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		if keys[i] == "skill":
			_skill_text = label
			_skill_icon = icon
	var ult := _button(commands, "ultimate", Rect2(692, 16, 345, 151))
	buttons["ultimate"] = ult
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("aabfbd14")
	rim.set_corner_radius_all(12)
	rim.set_border_width_all(1)
	rim.border_color = Color("c6b48c")
	for state_name in ["hover", "pressed", "focus"]:
		ult.add_theme_stylebox_override(state_name, rim)
	_ult_icon = _image(ult, null, Rect2(30, 35, 76, 76))
	_ult_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ult_status = _label(ult, "", Rect2(140, 11, 198, 37), 21, GOLD)
	_ult_text = _label(ult, "", Rect2(137, 52, 202, 50), 34, BRIGHT)
	_label(ult, "3 SP", Rect2(141, 108, 149, 38), 23, MINT)

func _build_movement() -> void:
	movement = _plate("MoveSelection", MOVEMENT)
	_label(movement, "选择落点", Rect2(119, 14, 247, 58), 37, BRIGHT)
	_label(movement, "移动后可继续行动", Rect2(120, 81, 258, 54), 24, Color("c7d6d5"))
	_label(movement, "移动距离", Rect2(418, 27, 165, 45), 22, Color("c1d4d0"))
	_distance = _label(movement, "", Rect2(418, 75, 171, 58), 29, MINT)
	confirm_move = _button(movement, "ConfirmDestination", Rect2(595, 5, 281, 86))
	_image(confirm_move, _piece(CONFIRM), Rect2(0, 15, 281, 68))
	_label(confirm_move, "移至此格", Rect2(0, 15, 281, 68), 31, Color("362e27"), HORIZONTAL_ALIGNMENT_CENTER)
	cancel_move = _button(movement, "BackToCommands", Rect2(595, 91, 281, 77))
	_label(cancel_move, "返回指令", Rect2(0, 0, 281, 77), 22, Color("e3d8bd"), HORIZONTAL_ALIGNMENT_CENTER)
	for button in [confirm_move, cancel_move]:
		var outline := StyleBoxFlat.new()
		outline.draw_center = false
		outline.set_border_width_all(2)
		outline.set_corner_radius_all(12)
		outline.border_color = GOLD
		button.add_theme_stylebox_override("focus", outline)
		button.add_theme_stylebox_override("hover", outline)
	movement.hide()

func show_unit(unit: Dictionary, portraits: Dictionary, icons: Dictionary, skill_name: String, ult_name: String) -> void:
	var id := str(unit["id"])
	var actor := str(unit["name"]).trim_prefix("猎星队长 ")
	var name_size := 40 if actor.length() <= 3 else 27
	_actor_name.text = actor
	_actor_name.add_theme_font_size_override("font_size", name_size)
	var name_width := _actor_name.get_theme_font("font").get_string_size(actor, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	_role.position.x = 188 + name_width + 20
	_role.size.x = maxf(0, 472 - _role.position.x)
	_role.text = str(unit["role"])
	_role.add_theme_font_size_override("font_size", 18 if actor.length() > 3 else 21)
	var hp := int(unit["hp"])
	var max_hp := int(unit["max_hp"])
	_hp_text.text = "%d / %d" % [hp, max_hp]
	_hp_fill.size = Vector2(270 * clampf(float(hp) / maxi(1, max_hp), 0, 1), 7)
	var sp := int(unit["sp"])
	var max_sp := int(unit["max_sp"])
	_sp_text.text = "%d / %d" % [sp, max_sp]
	while _gems.size() < max_sp:
		_gems.append(_image(actor_card, null, Rect2(0, 134, 23, 26)))
	for i in _gems.size():
		_gems[i].visible = i < max_sp
		_gems[i].position.x = 232 + i * minf(29, 110.0 / maxi(1, max_sp - 1))
		_gems[i].texture = _piece(Rect2(861 if i < sp else 889, 440, 23, 26))
	actor_card.tooltip_text = "%s · %s  移动 %d  射程 %d  攻击 %d" % [unit["name"], unit["role"], unit["move"], unit["atk_range"], unit["atk_dmg"]]
	var stem := str(unit.get("sprite_stem", ""))
	var is_bust := portraits.has(id + "_determined")
	var pic := portraits.get(id + "_determined", portraits.get(stem)) as Texture2D
	if pic != null:
		_portrait.texture = pic
		_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_bust else CanvasItem.TEXTURE_FILTER_NEAREST
		var cut := Rect2(45, 25, 433, 393) if is_bust else Rect2(8, 2, 62, 57)
		var tex_size := pic.get_size()
		_portrait_material.set_shader_parameter("source_uv", Vector4(cut.position.x / tex_size.x, cut.position.y / tex_size.y, cut.size.x / tex_size.x, cut.size.y / tex_size.y))
	_portrait.visible = pic != null
	_skill_text.text = skill_name
	_skill_icon.texture = _piece(Rect2(679, 440, 83, 70)) if id == "ash" else icons.get(id + "_skill")
	buttons.skill.tooltip_text = "%s · 2 SP" % unit["skill_name"]
	_ult_text.text = ult_name
	_ult_icon.texture = icons.get(id + "_ult")
	_ult_text.add_theme_font_size_override("font_size", 29 if ult_name.length() > 5 else 34)
	_ult_status.text = "奥义就绪" if sp >= 3 else "SP 不足"
	_ult_status.modulate = Color.WHITE if sp >= 3 else Color("cac9c3")

func select_action(mode: String) -> void:
	for key in buttons:
		var btn: Button = buttons[key]
		var selected: StyleBox = btn.get_theme_stylebox("pressed") if key == mode else _transparent
		btn.add_theme_stylebox_override("normal", selected)

func show_mode(can_command: bool, is_moving: bool, distance: int, max_move: int, is_result: bool) -> void:
	var show_commands := can_command and not is_moving
	var changed := commands.visible != show_commands or movement.visible != is_moving or result_slot.visible != is_result
	commands.visible = show_commands
	movement.visible = is_moving
	result_slot.visible = is_result
	if changed:
		_layout()
	if is_moving:
		_distance.text = "%s / %d 格" % [str(distance) if distance >= 0 else "—", max_move]
		confirm_move.disabled = distance < 0
		confirm_move.modulate = Color("929a9d") if confirm_move.disabled else Color.WHITE
