extends "res://tools/bridge_route.gd"
func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.flags.act1_boss_cleared=true
	GameState.flags.frost_arrived=true
	GameState.flags.luna_met=true
	GameState.flags.mine_early_crews=2
	GameState.grant_battle_rewards(700,980,true)
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
	_scene=await _arrive("act2_frostlake_village")
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(20)
	if not await _walk("move_right",0,6.26):return
	if not await _walk("move_up",2,-1.68):return
	var npc=_scene.get_node("FrostlakeNpcController")
	await _wait_frames(24)
	await _shot("shore.png")
	if not _check(npc._can_tune,"approach"):return
	for value in ["cancel","echo","harbor"]:
		await _key(KEY_F)
		await _wait_frames(19)
		var card=npc._ui_layer.get_node_or_null("IceTuning")
		if not _check(card!=null and not _hero.input_enabled and GameState.exploration_blocked(),"modal"):return
		if value=="cancel":
			await _key(KEY_ESCAPE)
			if not _check(not GameState.flags.has("lake_tone"),"cancel"):return
		else:
			if value=="echo":
				await _shot("owl.png")
				await _key(KEY_2)
			else:
				await _wait_frames(45)
				await _shot("tube.png")
				await _tap_control(card.choices[0])
			await _wait_frames(8)
			var save=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
			if not _check(save.flags.get("lake_tone","")==value and GameState.flags.lake_tone==value,"persist "+value):return
		await _wait_frames(27)
		if not _check(not GameState.exploration_blocked() and _hero.input_enabled,"release"):return
	for tone in ["harbor","echo","","break"]:
		if not await _pulse_test(tone):return
	print("TIDE_DONE ",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(5)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _pulse_test(tone:String) -> bool:
	if tone in ["echo","harbor"]:GameState.flags.lake_tone=tone
	else:GameState.flags.erase("lake_tone")
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
	_scene=await _arrive("act2_frostlake_battle")
	_story=_scene.get_node("StoryDialogueManager")
	var m=_scene.get_node("FrostlakeTacticsManager")
	if not await _advance_until(func():return m.state==2,"start"):return false
	await _wait_frames(23)
	if not _check(m._tide.cells.size()==10 and m._tide.cells[0].y==2,"choose busiest line"):return false
	if not _check(m._tide._shards.size()==9 and m._tide._crown.visible,"crown"):return false
	var name_tag:="plain" if tone.is_empty() else tone
	await _shot("tide_"+name_tag+".png")
	if tone=="break":
		# Approach on blue ice and shatter using only the game controls.
		await _grid_key(m,Vector2i(6,3))
		await _wait_frames(34)
		for j in 5:await _key(KEY_4)
		for j in 1250:
			if m._round_num==2 and m.state==2:break
			await _wait_frames(1)
		if not _check(m._active_unit.id=="luna" and m._tide.number==2,"second wave"):return false
		var candidate:Vector2i=m._active_unit.cell
		for cell:Vector2i in m._reachable_cells:
			if _distance(cell,m._warden.cell)<_distance(candidate,m._warden.cell):candidate=cell
		print("TIDE_STEP ",m._active_unit.cell," -> ",candidate)
		if candidate!=m._active_unit.cell:
			await _grid_key(m,candidate)
			await _wait_frames(39)
		await _key(KEY_3)
		print("TIDE_AIM ",m._active_unit.cell," state=",m.state," alive=",m._warden.alive," warden=",m._warden.cell)
		if not _check(Vector2i(2,2) in m._targetable_cells,"reach warden"):return false
		await _grid_key(m,Vector2i(2,2))
		await _wait_frames(69)
		await _shot("broken.png")
		if not _check(m._tide.broken and m._tide.cells.is_empty() and not m._tide._crown.visible,"interrupt"):return false
		for u in m._units:
			if u.team=="player":m._kill_unit(u)
		m._start_next_turn()
		await _wait_frames(13)
		var retry=m._ui_layer.get_node("WorksRetry")
		await _shot("retry.png")
		await _tap_control(retry.again)
		await _wait_frames(19)
		_scene=await _arrive("act2_frostlake_battle")
		m=_scene.get_node("FrostlakeTacticsManager")
		if not _check(m.state==2 and m._round_num==1 and m._tide.number==1 and not m._tide.broken and not GameState.flags.act2_frostlake_cleared,"retry"):return false
	else:
		# Isolate a single wave with known HP and a stationary party.
		var hp:={}
		for u in m._units:
			if u.team=="player":
				u.hp-=16
				m._update_hp_bar(u)
			hp[u.id]=u.hp
		var row:Array=m._tide.cells.duplicate()
		m.state=5
		m._set_commands_enabled(false)
		m._release_tide()
		await _wait_frames(17)
		await _shot("pulse_"+name_tag+".png")
		await _wait_frames(41)
		for u in m._units:
			var delta:=0
			if u.team=="player" and u.cell in row:delta=12 if tone=="harbor" else -20
			if u.id=="warden" and tone=="echo":delta=-28
			if not _check(u.hp==hp[u.id]+delta,"hp "+str([u.id,tone,hp[u.id],u.hp])):return false
		m._prime_tide()
		await _wait_frames(2)
		if not _check(m._tide.cells.size()==6 and m._tide.cells[0].x==9 and m._tide.tone=="","column and no second response"):return false
	print("TIDE_OK ",name_tag)
	return true
