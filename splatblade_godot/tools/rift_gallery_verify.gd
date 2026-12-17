extends "res://tools/mobile_walk_verify.gd"

## Use a copied, isolated game, Mobile/Metal, 30 fixed steps, 1560 or 1280 × 720.
const Map := preload("res://scripts/RiftBellGalleryBuilder.gd")
var gallery: RiftBellGalleryController
var north := true
var direct := false
var oath := false
var save_hash := ""
var saw_lead := false

func _process(dt: float) -> void:
	super._process(dt)
	if is_instance_valid(gallery) and gallery.is_inside_tree() and gallery._builder:
		if gallery.get_wind_mode()=="calm" and gallery._builder._wind_phase_mode=="warn":
			saw_lead = true
		if gallery._field.notice.visible and gallery._wind_banner.visible and gallery._wind_banner.get_global_rect().intersects(gallery._field.notice.get_global_rect()):
			_check(false,"wind and reward overlap")

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = 1.45
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	direct = OS.get_environment("RIFT_DIRECT")=="1"
	oath = OS.get_environment("RIFT_OATH")=="1" and not direct
	north = get_viewport().get_visible_rect().size.x>1500
	GameState.reset_new_game(false)
	GameState.low_flash = not north
	GameState.autosave_enabled = true
	GameState.flags.merge({"prologue_won":true,"baldo_met":true,"act1_boss_cleared":true,"act2_frostlake_cleared":true,"luna_met":true,"rift_skiff":"chime"},true)
	if direct or oath: GameState.flags.erase("rift_skiff")
	if oath:
		GameState.flags.mine_cleared = true
		GameState.grant_battle_rewards(280,380,true)
		GameState.grant_battle_rewards(420,600,true)
		if not _check(preload("res://scripts/SkillPaths.gd").select("lyra","chain",true),"storm specialization"):return
	GameState.party.baldo.recruited = true
	GameState.party.luna.recruited = true
	await area("act_wilderness_frontier")
	if not _check(GameState.save_game(),"manual before descent"):return
	save_hash = FileAccess.get_sha256(GameState.SAVE_PATH)
	print("RIFT_START direct=",direct," north=",north," quiet=",GameState.low_flash," party=",_hero._followers.size()+1," view=",get_viewport().get_visible_rect().size)
	await steer(0.,2.32)
	if not direct:
		await steer(6.51,2.32)
		if not await _descend():return
		if not await _first_route():return
		if not await _treasure():return
		if not await _return_west():return
		if north and not oath and not await _replay():return
	if not await _battle():return
	if not _check(not clipped and failures==0 and _failures==0,"walk and followers"):return
	if not _check(FileAccess.get_sha256(GameState.SAVE_PATH)==save_hash,"manual unchanged"):return
	print("RIFT_GALLERY_DONE checks=",checks," taps=",_taps," failures=",failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(0)

func _descend() -> bool:
	var field = _scene.get_node("WildernessController")
	if not _check(field._near_bell_gallery and field._field.prompt.visible,"ladder"):return false
	await _tap_control(field._field.prompt)
	_hero = null
	_scene = await _arrive("act_rift_bell_gallery")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	gallery = _scene.get_node("RiftBellGalleryController")
	await _wait_frames(24)
	return _check(_hero._followers.size()==4 and Map.is_walkable(_hero.global_position),"five on west deck")

func _first_route() -> bool:
	for pos: Vector3 in [gallery.POS_WEST_CP,gallery.POS_EAST_WINCH,Vector3(-.2,.3,-2.9),Vector3(11.4,.45,.6),Vector3(9.8,.65,-8.4),gallery.POS_SECRET_CHEST]:
		if not _check(not Map.is_walkable(pos) and Map.is_walkable(Map.safe_landing(pos)),"solid fixture "+str(pos)):return false
	if not _check(not Map.is_catwalk_linked() and not gallery._challenge and not Map.is_walkable(gallery.POS_SECRET_NOTE),"no early shortcut"):return false
	await _shot("west.png")
	await steer(-7.1,0.)
	await _shot("fork.png")
	if north:
		await steer(-7.1,-5.82)
		await steer(-1.76,-5.82)
		await _wait_frames(107)
		if not _check(not gallery._builder._rig.visible and Map.is_in_shelter(_hero.global_position),"belfry clear"):return false
		await _shot("north.png")
		await steer(5.13,-5.82)
		await steer(5.13,-2.39)
		await steer(7.15,-2.39)
		await steer(7.15,-.26)
	else:
		await _direct()
	if not _check(saw_lead or not north,"early visual warning"):return false
	if not _check(gallery._active_action.get("type")=="winch","at winch "+str(_hero.global_position)):return false
	await _shot("winch.png")
	await _tap_control(gallery._field.prompt)
	await _wait_frames(46)
	return _check(Map.is_catwalk_linked() and Map.is_walkable(gallery.POS_SECRET_NOTE) and not Map.is_walkable(gallery.POS_SECRET_CHEST) and not Map.is_walkable(Vector3(9.8,.65,-8.4)),"unlocked door and solid chamber props")

func _direct() -> void:
	for i in 310:
		if gallery._wind_timer<.15:break
		await _wait_frames(1)
	await steer(6.54,-.03)

func _treasure() -> bool:
	await steer(9.56,-.24)
	await steer(9.56,-5.97)
	await steer(8.81,-6.05)
	if not _check(gallery._active_action.get("type")=="secret_chest","chest"):return false
	var before := GameState.gold
	await _tap_control(gallery._field.prompt)
	await _wait_frames(16)
	if not _check(GameState.gold==before+200 and gallery._chest_node.get_node("Cover").rotation.x < -1.3,"opened chest"):return false
	await steer(9.8,-7.48)
	await _shot("chamber.png")
	var scales := GameState.get_item_count("dragon_scale")
	for i in 2:
		if not _check(gallery._active_action.get("type")=="secret_note","note"):return false
		await _tap_control(gallery._field.prompt)
		await _wait_frames(11)
		if not _check(gallery._note_overlay and GameState.get_item_count("dragon_scale")==scales+1,"no duplicate"):return false
		if i==0:await _shot("folio.png")
		await _tap_control(gallery._note_overlay.find_child("CloseBellNote",true,false))
		await _wait_frames(12)
	if not _check(not gallery._busy and GameState.flags.rift_bell_note_found,"journal"):return false
	await steer(9.8,2.04)
	return true

func _return_west() -> bool:
	await steer(7.28,2.14)
	await steer(7.28,3.48)
	await steer(.5,3.48)
	await _shot("south.png")
	await steer(-7.15,3.48)
	await steer(-7.15,.61)
	await steer(-11.55,.61)
	if not _check(gallery._active_action.get("type")=="exit_rift","west ladder"):return false
	await _tap_control(gallery._field.prompt)
	_hero = null
	_scene = await _arrive("act_wilderness_frontier")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(27)
	return _check(_hero.global_position.distance_to(WildernessController.BELL_GALLERY_ENTRY)<.2,"back to ladder")

func _replay() -> bool:
	if not await _descend():return false
	if not _check(gallery._challenge and gallery._chest_node.get_node("Cover").rotation.x < -1.3,"return trial"):return false
	var scales := GameState.get_item_count("dragon_scale")
	await steer(-6.72,0.)
	await steer(-.23,0.)
	await steer(-.23,-1.98)
	await _wait_frames(9)
	if not _check(not gallery._crossing and gallery._challenge,"shelter cancels attempt"):return false
	await _tap_control(gallery._field.prompt)
	await _wait_frames(9)
	await _shot("shelter.png")
	if not _check(GameState.get_item_count("dragon_scale")==scales+1,"shelter ore only"):return false
	await steer(-.23,.0)
	await _shot("wind.png")
	await steer(-6.82,.0)
	# Observe the next warning in the open with enough time to see both phases.
	for i in 310:
		if gallery._wind_timer>=4.86 and gallery._wind_timer<5.2:break
		await _wait_frames(1)
	if not _check(gallery._builder._wind_phase_mode=="warn" and gallery._last_wind_mode=="calm","bell before clock"):return false
	await _shot("lead.png")
	await _wait_frames(28)
	if not _check(gallery._last_wind_mode=="warn" and gallery._wind_lbl.text.contains("逆风将至"),"clock follows bell"):return false
	await _shot("warn.png")
	await _direct()
	await _shot("trial.png")
	if not _check(GameState.get_item_count("dragon_scale")==scales+2 and not gallery._challenge and GameState.has_harvested_rift_node(gallery.CROSSING_ID),"challenge success"):return false
	var slot = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(gallery.CROSSING_ID in slot.depths_state.rift_harvested_nodes and slot.depths_state.rift_secret_note_found,"saved rewards"):return false
	await steer(-6.75,.0)
	await _direct()
	if not _check(GameState.get_item_count("dragon_scale")==scales+2,"second crossing no bonus"):return false
	await steer(6.41,2.08)
	return await _return_west()

func _battle() -> bool:
	if not direct: await steer(0.,2.28)
	await steer(0.,-5.28)
	var field = _scene.get_node("WildernessController")
	if not _check(field._near_dragon,"altar"):return false
	await _tap_control(field._field.prompt)
	await _wait_frames(28)
	var card = field._ui_layer.get_node_or_null("AltarAnswer")
	if not _check(card!=null,"vow"):return false
	await _tap_control(card._choices[1 if direct else 0])
	_hero = null
	_scene = await _arrive("act_wilderness_battle")
	if not _scene:return false
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("WildernessBattleManager")
	for i in 240:
		if m.state==2:break
		if _story._phase in [1,2,3]:await _tap_screen(Vector2(644,589))
		await _wait_frames(5)
	await _wait_frames(40)
	await _shot("hint.png")
	if direct:
		if not _check(m.state==2 and m._dock.folio=="" and m._trial.knocks==0,"direct run without bonus or hint"):return false
	else:
		var start := 1 if oath else 2
		if not _check(m.state==2 and m._dock.folio.contains("去金星格") and m._dock.folio.contains("还差%d响"%(3-start)) and m._trial.knocks==start,"first move clue"):return false
	var station: Vector2i = m._trial.chimes[0]
	if not _check(station in m._reachable_cells,"station reachable"):return false
	var screen := get_viewport().get_camera_3d().unproject_position(RedIronMineBuilder.grid_to_world(station)+Vector3.UP*.14)
	await _tap_screen(screen)
	await _wait_frames(45)
	await _shot("ready.png")
	if not _check(m._dock.can_chime and (m._dock.folio=="" if direct else m._dock.folio.contains("点鸣星")),"chime action "+str(screen)):return false
	if north and not direct:
		await _tap_control(m._btn_move)
		await _wait_frames(12)
		if not _check(m._dock.folio.contains("去金星格") and not m._dock.can_chime,"undo restores clue"):return false
		await _tap_screen(get_viewport().get_camera_3d().unproject_position(RedIronMineBuilder.grid_to_world(station)+Vector3.UP*.14))
		await _wait_frames(45)
		if not _check(m._dock.can_chime,"reselect station"):return false
	await _tap_control(m._btn_wait)
	if direct:
		if not _check(not m._trial.broken and m._trial.knocks==1 and m._trial.chimes.is_empty() and not m._trial.cells.is_empty(),"one chime keeps danger"):return false
	elif oath:
		if not _check(not m._trial.broken and m._trial.knocks==2 and m._trial.chimes.is_empty() and not m._trial.cells.is_empty(),"no skiff bonus"):return false
	elif not _check(m._trial.broken and m._trial.knocks==3 and m._trial.cells.is_empty() and m._trial.links.is_empty(),"interrupt clears forecast"):return false
	var fx = m.get_node_or_null("BellResponse")
	if not _check(fx and fx._surfaces.size()==(2 if direct or oath else 3) and fx._surfaces[0].get_shader_parameter("quiet")==GameState.low_flash,"response layers"):return false
	for i in 26:
		await _shot("fx_%02d.png"%i)
		await _wait_frames(1)
	await _wait_frames(16)
	print("RIFT_BREAK first bell station=",station," knocks=",m._trial.knocks," next=",m._active_unit.id)
	if not _check(m._dock.folio=="" and not is_instance_valid(fx) and m._active_unit.id=="lyra","response cleaned up"):return false
	if oath:return await _play_oath(m)
	return true

func _land(m,cell: Vector2i) -> bool:
	if not _check(cell in m._reachable_cells,"destination "+str(cell)):return false
	var cam := get_viewport().get_camera_3d()
	var point := cam.unproject_position(RedIronMineBuilder.grid_to_world(cell)+Vector3.UP*.1)
	await _tap_screen(point)
	for i in 80:
		if m.state==1: break
		await _wait_frames(1)
	if m.state!=1 or m._active_unit.cell!=cell:
		await _shot("landing_fail.png")
	return _check(m.state==1 and m._active_unit.cell==cell,"step "+str(cell)+" got "+str(m._active_unit.cell)+" screen "+str(point))

func _aim_at(foe: Dictionary) -> Vector2:
	return get_viewport().get_camera_3d().unproject_position(foe.node.global_position+Vector3.UP*(1.4 if foe.is_dragon else .73))

func _play_oath(m) -> bool:
	var lyra: Dictionary = m._active_unit
	if not _check(lyra.spell=="storm" and m._trial.links.size()==2,"storm and two links"):return false
	await _settle_camera()
	if not await _land(m,Vector2i(7,1)):return false
	await _settle_camera()
	var foe: Dictionary = m._get_unit_at(Vector2i(3,1))
	var beam = m._trial.links[foe.id]
	var hp := int(foe.hp)
	var sp := int(lyra.sp)
	await _tap_control(m._btn_skill)
	await _wait_frames(7)
	var point := _aim_at(foe)
	finger(point,true,0)
	await _wait_frames(7)
	print("RIFT_FORECAST ",m._dock.forecast," count=",m._spell_view.links.size())
	await _shot("storm_aim.png")
	if not _check(m._dock.forecast.contains("三响破息") and m._dock.forecast.contains("断线") and m._trial.knocks==2 and foe.hp==hp,"hold predicts break"):return false
	finger(point,false,0)
	var severed := false
	for i in 105:
		if not severed and foe.hp<hp:
			severed = true
			await _wait_frames(4)
			if not _check(is_instance_valid(beam) and beam.mesh.material.get_shader_parameter("cut")>0.,"link fading"):return false
			var dragon: AstralDragon3D = m._get_dragon_unit().dragon_3d
			var wound := float(dragon._scales.get_shader_parameter("wound"))
			print("RIFT_FLINCH quiet=",GameState.low_flash," wound=",wound," recoil=",dragon._flinch)
			if not _check(foe.hp==hp-31 and m._get_dragon_unit().hp==314,"storm damage and echo"):return false
			if not _check(is_equal_approx(wound,dragon._flinch*dragon._flinch*(.18 if GameState.low_flash else 1.)) and wound>0.,"dragon hit tint"):return false
			await _shot("storm_cut.png")
			await _wait_frames(5)
			await _shot("storm_ring.png")
		if m.state==2:break
		await _wait_frames(1)
	if not _check(severed and lyra.sp==sp-2 and m._trial.broken and m._trial.knocks==3 and m._trial.links.is_empty() and m._active_unit.id=="mia","attack broke links"):return false
	await _wait_frames(25)
	if not _check(not is_instance_valid(beam) and not m.has_node("BellResponse"),"split and burst removed"):return false
	print("RIFT_SEVER hp=",hp,"->",foe.hp," sp=",sp,"->",lyra.sp," knocks=",m._trial.knocks)
	return await _finish_oath(m)

func _finish_oath(m) -> bool:
	var phase_two := false
	var victory := false
	var dialogue := false
	var turns := 2
	var before := GameState.gold
	var scales := GameState.get_item_count("dragon_scale")
	for i in 1650:
		if not is_instance_valid(m):break
		if m.state==7: return _check(false,"lost battle")
		if not victory and m.state==6:
			victory = true
			await _wait_frames(38)
			await _shot("victory.png")
			continue
		if _story._phase in [1,2,3]:
			if _story._phase==2 and not dialogue:
				await _wait_frames(20)
				await _shot("ending.png")
				dialogue = true
			await _tap_screen(Vector2(651,598))
			await _wait_frames(6)
			continue
		if m.state!=2:
			await _wait_frames(4)
			continue
		await _settle_camera()
		if m._trial.phase==2 and not phase_two:
			if not _check(m._trial.strike==39 and m._trial.cells.size()>=14,"cross danger"):return false
			phase_two = true
			await _shot("phase_two.png")
		if not await _play_attack_turn(m):return false
		turns+=1
		if turns>45:break
	if not _check(victory and dialogue and phase_two,"oath and phase change"):return false
	_scene = await _arrive("act_wilderness_frontier")
	if not _scene:return false
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(25)
	if not _check(GameState.flags.rift_ending_seen and GameState.flags.dragon_pact_unlocked and GameState.flags.wild_dragon_defeated,"victory flags"):return false
	if not _check(GameState.gold==before+800 and GameState.get_item_count("dragon_scale")==scales+3,"reward once"):return false
	await _shot("return.png")
	var spot := _hero.global_position
	if not _check(GameState.load_game() and GameState.flags.rift_ending_seen and GameState.flags.rift_bell_note_found and GameState.flags.dragon_pact_unlocked and GameState.party.lyra.specialization=="storm","reload victory flags"):return false
	print("RIFT_OATH turns=",turns," position=",spot," pact=",GameState.flags.dragon_pact_unlocked," saved=",GameState.saved_hero_pos)
	return _check(spot.distance_to(GameState.saved_hero_pos)<.35,"altar position restored")

func _play_attack_turn(m) -> bool:
	var actor: Dictionary = m._active_unit
	var boss: Dictionary = m._get_dragon_unit()
	var skill: bool = actor.sp>=2 and not actor.is_heal
	var reach: int = actor.skill_range if skill else actor.atk_range
	var dest: Vector2i = actor.cell
	var aim := boss
	var best := -10000
	var steps: Array = m._reachable_cells.duplicate()
	steps.append(actor.cell)
	for p: Vector2i in steps:
		for u: Dictionary in m._units:
			if not u.alive or u.team!="enemy":continue
			var d := _distance(p,u.cell)
			var value := (170 if d<=reach else 0)-d*7-_distance(p,boss.cell)*3
			if u.is_dragon:value+=55
			if p in m._trial.cells:value-=37
			if value>best:
				best = value
				dest = p
				aim = u
	print("RIFT_ACTION ",m._round_num," ",actor.id," -> ",dest," target=",aim.id," hp=",boss.hp)
	if dest!=actor.cell and not await _land(m,dest):return false
	if _distance(actor.cell,aim.cell)>reach:
		await _tap_control(m._btn_wait)
	else:
		await _tap_control(m._btn_skill if skill else m._btn_attack)
		await _wait_frames(5)
		if not _check(m.state==3 and aim.cell in m._targetable_cells,"legal attack"):return false
		await _tap_screen(_aim_at(aim))
		if not _check(m.state!=3,"touch attack "+str(aim.id)):return false
	return true
