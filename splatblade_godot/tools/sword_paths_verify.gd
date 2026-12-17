extends "res://tools/party_verify.gd"

const Paths := preload("res://scripts/SwordPaths.gd")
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
	if not _check(not Paths.select("ember") and not Paths.select("unknown"),"lock before prologue"):return
	GameState.flags.prologue_won = true
	GameState.flags.town_arrived = true
	GameState.flags.baldo_met = true
	GameState.pending_prologue_intro = false
	GameState.party.ash.erase("sword_path")
	if not _check(GameState.save_game() and GameState.load_game() and Paths.current()=="star","legacy save"):return
	GameState.party.ash.sword_path = "future"
	if not _check(Paths.current()=="star","unknown path fallback"):return
	if not _check(Paths.describe("gale").bonus==0 and Paths.describe("ember").restore==10,"untrained"):return
	var test := {"hp":60,"max_hp":62,"restore":16}
	if not _check(Paths.recovery(test)==2,"cap recovery"):return
	GameState.autosave_enabled = true
	for id: String in ["gale","ember"]:
		GameState.ensure_depths_state().roster_read = true
		GameState.depths_state.fitter_safe = true
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
		_scene = await _arrive("act1_red_iron_town")
		await _wait_frames(36)
		pm.open_tab("skills")
		await _wait_frames(14)
		if not _check(pm._is_open and _element("Path_"+id)!=null,"tree visible "+id):return
		if not _layout_ok():return
		if id=="ember":
			await _tap_control(_element("Path_star"))
			await _wait_frames(8)
			if not _check(Paths.current()=="star","revert to push"):return
		var coins := GameState.gold
		await _tap_control(_element("Path_"+id))
		await _wait_frames(22)
		if not _check(pm._masthead.get_line_count()==1,"save notice fits"):return
		if not _check(Paths.current()==id and GameState.gold==coins,"free change "+id):return
		await _shot(id+"_tree.png")
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
		if not _check(saved.party.ash.sword_path==id,"save "+id):return
		pm.toggle_menu()
		if not _check(GameState.load_game() and Paths.current()==id,"load "+id):return
		GameState.autosave_enabled = true
		if not await _fight(id):return
	print("SWORD_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0 if _failures == 0 else 1)

func _fight(id: String) -> bool:
	GameState.pending_act1_battle = "act1_mine_rescue"
	GameState.depths_state.rescue_entry = ""
	GameState.depths_state.pump_drained = false
	GameState.depths_state.patrol_diverted = false
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
	_scene = await _arrive("act1_red_iron_mine")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("ElevationTacticsManager")
	if not await _advance_until(func(): return m.state in [1,2], "rescue " + id): return false
	await _wait_frames(37)
	await _settle_camera()
	var a: Dictionary = m._active_unit
	var target: Dictionary = m._get_unit_at(Vector2i(4,3))
	if not _check(a.id=="ash" and a.cell==Vector2i(7,3) and a.skill_name==Paths.describe(id).name and not a.knockback and a.skill_pow==a.atk_dmg+4,"spawn "+id+" "+str(a.cell)):return false
	if id == "ember":
		a.hp -= 24 # Set up a wounded hero. Normal movement and target selection from here.
		m._update_hp_bar(a)
		if m.state == 1:
			await _tap_control(m._btn_move)
		var move := Vector2i(5,3)
		if not _check(move in m._reachable_cells,"legal melee approach"):return false
		await _tap_screen(get_viewport().get_camera_3d().unproject_position(RedIronMineBuilder.grid_to_world(move)+Vector3.UP*0.14))
		await _wait_frames(56)
		if not _check(a.cell==move,"melee approach landed"):return false
	await _tap_control(m._btn_skill)
	await _wait_frames(6)
	if not _check(target.cell in m._targetable_cells and a.skill_range==Paths.describe(id).range and m._active_skill_mode=="skill","range "+id):return false
	var expected := Focus.direct(a,target,m._compute_elevation_damage(a,target,a.skill_pow))
	m._update_forecast_card(target.cell)
	if not _check(m._forecast_dmg_lbl.text.contains(str(expected)), "preview "+id):return false
	if id == "ember" and not _check(m._forecast_dmg_lbl.text.contains("自疗 +16"),"recovery preview"):return false
	await _shot(id+"_aim.png")
	var hp := int(a.hp)
	var sp := int(a.sp)
	var job_pose:=preload("res://tools/JobActionProbe.gd").new(a,id,id)
	var old := int(target.hp)
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(target.node.global_position+Vector3.UP*0.64))
	for i in 44:
		job_pose.sample(i)
		if i in [7,10,13,16,21]:
			await _shot(id+"_"+str(i)+".png")
		await _wait_frames(1)
	if not _check(job_pose.finished(),"job action "+id):return false
	print("SWORD_ACTION ",id," range=",a.skill_range," hp_gain=",a.hp-hp," damage=",old-target.hp," expected=",expected," cost=",sp-a.sp," cell=",target.cell)
	if not _check(old-target.hp==expected and a.hp-hp==Paths.describe(id).restore and sp-a.sp==2 and target.cell==Vector2i(4,3),"settlement "+id):return false
	if not _check(m._vfx.find_child("Sword*",false,false)==null,"ribbon cleanup "+id):return false
	return true
