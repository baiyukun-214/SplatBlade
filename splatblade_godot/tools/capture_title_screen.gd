extends SceneTree
# 自动化验证《碎星远征》新版动态标题页：抓取 3 张 1080p 实机截图到 scratch/ 目录
# Usage: godot --path splatblade_godot --script res://tools/capture_title_screen.gd

const OUT_DIR := "/Users/baiyk/.gemini/antigravity/brain/49b13b8a-d40b-4222-a366-57c1c07ffbea/scratch"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/title/title_screen.tscn") as PackedScene
	if packed == null:
		push_error("Failed to load res://scenes/title/title_screen.tscn")
		quit(1)
		return

	var scene := packed.instantiate() as Control
	if scene == null:
		push_error("Failed to instantiate title_screen.tscn")
		quit(1)
		return
	root.add_child(scene)

	# 1. 常规静止入场完成图（等 75 帧约 1.25s 让开场黑幕淡出、Logo 与 M1 菜单全部就位）
	await _wait_frames(75)
	_save_frame("title_verify_01_idle.png")

	var fx: Node = scene.call("get_fx_layer") as Node
	if fx != null:
		# 2. 古龙喷射星蓝龙焰 + 火星瞬间
		fx.call("force_showcase_state", 1.0, 0.25, false)
		await _wait_frames(4)
		_save_frame("title_verify_02_dragon_flame.png")

		# 3. 恶魔六翼聚能 + 绯红蚀眼 + 紫红闪电 + 风雨交织瞬间
		fx.call("force_showcase_state", 0.15, 1.0, true)
		await _wait_frames(4)
		_save_frame("title_verify_03_demon_storm.png")

	print("[Title Verify] Saved 3 screenshots to ", OUT_DIR)
	quit(0)

func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame

func _save_frame(filename: String) -> void:
	var img := root.get_texture().get_image()
	var out_path := OUT_DIR + "/" + filename
	img.save_png(out_path)
	print("[Title Verify] -> ", out_path)
