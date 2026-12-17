extends "res://tools/hud_verify.gd"
## Only run in an isolated audit copy, using --fixed-fps 30 and Mobile/Metal.
const Mode := GameState.CutinMode

var _clip := ""
var _number := 0

var watched: Dictionary = {}
var observed: Array[int] = []
var _hit_frame := -1
var _intro_max := 0.0
var _intro_count := 0

func _sample() -> void:
	var scene := get_tree().current_scene
	if scene == null:return
	var bridge = scene.get_node_or_null("BridgeTacticsManager")
	if bridge and bridge._ash_ultimate and bridge._ash_ultimate.intro_player != null:
		_intro_count += 1
		_intro_max = maxf(_intro_max, bridge._ash_ultimate.intro_player.stream_position)
	if watched.is_empty():return
	var sprite: Sprite3D = watched.animator._sprite
	var file := sprite.texture.resource_path.get_file()
	if not file.ends_with("_ultimate.png"):return
	var expected := ("boss_" if watched.id == "kain" else "hero_") + str(watched.id) + "_ultimate.png"
	if file != expected or sprite.hframes != (8 if watched.id=="kain" else 6):
		_check(false,"unexpected sheet "+file)
		return
	if observed.is_empty() or observed.back()!=sprite.frame:
		observed.append(sprite.frame)
		print("SPRITE ", file, " frame=",sprite.frame," flip=",sprite.flip_h," capture=",_number)
	if watched.id=="kain" and Engine.time_scale==0.0:
		if _hit_frame == -1:
			_check(bridge._hud_root.modulate.a < 0.01 and get_tree().has_group("battle_camera_locked"),"clean Kain impact")
		_hit_frame = sprite.frame

func _watch(actor: Dictionary) -> void:
	watched = actor
	observed.clear()

func _verified() -> bool:
	var id := str(watched.id)
	watched = {}
	return _check(observed == range(8 if id=="kain" else 6),"frames "+id+" "+str(observed))

func _bridge_returns() -> bool:
	var view = _tactics._ash_ultimate
	var units := {}
	for u in _tactics._units:units[u.id]=u
	if not _check(_intro_max > 3.7 and view.intro_player == null,"intro played"):return false
	print("INTRO ",_intro_max," frames=",_intro_count)
	view.play_intro()
	await _wait_frames(12)
	var skip := view.find_child("SkipIntro",true,false) as Button
	if not _check(skip!=null and skip.is_visible_in_tree(),"skip visible"):return false
	await _tap_control(skip)
	await _wait_frames(4)
	if not _check(view.intro_player==null and not view.visible,"intro touch skip"):return false
	for mode in [Mode.BRIEF,Mode.OFF]:
		GameState.cutin_mode = mode
		await view.play_intro()
		if not _check(view.intro_player==null,"no full intro"):return false
		view.play_cutin(units.kain,null)
		await _wait_frames(4)
		if not _check(view.visible==(mode==Mode.BRIEF) and not view._movie,"kain mode"):return false
		await _wait_frames(15)
	GameState.cutin_mode=Mode.FULL
	_tactics.state = BridgeTacticsManager.BattleState.ANIMATING
	_tactics._set_commands_enabled(false)
	_tactics._active_indicator.hide()
	for id in ["lyra","mia"]:
		_tactics._active_unit = units[id]
		_watch(units[id])
		_record("bridge_"+id)
		await _tactics._execute_ultimate(units[id],{})
		if not _verified():return false
		_record("")
		await _wait_frames(10)
	_tactics._active_unit = units.kain
	_record("kain")
	_watch(units.kain)
	_tactics._execute_kain_ultimate(units.kain,true)
	if not await _observe(view,"kain"):return false
	await _wait_frames(32)
	_record("")
	if not _verified():return false
	print("KAIN_HIT frame=",_hit_frame," hp=",units.ash.hp)
	return _check(_hit_frame==4 and units.ash.hp==0 and not get_tree().has_group("battle_camera_locked"),"Kain hit and cleanup")

func _capture() -> void:
	if _clip=="intro":
		var bridge = get_tree().current_scene.get_node_or_null("BridgeTacticsManager") if get_tree().current_scene else null
		if not bridge or not bridge._ash_ultimate or bridge._ash_ultimate.intro_player==null:return
	if _clip.is_empty():return
	var path := output.path_join("%s-%03d.jpg" % [_clip, _number])
	_check(get_viewport().get_texture().get_image().save_jpg(path, 0.94)==OK, "capture "+path)
	_number += 1

func _record(id: String) -> void:
	_clip = id
	_number = 0

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.frame_post_draw.connect(_sample)
	if OS.has_environment("CUTIN_RECORD") and not output.is_empty() and not _headless:
		RenderingServer.frame_post_draw.connect(_capture)
	await _wait_frames(3)
	get_tree().current_scene = null
	MobileTouchOverlay.mobile_active = true
	get_tree().root.content_scale_factor = 1.45
	await _wait_frames(5)
	MobileTouchOverlay._pad_left = 85
	MobileTouchOverlay._pad_right = 65
	MobileTouchOverlay._pad_bottom = 54
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	GameState.pending_prologue_intro = false
	if not await _settings():return
	GameState.low_flash = OS.has_environment("CUTIN_QUIET")
	_record("intro")
	_tactics = await _load_battle("m0_border_bridge", "BridgeTacticsManager")
	if not _tactics:return
	await _tap_cell(Vector2i(5,2))
	if not await _advance_until(func():return _tactics.state==1 and not _tactics._btn_undo.disabled,"step"):return
	var ash_sp := int(_tactics._active_unit.sp)
	await _tap_control(_tactics._btn_ult)
	await _tap_cell(Vector2i(4,2))
	_record("ash")
	await _tap_control(_tactics._forecast_confirm)
	if not await _observe(_tactics._ash_ultimate, "ash"):return
	if not await _advance_until(func():return _tactics._ash_result_active and _tactics._ash_ultimate.showing_result,"impact"):return
	if not _check(_tactics._active_unit.sp == ash_sp-3 and int(_tactics._ash_ultimate.main_text)>0,"ash damage and cost"):return
	await _shot("ash_hit.png")
	await _wait_frames(15)
	_record("")
	if not await _advance_until(func():return _tactics.state==1,"next ally"):return
	if not await _bridge_returns():return
	GameState.flags.merge({"mine_cleared":true,"baldo_met":true,"act1_boss_cleared":true,"frost_arrived":true,"luna_met":true},true)
	GameState.party.baldo.recruited = true
	GameState.party.luna.recruited = true
	var lake = await _load_battle("act2_frostlake_battle","FrostlakeTacticsManager")
	if not lake:return
	var luna: Dictionary = lake._active_unit
	if not await _modes(lake._cutin,luna,lake._portraits.luna):return
	for id in ["luna","ash","baldo","lyra","mia"]:
		var actor: Dictionary = lake._active_unit
		if not _check(actor.id==id, "turn "+id):return
		if id=="ash":
			await _tap_control(lake._btn_wait)
			await _wait_frames(10)
			continue
		if id=="mia":luna.hp = luna.max_hp-20
		var health := _enemy_health(lake)
		var sp := int(actor.sp)
		var luna_sp := int(luna.sp)
		if not _check(not lake._btn_ult.disabled and sp>=3,"ready "+id):return
		_watch(actor)
		_record(id)
		await _tap_control(lake._btn_ult)
		if not await _observe(lake._cutin,id):return
		if not _check(actor.sp==sp-3 and _enemy_health(lake)==health,"cost before hit "+id):return
		await _wait_frames(9 if id=="baldo" else 23)
		await _shot(id+"_hit.png")
		if not await _advance_until(func():return lake._active_unit.id!=id,"turn after "+id):return
		_record("")
		if not _verified():return
		if id=="mia":
			if not _check(luna.hp==luna.max_hp and luna.sp==luna_sp+1 and actor.sp==sp-2,"team recovery"):return
		elif not _check(_enemy_health(lake)<health,"damage "+id):return
		if not _check(not get_tree().has_group("battle_camera_locked") and not lake._cutin.visible and not lake._cutin._player.is_playing(),"cleanup "+id):return
		await _wait_frames(8)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	await _wait_frames(35)
	print("CUTINS_DONE checks=",checks," failures=",_failures)
	get_tree().quit(_failures)

func _enemy_health(manager) -> int:
	var total := 0
	for u: Dictionary in manager._units:
		if u.team=="enemy" and u.alive:total+=int(u.hp)
	return total

# Use viewport coordinates directly so the Retina window does not remap taps
# while the host adjusts its scale during capture.
func _tap_screen(screen_pos: Vector2) -> void:
	_contact(screen_pos, true, 0)
	await _wait_frames(1)
	_contact(screen_pos, false, 0)
	await _wait_frames(2)

func _settings() -> bool:
	GameState.set_cutin_mode(Mode.FULL)
	GameState.set_low_flash(false)
	get_tree().change_scene_to_file("res://scenes/title/title_screen.tscn")
	var title = await _arrive("title_screen")
	await _wait_frames(35)
	var btn: Button = title._cutin_btn
	if not _fit(btn) or not _check(not btn.get_global_rect().intersects(title._effects_btn.get_global_rect()),"title buttons"):return false
	await _shot("title.png")
	await _tap_control(title._effects_btn)
	await _wait_frames(6)
	for mode in [Mode.BRIEF,Mode.OFF,Mode.FULL]:
		await _tap_control(btn)
		await _wait_frames(6)
		print("CUTIN_PREF mode=",GameState.cutin_mode," flash=",GameState.low_flash," button=",btn.text)
		if not _check(GameState.cutin_mode==mode and GameState.read_cutin_mode()==mode and GameState.read_low_flash(),"saved settings "+str(mode)):return false
	await _tap_control(title._effects_btn)
	await _wait_frames(6)
	return _check(not GameState.read_low_flash() and GameState.read_cutin_mode()==Mode.FULL,"save both preferences")

func _modes(view, caster: Dictionary, portrait: Texture2D) -> bool:
	GameState.cutin_mode = Mode.BRIEF
	view.play_cutin(caster,portrait)
	await _wait_frames(7)
	if not _check(view.visible and not view._movie,"brief"):return false
	await _shot("brief.png")
	await _wait_frames(10)
	if not _check(not view.visible,"brief closed"):return false
	GameState.cutin_mode = Mode.OFF
	await view.play_cutin(caster,portrait)
	if not _check(not view.visible,"off"):return false
	GameState.cutin_mode = Mode.FULL
	view.play_cutin(caster,portrait)
	await _wait_frames(5)
	view._player.stop()
	await _wait_frames(4)
	if not _check(view.visible and not view._movie,"decoder fallback"):return false
	await _wait_frames(30)
	return _check(not view.visible,"fallback closed")

func _observe(view, id: String) -> bool:
	if not await _advance_until(func():return view.visible and view.caster_id==id,"cutin "+id):return false
	var sampled := false
	var last := 0.0
	for i in 45:
		if not view.visible:break
		if view._movie and view._frame_ready:
			last = maxf(last,view._player.stream_position)
			if not sampled and last >= (0.91 if id=="luna" else 0.65):
				if not _check(not MobileTouchOverlay._zoom_bar.is_visible_in_tree(),"zoom hidden "+id):return false
				if not _check(view._player.stream.resource_path.ends_with("/"+id+".ogv"),"correct movie "+id):return false
				await _shot(id+".png")
				sampled=true
		await _wait_frames(1)
	print("CUTIN ",id," position=",last," visible=",view.visible," time=",view.cutin_time)
	return _check(sampled and last>0.95 and not view.visible,"movie completed "+id)
