extends "res://tools/spell_paths_verify.gd"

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
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"mine_cleared":true,"baldo_met":true,
		"act1_boss_cleared":true,"frost_arrived":true,"luna_met":true},true)
	GameState.pending_prologue_intro = false
	if not _check(not Jobs.select("baldo","rally") and not Jobs.select("luna","bind"),"unrecruited"):return
	GameState.party.baldo.recruited = true
	GameState.party.luna.recruited = true
	if not _check(Jobs.current("baldo")=="hammer" and Jobs.current("luna")=="arrow","legacy fallback"):return
	if not _check(Jobs.describe("breach").amount==6 and Jobs.describe("rally").amount==10 and Jobs.describe("snipe").amount==12 and Jobs.describe("bind").amount==0,"untrained"):return
	GameState.ensure_depths_state().merge({"lights_cut":true,"pump_drained":true,"frost_lantern_lit":true,"frost_sluice_lowered":true},true)
	GameState.flags.causeway_lit = true
	if not _check(Jobs.describe("breach").amount==8 and Jobs.describe("rally").amount==14 and Jobs.describe("snipe").amount==16 and Jobs.describe("bind").amount==6,"mastery"):return
	var stack := {"breach_bonus":8,"breach_hits":2,"thunder_mark":16}
	for bonus in [24,8,0]:
		if not _check(Focus.direct({},stack,10)==10+bonus,"two followups"):return
		Focus.consume_direct(stack)
	var sniper := {"cell":Vector2i.ZERO,"spell":"snipe","skill_pow":20,"spell_amount":16}
	if not _check(Magic.power(sniper,{"cell":Vector2i(2,1)})==20 and Magic.power(sniper,{"cell":Vector2i(2,2)})==36,"snipe boundary"):return
	var intent := Magic.take_control({"challenge":"baldo","frozen_feet":true},[{"id":"baldo","alive":false}])
	if not _check(intent.target.is_empty() and intent.rooted,"downed guard"):return
	for boss in [{"id":"warden"},{"id":"kain","is_boss":true},{"id":"valhara","is_dragon":true}]:
		if not _check(Magic.resists_control(boss),"control immune "+boss.id):return
	for pair in [["breach","snipe"],["rally","bind"]]:
		GameState.autosave_enabled = true
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
		_scene = await _arrive("act1_red_iron_town")
		await _wait_frames(36)
		pm.open_tab("skills")
		await _wait_frames(15)
		for i in 2:
			var hero: String = ["baldo","luna"][i]
			var path: String = pair[i]
			await _tap_control(_element("Hero_"+hero))
			await _wait_frames(6)
			if not _check(_element("Path_"+path)!=null,hero+" tree") or not _layout_ok():return
			await _tap_control(_element("Path_"+path))
			await _wait_frames(14)
			if not _check(GameState.get_hero_skills(hero)[0].name==Jobs.describe(path).name,"menu "+hero):return
			await _shot(path+"_menu.png")
		pm.toggle_menu()
		if not _check(GameState.load_game() and Jobs.current("baldo")==pair[0] and Jobs.current("luna")==pair[1],"loadout"):return
		if not await _lake(pair):return
	print("FRONT_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _lake(pair: Array) -> bool:
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
	_scene = await _arrive("act2_frostlake_battle")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("FrostlakeTacticsManager")
	if not await _advance_until(func():return m.state in [1,2],"ice intro"):return false
	await _wait_frames(45)
	var luna: Dictionary = m._active_unit
	var north: Dictionary = m._get_unit_at(Vector2i(3,2))
	var south: Dictionary = m._get_unit_at(Vector2i(4,3))
	if not await _move(m,Vector2i(5,4)):return false
	if not await _release(m,pair[1],north):return false
	if pair[1]=="bind" and not _check(north.alive and m._frost.faults.is_empty() and m._shatters(luna,north,true,true),"bind leaves ice and ultimate still shatters"):return false
	if not _check(m._active_unit.id=="ash","turn ash"):return false
	await _tap_control(m._btn_wait)
	await _wait_frames(22)
	var baldo: Dictionary = m._active_unit
	if not await _move(m,Vector2i(5 if pair[0]=="breach" else 6,3)):return false
	if not await _release(m,pair[0],south):return false
	await _shot(pair[0]+"_marks.png")
	if pair[0]=="breach":
		if not _check(south.get("breach_hits")==2 and south.breach_bonus==8,"two strikes"):return false
		if not await _move(m,Vector2i(7,2)):return false
		await _tap_control(m._btn_skill)
		await _wait_frames(10)
		var point := get_viewport().get_camera_3d().unproject_position(south.node.global_position+Vector3.UP*0.72)
		_touch(point,true)
		await _wait_frames(8)
		var expected := Focus.direct(m._active_unit,south,m._compute_elevation_damage(m._active_unit,south,m._active_unit.skill_pow))+10
		if not _check(m._forecast_hp_lbl.text.contains("伤害 "+str(expected)) and south.breach_hits==2,"breach follow-up preview "+m._forecast_hp_lbl.text):return false
		_touch(point,false)
		await _wait_frames(62)
		return _check(south.breach_hits==1 and m._active_unit.id=="mia","breach consumed")
	if not _check(south.get("challenge")=="baldo" and north.get("frozen_feet",false) and baldo.star_ward==14,"control placed"):return false
	var health := int(luna.hp)
	var hp := int(baldo.hp)
	for hero in ["lyra","mia"]:
		if not _check(m._active_unit.id==hero,"waiting "+hero):return false
		await _tap_control(m._btn_wait)
		await _wait_frames(7)
	for i in 220:
		if m._active_unit.id=="wraith_3":break
		await _wait_frames(1)
	print("FRONT_AI locked=",north.cell," challenger=",south.cell," guard_hit=",hp-baldo.hp," archer_hit=",health-luna.hp)
	if not _check(m._active_unit.id=="wraith_3" and north.cell==Vector2i(3,2) and not north.has("frozen_feet"),"one root"):return false
	if not _check(not south.has("challenge") and not baldo.has("star_ward") and baldo.hp==hp-1 and luna.hp==health,"guard diverted hit"):return false
	await _shot("enemy_reply.png")
	for i in 1000:
		if m.state==2 and m._active_unit.id=="luna":break
		await _wait_frames(1)
	if not _check(m.state==2 and m._active_unit.id=="luna" and not m._spell_view.is_processing(),"next turn clean"):return false
	for name_part in ["SunFeather","FrostClasp","SpellSigil"]:
		if not _check(m._vfx.find_child(name_part+"*",false,false)==null,"cleanup "+name_part):return false
	return true

func _release(m, id: String, foe: Dictionary) -> bool:
	var actor: Dictionary = m._active_unit
	if not _check(actor.get("spell")==id and actor.path_icon.resource_path.ends_with("path_"+id+".png") and not actor.knockback,"load "+id):return false
	await _settle_camera()
	await _tap_control(m._btn_skill)
	await _wait_frames(9)
	var point := get_viewport().get_camera_3d().unproject_position(foe.node.global_position+Vector3.UP*0.73)
	var before := int(foe.hp)
	var sp := int(actor.sp)
	_touch(point,true)
	await _wait_frames(10)
	var damage := Focus.direct(actor,foe,m._compute_elevation_damage(actor,foe,Magic.power(actor,foe)))+(10 if id=="snipe" else 0)
	print("FRONT_AIM ",id," at=",point," hp=",m._forecast_hp_lbl.text," effect=",m._forecast_dmg_lbl.text," expected=",damage)
	await _shot(id+"_aim.png")
	if not _check(m._spell_view.links.size()==1 and m._spell_view.links[0].unit==foe and m._forecast_hp_lbl.text.contains("伤害 "+str(damage)) and foe.hp==before and actor.sp==sp,"hold "+id):return false
	var job_pose:=preload("res://tools/JobActionProbe.gd").new(actor,id,id)
	_touch(point,false)
	for frame in 80:
		job_pose.sample(frame)
		if frame in [10,13,16,19,22]:await _shot(id+"_"+str(frame)+".png")
		if m._active_unit.id!=actor.id and m.state==2:break
		await _wait_frames(1)
	await _wait_frames(20)
	if not _check(job_pose.finished(),"job action "+id):return false
	print("FRONT_HIT ",id," damage=",before-foe.hp," sp=",sp-actor.sp)
	return _check(foe.hp==maxi(0,before-damage) and sp-actor.sp==2,"hit "+id)
