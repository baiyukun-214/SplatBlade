extends Control

## Shared by the streets, inns, lakeshore and frontier. Prompts have a real
## button hitbox. The notification above the party never steals interaction.
const Art := preload("res://scripts/ExpeditionArt.gd")
const MAP := preload("res://assets/icons/bag_red_iron_map.png")
const COMPASS := preload("res://assets/icons/bag_astral_compass.png")
var prompt := Button.new()
var cycle := Button.new()
signal cycle_requested
var notice := Control.new()
var _motion: Tween
var _arrival: Tween
var _message := ""
var _title := ""
var _levels := ""
var _picture: Texture2D
var _loot := false
var _important := false

func _ready() -> void:
	name = "FieldHud"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	prompt.name = "Interact"
	prompt.add_to_group("field_interaction")
	prompt.focus_mode = FOCUS_NONE
	prompt.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	prompt.add_theme_font_size_override("font_size",1)
	for state: String in ["normal","hover","hover_pressed","pressed","focus"]:
		prompt.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		prompt.add_theme_color_override(key,Color.TRANSPARENT)
	prompt.draw.connect(_draw_prompt)
	prompt.mouse_entered.connect(prompt.queue_redraw)
	prompt.mouse_exited.connect(prompt.queue_redraw)
	prompt.hide()
	add_child(prompt)
	cycle.name = "CycleTarget"
	cycle.focus_mode = FOCUS_NONE
	cycle.size = Vector2(126, 96)
	cycle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var background := StyleBoxFlat.new()
		background.bg_color = Color("274055fa") if state == "pressed" else Color("0f212ff5")
		background.set_corner_radius_all(12)
		background.border_color = Art.BRASS
		background.set_border_width_all(2)
		cycle.add_theme_stylebox_override(state, background)
	cycle.add_theme_color_override("font_color", Art.GOLD)
	cycle.add_theme_font_size_override("font_size", 28)
	cycle.add_theme_font_override("font", Art.FACE)
	cycle.pressed.connect(func(): cycle_requested.emit())
	cycle.hide()
	prompt.add_child(cycle)
	notice.name = "FieldNotice"
	notice.mouse_filter = MOUSE_FILTER_IGNORE
	notice.draw.connect(_draw_notice)
	notice.hide()
	add_child(notice)
	resized.connect(_layout)
	_layout()

func set_candidates(count: int) -> void:
	cycle.visible = count > 1 and MobileTouchOverlay.mobile_active
	if cycle.visible:
		cycle.text = "切换 %d" % count

func offer(text: String) -> void:
	if prompt.text == text and prompt.visible:
		if MobileTouchOverlay.mobile_active:
			_layout()
		return
	prompt.text = text
	prompt.visible = not text.is_empty()
	if not prompt.visible: return
	var touch := MobileTouchOverlay.mobile_active
	var px := 31 if touch else 29
	var width := Art.FACE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if touch:
		var max_w := clampf(size.x - MobileTouchOverlay._pad_left - MobileTouchOverlay._pad_right - 520., 400., 700.)
		prompt.size = Vector2(clampf(width + 108., 286., minf(590.,max_w)), 98.)
	else:
		prompt.size = Vector2(clampf(width + 164., 378., 840.), 86.)
	prompt.queue_redraw()
	_layout()
	if _arrival: _arrival.kill()
	_arrival = create_tween().set_parallel()
	_arrival.tween_property(prompt,"modulate:a",1.,.14).from(.22)
	_arrival.tween_property(prompt,"position:y",prompt.position.y,.17).from(prompt.position.y+13.).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _layout() -> void:
	var touch := MobileTouchOverlay.mobile_active
	var bottom_margin := maxf(54., MobileTouchOverlay._pad_bottom + 22.) if touch else 48.
	if touch:
		# Keep the center clear: anchor to the thumb side and reserve the map
		# and sprint button. Both the prompt and the joystick use this same rect.
		var hud := MobileTouchOverlay._perimeter
		var scene := get_tree().current_scene
		var town := scene != null and scene.scene_file_path.ends_with("act1_red_iron_town.tscn")
		var shift := 236.0 if town and (GameState.flags.get("red_iron_map_unlocked", false) or GameState.flags.get("baldo_met", false)) else 0.0
		if hud.chart.visible:
			shift = hud.chart.size.x + 18.0
		prompt.position = Vector2(size.x - MobileTouchOverlay._pad_right - shift - 128 - prompt.size.x, size.y - MobileTouchOverlay._pad_bottom - 112)
		cycle.position = Vector2(-138, 1)
	else:
		prompt.position = Vector2((size.x - prompt.size.x) * 0.5, size.y - prompt.size.y - bottom_margin)
	var scale_by := minf(1., (size.x - 48.) / maxf(1., notice.size.x))
	notice.scale = Vector2.ONE * scale_by
	var notice_y := 136.0 if touch else clampf(size.y * 0.163, 142., 182.)
	notice.position = Vector2((size.x - notice.size.x * scale_by) * 0.5, notice_y)

func _draw_prompt() -> void:
	var touch := MobileTouchOverlay.mobile_active
	var lit := prompt.is_hovered() or prompt.button_pressed
	var bounds := Rect2(Vector2.ZERO,prompt.size)
	var h := prompt.size.y
	Art.plate(prompt,bounds,Color("244759fa") if lit else Color("102235fa"),Art.GOLD if (lit or touch) else Art.BRASS,20.)
	if touch:
		var center := Vector2(48, h * 0.5)
		prompt.draw_circle(center, 29., Art.GOLD)
		Art.star(prompt, center, 20., Art.INK)
		Art.caption(prompt, prompt.text, Rect2(88, 0, prompt.size.x - 106, h), 31, Art.IVORY)
	else:
		var key := Rect2(22,18,54,50)
		prompt.draw_colored_polygon(Art.outline(key,8),Art.GOLD)
		Art.caption(prompt,"F",key,31,Art.INK)
		prompt.draw_line(Vector2(96,20),Vector2(96,66),Color("af976d99"),1.)
		Art.caption(prompt,prompt.text,Rect2(114,0,prompt.size.x-166,85),29,Art.IVORY)
		Art.star(prompt,Vector2(prompt.size.x-31,43),11.,Art.GOLD)

func say(message: String) -> void:
	_show("",message,"",null,false,2.35)

func district(place: String) -> void:
	if notice.visible and _important: return
	_show("",place,"",null,false,1.72)

func objective(title: String, detail: String, picture: Texture2D = COMPASS) -> void:
	_show(title,detail,"",picture,true,3.18)

func reward(title: String, gold: int, xp: int, levels: Array[String]) -> void:
	var gains := "等级提升    " + "    ".join(levels) if not levels.is_empty() else ""
	_show(title,"星币  +%d      ·      经验  +%d" % [gold,xp],gains,null,true,3.1 if gains!="" else 2.5,true)

func _show(title: String, message: String, levels: String, picture: Texture2D, important: bool, duration: float, loot := false) -> void:
	if _motion: _motion.kill()
	_title = title
	_message = message
	_levels = levels
	_picture = picture
	_important = important
	_loot = loot
	var px := 26 if title.is_empty() else 28
	var width := Art.FACE.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if title.is_empty():
		notice.size = Vector2(clampf(width+124.,360.,930.),78.)
	else:
		notice.size = Vector2(clampf(width+212.,634.,880.),146. if levels.is_empty() else 186.)
	if MobileTouchOverlay.mobile_active and not title.is_empty():
		notice.size.y = 101. if levels.is_empty() else 137.
	_layout()
	notice.show()
	notice.queue_redraw()
	_motion = create_tween()
	_motion.tween_property(notice,"modulate:a",1.,.19).from(0.)
	_motion.parallel().tween_property(notice,"position:y",notice.position.y,.26).from(notice.position.y-19.).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_interval(duration)
	_motion.tween_property(notice,"modulate:a",0.,.24)
	_motion.tween_callback(notice.hide)

func _draw_notice() -> void:
	var r := Rect2(Vector2.ZERO,notice.size)
	Art.plate(notice,r,Color("0e1e2cf9"))
	if _title.is_empty():
		for x in [32.,r.size.x-32.]:
			Art.star(notice,Vector2(x,39),12.)
		Art.caption(notice,_message,Rect2(54,0,r.size.x-108,78),26,Art.IVORY)
		return
	if MobileTouchOverlay.mobile_active:
		var c := Vector2(52, 50)
		Art.compass(notice, c, 36, Art.BRASS)
		Art.star(notice, c, 23, Art.GOLD if _loot else Art.MINT)
		Art.caption(notice, _title, Rect2(107, 7, r.size.x-130, 41), 30, Art.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(notice, _message, Rect2(107, 48, r.size.x-130, 43), 27, Art.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
		if _levels != "":
			Art.caption(notice, _levels, Rect2(107, 90, r.size.x-130, 34), 24, Art.MINT, HORIZONTAL_ALIGNMENT_LEFT)
		return
	var center := Vector2(86.,r.size.y*.5)
	Art.compass(notice,center,56.,Color("caa46492"))
	if _loot:
		# Hammered coin with a recessed eight-point die.
		notice.draw_circle(center,39.,Color("79502d"))
		notice.draw_circle(center,36.,Color("f3c36e"))
		notice.draw_circle(center,30.,Color("a76735"))
		Art.star(notice,center,28.,Color("ffe4a4"))
		notice.draw_circle(center,6.,Color("fff6c1"))
	elif _picture:
		notice.draw_texture_rect(_picture,Rect2(center-Vector2.ONE*47,Vector2.ONE*94),false)
	var col := r.size.x-196.
	Art.caption(notice,_title,Rect2(167,17,col,50),33,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	Art.wash(notice,Rect2(168,73,col,1.6),Art.BRASS,Color(Art.BRASS,.07))
	Art.caption(notice,_message,Rect2(167,78,col,49),28,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	if _levels!="":
		Art.caption(notice,_levels,Rect2(167,128,col,37),23,Art.MINT,HORIZONTAL_ALIGNMENT_LEFT)
