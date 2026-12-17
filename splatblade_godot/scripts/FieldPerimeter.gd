extends Control
## Compass, travelling roster and foldable field orders for exploration scenes.
const Art := preload("res://scripts/ExpeditionArt.gd")
const FILIGREE := Color("b78f5a")
const TITLES := ["背包","编队","装备","行程"]
const KEYS := ["B","Tab","C","T"]
const TAGS := ["bag","party","equip","routes"]
const ORE := preload("res://assets/icons/bag_star_iron.png")
var roster := Button.new()
var mission := Button.new()
var guide := Button.new()
signal guide_requested
var drawer := Control.new()
var menu_key := Button.new()
var menu_open := false
var chart := Button.new()
var folded := false
var expanded := false
var _heroes: Array[String] = []
var _portraits: Dictionary = {}
var _player := Vector3.ZERO
var _region := ""
var _objective := ""
const Lamp := preload("res://scripts/TenthLamp.gd")
var _indoor := false
var _field := false
var _left := 32.
var _right := 32.
var _bottom := 28.
signal destination(tab: String)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter=MOUSE_FILTER_IGNORE
	for id: String in ["ash","lyra","mia","baldo","luna"]:
		_portraits[id]=load("res://assets/portraits/portrait_%s.png"%id)
	_button(self,roster,_draw_roster)
	roster.pressed.connect(func(): destination.emit("party"))
	_button(self,mission,_draw_mission)
	mission.pressed.connect(toggle_orders)
	_button(self,guide,_draw_guide)
	guide.name = "ShowTrail"
	guide.pressed.connect(func(): guide_requested.emit())
	guide.hide()
	_button(self, menu_key, _draw_menu_key)
	menu_key.pressed.connect(func():
		menu_open = not menu_open
		_layout()
		menu_key.queue_redraw()
	)
	drawer.mouse_filter=MOUSE_FILTER_IGNORE
	drawer.size=Vector2(514.,82.)
	add_child(drawer)
	for i in TAGS.size():
		var b := Button.new()
		_button(drawer,b,_draw_menu.bind(b,i))
		b.pressed.connect(func():
			close_drawer()
			destination.emit(TAGS[i])
		)
		b.size=Vector2(123,82)
		b.position.x=130.*i
		b.tooltip_text=TITLES[i]+"    "+KEYS[i]
	_button(self,chart,_draw_chart)
	chart.pressed.connect(toggle_map)
	chart.hide()
	resized.connect(_layout)
	refresh()

func _button(parent: Control,b: Button,paint: Callable) -> void:
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.focus_mode=FOCUS_NONE
	for state: String in ["normal","hover","pressed","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(paint)
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	parent.add_child(b)

func safe_area(left: float,right: float,bottom: float) -> void:
	_left=left
	_right=right
	_bottom=bottom
	_layout()

func close_drawer() -> void:
	if menu_open:
		menu_open = false
		_layout()
		menu_key.queue_redraw()

func _draw_guide() -> void:
	Art.plate(guide,Rect2(Vector2.ZERO,guide.size),Color("183641f5"),Art.MINT,15)
	Art.compass(guide,Vector2(48,33),22,Art.MINT)
	Art.star(guide,Vector2(48,33),14,Art.GOLD)
	Art.caption(guide,"指路",Rect2(0,55,96,35),25,Art.IVORY)

func _draw_menu_key() -> void:
	var rect := Rect2(Vector2.ZERO, menu_key.size)
	Art.plate(menu_key, rect, Color("254d62ef") if menu_open else Color("0c1c29ea"), Art.BRASS, 16)
	var c := rect.get_center()
	if menu_open:
		for side in [-1, 1]:
			var arm := Vector2(17, 17 * side)
			menu_key.draw_line(c - arm, c + arm, Art.GOLD, 4)
	else:
		for y in [-14, 0, 14]:
			menu_key.draw_rect(Rect2(c + Vector2(-23, y - 2), Vector2(46, 4)), Art.GOLD)

func _layout() -> void:
	var touch := MobileTouchOverlay.mobile_active
	roster.position=Vector2(_left,23)
	roster.size=Vector2(maxf(324.,_heroes.size()*92.+22.),102 if folded or _indoor else 151)
	var btn_w := 134. if touch else 123.
	var btn_h := 92. if touch else 82.
	var btn_gap := 8. if touch else 7.
	var drawer_w := btn_w * TAGS.size() + btn_gap * (TAGS.size() - 1)
	var mission_w := maxf(514., drawer_w) if touch else 514.
	mission.size=Vector2(287,76) if folded else Vector2(mission_w,118 if touch else 115)
	mission.position=Vector2(size.x-_right-mission.size.x,23)
	menu_key.visible = touch
	if touch:
		roster.size = Vector2(270, 102)
		menu_key.size = Vector2(96, 96)
		menu_key.position = Vector2(size.x - _right - 96, 23)
		mission.size = Vector2(280 if folded else minf(620, size.x - _left - _right - 430), 96)
		mission.position = Vector2(menu_key.position.x - 14 - mission.size.x, 23)
	guide.size = Vector2(96,96)
	guide.position = mission.position - Vector2(108,0)
	if touch and guide.visible and guide.position.x < roster.position.x + roster.size.x + 8:
		var cut := roster.position.x + roster.size.x + 8 - guide.position.x
		guide.position.x += cut
		mission.position.x += cut
		mission.size.x -= cut
	drawer.visible = menu_open if touch else not folded
	drawer.size=Vector2(drawer_w, btn_h)
	var drawer_y := 132. if touch else 149.
	drawer.position=Vector2(size.x-_right-drawer_w, drawer_y)
	for i in drawer.get_child_count():
		var b := drawer.get_child(i) as Button
		if b != null:
			b.size = Vector2(btn_w, btn_h)
			b.position = Vector2((btn_w + btn_gap) * i, 0.0)
			b.queue_redraw()
	chart.size=Vector2(420,247) if expanded else Vector2(247,150)
	chart.position=Vector2(size.x-_right-chart.size.x,size.y-_bottom-chart.size.y)

func toggle_map() -> void:
	expanded=not expanded
	_layout()
	chart.queue_redraw()

func toggle_orders() -> void:
	folded=not folded
	_layout()
	refresh()

func refresh() -> void:
	var scene := get_tree().current_scene
	if not scene: return
	var navigator := scene.get_node_or_null("RedIronDepthsController")
	var can_guide := MobileTouchOverlay.mobile_active and navigator != null
	if guide.visible != can_guide:
		guide.visible = can_guide
		_layout()
	var members: Array[String]=[]
	for id: String in _portraits:
		if GameState.party.get(id,{}).get("recruited",false): members.append(id)
	var rift := scene.scene_file_path.ends_with("act_wilderness_frontier.tscn")
	var inside := scene.scene_file_path.ends_with("act1_town_interior.tscn")
	if _heroes!=members or rift!=_field or _indoor!=inside:
		_indoor=inside
		_heroes=members
		_field=rift
		expanded=false
		_layout()
	chart.visible=_field
	if _field:
		var hero := scene.get_node_or_null("Party/HeroAsh") as Node3D
		if hero: _player=hero.global_position
		chart.queue_redraw()
	_region=GameState.get_scene_label(scene.scene_file_path).replace("·野外","")
	_objective=navigator.route_hint().text if can_guide else GameState.get_active_objective()
	if _indoor:
		_region=Lamp.ROOMS.get(GameState.interior_id,"余烬灯笼旅店")
		_objective=Lamp.objective(GameState.interior_id)
	roster.queue_redraw()
	mission.queue_redraw()

func _draw_roster() -> void:
	if MobileTouchOverlay.mobile_active:
		# One portrait and one health pip per recruited companion.
		var r := Rect2(Vector2.ZERO, roster.size)
		Art.plate(roster, r, Color("0b1c29e5"), Art.BRASS, 16)
		roster.draw_texture_rect(_portraits.ash, Rect2(12, 10, 82, 82), false)
		Art.caption(roster, "旅团   %d人" % _heroes.size(), Rect2(105, 13, 150, 43), 28, Art.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		var dx := 144.0 / maxi(_heroes.size(), 1)
		for i in _heroes.size():
			var id := _heroes[i]
			var maximum := GameState.get_hero_max_hp(id)
			var pct := clampf(float(GameState.party[id].get("cur_hp", maximum)) / maxf(1, maximum), 0, 1)
			var bar := Rect2(106 + i * dx, 65, dx - 5, 11)
			roster.draw_rect(bar, Color("3e5060"))
			bar.size.x *= pct
			roster.draw_rect(bar, Art.MINT if pct > 0.34 else Color("ff825c"))
		return
	var r:=Rect2(Vector2.ZERO,roster.size)
	Art.plate(roster,r,Color("0c1c29e8"),Art.GOLD if roster.is_hovered() else FILIGREE)
	for i in _heroes.size():
		var id := _heroes[i]
		var c := Vector2(r.size.x*.5+(i-(_heroes.size()-1)*.5)*92.,51.)
		roster.draw_circle(c,37.,Color("243848"))
		roster.draw_texture_rect(_portraits[id],Rect2(c-Vector2.ONE*35.,Vector2.ONE*70.),false)
		roster.draw_arc(c,36.,0,TAU,64,FILIGREE,1.6,true)
		var maximum:=GameState.get_hero_max_hp(id)
		var hero: Dictionary = GameState.party[id]
		var pct:=clampf(float(hero.get("cur_hp",maximum))/float(maximum),0.,1.)
		roster.draw_arc(c,39.,PI*.95,PI*2.05,48,Art.INK,5.)
		roster.draw_arc(c,39.,PI*.95,PI*(.95+1.1*pct),48,Art.MINT if pct>.34 else Color("ff825c"),4.,true)
		for k in 4:
			var p:=c+Vector2.from_angle(PI*(.32+.12*k))*38.
			roster.draw_circle(p,6.,Art.INK)
			Art.star(roster,p,5.,Color("9ae2fa") if k<int(hero.get("cur_sp",4)) else Color("3e4f63"))
	if folded or _indoor: return
	Art.wash(roster,Rect2(19,99,r.size.x-38,1),Color("cba7743c"),FILIGREE)
	var cx:=r.size.x*.5
	roster.draw_circle(Vector2(cx-123,123),13.,Color("c28946"))
	Art.star(roster,Vector2(cx-123,123),11.,Color("fff0af"))
	Art.caption(roster,"%d G"%GameState.gold,Rect2(cx-102,102,107,40),23,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	roster.draw_texture_rect(ORE,Rect2(cx+10,105,36,36),false)
	Art.caption(roster,"星铁 ×%d"%GameState.get_item_count("star_iron"),Rect2(cx+52,102,100,41),21,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _draw_mission() -> void:
	if MobileTouchOverlay.mobile_active:
		var rect := Rect2(Vector2.ZERO, mission.size)
		Art.plate(mission, rect, Color("0b1c29e5"), Art.BRASS, 16)
		Art.star(mission, Vector2(30, 48), 13, Art.GOLD)
		var width := rect.size.x - 94
		Art.caption(mission, _region, Rect2(56, 8, width, 80 if folded else 34), 25, Art.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		if not folded:
			Art.caption(mission, _objective, Rect2(56, 43, width, 45), 29, Art.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
		var center := Vector2(rect.end.x - 26, 48)
		var offset := 5 if folded else -5
		mission.draw_polyline(PackedVector2Array([center + Vector2(-9,-offset),center + Vector2(0,offset),center + Vector2(9,-offset)]), Art.GOLD, 3.0)
		return
	var r:=Rect2(Vector2.ZERO,mission.size)
	Art.plate(mission,r,Color("0c1c29ed"),Art.GOLD if mission.is_hovered() else FILIGREE)
	var y:=38. if folded else 33.
	Art.star(mission,Vector2(33,y),14.)
	Art.caption(mission,_region,Rect2(57,y-24,r.size.x-112,48),26,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	var p:=Vector2(r.end.x-34.,y)
	var dy:=6. if folded else -6.
	mission.draw_polyline(PackedVector2Array([p+Vector2(-10,-dy*.5),p+Vector2(0,dy),p+Vector2(10,-dy*.5)]),Art.GOLD,2.5,true)
	if folded: return
	Art.wash(mission,Rect2(23,58,r.size.x-46.,1.),FILIGREE,Color("cba77431"))
	Art.caption(mission,_objective,Rect2(24,59,r.size.x-48.,49),25 if MobileTouchOverlay.mobile_active else 24,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _draw_menu(b: Button,i: int) -> void:
	var touch := MobileTouchOverlay.mobile_active
	var lit:=b.is_hovered() or b.button_pressed
	Art.plate(b,Rect2(Vector2.ZERO,b.size),Color("254d62fa") if lit else Color("102235f5"),Art.GOLD if (lit or touch) else FILIGREE,14. if touch else 12.)
	_draw_symbol(b,i,lit)
	var keyboard:=not touch
	if touch:
		Art.caption(b,TITLES[i],Rect2(58,0,b.size.x-66,b.size.y),26,Art.IVORY)
	else:
		Art.caption(b,TITLES[i],Rect2(58,10,54,35),23,Art.IVORY)
		Art.caption(b,KEYS[i],Rect2(58,42,54,30),19,Art.GOLD)

# Solid, distinct silhouettes stay readable on the mobile buttons.
func _draw_symbol(b: Button,i: int,lit: bool) -> void:
	var ink:=Art.INK
	var tone:Color=[Color("edbf77"),Color("a5ddcc"),Color("d2cbff"),Color("90d8fa")][i]
	if lit: tone=Art.IVORY
	var touch := MobileTouchOverlay.mobile_active
	b.draw_set_transform(Vector2(36, b.size.y * 0.5) if touch else Vector2(34,41), 0.0, Vector2.ONE * (1.12 if touch else 1.0))
	match TAGS[i]:
		"bag":
			b.draw_arc(Vector2(0,-12),8.,PI,TAU,20,tone,3.6,true)
			b.draw_colored_polygon(Art.outline(Rect2(-18,-13,36,32),6),tone)
			b.draw_polyline(PackedVector2Array([Vector2(-17,-6),Vector2(-10,1),Vector2(10,1),Vector2(17,-6)]),ink,3.,true)
			b.draw_rect(Rect2(-4,-2,8,9),ink)
		"party":
			for side in [-1,1]:
				var p:=Vector2(14*side,-6)
				b.draw_circle(p,6.,tone,true,-1,true)
				b.draw_circle(p+Vector2(0,16),9.,tone,true,-1,true)
			b.draw_circle(Vector2(0,-10),10.7,ink,true,-1,true)
			b.draw_circle(Vector2(0,-10),8.,tone,true,-1,true)
			b.draw_circle(Vector2(0,15),15.,ink,true,-1,true)
			b.draw_arc(Vector2(0,15),6.,PI,TAU,22,tone,11.9,true)
			b.draw_rect(Rect2(-12,15,24,4),tone)
		"equip":
			var edge:=PackedVector2Array([Vector2(-18,-13),Vector2(0,-20),Vector2(18,-13),Vector2(15,7),Vector2(0,21),Vector2(-15,7),Vector2(-18,-13)])
			b.draw_colored_polygon(edge,Color(tone,.23))
			b.draw_polyline(edge,tone,3.,true)
			Art.star(b,Vector2(0,-1),12.,tone)
		"routes":
			b.draw_arc(Vector2.ZERO,18.5,0.,TAU,48,tone,2.7,true)
			var north:=Vector2(12,-18)
			var east:=Vector2(6,4)
			b.draw_colored_polygon(PackedVector2Array([north,east,-east]),tone)
			b.draw_colored_polygon(PackedVector2Array([-north,east,-east]),tone.darkened(.38))
			b.draw_circle(Vector2.ZERO,3.,ink,true,-1,true)
	b.draw_set_transform(Vector2.ZERO)

func _draw_chart() -> void:
	var rect:=Rect2(Vector2.ZERO,chart.size)
	Art.plate(chart,rect,Color("0d1929ed"),FILIGREE)
	var k:=8.45 if expanded else 5.1
	var origin:=rect.get_center()+Vector2(0,1.37*k)
	var hub:=origin+Vector2(0,1.2)*k
	var west:=origin+Vector2(-13,1.2)*k
	var east:=origin+Vector2(13,1.2)*k
	var north:=origin+Vector2(0,-9.7)*k
	# Use the actual rift axes. No caption sits on the road or a roaming marker.
	for seg:Array in [[north,origin+Vector2(0,8.4)*k],[west,east]]:
		chart.draw_line(seg[0],seg[1],Color("7d7562"),k*2.33)
		chart.draw_line(seg[0],seg[1],Color("3b5361"),k*1.87)
		chart.draw_dashed_line(seg[0],seg[1],Color("97b6b9"),1.5,k*.52)
	for p:Vector2 in [west,east,north,hub]:
		var r:=k*(1.88 if p==hub else 3.13)
		chart.draw_circle(p,r,Color("142b3c"))
		chart.draw_arc(p,r,0,TAU,36,FILIGREE,1.6,true)
		if expanded:Art.compass(chart,p,r,Color("c8b883a0"))
	Art.star(chart,north,2.35*k,Art.GOLD)
	var quest:=GameState.rift_beacon_target()
	for i in 2:
		var p:=west if i==0 else east
		var tint:=Color("ffb965") if i==0 else Color("79dfff")
		var id: String="vein_iron" if i==0 else "vein_scale"
		if GameState.rift_powered(i==0):chart.draw_line(p,hub,tint,2.)
		if not GameState.flags.get("rift_"+id,false):Art.star(chart,p,k*1.95,tint)
		if quest==id:chart.draw_arc(p,k*3.1,0,TAU,32,Art.GOLD,4.,true)
	var ready:=GameState.rift_powered(true) and GameState.rift_powered(false)
	Art.star(chart,hub,k*1.48,(Art.MINT if GameState.flags.get("rift_aligned",false) else Art.GOLD) if ready else Art.MUTED)
	if expanded:
		Art.caption(chart,"星铁绞轮",Rect2(29,70,118,35),23,Art.IVORY)
		Art.caption(chart,"冰晶仪",Rect2(270,70,111,35),23,Art.IVORY)
		Art.caption(chart,"祭坛",Rect2(243,19,78,39),22,Art.IVORY)
		Art.caption(chart,"星盘",Rect2(117,178,68,36),22,Art.IVORY)
	if GameState.skiff_available():
		var mooring:=origin+Vector2(2.77,6.83)*k
		Art.star(chart,mooring,k*1.74,Art.GOLD)
		if expanded:Art.caption(chart,"铁皮船",Rect2(257,176,96,38),23,Art.GOLD)
	var gallery:=origin+Vector2(6.6,2.35)*k
	chart.draw_circle(gallery,k*.92,Color("142b3c"))
	chart.draw_arc(gallery,k*.92,0,TAU,20,Color("b4e8ff"),1.6,true)
	Art.star(chart,gallery,k*.85,Color("b4e8ff"))
	if expanded:Art.caption(chart,"悬钟底层",Rect2(280,140,112,34),20,Color("b4e8ff"))
	var player:=origin+Vector2(_player.x,_player.z)*k
	chart.draw_circle(player,10.,Art.INK)
	chart.draw_circle(player,7.,Art.MINT)
	Art.caption(chart,"−" if expanded else "+",Rect2(rect.size.x-44,8,35,37),28,Art.GOLD)
