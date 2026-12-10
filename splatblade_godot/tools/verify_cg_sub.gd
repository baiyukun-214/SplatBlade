extends Node

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_cg_v7"

var _scene: Node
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
	_story = _scene.get_node_or_null("StoryDialogueManager") as StoryDialogueManager
	var director: Node = _find_prologue_director()

	# Wait for chronicle phase 1 to begin
	await get_tree().create_timer(0.6).timeout

	# 1. Advance from cold_open (idx=0) to continent_vista (idx=1) and trigger first timed subtitle
	_jump_chronicle_beat(1)
	await get_tree().create_timer(1.4).timeout
	await _save_shot("01_cg_continent_sub.png")

	# 2. Advance to altar_breakout (idx=5) and trigger second subtitle
	_jump_chronicle_beat(5)
	await get_tree().create_timer(1.1).timeout
	_story.call("_show_cinema_sub_phrase", "剑士艾什与学者莱拉夜闯祭坛，斩断锁链，带她杀出重围！")
	await get_tree().create_timer(0.75).timeout
	await _save_shot("02_cg_breakout_sub.png")

	# 3. Advance to escape_alley (idx=6)
	_jump_chronicle_beat(6)
	await get_tree().create_timer(1.0).timeout
	_story.call("_show_cinema_sub_phrase", "三人隐在残垣下稍作喘息——前方迷雾尽头，正是南境唯一的出路：边境石桥。")
	await get_tree().create_timer(0.75).timeout
	await _save_shot("03_cg_escape_alley_sub.png")

	# 4. Complete chronicle -> live_entry -> wait until reply bark & title card window, then arrival dialogue
	_story.call("_on_chronicle_phase_complete")
	var wait_live: float = 0.0
	while wait_live < 3.0 and director != null and not bool(director.get("_live_entry_running")):
		await get_tree().create_timer(0.05).timeout
		wait_live += 0.05
	await get_tree().create_timer(5.1).timeout
	await _save_shot("04_live_entry_bark.png")

	# Wait for arrival dialogue (phase 2)
	var dl_wait: float = 0.0
	while dl_wait < 6.5 and _story != null and int(_story.get("_phase")) != 2:
		await get_tree().create_timer(0.1).timeout
		dl_wait += 0.1
	await get_tree().create_timer(1.2).timeout
	await _save_shot("05_bridge_arrival_dialogue.png")

	# 5. Start prologue_aftermath and jump straight into epilogue_chronicle[0] (legacy frameless check on cg_prologue_rescue)
	_story.call("start_story", "res://data/story/prologue_aftermath.json")
	await get_tree().create_timer(0.35).timeout
	_story.call("_begin_epilogue_chronicle")
	await get_tree().create_timer(3.2).timeout
	var sub_lbl: Label = _story.get("_cg_sub_lbl") as Label
	if sub_lbl != null:
		sub_lbl.visible_characters = -1
	await _save_shot("06_aftermath_rescue_frameless_sub.png")

	print("VERIFY_CG_SUB_DONE")
	get_tree().quit()

func _jump_chronicle_beat(target_idx: int) -> void:
	if _story == null:
		return
	_story.set("_index", target_idx)
	_story.call("_show_chronicle_line")

func _find_prologue_director() -> Node:
	for child: Node in _scene.get_children():
		if child.name.contains("TitleOverlay"):
			return child.get("_prologue_director") as Node
		for gc: Node in child.get_children():
			if gc is BridgePrologueDirector:
				return gc
	return null

func _wait_frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame

func _save_shot(filename: String) -> void:
	await _wait_frames(3)
	var img: Image = get_viewport().get_texture().get_image()
	var full_path: String = OUT_DIR + "/" + filename
	img.save_png(full_path)
	print("[CG_VERIFY] Saved ", full_path)
