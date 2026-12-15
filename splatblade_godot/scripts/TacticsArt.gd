extends "res://scripts/ExpeditionArt.gd"
const Focus := preload("res://scripts/CombatFocus.gd")
## The same command vocabulary is used from the bridge to the dragon.
const SKY := Color("91e5ff")
const CORAL := Color("ff927c")
const SHADOW := Color("07111ffa")

static func clear_button(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,empty)

static func diamond(c: CanvasItem, p: Vector2, r: float, tint: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.76,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.76]),tint)

static func portrait(c: CanvasItem, p: Vector2, radius: float, tex: Texture2D, crop: Rect2, trim: Color) -> void:
	c.draw_circle(p,radius+4.,SHADOW)
	c.draw_circle(p,radius,trim.darkened(.72))
	if tex:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		if not crop.has_area(): crop=Rect2(Vector2.ZERO,tex.get_size())
		for i in 48:
			var d := Vector2.from_angle(TAU*i/48.)
			points.append(p+d*radius)
			uv.append((crop.get_center()+d*crop.size*.5)/tex.get_size())
		c.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,tex)
	c.draw_arc(p,radius,0,TAU,64,trim,2.,true)

static func status(c: Control, u: Dictionary, tex: Texture2D, crop: Rect2, role: String) -> void:
	if u.is_empty(): return
	var ally: bool = u.team=="player"
	var tint := MINT if ally else CORAL
	var hp := clampf(float(u.hp)/maxi(1,u.max_hp),0.,1.)
	if ally and hp<=.25: tint=CORAL
	var p := Vector2(72,69)
	plate(c,Rect2(32,4,426,130),Color("0b1829f7"),BRASS,20.)
	compass(c,p,72.,BRASS)
	portrait(c,p,61.,tex,crop,GOLD)
	star(c,p+Vector2(-52,45),12.,GOLD)
	var title := str(u.name).trim_prefix("猎星队长 ")
	var split := 158.+minf(title.length()*32.,158.)
	caption(c,title,Rect2(155,10,split-153,44),32,IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	caption(c,role,Rect2(split+5,16,431-split,35),20,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	caption(c,"HP",Rect2(155,49,46,34),21,tint,HORIZONTAL_ALIGNMENT_LEFT)
	caption(c,"%d / %d"%[u.hp,u.max_hp],Rect2(218,46,215,37),25,IVORY,HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(Rect2(155,83,278,9),Color("43505c"))
	if hp>0.: wash(c,Rect2(155,83,278*hp,9),tint.darkened(.4),tint)
	for i in 3:
		c.draw_line(Vector2(224.5+i*69.5,83),Vector2(224.5+i*69.5,92),INK,2.)
	if ally:
		caption(c,"SP",Rect2(155,94,46,33),21,SKY,HORIZONTAL_ALIGNMENT_LEFT)
		var count := int(u.max_sp)
		for i in count:
			var center := Vector2(212.+i*minf(28.,125./maxi(1,count-1)),111)
			diamond(c,center,11.,SKY if i<u.sp else Color("4e6472"))
			diamond(c,center,6.,IVORY if i<u.sp else INK)
		if u.has("focus"):
			var primed := Focus.ready(u)
			var glow := GOLD if primed else SKY
			var value := "暴击就绪" if primed else "专注 %d" % u.focus
			caption(c,value,Rect2(341,93,95,34),20,glow,HORIZONTAL_ALIGNMENT_RIGHT)
			if primed or u.focus > 0: c.draw_arc(p,63.,-PI*.5,TAU*(1. if primed else u.focus*.01)-PI*.5,72,glow,4.0,true)
			if primed: star(c,p+Vector2(46,44),15.,GOLD)
		else:
			caption(c,"%d / %d"%[u.sp,count],Rect2(345,94,88,33),22,SKY,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		caption(c,"移动 %d    ·    射程 %d"%[u.move,u.atk_range],Rect2(155,94,278,33),21,tint,HORIZONTAL_ALIGNMENT_LEFT)

static func command(b: Button, icon: Texture2D, title: String, detail: String, key: String, active: bool, special := false, ring := false) -> void:
	var lit := not b.disabled and (active or b.is_hovered() or b.button_pressed)
	var w := b.size.x
	var h := b.size.y
	var accent := (GOLD if special else SKY) if lit or special else MUTED
	var fill := Color("523921") if special and lit else Color("1d475e") if lit else Color("231f24f7") if special else Color("0c1929f7")
	var path := outline(Rect2(Vector2.ZERO,b.size),15.)
	b.draw_colored_polygon(outline(Rect2(Vector2.ZERO,b.size).grow(3.),17.),Color("060e17bc"))
	b.draw_colored_polygon(path,fill)
	wash(b,Rect2(8,9,w-16,h-18),Color(accent,.13 if lit else .055),Color(accent,0.),true)
	b.draw_polyline(path,accent if lit or special else Color("716854"),2. if lit else 1.4,true)
	if active:
		b.draw_line(Vector2(16,1),Vector2(w-16,1),accent,4.,true)
		diamond(b,Vector2(w*.5,0),12.,accent)
		diamond(b,Vector2(w*.5,0),6.,INK)
	var pivot := Vector2(41,h*.40)
	if special:
		b.draw_circle(pivot,29.,Color("142037"))
		b.draw_arc(pivot,29.,0,TAU,52,BRASS,1.5,true)
		star(b,pivot+Vector2(-22,-20),7.,GOLD)
	if ring:
		star(b,pivot,20.,GOLD)
	elif icon:
		var ratio := icon.get_size()/maxf(icon.get_width(),icon.get_height())
		var dims := ratio*(55. if special else 52.)
		b.draw_texture_rect(icon,Rect2(pivot-dims*.5,dims),false)
	caption(b,title,Rect2(69,10,w-80,h*.52),28,IVORY)
	var show_key := not MobileTouchOverlay.mobile_active and not key.is_empty()
	if show_key:
		b.draw_rect(Rect2(23,h-42,32,29),Color(accent,.16))
		caption(b,key,Rect2(23,h-43,32,29),21,accent)
	var left := 59. if show_key else 10.
	caption(b,detail,Rect2(left,h-49,w-left-10,42),22,accent)
