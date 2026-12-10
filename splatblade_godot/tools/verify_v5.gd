extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_v5"

var _scene: Node
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
var _cam_rig: Hd2dCameraRig
var _story: StoryDialogueManager
var _director: Node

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

	await _wait_frames(8)

	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_lyra = _scene.get_node_or_null("Party/HeroLyra") as Node3D
	_mia = _scene.get_node_or_null("Party/HeroMia") as Node3D
	_cam_rig = _scene.get_node_or_null("CameraRig") as Hd2dCameraRig
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager
	var title_ov: Node = get_node_or_null("/root/TitleOverlay")
	_director = title_ov.get("_prologue_director") as Node if title_ov != null else null

	# 1. Fast-forward chronicle CG straight into live_entry -> capture 3 crimson flares ascending & bursting (~2.72s after live_entry starts)
	if _story != null:
		await _wait_frames(4)
		if int(_story.get("_phase")) == 1:
			_story.call("_on_chronicle_phase_complete")

	var live_wait: float = 0.0
	while live_wait < 3.0 and _director != null and not bool(_director.get("_live_entry_running")):
		await get_tree().create_timer(0.03).timeout
		live_wait += 0.03

	# Flare 0 bursts at 1.70s, Flare 1 bursts at 2.22s, Flare 2 launches at 1.59s & bursts at 2.74s -> 2.72s captures all 3 flares & starburst explosion!
	await get_tree().create_timer(2.72).timeout
	print("[DIAG 01_prologue_flares] live_entry=", bool(_director.get("_live_entry_running")) if _director != null else false)
	await _save_shot("01_prologue_flares.png")

	# Wait for live_entry dolly -> opening dialogue -> skip into exploration
	var dl: float = 8.0
	var wt: float = 0.0
	while wt < dl and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.1).timeout
		wt += 0.1
	await get_tree().create_timer(0.25).timeout
	if _story != null:
		_story.call("_finish_all")

	var exp_wait: float = 0.0
	while exp_wait < 4.0 and _hero != null and not _hero.input_enabled:
		await get_tree().create_timer(0.08).timeout
		exp_wait += 0.08
	await _wait_frames(10)

	# 2. Stand on mid-bridge looking north (facing mountains / DistantCapital / river mist / stardust)
	if _hero != null:
		_hero.global_position = Vector3(0.4, 0.0, 0.35)
		if _lyra != null:
			_lyra.global_position = Vector3(-0.9, 0.0, 0.45)
		if _mia != null:
			_mia.global_position = Vector3(1.6, 0.0, 0.45)
		_hero.set("_trail", [])
		for ti: int in range(44):
			(_hero.get("_trail") as Array).append(_hero.global_position + Vector3(-0.08 * float(ti), 0.0, 0.05 * float(ti)))
	Input.action_press("move_up")
	await get_tree().create_timer(0.24).timeout
	Input.action_release("move_up")
	await get_tree().create_timer(0.45).timeout
	print("[DIAG 02_explore_north_vista] hero_pos=", _hero.global_position if _hero != null else Vector3.ZERO)
	await _save_shot("02_explore_north_vista.png")

	# 3. Press C to open Equipment & Character Setup overlay, hover an unequipped piece to show left-panel green/red stat diffs
	_press_key(KEY_C)
	await get_tree().create_timer(0.28).timeout
	var menu: Node = get_node_or_null("/root/PartyMenuOverlay")
	var hover_target_rect: Rect2 = Rect2()
	if menu != null:
		var list_box: VBoxContainer = menu.get("_equip_list_box") as VBoxContainer
		if list_box != null and list_box.get_child_count() > 1:
			# Pick the 2nd card (index 1, usually wpn_red_iron_blade which has ATK/HP/DEF trade-offs vs wpn_star_blade)
			var chosen: Control = list_box.get_child(1) as Control
			if chosen != null:
				hover_target_rect = chosen.get_global_rect()
				var cpos: Vector2 = hover_target_rect.get_center()
				Input.warp_mouse(cpos)
				var mm: InputEventMouseMotion = InputEventMouseMotion.new()
				mm.position = cpos
				mm.global_position = cpos
				Input.parse_input_event(mm)
				await _wait_frames(4)
				if str(menu.get("_hovered_equip_id")) == "":
					chosen.emit_signal("mouse_entered")
					await _wait_frames(3)
	print("[DIAG 03_equip_hover_diff] is_open=", menu.get("_is_open") if menu != null else false, " tab=", menu.get("_active_tab") if menu != null else "", " hovered=", menu.get("_hovered_equip_id") if menu != null else "", " rect=", hover_target_rect)
	await _save_shot("03_equip_hover_diff.png")

	# 4. Press Tab to switch to Party Overview tab
	_press_key(KEY_TAB)
	await get_tree().create_timer(0.22).timeout
	print("[DIAG 04_party_tab] is_open=", menu.get("_is_open") if menu != null else false, " tab=", menu.get("_active_tab") if menu != null else "")
	await _save_shot("04_party_tab.png")

	# 5. Press B to switch to Expedition Bag tab
	_press_key(KEY_B)
	await get_tree().create_timer(0.22).timeout
	print("[DIAG 05_bag_tab] is_open=", menu.get("_is_open") if menu != null else false, " tab=", menu.get("_active_tab") if menu != null else "")
	await _save_shot("05_bag_tab.png")

	print("VERIFY_V5_COMPLETE")
	get_tree().quit()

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
