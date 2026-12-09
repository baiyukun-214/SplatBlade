extends Node3D
class_name TownInteriorController

# Upgraded HD-2D Building Interior Diorama & Deep Story Exploration Controller
# Supports 5 story-linked interiors in Red Iron Town:
#   1. "tavern"     - 余烬灯笼旅店 (Bar counter, dining tables, 2F staircase, hearth rest/save, spy ledger)
#   2. "smithy"     - 红铁铁匠铺 (Brick forge hearth + sparks, anvil, quench trough, weapon racks, forge menu)
#   3. "workshop"   - 加雷斯蒸汽工坊 (Brass steam boiler & cannon prototype + steam puffs, drafting table)
#   4. "guild_hall" - 自由同盟议事厅 (War-table relief map, crimson banners, bookshelves, Free-Alliance intel)
#   5. "miner_hall" - 红铁矿工公会 (Glowing star-iron ore crates, shift roster board, trapped miner lore)

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _sfx: SfxManager
var _volume_shader: Shader
var _shadow_shader: Shader
var _scene_cache: Dictionary = {}
var _interactables: Array[Dictionary] = []
var _indoor_npcs: Array[Dictionary] = []
var _nearest: Dictionary = {}
var _reading: bool = false
var _time: float = 0.0
var _flicker_lights: Array[OmniLight3D] = []

# Shared procedural furniture materials
var _mat_wood_dark: StandardMaterial3D
var _mat_wood_warm: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_crimson: StandardMaterial3D
var _mat_parchment: StandardMaterial3D
var _mat_ember: StandardMaterial3D

# Compact Mobile-Friendly HUD & Lore Modal
var _ui_layer: CanvasLayer
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _lore_panel: PanelContainer
var _lore_title_lbl: Label
var _lore_body_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween

func _ready() -> void:
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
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

	_init_materials()
	var room_id: String = GameState.interior_id if GameState.interior_id != "" else "tavern"
	_build_room_shell(room_id)
	_populate_room_contents(room_id)
	_build_hud(room_id)

func _init_materials() -> void:
	_mat_wood_dark = StandardMaterial3D.new()
	_mat_wood_dark.albedo_color = Color(0.28, 0.18, 0.12, 1.0)
	_mat_wood_dark.roughness = 0.88

	_mat_wood_warm = StandardMaterial3D.new()
	_mat_wood_warm.albedo_color = Color(0.46, 0.30, 0.18, 1.0)
	_mat_wood_warm.roughness = 0.84

	_mat_stone = StandardMaterial3D.new()
	_mat_stone.albedo_color = Color(0.30, 0.28, 0.29, 1.0)
	_mat_stone.roughness = 0.92

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.16, 0.17, 0.20, 1.0)
	_mat_iron.metallic = 0.78
	_mat_iron.roughness = 0.38

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.84, 0.64, 0.26, 1.0)
	_mat_brass.metallic = 0.82
	_mat_brass.roughness = 0.28

	_mat_crimson = StandardMaterial3D.new()
	_mat_crimson.albedo_color = Color(0.62, 0.16, 0.18, 1.0)
	_mat_crimson.roughness = 0.90

	_mat_parchment = StandardMaterial3D.new()
	_mat_parchment.albedo_color = Color(0.90, 0.83, 0.66, 1.0)
	_mat_parchment.roughness = 0.86

	_mat_ember = StandardMaterial3D.new()
	_mat_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ember.albedo_color = Color(1.0, 0.54, 0.16, 1.0)
	_mat_ember.emission_enabled = true
	_mat_ember.emission = Color(1.0, 0.48, 0.12, 1.0)
	_mat_ember.emission_energy_multiplier = 2.8

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var base_e: float = 4.2 if i == 0 else 1.8
			l.light_energy = base_e + sin(_time * 6.8 + float(i) * 1.9) * 0.35

	for npc: Dictionary in _indoor_npcs:
		var sp: Sprite3D = npc["sprite"] as Sprite3D
		if sp != null:
			sp.position.y = 0.70 + sin(_time * 2.7 + float(npc["phase"])) * 0.016

	if _reading or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	# Auto-exit if player walks straight out the south doorway threshold
	if _hero.global_position.z > 3.65 and absf(_hero.global_position.x) < 1.65:
		_exit_to_town()
		return

	_nearest = {}
	var best_d: float = 2.35
	for item: Dictionary in _interactables:
		if bool(item.get("consumed", false)):
			continue
		var p: Vector3 = item["pos"] as Vector3
		var d: float = _hero.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			_nearest = item

	if not _nearest.is_empty():
		_prompt_panel.visible = true
		_prompt_lbl.text = "互动 · " + str(_nearest["prompt"])
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if _reading:
				if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE or ke.physical_keycode == KEY_ESCAPE:
					_close_lore_modal()
					get_viewport().set_input_as_handled()
				return
			if ke.physical_keycode == KEY_ESCAPE or ke.physical_keycode == KEY_F2:
				_exit_to_town()
				return
			if not _nearest.is_empty() and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
				_activate_interactable(_nearest)

func _close_lore_modal() -> void:
	_reading = false
	_lore_panel.visible = false
	if _hero != null:
		_hero.input_enabled = true

func _activate_interactable(item: Dictionary) -> void:
	var kind: String = str(item["kind"])
	_sfx.play_ui_confirm()
	if kind == "exit":
		_exit_to_town()
	elif kind == "forge":
		PartyMenuOverlay.toggle_menu()
	elif kind == "rest":
		for hero_d: Dictionary in GameState.party:
			hero_d["hp"] = int(hero_d.get("max_hp", 100))
			hero_d["sp"] = int(hero_d.get("max_sp", 30))
		GameState.save_game()
		_sfx.play_heal()
		_show_toast("★ 在温暖的壁炉旁小憩片刻，全队 HP/SP 已回满并自动存档！")
	elif kind == "chest":
		item["consumed"] = true
		var node: Node3D = item.get("node", null) as Node3D
		if node != null:
			node.visible = false
		var cid: String = str(item["id"])
		GameState.flags[cid] = true
		var g: int = int(item["gold"])
		var e: int = int(item["exp"])
		var lvs: Array[String] = GameState.grant_battle_rewards(e, g, false)
		var lv_s: String = (" · 升级：" + ", ".join(lvs)) if not lvs.is_empty() else ""
		_sfx.play_victory()
		_show_toast("★ 开启室内宝箱【" + str(item["title"]) + "】！+" + str(g) + " 星币 · +" + str(e) + " EXP" + lv_s)
	elif kind == "lore":
		_reading = true
		_prompt_panel.visible = false
		if _hero != null:
			_hero.input_enabled = false
		_lore_title_lbl.text = "◆  " + str(item["title"])
		_lore_body_lbl.text = str(item["body"])
		_lore_panel.visible = true

func _exit_to_town() -> void:
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")

func _build_room_shell(room_id: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "InteriorShell"
	add_child(root)

	# Room floor (14.5m x 9.5m) with crisp pixel filtering
	var fl: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(14.5, 9.5)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	var is_stone_floor: bool = (room_id == "smithy" or room_id == "guild_hall")
	fmat.albedo_color = Color(0.58, 0.50, 0.46, 1.0) if is_stone_floor else Color(0.74, 0.59, 0.44, 1.0)
	fmat.roughness = 0.85
	fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tex_path: String = "res://assets/textures/stone_cobble_albedo.png" if is_stone_floor else "res://assets/textures/wood_plank_albedo.png"
	if ResourceLoader.exists(tex_path):
		fmat.albedo_texture = load(tex_path) as Texture2D
		fmat.uv1_scale = Vector3(6.5, 4.5, 1.0)
	pm.material = fmat
	fl.mesh = pm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)

	# Architectural Walls (Brick for Smithy & Guild Hall, Timber-Plaster for Tavern/Workshop/Miner Hall)
	var wall_asset: String = "village/Wall_UnevenBrick_Straight.gltf" if is_stone_floor else "village/Wall_Plaster_WoodGrid.gltf"
	for ix: int in range(-3, 4):
		_spawn_model(wall_asset, Vector3(float(ix) * 2.0, 0.0, -4.4), 0.0, Vector3(1.0, 1.32, 1.0), root)
	for iz: int in range(-2, 3):
		_spawn_model(wall_asset, Vector3(-7.0, 0.0, float(iz) * 2.0), 90.0, Vector3(1.0, 1.32, 1.0), root)
		_spawn_model(wall_asset, Vector3(7.0, 0.0, float(iz) * 2.0), -90.0, Vector3(1.0, 1.32, 1.0), root)

	# Dark oak timber overhead rafters for cozy HD-2D diorama framing
	for rx: float in [-4.4, 0.0, 4.4]:
		_add_box(Vector3(0.24, 0.24, 9.2), Vector3(rx, 3.35, 0.0), _mat_wood_dark, root)
	_add_box(Vector3(14.2, 0.22, 0.24), Vector3(0.0, 3.28, -4.15), _mat_wood_dark, root)

	# Proper 3D Stone Hearth / Fireplace with iron grate & flickering embers (North Center)
	if room_id != "workshop":
		_build_stone_hearth(Vector3(0.0, 0.0, -3.75), root)

	# South Exit Carpet & Glowing Threshold Marker
	var rug: MeshInstance3D = MeshInstance3D.new()
	var rm: PlaneMesh = PlaneMesh.new()
	rm.size = Vector2(2.6, 1.3)
	rm.material = _mat_crimson
	rug.mesh = rm
	rug.position = Vector3(0.0, 0.025, 3.6)
	root.add_child(rug)

	_add_label_marker("▼ 离开建筑（返回红铁镇）", Vector3(0.0, 0.85, 3.7), Color(1.0, 0.90, 0.56), root)
	_interactables.append({"kind": "exit", "pos": Vector3(0.0, 0.0, 3.5), "prompt": "离开建筑返回红铁镇"})

func _build_stone_hearth(pos: Vector3, parent: Node3D) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	parent.add_child(h)

	# Stone hearth surround & mantle + chimney breast
	_add_box(Vector3(2.35, 0.18, 1.15), Vector3(0.0, 0.09, 0.12), _mat_stone, h)
	_add_box(Vector3(0.36, 1.45, 0.92), Vector3(-0.95, 0.82, 0.0), _mat_stone, h)
	_add_box(Vector3(0.36, 1.45, 0.92), Vector3(0.95, 0.82, 0.0), _mat_stone, h)
	_add_box(Vector3(2.45, 0.24, 1.05), Vector3(0.0, 1.58, 0.05), _mat_wood_dark, h)
	_add_box(Vector3(1.85, 1.95, 0.78), Vector3(0.0, 2.65, -0.05), _mat_stone, h)

	# Recessed glowing coal bed + 4 vertical iron grate bars
	_add_box(Vector3(1.48, 0.72, 0.35), Vector3(0.0, 0.52, -0.10), _mat_ember, h)
	for bi: int in range(4):
		var bx: float = -0.48 + float(bi) * 0.32
		_add_box(Vector3(0.05, 0.78, 0.05), Vector3(bx, 0.56, 0.28), _mat_iron, h)

	# Rising hearth sparks
	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.position = Vector3(0.0, 0.72, 0.08)
	sparks.amount = 18
	sparks.lifetime = 1.8
	var spm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 28.0
	spm.initial_velocity_min = 0.5
	spm.initial_velocity_max = 1.2
	spm.gravity = Vector3(0.0, 0.4, 0.0)
	sparks.process_material = spm
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.06, 0.06)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_color = Color(1.0, 0.78, 0.32, 1.0)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sq.material = smat
	sparks.draw_pass_1 = sq
	h.add_child(sparks)

	var hl: OmniLight3D = OmniLight3D.new()
	hl.position = Vector3(0.0, 1.55, 1.25)
	hl.light_color = Color(1.0, 0.68, 0.32, 1.0)
	hl.light_energy = 4.2
	hl.omni_range = 14.5
	hl.shadow_enabled = true
	h.add_child(hl)
	_flicker_lights.append(hl)

func _populate_room_contents(room_id: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "RoomProps"
	add_child(root)

	if room_id == "tavern":
		_build_tavern_interior(root)
	elif room_id == "smithy":
		_build_smithy_interior(root)
	elif room_id == "workshop":
		_build_workshop_interior(root)
	elif room_id == "guild_hall":
		_build_guild_hall_interior(root)
	else:
		_build_miner_hall_interior(root)

func _build_tavern_interior(root: Node3D) -> void:
	# Long Oak Bar Counter (West side) with bottles & mugs
	_add_box(Vector3(3.2, 0.96, 0.85), Vector3(-4.2, 0.48, -2.2), _mat_wood_warm, root)
	_add_box(Vector3(3.32, 0.09, 0.96), Vector3(-4.2, 0.98, -2.2), _mat_wood_dark, root)
	_add_box(Vector3(2.6, 1.8, 0.35), Vector3(-4.4, 1.1, -3.95), _mat_wood_dark, root)
	for bi: int in range(5):
		_add_box(Vector3(0.14, 0.32, 0.14), Vector3(-5.1 + float(bi) * 0.36, 1.18, -2.25), _mat_brass if bi % 2 == 0 else _mat_crimson, root)

	# 2F Guest Room Staircase (East back corner — connects to spy ledger lore!)
	_spawn_model("village/Stair_Interior_Rails.gltf", Vector3(4.8, 0.0, -2.8), -90.0, Vector3(0.95, 0.95, 0.95), root)

	# Two Cozy Dining Tables with Stools & Warm Flickering Table Candles
	_add_dining_table(Vector3(-3.4, 0.0, 1.2), root)
	_add_dining_table(Vector3(3.1, 0.0, 1.2), root)

	# Barrels & Wine Casks
	_spawn_model("medieval/barrels.glb", Vector3(-6.0, 0.0, -3.2), 20.0, Vector3(1.25, 1.25, 1.25), root)
	_spawn_model("medieval/barrels.glb", Vector3(-5.8, 0.0, 2.2), -15.0, Vector3(1.15, 1.15, 1.15), root)

	# Indoor Pixel NPCs
	_add_indoor_npc("旅店侍者 莉娜", Vector3(-4.3, 0.0, -3.0), "res://assets/sprites/npc_townswoman.png", root)
	_add_indoor_npc("微醺的老佣兵", Vector3(3.2, 0.0, 0.35), "res://assets/sprites/npc_guard.png", root)

	# Interactables
	_add_spot("rest", "温暖的余烬壁炉", "在壁炉旁休息回满并存档", Vector3(0.0, 0.0, -2.2), Color(1.0, 0.72, 0.34), root)
	_add_lore_spot("旅店柜台旧账本", "查阅旅店宿客登记簿", Vector3(-4.2, 0.0, -1.3), "【余烬灯笼旅店 · 宿客登记簿】\n\n“三日前，三名身穿深蓝斗篷的王都来客包下了二楼东厢房。他们整夜未曾熄灯，次日黎明便带走了通往下层矿道通风井的旧地图……老板娘玛莎在页边批注：‘千万别让矿工们单独撞见这帮人’。”", root)
	_add_lore_spot("微醺的老佣兵", "向老佣兵打听边境往事", Vector3(3.2, 0.0, 1.3), "【酒馆里的老佣兵】\n\n“嗝……十年前瓦格纳还是红铁矿坑里的奴工，是巴尔多用锻造锤砸断了他的铁链。如今一个想靠炉火救乡亲，一个想直接炸了晨星圣骸——唉，希望你们这群年轻人能找到第三条路吧。”", root)
	_add_indoor_chest("chest_int_tavern", "旅店储藏箱", Vector3(5.3, 0.0, 1.8), 120, 45, root)

func _build_smithy_interior(root: Node3D) -> void:
	# Central Heavy Anvil on Wood Stump + Quenching Trough
	_add_box(Vector3(0.68, 0.50, 0.68), Vector3(0.0, 0.25, -1.7), _mat_wood_dark, root)
	_add_box(Vector3(0.82, 0.30, 0.38), Vector3(0.0, 0.62, -1.7), _mat_iron, root)
	_add_box(Vector3(1.15, 0.56, 0.76), Vector3(-2.1, 0.28, -2.2), _mat_stone, root)
	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.22, 0.48, 0.62, 0.92)
	water_mat.roughness = 0.18
	_add_box(Vector3(0.95, 0.06, 0.56), Vector3(-2.1, 0.54, -2.2), water_mat, root)

	# 2 Steel Weapon Racks along walls + Heavy Oak Forging Workbench
	_add_weapon_rack(Vector3(-4.8, 0.0, -3.5), 0.0, root)
	_add_weapon_rack(Vector3(4.6, 0.0, -3.5), 0.0, root)
	_add_box(Vector3(2.4, 0.86, 0.95), Vector3(-4.5, 0.43, -1.2), _mat_wood_warm, root)
	_add_box(Vector3(0.55, 0.04, 0.42), Vector3(-4.4, 0.88, -1.2), _mat_parchment, root)

	_spawn_model("medieval/barrels.glb", Vector3(5.4, 0.0, -1.8), 18.0, Vector3(1.3, 1.3, 1.3), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-5.2, 0.0, 1.8), -12.0, Vector3(1.25, 1.25, 1.25), root)

	# Indoor NPC
	_add_indoor_npc("锻造学徒 小锤", Vector3(2.4, 0.0, -2.0), "res://assets/sprites/npc_mechanic.png", root)

	# Interactables
	_add_spot("forge", "巴尔多的锻造铁砧", "使用铁砧强化武器", Vector3(0.0, 0.0, -1.1), Color(1.0, 0.62, 0.24), root)
	_add_lore_spot("褪色的旧矿图与徽章", "调查巴尔多的工作台", Vector3(-4.2, 0.0, -0.4), "【巴尔多的工作台手记】\n\n台面上摆着一枚沾满煤灰的学徒铁锤徽章，旁边压着一张泛黄的红铁矿层手绘图。\n背面用粗犷的字迹写着：『小托姆，上次矿难老头子没能把你拉上来……这一次，绝不会再让任何一个矿工留在底下。』", root)
	_add_lore_spot("锻造学徒 小锤", "和锻造学徒聊聊", Vector3(2.4, 0.0, -1.2), "【锻造学徒 小锤】\n\n“巴尔多师傅的星铁淬火手艺全边境独一份！只要把收集到的星铁矿带回来，在铁砧边就能把大家的武器锻造升级！”", root)
	_add_indoor_chest("chest_int_smithy", "铁匠铺秘藏武器箱", Vector3(5.1, 0.0, 1.6), 140, 50, root)

func _build_workshop_interior(root: Node3D) -> void:
	# Central Brass Steam Boiler & Cannon Prototype with rising steam!
	var boiler: MeshInstance3D = MeshInstance3D.new()
	var bcm: CylinderMesh = CylinderMesh.new()
	bcm.top_radius = 0.72
	bcm.bottom_radius = 0.78
	bcm.height = 1.95
	bcm.material = _mat_brass
	boiler.mesh = bcm
	boiler.position = Vector3(0.0, 0.98, -3.2)
	root.add_child(boiler)
	_add_box(Vector3(1.8, 0.24, 1.6), Vector3(0.0, 0.12, -3.2), _mat_iron, root)
	# Cannon barrel protruding forward
	var barrel: MeshInstance3D = MeshInstance3D.new()
	var br_cm: CylinderMesh = CylinderMesh.new()
	br_cm.top_radius = 0.22
	br_cm.bottom_radius = 0.28
	br_cm.height = 1.65
	br_cm.material = _mat_iron
	barrel.mesh = br_cm
	barrel.position = Vector3(0.0, 1.05, -2.05)
	barrel.rotation_degrees.x = 78.0
	root.add_child(barrel)

	# Glowing Steam Core Light + Rising Steam Particles
	var wl: OmniLight3D = OmniLight3D.new()
	wl.position = Vector3(0.0, 1.8, -1.8)
	wl.light_color = Color(0.68, 0.90, 1.0, 1.0)
	wl.light_energy = 3.8
	wl.omni_range = 14.0
	wl.shadow_enabled = true
	root.add_child(wl)
	_flicker_lights.append(wl)

	var steam: GPUParticles3D = GPUParticles3D.new()
	steam.position = Vector3(0.0, 2.05, -3.2)
	steam.amount = 16
	steam.lifetime = 2.4
	var stpm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	stpm.direction = Vector3(0.0, 1.0, 0.0)
	stpm.spread = 24.0
	stpm.initial_velocity_min = 0.55
	stpm.initial_velocity_max = 1.1
	stpm.gravity = Vector3(0.0, 0.12, 0.0)
	steam.process_material = stpm
	var stq: QuadMesh = QuadMesh.new()
	stq.size = Vector2(0.45, 0.45)
	var stmat: StandardMaterial3D = StandardMaterial3D.new()
	stmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	stmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stmat.albedo_color = Color(0.88, 0.94, 1.0, 0.26)
	stq.material = stmat
	steam.draw_pass_1 = stq
	root.add_child(steam)

	# Drafting Table & Brass Conduits
	_add_box(Vector3(2.5, 0.88, 1.05), Vector3(-4.2, 0.44, -2.0), _mat_wood_warm, root)
	_add_box(Vector3(1.4, 0.04, 0.72), Vector3(-4.2, 0.90, -2.0), _mat_parchment, root)
	_add_box(Vector3(9.6, 0.14, 0.14), Vector3(0.0, 2.45, -4.05), _mat_brass, root)

	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(4.8, 0.0, -2.4), -18.0, Vector3(1.3, 1.3, 1.3), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-5.0, 0.0, 1.6), 14.0, Vector3(1.1, 1.1, 1.1), root)

	# Indoor NPC
	_add_indoor_npc("工坊学徒 小铁", Vector3(-3.8, 0.0, 0.4), "res://assets/sprites/npc_mechanic.png", root)

	# Interactables
	_add_lore_spot("蒸汽破障炮设计蓝图", "查看加雷斯的黄铜蓝图", Vector3(0.0, 0.0, -1.1), "【加雷斯的黄铜蓝图 · 第 17 稿】\n\n图纸左半边画着轰开封锁矿岩的便携蒸汽炮，右半边却密密麻麻画满了‘地热自动抽水机’和‘矿道新风鼓风机’。\n页脚写着：『等这场破仗打完，我要把这些炮管全熔了改成矿工的抽水机！——加雷斯』", root)
	_add_lore_spot("工坊学徒 小铁", "与工坊学徒交谈", Vector3(-3.8, 0.0, 1.2), "【工坊学徒 小铁】\n\n“别看加雷斯师傅天天和巴尔多大叔吵架，昨晚大叔的鼓风机坏了，师傅嘴上骂骂咧咧，半夜还是偷偷帮他焊好了黄铜叶片呢！”", root)
	_add_indoor_chest("chest_int_workshop", "黄铜齿轮秘藏箱", Vector3(5.1, 0.0, 1.5), 160, 60, root)

func _build_guild_hall_interior(root: Node3D) -> void:
	# Grand Crimson Carpet Runner
	var runner: MeshInstance3D = MeshInstance3D.new()
	var rpm: PlaneMesh = PlaneMesh.new()
	rpm.size = Vector2(2.8, 6.2)
	rpm.material = _mat_crimson
	runner.mesh = rpm
	runner.position = Vector3(0.0, 0.022, 0.2)
	root.add_child(runner)

	# Central Tactical War Table with Miniature Red Iron Mine Relief Map
	_add_box(Vector3(3.2, 0.86, 1.75), Vector3(0.0, 0.43, -0.4), _mat_wood_dark, root)
	_add_box(Vector3(2.85, 0.05, 1.45), Vector3(0.0, 0.88, -0.4), _mat_parchment, root)
	# Miniature tactical blocks & glowing objectives on war table
	_add_box(Vector3(0.45, 0.24, 0.35), Vector3(-0.6, 1.00, -0.5), _mat_stone, root)
	_add_box(Vector3(0.32, 0.34, 0.32), Vector3(0.55, 1.05, -0.35), _mat_crimson, root)
	_add_box(Vector3(0.24, 0.22, 0.24), Vector3(0.05, 0.99, -0.42), _mat_ember, root)

	# Crimson Free-Alliance Wall Banners flanking the Hearth
	for bx: float in [-2.6, 2.6]:
		_add_box(Vector3(0.95, 2.15, 0.08), Vector3(bx, 1.95, -4.15), _mat_crimson, root)
		_add_box(Vector3(1.12, 0.10, 0.12), Vector3(bx, 3.04, -4.15), _mat_brass, root)

	# Tall Oak Bookshelves & Weapon Racks
	_add_box(Vector3(1.85, 2.35, 0.52), Vector3(-5.2, 1.18, -3.7), _mat_wood_dark, root)
	_add_box(Vector3(1.85, 2.35, 0.52), Vector3(5.2, 1.18, -3.7), _mat_wood_dark, root)
	_add_weapon_rack(Vector3(-5.6, 0.0, 0.4), 90.0, root)

	# Indoor NPC
	_add_indoor_npc("自由盟参谋 凯尔", Vector3(-2.3, 0.0, -0.4), "res://assets/sprites/npc_guard.png", root)

	# Interactables
	_add_lore_spot("自由盟作战沙盘", "查看红铁矿道突入沙盘", Vector3(0.0, 0.0, 0.85), "【红铁自由盟 · 下层矿道作战沙盘】\n\n沙盘用红漆标出了三条矿道竖井：主矿口已被王庭暗铁卫筑起铁闸封死，唯有东侧旧通风井仅由两名弩手看守。\n瓦格纳的批注写着：『若巴尔多与加雷斯修好蒸汽破障炮，便可从东侧通风井直插熔炉底层，切莫与王庭主力在正面消耗。』", root)
	_add_lore_spot("王庭密探通缉档案", "翻阅书架上的密探卷宗", Vector3(-4.6, 0.0, -2.5), "【晨星王庭密探通缉档案】\n\n“近期潜入红铁镇的深蓝斗篷密探隶属王庭‘星枢司’。他们并非为镇压矿工而来，而是奉命回收熔炉深处的一枚‘星穹碎片’。一旦被他们强行引爆熔炉，整座红铁镇都将化为焦土。”", root)
	_add_lore_spot("自由盟参谋 凯尔", "向自由盟参谋询问局势", Vector3(-2.3, 0.0, 0.5), "【自由盟参谋 凯尔】\n\n“瓦格纳统帅虽然说话硬邦邦的，但他每晚都会在沙盘前推演到深夜。如果你们能帮他拿到旅店那封密函，就能彻底摸清王庭禁卫的换防时间。”", root)
	_add_indoor_chest("chest_int_guild", "自由盟军备秘藏箱", Vector3(5.2, 0.0, 1.6), 180, 70, root)

func _build_miner_hall_interior(root: Node3D) -> void:
	# Miner Supply Table + Glowing Star-Iron & Violet Star-Eclipse Ore Crates
	_add_box(Vector3(2.8, 0.84, 1.05), Vector3(-3.4, 0.42, -1.6), _mat_wood_warm, root)
	_add_box(Vector3(0.95, 0.62, 0.78), Vector3(3.6, 0.31, -2.4), _mat_wood_dark, root)
	var ore_mat: StandardMaterial3D = StandardMaterial3D.new()
	ore_mat.albedo_color = Color(0.68, 0.38, 0.96, 1.0)
	ore_mat.emission_enabled = true
	ore_mat.emission = Color(0.58, 0.28, 0.94, 1.0)
	ore_mat.emission_energy_multiplier = 1.8
	_add_box(Vector3(0.42, 0.36, 0.38), Vector3(3.6, 0.76, -2.4), ore_mat, root)

	# Wall Shift Roster Board
	_add_box(Vector3(2.2, 1.35, 0.12), Vector3(-3.6, 1.65, -4.15), _mat_wood_dark, root)
	for fi: int in range(3):
		_add_box(Vector3(0.45, 0.52, 0.04), Vector3(-4.2 + float(fi) * 0.60, 1.68, -4.06), _mat_parchment, root)

	# Dining / Rest Bench & Crates
	_add_dining_table(Vector3(3.2, 0.0, 1.2), root)
	_spawn_model("medieval/barrels.glb", Vector3(-5.6, 0.0, 1.4), 12.0, Vector3(1.25, 1.25, 1.25), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(5.2, 0.0, -2.2), -20.0, Vector3(1.25, 1.25, 1.25), root)

	# Indoor NPC
	_add_indoor_npc("矿工家属 梅婶", Vector3(-2.4, 0.0, 0.8), "res://assets/sprites/npc_townswoman.png", root)

	# Interactables
	_add_lore_spot("下层矿道排班与失联名册", "查看矿工公会排班名册", Vector3(-3.4, 0.0, -0.7), "【红铁矿工公会 · 三号竖井排班名册】\n\n三日前夜班下井的 14 名矿工中，仅有阿铁等 5 人从应急绳索逃出，其余 9 名弟兄仍被困在通风井下层的避难石室里。\n名单末尾用炭笔圈着一行字：『给他们留足干粮与星莓汤，只要炉火还在烧，大家就一定能活着回来！』", root)
	_add_lore_spot("星蚀矿脉地质勘探样本", "调查发光的紫晶矿石箱", Vector3(3.6, 0.0, -1.5), "【异常星蚀矿石样本】\n\n这块刚从深矿开采出的星铁原石表面缠绕着淡淡紫雾，触手竟有微微的脉动。莱拉低声判断：『这是星蚀能量与地热炉芯产生共鸣的征兆——下层矿道里一定藏着一块正在苏醒的星骸碎片。』", root)
	_add_lore_spot("矿工家属 梅婶", "安慰焦急等待的梅婶", Vector3(-2.4, 0.0, 1.6), "【矿工家属 梅婶】\n\n“年轻的旅人们，听说巴尔多老爹请你们帮忙去救井下的弟兄们？求求你们一定平安把我家老汉带回来……这点星莓干粮你们路上带着！”", root)
	_add_indoor_chest("chest_int_miner", "矿工互助储备箱", Vector3(5.3, 0.0, 1.6), 150, 55, root)

func _add_dining_table(pos: Vector3, parent: Node3D) -> void:
	var t: Node3D = Node3D.new()
	t.position = pos
	parent.add_child(t)
	_add_box(Vector3(1.85, 0.10, 1.05), Vector3(0.0, 0.76, 0.0), _mat_wood_warm, t)
	for lx: float in [-0.78, 0.78]:
		for lz: float in [-0.40, 0.40]:
			_add_box(Vector3(0.10, 0.74, 0.10), Vector3(lx, 0.37, lz), _mat_wood_dark, t)
	# Two stools
	for sx: float in [-0.48, 0.48]:
		_add_box(Vector3(0.38, 0.44, 0.38), Vector3(sx, 0.22, 0.78), _mat_wood_dark, t)
	# Warm table candle
	_add_box(Vector3(0.10, 0.22, 0.10), Vector3(0.0, 0.90, 0.0), _mat_parchment, t)
	_add_box(Vector3(0.08, 0.10, 0.08), Vector3(0.0, 1.04, 0.0), _mat_ember, t)
	var cl: OmniLight3D = OmniLight3D.new()
	cl.position = Vector3(0.0, 1.25, 0.0)
	cl.light_color = Color(1.0, 0.74, 0.34, 1.0)
	cl.light_energy = 1.6
	cl.omni_range = 5.5
	t.add_child(cl)
	_flicker_lights.append(cl)

func _add_weapon_rack(pos: Vector3, rot_y: float, parent: Node3D) -> void:
	var r: Node3D = Node3D.new()
	r.position = pos
	r.rotation_degrees.y = rot_y
	parent.add_child(r)
	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.74, 0.78, 0.84, 1.0)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.28
	for px: float in [-0.55, 0.55]:
		_add_box(Vector3(0.08, 1.15, 0.38), Vector3(px, 0.58, 0.0), _mat_wood_dark, r)
	_add_box(Vector3(1.22, 0.08, 0.08), Vector3(0.0, 0.85, 0.04), _mat_wood_warm, r)
	for i: int in range(3):
		_add_box(Vector3(0.06, 1.25, 0.025), Vector3(-0.32 + float(i) * 0.32, 0.72, 0.08), steel_mat, r)

func _add_indoor_npc(uname: String, pos: Vector3, sprite_path: String, parent: Node3D) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	parent.add_child(root)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var shm: PlaneMesh = PlaneMesh.new()
	shm.size = Vector2(0.95, 0.65)
	if _shadow_shader != null:
		var smat: ShaderMaterial = ShaderMaterial.new()
		smat.shader = _shadow_shader
		shm.material = smat
	sh.mesh = shm
	sh.position = Vector3(0.0, 0.026, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.position = Vector3(0.0, 0.70, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path) as Texture2D
		sp.texture = tex
		sp.pixel_size = 1.44 / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("current_frame", 0.0)
			mat.set_shader_parameter("rim_strength", 0.48)
			sp.material_override = mat
	root.add_child(sp)
	_indoor_npcs.append({"name": uname, "sprite": sp, "phase": randf() * 6.0})

func _add_box(sz: Vector3, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi

func _add_spot(kind: String, title: String, prompt: String, pos: Vector3, col: Color, parent: Node3D) -> void:
	_add_label_marker("✦ " + title, pos + Vector3(0.0, 1.25, 0.0), col, parent)
	_interactables.append({"kind": kind, "title": title, "prompt": prompt, "pos": pos})

func _add_lore_spot(title: String, prompt: String, pos: Vector3, body: String, parent: Node3D) -> void:
	var orb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.55, 0.88, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.45, 0.84, 1.0)
	m.emission_energy_multiplier = 2.4
	sm.material = m
	orb.mesh = sm
	orb.position = pos + Vector3(0.0, 0.55, 0.0)
	parent.add_child(orb)
	_add_label_marker("◆ " + title, pos + Vector3(0.0, 1.20, 0.0), Color(0.76, 0.94, 1.0), parent)
	_interactables.append({"kind": "lore", "title": title, "prompt": prompt, "pos": pos, "body": body})

func _add_indoor_chest(cid: String, title: String, pos: Vector3, reward_g: int, reward_e: int, parent: Node3D) -> void:
	var opened: bool = bool(GameState.flags.get(cid, false))
	var root: Node3D = Node3D.new()
	root.position = pos
	root.visible = not opened
	parent.add_child(root)
	var box: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.76, 0.56, 0.54)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.52, 0.22, 1.0)
	mat.metallic = 0.45
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.28, 1.0)
	mat.emission_energy_multiplier = 0.55
	bm.material = mat
	box.mesh = bm
	box.position = Vector3(0.0, 0.28, 0.0)
	root.add_child(box)
	_add_label_marker("★ " + title, Vector3(0.0, 1.05, 0.0), Color(1.0, 0.88, 0.42), root)
	_interactables.append({"kind": "chest", "id": cid, "title": title, "prompt": "开启【" + title + "】", "pos": pos, "gold": reward_g, "exp": reward_e, "node": root, "consumed": opened})

func _add_label_marker(txt: String, pos: Vector3, col: Color, parent: Node3D) -> void:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.font_size = 24
	l.outline_size = 6
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	parent.add_child(l)

func _get_room_display_name(room_id: String) -> String:
	match room_id:
		"tavern":
			return "余烬灯笼旅店 · 室内"
		"smithy":
			return "红铁铁匠铺 · 室内"
		"workshop":
			return "加雷斯蒸汽工坊 · 室内"
		"guild_hall":
			return "自由同盟议事厅 · 室内"
		"miner_hall":
			return "红铁矿工公会 · 室内"
		_:
			return "红铁镇 · 室内"

func _build_hud(room_id: String) -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)

	var pill_style: StyleBoxFlat = StyleBoxFlat.new()
	pill_style.bg_color = Color(0.06, 0.055, 0.09, 0.88)
	pill_style.border_color = Color(0.90, 0.72, 0.38, 0.86)
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(14)
	pill_style.content_margin_left = 16
	pill_style.content_margin_right = 16
	pill_style.content_margin_top = 5
	pill_style.content_margin_bottom = 5

	# Compact Top-Center Room Title Pill (Zero overlap with top-left portraits & top-right buttons!)
	var top_p: PanelContainer = PanelContainer.new()
	top_p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_p.offset_left = -165
	top_p.offset_right = 165
	top_p.offset_top = 14
	top_p.offset_bottom = 48
	top_p.add_theme_stylebox_override("panel", pill_style)
	_ui_layer.add_child(top_p)
	var title_lbl: Label = _make_lbl("◆  " + _get_room_display_name(room_id), 15, Color(1.0, 0.90, 0.54, 1.0))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_p.add_child(title_lbl)

	# Compact Bottom-Center Interaction Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -195
	_prompt_panel.offset_right = 195
	_prompt_panel.offset_top = -72
	_prompt_panel.offset_bottom = -34
	_prompt_panel.add_theme_stylebox_override("panel", pill_style)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)
	_prompt_lbl = _make_lbl("", 15, Color(1.0, 0.92, 0.58, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_lbl)

	# Lore Inspection Modal with Touchable Close Button (iPhone friendly!)
	var modal_style: StyleBoxFlat = StyleBoxFlat.new()
	modal_style.bg_color = Color(0.07, 0.06, 0.10, 0.94)
	modal_style.border_color = Color(0.92, 0.74, 0.40, 0.92)
	modal_style.set_border_width_all(2)
	modal_style.set_corner_radius_all(12)
	modal_style.content_margin_left = 24
	modal_style.content_margin_right = 24
	modal_style.content_margin_top = 18
	modal_style.content_margin_bottom = 16

	_lore_panel = PanelContainer.new()
	_lore_panel.set_anchors_preset(Control.PRESET_CENTER)
	_lore_panel.offset_left = -320
	_lore_panel.offset_right = 320
	_lore_panel.offset_top = -155
	_lore_panel.offset_bottom = 155
	_lore_panel.add_theme_stylebox_override("panel", modal_style)
	_lore_panel.visible = false
	_ui_layer.add_child(_lore_panel)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	_lore_panel.add_child(lv)
	_lore_title_lbl = _make_lbl("", 21, Color(1.0, 0.88, 0.50, 1.0))
	_lore_body_lbl = _make_lbl("", 17, Color(0.96, 0.94, 0.88, 0.98))
	_lore_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var close_btn: Button = Button.new()
	close_btn.text = "合上"
	close_btn.custom_minimum_size = Vector2(110, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
	if font_resource != null:
		close_btn.add_theme_font_override("font", font_resource)
	close_btn.add_theme_stylebox_override("normal", pill_style)
	close_btn.pressed.connect(_close_lore_modal)

	lv.add_child(_lore_title_lbl)
	lv.add_child(_lore_body_lbl)
	lv.add_child(close_btn)

	# Compact Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -280
	_toast_panel.offset_right = 280
	_toast_panel.offset_top = 58
	_toast_panel.offset_bottom = 96
	_toast_panel.add_theme_stylebox_override("panel", pill_style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_lbl("", 16, Color(1.0, 0.90, 0.46, 1.0))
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

func _show_toast(txt: String) -> void:
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_lbl.text = txt
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.28)
	_toast_tween.tween_callback(_toast_panel.hide)

func _spawn_model(rel_path: String, pos: Vector3, rot_deg_y: float, sc: Vector3, parent: Node3D) -> void:
	var full_path: String = "res://assets/models/" + rel_path
	var packed: PackedScene = _scene_cache.get(full_path, null) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(full_path):
			return
		packed = load(full_path) as PackedScene
		if packed == null:
			return
		_scene_cache[full_path] = packed
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	_apply_hd2d_nearest(inst)
	parent.add_child(inst)

func _apply_hd2d_nearest(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var scount: int = mi.mesh.get_surface_count()
			for i: int in range(scount):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					mi.set_surface_override_material(i, dup)
	for child: Node in node.get_children():
		_apply_hd2d_nearest(child)
