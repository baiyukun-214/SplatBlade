extends "res://tools/spell_paths_verify.gd"
## Mobile-only regression. Seed discovery flags and a tight formation, then
## use screen input for menu selection, movement, targeting and release.
const GROUPS := [["gale","chain","rescue","breach","snipe"],["ember","brand","ward","rally","bind"]]
const HEROES := ["ash","lyra","mia","baldo","luna"]

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile"))
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	MobileTouchOverlay._perimeter.safe_area(85,65,54)
	GameState.reset_new_game(false)
	GameState.low_flash = get_viewport().get_visible_rect().size.x<1500
	print("FORMS_DISPLAY ",get_viewport().get_visible_rect().size," quiet=",GameState.low_flash)
	GameState.flags.merge({"prologue_won":true,"town_arrived":true,"baldo_met":true},true)
	GameState.pending_prologue_intro = false
	if not _check(not Jobs.select("ash","gale",true),"locked before rescue"):return
	GameState.party.ash.sword_path = "gale"
	GameState.party.ash.specialization = "orbit"
	if not _check(Jobs.active_form("ash")=="" and Jobs.current("ash")=="gale","locked save"):return
	GameState.flags.merge({"mine_cleared":true,"act1_boss_cleared":true,"frost_arrived":true,"luna_met":true},true)
	GameState.party.ash.specialization = "storm"
	if not _check(Jobs.active_form("ash")=="" and not Jobs.select("ash","star",true),"wrong branch"):return
	if not _check(not Jobs.select("luna","bind",true),"unrecruited"):return
	GameState.party.baldo.recruited = true
	GameState.party.luna.recruited = true
	GameState.ensure_depths_state().merge({"roster_read":true,"fitter_safe":true,"bridge_lowered":true,
		"patrol_mastery":true,"pump_drained":true,"vent_ladder_dropped":true,"tool_chest_opened":true,
		"frost_lantern_lit":true,"frost_sluice_lowered":true},true)
	if not _geometry_checks():return
	for group in 2:
		if not await _select_group(group):return
		if not await _mine_forms(group):return
		if not await _ice_form(group):return
	print("FORMS_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(6)
	BgmManager.release_audio()
	for i in 36:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)

func _geometry_checks() -> bool:
	var actor := {"spell":"pierce","spell_amount":18,"skill_range":5,"is_heal":false,"team":"player","cell":Vector2i.ZERO}
	var units := []
	for c: Vector2i in [Vector2i(2,0),Vector2i(1,0),Vector2i(3,1),Vector2i(5,0),Vector2i(6,0),Vector2i(3,0)]:
		units.append({"cell":c,"id":str(c),"alive":true,"team":"enemy","hp":40})
	units[3].locked_min_hp = 35
	var plan := Magic.plan(actor,units[0],units)
	if not _check(plan.size()==3 and plan[1].unit.cell==Vector2i(3,0) and plan[1].amount==18 and plan[2].amount==5,"pierce near to far and HP floor"):return false
	if not _check(Magic.plan(actor,units[0],units,null,6).size()==4,"high ground extra cell"):return false
	units[5].is_boss = true
	actor.spell = "rime"
	if not _check(Magic.plan(actor,units[0],units).size()==2,"skip immune neighbors"):return false
	actor.spell = "storm"
	var chain := Magic.plan(actor,units[0],[units[0],units[3],units[4]])
	return _check(chain.size()==3 and chain[1].unit.id==units[3].id,"jump across three cells")

func _select_group(group: int) -> bool:
	GameState.autosave_enabled = true
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
	_scene = await _arrive("act1_red_iron_town")
	await _wait_frames(36)
	pm.open_tab("skills")
	await _wait_frames(15)
	await _tap_control(_element("FormToggle"))
	await _wait_frames(8)
	var gold := GameState.gold
	for i in HEROES.size():
		var hero: String = HEROES[i]
		var id: String = GROUPS[group][i]
		await _tap_control(_element("Hero_"+hero))
		await _wait_frames(6)
		if not _check(_element("Form_"+id)!=null,"form tab "+hero) or not _layout_ok():return false
		await _tap_control(_element("Form_"+id))
		await _wait_frames(8)
		if not _check(Jobs.active_form(hero)==Jobs.FORMS[id] and GameState.gold==gold,"choose "+id):return false
		if not _check(GameState.get_hero_skills(hero)[0].name==Jobs.form(id).name,"equipped "+id):return false
		for label: Label in pm._page.find_children("*","Label",true,false):
			if not label.visible or label.text!=Jobs.form(id).desc:continue
			var size := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size"))
			if not _check(size.x<=label.size.x,"text width "+label.text+" "+str(size.x)+" / "+str(label.size.x)):return false
		var notice:=pm._masthead
		if not _check(notice.text.contains("战技专精") and notice.get_line_count()==1,"save notice fits "+notice.text):return false
		var preview:=_element("JobPreview")
		var file_name:="hero_%s_job_%s.png"%[hero,id]
		if not _check(preview!=null and preview.sheet.resource_path.get_file()==file_name,"job preview "+id):return false
		if not _layout_ok():return false
		await _shot(Jobs.FORMS[id]+"_menu.png")
		await _tap_control(preview)
		if not _check(preview.elapsed<.15 and Jobs.current(hero)==id and GameState.gold==gold,"replay only "+id):return false
		await _wait_frames(17)
		if not _check(preview.cell==3,"release on replay "+id):return false
		await _shot(Jobs.FORMS[id]+"_preview.png")
		if i==0:
			await _wait_frames(25)
			if not _check(not preview.is_processing() and preview.cell==2,"stop preview"):return false
			await _tap_control(_element("Form_"+id))
			await _wait_frames(8)
			if not _check(Jobs.active_form(hero).is_empty() and Jobs.current(hero)==id,"restore parent"):return false
			await _tap_control(_element("Form_"+id))
			await _wait_frames(8)
	await _tap_control(_element("FormToggle"))
	await _wait_frames(8)
	if not _check(_element("Path_bind")!=null and _element("Form_bind")==null,"return to class"):return false
	await _shot("tree_"+str(group)+".png")
	pm.toggle_menu()
	if not _check(GameState.load_game(),"read saved party"):return false
	for i in HEROES.size():
		if not _check(Jobs.active_form(HEROES[i])==Jobs.FORMS[GROUPS[group][i]],"saved "+HEROES[i]):return false
	print("FORMS_LOAD ",GROUPS[group]," gold=",gold)
	return true

func _place_foe(m, cell: Vector2i, dest: Vector2i) -> void:
	var u: Dictionary = m._get_unit_at(cell)
	u.cell = dest
	u.node.global_position = m._board.grid_to_world(dest)

func _mine_forms(group: int) -> bool:
	GameState.pending_act1_battle = "act1_mine_rescue"
	GameState.depths_state.rescue_entry = ""
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
	_scene = await _arrive("act1_red_iron_mine")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("ElevationTacticsManager")
	if not await _advance_until(func():return m.state in [1,2],"mine intro"):return false
	await _wait_frames(42)
	_place_foe(m,Vector2i(3,4),Vector2i(4,4))
	_place_foe(m,Vector2i(2,3),Vector2i(3,3))
	for u: Dictionary in m._units:
		if u.team=="enemy":
			u.hp = 120
			u.max_hp = 120
			m._update_hp_bar(u)
	for step in [[0,5,3,4,3],[3,5,4,4,4],[1,5,2,3,2],[2,7,4,5,4]]:
		var idx: int = step[0]
		var id: String = Jobs.FORMS[GROUPS[group][idx]]
		if not _check(m._active_unit.id==HEROES[idx],"turn "+id):return false
		if not await _move(m,Vector2i(step[1],step[2])):return false
		var target: Dictionary = m._get_unit_at(Vector2i(step[3],step[4]))
		if idx==2:
			target.hp = 23
			m._update_hp_bar(target)
		if not await _fire_form(m,id,target,false):return false
	await _shot("mine_"+str(group)+".png")
	return true

func _ice_form(group: int) -> bool:
	get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
	_scene = await _arrive("act2_frostlake_battle")
	_story = _scene.get_node("StoryDialogueManager")
	var m = _scene.get_node("FrostlakeTacticsManager")
	if not await _advance_until(func():return m.state in [1,2],"lake intro"):return false
	await _wait_frames(42)
	if group==1: _place_foe(m,Vector2i(3,2),Vector2i(4,2))
	if not await _move(m,Vector2i(5,4)):return false
	var id: String = Jobs.FORMS[GROUPS[group][4]]
	if not await _fire_form(m,id,m._get_unit_at(Vector2i(4,3)),true):return false
	return _check(m._frost.faults.is_empty()==(group==1),"ice "+id)

func _fire_form(m, id: String, target: Dictionary, lake: bool) -> bool:
	var actor: Dictionary = m._active_unit
	if not _default_actions(actor):return false
	if not _check(actor.get("spell")==id and actor.path_icon.resource_path.ends_with("path_"+id+".png") and m._dock._images.skill==actor.path_icon,"icon "+id):return false
	await _settle_camera()
	await _tap_control(m._btn_skill)
	await _wait_frames(9)
	var point := get_viewport().get_camera_3d().unproject_position(target.node.global_position+Vector3.UP*0.68)
	var hp := int(target.hp)
	var sp := int(actor.sp)
	_touch(point,true)
	await _wait_frames(3)
	var held:Vector2i=m._hovered_cell
	# A simulator or connected pointer may emit hover during a touch.
	var hover:=InputEventMouseMotion.new()
	hover.position=Vector2(23,28)
	get_viewport().push_input(hover,true)
	await _wait_frames(6)
	print("JOB_HOLD ",id," state=",m.state," touch=",m._grid_touch_idx," contact=",point," hover=",m._pointer_position," cell=",held," -> ",m._hovered_cell)
	if not _check(m._hovered_cell==held and held==target.cell,"pointer during touch "+id):return false
	var plan: Array = m._spell_view.links.duplicate()
	var label: String = m._forecast_hp_lbl.text if lake else m._forecast_dmg_lbl.text
	var base := Magic.power(actor,target)
	var delta := mini(base,target.max_hp-hp) if actor.is_heal else -Focus.direct(actor,target,m._compute_elevation_damage(actor,target,base))
	if lake and m._shatters(actor,target,true):delta-=10
	var count: int = {"orbit":3,"hearth":2,"fault":2,"bastion":3,"storm":4,"glyph":2,"beacon":1,"veil":4,"pierce":2,"rime":2}[id]
	print("FORMS_AIM ",id," n=",plan.size()," cell=",m._hovered_cell," expected=",delta," text=",label," ",m._forecast_dmg_lbl.text if lake else "")
	if not _check(plan.size()==count and plan[0].unit.id==target.id and actor.sp==sp and target.hp==hp,"aim "+id):return false
	if not _check(label.contains(str(absi(delta))),"forecast "+id):return false
	var initial := {}
	for link: Dictionary in plan: initial[link.unit.id]=link.unit.hp
	await _shot(id+"_aim.png")
	var job_pose:=preload("res://tools/JobActionProbe.gd").new(actor,Jobs.FORMS.find_key(id),id)
	_touch(point,false)
	var capture := OS.get_environment("SKILL_REEL")=="1" and not output.is_empty() and not _headless
	var protected := {}
	var contacts := {}
	var flight_seen := false
	for frame in 95:
		job_pose.sample(frame)
		if frame==6 and id in ["orbit","hearth","bastion"]:
			var label_fx: String = {"orbit":"MoonDraw","hearth":"CoalTrail","bastion":"GuardLink"}[id]
			var quantity: int = {"orbit":2,"hearth":1,"bastion":plan.size()-2}[id]
			if not _check(m._vfx.find_children(label_fx+"*","MeshInstance3D",false,false).size()==quantity and target.hp==hp,"gather "+id):return false
			if not capture:await _shot(id+"_charge.png")
		if frame==19 and id in ["orbit","hearth","bastion"]:
			var label_fx: String = {"orbit":"MoonEcho","hearth":"HearthMantle","bastion":"Rampart"}[id]
			var pieces: Array = m._vfx.find_children(label_fx+"*","MeshInstance3D",false,false)
			print("FORMS_VANGUARD ",id," pieces=",pieces.size()," expected=",plan.size()-1)
			if not _check(pieces.size()==plan.size()-1 and target.hp!=hp,"recipients "+id):return false
			if id=="bastion":
				var camera := get_viewport().get_camera_3d()
				var first := camera.unproject_position(pieces[0].global_position)
				var next := camera.unproject_position(pieces[1].global_position)
				print("FORMS_SEPARATION ",first," ",next," separation=",first.distance_to(next))
				if not _check(first.distance_to(next)>40.,"guard silhouettes"):return false
			if id!="orbit":
				for i in pieces.size():
					var recipient: Dictionary=plan[i+1].unit
					if not _check(recipient.team==actor.team and recipient.get("star_ward",0)>=actor.spell_amount,"guard "+recipient.id):return false
					if not _check(pieces[i].global_position.distance_to(recipient.node.global_position)<.65 and pieces[i].material_override.get_shader_parameter("quiet")==GameState.low_flash,"ward location "+recipient.id):return false
		if id=="pierce":
			if not flight_seen and m._vfx.find_child("SunFeather*",false,false)!=null:
				flight_seen = true
				if not _check(target.hp==hp,"flight before impact"):return false
			for link: Dictionary in plan:
				var uid: String = link.unit.id
				if not contacts.has(uid) and link.unit.hp!=initial[uid]:contacts[uid]=frame
		if frame==6 and id in ["pierce","beacon","veil"]:
			var effect: String = {"pierce":"SunBow","beacon":"VotiveLamp","veil":"PrayerRibbon"}[id]
			var count_fx: int = m._vfx.find_children(effect+"*","MeshInstance3D",false,false).size()
			if not _check(count_fx==(plan.size()-1 if id=="veil" else 1),"charge "+id):return false
			if not capture:await _shot(id+"_charge.png")
		# Mia acts last. Sample at contact before an enemy can spend the ward.
		if protected.is_empty() and actor.is_heal and target.hp!=hp:
			for link: Dictionary in plan: protected[link.unit.id]=link.unit.get("star_ward",0)
			print("FORMS_SHIELD ",id," frame=",frame," wards=",protected)
		if frame==6 and id in ["storm","glyph"]:
			var stamps: Array = m._vfx.find_children("ThunderStamp*","MeshInstance3D",false,false)
			if id=="glyph" and not _check(stamps.size()==plan.size(),"one stamp per target"):return false
			if id=="storm" and not _check(m._vfx.find_child("StormCurrent*",false,false)!=null,"current in flight"):return false
			if not capture:await _shot(id+"_charge.png")
		if frame==18 and id in ["rime","fault"]:
			var clusters: Array = m._vfx.find_children("RimeSpines*" if id=="rime" else "FaultRidge*","MeshInstance3D",false,false)
			if not _check(clusters.size()==(plan.size() if id=="rime" else 1),"impact geometry "+id):return false
		if capture and frame<28:
			await _shot("%s_clip_%02d.png"%[id,frame])
		elif frame in [10,13,16,19,22,25]:
			await _shot(id+"_"+str(frame)+".png")
		if frame>27 and m._active_unit.id!=actor.id and m.state in [1,2]:break
		await _wait_frames(1)
	if not _check(job_pose.finished(),"job action "+id):return false
	await _wait_frames(16)
	if id=="pierce":
		print("FORMS_PIERCED ",contacts," flight=",flight_seen)
		if not _check(flight_seen and contacts.size()==2 and contacts[target.id]<contacts[plan[1].unit.id],"sequential impacts"):return false
	print("FORMS_HIT ",id," delta=",target.hp-hp," cost=",sp-actor.sp," units=",initial.keys())
	if not _check(target.hp==maxi(0,hp+delta) and sp-actor.sp==2 and m._spell_view.links.is_empty(),"hit "+id):return false
	for link: Dictionary in plan:
		var u: Dictionary = link.unit
		if id in Magic.ECHO and u.id!=target.id:
			if not _check(initial[u.id]-u.hp==link.amount,"echo "+id):return false
		elif id=="rime" and not _check(u.get("frozen_feet",false),"frozen"):return false
		elif id=="glyph" and not _check(u.get("thunder_mark")==10,"marked"):return false
		elif id=="fault" and not _check(u.get("breach_hits")==1 and u.breach_bonus==10,"fracture"):return false
		elif u.team=="player":
			var strength := int(protected.get(u.id,u.get("star_ward",0)))
			if not _check(strength>=actor.spell_amount,"protected "+id+" "+u.id+" "+str(strength)):return false
	for mesh: String in ["MoonDraw","MoonEcho","CoalTrail","HearthMantle","GuardLink","Rampart","SunBow","SunFeather","VotiveLamp","PrayerRibbon","FrostClasp","RimeSpines","FaultRidge","ThunderStamp","StormCurrent","SpellSigil","SwordRibbon","SwordStream"]:
		if not _check(m._vfx.find_child(mesh+"*",false,false)==null,"clean "+mesh):return false
	return true

# A hidden copy uses the actor's imported idle art and the actual camera.
# Exercise fallback actions without modifying the active unit or its clock.
func _default_actions(actor: Dictionary) -> bool:
	var sprite := Sprite3D.new()
	sprite.hide()
	var owner_sprite:Sprite3D=actor.animator._sprite
	sprite.texture=owner_sprite.texture
	sprite.hframes=owner_sprite.hframes
	sprite.frame=owner_sprite.frame
	sprite.pixel_size=owner_sprite.pixel_size
	add_child(sprite)
	var anim:=TacticsSpriteAnimator.new(sprite,"hero_"+actor.id,Vector3.LEFT)
	anim.equip_job(actor.id,Jobs.current(actor.id))
	var cast:bool=actor.id in ["lyra","mia"]
	anim.play_strike(Vector3.LEFT,cast,false)
	var basic:=sprite.texture.resource_path
	anim.play_action(Vector3.LEFT,cast,true)
	var special:=sprite.texture.resource_path
	anim.play_strike(Vector3.RIGHT,cast,true)
	var equipped:=sprite.texture.resource_path
	anim.restore_exploration()
	var restored:=sprite.texture==owner_sprite.texture and sprite.frame==owner_sprite.frame and sprite.hframes==owner_sprite.hframes and is_equal_approx(sprite.pixel_size,owner_sprite.pixel_size)
	sprite.queue_free()
	print("JOB_DEFAULT ",actor.id," ",basic.get_file()," ",special.get_file()," restored=",restored)
	return _check(restored and basic.ends_with("_cast.png" if cast else "_attack.png") and special.get_file() == "hero_%s_ultimate.png" % actor.id and equipped.contains("_job_"),"normal and ultimate "+actor.id)
