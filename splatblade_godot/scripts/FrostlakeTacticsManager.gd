extends ElevationTacticsManager
class_name FrostlakeTacticsManager

const Passage := preload("res://scripts/IcePassage.gd")
const Arena := preload("res://scripts/FrostlakeBattleBuilder.gd")
const FrostVfx := preload("res://scripts/FrostlakeCombatVfx.gd")
const VILLAGE := "res://scenes/world/act2_frostlake_village.tscn"
const ICE_SHATTER_BONUS := 10
const FAULT_DAMAGE:=8
var _keeper:=preload("res://scripts/FrostWarden.gd").new()
var _chain_hits:=0
var _cast_seen:=false
const SLIDE_DAMAGE := 6
const Tide:=preload("res://scripts/LakeTide.gd")
const FrameArt:=preload("res://scripts/ExpeditionArt.gd")
var _tide:=Tide.new()
var _tide_panel:=Control.new()
var _warden:Dictionary
var _frost := FrostVfx.new()
var _retreat := Button.new()
var _route := Control.new()
var _path := PackedVector2Array()

func _init() -> void:
	_board = Arena
	_vfx = _frost
	_battle_id = "act2_frostlake"
	_queue_limit = 10
	_ash_power = 46
	_splash_power = 30
	_baldo_power = 40
	_mia_recovery = 48

func _ready() -> void:
	super._ready()
	_portraits.luna = preload("res://assets/portraits/portrait_luna.png")
	_portraits.luna_determined = _portraits.luna
	_portraits.boss_frost_warden = preload("res://assets/portraits/portrait_frost_warden.png")
	_portraits.enemy_frost_wraith = preload("res://assets/portraits/portrait_frost_wraith.png")
	_portraits.enemy_aurora_mage = preload("res://assets/portraits/portrait_aurora_mage.png")
	_portraits.enemy_frost_scout = preload("res://assets/portraits/portrait_frost_scout.png")
	_icons.luna_skill = preload("res://assets/icons/skill_kael_shot.webp")
	_icons.luna_ult = preload("res://assets/icons/skill_kael_rain.webp")
	_turn_header.objective_text = "肃清冰湖守军"
	_forecast_panel.offset_top = 123
	_forecast_panel.offset_bottom = 278
	_forecast_dmg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_forecast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("0b1b2bf5"),Color("7abaCE")))
	_retreat.name = "ReturnToPier"
	_retreat.text = "撤回候船点" if not GameState.battle_return_scene.is_empty() else "撤回渡口"
	_retreat.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_retreat.offset_left = -165-MobileTouchOverlay._pad_right
	_retreat.offset_right = -MobileTouchOverlay._pad_right
	_retreat.offset_top = 40
	_retreat.offset_bottom = 98
	_retreat.add_theme_font_override("font", font_resource)
	_retreat.add_theme_font_size_override("font_size", 23)
	_retreat.add_theme_color_override("font_color", Color("eedfbd"))
	_retreat.add_theme_stylebox_override("normal", _make_panel_style(Color("142234ee"),Color("b19b73")))
	_retreat.add_theme_stylebox_override("hover", _make_panel_style(Color("2c445e"),Color("fee5b4")))
	_retreat.pressed.connect(_confirm_retreat)
	_hud_root.add_child(_retreat)
	add_child(_tide)
	_hud_root.add_child(_tide_panel)
	_tide_panel.size=Vector2(458,117)
	_tide_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_tide_panel.draw.connect(_paint_tide)
	_hud_root.resized.connect(_layout_tide)
	_layout_tide()
	_tide_panel.hide()
	_route.name = "SlidePreview"
	_route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_route.draw.connect(_draw_route)
	_hud_root.add_child(_route)
	if _story_mgr:
		_story_mgr.dialogue_fx_requested.connect(_story_shot)

func _init_grid_materials() -> void:
	super._init_grid_materials()
	_mat_tile_base = _make_tile_mat(Color("badfff00"), Color("d1f4ff3a"), .012, 0.)
	_mat_tile_move = _make_tile_mat(Color("16c6bf57"), Color("8ffaf3cc"), .031, 2.)
	_mat_tile_attack = _make_tile_mat(Color("de354950"), Color("ff937bd2"), .031, 2.)

func _tactical_hint() -> String:
	return super._tactical_hint() + "\n击退落冰  ·  前方畅通时再滑一格，额外损失 6 HP\n碎冰  ·  露娜和莱拉的技能、奥义对冰面目标多造成 10 伤害\n命中蓝冰上的守望者可打断本轮冰潮，白羽也会停止回应\n冰裂  ·  碎冰留下金色裂痕，普攻命中其上的敌人可追加 8 伤害，消耗裂痕"

func _start_encounter() -> void:
	_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)
	_spawn_unit("luna", "露娜", "苍风游侠", "player", "hero_luna", Vector2i(9, 4), GameState.get_hero_max_hp("luna"), 3, 4, 4, GameState.get_hero_atk("luna"), "贯霜长箭(碎冰)", 4, GameState.get_hero_atk("luna") + 12, false, false, "苍风雪鸮星雨", "白羽引路，霜风贯雪！")
	_spawn_unit("ash", "艾什", "碎星剑士", "player", "hero_ash", Vector2i(8, 2), GameState.get_hero_max_hp("ash"), 3, 4, 1, GameState.get_hero_atk("ash"), "碎星斩(冰滑击退)", 1, GameState.get_hero_atk("ash") + 9, true, false, "星陨断空斩", "以碎星之名——斩断前路！")
	_spawn_unit("baldo", "巴尔多", "重装锻造盾卫", "player", "hero_baldo", Vector2i(8, 3), GameState.get_hero_max_hp("baldo"), 3, 3, 1, GameState.get_hero_atk("baldo"), "裂地重锤(冰滑击退)", 1, GameState.get_hero_atk("baldo") + 8, true, false, "熔岩锻魂破", "红铁的炉火，融化这片寒渊！")
	_spawn_unit("lyra", "莱拉", "元素术师", "player", "hero_lyra", Vector2i(9, 1), GameState.get_hero_max_hp("lyra"), 3, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术(碎冰)", 4, GameState.get_hero_atk("lyra") + 15, false, false, "天穹极雷葬", "星海听吾号令，天雷降临！")
	_spawn_unit("mia", "米娅", "星光咏者", "player", "hero_mia", Vector2i(9, 2), GameState.get_hero_max_hp("mia"), 3, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 36 + GameState.get_hero_atk("mia") - 10, false, true, "星穹圣光降临", "愿星光温暖霜冻之湖！")

	# Frostlake Enemies on the frozen lake & West glacier ridge
	_spawn_unit("wraith_1", "星蚀冰灵·甲", "冰面游魂", "enemy", "enemy_frost_wraith", Vector2i(3, 2), 56, 0, 4, 1, 15, "寒冰利爪", 1, 19, false, false)
	_spawn_unit("wraith_2", "星蚀冰灵·乙", "冰面游魂", "enemy", "enemy_frost_wraith", Vector2i(4, 3), 56, 0, 4, 1, 15, "寒冰利爪", 1, 19, false, false)
	_spawn_unit("wraith_3", "极光冰巫", "冰晶术士", "enemy", "enemy_aurora_mage", Vector2i(1, 1), 48, 0, 3, 3, 14, "冰锥齐射", 3, 18, false, false)
	_spawn_unit("scout_1", "霜蚀猎星骸", "极寒游骑", "enemy", "enemy_frost_scout", Vector2i(1, 3), 52, 0, 4, 3, 15, "蚀骨霜矢", 3, 20, false, false)
	_spawn_unit("warden", "寒渊守望者", "古塔精英", "enemy", "boss_frost_warden", Vector2i(2, 2), 124, 0, 3, 2, 18, "寒渊震荡", 2, 23, true, false, "", "", true)

	_warden=_units.back()
	_keeper.attach(_warden)
	_tide.install(_warden.node)
	if Passage.read_chart():
		for cell: Vector2i in Passage.FRACTURES:
			_frost.fracture(cell)
	if SceneTransition.is_battle_retry():
		_hud_root.show()
		_prime_tide()
		_start_next_turn()
		return
	var bars := _hide_overhead_bars()
	_story_shot("watch", "")
	await get_tree().create_timer(.78).timeout
	await _story("intro")
	_camera_rig.clear_action_focus()
	await get_tree().create_timer(.48).timeout
	for bar in bars: bar.show()
	_hud_root.show()
	_prime_tide()
	_start_next_turn()

func _story(tag: String) -> void:
	if _story_mgr:
		_story_mgr.start_story("res://data/story/act2_battle_" + tag + ".json")
		await _story_mgr.sequence_finished

func _story_shot(fx: String, _speaker: String) -> void:
	match fx:
		"watch":
			_camera_rig.focus_dialogue(Arena.TOWER+Vector3.UP*3.88, -12., 12., 20.9, 33.)
		"seal":
			var terrain := get_node_or_null("../FrostlakeTerrain")
			if terrain != null and terrain.has_method("answer_knocks"):
				terrain.answer_knocks(state == BattleState.VICTORY)
			_camera_rig.focus_dialogue(Vector3(0, .12, -.47), -7., 52., 12.4, 35.)
		"west":
			_camera_rig.focus_dialogue(Vector3(0,.12,-.47), 0., 60., 10., 34.)
		"warden", "luna", "ash", "mia":
			for u in _units:
				if u.id == fx and u.alive:
					var pos: Vector3 = u.node.global_position
					if fx=="warden":
						_keeper.charge(str(GameState.flags.get("lake_tone","")))
						_camera_rig.focus_dialogue(pos+Vector3.UP*.97, 22.,12.,5.83,32.)
					else:
						_camera_rig.focus_dialogue(pos+Vector3.UP*.42,-34. if fx=="ash" else -21.,18.,7.9,31.)
					break

func _set_commands_enabled(enabled: bool) -> void:
	super._set_commands_enabled(enabled)
	_retreat.visible = enabled

func _confirm_retreat() -> void:
	if state not in [BattleState.PLAYER_MOVE,BattleState.PLAYER_COMMAND,BattleState.PLAYER_TARGET]:return
	var prior := state
	state = BattleState.INACTIVE
	_hud_root.hide()
	var choice := preload("res://scripts/WorksRetry.gd").new()
	_ui_layer.add_child(choice)
	choice.stayed.connect(func():
		state = prior
		_hud_root.show()
	)
	choice.present("",_round_num,"保留探索收获与战技。再次上湖要从第一回合开始。",true,true)

func _back_to_pier() -> void:
	GameState.clear_battle_return()
	_release_hitstop()
	SceneTransition.change_scene(VILLAGE,"返回冰湖渡口")

func _knockback_plan(from: Vector2i, cell: Vector2i) -> Dictionary:
	var plan := super._knockback_plan(from,cell)
	if plan.is_empty() or not Arena.is_ice_cell(plan.first):
		return plan
	var next: Vector2i = plan.first + (cell - from).sign()
	if _can_push_to(plan.first, next):
		plan.end = next
		plan.damage += SLIDE_DAMAGE
		plan.tag = "冰面滑坠" if plan.damage > SLIDE_DAMAGE else "滑行"
	return plan

func _shatters(attacker: Dictionary, target: Dictionary, special: bool, ultimate := false) -> bool:
	if not ultimate and attacker.get("spell") in ["bind","rime"]: return false
	return special and attacker.id in ["lyra","luna"] and Arena.is_ice_cell(target.cell)

func _clear_hp_bar_previews() -> void:
	super._clear_hp_bar_previews()
	_route.hide()

func _tide_damage_for(unit: Dictionary) -> int:
	var tide_dmg := Tide.DAMAGE
	if not unit.is_empty() and unit.get("team", "") == "player" and GameState.has_hero_relic(str(unit.get("id", "")), "rel_frost_ward"):
		tide_dmg = int(round(float(tide_dmg) * 0.65))
	return tide_dmg

func _update_forecast_card(cell: Vector2i) -> void:
	var target := _get_unit_at(cell)
	_forecast_hp_bar.visible=true
	if cell in _tide.cells and (target.is_empty() or (target.team=="player" and state!=BattleState.PLAYER_TARGET)):
		_clear_hp_bar_previews()
		var safe:bool=cell==_tide.haven
		var heal:bool=_tide.tone=="harbor"
		var title:="沉桥引灯" if safe else ("白羽护航" if heal else "冰潮")
		var tide_dmg := _tide_damage_for(target)
		var warded := (not target.is_empty()) and (not safe) and (not heal) and tide_dmg < Tide.DAMAGE
		_forecast_panel.show()
		_forecast_hp_bar.visible=not target.is_empty()
		_forecast_title_lbl.text=title if target.is_empty() else target.name+" · "+title
		_forecast_hp_lbl.text="守望者行动时结算"
		if not target.is_empty():
			var hp:int=clampi(target.hp+(0 if safe else (Tide.HEAL if heal else -tide_dmg)),0,target.max_hp)
			_forecast_hp_bar.max_value=target.max_hp
			_forecast_hp_bar.value=hp
			_forecast_hp_lbl.text="HP  %d → %d" % [target.hp,hp]
			target.hp_bar.set_preview_hp(hp,target.max_hp)
		_forecast_dmg_lbl.text="金格免疫本轮冰潮" if safe else ("青格恢复 12 HP" if heal else ("霜晶护符 · 冰潮 −%d HP" % tide_dmg if warded else "冰潮 −%d HP · 离开红格" % tide_dmg))
		_forecast_dmg_lbl.add_theme_color_override("font_color",FrameArt.GOLD if safe else (FrameArt.MINT if heal else (Color("9beeff") if warded else Color("ffac91"))))
		return
	if target.is_empty() and _frost.faults.has(cell):
		_clear_hp_bar_previews()
		_forecast_panel.show()
		_forecast_hp_bar.hide()
		_forecast_title_lbl.text="冰裂"
		_forecast_hp_lbl.text="地面裂痕   ·   可触发一次"
		_forecast_dmg_lbl.text="普攻此处敌人，追加 8 伤害"
		_forecast_dmg_lbl.add_theme_color_override("font_color",FrameArt.GOLD)
		return
	var skill := _active_skill_mode == "skill"
	if state != BattleState.PLAYER_TARGET or cell not in _targetable_cells or target.get("team") != "enemy" or (skill and _active_unit.is_heal):
		super._update_forecast_card(cell)
		return
	_clear_hp_bar_previews()
	var ultimate := _active_skill_mode == "ultimate"
	var power: int = _ash_power if ultimate else (Spells.power(_active_unit,target) if skill else _active_unit.atk_dmg)
	var damage := _compute_elevation_damage(_active_unit, target, power)
	var height := Arena.get_cell_elevation(cell)
	var parts := PackedStringArray()
	if skill and _active_unit.has("spell"):
		var plan := Spells.plan(_active_unit,target,_units,null,_get_effective_range(_active_unit,_active_unit.skill_range))
		_spell_view.aim(_active_unit,plan)
		parts.append(Spells.summary(_active_unit,plan))
	if skill and not Paths.forecast(_active_unit).is_empty():
		parts.append(Paths.forecast(_active_unit))
	if damage != power: parts.append("高地 +20%" if damage > power else "仰攻 −15%")
	if not ultimate:
		damage = Focus.direct(_active_unit, target, damage)
		if Focus.ready(_active_unit):
			parts.append("暴击")
	if _chain_ready(_active_unit,target,skill or ultimate):
		damage+=FAULT_DAMAGE
		parts.append("冰裂追击 +8")
	if _shatters(_active_unit,target,skill):
		parts.append("碎冰 +%d" % ICE_SHATTER_BONUS)
		if target.id=="warden" and not _tide.cells.is_empty():parts.append("打断冰潮")
		damage += ICE_SHATTER_BONUS
	if ultimate:
		parts.append("邻格溅射")
		for u in _units:
			var d: Vector2i = (u.cell-cell).abs()
			if u.alive and u.team=="enemy" and d.x+d.y==1:
				u.hp_bar.set_preview_hp(maxi(0, u.hp-_compute_elevation_damage(_active_unit,u,_splash_power)),u.max_hp)
	if (ultimate or (skill and _active_unit.knockback)) and damage < target.hp:
		var plan := _knockback_plan(_active_unit.cell, cell)
		if plan.is_empty():
			parts.append("击退受阻")
		else:
			parts.append("%s +%d" % [plan.tag,plan.damage] if plan.damage else "击退一格")
			damage += plan.damage
			var camera := get_viewport().get_camera_3d()
			_path.clear()
			for point: Vector2i in [cell,plan.first,plan.end]:
				_path.append(camera.unproject_position(Arena.grid_to_world(point)+Vector3.UP*.12))
				if point==plan.end: break
			_route.show()
			_route.queue_redraw()
	var remaining := maxi(0,target.hp-damage)
	target.hp_bar.set_preview_hp(remaining,target.max_hp)
	_forecast_panel.show()
	_forecast_title_lbl.text = "%s  ·  %s" % [target.name,["冰面","雪岸","冰崖"][height]]
	_forecast_hp_bar.max_value = target.max_hp
	_forecast_hp_bar.value = remaining
	_forecast_hp_lbl.text = "HP  %d → %d     伤害 %d" % [target.hp,remaining,damage]
	_forecast_dmg_lbl.text = " · ".join(parts) if not parts.is_empty() else (_active_unit.skill_name.get_slice("(",0) if skill else "普通攻击")
	_forecast_dmg_lbl.add_theme_color_override("font_color",Color("90e9fb"))

func _draw_route() -> void:
	var ice := Color("a9ffff")
	var ink := Color("10263a")
	for i in range(1,_path.size()):
		var dir := _path[i-1].direction_to(_path[i])
		var at := _path[i]
		var a := at-dir*23.+dir.orthogonal()*11.
		var b := at-dir*23.-dir.orthogonal()*11.
		for col in [ink,ice]:
			var width := 9. if col==ink else 4.
			_route.draw_line(_path[i-1]+dir*17.,at,col,width,true)
			_route.draw_polyline(PackedVector2Array([a,at,b]),col,width,true)
	_route.draw_arc(_path[-1],31.,0.,TAU,48,ink,7.,true)
	_route.draw_arc(_path[-1],31.,0.,TAU,48,ice,3.,true)

func _chain_ready(attacker:Dictionary,target:Dictionary,special:bool) -> bool:
	return not special and attacker.team=="player" and target.team=="enemy" and _frost.faults.has(target.cell)

func _apply_damage_and_knockback(attacker: Dictionary, target: Dictionary, direction: Vector3, dmg: int, knockback: bool, is_heavy: bool, ultimate: bool = true) -> void:
	var chain:=_chain_ready(attacker,target,is_heavy or ultimate)
	if chain:
		_chain_hits+=1
		_tide_panel.queue_redraw()
		dmg+=FAULT_DAMAGE
		_frost.rupture(target.cell)
		_sfx.play_crystal_crack()
		_spawn_floating_text(target.node.global_position+Vector3.UP*2.32,"冰裂追击 +8",FrameArt.GOLD)
	var breaks:=_shatters(attacker,target,is_heavy,ultimate)
	if target.id=="warden":
		_keeper.hit(breaks and not _tide.cells.is_empty())
	if breaks:
		_frost.fracture(target.cell)
		_tide_panel.queue_redraw()
		_frost.shatter(target.node.global_position)
		if not ultimate: _sfx.play_crystal_crack()
		dmg += ICE_SHATTER_BONUS
		if target.id=="warden" and not _tide.cells.is_empty():
			_tide.cancel()
			_tide_panel.queue_redraw()
			_sfx.play_crystal_shatter()
	super._apply_damage_and_knockback(attacker,target,direction,dmg,knockback,is_heavy,ultimate)

func _show_damage(pos: Vector3, dmg: int, is_heavy: bool, attacker: Dictionary, target: Dictionary, ultimate := false) -> void:
	if _shatters(attacker,target,is_heavy,ultimate):
		_spawn_floating_text(pos, "碎冰 −%d" % dmg, Color("a3ffff"))
	else:
		super._show_damage(pos,dmg,is_heavy,attacker,target,ultimate)

func _encounter_ultimate(caster: Dictionary) -> void:
	var origin: Vector3 = caster.node.global_position
	var animator: TacticsSpriteAnimator = caster.animator
	animator.wind_up_ultimate(Vector3.LEFT, false, 0.19)
	await get_tree().create_timer(.19).timeout
	animator.release_ultimate(0.08)
	_sfx.play_mine_release(true,false)
	_frost.launch(origin)
	await get_tree().create_timer(.18).timeout
	_camera_rig.clear_action_focus()
	var targets: Array[Dictionary] = []
	for u in _units:
		if u.alive and u.team == "enemy":
			targets.append(u)
			_frost.mark(u.node.global_position)
	targets.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.cell.x > b.cell.x)
	await get_tree().create_timer(.34).timeout
	_sfx.play_crystal_shatter()
	for i in targets.size():
		if i+1 == targets.size():
			await _strike_from_sky(caster,targets[i],origin)
		else:
			_strike_from_sky(caster,targets[i],origin)
			await get_tree().create_timer(.115).timeout
	_camera_rig.shake(.14,.23)
	await _do_hitstop(ULT_HITSTOP_SECONDS)
	await get_tree().create_timer(.45).timeout

func _strike_from_sky(caster: Dictionary, target: Dictionary, origin: Vector3) -> void:
	var feet: Vector3 = target.node.global_position
	await _frost.starfall(feet)
	_apply_damage_and_knockback(caster,target,origin.direction_to(feet),_compute_elevation_damage(caster,target,36),false,true)

func _check_battle_end() -> bool:
	var enemies := false
	var heroes := false
	for u in _units:
		if not u.alive: continue
		if u.team == "enemy": enemies = true
		else: heroes = true
	if enemies and heroes: return false
	state = BattleState.VICTORY if heroes else BattleState.INACTIVE
	_active_indicator.hide()
	_clear_tile_highlights()
	_set_commands_enabled(false)
	if not heroes:
		_offer_retry("","离开潮线，或用露娜、莱拉的碎冰打断守望者。")
	else:
		_finish_frostlake_victory()
	return true

func _finish_frostlake_victory() -> void:
	_hud_root.hide()
	_hide_overhead_bars()
	_sfx.play_victory()
	var levels := {}
	for id: String in GameState.party:
		levels[id] = GameState.party[id].level
	GameState.clear_battle_return()
	GameState.current_scene = VILLAGE
	if not GameState.flags.get("act2_frostlake_cleared",false):
		GameState.flags["lake_first_tone"]=GameState.flags.get("lake_tone","")
	GameState.flags.act2_frostlake_cleared = true
	GameState.grant_battle_rewards(380,520,false,true)
	var result := MineResult.new()
	_ui_layer.add_child(result)
	result.present("寒渊归寂", "第 %d 回合  ·  露娜加入旅团" % _round_num, "+380 EXP     ·     +520 星币",levels,_portraits)
	await result.finished
	await _story("victory")
	_back_to_pier()

func _layout_tide() -> void:
	var k:=minf(1.,_hud_root.size.x/1800.)
	_tide_panel.scale=Vector2.ONE*k
	_tide_panel.position=Vector2(maxf(32.,MobileTouchOverlay._pad_left),_hud_root.size.y-296.*k-MobileTouchOverlay._pad_bottom)

func _paint_tide() -> void:
	var title:="冰潮蓄力   ·   红格 −20 HP"
	var line:="守望者行动时涌起，可用碎冰打断"
	var color:=Color("ffab86")
	if _tide.broken:
		title="冰潮中断"
		line="普攻金色裂痕上的敌人，追加 8 伤害" if not _frost.faults.is_empty() else "守望者本轮无法掀起冰潮"
		color=FrameArt.MINT
	elif _tide.tone=="harbor":
		title="归巢   ·   青格 +12 HP"
		line="白羽护航   ·   潮线内的同伴免伤回血"
		color=FrameArt.MINT
	elif _tide.tone=="echo":
		title="回潮   ·   红格 −20 HP"
		line="冰潮涌起时，守望者也损失 28 HP"
	if _tide.haven!=Tide.NONE:
		title="回潮   ·   红格 −20 HP" if _tide.tone=="echo" else "沉桥引灯   ·   红格 −20 HP"
		line="金格避险   ·   守望者同时损失 28 HP" if _tide.tone=="echo" else "留在金格免疫冰潮，可用碎冰打断"
		color=FrameArt.GOLD
	if _tide.number==1 and Passage.choice()=="escort":
		line = Passage.FISHER
	elif _tide.number==1 and Passage.read_chart() and not _frost.faults.is_empty():
		line = "拓片 · 普攻金色裂痕追击 +8"
	FrameArt.plate(_tide_panel,Rect2(Vector2.ZERO,_tide_panel.size),Color("0c1b2df5"),color,14.)
	FrameArt.star(_tide_panel,Vector2(34,35),14.,color)
	FrameArt.caption(_tide_panel,title,Rect2(60,8,385,52),27,color,HORIZONTAL_ALIGNMENT_LEFT)
	FrameArt.caption(_tide_panel,line,Rect2(18,55,424,44),22,FrameArt.IVORY,HORIZONTAL_ALIGNMENT_LEFT)

func _prime_tide() -> void:
	_tide.plan(_units)
	_keeper.charge(_tide.tone)
	_tide_panel.show()
	_tide_panel.queue_redraw()

func _kill_unit(target:Dictionary) -> void:
	if target.id=="warden":
		_tide.clear()
		_keeper.sink()
		_tide_panel.hide()
		target.alive=false
		target.hp_bar.hide()
		_frost.defeat(target.node.global_position)
		target.node.create_tween().tween_callback(target.node.hide).set_delay(.56)
		return
	super._kill_unit(target)

func _run_enemy_ai() -> void:
	if _active_unit.id!="warden":
		await super._run_enemy_ai()
		return
	if _tide.broken:
		await get_tree().create_timer(.42).timeout
	else:
		# Frame the first intact cast from the ice, then pull back in time for
		# the moving line. Later waves keep their faster tactical cadence.
		var first:=not _cast_seen
		if first:
			_cast_seen=true
			_active_indicator.hide()
			_turn_header.dismiss_announcement()
			_hud_root.hide()
			_camera_rig.focus_dialogue(_warden.node.global_position+Vector3.UP*1.07,12.,13.,6.26,32.)
		var bars:=_hide_overhead_bars()
		await get_tree().create_timer(.88 if first else .42).timeout
		await _release_tide(first)
		for bar in bars:
			if bar.get_parent().visible:bar.show()
		if first:_hud_root.show()
	if _warden.alive:
		_prime_tide()
	_start_next_turn()

func _release_tide(closeup:=false) -> void:
	var tone:=_tide.tone
	var row:=_tide.cells.duplicate()
	_keeper.cast(_tide.number%2==0)
	if closeup:
		await get_tree().create_timer(.27).timeout
		_camera_rig.clear_action_focus()
		await get_tree().create_timer(.21).timeout
	_tide.surge()
	_warden.animator.play_action_auto(Vector3.RIGHT,false,TacticsSpriteAnimator.ACTION_FPS)
	_sfx.play_lake_note(2 if tone=="echo" else 0)
	_camera_rig.shake(.09,.31)
	for i in row.size():
		var u:=_get_unit_at(row[i])
		if not u.is_empty() and u.team=="player":
			if row[i]==_tide.haven:
				_spawn_floating_text(u.node.global_position+Vector3.UP*1.8,"灯下避潮",FrameArt.GOLD)
				_frost.mark(u.node.global_position)
			elif tone=="harbor":
				var gain:=mini(Tide.HEAL,int(u.max_hp)-int(u.hp))
				u.hp+=gain
				_update_hp_bar(u)
				_spawn_floating_text(u.node.global_position+Vector3.UP*1.8,"+%d"%gain if gain else "护航",FrameArt.MINT)
				_frost.mark(u.node.global_position)
			else:
				var tide_dmg := _tide_damage_for(u)
				if tide_dmg < Tide.DAMAGE:
					_spawn_floating_text(u.node.global_position + Vector3.UP * 2.08, "霜晶减伤", Color("b4f0ff"))
				_apply_damage_and_knockback(_warden,u,Vector3.RIGHT,tide_dmg,false,false,false)
		await get_tree().create_timer(.071).timeout
	if tone=="echo" and _warden.alive:
		_sfx.play_crystal_shatter()
		_frost.shatter(_warden.node.global_position)
		_apply_damage_and_knockback(_warden,_warden,Vector3.LEFT,Tide.REFLECT,false,false,false)
	await get_tree().create_timer(.61).timeout
	if _warden.alive and _warden.get("animator") != null:
		_warden.animator.play_idle()
	_tide.clear()
