extends Control
## The cart stays framed above this tray. Either input path can back out unchanged.
signal chosen(face: String)
const Art := preload("res://scripts/ExpeditionArt.gd")
const FACES := [
	preload("res://assets/icons/shift_haven.png"),
	preload("res://assets/icons/shift_ember.png"),
]
const SIZE := Vector2(1240,368)
const MINT := Color("87e2db")
const EMBER := Color("ffb474")
var tray := Control.new()
var choices: Array[Button] = []
var cancel: Button
var current := ""
var wearer := ""
var _submitted := false

static func crew_reply() -> String:
	var crew := clampi(int(GameState.flags.get("mine_early_crews",0)),0,2)
	var first := str(GameState.flags.get("mine_first_lift", ""))
	var call := "北笼" if first == "north" else "南笼"
	if GameState.shift_tag() != "":
		if GameState.flags.get("tenth_lamp", "") == "lift":
			return "「井口那盏灯挂歪了。谁都不许扶正，托姆就喜欢那样。」"
		if GameState.flags.get("tenth_lamp", "") == "hall":
			return "「公会里那盏灯下，给托姆留了个位子。汤里没放葱。」"
		return "「井上井下，各守一面。」他把铜牌翻过来，露出三道刻痕。"
	if crew == 0:
		return "「老巴把我们一个个背了上来。炉边没人接班，你们小心。牌上九个印，一个没少。」"
	if first not in ["north", "south"]:
		return "「先上来的那队去了阀房。」他把归班牌放进你手里。" if crew == 1 else "「两班人都到齐了。炉子上的两道阀，交给我们。」"
	var lead := "「%s先到。" % call
	if GameState.depths_state.get("pipe_answered", false):
		lead = "「敲第三下的是你吧？%s先到。" % call
	return lead + ("我守一道阀，另一班还在包扎。」" if crew == 1 else "两道阀都有人守了，等你招呼。」")

func _ready() -> void:
	name = "ShiftTagPanel"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group("exploration_modal")
	current = GameState.shift_tag()
	if current != "":
		wearer = GameState.get_equipment_owner(current)
	elif GameState.party.baldo.recruited and GameState.get_hero_equipped_id("baldo","relic").is_empty():
		wearer = "baldo"
	add_child(tray)
	tray.size = SIZE
	tray.draw.connect(_draw_tray)
	cancel = Art.button(tray,Rect2(1013,15,203,89),"保持原样" if current != "" else "稍后再来",24)
	cancel.pressed.connect(_finish.bind(""))
	for i in 2:
		var b := Art.button(tray,Rect2(43+i*588,154,564,133),"")
		choices.append(b)
		b.draw.connect(_draw_option.bind(b,i))
		b.pressed.connect(_finish.bind(GameState.SHIFT_FACES[i]))
		b.disabled = current==GameState.SHIFT_FACES[i]
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active:
		choices[1 if choices[0].disabled else 0].grab_focus()

func _layout() -> void:
	var pad := maxf(36.,maxf(MobileTouchOverlay._pad_left,MobileTouchOverlay._pad_right))
	var bottom := maxf(32., MobileTouchOverlay._pad_bottom)
	var k := minf(1.05, minf((size.x-2.*pad)/SIZE.x, (size.y-bottom)/(700. if MobileTouchOverlay.mobile_active else 884.)))
	tray.scale = Vector2.ONE*k
	tray.position = Vector2((size.x-SIZE.x*k)*.5,size.y-bottom-SIZE.y*k)
	queue_redraw()

func _draw() -> void:
	Art.wash(self,Rect2(0,0,size.x,size.y*.18),Color("050d17b4"),Color("050d1700"),true)
	Art.wash(self,Rect2(0,size.y*.37,size.x,size.y*.63),Color("050d1700"),Color("050d17ee"),true)

func _draw_tray() -> void:
	Art.plate(tray,Rect2(Vector2.ZERO,SIZE),Color("101d2af9"),Art.BRASS,27.)
	Art.compass(tray,Vector2(76,63),30.,Art.BRASS)
	Art.star(tray,Vector2(76,63),19.)
	Art.caption(tray,"红铁镇    /    归班牌",Rect2(132,23,422,73),37,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	var who := "收进背包" if wearer=="" else ("交给" if current=="" else "佩戴者   ") + str(GameState.party[wearer].name)
	Art.caption(tray,who,Rect2(637,32,349,55),24,Art.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	Art.caption(tray,crew_reply(),Rect2(48,100,1144,46),26,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(tray,"两面仅一面生效    ·    随时回西炉免费翻面    ·    可在装备菜单转交同伴",Rect2(41,298,1158,48),23,Art.MUTED)

func _draw_option(b: Button, i: int) -> void:
	var id: String = GameState.SHIFT_FACES[i]
	var data: Dictionary = GameState.EQUIPMENT_CATALOG[id]
	var tint := MINT if i==0 else EMBER
	b.draw_texture_rect(FACES[i],Rect2(13,6,119,119),false)
	Art.caption(b,"归灯" if i==0 else "添火",Rect2(150,15,172,55),33,tint,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(b,"生命上限  +%d"%data.hp if i==0 else "攻击  +%d"%data.atk,Rect2(150,67,303,47),28,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	var label := "已生效" if current==id else "翻面" if current!="" else "领取"
	if not b.disabled and not MobileTouchOverlay.mobile_active: label = "%d   "%(i+1)+label
	Art.caption(b,label,Rect2(400,36,145,58),24,Art.GOLD if not b.disabled else Art.MUTED)

func _input(event: InputEvent) -> void:
	if _submitted: return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_1,KEY_2]:
			var i := key-KEY_1
			if not choices[i].disabled: _finish(GameState.SHIFT_FACES[i])
		elif key in [KEY_LEFT,KEY_RIGHT]:
			var i := 0 if key==KEY_LEFT else 1
			choices[1-i if choices[i].disabled else i].grab_focus()
		elif key==KEY_ESCAPE: _finish("")
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_finish("")

func _finish(id: String) -> void:
	if _submitted: return
	_submitted = true
	hide()
	remove_from_group("exploration_modal")
	chosen.emit(id)
	queue_free()
