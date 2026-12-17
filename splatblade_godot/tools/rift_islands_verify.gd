extends "res://tools/mobile_walk_verify.gd"
## Start from a post-pact fixture. Walk from the altar to both machines,
## play the echo by touch, follow the answering lights and reload.
var field: WildernessController
var west := true
var response := ""
var save_hash := ""
var scales := 0
var iron := 0

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene=null
	MobileTouchOverlay.mobile_active=true
	get_tree().root.content_scale_factor=1.45
	await _wait_frames(5)
	MobileTouchOverlay._pad_left=85
	MobileTouchOverlay._pad_right=65
	MobileTouchOverlay._pad_bottom=54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	west=get_viewport().get_visible_rect().size.x>1500
	response="flare" if west else "lantern"
	GameState.reset_new_game(false)
	GameState.low_flash=not west
	GameState.autosave_enabled=true
	GameState.flags.merge({"prologue_won":true,"baldo_met":true,"act1_boss_cleared":true,"mine_cleared":true,
		"act2_frostlake_cleared":true,"luna_met":true,"rift_answer":response,"wild_dragon_defeated":true,
		"rift_ending_seen":true,"dragon_pact_unlocked":true},true)
	GameState.flags.erase("wild_dragon_defeated")
	if not _check(GameState.rift_echo_effect().contains("护盾") and GameState.rift_beacon_target().is_empty(),"pre-trial preview"):return
	GameState.flags.wild_dragon_defeated=true
	GameState.flags.rift_vein_iron=true
	if not _check(GameState.rift_powered(true) and not GameState.rift_powered(false),"legacy harvested ore"):return
	GameState.flags.erase("rift_vein_iron")
	GameState.dragon_pact_level=1
	for id in GameState.party:GameState.party[id].recruited=true
	GameState.wilderness_return_pos=Vector3(0,.525,-5.24)
	GameState.returning_to_rift=true
	await area("act_wilderness_frontier")
	field=_scene.get_node("WildernessController")
	if not _check(field._near_dragon and GameState.save_game(),"start by dragon"):return
	save_hash=FileAccess.get_sha256(GameState.SAVE_PATH)
	scales=GameState.get_item_count("dragon_scale")
	iron=GameState.get_item_count("star_iron")
	await _shot("altar.png")
	await steer(0,1.2)
	await _shot("hub.png")
	if not await _island(west):return
	await _tap_control(field._field.prompt)
	await _wait_frames(15)
	await _shot("single.png")
	if not _check(field._field._message.contains("往东" if west else "往西") and field._field._title.contains("已亮"),"one slot left"):return
	if not await _island(not west):return
	if not await _play():return
	if not await _answer():return
	if not await _summon():return
	if not await _skip_reply():return
	if not _check(not clipped and not failures and not _failures,"five actors stay grounded"):return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==save_hash,"manual protected"):return
	print("ISLANDS_DONE checks=",checks," taps=",_taps," failures=",_failures)
	_hero=null
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 50:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _walk_to(left:bool,back:bool) -> void:
	var side:float=-1. if left else 1.
	if not back:await steer(side*5.7,1.2)
	await steer(side*11.,1.2)
	if back:
		await steer(side*5.7,1.2)
		await steer(0.,1.2)
	else:
		await _shot("crossing.png" if left else "bridge.png")
		await steer(-14.9 if left else 14.6,.08 if left else -.62)
	await _wait_frames(18)

func _island(left:bool) -> bool:
	var device:Dictionary=field._veins[0 if left else 1]
	var label:="west" if left else "east"
	await _walk_to(left,false)
	if not _check(field._nearest_vein==device and not device.collected,label+" ready"):return false
	await _shot(label+".png")
	await _tap_control(field._field.prompt)
	await _wait_frames(13)
	if not _check(GameState.rift_powered(left) and device.collected and device.node._current.visible and not device.node._cache.visible,"permanent charge"):return false
	await _shot(label+"_power.png")
	await _walk_to(left,true)
	print("ISLAND_ACTIVATE ",label," ",GameState.get_active_objective())
	return _check(field._at_hub and field._field.prompt.visible and not GameState.flags.get("rift_aligned",false),"back at hub")

func _play() -> bool:
	if not _check(GameState.get_item_count("star_iron")==iron+2 and GameState.get_item_count("dragon_scale")==scales+1,"both rewards"):return false
	await _tap_control(field._field.prompt)
	await _wait_frames(24)
	var panel:=field._ui_layer.get_node_or_null("ThreeEchoes")
	if not _check(panel!=null and not _hero.input_enabled,"puzzle active"):return false
	await _shot("echo.png")
	await _tap_control(panel.keys[1])
	await _wait_frames(9)
	if not _check(panel.mistake and panel.progress==0,"wrong note"):return false
	await _shot("mistake.png")
	await _tap_control(panel.slab.get_child(0))
	await _wait_frames(12)
	if not _check(_hero.input_enabled and not GameState.flags.get("rift_aligned",false),"cancel"):return false
	await _tap_control(field._field.prompt)
	await _wait_frames(24)
	panel=field._ui_layer.get_node_or_null("ThreeEchoes")
	if not _check(panel!=null,"reopen puzzle"):return false
	for idx in [0,1,0]:
		await _tap_control(panel.keys[idx])
		await _wait_frames(9)
		await _shot("note_%d.png"%panel.progress)
	await _wait_frames(28)
	await _shot("aligned.png")
	print("ISLAND_ALIGNED ",response," ",GameState.get_active_objective())
	if not _check(field._field._message.contains("西岛" if west else "东岛"),"next shore"):return false
	return _check(GameState.get_item_count("dragon_scale")==scales+3 and GameState.rift_beacon_target()==("vein_iron" if west else "vein_scale") and field._hub._current.visible,"align once")

func _answer() -> bool:
	await _walk_to(west,false)
	if not _check(field._nearest_vein.get("id")==GameState.rift_beacon_target() and field._field.prompt.visible,"letter takes priority"):return false
	await _shot("invite.png")
	await _tap_control(field._field.prompt)
	_story=_scene.get_node("StoryDialogueManager")
	var harbor=field._veins[0 if west else 1].node._beacon
	if not _check(harbor!=null and harbor.ships.size()==(2 if west else 1) and not harbor.landed,"fleet"):return false
	var initial:Vector3=harbor.ships[0].position
	var seen:={}
	for i in 160:
		if _story._phase==2:
			if not seen.has(_story._index):
				seen[_story._index]=true
				await _wait_frames(24)
				await _shot("reply_%d.png"%_story._index)
				var count:int=harbor.lamps.filter(func(l):return l.visible).size()
				print("ISLAND_CUE ",_story._index," lights=",count," watch=",harbor.watch.visible," x=",harbor.ships[0].position.x)
				if _story._index==0 and not _check(not count and harbor.watch.visible==west,"offshore"):return false
				if _story._index==1 and not _check(count<6 and initial.distance_to(harbor.ships[0].position)>1.,"sailing"):return false
				if _story._index==2 and not _check(count==6 and not harbor.watch.visible and harbor.landed,"shore lights"):return false
			await _tap_screen(Vector2(636,596))
		if not field._busy and _hero.input_enabled:break
		await _wait_frames(5)
	if not _check(seen.size()==4 and GameState.flags.get("rift_beacon","")==response and GameState.rift_beacon_target().is_empty(),"answer "+str(seen)):return false
	await _wait_frames(20)
	await _shot("received.png")
	var location:=_hero.global_position
	if not _check(not field._camera_rig._cinematic_override and _hero.input_enabled,"explore again"):return false
	# Simulate a relaunch without touching the earlier manual slot. Continue
	# via the real title so GameState can apply the one-shot position request.
	_hero=null
	get_tree().change_scene_to_file("res://scenes/title/title_screen.tscn")
	var title=await _arrive("title_screen")
	if not title:return false
	await _wait_frames(60)
	for item: Dictionary in title._menu_items:
		if item.id=="continue":
			await _tap_control(item.btn)
			break
	_scene=await _arrive("act_wilderness_frontier")
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(30)
	field=_scene.get_node("WildernessController")
	await _shot("resume.png")
	print("ISLAND_RESUME ",response," ",location," loaded=",_hero.global_position," ",GameState.get_active_objective())
	return _check(GameState.flags.get("rift_beacon","")==response and GameState.get_item_count("dragon_scale")==scales+3 and GameState.get_item_count("star_iron")==iron+2 and field._veins[0 if west else 1].node._beacon.landed and field._nearest_vein.is_empty() and _hero.global_position.distance_to(location)<.2,"persistent return")

func _summon() -> bool:
	# Separate encounter fixture. The pact and beacon must come from the save.
	GameState.autosave_enabled=false
	GameState.wilderness_encounter_mode="mob"
	_hero=null
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
	_scene=await _arrive("act_wilderness_battle")
	if not _scene:return false
	var fight:=_scene.get_node("WildernessBattleManager") as WildernessBattleManager
	await _wait_frames(105)
	var ash:=fight._active_unit
	if not _check(ash.id=="ash" and fight._btn_dragon.is_visible_in_tree() and not fight._btn_dragon.disabled,"call from opener"):return false
	var sp:=int(ash.sp)
	for u in fight._units:
		if u.team=="player":
			u.hp=u.max_hp-43
			fight._update_hp_bar(u)
	await _wait_frames(4)
	await _shot("pact.png")
	await _tap_control(fight._btn_dragon)
	if not _check(fight._pact_spent and ash.sp==sp-2,"pact debit"):return false
	for i in 128:
		if i==12 and not _check(fight._ult_overlay.visible and not MobileTouchOverlay._zoom_bar.visible and not fight._dock.visible,"unobstructed portrait"):return false
		if i==51:
			var crest:=fight._vfx.get_node_or_null("FlarePact" if west else "LanternPact")
			if not _check(crest!=null and crest._streams.size()==3 and crest._layers.size()==(9 if west else 13) and crest._layers[0].get_shader_parameter("quiet")==GameState.low_flash,"pact geometry"):return false
		if i==12:await _shot("cut.png")
		if i>=30 and i<87:
			if OS.get_environment("PACT_CLIP")=="1" or i in [40,46,49,52,56,62,69,77]:
				await _shot("summon_%02d.png"%(i-30))
				continue
		await _wait_frames(1)
	var damage:=58 if west else 46
	var heal:=25 if west else 40
	for u in fight._units:
		print("ISLAND_PACT ",u.id," ",u.hp,"/",u.max_hp)
		if u.team=="player":
			if not _check(u.hp==u.max_hp-43+heal,"heal "+u.id):return false
		elif not _check(u.hp==maxi(0,u.max_hp-damage),"strike "+u.id):return false
	if not _check(not fight._vfx.has_node("FlarePact") and not fight._vfx.has_node("LanternPact") and fight._dock.visible and not get_tree().has_group("battle_camera_locked"),"clear effects"):return false
	await _shot("after.png")
	print("ISLAND_BUFF ",fight._dragon_buff_turns," sp=",sp," to ",ash.sp," next=",fight._active_unit.id)
	return _check(ash.sp==sp-1 and fight._dragon_buff_turns==2 and not fight._btn_dragon.visible and fight._active_unit.id=="lyra","pact once")

func _skip_reply() -> bool:
	# Recreate the instant before the conversation. Never write this
	# synthetic rollback to the manual or automatic slot.
	GameState.flags.erase("rift_beacon")
	GameState.wilderness_return_pos=Vector3(-14.9,0,.08) if west else Vector3(14.6,0,-.62)
	GameState.returning_to_rift=true
	await area("act_wilderness_frontier")
	field=_scene.get_node("WildernessController")
	await _tap_control(field._field.prompt)
	await _wait_frames(5)
	await _tap_control(field._story_mgr._dialogue_root.skip)
	await _wait_frames(33)
	var harbor=field._veins[0 if west else 1].node._beacon
	print("ISLAND_SKIP ",response," landed=",harbor and harbor.landed," input=",_hero.input_enabled)
	return _check(GameState.flags.get("rift_beacon","")==response and harbor and harbor.landed and not field._camera_rig._cinematic_override and _hero.input_enabled and not field._busy and GameState.get_item_count("dragon_scale")==scales+3,"skip settles")
