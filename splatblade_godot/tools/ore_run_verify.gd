extends "res://tools/shaft_jobs_verify.gd"
## Dispatch, real defeat, retry and settlement. No combat state writes.
const Train := preload("res://scripts/OreRun.gd")
var m: ElevationTacticsManager
var gold_before: int
var iron_before: int
var run_id: int

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(6)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	wide = get_viewport().get_visible_rect().size.x>1500
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"baldo_met":true,"shaft_rail_cleared":not wide},true)
	GameState.pending_prologue_intro = false
	if not await _dispatch(Train.ID,true):return
	if not _check(preload("res://scripts/SkillPaths.gd").select("ash","gale",true),"select orbit"):return
	gold_before = GameState.gold
	iron_before = GameState.get_item_count("star_iron")
	run_id = GameState.depths_state.run_id
	if not await _gate(true):return
	if not await _defeat(false):return
	if not await _retry(true):return
	if not await _defeat(true):return
	if not await _retry(false):return
	if not await _gate(false):return
	if not await _deliver():return
	if not await _back_to_board(false):return
	if not await _dispatch(Train.ID,false):return
	if not _check(GameState.depths_state.run_id==run_id+1 and GameState.gold==gold_before+320 and GameState.get_item_count("star_iron")==iron_before+(4 if wide else 3),"repeat job starts clean"):return
	print("ORE_DONE checks=",checks," failures=",failures+_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if failures+_failures==0 else 1)

func _gate(first: bool) -> bool:
	if first:await trail("rail_signal")
	await steer(10.13,13.44)
	if not _check(ctrl._nearest_poi=="rail_signal","reach signal "+ctrl._nearest_poi):return false
	await _shot("dispatch.png")
	await use("rail_signal",18)
	if not _check(ctrl._prep_card.visible and ctrl._prep_card.is_armed(),"gate card"):return false
	if first:
		await _shot("prep.png")
		await _tap_control(ctrl._prep_card.btn_cancel)
		await _wait_frames(15)
		if not _check(not ctrl._prep_card.visible and _hero.input_enabled,"cancel to shaft"):return false
		await use("rail_signal",18)
	await _tap_control(ctrl._prep_card.btn_enter)
	_hero = null
	return await _arrival()

func _arrival() -> bool:
	_scene = await _arrive("act1_red_iron_mine")
	if not _scene:return false
	m = _scene.get_node("ElevationTacticsManager")
	if not await _turn("ash"):return false
	await _wait_frames(28)
	var train := m._train
	if not _check(train!=null and m._round_num==1 and train.steps==0 and train.cell==Train.START and train.hull==(2 if wide else 3),"fresh wagon"):return false
	if not _check(m._active_unit.get("spell")=="orbit" and m._active_unit.hp==m._active_unit.max_hp,"fresh crew with orbit"):return false
	if not _check(train.cell not in m._reachable_cells and not m._can_push_to(Vector2i(5,3),train.cell),"no walking or knockback through wagon"):return false
	if not _check(train._panel.get_global_rect().end.x<=get_viewport().get_visible_rect().size.x-64,"safe HUD"):return false
	if not _check(train.lamps.size()==train.capacity and train.axles.size()==2 and train.wagon.global_position.is_equal_approx(RedIronMineBuilder.grid_to_world(Train.START)),"wagon on track"):return false
	print("ORE_BOARD armor=",train.hull," cell=",train.cell," skill=",m._active_unit.skill_name)
	await _shot("start.png")
	return true

func _turn(id: String) -> bool:
	for i in 1050:
		if m.state in [1,2] and m._active_unit.id==id:return true
		await _wait_frames(1)
	return _check(false,"expected turn "+id+" got "+str(m.state)+" "+str(m._active_unit.get("id","")))

func _walk_cell(cell: Vector2i) -> bool:
	if not _check(cell in m._reachable_cells,"legal "+str(cell)+" "+m._active_unit.id):return false
	await _settle_camera()
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(m._board.grid_to_world(cell)+Vector3.UP*0.14))
	await _wait_frames(54)
	return _check(m.state==1 and m._active_unit.cell==cell,"at "+str(m._active_unit.cell)+" want "+str(cell))

func _break_guard() -> bool:
	var foe: Dictionary = m._get_unit_at(Vector2i(3,3))
	if not _check(foe.get("id")=="breaker","last stone guard"):return false
	await _settle_camera()
	await _tap_control(m._btn_ult)
	await _wait_frames(9)
	if not _check(foe.cell in m._targetable_cells,"within leap"):return false
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(foe.node.global_position+Vector3.UP*0.74))
	if not await _turn("baldo"):return false
	return _check(not foe.alive,"stop last charge")

func _defeat(timeout: bool) -> bool:
	# On the second attempt use both area attacks, but deliberately never
	# escort the cart. A cleared battlefield alone must not give a payout.
	for round_index in 4:
		for id in ["ash","baldo","lyra","mia"]:
			if not await _turn(id):return false
			if timeout and round_index==1 and id=="ash":
				if not await _walk_cell(Vector2i(4,2)) or not await _break_guard():return false
				continue
			var blast: bool = timeout and id in ["baldo","lyra"] and round_index==0
			await _tap_control(m._btn_ult if blast else m._btn_wait)
			await _wait_frames(6)
		for i in 920:
			if m._ui_layer.has_node("WorksRetry") or m.state==2:break
			await _wait_frames(1)
		print("ORE_WAIT timeout=",timeout," round=",round_index+1," hull=",m._train.hull," steps=",m._train.steps)
		if m._ui_layer.has_node("WorksRetry"):break
		if round_index==0:await _shot("delayed.png" if timeout else "hit.png")
	if not _check(m._ui_layer.has_node("WorksRetry"),"defeat prompt"):return false
	if not _check((m._round_num==4 and m._train.hull>0) if timeout else m._train.hull==0,"correct reason"):return false
	await _wait_frames(14)
	await _shot("timeout.png" if timeout else "wreck.png")
	return _unpaid()

func _unpaid() -> bool:
	var st := GameState.depths_state
	return _check(st.run_id==run_id and st.active_run_tag==Train.ID and GameState.gold==gold_before and GameState.get_item_count("star_iron")==iron_before and not GameState.flags.get("ore_train_delivered",false),"no victory or reward")

func _retry(restart: bool) -> bool:
	var old := _scene.get_instance_id()
	var panel = m._ui_layer.get_node("WorksRetry")
	await _tap_control(panel.again if restart else panel.retreat)
	await _wait_frames(18)
	if restart:
		if not await _arrival():return false
		if not _check(old!=_scene.get_instance_id(),"new arena"):return false
	else:
		if not await _office():return false
		print("ORE_RETREAT run=",GameState.depths_state.run_id," tag=",GameState.depths_state.active_run_tag)
	return _unpaid()

func _office() -> bool:
	_scene = await _arrive("act1_red_iron_depths")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	ctrl = _scene.get_node("RedIronDepthsController")
	await _wait_frames(28)
	return _check(_hero.input_enabled and _hero.global_position.distance_to(RedIronDepthsBuilder.ENTRY_POSITIONS.shift_office)<0.28,"back at office")

func _deliver() -> bool:
	for step in 3:
		if not await _turn("ash"):return false
		if not await _walk_cell(Vector2i(6-step,2)):return false
		if not _check(m._train._clear,"clear track"):return false
		await _shot("guard"+str(step)+".png")
		if step==1:
			if not await _break_guard():return false
		else:
			await _tap_control(m._btn_wait)
		for id in ["baldo","lyra","mia"]:
			if not await _turn(id):return false
			if id=="baldo" and wide and step==0:
				if not await _walk_cell(Train.VENT):return false
				if not _check(m._train._status.contains("已封住"),"vent occupied"):return false
				await _shot("plug.png")
			await _tap_control(m._btn_ult if id!="mia" and step==0 else m._btn_wait)
			await _wait_frames(8)
		for i in 1000:
			if m._train.steps==step+1 or m.state==2 or m._ui_layer.has_node("WorksRetry"):break
			await _wait_frames(1)
		await _wait_frames(25)
		print("ORE_MOVE ",m._train.cell," hull=",m._train.hull," round=",m._round_num)
		if step==0:
			if not _check(m._train.vent_resolved and m._get_unit_at(Train.VENT).id==("baldo" if wide else "south_swarm"),"vent outcome"):return false
			await _wait_frames(6)
			await _shot("flank.png")
		var expected := m._train.capacity if wide else m._train.capacity-step
		if not _check(m._train.cell==Vector2i(5-step,3) and m._train.hull==expected,"expected hull "+str(expected)):return false
		if step==2:
			if not _check(m.state==6,"arrival"):return false
			await _wait_frames(25)
			await _shot("paid.png")
	if not await _office():return false
	var paid := GameState.get_item_count("star_iron")-iron_before
	print("ORE_PAID gold=",GameState.gold-gold_before," iron=",paid," tag=",GameState.depths_state.active_run_tag)
	if not _check(GameState.gold-gold_before==320 and paid==(4 if wide else 3) and GameState.flags.get("ore_train_delivered",false),"intact or damaged payout"):return false
	return _check(GameState.depths_state.active_run_tag=="explore" and not ctrl._is_poi_active("rail_signal"),"finished order")
