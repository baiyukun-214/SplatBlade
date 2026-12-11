extends Node
## Drives the prologue from the bridge ambush through the battle aftermath into Act I,
## timing every stage of the scene change. Run with the mobile renderer to mirror a phone:
##   godot --path . res://tools/verify_prologue_to_act1.tscn --rendering-method mobile --resolution 2340x1080

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_verify"

var _t0: int = 0
var _scene: Node
var _hero: Hd2dHeroController
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager
var _transition: Node

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	# `-- --cold` wipes the on-disk shader cache first, which is what a fresh install
	# (or a reinstall from deploy-ios.py) looks like on a phone.
	if "--cold" in OS.get_cmdline_user_args():
		_wipe_shader_cache()
	GameState.reset_new_game(false)
	GameState.pending_prologue_intro = true
	_transition = get_node_or_null("/root/SceneTransition")
	_log("boot viewport=%s" % str(get_viewport().get_visible_rect().size))

	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/world/m0_border_bridge.tscn") as PackedScene
	_scene = packed.instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	await _wait_frames(6)

	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_tactics = _scene.get_node_or_null("BridgeTacticsManager") as BridgeTacticsManager
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager

	# Skip the opening chronicle and the live dolly; end the opening dialogue by tapping through it.
	var intro_wait: float = 0.0
	while intro_wait < 3.0 and int(_story.get("_phase")) != 1:
		await _sleep(0.05)
		intro_wait += 0.05
	_story.call("_on_chronicle_phase_complete")
	(_scene.get_node("TitleOverlay/ExploreHud") as Control).visible = false
	var director: Node = _scene.get_node("TitleOverlay").get("_prologue_director")
	if director != null:
		# The chronicle fades for a moment before it hands over to the live 3D dolly. Skipping
		# earlier lets the dolly start afterwards and keep the camera through the whole battle.
		var entry_wait: float = 0.0
		while entry_wait < 3.0 and not bool(director.get("_live_entry_running")):
			await _sleep(0.05)
			entry_wait += 0.05
		director.call("_finish_live_entry")
	var talk_wait: float = 0.0
	while talk_wait < 5.0 and not _hero.input_enabled:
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
	await _shot("a1_ambush_dialogue.png")
	while int(_story.get("_phase")) != 0:
		await _tap_accept()
		await _sleep(0.12)
	var battle_wait: float = 0.0
	while battle_wait < 6.0 and int(_tactics.get("state")) != BridgeTacticsManager.BattleState.PLAYER_COMMAND:
		await _sleep(0.05)
		battle_wait += 0.05
	_log("battle command state reached")

	# Scripted win: Mia reaches the breach, Kain's scripted ultimate lands, the aftermath plays.
	_tactics.set("_breach_open", true)
	_tactics.call("_complete_bridge_escort")
	var escort_wait: float = 0.0
	while escort_wait < 12.0 and int(_tactics.get("state")) != BridgeTacticsManager.BattleState.VICTORY:
		await _sleep(0.1)
		escort_wait += 0.1
	_log("victory state=%d" % int(_tactics.get("state")))

	# Tap through the aftermath dialogue and epilogue chronicle like a player would.
	var lines: int = 0
	var aftermath_wait: float = 0.0
	while aftermath_wait < 40.0 and get_tree().current_scene == _scene:
		if _transition != null and bool(_transition.get("_loading")):
			break
		if int(_story.get("_phase")) != 0:
			await _tap_accept()
			lines += 1
		await _sleep(0.16)
		aftermath_wait += 0.16
	_log("aftermath advanced with %d taps, loading=%s" % [lines, str(_transition.get("_loading")) if _transition != null else "n/a"])
	await _shot("a2_transition_requested.png")

	# Follow the swap. change_scene_to_packed clears current_scene before the new scene is in.
	var load_wait: float = 0.0
	while load_wait < 60.0 and (get_tree().current_scene == null or get_tree().current_scene == _scene):
		await get_tree().process_frame
		load_wait += get_process_delta_time()
	_log("current_scene swapped to %s after %.2fs" % [get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "null", load_wait])
	var swap_msec: int = Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	_log("first drawn frame after swap: %.0f ms" % float(Time.get_ticks_msec() - swap_msec))
	await _shot("a3_act1_first_frame.png")

	var settle: float = 0.0
	while settle < 4.0 and get_tree().current_scene != null and bool(_transition.get("_loading")):
		await get_tree().process_frame
		settle += get_process_delta_time()
	_log("transition finished after %.2fs" % settle)
	await _sleep(1.2)
	await _shot("a4_act1_arrival.png")
	var town: Node = get_tree().current_scene
	_log("town nodes=%d meshes=%d" % [_count(town, "Node"), _count(town, "MeshInstance3D")])
	_log("static mem=%.1f MB  objects=%d  nodes=%d" % [OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var guard: Node = get_node_or_null("/root/PipelineGuard")
	if guard != null:
		_log("pipeline drains=%d" % int(guard.get("drain_count")))
	print("PROLOGUE_TO_ACT1_VERIFY_COMPLETE")
	get_tree().quit()

func _wipe_shader_cache() -> void:
	var root: String = "user://shader_cache"
	var removed: int = _remove_tree(root)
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

func _log(message: String) -> void:
	print("[+%6.2fs] %s" % [float(Time.get_ticks_msec() - _t0) / 1000.0, message])

func _sleep(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame

func _shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	_log("saved " + filename)
