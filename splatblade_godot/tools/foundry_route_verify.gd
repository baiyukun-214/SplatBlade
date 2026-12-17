extends "res://tools/mobile_walk_verify.gd"
## Isolated mobile run. Only seed the lookout. Both encounters use the route
## planner from bridge_route, translating its commands into actual touch events.
const Paths := preload("res://scripts/SkillPaths.gd")
const Tray := preload("res://scripts/ShiftTagPanel.gd")
const Shaft := preload("res://scripts/RedIronDepthsBuilder.gd")
var combat
var wide: bool
var manual: String
var chosen: String
var dialogue_taps := 0
var impact_seen := false
var boss_save: Dictionary
var victory_save: Dictionary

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
	MobileTouchOverlay._pad_left = 85.
	MobileTouchOverlay._pad_right = 65.
	MobileTouchOverlay._pad_bottom = 54.
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	wide = get_viewport().get_visible_rect().size.x > 1500
	crews_goal = 2 if wide else 1
	chosen = "chain" if wide else "brand"
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"baldo_met":true},true)
	GameState.begin_depths_run("cage_lookout")
	var st := GameState.ensure_depths_state()
	st.fork_seen = true
	st.pipe_answered = true
	st.patrol_diverted = wide
	st.pump_drained = true
	await area("act1_red_iron_depths")
	if not _check(GameState.save_game(),"manual at lookout"):return
	manual = FileAccess.get_sha256(GameState.SAVE_PATH)
	if not await _gate(false) or not await _town() or not await _gate(true):return
	if not await _lake() or not await _resume():return
	if not _check(manual == FileAccess.get_sha256(GameState.SAVE_PATH),"manual unchanged"):return
	if not _check(not clipped and failures==0,"all walks on ground"):return
	_hero = null
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	print("FOUNDRY_DONE checks=",checks," touches=",_taps," failures=",_failures)
	get_tree().quit(_failures)

func _save() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))

func _gate(boss: bool) -> bool:
	var c := _scene.get_node("RedIronDepthsController") as RedIronDepthsController
	if boss:
		if not _check(_hero.global_position.distance_to(Shaft.ENTRY_POSITIONS.shift_office)<.35,"office landing"):return false
		await steer(15.12,14.48)
	if not _check(c._nearest_poi==("furnace_gate" if boss else "cage_gate"),"gate "+c._nearest_poi):return false
	await _tap_control(c._field.prompt)
	await _wait_frames(18)
	var prep := c._prep_card
	if not _check(prep.visible and prep.is_armed(),"gate armed"):return false
	if boss:
		if not _check(prep._support_lbl.text.contains("两班矿工" if wide else "南笼矿工"),"support"):return false
	elif wide:
		await _tap_control(prep._routes[1])
	var route := prep._entry
	if boss:
		await _tap_control(prep.btn_prep)
		await _wait_frames(12)
		if not _check(PartyMenuOverlay._active_tab=="equip" and not _hero.input_enabled,"open equipment"):return false
		await _menu("Close")
		if not _check(prep.visible and not _hero.input_enabled,"equipment returns to card"):return false
	await _tap_control(prep.btn_skills)
	await _wait_frames(12)
	if not _check(PartyMenuOverlay._is_open and PartyMenuOverlay._active_tab=="skills" and not _hero.input_enabled,"tree only"):return false
	if boss:
		await _menu("Hero_lyra")
		await _menu("FormToggle")
		await _menu("Form_"+chosen)
		if not _check(Paths.active_form("lyra")==Paths.FORMS[chosen],"form equipped"):return false
		await _shot("specialist.png")
	else:
		if not _check(not Paths.advanced(),"second tier locked"):return false
	await _menu("Close",0)
	if not _check(prep.visible and not prep.is_armed() and prep._entry==route,"return guard and entry"):return false
	await _tap_control(prep.btn_enter)
	if not _check(prep.visible and not _hero.input_enabled,"no tap through"):return false
	await _wait_frames(12)
	if not boss and wide:await _tap_control(prep._routes[0])
	await _shot("furnace_gate.png" if boss else "lookout.png")
	await _tap_control(prep.btn_enter)
	_hero = null
	_scene = await _arrive("act1_furnace_boss" if boss else "act1_red_iron_mine")
	if not _scene:return false
	combat = _scene.get_node("FurnaceBossManager" if boss else "ElevationTacticsManager")
	# Simulate a periodic autosave while the party is unavailable.
	GameState.auto_save("定时自动存档",true)
	var current := _save()
	var at: Vector3 = Shaft.ENTRY_POSITIONS["shift_office" if boss else "cage_lookout"]
	if not _check(current.current_scene.ends_with("act1_red_iron_depths.tscn") and current.hero_pos.size()==3 and Vector3(current.hero_pos[0],current.hero_pos[1],current.hero_pos[2]).distance_to(at)<.05,"battle save at "+str(at)):return false
	if boss:
		boss_save = current
		if not _check(boss_save.party.lyra.specialization==Paths.FORMS[chosen],"battle specialization"):return false
	print("FOUNDRY_ENTER boss=",boss," resume=",current.hero_pos," path=",Paths.active_form("lyra"))
	if not await _play_works(boss):return false
	return _check(GameState.battle_return_scene.is_empty(),"clear retreat after victory")

func _menu(id: String, frames := 6) -> void:
	await _tap_control(PartyMenuOverlay._page.find_child(id,true,false))
	if frames>0:await _wait_frames(frames)

func _town() -> bool:
	_scene = await _arrive("act1_red_iron_town")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	var town = _scene.get_node("TownNpcController")
	await _wait_frames(38)
	if not _check(GameState.get_active_objective().contains("归班牌") and _save().flags.mine_first_lift==("north" if wide else "south"),"first cage and west forge"):return false
	await steer(0,.27)
	await steer(-5.9,.27)
	if not _check(town._near_cart,"west forge"):return false
	var hp := GameState.get_hero_max_hp("baldo")
	var atk := GameState.get_hero_atk("baldo")
	for i: int in ([-1,0,1] if wide else [-1,1,0]):
		await _tap_control(town._field.prompt)
		await _wait_frames(29)
		var panel = town._ui_layer.get_node_or_null("ShiftTagPanel")
		if not _check(panel!=null and not _hero.input_enabled,"forge panel"):return false
		if i<0:
			if not _check(Tray.crew_reply().contains("北笼" if wide else "南笼"),"crew line"):return false
			await _shot("shift.png")
			await _tap_control(panel.cancel)
			await _wait_frames(20)
			if not _check(_hero.input_enabled and GameState.shift_tag()=="","keep empty"):return false
			continue
		await _tap_control(panel.choices[i])
		await _wait_frames(32)
		var face: String = GameState.SHIFT_FACES[i]
		var save := _save()
		if not _check(save.party.baldo.equipped.relic==face and save.owned_equipment.count(face)==1 and GameState.SHIFT_FACES[1-i] not in save.owned_equipment,"only one face"):return false
		if not _check(GameState.get_hero_max_hp("baldo")==hp+18*(1-i) and GameState.get_hero_atk("baldo")==atk+5*i,"replace stats"):return false
		print("FOUNDRY_FACE ",face," HP=",GameState.get_hero_max_hp("baldo")," ATK=",GameState.get_hero_atk("baldo"))
	if not _check(not GameState.get_active_objective().contains("归班牌"),"forge complete"):return false
	await steer(3.83,.27)
	await steer(3.83,-1.91)
	if not _check(town._near_lift,"at lift"):return false
	for action in ["LiftCancel","LiftShiftOffice"]:
		await _tap_control(town._field.prompt)
		await _wait_frames(17)
		var box = town._ui_layer.get_node_or_null("LiftChoiceOverlay")
		if not _check(box!=null and GameState.exploration_blocked(),"lift modal"):return false
		await _shot("lift.png")
		await _tap_control(box.find_child(action,true,false))
		await _wait_frames(17)
		if action=="LiftCancel" and not _check(_hero.input_enabled and not GameState.exploration_blocked(),"lift cancel"):return false
	_hero = null
	_scene = await _arrive("act1_red_iron_depths")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(21)
	return true

func _key(code: Key) -> void:
	if code==KEY_ENTER:
		dialogue_taps += 1
		if dialogue_taps>210:
			_check(false,"dialogue not advancing "+str(_story._phase))
			return
		await _tap_screen(get_viewport().get_visible_rect().size*Vector2(.53,.73))
		return
	var button: Button
	match code:
		KEY_V:button = combat._orders.bell
		KEY_2:button = combat._btn_attack
		KEY_3:button = combat._btn_skill
		KEY_4:button = combat._btn_wait
		KEY_5:button = combat._btn_ult
	if not _check(button!=null and button.is_visible_in_tree(),"available touch command "+str(code)):return
	await _tap_control(button)
	await _wait_frames(4)

func _grid_key(mgr, cell: Vector2i, _rift:=false) -> void:
	await _settle_camera()
	var target: bool = mgr.state==3
	var point: Vector3 = mgr._board.grid_to_world(cell)+Vector3.UP*.14
	if target:point = mgr._get_unit_at(cell).node.global_position+Vector3.UP*.74
	var snap: bool = not impact_seen and target and mgr._active_skill_mode=="skill" and mgr._active_unit.get("spell","") in ["storm","glyph"]
	if snap:
		impact_seen = true
		await _shot("aim.png")
	var at := get_viewport().get_camera_3d().unproject_position(point)
	await _tap_screen(at)
	if not (mgr.state in [4,5,6]):
		await _shot("miss.png")
		_check(false,"miss "+str(cell)+" at "+str(at)+" state "+str(mgr.state))

	if snap:
		await _wait_frames(4)
		await _shot("charge.png")
		await _wait_frames(7)
		await _shot("strike.png")
		await _wait_frames(6)
		await _shot("echoes.png")

func _shot(filename: String) -> void:
	if filename in ["mine_win.png","furnace_win.png"]:
		var won := filename=="furnace_win.png"
		var save := _save()
		var scene := "act2_frostlake_village.tscn" if won else "act1_red_iron_town.tscn"
		if not _check(save.current_scene.ends_with(scene) and save.hero_pos.is_empty(),"post-battle destination"):return
		if won:
			if not _check(impact_seen,"used Lyra specialization during the fight"):return
			victory_save = save
			if not _check(combat._boss_phase==2 and save.flags.act1_boss_cleared and save.flags.kain_counter=="valve","phase and intervention "+str(save.flags.kain_counter)):return
		print("FOUNDRY_WIN ",scene," gold=",save.gold)
	await super._shot(filename)

func _lake() -> bool:
	_scene = await _arrive("act2_frostlake_village")
	if not _scene:return false
	_story = _scene.get_node("StoryDialogueManager")
	_hero = _scene.get_node("Party/HeroAsh")
	var village = _scene.get_node("FrostlakeNpcController")
	if not await _advance_until(func():return _story._phase==2,"arrival dialogue"):return false
	await _wait_frames(46)
	var line := _story._full_text
	if not _check(line.contains("还烫着" if wide else "九盏灯"),"tag line "+line):return false
	await _shot("echo.png")
	if not await _advance_until(func():return GameState.flags.get("frost_arrived",false) and _hero.input_enabled,"arrival"):return false
	await _wait_frames(22)
	await steer(3.18,2.4)
	await steer(3.18,-.25)
	if not _check(village._nearest_npc.get("id","")=="luna","ranger"):return false
	await _tap_control(village._field.prompt)
	await _wait_frames(35)
	await _shot("luna.png")
	if not await _advance_until(func():return GameState.flags.get("luna_met",false) and _hero.input_enabled,"meet Luna"):return false
	await _wait_frames(25)
	await _shot("village.png")
	print("FOUNDRY_LAKE ",line," goal=",GameState.get_active_objective())
	return _check(_save().flags.luna_met and GameState.get_active_objective().contains("听冰台"),"next objective")

func _resume() -> bool:
	# Replay the actual snapshot from the arena only after the uninterrupted run.
	for data in [boss_save,victory_save]:
		var f := FileAccess.open(GameState.AUTOSAVE_PATH,FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		if not _check(GameState.load_game() and Paths.active_form("lyra")==Paths.FORMS[chosen],"restore specialization"):return false
		var dest := GameState.get_safe_resume_scene()
		print("FOUNDRY_RESUME ",dest," gold=",GameState.gold)
		if data.flags.get("act1_boss_cleared",false):
			if not _check(dest.ends_with("act2_frostlake_village.tscn") and GameState.gold==int(boss_save.gold)+600,"one reward"):return false
			GameState.current_scene = "res://scenes/world/act1_furnace_boss.tscn"
			return _check(GameState.get_safe_resume_scene()==dest,"legacy victory")
		if not _check(dest.ends_with("act1_red_iron_depths.tscn"),"restore office"):return false
		await area(dest.get_file().get_basename())
		if not _check(_hero.global_position.distance_to(Shaft.ENTRY_POSITIONS.shift_office)<.35,"loaded at office"):return false
	return false
