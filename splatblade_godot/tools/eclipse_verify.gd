extends "res://tools/bridge_route.gd"
## Fixture positions force edge cases. Kain's targeting, damage, action inputs,
## verdict, turn progression and dialogue use the game's own paths.
const BOARD := preload("res://scripts/RedIronFurnaceBossBuilder.gd")
var battle
var kain: Dictionary
var ash: Dictionary
var smith: Dictionary
var guard: Dictionary

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _place(unit: Dictionary, cell: Vector2i) -> void:
	unit.cell = cell
	unit.node.global_position = BOARD.grid_to_world(cell)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.autosave_enabled=false
	GameState.flags.baldo_met=true
	GameState.flags.mine_cleared=true
	GameState.flags.mine_early_crews=1
	get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
	_scene=await _arrive("act1_furnace_boss")
	if not _scene:return
	_story=_scene.get_node("StoryDialogueManager")
	battle=_scene.get_node("FurnaceBossManager")
	kain=battle._boss
	ash=battle._units[0]
	smith=battle._units[1]
	guard=battle._units[5]
	var sprite: Sprite3D=kain.node.get_node("Sprite3D")
	if not await _advance_until(func():return battle.state==2,"furnace opening"):return
	await _wait_frames(40)
	print("KAIN_IDLE ",sprite.texture.resource_path," ",sprite.texture.get_size()," ",sprite.hframes)
	if not _check(sprite.texture.resource_path.ends_with("boss_kain_combat_idle.png") and sprite.hframes==4 and sprite.texture.get_size()==Vector2(1024,256) and not battle._regalia.visible,"first phase sprite"):return
	await _shot("first.png")
	_place(kain,Vector2i(5,2))
	_place(ash,Vector2i(5,3))
	_place(smith,Vector2i(6,3))
	kain.hp=97
	battle._turn_idx=0
	battle._start_next_turn()
	if not await _advance_until(func():return _story._phase==2 and _story._index==0,"awakening"):return
	await _wait_frames(54)
	if not _check(kain.hp==117 and battle._regalia._open>0.99 and battle._regalia._plates.size()==6 and not battle._hud_root.visible,"six vanes and recovery"):return
	var music := BgmManager._player_a if BgmManager._active_is_a else BgmManager._player_b
	var loop := music.stream as AudioStreamWAV
	if not _check(BgmManager._current_track=="boss_phase2" and music.playing and loop!=null and loop.loop_mode==AudioStreamWAV.LOOP_FORWARD and absf(loop.get_length()-64.0)<.05 and loop.loop_end==roundi(loop.get_length()*loop.mix_rate),"score and loop"):return
	print("KAIN_SCORE ",loop.mix_rate," ",loop.loop_end," ",loop.get_length())
	await _shot("eclipse.png")
	if not await _advance_until(func():return _story._index==2,"school"):return
	await _wait_frames(47)
	await _shot("academy.png")
	if not await _advance_until(func():return battle.state==2,"deploy"):return
	if not _check(battle._extra_lava_cells.size()==4 and battle._units.size()==11 and battle._plate.phase==2,"second phase terrain"):return
	if not await _lock(): return
	if not _check(battle._cross_center==ash.cell and smith.cell in battle._cross_cells and battle._plate.damage==32,"center and arm"):return
	await _wait_frames(32)
	await _shot("lock.png")
	await _key(KEY_2)
	await _key(KEY_UP)
	if not _check("刻印保留" in battle._forecast_dmg_lbl.text,"basic hit preview"):return
	battle._apply_damage_and_knockback(ash,kain,Vector3.FORWARD,1,false,false,false)
	if not _check(not battle._interrupted and battle._cross_cells.size()==5,"basic hit"):return
	await _wait_frames(12)
	await _key(KEY_ESCAPE)
	_place(guard,Vector2i(5,1))
	await _key(KEY_3)
	await _wait_frames(9)
	if not _check("受阻" in battle._forecast_dmg_lbl.text,"blocked "+battle._forecast_dmg_lbl.text):return
	if not _check(battle._plate._blocked and battle._plate._to!=battle._plate._from,"visible red cross"):return
	await _shot("blocked.png")
	battle._apply_damage_and_knockback(ash,kain,Vector3.FORWARD,1,true,false,false)
	if not _check(kain.cell==Vector2i(5,2) and battle._cross_cells.size()==5 and not battle._interrupted,"occupied landing"):return
	if not _check(battle._knockback_plan(Vector2i(1,0),Vector2i.ZERO).is_empty() and battle._knockback_plan(Vector2i(3,2),Vector2i(2,2)).is_empty(),"wall and uphill"):return
	_place(guard,Vector2i(3,2))
	await _wait_frames(28)
	if not _check("打断" in battle._forecast_dmg_lbl.text and "22" in battle._forecast_dmg_lbl.text,"fall + burn "+battle._forecast_dmg_lbl.text):return
	if not _check(not battle._plate._blocked and battle._plate._to!=battle._plate._from,"open arrow"):return
	var face:=get_viewport().get_camera_3d().unproject_position(kain.node.global_position+Vector3.UP*1.47)
	if not _check(face.distance_to(battle._plate._to)>45,"arrow clears face"):return
	await _shot("counter.png")
	var hp: int=kain.hp
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(kain.node.global_position+Vector3.UP*0.87))
	if not await _advance_until(func():return battle._interrupted,"break on touch"):return
	await _wait_frames(5)
	await _shot("shatter.png")
	if not await _advance_until(func():return battle.state==2 and battle._active_unit.id=="baldo","next hero"):return
	if not _check(kain.hp==hp-ash.skill_pow-22 and kain.cell==Vector2i(5,1),"knockback and damage"):return
	if not _check(battle._plate._to==battle._plate._from,"no stale arrow"):return
	if not _check(battle._counter=="ash" and battle._crew_calls==1 and battle._plate.broken and not battle._regalia._link.visible and battle._markers.get_child_count()==0,"clean break"):return
	await _wait_frames(31)
	await _shot("broken.png")
	# Drive the real enemy scheduler once. Only this one action is skipped.
	battle._active_unit=kain
	battle._turn_idx=0
	battle.state=battle.BattleState.ENEMY_TURN
	await battle._run_enemy_ai()
	if not _check(not battle._interrupted and not battle._plate.broken and battle._cross_cells.is_empty() and battle._active_unit.id=="ash","exactly one lost action"):return
	_place(kain,Vector2i(5,2))
	if not await _lock():return
	await _key(KEY_V)
	if not _check(battle._interrupted and battle._counter=="valve" and battle._crew_calls==0 and battle._active_unit.id=="ash","valve retains hero"):return
	await _key(KEY_V)
	if not _check(battle._crew_calls==0 and not battle._cooled,"no double valve"):return
	battle._active_unit=kain
	battle._turn_idx=0
	battle.state=battle.BattleState.ENEMY_TURN
	await battle._run_enemy_ai()
	if not await _lock():return
	var expected_ash: int=ash.hp-battle._cross_damage(ash.cell)
	var expected_smith: int=smith.hp-battle._cross_damage(smith.cell)
	battle.state=battle.BattleState.ENEMY_TURN
	battle._release_cross()
	await _wait_frames(11)
	print("KAIN_STRIKE ",sprite.texture.resource_path," ",sprite.texture.get_size()," ",sprite.hframes)
	if not _check(sprite.texture.resource_path.ends_with("boss_kain_attack.png") and sprite.hframes==6 and sprite.texture.get_size()==Vector2(1536,256),"attack sheet"):return
	await _shot("charge.png")
	await _wait_frames(9)
	await _shot("strike.png")
	await _wait_frames(32)
	if not _check(ash.hp==expected_ash and smith.hp==expected_smith and battle._plate.damage==0 and not battle._regalia._link.visible,"center + stepped flank damage"):return
	if not await _lock():return
	_place(ash,Vector2i(8,2))
	_place(smith,Vector2i(7,3))
	await battle._release_cross()
	if not _check(ash.hp==expected_ash and smith.hp==expected_smith and battle._cross_cells.is_empty(),"dodge by moving"):return
	_place(smith,Vector2i(5,3))
	kain.hp=110
	battle._turn_idx=1
	battle._start_next_turn()
	if not await _lock():return
	await _key(KEY_5)
	if not await _advance_until(func():return battle._interrupted and battle.state==2,"smith ultimate"):return
	if not _check(battle._counter=="baldo" and kain.cell==Vector2i(5,1) and battle._crew_calls==0,"area counter without support"):return
	battle._apply_damage_and_knockback(smith,kain,Vector3.FORWARD,kain.hp,true,true)
	if not _check(battle._check_battle_end() and GameState.flags.kain_counter=="baldo","winning move retained"):return
	await _wait_frames(44)
	if not _check(not battle._regalia.visible and kain.node.visible,"withdrawal"):return
	await _shot("retreat.png")
	for i in 12:
		if _story._phase==2:break
		await _key(KEY_ENTER)
		await _wait_frames(6)
	if not _check(_story._phase==2 and "铁板" in _story._dialogue_lines[0].text,"branch dialogue"):return
	await _wait_frames(52)
	await _shot("memory.png")
	print("ECLIPSE_DONE checks=",checks," failed=",_failures)
	_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 40:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _lock() -> bool:
	battle.state=battle.BattleState.ENEMY_TURN
	battle._clear_tile_highlights()
	await battle._mark_cross()
	battle.state=battle.BattleState.PLAYER_COMMAND
	battle._set_commands_enabled(true)
	return _check(battle._cross_cells.size()==5 and battle._regalia._link.visible and battle._markers.get_child_count()==5,"live cross")
