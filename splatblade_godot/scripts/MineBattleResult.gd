extends Control

## A short, automatically dismissed result ribbon over the live battlefield.
const FACE := preload("res://assets/fonts/classical_serif.tres")
const IVORY := Color("fff2d6")
const GOLD := Color("f6ce85")
const MINT := Color("93e8ce")
const STAY := 3.2
var headline: String
var summary: String
var loot: String
var members: Array[Dictionary] = []
var portraits: Dictionary
var elapsed := 0.0
var leaving := false
signal finished

func present(title: String, subtitle: String, rewards: String, levels: Dictionary, pictures: Dictionary) -> void:
	headline = title
	summary = subtitle
	loot = rewards
	portraits = pictures.duplicate()
	for id: String in GameState.party:
		var hero: Dictionary = GameState.party[id]
		if not hero.recruited:
			continue
		if not portraits.has(id):
			var path := "res://assets/portraits/portrait_%s.png" % id
			if ResourceLoader.exists(path):
				portraits[id] = load(path)
		members.append({"id": id, "name": hero.name, "old": levels[id], "level": hero.level,
			"progress": float(hero.exp) / (120.0 * hero.level)})
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.28)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < 0.86:
		queue_redraw()
	if elapsed >= STAY:
		_leave()

func _input(event: InputEvent) -> void:
	if elapsed < 0.5 or leaving:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		get_viewport().set_input_as_handled()
		_leave()

func _leave() -> void:
	if leaving:
		return
	leaving = true
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.18)
	await fade.finished
	finished.emit()
	queue_free()

func _caption(text: String, center: Vector2, px: int, color: Color, width: float) -> void:
	while px > 17 and FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var baseline := center + Vector2(-width * 0.5, FACE.get_ascent(px) - FACE.get_height(px) * 0.5)
	draw_string(FACE, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, width, px, color)

func _draw() -> void:
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	var rise := 35.0 * (1.0 - smoothstep(0.0, 0.32, elapsed))
	draw_rect(Rect2(Vector2.ZERO, size), Color("07101b40"))
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.705 + rise), 0.0, Vector2.ONE * factor)
	var half := size.x / (2.0 * factor)
	# Feather the ink into the landscape on either side.
	for sign_x: float in [-1.0, 1.0]:
		var path := PackedVector2Array([Vector2(0,-164), Vector2(half * sign_x,-164),
			Vector2(half * sign_x,191), Vector2(0,191)])
		draw_polygon(path, PackedColorArray([Color("0c1c2afb"), Color("101e2dd4"), Color("0c1624d4"), Color("0c1722fc")]))
		for y: float in [-164.0, 191.0]:
			draw_line(Vector2(0, y), Vector2(half * sign_x, y), Color("b7995f"), 2.0)
			draw_line(Vector2(0, y + 5.0), Vector2(half * sign_x, y + 5.0), Color("b7995f66"), 1.0)
		var point := Vector2(sign_x * 212, -102)
		draw_line(point, Vector2(sign_x * 525, -102), Color("d6b273"), 1.5)
		draw_colored_polygon(PackedVector2Array([point + Vector2(0,-7), point + Vector2(14,0), point + Vector2(0,7), point - Vector2(14,0)]), GOLD)
	_caption(headline, Vector2(0,-103), 58, GOLD, 376)
	_caption(summary, Vector2(0,-44), 26, IVORY, 1300)
	_caption(loot, Vector2(0,12), 32, GOLD, 1430)
	draw_line(Vector2(-663,52), Vector2(663,52), Color("dcc28b55"), 1.0)
	var spacing := minf(318.0, 1470.0 / maxi(1, members.size()))
	for i in members.size():
		var hero := members[i]
		var center := Vector2((i - (members.size() - 1) * 0.5) * spacing, 118)
		var image_center := center - Vector2(88, 0)
		draw_circle(image_center, 48, Color("304054"))
		var portrait := portraits.get(hero.id, null) as Texture2D
		if portrait != null:
			var region := Rect2(Vector2.ZERO, portrait.get_size())
			region.size.y = minf(region.size.x, region.size.y)
			draw_texture_rect_region(portrait, Rect2(image_center - Vector2(46,46), Vector2(92,92)), region)
		draw_arc(image_center, 49, 0, TAU, 56, Color("d4b37d"), 2.0, true)
		var up: bool = hero.level > hero.old
		var level := "Lv.%d → %d" % [hero.old, hero.level] if up else "Lv.%d" % hero.level
		_caption(hero.name, center + Vector2(45,-25), 27, IVORY, 170)
		_caption(level, center + Vector2(45,11), 25, MINT if up else GOLD, 170)
		var bar := Rect2(center + Vector2(-24,36), Vector2(138,5))
		draw_rect(bar, Color("405059"))
		bar.size.x *= hero.progress * smoothstep(0.24, 0.80, elapsed)
		draw_rect(bar, MINT)
