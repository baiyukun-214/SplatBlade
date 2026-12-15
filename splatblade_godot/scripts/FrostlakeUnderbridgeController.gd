extends Node3D
class_name FrostlakeUnderbridgeController

## Explorable Sub-Dungeon Controller: 霜冻之湖 · 沉桥下层
## - Beacon activation illuminates sunken stepping stones (auto-synced if causeway_lit is set)
## - Sluice wheel drains tidal water with smooth animation to expose North Ice Cavern
## - 2x Frost Core crystal veins (single-run anti-farm via GameState.harvest_frost_node)
## - One-time Ice Cavern choice: Escort stranded ice fisherman vs claim sunken boat cache
## - Warm East Waiting Sanctuary: interactive Astral Checkpoint (rest/save/gear/craft rel_frost_ward),
##     one-time driftwood supply chest, permanent Pier Shortcut ladder, and Ice Warden BossPrepOverlay.

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var builder_path: NodePath

const Art := preload("res://scripts/ExpeditionArt.gd")
const Field := preload("res://scripts/FieldHud.gd")
const STORY_FACE := preload("res://assets/fonts/pixel_story.tres")

const POS_EXIT_WEST := Vector3(-13.2, 1.0, 0.4)
const POS_BEACON := Vector3(-7.6, 1.0, -0.6)
const POS_SLUICE := Vector3(-0.4, 0.25, -1.2)
const POS_FISHERMAN := Vector3(-1.4, -0.35, -8.5)
const POS_SUNKEN_CACHE := Vector3(1.8, -0.35, -8.9)
const POS_SANCTUARY_CP := Vector3(8.4, 0.45, -1.2)
const POS_DRIFT_CHEST := Vector3(7.6, 0.45, 1.7)
const POS_SHORTCUT := Vector3(11.2, 0.45, 2.0)
const POS_BOSS_GATE := Vector3(12.2, 0.45, -1.3)

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _builder: FrostlakeUnderbridgeBuilder
var _sfx: SfxManager
var _ui_layer: CanvasLayer
var _field := Field.new()
var _checkpoint_menu: CheckpointMenuOverlay
var _boss_prep: BossPrepOverlay
var _choice_panel: Control

var _veins: Array[Dictionary] = []
var _fisherman_node: Node3D
var _sunken_cache_node: Node3D
var _drift_chest_node: Node3D
var _cp_node: AstralCheckpointNode
var _active_action: Dictionary = {}
var _busy := false
var _cooldown := 0.0
var _time := 0.0

func _ready() -> void:
	GameState.current_scene = "res://scenes/world/act2_frostlake_underbridge.tscn"
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_builder = get_node_or_null(builder_path) as FrostlakeUnderbridgeBuilder
	_sfx = SfxManager.new()
	add_child(_sfx)

	var st := GameState.ensure_depths_state()
	st["frost_visited"] = true
	if bool(GameState.flags.get("causeway_lit", false)):
		st["frost_lantern_lit"] = true

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)

	_spawn_veins()
	_spawn_cavern_choice_actors()
	_spawn_sanctuary_props()
	_build_ui()
	_place_hero_at_entry()

	if _builder != null:
		_builder.sync_state(true)
	if _hero != null:
		_hero.input_enabled = true

	_field.objective("霜冻之湖 · 沉桥下层", GameState.get_active_objective())

func _place_hero_at_entry() -> void:
	if _hero == null:
		return
	var entry := GameState.depths_entry_point
	var target := Vector3(-11.8, 1.0, 0.4)
	if entry == "sanctuary" and (bool(GameState.ensure_depths_state().get("frost_shortcut_open", false)) or FrostlakeUnderbridgeBuilder._is_lantern_lit()):
		target = Vector3(9.8, 0.45, 0.4)
	target = FrostlakeUnderbridgeBuilder.safe_landing(target)
	_hero.travel_to_landmark(target)

func _spawn_veins() -> void:
	var defs := [
		{"id": "frost_vein_west", "name": "霜晶矿簇 · 西窟", "pos": Vector3(-4.0, -0.35, -7.2), "gains": {"frost_core": 1, "star_iron": 1}},
		{"id": "frost_vein_east", "name": "霜晶矿簇 · 东窟", "pos": Vector3(4.2, -0.35, -6.8), "gains": {"frost_core": 1}},
	]
	for d: Dictionary in defs:
		var root := Node3D.new()
		root.name = "Vein_" + str(d.id)
		root.position = d.pos
		add_child(root)
		var harvested := GameState.has_harvested_frost_node(str(d.id))
		var crystal := MeshInstance3D.new()
		var prism := CylinderMesh.new()
		prism.top_radius = 0.05
		prism.bottom_radius = 0.28
		prism.height = 0.92
		prism.radial_segments = 6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("4f6675") if harvested else Color("7ce8ff")
		mat.emission_enabled = true
		mat.emission = Color("4cd4ff")
		mat.emission_energy_multiplier = 0.08 if harvested else 0.85
		prism.material = mat
		crystal.mesh = prism
		crystal.position = Vector3(0.0, 0.46, 0.0)
		root.add_child(crystal)
		for side: float in [-0.24, 0.26]:
			var sub := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.03
			sm.bottom_radius = 0.16
			sm.height = 0.54
			sm.radial_segments = 6
			sm.material = mat
			sub.mesh = sm
			sub.position = Vector3(side, 0.27, side * 0.45)
			sub.rotation.z = -side * 0.9
			root.add_child(sub)
		var lbl := _make_world_tag("已采集" if harvested else "裂谷霜晶核", Color("9cb0be") if harvested else Color("a8f4ff"), 1.25)
		root.add_child(lbl)
		_veins.append({
			"id": str(d.id),
			"name": str(d.name),
			"pos": d.pos,
			"gains": d.gains,
			"root": root,
			"mat": mat,
			"label": lbl,
		})

func _spawn_cavern_choice_actors() -> void:
	var choice := str(GameState.ensure_depths_state().get("frost_choice", ""))

	# Stranded ice fisherman sprite inside cavern (moves to sanctuary if escorted)
	_fisherman_node = Node3D.new()
	_fisherman_node.name = "StrandedFisherman"
	_fisherman_node.position = Vector3(9.6, 0.45, -1.6) if choice == "escort" else POS_FISHERMAN
	add_child(_fisherman_node)
	var sp := Sprite3D.new()
	sp.position = Vector3(0.0, 0.72, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/sprites/npc_gareth.png"):
		var tex := load("res://assets/sprites/npc_gareth.png") as Texture2D
		sp.texture = tex
		sp.pixel_size = 1.42 / float(maxi(tex.get_height(), 64))
	_fisherman_node.add_child(sp)
	var flbl := _make_world_tag("获救的冰渔" if choice == "escort" else "受困冰渔", Color("ffd993"), 1.62)
	flbl.name = "Tag"
	_fisherman_node.add_child(flbl)
	if choice == "treasure":
		_fisherman_node.hide()

	# Sunken boat cache in north-east corner of cavern (detailed timber trunk + brass straps + frost base)
	_sunken_cache_node = Node3D.new()
	_sunken_cache_node.name = "SunkenBoatCache"
	_sunken_cache_node.position = POS_SUNKEN_CACHE
	add_child(_sunken_cache_node)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("6b4933") if choice == "" else Color("3b4048")
	bmat.roughness = 0.78
	var brass_m := StandardMaterial3D.new()
	brass_m.albedo_color = Color("d8aa58") if choice == "" else Color("6e685c")
	brass_m.metallic = 0.65
	brass_m.roughness = 0.35
	brass_m.emission_enabled = choice == ""
	brass_m.emission = Color("f5b95b")
	brass_m.emission_energy_multiplier = 0.32 if choice == "" else 0.0
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.06, 0.44, 0.64)
	bm.material = bmat
	body.mesh = bm
	body.position = Vector3(0.0, 0.24, 0.0)
	_sunken_cache_node.add_child(body)
	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.12, 0.16, 0.68)
	lm.material = bmat
	lid.mesh = lm
	lid.position = Vector3(0.0, 0.52, -0.02 if choice == "treasure" else 0.0)
	lid.rotation.x = -0.35 if choice == "treasure" else 0.0
	_sunken_cache_node.add_child(lid)
	for sx: float in [-0.36, 0.36]:
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.09, 0.62, 0.70)
		sm.material = brass_m
		strap.mesh = sm
		strap.position = Vector3(sx, 0.32, 0.0)
		_sunken_cache_node.add_child(strap)
	var clasp := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.18, 0.16, 0.08)
	cm.material = brass_m
	clasp.mesh = cm
	clasp.position = Vector3(0.0, 0.42, 0.34)
	_sunken_cache_node.add_child(clasp)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color("76d4eb")
	ice_mat.emission_enabled = true
	ice_mat.emission = Color("42b4d8")
	ice_mat.emission_energy_multiplier = 0.25
	for sx: float in [-0.56, 0.54]:
		var shard := MeshInstance3D.new()
		var sh := CylinderMesh.new()
		sh.top_radius = 0.02
		sh.bottom_radius = 0.14
		sh.height = 0.44
		sh.radial_segments = 5
		sh.material = ice_mat
		shard.mesh = sh
		shard.position = Vector3(sx, 0.18, 0.14)
		shard.rotation.z = -sx * 0.45
		_sunken_cache_node.add_child(shard)
	var clbl := _make_world_tag("冰封旧船棺" if choice == "" else ("已开启旧船棺" if choice == "treasure" else "旧船棺（已被冰封掩埋）"), Color("ffe098") if choice == "" else Color("9aa9b6"), 1.15)
	clbl.name = "Tag"
	_sunken_cache_node.add_child(clbl)

func _spawn_sanctuary_props() -> void:
	# Interactive Sanctuary Checkpoint (passive_trigger = false)
	_cp_node = AstralCheckpointNode.new()
	_cp_node.passive_trigger = false
	_cp_node.setup(_hero, "沉桥候船安全点 · 星辉石碑", POS_SANCTUARY_CP)
	add_child(_cp_node)
	if _cp_node._label != null:
		_cp_node._label.text = "沉桥候船点 · 整备与锻造"

	# One-time driftwood supply chest
	_drift_chest_node = Node3D.new()
	_drift_chest_node.name = "DriftwoodChest"
	_drift_chest_node.position = POS_DRIFT_CHEST
	add_child(_drift_chest_node)
	var opened := bool(GameState.ensure_depths_state().get("frost_cache_opened", false))
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.76, 0.48, 0.52)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("434d59") if opened else Color("9c6a3f")
	bm.material = mat
	mesh.mesh = bm
	mesh.position = Vector3(0.0, 0.24, 0.0)
	_drift_chest_node.add_child(mesh)
	var t := _make_world_tag("已拾取补给箱" if opened else "沉桥漂流箱", Color("9aa9b6") if opened else Color("ffe39c"), 0.92)
	t.name = "Tag"
	_drift_chest_node.add_child(t)

	# World guide tags
	var t_exit := _make_world_tag("返回 · 冰湖渡口", Color("cfe6f8"), 1.55)
	t_exit.position = POS_EXIT_WEST + Vector3(0.0, 1.55, 0.0)
	add_child(t_exit)
	var t_beacon := _make_world_tag("水下航灯台", Color("ffe098"), 2.05)
	t_beacon.position = POS_BEACON + Vector3(0.0, 2.05, 0.0)
	add_child(t_beacon)
	var t_sluice := _make_world_tag("沉桥水闸", Color("9cecff"), 1.45)
	t_sluice.position = POS_SLUICE + Vector3(0.0, 1.45, 0.0)
	add_child(t_sluice)
	var t_boss := _make_world_tag("踏上冰湖 · 寒渊守望者", Color("92e4ff"), 1.85)
	t_boss.position = POS_BOSS_GATE + Vector3(0.0, 1.85, 0.0)
	add_child(t_boss)

func _make_world_tag(text: String, color: Color, y_off: float) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = Vector3(0.0, y_off, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.outline_size = 7
	lbl.pixel_size = 0.0085
	lbl.modulate = color
	lbl.no_depth_test = true
	if ResourceLoader.exists("res://assets/fonts/pixel_ui.tres"):
		lbl.font = load("res://assets/fonts/pixel_ui.tres") as Font
	return lbl

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)
	_ui_layer.add_child(_field)
	_field.prompt.pressed.connect(_interact)

	_checkpoint_menu = CheckpointMenuOverlay.new()
	_ui_layer.add_child(_checkpoint_menu)
	_checkpoint_menu.open_party_requested.connect(func() -> void:
		if _hero: _hero.input_enabled = true
		PartyMenuOverlay.open_tab("equip")
	)
	_checkpoint_menu.closed.connect(func() -> void:
		if _hero: _hero.input_enabled = true
	)

	_boss_prep = BossPrepOverlay.new()
	_ui_layer.add_child(_boss_prep)
	_boss_prep.battle_confirmed.connect(func() -> void:
		GameState.set_battle_return("res://scenes/world/act2_frostlake_underbridge.tscn", "sanctuary")
		SceneTransition.change_scene("res://scenes/world/act2_frostlake_battle.tscn", "横渡霜冻之湖")
	)
	_boss_prep.prep_requested.connect(func() -> void:
		if _hero: _hero.input_enabled = true
		PartyMenuOverlay.open_tab("equip")
	)
	_boss_prep.closed.connect(func() -> void:
		if _hero: _hero.input_enabled = true
	)

func _process(delta: float) -> void:
	_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if _busy or _hero == null or not _hero.input_enabled or GameState.exploration_blocked():
		_field.prompt.hide()
		return

	var pos := _hero.global_position
	var st := GameState.ensure_depths_state()
	var best := 2.35
	_active_action = {}
	var prompt_txt := ""

	# 1. Return West Stairs
	var d := pos.distance_to(POS_EXIT_WEST)
	if d < best:
		best = d
		_active_action = {"type": "exit_west"}
		prompt_txt = "返回   ·   霜冻之湖渡口"

	# 2. Underwater Beacon
	d = pos.distance_to(POS_BEACON)
	if d < best:
		best = d
		_active_action = {"type": "beacon"}
		prompt_txt = "查看   ·   水下航灯（已照亮旧路）" if FrostlakeUnderbridgeBuilder._is_lantern_lit() else "点亮   ·   水下航灯（照出旧路）"

	# 3. Sluice Wheel
	d = pos.distance_to(POS_SLUICE)
	if d < best:
		best = d
		_active_action = {"type": "sluice"}
		prompt_txt = "查看   ·   旧水闸（冰洞已露出）" if FrostlakeUnderbridgeBuilder._is_sluice_lowered() else "转动   ·   沉桥水闸（排低水位）"

	# 4. Frost Core Veins
	for v: Dictionary in _veins:
		if GameState.has_harvested_frost_node(str(v.id)):
			continue
		d = pos.distance_to(v.pos)
		if d < best:
			best = d
			_active_action = {"type": "vein", "data": v}
			prompt_txt = "采集   ·   " + str(v.name)

	# 5. Ice Cavern Fisherman / Sunken Boat Cache
	var choice := str(st.get("frost_choice", ""))
	if choice == "":
		d = pos.distance_to(POS_FISHERMAN)
		if d < best:
			best = d
			_active_action = {"type": "cavern_choice"}
			prompt_txt = "抉择   ·   受困冰渔与冰封船棺"
		d = pos.distance_to(POS_SUNKEN_CACHE)
		if d < best:
			best = d
			_active_action = {"type": "cavern_choice"}
			prompt_txt = "抉择   ·   冰封旧船棺与受困冰渔"
	elif choice == "escort":
		d = pos.distance_to(_fisherman_node.global_position)
		if d < minf(best, 2.0):
			best = d
			_active_action = {"type": "fisherman_chat"}
			prompt_txt = "交谈   ·   获救的老冰渔"

	# 6. Sanctuary Checkpoint
	d = pos.distance_to(POS_SANCTUARY_CP)
	if d < best:
		best = d
		_active_action = {"type": "checkpoint"}
		prompt_txt = "整备   ·   候船石碑（回复 / 存档 / 锻造霜晶护符）"

	# 7. Driftwood Chest
	if not bool(st.get("frost_cache_opened", false)):
		d = pos.distance_to(POS_DRIFT_CHEST)
		if d < best:
			best = d
			_active_action = {"type": "drift_chest"}
			prompt_txt = "开启   ·   沉桥漂流箱"

	# 8. Shortcut Ladder
	d = pos.distance_to(POS_SHORTCUT)
	if d < best:
		best = d
		_active_action = {"type": "shortcut"}
		prompt_txt = "攀回   ·   渡口近道浮梯" if bool(st.get("frost_shortcut_open", false)) else "拉下   ·   渡口返程浮梯（永久捷径）"

	# 9. Boss Prep Gate
	d = pos.distance_to(POS_BOSS_GATE)
	if d < best:
		best = d
		_active_action = {"type": "boss_gate"}
		prompt_txt = "整备确认   ·   踏上冰湖迎战寒渊守望者"

	_field.offer(prompt_txt)

func _unhandled_input(event: InputEvent) -> void:
	if _busy or GameState.exploration_blocked():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
			_interact()

func _interact() -> void:
	if _cooldown > 0.0 or _busy or _active_action.is_empty() or GameState.exploration_blocked():
		return
	_cooldown = 0.25
	var t := str(_active_action.get("type", ""))
	match t:
		"exit_west":
			_sfx.play_ui_confirm()
			GameState.auto_save("离开沉桥下层", true)
			SceneTransition.change_scene("res://scenes/world/act2_frostlake_village.tscn", "返回霜冻之湖渡口")
		"beacon":
			_trigger_beacon()
		"sluice":
			_trigger_sluice()
		"vein":
			_harvest_vein(_active_action["data"] as Dictionary)
		"cavern_choice":
			_open_cavern_choice()
		"fisherman_chat":
			_sfx.play_ui_confirm()
			_field.say("老冰渔 · 「多亏你们领路！东头的返程浮梯我已经替你们拴牢了。」")
		"checkpoint":
			_open_checkpoint_menu()
		"drift_chest":
			_open_drift_chest()
		"shortcut":
			_trigger_shortcut()
		"boss_gate":
			_open_boss_prep()

func _trigger_beacon() -> void:
	var st := GameState.ensure_depths_state()
	if FrostlakeUnderbridgeBuilder._is_lantern_lit():
		_sfx.play_lake_note(0)
		_field.say("水下航灯已经点亮，水底的蓝金石道正稳定通往中岛与候船点。")
		return
	st["frost_lantern_lit"] = true
	_sfx.play_lake_note(0)
	if _builder:
		_builder.sync_state(false)
	GameState.auto_save("点亮沉桥水下航灯", true)
	_field.objective("水下旧路浮现", GameState.get_active_objective())

func _trigger_sluice() -> void:
	var st := GameState.ensure_depths_state()
	if FrostlakeUnderbridgeBuilder._is_sluice_lowered():
		_sfx.play_lake_note(1)
		_field.say("水闸已完全排空，北侧沉底冰洞保持敞开。")
		return
	st["frost_sluice_lowered"] = true
	_sfx.play_rail_signal()
	if _builder:
		_builder.sync_state(false)
	GameState.auto_save("排空沉桥冰洞水位", true)
	_field.objective("水位退去 · 冰洞现出", "北侧冰洞与双处裂谷霜晶核矿脉已经露出！")

func _harvest_vein(v: Dictionary) -> void:
	var got := GameState.harvest_frost_node(str(v.id), v.gains as Dictionary)
	if got.is_empty():
		return
	_sfx.play_anvil_forge()
	var mat := v.mat as StandardMaterial3D
	if mat:
		mat.albedo_color = Color("4f6675")
		mat.emission_energy_multiplier = 0.08
	var lbl := v.label as Label3D
	if lbl:
		lbl.text = "已采集"
		lbl.modulate = Color("9cb0be")
	_field.objective("采得霜晶 · " + str(v.name), got + "  ·  本趟不再重复刷新")

func _open_drift_chest() -> void:
	var st := GameState.ensure_depths_state()
	if bool(st.get("frost_cache_opened", false)):
		return
	st["frost_cache_opened"] = true
	_sfx.play_ui_confirm()
	var loot := GameState.add_materials({"star_iron": 1, "stardew_vial": 1})
	GameState.auto_save("沉桥漂流箱", true)
	var lbl := _drift_chest_node.get_node_or_null("Tag") as Label3D
	if lbl:
		lbl.text = "已拾取补给箱"
		lbl.modulate = Color("9aa9b6")
	_field.objective("沉桥漂流箱", loot)

func _trigger_shortcut() -> void:
	var st := GameState.ensure_depths_state()
	if not bool(st.get("frost_shortcut_open", false)):
		st["frost_shortcut_open"] = true
		_sfx.play_rail_signal()
		if _builder:
			_builder.sync_state(false)
		GameState.auto_save("开启沉桥返程浮梯", true)
		_field.objective("永久捷径开启", "以后可从渡口直达候船安全点，再次交互即可返回渡口。")
		return
	_sfx.play_ui_confirm()
	GameState.auto_save("由浮梯返回渡口", true)
	SceneTransition.change_scene("res://scenes/world/act2_frostlake_village.tscn", "沿近道返回冰湖渡口")

func _open_checkpoint_menu() -> void:
	_sfx.play_ui_confirm()
	if _hero:
		_hero.input_enabled = false
	var ward_note := "候船安全区暖灯长明。可用 2 枚【裂谷霜晶核】与 2 块【星陨铁】锻造唯一护符【霜晶御寒护符】（冰湖冰潮伤害 -35%）。"
	_checkpoint_menu.open("沉桥候船点 · 星辉石碑", true, ward_note, "rel_frost_ward")

func _open_boss_prep() -> void:
	_sfx.play_ui_confirm()
	if _hero:
		_hero.input_enabled = false
	var light_ok := bool(GameState.flags.get("causeway_lit", false))
	var ward_ok := "rel_frost_ward" in GameState.owned_equipment
	var tone := str(GameState.flags.get("lake_tone", ""))
	var tone_txt := "归巢调" if tone == "harbor" else ("回潮调" if tone == "echo" else "未调音")
	var sup := "霜晶护符：%s  ·  航灯：%s  ·  听冰台：%s" % ["已锻造" if ward_ok else "未锻造", "已点亮" if light_ok else "未点亮", tone_txt]
	_boss_prep.open({
		"title": "寒渊守望者 · 冰原渡口",
		"subtitle": "霜冻之湖 · 沉桥下层东候船亭",
		"tag": "湖面首领",
		"portrait": "res://assets/sprites/boss_frost_warden.png",
		"hint": "装备【霜晶御寒护符】可令冰潮伤害降低 35%；用露娜「贯霜长箭」或莱拉「苍雷术」碎冰可打断冰潮。",
		"support": sup,
		"enter_label": "踏上冰湖",
		"save_reason": "沉桥候船战前",
		"accent": Color("74d8ff"),
	})

func _open_cavern_choice() -> void:
	if _choice_panel != null and is_instance_valid(_choice_panel):
		_choice_panel.queue_free()
	_busy = true
	if _hero:
		_hero.input_enabled = false
	_sfx.play_lake_note(2)

	var overlay := Control.new()
	overlay.name = "IceCavernChoiceOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.draw.connect(func() -> void:
		overlay.draw_rect(Rect2(Vector2.ZERO, overlay.size), Color("040c16c6"))
	)
	GameState.register_exploration_modal(overlay)
	_ui_layer.add_child(overlay)
	_choice_panel = overlay

	var card := Control.new()
	card.size = Vector2(780.0, 470.0)
	card.draw.connect(func() -> void:
		Art.plate(card, Rect2(Vector2.ZERO, card.size), Color("0b1c2cfc"), Color("74d8ff"), 22.0)
		Art.caption(card, "沉底冰洞 · 一念抉择", Rect2(40, 26, 700, 48), 32, Art.IVORY, HORIZONTAL_ALIGNMENT_LEFT)
		Art.wash(card, Rect2(40, 86, 700, 2), Color("74d8ff"), Color("74d8ff22"))
	)
	overlay.add_child(card)

	var desc := Label.new()
	desc.position = Vector2(44, 102)
	desc.size = Vector2(692, 108)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_override("font", STORY_FACE)
	desc.add_theme_font_size_override("font_size", 20)
	desc.add_theme_color_override("font_color", Art.IVORY)
	desc.add_theme_constant_override("line_spacing", 7)
	desc.text = "冰层正发出低沉裂响，水位虽已排空，北侧旧冰架却撑不了太久。\n左前方是跌伤脚踝的渡口老冰渔，右前方冰壁里露出半截满载霜晶与星铁的旧日船棺。此刻只够优先顾全一头："
	card.add_child(desc)

	var btn_escort := Art.button(card, Rect2(44, 224, 692, 74), "护送老冰渔撤回（霜晶核×1 · 暖茶×2 · +160G · 开捷径）", 19)
	btn_escort.name = "ChooseEscort"
	btn_escort.clip_text = true
	btn_escort.pressed.connect(_resolve_cavern_choice.bind("escort"))

	var btn_treasure := Art.button(card, Rect2(44, 310, 692, 74), "抢先撬开旧船棺（霜晶核×1 · 星铁×2 · 星露×2 · +220G）", 19)
	btn_treasure.name = "ChooseTreasure"
	btn_treasure.clip_text = true
	btn_treasure.pressed.connect(_resolve_cavern_choice.bind("treasure"))

	var btn_cancel := Art.button(card, Rect2(265, 398, 250, 50), "暂缓决定", 19)
	btn_cancel.name = "CancelChoice"
	btn_cancel.pressed.connect(_resolve_cavern_choice.bind(""))

	var layout := func() -> void:
		var k := minf(1.0, minf((overlay.size.x - 48.0) / 780.0, (overlay.size.y - 44.0) / 470.0))
		card.scale = Vector2.ONE * maxf(0.1, k)
		card.position = ((overlay.size - card.size * k) * 0.5).round()
	overlay.resized.connect(layout)
	layout.call()
	btn_escort.grab_focus()

func _resolve_cavern_choice(kind: String) -> void:
	if _choice_panel != null and is_instance_valid(_choice_panel):
		_choice_panel.hide()
		_choice_panel.queue_free()
		_choice_panel = null
	_busy = false
	if _hero:
		_hero.input_enabled = true
	if kind.is_empty():
		return

	var st := GameState.ensure_depths_state()
	if str(st.get("frost_choice", "")) != "":
		return
	st["frost_choice"] = kind

	if kind == "escort":
		st["frost_shortcut_open"] = true
		var loot := GameState.add_materials({"frost_core": 1, "starlight_tea": 2})
		GameState.gold += 160
		_fisherman_node.position = Vector3(9.6, 0.45, -1.6)
		var flbl := _fisherman_node.get_node_or_null("Tag") as Label3D
		if flbl: flbl.text = "获救的冰渔"
		var clbl := _sunken_cache_node.get_node_or_null("Tag") as Label3D
		if clbl:
			clbl.text = "旧船棺（已被冰封掩埋）"
			clbl.modulate = Color("9aa9b6")
		if _builder:
			_builder.sync_state(false)
		_sfx.play_lake_note(0)
		GameState.auto_save("护送受困冰渔", true)
		_field.objective("已护送老冰渔返岸", loot + " · +160 星币 · 返程浮梯捷径已开启（写入旅团手记）")
	else:
		var loot := GameState.add_materials({"frost_core": 1, "star_iron": 2, "stardew_vial": 2})
		GameState.gold += 220
		_fisherman_node.hide()
		var clbl := _sunken_cache_node.get_node_or_null("Tag") as Label3D
		if clbl:
			clbl.text = "已开启旧船棺"
			clbl.modulate = Color("9aa9b6")
		_sfx.play_anvil_forge()
		GameState.auto_save("取得冰洞旧船棺", true)
		_field.objective("取得冰封旧船棺", loot + " · +220 星币（老渡夫随后循航灯接回了冰渔）")
