extends "res://tools/mobile_walk_verify.gd"

# Both variants walk from the lift, around the mine and into the encounter.
# The narrower viewport takes the ore side first and enters from the south.
const Lamp := preload("res://scripts/TenthLamp.gd")
const Notes := preload("res://scripts/PartyJournal.gd")
var ctrl: RedIronDepthsController
var ore_first := false

func use(id: String, delay := 15) -> void:
	verify(ctrl._nearest_poi == id, "reach " + id + " got " + ctrl._nearest_poi)
	if ctrl._nearest_poi != id:
		return
	await _tap_control(ctrl._field.prompt)
	await _wait_frames(delay)

func trail(id: String) -> void:
	var hud := MobileTouchOverlay._perimeter
	verify(hud.guide.is_visible_in_tree() and not hud.guide.get_global_rect().intersects(hud.roster.get_global_rect()), "guide fits "+id)
	await _tap_control(hud.guide)
	await _wait_frames(29)
	var glow := ctrl._guide
	var viable := glow.visible and glow.target==id and glow.route.size() > 1
	for i in glow.route.size():
		if not _hero._has_ground(glow.route[i]) or (i>0 and not _hero._path_clear(glow.route[i-1],glow.route[i])):
			print("GUIDE_INVALID ",id," ",glow.route[i])
			viable = false
	verify(viable, "trail to %s via %d cells, target=%s" % [id, glow.route.size(), glow.target])
	await _shot("guide_"+id+".png")

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(6)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	ore_first = get_viewport().get_visible_rect().size.x < 1500
	print("BRANCH_VIEW ",get_viewport().get_visible_rect()," ore_first=",ore_first)
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	GameState.flags.prologue_won = true
	GameState.flags.baldo_met = true
	GameState.flags.town_arrived = true
	Lamp.mark("workshop")
	Lamp.mark("guild_hall")
	GameState.begin_depths_run("lift")
	await area("act1_red_iron_depths")
	ctrl = _scene.get_node("RedIronDepthsController")
	verify(ctrl._field._message.contains("托姆"),"workshop triggers fork")
	await trail("pump_valve")
	await steer(10.65,0.)
	await steer(10.65,-6.32)
	await _shot("01_stairs.png")
	await steer(10.65,-11.13)
	await steer(10.05,-12.10)
	var st := GameState.ensure_depths_state()
	verify(absf(_hero.global_position.y-2.66)<0.02, "service walk height")
	await use("shift_log")
	verify(st.roster_read and ctrl._field._message.contains("议事厅") and Notes.entries("lyra").back().title.contains("第十栏"), "roster and Lyra note")
	await _shot("02_book.png")
	await trail("breaker")
	await steer(10.03,-11.14)
	await steer(6.47,-11.14)
	await use("breaker",35)
	verify(st.lights_cut and not st.patrol_diverted and not ctrl._builder.patrol_beam.visible and GameState.rescue_entry()=="north", "breaker alone opens north")
	await _shot("03_beam.png")
	await trail("cage_gate")
	await steer(2.2,-11.14)
	await steer(2.2,-6.1)
	await steer(-3.42,-6.1)
	await steer(-3.42,0.)
	await steer(-0.67,0.)
	await use("bridge_wheel",40)
	await steer(11.4,0.)
	await steer(11.4,7.42)
	await steer(7.4,7.42)
	await use("pump_valve",40)
	await steer(1.68,7.42)
	await steer(1.68,10.06)
	verify(not _hero._has_ground(Vector3(-2.4,0.,10.)) and not _hero._has_ground(Vector3(6.1,0.,10.)),"both sumps flooded")
	await _shot("04_distributor.png")
	await use("distributor")
	var menu := ctrl._selector
	verify(menu.visible and GameState.exploration_blocked(),"sump modal open")
	if menu.visible:
		var safe := get_viewport().get_visible_rect()
		safe.position.x += 85.
		safe.size -= Vector2(150,54)
		for b: Button in [menu.west,menu.east,menu.cancel]:
			verify(safe.encloses(b.get_global_rect()) and b.get_global_rect().size.y>=80.,"safe choice "+b.name)
		await _shot("05_choice.png")
		await _tap_control(menu.cancel)
		await _wait_frames(12)
		verify(not st.shop_dry and not st.seam_dry and not GameState.exploration_blocked() and _hero.input_enabled, "cancel leaves both shut")
	var before := GameState.get_item_count("star_iron")
	for i in 2:
		await use("distributor")
		var ore := ore_first == (i==0)
		if not menu.visible: break
		await _tap_control(menu.east if ore else menu.west)
		await _wait_frames(35)
		var x := 6.05 if ore else -2.4
		var rooms := ctrl._builder.branches
		verify(not rooms._water[int(ore)].visible and not rooms._barriers[int(ore)].visible, "water and gate open "+str(ore))
		if i == 0:
			verify(not _hero._has_ground(Vector3(-2.4 if ore else 6.0,0.,10.)) and rooms._water[int(not ore)].visible,"unselected basin blocked")
		if not ore: await trail("fitter")
		await steer(x,10.06)
		if ore:
			await use("deep_vein")
			verify(GameState.get_item_count("star_iron")==before+3 and not ctrl._is_poi_active("deep_vein"),"one deposit +3")
			verify(GameState.harvest_depths_node("deep_vein",{"star_iron":3}).is_empty(),"no duplicate reward")
			await _shot("06_seam.png")
		else:
			await _shot("07_fitter.png")
			await use("fitter")
			verify(st.fitter_safe and not rooms._worker.visible and not ctrl._is_poi_active("fitter") and Notes.entries("ash").back().title.contains("泵房"),"repair worker and Ash journal")
			await _shot("08_saved.png")
		await steer(x,7.4)
		if i==0:
			await steer(1.68,7.4)
			await steer(1.68,10.06)
	verify(st.shop_dry and st.seam_dry and not ctrl._is_poi_active("distributor"),"loop complete")
	await steer(-3.39,7.35)
	await steer(-3.39,0.)
	await steer(-5.18,0.)
	verify(not clipped,"party never left walkable surface")
	if failures == 0:
		await check_battle()
	print("BRANCH_DONE checks=",checks," failures=",failures+_failures)
	_hero = null
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if failures+_failures == 0 else 1)

func check_battle() -> void:
	await use("cage_gate")
	var prep := ctrl._prep_card
	if not prep.visible: return
	if ore_first: await _tap_control(prep._routes[1])
	verify(prep._support_lbl.text.contains("便桥"),"bridge in preview")
	await _shot("09_route.png")
	_hero = null
	await _tap_control(prep.btn_enter)
	_scene = await _arrive("act1_red_iron_mine")
	var m = _scene.get_node("ElevationTacticsManager")
	_story = _scene.get_node("StoryDialogueManager")
	var companion: String = "ash" if ore_first else "baldo"
	verify(_story._dialogue_lines[0].text.contains("便桥"),"fitter dialogue")
	if not ore_first: verify(_story._dialogue_lines[1].text.contains("检修梁"),"dark route dialogue")
	if not await _advance_until(func():return m.state in [1,2],"bridge assault"):return
	await _wait_frames(36)
	verify(m._rescue.has_node("FitterBridge") and m._get_unit_at(Vector2i(5,5)).get("id","")==companion,companion+" starts at south bridge")
	await _shot("10_bridge.png")
	for idx in ([1] if ore_first else [0,1]):
		var plate: Vector2i = m._rescue.PLATES[idx]
		verify(_distance(m._active_unit.cell,plate)==1 and plate in m._reachable_cells,"adjacent to plate "+str(idx))
		var pos := get_viewport().get_camera_3d().unproject_position(RedIronMineBuilder.grid_to_world(plate)+Vector3.UP*0.14)
		await _tap_screen(pos)
		await _wait_frames(85)
		verify(m._active_unit.cell==plate and m._rescue.available(plate)==-1, "touch lifted "+str(idx))
		if idx == 0:
			await _tap_control(m._btn_wait)
			await _wait_frames(40)
	await _shot("11_raised.png")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	verify(saved.depths_state.fitter_safe and saved.depths_state.roster_read and saved.depths_state.lights_cut and "deep_vein" in saved.depths_state.harvested_nodes,"saved both routes")
	GameState.begin_depths_run("lift")
	var st := GameState.ensure_depths_state()
	verify(st.fitter_safe and st.shop_dry and st.seam_dry and st.roster_read and not st.lights_cut and not GameState.has_harvested_depths_node("deep_vein"),"new run resets patrol and ore only")
