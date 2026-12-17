extends "res://tools/branch_walk_verify.gd"

const Jobs := preload("res://scripts/ShaftJobs.gd")
var wide := false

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
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"baldo_met":true},true)
	GameState.pending_prologue_intro = false
	if not await _dispatch(Jobs.RAIL,true):return
	if not await _rails() or not await _back_to_board(true):return
	if not await _dispatch(Jobs.TIDE,false):return
	if not await _ore(wide) or not await _back_to_board(false):return
	if not await _dispatch(Jobs.TIDE,false):return
	if not await _ore(not wide):return
	verify(not clipped,"party stayed on floor")
	print("JOBS_DONE checks=",checks," failures=",failures+_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if failures+_failures==0 else 1)

func _dispatch(job: String, test_lock: bool) -> bool:
	if test_lock:
		await area("act1_red_iron_town")
		await steer(6.6,-1.53)
	var town = _scene.get_node("TownNpcController")
	await _wait_frames(22)
	print("JOBS_BOARD ",_hero.global_position," ",town._near_bounty_board," ",town._field.prompt.visible)
	if not _check(town._near_bounty_board,"town board"):return false
	await _tap_control(town._field.prompt)
	await _wait_frames(12)
	var board = town._bounty_panel
	if not _check(board.visible and board._cards.size()==5,"five contracts"):return false
	var rect := Rect2(85.,0.,get_viewport().get_visible_rect().size.x-150.,get_viewport().get_visible_rect().size.y-54.)
	for b: Button in board._cards:
		if not _check(rect.encloses(b.get_global_rect()) and b.get_global_rect().size.y>84.,"safe bill "+b.name):return false
	var button: Button = board._sheet.get_node(job)
	if test_lock:
		if not _check(button.disabled and not board._cards[0].disabled,"story lock"):return false
		await _tap_control(button)
		await _shot("locked.png")
		if not _check(board.visible,"no departure"):return false
		await _tap_control(board._sheet.get_node("Back"))
		await _wait_frames(16)
		GameState.flags.mine_cleared = true
		GameState.party.baldo.recruited = true
		GameState.ensure_depths_state().lights_cut = true
		await _tap_control(town._field.prompt)
		await _wait_frames(16)
	if not _check(board.visible and not button.disabled,"open after rescue"):return false
	await _shot("repeat.png" if GameState.flags.get("shaft_tide_cleared",false) else "jobs.png")
	var run := int(GameState.depths_state.run_id)
	await _tap_control(button)
	_hero = null
	_scene = await _arrive("act1_red_iron_depths")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	ctrl = _scene.get_node("RedIronDepthsController")
	await _wait_frames(28)
	var st := GameState.depths_state
	if not _check(st.run_id==run+1 and st.active_run_tag==job and st.ore_cargo==0 and st.rail_stage==0,"new job"):return false
	if not _check(not st.lights_cut and preload("res://scripts/SkillPaths.gd").describe("breach").amount==8,"mastery persisted"):return false
	return _check(_hero.global_position.distance_to(RedIronDepthsBuilder.ENTRY_POSITIONS.shift_office)<0.3,"office shortcut")

func _rails() -> bool:
	await trail("pump_valve")
	await steer(11.4,14.4)
	await steer(11.4,9.55)
	await _shot("gate.png")
	await steer(11.4,7.43)
	await steer(7.4,7.43)
	await _shot("flood.png")
	await use("pump_valve",45)
	if not _check(GameState.depths_state.pump_drained and ctrl._builder.crew.visible,"drain and meet crew"):return false
	await steer(5.47,7.22)
	await use("rail_start",17)
	await trail("rail_splice")
	await steer(2.84,6.92)
	await _shot("crew.png")
	await steer(1.52,6.94)
	await _wait_frames(39)
	if not _check(not ctrl._working("rail_splice"),"worker arrived"):return false
	await use("rail_splice")
	if not _check(GameState.depths_state.rail_stage==2 and GameState.save_game() and GameState.load_game() and GameState.depths_state.rail_stage==2,"saved rail stage"):return false
	await steer(2.86,6.77)
	await _shot("closed_chest.png")
	await use("tool_chest",24)
	await _shot("open_chest.png")
	if not _check(ctrl._builder._chest_lid.rotation.x < -1.5 and not ctrl._is_poi_active("tool_chest"),"open chest"):return false
	await trail("rail_end")
	var iron := GameState.get_item_count("star_iron")
	var gold := GameState.gold
	await steer(-2.69,6.98)
	await _wait_frames(68)
	await use("rail_end")
	await _shot("rails_paid.png")
	print("JOBS_RAIL crew=",ctrl._builder.crew.position," gold=",GameState.gold-gold," iron=",GameState.get_item_count("star_iron")-iron)
	if not _check(not ctrl._is_poi_active("rail_end") and GameState.gold==gold+180 and GameState.get_item_count("star_iron")==iron+2,"paid rails"):return false
	Jobs.payout(GameState.depths_state,ctrl._field)
	return _check(GameState.gold==gold+180 and not ctrl._builder.crew.visible,"no duplicate rails")

func _ore(both: bool) -> bool:
	var iron := GameState.get_item_count("star_iron")
	var gold := GameState.gold
	await trail("sample_east")
	await steer(10.72,14.57)
	await steer(10.65,15.72)
	await steer(8.32,15.72)
	for i in 235:
		if ctrl._lava_high:break
		await _wait_frames(1)
	await _wait_frames(12)
	await _shot("high.png")
	if not _check(ctrl._lava_high and ctrl._builder._signals.size()==7,"tide high"):return false
	ctrl._do_job("sample_east",GameState.depths_state)
	if not _check(GameState.depths_state.ore_cargo==0,"cannot collect at high tide"):return false
	for i in 72:
		if not ctrl._lava_high:break
		await _wait_frames(1)
	await steer(6.32,15.89)
	await _shot("east.png")
	await use("sample_east",9)
	if not _check(GameState.depths_state.ore_cargo==1 and not ctrl._is_poi_active("sample_east"),"one sample"):return false
	if both:
		await steer(1.18,15.87)
		await use("sample_west",10)
		await _shot("double.png")
		if not _check(GameState.depths_state.ore_cargo==3 and GameState.get_item_count("star_iron")==iron,"two in cargo only"):return false
		await steer(8.39,15.77)
	else:
		await steer(8.39,15.77)
	await trail("quench")
	await steer(9.65,15.83)
	await use("quench",14)
	await _shot("double_paid.png" if both else "single_paid.png")
	var bonus := 4 if both else 2
	print("JOBS_TIDE double=",both," gold=",GameState.gold-gold," iron=",GameState.get_item_count("star_iron")-iron," run=",GameState.depths_state.run_id)
	if not _check(GameState.gold==gold+140 and GameState.get_item_count("star_iron")==iron+bonus,"delivery"):return false
	if not _check(GameState.save_game() and GameState.load_game() and not ctrl._is_poi_active("quench"),"saved settlement"):return false
	ctrl._do_job("quench",GameState.depths_state)
	return _check(GameState.get_item_count("star_iron")==iron+bonus and GameState.gold==gold+140,"no repeat delivery")


func _back_to_board(rail: bool) -> bool:
	if rail:
		await steer(5.33,7.26)
		await steer(11.38,7.43)
	else:
		await steer(10.92,15.78)
		await steer(11.42,14.45)
		await steer(11.42,7.48)
	await steer(11.41,0.)
	await steer(14.42,0.)
	if not _check(ctrl._nearest_poi=="lift","walk to lift"):return false
	await _tap_control(ctrl._field.prompt)
	_hero = null
	_scene = await _arrive("act1_red_iron_town")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(33)
	print("JOBS_RETURN rail=",rail," landing=",_hero.global_position)
	if not _check(_hero.global_position.distance_to(RedIronTownBuilder.LIFT_LANDING)<0.26 and _hero.input_enabled,"town landing and control"):return false
	await _shot("lift_return.png")
	await steer(6.6,-1.51)
	return _check(_scene.get_node("TownNpcController")._near_bounty_board,"walk to next contract")
