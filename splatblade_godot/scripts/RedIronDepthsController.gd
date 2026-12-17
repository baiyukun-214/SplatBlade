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

const Train := preload("res://scripts/OreRun.gd")
const Jobs := preload("res://scripts/ShaftJobs.gd")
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
var _reply_count := 0
var _guide := preload("res://scripts/ShaftGuide.gd").new()
var _selector := preload("res://scripts/SumpSelector.gd").new()
var _nearest_poi := ""
var _candidates: Array[String] = []
var _pinned := ""
var _pinned_at := Vector3.ZERO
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
	var first_entry := not bool(st.get("fork_seen", false)) and not bool(GameState.flags.get("mine_cleared", false))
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

	add_child(_guide)
	MobileTouchOverlay._perimeter.guide_requested.connect(_show_trail)
	_build_checkpoints_and_markers()
	_build_ui()
	if _builder != null:
		_builder.sync_visual_state(true)
	BgmManager.play_track("mine")

	if first_entry and GameState.depths_entry_point == "lift":
		_hero.face_point(RedIronDepthsBuilder.POI.cage_gate)
		# Start on the gap and drift back along the rails. Movement stays unlocked.
		if _camera_rig:
			_camera_rig.start_cinematic_override(Vector3(6.0, 11.6, 13.8), Vector3(4.1, 1.0, 0.0))
			_camera_rig.end_cinematic_override(true)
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
		"lift": ["升降机", Color("ffd98b")],
		"copper_pipe": ["铜管回声", Color("ffcf7a")],
		"rail_notches": ["双刻轨枕", Color("95eee0")],
		"shift_log": ["夜班簿", Color("ffda91")],
		"breaker": ["巡照灯闸", Color("ffd879")],
		"distributor": ["分流台", Color("a1ece6")],
		"fitter": ["被困的维修工", Color("ffc16e")],
		"deep_vein": ["低位矿床", Color("6ce9f8")],
		"rail_signal": ["星铁号 · 扳道台", Color("ffdb8e")],
		"mine_cart": ["矿车 · 引开巡逻", Color("ffcf7a")],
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
	if not Jobs.current(GameState.depths_state).is_empty():
		for id: String in Jobs.LABELS:
			label_defs[id] = [Jobs.LABELS[id], Color("97fff1") if id in Jobs.SAMPLES else Color("ffd778")]
	for id: String in label_defs.keys():
		var pos: Vector3 = RedIronDepthsBuilder.POI[id]
		var lbl := Label3D.new()
		lbl.text = str(label_defs[id][0])
		lbl.font = FONT_UI
		lbl.font_size = 32
		lbl.pixel_size = 0.007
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
	_field.cycle_requested.connect(_cycle_target)

	_prep_card = PrepCard.new()
	_ui_layer.add_child(_prep_card)
	_prep_card.battle_confirmed.connect(_on_battle_confirmed)
	_prep_card.closed.connect(_on_overlay_closed)

	_cp_menu = CpMenu.new()
	_ui_layer.add_child(_cp_menu)
	_cp_menu.open_party_requested.connect(_on_prep_requested)
	_cp_menu.closed.connect(_on_overlay_closed)
	_ui_layer.add_child(_selector)
	_selector.chosen.connect(_on_channel_chosen)

func _play_entry_cues() -> void:
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return
	_sfx.play_rail_signal()
	var saw_blueprint := bool(GameState.flags.get("lamp_note_workshop", GameState.flags.get("lamp_workshop",false))) or not str(GameState.flags.get("tenth_lamp", "")).is_empty()
	GameState.ensure_depths_state()["fork_seen"] = true
	if not GameState.depths_state.pipe_answered and _reply_count == 0:
		if _builder:
			_builder.send_knocks()
		var clue := "米娅「托姆画的暗号！有人在等我们回敲。」" if saw_blueprint else "铜管敲了三下。轨钉一颗颗亮了起来。"
		_field.say(clue)


func _announce_arrival_zone() -> void:
	var st := GameState.ensure_depths_state()
	if Jobs.current(st)==Jobs.RAIL:
		_field.objective("末班车的归路",Jobs.objective(st)+"，跟着旧轨走。")
		return
	if Jobs.current(st)==Jobs.TIDE:
		_field.objective("熔河拾星 · 南侧低潮矿床","青灯取矿，红灯撤离。取一份就能交货，两份星陨铁翻倍。")
		return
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

	_escort(delta)
	_update_patrol(delta)
	_update_caldera_lava(delta)
	_update_zones_and_pois()

func _update_patrol(delta: float) -> void:
	if _builder == null or _builder.patrol_node == null:
		return
	var st := GameState.ensure_depths_state()
	var diverted := bool(st.get("patrol_diverted", false))
	var guard := _builder.patrol_node
	if st.lights_cut:
		guard.position = guard.position.lerp(Vector3(5.42,1.65,-7.82),1.0-exp(-4.5*delta))
		_builder.patrol_beam.hide()
		return
	if diverted:
		# Cross the main line behind the hopper before stepping onto the siding.
		guard.position.x = move_toward(guard.position.x,5.02,delta*5.5)
		if absf(guard.position.x-5.02)<0.18:
			guard.position.z = move_toward(guard.position.z,-4.28,delta*4.55)
		if _builder.patrol_beam != null:
			_builder.patrol_beam.visible = false
		return
	_patrol_phase += delta * 0.72
	guard.position.x = 4.5 + sin(_patrol_phase) * 3.0
	guard.position.z = -6.-0.96*(1.-smoothstep(0.74,1.83,absf(guard.position.x-6.2)))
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
			var retreat := Vector3(retreat_x, 1.65, -6.2)
			if not _hero._has_ground(retreat):
				retreat.x = 7.55 if hp.x >= 6.2 else 4.9
			_hero.travel_to_landmark(retreat)

func _update_caldera_lava(delta: float) -> void:
	if _builder == null or _builder.caldera_lava == null:
		return
	if GameState.exploration_blocked():return
	_lava_cycle = fmod(_lava_cycle + delta, 7.0)
	_lava_warn = _lava_cycle >= 3.6 and _lava_cycle < 5.2
	_lava_high = _lava_cycle >= 5.2
	_builder.signal_tide(_lava_cycle)
	var target_y := -0.36
	if _lava_warn:
		target_y = -0.14 + sin(_lava_cycle * 14.0) * 0.03
	elif _lava_high:
		target_y = 0.08
	_builder.caldera_lava.position.y = lerpf(_builder.caldera_lava.position.y, target_y, 1.0 - exp(-8.0 * delta))
	if _builder.caldera_warn_mat != null:
		_builder.caldera_warn_mat.set_shader_parameter("surge",1.0 if _lava_high else (0.55 if _lava_warn else 0.))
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

func _cycle_target() -> void:
	if _candidates.size() < 2 or GameState.exploration_blocked():
		return
	var index := (_candidates.find(_nearest_poi) + 1) % _candidates.size()
	_pinned = _candidates[index]
	_pinned_at = _hero.global_position
	_update_zones_and_pois()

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
	var best_score := INF
	_candidates.clear()
	for id: String in RedIronDepthsBuilder.POI.keys():
		if not _is_poi_active(id):
			if _poi_labels.has(id):
				(_poi_labels[id] as Node3D).visible = false
			continue
		var pos: Vector3 = RedIronDepthsBuilder.POI[id]
		var d := p.distance_to(pos)
		if _poi_labels.has(id):
			var lbl := _poi_labels[id] as Label3D
			lbl.visible = d < 5.5 and not GameState.exploration_blocked()
			if id in ["fitter", "deep_vein", "distributor"] and p.z < 7.55:
				lbl.visible = false
		if id in Jobs.LABELS:
			if d>1.56 or absf(pos.y-p.y)>0.22:continue
			if id in Jobs.SAMPLES and (not RedIronDepthsBuilder.is_in_caldera_bed(p) or _lava_high):continue
		if d > 2.45 or absf(pos.y - p.y) > 0.6:
			continue
		# Require the matching level and a continuous floor to a prop.
		if id in ["fitter", "deep_vein", "distributor", "shift_log", "breaker"]:
			if d > 1.88 or not RedIronDepthsBuilder.is_walkable(p.lerp(pos,0.5)):
				continue
		# Entering the room should offer an investigation, not an immediate exit.
		if id == "lift" and d > 1.25:
			continue
		_candidates.append(id)
		var score := d - (1.75 if id in Jobs.LABELS else 0.)
		if id == "tom_mark" and bool(GameState.ensure_depths_state().tom_mark_seen):
			score += 0.85
		if id == _nearest_poi:
			score -= 0.12
		if score < best_score:
			best_score = score
			best_id = id

	if not _pinned.is_empty():
		if _pinned in _candidates and p.distance_to(_pinned_at) < 0.75:
			best_id = _pinned
		else:
			_pinned = ""
	_field.set_candidates(_candidates.size())
	_nearest_poi = best_id
	for id: String in _poi_labels:
		var marker := _poi_labels[id] as Label3D
		if marker.visible:
			marker.visible = id == best_id or (best_id.is_empty() and id != "lift")
			var camera := get_viewport().get_camera_3d()
			if camera and marker.visible:
				var anchor := camera.unproject_position(marker.global_position)
				var head := camera.unproject_position(p + Vector3.UP*1.10)
				if absf(anchor.x-head.x) < 101. and absf(anchor.y-head.y) < 76.:
					marker.hide()
				if MobileTouchOverlay.mobile_active and (anchor.y < 143 or anchor.y > get_viewport().get_visible_rect().size.y - 132):
					marker.hide()
	if GameState.exploration_blocked() or _nearest_poi.is_empty():
		_field.prompt.hide()
	else:
		_field.offer(_prompt_for(_nearest_poi))

func _show_trail() -> void:
	if GameState.exploration_blocked() or not _hero.input_enabled: return
	var hint := route_hint()
	if not _guide.light_path(_hero,hint.id):
		_field.say("前路还没接通，先看看附近的机关。")
	elif _guide.route.size() < 4:
		_field.say("已到达 · " + _prompt_for(hint.id))
	else:
		_field.say("跟随金色轨钉 · " + hint.place)

func route_hint() -> Dictionary:
	var st := GameState.ensure_depths_state()
	var p := _hero.global_position if _hero else Vector3.ZERO
	var id := "cage_gate"
	var text := "去双笼观察台救人"
	var cleared := RedIronDepthsBuilder.is_shift_office_open()
	if not cleared:
		if p.z < -8.6 and p.x > 3.6 and not st.lights_cut and not st.patrol_diverted:
			id = "breaker"
			text = "沿检修梁向西，切断巡照灯"
		elif p.z >= 8.6 and not st.fitter_safe:
			id = "fitter" if st.shop_dry else "distributor"
			text = "金灯下有维修工" if st.shop_dry else "分流台 · 可先救人或采矿"
		elif p.z > 4.4 and not st.pump_drained:
			id = "pump_valve"
			text = "转动回水阀，露出旧轨"
		elif p.x > 0.7 and not (st.pump_drained or st.bridge_lowered or st.lights_cut or st.patrol_diverted):
			if p.z <= -1.9:
				id = "mine_cart"
				text = "推车引开巡逻，或上检修梁"
			else:
				id = "pump_valve"
				text = "救人 · 金线走栈桥，青线去泵房"
	else:
		match st.active_run_tag:
			Train.ID: id = "rail_signal"
			Jobs.RAIL,Jobs.TIDE:
				id = Jobs.goal(st)
			"act1_vent_swarm": id = "vent_nest"
			"act1_colossus_bounty": id = "colossus_gate"
			_:
				if not GameState.flags.get("act1_boss_cleared",false): id = "furnace_gate"
				elif not st.vent_ladder_dropped: id = "vent_ladder"
				elif not st.pump_drained: id = "pump_valve"
				elif not st.tool_chest_opened: id = "tool_chest"
				elif not st.fitter_safe: id = "fitter" if st.shop_dry else "distributor"
				elif not st.roster_read: id = "shift_log"
				elif not st.seam_dry: id = "distributor"
				elif not GameState.has_harvested_depths_node("caldera_vein"): id = "caldera_vein"
				else: id = "lift"
		text = GameState.get_active_objective()
		if id == "pump_valve" and Jobs.current(st).is_empty(): text = "打开主回水阀，找到工具箱"
		if Jobs.current(st)==Jobs.TIDE and p.z>11.:
			var carried := 2 if st.ore_cargo==3 else (1 if st.ore_cargo else 0)
			var tide := "涨潮 · 退回石脊" if _lava_high else ("快涨潮了 · 撤离" if _lava_warn else "低潮 · 取矿")
			if carried==2 and not _lava_warn and not _lava_high:tide = "回东侧淬火"
			elif carried>0 and not RedIronDepthsBuilder.is_in_caldera_bed(p):tide = "回东侧淬火" if carried==2 else "交货或再取一份"
			text = "矿样 %d/2 · %s"%[carried,tide]
		if id in ["rail_splice","rail_end"] and _working(id) and p.x<_builder.crew.position.x-3.8:
			text = "向东折返 · 等修轨工跟上"
	var marker := _poi_labels.get(id) as Label3D
	return {"id":id,"text":text,"place":marker.text if marker else _prompt_for(id)}

func _classify_zone(p: Vector3) -> String:
	if RedIronDepthsBuilder.is_in_safe_zone(p):
		return "红铁交班所 · 安全区" if p.x > 0.0 else "熔核深窟 · 前室安全点"
	if p.z < -8.9 and p.x > 3.55:
		return "检修梁 · 换班室" if p.x > 8.0 else "检修梁 · 巡照灯闸"
	if p.z >= 8.53 and p.z < 11.5 and p.x < 7.6:
		if p.x < 0.6: return "南泵房 · 沉没工具间"
		if p.x > 2.8: return "南泵房 · 低位矿床"
		return "南泵房 · 分流台"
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
	# Defaults are hydrated on entry. Do not rebuild them for each point every frame.
	var st := GameState.depths_state
	if id=="rail_signal":return st.active_run_tag==Train.ID and GameState.flags.get("mine_cleared",false)
	if id in Jobs.LABELS:return Jobs.enabled(st,id)
	match id:
		"copper_pipe":
			return not st.pipe_answered and not RedIronDepthsBuilder.is_shift_office_open()
		"rail_notches":
			return not RedIronDepthsBuilder.is_bridge_lowered()
		"mine_cart", "breaker":
			return not st.patrol_diverted and not st.lights_cut
		"shift_log":
			return not st.roster_read
		"distributor":
			return st.pump_drained and not (st.shop_dry and st.seam_dry)
		"fitter":
			return st.shop_dry and not st.fitter_safe
		"deep_vein":
			return st.seam_dry and not GameState.has_harvested_depths_node(id)
		"vent_ladder":
			return not RedIronDepthsBuilder.is_vent_ladder_dropped()
		"pump_valve":
			return not RedIronDepthsBuilder.is_pump_drained()
		"tool_chest":
			return RedIronDepthsBuilder.is_pump_drained() and not st.tool_chest_opened
		"pump_vein":
			return RedIronDepthsBuilder.is_pump_drained() and not GameState.has_harvested_depths_node(id)
		"vent_vein":
			return not GameState.has_harvested_depths_node(id)
		"caldera_vein":
			return RedIronDepthsBuilder.is_shift_office_open() and not GameState.has_harvested_depths_node(id)
		"bridge_wheel":
			return not RedIronDepthsBuilder.is_bridge_lowered()
		"shift_checkpoint", "shift_bench", "furnace_gate", "colossus_checkpoint", "colossus_gate":
			return RedIronDepthsBuilder.is_shift_office_open()
	return true

func _prompt_for(id: String) -> String:
	if id=="rail_signal":return "扳道出车 · 护送星铁号"
	if id in Jobs.LABELS:
		if _working(id):return "等待修轨工跟上"
		if id=="quench":return "淬火交货 · 星陨铁 ×%d"%(4 if GameState.depths_state.ore_cargo==3 else 2)
		return Jobs.PROMPTS[id]
	var st := GameState.ensure_depths_state()
	match id:
		"lift": return "乘升降机返回红铁镇"
		"copper_pipe": return "回敲铜管   %d / 3" % _reply_count
		"rail_notches": return "查看铁轨刻槽"
		"mine_cart": return "推动矿车引开巡逻"
		"shift_log": return "翻看换班室夜班簿"
		"breaker": return "切断巡照灯"
		"distributor": return "操作分流阀"
		"fitter": return "拉维修工上岸"
		"deep_vein": return "采低位星陨铁 ×3"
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
	if _interact_cooldown > 0.0 or GameState.exploration_blocked() or _nearest_poi.is_empty() or not _is_poi_active(_nearest_poi):
		return
	_interact_cooldown = 0.25
	var id := _nearest_poi
	_guide.clear()
	_pinned = ""
	var st := GameState.ensure_depths_state()

	if id in Jobs.LABELS:
		_do_job(id,st)
		return
	match id:
		"lift":
			_sfx.play_ui_confirm()
			GameState.returning_by_lift = true
			SceneTransition.change_scene("res://scenes/world/act1_red_iron_town.tscn", "升降机上行 · 返回红铁镇")
		"copper_pipe":
			_sfx.play_rail_signal()
			_reply_count += 1
			if _builder:
				_builder.set_reply_lights(_reply_count)
			if _reply_count == 3:
				st.pipe_answered = true
				_field.objective("井底有人回话了 · 弧光链 +4", "「汤先别凉！一刻走栈桥，两刻开水阀。」")
				GameState.auto_save("三号井 · 铜管回信", true)
			else:
				_field.say("铜管另一头，敲击声停了。" if _reply_count == 1 else "又一颗轨钉亮了。还差一下。")
		"rail_notches":
			_sfx.play_ui_move()
			_field.say("一刻走北栈桥，推矿车。两刻下南泵房，开水阀。")
		"shift_log":
			st.roster_read = true
			var text := "九个指印，和议事厅旧名单上一样。" if GameState.flags.get("lamp_note_guild_hall",false) else "纸上九个指印。页尾留着一盏歪灯。"
			_field.objective("夜班簿 · 弦月斩威力 +4", text)
			GameState.auto_save("检修梁 · 夜班簿",true)
		"breaker":
			st.lights_cut = true
			_builder.branches.sync(st,false)
			_field.objective("巡照灯熄灭 · 裂甲锤强化", "沿梁下到通风井。巡逻已离开，北侧高台可入场。")
			GameState.auto_save("检修梁 · 熄灯",true)
		"distributor":
			_hero.input_enabled = false
			_field.prompt.hide()
			_selector.open()
		"fitter":
			st.fitter_safe = true
			_builder.branches.sync(st,false)
			var words := "「南笼那头缺段桥。我去搭，你们先走！」"
			if GameState.flags.get("mine_cleared", false):
				words = "「他们都回去了？那我可得赶上最后一碗汤。」"
			_field.objective("维修工脱险 · 薪火斩自疗 +6", words)
			GameState.auto_save("沉没工具间 · 接应维修工",true)
		"deep_vein":
			_try_harvest(id, {"star_iron":3}, "低位矿床")
		"mine_cart":
			st["patrol_diverted"] = true
			_sfx.play_mine_hit(true)
			if _camera_rig:
				_camera_rig.shake(0.08, 0.22)
			if _builder:
				_builder.sync_visual_state(false)
			GameState.auto_save("推车引开巡逻", true)
			_field.objective("引开巡逻 · 裂甲锤强化", "巡逻队赶去了卸矿台，沿栈桥向西走！")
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
			_field.objective("爬梯已放下 · 蓄雷印 +4", "北栈桥东侧直通升降机平台，公会委托也可直达通风井近道！")
		"pump_valve":
			st["pump_drained"] = true
			_sfx.play_mine_release(true, true)
			if _camera_rig:
				_camera_rig.shake(0.11, 0.35)
			if _builder:
				_builder.sync_visual_state(false)
			GameState.auto_save("泵房排水", true)
			_field.objective("水位下降 · 挑阵盾强化", "修轨工在阀门西侧的旧轨旁等你。" if Jobs.current(st)==Jobs.RAIL else "旧轨向西救人。向南到分流台，有人被困！")
		"tool_chest":
			if bool(st.get("tool_chest_opened", false)):
				_field.say("旧工具间补给箱已经被收空了。")
			else:
				st["tool_chest_opened"] = true
				_builder.open_lockbox(false)
				GameState.set_item_count("stardew_vial", GameState.get_item_count("stardew_vial") + 1)
				var lvs := GameState.grant_battle_rewards(60, 120, false)
				GameState.auto_save("旧工具间补给箱", true)
				_sfx.play_victory()
				_field.reward("回复瓶 ×1 · 续命灯急救 +6", 120, 60, lvs)
		"bridge_wheel":
			st["bridge_lowered"] = true
			_sfx.play_mine_release(true, true)
			if _camera_rig:
				_camera_rig.shake(0.10, 0.30)
			if _builder:
				_builder.sync_visual_state(false)
			GameState.auto_save("放下三号井断桥", true)
			_field.objective("断桥已放下 · 护星阵减伤 +4", "升降机老岔口与双笼观察台已永久连通。")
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
		"rail_signal":
			_open_boss_prep(Train.ID)
		"vent_nest":
			_open_boss_prep("vent_swarm")
		"furnace_gate":
			_open_boss_prep("furnace_kain")
		"colossus_gate":
			_open_boss_prep("colossus")

func _on_channel_chosen(channel: String) -> void:
	_on_overlay_closed()
	_interact_cooldown = 0.25
	if channel not in ["shop_dry","seam_dry"]:
		return
	var st := GameState.ensure_depths_state()
	if not st.pump_drained or st[channel]:
		return
	st[channel] = true
	_builder.branches.sync(st,false)
	var title := "工具间排水" if channel == "shop_dry" else "低位矿床排水"
	_field.objective(title, "沿金色灯钉向西，接住维修工。" if channel == "shop_dry" else "沿青色灯钉向东，可采三块星陨铁。")
	GameState.auto_save(title,true)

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
		Train.ID:
			_prep_card.open({
				"title":"护送星铁号 · 西行三段",
				"subtitle":"修轨工加固了车架 · 车甲 3" if Train.armor()==3 else "车甲 2 · 完成修轨委托可加固",
				"tag":"限时守车",
				"portrait":"res://assets/portraits/portrait_baldo.png",
				"hint":"四轮内到站。每轮末紧贴车身，让开金箭头。先占红叉封虫巢，贴敌或嘲讽能拦截撞车。",
				"support":"星币 320 · 经验 230 · 星陨铁 ×3。车甲完好额外得铁 ×1。",
				"enter_label":"扳道出车",
				"save_reason":"星铁号出车前",
				"accent":Color("ffcd70")
			})
		"cage_rescue":
			_prep_card.open({
				"title": "下层矿道 · 双笼救援",
				"subtitle": "监矿官与王庭守备队    ·    巴尔多前来助战",
				"rescue": true,
				"tag": "主线救援",
				"portrait": "res://assets/sprites/enemy_mine_captain.png",
				"hint": "停在金盘上升笼。一刻救北笼，两刻救南笼。两笼升起后击退监矿官，或清除全部守军。每提前救一笼，凯恩战可多开一次回流阀。",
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
			var first := str(GameState.flags.get("mine_first_lift", ""))
			var crew_name := "两班矿工" if crews == 2 else "矿工"
			if crews == 1 and first in ["north", "south"]:
				crew_name = "北笼矿工" if first == "north" else "南笼矿工"
			var sup := "%s值守 · 回流阀 %d 次，可冷却炉栅或切断虹吸。战败退回交班所。" % [crew_name, crews]
			if crews == 0:
				sup = "矿工正在养伤 · 无回流阀支援。可用击退破印，战败退回交班所。"
			_prep_card.open({
				"title": "猎星队长 · 凯恩",
				"subtitle": "红铁熔炉核心 · 第一幕首领",
				"tag": "首领战",
				"portrait": "res://assets/portraits/portrait_kain.png",
				"hint": "红色十字刻印将在凯恩下次行动引爆。撤出红格，或击退凯恩破印。碎星斩、艾什奥义和裂地重锤都可击退。",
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
		Train.ID:
			GameState.pending_act1_battle = Train.ID
			GameState.set_battle_return("res://scenes/world/act1_red_iron_depths.tscn","shift_office")
			SceneTransition.change_scene("res://scenes/world/act1_red_iron_mine.tscn","护送星铁号 · 西行三段")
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

func _escort(delta: float) -> void:
	if not _builder or not _builder.crew or not _builder.crew.visible or GameState.exploration_blocked():return
	var st := GameState.depths_state
	if st.rail_stage==0:return
	var worker := _builder.crew
	var goal: Vector3 = RedIronDepthsBuilder.POI[Jobs.goal(st)]
	var pos := _hero.global_position
	var gap := Vector2(pos.x-worker.position.x,pos.z-worker.position.z).length()
	# Wait if the player leaves the line. Never cut a corner across the flooded side rooms.
	if gap>3.9 or absf(pos.z-6.5)>1.36 or pos.x>worker.position.x+1.22:return
	var previous := worker.position.x
	var stopping := pos.distance_to(goal)<1.56
	var next_x := goal.x if stopping else clampf(pos.x-0.38,goal.x,previous)
	worker.position.x = move_toward(previous,next_x,delta*2.64)
	worker.position.y = 0.82+absf(sin(worker.position.x*5.4))*0.062 if worker.position.x<previous else 0.82

func _working(id: String) -> bool:
	if id not in ["rail_splice","rail_end"] or not _builder.crew:return false
	return absf(_builder.crew.position.x-RedIronDepthsBuilder.POI[id].x)>0.49

func _do_job(id: String, st: Dictionary) -> void:
	if not Jobs.enabled(st,id):return
	if _working(id):
		_field.say("回到亮灯的旧轨旁，等修轨工跟上。")
		return
	match id:
		"rail_start":
			st.rail_stage = 1
			var line := "「上回你拉我上岸。这回换我把末班车送回镇。」" if st.fitter_safe else "「车上还压着九套旧工装。帮我把它们送回镇吧。」"
			_field.objective("沿旧轨向西 · 别走太远",line)
			GameState.auto_save("接应修轨工",true)
		"rail_splice":
			st.rail_stage = 2
			_field.objective("东轨已钉牢 · 再向西走","「听，空响没了！西边那根枕木得两个人抬。」")
			GameState.auto_save("钉牢东轨",true)
		"sample_east","sample_west":
			if _lava_high:
				_field.say("红灯亮着，等矿床露出再取样。")
				return
			st.ore_cargo = int(st.ore_cargo) | (1<<Jobs.SAMPLES.find(id))
			var more := "两份齐了！回东侧淬火槽，交货得星陨铁 ×4。" if st.ore_cargo==3 else "回东侧淬火得铁 ×2，带齐两份得 ×4。红灯撤上石脊！"
			_field.objective("矿样装入隔热匣",more)
			GameState.auto_save("收取矿样",true)
		"rail_end","quench":
			Jobs.payout(st,_field)
	_builder.sync_job()
	_update_zones_and_pois()
