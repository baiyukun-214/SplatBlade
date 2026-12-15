extends "res://tools/bridge_route.gd"

## Deterministic same-camera visual comparison capture for Stage B (Items 01 & 02):
## 1) Frost Warden closeup + Frostlake Battle tactical overview
## 2) Red Iron Town street & heroes closeup + foreground clearance
## 3) Border Bridge diorama & heroes closeup

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)

func _open_scene(path: String, stem: String) -> Node:
	get_tree().change_scene_to_file(path)
	_scene = await _arrive(stem)
	if _scene == null:
		return null
	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	return _scene

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null

	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	for k: String in ["prologue_won", "town_arrived", "baldo_met", "mine_cleared", "act1_boss_cleared", "frost_arrived", "luna_met"]:
		GameState.flags[k] = true
	for id: String in GameState.party:
		GameState.party[id].recruited = true
		GameState.party[id].level = 4

	# 1. Frostlake Battle: Frost Warden 3D closeup + tactical overview
	var fb := await _open_scene("res://scenes/world/act2_frostlake_battle.tscn", "act2_frostlake_battle")
	if fb == null: return
	_story = fb.get_node("StoryDialogueManager")
	var fm = fb.get_node("FrostlakeTacticsManager")
	if not await _advance_until(func(): return fm.state == 2, "frostlake tactics ready"): return
	await _wait_frames(18)
	var warden_u: Dictionary = fm._warden
	if not _check(not warden_u.is_empty() and warden_u.has("node"), "warden present"): return
	var w_rig: Hd2dCameraRig = fm._camera_rig
	var wpos: Vector3 = (warden_u.node as Node3D).global_position + Vector3.UP * 1.22
	await _shot("01_frostlake_tactics.png")
	if fm.has_method("_fold_tactics"):
		fm._fold_tactics()
	w_rig.start_cinematic_override(wpos + Vector3(1.95, 0.72, 2.75), wpos)
	await _wait_frames(16)
	await _shot("02_warden_closeup.png")
	w_rig.end_cinematic_override(true)

	# 2. Red Iron Town: Main plaza + heroes closeup
	var town := await _open_scene("res://scenes/world/act1_red_iron_town.tscn", "act1_red_iron_town")
	if town == null: return
	await _wait_frames(20)
	_hero.travel_to_landmark(Vector3(0.0, 0.0, 2.2))
	await _wait_frames(18)
	await _shot("03_town_plaza.png")
	var t_rig := town.get_node("CameraRig") as Hd2dCameraRig
	t_rig.start_cinematic_override(Vector3(-1.4, 2.35, 7.8), Vector3(0.0, 0.95, 2.0))
	await _wait_frames(14)
	await _shot("04_town_heroes_close.png")
	t_rig.end_cinematic_override(true)

	# 3. Border Bridge: Bridge diorama & foreground lighting
	GameState.flags.prologue_won = false
	GameState.flags.prologue_guard_examined = true
	var bridge := await _open_scene("res://scenes/world/m0_border_bridge.tscn", "m0_border_bridge")
	if bridge == null: return
	await _wait_frames(22)
	var b_rig := bridge.get_node("CameraRig") as Hd2dCameraRig
	b_rig.start_cinematic_override(Vector3(2.5, 4.1, 10.6), Vector3(-1.5, 0.9, 0.0))
	await _wait_frames(16)
	await _shot("05_bridge_diorama.png")
	b_rig.end_cinematic_override(true)

	print("VISUAL_B_DONE checks=", checks, " failures=", _failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
