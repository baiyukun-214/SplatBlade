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
	cancel = Art.button(tray,Rect2(1024,31,167,57),"保持原样" if current != "" else "稍后再来",24)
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
	var k := minf(1., minf((size.x-2.*pad)/SIZE.x, (size.y-bottom)/884.))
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
	var crew := clampi(int(GameState.flags.get("mine_early_crews",0)),0,2)
	var line: String = [
		"巴尔多把两笼人带了回来。矿工把封条熔成一块铜牌，背后刻着「一个没少」。",
		"先出井的那队人等在车边。最后一人到齐，才在铜牌上敲下第三道刻痕。",
		"两队人早就回来了。有人卸了矿石，有人拆了锁链，给你留下这块还发烫的铜牌。"
	][crew]
	if current != "": line = "「井上井下，各守一面。」巴尔多把铜牌推到你手边。背面也有三道刻痕。"
	Art.caption(tray,line,Rect2(48,86,1144,56),26,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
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
