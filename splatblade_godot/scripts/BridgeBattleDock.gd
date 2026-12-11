extends Control
## Bottom panels for the bridge battle. Atlas regions contain only enamel, edging and emblems.
## The dock only holds what has no tile to tap (skill, wait, undo, fast-forward, ultimate);
## moving and attacking are done on the board itself.

const ART := preload("res://assets/ui/bridge_battle_dock.png")
const PORTRAIT_MASK := preload("res://shaders/bridge_status_portrait.gdshader")
const COMMANDS := Rect2(2, 2, 1062, 188)
const STATUS := Rect2(2, 367, 498, 193)
const FRAME := Rect2(920, 367, 144, 193)
const SELECTION := Rect2(920, 195, 149, 151)
const WAIT_ICON := Rect2(505 + 87 * 3, 440, 83, 70)
# Head-and-shoulders window into the 256px enemy idle sprites (see also BridgeTurnHeader.CROPS).
const ENEMY_CROPS := {
	"enemy_iron_heavy": Rect2(54, 36, 150, 136), "enemy_raider": Rect2(50, 32, 150, 136),
	"enemy_astral_crossbow": Rect2(48, 32, 150, 136),
}
const BRIGHT := Color("fff1d5")
const GOLD := Color("dfc690")
const MINT := Color("b7ebed")

static var _glyph_cache: Dictionary = {}

var actor_card: Control
var commands: Control
var result_slot := Control.new()
var buttons: Dictionary = {}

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
var _fast_text: Label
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
	for panel: Control in [commands, result_slot]:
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
	button.focus_mode = Control.FOCUS_NONE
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
	var keys := ["skill", "wait", "undo", "fast"]
	var names := ["技能", "待机", "撤销", "加速"]
	var hints := ["消耗 2 SP 释放技能（键盘 1）", "结束该角色的行动（键盘 2）", "回到本回合开始时的位置（键盘 3）", "敌方阶段按 1.7 倍速播放（键盘 4）"]
	var icons: Array[Texture2D] = [null, _piece(WAIT_ICON), _glyph("undo"), _glyph("fast")]
	for i in keys.size():
		var btn := _button(commands, keys[i], Rect2(24 + 163 * i, 16, 149, 151))
		buttons[keys[i]] = btn
		for state_name in ["hover", "pressed"]:
			btn.add_theme_stylebox_override(state_name, _focus_style)
		btn.tooltip_text = hints[i]
		_label(btn, str(i + 1), Rect2(15, 10, 34, 33), 20, Color("c8b790"))
		var icon := _image(btn, icons[i], Rect2(35, 14, 83, 70))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var label := _label(btn, names[i], Rect2(2, 86, 145, 54), 30, BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		if keys[i] == "skill":
			_skill_text = label
			_skill_icon = icon
		elif keys[i] == "fast":
			_fast_text = label
	var ult := _button(commands, "ultimate", Rect2(692, 16, 345, 151))
	buttons["ultimate"] = ult
	ult.tooltip_text = "消耗 3 SP 释放奥义（键盘 R）"
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("aabfbd14")
	rim.set_corner_radius_all(12)
	rim.set_border_width_all(1)
	rim.border_color = Color("c6b48c")
	for state_name in ["hover", "pressed"]:
		ult.add_theme_stylebox_override(state_name, rim)
	_ult_icon = _image(ult, null, Rect2(30, 35, 76, 76))
	_ult_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ult_status = _label(ult, "", Rect2(140, 11, 198, 37), 21, GOLD)
	_ult_text = _label(ult, "", Rect2(137, 52, 202, 50), 34, BRIGHT)
	_label(ult, "3 SP", Rect2(141, 108, 149, 38), 23, MINT)

## The atlas has no undo or fast-forward emblem, so both are rasterised from a
## signed distance function in the same cream-on-dark icon style.
static func _glyph(kind: String) -> Texture2D:
	if _glyph_cache.has(kind):
		return _glyph_cache[kind]
	var w := 83
	var h := 70
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py: int in h:
		for px: int in w:
			var d: float = _glyph_distance(kind, Vector2(px + 0.5 - w * 0.5, py + 0.5 - h * 0.5))
			var color := Color(0.0, 0.0, 0.0, 0.0)
			if d < -2.6:
				color = BRIGHT
			elif d < 0.0:
				color = Color("2b2519")
			elif d < 1.4:
				color = Color(0.04, 0.04, 0.05, 0.55 * (1.0 - d / 1.4))
			img.set_pixel(px, py, color)
	var texture := ImageTexture.create_from_image(img)
	_glyph_cache[kind] = texture
	return texture

static func _glyph_distance(kind: String, p: Vector2) -> float:
	if kind == "fast":
		return minf(
			_sd_triangle(p, Vector2(-27, -23), Vector2(-27, 23), Vector2(-2, 0)),
			_sd_triangle(p, Vector2(1, -23), Vector2(1, 23), Vector2(26, 0))
		)
	# Undo: an open ring whose upper end carries an arrowhead pointing left. The gap faces up-right.
	var q: Vector2 = (p - Vector2(0.0, 2.0)).rotated(deg_to_rad(45.0))
	var aperture: float = deg_to_rad(55.0)
	var arc: float = _sd_arc(q, Vector2(sin(aperture), cos(aperture)), 18.0, 4.6)
	return minf(arc, _sd_triangle(p, Vector2(-23.0, -15.5), Vector2(4.0, -27.5), Vector2(4.0, -3.5)))

static func _sd_arc(p: Vector2, sc: Vector2, ra: float, rb: float) -> float:
	p.x = absf(p.x)
	var inner: float = (p - sc * ra).length() if sc.y * p.x > sc.x * p.y else absf(p.length() - ra)
	return inner - rb

static func _sd_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	var e0 := b - a
	var e1 := c - b
	var e2 := a - c
	var v0 := p - a
	var v1 := p - b
	var v2 := p - c
	var pq0 := v0 - e0 * clampf(v0.dot(e0) / e0.dot(e0), 0.0, 1.0)
	var pq1 := v1 - e1 * clampf(v1.dot(e1) / e1.dot(e1), 0.0, 1.0)
	var pq2 := v2 - e2 * clampf(v2.dot(e2) / e2.dot(e2), 0.0, 1.0)
	var s := signf(e0.x * e2.y - e0.y * e2.x)
	# Positive while the point is on the inner side of every edge.
	var inside := minf(minf(s * (v0.x * e0.y - v0.y * e0.x), s * (v1.x * e1.y - v1.y * e1.x)), s * (v2.x * e2.y - v2.y * e2.x))
	return -sqrt(minf(minf(pq0.dot(pq0), pq1.dot(pq1)), pq2.dot(pq2))) * signf(inside)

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
		_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if (not is_bust and pic.get_width() <= 128) else CanvasItem.TEXTURE_FILTER_LINEAR
		var cut: Rect2 = Rect2(45, 25, 433, 393) if is_bust else ENEMY_CROPS.get(stem, Rect2(52, 38, 150, 136))
		var tex_size := pic.get_size()
		_portrait_material.set_shader_parameter("source_uv", Vector4(cut.position.x / tex_size.x, cut.position.y / tex_size.y, cut.size.x / tex_size.x, cut.size.y / tex_size.y))
	_portrait.visible = pic != null
	var is_hero: bool = (str(unit["team"]) == "player")
	_skill_text.text = skill_name if is_hero else "技能"
	_skill_icon.texture = _piece(Rect2(679, 440, 83, 70)) if id == "ash" else icons.get(id + "_skill")
	buttons.skill.tooltip_text = "%s · 2 SP" % unit["skill_name"]
	_ult_text.text = ult_name
	_ult_icon.texture = icons.get(id + "_ult")
	_ult_text.add_theme_font_size_override("font_size", 29 if ult_name.length() > 5 else 34)
	_ult_status.text = "奥义就绪" if sp >= 3 else "SP 不足"
	_ult_status.modulate = Color.WHITE if sp >= 3 else Color("cac9c3")

func select_action(mode: String) -> void:
	# The fast-forward tile is a toggle with its own look, not an action that picks a target.
	for key in buttons:
		if key == "fast":
			continue
		var btn: Button = buttons[key]
		var selected: StyleBox = btn.get_theme_stylebox("pressed") if key == mode else _transparent
		btn.add_theme_stylebox_override("normal", selected)

func set_fast_forward(on: bool) -> void:
	var btn: Button = buttons.fast
	btn.add_theme_stylebox_override("normal", _focus_style if on else _transparent)
	_fast_text.text = "加速中" if on else "加速"
	_fast_text.add_theme_color_override("font_color", MINT if on else BRIGHT)

func show_mode(can_command: bool, is_result: bool) -> void:
	var show_commands := can_command and not is_result
	if commands.visible != show_commands or result_slot.visible != is_result:
		commands.visible = show_commands
		result_slot.visible = is_result
		_layout()
