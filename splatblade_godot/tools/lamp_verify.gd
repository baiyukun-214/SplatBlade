extends "res://tools/bridge_route.gd"

const Lamp := preload("res://scripts/TenthLamp.gd")
const Journal := preload("res://scripts/PartyJournal.gd")
const TOWN := "res://scenes/world/act1_red_iron_town.tscn"
var ctrl: TownInteriorController

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _room(id: String) -> bool:
	GameState.interior_id=""
	get_tree().change_scene_to_file(TOWN)
	_scene=await _arrive("act1_red_iron_town")
	if not _scene: return false
	var town=_scene.get_node("TownNpcController")
	_hero=_scene.get_node("Party/HeroAsh")
	var door: Dictionary={}
	for row in town._doors:
		if row.id==id:door=row
	if not _check(not door.is_empty(),"has door "+id):return false
	var pos: Vector3=door.pos+Vector3.BACK*.94
	if not _check(_hero._has_ground(pos),"walkable "+id):return false
	_hero.travel_to_landmark(pos)
	await _wait_frames(28)
	print("DOOR ",id," ",town._field.prompt.text)
	if not _check(town._nearest_door.get("id","")==id and town._field.prompt.visible,"enter "+id):return false
	if id=="miner_hall" and Lamp.ready(): await _shot("return.png")
	await _key(KEY_F)
	if not _check(GameState.interior_id==id,"entered "+id):return false
	_scene=await _arrive("act1_town_interior")
	if not _scene:return false
	ctrl=_scene.get_node("TownInteriorController")
	_hero=ctrl._hero
	await _wait_frames(33)
	var hud=MobileTouchOverlay._perimeter
	return _check(_hero.input_enabled and ctrl._nearest.get("kind","")!="exit" and hud._indoor and hud._region==Lamp.ROOMS[id] and hud.roster.size.y==102,"entrance "+id)

func _fit() -> bool:
	var label:=ctrl._lore_body_lbl
	var n:=label.get_line_count()
	print("PAGE ",ctrl._lore_title_lbl.text," lines=",n," height=",label.size.y," page=",ctrl._page.get_global_rect())
	return _check(get_viewport().get_visible_rect().encloses(ctrl._page.get_global_rect()) and label.position.y+label.size.y<522. and label.get_visible_line_count()>=n,"page content "+ctrl._lore_title_lbl.text)

func _read_at(at: Vector3) -> bool:
	_hero.travel_to_landmark(at)
	await _wait_frames(16)
	if ctrl._nearest.get("clue","")=="tavern":await _shot("bar.png")
	if not _check(ctrl._field.prompt.visible and ctrl._nearest.kind=="lore","prompt "+str(at)):return false
	await _key(KEY_F)
	await _wait_frames(10)
	return _check(ctrl._reading and not _hero.input_enabled and GameState.exploration_blocked(),"reading") and _fit()

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	if OS.has_environment("LAMP_TOUCH"):
		MobileTouchOverlay.mobile_active=true
		get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile", 1.45))
		await _wait_frames(3)
	GameState.reset_new_game(false)
	GameState.current_scene=TOWN
	GameState.flags.town_arrived=true
	GameState.flags.prologue_won=true
	GameState.pending_prologue_intro=false
	var mei:=Vector3(-2.4,0,1.6)
	if not await _room("miner_hall"):return
	await _shot("empty.png")
	if not await _read_at(mei):return
	if not _check(not ctrl._choices[0].visible and not Lamp.choose("lift") and "九个" in ctrl._lore_body_lbl.text,"locked"): return
	await _key(KEY_ESCAPE)
	var n:=0
	for id in ["guild_hall","tavern","workshop","smithy"]:
		if not await _room(id):return
		await _shot(id+".png")
		for item in ctrl._interactables:
			if not item.has("clue"):continue
			if not await _read_at(item.pos):return
			n+=1
			if not _check(ctrl._reverse and Lamp.count()==n and not Lamp.mark(id),"first "+id):return
			await _shot(id+"_note.png")
			await _key(KEY_C)
			if not _check(not PartyMenuOverlay._is_open,"modal guard"):return
			await _tap_control(ctrl._flip)
			await _wait_frames(5)
			if not _check(not ctrl._reverse and ctrl._lore_title_lbl.text==item.title,"original page") or not _fit():return
			await _key(KEY_RIGHT)
			if not _check(ctrl._reverse and Lamp.count()==n,"no duplicate"):return
			await _key(KEY_F)
			if not _check(not ctrl._reading and _hero.input_enabled,"close"):return
	if not _check(n==4 and not Lamp.ready() and not Lamp.choose("hall"),"must rescue"):return
	if not _check(GameState.save_game() and GameState.load_game() and Lamp.count()==4 and GameState.get_safe_resume_scene()==TOWN,"notes retained"):return
	GameState.flags.mine_cleared=true
	GameState.flags.baldo_met=true
	GameState.grant_battle_rewards(300,200,true)
	for i in 3:
		GameState.flags.mine_early_crews=i
		if not _check(["汤都凉了","热了两遍","阀房"][i] in Lamp.after_mine(),"roster"):return
	if not await _room("miner_hall"):return
	await _shot("full.png")
	if not await _read_at(mei):return
	if not _check(ctrl._choices[0].visible and not Lamp.choose("unknown"),"choices"):return
	await _shot("choice.png")
	await _key(KEY_ESCAPE)
	if not _check(Lamp.ready() and Lamp.TOKEN not in GameState.owned_equipment,"cancel"):return
	if not await _read_at(mei):return
	await _tap_control(ctrl._choices[1])
	await _wait_frames(9)
	if not _check(ctrl._details.has_node("TomsLamp") and not Lamp.choose("lift") and "长桌" in Journal.entries("baldo").back().title,"hall") or not _fit():return
	await _shot("meal.png")
	await _tap_control(ctrl._close)
	await _wait_frames(14)
	if not _check(not ctrl._reading and GameState.save_game() and GameState.load_game(),"reload"):return
	if not await _room("miner_hall"):return
	if not _check(ctrl._details.has_node("TomsLamp") and GameState.owned_equipment.count(Lamp.TOKEN)==1,"persistence"):return
	await _shot("table.png")
	GameState.unequip_slot("baldo","relic")
	var spd:=GameState.get_hero_spd("baldo")
	var crit:=GameState.get_hero_crit("baldo")
	GameState.equip_item("baldo",Lamp.TOKEN)
	if not _check(GameState.get_hero_spd("baldo")==spd+3 and GameState.get_hero_crit("baldo")==crit+5,"stat bonus"):return
	# A fresh save for the mutually exclusive alternative.
	GameState.reset_new_game(false)
	GameState.current_scene=TOWN
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"baldo_met":true,"mine_cleared":true},true)
	GameState.pending_prologue_intro=false
	if not _check(not Lamp.placed() and Lamp.count()==0 and Lamp.TOKEN not in GameState.owned_equipment,"new game"):return
	for key in Lamp.CLUES: Lamp.mark(key)
	if not await _room("miner_hall"):return
	if not await _read_at(mei):return
	await _key(KEY_1)
	if not _check(GameState.flags.get("tenth_lamp")=="lift" and not ctrl._details.has_node("TomsLamp") and "井口" in Journal.entries("baldo").back().title,"lift"):return
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_scene=await _arrive("act1_red_iron_town")
	if not _scene:return
	if not _check(_scene.has_node("TownEnvironment/ShiftBell/TomsLamp") and GameState.interior_id=="","town lamp"):return
	_hero=_scene.get_node("Party/HeroAsh")
	_hero.travel_to_landmark(preload("res://scripts/RedIronTownBuilder.gd").LIFT_LANDING+Vector3.BACK*1.4)
	await _wait_frames(54)
	await _shot("lift.png")
	print("LAMP_DONE checks=",checks," failed=",_failures)
	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
	await _wait_frames(4)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(int(_failures>0))
