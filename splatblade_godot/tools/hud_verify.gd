extends "res://tools/bridge_route.gd"
## Input and geometry regression for the five tactical layouts. Run in an audit project only.
func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _fit(c: Control) -> bool:
	var bounds := c.get_global_rect()
	var safe := Rect2(0.,0.,get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y)
	safe.position.x += MobileTouchOverlay._pad_left
	safe.size.x -= MobileTouchOverlay._pad_left+MobileTouchOverlay._pad_right
	safe.size.y -= MobileTouchOverlay._pad_bottom
	return _check(c.is_visible_in_tree() and safe.grow(1.).encloses(bounds),"unsafe %s %s within %s"%[c.name,bounds,safe])

func _geometry(m) -> bool:
	var d = m._dock
	var t = m._turn_header
	if not _fit(t._goal) or not _fit(t._rail) or not _fit(d.actor_card) or not _fit(d.commands):return false
	if not _check(not t._goal.get_global_rect().intersects(t._rail.get_global_rect()),"clear order"):return false
	if not _check(not d.actor_card.get_global_rect().intersects(d.commands.get_global_rect()),"clear commands"):return false
	var prev := 0.
	for b: Button in d.buttons.values():
		if not _fit(b):return false
		if not _check(b.get_global_rect().position.x>=prev,"separate targets"):return false
		prev=b.get_global_rect().end.x
	print("HUD_BOUNDS ",m.name," view=",get_viewport().get_visible_rect().size," order=",t._rail.get_global_rect()," actions=",d.commands.get_global_rect())
	return true

func _load_battle(path:String, manager: String) -> Node:
	get_tree().change_scene_to_file("res://scenes/world/"+path+".tscn")
	_scene=await _arrive(path)
	_story=_scene.get_node("StoryDialogueManager")
	var m=_scene.get_node(manager)
	if path=="m0_border_bridge":
		_hero=_scene.get_node("Party/HeroAsh")
		if not await _advance_until(func():return _hero.input_enabled,"bridge entry"):return null
		m.start_bridge_ambush()
	if not await _advance_until(func():return m.state in [1,2],"start "+path):return null
	await _wait_frames(45)
	for shortcut in [KEY_C, KEY_I, KEY_B, KEY_TAB]:
		await _key(shortcut)
		if not _check(not PartyMenuOverlay._is_open and not PartyMenuOverlay._can_open(), "combat blocked menu %s %s" % [path, shortcut]):return null
	return m

func _contact(point: Vector2, down: bool, index: int) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = point
	get_viewport().push_input(touch, true)

func _swipe(point: Vector2, offset: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.relative = offset
	drag.position = point + offset
	get_viewport().push_input(drag, true)

# Use an actual legal destination. A missed tap must fail the positive control.
func _verify_world_input(manager, tag: String) -> bool:
	if not MobileTouchOverlay.mobile_active:
		return true
	var bridge := tag == "bridge"
	if not bridge and manager.state == 1:
		await _tap_control(manager._btn_move)
	await _settle_camera()
	var before: Vector2i = manager._active_unit.cell
	var state_before: int = manager.state
	var point := Vector2.ZERO
	var dest := Vector2i(5,2)
	var view := get_viewport().get_visible_rect().size
	if bridge:
		point = get_viewport().get_camera_3d().unproject_position(manager._grid_to_world(dest))
	else:
		var best := INF
		for cell: Vector2i in manager._reachable_cells:
			if cell == before: continue
			var world: Vector3 = RedIronMineBuilder.grid_to_world(cell) if tag == "rift" else manager._board.grid_to_world(cell)
			var p := get_viewport().get_camera_3d().unproject_position(world + Vector3.UP * 0.14)
			var d := p.distance_to(view * 0.5)
			if d < best and p.y > 145 and p.y < view.y - 215:
				best = d
				point = p
				dest = cell
	if not _check(point != Vector2.ZERO, tag + " reachable point"): return false
	var rig: Hd2dCameraRig = manager._camera_rig
	var yaw := rig._target_yaw_deg
	var zoom := rig._target_zoom_scale
	_contact(point, true, 1)
	_swipe(point, Vector2(26, 0))
	_contact(point, false, 1)
	if not _check(rig._target_yaw_deg != yaw and manager.state == state_before, tag + " orbit excludes tap"):return false
	rig._target_yaw_deg = yaw
	for reverse in [false, true]:
		var second := point + Vector2(110, 0)
		_contact(point, true, 1)
		_contact(second, true, 2)
		_swipe(point, Vector2(-10, 0))
		_contact(point if reverse else second, false, 1 if reverse else 2)
		_contact(second if reverse else point, false, 2 if reverse else 1)
		if not _check(rig._target_zoom_scale != zoom and rig._touch_points.is_empty() and manager.state == state_before and manager._active_unit.cell == before, tag + " pinch release " + str(reverse)): return false
		rig._target_zoom_scale = zoom
	await _tap_screen(point)
	# A three-cell walk takes longer than 34 frames at 60 Hz.
	if not await _advance_until(func():return manager._active_unit.cell == dest and manager.state in [1,2], tag + " finish movement"):return false
	print("WORLD_INPUT ", tag, " from=", before, " target=", dest, " after=", manager._active_unit.cell)
	if not _check(manager._active_unit.cell == dest, tag + " tap after pinch"):return false
	if bridge:
		if not await _advance_until(func():return manager._btn_undo.is_visible_in_tree() and not manager._btn_undo.disabled, "undo ready after pinch"):return false
		await _tap_control(manager._btn_undo)
		if not await _advance_until(func():return manager.state == 1 and manager._active_unit.cell == before, "undo input probe"): return false
	return true

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	if OS.has_environment("HUD_TOUCH"):
		MobileTouchOverlay.mobile_active=true
		get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile", 1.45))
		await _wait_frames(3)
		MobileTouchOverlay._pad_left=85.
		MobileTouchOverlay._pad_right=85.
		MobileTouchOverlay._pad_bottom=54.
	GameState.reset_new_game(false)
	GameState.autosave_enabled=false
	GameState.pending_prologue_intro=false
	_tactics=await _load_battle("m0_border_bridge","BridgeTacticsManager")
	if not _tactics or not _geometry(_tactics):return
	if not await _verify_world_input(_tactics, "bridge"):return
	await _shot("bridge.png")
	var header = _tactics._turn_header
	var ash = header._rail.get_node("TurnCard_ash")
	await _tap_control(header._rail.get_node("TurnCard_heavy_2"))
	if not _check(header.intel.visible and header.intel.viewing=="heavy_2" and _tactics._active_unit.id=="ash","inspect guard"):return
	await _wait_frames(18)
	var guard:Node3D=header.intel._units.heavy_2.node
	var point:=get_viewport().get_camera_3d().unproject_position(guard.global_position+Vector3.UP*.88)
	if not _check(header.intel._marker.is_visible_in_tree() and header.intel._marker.global_position.distance_to(point)<5.,"follow guard"):return
	await _shot("intel.png")
	await _tap_control(header._rail.get_node("TurnCard_heavy_2"))
	if not _check(not header.intel.visible,"close details"):return
	await _tap_control(_tactics._btn_fast)
	if not _check(_tactics._fast_forward,"enemy speed armed"):return
	await _key(KEY_4)
	if not _check(not _tactics._fast_forward,"enemy speed off"):return
	await _tap_cell(Vector2i(5,2))
	if not await _advance_until(func():return _tactics.state==1 and not _tactics._btn_undo.disabled,"step"):return
	await _tap_control(_tactics._btn_undo)
	if not await _advance_until(func():return _tactics.state==1 and _tactics._active_unit.cell==Vector2i(8,2),"undo"):return
	await _tap_cell(Vector2i(5,2))
	if not await _advance_until(func():return _tactics.state==1 and not _tactics._btn_undo.disabled,"step again"):return
	await _tap_control(_tactics._btn_skill)
	await _tap_cell(Vector2i(4,2))
	if not _check(_tactics.has_pending_action() and _tactics._forecast_confirm.is_visible_in_tree(),"skill preview"):return
	await _wait_frames(14)
	await _shot("confirm.png")
	await _tap_control(_tactics._btn_skill)
	if not _check(not _tactics.has_pending_action() and _tactics.state==1,"touch cancel"):return
	await _key(KEY_R)
	await _tap_cell(Vector2i(4,2))
	await _tap_control(_tactics._forecast_confirm)
	if not _check(not header.visible and not _tactics._dock.visible,"fold during cut-in"):return
	if not await _advance_until(func():return _tactics._ash_result_active and _tactics._ash_ultimate.showing_result,"impact"):return
	await _wait_frames(12)
	if not _fit(_tactics._dock.result_slot) or not _check(not _tactics._dock.commands.visible,"result only"):return
	await _shot("impact.png")
	if not await _advance_until(func():return _tactics.state==1,"next ally"):return
	await _wait_frames(25)
	if not _check(header.visible and _tactics._dock.commands.is_visible_in_tree() and header._rail.get_node("TurnCard_ash")==ash and "ash" in header._spent,"restore and reuse"):return
	await _shot("spent.png")
	await _key(KEY_2)
	await _key(KEY_2)
	if not await _advance_until(func():return _tactics.state==5 and not _tactics._active_unit.is_empty(),"enemy"):return
	if not _check(not _tactics._btn_wait.is_visible_in_tree() and _tactics._btn_fast.is_visible_in_tree(),"enemy compact"):return
	await _tap_control(_tactics._btn_fast)
	if not _check(_tactics._fast_forward,"speed in combat"):return
	await _wait_frames(6)
	await _shot("enemy.png")
	GameState.flags.baldo_met=true
	var mine=await _load_battle("act1_red_iron_mine","ElevationTacticsManager")
	if not mine or not _geometry(mine):return
	if not _check(mine._btn_ult.disabled and not mine._btn_skill.disabled,"SP gate"):return
	await _shot("mine.png")
	await _key(KEY_3)
	await _key(KEY_ESCAPE)
	if not _check(mine.state==1 and mine._dock._active=="","keyboard cancel"):return
	if not await _verify_world_input(mine, "mine"):return
	GameState.flags.mine_cleared=true
	GameState.flags.mine_early_crews=1
	var furnace=await _load_battle("act1_furnace_boss","FurnaceBossManager")
	if not furnace or not _geometry(furnace) or not _fit(furnace._orders.bell):return
	if not _check(not furnace._orders.bell.get_global_rect().intersects(furnace._dock.actor_card.get_global_rect()),"valve clear"):return
	await _shot("furnace.png")
	await _tap_control(furnace._orders.bell)
	if not _check(furnace._cooled and furnace._crew_calls==0,"valve"):return
	if not await _verify_world_input(furnace, "furnace"):return
	GameState.flags.act1_boss_cleared=true
	GameState.flags.frost_arrived=true
	GameState.flags.luna_met=true
	GameState.flags.causeway_lit=true
	var ice=await _load_battle("act2_frostlake_battle","FrostlakeTacticsManager")
	if not ice or not _geometry(ice) or not _fit(ice._retreat):return
	if not _check(ice._turn_header._rail.get_child_count()==10 and not ice._tide_panel.get_global_rect().intersects(ice._dock.actor_card.get_global_rect()),"ten units"):return
	await _shot("lake.png")
	await _tap_control(ice._turn_header._rail.get_node("TurnCard_warden"))
	await _wait_frames(12)
	await _shot("warden.png")
	await _tap_control(ice._btn_skill)
	if not _check(ice.state==3 and not MobileTouchOverlay._btn_context_skip.visible,"touch target"):return
	await _tap_control(ice._btn_skill)
	if not _check(ice.state==1,"repeat skill cancels"):return
	await _tap_control(ice._btn_move)
	if not _check(ice.state==2,"move again"):return
	if not await _verify_world_input(ice, "ice"):return
	for id in GameState.party:
		GameState.party[id].recruited=true
		GameState.party[id].level=4
	GameState.flags.rift_answer="lantern"
	GameState.flags.rift_skiff="chime"
	GameState.wilderness_encounter_mode="dragon_boss"
	var rift=await _load_battle("act_wilderness_battle","WildernessBattleManager")
	if not rift or not _fit(rift._dock.buttons):return
	await _shot("rift.png")
	await _tap_control(rift._dock._faces.get_node("TurnCard_drake_1"))
	print("SENTINEL_SELECTION ",rift._dock.intel.viewing, " state=",rift.state, " rect=", rift._dock._faces.get_node("TurnCard_drake_1").get_global_rect())
	if not _check(rift._dock.intel.viewing=="drake_1" and rift.state==2,"identify sentinel"):return
	await _wait_frames(15)
	await _shot("sentinel.png")
	await _tap_control(rift._dock._faces.get_node("TurnCard_drake_1"))
	await _grid_key(rift,rift._trial.chimes[0],true)
	await _wait_frames(24)
	if not _check(rift._dock.can_chime and rift._dock.knocks==2,"chime available"):return
	await _shot("chime.png")
	await _tap_control(rift._btn_wait)
	if not _check(rift._trial.broken,"interrupt"):return
	GameState.flags.dragon_pact_unlocked=true
	if not await _advance_until(func():return rift._active_unit.id=="lyra" and rift.state==2,"pact"):return
	rift._set_commands_enabled(true)
	await _wait_frames(32)
	if not _fit(rift._btn_dragon):return
	await _shot("pact.png")
	if not await _verify_world_input(rift, "rift"):return
	print("HUD_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
