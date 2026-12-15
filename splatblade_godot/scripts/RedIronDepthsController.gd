extends Node3D
class_name RedIronDepthsController

## Main interactive controller for Red Iron Shaft #3 (三号井).
## Manages:
## - Entry audio/visual cues (copper pipe tap + pump water ripple + Tom's rail notches)
## - Upper North Catwalk patrol avoidance & pushable ore cart distraction
## - West Vent Gallery (Tom's crooked lantern, ore vein, shortcut ladder, Vent Swarm gate)
## - Lower Flooded Pump Room (drain valve + animated water drop + ore vein + one-time tool chest)
## - Twin-Cage Lookout (drawbridge wheel + Twin-Cage rescue pre-battle card)
## - Shift Office Sanctuary (interactive checkpoint, workbench, Kain Furnace Gate)
## - Molten Caldera (lava tide cycle, safe stone ridge, low-tide ore vein, Colossus Sanctuary & gate)

const Field := preload("res://scripts/FieldHud.gd")
const CheckpointNode := preload("res://scripts/AstralCheckpointNode.gd")
const PrepCard := preload("res://scripts/BossPrepOverlay.gd")
const CpMenu := preload("res://scripts/CheckpointMenuOverlay.gd")
const FONT_UI := preload("res://assets/fonts/pixel_ui.tres")

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var builder_path: NodePath

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _builder: RedIronDepthsBuilder
var _sfx: SfxManager

var _ui_layer: CanvasLayer
var _field := Field.new()
var _prep_card: PrepCard
var _cp_menu: CpMenu

var _pending_battle_kind := ""
var _nearest_poi := ""
var _current_zone := ""
var _safe_zone_recorded := false
var _interact_cooldown := 0.0
var _patrol_phase := 0.0
var _patrol_alert_cd := 0.0
var _lava_cycle := 0.0
var _lava_high := false
var _lava_warn := false
var _lava_burn_cd := 0.0
var _poi_labels: Dictionary = {}
var _vein_beacons: Dictionary = {}

func _ready() -> void:
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_builder = get_node_or_null(builder_path) as RedIronDepthsBuilder

	_sfx = SfxManager.new()
	add_child(_sfx)

	GameState.current_scene = "res://scenes/world/act1_red_iron_depths.tscn"
	var st := GameState.ensure_depths_state()
	var first_entry := not bool(st.get("visited", false))
	st["visited"] = true

	# Place hero at requested entry point (or saved landing if resumed from save)
	if _hero != null:
		var ep: String = GameState.depths_entry_point
		var spawn: Vector3 = RedIronDepthsBuilder.ENTRY_POSITIONS.get(ep, RedIronDepthsBuilder.ENTRY_POSITIONS["lift"]) as Vector3
		if not RedIronDepthsBuilder.is_walkable(spawn):
			spawn = RedIronDepthsBuilder.ENTRY_POSITIONS["lift"]
		_hero.travel_to_landmark(spawn)
		_hero.input_enabled = true

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)

	_build_checkpoints_and_markers()
	_build_ui()
	if _builder != null:
		_builder.sync_visual_state(true)
	BgmManager.play_track("mine")

	if first_entry and GameState.depths_entry_point == "lift":
		call_deferred("_play_entry_cues")
	else:
		call_deferred("_announce_arrival_zone")

func _build_checkpoints_and_markers() -> void:
	# Install two passive_trigger=false Astral Checkpoints in Shift Office & Colossus Vestibule
	for entry in [
		["shift_checkpoint", "✦ 交班所 · 星辉石碑", RedIronDepthsBuilder.POI["shift_checkpoint"]],
		["colossus_checkpoint", "✦ 深窟 · 星辉石碑", RedIronDepthsBuilder.POI["colossus_checkpoint"]],
	]:
		var cp := CheckpointNode.new()
		cp.passive_trigger = false
		cp.setup(_hero, str(entry[1]), entry[2] as Vector3)
		add_child(cp)
		if cp._label != null:
			cp._label.text = str(entry[1])

	var label_defs := {
		"lift": ["升降机 · 返回红铁镇", Color("ffd98b")],
		"mine_cart": ["矿车（可推动引开巡逻）", Color("ffcf7a")],
		"tom_mark": ["歪灯刻痕", Color("ffe098")],
		"vent_vein": ["星陨铁矿脉", Color("ffd470")],
		"vent_ladder": ["通风井爬梯", Color("8cebd8")],
		"vent_nest": ["通风井口 · 矿虫巢", Color("7fe4d4")],
		"pump_valve": ["主回水阀", Color("7ae8dc")],
		"pump_vein": ["水下星陨铁矿脉", Color("85e8ff")],
		"tool_chest": ["旧工具间补给箱", Color("ffd97d")],
		"bridge_wheel": ["放桥手轮", Color("ffd274")],
		"cage_gate": ["双笼观察口", Color("ff9e68")],
		"shift_bench": ["整备锻造桌", Color("e4ca90")],
		"furnace_gate": ["熔炉核心闸门 · 凯恩", Color("ff7854")],
		"caldera_vein": ["低潮矿床 · 星陨铁", Color("ffae62")],
		"colossus_gate": ["熔核深窟 · 星蚀熔岩巨像", Color("ff7854")],
	}
	for id: String in label_defs.keys():
		var pos: Vector3 = RedIronDepthsBuilder.POI[id]
		var lbl := Label3D.new()
		lbl.text = str(label_defs[id][0])
		lbl.font = FONT_UI
		lbl.font_size = 24
		lbl.outline_size = 7
		lbl.outline_modulate = Color(0.03, 0.04, 0.08, 0.96)
		lbl.modulate = label_defs[id][1]
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.render_priority = 4
		lbl.position = pos + Vector3(0.0, 2.05, 0.0)
		lbl.visible = false
		add_child(lbl)
		_poi_labels[id] = lbl

	# Delegate ore crystal visibility directly to builder's ore_vein_nodes
	_refresh_vein_beacons()

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 16
	add_child(_ui_layer)

	_ui_layer.add_child(_field)
	_field.prompt.pressed.connect(_trigger_interact)

	_prep_card = PrepCard.new()
	_ui_layer.add_child(_prep_card)
	_prep_card.battle_confirmed.connect(_on_battle_confirmed)
	_prep_card.prep_requested.connect(_on_prep_requested)
	_prep_card.closed.connect(_on_overlay_closed)

	_cp_menu = CpMenu.new()
	_ui_layer.add_child(_cp_menu)
	_cp_menu.open_party_requested.connect(_on_prep_requested)
	_cp_menu.closed.connect(_on_overlay_closed)

func _play_entry_cues() -> void:
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return
	_sfx.play_rail_signal()
	var saw_blueprint := bool(GameState.flags.get("lamp_workshop", false)) or not str(GameState.flags.get("tenth_lamp", "")).is_empty()
	var clue := "米娅压低星灯，照出铁轨上两道刻槽——「是工坊图纸里托姆留下的记号！北上栈桥或南下泵房都能绕过断桥。」" if saw_blueprint else "左手铜管轻响一声，右下水面荡开两圈波纹。断桥对岸亮着双笼，可沿北侧木栈桥或南侧积水泵房绕行。"
	_field.objective("红铁三号井 · 老岔口", clue)

func _announce_arrival_zone() -> void:
	if GameState.depths_entry_point == "shift_office":
		_field.objective("红铁交班所 · 安全区", "暖灯光亮起。可先在石碑休整存档、整备配装，再推开东侧熔炉闸门或西行熔核深窟。")
	elif GameState.depths_entry_point == "colossus_door":
		_field.objective("熔核深窟 · 前室安全点", "先在石碑整备与存档，准备好再推门挑战星蚀熔岩巨像。")
	elif GameState.depths_entry_point == "vent_shortcut":
		_field.objective("三号井 · 通风井近道", "顺着风道即可前往矿虫巢或沿线采集星陨铁。")
	else:
		_field.district("红铁三号井 · 老岔口")

func _refresh_vein_beacons() -> void:
	if _builder != null:
		for vid: String in _builder.ore_vein_nodes.keys():
			var cnode := _builder.ore_vein_nodes[vid] as Node3D
			if cnode != null:
				cnode.visible = not GameState.has_harvested_depths_node(vid)

func _process(delta: float) -> void:
	if _interact_cooldown > 0.0:
		_interact_cooldown = maxf(0.0, _interact_cooldown - delta)
	if _patrol_alert_cd > 0.0:
		_patrol_alert_cd = maxf(0.0, _patrol_alert_cd - delta)
	if _lava_burn_cd > 0.0:
		_lava_burn_cd = maxf(0.0, _lava_burn_cd - delta)

	_update_patrol(delta)
	_update_caldera_lava(delta)
	_update_zones_and_pois()

func _update_patrol(delta: float) -> void:
	if _builder == null or _builder.patrol_node == null:
		return
	var st := GameState.ensure_depths_state()
	var diverted := bool(st.get("patrol_diverted", false))
	var guard := _builder.patrol_node
	if diverted:
		guard.position.x = lerpf(guard.position.x, 9.2, 1.0 - exp(-4.5 * delta))
		if _builder.patrol_beam != null:
			_builder.patrol_beam.visible = false
		return
	_patrol_phase += delta * 0.72
	guard.position.x = 4.5 + sin(_patrol_phase) * 3.0
	if _builder.patrol_beam != null:
		_builder.patrol_beam.visible = true
	if _hero != null and not GameState.exploration_blocked() and _patrol_alert_cd <= 0.0:
		var hp := _hero.global_position
		# Player hiding in North alcove (z < -7.25) is completely hidden from patrol
		if hp.y > 1.3 and hp.z > -7.25 and hp.z < -4.9 and hp.distance_to(guard.position) < 1.45:
			_patrol_alert_cd = 2.4
			_sfx.play_mine_hit(false)
			_field.say("被北栈桥巡逻发现！退回木箱掩体避让，或推矿车引开他。")
			var retreat_x := clampf(hp.x + (2.0 if hp.x >= guard.position.x else -2.0), -3.5, 11.4)
			_hero.travel_to_landmark(Vector3(retreat_x, 1.65, -6.2))

func _update_caldera_lava(delta: float) -> void:
	if _builder == null or _builder.caldera_lava == null:
		return
	_lava_cycle = fmod(_lava_cycle + delta, 7.0)
	_lava_warn = _lava_cycle >= 3.6 and _lava_cycle < 5.2
	_lava_high = _lava_cycle >= 5.2
	var target_y := -0.36
	if _lava_warn:
		target_y = -0.14 + sin(_lava_cycle * 14.0) * 0.03
	elif _lava_high:
		target_y = 0.08
	_builder.caldera_lava.position.y = lerpf(_builder.caldera_lava.position.y, target_y, 1.0 - exp(-8.0 * delta))
	if _builder.caldera_warn_mat != null:
		_builder.caldera_warn_mat.emission_energy_multiplier = 4.2 if _lava_high else (3.4 if _lava_warn else 1.8)
	if _hero != null and not GameState.exploration_blocked() and _lava_high and _lava_burn_cd <= 0.0:
		var hp := _hero.global_position
		if not RedIronDepthsBuilder.is_in_safe_zone(hp) and RedIronDepthsBuilder.is_in_caldera_bed(hp):
			_lava_burn_cd = 1.6
			_sfx.play_mine_hit(false)
			var warded := GameState.has_hero_relic("ash", "rel_molten_ward") or GameState.has_hero_relic("baldo", "rel_molten_ward")
			if warded:
				_field.say("熔核抗蚀护符挡下了涨潮热浪！退回北侧高石脊。")
			else:
				var ash: Dictionary = GameState.party["ash"]
				ash["cur_hp"] = maxi(1, int(ash.get("cur_hp", GameState.get_hero_max_hp("ash"))) - 6)
				_field.say("岩浆涨潮！受到轻度灼伤（-6 HP），已退回安全石脊。")
			_hero.travel_to_landmark(Vector3(clampf(hp.x, -2.2, 7.2), 0.48, 13.0))

func _update_zones_and_pois() -> void:
	if _hero == null:
		return
	var p := _hero.global_position
	var zone := _classify_zone(p)
	if zone != _current_zone:
		_current_zone = zone
		_field.district(zone)
		if RedIronDepthsBuilder.is_in_safe_zone(p) and not _safe_zone_recorded:
			_safe_zone_recorded = true
			GameState.auto_save("抵达安全区", true)

	# Update floating labels visibility & find closest active POI
	var best_id := ""
	var best_dist := 2.45
	for id: String in RedIronDepthsBuilder.POI.keys():
		if not _is_poi_active(id):
			if _poi_labels.has(id):
				(_poi_labels[id] as Node3D).visible = false
			continue
		var pos: Vector3 = RedIronDepthsBuilder.POI[id]
		var d := p.distance_to(pos)
		if _poi_labels.has(id):
			var lbl := _poi_labels[id] as Label3D
			lbl.visible = d < 6.2 and not GameState.exploration_blocked()
		if d < best_dist:
			best_dist = d
			best_id = id

	_nearest_poi = best_id
	if GameState.exploration_blocked() or _nearest_poi.is_empty():
		_field.prompt.hide()
	else:
		_field.offer(_prompt_for(_nearest_poi))

func _classify_zone(p: Vector3) -> String:
	if RedIronDepthsBuilder.is_in_safe_zone(p):
		return "红铁交班所 · 安全区" if p.x > 0.0 else "熔核深窟 · 前室安全点"
	if p.z >= 11.2:
		return "熔核深窟 · 岩浆矿床"
	if p.z <= -7.2:
		return "三号井 · 西侧通风井"
	if p.z <= -4.4:
		return "三号井 · 上层北笼栈桥"
	if p.z >= 4.4:
		return "三号井 · 下层积水泵房"
	if p.x <= 1.2:
		return "三号井 · 双笼观察台"
	return "三号井 · 升降机与老岔口"

func _is_poi_active(id: String) -> bool:
	var st := GameState.ensure_depths_state()
	match id:
		"copper_pipe", "rail_notches":
			return not RedIronDepthsBuilder.is_bridge_lowered()
		"mine_cart":
			return not bool(st.get("patrol_diverted", false))
		"vent_ladder":
			return not RedIronDepthsBuilder.is_vent_ladder_dropped()
		"pump_valve":
			return not RedIronDepthsBuilder.is_pump_drained()
		"pump_vein", "tool_chest":
			return RedIronDepthsBuilder.is_pump_drained()
		"bridge_wheel":
			return not RedIronDepthsBuilder.is_bridge_lowered()
		"shift_checkpoint", "shift_bench", "furnace_gate", "caldera_vein", "colossus_checkpoint", "colossus_gate":
			return RedIronDepthsBuilder.is_shift_office_open()
	return true

func _prompt_for(id: String) -> String:
	var st := GameState.ensure_depths_state()
	match id:
		"lift": return "乘升降机返回红铁镇"
		"copper_pipe": return "听铜管回声"
		"rail_notches": return "查看铁轨刻槽"
		"mine_cart": return "推动矿车引开巡逻"
		"tom_mark": return "查看墙上歪灯刻痕"
		"vent_vein": return "本趟已采尽（星陨铁）" if GameState.has_harvested_depths_node("vent_vein") else "开采星陨铁矿脉"
		"vent_ladder": return "放下通风井快捷爬梯"
		"vent_nest": return "查看通风井矿虫巢"
		"pump_valve": return "开启主回水阀排水"
		"pump_vein": return "本趟已采尽（星陨铁）" if GameState.has_harvested_depths_node("pump_vein") else "开采水下星陨铁矿脉"
		"tool_chest": return "旧工具间补给箱（已开启）" if bool(st.get("tool_chest_opened", false)) else "打开旧工具间补给箱"
		"bridge_wheel": return "转动手轮放下断桥"
		"cage_gate": return "查看双笼观察口" if bool(GameState.flags.get("mine_cleared", false)) else "侦查双笼 · 发起救援"
		"shift_checkpoint": return "星辉石碑 · 休整与存档"
		"shift_bench": return "整备装备与强化"
		"furnace_gate": return "熔炉核心闸门 · 凯恩"
		"caldera_vein": return "本趟已采尽（低潮矿脉）" if GameState.has_harvested_depths_node("caldera_vein") else ("岩浆涨潮中，等待退潮" if _lava_high else "趁低潮开采星陨铁")
		"colossus_checkpoint": return "深窟石碑 · 休整与存档"
		"colossus_gate": return "熔核深窟 · 星蚀熔岩巨像"
	return "交互"

func _unhandled_input(event: InputEvent) -> void:
	if GameState.exploration_blocked() or _hero == null or not _hero.input_enabled:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
			if not _nearest_poi.is_empty():
				get_viewport().set_input_as_handled()
				_trigger_interact()

func _trigger_interact() -> void:
	if _interact_cooldown > 0.0 or GameState.exploration_blocked() or _nearest_poi.is_empty():
		return
	_interact_cooldown = 0.25
	var id := _nearest_poi
	var st := GameState.ensure_depths_state()

	match id:
		"lift":
			_sfx.play_ui_confirm()
			GameState.town_return_pos = RedIronTownBuilder.LIFT_LANDING
			SceneTransition.change_scene("res://scenes/world/act1_red_iron_town.tscn", "升降机上行 · 返回红铁镇")
		"copper_pipe":
			_sfx.play_rail_signal()
			_field.say("铜管里传来一下沉稳敲击——上方北笼栈桥和西侧通风井还在通气。")
		"rail_notches":
			_sfx.play_ui_move()
			_field.say("两道斜刻槽指着南北两条岔路：北上旧栈桥可绕行，南下泵房需先找翠绿管线的回水阀。")
		"mine_cart":
			st["patrol_diverted"] = true
			_sfx.play_mine_hit(true)
			if _camera_rig:
				_camera_rig.shake(0.08, 0.22)
			if _builder:
				_builder.sync_visual_state(false)
			GameState.auto_save("推车引开巡逻", true)
			_field.objective("矿车滑撞声引开了巡逻", "王庭斧兵正赶往东侧排查，北栈桥前路已畅通！")
		"tom_mark":
			_sfx.play_ui_confirm()
			if not bool(st.get("tom_mark_seen", false)):
				st["tom_mark_seen"] = true
				var lvs := GameState.grant_battle_rewards(45, 40, false)
				GameState.auto_save("托姆的歪灯记号", true)
				_field.reward("发现托姆的歪灯刻痕", 40, 45, lvs)
			else:
				_field.say("石壁上刻着一盏歪歪扭扭的小灯，灯尖正指着通风井的爬梯方向。")
		"vent_vein":
			_try_harvest("vent_vein", {"star_iron": 2}, "通风井星陨铁矿脉")
		"pump_vein":
			_try_harvest("pump_vein", {"star_iron": 2}, "水下星陨铁矿脉")
		"caldera_vein":
			if _lava_high:
				_sfx.play_ui_move()
				_field.say("岩浆正处高潮，请等低潮再采矿！")
			else:
				_try_harvest("caldera_vein", {"star_iron": 2}, "熔核深窟低潮矿脉")
		"vent_ladder":
			st["vent_ladder_dropped"] = true
			_sfx.play_mine_release(true, false)
			if _builder:
				_builder.sync_visual_state(true)
			GameState.auto_save("放下通风井爬梯", true)
			_field.objective("快捷爬梯已放下", "北栈桥东侧直通升降机平台，公会委托也可直达通风井近道！")
		"pump_valve":
			st["pump_drained"] = true
			_sfx.play_mine_release(true, true)
			if _camera_rig:
				_camera_rig.shake(0.11, 0.35)
			if _builder:
				_builder.sync_visual_state(false)
			GameState.auto_save("泵房排水", true)
			_field.objective("积水泵房水位下降！", "水下旧铁轨、星陨铁矿脉与旧工具间已露出，南侧通往双笼的道路贯通！")
		"tool_chest":
			if bool(st.get("tool_chest_opened", false)):
				_field.say("旧工具间补给箱已经被收空了。")
			else:
				st["tool_chest_opened"] = true
				GameState.set_item_count("stardew_vial", GameState.get_item_count("stardew_vial") + 1)
				var lvs := GameState.grant_battle_rewards(60, 120, false)
				GameState.auto_save("旧工具间补给箱", true)
				_sfx.play_victory()
				_field.reward("旧工具间补给箱 · 附星露回复瓶 ×1", 120, 60, lvs)
		"bridge_wheel":
			st["bridge_lowered"] = true
			_sfx.play_mine_release(true, true)
			if _camera_rig:
				_camera_rig.shake(0.10, 0.30)
			if _builder:
				_builder.sync_visual_state(false)
			GameState.auto_save("放下三号井断桥", true)
			_field.objective("中层断桥已放下！", "升降机老岔口与双笼观察台已永久连通。")
		"shift_checkpoint":
			_open_checkpoint_menu("红铁交班所 · 星辉石碑", true)
		"colossus_checkpoint":
			_open_checkpoint_menu("熔核深窟 · 星辉石碑", false)
		"shift_bench":
			_sfx.play_ui_confirm()
			PartyMenuOverlay.open_tab("equip")
		"cage_gate":
			if bool(GameState.flags.get("mine_cleared", false)):
				_sfx.play_ui_move()
				_field.say("双笼的矿工已平安回镇。老岔口南侧的红铁交班所大门已经敞开。")
			else:
				_open_boss_prep("cage_rescue")
		"vent_nest":
			_open_boss_prep("vent_swarm")
		"furnace_gate":
			_open_boss_prep("furnace_kain")
		"colossus_gate":
			_open_boss_prep("colossus")

func _try_harvest(node_id: String, gains: Dictionary, title: String) -> void:
	if GameState.has_harvested_depths_node(node_id):
		_sfx.play_ui_move()
		_field.say("这处矿脉在本趟行程中已采尽（回镇新出发才会刷新矿点）。")
		return
	var got := GameState.harvest_depths_node(node_id, gains)
	if not got.is_empty():
		_sfx.play_ui_confirm()
		_refresh_vein_beacons()
		_field.objective(title, "获得 " + got + "（可用于装备页抵扣强化星币）")

func _open_checkpoint_menu(cp_name: String, allow_craft: bool) -> void:
	_sfx.play_ui_confirm()
	if _hero:
		_hero.input_enabled = false
	_cp_menu.open(cp_name, allow_craft)

func _open_boss_prep(kind: String) -> void:
	_sfx.play_ui_confirm()
	_pending_battle_kind = kind
	if _hero:
		_hero.input_enabled = false
	match kind:
		"cage_rescue":
			var routes_note := "已勘察路径："
			var r_parts: Array[String] = []
			if RedIronDepthsBuilder.is_bridge_lowered(): r_parts.append("断桥已放")
			if RedIronDepthsBuilder.is_pump_drained(): r_parts.append("南泵房已贯通")
			if bool(GameState.ensure_depths_state().get("patrol_diverted", false)): r_parts.append("北栈桥巡逻已引开")
			if r_parts.is_empty(): r_parts.append("北侧观察台入场")
			_prep_card.open({
				"title": "下层矿道 · 双笼救援",
				"subtitle": "监矿官与王庭守备队",
				"tag": "主线救援",
				"portrait": "res://assets/sprites/enemy_mine_captain.png",
				"hint": "踩亮南北两座金色压力板可提前升起吊笼；每提前救出一笼，后续凯恩熔炉战可多调用 1 次矿工回流阀支援。",
				"support": routes_note + " · ".join(r_parts) + "（胜利后巴尔多加入旅团）",
				"enter_label": "发起救援",
				"save_reason": "双笼救援战前",
				"accent": Color("f0a958"),
			})
		"vent_swarm":
			_prep_card.open({
				"title": "通风井口 · 矿虫巢清剿",
				"subtitle": "公会可重复材料委托",
				"tag": "清剿委托",
				"portrait": "res://assets/portraits/portrait_mine_beetle.png",
				"hint": "利用高低台增加射程，将重甲矿虫与石灵击落至下层可造成额外坠落伤害。",
				"support": "委托报酬：星币 260 · 经验 210 · 星陨铁 ×2（战败可退回通风井门前）",
				"enter_label": "进入清剿",
				"save_reason": "通风井清剿战前",
				"accent": Color("6ce0c6"),
			})
		"furnace_kain":
			var crews := clampi(int(GameState.flags.get("mine_early_crews", 0)), 0, 2)
			var sup := ("可用矿工回流阀支援：%d 次（冷却炉栅 / 切断凯恩虹吸）" % crews) if crews > 0 else "当前矿工回流阀支援：0 次（可正面靠击退破印通关）"
			_prep_card.open({
				"title": "猎星队长 · 凯恩",
				"subtitle": "红铁熔炉核心 · 第一幕首领",
				"tag": "首领战",
				"portrait": "res://assets/portraits/portrait_kain.png",
				"hint": "红色十字刻印将在凯恩下次行动引爆。及时撤出红格，或用艾什「碎星斩」/ 巴尔多「裂地重锤」击退凯恩直接破印！",
				"support": sup,
				"enter_label": "推门迎战",
				"save_reason": "凯恩首领战前",
				"accent": Color("ff7648"),
			})
		"colossus":
			_prep_card.open({
				"title": "星蚀熔岩巨像",
				"subtitle": "熔核深窟 · 精英材料首领",
				"tag": "精英悬赏",
				"portrait": "res://assets/portraits/portrait_lava_colossus.png",
				"hint": "巨像厚重但移动迟缓。抢占高台远程消耗，利用击退制造地形落差；击败可带回星蚀熔核，于交班所锻造抗蚀护符。",
				"support": "本次报酬：星币 500 · 经验 360 · 星蚀熔核 ×1 · 星陨铁 ×3",
				"enter_label": "挑战巨像",
				"save_reason": "熔岩巨像战前",
				"accent": Color("ff924c"),
			})

func _on_prep_requested() -> void:
	if _hero:
		_hero.input_enabled = true
	PartyMenuOverlay.open_tab("equip")

func _on_overlay_closed() -> void:
	if _hero:
		_hero.input_enabled = true

func _on_battle_confirmed() -> void:
	match _pending_battle_kind:
		"cage_rescue":
			GameState.pending_act1_battle = "act1_mine_rescue"
			GameState.set_battle_return("res://scenes/world/act1_red_iron_depths.tscn", "cage_lookout")
			SceneTransition.change_scene("res://scenes/world/act1_red_iron_mine.tscn", "双笼救援 · 开战")
		"vent_swarm":
			GameState.pending_act1_battle = "act1_vent_swarm"
			GameState.set_battle_return("res://scenes/world/act1_red_iron_depths.tscn", "vent_shortcut")
			SceneTransition.change_scene("res://scenes/world/act1_red_iron_mine.tscn", "通风井口 · 清剿")
		"furnace_kain":
			GameState.set_battle_return("res://scenes/world/act1_red_iron_depths.tscn", "shift_office")
			SceneTransition.change_scene("res://scenes/world/act1_furnace_boss.tscn", "红铁熔炉 · 核心")
		"colossus":
			GameState.pending_act1_battle = "act1_colossus_bounty"
			GameState.set_battle_return("res://scenes/world/act1_red_iron_depths.tscn", "colossus_door")
			SceneTransition.change_scene("res://scenes/world/act1_red_iron_mine.tscn", "熔核深窟 · 星蚀熔岩巨像")
