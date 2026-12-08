extends Node3D
class_name TownNpcController

# Manages sprawling 4-district Act I Red Iron Town:
# - 6 distinct NPCs across Great Forge Plaza, West Ore Market, East Tavern/Workshop, South Maple Promenade
# - Floating world-space (! / ?) quest badges & live Top-Right Main/Side Quest Tracker
# - 3 interactive 3D Side Quest Pickups + 3 hidden Exploration Treasure Chests
# - Dynamic district banner that updates as Ash explores the city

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

var _npcs: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _nearest_npc: Dictionary = {}
var _nearest_pickup: Dictionary = {}
var _nearest_chest: Dictionary = {}
var _nearest_door: Dictionary = {}
var _chests_found: int = 0
var _talking: bool = false
var _time: float = 0.0
var _cur_district: String = ""

# HUD
var _ui_layer: CanvasLayer
var _location_lbl: Label
var _objective_lbl: Label
var _quest_tracker_lbl: Label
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

	GameState.current_scene = "res://scenes/world/act1_red_iron_town.tscn"
	GameState.save_game()

	if _hero != null and GameState.interior_id != "":
		_hero.global_position = GameState.town_return_pos
		GameState.interior_id = ""
	_spawn_town_npcs()
	_spawn_quest_pickups()
	_spawn_exploration_chests()
	_spawn_building_doors()
	var cp: AstralCheckpointNode = AstralCheckpointNode.new()
	cp.setup(_hero, "红铁镇·星辉石碑", Vector3(6.8, 0.0, 2.2))
	add_child(cp)
	_build_town_hud()
	var minimap: TownMinimapOverlay = TownMinimapOverlay.new()
	minimap.setup(_hero, _npcs, _pickups, _chests, _doors, font_resource)
	add_child(minimap)
	_refresh_quest_markers_and_hud()
	call_deferred("_play_arrival_sequence")

func _spawn_town_npcs() -> void:
	# 1. Central Great Forge Plaza: 老铁匠 巴尔多
	_add_npc("baldo", "老铁匠 巴尔多", Vector3(-3.2, 0.0, -2.0), "res://assets/sprites/hero_baldo.png", Color(1.0, 0.68, 0.32), "mq_mine", "res://data/story/act1_baldo.json", "")
	# 2. North Guild Terrace Steps: 铁腕统帅 瓦格纳
	_add_npc("wagner", "铁腕统帅 瓦格纳", Vector3(4.2, 0.0, -4.5), "res://assets/sprites/npc_wagner.png", Color(0.96, 0.36, 0.32), "sq_spy", "res://data/story/act1_wagner.json", "res://data/story/act1_wagner_done.json")
	# 3. East Steam Workshop Quarter: 蒸汽工匠 加雷斯
	_add_npc("gareth", "蒸汽工匠 加雷斯", Vector3(23.5, 0.0, -2.4), "res://assets/sprites/npc_gareth.png", Color(0.76, 0.90, 1.0), "sq_valve", "res://data/story/act1_gareth.json", "res://data/story/act1_gareth_done.json")
	# 4. East Ember-Lantern Tavern: 旅店老板娘 玛莎
	_add_npc("martha", "旅店老板娘 玛莎", Vector3(15.2, 0.0, -2.6), "res://assets/sprites/hero_mia.png", Color(1.0, 0.88, 0.64), "sq_berry", "res://data/story/act1_innkeeper.json", "res://data/story/act1_martha_done.json")
	# 5. West Ore Market District: 矿工 阿铁
	_add_npc("miner", "矿工 阿铁", Vector3(-16.2, 0.0, -1.6), "res://assets/sprites/hero_ash.png", Color(0.95, 0.78, 0.56), "", "res://data/story/act1_miner.json", "")
	# 6. South Maple Promenade Campfire: 吟游诗人 洛林
	_add_npc("bard", "吟游诗人 洛林", Vector3(0.6, 0.0, 8.8), "res://assets/sprites/hero_lyra.png", Color(0.68, 0.84, 1.0), "", "res://data/story/act1_bard.json", "")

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
			mat.set_shader_parameter("rim_strength", 0.62)
			sp.material_override = mat
	root.add_child(sp)

	var tag: Label3D = Label3D.new()
	tag.text = uname
	tag.font_size = 30
	tag.outline_size = 6
	tag.modulate = Color(1.0, 0.92, 0.72, 0.95)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0.0, 1.66, 0.0)
	root.add_child(tag)

	var badge: Label3D = Label3D.new()
	badge.text = ""
	badge.font_size = 56
	badge.outline_size = 10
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
	# Spread across West Smithy, South Maple Garden, and East Tavern Back-Alley
	_add_pickup("sq_valve", "黄铜气压阀", Vector3(-26.5, 0.0, 2.2), Color(1.0, 0.80, 0.30))
	_add_pickup("sq_berry", "霜露星莓丛", Vector3(-19.5, 0.0, 9.5), Color(0.45, 0.95, 0.68))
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
	lbl.font_size = 28
	lbl.outline_size = 6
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
	_add_chest("chest_nw", "铁匠秘藏箱", Vector3(-29.2, 0.0, -4.4), 120, 40)
	_add_chest("chest_se", "商队遗落宝箱", Vector3(28.8, 0.0, 8.0), 150, 50)
	_add_chest("chest_garden", "星光旅人箱", Vector3(18.2, 0.0, 10.0), 100, 60)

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
	lbl.font_size = 26
	lbl.outline_size = 6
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
	# 3 enterable HD-2D building doorways across West Smithy, East Tavern, and Steam Workshop!
	_add_door("smithy", "红铁铁匠铺", Vector3(-15.2, 0.0, -4.1))
	_add_door("tavern", "余烬灯笼旅店", Vector3(15.2, 0.0, -4.1))
	_add_door("workshop", "加雷斯蒸汽工坊", Vector3(24.6, 0.0, -4.4))

func _add_door(room_id: String, title: String, pos: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Door_" + room_id
	root.position = pos
	add_child(root)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.68
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.2, 1.0)
	ring.position = Vector3(0.0, 0.06, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.84, 0.36, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = mat
	root.add_child(ring)
	var lbl: Label3D = Label3D.new()
	lbl.text = "▲ 进入 " + title
	lbl.font_size = 26
	lbl.outline_size = 6
	lbl.modulate = Color(1.0, 0.90, 0.52, 0.96)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.25, 0.0)
	root.add_child(lbl)
	_doors.append({"id": room_id, "title": title, "pos": pos})

func _build_town_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 12
	add_child(_ui_layer)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.09, 0.86)
	style.border_color = Color(0.92, 0.68, 0.36, 0.80)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	# Top-Left Dynamic District Name & Controls
	var loc_panel: PanelContainer = PanelContainer.new()
	loc_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	loc_panel.offset_left = 24
	loc_panel.offset_right = 560
	loc_panel.offset_top = 18
	loc_panel.offset_bottom = 96
	loc_panel.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(loc_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	loc_panel.add_child(vbox)
	_location_lbl = _make_label("◆  红铁镇 · 大熔炉广场  (隐藏宝箱 " + str(_chests_found) + "/3)", 20, Color(1.0, 0.86, 0.50, 1.0))
	_objective_lbl = _make_label("WASD 探索 · F 对话/进屋/开箱 · M 地图 · Tab 编队 · F3 矿道 · F4 Boss · F5 第二章 · F9 静音", 13, Color(0.92, 0.88, 0.80, 0.94))
	vbox.add_child(_location_lbl)
	vbox.add_child(_objective_lbl)

	# Top-Right Live Main & Side Quest Tracker
	var q_panel: PanelContainer = PanelContainer.new()
	q_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	q_panel.offset_left = -395
	q_panel.offset_right = -24
	q_panel.offset_top = 18
	q_panel.offset_bottom = 182
	q_panel.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(q_panel)

	var qv: VBoxContainer = VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	q_panel.add_child(qv)
	qv.add_child(_make_label("◆  任务追踪（主线 / 支线）", 17, Color(1.0, 0.88, 0.48, 1.0)))
	_quest_tracker_lbl = _make_label("", 14, Color(0.94, 0.92, 0.86, 0.95))
	_quest_tracker_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qv.add_child(_quest_tracker_lbl)

	# Bottom-Center Interactive Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -250
	_prompt_panel.offset_right = 250
	_prompt_panel.offset_top = -94
	_prompt_panel.offset_bottom = -46
	_prompt_panel.add_theme_stylebox_override("panel", style)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)

	_prompt_lbl = _make_label("", 19, Color(1.0, 0.92, 0.58, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_lbl)

	# Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -330
	_toast_panel.offset_right = 330
	_toast_panel.offset_top = 110
	_toast_panel.offset_bottom = 166
	_toast_panel.add_theme_stylebox_override("panel", style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_label("", 22, Color(1.0, 0.90, 0.46, 1.0))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)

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

func _update_district_label() -> void:
	if _hero == null:
		return
	var p: Vector3 = _hero.global_position
	var d_name: String = "大熔炉广场"
	if p.z > 6.2:
		d_name = "南岸枫林步道"
	elif p.x < -11.5:
		d_name = "西区矿石集市"
	elif p.x > 11.5:
		d_name = "东区旅店与蒸汽工坊"
	if d_name != _cur_district:
		_cur_district = d_name
	_location_lbl.text = "◆  红铁镇 · " + _cur_district + "  (隐藏宝箱 " + str(_chests_found) + "/3)"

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

	var lines: Array[String] = []
	var track_ids: Array[String] = ["mq_mine", "sq_valve", "sq_berry", "sq_spy"]
	if bool(GameState.flags.get("mine_cleared", false)):
		track_ids = ["mq_mine", "mq_boss", "sq_valve", "sq_berry", "sq_spy"]
	for qid: String in track_ids:
		if not GameState.quests.has(qid):
			continue
		var q: Dictionary = GameState.quests[qid]
		var st: String = str(q["status"])
		var prefix: String = "★ " if str(q["type"]) == "main" else "◇ "
		var st_tag: String = " [已完成]" if st == "completed" else (" [可交付!]" if st == "ready" else (" [进行中]" if st == "active" else " [可接取]"))
		lines.append(prefix + str(q["title"]) + st_tag)
	_quest_tracker_lbl.text = "\n".join(lines)
	_update_district_label()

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

func _process(delta: float) -> void:
	_time += delta
	for npc: Dictionary in _npcs:
		var sp: Sprite3D = npc["sprite"] as Sprite3D
		if sp != null:
			sp.position.y = 0.72 + sin(_time * 2.8 + float(npc["phase"])) * 0.018
		var badge: Label3D = npc["badge"] as Label3D
		if badge != null and badge.text != "":
			badge.position.y = 2.08 + sin(_time * 4.5 + float(npc["phase"])) * 0.09

	for pk: Dictionary in _pickups:
		var pnode: Node3D = pk["node"] as Node3D
		if pnode.visible:
			var orb: MeshInstance3D = pk["orb"] as MeshInstance3D
			orb.position.y = 0.55 + sin(_time * 3.8 + float(pk["phase"])) * 0.12

	if _talking or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	_update_district_label()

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
		_prompt_lbl.text = "按 [F] 或 [Space] 开启【" + str(_nearest_chest["name"]) + "】"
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
		_prompt_lbl.text = "按 [F] 或 [Space] 拾取【" + str(_nearest_pickup["name"]) + "】"
		return

	# Priority 3: Enterable Building Doorways
	_nearest_door = {}
	for dr: Dictionary in _doors:
		var dpos: Vector3 = dr["pos"] as Vector3
		if _hero.global_position.distance_to(dpos) < 1.9:
			_nearest_door = dr
			break
	if not _nearest_door.is_empty():
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "按 [F] 或 [Space] 进入【" + str(_nearest_door["title"]) + "】"
		return

	# Priority 4: Town NPCs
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
		_prompt_lbl.text = "按 [F] 或 [Space] 与 " + str(_nearest_npc["name"]) + " 对话"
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
			if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE:
				if not _nearest_chest.is_empty():
					_open_chest(_nearest_chest)
				elif not _nearest_pickup.is_empty():
					_collect_pickup(_nearest_pickup)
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
	_show_toast("★ 开启【" + str(ch["name"]) + "】！+" + str(ch["gold"]) + " 星币 · +" + str(ch["exp"]) + " EXP" + lv_s)

func _collect_pickup(pk: Dictionary) -> void:
	var qid: String = str(pk["quest_id"])
	_sfx.play_ui_confirm()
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
		GameState.flags["baldo_met"] = true
		GameState.save_game()
		_show_toast("★ 主线推进：按 [F3] 随巴尔多潜入红铁下层矿道！")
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
