extends "res://tools/bridge_route.gd"

const TOWN := "res://scenes/world/act1_red_iron_town.tscn"
const GRID := preload("res://scripts/RedIronTownBuilder.gd")
var town
var machine

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _town() -> bool:
	get_tree().change_scene_to_file(TOWN)
	_scene = await _arrive("act1_red_iron_town")
	if _scene==null: return false
	town = _scene.get_node("TownNpcController")
	_story = _scene.get_node("StoryDialogueManager")
	_hero = _scene.get_node("Party/HeroAsh")
	machine = _scene.get_node("TownEnvironment/ShiftBell")
	return _check(town._hoist==machine,"active hoist")

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.flags.prologue_won=true
	GameState.flags.bridge_reply="bell"
	if not await _town():return
	if not _check(machine._brake.visible and not machine._tag.visible and not GameState.turn_shift_tag(GameState.SHIFT_FACES[0]),"seal before rescue"):return
	for i in 3:
		if not await _advance_until(func(): return _story._phase==2 and _story._index==i,"arrival "+str(i)):return
		await _wait_frames(49)
		if not _check(not _hero.input_enabled and not town._lift_marker.is_visible_in_tree(),"quiet frame"):return
		await _shot(["square.png","chains.png","smith.png"][i])
	if not await _advance_until(func():return _hero.input_enabled,"arrival complete"):return
	if not _check(_hero.is_visible_in_tree() and town._street_actors.is_empty(),"restore party"):return
	_hero.travel_to_landmark(GRID.LIFT_LANDING)
	await _wait_frames(31)
	await _key(KEY_F)
	if not _check(_hero.input_enabled and machine.travel==0.,"sealed lift"):return
	await _shot("sealed.png")
	GameState.flags.baldo_met=true
	GameState.flags.mine_cleared=true
	GameState.flags.mine_early_crews=2
	GameState.grant_battle_rewards(380,200,true)
	if not await _town():return
	_hero.travel_to_landmark(GRID.ORE_CART+Vector3.BACK*1.52)
	await _wait_frames(44)
	if not _check(town._near_cart and machine._tag.visible and not machine._brake.visible,"unloaded cart"):return
	await _shot("unlocked.png")
	var hp:=GameState.get_hero_max_hp("baldo")
	var atk:=GameState.get_hero_atk("baldo")
	var total:=GameState.owned_equipment.size()
	if not await _inspect():return
	await _shot("token.png")
	await _key(KEY_ESCAPE)
	await _wait_frames(14)
	if not _check(_hero.input_enabled and GameState.shift_tag()=="" and not GameState.exploration_blocked(),"cancel"):return
	if not await _inspect():return
	var panel=town._ui_layer.get_node("ShiftTagPanel")
	await _tap_control(panel.choices[0])
	await _wait_frames(22)
	if not _check(GameState.get_hero_max_hp("baldo")==hp+18 and GameState.get_hero_atk("baldo")==atk and GameState.owned_equipment.size()==total+1,"equip hp"):return
	if not await _inspect():return
	await _shot("turn.png")
	await _key(KEY_1)
	if not _check(GameState.exploration_blocked() and not _hero.input_enabled,"same side stays"):return
	await _key(KEY_2)
	await _wait_frames(42)
	if not _check(GameState.get_hero_max_hp("baldo")==hp and GameState.get_hero_atk("baldo")==atk+5 and GameState.owned_equipment.size()==total+1,"replace, no stack"):return
	if not _check(machine._markers[1].visible and not machine._markers[0].visible,"turn enamel"):return
	await _shot("worn.png")
	if not _check(GameState.save_game() and GameState.load_game(),"save reload"):return
	if not _check(GameState.get_hero_equipped_id("baldo","relic")=="rel_shift_ember" and GameState.get_hero_atk("baldo")==atk+5,"persist owner"):return
	GameState.equip_item("ash","rel_shift_ember")
	if not _check(GameState.turn_shift_tag("rel_shift_haven") and GameState.get_equipment_owner("rel_shift_haven")=="ash","transfer"):return
	GameState.unequip_slot("ash","relic")
	if not _check(GameState.turn_shift_tag("rel_shift_ember") and GameState.get_equipment_owner("rel_shift_ember")=="","stay unequipped"):return
	GameState.equip_item("baldo","rel_shift_ember")
	_hero.travel_to_landmark(GRID.LIFT_LANDING)
	await _wait_frames(32)
	if not _check(town._near_lift and not town._near_cart,"lift priority"):return
	await _key(KEY_F)
	await _wait_frames(17)
	if not _check(not _hero.input_enabled and machine.travel>0. and machine.travel<1.82,"rising"):return
	await _shot("grille.png")
	await _key(KEY_F)
	await _wait_frames(13)
	if not _check(machine.travel>1.62 and machine._drum.rotation.z<-.2 and machine._weights.position.y<1.1,"winch"):return
	await _shot("hoist.png")
	_scene=await _arrive("act1_furnace_boss")
	if not _scene:return
	var battle=_scene.get_node("FurnaceBossManager")
	var found:=false
	for u in battle._units:
		if u.id=="baldo":found=u.atk_dmg==atk+5
	if not _check(found,"equipped attack in furnace"):return
	print("SHIFT_DONE checks=",checks," failed=",_failures," atk=",atk," boosted=",atk+5)
	_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 44:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _inspect() -> bool:
	await _key(KEY_F)
	await _wait_frames(27)
	return _check(town._ui_layer.has_node("ShiftTagPanel") and GameState.exploration_blocked() and not _hero.input_enabled,"tag and modal")
