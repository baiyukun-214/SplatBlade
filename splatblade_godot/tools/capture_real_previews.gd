extends Node

# Automated real-engine iPhone-aspect (1770x818) preview capturer for SplatBlade.
# Run via:
# /opt/homebrew/bin/godot --path "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/splatblade_godot" --resolution 1770x818 res://tools/capture_real_previews.tscn

const OUT_DIR: String = "res://previews"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Force mobile touch HUD active & map unlocked so every HUD element is visible
	GameState.flags["baldo_met"] = true
	GameState.flags["red_iron_map_unlocked"] = true
	var mto: Node = get_node_or_null("/root/MobileTouchOverlay")
	if mto != null:
		mto.set("mobile_active", true)

	# Wait one frame so SceneTree root finishes setting up children before add_child()
	await get_tree().process_frame

	# Load real Red Iron Town scene
	var town_packed: PackedScene = load("res://scenes/world/act1_red_iron_town.tscn") as PackedScene
	var town: Node = town_packed.instantiate()
	get_tree().root.add_child(town)
	get_tree().current_scene = town

	await _wait_frames(18)

	# Enable hero input so exploration HUD displays
	var hero: Node = town.get_node_or_null("Party/HeroAsh")
	if hero != null:
		hero.set("input_enabled", true)

	await _wait_frames(12)
	await _save_shot("01_town_hud.png")

	# Open Full Illustrated Map
	var minimap: Node = town.find_child("*TownMinimapOverlay*", true, false)
	if minimap == null:
		for c: Node in town.get_children():
			for sc: Node in c.get_children():
				if sc is TownMinimapOverlay:
					minimap = sc
					break
	if minimap != null and minimap.has_method("toggle_full_map"):
		minimap.call("toggle_full_map")
		await get_tree().create_timer(0.40).timeout
		await _wait_frames(4)
		await _save_shot("02_full_map.png")
		minimap.call("toggle_full_map")
		await get_tree().create_timer(0.30).timeout

	# Open Key Item Acquisition Modal
	if minimap != null:
		var tut: Control = minimap.get("_tutorial_root") as Control
		if tut != null:
			tut.visible = true
			tut.modulate.a = 1.0
			await _wait_frames(4)
			await _save_shot("03_item_popup.png")
			tut.visible = false

	# Open Party, Equipment & Backpack Menus
	var pm: Node = get_node_or_null("/root/PartyMenuOverlay")
	if pm != null and pm.has_method("open_tab"):
		pm.call("open_tab", "bag")
		await _wait_frames(6)
		await _save_shot("04_backpack_menu.png")
		pm.call("open_tab", "party")
		await _wait_frames(6)
		await _save_shot("05_party_forge_menu.png")
		pm.call("open_tab", "equip")
		await _wait_frames(6)
		await _save_shot("06_equipment_menu.png")
		pm.call("toggle_menu")
		await _wait_frames(4)

	# Shot 7: Central Concentric Plaza Front Panorama (low-pitch Octopath framing with sky & distant skyline)
	var cam_rig: Node = town.get_node_or_null("CameraRig")
	if hero != null:
		var p_plaza := Vector3(0.0, 0.0, 2.6)
		hero.set("global_position", p_plaza)
		var lyra: Node3D = town.get_node_or_null("Party/HeroLyra") as Node3D
		var mia: Node3D = town.get_node_or_null("Party/HeroMia") as Node3D
		if lyra != null:
			lyra.global_position = Vector3(-1.1, 0.0, 2.8)
		if mia != null:
			mia.global_position = Vector3(1.1, 0.0, 2.9)
		if cam_rig != null:
			_snap_cam_to(cam_rig, p_plaza, 12.4, 11.0, 2.55)
		await _wait_frames(6)
		await _save_shot("07_plaza_panorama.png")

		# Shot 8: South Canal & Arched Timber Bridge Vista (transparent water, wet masonry, clear sky corridor)
		var p_canal := Vector3(0.0, 0.46, 12.6)
		hero.set("global_position", p_canal)
		if lyra != null:
			lyra.global_position = Vector3(-0.9, 0.34, 11.4)
		if mia != null:
			mia.global_position = Vector3(0.9, 0.22, 10.6)
		if cam_rig != null:
			_snap_cam_to(cam_rig, Vector3(0.0, 0.15, 12.4), 12.4, 14.5, 1.85)
		await _wait_frames(6)
		await _save_shot("08_south_canal_bridge.png")

	print("PREVIEW_CAPTURE_COMPLETE: " + ProjectSettings.globalize_path(OUT_DIR))
	get_tree().quit()

func _snap_cam_to(cam_rig: Node, anchor: Vector3, dist: float, pitch_deg: float, look_h: float) -> void:
	var focus_center: Vector3 = anchor + Vector3(0.0, look_h, 0.0)
	var pitch_rad: float = deg_to_rad(pitch_deg)
	var horiz: float = cos(pitch_rad) * dist
	var vert: float = sin(pitch_rad) * dist
	cam_rig.set("explore_distance", dist)
	cam_rig.set("explore_pitch_deg", pitch_deg)
	cam_rig.set("explore_look_height", look_h)
	cam_rig.set("_target_yaw_deg", 0.0)
	cam_rig.set("_yaw_deg", 0.0)
	cam_rig.set("_target_zoom_scale", 1.0)
	cam_rig.set("_zoom_scale", 1.0)
	cam_rig.set("_current_look", focus_center)
	cam_rig.set("_current_pos", focus_center + Vector3(0.0, vert, horiz))
	cam_rig.call("_apply_transform")

func _wait_frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(abs_path)
	print("SAVED: " + abs_path)
