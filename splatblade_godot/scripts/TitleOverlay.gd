extends CanvasLayer

@export var camera_rig_path: NodePath
@export var hero_controller_path: NodePath
@export var party_root_path: NodePath
@export var story_manager_path: NodePath

@onready var title_panel: Control = $TitleRoot
@onready var explore_hud: Control = $ExploreHud
@onready var btn_new_game: Button = $TitleRoot/MenuPanel/MenuBox/BtnNewGame
@onready var btn_continue: Button = $TitleRoot/MenuPanel/MenuBox/BtnContinue
@onready var btn_quit: Button = $TitleRoot/MenuPanel/MenuBox/BtnQuit

var _camera_rig: Hd2dCameraRig
var _hero: Hd2dHeroController
var _party_root: Node3D
var _story_mgr: StoryDialogueManager
var _prologue_director: BridgePrologueDirector

func _ready() -> void:
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_hero = get_node_or_null(hero_controller_path) as Hd2dHeroController
	_party_root = get_node_or_null(party_root_path) as Node3D
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager

	# m0_border_bridge 现在已从标题页解耦，仅作为序章探索与战棋场景
	title_panel.visible = false
	explore_hud.visible = false
	if _party_root != null:
		_party_root.visible = true
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)

	# Wire commercial live-engine cold entry director (dolly + 3 crimson flares + title card + walk bark)
	_prologue_director = BridgePrologueDirector.new()
	add_child(_prologue_director)
	_prologue_director.setup(_camera_rig, _hero, _party_root, _story_mgr)

	if _story_mgr != null and GameState.pending_prologue_intro:
		_story_mgr.sequence_finished.connect(_on_prologue_finished, CONNECT_ONE_SHOT)

	if GameState.pending_prologue_intro:
		GameState.pending_prologue_intro = false
		if _story_mgr != null:
			_story_mgr.call_deferred("start_story", "res://data/story/prologue_bridge.json")
		else:
			call_deferred("_on_prologue_finished")
	else:
		if BgmManager != null:
			BgmManager.start_ambience("rain_bridge", 1.2)
		call_deferred("_on_prologue_finished")

func _start_new_expedition() -> void:
	btn_new_game.disabled = true
	btn_continue.disabled = true
	GameState.reset_new_game(true)
	GameState.mark_session_started()
	var tw := create_tween()
	tw.tween_property(title_panel, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		title_panel.visible = false
		if _party_root != null:
			_party_root.visible = true
		if _camera_rig != null:
			_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
		if _story_mgr != null:
			_story_mgr.start_story("res://data/story/prologue_bridge.json")
		else:
			_on_prologue_finished()
	)

func _continue_directly() -> void:
	btn_new_game.disabled = true
	btn_continue.disabled = true
	if GameState.has_save() and GameState.load_game():
		var target_scene: String = GameState.get_safe_resume_scene()
		if target_scene != "" and target_scene != "res://scenes/world/m0_border_bridge.tscn" and ResourceLoader.exists(target_scene):
			get_tree().change_scene_to_file(target_scene)
			return
	if _party_root != null:
		_party_root.visible = true
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	var tw := create_tween()
	tw.tween_property(title_panel, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		title_panel.visible = false
		_on_prologue_finished()
	)

func _on_prologue_finished() -> void:
	# Keep legacy ExploreHud permanently hidden — MobileTouchOverlay provides the unified gilded HUD & quest tracker
	explore_hud.visible = false
	if GameState.prologue_replay_only:
		GameState.prologue_replay_only = false
		if _hero != null:
			_hero.input_enabled = false
		SceneTransition.change_scene("res://scenes/title/title_screen.tscn", "返回标题")
		return
	if BgmManager != null:
		BgmManager.start_ambience("rain_bridge", 1.2)
	if _hero != null:
		_hero.input_enabled = true

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("capture_benchmark"):
		_capture_screenshot("manual_" + str(Time.get_ticks_msec()) + ".png")

func _capture_screenshot(filename: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "res://captures/" + filename
	img.save_png(ProjectSettings.globalize_path(path))
	print("[M0 Capture] Saved ", path)
