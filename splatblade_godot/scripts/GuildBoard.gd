extends Control

signal depart(battle_id: String)
signal closed

const Art := preload("res://scripts/ExpeditionArt.gd")
const Jobs := preload("res://scripts/ShaftJobs.gd")
const Train := preload("res://scripts/OreRun.gd")
const BILLS := {
	"act1_vent_swarm": {
		"flag":"vent_swarm_cleared","tag":"清剿","title":"通风井口",
		"brief":"清除矿虫和石灵，为井下送去新风。",
		"portrait":preload("res://assets/portraits/portrait_mine_beetle.png"),
		"gold":260,"exp":210,"materials":{"star_iron":2}},
	"act1_colossus_bounty": {
		"flag":"colossus_bounty_cleared","tag":"精英","title":"星蚀熔岩巨像",
		"brief":"击破巨像，取回熔核锻造抗蚀护符。",
		"portrait":preload("res://assets/portraits/portrait_lava_colossus.png"),
		"gold":500,"exp":360,"materials":{"molten_core":1,"star_iron":3}},
	"shaft_rail": Jobs.RAIL_BILL,
	"shaft_tide": Jobs.TIDE_BILL,
	Train.ID: Train.BILL
}
var _sheet := Control.new()
var _cards: Array[Button] = []
var _fade: Tween

func _ready() -> void:
	name = "GuildBoard"
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR
	_sheet.size = Vector2(1280,746)
	_sheet.draw.connect(_draw_board)
	add_child(_sheet)
	for id: String in BILLS:
		var rect := Rect2(36+_cards.size()%2*612,117+floori(_cards.size()/2.)*248,596,233)
		if id==Train.ID: rect = Rect2(36,625,964,96)
		var btn := Art.button(_sheet,rect,"")
		btn.name = id
		btn.draw.connect(_draw_contract.bind(btn,id))
		btn.pressed.connect(depart.emit.bind(id))
		btn.tooltip_text = "出发  ·  "+str(BILLS[id].title)
		_cards.append(btn)
	var back := Art.button(_sheet,Rect2(1017,625,225,96),"返回广场")
	back.name = "Back"
	back.pressed.connect(closed.emit)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var origin := Vector2(maxf(16.,MobileTouchOverlay._pad_left),10.)
	var safe := size-origin-Vector2(maxf(16.,MobileTouchOverlay._pad_right),maxf(10.,MobileTouchOverlay._pad_bottom))
	_sheet.scale = Vector2.ONE*clampf(minf(safe.x/_sheet.size.x,safe.y/_sheet.size.y),0.01,1.14)
	_sheet.position = (origin+(safe-_sheet.size*_sheet.scale)*0.5).round()

static func available(id: String) -> bool:
	return id in BILLS and ((id not in Jobs.JOBS and id!=Train.ID) or GameState.flags.get("mine_cleared",false))

func open() -> void:
	show()
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(self,"modulate:a",1.,.2).from(.18)
	_layout()
	for b in _cards:
		b.disabled = not available(str(b.name))
		b.queue_redraw()
	_cards.front().grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("050e1bc7"))

func _draw_board() -> void:
	Art.plate(_sheet,Rect2(Vector2.ZERO,_sheet.size),Color("0c1929fc"),Art.BRASS,26.)
	Art.compass(_sheet,Vector2(87,64),37.,Art.BRASS)
	Art.star(_sheet,Vector2(87,64),22.)
	Art.caption(_sheet,"矿工公会",Rect2(145,20,400,84),44,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(_sheet,"可重复委托   ·   选取后下井，星陨铁可抵强化费",Rect2(500,25,728,74),26,Art.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_contract(btn: Button,id: String) -> void:
	var bill: Dictionary = BILLS[id]
	if id==Train.ID:
		var tone := Art.MUTED if btn.disabled else Art.GOLD
		Art.wash(btn,Rect2(4,4,345,87),Color("bc73322e"),Color("bc733200"))
		btn.draw_texture_rect(preload("res://assets/icons/bag_star_iron.png"),Rect2(14,10,78,78),false)
		Art.caption(btn,bill.title,Rect2(104,4,212,49),30,tone,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(btn,"限时守车 · 4 轮",Rect2(104,48,212,42),23,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)
		var hint := "贴车护送三段 · 修轨可加固车甲" if Train.armor()==2 else "修轨工已加固车甲 · 交班所出发"
		Art.caption(btn,"救出双笼矿工后开放" if btn.disabled else hint,Rect2(329,5,432,44),24,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(btn,"星币 %d · 经验 %d · 星陨铁 ×%d"%[bill.gold,bill.exp,bill.materials.star_iron],Rect2(329,46,454,43),24,tone,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(btn,"待解锁" if btn.disabled else ("再次出发" if GameState.flags.get(bill.flag,false) else "出发"),Rect2(801,18,139,61),26,tone)
		return
	var accent: Color = {"act1_vent_swarm":Art.MINT,"act1_colossus_bounty":Color("ff9969"),
		Jobs.RAIL:Art.GOLD,Jobs.TIDE:Color("82d9ff")}[id]
	var ink := Art.MUTED if btn.disabled else Art.IVORY
	Art.wash(btn,Rect2(4,5,350,223),Color(accent,.17),Color(accent,0.))
	btn.draw_texture_rect(bill.portrait,Rect2(10,11,138,137),false,Color("939393") if btn.disabled else Color.WHITE)
	Art.caption(btn,bill.title,Rect2(162,13,407,52),34,ink,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(btn,bill.brief,Rect2(162,65,410,45),23,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	var loot := PackedStringArray(["星币 %d"%bill.gold,"经验 %d"%bill.exp])
	for key: String in bill.materials:
		loot.append("%s ×%d"%[GameState.ITEM_CATALOG[key].name,bill.materials[key]])
	Art.caption(btn,"  ·  ".join(loot),Rect2(22,170,548,51),26,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	btn.draw_line(Vector2(21,161),Vector2(575,161),Color(accent,.46),1.5)
	Art.caption(btn,bill.tag,Rect2(12,120,134,39),23,accent)
	var route := "升降机下井"
	if id in Jobs.JOBS: route = "交班所直达"
	elif id=="act1_vent_swarm" and RedIronDepthsBuilder.is_vent_ladder_dropped():route = "通风井近道"
	elif id=="act1_colossus_bounty" and RedIronDepthsBuilder.is_shift_office_open():route = "深窟前室直达"
	var action := "再次出发" if GameState.flags.get(bill.flag,false) else "出发"
	if btn.disabled:
		action = "待解锁"
		route = "救出双笼矿工后开放"
	Art.caption(btn,route,Rect2(162,111,282,43),24,accent,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(btn,action,Rect2(437,111,132,43),26,ink,HORIZONTAL_ALIGNMENT_RIGHT)
