extends Control
## The camera remains live while the altar waits for a reply.
signal answered(answer: String)
const Art := preload("res://scripts/ExpeditionArt.gd")
var _slab := Control.new()
var _choices: Array[Button] = []
var _resolved := false
var skiff := false

func _ready() -> void:
	name = "SkiffAnswer" if skiff else "AltarAnswer"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group("exploration_modal")
	add_child(_slab)
	_slab.size=Vector2(1230,304)
	_slab.draw.connect(_draw_slab)
	var back := Art.button(_slab,Rect2(1000,27,193,58),"稍后再来",24)
	back.pressed.connect(_answer.bind(""))
	for i in 2:
		var b := Art.button(_slab,Rect2(41+i*586,147,562,112),"")
		_choices.append(b)
		b.draw.connect(_draw_choice.bind(b,i))
		b.pressed.connect(_pick.bind(i))
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active: _choices[0].grab_focus()

func _layout() -> void:
	var k := minf(1.,minf((size.x-76.)/1230.,size.y/924.))
	_slab.scale=Vector2.ONE*k
	_slab.position=Vector2((size.x-1230.*k)*.5,size.y-304.*k-maxf(34.,MobileTouchOverlay._pad_bottom))

func _draw() -> void:
	Art.wash(self,Rect2(0,size.y*.47,size.x,size.y*.53),Color("09162400"),Color("061321e6"),true)

func _draw_slab() -> void:
	Art.plate(_slab,Rect2(Vector2.ZERO,_slab.size),Color("0d1b2af5"),Art.BRASS,25.)
	Art.star(_slab,Vector2(59,50),17.)
	if skiff:
		Art.caption(_slab,"露娜的铁皮船    /    给古龙捎点什么？",Rect2(93,21,862,60),34,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(_slab,"白羽找到了旧船。船底留着两行小字。第一行是我的名字，第二行，祖母只刻了半个。",Rect2(47,81,1120,52),27,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(_slab,"启航后无法更改   ·   每次挑战古龙的第一轮生效",Rect2(100,262,1030,33),20,Art.MUTED)
		return
	Art.caption(_slab,"祭坛回声    /    你要怎样回答瓦尔哈拉？",Rect2(93,21,862,60),34,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	var line := "石桥上，追兵放了两发红焰。古龙在等第三声。"
	if GameState.flags.get("act2_frostlake_cleared",false):
		line="露娜摊开祖母的旧纸。冰下那盏灯，正亮在古龙胸前。"
		match GameState.flags.get("lake_first_tone",""):
			"harbor":line="白羽又唱起归巢的尾音。这一次，古龙用同样的声音唤了露娜。"
			"echo":line="古龙胸前的灯闪了两次。露娜说，回潮调里缺的就是这两声。"
	elif GameState.flags.get("mine_cleared",false):
		line="矿井的三声轻敲传到了这里。米娅把手贴上微微发烫的石面。"
	Art.caption(_slab,line,Rect2(47,81,1120,52),27,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	var sk := str(GameState.flags.get("rift_skiff", ""))
	var sk_txt := "白羽遮风（首轮龙息减伤）" if sk == "veil" else ("铜铃回响（首轮 +1 响）" if sk == "chime" else "未寄铁皮船")
	var align_txt := "双岛已合印（首轮护盾已破）" if bool(GameState.flags.get("rift_aligned", false)) else "未合印"
	Art.caption(_slab,"本轮凑齐三响可打断龙息   ·   %s   ·   %s   ·   确认前自动保存配装" % [sk_txt, align_txt],Rect2(44,262,1142,33),19,Art.GOLD)

func _draw_choice(b: Button,i: int) -> void:
	var tint := Art.MINT if i==0 else Color("ffb580")
	Art.compass(b,Vector2(63,56),36.,Color(tint,.68))
	Art.star(b,Vector2(63,56),22.,tint)
	if skiff:
		Art.caption(b,"系上白羽   ·   遮风" if i==0 else "挂上铜铃   ·   回响",Rect2(122,9,420,46),29,tint,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(b,"首轮龙息伤害从 30 降至 18" if i==0 else "首轮多一响，可与守灯叠加",Rect2(122,54,416,46),22,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		return
	Art.caption(b,"守灯   ·   回敲石面" if i==0 else "举火   ·   点燃第三焰",Rect2(122,9,420,46),29,tint,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(b,"每轮自带一响，凑齐三响打断龙息" if i==0 else "全队每次攻击额外造成 4 点伤害",Rect2(122,54,416,46),22,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _pick(index:int) -> void:
	if not skiff:
		GameState.save_pre_battle_snapshot("古龙战前")
	if skiff:_answer("veil" if index==0 else "chime")
	else:_answer("lantern" if index==0 else "flare")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1,KEY_2]:
		get_viewport().set_input_as_handled()
		_pick(0 if event.keycode==KEY_1 else 1)
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_answer("")

func _answer(value: String) -> void:
	if _resolved: return
	_resolved=true
	answered.emit(value)
	queue_free()
