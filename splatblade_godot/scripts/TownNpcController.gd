extends Node3D
class_name TownNpcController

# Manages sprawling 6-district Act I Red Iron Town (~96m x 40m walkable hub):
# - 6 unique Story NPCs (Baldo, Wagner, Gareth, Martha, Atie, Lorin — zero reused hero sprites!)
# - 14 lively patrolling & standing Townsfolk / Guards with walk-cycle animation & crisp outlined speech bubbles
# - Fixed Bounty Board position (aligned with actual board at (8.2, 0, -3.4)) & Wagner offset (no door label overlap)
# - Mobile-readable interactive prompt, toast banner, and Bounty Board modal

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _minimap: TownMinimapOverlay
var _volume_shader: Shader
var _shadow_shader: Shader

var _npcs: Array[Dictionary] = []
var _citizens: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _nearest_npc: Dictionary = {}
var _nearest_pickup: Dictionary = {}
var _nearest_chest: Dictionary = {}
var _nearest_door: Dictionary = {}
var _near_bounty_board: bool = false
var _bounty_pos: Vector3 = Vector3(6.6, 0.0, -3.2)
var _bounty_open: bool = false
var _chests_found: int = 0
var _talking: bool = false
var _time: float = 0.0
var _cur_district: String = ""
var _opening_chest: bool = false
var _closing_reward_card: bool = false

var _emblem_tex_cache: Dictionary = {}
var _spark_tex: Texture2D
var _beam_grad_tex: Texture2D
var _beacons: Array[Dictionary] = []
var _door_emblems: Array[Dictionary] = []
var _bounty_emblem: Node3D
var _bounty_emblem_base_y: float = 2.45

# Clean Minimal HUD (Prompt, Toast & Obsidian-Gold Chest Reward Card)
var _ui_layer: CanvasLayer
var _bounty_label: Label3D
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween
var _bounty_panel: PanelContainer
var _chest_card_panel: PanelContainer
var _chest_card_title: Label
var _chest_card_reward: Label
var _chest_card_lvl: Label
var _chest_card_hint: Label
var _chest_card_can_dismiss: bool = false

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

	GameState.current_scene = "res://scenes/world/act1_red_iron_town.tscn"
	GameState.save_game()

	if _hero != null and GameState.interior_id != "":
		_hero.global_position = GameState.town_return_pos
		GameState.interior_id = ""
	_spawn_town_npcs()
	_spawn_lively_citizens()
	_spawn_quest_pickups()
	_spawn_exploration_chests()
	_spawn_building_doors()
	_spawn_bounty_board_marker()
	var cp: AstralCheckpointNode = AstralCheckpointNode.new()
	cp.setup(_hero, "红铁镇·星辉路龛", Vector3(5.6, 0.0, 2.0))
	add_child(cp)
	_build_town_hud()
	_minimap = TownMinimapOverlay.new()
	_minimap.setup(_hero, _npcs, _pickups, _chests, _doors, font_resource)
	add_child(_minimap)
	_refresh_quest_markers_and_hud()
	call_deferred("_play_arrival_sequence")

func _spawn_town_npcs() -> void:
	# 1. Central Great Forge Plaza: 老铁匠 巴尔多
	_add_npc("baldo", "老铁匠 巴尔多", Vector3(-4.4, 0.0, -1.6), "res://assets/sprites/hero_baldo.png", Color(1.0, 0.72, 0.38), "mq_mine", "res://data/story/act1_baldo.json", "")
	# 2. North Elevated Guild Terrace (+1.95m!): 铁腕统帅 瓦格纳 (east stairside near relocated Guild Hall)
	_add_npc("wagner", "铁腕统帅 瓦格纳", Vector3(4.6, 1.95, -9.4), "res://assets/sprites/npc_wagner.png", Color(0.96, 0.48, 0.38), "sq_spy", "res://data/story/act1_wagner.json", "res://data/story/act1_wagner_done.json")
	# 3. East Steam Workshop Quarter: 蒸汽工匠 加雷斯
	_add_npc("gareth", "蒸汽工匠 加雷斯", Vector3(18.6, 0.0, -2.3), "res://assets/sprites/npc_gareth.png", Color(0.76, 0.90, 1.0), "sq_valve", "res://data/story/act1_gareth.json", "res://data/story/act1_gareth_done.json")
	# 4. East Ember-Lantern Tavern: 旅店老板娘 玛莎
	var martha_sp: String = "res://assets/sprites/npc_martha.png" if ResourceLoader.exists("res://assets/sprites/npc_martha.png") else "res://assets/sprites/hero_mia.png"
	_add_npc("martha", "旅店老板娘 玛莎", Vector3(11.8, 0.0, -2.5), martha_sp, Color(1.0, 0.84, 0.58), "sq_berry", "res://data/story/act1_innkeeper.json", "res://data/story/act1_martha_done.json")
	# 5. West Ore Market District: 矿工 阿铁
	var atie_sp: String = "res://assets/sprites/npc_atie.png" if ResourceLoader.exists("res://assets/sprites/npc_atie.png") else "res://assets/sprites/hero_baldo.png"
	_add_npc("miner", "矿工 阿铁", Vector3(-14.6, 0.0, -1.6), atie_sp, Color(0.95, 0.78, 0.52), "", "res://data/story/act1_miner.json", "")
	# 6. South Starberry Lakeside Campfire: 吟游诗人 洛林
	var lorin_sp: String = "res://assets/sprites/npc_lorin.png" if ResourceLoader.exists("res://assets/sprites/npc_lorin.png") else "res://assets/sprites/hero_luna.png"
	_add_npc("bard", "吟游诗人 洛林", Vector3(8.2, 0.0, 18.2), lorin_sp, Color(0.56, 0.92, 0.74), "", "res://data/story/act1_bard.json", "")

func _spawn_lively_citizens() -> void:
	var defs: Array = [
		["guard_w", "西门红铁卫兵", "npc_guard", Vector3(-25.5, 0.0, 1.0), Vector3(-19.0, 0.0, 1.0), 1.35, ["西门商路一切安好。", "王庭最近查得很紧……", "带好武器再出城。"]],
		["guard_c", "广场守卫", "npc_guard", Vector3(3.4, 0.0, -1.0), Vector3(7.6, 0.0, -1.0), 1.25, ["大熔炉的火绝不能灭。", "有悬赏任务去看布告栏。"]],
		["guard_n", "高台仪仗卫兵", "npc_guard", Vector3(-8.5, 1.95, -9.4), Vector3(8.5, 1.95, -9.4), 1.20, ["从高台俯瞰大熔炉真壮观。", "瓦格纳统帅正在议事厅前。"]],
		["guard_e", "东门卫兵", "npc_guard", Vector3(25.5, 0.0, 1.2), Vector3(19.0, 0.0, 1.2), 1.35, ["霜冻之湖那边来信了吗？", "商队刚过东门。"]],
		["merch_1", "矿石商贩", "npc_merchant", Vector3(-14.8, 0.0, -1.3), Vector3(-14.8, 0.0, -1.3), 0.0, ["上等星陨铁，童叟无欺！", "最近铁价又涨了两成。"]],
		["merch_2", "布匹商贩", "npc_merchant", Vector3(14.8, 0.0, -1.3), Vector3(14.8, 0.0, -1.3), 0.0, ["耐寒毛毡，去北境必备！", "看看新到的红铁披风？"]],
		["merch_3", "行脚商", "npc_merchant", Vector3(-6.2, 0.0, 2.4), Vector3(4.2, 0.0, 2.4), 1.40, ["听说苍穹裂谷出现了古龙……", "得趁天黑前把货卸了。"]],
		["merch_4", "西市铁商", "npc_merchant", Vector3(-21.8, 0.0, -1.3), Vector3(-21.8, 0.0, -1.3), 0.0, ["西区新开张的矿石摊！", "刚从深矿运出来的原石。"]],
		["woman_1", "红铁镇大娘", "npc_townswoman", Vector3(-14.0, 0.0, 5.2), Vector3(-14.0, 0.0, 8.2), 1.15, ["运河的水灯真暖和。", "今晚炖点星莓热汤吧。"]],
		["woman_2", "旅店常客", "npc_townswoman", Vector3(10.5, 0.0, 0.6), Vector3(16.8, 0.0, 0.6), 1.20, ["玛莎姐的麦酒全镇最香！", "听说矿道底下有动静。"]],
		["woman_3", "采莓姑娘", "npc_townswoman", Vector3(-18.0, 0.0, 17.8), Vector3(-10.0, 0.0, 17.8), 1.25, ["星莓花园的果子熟透啦。", "去老码头吹吹河风真舒服！"]],
		["woman_4", "运河散步者", "npc_townswoman", Vector3(2.5, 0.0, 18.0), Vector3(14.5, 0.0, 18.0), 1.20, ["过桥就能听到洛林弹琴。", "黄昏的运河波光粼粼的。"]],
		["mech_1", "锻造学徒", "npc_mechanic", Vector3(-8.4, 0.0, -1.6), Vector3(-8.4, 0.0, -1.6), 0.0, ["巴尔多师傅的锤法太猛了！", "星铁得趁热淬火才行。"]],
		["mech_2", "蒸汽技师", "npc_mechanic", Vector3(21.8, 0.0, -1.3), Vector3(21.8, 0.0, -1.3), 0.0, ["加雷斯的阀门又漏气了……", "压力表读数正常！"]],
	]
	for d: Array in defs:
		_add_citizen(str(d[0]), str(d[1]), str(d[2]), d[3] as Vector3, d[4] as Vector3, float(d[5]), d[6] as Array)

func _add_citizen(cid: String, uname: String, sprite_key: String, pos_a: Vector3, pos_b: Vector3, speed: float, lines: Array) -> void:
	var idle_path: String = "res://assets/sprites/" + sprite_key + ".png"
	var walk_path: String = "res://assets/sprites/" + sprite_key + "_walk.png"
	if not ResourceLoader.exists(idle_path):
		idle_path = "res://assets/sprites/npc_gareth.png"

	var root: Node3D = Node3D.new()
	root.name = "Citizen_" + cid
	root.position = pos_a
	add_child(root)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(0.90, 0.62)
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.position = Vector3(0.0, 0.70, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var idle_tex: Texture2D = load(idle_path) as Texture2D
	var raw_walk_tex: Texture2D = load(walk_path) as Texture2D if ResourceLoader.exists(walk_path) else null
	var walk_tex: Texture2D = raw_walk_tex if (raw_walk_tex != null and idle_tex != null and raw_walk_tex.get_height() == idle_tex.get_height()) else null
	var mat: ShaderMaterial = null
	if idle_tex != null:
		sp.texture = idle_tex
		var target_h: float = 1.50
		sp.pixel_size = target_h / float(maxi(idle_tex.get_height(), 32))
		if _volume_shader != null:
			mat = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", idle_tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("current_frame", 0.0)
			mat.set_shader_parameter("rim_strength", 0.18)
			sp.material_override = mat
	root.add_child(sp)

	# Ambient speech bubble Label3D (crisp warm cream text with bold dark outline)
	var bubble: Label3D = Label3D.new()
	bubble.text = ""
	bubble.font_size = 26
	bubble.outline_size = 10
	bubble.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	bubble.modulate = Color(1.0, 0.96, 0.84, 0.0)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.position = Vector3(0.0, 1.78, 0.0)
	root.add_child(bubble)

	_citizens.append({
		"id": cid,
		"name": uname,
		"node": root,
		"sprite": sp,
		"mat": mat,
		"idle_tex": idle_tex,
		"walk_tex": walk_tex,
		"using_walk": false,
		"pos_a": pos_a,
		"pos_b": pos_b,
		"target_b": true,
		"speed": speed,
		"pause_timer": randf_range(0.5, 2.5),
		"walk_phase": randf() * 6.0,
		"bubble": bubble,
		"lines": lines,
		"bubble_timer": randf_range(3.0, 10.0),
		"bubble_show": 0.0,
	})

func _add_npc(id: String, uname: String, pos: Vector3, sprite_path: String, rim_tint: Color, quest_id: String, story_start: String, story_done: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Npc_" + id
	root.position = pos
	add_child(root)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(1.0, 0.70)
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.position = Vector3(0.0, 0.72, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path) as Texture2D
		sp.texture = tex
		var npc_h: float = 1.56
		sp.pixel_size = npc_h / float(maxi(tex.get_height(), 32))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("rim_color", Vector3(rim_tint.r, rim_tint.g, rim_tint.b))
			mat.set_shader_parameter("rim_strength", 0.20)
			sp.material_override = mat
	root.add_child(sp)

	var tag: Label3D = Label3D.new()
	tag.text = uname
	tag.font_size = 28
	tag.outline_size = 10
	tag.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	tag.modulate = Color(0.96, 0.92, 0.82, 0.0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0.0, 1.72, 0.0)
	tag.visible = false
	root.add_child(tag)

	var badge_root: Node3D = Node3D.new()
	badge_root.name = "BadgeRoot"
	badge_root.position = Vector3(0.0, 2.24, 0.0)
	badge_root.visible = false
	root.add_child(badge_root)

	var badge_bg: Sprite3D = Sprite3D.new()
	badge_bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge_bg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	badge_bg.shaded = false
	badge_bg.pixel_size = 0.0145
	badge_bg.render_priority = 1
	badge_root.add_child(badge_bg)

	var badge_lbl: Label3D = Label3D.new()
	badge_lbl.text = ""
	badge_lbl.font_size = 48
	badge_lbl.outline_size = 11
	badge_lbl.outline_modulate = Color(0.04, 0.03, 0.06, 1.0)
	badge_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge_lbl.render_priority = 3
	badge_lbl.position = Vector3(0.0, 0.01, 0.02)
	badge_root.add_child(badge_lbl)

	var badge_ol: OmniLight3D = OmniLight3D.new()
	badge_ol.position = Vector3(0.0, 0.05, 0.0)
	badge_ol.light_energy = 0.52
	badge_ol.omni_range = 2.1
	badge_root.add_child(badge_ol)

	_npcs.append({
		"id": id,
		"name": uname,
		"node": root,
		"sprite": sp,
		"tag": tag,
		"tag_prefix": "",
		"tag_col": Color(0.96, 0.92, 0.82),
		"badge_root": badge_root,
		"badge_bg": badge_bg,
		"badge_lbl": badge_lbl,
		"badge_ol": badge_ol,
		"quest_id": quest_id,
		"story_start": story_start,
		"story_done": story_done,
		"phase": randf() * 6.0,
	})

func _spawn_quest_pickups() -> void:
	_add_pickup("sq_valve", "黄铜气压阀", Vector3(-22.8, 0.0, 1.8), Color(1.0, 0.80, 0.30))
	_add_pickup("sq_berry", "霜露星莓丛", Vector3(-16.5, 0.0, 18.2), Color(0.45, 0.95, 0.68))
	_add_pickup("sq_spy", "王都密探蜡封密函", Vector3(24.2, 0.0, -2.8), Color(0.98, 0.44, 0.48))

func _add_pickup(quest_id: String, item_name: String, pos: Vector3, glow_col: Color) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Pickup_" + quest_id
	root.position = pos
	add_child(root)

	# Beacon ground glow disc + conical translucent beam + rising stardust particles
	_add_beacon_beam(root, glow_col, 2.35, 0.34)
	_add_stardust_particles(root, glow_col, 14, Vector3(0.0, 0.25, 0.0), 1.35)

	# Tangible physical 3D prop tailored per quest item
	var prop_holder: Node3D = Node3D.new()
	prop_holder.position = Vector3(0.0, 0.22, 0.0)
	root.add_child(prop_holder)

	if quest_id == "sq_berry":
		# Preserve RedIronTownBuilder.build_pixel_bush pixel-art berry shrub + delicate berries
		prop_holder.position = Vector3.ZERO
		RedIronTownBuilder.build_pixel_bush("berry_bush", 1.12, prop_holder, 11)
		var berry_mat: StandardMaterial3D = StandardMaterial3D.new()
		berry_mat.albedo_color = Color(0.82, 0.94, 1.0, 1.0)
		berry_mat.emission_enabled = true
		berry_mat.emission = Color(0.56, 0.84, 1.0, 1.0)
		berry_mat.emission_energy_multiplier = 0.95
		berry_mat.roughness = 0.55
		var berry_pts: Array[Vector3] = [
			Vector3(-0.24, 0.34, 0.16), Vector3(-0.14, 0.48, 0.12), Vector3(0.02, 0.52, 0.15),
			Vector3(0.18, 0.42, 0.14), Vector3(0.27, 0.28, 0.08), Vector3(-0.08, 0.38, 0.22),
			Vector3(0.10, 0.30, 0.21), Vector3(-0.22, 0.24, -0.10), Vector3(0.16, 0.46, -0.09),
		]
		for bp: Vector3 in berry_pts:
			var berry: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(0.042, 0.042, 0.042)
			bm.material = berry_mat
			berry.mesh = bm
			berry.position = bp
			berry.rotation_degrees = Vector3(25.0, 40.0, 18.0)
			prop_holder.add_child(berry)
	elif quest_id == "sq_valve":
		# Weathered wooden crate pedestal raising the brass pressure valve to sight level
		var ped_mat: StandardMaterial3D = StandardMaterial3D.new()
		ped_mat.albedo_color = Color(0.46, 0.31, 0.19, 1.0)
		ped_mat.roughness = 0.82
		if ResourceLoader.exists("res://assets/models/village/T_WoodTrim_BaseColor.png"):
			ped_mat.albedo_texture = load("res://assets/models/village/T_WoodTrim_BaseColor.png") as Texture2D
			ped_mat.uv1_triplanar = true
			ped_mat.uv1_scale = Vector3(1.1, 1.1, 1.1)
		var ped_mi: MeshInstance3D = MeshInstance3D.new()
		var ped_bm: BoxMesh = BoxMesh.new()
		ped_bm.size = Vector3(0.48, 0.34, 0.42)
		ped_bm.material = ped_mat
		ped_mi.mesh = ped_bm
		ped_mi.position = Vector3(0.0, 0.17, 0.0)
		root.add_child(ped_mi)
		prop_holder.position = Vector3(0.0, 0.50, 0.0)

		var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
		iron_mat.albedo_color = Color(0.18, 0.19, 0.22, 1.0)
		iron_mat.metallic = 0.65
		iron_mat.roughness = 0.52
		var brass_mat: StandardMaterial3D = StandardMaterial3D.new()
		brass_mat.albedo_color = Color(0.84, 0.66, 0.28, 1.0)
		brass_mat.metallic = 0.74
		brass_mat.roughness = 0.34
		var base_cyl: MeshInstance3D = MeshInstance3D.new()
		var bcm: CylinderMesh = CylinderMesh.new()
		bcm.top_radius = 0.12
		bcm.bottom_radius = 0.15
		bcm.height = 0.22
		bcm.material = iron_mat
		base_cyl.mesh = bcm
		prop_holder.add_child(base_cyl)
		var wheel: MeshInstance3D = MeshInstance3D.new()
		var wm: TorusMesh = TorusMesh.new()
		wm.inner_radius = 0.12
		wm.outer_radius = 0.165
		wm.material = brass_mat
		wheel.mesh = wm
		wheel.position = Vector3(0.0, 0.16, 0.0)
		prop_holder.add_child(wheel)
		for ang: float in [0.0, 90.0]:
			var spoke: MeshInstance3D = MeshInstance3D.new()
			var spm: BoxMesh = BoxMesh.new()
			spm.size = Vector3(0.26, 0.03, 0.03)
			spm.material = brass_mat
			spoke.mesh = spm
			spoke.position = Vector3(0.0, 0.16, 0.0)
			spoke.rotation_degrees.y = ang
			prop_holder.add_child(spoke)
		var gauge: MeshInstance3D = MeshInstance3D.new()
		var gm: CylinderMesh = CylinderMesh.new()
		gm.top_radius = 0.075
		gm.bottom_radius = 0.075
		gm.height = 0.04
		gm.material = brass_mat
		gauge.mesh = gm
		gauge.position = Vector3(0.13, 0.06, 0.08)
		gauge.rotation_degrees.x = 65.0
		prop_holder.add_child(gauge)
	else:
		prop_holder.position = Vector3(0.0, 0.24, 0.0)
		prop_holder.scale = Vector3.ONE * 1.25
		var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
		wood_mat.albedo_color = Color(0.36, 0.23, 0.14, 1.0)
		wood_mat.roughness = 0.84
		var parch_mat: StandardMaterial3D = StandardMaterial3D.new()
		parch_mat.albedo_color = Color(0.86, 0.79, 0.62, 1.0)
		parch_mat.roughness = 0.86
		var wax_mat: StandardMaterial3D = StandardMaterial3D.new()
		wax_mat.albedo_color = Color(0.76, 0.18, 0.18, 1.0)
		wax_mat.emission_enabled = true
		wax_mat.emission = Color(0.86, 0.24, 0.24, 1.0)
		wax_mat.emission_energy_multiplier = 0.75
		var crate_m: MeshInstance3D = MeshInstance3D.new()
		var cbm: BoxMesh = BoxMesh.new()
		cbm.size = Vector3(0.42, 0.22, 0.34)
		cbm.material = wood_mat
		crate_m.mesh = cbm
		crate_m.position = Vector3(0.0, -0.06, 0.0)
		prop_holder.add_child(crate_m)
		var scroll_m: MeshInstance3D = MeshInstance3D.new()
		var scm: CylinderMesh = CylinderMesh.new()
		scm.top_radius = 0.055
		scm.bottom_radius = 0.055
		scm.height = 0.34
		scm.material = parch_mat
		scroll_m.mesh = scm
		scroll_m.position = Vector3(0.0, 0.10, 0.0)
		scroll_m.rotation_degrees = Vector3(0.0, 18.0, 90.0)
		prop_holder.add_child(scroll_m)
		var seal_m: MeshInstance3D = MeshInstance3D.new()
		var slm: CylinderMesh = CylinderMesh.new()
		slm.top_radius = 0.048
		slm.bottom_radius = 0.048
		slm.height = 0.03
		slm.material = wax_mat
		seal_m.mesh = slm
		seal_m.position = Vector3(0.0, 0.145, 0.03)
		prop_holder.add_child(seal_m)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = Vector3(0.0, 0.56, 0.0)
	ol.light_color = glow_col
	ol.light_energy = 1.05
	ol.omni_range = 3.2
	root.add_child(ol)

	# Floating golden diamond quest-target emblem ("◈") above pickup
	var emb: Node3D = _build_emblem_badge("pickup", "◈", Color(1.0, 0.92, 0.52), 40, 0.0118)
	emb.position = Vector3(0.0, 1.56, 0.0)
	root.add_child(emb)

	var lbl: Label3D = Label3D.new()
	lbl.text = "◈ 任务目标 · " + item_name
	lbl.font_size = 25
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	lbl.modulate = Color(glow_col.r, glow_col.g, glow_col.b, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.12, 0.0)
	lbl.visible = false
	root.add_child(lbl)

	_pickups.append({
		"quest_id": quest_id,
		"name": item_name,
		"node": root,
		"orb": prop_holder,
		"emblem": emb,
		"lbl": lbl,
		"base_y": prop_holder.position.y,
		"base_col": glow_col,
		"phase": randf() * 6.0,
	})

func _spawn_exploration_chests() -> void:
	_add_chest("chest_nw", "铁匠秘藏箱", Vector3(-25.2, 0.0, -3.2), 120, 40)
	_add_chest("chest_se", "商队遗落宝箱", Vector3(22.0, 0.0, 8.0), 150, 50)
	_add_chest("chest_garden", "星光旅人箱", Vector3(12.5, 0.0, 8.8), 100, 60)
	_add_chest("chest_terrace", "同盟高台军需箱", Vector3(-15.5, 1.95, -9.5), 180, 70)
	_add_chest("chest_pier", "老码头漂流宝箱", Vector3(-6.8, 0.30, 14.5), 160, 65)

func _add_chest(cid: String, cname: String, pos: Vector3, reward_g: int, reward_e: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Chest_" + cid
	root.position = pos
	add_child(root)

	# Compact (~25% smaller) weathered oak & dark forged-iron treasure chest with brass lockplate
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.27, 0.16, 1.0)
	wood_mat.roughness = 0.78
	wood_mat.metallic = 0.0
	wood_mat.metallic_specular = 0.24
	if ResourceLoader.exists("res://assets/models/village/T_WoodTrim_BaseColor.png"):
		wood_mat.albedo_texture = load("res://assets/models/village/T_WoodTrim_BaseColor.png") as Texture2D
		wood_mat.uv1_triplanar = true
		wood_mat.uv1_scale = Vector3(1.2, 1.2, 1.2)
	if ResourceLoader.exists("res://assets/models/village/T_WoodTrim_Normal.png"):
		wood_mat.normal_enabled = true
		wood_mat.normal_texture = load("res://assets/models/village/T_WoodTrim_Normal.png") as Texture2D
		wood_mat.normal_scale = 0.75

	var iron_trim_mat: StandardMaterial3D = StandardMaterial3D.new()
	iron_trim_mat.albedo_color = Color(0.16, 0.17, 0.20, 1.0)
	iron_trim_mat.metallic = 0.72
	iron_trim_mat.roughness = 0.48

	var brass_mat: StandardMaterial3D = StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.60, 0.26, 1.0)
	brass_mat.metallic = 0.78
	brass_mat.roughness = 0.36
	brass_mat.emission_enabled = true
	brass_mat.emission = Color(0.88, 0.68, 0.26, 1.0)
	brass_mat.emission_energy_multiplier = 0.14

	var base_mi: MeshInstance3D = MeshInstance3D.new()
	var base_bm: BoxMesh = BoxMesh.new()
	base_bm.size = Vector3(0.58, 0.27, 0.38)
	base_bm.material = wood_mat
	base_mi.mesh = base_bm
	base_mi.position = Vector3(0.0, 0.135, 0.0)
	root.add_child(base_mi)

	for sx: float in [-0.26, 0.0, 0.26]:
		var strap: MeshInstance3D = MeshInstance3D.new()
		var s_bm: BoxMesh = BoxMesh.new()
		s_bm.size = Vector3(0.048, 0.28, 0.41)
		s_bm.material = iron_trim_mat
		strap.mesh = s_bm
		strap.position = Vector3(sx, 0.145, 0.0)
		root.add_child(strap)

	# Hinged LidPivot mounted at rear top edge (0, 0.27, -0.19) for authentic swing-open animation
	var lid_pivot: Node3D = Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0.0, 0.27, -0.19)
	root.add_child(lid_pivot)

	var lid_mi: MeshInstance3D = MeshInstance3D.new()
	var lid_cm: CylinderMesh = CylinderMesh.new()
	lid_cm.top_radius = 0.185
	lid_cm.bottom_radius = 0.185
	lid_cm.height = 0.58
	lid_cm.material = wood_mat
	lid_mi.mesh = lid_cm
	lid_mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	lid_mi.position = Vector3(0.0, 0.0, 0.19)
	lid_pivot.add_child(lid_mi)

	for sx2: float in [-0.26, 0.0, 0.26]:
		var lid_strap: MeshInstance3D = MeshInstance3D.new()
		var ls_cm: CylinderMesh = CylinderMesh.new()
		ls_cm.top_radius = 0.194
		ls_cm.bottom_radius = 0.194
		ls_cm.height = 0.048
		ls_cm.material = iron_trim_mat
		lid_strap.mesh = ls_cm
		lid_strap.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		lid_strap.position = Vector3(sx2, 0.0, 0.19)
		lid_pivot.add_child(lid_strap)

	var clasp: MeshInstance3D = MeshInstance3D.new()
	var c_bm: BoxMesh = BoxMesh.new()
	c_bm.size = Vector3(0.11, 0.13, 0.045)
	c_bm.material = brass_mat
	clasp.mesh = c_bm
	clasp.position = Vector3(0.0, -0.02, 0.385)
	lid_pivot.add_child(clasp)

	var chest_gl: OmniLight3D = OmniLight3D.new()
	chest_gl.position = Vector3(0.0, 0.48, 0.12)
	chest_gl.light_color = Color(1.0, 0.80, 0.38)
	chest_gl.light_energy = 0.55
	chest_gl.omni_range = 2.6
	root.add_child(chest_gl)

	var spark_pt: GPUParticles3D = _add_stardust_particles(root, Color(1.0, 0.86, 0.38), 8, Vector3(0.0, 0.42, 0.0), 0.72)
	var star_lbl: Label3D = Label3D.new()
	star_lbl.text = "★"
	star_lbl.font_size = 32
	star_lbl.outline_size = 7
	star_lbl.outline_modulate = Color(0.08, 0.05, 0.02, 1.0)
	star_lbl.modulate = Color(1.0, 0.90, 0.44, 0.94)
	star_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	star_lbl.position = Vector3(0.0, 0.74, 0.0)
	root.add_child(star_lbl)

	var lbl: Label3D = Label3D.new()
	lbl.text = "★ " + cname
	lbl.font_size = 24
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	lbl.modulate = Color(0.98, 0.88, 0.54, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.04, 0.0)
	lbl.visible = false
	root.add_child(lbl)

	var opened: bool = bool(GameState.flags.get(cid, false))
	if opened:
		_chests_found += 1
		lid_pivot.rotation_degrees.x = -105.0
		chest_gl.light_energy = 0.0
		spark_pt.emitting = false
		spark_pt.visible = false
		star_lbl.visible = false
	_chests.append({
		"id": cid,
		"name": cname,
		"node": root,
		"lid_pivot": lid_pivot,
		"chest_gl": chest_gl,
		"spark": spark_pt,
		"star_lbl": star_lbl,
		"lbl": lbl,
		"gold": reward_g,
		"exp": reward_e,
		"opened": opened,
		"phase": randf() * 6.0,
	})

func _spawn_building_doors() -> void:
	_add_door("smithy", "红铁铁匠铺", Vector3(-11.8, 0.0, -3.8))
	_add_door("miner_hall", "红铁矿工公会", Vector3(-18.6, 0.0, -3.8))
	_add_door("guild_hall", "自由同盟议事厅", Vector3(8.2, 1.95, -11.2))
	_add_door("tavern", "余烬灯笼旅店", Vector3(11.8, 0.0, -3.8))
	_add_door("workshop", "加雷斯蒸汽工坊", Vector3(18.6, 0.0, -3.8))

func _add_door(room_id: String, title: String, pos: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Door_" + room_id
	root.position = pos
	add_child(root)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.54
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.12, 1.0)
	ring.position = Vector3(0.0, 0.04, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.84, 0.42, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = mat
	root.add_child(ring)

	var door_emb: Node3D = _build_emblem_badge("door", "▲", Color(1.0, 0.90, 0.54), 38, 0.0112)
	door_emb.position = Vector3(0.0, 1.72, 0.0)
	root.add_child(door_emb)
	_door_emblems.append({"node": door_emb, "base_y": 1.72, "phase": randf() * 6.0})

	var lbl: Label3D = Label3D.new()
	lbl.text = "▲ " + title
	lbl.font_size = 25
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	lbl.modulate = Color(0.98, 0.90, 0.68, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.30, 0.0)
	lbl.visible = false
	root.add_child(lbl)
	_doors.append({"id": room_id, "title": title, "pos": pos, "lbl": lbl})

func _spawn_bounty_board_marker() -> void:
	var root: Node3D = Node3D.new()
	root.name = "BountyBoardMarker"
	root.position = _bounty_pos
	add_child(root)

	_bounty_emblem = _build_emblem_badge("bounty", "⚔", Color(1.0, 0.88, 0.46), 44, 0.0138)
	_bounty_emblem.position = Vector3(0.0, _bounty_emblem_base_y, 0.0)
	root.add_child(_bounty_emblem)
	_add_stardust_particles(root, Color(0.98, 0.36, 0.28), 10, Vector3(0.0, 2.25, 0.0), 0.70)

	var lbl: Label3D = Label3D.new()
	lbl.text = "⚔ 悬赏与讨伐布告栏"
	lbl.font_size = 26
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	lbl.modulate = Color(1.0, 0.88, 0.58, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 2.04, 0.0)
	lbl.visible = false
	root.add_child(lbl)
	_bounty_label = lbl

func _build_town_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 12
	add_child(_ui_layer)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.055, 0.09, 0.90)
	style.border_color = Color(0.90, 0.72, 0.38, 0.88)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	# Mobile-Readable Bottom-Center Touchable Interactive Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -300
	_prompt_panel.offset_right = 300
	_prompt_panel.offset_top = -94
	_prompt_panel.offset_bottom = -36
	_prompt_panel.add_theme_stylebox_override("panel", style)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt_panel.gui_input.connect(_on_prompt_panel_gui_input)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)

	_prompt_lbl = _make_label("", 24, Color(1.0, 0.95, 0.72, 1.0))
	_prompt_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_prompt_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_prompt_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(_prompt_lbl)

	# Obsidian-Gold Chest Opening Reward Settlement Card (Upper-Center)
	var card_st: StyleBoxFlat = StyleBoxFlat.new()
	card_st.bg_color = Color(0.055, 0.05, 0.085, 0.95)
	card_st.border_color = Color(0.96, 0.80, 0.36, 0.96)
	card_st.set_border_width_all(3)
	card_st.set_corner_radius_all(14)
	card_st.content_margin_left = 28
	card_st.content_margin_right = 28
	card_st.content_margin_top = 18
	card_st.content_margin_bottom = 16

	_chest_card_panel = PanelContainer.new()
	_chest_card_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_chest_card_panel.offset_left = -290
	_chest_card_panel.offset_right = 290
	_chest_card_panel.offset_top = 154
	_chest_card_panel.offset_bottom = 318
	_chest_card_panel.add_theme_stylebox_override("panel", card_st)
	_chest_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_chest_card_panel.gui_input.connect(_on_chest_card_gui_input)
	_chest_card_panel.visible = false
	_ui_layer.add_child(_chest_card_panel)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_card_panel.add_child(cv)
	_chest_card_title = _make_label("★ 发现秘藏宝物", 26, Color(1.0, 0.90, 0.46, 1.0))
	_chest_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_card_reward = _make_label("", 22, Color(0.98, 0.95, 0.86, 1.0))
	_chest_card_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_card_lvl = _make_label("", 19, Color(0.56, 0.96, 0.68, 1.0))
	_chest_card_lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_card_lvl.visible = false
	_chest_card_hint = _make_label("轻触或按交互键继续", 16, Color(0.76, 0.72, 0.64, 0.88))
	_chest_card_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_chest_card_title)
	cv.add_child(_chest_card_reward)
	cv.add_child(_chest_card_lvl)
	cv.add_child(_chest_card_hint)

	# Mobile-Readable Top-Center District & Reward Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -340
	_toast_panel.offset_right = 340
	_toast_panel.offset_top = 24
	_toast_panel.offset_bottom = 78
	_toast_panel.add_theme_stylebox_override("panel", style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_label("", 23, Color(1.0, 0.90, 0.50, 1.0))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)

	# Mobile-Readable Bounty Board Modal (Act I 5-Battle Hub)
	_bounty_panel = PanelContainer.new()
	_bounty_panel.set_anchors_preset(Control.PRESET_CENTER)
	_bounty_panel.offset_left = -390
	_bounty_panel.offset_right = 390
	_bounty_panel.offset_top = -265
	_bounty_panel.offset_bottom = 265
	var b_st: StyleBoxFlat = StyleBoxFlat.new()
	b_st.bg_color = Color(0.06, 0.05, 0.09, 0.96)
	b_st.border_color = Color(0.95, 0.78, 0.40, 0.92)
	b_st.set_border_width_all(2)
	b_st.set_corner_radius_all(10)
	b_st.content_margin_left = 24
	b_st.content_margin_right = 24
	b_st.content_margin_top = 18
	b_st.content_margin_bottom = 18
	_bounty_panel.add_theme_stylebox_override("panel", b_st)
	_bounty_panel.visible = false
	_ui_layer.add_child(_bounty_panel)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	_bounty_panel.add_child(bv)
	var btitle: Label = _make_label("◆  红铁镇 · 悬赏与讨伐布告栏", 28, Color(1.0, 0.88, 0.50, 1.0))
	btitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(btitle)
	var bsub: Label = _make_label("选择要出击的红铁镇战区（战后自动返回广场）：", 19, Color(0.84, 0.80, 0.72, 0.92))
	bsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(bsub)

	var btn_st_n: StyleBoxFlat = StyleBoxFlat.new()
	btn_st_n.bg_color = Color(0.10, 0.11, 0.16, 0.96)
	btn_st_n.border_color = Color(0.76, 0.60, 0.30, 0.88)
	btn_st_n.set_border_width_all(2)
	btn_st_n.set_corner_radius_all(8)
	btn_st_n.content_margin_left = 18
	btn_st_n.content_margin_right = 18
	var btn_st_h: StyleBoxFlat = btn_st_n.duplicate() as StyleBoxFlat
	btn_st_h.bg_color = Color(0.22, 0.17, 0.10, 0.98)
	btn_st_h.border_color = Color(1.0, 0.86, 0.46, 1.0)

	var entries: Array = [
		["◆  通风井口魔物清剿  ·  7只魔物（可重复刷级 / 采星铁）", "act1_vent_swarm", false],
		["✦  精英悬赏：星蚀熔岩巨像  ·  掉落【星蚀熔核】", "act1_colossus_bounty", false],
		["❖  主线：红铁下层矿道高地营救战  ·  7敌混编", "act1_mine_rescue", false],
		["★  第一幕终章：红铁熔炉核心  ·  Boss 凯恩与四近卫", "boss_kain", true],
	]
	for ent: Array in entries:
		var btn: Button = Button.new()
		btn.text = str(ent[0])
		btn.custom_minimum_size = Vector2(0, 60)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.52, 1.0))
		btn.add_theme_stylebox_override("normal", btn_st_n)
		btn.add_theme_stylebox_override("hover", btn_st_h)
		btn.add_theme_stylebox_override("pressed", btn_st_h)
		if font_resource != null:
			btn.add_theme_font_override("font", font_resource)
		var bid: String = str(ent[1])
		var is_kain: bool = bool(ent[2])
		btn.pressed.connect(func() -> void: _launch_bounty_battle(bid, is_kain))
		bv.add_child(btn)

	var close_btn: Button = Button.new()
	close_btn.text = "关 闭"
	close_btn.custom_minimum_size = Vector2(220, 52)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 22)
	close_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	close_btn.add_theme_stylebox_override("normal", btn_st_n)
	close_btn.add_theme_stylebox_override("hover", btn_st_h)
	close_btn.add_theme_stylebox_override("pressed", btn_st_h)
	if font_resource != null:
		close_btn.add_theme_font_override("font", font_resource)
	close_btn.pressed.connect(_close_bounty_board)
	bv.add_child(close_btn)

func _make_label(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font_resource != null:
		l.add_theme_font_override("font", font_resource)
	return l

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

func _update_district_toast() -> void:
	if _hero == null:
		return
	var p: Vector3 = _hero.global_position
	var d_name: String = "中央 · 大熔炉广场"
	if p.z > 14.5:
		d_name = "河畔 · 老码头与星莓园"
	elif p.z > 5.8:
		d_name = "南岸 · 枫林运河步道"
	elif p.z < -7.2:
		d_name = "北区 · 自由同盟高台"
	elif p.x < -9.0:
		d_name = "西区 · 矿石集市"
	elif p.x > 9.0:
		d_name = "东区 · 旅店与工坊"
	if d_name != _cur_district:
		var was_empty: bool = (_cur_district == "")
		_cur_district = d_name
		if not was_empty:
			_show_toast("❖  红铁镇 · " + d_name)

func _refresh_quest_markers_and_hud() -> void:
	for npc: Dictionary in _npcs:
		var badge_root: Node3D = npc["badge_root"] as Node3D
		var badge_bg: Sprite3D = npc["badge_bg"] as Sprite3D
		var badge_lbl: Label3D = npc["badge_lbl"] as Label3D
		var badge_ol: OmniLight3D = npc["badge_ol"] as OmniLight3D
		var tag: Label3D = npc["tag"] as Label3D
		var qid: String = str(npc["quest_id"])
		var base_name: String = str(npc["name"])

		var show_badge: bool = false
		var b_text: String = ""
		var b_col: Color = Color(1.0, 0.88, 0.36, 1.0)
		var emb_kind: String = "main_quest"
		var prefix: String = ""
		var t_col: Color = Color(0.96, 0.92, 0.82)

		if qid == "mq_mine":
			var st_mq: String = GameState.get_quest_status(qid)
			if st_mq != "completed":
				show_badge = true
				emb_kind = "main_quest"
				b_text = "！" if not bool(GameState.flags.get("baldo_met", false)) else "◆"
				b_col = Color(1.0, 0.90, 0.38, 1.0)
				prefix = "【主线】"
				t_col = Color(1.0, 0.88, 0.44)
		elif qid != "":
			var st: String = GameState.get_quest_status(qid)
			if st == "available":
				show_badge = true
				emb_kind = "side_avail"
				b_text = "！"
				b_col = Color(0.62, 0.94, 1.0, 1.0)
				prefix = "【支线委托】"
				t_col = Color(0.58, 0.90, 1.0)
			elif st == "ready":
				show_badge = true
				emb_kind = "side_ready"
				b_text = "？"
				b_col = Color(1.0, 0.92, 0.42, 1.0)
				prefix = "【可交付】"
				t_col = Color(0.58, 0.98, 0.66)

		badge_root.visible = show_badge
		badge_lbl.text = b_text
		badge_lbl.modulate = b_col
		if show_badge:
			badge_bg.texture = _get_emblem_tex(emb_kind)
			badge_ol.light_color = b_col
		npc["tag_prefix"] = prefix
		npc["tag_col"] = t_col
		tag.text = prefix + base_name

	for pk: Dictionary in _pickups:
		var qid: String = str(pk["quest_id"])
		var st: String = GameState.get_quest_status(qid)
		var pnode: Node3D = pk["node"] as Node3D
		pnode.visible = (st == "available" or st == "active")

func _play_arrival_sequence() -> void:
	if _hero != null:
		_hero.input_enabled = false
	if not bool(GameState.flags.get("baldo_met", false)) and _story_mgr != null and FileAccess.file_exists("res://data/story/act1_arrival.json"):
		_talking = true
		_story_mgr.start_story("res://data/story/act1_arrival.json")
		await _story_mgr.sequence_finished
		_talking = false
	if _hero != null:
		_hero.input_enabled = true

func _update_citizens(delta: float) -> void:
	for cz: Dictionary in _citizens:
		var node: Node3D = cz["node"] as Node3D
		var sp: Sprite3D = cz["sprite"] as Sprite3D
		var mat: ShaderMaterial = cz["mat"] as ShaderMaterial
		var spd: float = float(cz["speed"])

		if spd > 0.05:
			var pt: float = float(cz["pause_timer"])
			if pt > 0.0:
				cz["pause_timer"] = pt - delta
				if bool(cz["using_walk"]):
					cz["using_walk"] = false
					var itex: Texture2D = cz["idle_tex"] as Texture2D
					if itex != null:
						sp.texture = itex
						sp.hframes = 1
						sp.frame = 0
						if mat != null:
							mat.set_shader_parameter("sprite_tex", itex)
							mat.set_shader_parameter("frame_count", 1.0)
							mat.set_shader_parameter("current_frame", 0.0)
				sp.position.y = 0.70 + sin(_time * 2.6 + float(cz["walk_phase"])) * 0.015
			else:
				var dest: Vector3 = (cz["pos_b"] as Vector3) if bool(cz["target_b"]) else (cz["pos_a"] as Vector3)
				var diff: Vector3 = dest - node.position
				diff.y = 0.0
				var dist: float = diff.length()
				if dist < 0.25:
					cz["target_b"] = not bool(cz["target_b"])
					cz["pause_timer"] = randf_range(1.6, 3.8)
				else:
					var dir: Vector3 = diff / dist
					node.position += dir * spd * delta
					if absf(dir.x) > 0.08:
						sp.flip_h = (dir.x < 0.0)
					var wtex: Texture2D = cz["walk_tex"] as Texture2D
					if wtex != null:
						if not bool(cz["using_walk"]):
							cz["using_walk"] = true
							sp.texture = wtex
							sp.hframes = 6
							if mat != null:
								mat.set_shader_parameter("sprite_tex", wtex)
								mat.set_shader_parameter("frame_count", 6.0)
						cz["walk_phase"] = float(cz["walk_phase"]) + delta * 7.5
						var fidx: int = int(floor(float(cz["walk_phase"]))) % 6
						sp.frame = fidx
						if mat != null:
							mat.set_shader_parameter("current_frame", float(fidx))
					sp.position.y = 0.70 + absf(sin(float(cz["walk_phase"]) * 1.4)) * 0.035
		else:
			sp.position.y = 0.70 + sin(_time * 2.4 + float(cz["walk_phase"])) * 0.015

		var bubble: Label3D = cz["bubble"] as Label3D
		var bshow: float = float(cz["bubble_show"])
		if bshow > 0.0:
			cz["bubble_show"] = bshow - delta
			var alpha: float = clampf(minf(bshow, 3.2 - bshow) * 2.2, 0.0, 0.96)
			bubble.modulate = Color(1.0, 0.96, 0.84, alpha)
			bubble.outline_modulate = Color(0.05, 0.04, 0.08, alpha)
		else:
			bubble.modulate.a = 0.0
			bubble.outline_modulate.a = 0.0
			var btimer: float = float(cz["bubble_timer"]) - delta
			cz["bubble_timer"] = btimer
			if btimer <= 0.0:
				cz["bubble_timer"] = randf_range(7.0, 14.0)
				if _hero != null and _hero.global_position.distance_to(node.global_position) < 11.5:
					var lines: Array = cz["lines"] as Array
					if not lines.is_empty():
						bubble.text = "“" + str(lines[randi() % lines.size()]) + "”"
						cz["bubble_show"] = 3.2

func _apply_label_fade(lbl: Label3D, target_pos: Vector3, base_col: Color, fade_start: float = 3.6, fade_end: float = 5.2) -> void:
	if lbl == null or _hero == null:
		return
	var dist: float = _hero.global_position.distance_to(target_pos)
	if dist > fade_end:
		lbl.visible = false
		return
	lbl.visible = true
	var t_fade: float = clampf((fade_end - dist) / maxf(fade_end - fade_start, 0.1), 0.0, 1.0)
	var alpha: float = t_fade * 0.90
	lbl.modulate = Color(base_col.r, base_col.g, base_col.b, alpha)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, alpha)

func _update_proximity_labels() -> void:
	if _hero == null:
		return
	for dr: Dictionary in _doors:
		var lbl: Label3D = dr.get("lbl", null) as Label3D
		_apply_label_fade(lbl, dr["pos"] as Vector3, Color(0.98, 0.90, 0.68), 6.5, 9.5)
	if _bounty_label != null:
		_apply_label_fade(_bounty_label, _bounty_pos, Color(1.0, 0.88, 0.58), 7.0, 10.5)
	for npc: Dictionary in _npcs:
		var nnode: Node3D = npc["node"] as Node3D
		var tag: Label3D = npc.get("tag", null) as Label3D
		var tcol: Color = npc.get("tag_col", Color(0.96, 0.92, 0.82)) as Color
		if nnode != null:
			_apply_label_fade(tag, nnode.global_position, tcol, 7.5, 11.5)
	for ch: Dictionary in _chests:
		var cnode: Node3D = ch["node"] as Node3D
		var lbl: Label3D = ch.get("lbl", null) as Label3D
		if bool(ch["opened"]):
			if lbl != null:
				lbl.visible = false
			continue
		if cnode != null:
			_apply_label_fade(lbl, cnode.global_position, Color(0.98, 0.88, 0.54), 6.5, 9.5)
	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		var lbl: Label3D = pk.get("lbl", null) as Label3D
		var bcol: Color = pk.get("base_col", Color(0.96, 0.90, 0.68)) as Color
		if pnode != null and pnode.visible:
			_apply_label_fade(lbl, pnode.global_position, bcol, 7.0, 10.5)

func _process(delta: float) -> void:
	_time += delta
	for npc: Dictionary in _npcs:
		var sp: Sprite3D = npc["sprite"] as Sprite3D
		if sp != null:
			sp.position.y = 0.72 + sin(_time * 2.8 + float(npc["phase"])) * 0.018
		var badge_root: Node3D = npc["badge_root"] as Node3D
		if badge_root != null and badge_root.visible:
			var ph: float = float(npc["phase"])
			badge_root.position.y = 2.24 + sin(_time * 4.2 + ph) * 0.08
			var sc_b: float = 1.0 + sin(_time * 3.4 + ph) * 0.06
			badge_root.scale = Vector3.ONE * sc_b

	_update_citizens(delta)
	_update_proximity_labels()

	for bc: Dictionary in _beacons:
		var mat_bc: StandardMaterial3D = bc["mat"] as StandardMaterial3D
		var base_c: Color = bc["col"] as Color
		var base_a: float = float(bc["base_a"])
		if mat_bc != null:
			var pulse: float = base_a + sin(_time * 3.2 + float(bc["phase"])) * (base_a * 0.35)
			mat_bc.albedo_color = Color(base_c.r, base_c.g, base_c.b, maxf(pulse, 0.02))

	for de: Dictionary in _door_emblems:
		var dn: Node3D = de["node"] as Node3D
		if dn != null:
			var dph: float = float(de["phase"])
			dn.position.y = float(de["base_y"]) + sin(_time * 3.6 + dph) * 0.06
			dn.scale = Vector3.ONE * (1.0 + sin(_time * 3.0 + dph) * 0.04)

	if _bounty_emblem != null:
		_bounty_emblem.position.y = _bounty_emblem_base_y + sin(_time * 3.8) * 0.07
		_bounty_emblem.scale = Vector3.ONE * (1.0 + sin(_time * 3.2) * 0.05)

	for ch: Dictionary in _chests:
		if not bool(ch["opened"]):
			var st_lbl: Label3D = ch.get("star_lbl", null) as Label3D
			if st_lbl != null and st_lbl.visible:
				var cph: float = float(ch.get("phase", 0.0))
				st_lbl.position.y = 0.74 + sin(_time * 4.0 + cph) * 0.05
				st_lbl.modulate.a = 0.74 + sin(_time * 5.2 + cph) * 0.22

	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		if pnode.visible:
			var pph: float = float(pk["phase"])
			var emb_pk: Node3D = pk.get("emblem", null) as Node3D
			if emb_pk != null:
				emb_pk.position.y = 1.56 + sin(_time * 4.0 + pph) * 0.07
				emb_pk.scale = Vector3.ONE * (1.0 + sin(_time * 3.4 + pph) * 0.05)
			if str(pk["quest_id"]) != "sq_berry":
				var orb: Node3D = pk["orb"] as Node3D
				if orb != null:
					orb.position.y = float(pk.get("base_y", 0.22)) + sin(_time * 3.8 + pph) * 0.04

	if _talking or _opening_chest or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	_update_district_toast()

	# Priority 1: Hidden Exploration Chests
	_nearest_chest = {}
	for ch: Dictionary in _chests:
		if bool(ch["opened"]):
			continue
		var cnode: Node3D = ch["node"] as Node3D
		if _hero.global_position.distance_to(cnode.global_position) < 2.2:
			_nearest_chest = ch
			break
	if not _nearest_chest.is_empty():
		_nearest_pickup = {}
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "★ 开启宝箱 · 【" + str(_nearest_chest["name"]) + "】"
		return

	# Priority 2: Side Quest Pickups
	_nearest_pickup = {}
	var best_pd: float = 2.2
	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		if not pnode.visible:
			continue
		var d: float = _hero.global_position.distance_to(pnode.global_position)
		if d < best_pd:
			best_pd = d
			_nearest_pickup = pk
	if not _nearest_pickup.is_empty():
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "◈ 搜查目标 · 【" + str(_nearest_pickup["name"]) + "】"
		return

	# Priority 3: Bounty Board (Plaza)
	_near_bounty_board = _hero.global_position.distance_to(_bounty_pos) < 2.3
	if _near_bounty_board:
		_nearest_door = {}
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "⚔ 查看 · 【悬赏与讨伐布告栏】"
		return

	# Priority 4: Enterable Building Doorways
	_nearest_door = {}
	for dr: Dictionary in _doors:
		var dpos: Vector3 = dr["pos"] as Vector3
		if _hero.global_position.distance_to(dpos) < 1.9:
			_nearest_door = dr
			break
	if not _nearest_door.is_empty():
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "▲ 进入 · 【" + str(_nearest_door["title"]) + "】"
		return

	# Priority 5: Town NPCs
	_nearest_npc = {}
	var best_d: float = 2.6
	for npc: Dictionary in _npcs:
		var nnode: Node3D = npc["node"] as Node3D
		var d: float = _hero.global_position.distance_to(nnode.global_position)
		if d < best_d:
			best_d = d
			_nearest_npc = npc

	if not _nearest_npc.is_empty():
		_prompt_panel.visible = true
		_prompt_lbl.text = "✦ 对话 · " + str(_nearest_npc["name"])
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _talking:
		return
	if _opening_chest:
		if _chest_card_panel.visible and _chest_card_can_dismiss:
			if event is InputEventKey:
				var kc: InputEventKey = event as InputEventKey
				if kc.pressed and not kc.echo:
					_closing_reward_card = true
					get_viewport().set_input_as_handled()
			elif event is InputEventMouseButton:
				var mc: InputEventMouseButton = event as InputEventMouseButton
				if mc.pressed:
					_closing_reward_card = true
					get_viewport().set_input_as_handled()
			elif event is InputEventScreenTouch:
				var tc: InputEventScreenTouch = event as InputEventScreenTouch
				if tc.pressed:
					_closing_reward_card = true
					get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_F1:
				get_tree().change_scene_to_file("res://scenes/world/m0_border_bridge.tscn")
				return
			elif ke.physical_keycode == KEY_F3:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
				return
			elif ke.physical_keycode == KEY_F4:
				get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
				return
			elif ke.physical_keycode == KEY_F5:
				get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
				return
			elif ke.physical_keycode == KEY_F7:
				get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
				return
			if _bounty_open:
				if ke.physical_keycode == KEY_ESCAPE:
					_close_bounty_board()
				return
			if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE:
				_trigger_current_interaction()

func _trigger_current_interaction() -> void:
	if _talking or _opening_chest or _bounty_open:
		return
	if not _nearest_chest.is_empty():
		_open_chest(_nearest_chest)
	elif not _nearest_pickup.is_empty():
		_collect_pickup(_nearest_pickup)
	elif _near_bounty_board:
		_open_bounty_board()
	elif not _nearest_door.is_empty():
		_enter_building(_nearest_door)
	elif not _nearest_npc.is_empty():
		_start_npc_dialogue(_nearest_npc)

func _on_prompt_panel_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_trigger_current_interaction()
			_prompt_panel.accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_trigger_current_interaction()
			_prompt_panel.accept_event()

func _on_chest_card_gui_input(event: InputEvent) -> void:
	if not _chest_card_can_dismiss:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_closing_reward_card = true
		_chest_card_panel.accept_event()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_closing_reward_card = true
		_chest_card_panel.accept_event()

func _enter_building(dr: Dictionary) -> void:
	_sfx.play_ui_confirm()
	GameState.interior_id = str(dr["id"])
	GameState.town_return_pos = (dr["pos"] as Vector3) + Vector3(0.0, 0.0, 1.8)
	get_tree().change_scene_to_file("res://scenes/world/act1_town_interior.tscn")

func _open_chest(ch: Dictionary) -> void:
	if _opening_chest or bool(ch["opened"]):
		return
	ch["opened"] = true
	_opening_chest = true
	_closing_reward_card = false
	_chest_card_can_dismiss = false
	_prompt_panel.visible = false
	if _hero != null:
		_hero.input_enabled = false

	var cnode: Node3D = ch["node"] as Node3D
	var lid_pivot: Node3D = ch.get("lid_pivot", null) as Node3D
	var chest_gl: OmniLight3D = ch.get("chest_gl", null) as OmniLight3D
	var spark_pt: GPUParticles3D = ch.get("spark", null) as GPUParticles3D
	var star_lbl: Label3D = ch.get("star_lbl", null) as Label3D
	var lbl: Label3D = ch.get("lbl", null) as Label3D

	if spark_pt != null:
		spark_pt.emitting = false
	if star_lbl != null:
		star_lbl.visible = false
	if lbl != null:
		lbl.visible = false

	_sfx.play_ui_confirm()

	# Step 1: 0.14s squash wind-up anticipation
	if cnode != null:
		var wind_tw: Tween = create_tween()
		wind_tw.tween_property(cnode, "scale", Vector3(1.10, 0.84, 1.10), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		wind_tw.tween_property(cnode, "scale", Vector3.ONE, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await wind_tw.finished

	# Step 2: Lid swings open to -108 deg + burst fountain + light flash + rising golden orb
	if lid_pivot != null:
		var lid_tw: Tween = create_tween()
		lid_tw.tween_property(lid_pivot, "rotation_degrees:x", -108.0, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if cnode != null:
		_spawn_chest_burst_fx(cnode)

	if chest_gl != null:
		var gl_tw: Tween = create_tween()
		gl_tw.tween_property(chest_gl, "light_energy", 4.5, 0.12)
		gl_tw.tween_property(chest_gl, "light_energy", 0.12, 0.55)

	await get_tree().create_timer(0.38).timeout

	# Step 3: Grant rewards & show Obsidian-Gold chest reward card
	_chests_found += 1
	GameState.flags[str(ch["id"])] = true
	var r_gold: int = int(ch["gold"])
	var r_exp: int = int(ch["exp"])
	var lvs: Array[String] = GameState.grant_battle_rewards(r_exp, r_gold, false)
	_sfx.play_victory()
	_refresh_quest_markers_and_hud()

	_chest_card_title.text = "★ 开启秘藏 · 【" + str(ch["name"]) + "】"
	_chest_card_reward.text = "+" + str(r_gold) + " 星币   ·   +" + str(r_exp) + " EXP"
	if not lvs.is_empty():
		_chest_card_lvl.text = "✦ 等级提升：" + ", ".join(lvs)
		_chest_card_lvl.visible = true
	else:
		_chest_card_lvl.visible = false
	_chest_card_panel.visible = true
	_chest_card_panel.modulate.a = 0.0
	var card_in: Tween = create_tween()
	card_in.tween_property(_chest_card_panel, "modulate:a", 1.0, 0.18)

	var elapsed: float = 0.0
	while elapsed < 1.50:
		if elapsed >= 0.45:
			_chest_card_can_dismiss = true
		if _closing_reward_card:
			break
		await get_tree().process_frame
		elapsed += get_process_delta_time()

	var card_out: Tween = create_tween()
	card_out.tween_property(_chest_card_panel, "modulate:a", 0.0, 0.18)
	await card_out.finished
	_chest_card_panel.visible = false
	_chest_card_can_dismiss = false
	_opening_chest = false
	if _hero != null and not _talking and not _bounty_open:
		_hero.input_enabled = true

func _spawn_chest_burst_fx(parent: Node3D) -> void:
	var burst: GPUParticles3D = GPUParticles3D.new()
	burst.position = Vector3(0.0, 0.34, 0.04)
	burst.amount = 28
	burst.lifetime = 0.95
	burst.one_shot = true
	burst.explosiveness = 0.92
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.15)
	pm.spread = 48.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3(0.0, -2.4, 0.0)
	burst.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bmat.albedo_texture = _get_spark_tex()
	bmat.albedo_color = Color(1.0, 0.90, 0.44, 1.0)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = bmat
	burst.draw_pass_1 = qm
	parent.add_child(burst)
	burst.emitting = true

	var orb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var omat: StandardMaterial3D = StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(1.0, 0.92, 0.46, 0.95)
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = omat
	orb.mesh = sm
	orb.position = Vector3(0.0, 0.28, 0.05)
	parent.add_child(orb)

	var orb_tw: Tween = create_tween()
	orb_tw.set_parallel(true)
	orb_tw.tween_property(orb, "position:y", 1.32, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	orb_tw.tween_property(orb, "scale", Vector3.ONE * 1.35, 0.36)
	orb_tw.tween_property(omat, "albedo_color:a", 0.0, 0.78)
	orb_tw.set_parallel(false)
	orb_tw.tween_callback(orb.queue_free)

	get_tree().create_timer(1.3).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)

func _open_bounty_board() -> void:
	_bounty_open = true
	_prompt_panel.visible = false
	_bounty_panel.visible = true
	_sfx.play_ui_confirm()
	if _hero != null:
		_hero.input_enabled = false

func _close_bounty_board() -> void:
	_bounty_open = false
	_bounty_panel.visible = false
	_sfx.play_ui_move()
	if _hero != null:
		_hero.input_enabled = true

func _launch_bounty_battle(battle_id: String, is_kain: bool) -> void:
	_close_bounty_board()
	_sfx.play_ui_confirm()
	if _hero != null:
		GameState.town_return_pos = _hero.global_position
	if is_kain:
		get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
	else:
		GameState.pending_act1_battle = battle_id
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")

func _collect_pickup(pk: Dictionary) -> void:
	var qid: String = str(pk["quest_id"])
	_sfx.play_ui_confirm()
	if qid == "sq_spy" and not bool(GameState.flags.get("spy_ambush_cleared", false)):
		_show_toast("⚠ 糟了！星枢密探在暗巷设伏——迎战！")
		if _hero != null:
			GameState.town_return_pos = _hero.global_position
		GameState.pending_act1_battle = "act1_spy_ambush"
		await get_tree().create_timer(0.75).timeout
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
		return
	GameState.set_quest_status(qid, "ready")
	_refresh_quest_markers_and_hud()
	_show_toast("✦ 获得任务物品【" + str(pk["name"]) + "】！回去交付委托吧")

func _start_npc_dialogue(npc: Dictionary) -> void:
	_talking = true
	_prompt_panel.visible = false
	_sfx.play_ui_confirm()
	if _hero != null:
		_hero.input_enabled = false

	var nid: String = str(npc["id"])
	var qid: String = str(npc["quest_id"])
	var st: String = GameState.get_quest_status(qid) if qid != "" else ""
	var story_file: String = str(npc["story_start"])
	var completing_side: bool = false

	if qid != "" and qid != "mq_mine" and st == "ready" and str(npc["story_done"]) != "":
		story_file = str(npc["story_done"])
		completing_side = true

	if _story_mgr != null and story_file != "":
		_story_mgr.start_story(story_file)
		await _story_mgr.sequence_finished

	if nid == "baldo":
		var first_map_gift: bool = not bool(GameState.flags.get("red_iron_map_unlocked", false))
		GameState.flags["baldo_met"] = true
		GameState.save_game()
		if first_map_gift and _minimap != null:
			_minimap.unlock_map_with_tutorial()
		else:
			_show_toast("★ 主线推进：前往下层矿道（点击右上角「传」快速前往）")
	elif completing_side:
		var q_info: Dictionary = GameState.quests[qid]
		var lvs: Array[String] = GameState.complete_side_quest(qid)
		var lv_str: String = (" · 升级：" + ", ".join(lvs)) if not lvs.is_empty() else ""
		_sfx.play_victory()
		_show_toast("★ 支线完成！+" + str(q_info["reward_gold"]) + " 星币 · +" + str(q_info["reward_exp"]) + " EXP" + lv_str)
	elif qid != "" and qid != "mq_mine" and st == "available":
		GameState.set_quest_status(qid, "active")
		_show_toast("◇ 接取支线：" + str(GameState.quests[qid]["title"]))

	_refresh_quest_markers_and_hud()
	_talking = false
	if _hero != null:
		_hero.input_enabled = true

# === Pixel Diamond Emblem, Beacon Beam & Stardust Particle Helpers ===

func _get_emblem_tex(kind: String) -> Texture2D:
	if _emblem_tex_cache.has(kind):
		return _emblem_tex_cache[kind] as Texture2D
	var fill_c: Color
	var border_c: Color
	var glow_c: Color
	match kind:
		"main_quest":
			fill_c = Color(0.38, 0.22, 0.05, 1.0)
			border_c = Color(1.0, 0.88, 0.34, 1.0)
			glow_c = Color(1.0, 0.78, 0.24, 1.0)
		"side_avail":
			fill_c = Color(0.08, 0.22, 0.44, 1.0)
			border_c = Color(0.46, 0.90, 1.0, 1.0)
			glow_c = Color(0.36, 0.82, 1.0, 1.0)
		"side_ready":
			fill_c = Color(0.08, 0.32, 0.20, 1.0)
			border_c = Color(0.98, 0.88, 0.36, 1.0)
			glow_c = Color(0.44, 0.96, 0.62, 1.0)
		"pickup":
			fill_c = Color(0.24, 0.18, 0.08, 1.0)
			border_c = Color(1.0, 0.90, 0.44, 1.0)
			glow_c = Color(1.0, 0.84, 0.38, 1.0)
		"door":
			fill_c = Color(0.26, 0.17, 0.09, 1.0)
			border_c = Color(0.96, 0.82, 0.44, 1.0)
			glow_c = Color(0.96, 0.76, 0.36, 1.0)
		"bounty":
			fill_c = Color(0.38, 0.07, 0.09, 1.0)
			border_c = Color(1.0, 0.82, 0.36, 1.0)
			glow_c = Color(0.96, 0.28, 0.28, 1.0)
		_:
			fill_c = Color(0.14, 0.14, 0.20, 1.0)
			border_c = Color(0.92, 0.80, 0.44, 1.0)
			glow_c = Color(0.92, 0.80, 0.44, 1.0)
	var tex: Texture2D = _make_diamond_emblem_tex(fill_c, border_c, glow_c)
	_emblem_tex_cache[kind] = tex
	return tex

func _make_diamond_emblem_tex(fill_col: Color, border_col: Color, glow_col: Color) -> Texture2D:
	var sz: int = 48
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = 23.5
	for py: int in range(sz):
		for px: int in range(sz):
			var dx: float = absf(float(px) - half)
			var dy: float = absf(float(py) - half)
			var md: float = dx + dy
			var col: Color = Color(0.0, 0.0, 0.0, 0.0)
			if md <= 13.5:
				var grad: float = clampf(1.0 - (md / 13.5) * 0.42, 0.52, 1.05)
				var top_lit: float = 1.12 if float(py) < half else 0.88
				col = Color(minf(fill_col.r * grad * top_lit, 1.0), minf(fill_col.g * grad * top_lit, 1.0), minf(fill_col.b * grad * top_lit, 1.0), 0.96)
			elif md <= 15.2:
				col = Color(0.06, 0.05, 0.08, 1.0)
			elif md <= 18.2:
				var top_b: float = 1.10 if float(py) <= half else 0.78
				col = Color(minf(border_col.r * top_b, 1.0), minf(border_col.g * top_b, 1.0), minf(border_col.b * top_b, 1.0), 1.0)
			elif md <= 19.8:
				col = Color(0.05, 0.04, 0.07, 0.92)
			elif md <= 24.5:
				var g_a: float = clampf((24.5 - md) / 4.7, 0.0, 1.0)
				col = Color(glow_col.r, glow_col.g, glow_col.b, pow(g_a, 1.8) * 0.42)
			img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)

func _build_emblem_badge(kind: String, glyph: String, glyph_col: Color, glyph_sz: int, px_sz: float) -> Node3D:
	var holder: Node3D = Node3D.new()
	var bg: Sprite3D = Sprite3D.new()
	bg.texture = _get_emblem_tex(kind)
	bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bg.shaded = false
	bg.pixel_size = px_sz
	bg.render_priority = 1
	holder.add_child(bg)

	var lbl: Label3D = Label3D.new()
	lbl.text = glyph
	lbl.font_size = glyph_sz
	lbl.outline_size = 9
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = glyph_col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.render_priority = 3
	lbl.position = Vector3(0.0, 0.01, 0.02)
	holder.add_child(lbl)
	return holder

func _get_spark_tex() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for py: int in range(16):
		for px: int in range(16):
			var d: float = absf(float(px) - 7.5) + absf(float(py) - 7.5)
			var a: float = clampf(pow(maxf(0.0, 1.0 - d / 7.5), 1.6), 0.0, 1.0)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex

func _add_beacon_beam(parent: Node3D, col: Color, height: float, base_radius: float) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(base_radius * 2.4, base_radius * 2.4)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_texture = _get_spark_tex()
	dmat.albedo_color = Color(col.r, col.g, col.b, 0.24)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.material = dmat
	disc.mesh = pm
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc)

	var col_mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = base_radius * 0.42
	cm.bottom_radius = base_radius
	cm.height = height
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_texture = _get_beam_grad_tex()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.22)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.material = bmat
	col_mi.mesh = cm
	col_mi.position = Vector3(0.0, height * 0.5, 0.0)
	col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(col_mi)
	_beacons.append({"mat": bmat, "col": col, "base_a": 0.22, "phase": randf() * 6.0})

func _get_beam_grad_tex() -> Texture2D:
	if _beam_grad_tex != null:
		return _beam_grad_tex
	var h: int = 64
	var img: Image = Image.create(4, h, false, Image.FORMAT_RGBA8)
	for py: int in range(h):
		# py=0 is top of CylinderMesh UV (v=0), py=h-1 is bottom (v=1)
		var t: float = float(py) / float(h - 1)
		var top_fade: float = pow(clampf((t - 0.08) / 0.92, 0.0, 1.0), 2.2)
		var bot_soft: float = clampf((1.0 - t) / 0.10, 0.35, 1.0)
		var a: float = clampf(top_fade * bot_soft * 0.85, 0.0, 1.0)
		for px: int in range(4):
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	_beam_grad_tex = ImageTexture.create_from_image(img)
	return _beam_grad_tex

func _add_stardust_particles(parent: Node3D, col: Color, amount: int, origin: Vector3, spread_r: float) -> GPUParticles3D:
	var pt: GPUParticles3D = GPUParticles3D.new()
	pt.position = origin
	pt.amount = amount
	pt.lifetime = 1.7
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = spread_r * 0.45
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.75
	pm.gravity = Vector3(0.0, 0.12, 0.0)
	pt.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_texture = _get_spark_tex()
	pmat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = pmat
	pt.draw_pass_1 = qm
	parent.add_child(pt)
	return pt
