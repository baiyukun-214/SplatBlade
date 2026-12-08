extends Node3D
class_name Hd2dCameraRig

enum Mode { TITLE, EXPLORE, TACTICS }

@export var target_path: NodePath
@export var title_offset := Vector3(-3.0, 6.2, 15.2)
@export var title_look_offset := Vector3(1.0, 1.1, -4.0)
@export var explore_offset := Vector3(0.0, 5.6, 10.8)
@export var explore_look_offset := Vector3(0.0, 0.85, 0.0)
@export var tactics_offset := Vector3(0.0, 11.8, 11.8)
@export var tactics_look_offset := Vector3(0.0, 0.35, 0.0)
@export var transition_speed := 3.2

@onready var camera: Camera3D = $Camera3D
var _target: Node3D
var mode: Mode = Mode.TITLE
var _time := 0.0
var _current_pos := Vector3.ZERO
var _current_look := Vector3.ZERO

func _ready() -> void:
	if target_path != NodePath():
		_target = get_node_or_null(target_path)
	_current_pos = title_offset
	_current_look = title_look_offset
	_apply_transform()

func set_mode(new_mode: Mode) -> void:
	mode = new_mode

func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.TITLE:
		return
	if event.is_action_pressed("toggle_tactics_cam"):
		mode = Mode.TACTICS if mode == Mode.EXPLORE else Mode.EXPLORE

func _process(delta: float) -> void:
	_time += delta
	var anchor := _target.global_position if _target != null else Vector3.ZERO
	var desired_pos := title_offset
	var desired_look := title_look_offset

	match mode:
		Mode.TITLE:
			var drift := Vector3(sin(_time * 0.22) * 1.1, sin(_time * 0.15) * 0.22, cos(_time * 0.18) * 0.55)
			desired_pos = title_offset + drift
			desired_look = title_look_offset + Vector3(sin(_time * 0.14) * 0.45, 0.0, 0.0)
		Mode.EXPLORE:
			desired_pos = anchor + explore_offset
			desired_look = anchor + explore_look_offset
		Mode.TACTICS:
			desired_pos = anchor + tactics_offset
			desired_look = anchor + tactics_look_offset

	var weight := 1.0 - exp(-transition_speed * delta)
	_current_pos = _current_pos.lerp(desired_pos, weight)
	_current_look = _current_look.lerp(desired_look, weight)
	_apply_transform()
	_update_tilt_shift_dof(anchor)

func _apply_transform() -> void:
	camera.global_position = _current_pos
	camera.look_at(_current_look, Vector3.UP)

func _update_tilt_shift_dof(anchor: Vector3) -> void:
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		return
	var focus_dist := camera.global_position.distance_to(anchor + Vector3(0.0, 0.8, 0.0))
	attrs.dof_blur_far_distance = focus_dist + (10.5 if mode == Mode.TITLE else 6.5)
	attrs.dof_blur_near_distance = max(2.4, focus_dist - 5.2)
