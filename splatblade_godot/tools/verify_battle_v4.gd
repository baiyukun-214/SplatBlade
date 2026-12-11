extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_battle_v4"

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

	# Fast-forward opening CG -> opening dialogue -> exploration
	if _story != null:
		await _wait_frames(6)
		if int(_story.get("_phase")) == 1:
			_story.call("_on_chronicle_phase_complete")

	var dl: float = 10.0
	var wt: float = 0.0
	while wt < dl and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.1).timeout
		wt += 0.1
	await get_tree().create_timer(0.20).timeout

	for _i: int in range(3):
		if _story != null and int(_story.get("_phase")) == 2:
			_press_action("ui_accept", 2)
			await get_tree().create_timer(0.16).timeout

	var exp_wait: float = 0.0
	while exp_wait < 3.5 and _hero != null and not _hero.input_enabled:
		await get_tree().create_timer(0.08).timeout
		exp_wait += 0.08
	await _wait_frames(8)

	# 1. Explore near wounded guard (-2.1, 0, -1.55) without crossing trigger (hx < -1.8)
	if _hero != null:
		_hero.global_position = Vector3(-0.35, 0.0, 0.15)
		if _lyra != null:
			_lyra.global_position = Vector3(0.90, 0.0, -0.20)
		if _mia != null:
			_mia.global_position = Vector3(2.05, 0.0, 0.22)
		_hero.set("_trail", [])
		for ti: int in range(44):
			(_hero.get("_trail") as Array).append(_hero.global_position + Vector3(float(ti) * 0.135, 0.0, 0.0))

	Input.action_press("move_left")
	await get_tree().create_timer(0.28).timeout
	Input.action_release("move_left")
	await get_tree().create_timer(0.55).timeout
	_log_guard_marker_state("01_explore_wounded_guard")
	await _save_shot("01_explore_wounded_guard.png")

	# 2. Walk across hx < -1.8 to trigger prologue_guard.json Line 0 ("濒死的守桥卫兵")
	Input.action_press("move_left")
	var gw: float = 0.0
	while gw < 3.0 and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.05).timeout
		gw += 0.05
	Input.action_release("move_left")

	await get_tree().create_timer(0.45).timeout
	await _reveal_full_dialogue_line()
	await _wait_frames(8)
	_log_dialogue_layout("02_guard_dialogue")
	await _save_shot("02_guard_dialogue.png")

	# Finish guard dialogue cleanly
	if _story != null:
		_story.call("_finish_all")
	await get_tree().create_timer(0.25).timeout

	# Start ambush -> skip ambush dialogue -> Tactics Battle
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

	# 3. Wait for Ash's PLAYER_COMMAND turn & center camera across the 12-tile bridge to inspect full party + enemy tier hierarchy
	var bat_wait: float = 0.0
	while bat_wait < 6.0 and _tactics != null and int(_tactics.get("state")) != 1:
		await get_tree().create_timer(0.06).timeout
		bat_wait += 0.06

	if _cam_rig != null:
		_cam_rig.set("_target_zoom_scale", 1.06)
		_cam_rig.set_tactics_focus(Vector3(-0.7, 0.0, 0.0))
	await get_tree().create_timer(0.75).timeout
	_log_enemy_tiers("03_battle_panorama_tiers")
	await _save_shot("03_battle_panorama_tiers.png")

	# 4. Ash moves to (5, 2), triggers 碎星斩 on heavy_2 at (4, 2) -> capture hit impact + HP bar alignment
	if _tactics != null:
		if _cam_rig != null:
			_cam_rig.set("_target_zoom_scale", 1.0)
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
		# Capture right after contact + hitstop settles slightly so HP bar depletion & hit pose & slash VFX are all readable
		await get_tree().create_timer(0.285, true, false, true).timeout
		_log_unit_hp("04_battle_skill_hit", "heavy_2")
		await _save_shot("04_battle_skill_hit.png")

	print("VERIFY_BATTLE_V4_COMPLETE")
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

func _log_guard_marker_state(tag: String) -> void:
	if _tactics == null:
		return
	var gm: Node3D = _tactics.get("_guard_marker") as Node3D
	var sp: Sprite3D = gm.get_node_or_null("Sprite3D") as Sprite3D if gm != null else null
	var tp: String = sp.texture.resource_path if (sp != null and sp.texture != null) else "NULL"
	print("[DIAG ", tag, "] hero_x=", snapped(_hero.global_position.x, 0.01) if _hero != null else 0.0, " guard_tex=", tp, " guard_pos=", gm.global_position if gm != null else Vector3.ZERO)

func _log_dialogue_layout(tag: String) -> void:
	if _story == null:
		return
	var spk: Label = _story.get("_speaker_label") as Label
	var pl: TextureRect = _story.get("_portrait_left") as TextureRect
	var lp: String = pl.texture.resource_path if (pl != null and pl.texture != null) else "NULL"
	print("[DIAG ", tag, "] speaker=", spk.text if spk != null else "", " L_tex=", lp, " tex_size=", pl.texture.get_size() if (pl != null and pl.texture != null) else Vector2.ZERO)

func _log_enemy_tiers(tag: String) -> void:
	if _tactics == null:
		return
	var units: Array = _tactics.get("_units") as Array
	for u_var: Variant in units:
		var u: Dictionary = u_var as Dictionary
		var n: Node3D = u.get("node", null) as Node3D
		var sp: Sprite3D = n.get_node_or_null("Sprite3D") as Sprite3D if n != null else null
		var hb: Node3D = u.get("hp_bar", null) as Node3D
		var h_world: float = (float(sp.texture.get_height()) * sp.pixel_size) if (sp != null and sp.texture != null) else 0.0
		var hw: float = float(hb.get_meta("half_w", 0.0)) if hb != null else 0.0
		print("[DIAG ", tag, "] id=", u.get("id", ""), " team=", u.get("team", ""), " h_world=", snapped(h_world, 0.01), " bar_half_w=", snapped(hw, 0.01), " bar_y=", snapped(hb.position.y, 0.01) if hb != null else 0.0)

func _log_unit_hp(tag: String, uid: String) -> void:
	if _tactics == null:
		return
	var units: Array = _tactics.get("_units") as Array
	for u_var: Variant in units:
		var u: Dictionary = u_var as Dictionary
		if str(u.get("id", "")) == uid:
			var hb: Node3D = u.get("hp_bar", null) as Node3D
			var fill: MeshInstance3D = hb.get_node_or_null("Fill") as MeshInstance3D if hb != null else null
			print("[DIAG ", tag, "] id=", uid, " hp=", u.get("hp", -1), "/", u.get("max_hp", -1), " fill_scale_x=", fill.scale.x if fill != null else -1.0, " fill_pos_x=", fill.position.x if fill != null else 0.0)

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
