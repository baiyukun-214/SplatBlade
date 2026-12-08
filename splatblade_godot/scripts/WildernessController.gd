extends Node3D
class_name WildernessController

# Controls the Free-Roam Wilderness Frontier (苍穹裂谷 · 野外荒原):
# - Entrance Astral Checkpoint Node (walk past -> full party HP/SP restore + Auto-Save)
# - 3 Roaming Monster Packs (approach/press F -> random Wilderness material farming battle; press R to respawn!)
# - 2 Harvestable Material Veins (Star Iron & Dragon Scale Shards)
# - Colossal World Boss: Elder Astral Dragon Valhara (苍穹星龙·瓦尔哈拉) at Northern Altar
#   -> Defeating Valhara unlocks the Dragon Pact skill (巨龙现身打击 + 全队 Buff)!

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
var _dragon_sprite: Sprite3D
var _nearest_mob: Dictionary = {}
var _nearest_vein: Dictionary = {}
var _near_dragon: bool = false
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

	# 2. Roaming Material-Farming Mob Packs
	_spawn_mob_packs()

	# 3. Harvestable Crystal/Ore Veins
	_spawn_material_veins()

	# 4. Colossal Astral Elder Dragon Valhara hovering over the Northern Altar
	_spawn_elder_dragon()

	_build_hud()
	_refresh_status()

func _spawn_mob_packs() -> void:
	for m: Dictionary in _mobs:
		var n: Node3D = m.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			n.queue_free()
	_mobs.clear()

	var defs: Array = [
		["pack_west", "荒原星蚀游骑群 [刷星陨铁]", Vector3(-11.5, 0.0, 1.5), "res://assets/sprites/enemy_raider.png", 3.2],
		["pack_east", "裂谷霜晶魔物群 [刷霜晶核]", Vector3(11.8, 0.0, 0.8), "res://assets/sprites/enemy_frost_wraith.png", 3.0],
		["pack_mid", "古龙外围哨兵 [刷龙鳞残片]", Vector3(-6.2, 0.0, -4.8), "res://assets/sprites/enemy_raider.png", 2.8],
	]
	for d: Array in defs:
		var root: Node3D = Node3D.new()
		root.name = str(d[0])
		root.position = d[2] as Vector3
		add_child(root)

		var sp: Sprite3D = Sprite3D.new()
		sp.position = Vector3(0.0, 0.74, 0.0)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if ResourceLoader.exists(str(d[3])):
			var tex: Texture2D = load(str(d[3])) as Texture2D
			sp.texture = tex
			sp.pixel_size = 1.50 / float(maxi(tex.get_height(), 64))
		root.add_child(sp)

		var lbl: Label3D = Label3D.new()
		lbl.text = "⚔ " + str(d[1])
		lbl.font_size = 26
		lbl.outline_size = 6
		lbl.modulate = Color(1.0, 0.66, 0.44, 0.96)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 1.75, 0.0)
		root.add_child(lbl)

		_mobs.append({
			"id": str(d[0]),
			"name": str(d[1]),
			"node": root,
			"origin": d[2] as Vector3,
			"radius": float(d[4]),
			"phase": randf() * 6.0,
		})

func _spawn_material_veins() -> void:
	var defs: Array = [
		["vein_iron", "星陨铁矿脉", Vector3(-15.2, 0.0, -1.8), Color(1.0, 0.72, 0.32), {"star_iron": 2}],
		["vein_scale", "散落的古龙晶鳞", Vector3(14.8, 0.0, -2.5), Color(0.52, 0.94, 1.0), {"dragon_scale": 1, "frost_core": 1}],
	]
	for d: Array in defs:
		var root: Node3D = Node3D.new()
		root.position = d[2] as Vector3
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
	_dragon_node.position = Vector3(0.0, 0.6, -10.0)
	add_child(_dragon_node)

	_dragon_sprite = Sprite3D.new()
	_dragon_sprite.position = Vector3(0.0, 3.2, 0.0)
	_dragon_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_dragon_sprite.shaded = false
	_dragon_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_dragon_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/sprites/dragon_astral_valhara.png"):
		var tex: Texture2D = load("res://assets/sprites/dragon_astral_valhara.png") as Texture2D
		_dragon_sprite.texture = tex
		_dragon_sprite.pixel_size = 0.0155 # Colossal ~6.0m tall ancient dragon!
	_dragon_node.add_child(_dragon_sprite)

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
	top.offset_left = 24
	top.offset_right = 680
	top.offset_top = 18
	top.offset_bottom = 104
	top.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(top)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	top.add_child(v)
	v.add_child(_make_lbl("◆  苍穹裂谷 · 野外自由探索区（刷材料 / 挑战古龙 Boss）", 20, Color(0.74, 0.96, 1.0, 1.0)))
	_status_lbl = _make_lbl("", 14, Color(0.92, 0.94, 0.98, 0.96))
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
	_toast_panel.offset_top = 114
	_toast_panel.offset_bottom = 166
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
	var m: Dictionary = GameState.materials
	_status_lbl.text = "WASD 探索 · F 开战/采集 · R 刷新野外小怪 · Tab 编队 · F2 红铁镇 · F5 霜冻之湖 | 星陨铁×" + str(m.get("star_iron", 0)) + " 龙鳞×" + str(m.get("dragon_scale", 0)) + " 霜晶×" + str(m.get("frost_core", 0))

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

func _process(delta: float) -> void:
	_time += delta
	# Gentle majestic hover for the Elder Dragon
	if _dragon_sprite != null:
		_dragon_sprite.position.y = 3.25 + sin(_time * 1.9) * 0.28
		var wing_pulse: float = 1.0 + sin(_time * 2.4) * 0.035
		_dragon_sprite.scale = Vector3(wing_pulse, 1.0, 1.0)

	# Patrol wilderness monster packs
	for m: Dictionary in _mobs:
		var n: Node3D = m["node"] as Node3D
		var orig: Vector3 = m["origin"] as Vector3
		var r: float = float(m["radius"])
		var ph: float = float(m["phase"])
		n.position = orig + Vector3(sin(_time * 0.9 + ph) * r, 0.0, cos(_time * 0.7 + ph) * (r * 0.5))

	if _busy or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	# Check proximity to Elder Dragon Boss
	_near_dragon = _hero.global_position.distance_to(_dragon_node.global_position) < 5.8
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
		if _hero.global_position.distance_to((m["node"] as Node3D).global_position) < 2.5:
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
