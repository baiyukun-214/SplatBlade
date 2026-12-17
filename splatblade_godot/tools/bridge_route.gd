extends "res://tools/play_prologue_battle.gd"
## Replays the route from the real title menu. Only query state. Drive the controls.
var branch := OS.get_environment("BRIDGE_REPLY")
var gift:=OS.get_environment("SKIFF_GIFT")
var shift_face:=OS.get_environment("SHIFT_FACE")
var light_road:=OS.get_environment("LIGHT_ROAD")=="1"
var lake_tone := OS.get_environment("LAKE_TONE")
var output := OS.get_environment("ROUTE_SHOTS")
var _headless := DisplayServer.get_name()=="headless"
var checks:=0
var crews_goal:=int(OS.get_environment("RESCUE_CREWS")) if OS.has_environment("RESCUE_CREWS") else 2

func _check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error("ROUTE_FAIL "+detail)
		_failures+=1
		get_tree().quit(1)
		return false
	checks+=1
	return true

func _shot(filename: String) -> void:
	print("ROUTE_FRAME ",filename," ",Engine.get_process_frames())
	if output=="" or _headless: return
	await RenderingServer.frame_post_draw
	var path:=output.path_join(filename)
	_check(get_viewport().get_texture().get_image().save_png(path)==OK,"screenshot "+filename)

func _arrive(scene: String) -> Node:
	for j in 1600:
		var cur:=get_tree().current_scene
		if cur and cur.scene_file_path.ends_with(scene+".tscn") and not SceneTransition._root.visible:
			await _wait_frames(8)
			return cur
		await _wait_frames(1)
	_check(false,"timed out "+scene)
	return null

func _key(code: Key) -> void:
	for down in [true,false]:
		var k := InputEventKey.new()
		k.physical_keycode=code
		k.keycode=code
		k.pressed=down
		Input.parse_input_event(k)
		await _wait_frames(2)

func _walk(action:String, axis:int, value:float, encounter:=false) -> bool:
	var sign_dir:=signf(value-_hero.global_position[axis])
	Input.action_press(action)
	for j in 130:
		if (_hero.global_position[axis]-value)*sign_dir>=0 or not _hero.input_enabled: break
		await _wait_frames(1)
	Input.action_release(action)
	await _wait_frames(10)
	print("ROUTE_WALK ",action," ",_hero.global_position)
	if encounter:
		return _check(_hero.in_tactics and _tactics._units.size()==9,"crossed into ambush")
	return _check(absf(_hero.global_position[axis]-value)<.79,"walk "+action)

func _advance_until(done:Callable, label:String) -> bool:
	for j in 280:
		if done.call(): return true
		if is_instance_valid(_story) and _story._phase in [1,2,3]:
			await _key(KEY_ENTER)
		await _wait_frames(4)
	return _check(false,"dialogue timeout "+label)

func _resume_here(scene_name:String) -> bool:
	var position:=_hero.global_position
	await _key(KEY_T)
	await _wait_frames(10)
	var button:=MobileTouchOverlay._warp_root.save
	if not _check(button!=null and button.is_visible_in_tree(),"return button"):return false
	await _tap_control(button)
	var title=await _arrive("title_screen")
	if not title:return false
	var latest=JSON.parse_string(FileAccess.get_file_as_string(GameState._pick_latest_save_path()))
	print("ROUTE_SAVED ",scene_name," latest=",latest.current_scene," ",latest.hero_pos," ",latest.reason)
	await _wait_frames(52)
	for item:Dictionary in title._menu_items:
		if item.id=="continue":
			await _tap_control(item.btn)
			break
	_scene=await _arrive(scene_name)
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	_story=_scene.get_node("StoryDialogueManager")
	if scene_name=="m0_border_bridge":_tactics=_scene.get_node("BridgeTacticsManager")
	await _wait_frames(18)
	print("ROUTE_RESUME ",scene_name," from=",position," to=",_hero.global_position)
	# The village pier ends at z=-8. Saves at the edge re-enter half a tile inland.
	if scene_name=="act2_frostlake_village":
		if not _check(_scene.get_node("FrostlakeNpcController")._near_departure,"pier still in reach"):return false
		position.z=maxf(-7.5,position.z)
	return _check(_hero.global_position.distance_to(position)<.02 and _hero.input_enabled and GameState.flags.get("bridge_reply","")==branch,"resume position "+scene_name)

func _ready() -> void:
	_t0=Time.get_ticks_msec()
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		push_error("Create a separate audit project before running a save-writing route")
		get_tree().quit(4)
		return
	if branch!="bell": branch="lamp"
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	_transition=get_node("/root/SceneTransition")
	get_tree().change_scene_to_file("res://scenes/title/title_screen.tscn")
	var title=await _arrive("title_screen")
	await _wait_frames(51)
	for item: Dictionary in title._menu_items:
		if item.id=="new":
			await _tap_control(item.btn)
			break
	_scene=await _arrive("m0_border_bridge")
	if not _scene: return
	_hero=_scene.get_node("Party/HeroAsh")
	_tactics=_scene.get_node("BridgeTacticsManager")
	_story=_scene.get_node("StoryDialogueManager")
	if not await _advance_until(func():return _hero.input_enabled,"entry"): return
	await _wait_frames(22)
	if not await _walk("move_left",0,-1.47): return
	await _wait_frames(21)
	await _shot("guard.png")
	if not _check(_tactics._field.prompt.is_visible_in_tree(),"guard prompt"): return
	if branch=="bell": await _key(KEY_F)
	else: await _tap_control(_tactics._field.prompt)
	await _wait_frames(24)
	await _shot("guard_talk.png")
	if not await _advance_until(func():return GameState.flags.get("prologue_guard_examined",false),"guard"): return
	if not await _walk("move_left",0,-3.91): return
	if not await _advance_until(func():return _tactics._ui_layer.has_node("BridgeReply"),"reply"): return
	await _wait_frames(33)
	await _shot("choice.png")
	var panel=_tactics._ui_layer.get_node("BridgeReply")
	if branch=="lamp": await _tap_control(panel.choices[0])
	else: await _key(KEY_2)
	await _wait_frames(18)
	await _shot("signal.png")
	await _wait_frames(26)
	if not _check(GameState.flags.get("bridge_reply","")==branch and _hero.input_enabled,"reply "+branch): return
	var stored=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(stored.flags.get("bridge_reply","")==branch,"signal autosave"):return
	if OS.has_feature("steam_demo") and branch=="bell":
		if not await _resume_here("m0_border_bridge"):return
	if not await _walk("move_left",0,-5.97,true): return
	if not await _advance_until(func():return _tactics.state==BridgeTacticsManager.BattleState.PLAYER_COMMAND,"ambush"):return
	await _wait_frames(29)
	await _shot("opening.png")
	_check(_tactics._units[1].skill_range==(5 if branch=="bell" else 4),"lyra skill")
	_check(_tactics._units[2].move==(5 if branch=="lamp" else 4),"mia steps")
	_check(_tactics._units.size()==9,"nine units")
	print("ROUTE_REPLY ",branch," Lyra=",_tactics._units[1].skill_range," Mia=",_tactics._units[2].move)
	var before:=_taps
	var battle_msec: int = Time.get_ticks_msec()
	var battle_taps: int = 0
	var rounds_seen: Dictionary = {}
	var result: String = "timeout"
	var last_state: int = -1
	var state_held: float = 0.0
	for _step: int in range(600):
		if _failures > 0:
			break
		var now_state: int = int(_tactics.state)
		if now_state != last_state:
			_log("state %d -> %d  round=%d active=%s" % [last_state, now_state, int(_tactics.get("_round_num")), str((_tactics.get("_active_unit") as Dictionary).get("id", "none"))])
			last_state = now_state
			state_held = 0.0
		else:
			state_held += 0.2
			if now_state != BridgeTacticsManager.BattleState.PLAYER_COMMAND and now_state != BridgeTacticsManager.BattleState.PLAYER_TARGET and int(state_held * 5.0) % 50 == 0:
				_log("still in state %d after %.0fs (time_scale=%.2f, queue=%d)" % [now_state, state_held, Engine.time_scale, (_tactics.get("_enemy_queue") as Array).size()])
		if _transition != null and bool(_transition.get("_loading")):
			result = "left for Act I"
			break
		match _tactics.state:
			BridgeTacticsManager.BattleState.VICTORY:
				result = "victory"
				break
			BridgeTacticsManager.BattleState.PLAYER_COMMAND, BridgeTacticsManager.BattleState.PLAYER_TARGET:
				if branch=="bell" and _tactics._active_unit.id=="lyra" and not _lyra_cast and not _tactics.has_pending_action():
					await _tap_control(_tactics._btn_skill)
					await _wait_frames(6)
					await _tap_cell(Vector2i(4,1))
					_lyra_cast=true
					_check(_tactics.has_pending_action(),"extra reach usable without walking")
				else:
					battle_taps += await _take_hero_turn()
				rounds_seen[int(_tactics.get("_round_num"))] = true
			BridgeTacticsManager.BattleState.ENEMY_TURN:
				if not bool(_tactics.get("_fast_forward")):
					await _tap_control(_tactics.get("_btn_fast") as Control)
					battle_taps += 1
			BridgeTacticsManager.BattleState.INACTIVE:
				result = "battle restarted or ended without victory"
				break
			_:
				pass
		await _sleep(0.2)
	var battle_sec: float = float(Time.get_ticks_msec() - battle_msec) / 1000.0
	for unit: Dictionary in _tactics.get("_units"):
		if str(unit["team"]) == "player":
			_log("hero %-4s hp=%d/%d alive=%s" % [str(unit["id"]), int(unit["hp"]), int(unit["max_hp"]), str(unit["alive"])])
	_log("battle %s after %.1fs, %d taps, rounds=%s, breaches=%s, failures=%d" % [result, battle_sec, _taps-before, str(rounds_seen.keys()), str(bool(_tactics.get("_breach_open"))), _failures])
	if result != "victory":
		await _shot("p9_battle_stalled.png")
		_finish("FAIL: %s" % result)
		return
	await _shot("p3_victory.png")

	# Tap through the aftermath dialogue like a player would, then follow the swap into Act I.
	var lines: int = 0
	var aftermath_wait: float = 0.0
	while aftermath_wait < 45.0 and get_tree().current_scene == _scene:
		if _transition != null and bool(_transition.get("_loading")):
			break
		if int(_story.get("_phase")) != 0:
			await _tap_accept()
			lines += 1
		await _sleep(0.16)
		aftermath_wait += 0.16
	_log("aftermath advanced with %d taps, loading=%s" % [lines, str(_transition.get("_loading")) if _transition != null else "n/a"])
	var load_wait: float = 0.0
	while load_wait < 60.0 and (get_tree().current_scene == null or get_tree().current_scene == _scene):
		await get_tree().process_frame
		load_wait += get_process_delta_time()
	var town: Node = get_tree().current_scene
	if town == null or town == _scene:
		await _shot("p9_act1_stalled.png")
		_finish("FAIL: Act I never arrived (%.1fs)" % load_wait)
		return
	_log("current_scene swapped to %s after %.2fs" % [town.scene_file_path, load_wait])

	_hero=town.get_node("Party/HeroAsh")
	_story=town.get_node("StoryDialogueManager")
	await _wait_frames(61)
	await _shot("arrival.png")
	if not await _advance_until(func():return _hero.input_enabled and GameState.flags.get("town_arrived",false),"arrival"):return
	await _wait_frames(15)
	if not await _walk("move_left",0,-3.84):return
	if not await _walk("move_up",2,-.67):return
	await _wait_frames(22)
	await _shot("smith.png")
	var river=town.find_child("RiverRelay",true,false)
	if not _check(river!=null and river._signal==branch,"town relay"): return
	await _key(KEY_F)
	await _wait_frames(45)
	await _shot("smith_reply.png")
	if not _check(_story._full_text.contains("七颗星" if branch=="lamp" else "涵洞"),"smith reply "+_story._full_text):return
	if not await _advance_until(func():return GameState.flags.get("baldo_met",false),"baldo"):return
	await _wait_frames(28)
	stored=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	_check(stored.flags.baldo_met and stored.flags.prologue_won and stored.flags.bridge_reply==branch,"town save")
	if OS.has_feature("steam_demo") and branch=="bell":
		if not await _resume_here("act1_red_iron_town"):return
		town=_scene
	if OS.get_environment("THROUGH_FOUNDRY")=="1":
		_scene=town
		if not await _through_foundry(): return
		town=_scene
		_hero=town.get_node("Party/HeroAsh")
	var answer:=OS.get_environment("RIFT_ANSWER")
	if not answer.is_empty():
		if not await _campaign(answer):return
		town=_scene
	if shift_face!="":
		if not _check(GameState.get_hero_equipped_id("baldo","relic")=="rel_shift_"+shift_face,"tag after campaign"):return
	print("ROUTE_DONE ",branch," checks=",checks," failed=",_failures," turn=",rounds_seen.keys()," pos=",_hero.global_position)
	if OS.has_feature("steam_demo") and not answer.is_empty():
		# End a packaged campaign through the same save and exit controls the player uses.
		await _key(KEY_T)
		await _wait_frames(10)
		var save:=MobileTouchOverlay._warp_root.save
		if not _check(save!=null and save.is_visible_in_tree(),"final manual save"):return
		await _tap_control(save)
		var menu=await _arrive("title_screen")
		if not menu:return
		await _wait_frames(54)
		await _key(KEY_UP)
		if not _check(menu._menu_items[menu._selected_idx].id=="quit","exit selected"):return
		# Let the real audio thread advance at 30 Hz across the menu's short exit fade.
		get_tree().process_frame.connect(_pace_exit)
		await _key(KEY_ENTER)
		if not _check(menu._transitioning,"exit confirmed"):return
		print("ROUTE_MENU_EXIT ",branch," checks=",checks)
		await _wait_frames(36)
		_check(false,"quit timeout")
		return
	town.queue_free()
	await _wait_frames(4)
	BgmManager.release_audio()
	for i in 42:
		OS.delay_msec(15)
		await _wait_frames(1)
	get_tree().quit(0 if _failures==0 else 1)

func _pace_exit() -> void:
	OS.delay_msec(34)

# Continue from the anvil with regular exploration input and keyboard cell picking.
func _walk_to_lift() -> bool:
	if _hero.global_position.x<3.6:
		if not await _walk("move_right",0,3.83):return false
	if _hero.global_position.z>-1.49:
		if not await _walk("move_up",2,-1.78):return false
	await _wait_frames(14)
	if not _check(_scene.get_node("TownNpcController")._near_lift,"reach lift"):return false
	await _key(KEY_F)
	return true

func _grid_key(mgr,cell:Vector2i,rift:=false) -> void:
	var cursor:Vector2i=mgr._keyboard_cell if rift else mgr._key_cell
	var from:Vector2i=cursor if mgr._is_in_bounds(cursor) else mgr._active_unit.cell
	for step in absi(cell.x-from.x):
		await _key(KEY_RIGHT if cell.x>from.x else KEY_LEFT)
	for step in absi(cell.y-from.y):
		await _key(KEY_DOWN if cell.y>from.y else KEY_UP)
	cursor=mgr._keyboard_cell if rift else mgr._key_cell
	if not _check(cursor==cell,"cursor "+str(cell)+" got "+str(cursor)):return
	await _key(KEY_ENTER)

func _distance(a:Vector2i,b:Vector2i) -> int:
	var d:Vector2i=(a-b).abs()
	return d.x+d.y

func _play_works(is_boss:bool) -> bool:
	var mgr=_scene.get_node("FurnaceBossManager" if is_boss else "ElevationTacticsManager")
	_story=_scene.get_node("StoryDialogueManager")
	await _wait_frames(37)
	if not is_boss:await _shot("mine_intro.png")
	var first:=true
	var calls:=0
	var actions:=0
	var won:=false
	for tick in 2550:
		if not is_instance_valid(mgr): break
		if _story._phase in [1,2,3]:
			await _key(KEY_ENTER)
			await _wait_frames(5)
			continue
		if mgr.state==6 and not won:
			won=true
			await _wait_frames(40)
			await _shot("furnace_win.png" if is_boss else "mine_win.png")
		if mgr.state not in [1,2]:
			await _wait_frames(5)
			continue
		if first:
			first=false
			await _wait_frames(34)
			await _shot("furnace.png" if is_boss else "mine.png")
		var a:Dictionary=mgr._active_unit
		if is_boss:
			if actions==0 and calls==0:
				if not _check(mgr._crew_calls==crews_goal and (mgr._orders!=null)==(crews_goal>0),"crew budget"):return false
			if crews_goal==2 and calls==0:
				if not _check(mgr._orders.ready_to_call,"two calls"):return false
				await _key(KEY_V)
				calls+=1
				await _wait_frames(10)
				await _shot("cool.png")
				for grate in mgr._board.LAVA_CELLS:
					_check(mgr._hazard_damage(grate)==0,"cooled grate")
				_check(mgr._crew_calls==1 and mgr._cooled and mgr._active_unit.id==a.id,"cooling budget")
				await _key(KEY_V)
				_check(mgr._crew_calls==1,"no spend on duplicate")
			elif calls<crews_goal and not mgr._cross_cells.is_empty():
				await _wait_frames(24)
				await _shot("lock.png")
				var hp:int=a.hp
				await _tap_control(mgr._orders.bell)
				await _wait_frames(9)
				await _shot("counter.png")
				calls+=1
				if not _check(mgr._crew_calls==0 and mgr._interrupted and mgr._cross_cells.is_empty() and hp==a.hp and mgr._active_unit.id==a.id,"interrupt and retain action"):return false
				if crews_goal==1:
					_check(not mgr._cooled and mgr._hazard_damage(mgr._board.LAVA_CELLS[0])==10,"spent single call on interrupt only")
				for fracture in mgr._board.FRACTURES:
					_check(mgr._hazard_damage(fracture)==10,"fracture remains hot")
		elif mgr._round_num==1 and mgr.state==2 and ((a.id=="ash" and crews_goal>=1) or (a.id=="baldo" and crews_goal==2)):
			var raised := 1 if a.id == "ash" else 2
			var index := 1 if raised == 2 or GameState.rescue_entry() == "south" else 0
			var plate:Vector2i=mgr._rescue.PLATES[index]
			if not _check(plate in mgr._reachable_cells,"accessible plate "+a.id):return false
			await _grid_key(mgr,plate)
			for j in 110:
				if mgr._rescue.count()==raised:break
				await _wait_frames(1)
			await _wait_frames(19)
			await _shot("lift_"+str(index)+".png")
			if not _check(mgr._rescue.count()==raised and a.cell==plate,"release "+a.id): return false
			continue
		var target:Vector2i
		var cost:=999.
		for u:Dictionary in mgr._units:
			if not u.alive or u.team!="enemy":continue
			var score:float=_distance(a.cell,u.cell)-(1.1 if is_boss and u.is_boss else 0.)
			if not is_boss and u.id=="captain":score-=2.7
			if score<cost:
				target=u.cell
				cost=score
		var d:=_distance(a.cell,target)
		if mgr.state==2 and d>1:
			var dest:Vector2i=a.cell
			var best:float=d
			for cell:Vector2i in mgr._reachable_cells:
				if not is_boss and mgr._rescue.available(cell)>=0:continue
				var step:float=_distance(cell,target)-mgr._board.get_cell_elevation(cell)*.3
				if mgr._hazard_damage(cell)>0: step+=1.2
				if step<best:
					best=step
					dest=cell
			if dest!=a.cell:
				await _grid_key(mgr,dest)
				continue
		var sp:int=a.sp
		var command:=KEY_4
		if sp>=3 and ((a.id=="ash" and d<=3) or a.id=="lyra" or (a.id=="baldo" and d<=2) or (a.id=="mia" and mgr._round_num>1)):
			command=KEY_5
		elif sp>=2 and not a.is_heal and d<=mgr._get_effective_range(a,a.skill_range): command=KEY_3
		elif d<=mgr._get_effective_range(a,a.atk_range): command=KEY_2
		print("WORKS_INPUT ",mgr._round_num," ",a.id," ",a.cell," -> ",target," key=",command-KEY_1+1," calls=",calls)
		await _key(command)
		actions+=1
		if command in [KEY_2,KEY_3] or (command==KEY_5 and a.id=="ash"):
			if not _check(mgr.state==3 and target in mgr._targetable_cells,"skill targeting "+a.id):return false
			await _grid_key(mgr,target)
		if actions>56: break
	print("WORKS_END boss=",is_boss," won=",won," calls=",calls," actions=",actions," crews=",GameState.flags.get("mine_early_crews",-1))
	return _check(won and GameState.flags.get("mine_early_crews",-1)==crews_goal and (not is_boss or calls==crews_goal),"clear and verify crew support")

func _pick_shift_tag() -> bool:
	if _hero.global_position.z<-.14:
		if not await _walk("move_down",2,.03):return false
	elif _hero.global_position.z>.74:
		if not await _walk("move_up",2,.27):return false
	if not await _walk("move_left",0,-5.9):return false
	var town=_scene.get_node("TownNpcController")
	if not _check(town._near_cart,"west cart approached"):return false
	await _key(KEY_F)
	await _wait_frames(32)
	var tray=town._ui_layer.get_node_or_null("ShiftTagPanel")
	if not _check(tray!=null and GameState.exploration_blocked(),"cart tray"):return false
	await _shot("shift_tag.png")
	if shift_face=="haven":await _tap_control(tray.choices[0])
	else:await _key(KEY_2)
	await _wait_frames(27)
	var id := "rel_shift_"+shift_face
	var snapshot=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(GameState.shift_tag()==id and snapshot.party.baldo.equipped.relic==id and snapshot.owned_equipment.count(id)==1,"saved tag"):return false
	print("SHIFT_ROUTE face=",shift_face," hp=",GameState.get_hero_max_hp("baldo")," atk=",GameState.get_hero_atk("baldo"))
	return true

func _through_foundry() -> bool:
	if not await _walk_to_lift():return false
	_scene=await _arrive("act1_red_iron_mine")
	if not _scene or not await _play_works(false):return false
	_scene=await _arrive("act1_red_iron_town")
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(43)
	if not _check(GameState.party.baldo.recruited and GameState.flags.mine_cleared,"recruit smith"):return false
	var save=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(save.flags.get("mine_early_crews",-1)==crews_goal,"crews in save"):return false
	if shift_face!="" and not await _pick_shift_tag():return false
	if not await _walk_to_lift():return false
	_scene=await _arrive("act1_furnace_boss")
	if not _scene or not await _play_works(true):return false
	_scene=await _arrive("act2_frostlake_village")
	if not _scene:return false
	await _wait_frames(45)
	await _shot("village.png")
	return _check(GameState.flags.act1_boss_cleared,"entered Frostlake")

# Optional continuous run from the ferry to the rift. Only send player inputs.
func _campaign(answer:String) -> bool:
	_story=_scene.get_node("StoryDialogueManager")
	if not await _advance_until(func():return GameState.flags.get("frost_arrived",false) and _hero.input_enabled,"landing"):return false
	await _wait_frames(22)
	await _shot("lake_landing.png")
	var village=_scene.get_node("FrostlakeNpcController")
	if not await _walk("move_right",0,3.18):return false
	if not await _walk("move_up",2,-.25):return false
	if not _check(village._nearest_npc.get("id","")=="luna","reach ranger"):return false
	await _key(KEY_F)
	if not await _advance_until(func():return GameState.flags.luna_met and _hero.input_enabled,"ranger"):return false
	await _wait_frames(13)
	if light_road:
		if not await _walk("move_left",0,2.41):return false
		if not await _walk("move_up",2,-2.55):return false
		if not _check(village._can_light,"find wheels"):return false
		await _key(KEY_F)
		await _wait_frames(15)
		var wheel=village._ui_layer.get_node("CausewayPanel")
		await _tap_control(wheel.inputs[0])
		await _key(KEY_1)
		await _key(KEY_3)
		if not await _advance_until(func():return GameState.flags.get("causeway_lit",false) and _hero.input_enabled,"light signal"):return false
		await _wait_frames(13)
		if not await _walk("move_down",2,-.43):return false
	if not lake_tone.is_empty():
		if not await _walk("move_right",0,6.28):return false
		if not await _walk("move_up",2,-1.72):return false
		if not _check(village._can_tune,"find listening post"):return false
		await _key(KEY_F)
		await _wait_frames(19)
		await _shot("owl.png")
		var panel=village._ui_layer.get_node_or_null("IceTuning")
		if not _check(panel!=null,"tuning panel"):return false
		if lake_tone=="harbor":await _key(KEY_1)
		else:await _tap_control(panel.choices[1])
		await _wait_frames(21)
		if not _check(GameState.flags.get("lake_tone","")==lake_tone,"select tuning"):return false
	if not await _walk("move_down",2,1.):return false
	if not await _walk("move_right",0,11.22):return false
	if not await _walk("move_up",2,-5.13):return false
	if not _check(village._nearest_chest.get("id","")=="chest_frost_pier","reach supply chest"):return false
	var purse:=GameState.gold
	await _tap_control(village._prompt)
	await _wait_frames(19)
	if not _check(GameState.gold==purse+180 and GameState.flags.chest_frost_pier,"supplies"):return false
	if not await _walk("move_up",2,-7.32):return false
	if not _check(village._near_departure,"reach pier"):return false
	if not await _resume_here("act2_frostlake_village"):return false
	if not _check(GameState.flags.get("causeway_lit",false)==light_road,"persist road"):return false
	if not _check(GameState.flags.get("lake_tone","")==lake_tone,"persist tuning"):return false
	await _shot("pier.png")
	await _key(KEY_F)
	_scene=await _arrive("act2_frostlake_battle")
	if not _scene or not await _ice_fight():return false
	_scene=await _arrive("act2_frostlake_village")
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(44)
	var save=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(save.gold==purse+700 and save.party.luna.recruited and save.flags.act2_frostlake_cleared and save.flags.bridge_reply==branch,"ranger and ice rewards saved"):return false
	print("ICE_RETURN gold=",save.gold," recruited=",save.party.luna.recruited)
	_story=_scene.get_node("StoryDialogueManager")
	if not await _walk("move_right",0,6.25):return false
	if not await _walk("move_up",2,-1.76):return false
	var iron:=GameState.get_item_count("star_iron")
	var scale_piece:=GameState.get_item_count("dragon_scale")
	await _key(KEY_F)
	if not await _advance_until(func():return GameState.flags.get("lake_note_claimed",false) and _hero.input_enabled,"white feather"):return false
	await _wait_frames(17)
	await _shot("letter.png")
	if not _check(GameState.get_item_count("star_iron")==iron+1 and GameState.get_item_count("dragon_scale")==scale_piece+1,"letter reward"):return false
	await _key(KEY_F)
	await _wait_frames(15)
	if not _check(_scene.get_node("FrostlakeNpcController")._ui_layer.has_node("IceTuning"),"revisit normal tuning"):return false
	await _key(KEY_ESCAPE)
	await _wait_frames(21)
	if not _check(GameState.get_item_count("dragon_scale")==scale_piece+1,"no duplicate note"):return false
	print("ICE_POST_DONE tone=",lake_tone," scales=",GameState.get_item_count("dragon_scale"))
	await _key(KEY_T)
	await _wait_frames(11)
	var atlas:=MobileTouchOverlay._warp_root
	await _tap_control(atlas.pins[4])
	if not _check(atlas._selected==4 and not atlas.depart.disabled,"rift unlocked"):return false
	await _shot("journey.png")
	await _tap_control(atlas.depart)
	_scene=await _arrive("act_wilderness_frontier")
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(32)
	print("RIFT_ARRIVAL ",_hero.global_position)
	var field=_scene.get_node("WildernessController")
	if not _check(_hero._followers.size()==4 and field._at_skiff,"five heroes at mooring"):return false
	await _shot("travellers.png")
	if not gift.is_empty():
		_story=_scene.get_node("StoryDialogueManager")
		await _key(KEY_F)
		await _wait_frames(33)
		var card=field._ui_layer.get_node_or_null("SkiffAnswer")
		if not _check(card!=null and GameState.exploration_blocked(),"launch panel"):return false
		await _shot("skiff.png")
		if gift=="chime":await _key(KEY_2)
		else:await _tap_control(card._choices[0])
		await _wait_frames(52)
		await _shot("launch.png")
		if not await _advance_until(func():return _hero.input_enabled,"return skiff"):return false
		var slot=JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
		if not _check(slot.flags.get("rift_skiff","")==gift and not GameState.skiff_available(),"saved "+gift):return false
		await _wait_frames(28)
	if not await _walk("move_up",2,-5.32):return false
	if not _check(field._near_dragon,"altar"):return false
	await _key(KEY_F)
	await _wait_frames(29)
	var vow=field._ui_layer.get_node_or_null("AltarAnswer")
	if not _check(vow!=null,"vow panel"):return false
	await _shot("vow.png")
	await _tap_control(vow._choices[0 if answer=="lantern" else 1])
	_scene=await _arrive("act_wilderness_battle")
	if not _scene or not await _dragon_fight(answer):return false
	_scene=await _arrive("act_wilderness_frontier")
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(36)
	if not _check(GameState.flags.wild_dragon_defeated and GameState.flags.get("rift_ending_seen",false),"dragon ending"):return false
	if not await _resume_here("act_wilderness_frontier"):return false
	if not _check(GameState.flags.wild_dragon_defeated and GameState.flags.get("rift_ending_seen",false) and GameState.flags.rift_answer==answer and GameState.flags.get("mine_early_crews",-1)==crews_goal and GameState.flags.act2_frostlake_cleared and GameState.party.luna.recruited,"final reload"):return false
	if not _check(GameState.flags.get("lake_first_tone","?")==lake_tone and GameState.flags.get("lake_note_claimed",false),"post and note saved"):return false
	if not _check(GameState.flags.get("rift_skiff","")==gift and _hero._followers.size()==4,"crew and boat restored"):return false
	print("CAMPAIGN_INPUT_DONE ",answer," branch=",branch," crews=",crews_goal," gold=",GameState.gold)
	return true

func _ice_fight() -> bool:
	var m=_scene.get_node("FrostlakeTacticsManager")
	_story=_scene.get_node("StoryDialogueManager")
	var turns:=0
	var won:=false
	for i in 1550:
		if not is_instance_valid(m):break
		if _story._phase in [1,2,3]:
			await _key(KEY_ENTER)
			await _wait_frames(4)
			continue
		if m.state==6 and not won:
			won=true
			await _wait_frames(40)
			await _shot("ice_won.png")
		if m.state not in [1,2]:
			await _wait_frames(5)
			continue
		var a:Dictionary=m._active_unit
		if turns==0:
			var wsp := m._warden.node.get_node("Sprite3D") as Sprite3D
			var warden_ok: bool = (wsp.visible and m._keeper._sprite_mode) or (m._keeper.is_visible_in_tree() and m._keeper.joints.size()==17 and not wsp.visible)
			if not _check(warden_ok,"warden model in the ice scene"):return false
			if not _check(m._tide.tone==lake_tone and m._tide.cells.size()==10,"first tide"):return false
			await _wait_frames(21)
			var safe:bool=m._tide.haven in m._tide.cells
			if not _check(safe==(light_road and lake_tone!="harbor"),"road protection"):return false
			print("ROAD_ROUTE lit=",light_road," safe=",safe," tone=",lake_tone)
			await _shot("ice.png")
		if m._round_num==1 and m.state==2 and a.id in ["luna","ash","baldo","lyra"]:
			var cells:={"luna":Vector2i(6,3),"ash":Vector2i(5,3),"baldo":Vector2i(6,2),"lyra":Vector2i(7,1)}
			if not _check(cells[a.id] in m._reachable_cells,"ice movement "+a.id):return false
			await _grid_key(m,cells[a.id])
			continue
		var command:=KEY_4
		var target:=Vector2i(-1,-1)
		if m._round_num==1:
			if a.id in ["luna","ash"]:
				command=KEY_3
				target=Vector2i(3,2) if a.id=="luna" else Vector2i(4,3)
				if a.id=="luna" and m._frost.faults.has(target):
					command=KEY_2
		else:
			var closest:=999
			for u in m._units:
				if not u.alive or u.team!="enemy":continue
				var d:=_distance(a.cell,u.cell)
				if d<closest:
					closest=d
					target=u.cell
			if a.sp>=3 and (a.id in ["luna","baldo","lyra"] or (a.id=="ash" and closest<=3)):command=KEY_5
			elif closest<=m._get_effective_range(a,a.atk_range):command=KEY_2
		print("ICE_ACTION ",m._round_num," ",a.id," key=",command-KEY_1+1)
		await _key(command)
		turns+=1
		if command in [KEY_2,KEY_3] or (command==KEY_5 and a.id=="ash"):
			if not _check(m.state==3 and target in m._targetable_cells,"ice attack"):return false
			await _grid_key(m,target)
		if turns>26:break
	return _check(won,"ice victory")

func _dragon_fight(answer:String) -> bool:
	var m=_scene.get_node("WildernessBattleManager")
	_story=_scene.get_node("StoryDialogueManager")
	var turns:=0
	var won:=false
	var reply_seen:=false
	var bells_seen:=false
	for i in 2200:
		if not is_instance_valid(m):break
		if _story._phase in [1,2,3]:
			if not won and not bells_seen and _story._phase==2 and _story._index==2:
				var arena=_scene.get_node("WildArena")
				var opening:Array=_story._dialogue_lines
				if not _check(arena.lit>0 and m._trial.knocks==0 and opening[2].get("fx")=="bells","opening memory"):return false
				if not _check(opening.size()==(7 if gift=="" else 8) and (gift=="" or opening.back().text.contains("小铜铃" if gift=="chime" else "白羽")),"opening gift"):return false
				bells_seen=true
				print("BELLS_INTRO gift=",gift," lines=",opening.size())
			if won and not reply_seen and _story._phase==2:
				var original:Array=_story._story_data.dialogue
				var lines:Array=_story._dialogue_lines
				var expected:Array=_story._story_data.skiff_lines.get(gift,[])
				if not _check(expected.size()==(0 if gift=="" else 3) and lines==original+expected,"gift appended to ending"):return false
				if _story._index==(0 if gift=="" else original.size()):
					if not _check(gift=="" or (lines[_story._index].speaker=="露娜" and lines[_story._index].text.contains("铜铃" if gift=="chime" else "翎毛")),"gift callback"):return false
					reply_seen=true
					print("OATH_REPLY ",answer," gift=",gift," lines=",lines.size())
			await _key(KEY_ENTER)
			await _wait_frames(5)
			continue
		if m.state==6 and not won:
			won=true
			print("DRAGON_WON turns=",turns," rounds=",m._round_num)
			await _wait_frames(40)
			await _shot("dragon_win.png")
		if m.state==7:return _check(false,"survive the rift")
		if m.state!=2:
			await _wait_frames(5)
			continue
		if turns==0:
			if not _check(m._trial.voice==answer and m._units.size()==8,"dragon roster"):return false
			await _wait_frames(21)
			var bells:=(1 if answer=="lantern" else 0)+(1 if gift=="chime" else 0)
			if not _check(m._trial.strike==(18 if gift=="veil" else 30) and m._trial.knocks==bells,"skiff effect"):return false
			if not _check(bells_seen and _scene.get_node("WildArena").lit==bells,"real first bell count"):return false
			var pair:Array=m._units.filter(func(u):return u.sentinel!=null)
			if not _check(pair.size()==2 and pair[0].sentinel.joints.size()==8 and pair[1].sentinel.joints.size()==4 and pair[0].face!=pair[1].face,"two different guards"):return false
			print("SKIFF_RESULT gift=",gift," first=",m._trial.strike," knocks=",bells)
			await _shot("dragon.png")
		var actor:Dictionary=m._active_unit
		var boss:Dictionary=m._get_dragon_unit()
		var skill:bool=actor.sp>=2 and not actor.is_heal
		var reach:int=actor.skill_range if skill else actor.atk_range
		var dest:Vector2i=actor.cell
		var aim:=boss
		var best:=-10000
		var steps:Array=m._reachable_cells.duplicate()
		steps.append(actor.cell)
		for p:Vector2i in steps:
			for u:Dictionary in m._units:
				if not u.alive or u.team!="enemy":continue
				var d:=_distance(p,u.cell)
				var value:=(170 if d<=reach else 0)-d*7-_distance(p,boss.cell)*3
				if u.is_dragon:value+=55
				if p in m._trial.cells:value-=37
				if value>best:
					best=value
					dest=p
					aim=u
		if dest!=actor.cell:
			await _grid_key(m,dest,true)
			for j in 80:
				if m.state==1:break
				await _wait_frames(1)
			if not _check(actor.cell==dest and m.state==1,"rift landing"):return false
		print("DRAGON_ACTION ",m._round_num," ",actor.id," -> ",aim.id," hp=",boss.hp)
		if _distance(actor.cell,aim.cell)>reach:
			await _key(KEY_4)
		else:
			await _key(KEY_3 if skill else KEY_2)
			if not _check(m.state==3 and aim.cell in m._targetable_cells,"rift attack"):return false
			await _grid_key(m,aim.cell,true)
		turns+=1
		if turns>50:break
	return _check(won and reply_seen,"dragon victory and ending")
