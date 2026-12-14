extends Control

const BAND := preload("res://assets/ui/ash_ultimate/cutin_band.webp")
const ASH := preload("res://assets/ui/ash_ultimate/cutin_ash.webp")
const TITLE := preload("res://assets/ui/ash_ultimate/cutin_title.webp")
const RESULT := preload("res://assets/ui/ash_ultimate/result_card.webp")
const SLASH := preload("res://assets/ui/ash_ultimate/impact_slash.webp")
const FONT := preload("res://assets/fonts/classical_serif.tres")
const DESIGN_SIZE := Vector2(1920, 1080)
const BANNER_SIZE := Vector2(1080, 288)
const CUTIN_DURATION := 1.16

var cutin_time := 0.0
var caster_id := ""
var cutin_title := ""
var cutin_caption := ""
var cutin_quote := ""
var cutin_portrait: Texture2D
var cutin_accent := Color.WHITE
var showing_result := false
var result_slot: Control
var main_text := ""
var splash_text := ""
var sp_text := ""

func _ready() -> void:
	name = "AshUltimatePresentation"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func play_cutin(caster: Dictionary, portrait: Texture2D) -> void:
	caster_id = str(caster["id"])
	cutin_title = str(caster["ult_name"])
	cutin_caption = "%s  ·  %s" % [caster["name"], caster["role"]]
	cutin_quote = "「%s」" % caster["ult_quote"]
	cutin_portrait = portrait
	match caster_id:
		"lyra": cutin_accent = Color("#aae5ff")
		"baldo": cutin_accent = Color("#ffb079")
		"luna": cutin_accent = Color("#8ef5e9")
		"mia": cutin_accent = Color("#bbf4ce")
		"kain": cutin_accent = Color("#ffb3ad")
		_: cutin_accent = Color("#ffe0a1")
	showing_result = false
	modulate.a = 1.0
	_set_cutin_time(0.0)
	show()
	var tween := create_tween()
	tween.tween_method(_set_cutin_time, 0.0, CUTIN_DURATION, CUTIN_DURATION)
	await tween.finished
	hide()

func _set_cutin_time(value: float) -> void:
	cutin_time = value
	queue_redraw()

func play_impact(battle: Node3D, ground: Vector3) -> void:
	var camera := battle.get_viewport().get_camera_3d()
	if camera == null:
		return
	var slash := Sprite3D.new()
	slash.name = "AshImpactSlash"
	slash.texture = SLASH
	slash.pixel_size = 0.011
	slash.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	slash.no_depth_test = true
	slash.render_priority = 5
	battle.add_child(slash)
	# The painted strike meets the ground at (116, 264) within its 288 × 276 texture.
	var camera_axes := camera.global_transform.basis
	slash.global_position = ground + (camera_axes.x * 28.0 + camera_axes.y * 126.0) * slash.pixel_size
	var tween := slash.create_tween()
	tween.tween_property(slash, "scale", Vector3.ONE * 1.05, 0.22).from(Vector3.ONE * 0.86).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(slash, "modulate:a", 0.0, 0.33).set_delay(0.29)
	tween.tween_callback(slash.queue_free)

func show_damage(battle: Node3D, ground: Vector3, damage: int, primary: bool) -> void:
	var camera := battle.get_viewport().get_camera_3d()
	if camera == null:
		return
	var number := Label3D.new()
	number.text = "−%d" % damage
	number.font = FONT
	number.font_size = 51 if primary else 40
	number.outline_size = 7
	number.outline_modulate = Color("#352c36")
	number.modulate = Color("#ffe4a5") if primary else Color("#ffcba6")
	number.pixel_size = 0.011
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.no_depth_test = true
	number.render_priority = 6
	battle.add_child(number)
	var camera_axes := camera.global_transform.basis
	number.global_position = ground + camera_axes.y * 2.15 + camera_axes.x * (0.85 if primary else -0.67)
	var tween := number.create_tween()
	tween.tween_property(number, "global_position", number.global_position + camera_axes.y * 0.36, 0.77).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.28).set_delay(0.63)
	tween.parallel().tween_property(number, "outline_modulate:a", 0.0, 0.28).set_delay(0.63)
	tween.tween_callback(number.queue_free)

func show_result(damage: int, splash_hits: Array[int], sp_before: int, sp_after: int) -> void:
	main_text = str(damage)
	sp_text = "%d → %d" % [sp_before, sp_after]
	splash_text = "—"
	if splash_hits.size() == 1:
		splash_text = str(splash_hits[0])
	elif splash_hits.size() > 1:
		if splash_hits.count(splash_hits[0]) == splash_hits.size():
			splash_text = "%d×%d" % [splash_hits[0], splash_hits.size()]
		else:
			var total := 0
			for hit: int in splash_hits:
				total += hit
			splash_text = "共%d" % total
	showing_result = true
	modulate.a = 1.0
	show()
	queue_redraw()

func fade_result() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.13)
	await tween.finished
	hide()
	showing_result = false

func _draw() -> void:
	if showing_result:
		draw_set_transform_matrix(get_global_transform().affine_inverse() * result_slot.get_global_transform())
		draw_texture(RESULT, Vector2.ZERO)
		var impact_color := Color("#ffca98")
		draw_string(FONT, Vector2(92, 100), main_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, impact_color)
		draw_string(FONT, Vector2(256, 100), splash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, impact_color)
		draw_string(FONT, Vector2(371, 100), sp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#fff0d2"))
		return

	var rect := cutin_rect()
	var unit := rect.size.x / BANNER_SIZE.x
	draw_set_transform(rect.position, 0.0, Vector2.ONE * unit)
	var enter := smoothstep(0.0, 0.21, cutin_time)
	var exit_amount := smoothstep(0.94, CUTIN_DURATION, cutin_time)
	var opacity := enter * (1.0 - exit_amount)
	var band_height := 235.0 * lerpf(0.24, 1.0, enter) * lerpf(1.0, 0.78, exit_amount)
	var band_rect := Rect2(0.0, 145.5 - band_height * 0.5, BANNER_SIZE.x, band_height)
	draw_texture_rect(BAND, band_rect, false, Color(Color.WHITE.lerp(cutin_accent, 0.27), opacity))

	var portrait_enter := smoothstep(0.02, 0.26, cutin_time)
	var portrait_shift := 48.0 * (1.0 - portrait_enter) - 18.0 * exit_amount
	var portrait_color := Color(1, 1, 1, portrait_enter * (1.0 - exit_amount))
	var lettering := smoothstep(0.07, 0.30, cutin_time)
	var text_shift := -24.0 * (1.0 - lettering) + 8.0 * exit_amount
	var ink := Color(1, 1, 1, lettering * (1.0 - exit_amount))
	if caster_id == "ash":
		draw_texture_rect(ASH, Rect2(664 + portrait_shift, 0, 370, 288), false, portrait_color)
		draw_texture_rect(TITLE, Rect2(123 + text_shift, 42, 450, 165), false, ink)
	else:
		if cutin_portrait != null:
			var crop := Rect2(Vector2.ZERO, cutin_portrait.get_size())
			crop.size.y = minf(crop.size.y, crop.size.x)
			draw_texture_rect_region(cutin_portrait, Rect2(696 + portrait_shift, -5, 260, 260), crop, portrait_color)
		draw_string(FONT, Vector2(134 + text_shift, 82), cutin_caption, HORIZONTAL_ALIGNMENT_LEFT, 550, 23, Color(cutin_accent, ink.a))
		draw_string(FONT, Vector2(130 + text_shift, 147), cutin_title, HORIZONTAL_ALIGNMENT_LEFT, 560, 54, Color(cutin_accent.lightened(0.32), ink.a))
		draw_string(FONT, Vector2(132 + text_shift, 181), cutin_quote, HORIZONTAL_ALIGNMENT_LEFT, 580, 21, ink)

func cutin_rect() -> Rect2:
	var unit := minf(1.0, minf(size.x * 0.72 / BANNER_SIZE.x, size.y * 0.28 / BANNER_SIZE.y))
	var extent := BANNER_SIZE * unit
	return Rect2(Vector2((size.x - extent.x) * 0.5, size.y * 0.024), extent)
