extends "res://tools/party_verify.gd"

const Jobs := preload("res://scripts/SkillPaths.gd")
const Magic := preload("res://scripts/SpellCombat.gd")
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
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	if not _check(not Jobs.select("lyra","chain") and not Jobs.select("mia","rescue"),"no early choice"):return
	GameState.flags.prologue_won = true
	GameState.flags.town_arrived = true
	GameState.flags.baldo_met = true
	GameState.pending_prologue_intro = false
	if not _check(not Jobs.select("mia","chain") and not Jobs.select("lyra","ward"),"foreign path"):return
	if not _check(GameState.save_game() and GameState.load_game() and Jobs.current("lyra")=="bolt" and Jobs.current("mia")=="heal","old party defaults"):return
	GameState.party.lyra.battle_path = "future"
	if not _check(Jobs.current("lyra")=="bolt","future path"):return
	if not _check(Jobs.describe("ward").amount==10 and Jobs.describe("chain").amount==10 and Jobs.describe("rescue").amount==24 and Jobs.describe("brand").amount==12,"base effects"):return
	var st := GameState.ensure_depths_state()
	st.bridge_lowered = true
	st.pipe_answered = true
	st.vent_ladder_dropped = true
	st.tool_chest_opened = true
	if not _check(Jobs.describe("ward").amount==14 and Jobs.describe("chain").amount==14 and Jobs.describe("rescue").amount==30 and Jobs.describe("brand").amount==16,"trained effects"):return
	var caster := {"skill_pow":21,"spell":"rescue","spell_amount":30}
	if not _check(Magic.power(caster,{"hp":40,"max_hp":80})==51 and Magic.power(caster,{"hp":41,"max_hp":80})==21,"half health boundary"):return
	var warded := {"star_ward":14,"armor":1}
	if not _check(Focus.direct({},warded,10)==1 and Focus.direct({},warded,26)==11 and warded.star_ward==14,"pure shield preview"):return
	Focus.consume_direct(warded)
	if not _check(Focus.direct({},warded,26)==25,"ward spent once"):return
	for pair in [["chain","ward"],["brand","rescue"]]:
		GameState.autosave_enabled = true
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
		_scene = await _arrive("act1_red_iron_town")
		await _wait_frames(36)
		pm.open_tab("skills")
		await _wait_frames(15)
		var gold := GameState.gold
		for i in 2:
			var hero: String = ["lyra","mia"][i]
			var choice: String = pair[i]
			await _tap_control(_element("Hero_"+hero))
			await _wait_frames(6)
			if not _check(_element("Path_"+choice)!=null,hero+" tree"):return
			if not _layout_ok():return
			if pair[0]=="brand":
				await _tap_control(_element("Path_"+str(Jobs.TREES[hero][0])))
				await _wait_frames(10)
				if not _check(Jobs.current(hero)==Jobs.TREES[hero][0],"revert "+hero):return
			await _tap_control(_element("Path_"+choice))
			await _wait_frames(16)
			if not _check(Jobs.current(hero)==choice and GameState.gold==gold and GameState.get_hero_skills(hero)[0].name==Jobs.describe(choice).name,hero+" selected"):return
			await _shot(choice+"_menu.png")
		pm.toggle_menu()
		if not _check(GameState.load_game() and Jobs.current("lyra")==pair[0] and Jobs.current("mia")==pair[1],"both choices saved"):return
		if not await _rescue(pair):return
	print("SPELL_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if _failures == 0 else 1)

func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = 0
	event.pressed = down
	get_viewport().push_input(event,true)

func _move(m, cell: Vector2i) -> bool:
	var actor: Dictionary = m._active_unit
	if not _check(cell in m._reachable_cells,"legal "+actor.id+" "+str(cell)):return false
	await _settle_camera()
	var point := get_viewport().get_camera_3d().unproject_position(m._board.grid_to_world(cell)+Vector3.UP*0.14)
	await _tap_screen(point)
	await _wait_frames(50)
	return _check(actor.cell==cell,"land "+actor.id+" "+str(actor.cell))

func _rescue(pair: Array) -> bool:
	GameState.pending_act1_battle = "act1_mine_rescue"
	GameState.depths_state.rescue_entry = ""
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
	_scene = await _arrive("act1_red_iron_mine")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("ElevationTacticsManager")
	if not await _advance_until(func():return m.state in [1,2],"rescue intro"):return false
	await _wait_frames(38)
	var ash: Dictionary = m._active_unit
	if not _check(ash.cell==Vector2i(7,3),"center entry"):return false
	await _tap_control(m._btn_wait)
	await _wait_frames(20)
	var baldo: Dictionary = m._active_unit
	if not await _move(m,Vector2i(7,4)):return false
	await _tap_control(m._btn_wait)
	await _wait_frames(22)
	var lyra: Dictionary = m._active_unit
	if not await _move(m,Vector2i(5,2)):return false
	var target: Dictionary = m._get_unit_at(Vector2i(3,2))
	var focus_before := int(lyra.focus)
	if not await _cast(m,pair[0],target):return false
	if not _check(lyra.focus==(focus_before+lyra.focus_gain)%100,"one focus change"):return false
	if pair[0]=="brand":
		if not _check(target.get("thunder_mark",0)==16,"mark placed"):return false
		var unmarked := target.duplicate()
		unmarked.erase("thunder_mark")
		var base: int = m._compute_elevation_damage(lyra,target,lyra.atk_dmg)
		var amount := Focus.direct(lyra,target,base)
		if not _check(amount==Focus.direct(lyra,unmarked,base)+16 and target.has("thunder_mark"),"next direct preview"):return false
		await _shot("brand_mark.png")
		# Isolate the next strike on the same board; this extra probe bypasses turn order.
		var old := int(target.hp)
		await m._execute_action(lyra,target,false)
		if not _check(target.hp==maxi(0,old-amount) and not target.has("thunder_mark"),"mark consumed by normal hit"):return false
		await _wait_frames(2)
		if not _check(not m._spell_view.is_processing(),"stop drawing spent mark"):return false
	var mia: Dictionary = m._active_unit
	baldo.hp = 25
	m._update_hp_bar(baldo)
	if not await _cast(m,pair[1],baldo):return false
	if pair[1]=="ward":
		if not _check(ash.get("star_ward")==14 and baldo.get("star_ward")==14 and mia.get("star_ward")==14 and not lyra.has("star_ward"),"cross covers 3"):return false
	for i in 1150:
		if m.state in [1,2] and m._active_unit.id=="ash": break
		await _wait_frames(1)
	if not _check(m.state in [1,2] and m._active_unit.id=="ash","enemy phase returned control"):return false
	if not _check(m._vfx.find_child("SpellSigil*",false,false)==null,"spell cleanup"):return false
	await _shot(pair[1]+"_round2.png")
	return true

func _cast(m, id: String, target: Dictionary) -> bool:
	var actor: Dictionary = m._active_unit
	if not _check(actor.get("spell","")==id and actor.sp>=2,"equipped "+id):return false
	if not _check(actor.path_icon.resource_path=="res://assets/icons/path_"+id+".png" and m._dock._images.skill==actor.path_icon,"distinct dock icon "+id):return false
	await _settle_camera()
	await _tap_control(m._btn_skill)
	await _wait_frames(8)
	var point := get_viewport().get_camera_3d().unproject_position(target.node.global_position+Vector3.UP*0.65)
	var before := int(target.hp)
	var sp := int(actor.sp)
	_touch(point,true)
	await _wait_frames(10)
	var plan: Array = m._spell_view.links.duplicate()
	print("SPELL_AIM ",id," at=",point," cell=",m._hovered_cell," preview=",m._forecast_dmg_lbl.text," links=",plan.size())
	var count := 3 if id in ["chain","ward"] else 1
	if not _check(plan.size()==count and plan[0].unit.id==target.id and target.hp==before and actor.sp==sp,"hold preview "+id):return false
	var base := Magic.power(actor,target)
	var delta := mini(base,target.max_hp-before) if actor.is_heal else -Focus.direct(actor,target,m._compute_elevation_damage(actor,target,base))
	if not _check(m._forecast_dmg_lbl.text.contains(str(absi(delta))),"forecast "+id):return false
	if id=="ward" and not _check(m._forecast_dmg_lbl.text.contains("护3人 −14"),"show shield strength"):return false
	var neighbors := {}
	for i in range(1,plan.size()):
		var u: Dictionary = plan[i].unit
		if not _check(not neighbors.has(u.id) and u.id!=target.id,"no repeats"):return false
		neighbors[u.id] = u.hp
	await _shot(id+"_aim.png")
	var job_pose:=preload("res://tools/JobActionProbe.gd").new(actor,id,id)
	_touch(point,false)
	for frame in 32:
		job_pose.sample(frame)
		if frame in [11,14,17,21]:
			await _shot(id+"_"+str(frame)+".png")
		await _wait_frames(1)
	if not _check(job_pose.finished(),"job action "+id):return false
	print("SPELL_HIT ",id," delta=",target.hp-before," expected=",delta," cost=",sp-actor.sp," others=",neighbors.keys())
	if not _check(target.hp-before==delta and sp-actor.sp==2 and m._spell_view.links.is_empty(),"settle "+id):return false
	for i in range(1,plan.size()):
		var u: Dictionary = plan[i].unit
		if not _check(u.hp==neighbors[u.id]-(14 if id=="chain" else 0),"secondary "+u.id):return false
	return true
