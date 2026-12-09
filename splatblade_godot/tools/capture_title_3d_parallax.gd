extends SceneTree
# 抓取 3D 视差左右极限视角防穿帮对比图
const OUT_DIR := "/Users/baiyk/.gemini/antigravity/brain/49b13b8a-d40b-4222-a366-57c1c07ffbea/scratch"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/title/title_screen.tscn") as PackedScene
	if packed == null:
		quit(1)
		return
	var scene := packed.instantiate() as Control
	if scene == null:
		quit(1)
		return
	root.add_child(scene)

	await _wait_frames(65)
	var fx: Node = scene.call("get_fx_layer") as Node
	if fx != null:
		fx.call("force_showcase_state", 0.85, 0.85, true)

	scene.call("set_test_parallax", Vector2(-0.85, 0.0))
	await _wait_frames(3)
	_save_frame("title_3d_left.png")

	scene.call("set_test_parallax", Vector2(0.85, 0.0))
	await _wait_frames(3)
	_save_frame("title_3d_right.png")

	quit(0)

func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame

func _save_frame(filename: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	print("[3D Parallax Verify] -> ", filename)
