extends Node
## Plays the prologue bridge battle to the end using nothing but finger taps on the phone-sized
## mobile renderer, then follows the hand-off into Act I. Every step is logged.
##   godot --path . res://tools/play_prologue_battle.tscn --rendering-method mobile \
##         --rendering-driver metal --resolution 2340x1080 --audio-driver Dummy [-- --cold]
## Optional: --cold wipes the shader cache first (fresh-install conditions).

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_verify/play"
const ESCAPE := Vector2i(3, 3)

var _t0: int = 0
var _scene: Node
var _hero: Hd2dHeroController
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager
var _transition: Node
var _taps: int = 0
var _ash_opened_breach: bool = false
var _lyra_cast: bool = false
var _failures: int = 0

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if "--cold" in OS.get_cmdline_user_args():
		_wipe_shader_cache()
	GameState.reset_new_game(false)
	GameState.pending_prologue_intro = true
	_transition = get_node_or_null("/root/SceneTransition")
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/world/m0_border_bridge.tscn") as PackedScene
	_scene = packed.instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	await _wait_frames(6)
	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_tactics = _scene.get_node_or_null("BridgeTacticsManager") as BridgeTacticsManager
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager

	# Opening: skip the chronicle and the live dolly, then tap through the first dialogue.
	var intro_wait: float = 0.0
	while intro_wait < 3.0 and int(_story.get("_phase")) != 1:
		await _sleep(0.05)
		intro_wait += 0.05
	_story.call("_on_chronicle_phase_complete")
	(_scene.get_node("TitleOverlay/ExploreHud") as Control).visible = false
	var director: Node = _scene.get_node("TitleOverlay").get("_prologue_director")
	if director != null:
		var entry_wait: float = 0.0
		while entry_wait < 3.0 and not bool(director.get("_live_entry_running")):
			await _sleep(0.05)
			entry_wait += 0.05
		director.call("_finish_live_entry")
	var talk_wait: float = 0.0
	while talk_wait < 8.0 and not _hero.input_enabled:
		if int(_story.get("_phase")) != 0:
			await _tap_accept()
		await _sleep(0.12)
		talk_wait += 0.12
	_log("exploration input_enabled=%s" % str(_hero.input_enabled))

	_tactics.start_bridge_ambush()
	var amb_wait: float = 0.0
	while amb_wait < 4.0 and int(_story.get("_phase")) != 2:
		await _sleep(0.05)
		amb_wait += 0.05
	await _sleep(0.5)
	while int(_story.get("_phase")) != 0:
		await _tap_accept()
		await _sleep(0.12)
	if not await _wait_for(func() -> bool: return _tactics.state == BridgeTacticsManager.BattleState.PLAYER_COMMAND, 8.0, "battle command"):
		_finish("FAIL: battle never reached the player phase")
		return
	var battle_msec: int = Time.get_ticks_msec()
	var battle_taps: int = 0
	var rounds_seen: Dictionary = {}
	var result: String = "timeout"
	var last_state: int = -1
	var state_held: float = 0.0
	for _step: int in range(600):
		if _failures >= 2:
			break
		var now_state: int = int(_tactics.state)
		if now_state != last_state:
			_log("state %d -> %d  round=%d active=%s" % [last_state, now_state, int(_tactics.get("_round_num")), str((_tactics.get("_active_unit") as Dictionary).get("id", "none"))])
			last_state = now_state
			state_held = 0.0
		else:
			state_held += 0.2
			if now_state != BridgeTacticsManager.BattleState.PLAYER_COMMAND and now_state != BridgeTacticsManager.BattleState.PLAYER_TARGET and int(state_held * 5.0) % 50 == 0:
				_log("still in state %d after %.0fs (time_scale=%.2f, queue=%d)" % [now_state, state_held, Engine.time_scale, (_tactics.get("_enemy_queue") as Array).size()])
		if _transition != null and bool(_transition.get("_loading")):
			result = "left for Act I"
			break
		match _tactics.state:
			BridgeTacticsManager.BattleState.VICTORY:
				result = "victory"
				break
			BridgeTacticsManager.BattleState.PLAYER_COMMAND, BridgeTacticsManager.BattleState.PLAYER_TARGET:
				battle_taps += await _take_hero_turn()
				rounds_seen[int(_tactics.get("_round_num"))] = true
			BridgeTacticsManager.BattleState.ENEMY_TURN:
				if not bool(_tactics.get("_fast_forward")):
					await _tap_control(_tactics.get("_btn_fast") as Control)
					battle_taps += 1
			BridgeTacticsManager.BattleState.INACTIVE:
				result = "battle restarted or ended without victory"
				break
			_:
				pass
		await _sleep(0.2)
	var battle_sec: float = float(Time.get_ticks_msec() - battle_msec) / 1000.0
	for unit: Dictionary in _tactics.get("_units"):
		if str(unit["team"]) == "player":
			_log("hero %-4s hp=%d/%d alive=%s" % [str(unit["id"]), int(unit["hp"]), int(unit["max_hp"]), str(unit["alive"])])
	_log("battle %s after %.1fs, %d taps, rounds=%s, breaches=%s, failures=%d" % [result, battle_sec, battle_taps, str(rounds_seen.keys()), str(bool(_tactics.get("_breach_open"))), _failures])
	if result != "victory":
		await _shot("p9_battle_stalled.png")
		_finish("FAIL: %s" % result)
		return
	await _shot("p3_victory.png")

	# Tap through the aftermath dialogue like a player would, then follow the swap into Act I.
	var lines: int = 0
	var aftermath_wait: float = 0.0
	while aftermath_wait < 45.0 and get_tree().current_scene == _scene:
		if _transition != null and bool(_transition.get("_loading")):
			break
		if int(_story.get("_phase")) != 0:
			await _tap_accept()
			lines += 1
		await _sleep(0.16)
		aftermath_wait += 0.16
	_log("aftermath advanced with %d taps, loading=%s" % [lines, str(_transition.get("_loading")) if _transition != null else "n/a"])
	var load_wait: float = 0.0
	while load_wait < 60.0 and (get_tree().current_scene == null or get_tree().current_scene == _scene):
		await get_tree().process_frame
		load_wait += get_process_delta_time()
	var town: Node = get_tree().current_scene
	if town == null or town == _scene:
		await _shot("p9_act1_stalled.png")
		_finish("FAIL: Act I never arrived (%.1fs)" % load_wait)
		return
	_log("current_scene swapped to %s after %.2fs" % [town.scene_file_path, load_wait])
	await RenderingServer.frame_post_draw
	await _shot("p4_act1_first_frame.png")
	await _sleep(2.0)
	await _shot("p5_act1_arrival.png")
	var guard: Node = get_node_or_null("/root/PipelineGuard")
	_log("act1 nodes=%d meshes=%d drains=%s" % [_count(town, "Node"), _count(town, "MeshInstance3D"), str(guard.get("drain_count")) if guard != null else "n/a"])
	_finish("PASS: prologue battle played to victory and Act I loaded")

## One player decision for the hero that is selected right now. Returns the taps it took.
func _take_hero_turn() -> int:
	var unit: Dictionary = _tactics.get("_active_unit")
	var uid: String = str(unit.get("id", ""))
	if _tactics.has_pending_action():
		# The previous tap staged an action; confirming it is the second and last tap.
		await _tap_control(_tactics.get("_forecast_confirm") as Control)
		await _wait_for(func() -> bool: return _tactics.state != BridgeTacticsManager.BattleState.PLAYER_COMMAND and _tactics.state != BridgeTacticsManager.BattleState.PLAYER_TARGET, 4.0, "confirm %s" % uid)
		if uid == "lyra":
			await _sleep(0.46)
			await _shot("p1b_lyra_thunder_impact.png")
			await _sleep(0.16)
			await _shot("p1c_lyra_thunder_afterglow.png")
		return 1
	if _tactics.state == BridgeTacticsManager.BattleState.PLAYER_TARGET:
		# A tap missed its target and left the skill in target mode: back out.
		_tactics.call("_cancel_grid_selection")
		return 0
	if uid == "ash" and not _ash_opened_breach:
		# Stand next to the south guard, then knock it back with 碎星斩: that opens the breach.
		if not bool(_tactics.call("_has_unit_moved", unit)):
			var cell: Vector2i = Vector2i(5, 2)
			if not (_tactics.get("_reachable_cells") as Array).has(cell):
				cell = (_tactics.get("_reachable_cells") as Array).back()
			await _tap_cell(cell)
			await _wait_for(func() -> bool: return bool(_tactics.call("_has_unit_moved", unit)) and _tactics.state == BridgeTacticsManager.BattleState.PLAYER_COMMAND, 5.0, "ash move")
			return 1
		await _tap_control(_tactics.get("_btn_skill") as Control)
		await _wait_for(func() -> bool: return _tactics.state == BridgeTacticsManager.BattleState.PLAYER_TARGET, 2.0, "ash skill mode")
		var target: Dictionary = _tactics.call("_get_unit_at", Vector2i(4, 2))
		await _tap_cell(target["cell"] if not target.is_empty() else Vector2i(4, 2))
		_ash_opened_breach = true
		await _sleep(0.3)
		await _shot("p1_ash_skill_staged.png")
		return 2
	if uid == "lyra" and not _lyra_cast:
		# One step west puts the north guard inside 苍雷术's range: the lightning is played for real.
		if not bool(_tactics.call("_has_unit_moved", unit)):
			var cell: Vector2i = Vector2i(8, 1)
			if not (_tactics.get("_reachable_cells") as Array).has(cell):
				cell = Vector2i(8, 2)
			await _tap_cell(cell)
			await _wait_for(func() -> bool: return bool(_tactics.call("_has_unit_moved", unit)) and _tactics.state == BridgeTacticsManager.BattleState.PLAYER_COMMAND, 5.0, "lyra move")
			return 1
		await _tap_control(_tactics.get("_btn_skill") as Control)
		await _wait_for(func() -> bool: return _tactics.state == BridgeTacticsManager.BattleState.PLAYER_TARGET, 2.0, "lyra skill mode")
		var guard: Dictionary = _tactics.call("_get_unit_at", Vector2i(4, 1))
		await _tap_cell(guard["cell"] if not guard.is_empty() else Vector2i(5, 1))
		_lyra_cast = true
		return 2
	if uid == "mia" and bool(_tactics.get("_breach_open")):
		var best := Vector2i(-1, -1)
		var best_dist: int = 999
		for cell: Vector2i in _tactics.get("_reachable_cells"):
			var dist: int = absi(cell.x - ESCAPE.x) + absi(cell.y - ESCAPE.y)
			if dist < best_dist:
				best_dist = dist
				best = cell
		if best != Vector2i(-1, -1):
			var start: Vector2i = unit["cell"]
			await _tap_cell(best)
			await _wait_for(func() -> bool: return _tactics.state != BridgeTacticsManager.BattleState.ANIMATING, 6.0, "mia move")
			if bool(_tactics.get("_breach_open")) and not bool(_tactics.get("_kain_forced_ult_done")):
				await _shot("p2_mia_approach.png")
			return 1 if start != best else 0
	# Nothing useful to do with this hero: wait.
	await _tap_control(_tactics.get("_btn_wait") as Control)
	await _wait_for(func() -> bool: return _tactics.get("_active_unit") != unit, 3.0, "wait %s" % uid)
	return 1

func _wait_for(predicate: Callable, timeout: float, label: String) -> bool:
	var waited: float = 0.0
	while waited < timeout:
		if predicate.call():
			return true
		await _sleep(0.05)
		waited += 0.05
	_failures += 1
	push_warning("[play] timed out waiting for: " + label)
	print("[play] TIMEOUT waiting for: %s (state=%d)" % [label, int(_tactics.state)])
	return false

func _tap_cell(cell: Vector2i) -> void:
	await _settle_camera()
	var ground: Vector3 = _tactics.call("_grid_to_world", cell)
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(ground))

## A tap is aimed with the camera of one frame and read with the camera of the next, so only
## tap once the tactical framing has stopped travelling.
func _settle_camera() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for _i: int in 60:
		var before: Vector3 = cam.global_position
		await _sleep(0.1)
		if cam.global_position.distance_to(before) < 0.004:
			return

func _tap_control(control: Control) -> void:
	if control == null or not control.is_visible_in_tree():
		_failures += 1
		print("[play] control not tappable: %s" % str(control))
		return
	await _tap_screen(control.get_global_rect().get_center())

## Sends a real finger tap: a press frame followed by a release frame.
func _tap_screen(screen_pos: Vector2) -> void:
	_taps += 1
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.pressed = pressed
		# Input.parse_input_event takes window coordinates, even with canvas stretch.
		touch.position = get_viewport().get_final_transform() * screen_pos
		Input.parse_input_event(touch)
		await get_tree().process_frame
	await get_tree().process_frame

func _wipe_shader_cache() -> void:
	var removed: int = _remove_tree("user://shader_cache")
	for name: String in DirAccess.get_files_at("user://"):
		if name.contains("pipeline") and name.ends_with(".cache"):
			DirAccess.remove_absolute("user://" + name)
			removed += 1
	_log("cold start: removed %d cache files" % removed)

func _remove_tree(path: String) -> int:
	var removed: int = 0
	for name: String in DirAccess.get_files_at(path):
		if DirAccess.remove_absolute(path + "/" + name) == OK:
			removed += 1
	for name: String in DirAccess.get_directories_at(path):
		removed += _remove_tree(path + "/" + name)
	return removed

func _count(root: Node, kind: String) -> int:
	var total: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current.is_class(kind):
			total += 1
		for child: Node in current.get_children():
			stack.append(child)
	return total

func _tap_accept() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventAction = InputEventAction.new()
		ev.action = "ui_accept"
		ev.pressed = pressed
		Input.parse_input_event(ev)

func _finish(verdict: String) -> void:
	_log("%s (total finger taps on the battle: %d)" % [verdict, _taps])
	print("PLAY_PROLOGUE_BATTLE_COMPLETE")
	get_tree().quit(0 if verdict.begins_with("PASS") and _failures == 0 else 1)

func _log(message: String) -> void:
	print("[+%6.2fs] %s" % [float(Time.get_ticks_msec() - _t0) / 1000.0, message])

func _sleep(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame

func _shot(filename: String) -> void:
	var stamp: int = Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	var drawn: int = Time.get_ticks_msec()
	var img: Image = get_viewport().get_texture().get_image()
	var read: int = Time.get_ticks_msec()
	img.save_png(OUT_DIR + "/" + filename)
	_log("saved %s (waited %d ms for a frame, readback %d ms, save %d ms)" % [filename, drawn - stamp, read - drawn, Time.get_ticks_msec() - read])
