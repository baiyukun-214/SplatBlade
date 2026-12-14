extends Control
## The three wheels share the adjacent spindle. Counts are not wrapped when
## animating so the last quarter turn never rewinds by three steps.
const Art := preload("res://scripts/ExpeditionArt.gd")
const Road := preload("res://scripts/SunkenCauseway.gd")
signal finished(lit:bool)
signal rotated(positions:Array, index:int)
var card := Control.new()
var inputs: Array[Button] = []
var positions := Road.INITIAL.duplicate()
var steps := 0
var closed := false
var reset: Button
var back: Button

func _ready() -> void:
	name="CausewayPanel"
	add_to_group("exploration_modal")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(card)
	card.size=Vector2(1032,276)
	card.draw.connect(_panel)
	back=Art.button(card,Rect2(868,23,132,52),"离开",22)
	reset=Art.button(card,Rect2(714,23,134,52),"复位",22)
	back.pressed.connect(_finish.bind(false))
	reset.pressed.connect(_reset)
	for i in 3:
		var b:=Art.button(card,Rect2(32+i*326,104,314,101),"")
		b.draw.connect(_dial.bind(b,i))
		b.pressed.connect(_turn.bind(i))
		inputs.append(b)
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active:inputs[0].grab_focus()

func _layout() -> void:
	var k:=minf(1.,minf((size.x-72.)/card.size.x,size.y/930.))
	card.scale=Vector2.ONE*k
	card.position=Vector2((size.x-k*card.size.x)*.5,size.y-k*card.size.y-maxf(26.,MobileTouchOverlay._pad_bottom))

func _draw() -> void:
	Art.wash(self,Rect2(0,size.y*.57,size.x,size.y*.43),Color("08183200"),Color("061227e8"),true)

func _panel() -> void:
	Art.plate(card,Rect2(Vector2.ZERO,card.size),Color("0a1b2cf7"),Art.BRASS,16.)
	Art.caption(card,"沉桥引灯",Rect2(37,20,205,58),36,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(card,"两针一组，顺时针转九十度。让三针朝上。",Rect2(222,26,486,50),23,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	var detail := "航灯亮起后，每道伤人的冰潮会留下一格金色避风处。"
	if steps>=6: detail="露娜   ·   试试先复位。左边转两次，再拨右边。"
	if closed: detail="三灯归位   ·   沉桥的路亮了"
	Art.caption(card,detail,Rect2(30,215,972,44),22,Art.MINT if closed else Art.MUTED)

func _dial(b:Button,i:int) -> void:
	for k in 2:
		var j: int=(i+k)%3
		var p:=Vector2(178+k*79,50)
		var d:=Vector2.UP.rotated(positions[j]*PI*.5)
		var color:=Art.MINT if positions[j]%4==0 else Art.GOLD
		b.draw_arc(p,28,0,TAU,32,Color(color,.58),2,true)
		b.draw_line(p-d*10,p+d*18,color,4,true)
		for side:float in [-1.,1.]:
			b.draw_line(p+d*18,p+d*7+d.orthogonal()*side*7,color,3,true)
		Art.star(b,p-Vector2(0,29),5.,Art.MINT)
	var label: String=["左 · 中","中 · 右","右 · 左"][i]
	if not MobileTouchOverlay.mobile_active: label=str(i+1)+"   "+label
	Art.caption(b,label,Rect2(4,20,135,61),24,Art.IVORY)

func _input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		_finish(false)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1,KEY_2,KEY_3:_turn(event.keycode-KEY_1)
			KEY_ESCAPE:_finish(false)
			KEY_R:_reset()
			_:return
	else:return
	get_viewport().set_input_as_handled()

func _refresh(index:int) -> void:
	rotated.emit(positions,index)
	for b in inputs:b.queue_redraw()
	card.queue_redraw()

func _reset() -> void:
	if closed:return
	positions=Road.INITIAL.duplicate()
	steps=0
	_refresh(-1)

func _turn(i:int) -> void:
	if closed:return
	positions[i]+=1
	positions[(i+1)%3]+=1
	steps+=1
	_refresh(i)
	if positions.all(func(n):return n%4==0):
		_finish(true)

func _finish(lit:bool) -> void:
	if closed:return
	closed=true
	if lit:
		for b in inputs+[back,reset]:b.disabled=true
		card.queue_redraw()
		await get_tree().create_timer(.57).timeout
	finished.emit(lit)
	queue_free()
