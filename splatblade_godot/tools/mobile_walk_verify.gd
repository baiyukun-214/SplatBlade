extends "res://tools/bridge_route.gd"

## Run only in an isolated copy, mobile renderer, --resolution 1560x720 --fixed-fps 30.
## Inject stick movement in viewport space. No teleport between route waypoints.
const ORIGIN := Vector2(350, 510)
var accepted := 0
var clipped := false
var failures := 0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and MobileTouchOverlay.is_grid_tap(event):
		accepted += 1

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)
	if not is_instance_valid(_hero) or not _hero.is_inside_tree():
		return
	for f: Dictionary in _hero._followers:
		var actor: Node3D = f.node
		if not _hero._has_ground(actor.global_position) and not clipped:
			print("M1_CLIP ", actor.name, " ", actor.global_position)
			clipped = true

func verify(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("M1_", "PASS " if ok else "FAIL ", message)

func area(stem: String) -> void:
	_hero = null
	get_tree().change_scene_to_file("res://scenes/world/" + stem + ".tscn")
	_scene = await _arrive(stem)
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(26)

func finger(at: Vector2, down: bool, index := 1) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = at
	ev.pressed = down
	get_viewport().push_input(ev, true)

func drag(at: Vector2, offset: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 1
	ev.relative = offset
	ev.position = at + offset
	get_viewport().push_input(ev, true)

func push(dir: Vector3, strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_transform.basis.x
	var back := cam.global_transform.basis.z
	right.y = 0
	back.y = 0
	var axis := Vector2(dir.dot(right.normalized()), dir.dot(back.normalized())).normalized()
	finger(ORIGIN, true)
	drag(ORIGIN, axis * 78.0 * strength)

func release_stick() -> void:
	finger(ORIGIN, false)
	await _wait_frames(9)

func steer(x: float, z: float) -> void:
	var target := Vector3(x, 0, z)
	var diff := target - _hero.global_position
	diff.y = 0
	push(diff, 0.82)
	for i in 145:
		await _wait_frames(1)
		diff = target - _hero.global_position
		diff.y = 0
		if diff.length() < 0.32:
			break
	await release_stick()
	verify(diff.length() < 0.32, "walk %s end %s" % [target, _hero.global_position])

func gestures() -> void:
	var mid := Vector2(890, 405)
	finger(mid, true)
	finger(mid, false)
	verify(accepted == 1, "tap accepted once")
	finger(mid, true)
	drag(mid, Vector2(26, 0))
	finger(mid, false)
	for reverse in [false, true]:
		finger(mid, true)
		finger(mid + Vector2(125, 0), true, 2)
		drag(mid, Vector2(-12, 0))
		finger(mid, false, 2 if reverse else 1)
		finger(mid, false, 1 if reverse else 2)
	verify(accepted == 1, "drag out and back, pinch either release order suppressed")
	finger(mid, true)
	finger(mid, false)
	verify(accepted == 2, "next tap recovered")

func rescue_first_turn(ctrl: RedIronDepthsController, path: String) -> void:
	var north := path == "north"
	await _tap_control(ctrl._field.prompt)
	await _wait_frames(13)
	var prep := ctrl._prep_card
	verify(prep.visible and prep._entry == path and prep._routes[1 if north else 0].disabled, "single path " + path)
	if not prep.visible:
		return
	await _shot("prep_" + path + ".png")
	_hero = null
	await _tap_control(prep.btn_enter)
	_scene = await _arrive("act1_red_iron_mine")
	if not _scene: return
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("ElevationTacticsManager")
	var data = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	verify(data.depths_state.rescue_entry == path and data.depths_state.pipe_answered, path + " isolated pre-battle save")
	verify(_story._dialogue_lines[0].text.contains("汤") and _story._dialogue_lines[1].text.contains("栈桥" if north else "水退"), path + " dialogue")
	if not await _advance_until(func(): return m.state in [1,2], "rescue " + path): return
	await _wait_frames(38)
	if m.state == 1:
		await _tap_control(m._btn_move)
	await _settle_camera()
	var plate: Vector2i = m._rescue.PLATES[0 if north else 1]
	var spawn: Vector2i = m._active_unit.cell
	verify(spawn == Vector2i(6,1 if north else 5) and plate in m._reachable_cells, path + " move %s -> %s" % [spawn,plate])
	await _shot("first_" + path + ".png")
	var pos := get_viewport().get_camera_3d().unproject_position(RedIronMineBuilder.grid_to_world(plate) + Vector3.UP * 0.14)
	await _tap_screen(pos)
	await _wait_frames(88)
	verify(m._rescue.count() == 1 and m._active_unit.cell == plate, path + " tap %s landed %s crews %d" % [pos, m._active_unit.cell, m._rescue.count()])
	await _shot("plate_" + path + ".png")
	GameState.clear_battle_return()

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if output != "":
		DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile", 1.45))
	await _wait_frames(6)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85, 65, 54)
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	for flag: String in ["prologue_won", "town_arrived", "baldo_met", "lamp_note_workshop"]:
		GameState.flags[flag] = true
	print("M1_SCREEN ", get_viewport().get_visible_rect(), " scale=", get_tree().root.content_scale_factor)
	for room: String in ["tavern", "smithy", "workshop", "miner_hall", "guild_hall"]:
		GameState.interior_id = room
		await area("act1_town_interior")
		var sample: Vector3 = {"tavern": Vector3(3.1,0,1.2), "smithy": Vector3(0,0,-1.75), "workshop": Vector3(-4.2,0,-2), "miner_hall": Vector3(-3.4,0,-1.6), "guild_hall": Vector3(0,0,-0.4)}[room]
		verify(not _hero._has_ground(sample) and _hero._has_ground(_hero.global_position), room + " solid prop + free entrance")
	push(Vector3.FORWARD, 0.25)
	await _wait_frames(20)
	var slow := _hero._velocity.length()
	await release_stick()
	verify(absf(slow - 1.15) < 0.05, "quarter stick speed %.2f" % slow)
	push(Vector3.FORWARD, 1.0)
	await _wait_frames(26)
	verify(_hero.global_position.z >= 0.745 and _hero.global_position.z < 0.94, "stopped at sandbox %s" % _hero.global_position)
	await _shot("m1_table.png")
	await release_stick()
	await steer(2.7, _hero.global_position.z)
	await steer(2.7, -1.94)
	await steer(0.0, -1.94)
	await area("act1_red_iron_town")
	var hud := MobileTouchOverlay._perimeter
	verify(not hud.drawer.visible and hud.menu_key.is_visible_in_tree(), "compact field menu")
	await _tap_control(hud.menu_key)
	await _wait_frames(6)
	verify(hud.drawer.is_visible_in_tree() and MobileTouchOverlay._zoom_bar.visible, "drawer and zoom open with touch")
	await _shot("m1_drawer.png")
	await _tap_control(hud.menu_key)
	await _wait_frames(6)
	verify(not hud.drawer.visible, "drawer closed")
	gestures()
	await _wait_frames(14)
	await steer(4.38, 2.0)
	await steer(4.38, -1.93)
	await _shot("m1_lift.png")
	GameState.begin_depths_run("lift", "explore", true)
	await area("act1_red_iron_depths")
	var ctrl := _scene.get_node("RedIronDepthsController") as RedIronDepthsController
	verify(GameState.ensure_depths_state().fork_seen and ctrl._nearest_poi == "copper_pipe", "fork clue and copper pipe " + ctrl._nearest_poi)
	await _shot("m1_fork.png")
	for i in 3:
		await _tap_control(ctrl._field.prompt)
		await _wait_frames(10)
		verify(ctrl._reply_count == i+1, "reply knock " + str(i+1))
	verify(GameState.depths_state.pipe_answered and ctrl._nearest_poi != "copper_pipe", "reply done")
	await _shot("m2_reply.png")
	var rig := ctrl._camera_rig
	rig._target_yaw_deg = 90.0
	await _wait_frames(32)
	verify(not ctrl._builder.get_node("EastWall").visible, "wall faded behind lift")
	await _shot("m2_orbit.png")
	rig._target_yaw_deg = 0.0
	await _wait_frames(34)
	verify(ctrl._builder.get_node("EastWall").visible, "wall restored")
	await steer(11.4, 0.0)
	await steer(11.4, 7.48)
	await steer(7.4, 7.48)
	verify(ctrl._nearest_poi == "pump_valve", "walk to valve")
	await _tap_control(ctrl._field.prompt)
	await _wait_frames(40)
	verify(RedIronDepthsBuilder.is_pump_drained(), "pump drained")
	await _shot("m1_pump.png")
	await steer(-3.4, 7.23)
	await steer(-3.4, 0.0)
	await steer(-5.25, 0.0)
	verify(ctrl._nearest_poi == "cage_gate", "south path to twin cages")
	await _shot("m1_cages.png")
	await rescue_first_turn(ctrl, "south")
	# Alternate history, same reply but no pump operation.
	GameState.depths_state.pump_drained = false
	GameState.begin_depths_run("lift", "explore", true)
	await area("act1_red_iron_depths")
	ctrl = _scene.get_node("RedIronDepthsController") as RedIronDepthsController
	await steer(11.4, 0.0)
	verify(ctrl._reply_count == 0 and ctrl._nearest_poi != "copper_pipe", "no repeated knocks")
	await steer(11.4, -6.14)
	await steer(8.25, -6.14)
	verify(ctrl._nearest_poi == "mine_cart", "north cart in reach")
	await _shot("cart_before.png")
	await _tap_control(ctrl._field.prompt)
	await _wait_frames(30)
	verify(ctrl._builder.clear_of_props(Vector2(6.2,-6.1), 0.27), "cart vacated track")
	verify(ctrl._builder._wheels.size()==2 and absf(ctrl._builder._wheels[0].rotation.x)>0.1,"wagon rolled")
	var guard := ctrl._builder.patrol_node
	verify(guard.position.distance_to(ctrl._builder.mine_cart_node.position)>0.9,"patrol beside wagon")
	await _shot("cart_after.png")
	await steer(2.2, -6.14)
	await steer(2.4, -10.3)
	await _tap_control(ctrl._field.prompt)
	await _wait_frames(12)
	verify(GameState.has_harvested_depths_node("vent_vein") and ctrl._nearest_poi != "vent_vein", "next interaction " + ctrl._nearest_poi)
	await _shot("m1_vein.png")
	var previous := ctrl._nearest_poi
	verify(ctrl._field.cycle.is_visible_in_tree(), "multiple targets show switch")
	await _tap_control(ctrl._field.cycle)
	await _wait_frames(8)
	verify(ctrl._nearest_poi != previous and ctrl._nearest_poi != "vent_vein" and not GameState.exploration_blocked(), "switch target without triggering action")
	await _shot("m1_switch.png")
	await steer(2.2, -6.14)
	await steer(-3.4, -6.13)
	await steer(-3.4, 0.0)
	await steer(-5.25, 0.0)
	verify(ctrl._nearest_poi == "cage_gate", "north path to twin cages")
	await rescue_first_turn(ctrl, "north")
	GameState.flags.act2_frostlake_cleared = true
	GameState.flags.mine_cleared = true
	GameState.flags.act1_boss_cleared = true
	verify(not GameState.get_active_objective().contains("露娜"), "local objective " + GameState.get_active_objective())
	GameState.begin_depths_run("cage_lookout")
	await area("act1_red_iron_depths")
	ctrl = _scene.get_node("RedIronDepthsController")
	verify(not ctrl._builder._hoists._cages[0].visible and not ctrl._builder._hoists._cages[1].visible, "empty shafts after rescue")
	await _shot("cleared.png")
	GameState.begin_rift_bell_run()
	await area("act_rift_bell_gallery")
	await _shot("m1_wind.png")
	verify(not clipped, "party stayed on walkable floor")
	print("M1_DONE checks=", checks, " failures=", failures)
	_hero = null
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if failures == 0 else 1)
