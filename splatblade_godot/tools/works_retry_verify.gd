extends "res://tools/bridge_route.gd"
## Test-only defeat injection. Re-entry, deployment and commands use the regular controls.
func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene=null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	GameState.reset_new_game(false)
	GameState.autosave_enabled=false
	GameState.flags.baldo_met=true
	GameState.flags.town_arrived=true
	GameState.flags.prologue_won=true
	for job in ["act1_mine_rescue","act1_colossus_bounty","act1_furnace_boss"]:
		if not await _test_retry(job):return
	GameState.set_battle_return("res://scenes/world/act1_red_iron_depths.tscn","shift_office")
	if not await _test_retry("act1_furnace_boss"):return
	print("RETRY_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(4)
	BgmManager.release_audio()
	# Fixed-fps headless frames can finish before the audio driver has mixed
	# a single buffer. Let the real audio thread drain after disposing the scene.
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _fall(mgr):
	for u in mgr._units:
		if u.team=="player":
			u.hp=0
			u.alive=false
			u.node.hide()
	_check(mgr._check_battle_end(),"defeat handled")
	await _wait_frames(8)
	return mgr._ui_layer.get_node("WorksRetry")

func _test_retry(job:String) -> bool:
	var boss:=job=="act1_furnace_boss"
	var rescue:=job=="act1_mine_rescue"
	var scene:=job if boss else "act1_red_iron_mine"
	var controller:="FurnaceBossManager" if boss else "ElevationTacticsManager"
	if not boss: GameState.pending_act1_battle=job
	GameState.flags.mine_early_crews=1 if boss else 0
	GameState.flags.mine_cleared=boss
	if boss:
		GameState.party.ash.sword_path="gale"
		GameState.party.ash.specialization="orbit"
	var from_office := GameState.battle_return_entry=="shift_office"
	var purse:=GameState.gold
	var inventory:=GameState.materials.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/world/"+scene+".tscn")
	_scene=await _arrive(scene)
	var mgr=_scene.get_node(controller)
	_story=_scene.get_node("StoryDialogueManager")
	if not await _advance_until(func():return mgr.state==2,"initial "+job):return false
	var old_id:=_scene.get_instance_id()
	var roster:={}
	for u in mgr._units:
		roster[u.id]=[u.cell,u.hp,u.sp,u.get("focus",-1)]
		if u.team=="player":u.focus=0
	if rescue:
		await _tap_control(mgr._btn_attack)
		if not _check(mgr.state==3,"touch attack"):return false
		await _tap_control(mgr._btn_attack)
		await _wait_frames(8)
		if mgr.state==1:await _tap_control(mgr._btn_move)
		await _settle_camera()
		await _tap_screen(get_viewport().get_camera_3d().unproject_position(mgr._board.grid_to_world(mgr._rescue.PLATES[0])+Vector3.UP*0.14))
		await _wait_frames(108)
		if not _check(mgr._rescue.count()==1 and mgr.state==1,"first cage"):return false
	elif boss:
		await _tap_control(mgr._orders.bell)
		if not _check(mgr._cooled and mgr._crew_calls==0,"spend support"):return false
	var panel=await _fall(mgr)
	if not _check(panel.visible and not mgr._hud_root.visible,"retry panel"):return false
	await _shot("retry_"+job+".png")
	await _tap_control(panel.again)
	await _wait_frames(16)
	_scene=await _arrive(scene)
	if not _scene or not _check(_scene.get_instance_id()!=old_id,"fresh arena"):return false
	mgr=_scene.get_node(controller)
	if not _check(mgr.state==2 and mgr._round_num==1 and mgr._active_unit.id=="ash","first turn without intro "+job):return false
	if not _check(mgr._units.size()==roster.size(),"party size"):return false
	for u in mgr._units:
		if not _check(u.alive and roster.get(u.id)==[u.cell,u.hp,u.sp,u.get("focus",-1)],"deployment "+u.id):return false
	if boss:
		if not _check(mgr._active_unit.get("spell")=="orbit","specialization retained"):return false
		if not _check(not mgr._cooled and mgr._crew_calls==1 and mgr._orders.ready_to_call,"support restored"):return false
	else:
		if not _check(mgr._battle_id==job and (mgr._rescue!=null)==rescue,"same encounter"):return false
		if rescue and not _check(mgr._rescue.count()==0,"reset cages"):return false
	panel=await _fall(mgr)
	await _tap_control(panel.retreat)
	_scene=await _arrive("act1_red_iron_depths" if from_office else "act1_red_iron_town")
	if not _scene:return false
	if from_office:
		var hero := _scene.get_node("Party/HeroAsh") as Node3D
		if not _check(hero.global_position.distance_to(RedIronDepthsBuilder.ENTRY_POSITIONS.shift_office)<0.32,"retreat to shift office"):return false
	if not _check(GameState.battle_return_scene.is_empty(),"discard return address"):return false
	if not _check(purse==GameState.gold and inventory==GameState.materials and GameState.flags.mine_cleared==boss and not GameState.flags.act1_boss_cleared,"no unearned victory"):return false
	print("RETRY_OK ",job," from_office=",from_office)
	return true
