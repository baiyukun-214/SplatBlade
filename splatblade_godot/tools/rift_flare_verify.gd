extends "res://tools/rift_gallery_verify.gd"
## Isolated Mobile / Metal only. Play to phase two, wait for the real cross
## and defeat, then win the fire ending. No hp/turn/damage overrides.
var arena: WildernessBattleManager
var altar := Vector3.ZERO
var gold_before := 0
var scales_before := 0
var reel := false
var recorded_line := false
var recorded_cross := false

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
	north=get_viewport().get_visible_rect().size.x>1500
	reel=OS.get_environment("RIFT_REEL")=="1"
	GameState.reset_new_game(false)
	GameState.low_flash=not north
	GameState.autosave_enabled=true
	GameState.flags.merge({"prologue_won":true,"baldo_met":true,"act1_boss_cleared":true,"mine_cleared":true,"act2_frostlake_cleared":true,"luna_met":true},true)
	GameState.grant_battle_rewards(280,380,true)
	GameState.grant_battle_rewards(420,600,true,true)
	if not _check(preload("res://scripts/SkillPaths.gd").select("lyra","chain",true),"storm equipped"):return
	await area("act_wilderness_frontier")
	if not _check(GameState.save_game(),"fixture save"):return
	save_hash=FileAccess.get_sha256(GameState.SAVE_PATH)
	gold_before=GameState.gold
	scales_before=GameState.get_item_count("dragon_scale")
	print("FLARE_START width=",get_viewport().get_visible_rect().size," quiet=",GameState.low_flash)
	await steer(0.,-5.24)
	altar=_hero.global_position
	if not await _offer_fire():return
	if not await _cancel_target():return
	if not await _play_until_loss():return
	if not await _recover():return
	if not await _win():return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==save_hash,"manual protected through ending"):return
	if not await _title_continue():return
	if not _check(failures==0 and _failures==0 and not clipped,"party stayed on floor"):return
	print("RIFT_FLARE_DONE checks=",checks," taps=",_taps," failures=",_failures)
	_hero=null
	_story=null
	arena=null
	_scene=null
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	# Fixed simulation steps can outrun the platform's shutdown work.
	# Drain the final readback and leave a real second for worker threads.
	await RenderingServer.frame_post_draw
	for i in 64:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit.call_deferred(_failures)

func _offer_fire() -> bool:
	var field = _scene.get_node("WildernessController")
	if not _check(field._near_dragon and field._field.prompt.visible,"at altar"):return false
	await _tap_control(field._field.prompt)
	await _wait_frames(29)
	var vow = field._ui_layer.get_node_or_null("AltarAnswer")
	if not _check(vow!=null,"vow before combat"):return false
	await _shot("flare.png")
	await _tap_control(vow._choices[1])
	return await _arrival()

func _arrival() -> bool:
	_hero=null
	await _wait_frames(17)
	_scene=await _arrive("act_wilderness_battle")
	if not _scene:return false
	arena=_scene.get_node("WildernessBattleManager")
	_story=_scene.get_node("StoryDialogueManager")
	for i in 225:
		if arena.state==2:break
		if _story._phase in [1,2,3]:await _tap_screen(Vector2(660,588))
		await _wait_frames(5)
	await _wait_frames(25)
	var dock = arena._dock
	if not _check(arena.state==2 and arena._round_num==1 and arena._trial.voice=="flare" and arena._trial.knocks==0,"first turn fire"):return false
	if not _check(arena._units.all(func(u):return u.alive and u.hp==u.max_hp) and arena._units[1].spell=="storm","healthy party uses storm"):return false
	if not _check(dock.retreat.is_visible_in_tree() and dock.retreat.get_global_rect().size.y>=60. and not dock.retreat.get_global_rect().intersects(dock.buttons.get_global_rect()),"safe retreat button"):return false
	return _check(GameState.gold==gold_before and GameState.get_item_count("dragon_scale")==scales_before and not GameState.flags.get("wild_dragon_defeated",false),"no premature rewards")

func _cancel_target() -> bool:
	var initial := int(arena._active_unit.sp)
	var cell:Vector2i=arena._trial.chimes[0]
	var first := arena._dock.instruction
	await _shot("first.png")
	if not await _land(arena,cell):return false
	if not _check(first!=arena._dock.instruction,"updated exposure after move"):return false
	await _tap_control(arena._btn_skill)
	await _wait_frames(7)
	var valid:=arena._targetable_cells.duplicate()
	if not _check(arena.state==3 and not valid.is_empty(),"in targeting"):return false
	await _tap_control(arena._dock.retreat)
	await _wait_frames(10)
	var choice=arena._ui_layer.get_node_or_null("Retry")
	if not _check(choice!=null and choice.again.text=="继续战斗" and choice.retreat.text=="退回祭坛" and arena.state==0,"confirmation"):return false
	await _shot("cancel.png")
	await _tap_control(choice.again)
	await _wait_frames(8)
	if not _check(arena.state==3 and arena._active_unit.cell==cell and arena._active_unit.sp==initial and arena._targetable_cells==valid and arena._active_skill_mode=="skill","cancel preserves cell and skill"):return false
	await _shot("retained.png")
	await _tap_control(arena._btn_move)
	await _wait_frames(14)
	if not _check(arena.state==2 and first==arena._dock.instruction,"undo restores exposure"):return false
	GameState._notification(NOTIFICATION_APPLICATION_PAUSED)
	var slot = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(slot.current_scene.ends_with("act_wilderness_frontier.tscn") and slot.hero_pos.size()==3 and absf(slot.hero_pos[2]-altar.z)<.03,"pause at altar"):return false
	print("FLARE_PAUSE ",slot.hero_pos," ",slot.reason)
	if north:
		await _tap_control(arena._dock.retreat)
		await _wait_frames(8)
		await _tap_control(arena._ui_layer.get_node("Retry").retreat)
		if not await _altar_landing("voluntary"):return false
		return await _offer_fire()
	return true

func _altar_landing(tag: String) -> bool:
	_scene=await _arrive("act_wilderness_frontier")
	if not _scene:return false
	_hero=_scene.get_node("Party/HeroAsh")
	await _wait_frames(22)
	print("FLARE_LANDING ",tag," ",_hero.global_position)
	await _shot(tag+".png")
	return _check(_hero.input_enabled and _hero.global_position.distance_to(altar)<.05 and _scene.get_node("WildernessController")._near_dragon,"altar after "+tag)

func _play_until_loss() -> bool:
	var cross := false
	for i in 4000:
		if arena.state==7:
			await _wait_frames(18)
			print("FLARE_LOSS round=",arena._round_num," coins=",GameState.gold)
			await _shot("defeat.png")
			return _check(cross and recorded_line and recorded_cross and arena._ui_layer.has_node("Retry") and arena._units.all(func(u):return u.team!="player" or not u.alive),"natural loss")
		if arena.state==2:
			if arena._trial.phase==2 and not cross:
				await _wait_frames(19)
				cross=true
				await _shot("warning.png")
			# The first row is allowed to strike once. Then play to half
			# health and wait through all subsequent boss/guard actions.
			if cross or arena._round_num==1:
				await _tap_control(arena._btn_wait)
			else:
				await _settle_camera()
				if not await _play_attack_turn(arena):return false
		elif arena.state==5 and arena._active_unit.is_dragon and arena._trial.responding:
			if not await _watch_front():return false
		await _wait_frames(3)
	return _check(false,"defeat timeout")

func _watch_front() -> bool:
	var phase := arena._trial.phase
	var cells: Array[Vector2i]=arena._trial.cells.duplicate()
	var anchor:=arena._trial.anchor
	var power:=39 if phase==2 else 30
	var tag:="cross" if phase==2 else "line"
	var film:=not recorded_cross if phase==2 else not recorded_line
	var hp:Dictionary={}
	var chosen:Array[Vector2i]=[]
	for x in 10:
		for y in 6:
			var c:=Vector2i(x,y)
			if (y==anchor.y or (phase==2 and x==anchor.x)) and c!=arena._active_unit.cell:chosen.append(c)
	if not _check(cells==chosen and arena._trial.strike==power and arena._trial.marks.size()==cells.size(),"locked pattern "+tag):return false
	for hero in arena._units:
		if hero.team=="player" and hero.alive:hp[hero.id]=hero.hp
	var count:=0
	var round_at_start:=arena._round_num
	for i in 70:
		if is_instance_valid(arena._breath):break
		await _wait_frames(1)
	if not _check(is_instance_valid(arena._breath),"breath started"):return false
	var effect=arena._breath
	if not _check(effect._quiet==GameState.low_flash and effect._fury==(phase==2),"phase and low flash"):return false
	var frame:=0
	var last_distance:=-1.
	while is_instance_valid(effect) and frame<68:
		if film and (reel or frame in [11,19,23,27,32]):
			await _shot(tag+"_%02d.png"%frame)
		if not is_instance_valid(effect):break
		if film and frame==26:
			var areas:=arena._popup._canvas._areas
			for i in areas.size():
				for j in i:
					if not _check(not areas[i].intersects(areas[j]),"separate damage readouts"):return false
		var now:int=effect.impacted.size()
		if now!=count or frame==14:
			for j in range(count,now):
				var c:Vector2i=effect.impacted[j]
				var distance:=anchor.distance_to(c)
				if not _check(c in cells and effect.impacted.count(c)==1 and distance>=last_distance,"unique increasing arrival"):return false
				last_distance=distance
			for hero in arena._units:
				if not hp.has(hero.id):continue
				var expected:=int(hp[hero.id])
				if hero.cell in effect.impacted:expected=maxi(0,expected-power)
				if not _check(hero.hp==expected,"damage timing "+str(hero.id)):return false
			count=now
		frame+=1
		await _wait_frames(1)
	print("FLARE_BREATH round=",round_at_start," phase=",phase," cells=",count," power=",power," anchor=",anchor," party=",hp)
	if not _check(count==cells.size() and not is_instance_valid(effect),"one impact per red cell"):return false
	if phase==2:recorded_cross=true
	else:recorded_line=true
	return true

func _recover() -> bool:
	var panel=arena._ui_layer.get_node("Retry")
	if not _check(panel.again.text=="重新挑战" and panel.retreat.text=="退回祭坛","defeat control labels"):return false
	if north:
		await _tap_control(panel.again)
		if not await _arrival():return false
		await _shot("retry.png")
		return true
	await _tap_control(panel.retreat)
	if not await _altar_landing("retreated"):return false
	return await _offer_fire()

func _win() -> bool:
	var victory:=false
	var dialogue:=false
	var phase_two:=false
	var actions:=0
	for i in 1650:
		if not is_instance_valid(arena):break
		if arena.state==7:return _check(false,"second defeat")
		if not victory and arena.state==6:
			victory=true
			await _wait_frames(36)
			await _shot("victory.png")
			continue
		if _story._phase in [1,2,3]:
			if _story._phase==2 and not dialogue:
				await _wait_frames(20)
				if not _check(str(_story._dialogue_lines[0].text).contains("第三发红焰"),"fire ending"):return false
				await _shot("ending.png")
				dialogue=true
			await _tap_screen(Vector2(655,591))
			await _wait_frames(6)
			continue
		if arena.state==2:
			if arena._trial.phase==2:phase_two=true
			# The flare bonus can finish the fight before the next plan.
			# On 16:9 hold the last action to exercise the second forecast.
			if not north and arena._round_num==3 and arena._active_unit.id=="luna":
				await _tap_control(arena._btn_wait)
				actions+=1
				continue
			await _settle_camera()
			if not await _play_attack_turn(arena):return false
			if arena._round_num==2 and arena._active_unit.id=="baldo":
				await _shot("baldo.png")
			actions+=1
		await _wait_frames(4)
	print("FLARE_RESULT victory=",victory," ending=",dialogue," second_plan=",phase_two," actions=",actions)
	if not _check(victory and dialogue and (phase_two or (north and actions==15)),"fire result"):return false
	if not await _altar_landing("won"):return false
	print("FLARE_VICTORY actions=",actions," coins=",GameState.gold," scales=",GameState.get_item_count("dragon_scale"))
	return _check(GameState.gold==gold_before+800 and GameState.get_item_count("dragon_scale")==scales_before+3 and GameState.flags.rift_ending_seen and GameState.flags.dragon_pact_unlocked,"one victory reward")

func _title_continue() -> bool:
	var hud:=MobileTouchOverlay._perimeter
	await _tap_control(hud.menu_key)
	await _wait_frames(9)
	await _tap_control(hud.drawer.get_child(3))
	await _wait_frames(12)
	var atlas:=MobileTouchOverlay._warp_root
	if not _check(atlas.save.is_visible_in_tree(),"atlas return"):return false
	await _tap_control(atlas.save)
	_hero=null
	var title=await _arrive("title_screen")
	if not title:return false
	await _wait_frames(60)
	await _shot("title.png")
	for item: Dictionary in title._menu_items:
		if item.id=="continue":
			await _tap_control(item.btn)
			break
	if not await _altar_landing("resume"):return false
	return _check(GameState.flags.rift_answer=="flare" and GameState.flags.rift_ending_seen and GameState.flags.dragon_pact_unlocked and GameState.party.lyra.specialization=="storm" and GameState.gold==gold_before+800 and GameState.get_item_count("dragon_scale")==scales_before+3,"title restores flare")
