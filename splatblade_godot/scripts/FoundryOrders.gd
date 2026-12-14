extends Control
## Field orders use a shared safe area, but an action button exists only in the furnace.
const Art:=preload("res://scripts/ExpeditionArt.gd")
const COLD:=Color("93ebe2")
var bell:Button
var panel:=Control.new()
var crews:=0
var cooling:=false
var warning:=false
var boss:=false
var ready_to_call:=false
var _notice:=""
var _serial:=0

func report(text:String) -> void:
	_serial+=1
	var current:=_serial
	_notice=text
	bell.queue_redraw()
	await get_tree().create_timer(1.3).timeout
	if current==_serial:
		_notice=""
		bell.queue_redraw()

func install(in_furnace:bool) -> void:
	boss=in_furnace
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	panel.mouse_filter=MOUSE_FILTER_IGNORE
	panel.size=Vector2(408,120)
	add_child(panel)
	if boss:
		bell=Art.button(panel,Rect2(Vector2.ZERO,panel.size),"")
		bell.focus_mode=FOCUS_NONE
		bell.draw.connect(_paint.bind(bell))
	else:
		panel.draw.connect(_paint.bind(panel))
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var scale_by:=minf(1.,size.x/1810.)
	panel.scale=Vector2.ONE*scale_by
	if boss:
		panel.position=Vector2(maxf(32.,MobileTouchOverlay._pad_left),size.y-296.*scale_by-MobileTouchOverlay._pad_bottom)
	else:
		panel.position=Vector2(size.x-maxf(32.,MobileTouchOverlay._pad_right)-panel.size.x*scale_by,27.)

func refresh(total:int,cold:=false,charged:=false,enabled:=false) -> void:
	crews=total
	cooling=cold
	warning=charged
	ready_to_call=enabled and crews>0 and (warning or not cooling)
	if boss:
		bell.disabled=not ready_to_call
		bell.queue_redraw()
	else: panel.queue_redraw()

func _paint(c:Control) -> void:
	var tint:=COLD if (boss or crews==2) else Art.GOLD
	if boss and warning: tint=Color("ffb587")
	if not boss:
		Art.plate(c,Rect2(Vector2.ZERO,c.size),Color("101b26f9"),tint,16.)
	for i in 2:
		var p:=Vector2(33+40*i,34)
		Art.star(c,p,16.,tint if i<crews else Color("677076"))
	var title:="抢救矿工   %d / 2"%crews
	var detail:="停上两块金盘，再击败监矿官"
	if crews==1: detail="再升一笼   ·   已获一次熔炉支援"
	if crews==2: detail="击败监矿官即可撤离"
	if boss:
		title="回流阀   ·   %d 次"%crews
		detail="冷却八处炉栅   ·   不耗行动"
		if warning: detail="立即打断十字斩   ·   不耗行动"
		elif cooling: detail="炉栅已冷却   ·   等待十字斩蓄力"
		if crews==0: detail="矿工已撤离" if not cooling else "炉栅已冷却   ·   支援已用完"
		if ready_to_call and not MobileTouchOverlay.mobile_active: title+="    [ V ]"
	if _notice!="": detail=_notice
	Art.caption(c,title,Rect2(105,8,286,52),27,tint,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(c,detail,Rect2(18,60,372,43),22,Art.IVORY if not boss or ready_to_call else Art.MUTED)
