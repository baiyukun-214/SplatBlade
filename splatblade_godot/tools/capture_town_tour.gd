extends Node

# Automated real-engine town-walk tour capturer for compact 55m Red Iron Town & Interiors (1770x818).
# Captures 6 remaining outdoor areas + 2 representative interior scenes for visual inspection.

const OUT_DIR: String = "res://previews"

var _town: Node
var _hero: Hd2dHeroController
var _lyra: Node3D
var _mia: Node3D
var _cam_rig: Hd2dCameraRig
var _mto: Node

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	GameState.flags["baldo_met"] = true
	GameState.flags["red_iron_map_unlocked"] = true
	GameState.interior_id = ""
	_mto = get_node_or_null("/root/MobileTouchOverlay")
	if _mto != null:
		_mto.set("mobile_active", true)

	await get_tree().process_frame

	var town_packed: PackedScene = load("res://scenes/world/act1_red_iron_town.tscn") as PackedScene
	_town = town_packed.instantiate()
	get_tree().root.add_child(_town)
	get_tree().current_scene = _town

	await _wait_frames(18)

	_hero = _town.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	_lyra = _town.get_node_or_null("Party/HeroLyra") as Node3D
	_mia = _town.get_node_or_null("Party/HeroMia") as Node3D
	_cam_rig = _town.get_node_or_null("CameraRig") as Hd2dCameraRig

	if _hero != null:
		_hero.input_enabled = true

	await _wait_frames(8)

	# 1. West Ore Market (Smithy, Miner Hall, Atie, West Market Stalls)
	await _walk_tour_shot(
		Vector3(-12.5, 0.0, 1.4),
		[[Vector2(-1.0, 0.0), 0.75, false]],
		"tour_01_west_market.png"
	)

	# 2. West Gatehouse & Freight Wagon Edge
	await _walk_tour_shot(
		Vector3(-21.2, 0.0, 1.4),
		[[Vector2(-1.0, 0.0), 0.65, false]],
		"tour_02_west_gate.png"
	)

	# 3. North Guild Terrace (+1.95m Overlook, Council Hall, Commander Wagner)
	await _walk_tour_shot(
		Vector3(0.0, 0.0, -4.6),
		[
			[Vector2(0.0, -1.0), 1.25, false],
			[Vector2(1.0, 0.0), 0.85, false],
		],
		"tour_03_north_terrace.png"
	)

	# 4. East Tavern & Steam Workshop Quarter (Martha, Gareth, East Stalls)
	await _walk_tour_shot(
		Vector3(12.8, 0.0, 1.4),
		[[Vector2(1.0, 0.0), 0.85, false]],
		"tour_04_east_tavern_workshop.png"
	)

	# 5. South Bank West: Starberry Garden, Old Pier & West Bridge
	await _walk_tour_shot(
		Vector3(-10.2, 0.0, 18.0),
		[[Vector2(-1.0, 0.0), 0.80, false]],
		"tour_05_south_pier_garden.png"
	)

	# 6. South Bank East: Bard Lorin, Lakeside Campfire & East Bridge
	await _walk_tour_shot(
		Vector3(5.6, 0.0, 18.0),
		[[Vector2(1.0, 0.0), 0.75, false]],
		"tour_06_south_bard_camp.png"
	)

	if _mto != null:
		_mto.set("virtual_move", Vector2.ZERO)
		_mto.set("virtual_sprint", false)

	# Unload outdoor town before loading representative interiors
	_town.queue_free()
	await _wait_frames(4)

	await _capture_interior_shot("tavern", "tour_07_interior_tavern.png")
	await _capture_interior_shot("smithy", "tour_08_interior_smithy.png")

	GameState.interior_id = ""
	print("TOWN_TOUR_CAPTURE_COMPLETE: " + ProjectSettings.globalize_path(OUT_DIR))
	get_tree().quit()

func _capture_interior_shot(room_id: String, filename: String) -> void:
	GameState.interior_id = room_id
	var packed: PackedScene = load("res://scenes/world/act1_town_interior.tscn") as PackedScene
	var room: Node = packed.instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _wait_frames(18)
	await _save_shot(filename)
	room.queue_free()
	await _wait_frames(4)

func _place_party_and_snap_camera(start_pos: Vector3, first_dir: Vector2) -> void:
	if _hero == null:
		return
	var ground_pos := Vector3(start_pos.x, RedIronTownBuilder.get_ground_y(start_pos), start_pos.z)
	_hero.global_position = ground_pos
	_hero.set("_velocity", Vector3.ZERO)

	var d3 := Vector3(first_dir.x, 0.0, first_dir.y)
	var back_dir: Vector3 = (-d3.normalized()) if d3.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)

	var new_trail: Array[Vector3] = []
	for i: int in range(44):
		var pt: Vector3 = ground_pos + back_dir * (float(i) * 0.09)
		pt.y = RedIronTownBuilder.get_ground_y(pt)
		new_trail.append(pt)
	_hero.set("_trail", new_trail)

	if _lyra != null:
		_lyra.global_position = new_trail[10]
	if _mia != null:
		_mia.global_position = new_trail[20]

	if _cam_rig != null:
		var look_h: float = float(_cam_rig.get("explore_look_height"))
		var focus_center: Vector3 = ground_pos + Vector3(0.0, look_h, 0.0)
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

func _walk_tour_shot(start_pos: Vector3, segments: Array, filename: String) -> void:
	if segments.is_empty():
		return
	var first_seg: Array = segments[0] as Array
	_place_party_and_snap_camera(start_pos, first_seg[0] as Vector2)
	await _wait_frames(3)

	for seg: Array in segments:
		var dir2: Vector2 = (seg[0] as Vector2).normalized()
		var dur: float = float(seg[1])
		var sprint: bool = bool(seg[2])
		if _mto != null:
			_mto.set("virtual_move", dir2)
			_mto.set("virtual_sprint", sprint)
		await get_tree().create_timer(dur).timeout

	await _save_shot(filename)

	if _mto != null:
		_mto.set("virtual_move", Vector2.ZERO)
		_mto.set("virtual_sprint", false)
	if _hero != null:
		print("TOUR_POS ", filename, " -> ", _hero.global_position)
	await _wait_frames(3)

func _wait_frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(abs_path)
	print("SAVED: " + abs_path)
