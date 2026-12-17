extends "res://tools/bridge_route.gd"
## Close camera on the live rigs, including stagger, recovery and interruption.
func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _pose(unit: Dictionary, suffix: String, frames: int) -> bool:
	var a: TacticsSpriteAnimator = unit.animator
	var sp := a._sprite
	var mat := a._material
	var texture := sp.texture
	var entry := TacticsSpriteAnimator._sheet_entry(texture)
	var cell_sz := Vector2(float(entry["cell"][0]), float(entry["cell"][1])) if entry.has("cell") else Vector2(80.0, 80.0)
	var expected_y: float = a._base_y + 0.5 * TacticsSpriteAnimator.extra_top_pixels(texture) * sp.pixel_size * a._base_scale.y
	var name_end := "hero_%s_%s.png" % [unit.id,suffix]
	print("POSE ",texture.resource_path," ",sp.frame,"/",sp.hframes)
	if not _check(texture == mat.get_shader_parameter("sprite_tex") and texture.resource_path.ends_with(name_end), name_end): return false
	if not _check(texture.get_size() == Vector2(cell_sz.x * frames, cell_sz.y) and sp.hframes == frames and mat.get_shader_parameter("frame_count") == frames and sp.frame == mat.get_shader_parameter("current_frame"), "shader "+name_end): return false
	return _check(sp.scale == a._base_scale and is_equal_approx(sp.position.y, expected_y) and is_equal_approx(sp.pixel_size * float(TacticsSpriteAnimator.logical_height(texture)), a._height),"anchor "+name_end)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	GameState.trial_session = true
	for id in GameState.party: GameState.party[id].recruited = true
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
	_scene = await _arrive("act_wilderness_frontier")
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(40)
	for f in _hero._followers:
		var id: String = ["lyra","mia","baldo","luna"][f.slot]
		var tex: Texture2D = f.mat.get_shader_parameter("sprite_tex")
		if not _check(tex == f.sprite.texture and tex.resource_path.ends_with("hero_"+id+"_combat_idle.png") and f.sprite.hframes == 6, "explore "+id):return
	await _shot("journey.png")
	var tour := _scene.get_node("WildernessController")
	for milestone: String in ["rift_power_iron", "rift_power_scale", "rift_aligned"]:
		GameState.flags[milestone] = true
		tour._refresh_devices()
		await _wait_frames(20)
		await _shot(milestone+".png")
	for milestone: String in ["rift_power_iron", "rift_power_scale", "rift_aligned"]:
		GameState.flags.erase(milestone)
	GameState.wilderness_encounter_mode="dragon_boss"
	GameState.flags.rift_answer="lantern"
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
	_scene = await _arrive("act_wilderness_battle")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("WildernessBattleManager")
	if not await _advance_until(func():return m.state == 2, "deployment"):return
	await _wait_frames(34)
	await _shot("field.png")
	m._fold_tactics()
	m.state = m.BattleState.ANIMATING
	var party: Array[Dictionary] = []
	for unit in m._units:
		if unit.team != "player":
			if not unit.is_dragon: unit.node.hide()
			continue
		party.append(unit)
		var feet := RedIronMineBuilder.grid_to_world(Vector2i(2,5))
		feet.x += (party.size()-3)*.91
		unit.node.global_position = feet
		unit.animator.play_idle()
	var center := RedIronMineBuilder.grid_to_world(Vector2i(2,5)) + Vector3.UP*.56
	m._camera_rig.start_cinematic_override(center + Vector3(0,1.49,5.4),center)
	await _wait_frames(20)
	for unit in party:
		if not _pose(unit,"combat_idle",6):return
	await _shot("lineup.png")
	await _wait_frames(34)
	for unit in party:
		unit.animator.play_hurt(.4)
	await _wait_frames(4)
	for i in 5:
		if not _pose(party[i],"recoil" if i<4 else "hurt",[5,5,5,5,4][i]):return
		if i<3 and not _check(party[i].animator._sprite.frame in [1,2],"normalized recoil"):return
	await _shot("recoil.png")
	await _wait_frames(10)
	for unit in party:
		if not _pose(unit,"combat_idle",6):return
		unit.animator.play_hurt(.32)
		unit.animator.play_walk(Vector3.RIGHT)
	await _wait_frames(13)
	for unit in party:
		if not _pose(unit,"walk",6):return
		unit.animator.play_idle()
	for i in 5:
		var u := party[i]
		for member in party: member.node.visible = member.id == u.id
		var point: Vector3 = u.node.global_position + Vector3.UP*.56
		m._camera_rig.set_cinematic_pose(point + Vector3(0,.66,2.68),point)
		await _wait_frames(18)
		await _shot(u.id+"_idle.png")
		u.animator.play_hurt()
		await _wait_frames(3)
		await _shot(u.id+"_hurt.png")
		await _wait_frames(16)
		if not _pose(u,"combat_idle",6):return
	print("POSES_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
