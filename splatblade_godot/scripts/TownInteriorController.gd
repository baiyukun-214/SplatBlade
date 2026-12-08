extends Node3D
class_name TownInteriorController

# Reusable HD-2D Building Interior Diorama & Deep Exploration Controller
# Supports 3 unique interiors in Red Iron Town: "tavern", "smithy", "workshop"
# Each room features warm hearth lighting, lore inspection spots, indoor treasure chests,
# indoor NPCs / workbench shortcuts, and seamless exit back to the exact street doorway.

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _sfx: SfxManager
var _scene_cache: Dictionary = {}
var _interactables: Array[Dictionary] = []
var _nearest: Dictionary = {}
var _reading: bool = false
var _time: float = 0.0
var _hearth_light: OmniLight3D

# HUD & Inspection Modal
var _ui_layer: CanvasLayer
var _room_title_lbl: Label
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
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	if _hero != null:
		_hero.input_enabled = true

	var room_id: String = GameState.interior_id if GameState.interior_id != "" else "tavern"
	_build_room_shell(room_id)
	_populate_room_contents(room_id)
	_build_hud(room_id)

func _process(delta: float) -> void:
	_time += delta
	if _hearth_light != null:
		_hearth_light.light_energy = 4.2 + sin(_time * 7.2) * 0.45

	if _reading or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	# Auto-exit if player walks straight out the south doorway threshold
	if _hero.global_position.z > 3.65 and absf(_hero.global_position.x) < 1.6:
		_exit_to_town()
		return

	_nearest = {}
	var best_d: float = 2.2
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
		_prompt_lbl.text = "按 [F] 或 [Space] " + str(_nearest["prompt"])
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if _reading:
				if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE or ke.physical_keycode == KEY_ESCAPE:
					_reading = false
					_lore_panel.visible = false
					if _hero != null:
						_hero.input_enabled = true
					get_viewport().set_input_as_handled()
				return
			if ke.physical_keycode == KEY_ESCAPE or ke.physical_keycode == KEY_F2:
				_exit_to_town()
				return
			if not _nearest.is_empty() and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
				_activate_interactable(_nearest)

func _activate_interactable(item: Dictionary) -> void:
	var kind: String = str(item["kind"])
	_sfx.play_ui_confirm()
	if kind == "exit":
		_exit_to_town()
	elif kind == "forge":
		PartyMenuOverlay.toggle_menu()
	elif kind == "rest":
		GameState.save_game()
		_sfx.play_heal()
		_show_toast("★ 在温暖的壁炉旁小憩片刻，旅团状态已完全恢复并自动存档！")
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

	# Warm wood-plank floor (14m x 9m)
	var fl: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(14.5, 9.5)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.albedo_color = Color(0.72, 0.58, 0.44, 1.0) if room_id != "smithy" else Color(0.56, 0.48, 0.44, 1.0)
	fmat.roughness = 0.85
	fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tex_path: String = "res://assets/textures/stone_cobble_albedo.png" if room_id == "smithy" else "res://assets/textures/wood_plank_albedo.png"
	if ResourceLoader.exists(tex_path):
		fmat.albedo_texture = load(tex_path) as Texture2D
		fmat.uv1_scale = Vector3(6.5, 4.5, 1.0)
	pm.material = fmat
	fl.mesh = pm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)

	# Back North Wall & Side Walls using Quaternius Village Interior/Plaster/Brick walls
	var wall_asset: String = "village/Wall_UnevenBrick_Straight.gltf" if room_id == "smithy" else "village/Wall_Plaster_WoodGrid.gltf"
	for ix: int in range(-3, 4):
		_spawn_model(wall_asset, Vector3(float(ix) * 2.0, 0.0, -4.4), 0.0, Vector3(1.0, 1.25, 1.0), root)
	for iz: int in range(-2, 3):
		_spawn_model(wall_asset, Vector3(-7.0, 0.0, float(iz) * 2.0), 90.0, Vector3(1.0, 1.25, 1.0), root)
		_spawn_model(wall_asset, Vector3(7.0, 0.0, float(iz) * 2.0), -90.0, Vector3(1.0, 1.25, 1.0), root)

	# Glowing Fireplace / Indoor Hearth at North Center
	var hearth: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(1.6, 0.75, 0.85)
	var hmat: StandardMaterial3D = StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Color(1.0, 0.56, 0.18, 1.0)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.50, 0.14, 1.0)
	hmat.emission_energy_multiplier = 3.0
	hm.material = hmat
	hearth.mesh = hm
	hearth.position = Vector3(0.0, 0.42, -3.7)
	root.add_child(hearth)

	_hearth_light = OmniLight3D.new()
	_hearth_light.position = Vector3(0.0, 1.6, -2.5)
	_hearth_light.light_color = Color(1.0, 0.68, 0.34, 1.0)
	_hearth_light.light_energy = 4.2
	_hearth_light.omni_range = 14.0
	_hearth_light.shadow_enabled = true
	root.add_child(_hearth_light)

	# South Exit Carpet & Glowing Marker
	var rug: MeshInstance3D = MeshInstance3D.new()
	var rm: PlaneMesh = PlaneMesh.new()
	rm.size = Vector2(2.4, 1.2)
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = Color(0.68, 0.24, 0.22, 1.0)
	rmat.roughness = 0.92
	rm.material = rmat
	rug.mesh = rm
	rug.position = Vector3(0.0, 0.025, 3.6)
	root.add_child(rug)

	_add_label_marker("▼ 离开建筑（返回红铁镇）", Vector3(0.0, 0.85, 3.7), Color(1.0, 0.90, 0.56), root)
	_interactables.append({"kind": "exit", "pos": Vector3(0.0, 0.0, 3.5), "prompt": "离开建筑返回红铁镇"})

func _populate_room_contents(room_id: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "RoomProps"
	add_child(root)

	# Common decorative crates & barrels
	_spawn_model("medieval/barrels.glb", Vector3(-5.2, 0.0, -2.6), 20.0, Vector3(1.35, 1.35, 1.35), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(5.0, 0.0, -2.4), -18.0, Vector3(1.35, 1.35, 1.35), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-4.8, 0.0, 1.6), 12.0, Vector3(1.05, 1.05, 1.05), root)

	if room_id == "tavern":
		_add_spot("rest", "温暖的余烬壁炉", "在壁炉旁休息并存档", Vector3(0.0, 0.0, -2.5), Color(1.0, 0.72, 0.34), root)
		_add_lore_spot("旅店柜台旧账本", "查阅旅店登记账本", Vector3(-4.4, 0.0, -1.6), "【余烬灯笼旅店 · 宿客登记簿】\n\n“三日前，三名身穿深蓝斗篷的王都来客包下了二楼东厢房。他们整夜未曾熄灯，次日黎明便带走了通往下层矿道通风井的旧地图……老板娘玛莎在页边批注：‘千万别让矿工们单独撞见这帮人’。”", root)
		_add_lore_spot("微醺的老佣兵", "向老佣兵打听边境往事", Vector3(3.2, 0.0, 1.2), "【酒馆里的老佣兵】\n\n“嗝……十年前瓦格纳还是红铁矿坑里的奴工，是巴尔多用锻造锤砸断了他的铁链。如今一个想靠炉火救乡亲，一个想直接炸了晨星圣骸——唉，希望你们这群年轻人能找到第三条路吧。”", root)
		_add_indoor_chest("chest_int_tavern", "旅店储藏箱", Vector3(5.2, 0.0, 1.8), 120, 45, root)
	elif room_id == "smithy":
		_add_spot("forge", "巴尔多的锻造铁砧", "使用铁砧强化武器 [Tab]", Vector3(0.0, 0.0, -2.4), Color(1.0, 0.62, 0.24), root)
		_add_lore_spot("褪色的旧矿图与徽章", "调查墙边工作台", Vector3(-4.2, 0.0, -1.4), "【巴尔多的工作台手记】\n\n台面上摆着一枚沾满煤灰的学徒铁锤徽章，旁边压着一张泛黄的红铁矿层手绘图。\n背面用粗犷的字迹写着：『小托姆，上次矿难老头子没能把你拉上来……这一次，绝不会再让任何一个矿工留在底下。』", root)
		_add_indoor_chest("chest_int_smithy", "铁匠铺秘藏武器箱", Vector3(5.0, 0.0, 1.6), 140, 50, root)
	else:
		_add_lore_spot("蒸汽破障炮设计蓝图", "查看加雷斯的设计台", Vector3(0.0, 0.0, -2.4), "【加雷斯的黄铜蓝图 · 第 17 稿】\n\n图纸左半边画着轰开封锁矿岩的便携蒸汽炮，右半边却密密麻麻画满了‘地热自动抽水机’和‘矿道新风鼓风机’。\n页脚写着：『等这场破仗打完，我要把这些炮管全熔了改成矿工的抽水机！——加雷斯』", root)
		_add_lore_spot("工坊学徒小铁", "与工坊学徒交谈", Vector3(-3.8, 0.0, 1.0), "【工坊学徒 小铁】\n\n“别看加雷斯师傅天天和巴尔多大叔吵架，昨晚大叔的鼓风机坏了，师傅嘴上骂骂咧咧，半夜还是偷偷帮他焊好了黄铜叶片呢！”", root)
		_add_indoor_chest("chest_int_workshop", "黄铜齿轮秘藏箱", Vector3(5.1, 0.0, 1.5), 160, 60, root)

func _add_spot(kind: String, title: String, prompt: String, pos: Vector3, col: Color, parent: Node3D) -> void:
	_add_label_marker("✦ " + title, pos + Vector3(0.0, 1.2, 0.0), col, parent)
	_interactables.append({"kind": kind, "title": title, "prompt": prompt, "pos": pos})

func _add_lore_spot(title: String, prompt: String, pos: Vector3, body: String, parent: Node3D) -> void:
	var orb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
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
	_add_label_marker("◆ " + title, pos + Vector3(0.0, 1.15, 0.0), Color(0.72, 0.92, 1.0), parent)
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
	l.font_size = 28
	l.outline_size = 6
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	parent.add_child(l)

func _build_hud(room_id: String) -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.09, 0.90)
	style.border_color = Color(0.92, 0.72, 0.38, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10

	var room_name: String = "余烬灯笼旅店 · 室内" if room_id == "tavern" else ("红铁铁匠铺 · 室内" if room_id == "smithy" else "加雷斯蒸汽工坊 · 室内")
	var top_p: PanelContainer = PanelContainer.new()
	top_p.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_p.offset_left = 24
	top_p.offset_right = 520
	top_p.offset_top = 18
	top_p.offset_bottom = 86
	top_p.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(top_p)
	_room_title_lbl = _make_lbl("◆  " + room_name + "  (F 调查/开箱 · Esc 或南门离开)", 18, Color(1.0, 0.88, 0.52, 1.0))
	top_p.add_child(_room_title_lbl)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -240
	_prompt_panel.offset_right = 240
	_prompt_panel.offset_top = -94
	_prompt_panel.offset_bottom = -46
	_prompt_panel.add_theme_stylebox_override("panel", style)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)
	_prompt_lbl = _make_lbl("", 19, Color(1.0, 0.92, 0.58, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_lbl)

	# Lore Inspection Modal
	_lore_panel = PanelContainer.new()
	_lore_panel.set_anchors_preset(Control.PRESET_CENTER)
	_lore_panel.offset_left = -380
	_lore_panel.offset_right = 380
	_lore_panel.offset_top = -170
	_lore_panel.offset_bottom = 170
	_lore_panel.add_theme_stylebox_override("panel", style)
	_lore_panel.visible = false
	_ui_layer.add_child(_lore_panel)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 14)
	_lore_panel.add_child(lv)
	_lore_title_lbl = _make_lbl("", 24, Color(1.0, 0.88, 0.50, 1.0))
	_lore_body_lbl = _make_lbl("", 19, Color(0.96, 0.94, 0.88, 0.98))
	_lore_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var close_hint: Label = _make_lbl("按 [F] / [Space] / [Esc] 合上", 15, Color(0.84, 0.78, 0.66, 0.86))
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.add_child(_lore_title_lbl)
	lv.add_child(_lore_body_lbl)
	lv.add_child(close_hint)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -330
	_toast_panel.offset_right = 330
	_toast_panel.offset_top = 104
	_toast_panel.offset_bottom = 160
	_toast_panel.add_theme_stylebox_override("panel", style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_lbl("", 21, Color(1.0, 0.90, 0.46, 1.0))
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
	parent.add_child(inst)
