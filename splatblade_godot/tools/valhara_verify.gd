extends "res://tools/bridge_route.gd"
## Isolated encounter fixtures. Exercise movement and the gold station using ordinary input.
var battle
var boss:Dictionary

# A fully occluded macOS window may skip frame_post_draw. Capture the
# offscreen viewport in that case, without asking for desktop focus.
func _process(delta:float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.trial_session=true
	GameState.autosave_enabled=false
	GameState.flags.rift_answer="lantern"
	GameState.flags.rift_skiff="chime"
	for id in GameState.party:
		GameState.party[id].recruited=true
		GameState.party[id].level=4
	GameState.wilderness_encounter_mode="dragon_boss"
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
	_scene=await _arrive("act_wilderness_battle")
	if not _scene:return
	_story=_scene.get_node("StoryDialogueManager")
	battle=_scene.get_node("WildernessBattleManager")
	boss=battle._get_dragon_unit()
	await _wait_frames(49)
	if not _check(boss.dragon_3d._parts.size()==19 and battle._camera_rig._cinematic_override,"intro rig"):return
	await _shot("crown.png")
	await _wait_frames(32)
	if not await _advance_until(func():return _story._phase==2 and _story._index==2,"bell memory"):return
	await _wait_frames(31)
	if not _check(_scene.get_node("WildArena").lit==2 and battle._trial.knocks==0 and _story._dialogue_lines.back().text.contains("小铜铃"),"memory separate from game state"):return
	for bell in _scene.get_node("WildArena").bells:
		var center:Vector3=bell.global_position-Vector3.UP*1.24
		var cam:=get_viewport().get_camera_3d()
		if not _check(cam.is_position_in_frustum(center-Vector3.RIGHT*.71) and cam.is_position_in_frustum(center+Vector3.RIGHT*.71),"bell in frame"):return
	await _shot("bells.png")
	await _wait_frames(35)
	if not await _advance_until(func():return _story._index==4,"heart"):return
	await _wait_frames(32)
	await _shot("heart.png")
	if not await _advance_until(func():return battle.state==2,"intro"):return
	await _wait_frames(41)
	if not _check(battle._dock.commands[3]==battle._btn_wait and battle._dock.commands[4]==battle._btn_dragon and not battle._btn_dragon.visible,"same key order as other chapters"):return
	var arena=_scene.get_node("WildArena")
	if not _check(arena.bells.size()==3 and arena.lit==2 and arena._rims[0].emission_energy_multiplier>2. and arena._rims[2].emission_energy_multiplier<.4,"two bells lit"):return
	await _shot("plan.png")
	var trial=battle._trial
	if not _check(trial.chimes.size()==2 and trial.knocks==2,"two stations"):return
	var c:Vector2i=trial.chimes[0]
	if not _check(c in battle._reachable_cells,"station reachable"):return
	await _grid_key(battle,c,true)
	await _wait_frames(28)
	if not _check(battle._dock.can_chime and not trial.chime_used,"wait changes"):return
	await _shot("chime.png")
	await _key(KEY_1)
	if not _check(not battle._dock.can_chime and not trial.chime_used,"undo"):return
	await _grid_key(battle,c,true)
	await _wait_frames(43)
	await _tap_control(battle._btn_wait)
	await _wait_frames(4)
	if not _check(arena.lit==3 and absf(arena.bells[2].rotation.z)>.05 and arena._rims[2].emission_energy_multiplier>2.,"third bell swings"):return
	await _shot("break.png")
	if not _check(trial.broken and trial.knocks==3 and trial.chime_used and trial.chimes.is_empty() and trial.cells.is_empty() and trial.links.is_empty(),"third knock"):return
	if not _check(not trial.resonate(c,boss),"cannot repeat"):return
	await _wait_frames(24)
	if not _check(battle._active_unit.id=="lyra","spent one turn"):return
	if not await _wave(false):return
	if not await _wave(true):return
	# Set up the actual surrender sequence after the two isolated attack patterns.
	battle._apply_damage(boss,999,false)
	battle._check_battle_end()
	await _wait_frames(45)
	if not _check(boss.node.visible and boss.dragon_3d._bow>.98,"kneeling"):return
	var banner:Rect2=battle._banner_panel.get_global_rect()
	var screen:Vector2=battle._hud_root.size
	if not _check(battle._banner_panel.visible and banner.position.y>screen.y*.70 and banner.end.y<=screen.y-MobileTouchOverlay._pad_bottom,"oath safe area"):return
	await _shot("oath.png")
	await _wait_frames(64)
	await _shot("answer.png")
	if not _check(_story._dialogue_lines.size()==4,"no extra text without gift"):return
	print("VALHARA_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _wave(fury:bool) -> bool:
	var trial=battle._trial
	boss.hp=154 if fury else 280
	GameState.flags.erase("rift_skiff")
	battle._round_num=3 if fury else 2
	battle._active_unit=boss
	battle.state=5
	battle._clear_tile_highlights()
	battle._set_commands_enabled(false)
	battle._refresh_turn_bar()
	battle._refresh_unit_card()
	trial.plan(boss,battle._units,battle._round_num)
	battle._refresh_boss_bar()
	battle._active_indicator.hide()
	var prefix:="cross" if fury else "line"
	var cells:Array=trial.cells.duplicate()
	var health:={}
	for u in battle._units:
		if u.team=="player":
			health[u.id]=u.hp
			for c:Vector2i in cells:
				if not _check((c.y==trial.anchor.y or (fury and c.x==trial.anchor.x)) and c not in trial.chimes,"pattern"):return false
	var under_boss:bool=boss.cell.y==trial.anchor.y or (fury and boss.cell.x==trial.anchor.x)
	var expected:=(15 if fury else 10)-int(under_boss)
	if not _check(trial.chimes.size()==2 and not trial.chime_used and cells.size()==expected,"new plan "+str(cells)):return false
	if fury:
		battle._phase_reveal()
		await _wait_frames(24)
		if not _check(battle.state==4 and not battle._dock.visible and not trial.visible and not battle._grid_root.visible,"phase shot"):return false
		await _shot("fury.png")
		await _key(KEY_4)
		await _wait_frames(28)
		if not _check(battle._dock.visible and trial.visible and battle._grid_root.visible and battle._active_unit==boss and battle._folded_ui.is_empty(),"return from phase shot"):return false
		battle.state=5
	await _wait_frames(43)
	var arena=_scene.get_node("WildArena")
	print("BELLS_PHASE ",arena.lit,"/",trial.knocks," warmth=",arena._warm," stone=",arena.paving.get_shader_parameter("ember"))
	if not _check(arena.lit==trial.knocks and arena._warm==(1. if fury else 0.) and arena.paving.get_shader_parameter("ember")==arena._warm,"phase palette"):return false
	await _shot(prefix+"_warning.png")
	battle._resolve_breath()
	await _wait_frames(14)
	for u in battle._units:
		if u.team=="player" and not _check(health[u.id]==u.hp,"no early damage"):return false
	await _shot(prefix+"_wind.png")
	await _wait_frames(8)
	await _shot(prefix+"_hit.png")
	await _wait_frames(6)
	await _shot(prefix+"_wave.png")
	await _wait_frames(6)
	if not _check(is_instance_valid(battle._breath) and battle._breath.impacted.size()==cells.size(),"wave complete"):return false
	for c in cells:
		if not _check(battle._breath.impacted.count(c)==1,"one hit per cell"):return false
	await _wait_frames(26)
	for u in battle._units:
		if u.team!="player":continue
		var damage:int=(39 if fury else 30) if u.cell in cells else 0
		if not _check(u.hp==maxi(health[u.id]-damage,0),"exact damage "+u.id):return false
	return _check(not trial.responding and trial.cells.is_empty() and trial.chimes.is_empty() and not is_instance_valid(battle._breath),"cleanup")
