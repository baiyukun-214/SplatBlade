extends Node3D
class_name Hd2dCameraRig

enum Mode { TITLE, EXPLORE, TACTICS }

@export var target_path: NodePath
@export var title_offset := Vector3(-6.2, 7.6, 17.5)
@export var title_look_offset := Vector3(5.5, 3.8, -22.0)
@export var explore_distance := 12.2
@export var explore_pitch_deg := 27.0
@export var explore_look_height := 0.85
@export var explore_dof_far_min := 18.0
@export var tactics_distance := 14.8
@export var tactics_pitch_deg := 32.0
@export var transition_speed := 4.4

@onready var camera: Camera3D = $Camera3D
var _target: Node3D
var mode: Mode = Mode.TITLE
var _time := 0.0
var _current_pos := Vector3.ZERO
var _current_look := Vector3.ZERO

# Orbit & zoom controls (Q/E, Right/Middle Mouse Drag, Mouse Wheel)
var _yaw_deg := 0.0
var _target_yaw_deg := 0.0
var _zoom_scale := 1.0
var _target_zoom_scale := 1.0
var _dragging_orbit := false

# Tactics active-unit soft focus, Action zoom & screen shake
var _tactics_focus_pos := Vector3(0.0, 0.5, 0.0)
var _action_focus_active := false
var _action_focus_pos := Vector3.ZERO
var _shake_time := 0.0
var _shake_strength := 0.0

func _ready() -> void:
	if target_path != NodePath():
		_target = get_node_or_null(target_path)
	_current_pos = title_offset
	_current_look = title_look_offset
	_apply_transform()

func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	if mode == Mode.TACTICS:
		# Snap cleanly to a balanced, comfortable front-elevated diorama angle (no awkward skew)
		_target_yaw_deg = 0.0
		_target_zoom_scale = 1.0
		_tactics_focus_pos = Vector3(0.0, 0.5, 0.0)
	elif mode == Mode.EXPLORE:
		_target_yaw_deg = 0.0
		_target_zoom_scale = 1.0

func set_tactics_focus(world_pos: Vector3) -> void:
	# Center clearly on the active unit so turn switches have an unmistakable camera shift
	_tactics_focus_pos = Vector3(clampf(world_pos.x * 0.85, -6.8, 6.8), 0.55, clampf(world_pos.z * 0.65, -1.6, 1.6))
	# Brief subtle focus-in pulse when switching turns
	var base_z: float = _target_zoom_scale
	_zoom_scale = minf(1.35, base_z + 0.08)

func shake(strength: float = 0.24, duration: float = 0.24) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, duration)

func focus_action(world_pos: Vector3) -> void:
	_action_focus_active = true
	_action_focus_pos = world_pos

func clear_action_focus() -> void:
	_action_focus_active = false

func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.TITLE:
		return
	if event.is_action_pressed("toggle_tactics_cam"):
		mode = Mode.TACTICS if mode == Mode.EXPLORE else Mode.EXPLORE

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_orbit = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_zoom_scale = clampf(_target_zoom_scale - 0.10, 0.65, 1.45)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_zoom_scale = clampf(_target_zoom_scale + 0.10, 0.65, 1.45)
	elif event is InputEventMouseMotion and _dragging_orbit:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_target_yaw_deg -= mm.relative.x * 0.28
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		var touch_ui: Node = get_node_or_null("/root/MobileTouchOverlay")
		var joy_idx: int = int(touch_ui.get("joystick_touch_idx")) if touch_ui != null else -1
		# Allow smooth camera orbit when dragging outside the left joystick finger
		if sd.index != joy_idx and sd.position.x > get_viewport().get_visible_rect().size.x * 0.35:
			_target_yaw_deg -= sd.relative.x * 0.22
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_target_zoom_scale = clampf(_target_zoom_scale / mg.factor, 0.65, 1.45)

func _process(delta: float) -> void:
	_time += delta

	if mode != Mode.TITLE:
		if Input.is_key_pressed(KEY_Q):
			_target_yaw_deg += 85.0 * delta
		if Input.is_key_pressed(KEY_E):
			_target_yaw_deg -= 85.0 * delta

	var orbit_w: float = 1.0 - exp(-9.0 * delta)
	_yaw_deg = lerpf(_yaw_deg, _target_yaw_deg, orbit_w)
	_zoom_scale = lerpf(_zoom_scale, _target_zoom_scale, orbit_w)

	var anchor: Vector3 = _target.global_position if _target != null else Vector3.ZERO
	var desired_pos: Vector3 = title_offset
	var desired_look: Vector3 = title_look_offset

	if mode == Mode.TITLE:
		var drift := Vector3(sin(_time * 0.22) * 1.1, sin(_time * 0.15) * 0.22, cos(_time * 0.18) * 0.55)
		desired_pos = title_offset + drift
		desired_look = title_look_offset + Vector3(sin(_time * 0.14) * 0.45, 0.0, 0.0)
	else:
		var focus_center: Vector3 = _action_focus_pos if _action_focus_active else (_tactics_focus_pos if mode == Mode.TACTICS else anchor + Vector3(0.0, explore_look_height, 0.0))
		var base_dist: float = (tactics_distance if mode == Mode.TACTICS else explore_distance) * _zoom_scale
		if _action_focus_active:
			base_dist = base_dist * 0.66
		var pitch_rad: float = deg_to_rad(tactics_pitch_deg if mode == Mode.TACTICS else explore_pitch_deg)
		var yaw_rad: float = deg_to_rad(_yaw_deg)
		var horiz: float = cos(pitch_rad) * base_dist
		var vert: float = sin(pitch_rad) * base_dist
		var offset := Vector3(sin(yaw_rad) * horiz, vert, cos(yaw_rad) * horiz)
		desired_pos = focus_center + offset
		desired_look = focus_center

	var weight: float = 1.0 - exp(-(transition_speed * (1.8 if _action_focus_active else 1.0)) * delta)
	_current_pos = _current_pos.lerp(desired_pos, weight)
	_current_look = _current_look.lerp(desired_look, weight)

	var shake_offset := Vector3.ZERO
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var decay: float = clampf(_shake_time * 5.0, 0.0, 1.0)
		shake_offset = Vector3(
			sin(_time * 74.0) * _shake_strength * decay,
			cos(_time * 92.0) * _shake_strength * decay * 0.7,
			0.0
		)
	else:
		_shake_strength = 0.0

	camera.global_position = _current_pos + shake_offset
	camera.look_at(_current_look + shake_offset * 0.35, Vector3.UP)
	_update_tilt_shift_dof(desired_look)

func _apply_transform() -> void:
	camera.global_position = _current_pos
	camera.look_at(_current_look, Vector3.UP)

func _update_tilt_shift_dof(focus_point: Vector3) -> void:
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		return
	var focus_dist: float = camera.global_position.distance_to(focus_point)
	if mode == Mode.EXPLORE:
		attrs.dof_blur_far_distance = maxf(explore_dof_far_min, focus_dist + 20.0)
		attrs.dof_blur_near_distance = maxf(1.8, focus_dist - 7.5)
	else:
		attrs.dof_blur_far_distance = focus_dist + (10.5 if mode == Mode.TITLE else 7.5)
		attrs.dof_blur_near_distance = maxf(2.2, focus_dist - 5.8)
