extends SceneTree
# Automated M0 Visual Benchmark Capture Script for Antigravity / AI QA
# Usage: godot --path splatblade_godot --script res://tools/visual_capture.gd

func _initialize() -> void:
	call_deferred("_run_capture")

func _run_capture() -> void:
	# 1. Title Screen View (from standalone title_screen.tscn)
	var title_packed := load("res://scenes/title/title_screen.tscn") as PackedScene
	var title_scene := title_packed.instantiate()
	root.add_child(title_scene)
	await _wait_frames(35)
	_save_frame("m0_01_title_panorama.png")
	title_scene.queue_free()
	await _wait_frames(3)

	var packed := load("res://scenes/world/m0_border_bridge.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)

	var cam_rig := scene.get_node_or_null("CameraRig") as Hd2dCameraRig
	var title_ui := scene.get_node_or_null("TitleOverlay")

	# 2. Explore View (hide title overlay, push camera in)
	if title_ui != null:
		title_ui.get_node("TitleRoot").visible = false
		title_ui.get_node("ExploreHud").visible = true
	if cam_rig != null:
		cam_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	await _wait_frames(45)
	_save_frame("m0_02_explore_bridge.png")

	# 3. Tactics Overhead View
	if cam_rig != null:
		cam_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)
	await _wait_frames(45)
	_save_frame("m0_03_tactics_view.png")

	print("[M0 Visual Capture] Completed 3 benchmark screenshots in res://captures/")
	quit()

func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame

func _save_frame(filename: String) -> void:
	var img := root.get_texture().get_image()
	var out_path := ProjectSettings.globalize_path("res://captures/" + filename)
	img.save_png(out_path)
	print("[M0 Visual Capture] -> ", out_path)
