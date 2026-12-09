extends Node

const OUT_DIR: String = "res://previews"

var _town: Node
var _ctrl: TownNpcController
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
var _cam_rig: Hd2dCameraRig

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Reset flags so main quest & side quests/chests display all vivid RPG badges & beacons
	GameState.flags["baldo_met"] = true
	GameState.flags["red_iron_map_unlocked"] = true
	GameState.flags.erase("chest_nw")
	GameState.flags.erase("chest_garden")
	GameState.interior_id = ""
	if GameState.quests.has("sq_valve"):
		GameState.set_quest_status("sq_valve", "available")
	if GameState.quests.has("sq_berry"):
		GameState.set_quest_status("sq_berry", "available")
	if GameState.quests.has("sq_spy"):
		GameState.set_quest_status("sq_spy", "available")

	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/world/act1_red_iron_town.tscn") as PackedScene
	_town = packed.instantiate()
	get_tree().root.add_child(_town)
	get_tree().current_scene = _town

	await _wait_frames(18)

	_hero = _town.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_lyra = _town.get_node_or_null("Party/HeroLyra") as Node3D
	_mia = _town.get_node_or_null("Party/HeroMia") as Node3D
	_cam_rig = _town.get_node_or_null("CameraRig") as Hd2dCameraRig
	_ctrl = _town.get_node_or_null("TownNpcController") as TownNpcController
	if _hero != null:
		_hero.input_enabled = true

	# Show Baldo with bold '！' main quest emblem (unset baldo_met after arrival sequence skipped)
	GameState.flags["baldo_met"] = false
	if _ctrl != null:
		_ctrl.call("_refresh_quest_markers_and_hud")

	# 1. Central Plaza: Baldo main-quest diamond emblem, crisp nameplate & Bounty Board '⚔' emblem
	_snap_party(Vector3(1.1, 0.0, 0.6), Vector3(-1.0, 0.0, 0.0))
	await _wait_frames(14)
	await _save_shot("rpg_01_central_plaza_badges.png")

	# 2. West Crate Brass Valve Beacon (vertical beam + stardust + floating '◈' + wood crate pedestal)
	_snap_party(Vector3(-21.2, 0.0, 2.2), Vector3(-1.0, 0.0, 0.0))
	await _wait_frames(14)
	await _save_shot("rpg_02_west_valve_beacon.png")

	# Bonus 2B: South Starberry Garden Beacon (preserving pixel-art bush + teal beam + '◈' + stardust)
	_snap_party(Vector3(-14.6, 0.0, 18.2), Vector3(-1.0, 0.0, 0.0))
	await _wait_frames(14)
	await _save_shot("rpg_02b_south_berry_beacon.png")

	# 3. Chest Opening Animation + Golden Burst + Obsidian-Gold Reward Card (chest_nw in dim west alley)
	_snap_party(Vector3(-24.3, 0.0, -2.0), Vector3(-0.6, 0.0, -0.8))
	await _wait_frames(10)
	if _ctrl != null:
		var chests_arr: Array = _ctrl.get("_chests") as Array
		for ch_d: Dictionary in chests_arr:
			if str(ch_d["id"]) == "chest_nw":
				_ctrl.call("_open_chest", ch_d)
				break
	# Capture ~0.62s into chest animation: lid open at -108°, sparks & orb glowing, reward card visible!
	await get_tree().create_timer(0.64).timeout
	await _save_shot("rpg_03_chest_open_reward.png")

	# Wait for chest animation to cleanly finish before switching scene
	await get_tree().create_timer(1.15).timeout
	_town.queue_free()
	await _wait_frames(6)

	# 4. Interior (Smithy): soft glow, floating diamond quest/craft beacons, warm stardust, 22pt bottom prompt
	GameState.interior_id = "smithy"
	var int_packed: PackedScene = load("res://scenes/world/act1_town_interior.tscn") as PackedScene
	var room: Node = int_packed.instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _wait_frames(16)
	var ih: Hd2dHeroController = room.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	var il: Node3D = room.get_node_or_null("Party/HeroLyra") as Node3D
	var im: Node3D = room.get_node_or_null("Party/HeroMia") as Node3D
	var irig: Hd2dCameraRig = room.get_node_or_null("CameraRig") as Hd2dCameraRig
	if ih != null:
		ih.global_position = Vector3(0.4, 0.0, -0.4)
	if il != null:
		il.global_position = Vector3(1.5, 0.0, 0.1)
	if im != null:
		im.global_position = Vector3(-0.7, 0.0, 0.1)
	if irig != null and ih != null:
		_snap_camera(irig, ih.global_position)
	await _wait_frames(12)
	await _save_shot("rpg_04_interior_smithy_beacons.png")

	GameState.interior_id = ""
	print("RPG_GUIDANCE_VERIFY_COMPLETE")
	get_tree().quit()

func _snap_party(pos: Vector3, dir3: Vector3) -> void:
	if _hero == null:
		return
	var gpos: Vector3 = Vector3(pos.x, RedIronTownBuilder.get_ground_y(pos), pos.z)
	_hero.global_position = gpos
	var back_dir: Vector3 = (-dir3.normalized()) if dir3.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
	var new_trail: Array[Vector3] = []
	for i: int in range(44):
		var pt: Vector3 = gpos + back_dir * (float(i) * 0.09)
		pt.y = RedIronTownBuilder.get_ground_y(pt)
		new_trail.append(pt)
	_hero.set("_trail", new_trail)
	if _lyra != null:
		_lyra.global_position = new_trail[10]
	if _mia != null:
		_mia.global_position = new_trail[20]
	if _cam_rig != null:
		_snap_camera(_cam_rig, gpos)

func _snap_camera(rig: Hd2dCameraRig, gpos: Vector3) -> void:
	var look_h: float = float(rig.get("explore_look_height"))
	var focus_center: Vector3 = gpos + Vector3(0.0, look_h, 0.0)
	var dist: float = rig.explore_distance
	var pitch_rad: float = deg_to_rad(rig.explore_pitch_deg)
	var horiz: float = cos(pitch_rad) * dist
	var vert: float = sin(pitch_rad) * dist
	rig.set("_target_yaw_deg", 0.0)
	rig.set("_yaw_deg", 0.0)
	rig.set("_target_zoom_scale", 1.0)
	rig.set("_zoom_scale", 1.0)
	rig.set("_current_look", focus_center)
	rig.set("_current_pos", focus_center + Vector3(0.0, vert, horiz))
	rig.call("_apply_transform")

func _wait_frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(abs_path)
	print("SAVED: " + abs_path)
