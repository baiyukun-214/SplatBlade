extends Control

signal depart(battle_id: String)
signal closed

const Art := preload("res://scripts/ExpeditionArt.gd")
const BILLS := {
	"act1_vent_swarm": {
		"flag":"vent_swarm_cleared","tag":"清剿","title":"通风井口",
		"brief":"清除堵住风道的矿虫和结晶石灵，给井下送去新风。",
		"portrait":preload("res://assets/portraits/portrait_mine_beetle.png"),
		"gold":260,"exp":210,"materials":{"star_iron":2}},
	"act1_colossus_bounty": {
		"flag":"colossus_bounty_cleared","tag":"精英","title":"星蚀熔岩巨像",
		"brief":"击破矿脉深处的熔岩巨像，带回它胸腔里的熔核。",
		"portrait":preload("res://assets/portraits/portrait_lava_colossus.png"),
		"gold":500,"exp":360,"materials":{"molten_core":1,"star_iron":3}}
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
		var btn := Art.button(_sheet,Rect2(54,151+_cards.size()*238,1172,211),"")
		btn.name = id
		btn.draw.connect(_draw_contract.bind(btn,id))
		btn.pressed.connect(depart.emit.bind(id))
		btn.tooltip_text = "出发  ·  "+str(BILLS[id].title)
		_cards.append(btn)
	var back := Art.button(_sheet,Rect2(1017,640,208,65),"返回广场")
	back.name = "Back"
	back.pressed.connect(closed.emit)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_sheet.scale = Vector2.ONE * minf(1., minf((size.x-64.)/_sheet.size.x,(size.y-52.)/_sheet.size.y))
	_sheet.position = (size-_sheet.size*_sheet.scale)*.5

func open() -> void:
	show()
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(self,"modulate:a",1.,.2).from(.18)
	for b in _cards: b.queue_redraw()
	_cards.front().grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("050e1bc7"))

func _draw_board() -> void:
	Art.plate(_sheet,Rect2(Vector2.ZERO,_sheet.size),Color("0c1929fc"),Art.BRASS,26.)
	Art.compass(_sheet,Vector2(106,78),48.,Art.BRASS)
	Art.star(_sheet,Vector2(106,78),29.)
	Art.caption(_sheet,"公会悬赏",Rect2(182,30,400,87),51,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(_sheet,"红铁镇   /   矿工公会",Rect2(714,38,504,70),25,Art.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	Art.caption(_sheet,"选择委托将开启新一趟三号井行程，可先于前室石碑整备与采矿。",Rect2(64,641,920,61),23,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)

func _draw_contract(btn: Button,id: String) -> void:
	var bill: Dictionary = BILLS[id]
	var accent := Art.MINT if id=="act1_vent_swarm" else Color("ffac76")
	var box := Rect2(5,5,212,201)
	Art.wash(btn,Rect2(3,3,546,205),Color(accent,.21),Color(accent,0.))
	btn.draw_texture_rect(bill.portrait,box,false)
	Art.wash(btn,Rect2(154,5,68,201),Color(Art.INK,0.),Color(Art.INK,.85))
	btn.draw_line(Vector2(220,12),Vector2(220,199),accent,2.)
	Art.caption(btn,bill.tag,Rect2(247,20,74,55),26,accent)
	Art.caption(btn,bill.title,Rect2(334,16,476,62),37,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(btn,bill.brief,Rect2(257,79,670,48),24,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	var loot := PackedStringArray(["星币 %d"%bill.gold,"经验 %d"%bill.exp])
	for key: String in bill.materials:
		loot.append("%s ×%d"%[GameState.ITEM_CATALOG[key].name,bill.materials[key]])
	Art.caption(btn,"    ·    ".join(loot),Rect2(257,135,681,56),25,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	btn.draw_line(Vector2(963,37),Vector2(963,174),Color(Art.BRASS,.7),1.)
	Art.star(btn,Vector2(1065,76),23.,accent)
	var shortcut := (id == "act1_vent_swarm" and RedIronDepthsBuilder.is_vent_ladder_dropped()) or (id == "act1_colossus_bounty" and RedIronDepthsBuilder.is_shift_office_open())
	var action := "近道直达" if shortcut else ("再次出发" if GameState.flags.get(bill.flag,false) else "出发探索")
	Art.caption(btn,action,Rect2(975,104,183,58),26,Art.IVORY)
