extends Node
## Captures the phone-facing UI under the mobile renderer for visual review.
##   godot --path . res://tools/capture_mobile_review.tscn --rendering-method mobile \
##         --resolution 2340x1080 --audio-driver Dummy -- --parts=explore,battle,vfx,town
## Optional: --cold wipes the shader cache first (fresh-install conditions).

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_verify/review"
const PHONE_SCALE: float = 1.32

var _parts: Dictionary = {}
var _debug: bool = false
var _frame_delta: float = 0.016
var _scene: Node
var _hero: Hd2dHeroController
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager
var _cam_rig: Hd2dCameraRig
var _touch_ui: CanvasLayer

func _process(delta: float) -> void:
	_frame_delta = delta

func _ready() -> void:
	# Keeps stepping while the tree is paused for the effect contact sheets.
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_debug = "--debug" in args
	if "--cold" in args:
		_wipe_dir("user://shader_cache")
	for arg: String in args:
		if arg.begins_with("--parts="):
			for part: String in arg.trim_prefix("--parts=").split(",", false):
				_parts[part] = true
	if _parts.is_empty():
		for part: String in ["explore", "battle", "vfx", "town"]:
			_parts[part] = true
	_touch_ui = get_node_or_null("/root/MobileTouchOverlay")
	# --desktop-scale keeps the 1:1 canvas for checking the desktop layout of the same screens.
	if "--desktop-scale" not in args:
		get_window().content_scale_factor = PHONE_SCALE

	await get_tree().process_frame
	if _parts.has("explore") or _parts.has("battle") or _parts.has("vfx") or _parts.has("fps") or _parts.has("bisect"):
		await _capture_bridge()
	if _parts.has("town"):
		await _capture_town()
	print("MOBILE_REVIEW_CAPTURE_COMPLETE")
	get_tree().quit()

func _load_scene(path: String) -> Node:
	if _scene != null:
		_scene.queue_free()
		await _scene.tree_exited
	var packed: PackedScene = load(path) as PackedScene
	_scene = packed.instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	await _sleep(0.25)
	return _scene

func _capture_bridge() -> void:
	GameState.reset_new_game(false)
	GameState.pending_prologue_intro = true
	await _load_scene("res://scenes/world/m0_border_bridge.tscn")
	_hero = _scene.get_node("Party/HeroAsh") as Hd2dHeroController
	_tactics = _scene.get_node("BridgeTacticsManager") as BridgeTacticsManager
	_story = _scene.get_node("StoryDialogueManager") as StoryDialogueManager
	_cam_rig = _scene.get_node("CameraRig") as Hd2dCameraRig
	var units: Array = []

	var intro_wait: float = 0.0
	while intro_wait < 3.0 and int(_story.get("_phase")) != 1:
		await _sleep(0.05)
		intro_wait += 0.05
	_story.call("_on_chronicle_phase_complete")
	(_scene.get_node("TitleOverlay/ExploreHud") as Control).hide()
	var director: Node = (_scene.get_node("TitleOverlay") as CanvasLayer).get("_prologue_director")
	if director != null:
		# The chronicle fades for a moment before it hands over to the live 3D dolly. Skipping
		# earlier lets the dolly start afterwards and keep the camera through the whole battle.
		var entry_wait: float = 0.0
		while entry_wait < 3.0 and not bool(director.get("_live_entry_running")):
			await _sleep(0.05)
			entry_wait += 0.05
		director.call("_finish_live_entry")
	var talk_wait: float = 0.0
	while talk_wait < 6.0 and not _hero.input_enabled:
		if int(_story.get("_phase")) == 2:
			await _tap_accept()
		await _sleep(0.16)
		talk_wait += 0.16
	await _sleep(0.4)

	if _parts.has("explore"):
		if _touch_ui != null:
			_touch_ui.set("mobile_active", true)
		_hero.global_position = Vector3(-1.6, 0.0, 0.35)
		_hero.call("reseed_follower_trail")
		_cam_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
		await _sleep(1.9)
		await _shot("01_bridge_explore_hud.png")

	if _parts.has("battle") or _parts.has("vfx") or _parts.has("fps") or _parts.has("bisect"):
		_tactics.start_bridge_ambush()
		var amb_wait: float = 0.0
		while amb_wait < 4.0 and int(_story.get("_phase")) != 2:
			await _sleep(0.05)
			amb_wait += 0.05
		await _sleep(0.4)
		_story.call("_finish_all")
		var battle_wait: float = 0.0
		while battle_wait < 6.0 and int(_tactics.get("state")) != BridgeTacticsManager.BattleState.PLAYER_COMMAND:
			await _sleep(0.05)
			battle_wait += 0.05
		_cam_rig.set("_target_zoom_scale", 1.0)
		_cam_rig.set("_zoom_scale", 1.0)
		_cam_rig.call("set_tactics_focus", Vector3(0.6, 0.0, 0.0))
		if "--debug" in OS.get_cmdline_user_args():
			for step: int in 5:
				await _sleep(0.6)
				_log_board("settle %.1fs mode=%s override=%s action=%s time_scale=%.2f" % [float(step + 1) * 0.6, str(_cam_rig.get("mode")), str(_cam_rig.get("_cinematic_override")), str(_cam_rig.get("_action_focus_active")), Engine.time_scale])
		await _sleep(1.5)

	# Effects first: the battle sequence below hands the round to the enemy phase.
	if _parts.has("bisect"):
		await _bisect_frame_time()
	if _parts.has("fps"):
		await _measure_frame_times()
	if _parts.has("vfx"):
		await _capture_vfx()

	if _parts.has("battle"):
		units = _tactics.get("_units")
		if _debug:
			_log_board("player phase")
		# 10: the player phase opens with the first hero selected and its movement range lit.
		await _shot("10_battle_player_phase.png")
		# 11: one tap on a teal tile moves the hero; the move can be taken back from the dock.
		await _tap_cell(Vector2i(5, 2))
		await _sleep(1.3)
		await _shot("11_battle_after_move.png")
		# 12: a tap on a marked enemy only stages the attack: route, forecast and a confirm button.
		await _tap_cell(Vector2i(4, 2))
		await _sleep(0.35)
		await _shot("12_battle_staged_attack.png")
		# 13: the skill button enters target mode with its own range highlighted.
		_tactics.call("_cancel_grid_selection")
		_tactics.call("_on_cmd_skill")
		await _sleep(0.35)
		await _shot("13_battle_skill_target.png")
		_tactics.call("_cancel_grid_selection")
		# 14: every hero on wait hands the round to the enemy phase; spent heroes grey out.
		for _i: int in 3:
			_tactics.call("_on_cmd_wait")
			await _wait_frames(2)
		_tactics.call("_on_cmd_fast")
		await _sleep(2.6)
		await _shot("14_battle_enemy_phase.png")

## Idle battle frame time with one feature switched off at a time, to see where the budget goes.
func _bisect_frame_time() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	print("GPU %s | %s | viewport %s | scale3d %.2f" % [RenderingServer.get_video_adapter_name(), str(OS.get_video_adapter_driver_info()), str(get_viewport().get_visible_rect().size), get_viewport().scaling_3d_scale])
	var we: WorldEnvironment = null
	var sun: DirectionalLight3D = null
	for node: Node in _scene.find_children("*", "", true, false):
		if we == null and node is WorldEnvironment:
			we = node as WorldEnvironment
		if sun == null and node is DirectionalLight3D:
			sun = node as DirectionalLight3D
	var env: Environment = we.environment if we != null else null
	var saved_attr: CameraAttributes = cam.attributes
	await _sample_frames("baseline")
	cam.attributes = null
	await _sample_frames("no depth of field")
	cam.attributes = saved_attr
	if env != null:
		var glow: bool = env.glow_enabled
		env.glow_enabled = false
		await _sample_frames("no glow")
		env.glow_enabled = glow
		var fog: bool = env.fog_enabled
		env.fog_enabled = false
		await _sample_frames("no fog")
		env.fog_enabled = fog
	var emitters: Array[Node] = _scene.find_children("*", "GPUParticles3D", true, false)
	for emitter: Node in emitters:
		(emitter as GPUParticles3D).emitting = false
	await _sample_frames("no particles (%d emitters)" % emitters.size())
	for emitter: Node in emitters:
		(emitter as GPUParticles3D).emitting = true
	if sun != null:
		var shadows: bool = sun.shadow_enabled
		sun.shadow_enabled = false
		await _sample_frames("no sun shadows")
		sun.shadow_enabled = shadows
	_tactics.get("_hud_root").visible = false
	await _sample_frames("no battle hud")
	_tactics.get("_hud_root").visible = true
	get_viewport().scaling_3d_scale = 0.5
	await _sample_frames("3d resolution 50%")
	get_viewport().scaling_3d_scale = 1.0

func _sample_frames(label: String) -> void:
	await _sleep(0.6)
	var total: int = 0
	var worst: int = 0
	var last: int = Time.get_ticks_msec()
	for _i: int in 40:
		await get_tree().process_frame
		var now: int = Time.get_ticks_msec()
		total += now - last
		worst = maxi(worst, now - last)
		last = now
	print("FRAMES %-28s mean %.1f ms  worst %d ms" % [label, float(total) / 40.0, worst])

## Real frame times (ms) after each effect starts, with no readbacks to disturb the pipeline.
func _measure_frame_times() -> void:
	var vfx: Hd2dCombatVfx = _tactics.get("_vfx")
	var target: Vector3 = _unit_node(_tactics.get("_units"), "heavy_2").global_position
	var caster: Vector3 = _unit_node(_tactics.get("_units"), "lyra").global_position
	var cases: Array = [
		["idle", Callable()],
		["basic_slash", vfx.play_basic_slash.bind(target)],
		["shatter_slash", vfx.play_shatter_slash.bind(target)],
		["thunder", vfx.play_azure_thunder.bind(caster, target)],
	]
	for entry: Array in cases:
		await _sleep(1.2)
		if not (entry[1] as Callable).is_null():
			(entry[1] as Callable).call()
		var deltas: PackedStringArray = []
		var last: int = Time.get_ticks_msec()
		for _i: int in 40:
			await get_tree().process_frame
			var now: int = Time.get_ticks_msec()
			deltas.append(str(now - last))
			last = now
		print("FRAMES %s: %s" % [str(entry[0]), " ".join(deltas)])

## Plays each strike on the heavy guard under the same skill camera the battle uses and records
## a contact sheet of consecutive frames around the point of impact.
func _capture_vfx() -> void:
	var vfx: Hd2dCombatVfx = _tactics.get("_vfx")
	var lyra_node: Node3D = _unit_node(_tactics.get("_units"), "lyra")
	var target: Vector3 = _unit_node(_tactics.get("_units"), "heavy_2").global_position
	var sk_yaw: float = -12.0
	_cam_rig.call("focus_cinematic_action", lyra_node.global_position.lerp(target, 0.49) + Vector3.UP * 0.85, sk_yaw, 24.0, 0.78, 36.0, 2.4)
	await _sleep(1.2)
	vfx.play_azure_thunder(lyra_node.global_position, target)
	await _filmstrip("20_vfx_thunder_sheet.png", target, 24)
	await _sleep(0.9)
	vfx.play_bridge_lyra_strike(target)
	await _filmstrip("23_vfx_ult_strike_sheet.png", target, 16)
	await _sleep(0.7)
	vfx.play_basic_slash(target)
	await _filmstrip("25_vfx_slash_sheet.png", target, 12)
	await _sleep(0.6)
	vfx.play_shatter_slash(target)
	await _filmstrip("26_vfx_shatter_sheet.png", target, 20)
	_cam_rig.call("clear_action_focus")

## Records `frames` consecutive moments of an effect. The tree is paused between captures and
## let run for exactly one frame per capture, scaled so every captured frame advances the effect
## by the same slice of game time whatever the machine's frame rate or readback speed is.
func _filmstrip(filename: String, center_world: Vector3, frames: int, step: float = 0.018) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var view: Vector2 = get_viewport().get_visible_rect().size
	var crop_size := Vector2i(1100, 620)
	var cell := Vector2i(550, 310)
	var columns: int = 6
	var rows: int = ceili(float(frames) / float(columns))
	var sheet: Image = Image.create(cell.x * columns, cell.y * rows, false, Image.FORMAT_RGBA8)
	var stamps: PackedStringArray = []
	for index: int in frames:
		# _frame_delta is the wall-clock length of the last frame; scale the one frame that
		# runs next so that it advances the effect by exactly `step` game seconds.
		Engine.time_scale = clampf(step / maxf(_frame_delta, 0.004), 0.01, 1.0)
		get_tree().paused = false
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_tree().paused = true
		var shot: Image = get_viewport().get_texture().get_image()
		var center: Vector2 = cam.unproject_position(center_world + Vector3.UP * 1.1)
		var origin := Vector2i((center - Vector2(crop_size) * 0.5).clamp(Vector2.ZERO, view - Vector2(crop_size)))
		var crop: Image = shot.get_region(Rect2i(origin, crop_size))
		# The viewport is HDR; the contact sheet is a plain 8-bit image.
		crop.convert(Image.FORMAT_RGBA8)
		crop.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, cell), Vector2i((index % columns) * cell.x, floori(float(index) / float(columns)) * cell.y))
		stamps.append("%.0fms x%.2f" % [_frame_delta * 1000.0, Engine.time_scale])
	get_tree().paused = false
	Engine.time_scale = 1.0
	sheet.save_png(OUT_DIR + "/" + filename)
	print("SAVED ", filename, "  per frame: ", " ".join(stamps))

func _capture_town() -> void:
	GameState.reset_new_game(false)
	GameState.flags["prologue_won"] = true
	await _load_scene("res://scenes/world/act1_red_iron_town.tscn")
	_hero = _scene.get_node("Party/HeroAsh") as Hd2dHeroController
	_cam_rig = _scene.get_node("CameraRig") as Hd2dCameraRig
	_story = _scene.get_node("StoryDialogueManager") as StoryDialogueManager
	if _touch_ui != null:
		_touch_ui.set("mobile_active", "--no-touch" not in OS.get_cmdline_user_args())
	var arrival_wait: float = 0.0
	while arrival_wait < 4.0 and int(_story.get("_phase")) == 0:
		await _sleep(0.05)
		arrival_wait += 0.05
	_story.call("_finish_all")
	await _sleep(1.8)
	_cam_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	await _sleep(1.6)
	await _shot("30_town_explore_hud.png")
	var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
	if pm != null and pm.has_method("open_tab"):
		for entry: Array in [["party", "31_menu_party.png"], ["equip", "32_menu_equip.png"], ["bag", "33_menu_bag.png"]]:
			pm.call("open_tab", entry[0])
			await _sleep(0.6)
			await _shot(entry[1])
		if bool(pm.get("_is_open")):
			pm.call("toggle_menu")
			await _sleep(0.3)
	var warp: Control = _touch_ui.get("_warp_root") as Control if _touch_ui != null else null
	if warp != null:
		warp.visible = true
		await _sleep(0.2)
		await _shot("34_warp_drawer.png")
		warp.visible = false

	# The map arrives with the first talk with Baldo and shares the bottom-right corner.
	var town: Node = _scene.get_node_or_null("TownNpcController")
	var mini: Node = town.get("_minimap") if town != null else null
	if mini != null:
		# The same state the first talk with Baldo leaves, minus the tutorial card and the save.
		GameState.flags["red_iron_map_unlocked"] = true
		mini.set("_map_unlocked", true)
		(mini.get("_mini_root") as CanvasItem).show()
		await _sleep(0.4)
		# Stand by the first townsfolk so the contextual prompt is up as well.
		var npcs: Array = town.get("_npcs")
		if not npcs.is_empty():
			var near: Node3D = (npcs[0] as Dictionary)["node"] as Node3D
			_hero.global_position = near.global_position + Vector3(0.6, 0.0, 1.9)
			_hero.call("reseed_follower_trail")
			await _sleep(1.2)
		await _shot("35_town_minimap_prompt.png")
		mini.call("toggle_full_map")
		await _sleep(0.6)
		await _shot("36_town_full_map.png")
		mini.call("toggle_full_map")
		await _sleep(0.5)

## Prints where every unit and grid corner lands on screen, for checking the framing.
func _log_board(label: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	print("[board] %s viewport=%s cam=%s focus=%s lift=%s" % [label, get_viewport().get_visible_rect().size, cam.global_position, _cam_rig.get("_tactics_focus_pos"), _cam_rig.get("tactics_screen_lift")])
	for unit: Dictionary in _tactics.get("_units"):
		var node: Node3D = unit.get("node") as Node3D
		var ground: Vector3 = _tactics.call("_grid_to_world", unit["cell"])
		print("[board]   %-10s cell=%s world=%s ground->screen=%s" % [str(unit.get("id")), str(unit["cell"]), str(node.global_position), str(cam.unproject_position(ground))])
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(11, 0), Vector2i(0, 3), Vector2i(11, 3)]:
		print("[board]   corner %s -> %s" % [str(corner), str(cam.unproject_position(_tactics.call("_grid_to_world", corner)))])

func _unit_node(units: Array, id: String) -> Node3D:
	for unit: Dictionary in units:
		if str(unit.get("id", "")) == id:
			return unit.get("node") as Node3D
	return _scene.get_node("Party/HeroAsh") as Node3D

func _project(world_pos: Vector3) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(world_pos + Vector3.UP * 0.4)

## Sends a real finger tap on the ground centre of a grid cell, the way a player would.
func _tap_cell(cell: Vector2i) -> void:
	var ground: Vector3 = _tactics.call("_grid_to_world", cell)
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(ground))

func _tap_screen(screen_pos: Vector2) -> void:
	# Events carry window pixels; the camera works in canvas units.
	var window_pos: Vector2 = get_viewport().get_final_transform() * screen_pos
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.pressed = pressed
		touch.position = window_pos
		Input.parse_input_event(touch)
		await get_tree().process_frame
	await get_tree().process_frame

func _tap_accept() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventAction = InputEventAction.new()
		ev.action = "ui_accept"
		ev.pressed = pressed
		Input.parse_input_event(ev)

func _wipe_dir(path: String) -> void:
	for name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + name)
	for name: String in DirAccess.get_directories_at(path):
		_wipe_dir(path + "/" + name)

func _shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT_DIR + "/" + filename)
	print("SAVED ", filename)

func _sleep(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame
