extends Node3D
class_name Hd2dCameraRig

enum Mode { TITLE, EXPLORE, TACTICS }
signal mode_changed(new_mode: Mode)

@export var target_path: NodePath
@export var title_offset := Vector3(-6.2, 7.6, 17.5)
@export var title_look_offset := Vector3(5.5, 3.8, -22.0)
## Limit the orbit inside a three-walled cutaway, with more follow when zoomed in.
@export var cutaway_room := false
@export var explore_distance := 12.2
@export var explore_pitch_deg := 27.0
@export var explore_look_height := 0.85
@export var explore_dof_far_min := 18.0
@export var tactics_distance := 14.8
@export var tactics_pitch_deg := 32.0
@export var tactics_yaw_deg := 0.0
@export var tactics_fov_deg := 0.0
@export var tactics_look_height := 0.55
@export var tactics_unit_follow := Vector2(0.85, 0.65)
## Metres the tactical framing is pushed toward the camera, which lifts the board on screen
## so a bottom command dock does not cover its front rows. 0 keeps the board centred.
@export var tactics_screen_lift := 0.0
## Extra distance at oblique angles for wide boards with a bottom command dock.
@export var tactics_orbit_margin := 0.0
@export var transition_speed := 4.4

@onready var camera: Camera3D = $Camera3D
var _target: Node3D
var mode: Mode = Mode.TITLE
var _time := 0.0
var _current_pos := Vector3.ZERO
var _current_look := Vector3.ZERO

# Cinematic dolly override (used by BridgePrologueDirector for live-engine cold entry)
var _cinematic_override := false
var _cinematic_pos := Vector3.ZERO
var _cinematic_look := Vector3.ZERO

# Orbit & zoom controls (Q/E, Right/Middle Mouse Drag, Mouse Wheel, Touch Pinch & Orbit)
var _yaw_deg := 0.0
var _target_yaw_deg := 0.0
var _zoom_scale := 1.0
var _target_zoom_scale := 1.0
var _dragging_orbit := false
var _touch_points: Dictionary = {}
var _touch_orbit_start := Vector2.ZERO
var _touch_orbit_armed := false
var _pinch_last_dist := 0.0
const MOBILE_EXPLORE_DIST_MULT := 0.80
var _town_walk := false
const MOBILE_TACTICS_DIST_MULT := 0.84

# Tactics active-unit soft focus, Action zoom, Cinematic combat framing & screen shake
var _tactics_focus_pos := Vector3(0.0, 0.5, 0.0)
var _action_focus_active := false
var _dialogue_focus := false
var _action_focus_pos := Vector3.ZERO
var _action_yaw_offset := 0.0
var _action_pitch_deg := 28.0
var _action_dist_mult := 0.66
var _action_target_fov := 0.0
var _action_speed_mult := 1.8
var _base_fov := 40.0
var _fov_punch := 0.0
var _fov_punch_tween: Tween
var _shake_time := 0.0
var _shake_strength := 0.0

func _ready() -> void:
	_town_walk = get_parent().has_node("TownEnvironment")
	if target_path != NodePath():
		_target = get_node_or_null(target_path)
	if camera != null:
		_base_fov = camera.fov
	_current_pos = title_offset
	_current_look = title_look_offset
	_apply_transform()

func set_mode(new_mode: Mode) -> void:
	var previous := mode
	mode = new_mode
	if mode == Mode.TACTICS:
		_target_yaw_deg = tactics_yaw_deg
		_target_zoom_scale = 1.0
		_tactics_focus_pos = Vector3.UP * tactics_look_height
	elif mode == Mode.EXPLORE:
		_target_yaw_deg = 0.0
		_target_zoom_scale = 1.0
	if mode != previous:
		mode_changed.emit(mode)

func get_explore_rest_pose() -> Dictionary:
	var anchor: Vector3 = _target.global_position if _target != null else Vector3.ZERO
	var focus_center: Vector3 = anchor + Vector3(0.0, explore_look_height, 0.0)
	var pitch_rad: float = deg_to_rad(explore_pitch_deg)
	var horiz: float = cos(pitch_rad) * explore_distance
	var vert: float = sin(pitch_rad) * explore_distance
	return {
		"pos": focus_center + Vector3(0.0, vert, horiz),
		"look": focus_center,
	}

func start_cinematic_override(start_pos: Vector3, start_look: Vector3) -> void:
	_cinematic_override = true
	_cinematic_pos = start_pos
	_cinematic_look = start_look
	_current_pos = start_pos
	_current_look = start_look
	_apply_transform()

func set_cinematic_pose(pos: Vector3, look: Vector3) -> void:
	_cinematic_pos = pos
	_cinematic_look = look
	_current_pos = pos
	_current_look = look

func end_cinematic_override(restore_orbit:=false) -> void:
	_cinematic_override = false
	if restore_orbit:return
	_target_yaw_deg = 0.0
	_yaw_deg = 0.0
	_target_zoom_scale = 1.0
	_zoom_scale = 1.0

func set_tactics_focus(world_pos: Vector3) -> void:
	_tactics_focus_pos = Vector3(
		clampf(world_pos.x * tactics_unit_follow.x, -6.8, 6.8),
		tactics_look_height,
		clampf(world_pos.z * tactics_unit_follow.y, -1.6, 1.6)
	)
	# Brief subtle focus-in pulse when switching turns
	var base_z: float = _target_zoom_scale
	_zoom_scale = minf(1.35, base_z + 0.08)

func shake(strength: float = 0.24, duration: float = 0.24) -> void:
	if GameState.low_flash:return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, duration)

func focus_action(world_pos: Vector3) -> void:
	focus_cinematic_action(world_pos, 0.0, 26.0, 0.66, 0.0, 1.9)

func focus_cinematic_action(world_pos: Vector3, yaw_offset_deg: float = 0.0, pitch_deg: float = 20.0, dist_mult: float = 0.54, fov_deg: float = 34.0, speed_mult: float = 2.6) -> void:
	_action_focus_active = true
	_action_focus_pos = world_pos
	_action_yaw_offset = yaw_offset_deg
	_action_pitch_deg = pitch_deg
	_action_dist_mult = dist_mult
	_action_target_fov = fov_deg
	_action_speed_mult = speed_mult

func punch_fov(delta_fov: float = -4.5, duration: float = 0.28) -> void:
	if GameState.low_flash:return
	if _fov_punch_tween != null:
		_fov_punch_tween.kill()
	_fov_punch = delta_fov
	_fov_punch_tween = create_tween()
	_fov_punch_tween.tween_property(self, "_fov_punch", 0.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

# Town dialogue is framed in world space. Leave the player's orbit and zoom untouched.
func focus_dialogue(point: Vector3, yaw: float, pitch: float, distance: float, fov: float) -> void:
	focus_cinematic_action(point, yaw, pitch, distance / explore_distance, fov, 1.16)
	_dialogue_focus = true
	_dragging_orbit = false

func clear_action_focus() -> void:
	_dialogue_focus = false
	_action_focus_active = false
	_action_yaw_offset = 0.0
	_action_target_fov = 0.0

func step_zoom(delta_scale: float) -> void:
	_target_zoom_scale = clampf(_target_zoom_scale + delta_scale, 0.60, 1.45)

func reset_zoom() -> void:
	_target_zoom_scale = 1.0

# Release can land on a button, in which case _unhandled_input never gets it.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		_touch_points.erase(event.index)
		if _touch_points.size() < 2:
			_pinch_last_dist = 0.0
			_touch_orbit_armed = false
			if not _touch_points.is_empty():
				_touch_orbit_start = _touch_points.values()[0] as Vector2

func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.TITLE or _cinematic_override or _dialogue_focus or is_in_group("battle_camera_locked") or GameState.exploration_blocked():
		_dragging_orbit = false
		_touch_points.clear()
		_touch_orbit_armed = false
		_pinch_last_dist = 0.0
		return
	if event.is_action_pressed("toggle_tactics_cam"):
		set_mode(Mode.TACTICS if mode == Mode.EXPLORE else Mode.EXPLORE)

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_orbit = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_zoom_scale = clampf(_target_zoom_scale - 0.10, 0.60, 1.45)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_zoom_scale = clampf(_target_zoom_scale + 0.10, 0.60, 1.45)
	elif event is InputEventMouseMotion and _dragging_orbit:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_target_yaw_deg -= mm.relative.x * 0.28
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		var touch_ui: Node = get_node_or_null("/root/MobileTouchOverlay")
		var joy_idx: int = int(touch_ui.get("joystick_touch_idx")) if touch_ui != null else -1
		if st.pressed:
			if st.index != joy_idx:
				_touch_points[st.index] = st.position
				if _touch_points.size() == 1:
					_touch_orbit_start = st.position
					_touch_orbit_armed = false
					_pinch_last_dist = 0.0
				elif _touch_points.size() >= 2:
					var pts := _touch_points.values()
					_pinch_last_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
					_touch_orbit_armed = false
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		var touch_ui: Node = get_node_or_null("/root/MobileTouchOverlay")
		var joy_idx: int = int(touch_ui.get("joystick_touch_idx")) if touch_ui != null else -1
		if sd.index == joy_idx:
			_touch_points.erase(sd.index)
			return
		if not _touch_points.has(sd.index):
			return
		_touch_points[sd.index] = sd.position
		if _touch_points.size() >= 2:
			var pts := _touch_points.values()
			var cur_dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _pinch_last_dist > 12.0 and cur_dist > 12.0:
				var ratio: float = _pinch_last_dist / cur_dist
				_target_zoom_scale = clampf(_target_zoom_scale * ratio, 0.60, 1.45)
			_pinch_last_dist = cur_dist
		elif sd.position.x > get_viewport().get_visible_rect().size.x * 0.35 or mode == Mode.TACTICS:
			# Require clear drag beyond tap deadzone so tapping tiles never twists the camera
			if not _touch_orbit_armed and sd.position.distance_to(_touch_orbit_start) >= MobileTouchOverlay.DRAG_THRESHOLD:
				_touch_orbit_armed = true
			if _touch_orbit_armed:
				_target_yaw_deg -= sd.relative.x * 0.22
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_target_zoom_scale = clampf(_target_zoom_scale / mg.factor, 0.60, 1.45)

func _process(delta: float) -> void:
	_time += delta

	if _cinematic_override:
		_current_pos = _cinematic_pos
		_current_look = _cinematic_look
		var cin_shake := _compute_shake(delta)
		camera.global_position = _current_pos + cin_shake
		camera.look_at(_current_look + cin_shake * 0.35, Vector3.UP)
		_update_tilt_shift_dof(_current_look)
		return

	if _dialogue_focus or GameState.exploration_blocked():
		_dragging_orbit = false
	elif mode != Mode.TITLE:
		if Input.is_key_pressed(KEY_Q):
			_target_yaw_deg += 85.0 * delta
		if Input.is_key_pressed(KEY_E):
			_target_yaw_deg -= 85.0 * delta

	if cutaway_room and mode==Mode.EXPLORE:
		_target_yaw_deg=clampf(_target_yaw_deg,-13.,13.)
		_target_zoom_scale=clampf(_target_zoom_scale,.72,1.03)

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
		var focus_center: Vector3 = anchor + Vector3(0.0, explore_look_height, 0.0)
		if cutaway_room and mode==Mode.EXPLORE:
			var close := clampf((1.-_zoom_scale)/.28,0.,1.)
			focus_center.x*=lerpf(.45,.76,close)
			focus_center.z*=lerpf(.4,.71,close)
		if mode == Mode.TACTICS:
			var lift_rad: float = deg_to_rad(_yaw_deg)
			focus_center = _tactics_focus_pos + Vector3(sin(lift_rad), 0.0, cos(lift_rad)) * tactics_screen_lift
		if _action_focus_active:
			focus_center = _action_focus_pos
		var mobile_dist_mult := 1.0
		if MobileTouchOverlay.mobile_active and not cutaway_room and not _action_focus_active:
			mobile_dist_mult = MOBILE_TACTICS_DIST_MULT if mode == Mode.TACTICS else MOBILE_EXPLORE_DIST_MULT
			if mode == Mode.EXPLORE and _town_walk:
				# Keep boots above the action row, including at the closest zoom.
				focus_center.y = anchor.y + lerpf(0.86, 1.22, clampf((_zoom_scale - 0.60) / 0.40, 0, 1))
		var base_dist: float = (tactics_distance if mode == Mode.TACTICS else explore_distance) * _zoom_scale * mobile_dist_mult
		if mode == Mode.TACTICS and not _action_focus_active and tactics_orbit_margin > 0.0:
			var along := absf(sin(deg_to_rad(_yaw_deg)))
			base_dist += tactics_orbit_margin * smoothstep(0.08, 0.86, along) * _zoom_scale
		var effective_pitch: float = tactics_pitch_deg if mode == Mode.TACTICS else explore_pitch_deg
		var effective_yaw: float = _yaw_deg
		if _action_focus_active:
			base_dist = (explore_distance if _dialogue_focus else base_dist) * _action_dist_mult
			effective_pitch = _action_pitch_deg
			effective_yaw = _action_yaw_offset if _dialogue_focus else _yaw_deg + _action_yaw_offset
		var pitch_rad: float = deg_to_rad(effective_pitch)
		var yaw_rad: float = deg_to_rad(effective_yaw)
		var horiz: float = cos(pitch_rad) * base_dist
		var vert: float = sin(pitch_rad) * base_dist
		var offset := Vector3(sin(yaw_rad) * horiz, vert, cos(yaw_rad) * horiz)
		desired_pos = focus_center + offset
		desired_look = focus_center

	var speed_mult: float = _action_speed_mult if _action_focus_active else 1.0
	var weight: float = 1.0 - exp(-(transition_speed * speed_mult) * delta)
	_current_pos = _current_pos.lerp(desired_pos, weight)
	_current_look = _current_look.lerp(desired_look, weight)

	if camera != null:
		var goal_fov := _base_fov
		if _action_focus_active and _action_target_fov > 1.0:
			goal_fov = _action_target_fov
		elif mode == Mode.TACTICS and tactics_fov_deg > 0.0:
			goal_fov = tactics_fov_deg
		goal_fov += _fov_punch
		camera.fov = lerpf(camera.fov, clampf(goal_fov, 22.0, 65.0), 1.0 - exp(-9.0 * delta))

	var shake_offset := _compute_shake(delta)
	camera.global_position = _current_pos + shake_offset
	camera.look_at(_current_look + shake_offset * 0.35, Vector3.UP)
	_update_tilt_shift_dof(desired_look)

func _compute_shake(delta: float) -> Vector3:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var decay: float = clampf(_shake_time * 5.0, 0.0, 1.0)
		return Vector3(
			sin(_time * 74.0) * _shake_strength * decay,
			cos(_time * 92.0) * _shake_strength * decay * 0.7,
			0.0
		)
	_shake_strength = 0.0
	return Vector3.ZERO

func _apply_transform() -> void:
	camera.global_position = _current_pos
	camera.look_at(_current_look, Vector3.UP)

func _update_tilt_shift_dof(focus_point: Vector3) -> void:
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		return
	var focus_dist: float = camera.global_position.distance_to(focus_point)
	if mode == Mode.EXPLORE or _cinematic_override:
		attrs.dof_blur_far_distance = maxf(explore_dof_far_min, focus_dist + 20.0)
		attrs.dof_blur_near_distance = maxf(1.8, focus_dist - 7.5)
	else:
		attrs.dof_blur_far_distance = focus_dist + (10.5 if mode == Mode.TITLE else 7.5)
		attrs.dof_blur_near_distance = maxf(2.2, focus_dist - 5.8)
