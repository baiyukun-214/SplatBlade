extends Node3D
class_name WildernessController

# Controls the Free-Roam Wilderness Frontier (苍穹裂谷 · 野外荒原):
# - Entrance Astral Checkpoint Node (walk past -> full party HP/SP restore + Auto-Save)
# - 3 Distinct Roaming Monster Archetypes with 6-frame walk cycles, ContactShadow, FootstepDust,
#   and Patrol -> Idle -> Turn AI (Raider, Frost Wraith, Obsidian Magma Golem)
# - 2 Harvestable Material Veins (Star Iron & Dragon Scale Shards)
# - Colossal World Boss: True 3D Articulated Astral Elder Dragon Valhara (苍穹星龙·瓦尔哈拉)

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _volume_shader: Shader
var _shadow_shader: Shader

var _mobs: Array[Dictionary] = []
const Resonator := preload("res://scripts/RiftResonator.gd")
var _hub := Resonator.new()
var _at_hub := false
const Skiff := preload("res://scripts/RiftSkiff.gd")
var _skiff: Skiff
var _at_skiff := false
var _veins: Array[Dictionary] = []
var _dragon_node: Node3D
var _dragon_3d: AstralDragon3D
var _nearest_mob: Dictionary = {}
var _nearest_vein: Dictionary = {}
var _near_dragon: bool = false
var _was_near_dragon: bool = false
var _near_bell_gallery: bool = false
const BELL_GALLERY_ENTRY := Vector3(6.6, 0.0, 2.35)
var _busy: bool = false
var _time: float = 0.0

var _ui_layer: CanvasLayer
var _field := preload("res://scripts/FieldHud.gd").new()

func _ready() -> void:
	GameState.current_scene = "res://scenes/world/act_wilderness_frontier.tscn"
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_sfx = SfxManager.new()
	add_child(_sfx)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	if _hero != null:
		_hero.input_enabled = true

	# 1. Entrance Astral Checkpoint Node (Auto-Save + Full Party Heal!)
	var cp: AstralCheckpointNode = AstralCheckpointNode.new()
	cp.setup(_hero, "苍穹裂谷·星辉石碑", Vector3(-2.82, 0.0, 5.2))
	cp.trigger_offset=Vector3.RIGHT*2.82
	add_child(cp)

	# 2. Roaming Material-Farming Mob Packs (3 distinct archetypes with animated walk cycles)
	_spawn_mob_packs()

	# 3. Harvestable Crystal/Ore Veins
	_spawn_material_veins()

	# 4. Colossal 3D Articulated Astral Elder Dragon Valhara on the Northern Altar
	_spawn_elder_dragon()
	_spawn_bell_gallery_entry()

	_build_hud()
	if GameState.skiff_available() or GameState.flags.has("rift_skiff"):
		_skiff=Skiff.new()
		add_child(_skiff)
	if GameState.returning_to_rift:
		GameState.returning_to_rift=false
		_hero.travel_to_landmark(WildernessFrontierBuilder.safe_landing(GameState.wilderness_return_pos))

func _detect_frames(tex: Texture2D) -> int:
	if tex == null:
		return 1
	var h: int = maxi(tex.get_height(), 1)
	return maxi(1, int(round(float(tex.get_width()) / float(h))))

func _make_mob_dust(is_frost: bool) -> GPUParticles3D:
	var dust: GPUParticles3D = GPUParticles3D.new()
	dust.position = Vector3(0.0, 0.08, 0.0)
	dust.amount = 12
	dust.lifetime = 0.48
	dust.emitting = false
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.22
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 55.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.72
	pm.gravity = Vector3(0.0, 0.15 if is_frost else -0.45, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.15
	dust.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.55, 0.90, 1.0, 0.78) if is_frost else Color(0.76, 0.72, 0.66, 0.68)
	if is_frost:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = mat
	dust.draw_pass_1 = q
	return dust

func _pick_patrol_target(origin: Vector3, radius: float) -> Vector3:
	for _attempt: int in range(12):
		var angle: float = randf() * TAU
		var dist: float = randf_range(radius * 0.35, radius)
		var cand: Vector3 = origin + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist * 0.72)
		cand.x = clampf(cand.x, -16.2, 16.2)
		cand.z = clampf(cand.z, -5.0, 3.8)
		# Keep roaming mobs strictly inside walkable courtyards and off the Dragon Altar dais
		if WildernessFrontierBuilder.is_walkable(cand) and Vector2(cand.x, cand.z).distance_to(WildernessFrontierBuilder.ALTAR_CENTER) > WildernessFrontierBuilder.ALTAR_OUTER_R + 0.6:
			cand.y = WildernessFrontierBuilder.get_ground_y(cand)
			return cand
	var fallback: Vector3 = origin
	fallback.y = WildernessFrontierBuilder.get_ground_y(fallback)
	return fallback

func _spawn_mob_packs() -> void:
	for m: Dictionary in _mobs:
		var n: Node3D = m.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			n.queue_free()
	_mobs.clear()

	# [id, display_name, origin, idle_path, walk_path, radius, height_m, move_speed, archetype, is_hover]
	var defs: Array = [
		["pack_west", "荒原星蚀游骑", Vector3(-12.5, 0.0, 1.6), "res://assets/sprites/enemy_raider.png", "res://assets/sprites/enemy_raider_walk.png", 2.8, 1.52, 1.75, "raider", false],
		["pack_east", "裂谷霜晶灵", Vector3(12.2, 0.0, 0.6), "res://assets/sprites/enemy_frost_wraith.png", "res://assets/sprites/enemy_frost_wraith_walk.png", 2.8, 1.54, 1.95, "wraith", true],
		["pack_mid", "荒原熔岩巨傀", Vector3(-11.8, 0.0, -3.2), "res://assets/sprites/enemy_golem.png", "res://assets/sprites/enemy_golem_walk.png", 2.2, 1.84, 1.15, "golem", false],
	]
	for d: Array in defs:
		var root: Node3D = Node3D.new()
		root.name = str(d[0])
		var start_pos: Vector3 = d[2] as Vector3
		start_pos.y = WildernessFrontierBuilder.get_ground_y(start_pos)
		root.position = start_pos
		add_child(root)

		var archetype: String = str(d[8])
		var is_hover: bool = bool(d[9])
		var height_m: float = float(d[6])

		# Contact Shadow
		var shadow: MeshInstance3D = MeshInstance3D.new()
		var sh_m: PlaneMesh = PlaneMesh.new()
		sh_m.size = Vector2(1.45, 0.96) if archetype == "golem" else Vector2(1.05, 0.72)
		if _shadow_shader != null:
			var sh_mat: ShaderMaterial = ShaderMaterial.new()
			sh_mat.shader = _shadow_shader
			sh_m.material = sh_mat
		shadow.mesh = sh_m
		shadow.position = Vector3(0.0, 0.025, 0.0)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shadow)

		# Subtle icy hover rune ring for Frost Wraith
		if is_hover:
			var ring: MeshInstance3D = MeshInstance3D.new()
			var tm: TorusMesh = TorusMesh.new()
			tm.inner_radius = 0.42
			tm.outer_radius = 0.50
			var rmat: StandardMaterial3D = StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.albedo_color = Color(0.50, 0.92, 1.0, 0.55)
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			tm.material = rmat
			ring.mesh = tm
			ring.scale = Vector3(1.0, 0.18, 1.0)
			ring.position = Vector3(0.0, 0.05, 0.0)
			root.add_child(ring)

		# Footstep Dust / Frost Mist
		var dust: GPUParticles3D = _make_mob_dust(is_hover)
		root.add_child(dust)

		var idle_tex: Texture2D = load(str(d[3])) as Texture2D if ResourceLoader.exists(str(d[3])) else null
		var walk_tex: Texture2D = load(str(d[4])) as Texture2D if ResourceLoader.exists(str(d[4])) else null
		var walk_frames: int = _detect_frames(walk_tex)

		var sp: Sprite3D = Sprite3D.new()
		var base_y: float = height_m * 0.50 + (0.14 if is_hover else 0.0)
		sp.position = Vector3(0.0, base_y, 0.0)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var mat: ShaderMaterial = null
		if idle_tex != null:
			sp.texture = idle_tex
			sp.pixel_size = height_m / float(maxi(idle_tex.get_height(), 64))
			if _volume_shader != null:
				mat = ShaderMaterial.new()
				mat.shader = _volume_shader
				mat.set_shader_parameter("sprite_tex", idle_tex)
				mat.set_shader_parameter("frame_count", 1.0)
				mat.set_shader_parameter("current_frame", 0.0)
				sp.material_override = mat
		root.add_child(sp)


		var init_target: Vector3 = _pick_patrol_target(start_pos, float(d[5]))
		_mobs.append({
			"id": str(d[0]),
			"name": str(d[1]),
			"archetype": archetype,
			"is_hover": is_hover,
			"node": root,
			"sprite": sp,
			"shadow": shadow,
			"dust": dust,
			"mat": mat,
			"idle_tex": idle_tex,
			"walk_tex": walk_tex,
			"walk_frames": walk_frames,
			"height_m": height_m,
			"base_y": base_y,
			"origin": start_pos,
			"radius": float(d[5]),
			"speed": float(d[7]),
			"ai_state": "walk",
			"state_timer": randf_range(0.6, 1.8),
			"target_pos": init_target,
			"using_walk": false,
			"anim_phase": randf() * 6.0,
		})

func _set_mob_tex(m: Dictionary, use_walk: bool) -> void:
	var sp: Sprite3D = m["sprite"] as Sprite3D
	var mat: ShaderMaterial = m["mat"] as ShaderMaterial
	var tex: Texture2D = (m["walk_tex"] if use_walk else m["idle_tex"]) as Texture2D
	if sp == null or tex == null:
		return
	var frames: int = int(m["walk_frames"]) if use_walk else 1
	sp.texture = tex
	sp.hframes = frames
	sp.frame = 0
	sp.pixel_size = float(m["height_m"]) / float(maxi(tex.get_height(), 64))
	if mat != null:
		mat.set_shader_parameter("sprite_tex", tex)
		mat.set_shader_parameter("frame_count", float(frames))
		mat.set_shader_parameter("current_frame", 0.0)
	m["using_walk"] = use_walk

func _spawn_material_veins() -> void:
	for i in 2:
		var root := Resonator.new()
		add_child(root)
		root.build(i)
		var id := "vein_iron" if i==0 else "vein_scale"
		var rewards := {"star_iron":2} if i==0 else {"dragon_scale":1,"frost_core":1}
		_veins.append({"id":id,"node":root,"rewards":rewards,"collected":GameState.flags.get("rift_"+id,false)})
	add_child(_hub)
	_hub.build(2)
	_refresh_devices()

func _refresh_devices() -> void:
	for v in _veins:
		var west: bool=v.id=="vein_iron"
		var beacon: bool=GameState.flags.get("rift_beacon","")==("flare" if west else "lantern")
		v.node.refresh(GameState.rift_powered(west),not v.collected,beacon)
	_hub.refresh(GameState.flags.get("rift_aligned",false))
	var causeway := get_node("../WildernessEnvironment") as WildernessFrontierBuilder
	causeway.illuminate(GameState.rift_powered(true),GameState.rift_powered(false),GameState.flags.get("rift_aligned",false))

func _sound(index: int) -> void:
	_veins[index].node.pulse()
	if index==0: _sfx.play_anvil_forge()
	else: _sfx.play_turn_chime()

func _open_echo() -> void:
	var west := GameState.rift_powered(true)
	var east := GameState.rift_powered(false)
	if not west or not east:
		if west:
			_field.objective("星铁已亮   ·   还差冰晶","往东过桥，拨动蓝旗旁的冰晶仪。")
		elif east:
			_field.objective("冰晶已亮   ·   还差星铁","往西过桥，启动红旗下的星铁绞轮。")
		else:
			_field.objective("星盘上有两道空槽","西边刻着绞轮，东边刻着一块六棱冰晶。")
		return
	_busy=true
	_hero.input_enabled=false
	var eye := _camera_rig.camera.global_position
	var focus:Vector3=_camera_rig._current_look
	_camera_rig.start_cinematic_override(eye,focus)
	var shot := create_tween()
	shot.tween_method(func(t:float):
		_camera_rig.set_cinematic_pose(eye.lerp(Vector3(2.45,6.8,6.44),t),focus.lerp(Vector3(0.,.13,2.02),t))
	,0.,1.,.55).set_trans(Tween.TRANS_SINE)
	_hub.begin_notes()
	var panel := preload("res://scripts/RiftEcho.gd").new()
	_ui_layer.add_child(panel)
	panel.sounded.connect(_sound)
	panel.sounded.connect(_hub.note)
	var solved: bool=await panel.finished
	shot.kill()
	_camera_rig.end_cinematic_override()
	_hub.end_notes()
	if solved and not GameState.flags.get("rift_aligned",false):
		GameState.flags["rift_aligned"]=true
		GameState.add_materials({"dragon_scale":2})
		_refresh_devices()
		_hub.pulse()
		_sfx.play_rail_signal()
		_field.objective("双岛星盘   ·   合印","古龙晶鳞 ×2   ·   "+GameState.rift_echo_effect())
		GameState.auto_save("双岛合印",true)
	_hero.input_enabled=true
	_busy=false

func _light_beacon(v: Dictionary) -> void:
	if GameState.flags.has("rift_beacon") or v.id != GameState.rift_beacon_target(): return
	_busy=true
	_hero.input_enabled=false
	var west: bool=v.id=="vein_iron"
	var answer := "flare" if west else "lantern"
	var harbor := (v.node as Resonator).open_harbor()
	var eye := _camera_rig.camera.global_position
	var focus := _camera_rig._current_look
	var bay := harbor.global_position+Vector3(-6.7 if west else 6.7,.34,-1.9)
	_camera_rig.start_cinematic_override(eye,focus)
	var shot := create_tween()
	shot.tween_method(func(t:float):
		_camera_rig.set_cinematic_pose(eye.lerp(bay+Vector3(0,3.85,13.9),t),focus.lerp(bay,t))
	,0.,1.,.67).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_story_mgr.dialogue_fx_requested.connect(harbor.cue)
	_sound(0 if west else 1)
	_story_mgr.start_story("res://data/story/rift_beacon_"+answer+".json")
	await _story_mgr.sequence_finished
	_story_mgr.dialogue_fx_requested.disconnect(harbor.cue)
	shot.kill()
	_camera_rig.end_cinematic_override(true)
	GameState.flags["rift_beacon"]=answer
	_refresh_devices()
	GameState.auto_save("海岸回信",true)
	_field.objective("余烬航标   ·   龙契伤害 +12" if west else "归航灯芯   ·   龙契治疗 +15","信物已嵌入龙契。下次召唤时自动生效。")
	_hero.input_enabled=true
	_busy=false

func _spawn_elder_dragon() -> void:
	_dragon_node = Node3D.new()
	_dragon_node.name = "ElderDragonValhara"
	_dragon_node.position = Vector3(0.0, WildernessFrontierBuilder.ALTAR_TOP_Y, -10.2)
	add_child(_dragon_node)

	# Grounded Contact Shadow on the Dragon Altar dais
	var d_shadow: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(4.6, 3.2)
	if _shadow_shader != null:
		var sh_mat: ShaderMaterial = ShaderMaterial.new()
		sh_mat.shader = _shadow_shader
		sh_m.material = sh_mat
	d_shadow.mesh = sh_m
	d_shadow.position = Vector3(0.0, 0.04, 0.0)
	d_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dragon_node.add_child(d_shadow)

	# HD-2D High-Res Astral Elder Dragon Boss
	_dragon_3d = AstralDragon3D.new()
	_dragon_3d.name = "AstralDragon3D"
	_dragon_3d.dragon_scale = 1.08
	_dragon_3d.hover_height = 2.68
	_dragon_node.add_child(_dragon_3d)

func _spawn_bell_gallery_entry() -> void:
	var root := Node3D.new()
	root.name = "BellGalleryEntryPost"
	root.position = BELL_GALLERY_ENTRY
	add_child(root)
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.10
	cyl.height = 1.55
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("8c6f42")
	pmat.metallic = 0.55
	cyl.material = pmat
	post.mesh = cyl
	post.position = Vector3(0.0, 0.78, 0.0)
	root.add_child(post)
	var bell := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.11
	bc.bottom_radius = 0.20
	bc.height = 0.34
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("d8b062")
	bmat.metallic = 0.65
	bmat.emission_enabled = true
	bmat.emission = Color("ffd980")
	bmat.emission_energy_multiplier = 0.45
	bc.material = bmat
	bell.mesh = bc
	bell.position = Vector3(0.0, 1.58, 0.0)
	root.add_child(bell)
	var lbl := Label3D.new()
	lbl.text = "悬钟底层 · 浮岛检修廊"
	lbl.position = Vector3(0.0, 2.08, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.outline_size = 7
	lbl.pixel_size = 0.0085
	lbl.modulate = Color("ffe39c")
	lbl.no_depth_test = true
	if font_resource != null:
		lbl.font = font_resource
	root.add_child(lbl)

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 12
	add_child(_ui_layer)

	_ui_layer.add_child(_field)
	_field.prompt.pressed.connect(_interact)

func _update_mobs(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var cam_right: Vector3 = cam.global_transform.basis.x if cam != null else Vector3(1.0, 0.0, 0.0)
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	for m: Dictionary in _mobs:
		var n: Node3D = m["node"] as Node3D
		var sp: Sprite3D = m["sprite"] as Sprite3D
		var sh: MeshInstance3D = m["shadow"] as MeshInstance3D
		var dust: GPUParticles3D = m["dust"] as GPUParticles3D
		var mat: ShaderMaterial = m["mat"] as ShaderMaterial
		var base_y: float = float(m["base_y"])
		var is_hover: bool = bool(m["is_hover"])
		var archetype: String = str(m["archetype"])

		if str(m["ai_state"]) == "idle":
			if bool(m["using_walk"]):
				_set_mob_tex(m, false)
			if dust != null:
				dust.emitting = is_hover
			var bob_amp: float = 0.08 if is_hover else 0.02
			var bob_freq: float = 2.6 if is_hover else 3.0
			sp.position.y = lerpf(sp.position.y, base_y + sin(_time * bob_freq + float(m["anim_phase"])) * bob_amp, 1.0 - exp(-10.0 * delta))
			sp.scale = sp.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
			if sh != null:
				sh.scale = sh.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))

			m["state_timer"] = float(m["state_timer"]) - delta
			if float(m["state_timer"]) <= 0.0:
				m["target_pos"] = _pick_patrol_target(m["origin"] as Vector3, float(m["radius"]))
				m["ai_state"] = "walk"
		else:
			var target: Vector3 = m["target_pos"] as Vector3
			var to_target: Vector3 = target - n.position
			to_target.y = 0.0
			var dist: float = to_target.length()
			if dist < 0.25:
				m["ai_state"] = "idle"
				m["state_timer"] = randf_range(1.1, 2.4)
				continue

			var move_dir: Vector3 = to_target / dist
			var step: float = minf(dist, float(m["speed"]) * delta)
			var candidate := n.position+move_dir*step
			if not WildernessFrontierBuilder.is_walkable(candidate):
				m["ai_state"]="idle"
				m["state_timer"]=.4
				continue
			n.position=candidate
			var target_y: float = WildernessFrontierBuilder.get_ground_y(n.position)
			n.position.y = lerpf(n.position.y, target_y, 1.0 - exp(-16.0 * delta))

			# Flip sprite relative to camera right axis
			sp.flip_h = (move_dir.dot(cam_right) < 0.0)

			if not bool(m["using_walk"]) and m["walk_tex"] != null:
				_set_mob_tex(m, true)
			if dust != null:
				dust.emitting = true

			var frames: int = int(m["walk_frames"])
			var fps: float = 7.0 if archetype == "golem" else (9.8 if archetype == "raider" else 8.4)
			m["anim_phase"] = float(m["anim_phase"]) + delta * fps
			var frame_idx: int = int(floor(float(m["anim_phase"]))) % maxi(frames, 1)
			sp.frame = frame_idx
			if mat != null:
				mat.set_shader_parameter("current_frame", float(frame_idx))

			if is_hover:
				sp.position.y = base_y + sin(_time * 4.2 + float(m["anim_phase"]) * 0.25) * 0.09
			else:
				var stride_wave: float = sin(float(m["anim_phase"]) * PI * 2.0 / float(maxi(frames, 1)) * 2.0)
				var lift: float = 0.032 if archetype == "golem" else 0.052
				sp.position.y = base_y + maxf(0.0, stride_wave) * lift
				var squash: float = 0.038 if archetype == "golem" else 0.025
				sp.scale = Vector3(1.0 - stride_wave * squash, 1.0 + stride_wave * squash, 1.0)
				if sh != null:
					var s: float = 1.0 - maxf(0.0, stride_wave) * 0.12
					sh.scale = Vector3(s, 1.0, s)

func _process(delta: float) -> void:
	_time += delta
	_update_mobs(delta)

	if _busy or _hero == null or not _hero.input_enabled or GameState.exploration_blocked():
		_field.prompt.hide()
		return

	# Check proximity to Elder Dragon Boss
	_near_dragon = _hero.global_position.distance_to(_dragon_node.global_position) < 6.0
	if _near_dragon and not _was_near_dragon and _dragon_3d != null:
		_dragon_3d.play_roar(1.1)
		_sfx.play_dragon_call()
	_was_near_dragon = _near_dragon

	if _near_dragon:
		_nearest_mob = {}
		_nearest_vein = {}
		_field.offer("再战  ·  瓦尔哈拉" if GameState.flags.get("wild_dragon_defeated",false) else "回应  ·  星穹古龙")
		return

	_at_skiff=_skiff!=null and GameState.skiff_available() and _hero.global_position.distance_to(_skiff.global_position)<2.95
	if _at_skiff:
		_field.offer("还船  ·  露娜和白羽")
		return
	_at_hub=not GameState.flags.get("rift_aligned",false) and _hero.global_position.distance_to(_hub.global_position)<1.78
	_near_bell_gallery = _hero.global_position.distance_to(BELL_GALLERY_ENTRY) < 1.95
	_nearest_vein={}
	_nearest_mob={}
	if _at_hub:
		_field.offer("奏出三响  ·  双岛星盘" if GameState.rift_powered(true) and GameState.rift_powered(false) else "查看  ·  双岛星盘")
		return
	if _near_bell_gallery:
		_field.offer("下探  ·  悬钟底层（浮岛检修廊）")
		return
	for v in _veins:
		if _hero.global_position.distance_to(v.node.global_position)>2.64: continue
		var west: bool=v.id=="vein_iron"
		var message := ""
		if v.id==GameState.rift_beacon_target():
			message="点燃  ·  引航火" if west else "借灯  ·  接渡船回家"
		elif not v.collected:
			if GameState.rift_powered(west): message="采集  ·  星陨铁" if west else "采集  ·  晶鳞"
			else: message="启动  ·  星铁绞轮" if west else "拨动  ·  冰晶仪"
		if message!="":
			_nearest_vein=v
			_field.offer(message)
			return

	# Check proximity to Roaming Mob Packs
	_nearest_mob = {}
	for m: Dictionary in _mobs:
		if _hero.global_position.distance_to((m["node"] as Node3D).global_position) < 2.6:
			_nearest_mob = m
			break
	if not _nearest_mob.is_empty():
		_field.offer("迎战  ·  " + str(_nearest_mob["name"]))
	else:
		_field.prompt.hide()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.exploration_blocked():
		return
	if _busy:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if not OS.is_debug_build() and ke.physical_keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7]:
				return
			if ke.physical_keycode == KEY_F1:
				get_tree().change_scene_to_file("res://scenes/world/m0_border_bridge.tscn")
				return
			elif ke.physical_keycode == KEY_F2:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
				return
			elif ke.physical_keycode == KEY_F4:
				get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
				return
			elif ke.physical_keycode == KEY_F5:
				get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
				return
			elif ke.physical_keycode == KEY_R:
				_spawn_mob_packs()
				_sfx.play_ui_confirm()
				_field.say("裂谷的魔物再次聚集了。")
				return
			if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE:
				_interact()

func _interact() -> void:
	if _busy or not _field.prompt.visible or GameState.exploration_blocked() or not _hero.input_enabled: return
	_field.prompt.hide()
	_field.notice.hide()
	if _near_dragon:
		if GameState.flags.get("wild_dragon_defeated",false) and GameState.flags.has("rift_answer"):
			_enter_wilderness_battle("dragon_boss")
		else:
			_open_vow()
	elif _at_skiff:
		_return_skiff()
	elif _at_hub:
		_open_echo()
	elif _near_bell_gallery:
		_enter_bell_gallery()
	elif not _nearest_vein.is_empty():
		if _nearest_vein.id==GameState.rift_beacon_target(): _light_beacon(_nearest_vein)
		elif not _nearest_vein.collected: _collect_vein(_nearest_vein)
	elif not _nearest_mob.is_empty():
		_enter_wilderness_battle("mob")

func _return_skiff() -> void:
	if not GameState.skiff_available():return
	_busy=true
	_hero.input_enabled=false
	_sfx.play_lake_note(1)
	var start:=_camera_rig.camera.global_position
	var initial:=_camera_rig._current_look
	var eye:=_skiff.global_position+Vector3(.62,2.48,4.74)
	var focus:=_skiff.global_position+Vector3(-.16,.99,0.)
	_camera_rig.start_cinematic_override(start,initial)
	var move:=create_tween()
	move.tween_method(func(t:float):
		_camera_rig.set_cinematic_pose(start.lerp(eye,t),initial.lerp(focus,t))
	,0.,1.,.76).set_trans(Tween.TRANS_SINE)
	var panel:=preload("res://scripts/RiftVow.gd").new()
	panel.skiff=true
	_ui_layer.add_child(panel)
	panel.modulate.a=0.
	create_tween().tween_property(panel,"modulate:a",1.,.38)
	var gift:String=await panel.answered
	move.kill()
	if not gift.is_empty():
		var veil:=gift=="veil"
		_sfx.play_lake_note(0 if veil else 2)
		_skiff.launch(veil)
		var from:=_camera_rig.camera.global_position
		var look:=_camera_rig._current_look
		var flight:=create_tween()
		flight.tween_method(func(t:float):
			_skiff.sail(t)
			var point:=_skiff.boat.global_position
			var follow:=point+Vector3(1.38+sin(PI*t)*1.55,1.39,5.+5.*t)
			var gaze:=point+Vector3(-.32,.41,-.6)
			var k:=smoothstep(0.,.25,t)
			_camera_rig.set_cinematic_pose(from.lerp(follow,k),look.lerp(gaze,k))
		,0.,1.,3.16).set_trans(Tween.TRANS_SINE)
		await flight.finished
		_skiff.dock()
		_dragon_3d.play_roar(1.34)
		_sfx.play_dragon_call()
		_story_mgr.start_story("res://data/story/skiff_"+gift+".json")
		await _story_mgr.sequence_finished
		GameState.flags.rift_skiff=gift
		_skiff.berth()
		GameState.auto_save("露娜的铁皮船",true)
		_field.objective("白羽遮风" if veil else "铜铃回响","每次挑战古龙，首轮龙息伤害减少 12" if veil else "每次挑战古龙，首轮预先回应一响")
	_camera_rig.end_cinematic_override()
	_busy=false
	_hero.input_enabled=true

func _open_vow() -> void:
	_busy=true
	_hero.input_enabled=false
	_dragon_3d.set_charging(true)
	_sfx.play_rail_signal()
	var eye := _dragon_node.global_position+Vector3(3.86,3.36,15.6)
	var focus := _dragon_node.global_position+Vector3(0,1.98,.42)
	var start := _camera_rig.camera.global_position
	var look: Vector3 = _camera_rig._current_look
	_camera_rig.start_cinematic_override(start,look)
	var move := create_tween()
	move.tween_method(func(t:float):
		_camera_rig.set_cinematic_pose(start.lerp(eye,t),look.lerp(focus,t))
	,0.,1.,.65).set_trans(Tween.TRANS_SINE)
	var panel := preload("res://scripts/RiftVow.gd").new()
	_ui_layer.add_child(panel)
	panel.modulate.a=0.
	create_tween().tween_property(panel,"modulate:a",1.,.36)
	var value: String = await panel.answered
	move.kill()
	_dragon_3d.set_charging(false)
	_camera_rig.end_cinematic_override()
	if value=="":
		_busy=false
		_hero.input_enabled=true
		return
	GameState.flags["rift_answer"]=value
	_enter_wilderness_battle("dragon_boss")

func _collect_vein(v: Dictionary) -> void:
	if v.collected: return
	var west: bool=v.id=="vein_iron"
	var title := "取得星陨铁" if west else "取得晶鳞"
	if not GameState.rift_powered(west):
		title="西岛   ·   绞轮发出低响" if west else "东岛   ·   冰面传来高音"
	v.collected=true
	GameState.flags["rift_"+v.id]=true
	GameState.flags["rift_power_iron" if west else "rift_power_scale"]=true
	_sound(0 if west else 1)
	_refresh_devices()
	_field.objective(title,GameState.add_materials(v.rewards))
	GameState.auto_save(title,true)

func _enter_bell_gallery() -> void:
	_busy = true
	_sfx.play_turn_chime()
	if _hero != null:
		GameState.wilderness_return_pos = _hero.global_position
	GameState.begin_rift_bell_run("ladder", true)
	GameState.auto_save("进入悬钟底层", true)
	SceneTransition.change_scene("res://scenes/world/act_rift_bell_gallery.tscn", "苍穹裂谷 · 悬钟底层")

func _enter_wilderness_battle(mode: String) -> void:
	_busy = true
	_sfx.play_ui_confirm()
	if _hero != null:
		GameState.wilderness_return_pos = _hero.global_position
	GameState.wilderness_encounter_mode = mode
	SceneTransition.change_scene("res://scenes/world/act_wilderness_battle.tscn","古龙试炼" if mode=="dragon_boss" else "裂谷遭遇")
