extends Control

## Only the live speaker occupies the foreground. The journal is a read-only
## snapshot of already revealed lines, independent of the scene cue timeline.
const Art := preload("res://scripts/ExpeditionArt.gd")
var left := TextureRect.new()
var right := TextureRect.new()
var speaker: Label
var body: Label
var hint: Label
var _role: Label
var _review: Button
var skip: Button
var _history := Control.new()
var _paper := Control.new()
var _scroll := ScrollContainer.new()
var _entries := VBoxContainer.new()
var _lines: Array[Dictionary] = []
var _portrait_tween: Tween
var _active := left
var _accent := Art.GOLD
var _number := 0
var _total := 0
var _text_left := 0.
var _text_right := 0.
var _top := 0.

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_filter = MOUSE_FILTER_STOP
	for actor in [left,right]:
		actor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		actor.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(actor)
	right.flip_h = true
	speaker = Art.label(self, Rect2(), 42, Art.GOLD)
	_role = Art.label(self, Rect2(), 24, Art.MUTED)
	body = Art.label(self, Rect2(), 32, Art.IVORY)
	body.add_theme_font_override("font", Art.STORY_FACE)
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	body.add_theme_constant_override("line_spacing", 12)
	hint = Art.label(self, Rect2(), 24, Art.GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_review = Art.button(self, Rect2(0,0,146,58),"回 顾",24)
	_review.name = "Review"
	_review.focus_mode = FOCUS_NONE
	_review.tooltip_text = "查看本段对话  ·  H"
	_review.pressed.connect(_open_review)
	skip = Art.button(self, Rect2(0,0,146,58),"跳 过",24)
	skip.name = "Skip"
	skip.focus_mode = FOCUS_NONE
	skip.tooltip_text = "跳过本段对话  ·  Esc"
	_build_review()
	resized.connect(_layout)
	_layout()

func reset() -> void:
	_lines.clear()
	_history.hide()
	for actor in [left,right]:
		actor.texture = null
		actor.hide()

func present(who: String, line: String, face: Texture2D, side: String, number: int, total: int) -> void:
	_number = number
	_total = total
	var names := who.split(" ",false)
	speaker.text = names[-1] if not names.is_empty() else who
	_role.text = who.trim_suffix(speaker.text).strip_edges()
	body.text = line
	body.visible_characters = 0
	hint.text = "结束  ◆" if number == total else "继续  ▾"
	hint.hide()
	_lines.resize(mini(_lines.size(),number-1))
	_lines.append({"speaker":who,"body":line,"face":face})
	_active = right if side=="right" else left
	_accent = Art.MINT if _active == right else Art.GOLD
	speaker.add_theme_color_override("font_color",_accent)
	_active.texture = face
	_active.texture_filter = TEXTURE_FILTER_NEAREST if face and face.get_width() <= 96 else TEXTURE_FILTER_LINEAR
	left.visible = _active == left and face!=null
	right.visible = _active == right and face!=null
	if _portrait_tween: _portrait_tween.kill()
	_layout()
	_portrait_tween = create_tween().set_parallel()
	_portrait_tween.tween_property(_active,"modulate:a",1.,.19).from(.54)
	_portrait_tween.tween_property(_active,"position:x",_active.position.x,.24).from(_active.position.x+(-23. if _active==left else 23.)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _layout() -> void:
	if not _review or size.x < 1. or size.y < 1.: return
	var touch := MobileTouchOverlay.mobile_active
	var k := minf(1.,minf(size.x/1580.,size.y/900.))
	var h := minf(568.*k,size.y*.58)
	var w := minf(516.*k,size.x*.285)
	var edge := maxf(48.*k,(size.x-2050.)*.5)
	var portrait_space := w+edge if _active.texture else edge+44.
	_text_left = portrait_space+26.*k if _active==left else edge+66.*k
	_text_right = size.x-(portrait_space+26.*k if _active==right else edge+66.*k)
	var column := _text_right-_text_left
	var px := maxi(25 if touch else 20, roundi((34.0 if touch else 32.0) * k))
	body.add_theme_font_size_override("font_size", px)
	body.size = Vector2(column,1.)
	# Count shaped lines, including those still concealed by the typewriter.
	var rows := maxi(2,body.get_line_count())
	var height := rows*body.get_line_height() + (rows-1)*body.get_theme_constant("line_spacing")
	_top = size.y-178.*k-height
	for actor in [left,right]:
		var portrait_h := h
		if actor.texture:
			portrait_h = minf(h,w/actor.texture.get_size().aspect())
		actor.size = Vector2(w,portrait_h)
		actor.position = Vector2(edge if actor==left else size.x-edge-w,size.y-portrait_h+12.*k)
	var spk_px := maxi(32 if touch else 26, roundi(43.0 * k))
	speaker.add_theme_font_size_override("font_size", spk_px)
	speaker.position = Vector2(_text_left+44.*k,_top+17.*k)
	speaker.size = Vector2(1,64.*k)
	_role.add_theme_font_size_override("font_size", maxi(22 if touch else 18, roundi(24.0 * k)))
	_role.position = speaker.position+Vector2(Art.FACE.get_string_size(speaker.text,HORIZONTAL_ALIGNMENT_LEFT,-1,spk_px).x+21.*k,6.*k)
	_role.size = Vector2(1,58.*k)
	body.position = Vector2(_text_left,_top+96.*k)
	body.size = Vector2(column,height)
	hint.add_theme_font_size_override("font_size", maxi(24 if touch else 20, roundi(26.0 * k)))
	hint.position = Vector2(_text_right-196.,size.y-65.*k)
	hint.size = Vector2(196,44)
	var btn_w := 166.0 if touch else 146.0
	var btn_h := 66.0 if touch else 58.0
	var btn_gap := 18.0 if touch else 18.0
	var btn_px := 27 if touch else 24
	for btn: Button in [_review, skip]:
		btn.size = Vector2(btn_w, btn_h)
		btn.add_theme_font_size_override("font_size", btn_px)
	var margin := maxf(edge,MobileTouchOverlay._pad_right)
	skip.position = Vector2(size.x-margin-btn_w, 30.0 if touch else 35.0)
	_review.position = skip.position-Vector2(btn_w + btn_gap, 0)
	var paper_pad := Vector2(24.0, 24.0) if touch else Vector2(68.0, 80.0)
	var fit := minf(1.06 if touch else 1.0, minf((size.x-paper_pad.x)/1180.,(size.y-paper_pad.y)/792.))
	_paper.scale = Vector2.ONE*fit
	_paper.position = (size-_paper.size*fit)*.5
	queue_redraw()

func _draw() -> void:
	if not _review: return
	var w := size.x
	Art.wash(self,Rect2(0,0,w,154),Color("030a15bc"),Color("050c1800"),true)
	Art.wash(self,Rect2(0,_top-150,w,150),Color("07111d00"),Color("091624ea"),true)
	Art.wash(self,Rect2(0,_top,w,size.y-_top),Color("0a1929ea"),Color("060e1afa"),true)
	var p := _active.position+_active.size*Vector2(.5,.60)
	if _active.texture:
		Art.compass(self,p,_active.size.x*.51,Color(_accent,.28))
		for i in 17:
			var pt := p+Vector2.from_angle(i*2.4)*_active.size.x*(.39+(i%5)*.038)
			Art.star(self,pt,3.+(i%4)*2.,Color(_accent,.63))
	var line := _top+(_top_to_body()*.88)
	Art.wash(self,Rect2(_text_left,line,_text_right-_text_left,2),Color(_accent,.92),Color(_accent,.16))
	Art.star(self,Vector2(_text_left+14.,_top+_top_to_body()*.52),19.,_accent)
	var span := minf(24.,(_text_right-_text_left-200.)/maxi(1,_total))
	for i in _total:
		var pt := Vector2(_text_left+6.+i*span,hint.position.y+20)
		if i+1==_number: Art.star(self,pt,10.,_accent)
		else: draw_circle(pt,3.2,Color(_accent,.88 if i<_number else .29),true,-1.,true)

func _top_to_body() -> float:
	return body.position.y-_top

func _build_review() -> void:
	_history.name = "History"
	_history.set_anchors_preset(PRESET_FULL_RECT)
	_history.hide()
	add_child(_history)
	var shade := ColorRect.new()
	shade.color = Color("040a14ce")
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_history.hide()
	)
	_history.add_child(shade)
	_paper.size = Vector2(1180,792)
	_history.add_child(_paper)
	_paper.draw.connect(_draw_paper)
	Art.label(_paper,Rect2(94,29,500,63),38,Art.GOLD,"对话回顾")
	var close := Art.button(_paper,Rect2(953,30,174,60),"返回对话")
	close.name = "Back"
	close.focus_mode = FOCUS_NONE
	close.pressed.connect(_history.hide)
	_scroll.position = Vector2(56,135)
	_scroll.size = Vector2(1070,598)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_paper.add_child(_scroll)
	_entries.add_theme_constant_override("separation",22)
	_entries.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_entries)

func _draw_paper() -> void:
	Art.plate(_paper,Rect2(Vector2.ZERO,_paper.size))
	Art.star(_paper,Vector2(60,61),20)
	_paper.draw_line(Vector2(53,112),Vector2(1127,112),Art.BRASS,1.4)

func _open_review() -> void:
	if _lines.is_empty(): return
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	for i in _lines.size():
		var item := _lines[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",24)
		_entries.add_child(row)
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(112,112)
		pic.texture = item.face
		row.add_child(pic)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(words)
		Art.label(words,Rect2(),28,Art.GOLD,item.speaker)
		var text: String = item.body
		if i==_lines.size()-1 and body.visible_characters>=0:
			text = text.left(body.visible_characters)+"…"
		var line := Art.label(words, Rect2(), 30, Art.IVORY, text)
		line.add_theme_font_override("font", Art.STORY_FACE)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_constant_override("line_spacing", 10)
	_history.show()
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func intercept(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_H:
		if _history.visible: _history.hide()
		else: _open_review()
		get_viewport().set_input_as_handled()
		return true
	if _history.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			_history.hide()
			get_viewport().set_input_as_handled()
		return true
	if event is InputEventMouseButton:
		return _review.get_global_rect().has_point(event.position) or skip.get_global_rect().has_point(event.position)
	if event is InputEventScreenTouch:
		return _review.get_global_rect().has_point(event.position) or skip.get_global_rect().has_point(event.position)
	return false
