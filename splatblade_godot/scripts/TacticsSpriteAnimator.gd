class_name TacticsSpriteAnimator
extends RefCounted

enum Pose { IDLE, WALK, ACTION }

const WALK_FPS: float = 11.0
const ACTION_FPS: float = 14.0
const CAST_FPS: float = 6.5

var _sprite: Sprite3D
var _material: ShaderMaterial
var _idle: Texture2D
var _combat_idle: Texture2D
var _directional: Texture2D
var _walk: Texture2D
var _attack: Texture2D
var _cast: Texture2D
var _hurt: Texture2D
var _facing: Vector3
var _pose: Pose = Pose.IDLE
var _walk_time: float = 0.0
var _idle_time: float = 0.0
var _hurt_timer: float = 0.0
var _auto_action: bool = false
var _auto_action_time: float = 0.0
var _auto_action_fps: float = 7.0
var _height: float
var _base_y: float
var _base_scale: Vector3

# Exploration owns these same Sprite3Ds. Restore its exact sheet and frame on exit.
var _original_texture: Texture2D
var _original_hframes: int
var _original_frame: int
var _original_flip: bool
var _original_pixel_size: float

func _init(sprite: Sprite3D, asset_stem: String, initial_facing: Vector3) -> void:
	_sprite = sprite
	_material = sprite.material_override as ShaderMaterial
	_original_texture = sprite.texture
	_original_hframes = sprite.hframes
	_original_frame = sprite.frame
	_original_flip = sprite.flip_h
	_original_pixel_size = sprite.pixel_size
	_base_y = sprite.position.y
	_base_scale = sprite.scale
	_height = sprite.pixel_size * _original_texture.get_height() if _original_texture != null else 1.45
	_facing = initial_facing.normalized()
	_idle_time = randf() * 4.0

	var prefix: String = "res://assets/sprites/" + asset_stem
	_idle = _load_texture(prefix + ".png")
	var is_hd_base: bool = (_idle != null and _idle.get_height() >= 256)
	_combat_idle = _filter_hd(_load_texture(prefix + "_combat_idle.png"), is_hd_base)
	_directional = _filter_hd(_load_texture(prefix + "_4dir.png"), is_hd_base)
	_walk = _filter_hd(_load_texture(prefix + "_walk.png"), is_hd_base)
	_attack = _filter_hd(_load_texture(prefix + "_attack.png"), is_hd_base)
	_cast = _filter_hd(_load_texture(prefix + "_cast.png"), is_hd_base)
	_hurt = _filter_hd(_load_texture(prefix + "_hurt.png"), is_hd_base)
	play_idle()

func play_idle() -> void:
	_pose = Pose.IDLE
	_auto_action = false
	# Prioritize dedicated combat stance -> Frame 0 of attack/cast sheet (weapon drawn & ready!) -> 4dir/idle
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
	_face(direction)
	_auto_action = false
	_pose = Pose.WALK
	_walk_time = 0.0
	_sprite.scale = _base_scale
	_sprite.position.y = _base_y
	if _walk != null:
		_set_sheet(_walk, _frame_count(_walk))
	else:
		_set_sheet(_idle if _idle != null else _original_texture, 1)
	_update_view(_sprite.get_viewport().get_camera_3d())

# The battle timeline owns attack frames so contact, hitstop and recovery share a clock.
func play_action(direction: Vector3, cast: bool) -> int:
	_face(direction)
	_auto_action = false
	# Fall back to _cast if _attack is absent (so Lyra & Mia also animate on basic attacks!)
	var sheet: Texture2D = _cast if (cast and _cast != null) else (_attack if _attack != null else _cast)
	if sheet == null:
		play_idle()
		return 0
	_pose = Pose.ACTION
	_sprite.scale = _base_scale
	_sprite.position.y = _base_y
	var frames: int = _frame_count(sheet)
	_set_sheet(sheet, frames)
	_update_view(_sprite.get_viewport().get_camera_3d())
	return frames

# Self-playing action for Ultimates where frames step automatically to the final pose
func play_action_auto(direction: Vector3, cast: bool, fps: float = CAST_FPS) -> int:
	var frames: int = play_action(direction, cast)
	if frames > 1:
		_auto_action = true
		_auto_action_time = 0.0
		_auto_action_fps = fps
	return frames

func set_action_frame(index: int) -> void:
	if _pose == Pose.ACTION:
		_set_frame(clampi(index, 0, _sprite.hframes - 1))

func play_hurt(duration: float = 0.28) -> void:
	_auto_action = false
	_hurt_timer = duration
	if _hurt != null:
		_set_sheet(_hurt, _frame_count(_hurt))
		_set_frame(0)
	elif _material != null:
		_material.set_shader_parameter(&"hit_flash", 0.85)

func update(delta: float, camera: Camera3D) -> void:
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		if _hurt != null and _sprite.hframes > 1:
			var frac: float = 1.0 - (_hurt_timer / 0.28)
			_set_frame(clampi(floori(frac * float(_sprite.hframes)), 0, _sprite.hframes - 1))
		elif _material != null:
			_material.set_shader_parameter(&"hit_flash", clampf(_hurt_timer / 0.28, 0.0, 1.0) * 0.85)
		if _hurt_timer <= 0.0:
			if _material != null:
				_material.set_shader_parameter(&"hit_flash", 0.0)
			play_idle()
		_update_view(camera)
		return
	if _pose == Pose.ACTION and _auto_action:
		_auto_action_time += delta
		var idx: int = mini(floori(_auto_action_time * _auto_action_fps), _sprite.hframes - 1)
		_set_frame(idx)
	elif _pose == Pose.WALK:
		_walk_time += delta
		if _walk != null:
			_set_frame(floori(_walk_time * WALK_FPS) % _sprite.hframes)
		else:
			var hop: float = absf(sin(_walk_time * 13.0))
			_sprite.position.y = _base_y + hop * 0.085
			_sprite.scale = Vector3(_base_scale.x * (1.0 - hop * 0.04), _base_scale.y * (1.0 + hop * 0.05), _base_scale.z)
	elif _pose == Pose.IDLE:
		_idle_time += delta
		var breath: float = sin(_idle_time * 4.4)
		_sprite.scale = Vector3(_base_scale.x * (1.0 - breath * 0.028), _base_scale.y * (1.0 + breath * 0.032), _base_scale.z)
		_sprite.position.y = _base_y + breath * 0.018
	_update_view(camera)

func restore_exploration() -> void:
	_auto_action = false
	_sprite.scale = _base_scale
	_sprite.position.y = _base_y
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
	_sprite.frame = 0
	_sprite.texture = texture
	_sprite.hframes = frames
	_sprite.pixel_size = _height / float(texture.get_height())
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

static func _frame_count(sheet: Texture2D) -> int:
	return maxi(1, roundi(float(sheet.get_width()) / float(sheet.get_height())))

static func _filter_hd(tex: Texture2D, is_hd_base: bool) -> Texture2D:
	if tex == null:
		return null
	if is_hd_base and tex.get_height() < 256:
		return null
	return tex
