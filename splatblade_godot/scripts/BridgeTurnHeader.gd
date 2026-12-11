extends Control
## The queue follows the scheduler. Frame art contains no portraits, text or HP values.

signal hint_requested

const ART := preload("res://assets/ui/bridge_turn_header.png")
const CURRENT_FRAME := Rect2(2, 2, 107, 137)
const ALLY_FRAME := Rect2(113, 2, 105, 113)
const ENEMY_FRAME := Rect2(222, 2, 105, 113)
const ROUND_PLATE := Rect2(332, 2, 162, 60)
const OBJECTIVE_PLATE := Rect2(500, 2, 217, 54)
const ANNOUNCEMENT_PLATE := Rect2(332, 68, 366, 68)
const RAIL_END := Rect2(2, 149, 96, 106)
const RAIL_CENTER := Rect2(110, 149, 402, 19)
const STEP := 110.0
const GOLD := Color("f8e8c5")
const ALLY := Color("a6d4dc")
const ENEMY := Color("ce9990")
const CROPS := {
	"ash": Rect2(89, 17, 359, 327), "lyra": Rect2(54, 7, 365, 344),
	"mia": Rect2(86, 13, 362, 340), "kain": Rect2(78, 38, 348, 318),
	"enemy_iron_heavy": Rect2(81, 54, 100, 92), "enemy_raider": Rect2(97, 54, 100, 92),
	"enemy_astral_crossbow": Rect2(77, 54, 100, 92),
}

var _ui := Control.new()
var _rail := Control.new()
var _round: Label
var _objective: Label
var _announcement: TextureRect
var _announcement_text: Label
var _announcement_tween: Tween
var _portraits: Dictionary

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	_rail.name = "TurnOrder"
	_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_rail)
	var round_plate := _art(_ui, ROUND_PLATE, Rect2(36, 33, 162, 60))
	_round = _label(round_plate, "回合 1", Rect2(8, 0, 146, 60), 25)
	var objective_plate := _art(_ui, OBJECTIVE_PLATE, Rect2(36, 96, 217, 54))
	_objective = _label(objective_plate, "击退一名重卫", Rect2(9, 0, 199, 54), 23)
	var hint := Button.new()
	hint.name = "TacticalHintToggle"
	hint.text = "?"
	hint.tooltip_text = "战术提示"
	hint.position = Vector2(207, 39)
	hint.size = Vector2(50, 50)
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", GOLD)
	hint.add_theme_stylebox_override("normal", _hint_style(Color("23313ce6")))
	hint.add_theme_stylebox_override("hover", _hint_style(Color("514833")))
	hint.add_theme_stylebox_override("pressed", _hint_style(Color("514833")))
	hint.pressed.connect(func() -> void: hint_requested.emit())
	_ui.add_child(hint)
	_announcement = _art(_ui, ANNOUNCEMENT_PLATE, Rect2(0, 177, 366, 68))
	_announcement.name = "TurnAnnouncement"
	_announcement_text = _label(_announcement, "", Rect2(27, 0, 312, 65), 30)
	_announcement.hide()
	resized.connect(_layout_header)
	_layout_header()

func _layout_header() -> void:
	# Canvas stretch already fits the display. Shrink further only when the left HUD and queue would collide.
	var factor := clampf(size.x / 1690.0, 0.05, 1.0)
	_ui.scale = Vector2.ONE * factor
	var center := size.x / (factor * 2.0)
	_rail.position.x = roundf(center - _rail.size.x * 0.5)
	_announcement.position.x = roundf(center - _announcement.size.x * 0.5)

func _hint_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(22)
	style.set_border_width_all(1)
	style.border_color = Color("c5a973")
	return style

func _art(parent: Control, region: Rect2, bounds: Rect2) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = ART
	atlas.region = region
	atlas.filter_clip = true
	var view := TextureRect.new()
	view.texture = atlas
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.position = bounds.position
	view.size = bounds.size
	parent.add_child(view)
	return view

func _label(parent: Control, caption: String, bounds: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color("19232c"))
	label.position = bounds.position
	label.size = bounds.size
	parent.add_child(label)
	return label

func set_order(ordered: Array[Dictionary], portraits: Dictionary, round_number: int, breach: bool, spent: Array[String] = []) -> void:
	_round.text = "回合 %d" % round_number
	_objective.text = "护送米娅撤离" if breach else "击退一名重卫"
	_portraits = portraits
	for child in _rail.get_children():
		_rail.remove_child(child)
		child.queue_free()
	if ordered.is_empty():
		return
	var width: float = ordered.size() * STEP - 7.0
	_rail.size = Vector2(width, 164)
	_art(_rail, RAIL_END, Rect2(-94, 59, 96, 106))
	_art(_rail, RAIL_CENTER, Rect2(0, 144, width, 19))
	var right := _art(_rail, RAIL_END, Rect2(width - 2.0, 59, 96, 106))
	right.flip_h = true
	for index in ordered.size():
		_add_card(ordered[index], index)
	# Heroes that already acted wait for the next phase: keep them readable but clearly out of turn.
	for id: String in spent:
		var card := _rail.get_node_or_null("TurnCard_" + id) as Control
		if card != null:
			card.modulate = Color(0.56, 0.57, 0.62, 0.92)
	_layout_header()

func _add_card(unit: Dictionary, index: int) -> void:
	var active := index == 0
	var ally: bool = unit["team"] == "player"
	var id := str(unit["id"])
	var region := ALLY_FRAME if ally else ENEMY_FRAME
	var bounds := Rect2(index * STEP - 1.0, 34, 105, 113)
	if active:
		region = CURRENT_FRAME
		bounds = Rect2(-2, 10, 107, 137)
	var card := _art(_rail, region, bounds)
	card.name = "TurnCard_" + id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var portrait_key := id + "_determined"
	var crop_key := id
	if not _portraits.has(portrait_key):
		portrait_key = str(unit.get("sprite_stem", "enemy"))
		crop_key = portrait_key
	var texture := _portraits.get(portrait_key, _portraits.get(id)) as Texture2D
	if texture != null:
		var cut := AtlasTexture.new()
		cut.atlas = texture
		cut.region = CROPS.get(crop_key, Rect2(Vector2.ZERO, texture.get_size()))
		cut.filter_clip = true
		var portrait := TextureRect.new()
		portrait.texture = cut
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if crop_key.begins_with("enemy_") else CanvasItem.TEXTURE_FILTER_LINEAR
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.position = Vector2(6, 23 if active else 7)
		portrait.size = Vector2(card.size.x - 12, 76 if active else 68)
		card.add_child(portrait)
	var full_name := str(unit["name"])
	var caption := full_name.replace("暗铁重卫·", "重卫·").replace("星枢弩手·", "弩手·").trim_prefix("猎星队长 ")
	_label(card, caption, Rect2(2, 100 if active else 76, card.size.x - 4, 32), 23 if caption.length() <= 2 else 19)
	var track := ColorRect.new()
	track.name = "HealthTrack"
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.position = Vector2(10, 130 if active else 106)
	track.size = Vector2(card.size.x - 20, 2)
	track.color = Color("374346")
	card.add_child(track)
	var hp := ColorRect.new()
	hp.name = "Fill"
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp.color = ALLY if ally else ENEMY
	track.add_child(hp)
	update_health(unit)

func update_health(unit: Dictionary) -> void:
	var card := _rail.get_node_or_null("TurnCard_" + str(unit["id"])) as Control
	if card == null:
		return
	card.tooltip_text = "%s · %s  HP %d/%d" % [unit["name"], unit["role"], unit["hp"], unit["max_hp"]]
	var track := card.get_node("HealthTrack") as ColorRect
	var fill := track.get_node("Fill") as ColorRect
	var fraction := clampf(float(unit["hp"]) / maxi(1, int(unit["max_hp"])), 0.0, 1.0)
	fill.size = Vector2(track.size.x * fraction, track.size.y)

func announce(actor: String, phase: String = "") -> void:
	dismiss_announcement()
	var short_name := actor.trim_prefix("猎星队长 ")
	_announcement_text.text = (phase + " · " + short_name) if phase != "" else (short_name + "的回合")
	_announcement.modulate.a = 0.0
	_announcement.show()
	_announcement_tween = create_tween()
	_announcement_tween.tween_property(_announcement, "modulate:a", 1.0, 0.12)
	_announcement_tween.tween_interval(0.85)
	_announcement_tween.tween_property(_announcement, "modulate:a", 0.0, 0.18)
	_announcement_tween.tween_callback(_announcement.hide)

func dismiss_announcement() -> void:
	if _announcement_tween != null:
		_announcement_tween.kill()
	_announcement.hide()
