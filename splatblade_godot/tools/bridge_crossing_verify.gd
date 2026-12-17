extends "res://tools/foundry_route_verify.gd"
## Mobile-only. Start from the real title, never teleport or set campaign flags.
const State := BridgeTacticsManager.BattleState
var saved_battle: Dictionary
var saved_crossing: Dictionary
var dimmed := OS.get_environment("BRIDGE_LOW_FLASH")=="1"
var saw_flash := false
var saw_shake := false

func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(_tactics) and _tactics is BridgeTacticsManager and _tactics._boss_flash_rect:
		saw_flash = saw_flash or _tactics._boss_flash_rect.color.a>.05
		saw_shake = saw_shake or _tactics._camera_rig._shake_strength>.01

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	_transition = SceneTransition
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85.
	MobileTouchOverlay._pad_right = 65.
	MobileTouchOverlay._pad_bottom = 54.
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	wide = get_viewport().get_visible_rect().size.x>1500
	branch = "lamp" if wide else "bell"
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	if not _check(GameState.save_game(),"seed separate manual"):return
	manual = FileAccess.get_sha256(GameState.SAVE_PATH)
	if not await _start() or not await _sign() or not await _fight() or not await _town_visit():return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==manual and _save().flags.get("red_iron_map_unlocked",false),"map checkpoint protects manual"):return
	if not await _check_saves():return
	if not _check(GameState.low_flash==dimmed and GameState.read_low_flash()==dimmed,"preference after resume"):return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==manual,"manual unchanged"):return
	if not _check(_failures==0 and failures==0 and not clipped,"touch route"):return
	_hero = null
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	print("CROSSING_DONE checks=",checks," taps=",_taps," failures=",_failures)
	get_tree().quit(_failures)

func _portrait(stage: String) -> bool:
	for stem: String in ["ash","lyra","mia"]:
		var sprite := _scene.get_node("Party/Hero"+stem.capitalize()+"/Sprite3D") as Sprite3D
		if not _check(sprite.visible and sprite.texture!=null and sprite.texture.resource_path.contains("hero_"+stem),"sprite "+stage+" "+stem):return false
		print("CROSSING_TEXTURE ",stage," ",sprite.texture.resource_path," ",sprite.texture.get_size()," frames=",sprite.hframes,"x",sprite.vframes," frame=",sprite.frame)
	return true

func _start() -> bool:
	get_tree().change_scene_to_file("res://scenes/title/title_screen.tscn")
	var title = await _arrive("title_screen")
	if not title:return false
	await _wait_frames(55)
	await _shot("title.png")
	var prefs: Button = title._effects_btn
	var footer: Rect2 = title._save_hint_lbl.get_global_rect()
	for btn: Button in [prefs,title._replay_btn]:
		var box := btn.get_global_rect()
		if not _check(not box.intersects(footer) and box.position.x>=84 and box.end.x<=get_viewport().get_visible_rect().size.x-64. and box.end.y<=get_viewport().get_visible_rect().size.y-53.,"title controls "+str(box)):return false
	print("CROSSING_SETTING initial=",GameState.low_flash," desired=",dimmed)
	var initial := GameState.low_flash
	await _tap_control(prefs)
	if not _check(GameState.low_flash!=initial and GameState.read_low_flash()!=initial,"toggle preference"):return false
	if GameState.low_flash!=dimmed:await _tap_control(prefs)
	await _wait_frames(6)
	if not _check(GameState.low_flash==dimmed and prefs.text.ends_with("开" if dimmed else "关") and not title._transitioning,"effects label"):return false
	await _shot("setting.png")
	for item: Dictionary in title._menu_items:
		if item.id=="new":
			await _tap_control(item.btn)
			break
	_scene = await _arrive("m0_border_bridge")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	_story = _scene.get_node("StoryDialogueManager")
	_tactics = _scene.get_node("BridgeTacticsManager")
	if not _check(_save().current_scene.ends_with("m0_border_bridge.tscn") and FileAccess.get_sha256(GameState.SAVE_PATH)==manual,"manual after new game"):return false
	if not await _advance_until(func():return _hero.input_enabled and _story._phase==0,"intro"):return false
	await _wait_frames(33)
	await _shot("bridge.png")
	return _portrait("explore")

func _west(limit: float) -> bool:
	if not await _wait_for(func():return MobileTouchOverlay._explore_touch_layer.visible,1.,"joystick active"):return false
	await _wait_frames(8)
	push(Vector3.LEFT,.81)
	if not _check(MobileTouchOverlay.joystick_touch_idx==1,"stick captured"):return false
	for i in 170:
		await _wait_frames(1)
		if not _hero.input_enabled or _hero.global_position.x<=limit:break
	await release_stick()
	print("CROSSING_WALK ",_hero.global_position," ",_story._phase)
	if limit< -5.8:
		return _check(_hero.in_tactics and _tactics._units.size()==9,"ambush formation")
	return _check(_hero.global_position.x<=limit+.23,"reached "+str(limit))

func _sign() -> bool:
	if not await _west(-1.47):return false
	if not _check(_tactics._field.prompt.is_visible_in_tree(),"guard prompt"):return false
	await _shot("guard.png")
	await _tap_control(_tactics._field.prompt)
	if not await _advance_until(func():return GameState.flags.get("prologue_guard_examined",false) and _hero.input_enabled,"guard"):return false
	if not await _west(-3.86):return false
	if not await _advance_until(func():return _tactics._ui_layer.has_node("BridgeReply"),"reply"):return false
	var panel = _tactics._ui_layer.get_node("BridgeReply")
	await _wait_frames(24)
	var rect: Rect2 = panel.plate.get_global_rect()
	if not _check(rect.position.x>=84. and rect.end.x<get_viewport().get_visible_rect().size.x-63. and rect.end.y<=get_viewport().get_visible_rect().size.y-53.,"safe reply "+str(rect)):return false
	await _shot("reply.png")
	await _tap_control(panel.choices[0 if wide else 1])
	await _wait_frames(22)
	await _shot("answer.png")
	await _wait_frames(22)
	if not _check(_hero.input_enabled and _save().flags.get("bridge_reply","")==branch,"choice saved"):return false
	if not await _west(-5.85):return false
	if not await _advance_until(func():return _tactics.state==State.PLAYER_COMMAND,"ambush"):return false
	await _wait_frames(20)
	await _shot("banner.png")
	var marker := get_viewport().get_camera_3d().unproject_position(_tactics._grid_to_world(_tactics._escort_guide.tile))
	if not _check(_tactics._banner_panel.visible and not _tactics._banner_panel.get_global_rect().grow(40).has_point(marker),"clear hint"):return false
	await _wait_frames(45)
	await _shot("open.png")
	if not _check(_tactics._units.size()==9 and _tactics._units[1].skill_range==(4 if wide else 5) and _tactics._units[2].move==(5 if wide else 4),"reply stats"):return false
	return _portrait("battle")

func _opening() -> bool:
	var b := _tactics
	var guide := b._escort_guide
	var start: Vector2i = b._active_unit.cell
	var sp_before := int(b._active_unit.sp)
	var destination := Vector2i(5,2)
	if not _check(guide.tile==destination and guide.caption.contains("撤销"),"mobile tutorial "+guide.caption+" "+str(guide.tile)):return false
	var p := get_viewport().get_camera_3d().unproject_position(b._grid_to_world(destination))
	finger(p,true)
	MobileTouchOverlay.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	finger(p,false)
	await _wait_frames(8)
	if not _check(b.state==State.PLAYER_COMMAND and b._active_unit.cell==start,"lost focus release ignored"):return false
	for i in 2:
		await _tap_cell(destination)
		await _wait_frames(34)
		if not _check(b.state==State.PLAYER_COMMAND and b._active_unit.cell==destination and b._can_undo(),"move "+str(i)+" "+str(b._active_unit.cell)):return false
		await _tap_control(b._btn_skill)
		await _wait_frames(9)
		if not _check(b.state==State.PLAYER_TARGET and not b._btn_undo.disabled and b._dock.cancel_target,"cancel selected"):return false
		await _tap_cell(Vector2i(4,2))
		await _wait_frames(12)
		if not _check(b.has_pending_action() and b._active_unit.sp==sp_before and not b._breach_open,"safe staging "+str(b._hovered_cell)+" "+str(b.state)):return false
		if i==0:
			await _shot("forecast.png")
			await _tap_control(b._btn_undo)
			await _wait_frames(8)
			if not _check(b._can_undo() and not b.has_pending_action() and b._active_unit.cell==destination and b._active_unit.sp==sp_before,"cancel only"):return false
			await _shot("undo.png")
			await _tap_control(b._btn_undo)
			await _wait_frames(13)
			if not _check(b._active_unit.cell==start and not b._can_undo() and not b._dock.cancel_target and b._active_unit.sp==sp_before,"back to origin"):return false
		else:
			if not await _confirm_strike("ash"):return false
			_ash_opened_breach = true
	if not await _wait_for(func():return b.state==State.PLAYER_COMMAND and b._active_unit.id=="lyra",8.,"next hero"):return false
	await _wait_frames(24)
	await _shot("breach.png")
	if not _check(b._breach_open and b._units[0].sp==sp_before-2,"breach spent once"):return false
	if wide:
		var lyra_sp := int(b._active_unit.sp)
		await _tap_cell(b._units[0].cell)
		if not _check(b._active_unit.id=="lyra" and b._active_unit.sp==lyra_sp,"spent hero stays spent"):return false
		await _tap_cell(b._units[2].cell)
		if not _check(b._active_unit.id=="mia" and b._escort_guide.tile in b._reachable_cells,"tap Mia first"):return false
	GameState.notification(NOTIFICATION_APPLICATION_PAUSED)
	saved_battle = _save()
	print("CROSSING_PAUSE ",saved_battle.current_scene," ",saved_battle.hero_pos)
	return _check(saved_battle.current_scene.ends_with("m0_border_bridge.tscn") and saved_battle.hero_pos.size()==3 and absf(saved_battle.hero_pos[0]+5.33)<.02,"battle resume point")

func _confirm_strike(id: String) -> bool:
	var b := _tactics
	var target: Dictionary = b._pending_action.target
	var before := int(target.hp)
	var actor: Dictionary = b._active_unit
	var sp := int(actor.sp)
	var forecast := str(b._forecast_hp_lbl.text)
	var aim: Vector2i = b._push_destination(actor.cell,target) if id=="ash" else target.cell
	var cell: Vector2i = target.cell
	var contact := 0
	var windup := false
	var rays := false
	var steady := false
	await _tap_control(b._forecast_confirm)
	for i in range(1,31):
		if i==5:
			windup = b._vfx.has_node("StarGather" if id=="ash" else "StormCurrent")
		if id=="ash" and b._vfx.has_node("StarSplinters"):rays=true
		if b._vfx.has_node("SteadyBolt"):steady=true
		if OS.get_environment("BRIDGE_REEL")=="1":
			await _shot("%s_cast_%02d.png"%[id,i])
		if contact==0 and target.hp!=before:contact=i
		await _wait_frames(1)
	print("CROSSING_HIT ",id," ",cell," -> ",target.cell," frame=",contact," hp=",before," -> ",target.hp," sp=",sp," -> ",actor.sp)
	if not _check(windup and (rays or id!="ash"),"windup and impact "+id):return false
	if id=="lyra" and not _check(steady==dimmed and not b._vfx.has_node("SteadyBolt"),"lightning profile"):return false
	if not _check(forecast=="HP %d → %d"%[before,target.hp] and target.cell==aim,"forecast matches "+id):return false
	for effect: String in ["StarGather","StarSplinters","StormCurrent","SpellSigil","SwordRibbon"]:
		if not _check(not b._vfx.has_node(effect),"expired "+effect):return false
	return _check(contact>0 and actor.sp==sp-2 and target.hp<before and (target.cell!=cell)==(id=="ash"),"cost and knockback "+id)

func _fight() -> bool:
	if not await _opening():return false
	var b := _tactics
	var evacuated := false
	for i in 600:
		if b.state==State.VICTORY:break
		if _failures>0:return false
		if b.state in [State.PLAYER_COMMAND,State.PLAYER_TARGET]:
			var actor: Dictionary = b._active_unit
			print("CROSSING_ACT ",b._round_num," ",actor.id," ",actor.cell," staged=",b.has_pending_action())
			if b.has_pending_action():
				if actor.id=="lyra" and b._round_num==1:
					if not await _confirm_strike("lyra"):return false
				else:
					await _tap_control(b._forecast_confirm)
			elif b.state==State.PLAYER_TARGET:
				return _check(false,"missed target")
			elif actor.id=="lyra" and not _lyra_cast and not wide:
				await _tap_control(b._btn_skill)
				await _wait_frames(8)
				await _tap_cell(Vector2i(4,1))
				_lyra_cast = true
				if not _check(b.has_pending_action(),"long range"):return false
			elif actor.id=="mia" and not b._has_unit_moved(actor):
				await _settle_camera()
				await _wait_frames(10)
				var next: Vector2i = b._escort_guide.tile
				if not _check(next in b._reachable_cells,"suggested escape "+str(next)+" "+b._escort_guide.caption):return false
				if next==ESCAPE:evacuated = true
				await _shot("exit.png" if evacuated else "approach.png")
				await _tap_cell(next)
			else:await _take_hero_turn()
		elif b.state==State.ENEMY_TURN and not b._fast_forward:
			await _tap_control(b._btn_fast)
		await _wait_frames(6)
	await _wait_frames(2)
	print("CROSSING_FEEDBACK low_flash=",GameState.low_flash," boss_flash=",saw_flash," shake=",saw_shake)
	if not _check(saw_flash!=dimmed and saw_shake!=dimmed,"flash and shake profile"):return false
	return _check(evacuated and b.state==State.VICTORY and b._kain_forced_ult_done,"escort complete")

func _town_visit() -> bool:
	if not await _advance_until(func():return SceneTransition._loading,"aftermath"):return false
	_hero = null
	saved_crossing = _save()
	if not _check(saved_crossing.flags.prologue_won and saved_crossing.current_scene.ends_with("act1_red_iron_town.tscn"),"handoff save"):return false
	await _shot("loading.png")
	_scene = await _arrive("act1_red_iron_town")
	if not _scene:return false
	_story = _scene.get_node("StoryDialogueManager")
	_hero = _scene.get_node("Party/HeroAsh")
	if not await _advance_until(func():return _story._phase==2,"town dialogue"):return false
	await _wait_frames(63)
	print("CROSSING_ARRIVAL ",_story._full_text)
	await _shot("arrival.png")
	if not _check(_story._full_text.contains("七颗灯钉" if wide else "涵洞"),"town reply"):return false
	if not await _advance_until(func():return GameState.flags.get("town_arrived",false) and _hero.input_enabled,"town control"):return false
	await _wait_frames(24)
	await _shot("town.png")
	if not _portrait("town"):return false
	if not _check(not GameState.exploration_blocked() and not SceneTransition._root.visible and not _hero.in_tactics and Engine.time_scale==1.,"control restored"):return false
	await steer(-3.84,2.)
	await steer(-3.84,-.67)
	var river = _scene.find_child("RiverRelay",true,false)
	if not _check(river!=null and river._signal==branch and _save().flags.town_arrived,"town relay"):return false
	var ctrl = _scene.get_node("TownNpcController")
	await _shot("smith.png")
	if not _check(ctrl._field.prompt.visible,"smith interaction"):return false
	await _tap_control(ctrl._field.prompt)
	await _wait_frames(58)
	print("CROSSING_SMITH ",_story._full_text)
	await _shot("smith_reply.png")
	if not _check(_story._full_text.contains("七颗星" if wide else "涵洞"),"smith reply"):return false
	if not await _advance_until(func():return GameState.flags.get("baldo_met",false) and _hero.input_enabled,"smith"):return false
	return _check(GameState.get_active_objective().contains("三号井"),"next objective")

func _check_saves() -> bool:
	for data: Dictionary in [saved_battle,saved_crossing]:
		var file := FileAccess.open(GameState.AUTOSAVE_PATH,FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		if not _check(GameState.load_game() and GameState.flags.get("bridge_reply")==branch,"read checkpoint"):return false
		var dest := GameState.get_safe_resume_scene()
		await area(dest.get_file().get_basename())
		print("CROSSING_RESUME ",dest," ",_hero.global_position)
		if data==saved_battle:
			if not _check(dest.ends_with("m0_border_bridge.tscn") and _hero.input_enabled and not _hero.in_tactics and _hero.global_position.distance_to(Vector3(-5.33,0,.15))<.35,"reload before ambush"):return false
			await _shot("resume.png")
		else:
			if not _check(dest.ends_with("act1_red_iron_town.tscn") and not _hero.input_enabled and not GameState.flags.get("town_arrived",false),"town story resumes"):return false
			_story = _scene.get_node("StoryDialogueManager")
			if not await _advance_until(func():return _hero.input_enabled and GameState.flags.get("town_arrived",false),"resume arrival"):return false
	return true
