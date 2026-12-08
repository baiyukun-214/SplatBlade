class_name TacticsSpriteAnimator
extends RefCounted

enum Pose { IDLE, WALK, ACTION }

const WALK_FPS: float = 11.0
const ACTION_FPS: float = 14.0

var _sprite: Sprite3D
var _material: ShaderMaterial
var _idle: Texture2D
var _directional: Texture2D
var _walk: Texture2D
var _attack: Texture2D
var _cast: Texture2D
var _facing: Vector3
var _pose: Pose = Pose.IDLE
var _walk_time: float = 0.0
var _height: float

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
	_height = sprite.pixel_size * _original_texture.get_height() if _original_texture != null else 1.45
	_facing = initial_facing.normalized()
	var prefix: String = "res://assets/sprites/" + asset_stem
	_idle = _load_texture(prefix + ".png")
	_directional = _load_texture(prefix + "_4dir.png")
	_walk = _load_texture(prefix + "_walk.png")
	_attack = _load_texture(prefix + "_attack.png")
	_cast = _load_texture(prefix + "_cast.png")
	play_idle()

func play_idle() -> void:
	_pose = Pose.IDLE
	if _directional != null:
		_set_sheet(_directional, 4)
	else:
		_set_sheet(_idle if _idle != null else _original_texture, 1)
	_update_view(_sprite.get_viewport().get_camera_3d())

func play_walk(direction: Vector3) -> void:
	_face(direction)
	if _walk == null:
		play_idle()
		return
	_pose = Pose.WALK
	_walk_time = 0.0
	_set_sheet(_walk, _frame_count(_walk))
	_update_view(_sprite.get_viewport().get_camera_3d())

# The battle timeline owns attack frames so contact, hitstop and recovery share a clock.
func play_action(direction: Vector3, cast: bool) -> int:
	_face(direction)
	var sheet: Texture2D = _cast if cast and _cast != null else _attack
	if sheet == null:
		play_idle()
		return 0
	_pose = Pose.ACTION
	var frames: int = _frame_count(sheet)
	_set_sheet(sheet, frames)
	_update_view(_sprite.get_viewport().get_camera_3d())
	return frames

func set_action_frame(index: int) -> void:
	if _pose == Pose.ACTION:
		_set_frame(clampi(index, 0, _sprite.hframes - 1))

func update(delta: float, camera: Camera3D) -> void:
	if _pose == Pose.WALK:
		_walk_time += delta
		_set_frame(floori(_walk_time * WALK_FPS) % _sprite.hframes)
	_update_view(camera)

func restore_exploration() -> void:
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
	if _pose == Pose.IDLE and _directional != null:
		var towards: Vector3 = Vector3(basis.z.x, 0.0, basis.z.z).normalized()
		var front: float = _facing.dot(towards)
		# Front, three-quarter front, profile and back. The side artwork faces right.
		var frame: int = 2
		if front >= 0.92388: # cos(22.5°)
			frame = 0
			flip = false
		elif front >= 0.38268: # cos(67.5°)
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
	# Sprite3D provides the atlas UVs. The volume shader uses these same indices for shading.
	_sprite.frame = frame
	if _material != null:
		_material.set_shader_parameter(&"current_frame", float(frame))

static func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null

static func _frame_count(sheet: Texture2D) -> int:
	return maxi(1, roundi(float(sheet.get_width()) / float(sheet.get_height())))
