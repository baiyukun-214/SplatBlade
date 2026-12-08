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
var _veins: Array[Dictionary] = []
var _dragon_node: Node3D
var _dragon_3d: AstralDragon3D
var _nearest_mob: Dictionary = {}
var _nearest_vein: Dictionary = {}
var _near_dragon: bool = false
var _was_near_dragon: bool = false
var _busy: bool = false
var _time: float = 0.0

var _ui_layer: CanvasLayer
var _status_lbl: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween

func _ready() -> void:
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
	cp.setup(_hero, "苍穹裂谷·星辉石碑", Vector3(0.0, 0.0, 5.2))
	add_child(cp)

	# 2. Roaming Material-Farming Mob Packs (3 distinct archetypes with animated walk cycles)
	_spawn_mob_packs()

	# 3. Harvestable Crystal/Ore Veins
	_spawn_material_veins()

	# 4. Colossal 3D Articulated Astral Elder Dragon Valhara on the Northern Altar
	_spawn_elder_dragon()

	_build_hud()
	_refresh_status()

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
		["pack_west", "荒原星蚀游骑 [刷星陨铁]", Vector3(-12.5, 0.0, 1.6), "res://assets/sprites/enemy_raider.png", "res://assets/sprites/enemy_raider_walk.png", 2.8, 1.52, 1.75, "raider", false],
		["pack_east", "裂谷霜晶灵 [刷霜晶核]", Vector3(12.2, 0.0, 0.6), "res://assets/sprites/enemy_frost_wraith.png", "res://assets/sprites/enemy_frost_wraith_walk.png", 2.8, 1.54, 1.95, "wraith", true],
		["pack_mid", "荒原熔岩巨傀 [刷龙鳞残片]", Vector3(-11.8, 0.0, -3.2), "res://assets/sprites/enemy_golem.png", "res://assets/sprites/enemy_golem_walk.png", 2.2, 1.84, 1.15, "golem", false],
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

		var lbl: Label3D = Label3D.new()
		lbl.text = "⚔ " + str(d[1])
		lbl.font_size = 26
		lbl.outline_size = 6
		lbl.modulate = Color(0.62, 0.94, 1.0, 0.96) if is_hover else (Color(1.0, 0.56, 0.34, 0.98) if archetype == "golem" else Color(1.0, 0.72, 0.46, 0.96))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, height_m + 0.38, 0.0)
		root.add_child(lbl)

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
	var defs: Array = [
		["vein_iron", "星陨铁矿脉", Vector3(-15.2, 0.0, -1.8), Color(1.0, 0.72, 0.32), {"star_iron": 2}],
		["vein_scale", "散落的古龙晶鳞", Vector3(14.8, 0.0, -2.5), Color(0.52, 0.94, 1.0), {"dragon_scale": 1, "frost_core": 1}],
	]
	for d: Array in defs:
		var root: Node3D = Node3D.new()
		var p: Vector3 = d[2] as Vector3
		p.y = WildernessFrontierBuilder.get_ground_y(p)
		root.position = p
		add_child(root)
		var crystal: MeshInstance3D = MeshInstance3D.new()
		var pm: PrismMesh = PrismMesh.new()
		pm.size = Vector3(0.55, 0.95, 0.55)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = d[3] as Color
		mat.emission_enabled = true
		mat.emission = d[3] as Color
		mat.emission_energy_multiplier = 2.0
		pm.material = mat
		crystal.mesh = pm
		crystal.position = Vector3(0.0, 0.48, 0.0)
		root.add_child(crystal)
		var lbl: Label3D = Label3D.new()
		lbl.text = "✦ " + str(d[1])
		lbl.font_size = 24
		lbl.outline_size = 6
		lbl.modulate = d[3] as Color
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 1.35, 0.0)
		root.add_child(lbl)
		_veins.append({"id": str(d[0]), "name": str(d[1]), "node": root, "rewards": d[4], "collected": false})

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

	var lbl: Label3D = Label3D.new()
	var unlocked: bool = bool(GameState.flags.get("dragon_pact_unlocked", false))
	lbl.text = "★ 野外高战 BOSS · 苍穹星龙 瓦尔哈拉\n" + ("[已缔结龙契 · 可重复试炼刷龙鳞]" if unlocked else "[击败或共鸣解锁【🐉 龙契降临】新技能!]")
	lbl.font_size = 34
	lbl.outline_size = 8
	lbl.modulate = Color(0.68, 0.96, 1.0, 1.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 6.2, 0.0)
	_dragon_node.add_child(lbl)

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 12
	add_child(_ui_layer)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.12, 0.88)
	style.border_color = Color(0.56, 0.88, 1.0, 0.84)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	var top: PanelContainer = PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top.offset_left = 20
	top.offset_right = 760
	top.offset_top = 16
	top.offset_bottom = 110
	top.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(top)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	top.add_child(v)
	v.add_child(_make_lbl("◆  苍穹裂谷 · 野外自由探索区（刷材料 / 挑战古龙 Boss）", 19, Color(0.74, 0.96, 1.0, 1.0)))
	_status_lbl = _make_lbl("", 14, Color(0.92, 0.94, 0.98, 0.96))
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.custom_minimum_size = Vector2(700, 0)
	v.add_child(_status_lbl)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -310
	_prompt_panel.offset_right = 310
	_prompt_panel.offset_top = -94
	_prompt_panel.offset_bottom = -46
	_prompt_panel.add_theme_stylebox_override("panel", style)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)

	_prompt_lbl = _make_lbl("", 19, Color(1.0, 0.92, 0.56, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_lbl)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -330
	_toast_panel.offset_right = 330
	_toast_panel.offset_top = 118
	_toast_panel.offset_bottom = 170
	_toast_panel.add_theme_stylebox_override("panel", style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_lbl("", 20, Color(0.76, 0.96, 1.0, 1.0))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font_resource != null:
		l.add_theme_font_override("font", font_resource)
	return l

func _refresh_status() -> void:
	var iron_cnt: int = GameState.get_item_count("star_iron")
	_status_lbl.text = "星币 " + str(GameState.gold) + "G · 星陨铁×" + str(iron_cnt) + "  |  WASD 探索 · F 交互 · B 背包 · Tab 编队 · R 刷新野怪"

func _show_toast(txt: String) -> void:
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_lbl.text = txt
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.20)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.30)
	_toast_tween.tween_callback(_toast_panel.hide)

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
			n.position.x += move_dir.x * step
			n.position.z += move_dir.z * step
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

	if _busy or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	# Check proximity to Elder Dragon Boss
	_near_dragon = _hero.global_position.distance_to(_dragon_node.global_position) < 6.0
	if _near_dragon and not _was_near_dragon and _dragon_3d != null:
		_dragon_3d.play_roar(1.1)
	_was_near_dragon = _near_dragon

	if _near_dragon:
		_nearest_mob = {}
		_nearest_vein = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "按 [F] 或 [Space] 挑战高战世界 BOSS【苍穹星龙 瓦尔哈拉】！"
		return

	# Check proximity to Material Veins
	_nearest_vein = {}
	for v: Dictionary in _veins:
		if bool(v["collected"]):
			continue
		if _hero.global_position.distance_to((v["node"] as Node3D).global_position) < 2.2:
			_nearest_vein = v
			break
	if not _nearest_vein.is_empty():
		_nearest_mob = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "按 [F] 或 [Space] 采集【" + str(_nearest_vein["name"]) + "】"
		return

	# Check proximity to Roaming Mob Packs
	_nearest_mob = {}
	for m: Dictionary in _mobs:
		if _hero.global_position.distance_to((m["node"] as Node3D).global_position) < 2.6:
			_nearest_mob = m
			break
	if not _nearest_mob.is_empty():
		_prompt_panel.visible = true
		_prompt_lbl.text = "按 [F] 或 [Space] 迎战【" + str(_nearest_mob["name"]) + "】"
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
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
				_show_toast("⚔ 野外魔物群已重新刷新！可继续刷取星陨铁与龙鳞素材")
				return
			if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE:
				if _near_dragon:
					_enter_wilderness_battle("dragon_boss")
				elif not _nearest_vein.is_empty():
					_collect_vein(_nearest_vein)
				elif not _nearest_mob.is_empty():
					_enter_wilderness_battle("mob")

func _collect_vein(v: Dictionary) -> void:
	v["collected"] = true
	(v["node"] as Node3D).visible = false
	_sfx.play_victory()
	var gain_txt: String = GameState.add_materials(v["rewards"] as Dictionary)
	_refresh_status()
	_show_toast("✦ 采集成功！获得 " + gain_txt)

func _enter_wilderness_battle(mode: String) -> void:
	_busy = true
	_sfx.play_ui_confirm()
	if _hero != null:
		GameState.wilderness_return_pos = _hero.global_position
	GameState.wilderness_encounter_mode = mode
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
