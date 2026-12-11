extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_battle_v3"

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

	# 2. Fast-forward chronicle CG -> live_entry dolly -> Lyra dialogue (_phase == 2)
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
	_log_dialogue_layout("02_prologue_dialogue")
	await _save_shot("02_prologue_dialogue.png")

	# Advance opening dialogue into free exploration
	for _i: int in range(3):
		if _story != null and int(_story.get("_phase")) == 2:
			_press_action("ui_accept", 2)
			await get_tree().create_timer(0.18).timeout

	var exp_wait: float = 0.0
	while exp_wait < 3.5 and _hero != null and not _hero.input_enabled:
		await get_tree().create_timer(0.08).timeout
		exp_wait += 0.08
	await _wait_frames(8)

	# 1. Place party cleanly east of guard trigger, walk west a few steps then release to stop
	if _hero != null:
		_hero.global_position = Vector3(4.5, 0.0, 0.25)
		if _lyra != null:
			_lyra.global_position = Vector3(5.8, 0.0, -0.18)
		if _mia != null:
			_mia.global_position = Vector3(6.9, 0.0, 0.26)
		_hero.set("_trail", [])
		for ti: int in range(44):
			(_hero.get("_trail") as Array).append(_hero.global_position + Vector3(float(ti) * 0.135, 0.0, 0.0))

	Input.action_press("move_left")
	await get_tree().create_timer(0.75).timeout
	Input.action_release("move_left")
	await get_tree().create_timer(0.60).timeout
	_log_explore_sprites("01_explore_stop")
	await _save_shot("01_explore_stop.png")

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

	# 3. Wait for Ash's first PLAYER_COMMAND turn -> check combat_idle stances across party & Kain
	var bat_wait: float = 0.0
	while bat_wait < 6.0 and _tactics != null and int(_tactics.get("state")) != 1:
		await get_tree().create_timer(0.06).timeout
		bat_wait += 0.06
	await get_tree().create_timer(0.40).timeout
	_log_battle_combat_idle("03_battle_turn_idle")
	await _save_shot("03_battle_turn_idle.png")

	# 4. Move Ash to (5, 2) -> Select Skill (KEY_3: 碎星斩) -> Attack frontliner at (4, 2)
	if _tactics != null:
		_press_key(KEY_1)
		await _wait_frames(6)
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
		await get_tree().create_timer(0.235, true, false, true).timeout
		await _save_shot("04_battle_action_hit.png")

	print("VERIFY_BATTLE_V3_COMPLETE")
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
	var lp: String = pl.texture.resource_path if (pl != null and pl.texture != null) else "NULL"
	var lsz: Vector2 = pl.texture.get_size() if (pl != null and pl.texture != null) else Vector2.ZERO
	print("[DIAG ", tag, "] L_tex=", lp, " tex_size=", lsz, " R_tex=", pr.texture.resource_path if (pr != null and pr.texture != null) else "NULL")

func _log_explore_sprites(tag: String) -> void:
	for pair: Array in [["Ash", _hero], ["Lyra", _lyra], ["Mia", _mia]]:
		var uname: String = str(pair[0])
		var n: Node3D = pair[1] as Node3D
		if n == null:
			continue
		var sp: Sprite3D = n.get_node_or_null("Sprite3D") as Sprite3D
		if sp != null:
			var tp: String = sp.texture.resource_path if sp.texture != null else "NULL"
			print("[DIAG ", tag, "] ", uname, " tex=", tp, " hframes=", sp.hframes, " frame=", sp.frame, " flip_h=", sp.flip_h, " pos=", n.global_position)

func _log_battle_combat_idle(tag: String) -> void:
	if _tactics == null:
		return
	var units: Array = _tactics.get("_units") as Array
	for u_var: Variant in units:
		var u: Dictionary = u_var as Dictionary
		var n: Node3D = u.get("node", null) as Node3D
		if n == null:
			continue
		var sp: Sprite3D = n.get_node_or_null("Sprite3D") as Sprite3D
		if sp != null:
			var tp: String = sp.texture.resource_path if sp.texture != null else "NULL"
			print("[DIAG ", tag, "] id=", u.get("id", ""), " team=", u.get("team", ""), " tex=", tp, " hframes=", sp.hframes, " frame=", sp.frame, " flip_h=", sp.flip_h, " cell=", u.get("cell", Vector2i(-1, -1)))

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
