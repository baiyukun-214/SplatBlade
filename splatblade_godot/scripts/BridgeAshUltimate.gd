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
const BRIEF_DURATION := 0.48
# Stars above the lettering trace each hero's motif in a 240 x 160 field.
const STAR_PATHS := {
	"kain": [Vector2(120,5),Vector2(138,61),Vector2(207,82),Vector2(138,99),Vector2(120,157),Vector2(102,99),Vector2(33,82),Vector2(102,61),Vector2(120,5)],
	"ash": [Vector2(25,142),Vector2(73,108),Vector2(38,66),Vector2(110,147),Vector2(73,108),Vector2(175,13),Vector2(212,4),Vector2(195,41),Vector2(73,108)],
	"lyra": [Vector2(145,5),Vector2(48,91),Vector2(114,83),Vector2(87,155),Vector2(199,54),Vector2(129,64),Vector2(145,5)],
	"mia": [Vector2(56,70),Vector2(120,30),Vector2(184,70),Vector2(166,140),Vector2(74,140),Vector2(56,70),Vector2(184,70),Vector2(120,104),Vector2(56,70)],
	"baldo": [Vector2(24,78),Vector2(50,25),Vector2(190,76),Vector2(169,130),Vector2(98,104),Vector2(77,157),Vector2(98,104),Vector2(24,78)],
	"luna": [Vector2(0,21),Vector2(68,40),Vector2(120,90),Vector2(172,40),Vector2(240,21),Vector2(184,97),Vector2(120,137),Vector2(56,97),Vector2(0,21)],
}
const MOVIE_FONT := preload("res://assets/fonts/pixel_story.tres")

var _player: VideoStreamPlayer
var _movie := false
var _frame_ready := false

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

const INTRO := "res://assets/videos/ultimate/kain_intro.ogv"
var intro_player: VideoStreamPlayer
var _skip_intro := false
var _mirror_art := false

func _input(event: InputEvent) -> void:
	if intro_player == null:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		_skip_intro = true
		get_viewport().set_input_as_handled()

# One shot before Kain speaks. A stopped or stalled decoder must never block the ambush.
func play_intro() -> void:
	if GameState.cutin_mode != GameState.CutinMode.FULL or not ResourceLoader.exists(INTRO):
		return
	var stream := load(INTRO) as VideoStream
	if stream == null:
		return
	var cover := ColorRect.new()
	cover.color = Color("060b14")
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_player = VideoStreamPlayer.new()
	intro_player.stream = stream
	intro_player.expand = true
	intro_player.volume = 0.0
	intro_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(intro_player)
	var fit := func() -> void:
		var h := minf(cover.size.y, cover.size.x * 9.0 / 16.0)
		intro_player.size = Vector2(h * 16.0 / 9.0, h)
		intro_player.position = (cover.size - intro_player.size) * 0.5
	cover.resized.connect(fit)
	fit.call()
	if GameState.low_flash:
		intro_player.modulate = Color(0.78,0.81,0.85)
	var skip := Button.new()
	skip.name = "SkipIntro"
	skip.text = "跳过  »"
	skip.add_theme_font_override("font", MOVIE_FONT)
	skip.add_theme_font_size_override("font_size", 26)
	skip.add_theme_color_override("font_color", Color("ffe0ae"))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("08101dd9")
	plate.set_border_width_all(2)
	plate.border_color = Color("ad865d")
	plate.set_corner_radius_all(6)
	skip.add_theme_stylebox_override("normal", plate)
	cover.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_right = -maxf(24.0, MobileTouchOverlay._pad_right + 12.0)
	skip.offset_left = skip.offset_right - 130.0
	skip.offset_top = 24.0
	skip.offset_bottom = 84.0
	skip.pressed.connect(func() -> void: _skip_intro = true)
	_skip_intro = false
	add_to_group("battle_camera_locked")
	cover.modulate.a = 0.0
	show()
	intro_player.play()
	var elapsed := 0.0
	while intro_player.is_playing() and not _skip_intro and elapsed < 4.5:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var pos := intro_player.stream_position
		if pos <= 0.0 and elapsed > 0.45:
			break
		cover.modulate.a = smoothstep(0.0,0.16,pos) * (1.0 - smoothstep(3.86,4.0,pos))
	cover.resized.disconnect(fit)
	intro_player.stop()
	intro_player = null
	hide()
	cover.queue_free()
	remove_from_group("battle_camera_locked")
	# Consume the release before starting the first dialogue.
	await get_tree().process_frame

# Keep just the active hero's decoder. Draw its texture in the same canvas as
# the lettering so the battlefield stays visible until a decoded frame exists.
func prepare(hero: String) -> void:
	if hero not in STAR_PATHS or GameState.cutin_mode != GameState.CutinMode.FULL:
		return
	var path := "res://assets/videos/ultimate/%s.ogv" % hero
	if not ResourceLoader.exists(path):
		return
	if _player == null:
		_player = VideoStreamPlayer.new()
		_player.expand = true
		_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_player.self_modulate = Color.TRANSPARENT
		_player.volume = 0.0
		add_child(_player)
	if _player.stream == null or _player.stream.resource_path != path:
		_player.stream = load(path) as VideoStream

func _start_movie() -> bool:
	prepare(caster_id)
	if _player == null or _player.stream == null or _player.stream.resource_path.get_file() != caster_id + ".ogv":
		return false
	_player.play()
	return _player.is_playing()

func play_cutin(caster: Dictionary, portrait: Texture2D) -> void:
	caster_id = str(caster["id"])
	_mirror_art = false
	if caster_id == "kain" and caster.has("animator") and caster.animator != null:
		# The source faces left. Mirror the image only, keeping lettering readable.
		_mirror_art = not caster.animator._sprite.flip_h
	var hero := caster_id in STAR_PATHS
	if hero and GameState.cutin_mode == GameState.CutinMode.OFF:
		return
	cutin_title = str(caster["ult_name"])
	cutin_caption = "%s  ·  %s" % [caster["name"], caster["role"]]
	cutin_quote = "「%s」" % caster["ult_quote"]
	cutin_portrait = portrait
	match caster_id:
		"lyra": cutin_accent = Color("#aae5ff")
		"baldo": cutin_accent = Color("#ffb079")
		"luna": cutin_accent = Color("#8ef5e9")
		"mia": cutin_accent = Color("#bbf4ce")
		"kain":
			cutin_accent = Color("#ffb3ad")
			cutin_caption = "王庭猎星队长  ·  凯恩"
			cutin_title = "猎星断罪斩"
		_: cutin_accent = Color("#ffe0a1")
	showing_result = false
	modulate.a = 1.0
	var duration := BRIEF_DURATION if hero and GameState.cutin_mode == GameState.CutinMode.BRIEF else CUTIN_DURATION
	_movie = hero and GameState.cutin_mode == GameState.CutinMode.FULL and _start_movie()
	_frame_ready = false
	_set_cutin_time(0.0)
	add_to_group("battle_camera_locked")
	show()
	# The turn never waits on a decoder signal. A missing or failed clip uses
	# the original illustrated banner within the same fixed time budget.
	var tween := create_tween()
	tween.tween_method(_set_cutin_time, 0.0, CUTIN_DURATION, duration)
	await tween.finished
	hide()
	remove_from_group("battle_camera_locked")
	if _player != null and _player.is_playing():
		_player.stop()
	_movie = false
	_frame_ready = false

func _set_cutin_time(value: float) -> void:
	cutin_time = value
	if _movie:
		if not _player.is_playing() or (value > 0.18 and not _frame_ready):
			_movie = false
		elif _player.stream_position > 0.0 and _player.get_video_texture() != null:
			_frame_ready = true
	queue_redraw()

func _shade(rect: Rect2, left: Color, right: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([left, right, right, left]))

func _draw_stars(alpha: float, quiet: bool) -> void:
	var center := Vector2(120, 80)
	var orbit := Color(cutin_accent, 0.19 * alpha)
	draw_arc(center, 115, 0, TAU, 64, orbit, 1.2, true)
	var angle := 0.0 if quiet else cutin_time * 0.36
	for i in 4:
		var a := angle + i * PI * 0.5
		draw_arc(center, 124, a, a + 1.05, 20, orbit, 2.0, true)
		draw_circle(center + Vector2.from_angle(a) * 124, 2.4, orbit)
	var points := PackedVector2Array(STAR_PATHS[caster_id])
	draw_polyline(points, Color(cutin_accent, 0.48 * alpha), 1.5, true)
	for star in points:
		draw_circle(star, 7.0, Color(cutin_accent, 0.13 * alpha))
		draw_circle(star, 2.8, Color("ffe0a1", alpha))

func _draw_movie() -> void:
	var enter := smoothstep(0.0, 0.13, cutin_time)
	var leave := smoothstep(1.04, CUTIN_DURATION, cutin_time)
	var alpha := enter * (1.0 - leave)
	var height := minf(size.y * 0.80, size.x * 0.50)
	var top := (size.y - height) * 0.5
	var width := height * 16.0 / 9.0
	var x := (size.x - width) * 0.82
	var art := Rect2(x, top, width, height)
	var dark := Color("06101e")
	var accent := cutin_accent
	var quiet := GameState.low_flash
	draw_rect(Rect2(Vector2.ZERO, size), Color(dark, alpha * 0.52))
	if not _frame_ready:
		return
	draw_rect(Rect2(0, top, size.x, height), Color(dark, alpha))
	if _mirror_art:
		draw_set_transform(Vector2(size.x,0),0,Vector2(-1,1))
	draw_texture_rect(_player.get_video_texture(), art, false, Color(0.70, 0.74, 0.78, alpha) if quiet else Color(Color.WHITE, alpha))
	_shade(Rect2(x, top, width * 0.34, height), Color(dark, alpha), Color(dark, 0))
	_shade(Rect2(art.end.x - width * 0.055, top, width * 0.055, height), Color(dark, 0), Color(dark, alpha))
	if _mirror_art:
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for y in [top, top + height]:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(accent, alpha * 0.65), 2.0)
	var unit := height / 600.0
	var inset := maxf(size.x * 0.065, MobileTouchOverlay._pad_left + 14.0)
	if _mirror_art:
		inset = size.x - maxf(size.x * 0.065, MobileTouchOverlay._pad_right + 14.0) - 310.0 * unit
	var shift := 0.0 if quiet else 40.0 * (1.0 - smoothstep(0.0, 0.23, cutin_time))
	draw_set_transform(Vector2(inset + 18 * unit, top + height * 0.16), 0, Vector2.ONE * unit)
	_draw_stars(alpha, quiet)
	draw_set_transform(Vector2(inset - shift * unit, top + height * 0.75), 0, Vector2.ONE * unit)
	var ink := Color(accent, alpha)
	var gold := Color("f3d399", alpha)
	draw_string_outline(MOVIE_FONT, Vector2(0, -74), cutin_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(dark, alpha))
	draw_string(MOVIE_FONT, Vector2(0, -74), cutin_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)
	draw_string_outline(MOVIE_FONT, Vector2(-2, 0), cutin_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 59, 9, Color(dark, alpha))
	draw_string(MOVIE_FONT, Vector2(-2, 0), cutin_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 59, Color(Color("fff4da"), alpha))
	var length := 60.0 * cutin_title.length() * smoothstep(0.0, 0.28, cutin_time)
	draw_line(Vector2(0, 22), Vector2(length, 22), gold, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(length - 11, 22), Vector2(length, 15),
		Vector2(length + 11, 22), Vector2(length, 29)]), gold)
	if caster_id == "kain":
		return
	draw_string_outline(MOVIE_FONT, Vector2(0, 63), cutin_quote, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 5, Color(dark, alpha))
	draw_string(MOVIE_FONT, Vector2(0, 63), cutin_quote, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)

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
	if intro_player != null:
		return
	if showing_result:
		draw_set_transform_matrix(get_global_transform().affine_inverse() * result_slot.get_global_transform())
		draw_texture(RESULT, Vector2.ZERO)
		var impact_color := Color("#ffca98")
		draw_string(FONT, Vector2(92, 100), main_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, impact_color)
		draw_string(FONT, Vector2(256, 100), splash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, impact_color)
		draw_string(FONT, Vector2(371, 100), sp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#fff0d2"))
		return

	if _movie:
		_draw_movie()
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
