extends Control
## The pair of choices is ordered to match the physical lamp and bell on the rail.
signal selected(value: String)
const Art := preload("res://scripts/ExpeditionArt.gd")
var plate := Control.new()
var choices: Array[Button]=[]
var _done:=false

func _ready() -> void:
	name="BridgeReply"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group("exploration_modal")
	plate.size=Vector2(1152,281)
	add_child(plate)
	plate.draw.connect(_paint)
	for i in 2:
		var b:=Art.button(plate,Rect2(36+551*i,127,528,113),"")
		b.draw.connect(_option.bind(b,i))
		b.pressed.connect(_pick.bind(i))
		choices.append(b)
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active: choices[0].grab_focus()

func _layout() -> void:
	var left := maxf(24.,MobileTouchOverlay._pad_left)
	var right := maxf(24.,MobileTouchOverlay._pad_right)
	var usable := size.x-left-right
	var k:=minf(1.,minf(usable/plate.size.x,size.y/822.))
	plate.scale=Vector2.ONE*k
	plate.position=Vector2(left+(usable-plate.size.x*k)*.5,size.y-plate.size.y*k-maxf(36.,MobileTouchOverlay._pad_bottom))

func _draw() -> void:
	Art.wash(self,Rect2(0,size.y*.48,size.x,size.y*.52),Color("04112600"),Color("04111ad9"),true)

func _paint() -> void:
	Art.plate(plate,Rect2(Vector2.ZERO,plate.size),Color("0b1826fa"),Art.BRASS,24.)
	Art.star(plate,Vector2(54,43),15.)
	Art.caption(plate,"渡口来信    /    要怎样回答河上的人？",Rect2(82,12,902,60),31,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(plate,"米娅听见了桥底的敲击。密令背面有两行小字，亮灯引路，鸣钟示警。",Rect2(37,66,1078,47),26,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(plate,"本场护送生效    ·    回信将送往红铁镇",Rect2(64,241,1024,35),19,Art.MUTED)

func _option(b: Button,i: int) -> void:
	var tint:=Art.GOLD if i==0 else Art.MINT
	var key:=Vector2(57,57)
	Art.compass(b,key,32.,Color(tint,.64))
	if MobileTouchOverlay.mobile_active:
		if i==0:
			b.draw_arc(key+Vector2.UP*10,8,PI,TAU,12,tint,3.,true)
			b.draw_rect(Rect2(key-Vector2(10,10),Vector2(20,21)),tint,false,3.)
			Art.star(b,key,7.,tint)
			b.draw_line(key+Vector2(-12,15),key+Vector2(12,15),tint,3.)
		else:
			b.draw_circle(key+Vector2.DOWN*12,4.,tint)
			b.draw_arc(key+Vector2.UP*3,10.,PI,TAU,12,tint,3.,true)
			b.draw_polyline(PackedVector2Array([key+Vector2(-10,-4),key+Vector2(-14,9),key+Vector2(14,9),key+Vector2(10,-4)]),tint,3.,true)
	else: Art.caption(b,str(i+1),Rect2(36,36,42,42),27,tint)
	Art.caption(b,"亮灯    ·    照出西边的渡口" if i==0 else "鸣钟    ·    让船夫撤离" ,Rect2(111,11,393,45),28,tint,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(b,"米娅每次移动多走 1 格" if i==0 else "莱拉的苍雷术射程增加 1 格",Rect2(112,55,390,44),24,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if k in [KEY_1,KEY_2]:
			get_viewport().set_input_as_handled()
			_pick(0 if k==KEY_1 else 1)

func _pick(index: int) -> void:
	if _done: return
	_done=true
	selected.emit("lamp" if index==0 else "bell")
	queue_free()
