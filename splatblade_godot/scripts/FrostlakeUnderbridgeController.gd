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

const Passage := preload("res://scripts/IcePassage.gd")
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
var _tags: Array[Label3D] = []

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
	_sync_cave()
	_spawn_sanctuary_props()
	_build_ui()
	_place_hero_at_entry()

	if _builder != null:
		_builder.sync_state(true)
	if _hero != null:
		_hero.input_enabled = true

	if not MobileTouchOverlay.mobile_active:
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
		_builder.fit_ore(root,harvested)
		var lbl := _make_world_tag("已采集" if harvested else "裂谷霜晶核", Color("9cb0be") if harvested else Color("a8f4ff"), 1.25)
		root.add_child(lbl)
		_veins.append({
			"id": str(d.id),
			"name": str(d.name),
			"pos": d.pos,
			"gains": d.gains,
			"root": root,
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
	_builder.fit_coffer(_sunken_cache_node,false,choice=="treasure")
	var clbl := _make_world_tag("冰封旧船棺" if choice == "" else ("已开启旧船棺" if choice == "treasure" else "旧船棺已冰封"), Color("ffe098") if choice == "" else Color("9aa9b6"), 1.15)
	clbl.name = "Tag"
	_sunken_cache_node.add_child(clbl)

func _sync_cave() -> void:
	var dry := FrostlakeUnderbridgeBuilder._is_sluice_lowered()
	for vein: Dictionary in _veins:vein.root.visible = dry
	_fisherman_node.visible = dry and Passage.choice()!="treasure"
	_sunken_cache_node.visible = dry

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
	_builder.fit_coffer(_drift_chest_node,true,opened)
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
	lbl.font_size = 28
	lbl.outline_size = 7
	lbl.pixel_size = 0.0095
	lbl.modulate = color
	lbl.no_depth_test = true
	if ResourceLoader.exists("res://assets/fonts/pixel_ui.tres"):
		lbl.font = load("res://assets/fonts/pixel_ui.tres") as Font
	_tags.append(lbl)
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
	_boss_prep.closed.connect(func() -> void:
		if _hero: _hero.input_enabled = true
	)

func _process(delta: float) -> void:
	if _hero:
		for tag: Label3D in _tags:
			var offset := tag.global_position-_hero.global_position
			var distance := Vector2(offset.x,offset.z).length()
			# Up close the touch prompt takes over. A looted chest can only
			# obscure the following party, the raised lid already says "empty".
			var spent := tag.get_parent()==_drift_chest_node and bool(GameState.depths_state.get("frost_cache_opened",false))
			tag.visible = not spent and distance<5.5 and distance>1.48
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
		if not v.root.visible or GameState.has_harvested_frost_node(str(v.id)):
			continue
		d = pos.distance_to(v.pos)
		if d < best:
			best = d
			_active_action = {"type": "vein", "data": v}
			prompt_txt = "采集   ·   " + str(v.name)

	# 5. Ice Cavern Fisherman / Sunken Boat Cache
	var choice := str(st.get("frost_choice", ""))
	if choice == "" and _fisherman_node.visible:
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

	var bearing := Passage.mark_interaction(pos,best)
	if not bearing.is_empty():
		_active_action = {"type":bearing}
		prompt_txt = "对照旧航图 · 寻找冰脊" if bearing=="chart" else "拓下旧钟上的冰纹"

	# 6. Sanctuary Checkpoint
	d = pos.distance_to(POS_SANCTUARY_CP)
	if d < best:
		best = d
		_active_action = {"type": "checkpoint"}
		prompt_txt = "候船石碑   ·   回复 / 存档 / 锻造"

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
		"chart":
			GameState.depths_state.frost_ridge_open = true
			_builder.sync_state(false)
			GameState.auto_save("旧航图 · 发现冰脊",true)
			_field.objective("冰脊在脚下显形","沿青灯向东走，旧钟上的刻痕和航图一样。")
		"rubbing":
			if Passage.read_chart():return
			GameState.depths_state.frost_rubbing = true
			GameState.auto_save("白羽的旧钟拓片",true)
			_field.objective("白羽叼来了纸片",Passage.CHART)
		"fisherman_chat":
			_sfx.play_ui_confirm()
			_field.say("老冰渔 ·「潮水第二回沿右边数第二列。快，把孩子们往西领！」")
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
	_field.objective("水下旧路浮现 · 穿云矢强化", GameState.get_active_objective())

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
	_busy = true
	_hero.input_enabled = false
	_field.prompt.hide()
	if _camera_rig:_camera_rig.focus_dialogue(Vector3(0.1,0.,-5.6),-7.,28.,12.6,35.)
	await get_tree().create_timer(.83).timeout
	_sync_cave()
	await get_tree().create_timer(.77).timeout
	if _camera_rig:_camera_rig.clear_action_focus()
	_hero.input_enabled = true
	_busy = false
	_field.objective("冰洞现出 · 霜缚箭强化", "北侧有两处矿脉。旧船边有人在敲冰！")

func _harvest_vein(v: Dictionary) -> void:
	var got := GameState.harvest_frost_node(str(v.id), v.gains as Dictionary)
	if got.is_empty():
		return
	_sfx.play_anvil_forge()
	v.root.get_node("Crystals").hide()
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
	_builder.open_coffer(_drift_chest_node)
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
	GameState.queue_pier_arrival()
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
	var sup := "霜晶护符：%s  ·  村口航灯：%s  ·  听冰台：%s" % ["已锻造" if ward_ok else "未锻造", "已点亮" if light_ok else "未点亮", tone_txt]
	var aid := Passage.support()
	if not aid.is_empty():sup += "\n"+aid
	_boss_prep.open({
		"ranger": true,
		"title": "寒渊守望者 · 冰原渡口",
		"subtitle": "霜冻之湖 · 沉桥下层东候船亭",
		"tag": "湖面首领",
		"portrait": "res://assets/sprites/boss_frost_warden.png",
		"hint": "霜晶护符可减免 35% 冰潮伤害。用露娜或莱拉的碎冰攻击击中蓝冰上的守望者，可打断本轮冰潮。",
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
	card.size = Vector2(1056,534)
	card.draw.connect(func() -> void:
		Art.plate(card,Rect2(Vector2.ZERO,card.size),Color("0a1b2bfc"),Color("8ad5e8"),24.)
		Art.caption(card,"冰洞  /  最后一趟缆船",Rect2(38,22,844,54),35,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(card,"白羽衔着两根缆绳。冰面要裂了，只来得及拖走一边。",Rect2(40,78,977,52),26,Art.MUTED,HORIZONTAL_ALIGNMENT_LEFT)
		Art.wash(card,Rect2(38,135,980,2),Color("77bdcb"),Color("458bad22"))
	)
	overlay.add_child(card)
	for i in 2:
		var rescue := i==0
		var button := Art.button(card,Rect2(38+502*i,158,478,238),"")
		button.name = "ChooseEscort" if rescue else "ChooseTreasure"
		button.pressed.connect(_resolve_cavern_choice.bind("escort" if rescue else "treasure"))
		button.draw.connect(_draw_choice.bind(button,rescue))
	var cancel := Art.button(card,Rect2(371,419,314,87),"再看看",27)
	cancel.name = "CancelChoice"
	cancel.pressed.connect(_resolve_cavern_choice.bind(""))
	var layout := func() -> void:
		var safe := Rect2(Vector2.ZERO,overlay.size)
		if MobileTouchOverlay.mobile_active:
			safe.position.x += MobileTouchOverlay._pad_left
			safe.size -= Vector2(MobileTouchOverlay._pad_left+MobileTouchOverlay._pad_right,MobileTouchOverlay._pad_bottom)
		var k := clampf(minf((safe.size.x-28.)/card.size.x,(safe.size.y-24.)/card.size.y),.1,1.15)
		card.scale = Vector2.ONE*k
		card.position = (safe.position+(safe.size-card.size*k)*.5).round()
	overlay.resized.connect(layout)
	layout.call()
	cancel.grab_focus()

func _draw_choice(button: Button, rescue: bool) -> void:
	var tint := Art.MINT if rescue else Art.GOLD
	var title := "先接老冰渔" if rescue else "打捞旧船棺"
	var next := "老人会预告冰潮，系好浮梯" if rescue else "拿旧航图，在东壁找隐藏冰脊"
	var fate := "船棺将被冰层封住" if rescue else "托林随后会循灯接回老人"
	var loot := "霜晶 ×1   暖茶 ×2   160 星币" if rescue else "霜晶 ×1  星铁 ×2  星露 ×2  220 星币"
	Art.caption(button,title,Rect2(10,17,458,55),34,tint)
	Art.caption(button,next,Rect2(10,77,458,42),26,Art.IVORY)
	Art.caption(button,fate,Rect2(10,122,458,38),23,Art.MUTED)
	Art.wash(button,Rect2(24,171,430,2),tint,Color(tint,.1))
	Art.caption(button,loot,Rect2(8,181,462,44),22,tint)


func _resolve_cavern_choice(kind: String) -> void:
	if _choice_panel != null and is_instance_valid(_choice_panel):
		_choice_panel.hide()
		_choice_panel.queue_free()
		_choice_panel = null
	_busy = false
	if _hero:
		_hero.input_enabled = true
	if kind not in ["escort","treasure"]:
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
			clbl.text = "旧船棺已冰封"
			clbl.modulate = Color("9aa9b6")
		if _builder:
			_builder.sync_state(false)
		_sfx.play_lake_note(0)
		GameState.auto_save("护送受困冰渔", true)
		_field.objective("已护送老冰渔返岸", loot + " · +160 星币 · "+Passage.FISHER)
	else:
		var loot := GameState.add_materials({"frost_core": 1, "star_iron": 2, "stardew_vial": 2})
		GameState.gold += 220
		_fisherman_node.hide()
		_builder.open_coffer(_sunken_cache_node)
		_builder.sync_state(false)
		var clbl := _sunken_cache_node.get_node_or_null("Tag") as Label3D
		if clbl:
			clbl.text = "已开启旧船棺"
			clbl.modulate = Color("9aa9b6")
		_sfx.play_anvil_forge()
		GameState.auto_save("取得冰洞旧船棺", true)
		_field.objective("找到旧航图 · +220 星币",loot+" · 沿北壁向东找铜标")
