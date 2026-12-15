extends "res://tools/bridge_route.gd"
## Dedicated close cameras and controlled positions for the two sentinels.
var battle
var rig
var hound: Dictionary
var owl: Dictionary

func _process(delta:float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _close(u:Dictionary,offset:Vector3) -> void:
	var center:Vector3=u.node.global_position+Vector3.UP*.82
	rig.start_cinematic_override(center+offset,center)

func _parts(unit:Dictionary) -> int:
	var n:=0
	for mesh in unit.sentinel.joints.values():
		n+=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()
	return n/3

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.trial_session=true
	GameState.autosave_enabled=false
	GameState.flags.rift_answer="lantern"
	for id in GameState.party:
		GameState.party[id].recruited=true
		GameState.party[id].level=4
	GameState.wilderness_encounter_mode="dragon_boss"
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
	_scene=await _arrive("act_wilderness_battle")
	if not _scene:return
	_story=_scene.get_node("StoryDialogueManager")
	battle=_scene.get_node("WildernessBattleManager")
	rig=battle._camera_rig
	hound=battle._units[6]
	owl=battle._units[7]
	var boss=battle._get_dragon_unit()
	if not await _advance_until(func():return _story._phase==2 and _story._index==5,"guardians"):return
	await _wait_frames(48)
	if not _check(_parts(hound)==14396 and _parts(owl)==13808 and not owl.node.has_node("Sprite3D") and not hound.node.has_node("Sprite3D"),"rigged meshes"):return
	if not _check(owl.face.resource_path.ends_with("portrait_rift_owl.png") and hound.face.resource_path.ends_with("portrait_rift_hound.png"),"portrait paths"):return
	await _shot("pair.png")
	if not await _advance_until(func():return battle.state==2,"deployment"):return
	await _wait_frames(42)
	if not _check(hound.sentinel._linked and owl.sentinel._linked and battle._trial.knocks==1,"initial links"):return
	await _shot("field.png")
	await _tap_control(battle._dock._faces.get_node("TurnCard_drake_1"))
	await _wait_frames(7)
	await _shot("guard.png")
	battle._fold_tactics()
	_close(hound,Vector3(2.23,.82,2.81))
	await _wait_frames(24)
	await _shot("hound.png")
	var tip:Vector3=owl.sentinel.joints[&"WingR"].rotation
	_close(owl,Vector3(3.17,1.37,1.58))
	await _wait_frames(23)
	if not _check(owl.sentinel.joints[&"WingR"].rotation.distance_to(tip)>.09,"flight"):return
	await _shot("owl.png")
	rig.end_cinematic_override(true)
	battle._restore_tactics()
	var ash=battle._units[0]
	if not _check(ash.focus == 63 and ash.focus_gain == 31 and ash.armor == 2, "Lv4 Ash speed, focus and armor %s" % [ [ash.focus,ash.focus_gain,ash.armor] ]):return
	var probe: Dictionary = {"team":"player","id":"ash"}
	var rules := preload("res://scripts/CombatFocus.gd")
	rules.prepare(probe)
	if not _check(not rules.connect_hit(probe) and probe.focus == 94 and rules.ready(probe),"primed on second hit"):return
	if not _check(rules.direct(probe,hound,20)==27 and rules.direct(probe,hound,20)==27 and probe.focus==94,"preview twice, no spending"):return
	if not _check(rules.connect_hit(probe) and probe.focus==25 and not rules.ready(probe),"carry"):return
	if not _check(rules.direct(hound,ash,1)==1 and rules.direct(hound,ash,9)==7,"armor floor"):return
	# Simulate one earlier regular hit. The next real input must spend only once.
	ash.focus = 94
	var before: int = hound.hp
	var crit := roundi(ash.atk_dmg * 1.35)
	battle._dock.queue_redraw()
	ash.cell=Vector2i(4,1)
	ash.node.global_position=RedIronMineBuilder.grid_to_world(ash.cell)
	await _wait_frames(51)
	await _key(KEY_2)
	await _key(KEY_LEFT)
	if not _check("攻−6" in battle._dock.forecast and ("暴击 −%d" % crit) in battle._dock.forecast and ash.focus==94,"sever preview"):return
	await _shot("preview.png")
	await _key(KEY_ENTER)
	if not await _advance_until(func():return not hound.sentinel._linked,"cut by input"):return
	await _wait_frames(3)
	if not _check(battle._trial.knocks==2 and hound.atk_dmg==9 and owl.atk_dmg==15 and hound.sentinel._recoil>0.,"one weakened"):return
	if not _check(ash.focus==25 and hound.hp==before-crit,"critical matches actual hp"):return
	await _shot("cut.png")
	if not await _advance_until(func():return battle.state==2,"next"):return
	battle._apply_damage(hound,1,false)
	if not _check(battle._trial.knocks==2 and hound.atk_dmg==9,"no double reduction"):return
	battle._trial.answer(boss)
	battle._refresh_boss_bar()
	if not _check(battle._trial.broken and not owl.sentinel._linked and owl.atk_dmg==15,"other link released without reduction"):return
	battle._clear_tile_highlights()
	battle.state=5
	battle._set_commands_enabled(false)
	battle._fold_tactics()
	await _wait_frames(16)
	var hp:int=ash.hp
	_close(hound,Vector3(1.68,.79,3.53))
	var shot:=hound.node.global_position as Vector3
	rig.set_cinematic_pose(shot+Vector3(2.13,1.56,3.53),shot+Vector3(.64,.8,0))
	battle._execute_action(hound,ash,false)
	await _wait_frames(7)
	await _shot("leap.png")
	await _wait_frames(27)
	if not _check(ash.hp==hp-7 and hound.sentinel._strike<0.,"weaker bite"):return
	battle._round_num+=1
	battle._trial.plan(boss,battle._units,battle._round_num)
	battle._refresh_boss_bar()
	if not _check(hound.atk_dmg==15 and hound.sentinel._linked,"new round"):return
	battle._trial.clear()
	battle._refresh_boss_bar()
	ash.cell=Vector2i(5,4)
	ash.node.global_position=RedIronMineBuilder.grid_to_world(ash.cell)
	shot=owl.node.global_position
	rig.set_cinematic_pose(shot+Vector3(2.26,2.63,5.16),shot+Vector3(1.46,.73,0))
	hp=ash.hp
	battle._execute_action(owl,ash,false)
	await _wait_frames(5)
	await _shot("lift.png")
	await _wait_frames(5)
	await _shot("bolt.png")
	await _wait_frames(23)
	if not _check(ash.hp==hp-13,"owl hits once"):return
	battle._move_unit_smooth(hound,Vector2i(4,1))
	await _wait_frames(4)
	if not _check(hound.sentinel._motion,"walk"):return
	await _wait_frames(17)
	if not _check(not hound.sentinel._motion and hound.cell==Vector2i(4,1),"recovery"):return
	battle._apply_damage(owl,999,false)
	await _wait_frames(6)
	await _shot("scatter.png")
	await _wait_frames(15)
	if not _check(not owl.alive and not owl.node.visible and not owl.sentinel.is_processing(),"owl gone"):return
	print("SENTINEL_DONE checks=",checks," failed=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
