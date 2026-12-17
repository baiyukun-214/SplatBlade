extends "res://tools/bridge_route.gd"

# Start with a fresh party at the lookout. Drive the entire fight via commands, then
# walk to the forge. Start the second segment at the office and test the actual bell.
const Tray := preload("res://scripts/ShiftTagPanel.gd")
const Shaft := preload("res://scripts/RedIronDepthsBuilder.gd")

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(4)
	MobileTouchOverlay._pad_left = 85.
	MobileTouchOverlay._pad_right = 65.
	MobileTouchOverlay._pad_bottom = 54.
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	var base := output
	for count in [1, 2, 0]:
		if not base.is_empty():
			output = base.path_join(str(count))
			DirAccess.make_dir_recursive_absolute(output)
		crews_goal = count
		if not await _run_crew(): return
	print("CREW_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if _failures == 0 else 1)

func _run_crew() -> bool:
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	GameState.flags.prologue_won = true
	GameState.flags.town_arrived = true
	GameState.flags.baldo_met = true
	GameState.begin_depths_run("cage_lookout")
	var st := GameState.ensure_depths_state()
	st.fork_seen = true
	st.pipe_answered = crews_goal != 0
	st.patrol_diverted = crews_goal != 1
	st.pump_drained = crews_goal > 0
	var first := ["", "south", "north"][crews_goal] as String
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_depths.tscn")
	_scene = await _arrive("act1_red_iron_depths")
	var c := _scene.get_node("RedIronDepthsController") as RedIronDepthsController
	await _wait_frames(26)
	if not _check(c._nearest_poi == "cage_gate", "lookout has gate"): return false
	await _tap_control(c._field.prompt)
	await _wait_frames(12)
	if crews_goal == 2:
		await _tap_control(c._prep_card._routes[1])
		await _tap_control(c._prep_card._routes[0])
		if not _check(c._prep_card._entry == "north", "both routes choose north"): return false
	await _tap_control(c._prep_card.btn_enter)
	_scene = await _arrive("act1_red_iron_mine")
	print("CREW_START ",crews_goal," entry=",GameState.rescue_entry())
	if not _scene or not await _play_works(false):return false
	_scene = await _arrive("act1_red_iron_town")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(40)
	var snapshot = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(snapshot.flags.mine_first_lift == first and snapshot.flags.mine_early_crews == crews_goal,"saved first cage and count"):return false
	var reply := Tray.crew_reply()
	if not _check(reply.contains(["九个印", "南笼", "北笼"][crews_goal]), "response " + reply):return false
	print("CREW_HOME ",crews_goal," first=",first," ",reply)
	shift_face = "haven"
	if not await _pick_shift_tag():return false
	if not _check(GameState.owned_equipment.count("rel_shift_haven")==1, "one tag"):return false
	_hero = null
	GameState.begin_depths_run("shift_office")
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_depths.tscn")
	_scene = await _arrive("act1_red_iron_depths")
	c = _scene.get_node("RedIronDepthsController")
	await _wait_frames(21)
	if not _check(not c._builder._hoists._cages[0].visible and not c._builder._hoists._cages[1].visible,"rescued crews gone"):return false
	c._hero.travel_to_landmark(Shaft.POI.furnace_gate)
	await _wait_frames(14)
	await _tap_control(c._field.prompt)
	await _wait_frames(18)
	var prep := c._prep_card
	if not _check(prep.visible and prep._support_lbl.text.contains(["无回流阀", "南笼矿工", "两班矿工"][crews_goal]), "gate support description"):return false
	await _shot("gate.png")
	await _tap_control(prep.btn_enter)
	_scene = await _arrive("act1_furnace_boss")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("FurnaceBossManager")
	if not await _advance_until(func():return m.state in [1,2],"Kain"):return false
	await _wait_frames(38)
	if not _check(m._crew_calls == crews_goal and (m._orders != null) == (crews_goal > 0),"initial calls"):return false
	if crews_goal > 0:
		await _tap_control(m._orders.bell)
		await _wait_frames(12)
		if not _check(m._cooled and m._crew_calls == crews_goal-1,"cooling spends exactly one call"):return false
	print("CREW_KAIN ",crews_goal," remaining=",m._crew_calls," cooled=",m._cooled)
	await _shot("valve.png")
	return true
