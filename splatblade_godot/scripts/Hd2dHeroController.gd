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
var in_tactics := false
var _time := 0.0
var _walk_phase := 0.0
var _velocity := Vector3.ZERO
var _facing_dir := Vector3(-1.0, 0.0, 0.0) # World-space facing direction (default west along prologue bridge)
const SAMPLE_STEP := .135
var _trail_end := Vector3.ZERO
var _remainder := 0.
var _distance_since_reset := 0.
var _trail: Array[Vector3] = []
var _volume_shader: Shader

var _ash_idle_tex: Texture2D
var _ash_idle_frames := 1
var _ash_4dir_tex: Texture2D # 4 frames: 0=Front, 1=Back, 2=RightSide, 3=3/4Front
var _ash_walk_tex: Texture2D
var _ash_run_tex: Texture2D
var _ash_mat: ShaderMaterial
var _ash_walk_frames := 6
var _ash_run_frames := 6
var _ash_mode := "" # "idle", "4dir", "walk", "run"
var _terrain_mode := ""
const FOOT_RADIUS := 0.27
const STEP_LIMIT := 0.12
var _footprints: Array[Rect2] = []
var _mine: RedIronDepthsBuilder

var _followers: Array[Dictionary] = []
var _party_lantern_light: OmniLight3D
var _sfx: SfxManager
var _step_timer: float = 0.0

func _ready() -> void:
	_sfx = SfxManager.new()
	add_child(_sfx)
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader

	var raw_base: Texture2D = _load_tex("res://assets/sprites/hero_ash.png")
	var raw_idle_anim: Texture2D = _load_tex("res://assets/sprites/hero_ash_combat_idle.png")
	_ash_idle_tex = raw_idle_anim if (raw_idle_anim != null and raw_base != null and raw_idle_anim.get_height() == raw_base.get_height()) else raw_base
	_ash_idle_frames = _detect_frame_count(_ash_idle_tex)
	var raw_4dir: Texture2D = _load_tex("res://assets/sprites/hero_ash_4dir.png")
	var raw_walk: Texture2D = _load_tex("res://assets/sprites/hero_ash_walk.png")
	var raw_run: Texture2D = _load_tex("res://assets/sprites/hero_ash_run.png")
	# Use directional / walk / run sheets ONLY when their frame height strictly matches idle_tex
	_ash_4dir_tex = raw_4dir if (raw_4dir != null and _ash_idle_tex != null and TacticsSpriteAnimator.logical_height(raw_4dir) == _ash_idle_tex.get_height()) else null
	_ash_walk_tex = raw_walk if (raw_walk != null and _ash_idle_tex != null and TacticsSpriteAnimator.logical_height(raw_walk) == _ash_idle_tex.get_height()) else null
	_ash_run_tex = raw_run if (raw_run != null and _ash_idle_tex != null and TacticsSpriteAnimator.logical_height(raw_run) == _ash_idle_tex.get_height()) else null
	_ash_walk_frames = _detect_frame_count(_ash_walk_tex)
	_ash_run_frames = _detect_frame_count(_ash_run_tex)

	var init_tex: Texture2D = _ash_4dir_tex if _ash_4dir_tex != null else _ash_idle_tex
	var init_frames: int = 4 if _ash_4dir_tex != null else _ash_idle_frames
	_ash_mat = _attach_volume_material(sprite, init_tex, init_frames)
	_apply_ash_idle_or_4dir()

	# Warm lantern ground glow following the party (simulates Mia's handheld lantern grounding sprites onto cobblestone)
	_party_lantern_light = OmniLight3D.new()
	_party_lantern_light.position = Vector3(-0.35, 0.55, 0.36)
	_party_lantern_light.light_color = Color(1.0, 0.78, 0.42, 1.0)
	_party_lantern_light.light_energy = 1.10
	_party_lantern_light.omni_range = 4.2
	_party_lantern_light.omni_attenuation = 1.50
	_party_lantern_light.shadow_enabled = false
	add_child(_party_lantern_light)

	var env_root: Node = get_parent().get_parent() if (get_parent() != null and get_parent().get_parent() != null) else get_tree().current_scene
	if env_root != null:
		if env_root.get_node_or_null("WildernessEnvironment") != null:
			_terrain_mode = "wilderness"
		elif env_root.get_node_or_null("TownEnvironment") != null:
			_terrain_mode = "town"
		elif env_root.get_node_or_null("FrostlakeEnvironment") != null:
			_terrain_mode = "frostlake"
		elif env_root.has_node("TownInteriorController"):
			_terrain_mode = "interior"
		elif env_root.has_node("MineDepthsEnvironment"):
			_mine = env_root.get_node("MineDepthsEnvironment") as RedIronDepthsBuilder
			_terrain_mode = "mine_depths"
		elif env_root.get_node_or_null("FrostUnderbridgeEnvironment") != null:
			_terrain_mode = "frost_underbridge"
		elif env_root.get_node_or_null("RiftBellGalleryEnvironment") != null:
			_terrain_mode = "rift_bell_gallery"

	global_position.y = _sample_ground_y(global_position)

	_register_follower(follower_lyra_path, "res://assets/sprites/hero_lyra.png", "res://assets/sprites/hero_lyra_walk.png", 9)
	_register_follower(follower_mia_path, "res://assets/sprites/hero_mia.png", "res://assets/sprites/hero_mia_walk.png", 18)

	if _terrain_mode in ["wilderness", "mine_depths", "frost_underbridge", "rift_bell_gallery"]:
		for id:String in ["baldo","luna"]:
			if not GameState.party.get(id,{}).get("recruited",false):continue
			var path:=NodePath("../Hero"+id.capitalize())
			var tex:="res://assets/sprites/hero_"+id
			_register_follower(path,tex+".png",tex+"_walk.png",9*(_followers.size()+1))
		if _mine != null:
			for actor in get_parent().get_children():
				var body := actor.get_node_or_null("Sprite3D") as Sprite3D
				if body == null or not actor.visible: continue
				var coat := body.material_override as ShaderMaterial
				if coat:
					coat.set_shader_parameter("shaft_light",true)
					coat.set_shader_parameter("rim_strength",0.12)
		travel_to_landmark(global_position)
	else:
		reseed_follower_trail()

func _sample_ground_y(pos: Vector3) -> float:
	if _terrain_mode == "wilderness":
		return WildernessFrontierBuilder.get_ground_y(pos)
	elif _terrain_mode == "town":
		return RedIronTownBuilder.get_ground_y(pos)
	elif _terrain_mode == "mine_depths":
		return RedIronDepthsBuilder.get_ground_y(pos)
	elif _terrain_mode == "frost_underbridge":
		return FrostlakeUnderbridgeBuilder.get_ground_y(pos)
	elif _terrain_mode == "rift_bell_gallery":
		return RiftBellGalleryBuilder.get_ground_y(pos)
	return 0.0

# Both the leader and the trail use this floor plan. Register once when a prop is built.
func block_floor(center: Vector3, size: Vector2) -> void:
	_footprints.append(Rect2(Vector2(center.x, center.z) - size * 0.5, size).grow(FOOT_RADIUS))

func _is_pos_walkable(pos: Vector3) -> bool:
	var foot := Vector2(pos.x, pos.z)
	for obstacle in _footprints:
		if obstacle.has_point(foot):
			return false
	if _terrain_mode == "wilderness":
		return WildernessFrontierBuilder.is_walkable(pos)
	elif _terrain_mode == "town":
		return RedIronTownBuilder.is_walkable(pos)
	elif _terrain_mode == "frostlake":
		return FrostlakeVillageBuilder.is_walkable(pos)
	elif _terrain_mode == "mine_depths":
		return RedIronDepthsBuilder.is_walkable(pos) and (_mine == null or _mine.clear_of_props(foot, FOOT_RADIUS))
	elif _terrain_mode == "frost_underbridge":
		return FrostlakeUnderbridgeBuilder.is_walkable(pos)
	elif _terrain_mode == "rift_bell_gallery":
		return RiftBellGalleryBuilder.is_walkable(pos)
	return true

func _register_follower(node_path: NodePath, idle_path: String, walk_path: String, trail_idx: int) -> void:
	var node := get_node_or_null(node_path) as Node3D
	if node == null:
		return
	node.show()
	node.global_position.y = _sample_ground_y(node.global_position)
	var sp := node.get_node_or_null("Sprite3D") as Sprite3D
	var sh := node.get_node_or_null("ContactShadow") as MeshInstance3D
	var base_idle := _load_tex(idle_path)
	var anim_idle := _load_tex(idle_path.replace(".png", "_combat_idle.png"))
	var idle_tex: Texture2D = anim_idle if (anim_idle != null and base_idle != null and TacticsSpriteAnimator.logical_height(anim_idle) == base_idle.get_height()) else base_idle
	var idle_frames: int = _detect_frame_count(idle_tex)
	var raw_walk_tex := _load_tex(walk_path)
	var raw_run_tex := _load_tex(walk_path.replace("_walk.png", "_run.png"))
	var walk_tex: Texture2D = raw_walk_tex if (raw_walk_tex != null and idle_tex != null and TacticsSpriteAnimator.logical_height(raw_walk_tex) == TacticsSpriteAnimator.logical_height(idle_tex)) else null
	var run_tex: Texture2D = raw_run_tex if (raw_run_tex != null and idle_tex != null and TacticsSpriteAnimator.logical_height(raw_run_tex) == TacticsSpriteAnimator.logical_height(idle_tex)) else null
	var mat := _attach_volume_material(sp, idle_tex, idle_frames)
	_set_sprite_state(sp, mat, idle_tex, idle_frames)
	if sp != null:
		sp.flip_h = (_facing_dir.x < 0.0)
	_followers.append({
		"node": node,
		"slot": _followers.size(),
		"rest_y": 0.72,
		"sprite": sp,
		"shadow": sh,
		"mat": mat,
		"idle_tex": idle_tex,
		"idle_frames": idle_frames,
		"walk_tex": walk_tex,
		"walk_frames": _detect_frame_count(walk_tex),
		"run_tex": run_tex,
		"run_frames": _detect_frame_count(run_tex),
		"mode": "idle",
		"phase": float(trail_idx) * 0.35,
		"trail_idx": trail_idx,
	})

func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null

func _detect_frame_count(tex: Texture2D) -> int:
	return TacticsSpriteAnimator.sheet_frames(tex)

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
	target_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	target_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	var target_h: float = 1.62
	var logical_h: int = maxi(TacticsSpriteAnimator.logical_height(tex), 32)
	target_sprite.pixel_size = target_h / float(logical_h)
	target_sprite.set_meta("extra_top_y", 0.5 * TacticsSpriteAnimator.extra_top_pixels(tex) * target_sprite.pixel_size * target_sprite.scale.y)
	if mat != null:
		mat.set_shader_parameter("sprite_tex", tex)
		mat.set_shader_parameter("frame_count", float(frames))
		mat.set_shader_parameter("current_frame", 0.0)

func _apply_ash_idle_or_4dir() -> void:
	if _ash_4dir_tex != null:
		if _ash_mode != "4dir":
			_ash_mode = "4dir"
			_set_sprite_state(sprite, _ash_mat, _ash_4dir_tex, 4)
		_update_camera_relative_4dir()
	else:
		if _ash_mode != "idle":
			_ash_mode = "idle"
			_set_sprite_state(sprite, _ash_mat, _ash_idle_tex, _ash_idle_frames)
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var cam_right: Vector3 = cam.global_transform.basis.x
			cam_right.y = 0.0
			if cam_right.length_squared() > 0.001:
				sprite.flip_h = (_facing_dir.dot(cam_right.normalized()) < 0.0)
		else:
			sprite.flip_h = (_facing_dir.x < 0.0)
		if _ash_idle_frames > 1:
			var idle_idx: int = int(floor(_time * 5.2)) % _ash_idle_frames
			sprite.frame = idle_idx
			if _ash_mat != null:
				_ash_mat.set_shader_parameter("current_frame", float(idle_idx))

func _update_camera_relative_4dir() -> void:
	if _ash_4dir_tex == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.001:
		return
	cam_fwd = cam_fwd.normalized()
	var cam_right: Vector3 = cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var f_dot: float = _facing_dir.dot(cam_fwd)
	var r_dot: float = _facing_dir.dot(cam_right)
	var frame_idx: int = 3
	if f_dot < -0.60:
		# Character facing toward camera -> Front view
		frame_idx = 0
		sprite.flip_h = false
	elif f_dot > 0.60:
		# Character facing away from camera -> Back view (shows cloak back!)
		frame_idx = 1
		sprite.flip_h = false
	else:
		# Use rich 3/4 view (Frame 3) instead of skinny 90-degree side profile so Ash matches Lyra/Mia's volume
		frame_idx = 3
		sprite.flip_h = (r_dot < 0.0)

	sprite.frame = frame_idx
	if _ash_mat != null:
		_ash_mat.set_shader_parameter("current_frame", float(frame_idx))

func _process(delta: float) -> void:
	_time += delta
	if _party_lantern_light != null:
		_party_lantern_light.light_energy = 1.10 + sin(_time * 4.2) * 0.08
	if in_tactics:
		return

	var dir := Vector2.ZERO
	var sprinting: bool = false
	if not input_enabled or GameState.exploration_blocked():
		_velocity = Vector3.ZERO
	else:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		sprinting = Input.is_key_pressed(KEY_SHIFT)
		var touch_ui: Node = get_node_or_null("/root/MobileTouchOverlay")
		if touch_ui != null:
			var v_move: Vector2 = touch_ui.get("virtual_move") as Vector2
			if v_move.length_squared() > dir.length_squared():
				dir = v_move
			if bool(touch_ui.get("virtual_sprint")):
				sprinting = true

	# Move relative to current camera yaw so WASD stays intuitive even when orbiting!
	var world_dir := Vector3.ZERO
	if dir.length_squared() > 0.001:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var cf: Vector3 = -cam.global_transform.basis.z
			cf.y = 0.0
			cf = cf.normalized()
			var cr: Vector3 = cam.global_transform.basis.x
			cr.y = 0.0
			cr = cr.normalized()
			world_dir = (cr * dir.x - cf * dir.y).normalized()
		else:
			world_dir = Vector3(dir.x, 0.0, dir.y).normalized()
		_facing_dir = world_dir

	var cur_max_speed: float = max_speed * (1.42 if sprinting else 1.0)
	var desired_vel := world_dir * cur_max_speed * minf(1.0, dir.length())
	var rate: float = acceleration if desired_vel.length_squared() > 0.001 else friction
	_velocity = _velocity.move_toward(desired_vel, rate * delta)

	var before:=global_position
	var speed: float = _velocity.length()

	if speed > 0.08:
		# Substep large frames so a hitch cannot carry the party across a thin rail.
		var motion := _velocity * minf(delta, 0.16)
		var steps := maxi(1, ceili(motion.length() / STEP_LIMIT))
		var step := motion / float(steps)
		var foot := global_position
		for i in steps:
			var x := clampf(foot.x + step.x, bridge_bounds_x.x, bridge_bounds_x.y)
			var z := clampf(foot.z + step.z, bridge_bounds_z.x, bridge_bounds_z.y)
			if not is_zero_approx(step.x) and _is_pos_walkable(Vector3(x, foot.y, foot.z)):
				foot.x = x
			else:
				step.x = 0.0
				_velocity.x = 0.0
			if not is_zero_approx(step.z) and _is_pos_walkable(Vector3(foot.x, foot.y, z)):
				foot.z = z
			else:
				step.z = 0.0
				_velocity.z = 0.0
		global_position = foot
	speed=global_position.distance_to(before)/maxf(delta,.001)
	if footstep_dust != null:
		footstep_dust.emitting = speed > 0.45
	if speed > 0.45 and not in_tactics:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.24 if sprinting else 0.34
			if _sfx != null:
				_sfx.play_footstep_stone()
	else:
		_step_timer = 0.08

	var target_ground_y: float = _sample_ground_y(global_position)
	global_position.y = target_ground_y if _mine != null else lerpf(global_position.y, target_ground_y, 1.0 - exp(-18.0 * delta))

	if speed > 0.08:

		var cam := get_viewport().get_camera_3d()
		var cam_fwd: Vector3 = -cam.global_transform.basis.z if cam != null else Vector3(0.0, 0.0, -1.0)
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized()
		var cam_right: Vector3 = cam.global_transform.basis.x if cam != null else Vector3(1.0, 0.0, 0.0)
		cam_right.y = 0.0
		cam_right = cam_right.normalized()

		var f_dot: float = _facing_dir.dot(cam_fwd)
		var r_dot: float = _facing_dir.dot(cam_right)
		var speed_ratio: float = clampf(speed / max_speed, 0.25, 1.0)

		# Use 4-dir Front/Back sprite when walking straight toward/away from camera, else 6-frame walk / sprint run!
		var use_run: bool = sprinting and _ash_run_tex != null
		if _ash_4dir_tex != null and absf(f_dot) > 0.72:
			_apply_ash_idle_or_4dir()
			sprite.position.y = 0.72 + float(sprite.get_meta("extra_top_y", 0.0)) + absf(sin(_time * 12.0)) * 0.065 * speed_ratio
		elif use_run or _ash_walk_tex != null:
			var target_mode: String = "run" if use_run else "walk"
			var active_tex: Texture2D = _ash_run_tex if use_run else _ash_walk_tex
			var active_frames: int = _ash_run_frames if use_run else _ash_walk_frames
			if _ash_mode != target_mode:
				_ash_mode = target_mode
				_set_sprite_state(sprite, _ash_mat, active_tex, active_frames)
			sprite.flip_h = (r_dot < 0.0)
			var base_fps: float = 13.5 if use_run else (10.5 if active_frames >= 6 else 8.2)
			var target_fps: float = base_fps * clampf(speed / max_speed, 0.35, 1.35)
			_walk_phase += delta * target_fps
			var frame_idx: int = int(floor(_walk_phase)) % active_frames
			sprite.frame = frame_idx
			if _ash_mat != null:
				_ash_mat.set_shader_parameter("current_frame", float(frame_idx))
			var stride_wave: float = sin(_walk_phase * PI * 2.0 / float(active_frames) * 2.0)
			sprite.position.y = 0.72 + float(sprite.get_meta("extra_top_y", 0.0)) + maxf(0.0, stride_wave) * (0.055 if use_run else 0.045) * speed_ratio
			sprite.scale = Vector3(1.0 - stride_wave * 0.025 * speed_ratio, 1.0 + stride_wave * 0.03 * speed_ratio, 1.0)
			if ash_shadow != null:
				var s: float = 1.0 - maxf(0.0, stride_wave) * 0.12 * speed_ratio
				ash_shadow.scale = Vector3(s, 1.0, s)
		else:
			# Route A single-sheet HD-2D crisp procedural stride
			_apply_ash_idle_or_4dir()
			sprite.flip_h = (r_dot < 0.0)
			var hd_wave: float = absf(sin(_time * 13.5))
			sprite.position.y = 0.72 + float(sprite.get_meta("extra_top_y", 0.0)) + hd_wave * 0.068 * speed_ratio
			sprite.scale = Vector3(1.0 - hd_wave * 0.03 * speed_ratio, 1.0 + hd_wave * 0.038 * speed_ratio, 1.0)
			if ash_shadow != null:
				var s_hd: float = 1.0 - hd_wave * 0.14 * speed_ratio
				ash_shadow.scale = Vector3(s_hd, 1.0, s_hd)

		var target_lean: float = -clampf(r_dot, -1.0, 1.0) * 0.04 * speed_ratio
		sprite.rotation.z = lerpf(sprite.rotation.z, target_lean, 1.0 - exp(-12.0 * delta))
		_record_trail()
	else:
		_apply_ash_idle_or_4dir()
		sprite.position.y = lerpf(sprite.position.y, 0.72 + float(sprite.get_meta("extra_top_y", 0.0)) + sin(_time * 3.0) * 0.018, 1.0 - exp(-10.0 * delta))
		sprite.scale = sprite.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
		sprite.rotation.z = lerpf(sprite.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))
		if ash_shadow != null:
			ash_shadow.scale = ash_shadow.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))

	if _ash_mat: _ash_mat.set_shader_parameter("stride_lean",-sprite.rotation.z)
	_update_followers(delta)

func face_point(point: Vector3) -> void:
	var delta_pos := point - global_position
	delta_pos.y = 0.0
	if delta_pos.length_squared() > 0.001:
		_facing_dir = delta_pos.normalized()

func travel_to_landmark(destination: Vector3) -> void:
	global_position = destination
	global_position.y = _sample_ground_y(destination)
	_velocity = Vector3.ZERO
	var taken: Array[Vector3] = [global_position]
	for i in _followers.size():
		var actor := _followers[i]["node"] as Node3D
		var side := -1. if i%2==0 else 1.
		var row := 1. if i<2 else 2.
		var offset := Vector3(side*1.1,0,.58)*row
		var point := _free_slot(global_position,offset,taken)
		point.y = _sample_ground_y(point)
		actor.global_position = point
		taken.append(point)
	reseed_follower_trail()

func _has_ground(p:Vector3) -> bool:
	return p.x>=bridge_bounds_x.x and p.x<=bridge_bounds_x.y and p.z>=bridge_bounds_z.x and p.z<=bridge_bounds_z.y and _is_pos_walkable(p)

func _path_clear(a:Vector3,b:Vector3) -> bool:
	if not _has_ground(b):return false
	var steps:=ceili(a.distance_to(b)/.22)
	for i in range(1,steps):
		if not _has_ground(a.lerp(b,i/float(steps))):return false
	return true

func _free_slot(origin:Vector3,offset:Vector3,taken:Array[Vector3]) -> Vector3:
	# Fan out from the desired mark when the pier or the cliff cuts it off.
	for r in [1.,.74,1.35,1.85]:
		for j in 16:
			var angle:=ceilf(j*.5)*PI/8.*(-1. if j%2==1 else 1.)
			var p:=origin+offset.rotated(Vector3.UP,angle)*float(r)
			if not _path_clear(origin,p):continue
			var clear:=true
			for other in taken:
				if Vector2(p.x-other.x,p.z-other.z).length_squared()<.74:
					clear=false
					break
			if clear:return p
	return origin

# Preserve staged marks until the leader resumes walking.
func reseed_follower_trail() -> void:
	_trail.assign([global_position])
	_trail_end=global_position
	_remainder=0.
	_distance_since_reset=0.
	var from := global_position
	for follower in _followers:
		var actor := follower["node"] as Node3D
		follower.mark=actor.global_position
		var to := actor.global_position
		# The wide rift formation joins the spine from both sides simultaneously.
		if _terrain_mode=="wilderness":to=global_position
		var samples := int(follower["trail_idx"]) - (_trail.size() - 1)
		for i in range(1, samples + 1):
			_trail.append(from.lerp(to, float(i) / samples))
		from = to

func _record_trail() -> void:
	var start:=_trail_end
	var end:=global_position
	var segment:=Vector2(end.x-start.x,end.z-start.z).length()
	if segment<.00001:return
	if segment>4.:
		travel_to_landmark(end)
		return
	var next:=SAMPLE_STEP-_remainder
	while next<=segment:
		_trail.push_front(start.lerp(end,next/segment))
		if _trail.size()>52:_trail.pop_back()
		next+=SAMPLE_STEP
	_remainder=clampf(segment+SAMPLE_STEP-next,0.,SAMPLE_STEP)
	_trail_end=end
	_distance_since_reset+=segment

func _formation_target(f:Dictionary) -> Vector3:
	var index:=mini(int(f.trail_idx),_trail.size()-1)
	var alpha:=_remainder/SAMPLE_STEP
	var center:=_trail[index].lerp(_trail[maxi(0,index-1)],alpha)
	if _terrain_mode!="wilderness":return center
	# Spread on the north-south road. File back onto Ash's own footsteps on
	# east-west bridges. Look locally along the path so turns propagate backwards.
	var slot:int=f.slot
	var side:float=-1. if slot%2==0 else 1.
	var row:=1. if slot<2 else 2.
	var tangent:=_trail[maxi(0,index-7)]-_trail[mini(_trail.size()-1,index+3)]
	var breadth:=1. if tangent.length_squared()<.001 else smoothstep(.15,.94,absf(tangent.normalized().z))
	var offset:=Vector3.RIGHT*side*row*1.10*breadth
	var desired:=center+offset
	var ready:=smoothstep(0.,index*SAMPLE_STEP,_distance_since_reset)
	desired=(f.mark as Vector3).lerp(desired,ready)
	if _path_clear(center,desired):return desired
	for factor in [.72,.42,.18]:
		var closer:=center.lerp(desired,float(factor))
		if _path_clear(center,closer):return closer
	return center

func _safe_follow_step(start:Vector3,goal:Vector3,delta:float,index:int) -> Vector3:
	var step:=start.lerp(goal,1.-exp(-12.*delta))
	if _path_clear(start,step):return step
	# Rejoin the last reachable part of the recorded trail around inside corners.
	for i in range(maxi(0,index-4),_trail.size()):
		if _path_clear(start,_trail[i]):
			return start.move_toward(_trail[i],max_speed*1.55*delta)
	return start

func _update_followers(delta: float) -> void:
	if _trail.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var cam_right: Vector3 = cam.global_transform.basis.x if cam != null else Vector3(1.0, 0.0, 0.0)
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	for f: Dictionary in _followers:
		var node: Node3D = f["node"]
		var sp: Sprite3D = f["sprite"]
		var sh: MeshInstance3D = f["shadow"]
		var mat: ShaderMaterial = f["mat"]
		var trail_idx: int = f["trail_idx"]
		var target_pos: Vector3 = _formation_target(f)
		var prev_pos: Vector3 = node.global_position
		var next_xz: Vector3 = _safe_follow_step(prev_pos,target_pos,delta,trail_idx)
		var floor_y := _sample_ground_y(next_xz)
		next_xz.y = floor_y if _mine != null else lerpf(node.global_position.y, floor_y, 1.0 - exp(-16.0 * delta))
		node.global_position = next_xz

		if sp == null:
			continue
		var move_vec: Vector3 = node.global_position - prev_pos
		var move_speed: float = move_vec.length() / maxf(delta, 0.001)
		if absf(move_vec.dot(cam_right)) > .001:
			sp.flip_h = (move_vec.dot(cam_right) < 0.0)

		if mat:
			mat.set_shader_parameter("stride_lean",clampf(move_vec.dot(cam_right)/maxf(delta,.001)*.012,-.085,.085))
		var walk_tex: Texture2D = f["walk_tex"]
		var walk_frames: int = f["walk_frames"]
		var run_tex: Texture2D = f["run_tex"]
		var run_frames: int = f["run_frames"]
		var idle_frames: int = f["idle_frames"]
		if move_speed > 0.22:
			var speed_ratio: float = clampf(move_speed / max_speed, 0.3, 1.35)
			var use_run: bool = (move_speed > max_speed * 1.12) and (run_tex != null)
			var active_tex: Texture2D = run_tex if use_run else walk_tex
			var active_frames: int = run_frames if use_run else walk_frames
			var target_mode: String = "run" if use_run else "walk"
			if active_tex != null:
				if String(f["mode"]) != target_mode:
					f["mode"] = target_mode
					_set_sprite_state(sp, mat, active_tex, active_frames)
				var base_fps: float = 13.0 if use_run else (10.2 if active_frames >= 6 else 8.0)
				f["phase"] = float(f["phase"]) + delta * base_fps * clampf(speed_ratio, 0.35, 1.25)
				var frame_idx: int = int(floor(float(f["phase"]))) % active_frames
				sp.frame = frame_idx
				if mat != null:
					mat.set_shader_parameter("current_frame", float(frame_idx))
				var wave: float = sin(float(f["phase"]) * PI * 2.0 / float(active_frames) * 2.0)
				sp.position.y = f.rest_y + float(sp.get_meta("extra_top_y", 0.0)) + maxf(0.0, wave) * (0.05 if use_run else 0.04) * minf(speed_ratio, 1.0)
				if sh != null:
					var sc: float = 1.0 - maxf(0.0, wave) * 0.10 * minf(speed_ratio, 1.0)
					sh.scale = Vector3(sc, 1.0, sc)
			else:
				sp.position.y = f.rest_y + float(sp.get_meta("extra_top_y", 0.0)) + absf(sin(_time * 11.5 + float(trail_idx))) * 0.065
		else:
			if String(f["mode"]) != "idle":
				f["mode"] = "idle"
				_set_sprite_state(sp, mat, f["idle_tex"], idle_frames)
			if idle_frames > 1:
				var idle_idx: int = int(floor((_time + float(trail_idx) * 0.17) * 5.2)) % idle_frames
				sp.frame = idle_idx
				if mat != null:
					mat.set_shader_parameter("current_frame", float(idle_idx))
			sp.position.y = lerpf(sp.position.y, f.rest_y + float(sp.get_meta("extra_top_y", 0.0)) + sin(_time * 3.0 + float(trail_idx)) * 0.018, 1.0 - exp(-10.0 * delta))
			if sh != null:
				sh.scale = sh.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
