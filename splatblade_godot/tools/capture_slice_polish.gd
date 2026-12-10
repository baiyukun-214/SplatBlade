extends Node

const OUT_DIR: String = "res://previews/slice_polish"

var _scene: Node
var _hero: Hd2dHeroController
var _cam_rig: Hd2dCameraRig
var _tactics: BridgeTacticsManager
var _story: StoryDialogueManager

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await _capture_title()
	await _capture_bridge()
	print("SLICE_POLISH_CAPTURE_COMPLETE")
	get_tree().quit()

func _capture_title() -> void:
	var packed: PackedScene = load("res://scenes/title/title_screen.tscn") as PackedScene
	var title: Node = packed.instantiate()
	get_tree().root.add_child.call_deferred(title)
	await _wait_frames(8)
	await _wait_frames(90)
	await _save_shot("01_title.png")
	title.queue_free()
	await _wait_frames(6)

func _capture_bridge() -> void:
	GameState.reset_new_game(false)
	GameState.pending_prologue_intro = false
	var packed: PackedScene = load("res://scenes/world/m0_border_bridge.tscn") as PackedScene
	_scene = packed.instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	await _wait_frames(20)

	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	var lyra: Node3D = _scene.get_node_or_null("Party/HeroLyra") as Node3D
	var mia: Node3D = _scene.get_node_or_null("Party/HeroMia") as Node3D
	_cam_rig = _scene.get_node_or_null("CameraRig") as Hd2dCameraRig
	_tactics = _scene.get_node_or_null("BridgeTacticsManager") as BridgeTacticsManager
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager

	if _hero != null:
		_hero.global_position = Vector3(1.2, 0.0, 0.25)
		_hero.input_enabled = true
	if lyra != null:
		lyra.global_position = Vector3(2.4, 0.0, -0.20)
	if mia != null:
		mia.global_position = Vector3(3.5, 0.0, 0.28)
	if _cam_rig != null and _hero != null:
		_snap_explore_cam(_hero.global_position)
	await _wait_frames(24)
	await _save_shot("02_bridge_explore.png")

	# Force dialogue portraits on bridge
	if _story != null and FileAccess.file_exists("res://data/story/prologue_ambush.json"):
		_story.start_story("res://data/story/prologue_ambush.json")
		await _wait_frames(6)
		var chron: Array = _story.get("_chronicle_lines") as Array
		var dlgs: Array = _story.get("_dialogue_lines") as Array
		if dlgs.size() > 0:
			_story.set("_phase", 2)
			_story.set("_index", 0)
			_story.set("_chronicle_root", _story.get("_chronicle_root"))
			var croot: Control = _story.get("_chronicle_root") as Control
			var droot: Control = _story.get("_dialogue_root") as Control
			if croot != null:
				croot.visible = false
			if droot != null:
				droot.visible = true
				droot.modulate.a = 1.0
			_story.call("_show_dialogue_line")
			_story.set("_typing", false)
			var body: Label = _story.get("_body_label") as Label
			if body != null:
				body.visible_characters = -1
		elif chron.size() > 0:
			_story.set("_typing", false)
			var lbl: Label = _story.call("_active_chronicle_label") as Label
			if lbl != null:
				lbl.visible_characters = -1
		await _wait_frames(14)
		await _save_shot("03_bridge_dialogue.png")
		_story.call("_finish_all")
		await _wait_frames(10)

	if _tactics != null:
		_tactics.call("start_bridge_ambush")
	await _wait_frames(8)
	if _story != null:
		_story.call("_finish_all")
	await get_tree().create_timer(2.1).timeout
	if _cam_rig != null:
		_cam_rig.set("_target_zoom_scale", 1.0)
		_cam_rig.set("_zoom_scale", 1.0)
		_cam_rig.set_tactics_focus(Vector3(-0.8, 0.0, 0.0))
	await get_tree().create_timer(0.55).timeout
	await _save_shot("04_bridge_battle_command.png")

	if _tactics != null:
		_tactics.call("_on_cmd_move")
	await _wait_frames(12)
	await _save_shot("05_bridge_battle_move_range.png")

	var kain_unit: Dictionary = {}
	if _tactics != null:
		for u_d in (_tactics.get("_units") as Array):
			if str(u_d["id"]) == "kain":
				kain_unit = u_d
				break
	if not kain_unit.is_empty():
		_tactics.call("_play_ultimate_cutin", kain_unit)
		await get_tree().create_timer(0.45).timeout
		await _save_shot("06_kain_cutin.png")
		await get_tree().create_timer(0.9).timeout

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
	for i in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(abs_path)
	print("SAVED: " + abs_path)
