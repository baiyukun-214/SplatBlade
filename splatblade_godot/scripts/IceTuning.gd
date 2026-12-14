extends Control
signal chosen(tone:String)
const Art:=preload("res://scripts/ExpeditionArt.gd")
var card:=Control.new()
var choices:Array[Button]=[]
var _closed:=false
var _clock:=0.
var _heard:=0

func _ready() -> void:
	name="IceTuning"
	add_to_group("exploration_modal")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(card)
	card.size=Vector2(1176,336)
	card.draw.connect(_panel)
	var back:=Art.button(card,Rect2(969,29,168,54),"离开",23)
	back.pressed.connect(_choose.bind(""))
	for i in 2:
		var b:=Art.button(card,Rect2(37+557*i,157,543,128),"")
		b.draw.connect(_option.bind(b,i))
		b.pressed.connect(_choose.bind("harbor" if i==0 else "echo"))
		choices.append(b)
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active:choices[0].grab_focus()

func _layout() -> void:
	var k:=minf(1.,minf((size.x-88.)/card.size.x,size.y/1012.))
	card.scale=Vector2.ONE*k
	card.position=Vector2((size.x-k*card.size.x)*.5,size.y-k*card.size.y-maxf(22.,MobileTouchOverlay._pad_bottom))

func _process(delta:float) -> void:
	_clock+=delta
	var count:=mini(3,1+int(_clock/.34))
	if _heard!=count:
		_heard=count
		card.queue_redraw()
	if count==3:set_process(false)

func _draw() -> void:
	Art.wash(self,Rect2(0,size.y*.48,size.x,size.y*.52),Color("08183200"),Color("061227df"),true)

func _panel() -> void:
	Art.plate(card,Rect2(Vector2.ZERO,card.size),Color("0a1e30f9"),Art.BRASS,19.)
	Art.caption(card,"听冰台   ·   露娜的调音谱",Rect2(45,21,618,68),34,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	for i in 3:
		Art.star(card,Vector2(790.+49.*i,57),15.,Art.MINT if i<_heard else Color("435360"))
	var verse:="露娜说，祖母在背面刻了一行字。『冰潮涌来时，把最后一声留给谁？』"
	if GameState.flags.get("mine_early_crews",0)>0:
		verse="巴尔多把耳朵贴上铜管。『和矿井里一样，前两声是问路。第三声，咱们来回。』"
	Art.caption(card,verse,Rect2(46,84,1080,57),25,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(card,"出发前可以改调   ·   白羽只会回应第一道冰潮",Rect2(32,285,1112,44),21,Art.MUTED)

func _option(b:Button,i:int) -> void:
	var col:=Art.MINT if i==0 else Color("ffbf83")
	var center:=Vector2(58,63)
	Art.compass(b,center,36.,Color(col,.59))
	if i==0:Art.star(b,center,23.,col)
	else:
		for j in 3:b.draw_arc(center,float(9+7*j),-1.82,1.82,18,col,3.,true)
	var title:="归巢   ·   护住同伴" if i==0 else "回潮   ·   反击守望者"
	if not MobileTouchOverlay.mobile_active:title=str(i+1)+"     "+title
	Art.caption(b,title,Rect2(116,10,413,54),27,col,HORIZONTAL_ALIGNMENT_LEFT)
	var detail:="首波不受伤，潮线上的队员恢复 12 HP" if i==0 else "守望者损失 28 HP，队员仍需避开潮线"
	Art.caption(b,detail,Rect2(105,63,430,47),22,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	match event.keycode:
		KEY_1:_choose("harbor")
		KEY_2:_choose("echo")
		KEY_ESCAPE:_choose("")
		_:return
	get_viewport().set_input_as_handled()

func _choose(tone:String) -> void:
	if _closed:return
	_closed=true
	chosen.emit(tone)
	queue_free()
