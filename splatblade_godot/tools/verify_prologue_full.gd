extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_verify"

var _scene: Node
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
var _cam_rig: Hd2dCameraRig
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager

func _ready() -> void:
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

	# 1. Fast-forward initial CG chronicle straight into live_entry dolly -> Lyra dialogue
	if _story != null:
		await _wait_frames(6)
		if int(_story.get("_phase")) == 1:
			_story.call("_on_chronicle_phase_complete")

	# Wait for BridgePrologueDirector live_entry (dolly_duration 4.8s + 0.15s) to transition into dialogue phase (_phase == 2)
	var deadline: float = 9.0
	var waited: float = 0.0
	while waited < deadline and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1

	# Allow dialogue fade-in (0.38s) + complete typewriter + portrait scale tween
	await get_tree().create_timer(0.45).timeout
	await _reveal_full_dialogue_line()
	await _wait_frames(8)
	_log_dialogue_portrait_state("01_lyra_surprised")
	await _save_shot("01_prologue_dialogue_lyra.png")

	# 2. Advance via real ui_accept input to Mia dialogue ("sad")
	_press_action("ui_accept", 2)
	await get_tree().create_timer(0.25).timeout
	await _reveal_full_dialogue_line()
	await _wait_frames(8)
	_log_dialogue_portrait_state("02_mia_sad")
	await _save_shot("02_prologue_dialogue_mia.png")

	# Finish opening dialogue into free exploration
	_press_action("ui_accept", 2)
	var exp_wait: float = 0.0
	while exp_wait < 3.0 and _hero != null and not _hero.input_enabled:
		await get_tree().create_timer(0.08).timeout
		exp_wait += 0.08
	await _wait_frames(10)

	# Dismiss non-blocking walk bark if triggered, and keep clear space east of guard trigger (x > -1.2)
	if _hero != null:
		_hero.global_position = Vector3(1.8, 0.0, 0.25)
		if _lyra != null:
			_lyra.global_position = Vector3(3.0, 0.0, -0.20)
		if _mia != null:
			_mia.global_position = Vector3(4.1, 0.0, 0.28)
		_hero.set("_trail", [])
		for ti: int in range(44):
			(_hero.get("_trail") as Array).append(_hero.global_position + Vector3(float(ti) * 0.135, 0.0, 0.0))

	# Snap camera gently & capture normal walk / idle state (shot 03)
	Input.action_press("move_left")
	await get_tree().create_timer(0.22).timeout
	Input.action_release("move_left")
	await get_tree().create_timer(0.25).timeout
	_log_hero_sprite_state("03_idle_walk")
	await _save_shot("03_explore_idle_and_walk.png")

	# 4. Hold SHIFT + move_left to test 6-frame _run sprint animation across the party (shot 04)
	_send_key_event(KEY_SHIFT, true)
	Input.action_press("move_left")
	await get_tree().create_timer(0.50).timeout
	_log_hero_sprite_state("04_sprint_run")
	await _save_shot("04_explore_sprint_run.png")
	Input.action_release("move_left")
	_send_key_event(KEY_SHIFT, false)
	await _wait_frames(6)

	# 5. Walk past guard / resonance markers or enter bridge ambush -> prologue_ambush dialogue
	if _hero != null:
		_hero.global_position = Vector3(-5.9, 0.0, 0.25)
	if _tactics != null:
		_tactics.call("start_bridge_ambush")
	await _wait_frames(8)
	var amb_wait: float = 0.0
	while amb_wait < 3.0 and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.05).timeout
		amb_wait += 0.05

	# Line 0: Kain (smile, left). Advance to Line 1: Ash (angry, right) while Kain (smile) stays dim on left!
	await get_tree().create_timer(0.45).timeout
	_advance_to_dialogue_line(1)
	await _reveal_full_dialogue_line()
	await _wait_frames(10)
	_log_dialogue_portrait_state("05_kain_smile_ash_angry")
	await _save_shot("05_ambush_dialogue_kain.png")

	# Advance to Line 4: Kain (angry, left) focused, then Line 5: Ash (determined, right) focused!
	_advance_to_dialogue_line(4)
	await _reveal_full_dialogue_line()
	await _wait_frames(10)
	_log_dialogue_portrait_state("05b_kain_angry_focused")
	await _save_shot("05b_ambush_dialogue_kain_angry.png")

	_advance_to_dialogue_line(5)
	await _reveal_full_dialogue_line()
	await _wait_frames(10)
	_log_dialogue_portrait_state("05c_ash_determined_focused")
	await _save_shot("05c_ambush_dialogue_ash_determined.png")

	# Finish ambush dialogue to start Plan B tactics HUD & battle
	if _story != null:
		_story.call("_finish_all")
	var bat_wait: float = 0.0
	while bat_wait < 5.0 and _tactics != null and int(_tactics.get("state")) != 1: # BattleState.PLAYER_COMMAND == 1
		await get_tree().create_timer(0.08).timeout
		bat_wait += 0.08
	await get_tree().create_timer(0.45).timeout
	if _cam_rig != null:
		_cam_rig.set("_target_zoom_scale", 1.0)
		_cam_rig.set("_zoom_scale", 1.0)
		_cam_rig.set_tactics_focus(Vector3(0.4, 0.0, 0.0))
	await get_tree().create_timer(0.40).timeout
	_log_battle_units_state("06_battle_idle")
	await _save_shot("06_battle_hud_and_idle.png")

	# 7. Move Ash forward to (5, 2) and execute normal attack on enemy_iron_heavy at (4, 2)
	if _tactics != null:
		_tactics.call("_on_cmd_move")
		await _wait_frames(4)
		_tactics.call("_on_cell_clicked", Vector2i(5, 2))
		_tactics.call("_confirm_move_destination")
		var mv_wait: float = 0.0
		while mv_wait < 3.0 and int(_tactics.get("state")) != 1:
			await get_tree().create_timer(0.05).timeout
			mv_wait += 0.05
		await _wait_frames(4)
		_tactics.call("_on_cmd_attack")
		await _wait_frames(4)
		_tactics.call("_on_cell_clicked", Vector2i(4, 2))
		# Contact frame happens around 3/14 = 0.214s, capture impact + slash VFX right around 0.24s!
		await get_tree().create_timer(0.24, true, false, true).timeout
		await _save_shot("07_battle_attack_or_cast.png")

	# Wait for Ash's attack turn to finish and Lyra's turn (3 SP) to start
	var lyra_wait: float = 0.0
	while lyra_wait < 5.0:
		await get_tree().create_timer(0.08).timeout
		lyra_wait += 0.08
		if _tactics != null and int(_tactics.get("state")) == 1:
			var act_u: Dictionary = _tactics.get("_active_unit") as Dictionary
			if str(act_u.get("id", "")) == "lyra":
				break

	# 8. Trigger Lyra's Ultimate (determined Cut-In banner) + 3D lightning storm VFX
	if _tactics != null and int(_tactics.get("state")) == 1:
		var act_u2: Dictionary = _tactics.get("_active_unit") as Dictionary
		print("ULTIMATE_CASTER_ID=", str(act_u2.get("id", "")))
		_tactics.call("_on_cmd_ultimate")
		# Wait until _ult_overlay is visible and fully slid in (~0.35s after overlay visible)
		var cut_wait: float = 0.0
		var ult_overlay: Control = _tactics.get("_ult_overlay") as Control
		while cut_wait < 2.5 and ult_overlay != null and not ult_overlay.visible:
			await get_tree().create_timer(0.03, true, false, true).timeout
			cut_wait += 0.03
		await get_tree().create_timer(0.32, true, false, true).timeout
		var ult_tex: Texture2D = (_tactics.get("_ult_portrait") as TextureRect).texture
		print("ULT_CUTIN_TEX=", ult_tex.resource_path if ult_tex != null else "NULL")
		await _save_shot("08_battle_ultimate_cutin.png")
		# Capture 3D thunder eruption right after Cut-In closes (~0.95s later)
		await get_tree().create_timer(0.95, true, false, true).timeout
		await _save_shot("08b_battle_ultimate_3d_vfx.png")

	print("PROLOGUE_FULL_VERIFY_COMPLETE")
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

func _advance_to_dialogue_line(target_idx: int) -> void:
	if _story == null:
		return
	_story.set("_index", target_idx)
	_story.call("_show_dialogue_line")

func _press_action(action_name: String, count: int = 1) -> void:
	for i: int in range(count):
		var ev_down: InputEventAction = InputEventAction.new()
		ev_down.action = action_name
		ev_down.pressed = true
		Input.parse_input_event(ev_down)
		var ev_up: InputEventAction = InputEventAction.new()
		ev_up.action = action_name
		ev_up.pressed = false
		Input.parse_input_event(ev_up)

func _send_key_event(keycode: Key, pressed_flag: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed_flag
	Input.parse_input_event(ev)

func _log_dialogue_portrait_state(tag: String) -> void:
	if _story == null:
		return
	var pl: TextureRect = _story.get("_portrait_left") as TextureRect
	var pr: TextureRect = _story.get("_portrait_right") as TextureRect
	var lp: String = pl.texture.resource_path if (pl != null and pl.texture != null) else "NULL"
	var rp: String = pr.texture.resource_path if (pr != null and pr.texture != null) else "NULL"
	print("[DIAG ", tag, "] L=", lp, " (alpha=", snapped(pl.modulate.a, 0.01) if pl != null else 0.0, ") | R=", rp, " (alpha=", snapped(pr.modulate.a, 0.01) if pr != null else 0.0, ")")

func _log_hero_sprite_state(tag: String) -> void:
	if _hero == null:
		return
	var sp: Sprite3D = _hero.sprite
	var tpath: String = sp.texture.resource_path if (sp != null and sp.texture != null) else "NULL"
	var tw: int = sp.texture.get_width() if (sp != null and sp.texture != null) else 0
	var th: int = sp.texture.get_height() if (sp != null and sp.texture != null) else 0
	print("[DIAG ", tag, "] shift=", Input.is_key_pressed(KEY_SHIFT), " ash_mode=", _hero.get("_ash_mode"), " tex=", tpath, " (", tw, "x", th, ") hframes=", sp.hframes, " frame=", sp.frame, " px_sz=", snapped(sp.pixel_size, 0.0001))

func _log_battle_units_state(tag: String) -> void:
	if _tactics == null:
		return
	var units: Array = _tactics.get("_units") as Array
	for u: Dictionary in units:
		var node: Node3D = u.get("node", null) as Node3D
		var sp: Sprite3D = node.get_node_or_null("Sprite3D") as Sprite3D if node != null else null
		if sp != null:
			var tp: String = sp.texture.resource_path if sp.texture != null else "NULL"
			print("[DIAG ", tag, "] ", str(u["id"]), " tex=", tp, " hframes=", sp.hframes, " flip=", sp.flip_h, " px_sz=", snapped(sp.pixel_size, 0.0001))

func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = OUT_DIR + "/" + filename
	img.save_png(abs_path)
	print("SAVED: ", abs_path)
