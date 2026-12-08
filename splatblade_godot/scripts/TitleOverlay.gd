extends CanvasLayer

@export var camera_rig_path: NodePath
@export var hero_controller_path: NodePath

@onready var title_panel: Control = $TitleRoot
@onready var explore_hud: Control = $ExploreHud
@onready var btn_new_game: Button = $TitleRoot/MenuPanel/MenuBox/BtnNewGame
@onready var btn_continue: Button = $TitleRoot/MenuPanel/MenuBox/BtnContinue
@onready var btn_quit: Button = $TitleRoot/MenuPanel/MenuBox/BtnQuit

var _camera_rig: Hd2dCameraRig
var _hero: Hd2dHeroController

func _ready() -> void:
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_hero = get_node_or_null(hero_controller_path) as Hd2dHeroController
	explore_hud.visible = false
	btn_new_game.grab_focus()
	btn_new_game.pressed.connect(_start_seamless_adventure)
	btn_continue.pressed.connect(_start_seamless_adventure)
	btn_quit.pressed.connect(func(): get_tree().quit())

func _start_seamless_adventure() -> void:
	btn_new_game.disabled = true
	btn_continue.disabled = true
	# Seamless one-shot push-in from Title Panorama to Explore Camera
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	var tw := create_tween()
	tw.tween_property(title_panel, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		title_panel.visible = false
		explore_hud.visible = true
		explore_hud.modulate.a = 0.0
		if _hero != null:
			_hero.input_enabled = true
	)
	tw.tween_property(explore_hud, "modulate:a", 1.0, 0.55)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("capture_benchmark"):
		_capture_screenshot("manual_" + str(Time.get_ticks_msec()) + ".png")

func _capture_screenshot(filename: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "res://captures/" + filename
	img.save_png(ProjectSettings.globalize_path(path))
	print("[M0 Capture] Saved ", path)
