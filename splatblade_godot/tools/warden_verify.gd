extends "res://tools/bridge_route.gd"
const Arena:=preload("res://scripts/FrostlakeBattleBuilder.gd")

func _process(delta:float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)

func _place(u:Dictionary,c:Vector2i) -> void:
	u.cell=c
	u.node.global_position=Arena.grid_to_world(c)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene=null
	GameState.reset_new_game(false)
	GameState.autosave_enabled=false
	GameState.flags.act1_boss_cleared=true
	GameState.flags.frost_arrived=true
	GameState.flags.luna_met=true
	GameState.flags.causeway_lit=true
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
	_scene=await _arrive("act2_frostlake_battle")
	_story=_scene.get_node("StoryDialogueManager")
	var m=_scene.get_node("FrostlakeTacticsManager")
	var rig=m._keeper
	var w=m._warden
	var luna=m._units[0]
	var ash=m._units[1]
	var baldo=m._units[2]
	if not await _advance_until(func():return _story._phase==2 and _story._index==2,"watch"):return
	await _wait_frames(52)
	var verts:=0
	for part in rig.joints.values():
		var arrays=part.mesh.surface_get_arrays(0)
		verts+=arrays[Mesh.ARRAY_INDEX].size()
	print("KEEPER ",rig.joints.keys()," triangles=",verts/3)
	if not _check(rig.is_visible_in_tree() and rig.joints.size()==17 and verts/3==7890 and not w.node.get_node("Sprite3D").visible,"model"):return
	if not _check(rig.joints[&"HandR"].get_parent()==rig.joints[&"GauntletR"] and rig.joints[&"Visor"].get_parent()==rig.joints[&"Cuirass"],"hierarchy"):return
	var foot:Vector3=rig.joints[&"FootR"].global_position
	var palm:Vector3=rig.joints[&"HandL"].global_position
	await _shot("keeper.png")
	if not await _advance_until(func():return m.state==2,"deployment"):return
	await _wait_frames(39)
	await _shot("frost.png")
	m.state=m.BattleState.ENEMY_TURN
	m._clear_tile_highlights()
	m._set_commands_enabled(false)
	m._active_indicator.hide()
	m._active_unit=w
	m._turn_idx=0
	m._run_enemy_ai()
	await _wait_frames(24)
	if not _check(m._cast_seen and not m._hud_root.visible,"first wave focus"):return
	await _shot("crown.png")
	await _wait_frames(10)
	if not _check(rig.joints[&"HandL"].global_position.distance_to(palm)>.15 and rig._cast>0.,"cast"):return
	if not _check(rig.joints[&"FootR"].global_position.distance_to(foot)<.015,"cast planted"):return
	await _shot("slam.png")
	await _wait_frames(24)
	await _shot("surge.png")
	await _wait_frames(35)
	if not await _advance_until(func():return m.state==2,"recovered"):return
	if not _check(m._tide.number==2 and rig._cast==.0 and not rig._broken and m._hud_root.visible,"recover"):return
	_place(luna,Vector2i(5,2))
	_place(ash,Vector2i(2,3))
	_place(baldo,Vector2i(3,3))
	m._turn_idx=0
	m._start_next_turn()
	await _wait_frames(32)
	if not _check(m._tide.cells.size()==6 and rig._raising,"column"):return
	await _key(KEY_3)
	for i in 3:await _key(KEY_LEFT)
	await _wait_frames(9)
	if not _check("打断" in m._forecast_dmg_lbl.text,"shatter forecast"):return
	await _shot("plan.png")
	var hp:int=w.hp
	var expected := hp - roundi(luna.skill_pow*1.35) - 10
	if not _check("暴击" in m._forecast_dmg_lbl.text and int(m._forecast_hp_bar.value)==expected,"critical shatter forecast"):return
	await _tap_screen(get_viewport().get_camera_3d().unproject_position(w.node.global_position+Vector3.UP*1.02))
	if not await _advance_until(func():return m._tide.broken,"interrupt by touch"):return
	await _wait_frames(4)
	await _shot("shatter.png")
	if not await _advance_until(func():return m._active_unit.id=="ash" and m.state==2,"followup"):return
	await _wait_frames(23)
	if not _check(w.hp==expected and rig._broken and rig._bow>.99 and m._frost.faults.has(w.cell),"fractured"):return
	if not _check(rig.joints[&"FootR"].global_position.distance_to(foot)<.015,"stagger planted"):return
	await _shot("stagger.png")
	var save_bars=m._hide_overhead_bars()
	m._hud_root.hide()
	m._active_indicator.hide()
	m._camera_rig.focus_dialogue(w.node.global_position+Vector3.UP*.73,33.,27.,5.07,33.)
	await _wait_frames(40)
	await _shot("fault.png")
	m._camera_rig.clear_action_focus()
	m._hud_root.show()
	for bar in save_bars:bar.show()
	await _wait_frames(31)
	await _key(KEY_2)
	await _key(KEY_UP)
	await _wait_frames(10)
	var prediction:int=w.hp-ash.atk_dmg-8
	if not _check("冰裂追击" in m._forecast_dmg_lbl.text and int(m._forecast_hp_bar.value)==prediction,"basic forecast"):return
	await _shot("link.png")
	await _key(KEY_ENTER)
	if not await _advance_until(func():return m._chain_hits==1,"chain"):return
	await _wait_frames(4)
	await _shot("impact.png")
	if not await _advance_until(func():return m.state==2 and m._active_unit.id=="baldo","resolve"):return
	if not _check(w.hp==prediction and m._frost.faults.is_empty(),"preview equals hit"):return
	m._apply_damage_and_knockback(ash,w,Vector3.FORWARD,1,false,false,false)
	if not _check(w.hp==prediction-1 and m._chain_hits==1,"no double claim"):return
	m._frost.fracture(w.cell)
	m._frost.fracture(w.cell)
	if not _check(m._frost.faults.size()==1 and not m._chain_ready(w,ash,false) and not m._chain_ready(ash,w,true),"no stack and no special or enemy trigger"):return
	var prior:Vector2i=w.cell
	_place(ash,Vector2i(2,1))
	m._apply_damage_and_knockback(ash,w,Vector3.BACK,1,true,true,false)
	await _wait_frames(19)
	if not _check(w.cell!=prior and m._frost.faults.has(prior) and not m._chain_ready(ash,w,false) and rig.global_position.distance_to(Arena.grid_to_world(w.cell))<.01,"fault stays, model follows slide"):return
	_place(m._units[5],prior)
	if not _check(m._chain_ready(ash,m._units[5],false),"new occupant"):return
	m._prime_tide()
	await _wait_frames(25)
	if not _check(not rig._broken and rig._bow<.01,"stands up"):return
	m._apply_damage_and_knockback(ash,w,Vector3.LEFT,w.hp,false,false,false)
	await _wait_frames(8)
	await _shot("dissolve.png")
	await _wait_frames(19)
	if not _check(m._tide.cells.is_empty() and not w.alive and not w.node.visible and not rig.is_processing() and not m._tide_panel.visible,"defeat"):return
	print("WARDEN_DONE checks=",checks," failures=",_failures)
	_scene.queue_free()
	await _wait_frames(5)
	BgmManager.release_audio()
	for i in 40:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
