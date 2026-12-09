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
var _bounty_pos: Vector3 = Vector3(8.2, 0.0, -3.4)
var _bounty_open: bool = false
var _chests_found: int = 0
var _talking: bool = false
var _time: float = 0.0
var _cur_district: String = ""

# Clean Minimal HUD (Prompt & Toast only — top corners belong to MobileTouchOverlay's compact gilded HUD)
var _ui_layer: CanvasLayer
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween
var _bounty_panel: PanelContainer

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
	cp.setup(_hero, "红铁镇·星辉石碑", Vector3(6.8, 0.0, 2.2))
	add_child(cp)
	_build_town_hud()
	_minimap = TownMinimapOverlay.new()
	_minimap.setup(_hero, _npcs, _pickups, _chests, _doors, font_resource)
	add_child(_minimap)
	_refresh_quest_markers_and_hud()
	call_deferred("_play_arrival_sequence")

func _spawn_town_npcs() -> void:
	# 1. Central Great Forge Plaza: 老铁匠 巴尔多
	_add_npc("baldo", "老铁匠 巴尔多", Vector3(-3.2, 0.0, -1.8), "res://assets/sprites/hero_baldo.png", Color(1.0, 0.72, 0.38), "mq_mine", "res://data/story/act1_baldo.json", "")
	# 2. North Elevated Guild Terrace (+1.85m!): 铁腕统帅 瓦格纳 (offset left of Guild Hall door to avoid label overlap)
	_add_npc("wagner", "铁腕统帅 瓦格纳", Vector3(-0.6, 1.85, -9.2), "res://assets/sprites/npc_wagner.png", Color(0.96, 0.48, 0.38), "sq_spy", "res://data/story/act1_wagner.json", "res://data/story/act1_wagner_done.json")
	# 3. East Steam Workshop Quarter: 蒸汽工匠 加雷斯
	_add_npc("gareth", "蒸汽工匠 加雷斯", Vector3(23.2, 0.0, -2.4), "res://assets/sprites/npc_gareth.png", Color(0.76, 0.90, 1.0), "sq_valve", "res://data/story/act1_gareth.json", "res://data/story/act1_gareth_done.json")
	# 4. East Ember-Lantern Tavern: 旅店老板娘 玛莎
	var martha_sp: String = "res://assets/sprites/npc_martha.png" if ResourceLoader.exists("res://assets/sprites/npc_martha.png") else "res://assets/sprites/hero_mia.png"
	_add_npc("martha", "旅店老板娘 玛莎", Vector3(15.2, 0.0, -2.6), martha_sp, Color(1.0, 0.84, 0.58), "sq_berry", "res://data/story/act1_innkeeper.json", "res://data/story/act1_martha_done.json")
	# 5. West Ore Market District: 矿工 阿铁
	var atie_sp: String = "res://assets/sprites/npc_atie.png" if ResourceLoader.exists("res://assets/sprites/npc_atie.png") else "res://assets/sprites/hero_baldo.png"
	_add_npc("miner", "矿工 阿铁", Vector3(-16.2, 0.0, -1.6), atie_sp, Color(0.95, 0.78, 0.52), "", "res://data/story/act1_miner.json", "")
	# 6. South Starberry Lakeside Campfire: 吟游诗人 洛林
	var lorin_sp: String = "res://assets/sprites/npc_lorin.png" if ResourceLoader.exists("res://assets/sprites/npc_lorin.png") else "res://assets/sprites/hero_luna.png"
	_add_npc("bard", "吟游诗人 洛林", Vector3(10.2, 0.0, 19.6), lorin_sp, Color(0.56, 0.92, 0.74), "", "res://data/story/act1_bard.json", "")

func _spawn_lively_citizens() -> void:
	var defs: Array = [
		["guard_w", "西门红铁卫兵", "npc_guard", Vector3(-44.0, 0.0, 1.2), Vector3(-32.0, 0.0, 1.2), 1.40, ["西门商路一切安好。", "王庭最近查得很紧……", "带好武器再出城。"]],
		["guard_c", "广场守卫", "npc_guard", Vector3(3.0, 0.0, -1.0), Vector3(10.0, 0.0, -1.0), 1.25, ["大熔炉的火绝不能灭。", "有悬赏任务去看布告栏。"]],
		["guard_n", "高台仪仗卫兵", "npc_guard", Vector3(-10.0, 1.85, -9.2), Vector3(12.0, 1.85, -9.2), 1.20, ["从高台俯瞰大熔炉真壮观。", "瓦格纳统帅正在议事厅前。"]],
		["guard_e", "东门卫兵", "npc_guard", Vector3(44.0, 0.0, 1.4), Vector3(32.0, 0.0, 1.4), 1.35, ["霜冻之湖那边来信了吗？", "商队刚过东门。"]],
		["merch_1", "矿石商贩", "npc_merchant", Vector3(-22.0, 0.0, -1.8), Vector3(-22.0, 0.0, -1.8), 0.0, ["上等星陨铁，童叟无欺！", "最近铁价又涨了两成。"]],
		["merch_2", "布匹商贩", "npc_merchant", Vector3(-11.6, 0.0, -1.8), Vector3(-11.6, 0.0, -1.8), 0.0, ["耐寒毛毡，去北境必备！", "看看新到的红铁披风？"]],
		["merch_3", "行脚商", "npc_merchant", Vector3(-8.0, 0.0, 2.2), Vector3(8.5, 0.0, 2.2), 1.45, ["听说苍穹裂谷出现了古龙……", "得趁天黑前把货卸了。"]],
		["merch_4", "西市铁商", "npc_merchant", Vector3(-32.5, 0.0, -1.8), Vector3(-32.5, 0.0, -1.8), 0.0, ["西区新开张的矿石摊！", "刚从深矿运出来的原石。"]],
		["woman_1", "红铁镇大娘", "npc_townswoman", Vector3(-16.0, 0.0, 5.2), Vector3(-16.0, 0.0, 8.8), 1.15, ["南岸的枫叶红得真好看。", "今晚炖点星莓热汤吧。"]],
		["woman_2", "旅店常客", "npc_townswoman", Vector3(13.2, 0.0, 0.4), Vector3(20.0, 0.0, 0.4), 1.20, ["玛莎姐的麦酒全镇最香！", "听说矿道底下有动静。"]],
		["woman_3", "采莓姑娘", "npc_townswoman", Vector3(-22.0, 0.0, 18.8), Vector3(-11.0, 0.0, 18.8), 1.25, ["星莓花园的果子熟透啦。", "去老码头吹吹河风真舒服！"]],
		["woman_4", "运河散步者", "npc_townswoman", Vector3(4.0, 0.0, 18.8), Vector3(18.0, 0.0, 18.8), 1.20, ["过桥就能听到洛林弹琴。", "黄昏的运河波光粼粼的。"]],
		["mech_1", "锻造学徒", "npc_mechanic", Vector3(-6.2, 0.0, -1.4), Vector3(-6.2, 0.0, -1.4), 0.0, ["巴尔多师傅的锤法太猛了！", "星铁得趁热淬火才行。"]],
		["mech_2", "蒸汽技师", "npc_mechanic", Vector3(28.0, 0.0, 2.4), Vector3(38.0, 0.0, 2.4), 1.35, ["加雷斯的阀门又漏气了……", "压力表读数正常！"]],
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
	var walk_tex: Texture2D = load(walk_path) as Texture2D if ResourceLoader.exists(walk_path) else null
	var mat: ShaderMaterial = null
	if idle_tex != null:
		sp.texture = idle_tex
		sp.pixel_size = 1.42 / float(maxi(idle_tex.get_height(), 64))
		if _volume_shader != null:
			mat = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", idle_tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("current_frame", 0.0)
			mat.set_shader_parameter("rim_strength", 0.30)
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
		sp.pixel_size = 1.48 / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("rim_color", Vector3(rim_tint.r, rim_tint.g, rim_tint.b))
			mat.set_shader_parameter("rim_strength", 0.36)
			sp.material_override = mat
	root.add_child(sp)

	var tag: Label3D = Label3D.new()
	tag.text = uname
	tag.font_size = 28
	tag.outline_size = 8
	tag.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	tag.modulate = Color(1.0, 0.92, 0.72, 0.96)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0.0, 1.66, 0.0)
	root.add_child(tag)

	var badge: Label3D = Label3D.new()
	badge.text = ""
	badge.font_size = 54
	badge.outline_size = 10
	badge.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.position = Vector3(0.0, 2.08, 0.0)
	root.add_child(badge)

	_npcs.append({
		"id": id,
		"name": uname,
		"node": root,
		"sprite": sp,
		"badge": badge,
		"quest_id": quest_id,
		"story_start": story_start,
		"story_done": story_done,
		"phase": randf() * 6.0,
	})

func _spawn_quest_pickups() -> void:
	_add_pickup("sq_valve", "黄铜气压阀", Vector3(-26.5, 0.0, 2.2), Color(1.0, 0.80, 0.30))
	_add_pickup("sq_berry", "霜露星莓丛", Vector3(-23.0, 0.0, 19.2), Color(0.45, 0.95, 0.68))
	_add_pickup("sq_spy", "王都密探蜡封密函", Vector3(28.2, 0.0, -3.2), Color(0.98, 0.44, 0.48))

func _add_pickup(quest_id: String, item_name: String, pos: Vector3, glow_col: Color) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Pickup_" + quest_id
	root.position = pos
	add_child(root)

	var orb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = glow_col
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = 2.6
	sm.material = mat
	orb.mesh = sm
	orb.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(orb)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = Vector3(0.0, 0.7, 0.0)
	ol.light_color = glow_col
	ol.light_energy = 1.6
	ol.omni_range = 3.8
	root.add_child(ol)

	var lbl: Label3D = Label3D.new()
	lbl.text = "✦ " + item_name
	lbl.font_size = 26
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = glow_col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.15, 0.0)
	root.add_child(lbl)

	_pickups.append({
		"quest_id": quest_id,
		"name": item_name,
		"node": root,
		"orb": orb,
		"phase": randf() * 6.0,
	})

func _spawn_exploration_chests() -> void:
	_add_chest("chest_nw", "铁匠秘藏箱", Vector3(-29.2, 0.0, -4.1), 120, 40)
	_add_chest("chest_se", "商队遗落宝箱", Vector3(28.8, 0.0, 8.0), 150, 50)
	_add_chest("chest_garden", "星光旅人箱", Vector3(18.2, 0.0, 9.8), 100, 60)
	_add_chest("chest_terrace", "同盟高台军需箱", Vector3(-20.5, 1.85, -9.4), 180, 70)
	_add_chest("chest_pier", "老码头漂流宝箱", Vector3(-8.5, 0.32, 15.2), 160, 65)

func _add_chest(cid: String, cname: String, pos: Vector3, reward_g: int, reward_e: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Chest_" + cid
	root.position = pos
	add_child(root)

	var box: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.76, 0.56, 0.54)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.52, 0.22, 1.0)
	mat.metallic = 0.45
	mat.roughness = 0.42
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.28, 1.0)
	mat.emission_energy_multiplier = 0.55
	bm.material = mat
	box.mesh = bm
	box.position = Vector3(0.0, 0.28, 0.0)
	root.add_child(box)

	var lbl: Label3D = Label3D.new()
	lbl.text = "★ " + cname
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = Color(1.0, 0.88, 0.42, 0.95)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.05, 0.0)
	root.add_child(lbl)

	var opened: bool = bool(GameState.flags.get(cid, false))
	if opened:
		_chests_found += 1
		root.visible = false
	_chests.append({
		"id": cid,
		"name": cname,
		"node": root,
		"gold": reward_g,
		"exp": reward_e,
		"opened": opened,
	})

func _spawn_building_doors() -> void:
	_add_door("smithy", "红铁铁匠铺", Vector3(-15.2, 0.0, -4.0))
	_add_door("miner_hall", "红铁矿工公会", Vector3(-24.2, 0.0, -4.2))
	_add_door("guild_hall", "自由同盟议事厅", Vector3(1.8, 1.85, -10.5))
	_add_door("tavern", "余烬灯笼旅店", Vector3(15.2, 0.0, -4.0))
	_add_door("workshop", "加雷斯蒸汽工坊", Vector3(24.6, 0.0, -4.2))

func _add_door(room_id: String, title: String, pos: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Door_" + room_id
	root.position = pos
	add_child(root)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.48
	tm.outer_radius = 0.60
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.2, 1.0)
	ring.position = Vector3(0.0, 0.06, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.84, 0.36, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = mat
	root.add_child(ring)
	var lbl: Label3D = Label3D.new()
	lbl.text = "▲ 进入 " + title
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = Color(1.0, 0.90, 0.52, 0.95)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.25, 0.0)
	root.add_child(lbl)
	_doors.append({"id": room_id, "title": title, "pos": pos})

func _spawn_bounty_board_marker() -> void:
	var root: Node3D = Node3D.new()
	root.name = "BountyBoardMarker"
	root.position = _bounty_pos
	add_child(root)
	var lbl: Label3D = Label3D.new()
	lbl.text = "⚔ 悬赏与讨伐布告栏"
	lbl.font_size = 28
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = Color(1.0, 0.84, 0.42, 0.98)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 2.05, 0.0)
	root.add_child(lbl)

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

	# Mobile-Readable Bottom-Center Interactive Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -280
	_prompt_panel.offset_right = 280
	_prompt_panel.offset_top = -92
	_prompt_panel.offset_bottom = -36
	_prompt_panel.add_theme_stylebox_override("panel", style)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)

	_prompt_lbl = _make_label("", 22, Color(1.0, 0.92, 0.58, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_lbl)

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
	var btitle: Label = _make_label("⚔  红铁镇 · 悬赏与讨伐布告栏", 28, Color(1.0, 0.88, 0.50, 1.0))
	btitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(btitle)
	var bsub: Label = _make_label("选择要出击的红铁镇战区（战后自动返回广场）：", 19, Color(0.84, 0.80, 0.72, 0.92))
	bsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(bsub)

	var entries: Array = [
		["⚔ 通风井口魔物清剿（7只魔物 · 可重复刷级/采星铁）", "act1_vent_swarm", false],
		["🔥 精英悬赏：星蚀熔岩巨像（掉落【星蚀熔核】）", "act1_colossus_bounty", false],
		["⛏ 主线：红铁下层矿道高地营救战（7敌混编）", "act1_mine_rescue", false],
		["👑 第一幕终章：红铁熔炉核心（Boss 凯恩+4近卫）", "boss_kain", true],
	]
	for ent: Array in entries:
		var btn: Button = Button.new()
		btn.text = str(ent[0])
		btn.custom_minimum_size = Vector2(0, 58)
		btn.add_theme_font_size_override("font_size", 21)
		btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.44, 1.0))
		if font_resource != null:
			btn.add_theme_font_override("font", font_resource)
		var bid: String = str(ent[1])
		var is_kain: bool = bool(ent[2])
		btn.pressed.connect(func() -> void: _launch_bounty_battle(bid, is_kain))
		bv.add_child(btn)

	var close_btn: Button = Button.new()
	close_btn.text = "关 闭"
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.add_theme_font_size_override("font_size", 21)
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
	if p.z > 14.2:
		d_name = "河畔 · 老码头与星莓园"
	elif p.z > 6.2:
		d_name = "南岸 · 枫林运河步道"
	elif p.z < -7.0:
		d_name = "北区 · 自由同盟高台"
	elif p.x < -11.5:
		d_name = "西区 · 矿石集市"
	elif p.x > 11.5:
		d_name = "东区 · 旅店与工坊"
	if d_name != _cur_district:
		var was_empty: bool = (_cur_district == "")
		_cur_district = d_name
		if not was_empty:
			_show_toast("❖  红铁镇 · " + d_name)

func _refresh_quest_markers_and_hud() -> void:
	for npc: Dictionary in _npcs:
		var badge: Label3D = npc["badge"] as Label3D
		var qid: String = str(npc["quest_id"])
		if qid == "":
			badge.text = ""
			continue
		var st: String = GameState.get_quest_status(qid)
		if qid == "mq_mine":
			if st == "completed":
				badge.text = ""
			elif not bool(GameState.flags.get("baldo_met", false)):
				badge.text = "！"
				badge.modulate = Color(1.0, 0.84, 0.24, 1.0)
			else:
				badge.text = "◆"
				badge.modulate = Color(1.0, 0.84, 0.24, 0.88)
		else:
			if st == "available":
				badge.text = "！"
				badge.modulate = Color(0.42, 0.88, 1.0, 1.0)
			elif st == "ready":
				badge.text = "？"
				badge.modulate = Color(1.0, 0.90, 0.34, 1.0)
			else:
				badge.text = ""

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

func _process(delta: float) -> void:
	_time += delta
	for npc: Dictionary in _npcs:
		var sp: Sprite3D = npc["sprite"] as Sprite3D
		if sp != null:
			sp.position.y = 0.72 + sin(_time * 2.8 + float(npc["phase"])) * 0.018
		var badge: Label3D = npc["badge"] as Label3D
		if badge != null and badge.text != "":
			badge.position.y = 2.08 + sin(_time * 4.5 + float(npc["phase"])) * 0.09

	_update_citizens(delta)

	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		if pnode.visible:
			var orb: MeshInstance3D = pk["orb"] as MeshInstance3D
			orb.position.y = 0.55 + sin(_time * 3.8 + float(pk["phase"])) * 0.12

	if _talking or _hero == null or not _hero.input_enabled:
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
		_prompt_lbl.text = "互动开启【" + str(_nearest_chest["name"]) + "】"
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
		_prompt_lbl.text = "互动拾取【" + str(_nearest_pickup["name"]) + "】"
		return

	# Priority 3: Bounty Board (Plaza)
	_near_bounty_board = _hero.global_position.distance_to(_bounty_pos) < 2.3
	if _near_bounty_board:
		_nearest_door = {}
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "互动查看【悬赏与讨伐布告栏】"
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
		_prompt_lbl.text = "互动进入【" + str(_nearest_door["title"]) + "】"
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
		_prompt_lbl.text = "与 " + str(_nearest_npc["name"]) + " 对话"
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _talking:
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

func _enter_building(dr: Dictionary) -> void:
	_sfx.play_ui_confirm()
	GameState.interior_id = str(dr["id"])
	GameState.town_return_pos = (dr["pos"] as Vector3) + Vector3(0.0, 0.0, 1.8)
	get_tree().change_scene_to_file("res://scenes/world/act1_town_interior.tscn")

func _open_chest(ch: Dictionary) -> void:
	ch["opened"] = true
	(ch["node"] as Node3D).visible = false
	_chests_found += 1
	GameState.flags[str(ch["id"])] = true
	var lvs: Array[String] = GameState.grant_battle_rewards(int(ch["exp"]), int(ch["gold"]), false)
	var lv_s: String = (" · 升级：" + ", ".join(lvs)) if not lvs.is_empty() else ""
	_sfx.play_victory()
	_refresh_quest_markers_and_hud()
	_show_toast("★ 开启【" + str(ch["name"]) + "】！+" + str(ch["gold"]) + " 金币 · +" + str(ch["exp"]) + " EXP" + lv_s)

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
			_show_toast("★ 主线推进：前往下层矿道（按 F3 或右上角传送）！")
	elif completing_side:
		var q_info: Dictionary = GameState.quests[qid]
		var lvs: Array[String] = GameState.complete_side_quest(qid)
		var lv_str: String = (" · 升级：" + ", ".join(lvs)) if not lvs.is_empty() else ""
		_sfx.play_victory()
		_show_toast("★ 支线完成！+" + str(q_info["reward_gold"]) + " 金币 · +" + str(q_info["reward_exp"]) + " EXP" + lv_str)
	elif qid != "" and qid != "mq_mine" and st == "available":
		GameState.set_quest_status(qid, "active")
		_show_toast("◇ 接取支线：" + str(GameState.quests[qid]["title"]))

	_refresh_quest_markers_and_hud()
	_talking = false
	if _hero != null:
		_hero.input_enabled = true
