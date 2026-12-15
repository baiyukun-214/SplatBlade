extends Control
## Exploration atlas. A marker only previews its destination. Travel is always explicit.
const Art := preload("res://scripts/ExpeditionArt.gd")
const MAP := Rect2(32,111,1056,604)
const STOPS := ["边境石桥","红铁镇","霜冻之湖","冰湖古塔","苍穹裂谷"]
const PLACES := ["m0_border_bridge","act1_red_iron_town","act2_frostlake_village","act2_frostlake_battle","act_wilderness_frontier"]
const PINS := [Vector2(192,543),Vector2(539,431),Vector2(714,286),Vector2(957,204),Vector2(331,230)]
const PICTURES := [
	"res://assets/textures/cg/cg_prologue_bridge.jpg",
	"res://assets/ui/map_red_iron_town.jpg",
	"res://assets/textures/cg/cg_act2_luna_owl.jpg",
	"res://assets/textures/cg/cg_act2_frostlake_arrival.jpg",
	"res://assets/textures/cg/cg_myth_dragons.jpg"]
var page := Control.new()
var pins: Array[Button] = []
var depart: Button
var save: Button
var back: Button
var _sound := SfxManager.new()
var _selected := 0
var _here := 0
var _here_label := ""
var _in_subzone := false
var _reasons: Array[String] = []
var _map: Texture2D
var _preview: Texture2D
var _portrait: Texture2D
var _entry: Array
var _failed := false
var _fade: Tween

func _ready() -> void:
	name="JourneyAtlas"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	hide()
	GameState.register_exploration_modal(self)
	add_child(_sound)
	add_child(page)
	page.size=Vector2(1664,852)
	page.draw.connect(_draw_page)
	for i in STOPS.size():
		var b:=Button.new()
		b.name=PLACES[i]
		b.tooltip_text=STOPS[i]
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		b.focus_mode=FOCUS_NONE
		b.size=Vector2(188,132)
		b.position=PINS[i]-Vector2(94,43)
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		page.add_child(b)
		pins.append(b)
		b.draw.connect(_draw_pin.bind(i))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		b.pressed.connect(_select.bind(i))
	depart=Art.button(page,Rect2(1138,634,466,79),"",31)
	depart.pressed.connect(_travel)
	depart.focus_mode=FOCUS_NONE
	depart.add_theme_color_override("font_disabled_color",Art.MUTED)
	save=Art.button(page,Rect2(1138,746,286,72),"保存并返回标题",26)
	save.pressed.connect(_return_title)
	back=Art.button(page,Rect2(1440,746,164,72),"返回",26)
	back.pressed.connect(_close_atlas)
	resized.connect(layout)
	layout()

func layout() -> void:
	var left:=MobileTouchOverlay._pad_left
	var top_pad := 8.0 if MobileTouchOverlay.mobile_active else MobileTouchOverlay._pad_bottom
	var safe:=Vector2(size.x-left-MobileTouchOverlay._pad_right,size.y-top_pad-MobileTouchOverlay._pad_bottom)
	var ratio:=clampf(minf(safe.x/page.size.x,safe.y/page.size.y),.1,1.10 if MobileTouchOverlay.mobile_active else 1.06)
	page.scale=Vector2.ONE*ratio
	page.position=(safe-page.size*ratio)*.5+Vector2(left,top_pad)

func _close_atlas() -> void:
	if not visible:
		return
	_sound.play_ui_move()
	hide()

func open() -> void:
	var current:=get_tree().current_scene.scene_file_path.get_file().get_basename()
	_in_subzone = false
	match current:
		"act1_town_interior":
			_here = 1
			_here_label = "红铁镇 · 室内"
		"act1_red_iron_depths":
			_here = 1
			_in_subzone = true
			_here_label = "红铁镇 · 三号井"
		"act2_frostlake_underbridge":
			_here = 2
			_in_subzone = true
			_here_label = "霜冻之湖 · 沉桥下层"
		"act_rift_bell_gallery":
			_here = 4
			_in_subzone = true
			_here_label = "苍穹裂谷 · 悬钟底层"
		_:
			_here = PLACES.find(current)
			_here_label = STOPS[_here] if _here >= 0 else ""
	if _here<0: return
	var flags:=GameState.flags
	var lake:bool=flags.get("act1_boss_cleared",false)
	var town:bool=flags.get("prologue_won",false) or flags.get("baldo_met",false) or lake or _here==1
	var tower:bool=flags.get("luna_met",false) or flags.get("act2_frostlake_cleared",false)
	_reasons.assign(["渡口已封","" if town else "先护送米娅过桥","" if lake else "先击败熔炉中的凯恩",
		"" if lake and tower else "先到湖岸与露娜会合","" if town else "先抵达红铁镇"])
	for i in STOPS.size():
		pins[i].visible=not GameState.trial_session or i==4
		if not pins[i].visible: _reasons[i]="仅限主线旅途"
	save.visible=true
	_failed=false
	_map=load("res://assets/textures/cg/cg_myth_continent.jpg")
	_select(_here)
	show()
	layout()
	_sound.play_menu_open()
	if _fade: _fade.kill()
	modulate.a=0.
	_fade=create_tween()
	_fade.tween_property(self,"modulate:a",1.,.15)

func _select(index:int) -> void:
	if not pins[index].visible:return
	if visible and _selected!=index:_sound.play_ui_move()
	_selected=index
	_entry=_notes(index)
	_preview=load(PICTURES[index])
	_portrait=load("res://assets/portraits/portrait_%s.png"%_entry[0])
	var here:=(index==_here and not _in_subzone)
	depart.disabled=here or _reasons[index]!=""
	if here:
		depart.text="旅团在此"
	elif depart.disabled:
		depart.text=_reasons[index]
	elif index==_here and _in_subzone:
		depart.text="返回地面  ·  "+STOPS[index]
	else:
		depart.text="前往  ·  "+STOPS[index]
	depart.mouse_default_cursor_shape=CURSOR_ARROW if depart.disabled else CURSOR_POINTING_HAND
	if get_viewport().gui_get_focus_owner() in [save,back]:
		get_viewport().gui_release_focus()
	for b in pins:b.queue_redraw()
	page.queue_redraw()

func _travel() -> void:
	if not visible or depart.disabled or GameState.trial_session or not _reasons[_selected].is_empty():return
	hide()
	_sound.play_ui_confirm()
	GameState.interior_id=""
	SceneTransition.change_scene("res://scenes/world/%s.tscn"%PLACES[_selected],"前往  ·  "+STOPS[_selected])

func _return_title() -> void:
	if not save.is_visible_in_tree():return
	if not GameState.save_game():
		_failed=true
		page.queue_redraw()
		return
	hide()
	SceneTransition.change_scene("res://scenes/title/title_screen.tscn","返回标题")

func _gui_input(event:InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		_close_atlas()

func _input(event:InputEvent) -> void:
	if not visible:return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_close_atlas()
		return
	if not event is InputEventKey or not event.pressed or event.echo:return
	var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
	match key:
		KEY_ESCAPE,KEY_T: _close_atlas()
		KEY_LEFT,KEY_UP,KEY_A,KEY_W,KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S:
			if not GameState.trial_session:
				var step: int=-1 if key in [KEY_LEFT,KEY_UP,KEY_A,KEY_W] else 1
				_select(posmod(_selected+step,STOPS.size()))
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: _select(key-KEY_1)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if get_viewport().gui_get_focus_owner() in [back,save]:return
			_travel()
		_:return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("030914d6"))

func _draw_page() -> void:
	var frame:=Rect2(Vector2.ZERO,page.size)
	Art.plate(page,frame,Color("0b1926"),Art.BRASS,27)
	Art.compass(page,Vector2(68,56),30.,Art.BRASS)
	Art.star(page,Vector2(68,56),21.)
	Art.caption(page,"旅团行程",Rect2(118,16,220,78),42,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(page,"独立试炼" if GameState.trial_session else "艾瑟兰大陆",Rect2(327,29,190,59),23,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	Art.wash(page,Rect2(503,56,454,1),Art.BRASS,Color("bc925900"))
	Art.caption(page,"当前位置   /   "+(_here_label if not _here_label.is_empty() else STOPS[_here]),Rect2(1040,22,562,65),26,Art.MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	page.draw_texture_rect(_map,MAP,false,Color("ded5c6"))
	Art.wash(page,MAP,Color("07162c4a"),Color("04152513"),true)
	Art.wash(page,Rect2(32,518,1056,197),Color("05152000"),Color("051520df"),true)
	page.draw_rect(MAP,Art.BRASS,false,2.)
	page.draw_rect(MAP.grow(-7.),Color("ffddaa70"),false,1.)
	if not GameState.trial_session:
		_lane(0,1,Vector2(12,92))
		_lane(1,2,Vector2(155,72))
		_lane(2,3,Vector2(63,112))
		_lane(1,4,Vector2(-175,68))
	Art.compass(page,Vector2(975,590),68.,Color("f9d8a5b2"))
	Art.star(page,Vector2(975,590),48.)
	Art.caption(page,"北",Rect2(953,479,44,42),22,Art.IVORY)
	Art.caption(page,"独立试炼   ·   进度单独保存" if GameState.trial_session else "选中地点，查看旅伴手记",Rect2(69,646,730,51),24,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.star(page,Vector2(61,785),14.,Art.MINT)
	var hint:="方向键切换    /    回车前往    /    T 返回"
	if MobileTouchOverlay.mobile_active or GameState.trial_session:hint="点击地图外侧返回"
	var goal:=GameState.get_active_objective()
	if _failed:
		goal="保存失败，请检查可用空间后重试。"
	Art.caption(page,goal,Rect2(90,749,560,68),27,Color("ffb796") if _failed else Art.MINT,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(page,hint,Rect2(645,749,442,68),23,Color("d0e2eb"),HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_notes()

func _lane(a:int,b:int,bend:Vector2) -> void:
	var source:Vector2=PINS[a]
	var end:Vector2=PINS[b]
	var mid:=(source+end)*.5+bend
	var lit:=_reasons[b].is_empty()
	var line:=PackedVector2Array()
	for i in 33:
		var t:=i/32.
		line.append(source.lerp(mid,t).lerp(mid.lerp(end,t),t))
	page.draw_polyline(line,Color("0c1929a6"),6.,true)
	for i in 32:
		if lit or i%2==0:
			page.draw_line(line[i],line[i+1],Art.GOLD if lit else Color("e1e3e1b8"),3. if lit else 2.,true)
		if i%8==4 and lit:
			page.draw_circle(line[i],6.,Art.INK)
			Art.star(page,line[i],6.)

func _draw_pin(i:int) -> void:
	var b:=pins[i]
	var p:=Vector2(94,43)
	var active:=_selected==i or b.is_hovered()
	var locked:=i!=_here and _reasons[i]!=""
	var tint:=Art.MINT if i==_here else Art.MUTED if locked else Art.GOLD
	var fill:=Color("163b48") if active else Art.INK
	b.draw_circle(p,34.,Color("081527a9"))
	b.draw_circle(p,29.,fill)
	b.draw_arc(p,28.,0,TAU,60,tint,3.,true)
	if active:
		Art.compass(b,p,42.,tint)
	if locked:
		b.draw_arc(p-Vector2(0,4),8.,PI,TAU,14,tint,3.,true)
		b.draw_rect(Rect2(p-Vector2(11,4),Vector2(22,16)),tint)
		b.draw_circle(p+Vector2(0,3),3.,Art.INK)
	else:
		Art.star(b,p,21.,tint)
	var plate:=Rect2(2,78,184,54)
	Art.plate(b,plate,fill,tint if active else tint.darkened(.28),9.)
	var label:String=STOPS[i]
	if not MobileTouchOverlay.mobile_active and not GameState.trial_session:label=str(i+1)+"   "+label
	Art.caption(b,label,plate,27,tint if locked or i==_here else Art.IVORY)

func _draw_notes() -> void:
	var view:=Rect2(1138,111,466,263)
	page.draw_texture_rect(_preview,view,false)
	Art.wash(page,Rect2(1138,225,466,149),Color("07142200"),Color("081522f9"),true)
	page.draw_rect(view,Art.BRASS,false,1.8)
	Art.caption(page,STOPS[_selected],Rect2(1164,290,398,73),42,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	var note_card := Rect2(1138,384,466,232)
	page.draw_rect(note_card,Color("0f2233ea"),true)
	page.draw_rect(note_card,Color("c8a66e68"),false,1.2)
	var c:=Vector2(1188,442)
	page.draw_circle(c,44.,Color("263d50"))
	page.draw_texture_rect(_portrait,Rect2(c-Vector2.ONE*41,Vector2.ONE*82),false)
	page.draw_arc(c,43.,0,TAU,64,Art.BRASS,2.,true)
	Art.caption(page,_entry[1],Rect2(1248,392,348,50),28,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(page,_entry[2],Rect2(1248,444,348,44),24,Art.MINT,HORIZONTAL_ALIGNMENT_LEFT)
	Art.wash(page,Rect2(1152,500,438,1.5),Art.BRASS,Color("bc925921"))
	for i in 2:
		Art.caption(page,_entry[3+i],Rect2(1152,512+i*46,438,44),27,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _notes(i:int) -> Array:
	var f:=GameState.flags
	match i:
		0:
			match f.get("bridge_reply",""):
				"lamp":return ["mia","米娅的手记","渡口亮灯   ·   护送时多走一格","那晚我举灯，手抖得厉害。","河对岸的光，也跟着一颤一颤。"]
				"bell":return ["lyra","莱拉的手记","渡口鸣钟   ·   苍雷术射程增加一格","我数了三遍，钟声多了一下。","最后那一下，从桥底传来。"]
			return ["ash","艾什的手记","西岸   ·   铜钟与提灯","桥头那人一直指着渡口。","西边石栏下，还有一盏灯。"]
		1:
			if str(f.get("tenth_lamp", "")) != "":
				var lamp_where := "井口挂铃旁" if str(f.get("tenth_lamp", "")) == "lift" else "矿工公会暖桌旁"
				return ["baldo","巴尔多的手记","第十盏灯   ·   挂于"+lamp_where,"九盏灯都回来了，第十盏也在亮着。","井下三号井的矿道，总算不再只剩回音。"]
			if f.get("mine_cleared",false):
				var crews:=int(f.get("mine_early_crews",0))
				var tag := GameState.shift_tag()
				var note := "西炉的矿车旁，给你留了块铜牌。"
				if tag != "":
					note = "归灯朝外。得把大伙儿都带回去。" if tag=="rel_shift_haven" else "添火朝外。锤子又轻快了几分。"
				return ["baldo","巴尔多的手记","矿井救援   ·   提前升起 %d 笼"%crews,
					"两只铁笼，一只都没落下。" if crews==2 else "收工点了名，人人都在。",note]
			return ["ash","艾什的手记","红铁矿井   ·   广场升降机","铁轨一直伸到镇东。","停炉之后，井下还有锤声。"]
		2:
			if str(f.get("underbridge_choice", "")) != "":
				var saved: bool = str(f.get("underbridge_choice", "")) == "rescue"
				return ["luna","露娜的手记","沉桥下层   ·   "+("带回受困冰渔" if saved else "取回旧船棺遗物"),
					"水位退去后，沉桥下露出了老渔夫的冰洞。" if saved else "船棺上刻着老渔夫的名字，霜晶还在微亮。",
					"候船点的石碑边，可随时重整行装。"]
			if f.has("rift_skiff"):
				var veil:bool=f.rift_skiff=="veil"
				return ["luna","露娜的手记","白羽遮风   ·   首轮龙息减伤 12" if veil else "铜铃回响   ·   首轮增加一响","船底第二行的名字写全了。","白羽说，下回得给它也留个位置。"]
			if f.get("lake_note_claimed",false):
				return ["luna","露娜的手记","听冰台   ·   已收到祖母的信","我一直以为，船沉在冰底了。","白羽，陪我去裂谷还船吧。"]
			if f.get("causeway_lit",false):
				return ["luna","露娜的手记","沉桥引灯   ·   金格可避冰潮","祖母，第三盏灯还亮着。","我把它留给找不到家门的人。"]
			if f.get("luna_met",false):
				return ["luna","露娜的手记","渡口   ·   白羽在听冰台等你","把耳朵贴上铜管就听得见了。","祖母教我的曲子，还差尾音。"]
			return ["mia","米娅的手记","村东   ·   雪鸮出没","据说北边的湖一到夜里就唱歌。","要是能带一段回来就好了。"]
		3:
			if f.get("act2_frostlake_cleared",false):
				var tune:String={"harbor":"归巢","echo":"回潮"}.get(f.get("lake_first_tone",""),"未调音")
				return ["luna","露娜的手记","初次破冰   ·   "+tune,"塔下的冰裂开时，有一瞬间，","我看见了水底倒悬的整片星空。"]
			return ["lyra","莱拉的手记","古塔   ·   冰潮警示","冰纹会追着人最多的地方生长。","分散站位，给彼此留条退路。"]
	if f.get("ash_harbor_reply_seen", false):
		var is_flare: bool = str(f.get("rift_beacon", "")) == "flare"
		return ["lyra" if is_flare else "mia", "莱拉的手记" if is_flare else "米娅的手记",
			"灰烬海岸   ·   旧识已回信",
			"巴尔多拆开了回信，说老锁匠还在修港口的绞轮。" if is_flare else "灯芯里夹着港口的回信，潮退时旧码头仍亮着灯。",
			"下一段远征，就在海岸之外。"]
	if f.get("bell_keeper_notes_read", false):
		return ["lyra","莱拉的手记","悬钟底层   ·   守钟人残页","栈桥修通后，秘室石桌留下了一沓旧账。",
			"三口青铜钟原本不是为了报时，而是为了应答龙息。"]
	if GameState.skiff_available():
		return ["luna","露娜的手记","南桥东栏   ·   铁皮船","白羽刚刚从桥边飞过。","我认得那片帆，是祖母的旧手帕。"]
	if f.has("rift_beacon"):
		if f.rift_beacon=="flare":
			return ["lyra","莱拉的手记","举火   ·   龙契伤害增加 12","绳索上多了一枚铜标。","灰烬港的老锁匠，你在等谁？"]
		return ["mia","米娅的手记","守灯   ·   龙契治疗增加 15","船靠岸了，灯芯里多了张纸。","那人连画船都画得歪歪扭扭。"]
	if f.get("wild_dragon_defeated",false):
		return ["ash","艾什的手记","古龙已应誓   ·   海岸的回信","两座岛的光，都得送到星盘上。","到时候，看看海上还有谁在等。"]
	return ["lyra","莱拉的手记","双岛星盘   ·   可破首轮护盾","西岛的绞轮，东岛的冰晶仪。","让它们一同响起，古龙就会听见。"]
