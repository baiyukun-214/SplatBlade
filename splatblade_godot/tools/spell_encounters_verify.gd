extends "res://tools/hud_verify.gd"
## Isolated encounter starts. Use battle inputs for the actions being tested.
const Jobs := preload("res://scripts/SkillPaths.gd")
const Focus := preload("res://scripts/CombatFocus.gd")

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 85
	MobileTouchOverlay._pad_bottom = 54
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	GameState.pending_prologue_intro = false
	GameState.flags.prologue_won = true
	GameState.flags.baldo_met = true
	GameState.flags.mine_cleared = true
	GameState.flags.mine_early_crews = 1
	if not _check(Jobs.select("lyra","chain") and Jobs.describe("chain").amount==14,"legacy cleared mine"):return
	var furnace = await _load_battle("act1_furnace_boss","FurnaceBossManager")
	if not furnace or not await _attack(furnace,"furnace",["ash","baldo"]):return
	GameState.flags.act1_boss_cleared = true
	GameState.flags.frost_arrived = true
	GameState.flags.luna_met = true
	GameState.flags.causeway_lit = true
	var lake = await _load_battle("act2_frostlake_battle","FrostlakeTacticsManager")
	if not lake or not await _attack(lake,"lake",["luna","ash","baldo"]):return
	for id in GameState.party:
		GameState.party[id].recruited = true
		GameState.party[id].level = 4
	GameState.flags.rift_answer = "lantern"
	GameState.flags.rift_skiff = "chime"
	GameState.flags.dragon_pact_unlocked = true
	GameState.dragon_pact_level = 1
	GameState.wilderness_encounter_mode = "dragon_boss"
	GameState.ensure_depths_state().vent_ladder_dropped = true
	if not _check(Jobs.select("lyra","brand") and Jobs.select("mia","ward"),"equip rift"):return
	var rift = await _load_battle("act_wilderness_battle","WildernessBattleManager")
	if not rift or not await _attack(rift,"rift",["ash"]):return
	var mia: Dictionary = rift._active_unit
	var sp := int(mia.sp)
	if not _check(mia.id=="mia" and mia.sp>=2 and mia.spell=="ward" and not rift._btn_dragon.disabled,"pact with ward"):return
	if not _fit(rift._btn_dragon) or not _fit(rift._btn_skill):return
	await _shot("rift_pact.png")
	await _tap_control(rift._btn_dragon)
	if not _check(rift._pact_spent and mia.sp==sp-2,"pact paid"):return
	for i in 170:
		if i==46: await _shot("rift_breath.png")
		if rift.state==2 and rift._active_unit.id=="baldo":break
		await _wait_frames(1)
	print("SPELL_PACT buff=",rift._dragon_buff_turns," spent=",rift._pact_spent," sp=",mia.sp," next=",rift._active_unit.id)
	if not _check(rift._dragon_buff_turns==2 and mia.sp==sp-1 and not rift._btn_dragon.visible and rift._active_unit.id=="baldo","pact grant and pass"):return
	print("SPELL_ENCOUNTERS_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _attack(m, tag: String, order: Array) -> bool:
	var rift := tag=="rift"
	for hero in order:
		if not _check(m._active_unit.id==hero,tag+" turn "+hero):return false
		await _tap_control(m._btn_wait)
		await _wait_frames(18)
	var lyra: Dictionary = m._active_unit
	var dest := Vector2i(6,1)
	var spell := "brand" if rift else "chain"
	if not _check(lyra.id=="lyra" and lyra.get("spell")==spell and dest in m._reachable_cells,tag+" reachable "+str(m._reachable_cells)):return false
	await _settle_camera()
	var world: Vector3 = RedIronMineBuilder.grid_to_world(dest) if rift else m._board.grid_to_world(dest)
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(world+Vector3.UP*0.14))
	await _wait_frames(50)
	if not _check(lyra.cell==dest,tag+" step "+str(lyra.cell)):return false
	await _settle_camera()
	if rift and not _check(m._trial.links.size()==2 and m._trial.knocks==2 and m._btn_dragon.is_visible_in_tree(),"rift links"):return false
	var foe: Dictionary = m._get_unit_at(Vector2i(3,1 if rift else 2))
	var point := get_viewport().get_camera_3d().unproject_position(foe.node.global_position+Vector3.UP*0.73)
	var hp := int(foe.hp)
	var focus := int(lyra.focus)
	var sp := int(lyra.sp)
	var base: int = lyra.skill_pow if rift else m._compute_elevation_damage(lyra,foe,lyra.skill_pow)
	var damage := Focus.direct(lyra,foe,base)+(10 if tag=="lake" else 0)
	await _tap_control(m._btn_skill)
	await _wait_frames(8)
	_contact(point,true,0)
	await _wait_frames(10)
	var links: Array = m._spell_view.links.duplicate()
	var preview: String = m._dock.forecast if rift else m._forecast_hp_lbl.text+" "+m._forecast_dmg_lbl.text
	print("SPELL_CROSS ",tag," pos=",point," preview=",preview," expected=",damage," links=",links.size())
	await _shot(tag+"_aim.png")
	if not _check(links.size()==(1 if rift else 3) and links[0].unit==foe and foe.hp==hp and lyra.sp==sp,tag+" hold"):return false
	if not _check(preview.contains(str(damage)),tag+" damage preview"):return false
	if rift and not _check(preview.contains("下击 +16") and preview.contains("断线"),"rift forecast"):return false
	if rift:
		var dock = m._dock
		if not _check(dock.forecast_lines.size()==2 and dock.forecast_lines[1].contains("下击 +16"),"visible mark bonus"):return false
		for line: String in dock.forecast_lines:
			var width: float = dock.Art.FACE.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,dock.FORECAST_PX).x
			if not _check(width<=dock.FORECAST_WIDTH,"forecast fits "+line):return false
	if tag=="lake" and not _check(preview.contains("碎冰 +10") and m._frost.faults.is_empty(),"fracture forecast"):return false
	var secondary := {}
	for i in range(1,links.size()):
		var other: Dictionary = links[i].unit
		secondary[other.id] = other.hp
	var job_pose:=preload("res://tools/JobActionProbe.gd").new(lyra,spell,tag)
	_contact(point,false,0)
	for i in 115:
		job_pose.sample(i)
		if i in [14,18]:await _shot(tag+"_"+str(i)+".png")
		if m.state in [1,2] and m._active_unit.id=="mia":break
		await _wait_frames(1)
	await _wait_frames(24)
	if not _check(job_pose.finished(),"job action "+tag):return false
	print("SPELL_SETTLED ",tag," damage=",hp-foe.hp," secondary=",secondary.keys()," cost=",sp-lyra.sp," next=",m._active_unit.id)
	if not _check(foe.hp==hp-damage and lyra.sp==sp-2 and lyra.focus==(focus+lyra.focus_gain)%100 and m._active_unit.id=="mia",tag+" settlement"):return false
	for i in range(1,links.size()):
		var other: Dictionary = links[i].unit
		if not _check(other.hp==secondary[other.id]-14,tag+" echo "+other.id):return false
	if tag=="lake" and not _check(m._frost.faults.size()==1 and m._frost.faults.has(foe.cell),"primary fracture only"):return false
	if rift and not _check(foe.get("thunder_mark")==16 and foe.get("severed_round")==1 and m._trial.broken and m._trial.links.is_empty(),"mark and interrupt"):return false
	await _shot(tag+"_after.png")
	return true
