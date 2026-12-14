extends Node
## Run in a separately named sandbox only. No developer damage commands.
const Grid := preload("res://scripts/RedIronMineBuilder.gd")
const Battle := preload("res://scripts/WildernessBattleManager.gd")
var passed:=0
var failed:=0
var m
var field
var small:=false
var seen_links:=0
var head:=DisplayServer.get_name()=="headless"

func frames(count:int) -> void:
	for i in count: await get_tree().process_frame

func check(ok:bool,msg:String) -> void:
	if not ok:
		failed+=1
		push_error("FAIL "+msg)
	else:
		passed+=1

func capture(label:String) -> void:
	if head or OS.get_environment("RIFT_SHOTS").is_empty(): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("RIFT_SHOTS").path_join(label+".png"))

func arrived(path:String) -> bool:
	for i in 1500:
		var root:=get_tree().current_scene
		if root and root.scene_file_path.ends_with(path+".tscn") and not SceneTransition._root.visible:
			await frames(6)
			return true
		await frames(1)
	push_error("FAIL timeout waiting for "+path)
	get_tree().quit(1)
	return false

func dist(a:Vector2i,b:Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)

func attack() -> void:
	var actor:Dictionary=m._active_unit
	var boss:Dictionary=m._get_dragon_unit()
	var skill:bool=actor.sp>=2 and not actor.is_heal
	var reach:int=actor.skill_range if skill else actor.atk_range
	var choice:Vector2i=actor.cell
	var aim:=boss
	var score:=-10000
	var steps:Array=m._reachable_cells.duplicate()
	steps.append(actor.cell)
	for p:Vector2i in steps:
		for u:Dictionary in m._units:
			if not u.alive or u.team!="enemy": continue
			var d:=dist(p,u.cell)
			var value:= (170 if d<=reach else 0) - d*7 - dist(p,boss.cell)*3
			if u.is_dragon: value+=55
			if small and u.id.begins_with("drake"): value+=104-int(u.hp/2)
			if p in m._trial.cells: value-=37
			if value>score:
				score=value
				aim=u
				choice=p
	if choice!=actor.cell:
		var prev: Vector2i=actor.cell
		for next: Vector2i in m._path_to(actor,choice):
			check(dist(prev,next)==1 and m._get_unit_at(next).is_empty(),"clear step")
			prev=next
		await m._on_cell_clicked(choice)
		check(actor.cell==choice,"landing")
	if dist(actor.cell,aim.cell)>reach:
		m._on_cmd_wait()
		return
	var hp:int=aim.hp
	if skill: m._on_cmd_skill()
	else: m._on_cmd_attack()
	check(aim.cell in m._targetable_cells,"legal attack")
	var camera:=get_viewport().get_camera_3d()
	var point:=camera.unproject_position(aim.node.global_position+Vector3.UP*(1.7 if aim.is_dragon else .71))
	check(m._body_at(camera,point)==aim.cell,"pick body "+aim.id)
	m._update_forecast_card(aim.cell)
	var power: int=actor.skill_pow if skill else actor.atk_dmg
	var expected:int=maxi(0,hp-m._compute_damage(actor,power,aim))
	var linked: bool=m._trial.links.has(aim.id)
	var old_knocks: int=m._trial.knocks
	check(m._dock.forecast.contains("→ "+str(expected)),"preview")
	m._pick_cell(point)
	await frames(31)
	check(aim.hp==expected and hp>expected,"damage "+aim.id)
	if linked:
		check(not m._trial.links.has(aim.id) and m._trial.knocks==old_knocks+1,"sever adds one knock")
		seen_links+=1

func run_battle(answer: String,retry: bool) -> void:
	m=get_tree().current_scene.get_node("WildernessBattleManager")
	var story=get_tree().current_scene.get_node("StoryDialogueManager")
	if story._phase!=0: story._finish_all()
	await frames(65)
	check(m._trial.voice==answer,"choice")
	check(m._trial.knocks==(1 if answer=="lantern" else 0),"starting knocks")
	check(m._compute_damage(m._units[0],20)==(24 if answer=="flare" else 20),"trait")
	check(m._units.size()==(6 if small else 8),"party size")
	check(m._trial.links.size()==(2 if small else 0),"seal and links")
	check(m._trial.absorb(100)==(60 if small else 100),"absorption")
	if small: await capture("links")
	if retry:
		for i in 600:
			if m.state==Battle.BattleState.DEFEAT: break
			if m.state==Battle.BattleState.PLAYER_MOVE: m._on_cmd_wait()
			await frames(6)
		check(m.state==Battle.BattleState.DEFEAT,"loss")
		if m.state!=Battle.BattleState.DEFEAT:
			get_tree().quit(2)
			return
		await frames(6)
		await capture("retry")
		var buttons=m._ui_layer.get_node("Retry").find_children("*","Button",true,false)
		check(buttons.size()==2,"retry controls")
		var prev=m
		buttons[0].pressed.emit()
		await frames(5)
		await arrived("act_wilderness_battle")
		m=get_tree().current_scene.get_node("WildernessBattleManager")
		story=get_tree().current_scene.get_node("StoryDialogueManager")
		await frames(56)
		check(not is_instance_valid(prev) and m._round_num==1 and m._trial.voice==answer,"restart")
	var bgm=get_node("/root/BgmManager")
	check(bgm._current_track=="dragon_boss","boss music")
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_LEFT
	key.pressed=true
	m._unhandled_input(key)
	check(m._keyboard_cell==m._active_unit.cell+Vector2i.LEFT,"keyboard cursor")
	var start:Vector2i=m._active_unit.cell
	await m._on_cell_clicked(m._reachable_cells[0])
	m._on_cmd_move()
	check(m._active_unit.cell==start and not m._has_moved,"movement undo")
	var rounds:=0
	var actions:=0
	for i in 900:
		if m.state==Battle.BattleState.VICTORY or m.state==Battle.BattleState.DEFEAT: break
		if m.state==Battle.BattleState.PLAYER_MOVE:
			rounds=m._round_num
			actions+=1
			await attack()
		else:
			await frames(4)
	print("TRIAL ",answer," small=",small," rounds=",rounds," actions=",actions," hp=",m._get_dragon_unit().hp," state=",m.state)
	check(m.state==Battle.BattleState.VICTORY,"win")
	if m.state!=Battle.BattleState.VICTORY:
		get_tree().quit(3)
		return
	check(GameState.dragon_pact_level==1 and GameState.flags.wild_dragon_defeated,"unlock")
	await frames(92)
	check(story._phase!=0,"ending")
	var phrase:String=story._story_data.epilogue_chronicle[0].chapter_tag
	check(phrase.contains("守灯" if answer=="lantern" else "举火"),"matched ending")
	await capture("ending-"+answer)
	story._finish_all()
	await arrived("act_wilderness_frontier")
	check(GameState.flags.rift_ending_seen,"complete")
	check(bgm._current_track=="wilderness" and bgm._current_ambience=="rift_wind","exploration audio")

func _floor_state(west: bool,east: bool,aligned: bool) -> void:
	var zone = field.get_node("../WildernessEnvironment")
	check(zone._stonework.size() == 3, "causeway and both islands")
	for mat in zone._stonework:
		check(mat.get_shader_parameter("west")==west and mat.get_shader_parameter("east")==east and mat.get_shader_parameter("aligned")==aligned,"conduits match progress")

func echo_route() -> void:
	_floor_state(false,false,false)
	for v in field._veins:
		var p:Vector3=v.node.global_position
		check(not WildernessFrontierBuilder.is_walkable(p),"solid pedestal")
		var approach:=WildernessFrontierBuilder.safe_landing(p)
		check(WildernessFrontierBuilder.is_walkable(approach),"old landing")
		field._hero.travel_to_landmark(approach)
		await frames(36)
		field._interact()
		check(v.collected and v.node._current.visible and not v.node._cache.visible,"activated "+str(v.id))
		await frames(18)
		await capture(v.id)
		_floor_state(true,v.id=="vein_scale",false)
	check(not GameState.flags.get("rift_aligned",false),"no auto-alignment")
	field._hero.travel_to_landmark(Vector3(0,0,2.43))
	await frames(55)
	field._interact()
	await frames(4)
	var panel=field._ui_layer.get_node("ThreeEchoes")
	panel.keys[1].pressed.emit()
	check(panel.mistake and panel.progress==0,"hint after mistake")
	panel.close(false)
	await frames(5)
	check(field._hero.input_enabled and not GameState.flags.get("rift_aligned",false),"cancel")
	field._interact()
	await frames(5)
	panel=field._ui_layer.get_node("ThreeEchoes")
	var prior:=GameState.get_item_count("dragon_scale")
	panel.keys[0].pressed.emit()
	await capture("echo")
	for code in [KEY_2,KEY_1]:
		var key:=InputEventKey.new()
		key.physical_keycode=code
		key.pressed=true
		panel._input(key)
	await frames(38)
	check(field._hub._current.visible and field._hero.input_enabled and GameState.get_item_count("dragon_scale")==prior+2,"align reward")
	_floor_state(true,true,true)
	await capture("aligned")

func revisit(answer:String) -> void:
	field=get_tree().current_scene.get_node("WildernessController")
	var v: Dictionary=field._veins[0 if answer=="flare" else 1]
	check(GameState.rift_beacon_target()==v.id and v.node._current.visible,"beacon location")
	field._hero.travel_to_landmark(v.node.global_position+Vector3.BACK*1.93)
	await frames(52)
	field._interact()
	await frames(34)
	check(field._story_mgr._phase!=0 and v.node._beacon.visible,"beacon scene")
	await capture("beacon-"+answer)
	field._story_mgr._finish_all()
	await frames(16)
	check(GameState.flags.get("rift_beacon","")==answer and GameState.rift_beacon_target()=="","unique beacon reward")

func check_pact(answer:String) -> void:
	GameState.wilderness_encounter_mode="mob"
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
	await arrived("act_wilderness_battle")
	await frames(62)
	m=get_tree().current_scene.get_node("WildernessBattleManager")
	var caster:Dictionary=m._active_unit
	var golem:Dictionary=m._units.back()
	# A wounded target allows exact measurement of the heal, including over-heal caps.
	caster.hp=8
	var hp:int=golem.hp
	await m._on_cmd_dragon_pact()
	check(caster.hp==(48 if answer=="lantern" else 33),"pact healing "+answer)
	check(golem.hp==hp-(58 if answer=="flare" else 46),"pact damage "+answer)
	check(m._pact_spent and not m._btn_dragon.visible,"single invocation")
	print("PACT ",answer," healing=",caster.hp-8," damage=",hp-golem.hp)
	await frames(20)

func _ready() -> void:
	await frames(3)
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		push_error("An isolated audit project is required.")
		get_tree().quit(4)
		return
	# Keep the test driver in the root while gameplay changes the current scene.
	get_tree().current_scene=null
	GameState.autosave_enabled=false
	GameState.reset_new_game(false)
	GameState.gold=536
	check(GameState.save_game(),"campaign write")
	var previous:=FileAccess.get_sha256(GameState.SAVE_PATH)
	for answer:String in ["lantern","flare"]:
		if FileAccess.file_exists(GameState.TRIAL_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.TRIAL_PATH))
		GameState.enter_trial_session()
		get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
		await arrived("act_wilderness_frontier")
		field=get_tree().current_scene.get_node("WildernessController")
		check(field._dragon_3d._parts.size()==19,"19 Valhara joints")
		for part in ["FrillL","FrillR","BarbelL","BarbelR"]:
			check(field._dragon_3d._parts.has(part),"mobile facial joint "+part)
		await echo_route()
		check(GameState.flags.get("rift_aligned",false),"two islands")
		var landmark:=Vector3(0,.525,-5.6)
		field._hero.travel_to_landmark(landmark)
		await frames(12)
		field._interact()
		await frames(28)
		field._ui_layer.get_node("AltarAnswer")._choices[0 if answer=="lantern" else 1].pressed.emit()
		await arrived("act_wilderness_battle")
		await run_battle(answer,answer=="lantern")
		var hero=get_tree().current_scene.get_node("Party/HeroAsh")
		check(hero.global_position.distance_to(landmark)<1.,"return point")
		await revisit(answer)
		check(GameState.save_game(),"trial save")
		GameState.reset_new_game(false)
		GameState.enter_trial_session()
		check(GameState.flags.get("rift_answer","")==answer and GameState.dragon_pact_level==1,"reload")
		check(FileAccess.get_sha256(GameState.SAVE_PATH)==previous,"separate save slots")
		check(not GameState.flags.get("rift_vein_iron",true),"ore renewed")
		check(GameState.flags.get("rift_beacon","")==answer and GameState.rift_powered(true),"branch saved")
		await check_pact(answer)
	small=true
	for answer:String in ["lantern","flare"]:
		GameState.reset_new_game(false)
		GameState.trial_session=true
		GameState.flags["rift_answer"]=answer
		GameState.wilderness_encounter_mode="dragon_boss"
		get_tree().change_scene_to_file("res://scenes/world/act_wilderness_battle.tscn")
		await arrived("act_wilderness_battle")
		await run_battle(answer,false)
		check(seen_links>0,"links exercised")
		seen_links=0
	get_tree().current_scene.queue_free()
	await frames(8)
	BgmManager.release_audio()
	for i in 40:
		OS.delay_msec(16)
		await frames(1)
	print("RIFT_RUN_DONE passed=",passed," failed=",failed)
	get_tree().quit(1 if failed else 0)
