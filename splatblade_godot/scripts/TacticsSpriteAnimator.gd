class_name TacticsSpriteAnimator
extends RefCounted

enum Pose { IDLE, WALK, ACTION }

const IDLE_FPS: float = 5.2
const WALK_FPS: float = 11.0
const RUN_FPS: float = 13.5
const ACTION_FPS: float = 14.0
const CAST_FPS: float = 6.5

var _sprite: Sprite3D
var _material: ShaderMaterial
var _idle: Texture2D
var _combat_idle: Texture2D
var _directional: Texture2D
var _walk: Texture2D
var _run: Texture2D
# Skill cells have extra horizontal space for arms and trailing cloth.
# Do not infer their count from the strip aspect ratio.
const JOB_FRAMES := 6
var _job_action: Texture2D
var _attack: Texture2D
var _cast: Texture2D
var _ultimate: Texture2D
var _hurt: Texture2D
var _facing: Vector3
var _pose: Pose = Pose.IDLE
var _walk_time: float = 0.0
var _walk_is_run: bool = false
var _idle_time: float = 0.0
var _hurt_timer: float = 0.0
var _hurt_duration := 0.28
var _auto_action: bool = false
var _auto_action_time: float = 0.0
var _auto_action_fps: float = 7.0
var _height: float
var _base_y: float
var _sheet_base_y: float
var _base_scale: Vector3

const SHEET_META_PATH := "res://data/sprite_sheets.json"
static var _sheet_meta_loaded: bool = false
static var _sheet_meta: Dictionary = {}

# Exploration owns these same Sprite3Ds. Restore its exact sheet and frame on exit.
var _original_texture: Texture2D
var _original_hframes: int
var _original_frame: int
var _original_flip: bool
var _original_pixel_size: float
var _original_rot_z: float = 0.0
var _use_procedural_action: bool = false
var _proc_cast: bool = false
var _proc_frame: int = 0
var _facing_sign: float = 1.0

func _init(sprite: Sprite3D, asset_stem: String, initial_facing: Vector3) -> void:
	_sprite = sprite
	_material = sprite.material_override as ShaderMaterial
	_original_texture = sprite.texture
	_original_hframes = sprite.hframes
	_original_frame = sprite.frame
	_original_flip = sprite.flip_h
	_original_pixel_size = sprite.pixel_size
	_original_rot_z = sprite.rotation_degrees.z
	_base_y = sprite.position.y
	_sheet_base_y = _base_y
	_base_scale = sprite.scale
	_height = sprite.pixel_size * _original_texture.get_height() if _original_texture != null else 1.45
	_facing = initial_facing.normalized()
	_idle_time = randf() * 6.28

	var prefix: String = "res://assets/sprites/" + asset_stem
	_idle = _load_texture(prefix + ".png")
	var is_hd_base: bool = (_idle != null and _idle.get_height() >= 256)
	_combat_idle = _filter_hd(_load_texture(prefix + "_combat_idle.png"), is_hd_base)
	_directional = _filter_hd(_load_texture(prefix + "_4dir.png"), is_hd_base)
	_walk = _filter_hd(_load_texture(prefix + "_walk.png"), is_hd_base)
	_run = _filter_hd(_load_texture(prefix + "_run.png"), is_hd_base)
	_attack = _filter_hd(_load_texture(prefix + "_attack.png"), is_hd_base)
	_cast = _filter_hd(_load_texture(prefix + "_cast.png"), is_hd_base)
	_ultimate = _filter_hd(_load_texture(prefix + "_ultimate.png"), is_hd_base)
	if asset_stem in ["hero_ash", "hero_lyra", "hero_mia", "hero_baldo"]:
		_hurt = _filter_hd(_load_texture(prefix + "_recoil.png"), is_hd_base)
	else:
		_hurt = _filter_hd(_load_texture(prefix + "_hurt.png"), is_hd_base)
	play_idle()

func _cancel_hurt() -> void:
	if _hurt_timer > 0.0:
		_hurt_timer = 0.0
		_sprite.rotation_degrees.z = _original_rot_z
		if _material: _material.set_shader_parameter(&"hit_flash", 0.0)

func play_idle() -> void:
	_cancel_hurt()
	_pose = Pose.IDLE
	_auto_action = false
	_use_procedural_action = false
	_sprite.rotation_degrees.z = _original_rot_z
	# Prioritize dedicated animated combat idle -> Frame 0 of attack/cast sheet -> 4dir/idle
	if _combat_idle != null:
		_set_sheet(_combat_idle, _frame_count(_combat_idle))
	elif _attack != null:
		_set_sheet(_attack, _frame_count(_attack))
	elif _cast != null:
		_set_sheet(_cast, _frame_count(_cast))
	elif _directional != null:
		_set_sheet(_directional, 4)
	else:
		_set_sheet(_idle if _idle != null else _original_texture, 1)
	_update_view(_sprite.get_viewport().get_camera_3d())

func play_walk(direction: Vector3) -> void:
	_cancel_hurt()
	_face(direction)
	_auto_action = false
	_use_procedural_action = false
	_pose = Pose.WALK
	_walk_time = 0.0
	_walk_is_run = (_run != null and direction.length() > 2.2)
	_sprite.scale = _base_scale
	_sprite.position.y = _sheet_base_y
	_sprite.rotation_degrees.z = _original_rot_z
	if _walk_is_run:
		_set_sheet(_run, _frame_count(_run))
	elif _walk != null:
		_set_sheet(_walk, _frame_count(_walk))
	else:
		_set_sheet(_idle if _idle != null else _original_texture, 1)
	_sprite.position.y = _sheet_base_y
	_update_view(_sprite.get_viewport().get_camera_3d())

# Load only the equipped branch while the battle roster is being built.
func equip_job(hero: String, path: String) -> void:
	_job_action = job_sheet(hero, path)

static func job_sheet(hero: String, path: String) -> Texture2D:
	return _load_texture("res://assets/sprites/hero_%s_job_%s.png" % [hero, path])

func has_job_action() -> bool:
	return _job_action != null

func play_strike(direction: Vector3, cast: bool, skill: bool) -> int:
	if skill and has_job_action():
		return _begin_action(direction, cast, _job_action, JOB_FRAMES)
	return play_action(direction, cast)

# The battle timeline owns attack frames so contact, hitstop and recovery share a clock.
func play_action(direction: Vector3, cast: bool, ultimate: bool = false) -> int:
	# Fall back to _cast if _attack is absent (so Lyra & Mia also animate on basic attacks!)
	var sheet: Texture2D = _cast if (cast and _cast != null) else (_attack if _attack != null else _cast)
	if ultimate and _ultimate != null:
		sheet = _ultimate
	return _begin_action(direction, cast, sheet, _frame_count(sheet) if sheet else 0)

func _begin_action(direction: Vector3, cast: bool, sheet: Texture2D, frames: int) -> int:
	_cancel_hurt()
	_face(direction)
	_auto_action = false
	_sprite.rotation_degrees.z = _original_rot_z
	_pose = Pose.ACTION
	_sprite.scale = _base_scale
	_sprite.position.y = _base_y
	if sheet == null:
		_sheet_base_y = _base_y
		# Procedural HD-2D combat action (windup -> explosive strike/cast -> recovery) for crisp 1-frame Octopath sprites
		_use_procedural_action = true
		_proc_cast = cast
		_proc_frame = 0
		_set_sheet(_idle if _idle != null else _original_texture, 1)
		_update_view(_sprite.get_viewport().get_camera_3d())
		_apply_procedural_action_pose(0)
		return 6
	_use_procedural_action = false
	_set_sheet(sheet, frames)
	_update_view(_sprite.get_viewport().get_camera_3d())
	return frames

# Self-playing action for Ultimates where frames step automatically to the final pose
func play_action_auto(direction: Vector3, cast: bool, fps: float = CAST_FPS, skill := false) -> int:
	var frames: int = play_strike(direction, cast, skill)
	if frames > 1:
		_auto_action = true
		_auto_action_time = 0.0
		_auto_action_fps = fps
	return frames

# The battle manager calls release_ultimate on the effect tick. Waiting on
# that tick prevents the first contact pixels from preceding the actual hit.
func wind_up_ultimate(direction: Vector3, cast: bool, seconds: float) -> void:
	play_action(direction, cast, true)
	_sprite.create_tween().tween_callback(set_action_frame.bind(1)).set_delay(seconds * 0.5)

func release_ultimate(step: float, hold: float = 0.0) -> void:
	set_action_frame(2)
	var recovery := _sprite.create_tween()
	for index in range(3,6):
		recovery.tween_callback(set_action_frame.bind(index)).set_delay(step + (hold if index == 4 else 0.0))

func set_action_frame(index: int) -> void:
	if _pose == Pose.ACTION:
		if _use_procedural_action:
			_proc_frame = clampi(index, 0, 5)
			_apply_procedural_action_pose(_proc_frame)
		else:
			_set_frame(clampi(index, 0, _sprite.hframes - 1))

func _apply_procedural_action_pose(f: int) -> void:
	# _facing_sign = +1 when facing right on screen, -1 when facing left
	var fwd: float = -_facing_sign
	if _proc_cast:
		match f:
			0, 1:
				_sprite.scale = Vector3(_base_scale.x * 0.94, _base_scale.y * 1.08, _base_scale.z)
				_sprite.position.y = _sheet_base_y + 0.06
				_sprite.rotation_degrees.z = -fwd * 4.0
			2, 3:
				_sprite.scale = Vector3(_base_scale.x * 1.08, _base_scale.y * 1.14, _base_scale.z)
				_sprite.position.y = _sheet_base_y + 0.16
				_sprite.rotation_degrees.z = fwd * 7.5
			_:
				_sprite.scale = Vector3(_base_scale.x * 1.02, _base_scale.y * 0.98, _base_scale.z)
				_sprite.position.y = _sheet_base_y + 0.04
				_sprite.rotation_degrees.z = fwd * 3.0
	else:
		match f:
			0:
				_sprite.scale = Vector3(_base_scale.x * 0.92, _base_scale.y * 1.06, _base_scale.z)
				_sprite.position.y = _sheet_base_y + 0.03
				_sprite.rotation_degrees.z = -fwd * 8.5
			1:
				_sprite.scale = Vector3(_base_scale.x * 0.88, _base_scale.y * 1.10, _base_scale.z)
				_sprite.position.y = _sheet_base_y + 0.06
				_sprite.rotation_degrees.z = -fwd * 12.0
			2, 3:
				_sprite.scale = Vector3(_base_scale.x * 1.20, _base_scale.y * 0.86, _base_scale.z)
				_sprite.position.y = _sheet_base_y - 0.05
				_sprite.rotation_degrees.z = fwd * 14.5
			4:
				_sprite.scale = Vector3(_base_scale.x * 1.08, _base_scale.y * 0.94, _base_scale.z)
				_sprite.position.y = _sheet_base_y - 0.02
				_sprite.rotation_degrees.z = fwd * 8.0
			_:
				_sprite.scale = _base_scale
				_sprite.position.y = _sheet_base_y
				_sprite.rotation_degrees.z = fwd * 3.5

func play_hurt(duration: float = 0.28) -> void:
	_auto_action = false
	_use_procedural_action = false
	_hurt_duration = maxf(.01, duration)
	_hurt_timer = _hurt_duration
	_sprite.scale = _base_scale
	_sheet_base_y = _base_y
	_sprite.position.y = _base_y
	_sprite.rotation_degrees.z = _original_rot_z
	if _hurt != null:
		_set_sheet(_hurt, _frame_count(_hurt))
		_set_frame(0)
	elif _material != null:
		_material.set_shader_parameter(&"hit_flash", .16 if GameState.low_flash else .58)

func update(delta: float, camera: Camera3D) -> void:
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		var hurt_ratio: float = clampf(_hurt_timer / _hurt_duration, 0.0, 1.0)
		if _hurt != null and _sprite.hframes > 1:
			var frac: float = 1.0 - hurt_ratio
			_set_frame(clampi(floori(frac * float(_sprite.hframes)), 0, _sprite.hframes - 1))
		else:
			if _material != null:
				_material.set_shader_parameter(&"hit_flash", hurt_ratio * (.16 if GameState.low_flash else .58))
			# Crisp knockback stagger tilt & recoil squash
			var recoil: float = sin(hurt_ratio * PI)
			_sprite.rotation_degrees.z = _facing_sign * recoil * 15.0
			_sprite.scale = Vector3(_base_scale.x * (1.0 - recoil * 0.12), _base_scale.y * (1.0 + recoil * 0.10), _base_scale.z)
		if _hurt_timer <= 0.0:
			if _material != null:
				_material.set_shader_parameter(&"hit_flash", 0.0)
			_sprite.rotation_degrees.z = _original_rot_z
			play_idle()
		_update_view(camera)
		return
	if _pose == Pose.ACTION and _auto_action:
		_auto_action_time += delta
		if _use_procedural_action:
			var pidx: int = mini(floori(_auto_action_time * _auto_action_fps), 5)
			_apply_procedural_action_pose(pidx)
		else:
			var idx: int = mini(floori(_auto_action_time * _auto_action_fps), _sprite.hframes - 1)
			_set_frame(idx)
	elif _pose == Pose.WALK:
		_walk_time += delta
		if _walk_is_run and _run != null:
			_set_frame(floori(_walk_time * RUN_FPS) % _sprite.hframes)
		elif _walk != null:
			_set_frame(floori(_walk_time * WALK_FPS) % _sprite.hframes)
		else:
			var hop: float = absf(sin(_walk_time * 14.0))
			var stride_tilt: float = -_facing_sign * (5.5 + sin(_walk_time * 14.0) * 3.5)
			_sprite.position.y = _sheet_base_y + hop * 0.11
			_sprite.scale = Vector3(_base_scale.x * (1.0 - hop * 0.05), _base_scale.y * (1.0 + hop * 0.07), _base_scale.z)
			_sprite.rotation_degrees.z = stride_tilt
	elif _pose == Pose.IDLE:
		_idle_time += delta
		if _combat_idle != null and _sprite.hframes > 1:
			_set_frame(floori(_idle_time * IDLE_FPS) % _sprite.hframes)
			_sprite.scale = _base_scale
			_sprite.position.y = _sheet_base_y
		elif _combat_idle == null and _attack == null and _cast == null:
			# Lively JRPG combat-ready stance: lowered ready crouch, forward combat lean, rhythmic battle bounce
			var bounce: float = sin(_idle_time * 5.6)
			var ready_squat: float = 0.5 + 0.5 * bounce
			_sprite.scale = Vector3(_base_scale.x * (1.03 - ready_squat * 0.055), _base_scale.y * (0.955 + ready_squat * 0.065), _base_scale.z)
			_sprite.position.y = _sheet_base_y - 0.025 + ready_squat * 0.048
			_sprite.rotation_degrees.z = -_facing_sign * (3.8 + bounce * 2.2)
		else:
			var breath: float = sin(_idle_time * 4.4)
			_sprite.scale = Vector3(_base_scale.x * (1.0 - breath * 0.028), _base_scale.y * (1.0 + breath * 0.032), _base_scale.z)
			_sprite.position.y = _sheet_base_y + breath * 0.018
	_update_view(camera)

func restore_exploration() -> void:
	_cancel_hurt()
	_auto_action = false
	_use_procedural_action = false
	_sprite.scale = _base_scale
	_sprite.position.y = _base_y
	_sprite.rotation_degrees.z = _original_rot_z
	_set_sheet(_original_texture, _original_hframes)
	_set_frame(_original_frame)
	_sprite.flip_h = _original_flip
	_sprite.pixel_size = _original_pixel_size

func _face(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if not flat.is_zero_approx():
		_facing = flat.normalized()

func _update_view(camera: Camera3D) -> void:
	if camera == null:
		return
	var basis: Basis = camera.global_transform.basis
	var right: Vector3 = Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var flip: bool = _facing.dot(right) < 0.0
	_facing_sign = -1.0 if flip else 1.0
	if _pose == Pose.IDLE and _combat_idle == null and _attack == null and _cast == null and _directional != null:
		var towards: Vector3 = Vector3(basis.z.x, 0.0, basis.z.z).normalized()
		var front: float = _facing.dot(towards)
		var frame: int = 2
		if front >= 0.92388:
			frame = 0
			flip = false
		elif front >= 0.38268:
			frame = 3
		elif front <= -0.38268:
			frame = 1
			flip = false
		_set_frame(frame)
	_sprite.flip_h = flip

func _set_sheet(texture: Texture2D, frames: int) -> void:
	if texture == null:
		return
	var entry: Dictionary = _sheet_entry(texture)
	var base_h: float = float(entry.get("base_height", 0.0))
	var tex_h: float = float(texture.get_height())
	_sprite.frame = 0
	_sprite.texture = texture
	_sprite.hframes = frames
	if base_h > 0.0:
		_sprite.pixel_size = _height / base_h
		var extra_top: float = maxf(0.0, tex_h - base_h)
		_sheet_base_y = _base_y + 0.5 * extra_top * _sprite.pixel_size * _base_scale.y
	else:
		_sprite.pixel_size = _height / tex_h
		_sheet_base_y = _base_y
	_sprite.position.y = _sheet_base_y
	if _material != null:
		_material.set_shader_parameter(&"sprite_tex", texture)
		_material.set_shader_parameter(&"frame_count", float(frames))
		_material.set_shader_parameter(&"current_frame", 0.0)

func _set_frame(frame: int) -> void:
	if _sprite.frame == frame:
		return
	_sprite.frame = frame
	if _material != null:
		_material.set_shader_parameter(&"current_frame", float(frame))

static func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null

static func _sheet_entry(sheet: Texture2D) -> Dictionary:
	if not _sheet_meta_loaded:
		_sheet_meta_loaded = true
		if FileAccess.file_exists(SHEET_META_PATH):
			var text: String = FileAccess.get_file_as_string(SHEET_META_PATH)
			var parsed: Variant = JSON.parse_string(text)
			if parsed is Dictionary:
				_sheet_meta = parsed
	if sheet == null or sheet.resource_path.is_empty():
		return {}
	var key: String = sheet.resource_path.get_file().get_basename()
	var val: Variant = _sheet_meta.get(key, {})
	return val if val is Dictionary else {}

static func sheet_frames(sheet: Texture2D) -> int:
	if sheet == null:
		return 1
	var entry: Dictionary = _sheet_entry(sheet)
	if entry.has("frames"):
		return maxi(1, int(entry["frames"]))
	return maxi(1, roundi(float(sheet.get_width()) / float(sheet.get_height())))

static func logical_height(sheet: Texture2D) -> int:
	if sheet == null:
		return 0
	return int(_sheet_entry(sheet).get("base_height", sheet.get_height()))

static func extra_top_pixels(sheet: Texture2D) -> float:
	if sheet == null:
		return 0.0
	return maxf(0.0, float(sheet.get_height()) - float(logical_height(sheet)))

static func _frame_count(sheet: Texture2D) -> int:
	return sheet_frames(sheet)

static func _filter_hd(tex: Texture2D, is_hd_base: bool) -> Texture2D:
	if tex == null:
		return null
	if is_hd_base and tex.get_height() < 256:
		return null
	return tex
