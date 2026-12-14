extends Control
## Visible cadence and distinct sounds. No timed input or hearing requirement.
signal finished(aligned: bool)
signal sounded(index: int)
const Art := preload("res://scripts/ExpeditionArt.gd")
const NOTES := [0,1,0]
var slab := Control.new()
var keys: Array[Button]=[]
var progress := 0
var mistake := false
var closed := false

func _ready() -> void:
	name="ThreeEchoes"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group("exploration_modal")
	add_child(slab)
	slab.size=Vector2(1056,336)
	slab.draw.connect(_paint)
	var exit_key := Art.button(slab,Rect2(873,20,148,62),"离开",24)
	exit_key.pressed.connect(close.bind(false))
	for i in 2:
		var key := Art.button(slab,Rect2(43+i*493,200,475,98),"")
		key.draw.connect(_paint_key.bind(key,i))
		key.pressed.connect(sound.bind(i))
		keys.append(key)
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active: keys[0].grab_focus()

func _layout() -> void:
	var k := minf(1.,minf((size.x-96.)/slab.size.x,size.y/770.))
	slab.scale=Vector2.ONE*k
	slab.position=Vector2((size.x-slab.size.x*k)*.5,size.y-slab.size.y*k-maxf(40.,MobileTouchOverlay._pad_bottom))

func _paint_key(key: Button,i: int) -> void:
	var tone := Art.GOLD if i==0 else Art.MINT
	Art.compass(key,Vector2(58,49),32.,Color(tone,.6))
	Art.star(key,Vector2(58,49),17.,tone)
	var label := "敲响星铁   ·   低音" if i==0 else "拨动冰晶   ·   高音"
	Art.caption(key,label,Rect2(95,16,298,66),28,tone)
	if not MobileTouchOverlay.mobile_active:
		Art.caption(key,str(i+1),Rect2(395,26,51,46),25,Art.IVORY)

func _paint() -> void:
	Art.plate(slab,Rect2(Vector2.ZERO,slab.size),Color("0c192afa"),Art.BRASS,25.)
	Art.caption(slab,"双岛星盘    /    第三声",Rect2(46,23,429,60),32,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	for i in 3:
		var center := Vector2(551+95*i,54)
		if i<2: slab.draw_line(center+Vector2(22,0),center+Vector2(73,0),Art.BRASS,2.)
		var tint := Art.GOLD if NOTES[i]==0 else Art.MINT
		Art.star(slab,center,20.,tint if i<progress else Color("495569"))
		if i==progress: slab.draw_arc(center,26.,0.,TAU,32,Art.IVORY,2.,true)
	var line := "米娅把耳朵贴在盘面上。「两下沉沉的铁响，冰裂声夹在中间。」"
	if mistake: line="莱拉摇了摇头。「先敲星铁，让冰晶答一声，再敲一次星铁。」"
	if progress==3: line="圆环咬合。北边的两束护光，随着第三声一起暗了下去。"
	Art.caption(slab,line,Rect2(44,92,968,55),27,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(slab,"依次奏出三响    ·    合印后，古龙首轮失去晶卫护盾",Rect2(44,145,968,38),22,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close(false)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_1,KEY_2]:
		get_viewport().set_input_as_handled()
		sound(0 if event.physical_keycode==KEY_1 else 1)

func sound(index: int) -> void:
	if closed or progress==3: return
	sounded.emit(index)
	mistake=NOTES[progress]!=index
	progress=0 if mistake else progress+1
	slab.queue_redraw()
	if progress==3:
		for key in keys: key.disabled=true
		await get_tree().create_timer(.82).timeout
		close(true)

func close(solved: bool) -> void:
	if closed: return
	closed=true
	finished.emit(solved or progress==3)
	queue_free()
