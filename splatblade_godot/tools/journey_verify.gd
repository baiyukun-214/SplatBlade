extends "res://tools/bridge_route.gd"
## Run in a separately named copy only. Use normal control events after seeding the chapter.
func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	for key in ["act1_boss_cleared","frost_arrived","mine_cleared","baldo_met","prologue_won"]:GameState.flags[key]=true
	GameState.flags.bridge_reply="bell"
	GameState.flags.mine_early_crews=2
	GameState.party.baldo.recruited=true
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
	_scene=await _arrive("act2_frostlake_village")
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(25)
	var atlas:=MobileTouchOverlay._warp_root
	var start:=_hero.global_position
	await _key(KEY_T)
	await _wait_frames(9)
	if not _check(atlas.is_visible_in_tree() and GameState.exploration_blocked(),"map visible"):return
	await _shot("lake-map.png")
	await _key(KEY_RIGHT)
	await _wait_frames(15)
	if not _check(atlas._selected==3 and atlas.depart.disabled,"skip gate closed"):return
	await _shot("locked.png")
	await _key(KEY_ENTER)
	await _key(KEY_W)
	if not _check(atlas._selected==2 and _hero.global_position==start,"navigation doesn't move leader"):return
	await _key(KEY_T)
	if not _check(not GameState.exploration_blocked(),"T closes"):return
	await _key(KEY_F10)
	await _wait_frames(5)
	await _tap_control(MobileTouchOverlay._perimeter.menu_key)
	await _wait_frames(3)
	await _tap_control(MobileTouchOverlay._perimeter.drawer.get_child(3))
	await _wait_frames(10)
	await _tap_control(atlas.pins[1])
	if not _check(atlas._selected==1 and not atlas.depart.disabled,"touch town"):return
	await _shot("town-touch.png")
	await _tap_screen(Vector2(11,22))
	if not _check(not GameState.exploration_blocked(),"outside closes"):return
	await _key(KEY_F10)
	for key in ["luna_met","act2_frostlake_cleared","lake_note_claimed"]:GameState.flags[key]=true
	GameState.flags.lake_first_tone="harbor"
	GameState.party.luna.recruited=true
	await _key(KEY_T)
	await _key(KEY_4)
	if not _check(atlas._selected==3 and not atlas.depart.disabled,"tower open"):return
	await _key(KEY_ESCAPE)
	await _key(KEY_T)
	await _key(KEY_5)
	await _wait_frames(36)
	await _shot("atlas.png")
	await _wait_frames(33)
	await _tap_control(atlas.depart)
	_scene=await _arrive("act_wilderness_frontier")
	if not _scene:return
	_hero=_scene.get_node("Party/HeroAsh")
	_story=_scene.get_node("StoryDialogueManager")
	var field=_scene.get_node("WildernessController")
	await _wait_frames(46)
	if not _check(field._at_skiff and _hero._followers.size()==4,"skiff entry"):return
	if not _placements("entry"):return
	await _shot("rally.png")
	await _key(KEY_M)
	await _wait_frames(40)
	await _shot("map.png")
	await _key(KEY_M)
	await _key(KEY_F)
	await _wait_frames(32)
	await _key(KEY_ESCAPE)
	await _wait_frames(29)
	if not _check(GameState.skiff_available() and _hero.input_enabled,"defer"):return
	await _tap_control(field._field.prompt)
	await _wait_frames(53)
	await _shot("choice.png")
	var card=field._ui_layer.get_node_or_null("SkiffAnswer")
	if not _check(card!=null,"choice reopened"):return
	await _wait_frames(42)
	await _tap_control(card._choices[1])
	await _wait_frames(28)
	await _shot("float.png")
	await _wait_frames(26)
	await _shot("flight.png")
	await _wait_frames(28)
	await _shot("arrival.png")
	await _wait_frames(58)
	await _shot("letter.png")
	if not await _advance_until(func():return _hero.input_enabled,"answer"):return
	await _wait_frames(49)
	if not _check(GameState.flags.get("rift_skiff","")=="chime" and not field._at_skiff,"unique gift"):return
	await _shot("reward.png")
	await _key(KEY_H)
	await _wait_frames(32)
	Input.action_press("move_up")
	for i in 43:
		await _wait_frames(1)
		if not _ground():return
		if i==29:
			if not _sheets():return
			await _shot("north.png")
	Input.action_release("move_up")
	await _wait_frames(11)
	if not _placements("road"):return
	Input.action_press("move_left")
	for i in 66:
		await _wait_frames(1)
		if not _ground():return
		if i==50:
			if not _sheets():return
			await _shot("west.png")
	Input.action_release("move_left")
	await _wait_frames(21)
	if not _placements("west"):return
	for p in [Vector3(16.71,0,4.23),Vector3(-8.12,0,-5.5),Vector3(0,0,-5.68),Vector3(0,0,7.6)]:
		_hero.travel_to_landmark(p)
		await _wait_frames(13)
		if not _placements("landmark"):return
	await _key(KEY_H)
	await _key(KEY_T)
	await _key(KEY_3)
	await _wait_frames(15)
	await _shot("log.png")
	await _key(KEY_ESCAPE)
	GameState.trial_session=true
	await _key(KEY_T)
	await _key(KEY_2)
	if not _check(atlas._selected==4 and atlas.depart.disabled and not atlas.pins[1].visible and atlas.save.visible,"trial lock"):return
	await _shot("trial.png")
	await _key(KEY_ESCAPE)
	GameState.trial_session=false
	# Verify the same 80px character in the battle animator and the first-round effect.
	GameState.wilderness_encounter_mode="dragon_boss"
	GameState.flags.rift_answer="lantern"
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
	_scene=await _arrive("act_wilderness_battle")
	if not _scene:return
	_story=_scene.get_node("StoryDialogueManager")
	var battle=_scene.get_node("WildernessBattleManager")
	if not await _advance_until(func():return battle.state==2,"dragon"):return
	await _wait_frames(44)
	await _shot("dragon.png")
	if not _check(battle._trial.knocks==2 and battle._trial.strike==30,"chime with lantern"):return
	var luna:Dictionary
	for u in battle._units:
		if u.id=="luna":luna=u
	if not _check(not luna.is_empty(),"Luna in battle"):return
	var anim:TacticsSpriteAnimator=luna.animator
	anim.play_walk(Vector3.LEFT)
	await _wait_frames(5)
	if not _anim_check(anim,"walk",6):return
	anim.play_action(Vector3.LEFT,false)
	anim.set_action_frame(3)
	await _wait_frames(3)
	if not _anim_check(anim,"attack",6):return
	anim.play_hurt()
	await _wait_frames(3)
	if not _anim_check(anim,"hurt",4):return
	for val in ["veil","chime",""]:
		GameState.flags.rift_skiff=val
		for round_number in [1,2]:
			battle._trial.plan(battle._get_dragon_unit(),battle._units,round_number)
			var strike:=18 if round_number==1 and val=="veil" else 30
			var knocks:=2 if round_number==1 and val=="chime" else 1
			if not _check(battle._trial.strike==strike and battle._trial.knocks==knocks,"round limits "+val):return
	print("JOURNEY_DONE ",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(4)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _ground() -> bool:
	for f in _hero._followers:
		if not _check(_hero._is_pos_walkable(f.node.global_position),"walkable "+str(f.node.global_position)):return false
	return true

func _placements(label:String) -> bool:
	var pts: Array[Vector3]=[_hero.global_position]
	for f in _hero._followers:pts.append(f.node.global_position)
	print("JOURNEY_POS ",label," ",pts)
	for p in pts.size():
		for q in p:
			if not _check(pts[p].distance_to(pts[q])>.78,"separation "+label):return false
	return _ground()

func _sheets() -> bool:
	for i in 4:
		var f:=_hero._followers[i]
		var name_id:String=["lyra","mia","baldo","luna"][i]
		var sheet:Texture2D=f.mat.get_shader_parameter("sprite_tex")
		print("JOURNEY_TEX ",sheet.resource_path," ",sheet.get_size()," frame=",f.sprite.frame)
		if not _check(f.node.visible and f.sprite.texture==sheet and sheet.resource_path.ends_with("hero_"+name_id+"_walk.png"),"sheet "+name_id):return false
		var count:=6
		if not _check(f.sprite.hframes==count and f.mat.get_shader_parameter("frame_count")==count and f.mat.get_shader_parameter("current_frame")==f.sprite.frame,"frames "+name_id):return false
	return true

func _anim_check(anim:TacticsSpriteAnimator,mode:String,count:int) -> bool:
	var tex:Texture2D=anim._material.get_shader_parameter("sprite_tex")
	print("BATTLE_POSE ",tex.resource_path," ",tex.get_size()," frame=",anim._sprite.frame)
	return _check(tex==anim._sprite.texture and TacticsSpriteAnimator.logical_height(tex)==80 and tex.resource_path.ends_with("hero_luna_"+mode+".png") and anim._sprite.hframes==count and anim._material.get_shader_parameter("frame_count")==count and anim._material.get_shader_parameter("current_frame")==anim._sprite.frame,mode)
