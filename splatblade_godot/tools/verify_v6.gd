extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_v6"

var _scene: Node
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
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

	await _wait_frames(8)

	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_lyra = _scene.get_node_or_null("Party/HeroLyra") as Node3D
	_mia = _scene.get_node_or_null("Party/HeroMia") as Node3D
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager

	# Locate BridgePrologueDirector cleanly inside tree
	var director: Node = _find_prologue_director()

	# 1. Fast-forward chronicle CG straight into live_entry -> wait until 3 crimson flares are ascending/bursting
	if _story != null:
		await _wait_frames(4)
		if int(_story.get("_phase")) == 1:
			_story.call("_on_chronicle_phase_complete")

	var wait_live: float = 0.0
	while wait_live < 3.0 and director != null and not bool(director.get("_live_entry_running")):
		await get_tree().create_timer(0.03).timeout
		wait_live += 0.03

	# Flare 0 bursts at 1.70s, Flare 1 at 2.22s, Flare 2 launches at 1.59s & bursts at 2.74s -> 2.76s shows bursts + trails + DistantCapital sky
	var flare_delay: float = 2.76 if (director != null and bool(director.get("_live_entry_running"))) else 3.36
	await get_tree().create_timer(flare_delay).timeout
	print("[DIAG 01_prologue_flares] director=", director != null, " live_entry=", bool(director.get("_live_entry_running")) if director != null else false)
	await _save_shot("01_prologue_flares.png")

	# Wait for live_entry -> arrival dialogue -> finish into free bridge exploration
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

	# 2. Free exploration view on mid-bridge showing twilight river flow & lamp reflections
	if _hero != null:
		_hero.global_position = Vector3(0.6, 0.0, 0.25)
		if _lyra != null:
			_lyra.global_position = Vector3(1.8, 0.0, -0.15)
		if _mia != null:
			_mia.global_position = Vector3(2.9, 0.0, 0.25)
		_hero.set("_trail", [])
		for ti: int in range(44):
			(_hero.get("_trail") as Array).append(_hero.global_position + Vector3(float(ti) * 0.135, 0.0, 0.0))
	Input.action_press("move_left")
	await get_tree().create_timer(0.26).timeout
	Input.action_release("move_left")
	await get_tree().create_timer(0.45).timeout
	print("[DIAG 02_explore_bridge] hero_pos=", _hero.global_position if _hero != null else Vector3.ZERO)
	await _save_shot("02_explore_bridge.png")

	# 3. Press C -> open Equipment Setup, hover 2nd weapon card in Container/HBoxContainer _equip_list_box
	_press_key(KEY_C)
	await get_tree().create_timer(0.32).timeout
	var menu: Node = get_node_or_null("/root/PartyMenuOverlay")
	var hover_rect: Rect2 = Rect2()
	if menu != null:
		var list_box: Container = menu.get("_equip_list_box") as Container
		if list_box != null and list_box.get_child_count() > 1:
			var chosen: Control = list_box.get_child(1) as Control
			if chosen != null:
				hover_rect = chosen.get_global_rect()
				var cpos: Vector2 = hover_rect.get_center()
				Input.warp_mouse(cpos)
				var mm: InputEventMouseMotion = InputEventMouseMotion.new()
				mm.position = cpos
				mm.global_position = cpos
				Input.parse_input_event(mm)
				await _wait_frames(5)
				if str(menu.get("_hovered_equip_id")) == "":
					chosen.emit_signal("mouse_entered")
					await _wait_frames(3)
	print("[DIAG 03_equip_hover_diff] is_open=", menu.get("_is_open") if menu != null else false, " tab=", menu.get("_active_tab") if menu != null else "", " hovered=", menu.get("_hovered_equip_id") if menu != null else "", " rect=", hover_rect)
	await _save_shot("03_equip_hover_diff.png")

	# 4. Press Tab -> Party Overview
	_press_key(KEY_TAB)
	await get_tree().create_timer(0.24).timeout
	print("[DIAG 04_party_tab] is_open=", menu.get("_is_open") if menu != null else false, " tab=", menu.get("_active_tab") if menu != null else "")
	await _save_shot("04_party_tab.png")

	# 5. Press B -> Expedition Bag
	_press_key(KEY_B)
	await get_tree().create_timer(0.24).timeout
	print("[DIAG 05_bag_tab] is_open=", menu.get("_is_open") if menu != null else false, " tab=", menu.get("_active_tab") if menu != null else "")
	await _save_shot("05_bag_tab.png")

	print("VERIFY_V6_COMPLETE")
	get_tree().quit()

func _find_prologue_director() -> Node:
	var direct: Node = _scene.get_node_or_null("BridgePrologueDirector")
	if direct != null:
		return direct
	for child: Node in get_tree().root.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("BridgePrologueDirector.gd"):
			return child
		var pd: Variant = child.get("_prologue_director")
		if pd is Node and pd != null:
			return pd as Node
	return null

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
