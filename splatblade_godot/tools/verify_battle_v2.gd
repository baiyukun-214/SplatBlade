extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_battle_v2"

var _scene: Node
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
var _cam_rig: Hd2dCameraRig
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager

func _ready() -> void:
	if DirAccess.dir_exists_absolute(OUT_DIR):
		var d: DirAccess = DirAccess.open(OUT_DIR)
		if d != null:
			d.list_dir_begin()
			var fn: String = d.get_next()
			while fn != "":
				if not d.current_is_dir() and fn.ends_with(".png"):
					d.remove(fn)
				fn = d.get_next()
			d.list_dir_end()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	GameState.reset_new_game(true)
	GameState.pending_prologue_intro = true

	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/world/m0_border_bridge.tscn") as PackedScene
	_scene = packed.instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene

	await _wait_frames(10)

	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_lyra = _scene.get_node_or_null("Party/HeroLyra") as Node3D
	_mia = _scene.get_node_or_null("Party/HeroMia") as Node3D
	_cam_rig = _scene.get_node_or_null("CameraRig") as Hd2dCameraRig
	_tactics = _scene.get_node_or_null("BridgeTacticsManager") as BridgeTacticsManager
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager

	# 1. Fast-forward chronicle CG -> live_entry dolly -> Lyra dialogue (_phase == 2)
	if _story != null:
		await _wait_frames(6)
		if int(_story.get("_phase")) == 1:
			_story.call("_on_chronicle_phase_complete")

	var deadline: float = 10.0
	var waited: float = 0.0
	while waited < deadline and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1

	await get_tree().create_timer(0.50).timeout
	await _reveal_full_dialogue_line()
	await _wait_frames(8)
	_log_dialogue_layout("01_prologue_dialogue")
	await _save_shot("01_prologue_dialogue.png")

	# Advance opening dialogue into free exploration
	for _i: int in range(3):
		if _story != null and int(_story.get("_phase")) == 2:
			_press_action("ui_accept", 2)
			await get_tree().create_timer(0.18).timeout

	var exp_wait: float = 0.0
	while exp_wait < 3.5 and _hero != null and not _hero.input_enabled:
		await get_tree().create_timer(0.08).timeout
		exp_wait += 0.08
	await _wait_frames(6)

	# Walk across walk_bark trigger (x = -1.15) briefly to test whether bark auto-clears on ambush/battle
	if _hero != null:
		_hero.global_position = Vector3(-1.35, 0.0, 0.25)
	await get_tree().create_timer(0.35).timeout

	# Enter ambush dialogue and finish it to enter tactics battle
	if _hero != null:
		_hero.global_position = Vector3(-5.9, 0.0, 0.25)
	if _tactics != null:
		_tactics.call("start_bridge_ambush")
	await _wait_frames(8)
	var amb_wait: float = 0.0
	while amb_wait < 3.0 and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.05).timeout
		amb_wait += 0.05
	await _wait_frames(4)
	if _story != null:
		_story.call("_finish_all")

	# 2. Wait for Ash's first PLAYER_COMMAND turn, keeping clean idle state with turn banner visible
	var bat_wait: float = 0.0
	while bat_wait < 6.0 and _tactics != null and int(_tactics.get("state")) != 1:
		await get_tree().create_timer(0.06).timeout
		bat_wait += 0.06

	# Wait ~0.36s so left card pop-in tween finishes while double-gold turn banner (0.16 in + 0.72 hold) is crisp
	await get_tree().create_timer(0.36).timeout
	_log_battle_state("02_battle_turn_idle")
	await _save_shot("02_battle_turn_idle.png")

	# 3. Trigger Move command via real shortcut KEY_1 (highlights Move button in gold + reachable tiles)
	_press_key(KEY_1)
	await get_tree().create_timer(0.22).timeout
	_log_battle_state("03_battle_cmd_active")
	await _save_shot("03_battle_cmd_active.png")

	# 4. Move Ash to (5, 2) -> Select Skill (KEY_3: 碎星斩) -> Attack frontliner at (4, 2)
	if _tactics != null:
		_tactics.call("_on_cell_clicked", Vector2i(5, 2))
		_tactics.call("_confirm_move_destination")
		var mv_wait: float = 0.0
		while mv_wait < 3.5 and int(_tactics.get("state")) != 1:
			await get_tree().create_timer(0.05).timeout
			mv_wait += 0.05
		await get_tree().create_timer(0.18).timeout
		_press_key(KEY_3)
		await _wait_frames(6)
		_tactics.call("_on_cell_clicked", Vector2i(4, 2))
		# Contact frame happens at 3/14 = 0.214s, hitstop freezes for 0.065s, capture at ~0.235s real time
		await get_tree().create_timer(0.235, true, false, true).timeout
		_log_battle_state("04_battle_hit_impact")
		await _save_shot("04_battle_hit_impact.png")

	# 5. Wait for Lyra's turn (3 SP), trigger Ultimate with KEY_R, capture 3D thunder impact right after Cut-In closes
	var lyra_wait: float = 0.0
	while lyra_wait < 6.0:
		await get_tree().create_timer(0.06).timeout
		lyra_wait += 0.06
		if _tactics != null and int(_tactics.get("state")) == 1:
			var act_u: Dictionary = _tactics.get("_active_unit") as Dictionary
			if str(act_u.get("id", "")) == "lyra":
				break

	if _tactics != null and int(_tactics.get("state")) == 1:
		await get_tree().create_timer(0.25).timeout
		_press_key(KEY_R)
		var ult_overlay: Control = _tactics.get("_ult_overlay") as Control
		var show_wait: float = 0.0
		while show_wait < 2.5 and ult_overlay != null and not ult_overlay.visible:
			await get_tree().create_timer(0.03, true, false, true).timeout
			show_wait += 0.03
		var hide_wait: float = 0.0
		while hide_wait < 3.0 and ult_overlay != null and ult_overlay.visible:
			await get_tree().create_timer(0.03, true, false, true).timeout
			hide_wait += 0.03
		# Beat 3: wait 0.24s cast + ~0.22s for 3D thunder bolts & damage numbers across enemies
		await get_tree().create_timer(0.46, true, false, true).timeout
		_log_battle_state("05_battle_ult_or_skill")
		await _save_shot("05_battle_ult_or_skill.png")

	print("VERIFY_BATTLE_V2_COMPLETE")
	get_tree().quit()

func _reveal_full_dialogue_line() -> void:
	if _story == null:
		return
	_story.set("_typing", false)
	var body: Label = _story.get("_body_label") as Label
	if body != null:
		body.visible_characters = -1
	var hint: Label = _story.get("_next_hint") as Label
	if hint != null:
		hint.visible = true
	await _wait_frames(3)

func _press_action(action_name: String, count: int = 1) -> void:
	for _i: int in range(count):
		var ev_down: InputEventAction = InputEventAction.new()
		ev_down.action = action_name
		ev_down.pressed = true
		Input.parse_input_event(ev_down)
		var ev_up: InputEventAction = InputEventAction.new()
		ev_up.action = action_name
		ev_up.pressed = false
		Input.parse_input_event(ev_up)

func _press_key(keycode: Key) -> void:
	var ev_down: InputEventKey = InputEventKey.new()
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	var ev_up: InputEventKey = InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

func _log_dialogue_layout(tag: String) -> void:
	if _story == null:
		return
	var pl: TextureRect = _story.get("_portrait_left") as TextureRect
	var pr: TextureRect = _story.get("_portrait_right") as TextureRect
	var dir_node: Node = _scene.get_node_or_null("BridgePrologueDirector")
	var bark_vis: bool = false
	if dir_node != null:
		var bp: Control = dir_node.get("_bark_panel") as Control
		bark_vis = (bp != null and bp.visible)
	print("[DIAG ", tag, "] L_rect=", pl.get_rect() if pl != null else Rect2(), " R_rect=", pr.get_rect() if pr != null else Rect2(), " bark_visible=", bark_vis)

func _log_battle_state(tag: String) -> void:
	if _tactics == null:
		return
	var act: Dictionary = _tactics.get("_active_unit") as Dictionary
	var dir_node: Node = _scene.get_node_or_null("BridgePrologueDirector")
	var bark_vis: bool = false
	if dir_node != null:
		var bp: Control = dir_node.get("_bark_panel") as Control
		bark_vis = (bp != null and bp.visible)
	var banner_panel: Control = _tactics.get("_banner_panel") as Control
	var banner_vis: bool = (banner_panel != null and banner_panel.visible)
	print("[DIAG ", tag, "] state=", _tactics.get("state"), " active=", act.get("id", ""), " sp=", act.get("sp", -1), " bark_visible=", bark_vis, " banner_visible=", banner_vis, " time_scale=", Engine.time_scale)

func _save_shot(filename: String) -> void:
	await _wait_frames(3)
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("Null viewport image for " + filename)
		return
	var path: String = OUT_DIR.path_join(filename)
	var err: Error = img.save_png(path)
	print("SAVED_SHOT: ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())

func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await get_tree().process_frame
