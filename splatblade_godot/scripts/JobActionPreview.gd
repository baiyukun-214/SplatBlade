extends Button
## A single pass through the equipped job's actual combat strip. No battle
## instance, command, purchase or save request runs when this is replayed.
const Art := preload("res://scripts/ExpeditionArt.gd")
const STOPS := [.11, .24, .53, .85, 1.04, 1.29]
var sheet: Texture2D
var ink: Color
var cell := 0
var elapsed := 0.

func _init(texture: Texture2D, tint: Color) -> void:
	name = "JobPreview"
	sheet = texture
	ink = tint
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state: String in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	pressed.connect(replay)

func replay() -> void:
	elapsed = 0.
	cell = 0
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	var index := 0
	while index < STOPS.size() and elapsed >= STOPS[index]:
		index += 1
	if index == STOPS.size():
		index = 2
		set_process(false)
	if cell != index:
		cell = index
		queue_redraw()

func _draw() -> void:
	var source := Vector2(sheet.get_width()/float(TacticsSpriteAnimator.JOB_FRAMES),sheet.get_height())
	var k := minf((size.x-6.)/source.x,(size.y-63.)/source.y)
	var base := Vector2(size.x*.5,size.y-65.)
	var box := Rect2((base-Vector2(source.x*.5,source.y)*k).round(),(source*k).round())
	draw_set_transform(base,0.,Vector2(1.,.19))
	draw_circle(Vector2.ZERO,k*36.,Color("040d1ac4"))
	draw_arc(Vector2.ZERO,k*39.,0.,TAU,64,Color(ink,.6),3.,true)
	draw_set_transform(Vector2.ZERO,0.)
	draw_texture_rect_region(sheet,box,Rect2(Vector2(cell*source.x,0),source))
	var panel := Rect2(Vector2(size.x*.5-105.,size.y-47.),Vector2(210,45))
	Art.plate(self,panel,Color("102737") if not button_pressed else Color("285064"),Color(ink,.72),10.)
	var p := panel.position + Vector2(29,22)
	draw_arc(p,10.,-PI*.75,PI*.94,28,ink,2.5,true)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-11,-1),p+Vector2(-11,-13),p+Vector2(0,-7)]),ink)
	Art.caption(self,"重播动作",Rect2(panel.position+Vector2(48,0),Vector2(147,45)),24,Art.IVORY)
