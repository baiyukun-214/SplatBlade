extends "res://tools/ice_passage_verify.gd"
## Direct village route on wide phones. Short screens take the rescue detour.
## Let enemy turns and tides resolve naturally. No damage or defeat injection.
func _ready() -> void:
	if not await _setup_village():return
	if not await _route_to_ice():return
	var coins := GameState.gold
	if not await _wait_for_loss():return
	if not _check(await _recover(false),"first retreat"):return
	if not await _enter_again():return
	if not await _wait_for_loss():return
	if not _check(await _recover(true),"fresh arena"):return
	if not await _confirm_leave():return
	if not _check(not clipped and failures==0 and FileAccess.get_sha256(GameState.SAVE_PATH)==manual,"floor and save"):return
	if not _check(GameState.gold==coins and not GameState.flags.get("act2_frostlake_cleared",false) and not GameState.party.luna.recruited,"no bonus"):return
	_hero=null
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	print("ICE_RETREAT_DONE checks=",checks," taps=",_taps," failures=",_failures)
	get_tree().quit(_failures)

func _route_to_ice() -> bool:
	if not wide:
		if not await _enter() or not await _cave():return false
		await _tap_control(below._boss_prep.btn_enter)
		return await _load_ice(false)
	village = _scene.get_node("FrostlakeNpcController")
	await steer(11.5,2.32)
	await steer(11.5,-6.67)
	return await _enter_again()

func _enter_again() -> bool:
	if wide:
		if not _check(village._near_departure and not GameState.flags.has("lake_tone"),"direct pier departure"):return false
		await _tap_control(village._field.prompt)
		await _wait_frames(21)
		var prep: BossPrepOverlay = village._ui_layer.get_node("BossPrepOverlay")
		if not _check(prep.visible and prep._party_lbl.text.contains("5 人") and prep._support_lbl.text.contains("未调音"),"no song"):return false
		await _shot("direct.png")
		await _tap_control(prep.btn_enter)
	else:
		await steer(12.02,.43)
		await steer(12.02,-.98)
		if not await _action("boss_gate"):return false
		await _tap_control(below._boss_prep.btn_enter)
	return await _load_ice(false)

func _load_ice(retry: bool) -> bool:
	_hero = null
	await _wait_frames(18)
	_scene = await _arrive("act2_frostlake_battle")
	if not _scene:return false
	combat = _scene.get_node("FrostlakeTacticsManager")
	_story = _scene.get_node("StoryDialogueManager")
	if not retry:
		if not await _advance_until(func():return combat.state==2,"enter lake"):return false
	await _wait_frames(12)
	if not _check(combat.state==2 and combat._round_num==1 and combat._active_unit.id=="luna" and combat._retreat.visible,"ready at round 1"):return false
	if not wide and not _check(combat._active_unit.get("spell")=="pierce" and Passage.choice()=="escort","specialization restored"):return false
	return _check(combat._units.all(func(u):return u.alive and u.hp>0),"roster reset")

func _wait_for_loss() -> bool:
	var m= combat
	for i in 3200:
		if m._ui_layer.has_node("WorksRetry"):
			await _wait_frames(12)
			var panel = m._ui_layer.get_node("WorksRetry")
			print("ICE_LOSS ",m._round_num," ",panel.retreat.text," ",GameState.gold)
			await _shot("defeat.png")
			return _check(panel.retreat.text==("返回冰湖渡口" if wide else "退回候船点") and not m._hud_root.visible,"fallback")
		if m.state in [1,2] and m._btn_wait.is_visible_in_tree() and not m._btn_wait.disabled:
			await _tap_control(m._btn_wait)
		await _wait_frames(4)
	return _check(false,"waiting for defeat")

func _recover(restart: bool) -> bool:
	var panel = combat._ui_layer.get_node("WorksRetry")
	await _tap_control(panel.again if restart else panel.retreat)
	if restart:return await _load_ice(true)
	return await _landing()

func _landing() -> bool:
	_scene = await _arrive("act2_frostlake_village" if wide else "act2_frostlake_underbridge")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(22)
	if wide:village = _scene.get_node("FrostlakeNpcController")
	else:below = _scene.get_node("FrostlakeUnderbridgeController")
	var destination := Vector3(11.5,0,-6.65) if wide else Vector3(9.8,.45,.4)
	print("ICE_LANDING ",_hero.global_position," ",_save().current_scene)
	await _shot("back.png")
	return _check(_hero.input_enabled and _hero.global_position.distance_to(destination)<.32 and GameState.battle_return_scene.is_empty() and _save().current_scene==_scene.scene_file_path,"landing")

func _confirm_leave() -> bool:
	var m=combat
	var before := int(m._active_unit.sp)
	for i in 2:
		await _tap_control(m._retreat)
		await _wait_frames(9)
		var panel = m._ui_layer.get_node_or_null("WorksRetry")
		if not _check(panel!=null and panel.again.text=="继续战斗" and m.state==0,"confirmation"):return false
		if i==0:
			await _shot("confirm.png")
			await _tap_control(panel.again)
			await _wait_frames(8)
			if not _check(m.state==2 and m._active_unit.id=="luna" and m._active_unit.sp==before and m._hud_root.visible,"cancel keeps turn"):return false
			await _shot("continue.png")
		else:await _tap_control(panel.retreat)
	return await _landing()
