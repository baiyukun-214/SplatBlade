extends ElevationTacticsManager
class_name FurnaceBossManager

## The mine and the furnace share a scheduler. Only the arena, hazards, Kain's
## two phases and the hand-off to Frostlake are specific to this encounter.
const Regalia := preload("res://scripts/KainRegalia.gd")
const Plate := preload("res://scripts/FurnaceBossPlate.gd")
const Arena := preload("res://scripts/RedIronFurnaceBossBuilder.gd")
const WARNING := preload("res://shaders/hd2d_furnace_warning.gdshader")
const LAVA_BURN_DAMAGE := 10
const NO_TARGET := Vector2i(-1,-1)

@onready var _terrain: RedIronFurnaceBossBuilder = $"../FurnaceTerrain"
var _plate := Plate.new()
var _crew_calls:=0
var _cooled:=false
var _interrupted:=false
var _regalia := Regalia.new()
var _counter := ""
var _boss_phase := 1
var _boss: Dictionary
var _extra_lava_cells: Array[Vector2i] = []
var _cross_center := NO_TARGET
var _cross_cells: Array[Vector2i] = []
var _markers := Node3D.new()

func _init() -> void:
	_board = Arena
	_ash_power = 46
	_splash_power = 30
	_baldo_power = 40
	_lyra_power = 36
	_mia_recovery = 48

func _ready() -> void:
	super._ready()
	_turn_header.objective_text = "击退凯恩"
	_portraits["kain"] = preload("res://assets/portraits/portrait_kain.png")
	_portraits["kain_determined"] = preload("res://assets/portraits/portrait_kain_determined.png")
	_hud_root.add_child(_plate)
	_crew_calls=clampi(int(GameState.flags.get("mine_early_crews",0)),0,2)
	if _crew_calls>0:
		_orders=Orders.new()
		_hud_root.add_child(_orders)
		_orders.install(true)
		_orders.bell.pressed.connect(_call_crews)
		_refresh_crews()
	_forecast_panel.offset_top = 236
	_forecast_panel.offset_bottom = 387
	_forecast_dmg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_markers.name = "CrossTelegraph"
	add_child(_markers)
	if _story_mgr:
		_story_mgr.dialogue_fx_requested.connect(_story_shot)

func _tactical_hint() -> String:
	return super._tactical_hint() + "\n炉栅  ·  行动开始或被击退至此时损失 10 HP\n红色刻印  ·  凯恩下次行动时引爆。移出，或让艾什、巴尔多击退凯恩断招。"

func _start_encounter() -> void:
	GameState.current_scene = "res://scenes/world/act1_furnace_boss.tscn"
	BgmManager.play_track("boss")
	_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)
	# 4-Hero Party (East side, entering Furnace Core)
	_spawn_unit("ash", "艾什", "碎星剑士", "player", "hero_ash", Vector2i(8, 2), GameState.get_hero_max_hp("ash"), 3, 4, 1, GameState.get_hero_atk("ash"), "碎星斩(击退)", 1, GameState.get_hero_atk("ash") + 9, true, false, "星陨断空斩", "以碎星之名——斩断前路！")
	_spawn_unit("baldo", "巴尔多", "重装锻造盾卫", "player", "hero_baldo", Vector2i(7, 3), GameState.get_hero_max_hp("baldo"), 3, 3, 1, GameState.get_hero_atk("baldo"), "裂地重锤(击退)", 1, GameState.get_hero_atk("baldo") + 8, true, false, "熔岩锻魂破", "红铁的炉火，绝不向王庭低头！")
	_spawn_unit("lyra", "莱拉", "元素术师", "player", "hero_lyra", Vector2i(9, 1), GameState.get_hero_max_hp("lyra"), 3, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术(远程)", 4, GameState.get_hero_atk("lyra") + 15, false, false, "天穹极雷葬", "星海听吾号令，天雷降临！")
	_spawn_unit("mia", "米娅", "星光咏者", "player", "hero_mia", Vector2i(9, 4), GameState.get_hero_max_hp("mia"), 3, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 36 + GameState.get_hero_atk("mia") - 10, false, true, "星穹圣光降临", "愿星光庇护我们的归途！")

	# Boss Captain Kain + 4 Varied Royal Guards on the West Furnace Altar
	_spawn_unit("kain", "猎星队长 凯恩", "王庭第一剑客", "enemy", "boss_kain", Vector2i(1, 2), 195, 0, 4, 1, 20, "星蚀十字斩", 2, 26, false, false, "星穹裁决", "为了艾瑟兰的存续——挡路者斩！", true)
	_spawn_unit("royal_lancer", "王庭禁卫斧兵", "精锐前卫", "enemy", "enemy_mine_axe", Vector2i(3, 2), 54, 0, 3, 1, 14, "破岩劈斩", 1, 18, false, false)
	_spawn_unit("royal_shield", "暗铁重盾卫", "重装护卫", "enemy", "enemy_mine_shield", Vector2i(3, 3), 66, 0, 2, 1, 14, "塔盾猛击", 1, 18, true, false)
	_spawn_unit("royal_archer", "高台星弩手", "高台狙击", "enemy", "enemy_mine_bow", Vector2i(2, 4), 44, 0, 3, 3, 13, "星蚀破甲弩", 3, 17, false, false)
	_spawn_unit("royal_mage", "星枢秘术士", "星蚀术师", "enemy", "enemy_mine_seer", Vector2i(2, 1), 42, 0, 3, 3, 14, "紫星裂魂术", 3, 19, false, false)

	_boss = _get_unit_at(Vector2i(1,2))
	_boss.node.add_child(_regalia)
	_refresh_boss_bar()
	if SceneTransition.is_battle_retry():
		_hud_root.show()
		_start_next_turn()
		return
	var bars := _hide_overhead_bars()
	_camera_rig.focus_dialogue(Arena.CORE, -7.0, 16.0, 11.8, 32.0)
	_sfx.play_rail_signal()
	await get_tree().create_timer(1.05).timeout
	_story_shot("kain", "")
	await _story("intro")
	_camera_rig.clear_action_focus()
	_sfx.play_ultimate_cutin()
	_vfx.play_ult_charge_aura(_boss.node.global_position, Color("ff8847"), Color("ffde9d"), 0.90, true)
	await get_tree().create_timer(0.66).timeout
	for bar in bars: bar.show()
	_hud_root.show()
	_start_next_turn()

func _story(tag: String) -> void:
	if _story_mgr:
		_story_mgr.start_story("res://data/story/act1_boss_" + tag + ".json")
		await _story_mgr.sequence_finished

func _story_shot(fx: String, _speaker: String) -> void:
	if fx == "core":
		_camera_rig.focus_dialogue(Arena.CORE, -8.0, 13.5, 12.8, 33.0)
		return
	for unit in _units:
		if str(unit.id) == fx:
			var focus: Vector3 = unit.node.global_position + Vector3.UP * 0.69
			var yaw := -15.0 if fx == "kain" else 18.0
			_camera_rig.focus_dialogue(focus, yaw, 22.0, (7.6 if _boss_phase == 2 else 9.3) if fx == "kain" else 10.0, 32.0)
			return

func _refresh_boss_bar() -> void:
	if not _boss.is_empty():
		_plate.refresh(_boss, _boss_phase, _cross_damage(_cross_center) if _cross_center != NO_TARGET else 0, _interrupted)

func _update_hp_bar(unit: Dictionary) -> void:
	super._update_hp_bar(unit)
	if unit.is_boss: _refresh_boss_bar()

func _refresh_crews() -> void:
	if _orders:
		_orders.refresh(_crew_calls,_cooled,_cross_center!=NO_TARGET,state in [BattleState.PLAYER_COMMAND,BattleState.PLAYER_MOVE,BattleState.PLAYER_TARGET])

func _set_commands_enabled(enabled:bool) -> void:
	super._set_commands_enabled(enabled)
	_refresh_crews()

func _key_action(key:int) -> bool:
	if key==KEY_V and _orders:
		_call_crews()
		return true
	return super._key_action(key)

func _call_crews() -> void:
	if not _orders or not _orders.ready_to_call or not _hud_root.visible:return
	if state not in [BattleState.PLAYER_COMMAND,BattleState.PLAYER_MOVE,BattleState.PLAYER_TARGET]: return
	_crew_calls-=1
	_sfx.play_rail_signal()
	if _cross_center!=NO_TARGET:
		_break_seal("valve")
		_boss.animator.play_hurt(.3)
		_vfx.landing(_boss.node.global_position)
		_orders.report("虹吸切断   ·   十字斩中断")
	else:
		_cooled=true
		_terrain.quench_grates()
		_orders.report("回流阀开启   ·   八处炉栅已冷却")
		for c in Arena.LAVA_CELLS:
			_spray(Arena.grid_to_world(c))
	_refresh_crews()
	if _is_in_bounds(_hovered_cell):_update_forecast_card(_hovered_cell)

func _break_seal(source: String) -> void:
	_interrupted = true
	_plate.landing(Vector2.ZERO,Vector2.ZERO,false)
	_counter = source
	_clear_cross()
	_refresh_crews()
	_sfx.play_crystal_crack()
	_vfx.seal_break(_boss.node.global_position + Vector3.UP*1.37)

func _apply_damage_and_knockback(attacker: Dictionary, target: Dictionary, direction: Vector3, dmg: int, knockback: bool, is_heavy: bool, ultimate: bool = true) -> void:
	var before: Vector2i = target.cell
	super._apply_damage_and_knockback(attacker,target,direction,dmg,knockback,is_heavy,ultimate)
	if _cross_center == NO_TARGET or not knockback or not target.alive: return
	if target.is_boss and attacker.team == "player" and before != target.cell:
		_break_seal(attacker.id)
		_spawn_floating_text(Arena.grid_to_world(target.cell)+Vector3.UP*2.35,"破印",Color("9cffe1"))

func _spray(point:Vector3) -> void:
	var steam:=GPUParticles3D.new()
	var mat:=ParticleProcessMaterial.new()
	mat.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents=Vector3(.54,.01,.56)
	mat.direction=Vector3.UP
	mat.spread=16.
	mat.gravity=Vector3(.4,1.7,0)
	mat.initial_velocity_min=.75
	mat.initial_velocity_max=1.34
	mat.scale_min=.18
	mat.scale_max=.43
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color("92f3ff9d"),Color("89c3dd00")])
	var fade:=GradientTexture1D.new()
	fade.gradient=gradient
	mat.color_ramp=fade
	var haze:=StandardMaterial3D.new()
	haze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo=true
	haze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	haze.billboard_keep_scale=true
	var opacity:=Gradient.new()
	opacity.colors=PackedColorArray([Color.WHITE,Color.TRANSPARENT])
	var puff:=GradientTexture2D.new()
	puff.fill=GradientTexture2D.FILL_RADIAL
	puff.fill_from=Vector2(.5,.5)
	puff.fill_to=Vector2(.5,1.)
	puff.gradient=opacity
	haze.albedo_texture=puff
	var quad:=QuadMesh.new()
	quad.material=haze
	steam.draw_pass_1=quad
	steam.process_material=mat
	steam.position=point+Vector3.UP*.09
	steam.one_shot=true
	steam.lifetime=.84
	steam.amount=32
	steam.explosiveness=.54
	steam.finished.connect(steam.queue_free)
	add_child(steam)
	steam.restart()

func _hazard_damage(cell: Vector2i) -> int:
	return LAVA_BURN_DAMAGE if (not _cooled and Arena.is_lava_cell(cell)) or cell in _extra_lava_cells else 0

func _cross_damage(cell: Vector2i) -> int:
	# Forecast and resolution use the same height and falloff rules.
	var power := _compute_elevation_damage(_boss, {"cell": cell}, _boss.skill_pow)
	return power if cell == _cross_center else int(power * 0.72)

func _clear_tile_highlights() -> void:
	super._clear_tile_highlights()
	_plate.landing(Vector2.ZERO,Vector2.ZERO,false)

func _process(delta: float) -> void:
	super._process(delta)
	if state != BattleState.PLAYER_TARGET or _cross_center == NO_TARGET: return
	# A touch selects immediately. Show the landing as soon as the command is
	# armed so a finger does not need to hover or tap twice to read the plan.
	if _active_skill_mode not in ["skill","ultimate"] or not _active_unit.knockback or _boss.cell not in _targetable_cells: return
	var power: int = _ash_power if _active_skill_mode=="ultimate" else _active_unit.skill_pow
	if _boss.hp <= _compute_elevation_damage(_active_unit,_boss,power): return
	var camera := get_viewport().get_camera_3d()
	var dest: Vector2i = _boss.cell + (_boss.cell - _active_unit.cell).sign()
	var blocked := not _can_push_to(_boss.cell,dest)
	var start: Vector3 = Arena.grid_to_world(_boss.cell)
	var end := Arena.grid_to_world(dest)
	if not _is_in_bounds(dest): end.y=start.y
	var a := camera.unproject_position(start + Vector3.UP*0.12)
	var b := camera.unproject_position(end + Vector3.UP*0.12)
	# Preserve the push direction if a drop projects over the origin.
	if b.distance_to(a) < 64.0:
		end.y=start.y
		b=camera.unproject_position(end+Vector3.UP*0.12)
	# At the steep tactical angle a northward push falls directly over Kain's
	# face. Offset both endpoints together, keeping the original direction.
	var axis := a.direction_to(b)
	var factor := minf(_plate.size.x / 1920.0,1.0)
	var offset := Vector2.ZERO
	if absf(axis.y) > .65:
		offset = axis.orthogonal() * signf(-axis.y) * 72.0 * factor
	_plate.landing(a.lerp(b,0.37)+offset,b+offset,blocked)

func _burn_damage_for(unit: Dictionary) -> Dictionary:
	var burn := _hazard_damage(unit.cell)
	if burn <= 0:
		return {"dmg": 0, "ward": ""}
	if unit.get("team", "") == "player" and GameState.has_hero_relic(str(unit.get("id", "")), "rel_molten_ward"):
		if not bool(unit.get("molten_ward_used", false)):
			return {"dmg": 0, "ward": "block"}
		return {"dmg": maxi(1, int(round(float(burn) * 0.5))), "ward": "half"}
	return {"dmg": burn, "ward": ""}

func _update_forecast_card(cell: Vector2i) -> void:
	var danger := _hazard_damage(cell) > 0
	var marked := cell in _cross_cells
	var unit := _get_unit_at(cell)
	_forecast_hp_bar.visible = not unit.is_empty()
	if not unit.is_empty() or not (danger or marked):
		super._update_forecast_card(cell)
		if unit.get("is_boss",false) and state == BattleState.PLAYER_TARGET and cell in _targetable_cells and _cross_center != NO_TARGET:
			_forecast_counter(cell)
		if unit.is_empty() or not (danger or marked): return
		var burn_info := _burn_damage_for(unit)
		var burn_tag := ""
		if danger:
			if burn_info.ward == "block":
				burn_tag = " · 护符抵挡"
			elif burn_info.ward == "half":
				burn_tag = " · 灼烧减半"
			else:
				burn_tag = " · 灼烧"
		_forecast_title_lbl.text = str(unit.name) + (" · 刻印" if marked else "") + burn_tag
		if unit.team != "player" or state == BattleState.PLAYER_TARGET: return
		var notes := PackedStringArray()
		if marked:
			notes.append("留在刻印内将受 %d 伤害" % _cross_damage(cell))
		if danger:
			if burn_info.ward == "block":
				notes.append("熔核护符 · 首次抵挡灼烧 (0 HP)")
			elif burn_info.ward == "half":
				notes.append("熔核护符 · 炉栅灼烧 −%d HP" % int(burn_info.dmg))
			else:
				notes.append("行动开始将受炉栅灼烧 −%d HP" % int(burn_info.dmg))
		if not notes.is_empty():
			_forecast_dmg_lbl.text = "\n".join(notes)
	else:
		_clear_hp_bar_previews()
		_forecast_panel.show()
		_forecast_title_lbl.text = "星蚀十字斩" if marked else "熔炉栅板"
		_forecast_hp_lbl.text = "凯恩下次行动时引爆" if marked else "高温地形"
		_forecast_dmg_lbl.text = "刻印伤害 −%d · 移出可闪避" % _cross_damage(cell) if marked else "行动开始或被击退至此时损失 10 HP"
		if marked and danger: _forecast_dmg_lbl.text += "\n炉栅灼烧 −10"
	_forecast_dmg_lbl.add_theme_color_override("font_color", Color("ff9c76"))

func _forecast_counter(cell: Vector2i) -> void:
	var skill := _active_skill_mode == "skill"
	if skill and _active_unit.is_heal: return
	var ult := _active_skill_mode == "ultimate"
	var base: int = _ash_power if ult else (_active_unit.skill_pow if skill else _active_unit.atk_dmg)
	var direct := _compute_elevation_damage(_active_unit, _boss, base)
	var critical := not ult and Focus.ready(_active_unit)
	if not ult: direct = Focus.direct(_active_unit, _boss, direct)
	var plan := _knockback_plan(_active_unit.cell,cell) if (skill or ult) and _active_unit.knockback else {}
	var extra: int = plan.get("damage",0) if _boss.hp > direct else 0
	var result := "未击退 · 刻印保留"
	var tint := Color("ffb88c")
	if direct + extra >= _boss.hp:
		result = "击败凯恩 · 刻印解除"
		tint = Color("9cffe1")
	elif not plan.is_empty():
		result = "击退一格 · 打断十字斩"
		tint = Color("9cffe1")
	elif (skill or ult) and _active_unit.knockback:
		result = "落点受阻 · 无法打断"
	var note := " + %s −%d" % [plan.tag,extra] if extra > 0 else (" · 周围溅射" if ult else "")
	_forecast_dmg_lbl.text = "%s −%d%s\n%s" % ["暴击" if critical else "伤害",direct,note,result]
	_forecast_dmg_lbl.add_theme_color_override("font_color",tint)
	_boss.hp_bar.set_preview_hp(maxi(0,_boss.hp-direct-extra),_boss.max_hp)

func _turn_start_effects(unit: Dictionary) -> void:
	var burn_info := _burn_damage_for(unit)
	if burn_info.ward == "" and int(burn_info.dmg) == 0:
		return
	var feet: Vector3 = unit.node.global_position
	if burn_info.ward == "block":
		unit["molten_ward_used"] = true
		_vfx.landing(feet)
		_spawn_floating_text(feet + Vector3.UP * 1.86, "熔核护盾 抵挡", Color("f4f8ff"))
		return
	var burn: int = int(burn_info.dmg)
	unit.hp = maxi(0, unit.hp - burn)
	_update_hp_bar(unit)
	_vfx.landing(feet)
	_spawn_floating_text(feet + Vector3.UP * 1.86, "灼烧 −%d" % burn, Color("ff9051"))
	if unit.hp == 0: _kill_unit(unit)

func _start_next_turn() -> void:
	if state == BattleState.VICTORY: return
	if _boss.alive and _boss_phase == 1 and _boss.hp * 2 <= _boss.max_hp:
		await _awaken()
	super._start_next_turn()

func _awaken() -> void:
	state = BattleState.ANIMATING
	_boss_phase = 2
	_boss.atk_dmg += 5
	_boss.skill_pow += 6
	_boss.hp = mini(_boss.max_hp, _boss.hp + 20)
	_update_hp_bar(_boss)
	_hud_root.hide()
	_active_indicator.hide()
	_clear_tile_highlights()
	_turn_header.dismiss_announcement()
	var bars := _hide_overhead_bars()
	BgmManager.play_track("boss_phase2", 0.55)
	_sfx.play_ult_charge()
	_terrain.overload()
	_story_shot("core","")
	await get_tree().create_timer(0.76).timeout
	var feet: Vector3 = _boss.node.global_position
	_vfx.play_ult_charge_aura(feet, Color("ff4679"), Color("e49eff"), 1.25, true)
	var mat := _boss.node.get_node("Sprite3D").material_override as ShaderMaterial
	mat.set_shader_parameter("rim_color", Vector3(1.0,0.12,0.43))
	mat.set_shader_parameter("rim_strength", 1.6)
	_regalia.awaken()
	_story_shot("kain","")
	_spawn_floating_text(feet + Vector3.UP*2.05, "+20 HP", Color("a6ffcf"))
	await get_tree().create_timer(1.07).timeout
	await _story("phase2")
	_camera_rig.focus_dialogue(Vector3(-1.5,0.92,0),-10.0,38.0,14.8,34.0)
	await get_tree().create_timer(0.44).timeout
	_sfx.play_crystal_shatter()
	for cell in Arena.FRACTURES:
		_extra_lava_cells.append(cell)
		_terrain.rupture(cell)
		_vfx.landing(Arena.grid_to_world(cell))
		_camera_rig.shake(0.10, 0.16)
		await get_tree().create_timer(0.125).timeout
	await get_tree().create_timer(0.46).timeout
	_camera_rig.clear_action_focus()
	_reinforce("royal_reinforce_1", Vector2i(0,3), false)
	_reinforce("royal_reinforce_2", Vector2i(0,1), true)
	await get_tree().create_timer(0.53).timeout
	for bar in bars: bar.show()
	_hud_root.show()

func _reinforce(id: String, preferred: Vector2i, mage: bool) -> void:
	for cell in [preferred,Vector2i(1,0),Vector2i(1,5),Vector2i(0,4),Vector2i(0,2),Vector2i(0,0),Vector2i(0,5)]:
		if not _get_unit_at(cell).is_empty(): continue
		if mage:
			_spawn_unit(id,"星枢秘术士","援军","enemy","enemy_mine_seer",cell,42,0,3,3,14,"紫雷星芒",3,18,false,false)
		else:
			_spawn_unit(id,"暗铁先锋","援军","enemy","enemy_mine_axe",cell,46,0,4,1,16,"影袭劈斩",1,20,false,false)
		_vfx.landing(Arena.grid_to_world(cell))
		return

func _run_enemy_ai() -> void:
	if not _active_unit.is_boss or _boss_phase == 1:
		super._run_enemy_ai()
		return
	await get_tree().create_timer(0.40).timeout
	if _interrupted:
		_interrupted=false
		_refresh_boss_bar()
		_spawn_floating_text(_boss.node.global_position+Vector3.UP*2.2,"虹吸中断",Color("a6ffe4"))
		await get_tree().create_timer(.43).timeout
	elif _cross_center != NO_TARGET:
		await _release_cross()
	else:
		await _mark_cross()
	_start_next_turn()

func _mark_cross() -> void:
	# Lock only a cell. No references to a hero survive the telegraph.
	var choices := _compute_reachable_bfs(_boss.cell, _boss.move)
	choices.push_front(_boss.cell)
	var best := -INF
	var step: Vector2i = _boss.cell
	var aim := NO_TARGET
	for pos in choices:
		for target in _units:
			if not target.alive or target.team != "player": continue
			var d: Vector2i = (target.cell - pos).abs()
			var distance := d.x + d.y
			var score := -float(distance) - _hazard_damage(pos) * 0.8
			if distance <= _boss.skill_range:
				score += 40.0
				for other in _units:
					if other.alive and other.team == "player" and other.cell.distance_to(target.cell) <= 1.0:
						score += 3.0
			if score > best:
				best = score
				step = pos
				aim = target.cell if distance <= _boss.skill_range else NO_TARGET
	if step != _boss.cell: await _move_unit_smooth(_boss,step)
	if aim == NO_TARGET: return
	_cross_center = aim
	_regalia.lock(Arena.CORE)
	_active_indicator.hide()
	var origin: Vector3 = _boss.node.global_position
	var goal := Arena.grid_to_world(aim)
	_camera_rig.focus_cinematic_action(origin.lerp(goal,0.57)+Vector3.UP*0.48,0.0,41.0,0.64,34.0,1.42)
	_sfx.play_ult_charge()
	_vfx.play_ult_charge_aura(origin,Color("f74d72"),Color("ffcb78"),0.88,true)
	_boss.animator.play_action(origin.direction_to(goal),false)
	_boss.animator.set_action_frame(1)
	_refresh_boss_bar()
	for delta_cell: Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var cell := aim + delta_cell
		if not _is_in_bounds(cell): continue
		_cross_cells.append(cell)
		var mark := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (Arena.CELL_SIZE-0.08)
		mark.mesh = plane
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = WARNING
		mat.render_priority = 3
		mat.set_shader_parameter("center",cell == aim)
		mat.set_shader_parameter("horizontal",delta_cell.x != 0)
		mark.material_override = mat
		_markers.add_child(mark)
		mark.position = Arena.grid_to_world(cell) + Vector3.UP*0.074
		mark.create_tween().tween_property(mark,"scale",Vector3.ONE,0.15).from(Vector3(0.15,1,0.15))
		await get_tree().create_timer(0.048).timeout
	await get_tree().create_timer(0.42).timeout
	_boss.animator.play_idle()
	_camera_rig.clear_action_focus()

func _release_cross() -> void:
	var origin: Vector3 = _boss.node.global_position
	var goal := Arena.grid_to_world(_cross_center)
	var bars := _hide_overhead_bars()
	_active_indicator.hide()
	_camera_rig.focus_cinematic_action(goal.lerp(origin,0.28)+Vector3.UP*0.58,0.0,43.0,0.60,34.0,1.52)
	_sfx.play_ultimate_cutin()
	_boss.animator.play_action(origin.direction_to(goal),false)
	_boss.animator.set_action_frame(1)
	for mark in _markers.get_children():
		mark.material_override.set_shader_parameter("charge",1.0)
	_show_banner("星蚀十字斩",0.60,true)
	await get_tree().create_timer(0.47).timeout
	_boss.animator.set_action_frame(3)
	_sfx.play_thunder()
	_vfx.furnace_cross(goal)
	# Keep the fading graphic separate from live targets after impact.
	for mark: MeshInstance3D in _markers.get_children():
		mark.reparent(_vfx)
		var fade := mark.create_tween()
		var mat := mark.material_override as ShaderMaterial
		fade.tween_method(func(progress: float) -> void:
			mat.set_shader_parameter("impact", progress)
		, 0.0, 1.0, 0.48)
		fade.tween_callback(mark.queue_free)
	_camera_rig.shake(0.18,0.24)
	_camera_rig.punch_fov(-2.0,0.23)
	var hits := 0
	for cell in _cross_cells:
		var pos := Arena.grid_to_world(cell)
		if cell != _cross_center: _vfx.cross_flare(pos,goal.direction_to(pos))
		var unit := _get_unit_at(cell)
		if unit.is_empty() or unit.team != "player": continue
		_apply_damage_and_knockback(_boss,unit,origin.direction_to(pos),_cross_damage(cell),false,true)
		hits += 1
	if hits == 0:
		_spawn_floating_text(goal+Vector3.UP*1.6,"避开",Color("93f5db"))
	_clear_cross()
	await get_tree().create_timer(0.055).timeout
	await _do_hitstop(ULT_HITSTOP_SECONDS)
	_boss.animator.set_action_frame(4)
	await get_tree().create_timer(0.31).timeout
	_boss.animator.play_idle()
	for bar in bars:
		if bar.get_parent().visible: bar.show()
	_camera_rig.clear_action_focus()

func _clear_cross() -> void:
	if _cross_center != NO_TARGET: _regalia.release(_interrupted)
	_cross_center = NO_TARGET
	_cross_cells.clear()
	for mark in _markers.get_children(): mark.queue_free()
	_refresh_boss_bar()

func _kill_unit(unit: Dictionary) -> void:
	if not unit.is_boss:
		super._kill_unit(unit)
		return
	# Kain withdraws alive and speaks in the closing shot.
	unit.alive = false
	unit.hp_bar.hide()
	unit.animator.play_idle()
	_clear_cross()
	_regalia.withdraw()

func _check_battle_end() -> bool:
	if state == BattleState.VICTORY: return true
	if not _boss.alive:
		state = BattleState.VICTORY
		_active_indicator.hide()
		_clear_tile_highlights()
		_hud_root.hide()
		_hide_overhead_bars()
		_finish_boss_victory()
		return true
	for unit in _units:
		if unit.alive and unit.team == "player": return false
	state = BattleState.INACTIVE
	_clear_cross()
	_active_indicator.hide()
	_set_commands_enabled(false)
	_offer_retry("", "离开红印，击退凯恩，或请矿工切断虹吸。" if _orders else "凯恩下次行动前离开红印，或用艾什、巴尔多的技能将他击退。")
	return true

func _finish_boss_victory() -> void:
	GameState.flags.act1_boss_cleared = true
	GameState.flags.kain_counter = _counter
	GameState.quests.mq_boss.status = "completed"
	var levels := {}
	for id: String in GameState.party:
		levels[id] = GameState.party[id].level
	GameState.grant_battle_rewards(420,600,true)
	_terrain.shut_down()
	_story_shot("kain","")
	_sfx.play_crystal_crack()
	await get_tree().create_timer(0.7).timeout
	_camera_rig.clear_action_focus()
	_sfx.play_victory()
	var result := MineResult.new()
	_ui_layer.add_child(result)
	result.present("凯恩退却", "第一幕  ·  边境余烬     /     第 %d 回合" % _round_num, "+420 EXP     ·     +600 星币", levels, _portraits)
	await result.finished
	await _story("victory")
	_camera_rig.clear_action_focus()
	GameState.current_scene = "res://scenes/world/act2_frostlake_village.tscn"
	GameState.save_game()
	SceneTransition.change_scene(GameState.current_scene,"前往霜冻之湖")
