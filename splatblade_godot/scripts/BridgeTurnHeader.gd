extends Control
## Keep one button per combatant so moving the order does not rebuild the HUD.
signal hint_requested

const Art := preload("res://scripts/TacticsArt.gd")
const STEP := 79.
const CROPS := {
	"baldo": Rect2(86, 18, 494, 494),
	"luna": Rect2(80, 0, 400, 355),
	"boss_frost_warden": Rect2(76, 29, 292, 252),
	"enemy_aurora_mage": Rect2(109, 36, 296, 251),
	"enemy_frost_wraith": Rect2(60, 7, 325, 278),
	"enemy_frost_scout": Rect2(100, 20, 284, 240),
	"enemy_mine_captain": Rect2(55, 24, 142, 129),
	"enemy_mine_axe": Rect2(45, 21, 147, 133),
	"enemy_mine_shield": Rect2(58, 16, 145, 132),
	"enemy_mine_bow": Rect2(48, 24, 142, 129),
	"enemy_mine_seer": Rect2(48, 21, 141, 128),
	"ash": Rect2(89, 17, 359, 327), "lyra": Rect2(54, 7, 365, 344),
	"mia": Rect2(86, 13, 362, 340), "kain": Rect2(78, 38, 348, 318),
	"enemy_iron_heavy": Rect2(81, 54, 100, 92), "enemy_raider": Rect2(97, 54, 100, 92),
	"enemy_astral_crossbow": Rect2(77, 54, 100, 92),
}

var _rail := Control.new()
var _goal := Button.new()
var _announcement := Control.new()
var _announcement_text := ""
var _announcement_tween: Tween
var intel := preload("res://scripts/TacticalIntel.gd").new()
var _round := 1
var _objective := ""
var _portraits: Dictionary
var _units := {}
var _spent: Array[String] = []
var objective_text := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_goal.name = "TacticalHintToggle"
	_goal.size = Vector2(322,94)
	Art.clear_button(_goal)
	_goal.tooltip_text = "查看战术提示"
	_goal.draw.connect(_paint_goal)
	_goal.pressed.connect(func() -> void: hint_requested.emit())
	add_child(_goal)
	_rail.name = "TurnOrder"
	_rail.mouse_filter = MOUSE_FILTER_IGNORE
	_rail.draw.connect(_paint_rail)
	add_child(_rail)
	intel.opened.connect(dismiss_announcement)
	_announcement.name = "TurnAnnouncement"
	_announcement.size = Vector2(330,54)
	_announcement.draw.connect(_paint_announcement)
	for c: Control in [intel,_announcement]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.hide()
		add_child(c)
	resized.connect(_layout_header)
	_layout_header()

func _layout_header() -> void:
	var left := MobileTouchOverlay._pad_left
	var safe := size.x-left-MobileTouchOverlay._pad_right
	var k := clampf(safe/1690.,.1,1.)
	_goal.scale = Vector2.ONE*k
	_goal.position = Vector2(left,24.*k)
	# Leave room for the widest right-hand panel (the furnace boss).
	var center := left+clampf(safe*.5,(350.+_rail.size.x*.5)*k,safe-(451.+_rail.size.x*.5)*k)
	for c: Control in [_rail,intel,_announcement]:
		c.scale = Vector2.ONE*k
		c.position = Vector2(roundf(center-c.size.x*k*.5),roundf((17. if c==_rail else 132.)*k))

func _paint_goal() -> void:
	var tint := Art.GOLD if _goal.is_hovered() else Art.BRASS
	Art.plate(_goal,Rect2(24,2,298,90),Art.SHADOW,tint,18.)
	_goal.draw_circle(Vector2(50,47),50,Art.INK)
	Art.compass(_goal,Vector2(50,47),48,tint)
	_goal.draw_circle(Vector2(50,47),30.,Art.INK)
	Art.caption(_goal,"%02d"%_round,Rect2(18,20,64,53),34,Art.GOLD)
	Art.caption(_goal,"回 合",Rect2(109,9,90,32),19,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(_goal,_objective,Rect2(109,38,164,43),26,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	_goal.draw_arc(Vector2(290,47),17.,0,TAU,36,tint,1.6,true)
	Art.caption(_goal,"?",Rect2(275,29,30,35),23,Art.GOLD)

func _paint_rail() -> void:
	if _units.is_empty(): return
	Art.plate(_rail,Rect2(20,19,_rail.size.x-23,62),Art.SHADOW,Art.BRASS,24.)

func set_order(ordered: Array[Dictionary], portraits: Dictionary, round_number: int, breach: bool, spent: Array[String] = []) -> void:
	intel.set_units(ordered,spent)
	_round = round_number
	_objective = objective_text if objective_text != "" else ("护送米娅撤离" if breach else "击退一名重卫")
	_goal.queue_redraw()
	_portraits = portraits
	_spent = spent
	_units.clear()
	var x := 0.
	for i in ordered.size():
		var u := ordered[i]
		var id := str(u.id)
		_units[id] = u
		var card := _rail.get_node_or_null("TurnCard_"+id) as Button
		if not card:
			card = Button.new()
			card.name = "TurnCard_"+id
			Art.clear_button(card)
			card.draw.connect(_paint_card.bind(card,id))
			intel.bind_card(card,id)
			_rail.add_child(card)
		card.size = Vector2(104 if i==0 else STEP,100)
		card.position = Vector2(x,0)
		card.modulate = Color("8993a6dc") if id in spent else Color.WHITE
		card.queue_redraw()
		x+=card.size.x
	for card in _rail.get_children():
		if not _units.has(str(card.name).trim_prefix("TurnCard_")):
			_rail.remove_child(card)
			card.queue_free()
	_rail.size = Vector2(x+7.,104.)
	_rail.queue_redraw()
	_layout_header()

func _paint_card(card: Button, id: String) -> void:
	if not _units.has(id): return
	var u: Dictionary = _units[id]
	var ally: bool = u.team=="player"
	var first := card.position.x==0.
	var p := card.size*.5
	var r := 40. if first else 29.
	var key := id+"_determined"
	var crop := id
	if not _portraits.has(key):
		key=str(u.get("sprite_stem","enemy"))
		crop=key
	var tex := _portraits.get(key,_portraits.get(id)) as Texture2D
	var tint := Art.MINT if ally else Art.CORAL
	if first:
		card.draw_circle(p,51.,Art.SHADOW)
		Art.compass(card,p,49.,Art.GOLD)
	Art.portrait(card,p,r,tex,CROPS.get(crop,Rect2()),Art.GOLD if first or card.is_hovered() else tint)
	if not ally:
		var v := p+Vector2(0,-r+1)
		card.draw_colored_polygon(PackedVector2Array([v+Vector2(-10,-5),v+Vector2(10,-5),v+Vector2(0,8)]),Art.CORAL)
	var bar := Rect2(p.x-r*.78,p.y+r-5,r*1.56,5.)
	card.draw_rect(bar.grow(2.),Art.SHADOW)
	card.draw_rect(bar,Color("354352"))
	bar.size.x *= clampf(float(u.hp)/maxi(1,u.max_hp),0.,1.)
	card.draw_rect(bar,tint)
	if first: Art.star(card,p+Vector2(0,49),11.,Art.GOLD)
	elif id in _spent:
		card.draw_line(p+Vector2(-20,-20),p+Vector2(20,20),Art.IVORY,3.,true)

func update_health(unit: Dictionary) -> void:
	var id := str(unit.id)
	if not _units.has(id): return
	_units[id] = unit
	_rail.get_node("TurnCard_"+id).queue_redraw()
	intel.update_health(unit)

func _paint_announcement() -> void:
	Art.plate(_announcement,Rect2(Vector2.ZERO,_announcement.size),Art.SHADOW)
	Art.caption(_announcement,_announcement_text,Rect2(14,0,302,54),25,Art.IVORY)

func announce(actor: String, phase: String = "") -> void:
	dismiss_announcement()
	_announcement_text = (phase + " · " + actor.trim_prefix("猎星队长 ")) if phase != "" else (actor + "的回合")
	_announcement.modulate.a = 0.0
	_announcement.show()
	_announcement.queue_redraw()
	_announcement_tween = create_tween()
	_announcement_tween.tween_property(_announcement,"modulate:a",1.,.1)
	_announcement_tween.tween_interval(.67)
	_announcement_tween.tween_property(_announcement,"modulate:a",0.,.18)
	_announcement_tween.tween_callback(_announcement.hide)

func fold(value: bool) -> void:
	if value:
		intel.close()
		dismiss_announcement()
	visible = not value

func dismiss_announcement() -> void:
	if _announcement_tween: _announcement_tween.kill()
	_announcement.hide()
