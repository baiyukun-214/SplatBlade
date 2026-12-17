extends "res://tools/foundry_route_verify.gd"
## Start the day after meeting Luna. All navigation, interactions and the
## Warden encounter are driven by touch. Do not load in a player's project.
const Passage := preload("res://scripts/IcePassage.gd")
const Builder := preload("res://scripts/FrostlakeUnderbridgeBuilder.gd")
var below: FrostlakeUnderbridgeController
var village: FrostlakeNpcController
var wave_seen := false
var fault_spent := false
var old_gold: int
var ridge_save: Dictionary

func _setup_village() -> bool:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return false
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = 1.45
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85.
	MobileTouchOverlay._pad_right = 65.
	MobileTouchOverlay._pad_bottom = 54.
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	wide = get_viewport().get_visible_rect().size.x>1500
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"baldo_met":true,"mine_cleared":true,"act1_boss_cleared":true,"frost_arrived":true,"luna_met":true},true)
	GameState.grant_battle_rewards(280,380,true)
	GameState.grant_battle_rewards(420,600,true)
	old_gold = GameState.gold
	light_road = false
	lake_tone = "echo" if wide else "harbor"
	await area("act2_frostlake_village")
	if not _check(GameState.save_game(),"manual"):return false
	manual = FileAccess.get_sha256(GameState.SAVE_PATH)
	return true

func _ready() -> void:
	if not await _setup_village():return
	if not await _enter() or not await _cave():return
	if OS.get_environment("ICE_REVISIT")=="1" and not await _revisit():return
	if not await _battle() or not await _return_home():return
	if not _check(not clipped and failures==0,"walk and followers"):return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==manual,"manual unchanged"):return
	if not _check(GameState.load_game() and GameState.flags.lake_note_claimed and Passage.read_chart()==wide,"load postscript"):return
	if not await _resume_ice():return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==manual,"manual after recovery"):return
	_hero = null
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	print("ICE_PASSAGE_DONE checks=",checks," taps=",_taps," failures=",_failures)
	get_tree().quit(_failures)

func _enter() -> bool:
	village = _scene.get_node("FrostlakeNpcController")
	await steer(6.45,2.34)
	await steer(6.45,-2.37)
	if not _check(village._can_tune,"tuning"):return false
	await _tap_control(village._field.prompt)
	await _wait_frames(20)
	var panel = village._ui_layer.get_node_or_null("IceTuning")
	if not _check(panel!=null,"tuning panel"):return false
	await _tap_control(panel.choices[1 if wide else 0])
	await _wait_frames(36)
	if not _check(GameState.flags.lake_tone==lake_tone,"tuned"):return false
	await steer(6.45,.86)
	await steer(11.41,.86)
	await steer(11.41,-1.33)
	if not _check(village._near_underbridge,"stairs"):return false
	await _tap_control(village._field.prompt)
	_hero = null
	_scene = await _arrive("act2_frostlake_underbridge")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	below = _scene.get_node("FrostlakeUnderbridgeController")
	await _wait_frames(26)
	return true

func _action(key: String, frames := 22) -> bool:
	var live: String = below._active_action.get("type","")
	if not _check(live==key and below._field.prompt.visible,"expected "+key+" got "+live):return false
	await _tap_control(below._field.prompt)
	await _wait_frames(frames)
	return true

func _cave() -> bool:
	for obstacle: Vector3 in Builder.FIXTURES:
		if not _check(not Builder.is_walkable(Vector3(obstacle.x,0,obstacle.z)),"fixture"):return false
	await steer(-7.72,.52)
	if not await _action("beacon"):return false
	await _shot("lamp.png")
	await steer(1.03,.46)
	if not _check(not below._fisherman_node.visible and not below._sunken_cache_node.visible and not Builder.is_walkable(Vector3(0,0,-7)),"flooded"):return false
	await _shot("high.png")
	if not await _action("sluice",18):return false
	await _shot("drain.png")
	await _wait_frames(52)
	if not _check(_hero.input_enabled and below._fisherman_node.visible and Builder.is_walkable(Vector3(0,0,-7)),"dry"):return false
	await _shot("low.png")
	await steer(1.03,-5.85)
	await steer(-.16,-7.48)
	await _shot("cave.png")
	if not await _action("cavern_choice"):return false
	await _shot("choice.png")
	await _tap_control(below._choice_panel.find_child("CancelChoice",true,false))
	await _wait_frames(13)
	if not _check(Passage.choice().is_empty() and _hero.input_enabled,"cancel"):return false
	if not await _action("cavern_choice"):return false
	await _tap_control(below._choice_panel.find_child("ChooseTreasure" if wide else "ChooseEscort",true,false))
	await _wait_frames(30)
	if not _check(GameState.gold==old_gold+(220 if wide else 160) and Passage.choice()==("treasure" if wide else "escort"),"reward"):return false
	if not _check(not Builder.is_walkable(Passage.BELL+Vector3.LEFT),"spine locked"):return false
	if wide:
		await steer(4.99,-7.52)
		await steer(4.99,-8.69)
		if not await _action("chart"):return false
		ridge_save = _save()
		await _shot("spine.png")
		await steer(9.87,-8.69)
		if not await _action("rubbing"):return false
		await _shot("bell.png")
		if not _check(not below._builder.get_node("Canopy").visible,"roof cutaway"):return false
		if not _check(_save().depths_state.frost_rubbing and below._active_action.is_empty(),"one rubbing"):return false
		await steer(4.88,-8.69)
		await steer(4.88,-5.72)
	else:
		await steer(-3.20,-7.11)
		if not await _action("vein"):return false
		if not _check(not below._veins[0].root.get_node("Crystals").visible,"ore harvested"):return false
		await steer(-3.20,-5.72)
	await steer(1.03,-5.72)
	await steer(1.03,.52)
	await steer(7.6,.52)
	var vials := GameState.get_item_count("stardew_vial")
	await _shot("drift.png")
	if not await _action("drift_chest"):return false
	if not _check(GameState.get_item_count("stardew_vial")==vials+1 and below._drift_chest_node.get_node("Hull/Lid").rotation.x < -1.,"open chest"):return false
	await steer(9.6,.52)
	if not _check(below._builder.get_node("Canopy").visible,"roof restored"):return false
	await _shot("east.png")
	if not wide:
		await steer(9.65,-.91)
		if not await _action("fisherman_chat"):return false
		await steer(9.65,.46)
	await steer(12.02,.43)
	await steer(12.02,-.98)
	if not await _action("boss_gate"):return false
	var prep := below._boss_prep
	if not _check(prep._party_lbl.text.contains("5 人") and not GameState.party.luna.recruited,"guest count"):return false
	await _tap_control(prep.btn_skills)
	await _wait_frames(12)
	await _menu("Hero_luna")
	await _menu("FormToggle")
	await _menu("Form_snipe")
	await _shot("guest.png")
	if not _check(Paths.active_form("luna")=="pierce" and not GameState.party.luna.recruited,"guest skill"):return false
	await _menu("Close")
	await _wait_frames(12)
	await _shot("prep.png")
	if not _check(not GameState._toast_layer.visible,"save notice kept on card"):return false
	if not _check(below._boss_prep.visible and below._boss_prep._support_lbl.text.contains(Passage.support()),"aid"):return false
	print("ICE_PASSAGE_CHOICE ",Passage.choice()," ",Passage.support()," gold=",GameState.gold)
	return true

func _revisit() -> bool:
	var trip := int(GameState.depths_state.frost_run_id)
	var gold := GameState.gold
	var vials := GameState.get_item_count("stardew_vial")
	var support := Passage.support()
	await _tap_control(below._boss_prep.btn_cancel)
	await _wait_frames(15)
	await steer(12.02,.49)
	await steer(11.18,1.19)
	await _shot("ladder.png")
	if wide:
		if not _check(below._builder._shortcut_ladder.scale.y<.3,"stowed ladder"):return false
		if not await _action("shortcut",34):return false
		await _shot("lowered.png")
	if not _check(below._builder._shortcut_ladder.scale.y>.99 and _save().depths_state.frost_shortcut_open,"ladder unlocked"):return false
	if not await _action("shortcut",0):return false
	_hero = null
	_scene = await _arrive("act2_frostlake_village")
	if not _scene:return false
	village = _scene.get_node("FrostlakeNpcController")
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(26)
	print("ICE_PIER ",_hero.global_position," ",_save().hero_pos)
	if not _check(village._near_underbridge and absf(_save().hero_pos[0]-11.4)<.12,"land at stairs"):return false
	await _shot("pier.png")
	await steer(11.28,-3.60)
	if not _check(village._nearest_npc.get("id","")=="torin" and village._field.prompt.visible,"Torin"):return false
	await _tap_control(village._field.prompt)
	await _wait_frames(18)
	print("ICE_TORIN ",village._field._message)
	await _shot("torin.png")
	if not _check(village._field._message.contains("裂痕" if wide else "第二列"),"Torin hint"):return false
	await steer(11.39,-1.32)
	if not _check(village._near_underbridge,"shortcut return"):return false
	await _tap_control(village._field.prompt)
	_hero = null
	_scene = await _arrive("act2_frostlake_underbridge")
	if not _scene:return false
	below = _scene.get_node("FrostlakeUnderbridgeController")
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(25)
	await _shot("return_east.png")
	if not _check(_hero.global_position.distance_to(Vector3(9.8,.45,.4))<.28 and GameState.get_active_objective().contains("浮梯"),"shortcut destination"):return false
	if not _check(trip+1==GameState.depths_state.frost_run_id and GameState.depths_state.frost_harvested_nodes.is_empty(),"ore renewed"):return false
	if not _check(GameState.gold==gold and GameState.get_item_count("stardew_vial")==vials and below._drift_chest_node.get_node("Hull/Lid").rotation.x < -1.,"revisit no reward"):return false
	if not _check(Paths.active_form("luna")=="pierce" and not GameState.party.luna.recruited,"guest loadout after return"):return false
	await steer(12.02,.43)
	await steer(12.02,-.98)
	if not await _action("boss_gate"):return false
	print("ICE_REVISIT ",trip," -> ",GameState.depths_state.frost_run_id," ",Paths.active_form("luna")," ",support)
	return _check(below._boss_prep.visible and below._boss_prep._support_lbl.text.contains(support),"support retained")

func _battle() -> bool:
	await _tap_control(below._boss_prep.btn_enter)
	_hero = null
	_scene = await _arrive("act2_frostlake_battle")
	if not _scene:return false
	combat = _scene.get_node("FrostlakeTacticsManager")
	if not _check(GameState._toast_layer.visible,"return to game notices"):return false
	_story = _scene.get_node("StoryDialogueManager")
	if not await _advance_until(func():return _story._phase==2,"battle dialogue"):return false
	if not _check(_story._full_text.contains("拓片" if wide else "红缆"),"battle response"):return false
	if not _check(combat._units[0].get("spell","")=="pierce","guest carries skill"):return false
	GameState.auto_save("定时自动存档",true)
	boss_save = _save()
	if not _check(_save().hero_pos.size()==3 and _save().current_scene.ends_with("act2_frostlake_underbridge.tscn"),"sanctuary save"):return false
	if not await _ice_fight():return false
	return _check(GameState.battle_return_scene.is_empty() and (fault_spent if wide else wave_seen),"branch spent")

func _key(code: Key) -> void:
	if code!=KEY_ENTER and is_instance_valid(combat) and not wave_seen and combat._tide.number==2:
		wave_seen = true
		if not wide:
			if not _check(combat._tide.cells.size()==6 and combat._tide.cells.all(func(cell):return cell.x==Passage.TIDE_COLUMN),"matching column"):return
		print("ICE_PASSAGE_WAVE ",combat._tide.cells)
		await _shot("second.png")
	await super._key(code)

func _grid_key(mgr, cell: Vector2i, rift:=false) -> void:
	var chain: bool = wide and not fault_spent and mgr.state==3 and mgr._active_unit.id=="luna" and mgr._round_num==1
	if chain:
		if not _check(mgr._frost.faults.size()==2 and mgr._frost.faults.has(cell),"chart marks"):return
		var before := int(mgr._get_unit_at(cell).hp)
		await super._grid_key(mgr,cell,rift)
		await _wait_frames(22)
		fault_spent = mgr._chain_hits==1 and not mgr._frost.faults.has(cell)
		print("ICE_PASSAGE_CHAIN ",cell," hp_before=",before," spent=",fault_spent)
		await _shot("chain.png")
	else:await super._grid_key(mgr,cell,rift)

func _return_home() -> bool:
	_scene = await _arrive("act2_frostlake_village")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	village = _scene.get_node("FrostlakeNpcController")
	_story = _scene.get_node("StoryDialogueManager")
	await _wait_frames(22)
	if not _check(_hero.input_enabled and GameState.party.luna.recruited and GameState.gold==old_gold+520+(220 if wide else 160),"party reward"):return false
	await steer(6.45,2.32)
	await steer(6.45,-2.36)
	if not _check(village._can_tune,"letter"):return false
	var scales := GameState.get_item_count("dragon_scale")
	await _tap_control(village._field.prompt)
	if not await _advance_until(func():return _story._phase==2,"letter scene"):return false
	await _wait_frames(54)
	await _shot("note.png")
	print("ICE_PASSAGE_NOTE ",_story._full_text)
	if not _check(_story._full_text.contains("第一次停炉"),"grandmother"):return false
	if not await _advance_until(func():return GameState.flags.get("lake_note_claimed",false) and _hero.input_enabled,"postscript"):return false
	await _wait_frames(20)
	if not _check(GameState.get_item_count("dragon_scale")==scales+1,"letter gift"):return false
	await _tap_control(village._field.prompt)
	await _wait_frames(20)
	var tuning = village._ui_layer.get_node_or_null("IceTuning")
	if not _check(tuning!=null and not village._awaiting_letter(),"back to tuning"):return false
	await _tap_control(tuning.choices[1 if wide else 0])
	await _wait_frames(36)
	return _check(GameState.get_item_count("dragon_scale")==scales+1,"no second gift")

func _resume_ice() -> bool:
	# Replay snapshots only after the route. Load the village between them
	# so both restorations exercise the usual scene entry logic.
	var postscript := _save()
	for data: Dictionary in ([ridge_save,postscript,boss_save] if wide else [boss_save]):
		var f := FileAccess.open(GameState.AUTOSAVE_PATH,FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		if not _check(GameState.load_game(),"read checkpoint"):return false
		var dest := GameState.get_safe_resume_scene()
		await area(dest.get_file().get_basename())
		if data.flags.act2_frostlake_cleared:
			if not _check(dest.ends_with("act2_frostlake_village.tscn") and GameState.flags.lake_note_claimed,"claimed at village"):return false
			continue
		if not _check(dest.ends_with("act2_frostlake_underbridge.tscn") and not GameState.party.luna.recruited,"before guest"):return false
		if not _check(GameState.gold==old_gold+(220 if wide else 160),"branch paid once"):return false
		print("ICE_PASSAGE_RESUME ",_hero.global_position," ",Passage.choice()," ",Paths.active_form("luna"))
		if data==ridge_save:
			if not _check(_hero.global_position.distance_to(Passage.MARK)<.68 and Passage.raised() and not Passage.read_chart(),"unused rubbing"):return false
			await steer(9.87,-8.69)
			below = _scene.get_node("FrostlakeUnderbridgeController")
			if not _check(below._active_action.get("type")=="rubbing","walk restored ridge"):return false
		else:
			if not _check(_hero.global_position.distance_to(Vector3(9.8,.45,.4))<.35 and Paths.active_form("luna")=="pierce" and not Passage.support().is_empty(),"sanctuary and guest skill"):return false
			below = _scene.get_node("FrostlakeUnderbridgeController")
			await steer(7.6,.52)
			if not _check(below._drift_chest_node.get_node("Hull/Lid").rotation.x < -1. and below._active_action.get("type","")!="drift_chest","restored lid and no second reward"):return false
	return true
