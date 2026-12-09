extends Node

const OUT_DIR: String = "res://previews"

var _scene: Node
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
var _cam_rig: Hd2dCameraRig
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	GameState.reset_new_game(false)
	GameState.pending_prologue_intro = false

	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/world/m0_border_bridge.tscn") as PackedScene
	_scene = packed.instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene

	await _wait_frames(18)

	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_lyra = _scene.get_node_or_null("Party/HeroLyra") as Node3D
	_mia = _scene.get_node_or_null("Party/HeroMia") as Node3D
	_cam_rig = _scene.get_node_or_null("CameraRig") as Hd2dCameraRig
	_tactics = _scene.get_node_or_null("BridgeTacticsManager") as BridgeTacticsManager
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager

	# 1. Explore Overview Shot on Border Bridge
	if _hero != null:
		_hero.global_position = Vector3(1.2, 0.0, 0.25)
		_hero.input_enabled = true
	if _lyra != null:
		_lyra.global_position = Vector3(2.4, 0.0, -0.20)
	if _mia != null:
		_mia.global_position = Vector3(3.5, 0.0, 0.28)
	if _cam_rig != null and _hero != null:
		_snap_explore_cam(_hero.global_position)
	await _wait_frames(18)
	await _save_shot("bridge_01_explore_rework.png")

	# 2. Start Bridge Ambush with 6 Royal Elite Enemies + Boss Kain
	if _tactics != null:
		_tactics.call("start_bridge_ambush")
	await _wait_frames(10)
	if _story != null:
		_story.call("_finish_all")
	# Wait for start banner (1.4s) + camera settle to Tactics mode
	await get_tree().create_timer(2.0).timeout
	if _cam_rig != null:
		_cam_rig.set("_target_zoom_scale", 1.0)
		_cam_rig.set("_zoom_scale", 1.0)
		_cam_rig.set_tactics_focus(Vector3(-0.8, 0.0, 0.0))
	await get_tree().create_timer(0.65).timeout
	await _save_shot("bridge_02_tactics_6enemies_kain.png")

	# 3. Kain Ultimate Cut-In & Starhunter Judgment Suppression (Round 3 forced trigger simulation)
	var kain_unit: Dictionary = {}
	if _tactics != null:
		var units_arr: Array = _tactics.get("_units") as Array
		for u_d: Dictionary in units_arr:
			if str(u_d["id"]) == "kain":
				kain_unit = u_d
				break
	if not kain_unit.is_empty():
		_tactics.set("_round_num", 3)
		_tactics.set("_kain_forced_ult_done", true)
		_tactics.call("_execute_kain_ultimate", kain_unit, true)
		# Capture full-screen Cut-In band at peak opacity (~0.45s)
		await get_tree().create_timer(0.46).timeout
		await _save_shot("bridge_03a_kain_cutin.png")
		# Capture crimson cleave + shake + damage impact (~1.38s from call start -> +0.92s)
		await get_tree().create_timer(0.95).timeout
		await _save_shot("bridge_03b_kain_judgment_impact.png")
		# Finish Kain ultimate & trigger _check_battle_end()
		await get_tree().create_timer(0.75).timeout
		_tactics.call("_start_next_turn")

	# 4. Wait for defeat flash + prologue_aftermath.json to begin -> advance to Rescue CG & Breakout Evac
	await get_tree().create_timer(2.4).timeout
	if _story != null:
		# Advance dialogue lines rapidly into epilogue_chronicle (_phase == 3)
		for _step: int in range(12):
			if int(_story.get("_phase")) == 3:
				break
			_story.set("_typing", false)
			_story.set("_index", int(_story.get("_index")) + 1)
			var dlgs: Array = _story.get("_dialogue_lines") as Array
			if int(_story.get("_index")) < dlgs.size():
				_story.call("_show_dialogue_line")
			else:
				_story.call("_begin_epilogue_chronicle")
				break
			await _wait_frames(3)
		await get_tree().create_timer(0.85).timeout
		# Reveal full text on cg_prologue_rescue frame
		_story.set("_typing", false)
		var lbl_a: Label = _story.call("_active_chronicle_label") as Label
		if lbl_a != null:
			lbl_a.visible_characters = -1
		await _wait_frames(8)
		await _save_shot("bridge_04a_rescue_cg.png")

		# Jump to frame index 2: cg_prologue_breakout (Mia & Lyra carrying Ash out toward Red Iron Town)
		_story.set("_index", 2)
		_story.call("_show_chronicle_line")
		await get_tree().create_timer(0.85).timeout
		_story.set("_typing", false)
		var lbl_b: Label = _story.call("_active_chronicle_label") as Label
		if lbl_b != null:
			lbl_b.visible_characters = -1
		await _wait_frames(8)
		await _save_shot("bridge_04b_breakout_evac.png")

	print("BRIDGE_REWORK_VERIFY_COMPLETE")
	get_tree().quit()

func _snap_explore_cam(gpos: Vector3) -> void:
	var look_h: float = float(_cam_rig.get("explore_look_height"))
	var focus_center: Vector3 = gpos + Vector3(0.0, look_h, 0.0)
	var dist: float = _cam_rig.explore_distance
	var pitch_rad: float = deg_to_rad(_cam_rig.explore_pitch_deg)
	var horiz: float = cos(pitch_rad) * dist
	var vert: float = sin(pitch_rad) * dist
	_cam_rig.set("_target_yaw_deg", 0.0)
	_cam_rig.set("_yaw_deg", 0.0)
	_cam_rig.set("_target_zoom_scale", 1.0)
	_cam_rig.set("_zoom_scale", 1.0)
	_cam_rig.set("_current_look", focus_center)
	_cam_rig.set("_current_pos", focus_center + Vector3(0.0, vert, horiz))
	_cam_rig.call("_apply_transform")

func _wait_frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(abs_path)
	print("SAVED: " + abs_path)
