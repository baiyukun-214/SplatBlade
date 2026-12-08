extends Node3D
class_name Hd2dHeroController

@export var max_speed := 4.6
@export var acceleration := 22.0
@export var friction := 26.0
@export var bridge_bounds_x := Vector2(-11.5, 11.5)
@export var bridge_bounds_z := Vector2(-2.1, 2.1)
@export var follower_lyra_path: NodePath
@export var follower_mia_path: NodePath

@onready var sprite: Sprite3D = $Sprite3D
@onready var footstep_dust: GPUParticles3D = get_node_or_null("FootstepDust") as GPUParticles3D
@onready var ash_shadow: MeshInstance3D = get_node_or_null("ContactShadow") as MeshInstance3D

var input_enabled := false
var _time := 0.0
var _walk_phase := 0.0
var _velocity := Vector3.ZERO
var _trail: Array[Vector3] = []
var _volume_shader: Shader

var _ash_idle_tex: Texture2D
var _ash_walk_tex: Texture2D
var _ash_mat: ShaderMaterial
var _ash_walk_frames := 6
var _ash_using_walk := false

var _followers: Array[Dictionary] = []

func _ready() -> void:
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader

	_ash_idle_tex = _load_tex("res://assets/sprites/hero_ash.png")
	_ash_walk_tex = _load_tex("res://assets/sprites/hero_ash_walk.png")
	_ash_walk_frames = _detect_frame_count(_ash_walk_tex)
	_ash_mat = _attach_volume_material(sprite, _ash_idle_tex, 1)
	_set_sprite_state(sprite, _ash_mat, _ash_idle_tex, 1)

	_register_follower(follower_lyra_path, "res://assets/sprites/hero_lyra.png", "res://assets/sprites/hero_lyra_walk.png", 10)
	_register_follower(follower_mia_path, "res://assets/sprites/hero_mia.png", "res://assets/sprites/hero_mia_walk.png", 20)

	for i in range(44):
		_trail.append(global_position - Vector3(float(i) * 0.08, 0.0, 0.0))

func _register_follower(node_path: NodePath, idle_path: String, walk_path: String, trail_idx: int) -> void:
	var node := get_node_or_null(node_path) as Node3D
	if node == null:
		return
	var sp := node.get_node_or_null("Sprite3D") as Sprite3D
	var sh := node.get_node_or_null("ContactShadow") as MeshInstance3D
	var idle_tex := _load_tex(idle_path)
	var walk_tex := _load_tex(walk_path)
	var mat := _attach_volume_material(sp, idle_tex, 1)
	_set_sprite_state(sp, mat, idle_tex, 1)
	_followers.append({
		"node": node,
		"sprite": sp,
		"shadow": sh,
		"mat": mat,
		"idle_tex": idle_tex,
		"walk_tex": walk_tex,
		"walk_frames": _detect_frame_count(walk_tex),
		"using_walk": false,
		"phase": float(trail_idx) * 0.35,
		"trail_idx": trail_idx,
	})

func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null

func _detect_frame_count(tex: Texture2D) -> int:
	if tex == null:
		return 1
	var tex_h: int = maxi(tex.get_height(), 1)
	return maxi(1, int(round(float(tex.get_width()) / float(tex_h))))

func _attach_volume_material(target_sprite: Sprite3D, tex: Texture2D, frames: int) -> ShaderMaterial:
	if target_sprite == null or _volume_shader == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = _volume_shader
	if tex != null:
		mat.set_shader_parameter("sprite_tex", tex)
	mat.set_shader_parameter("frame_count", float(frames))
	mat.set_shader_parameter("current_frame", 0.0)
	target_sprite.material_override = mat
	return mat

func _set_sprite_state(target_sprite: Sprite3D, mat: ShaderMaterial, tex: Texture2D, frames: int) -> void:
	if target_sprite == null or tex == null:
		return
	target_sprite.texture = tex
	target_sprite.hframes = frames
	target_sprite.frame = 0
	target_sprite.pixel_size = 1.45 / float(maxi(tex.get_height(), 64))
	if mat != null:
		mat.set_shader_parameter("sprite_tex", tex)
		mat.set_shader_parameter("frame_count", float(frames))
		mat.set_shader_parameter("current_frame", 0.0)

func _process(delta: float) -> void:
	_time += delta
	var dir := Vector2.ZERO
	if input_enabled:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	var desired_vel: Vector3 = Vector3(dir.x, 0.0, dir.y).normalized() * max_speed if dir.length_squared() > 0.001 else Vector3.ZERO
	var rate: float = acceleration if desired_vel.length_squared() > 0.001 else friction
	_velocity = _velocity.move_toward(desired_vel, rate * delta)

	var speed: float = _velocity.length()
	if footstep_dust != null:
		footstep_dust.emitting = speed > 0.45

	if speed > 0.08:
		global_position.x = clampf(global_position.x + _velocity.x * delta, bridge_bounds_x.x, bridge_bounds_x.y)
		global_position.z = clampf(global_position.z + _velocity.z * delta, bridge_bounds_z.x, bridge_bounds_z.y)
		if absf(_velocity.x) > 0.12:
			sprite.flip_h = _velocity.x < 0.0

		var speed_ratio: float = clampf(speed / max_speed, 0.25, 1.0)
		if _ash_walk_tex != null:
			if not _ash_using_walk:
				_ash_using_walk = true
				_set_sprite_state(sprite, _ash_mat, _ash_walk_tex, _ash_walk_frames)
			var target_fps: float = (10.5 if _ash_walk_frames >= 6 else 8.2) * speed_ratio
			_walk_phase += delta * target_fps
			var frame_idx: int = int(floor(_walk_phase)) % _ash_walk_frames
			sprite.frame = frame_idx
			if _ash_mat != null:
				_ash_mat.set_shader_parameter("current_frame", float(frame_idx))
			var stride_wave: float = sin(_walk_phase * PI * 2.0 / float(_ash_walk_frames) * 2.0)
			sprite.position.y = 0.72 + maxf(0.0, stride_wave) * 0.045 * speed_ratio
			sprite.scale = Vector3(1.0 - stride_wave * 0.025 * speed_ratio, 1.0 + stride_wave * 0.03 * speed_ratio, 1.0)
			if ash_shadow != null:
				var s: float = 1.0 - maxf(0.0, stride_wave) * 0.12 * speed_ratio
				ash_shadow.scale = Vector3(s, 1.0, s)
		else:
			sprite.position.y = 0.72 + absf(sin(_time * 12.0)) * 0.08

		var target_lean: float = -clampf(_velocity.x / max_speed, -1.0, 1.0) * 0.045
		sprite.rotation.z = lerpf(sprite.rotation.z, target_lean, 1.0 - exp(-12.0 * delta))
		_record_trail()
	else:
		if _ash_using_walk:
			_ash_using_walk = false
			_set_sprite_state(sprite, _ash_mat, _ash_idle_tex, 1)
		sprite.position.y = lerpf(sprite.position.y, 0.72 + sin(_time * 3.0) * 0.018, 1.0 - exp(-10.0 * delta))
		sprite.scale = sprite.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
		sprite.rotation.z = lerpf(sprite.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))
		if ash_shadow != null:
			ash_shadow.scale = ash_shadow.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))

	_update_followers(delta)

func _record_trail() -> void:
	if _trail.is_empty() or _trail[0].distance_to(global_position) > 0.14:
		_trail.push_front(global_position)
		if _trail.size() > 52:
			_trail.pop_back()

func _update_followers(delta: float) -> void:
	if _trail.is_empty():
		return
	for f in _followers:
		var node: Node3D = f["node"]
		var sp: Sprite3D = f["sprite"]
		var sh: MeshInstance3D = f["shadow"]
		var mat: ShaderMaterial = f["mat"]
		var trail_idx: int = f["trail_idx"]
		var target_pos: Vector3 = _trail[mini(trail_idx, _trail.size() - 1)]
		var prev_pos: Vector3 = node.global_position
		node.global_position = node.global_position.lerp(target_pos, 1.0 - exp(-7.5 * delta))

		if sp == null:
			continue
		var move_speed: float = node.global_position.distance_to(prev_pos) / maxf(delta, 0.001)
		var dx: float = node.global_position.x - prev_pos.x
		if absf(dx) > 0.003:
			sp.flip_h = dx < 0.0

		var walk_tex: Texture2D = f["walk_tex"]
		var walk_frames: int = f["walk_frames"]
		if move_speed > 0.22:
			var speed_ratio: float = clampf(move_speed / max_speed, 0.3, 1.0)
			if walk_tex != null:
				if not f["using_walk"]:
					f["using_walk"] = true
					_set_sprite_state(sp, mat, walk_tex, walk_frames)
				var fps: float = (10.2 if walk_frames >= 6 else 8.0) * speed_ratio
				f["phase"] = float(f["phase"]) + delta * fps
				var frame_idx: int = int(floor(float(f["phase"]))) % walk_frames
				sp.frame = frame_idx
				if mat != null:
					mat.set_shader_parameter("current_frame", float(frame_idx))
				var wave: float = sin(float(f["phase"]) * PI * 2.0 / float(walk_frames) * 2.0)
				sp.position.y = 0.70 + maxf(0.0, wave) * 0.04 * speed_ratio
				if sh != null:
					var sc: float = 1.0 - maxf(0.0, wave) * 0.10 * speed_ratio
					sh.scale = Vector3(sc, 1.0, sc)
			else:
				sp.position.y = 0.70 + absf(sin(_time * 11.5 + float(trail_idx))) * 0.065
		else:
			if f["using_walk"]:
				f["using_walk"] = false
				_set_sprite_state(sp, mat, f["idle_tex"], 1)
			sp.position.y = lerpf(sp.position.y, 0.70 + sin(_time * 3.0 + float(trail_idx)) * 0.018, 1.0 - exp(-10.0 * delta))
			if sh != null:
				sh.scale = sh.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
