extends "res://tools/bridge_route.gd"

func _process(delta:float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _line(i:int) -> bool:
	return await _advance_until(func():return _story._phase==2 and _story._index==i,"line "+str(i))

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.flags.act1_boss_cleared=true
	GameState.grant_battle_rewards(700,980,true)
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
	_scene=await _arrive("act2_frostlake_village")
	_hero=_scene.get_node("Party/HeroAsh")
	_story=_scene.get_node("StoryDialogueManager")
	var npc=_scene.get_node("FrostlakeNpcController")
	var road=npc._village.causeway
	for i in 4:
		if not await _line(i):return
		await _wait_frames(44)
		if i==1 or i==2:
			var cam:=get_viewport().get_camera_3d()
			var skyline:=cam.unproject_position(npc._village.TOWER+Vector3.UP*10.08)
			if not _check(_headless or skyline.y>1.,"tower crest "+str(skyline)):return
		await _shot(["landing.png","north.png","arches.png","perch.png"][i])
	if not _check(npc._post.owl.global_position.distance_to(npc._luna.global_position)<1.2 and not _hero.input_enabled,"on shoulder"):return
	if not await _advance_until(func():return GameState.flags.get("frost_arrived",false) and _hero.input_enabled,"land"):return
	if not await _walk("move_right",0,3.18):return
	if not await _walk("move_up",2,-.25):return
	await _key(KEY_F)
	if not await _line(6):return
	await _wait_frames(15)
	var bird=npc._post.owl
	if not _check(bird.spread>.4 and bird.scale.x>.53 and bird.scale.x<1.,"flying"):return
	await _shot("wings.png")
	await _wait_frames(30)
	await _shot("return.png")
	if not await _advance_until(func():return GameState.flags.luna_met and _hero.input_enabled,"ranger"):return
	if not _check(bird.position.distance_to(Vector3(0,2.538,0))<.01,"returned"):return
	if not await _walk("move_left",0,2.41):return
	if not await _walk("move_up",2,-2.55):return
	if not _check(npc._can_light,"wheels"):return
	await _wait_frames(25)
	await _shot("bank.png")
	await _key(KEY_F)
	await _wait_frames(31)
	var panel=npc._ui_layer.get_node("CausewayPanel")
	if not _check(GameState.exploration_blocked() and not _hero.input_enabled and panel.positions==[1,2,3] and not _hero.is_visible_in_tree(),"blocked"):return
	await _shot("wheels.png")
	await _key(KEY_2)
	if not _check(panel.positions==[1,3,4],"linked"):return
	await _tap_control(panel.reset)
	if not _check(panel.positions==[1,2,3],"reset"):return
	await _key(KEY_3)
	await _key(KEY_ESCAPE)
	await _wait_frames(22)
	if not _check(not GameState.flags.get("causeway_lit",false) and _hero.input_enabled and not GameState.exploration_blocked() and _hero.is_visible_in_tree(),"cancel"):return
	await _tap_control(npc._prompt)
	await _wait_frames(22)
	panel=npc._ui_layer.get_node("CausewayPanel")
	await _key(KEY_1)
	await _wait_frames(13)
	await _tap_control(panel.inputs[0])
	await _wait_frames(14)
	if not _check(panel.positions==[3,4,3] and road.lenses[1].emission_energy_multiplier>2.,"middle set"):return
	await _shot("align.png")
	await _key(KEY_3)
	await _key(KEY_ESCAPE)
	await _wait_frames(30)
	if not _check(GameState.flags.get("causeway_lit",false) and not _hero.input_enabled and road.windows[0].emission_energy_multiplier>1. and road.windows[2].emission_energy_multiplier<1.,"lamp chase"):return
	await _shot("light.png")
	if not await _line(0):return
	await _wait_frames(42)
	if not _check(road.windows[2].emission_energy_multiplier>3. and road._sea.get_shader_parameter("passage")>.99,"full light"):return
	await _shot("path.png")
	if not await _line(2):return
	await _wait_frames(47)
	await _shot("keeper.png")
	if not await _advance_until(func():return _hero.input_enabled and not npc._talking,"restore"):return
	await _wait_frames(41)
	var saved=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(saved.flags.causeway_lit and _hero.is_visible_in_tree() and not GameState.exploration_blocked(),"saved"):return
	await _shot("village.png")
	await _key(KEY_F)
	await _wait_frames(34)
	if not _check(not _hero.input_enabled and not npc._ui_layer.has_node("CausewayPanel"),"revisit"):return
	await _shot("view.png")
	await _wait_frames(26)
	if not _check(_hero.input_enabled,"view closes"):return
	GameState.flags.lake_tone="echo"
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
	_scene=await _arrive("act2_frostlake_battle")
	_story=_scene.get_node("StoryDialogueManager")
	var m=_scene.get_node("FrostlakeTacticsManager")
	if not await _advance_until(func():return m.state==2,"battle"):return
	var tide=m._tide
	if not _check(tide.haven==Vector2i(6,2) and tide.tone=="echo","safe tile"):return
	await _wait_frames(34)
	await _shot("shelter.png")
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	await _key(KEY_UP)
	await _key(KEY_UP)
	if not _check("金格" in m._forecast_dmg_lbl.text,"preview"):return
	await _shot("preview.png")
	var ally=m._units[2]
	var other=m._units[1]
	var boss_hp:int=m._warden.hp
	var hp:int=ally.hp
	var ash_hp:int=other.hp
	ally.cell=tide.haven
	ally.node.global_position=m._board.grid_to_world(tide.haven)
	m.state=m.BattleState.ENEMY_TURN
	m._clear_tile_highlights()
	m._release_tide()
	await _wait_frames(20)
	await _shot("safe.png")
	await _wait_frames(36)
	if not _check(ally.hp==hp and other.hp==ash_hp-20 and m._warden.hp==boss_hp-28 and tide.haven==tide.NONE,"light + echo"):return
	m._prime_tide()
	if not _check(tide.haven in tide.cells and tide.cells.size()==6 and tide.tone=="","vertical"):return
	await _wait_frames(8)
	await _shot("vertical.png")
	tide.cancel()
	if not _check(tide.haven==tide.NONE and tide.cells.is_empty(),"cancel wave"):return
	tide.number=0
	GameState.flags.lake_tone="harbor"
	m._prime_tide()
	if not _check(tide.haven==tide.NONE and tide.tone=="harbor","harbor overrides"):return
	await m._release_tide()
	if not _check(other.hp==ash_hp-8,"healing"):return
	print("CAUSEWAY_DONE checks=",checks," failed=",_failures)
	_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
