extends Control
## A single safe-area-aware layout. Draw only when the turn, intent or hovered cell changes.
const Art := preload("res://scripts/TacticsArt.gd")
const RED := Color("ff9d82")
const SKY := Color("98e3ff")
const WIDTHS := [164.,164.,204.,182.,220.]
const Header := preload("res://scripts/BridgeTurnHeader.gd")
const KEYS := ["1","2","3","4","5"]
var commands: Array[Button] = []
var order: Array[Dictionary] = []
var actor: Dictionary = {}
var boss: Dictionary = {}
var round_number := 1
var phase := 1
var knocks := 0
var danger := ""
var instruction := ""
var shield := ""
var can_chime:=false
var chimes_ready:=false
var folio := ""
var bonus := ""
var forecast := ""
const FORECAST_WIDTH := 510.
const FORECAST_PX := 25
var forecast_lines := PackedStringArray()
var mode := ""
var moved := false
var power := 0
var retreat := Button.new()
var buttons := Control.new()
var intel := preload("res://scripts/TacticalIntel.gd").new()
var _faces := Control.new()
var _icons: Dictionary
var _side := 30.
var _bottom := 30.
var _factor := 1.

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	buttons.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(buttons)
	retreat.name = "Retreat"
	Art.clear_button(retreat)
	retreat.size = Vector2(142.,94.)
	retreat.hide()
	retreat.draw.connect(func():
		Art.plate(retreat,Rect2(Vector2.ZERO,retreat.size),Color("192638fa") if not retreat.button_pressed else Color("463328"),Art.BRASS,16.)
		Art.caption(retreat,"撤回",Rect2(Vector2.ZERO,retreat.size),29,Art.IVORY)
	)
	add_child(retreat)
	_faces.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_faces)
	add_child(intel)
	resized.connect(_layout)

func setup(icons: Dictionary, callbacks: Array) -> void:
	_icons = icons
	for i in callbacks.size():
		var btn := Button.new()
		Art.clear_button(btn)
		btn.size = Vector2(WIDTHS[i],116.)
		btn.draw.connect(_draw_button.bind(btn,i))
		btn.mouse_entered.connect(btn.queue_redraw)
		btn.mouse_exited.connect(btn.queue_redraw)
		btn.button_down.connect(btn.queue_redraw)
		btn.button_up.connect(btn.queue_redraw)
		btn.pressed.connect(callbacks[i])
		commands.append(btn)
		buttons.add_child(btn)
	buttons.hide()
	_layout()

func refresh_order() -> void:
	intel.set_units(order)
	for i in order.size():
		var id := str(order[i].id)
		var b := _faces.get_node_or_null("TurnCard_"+id) as Button
		if not b:
			b = Button.new()
			b.name = "TurnCard_"+id
			Art.clear_button(b)
			b.size = Vector2(51.,77.)
			intel.bind_card(b,id)
			_faces.add_child(b)
		b.position.x=80.+i*51.
		b.show()
	for b in _faces.get_children():
		if not intel._units.has(str(b.name).trim_prefix("TurnCard_")): b.hide()
	queue_redraw()

func _layout() -> void:
	_side = maxf(26.,maxf(MobileTouchOverlay._pad_left,MobileTouchOverlay._pad_right))
	_bottom = maxf(24.,MobileTouchOverlay._pad_bottom)
	_factor = clampf((size.x-_side*2.)/1660.,.1,1.)
	_faces.scale = Vector2.ONE*_factor
	_faces.position = Vector2(_side,22.)
	intel.scale = Vector2.ONE*_factor
	intel.position = Vector2(_side,22.+140.*_factor)
	var x := 0.
	for b in commands:
		if b.visible:
			b.position.x = x
			x += b.size.x+10.
	# 458 logical pixels for the actor, then a gap before attack commands.
	retreat.scale = Vector2.ONE*_factor
	retreat.position = Vector2(_side+487.*_factor,size.y-_bottom-109.*_factor)
	buttons.size = Vector2(maxf(0.,x-10.),116.)
	buttons.scale = Vector2.ONE*_factor
	buttons.position = Vector2(size.x-_side-buttons.size.x*_factor,size.y-_bottom-120.*_factor)
	queue_redraw()

func update_commands(enabled: bool, next_mode: String) -> void:
	intel.close()
	mode = next_mode
	buttons.visible = enabled
	retreat.visible = enabled
	if enabled:
		for btn in commands: btn.queue_redraw()
	_layout()

func preview(value: String) -> void:
	if forecast != value:
		forecast = value
		forecast_lines.clear()
		# Keep each effect and its number together at a readable size.
		var line := ""
		for part in value.split("   ",false):
			var next := part if line.is_empty() else line+"  "+part
			if not line.is_empty() and Art.FACE.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,FORECAST_PX).x > FORECAST_WIDTH:
				forecast_lines.append(line)
				line = part
			else:
				line = next
		if not line.is_empty(): forecast_lines.append(line)
		queue_redraw()

func _draw_button(b: Button, i: int) -> void:
	if actor.is_empty(): return
	var k: String = ["move","attack","skill","wait","dragon"][i]
	var current := mode == k and not b.disabled
	var ring := k=="wait" and can_chime
	var icon: Texture2D = _icons.get(k)
	if i==2: icon = actor.get("path_icon",_icons.get(actor.id,icon))
	var title: String = ["移动","普攻",actor.skill_name,"待机","龙契"][i]
	if ring:title="鸣星"
	if i==0 and moved: title="重选"
	var detail: String = ["步数 %d"%actor.move,"射程 %d"%actor.atk_range,"2 SP","结束","2 SP"][i]
	if i==0 and moved:
		detail="撤回移动"
	if ring:detail="一响 · 结束"
	if i==2: detail+=" · %d 格"%actor.skill_range
	if k=="dragon":
		detail+=" · Lv.%d"%GameState.dragon_pact_level
		match GameState.flags.get("rift_beacon",""):
			"flare": detail="2 SP · 伤+12"
			"lantern": detail="2 SP · 疗+15"
	if current and k!="move": detail="再次点击取消"
	Art.command(b,icon,title,detail,KEYS[i],current,ring or k=="dragon",ring)
	b.self_modulate = Color("989fb4e2") if b.disabled else Color.WHITE

func _face(u: Dictionary, p: Vector2, r: float, active: bool) -> void:
	var tint := Art.MINT if u.team=="player" else RED
	Art.portrait(self,p,r,u.face,Header.CROPS.get(u.id,Rect2()),Art.GOLD if active else tint)
	draw_rect(Rect2(p.x-r*.8,p.y+r-3.,r*1.6,5.),Art.SHADOW)
	draw_rect(Rect2(p.x-r*.8,p.y+r-2.,r*1.6*clampf(float(u.hp)/maxi(1,u.max_hp),0.,1.),3.),tint)
	if active: Art.star(self,p+Vector2(0,r),8.,Art.GOLD)

func _meter(r: Rect2, unit: Dictionary, tint: Color) -> void:
	draw_rect(r,Color("050d18"))
	var frac := clampf(float(unit.hp)/float(unit.max_hp),0.,1.)
	Art.wash(self,Rect2(r.position,Vector2(r.size.x*frac,r.size.y)),tint.darkened(.32),tint)
	for i in range(1 if unit.is_dragon else 3):
		var x := r.position.x+r.size.x*(i+1)*(.5 if unit.is_dragon else .25)
		draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),Art.INK,2.)

func _draw() -> void:
	if actor.is_empty(): return
	var w := (size.x-_side*2.)/_factor
	var h := (size.y-_bottom-22.)/_factor
	draw_set_transform(Vector2(_side,22.),0,Vector2.ONE*_factor)
	var queue_width := maxf(340.,114.+order.size()*51.)
	var acting: bool = actor.team=="player" and buttons.visible
	var show_bonus: bool = acting and not bonus.is_empty() and not boss.is_empty()
	Art.plate(self,Rect2(0,0,queue_width,128 if show_bonus else 82),Color("0c1a2af3"))
	Art.caption(self,"回合",Rect2(8,6,68,28),20,Art.MUTED)
	Art.caption(self,"%02d"%round_number,Rect2(8,29,68,46),33,Art.GOLD)
	for i in order.size():
		_face(order[i],Vector2(106.+i*51.,39),29. if i==0 else 22.,i==0)
	if not boss.is_empty():
		var x := w*.5-275.
		Art.plate(self,Rect2(x,0,550,135 if shield!="" and acting else 90),Color("0d192bf5"))
		Art.compass(self,Vector2(x+48,45),32.,Color("997748"))
		draw_circle(Vector2(x+48,45),20.,Art.INK)
		Art.caption(self,"I" if phase==1 else "II",Rect2(x+23,20,50,50),27,Art.GOLD)
		Art.caption(self,"星穹古龙   ·   瓦尔哈拉",Rect2(x+90,7,300,43),27,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(self,"%d / %d"%[boss.hp,boss.max_hp],Rect2(x+390,9,132,40),23,SKY,HORIZONTAL_ALIGNMENT_RIGHT)
		_meter(Rect2(x+90,56,431,12),boss,SKY if phase==1 else RED)
		if shield!="" and acting:
			draw_line(Vector2(x+26,83),Vector2(x+524,83),Color("486473"),1.5)
			Art.caption(self,shield,Rect2(x+24,82,502,45),22,SKY)
		if danger!="":
			var tint := Art.MINT if knocks>=3 else RED
			var show_chime: bool = chimes_ready and acting
			Art.plate(self,Rect2(w-449,0,449,150 if show_chime else 106),Color("121c2bf9"),tint)
			if show_chime:
				draw_line(Vector2(w-425,99),Vector2(w-24,99),Color(Art.BRASS,.56),1.5)
				Art.star(self,Vector2(w-412,122),14.,Art.GOLD)
				var hint := "鸣星可打断龙息" if can_chime and knocks==2 else "鸣星加一响，结束行动" if can_chime else "金星格可鸣星，全队每轮一次"
				if folio!="": hint = folio
				Art.caption(self,hint,Rect2(w-384,99,355,45),22,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
			Art.caption(self,danger,Rect2(w-427,9,300,44),26,tint,HORIZONTAL_ALIGNMENT_LEFT)
			Art.caption(self,instruction,Rect2(w-427,53,408,39),22,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
			for i in 3:
				Art.star(self,Vector2(w-104+i*34,32),14.,Art.GOLD if i<knocks else Color("586475"))
	else:
		Art.plate(self,Rect2(w-404,0,404,82))
		Art.caption(self,bonus if bonus!="" else "苍穹裂谷   ·   清除巡游魔物",Rect2(w-385,7,366,66),25,Art.GOLD)
	if show_bonus:
		draw_line(Vector2(24,79),Vector2(queue_width-24,79),Color(Art.BRASS,.53),1.5)
		Art.caption(self,bonus,Rect2(16,77,queue_width-32,45),21,Art.GOLD)
	if forecast!="" and acting:
		var panel_height := 24.+forecast_lines.size()*35.
		var box := Rect2(w-FORECAST_WIDTH-36.,h-136.-panel_height,FORECAST_WIDTH+36.,panel_height)
		Art.plate(self,box)
		for i in forecast_lines.size():
			var row := Rect2(box.position+Vector2(18.,12.+i*35.),Vector2(FORECAST_WIDTH,35.))
			Art.caption(self,forecast_lines[i],row,FORECAST_PX,Art.IVORY if i==0 else Art.GOLD)
	if not actor.is_dragon and (acting or actor.team=="enemy"):
		draw_set_transform(Vector2(_side,size.y-_bottom-138.*_factor),0,Vector2.ONE*_factor)
		Art.status(self,actor,actor.face,Header.CROPS.get(actor.id,Rect2()),"攻击 %d  ·  射程 %d"%[power,actor.atk_range])
	draw_set_transform(Vector2.ZERO,0.)
