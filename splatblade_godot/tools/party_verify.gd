extends "res://tools/bridge_route.gd"
## Start with an empty journal, then seed two divergent runs and play through the UI.
const Journal := preload("res://scripts/PartyJournal.gd")
@onready var pm := PartyMenuOverlay

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)

func _element(id: String) -> Control:
	return pm._page.find_child(id, true, false) as Control

func _layout_ok() -> bool:
	var safe := get_viewport().get_visible_rect()
	if pm._touch:
		safe.position.x += MobileTouchOverlay._pad_left
		safe.size -= Vector2(MobileTouchOverlay._pad_left + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
	print("PARTY_LAYOUT ", pm._active_tab, " page=", pm._page.get_global_rect(), " header=", _element("Tab_equip").get_global_rect())
	var targets := pm._page.find_children("*", "Button", true, false)
	for t: Button in targets:
		var r := t.get_global_rect()
		if pm._touch:
			var short_side := minf(r.size.x, r.size.y)
			var points := short_side * 393. / get_viewport().get_visible_rect().size.y
			if not _check(points >= 44., "target below 44pt at 393pt landscape height: %s %.1f" % [t.name, points]):return false
		if not _check(safe.grow(1.).encloses(r), "unsafe %s %s within %s" % [t.name,r,safe]):return false
		for other: Button in targets:
			if other != t and r.intersects(other.get_global_rect()):
				return _check(false, "overlap %s %s" % [t.name,other.name])
	if pm._active_tab == "party":
		var body := _element("JournalBody") as Label
		if not _check(body.get_line_count() <= body.get_visible_line_count() and body.get_rect().end.y <= 598, "note clipped "+body.text):return false
		var portrait := _element("JournalPortrait") as TextureRect
		if not _check(portrait.texture.resource_path.contains("portrait_"+pm._equip_hero_id), "portrait"):return false
		print("PARTY_VIEW ",pm._equip_hero_id," ",portrait.texture.resource_path," ",body.get_global_rect())
	return true

func _seed() -> void:
	GameState.flags.merge({"bridge_reply":"lamp","mine_early_crews":2,"mine_cleared":true,
		"baldo_met":true,"act1_boss_cleared":true,"kain_counter":"valve","frost_arrived":true,
		"luna_met":true,"causeway_lit":true,"lake_tone":"harbor","lake_first_tone":"echo",
		"act2_frostlake_cleared":true,"lake_note_claimed":true,"rift_skiff":"chime",
		"rift_answer":"lantern","wild_dragon_defeated":true,"dragon_pact_unlocked":true,
		"rift_beacon":"lantern","rift_aligned":true}, true)
	GameState.grant_battle_rewards(1290, 1050, true, true)
	GameState.dragon_pact_level = 1
	GameState.turn_shift_tag("rel_shift_haven")

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null
	if OS.has_environment("PARTY_TOUCH"):
		MobileTouchOverlay.mobile_active = true
		get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile", 1.45))
		await _wait_frames(3)
		MobileTouchOverlay._pad_left = 85.
		MobileTouchOverlay._pad_right = 65.
		MobileTouchOverlay._pad_bottom = 54.
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	GameState.pending_prologue_intro = false
	GameState.flags.town_arrived = true
	GameState.flags.prologue_won = true
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
	_scene = await _arrive("act1_red_iron_town")
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(26)
	if not _check(pm._can_open(), "town ready"):return
	await _key(KEY_TAB)
	await _wait_frames(19)
	if not _check(pm._is_open and pm._active_tab == "party" and pm._notes.size() == 1 and _element("Hero_luna") == null and _element("Next") == null, "no spoilers"):return
	if not _layout_ok():return
	await _shot("depart.png")
	await _key(KEY_TAB)
	if not _check(not pm._is_open and not GameState.exploration_blocked(), "close"):return
	GameState.flags.bridge_reply = "bell"
	await _key(KEY_TAB)
	await _key(KEY_E)
	await _wait_frames(20)
	if not _check(pm._equip_hero_id == "lyra" and pm._notes.back().title.contains("鸣钟") and (_element("JournalPortrait") as TextureRect).texture.resource_path.ends_with("lyra_sad.png"), "bell expression"):return
	await _shot("bell.png")
	await _tap_control(_element("Previous"))
	if not _check(pm._note_index == 0, "page back"):return
	await _key(KEY_PAGEDOWN)
	if not _check(pm._note_index == 1, "page key"):return
	await _key(KEY_TAB)
	if not _check(not pm._is_open, "tab with page focus"):return
	_seed()
	if not _check(Journal.entries("lyra")[1].title.contains("举灯") and Journal.entries("baldo")[2].title.contains("归灯"), "other route"):return
	GameState.current_scene = "res://scenes/world/act_wilderness_frontier.tscn"
	get_tree().change_scene_to_file(GameState.current_scene)
	_scene = await _arrive("act_wilderness_frontier")
	await _wait_frames(30)
	await _key(KEY_TAB)
	if not _check(pm._is_open, "frontier"):return
	await _tap_control(_element("Hero_mia"))
	await _wait_frames(30)
	if not _check(pm._equip_hero_id == "mia" and pm._notes.back().title.contains("东岛"), "beacon"):return
	if not _layout_ok():return
	await _shot("mia.png")
	await _wait_frames(18)
	await _tap_control(_element("Hero_luna"))
	await _wait_frames(26)
	if not _check(pm._notes[2].title.contains("回潮"), "first tune"):return
	if not _layout_ok():return
	await _shot("luna.png")
	await _wait_frames(21)
	await _tap_control(_element("Previous"))
	await _wait_frames(14)
	await _key(KEY_PAGEUP)
	await _wait_frames(16)
	if not _check(pm._notes[pm._note_index].title.contains("铜铃"), "skiff"):return
	await _shot("chime.png")
	await _wait_frames(24)
	await _tap_control(_element("Skills_luna"))
	await _wait_frames(28)
	var pact := _element("RiftPact") as Label
	if not _check(pm._active_tab == "skills" and pm._equip_hero_id == "luna" and pact!=null and pact.text.contains("40"), "skills and pact"):return
	if not _layout_ok():return
	await _shot("skills.png")
	await _wait_frames(28)
	await _key(KEY_TAB)
	await _key(KEY_Q)
	await _wait_frames(19)
	if not _check(pm._equip_hero_id == "baldo" and pm._active_tab == "party", "Q from Luna"):return
	await _shot("baldo.png")
	GameState.autosave_enabled = true
	var gold_before := GameState.gold
	var power := GameState.get_hero_power("baldo")
	await _tap_control(_element("Forge_baldo"))
	await _wait_frames(20)
	if not _check(GameState.gold == gold_before - 100 and GameState.get_hero_power("baldo") == power + 24, "forged once"):return
	if not _check(pm._masthead.text.contains("锻造") and not GameState._toast_layer.visible, "forge notice in masthead"):return
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameState.AUTOSAVE_PATH))
	if not _check(saved.gold == GameState.gold and saved.party.baldo.weapon_level == 1, "forge checkpoint"):return
	await _shot("forge.png")
	await _wait_frames(25)
	await _tap_control(_element("Loadout_baldo"))
	await _wait_frames(12)
	if not _check(pm._active_tab == "equip" and pm._equip_hero_id == "baldo", "preserve wearer"):return
	if not _layout_ok():return
	if not _check(pm._gear_id == "wpn_baldo_hammer" and (_element("Apply") as Button).disabled, "equipped item on page 2"):return
	await _shot("gear.png")
	await _tap_control(_element("Slot_relic"))
	await _wait_frames(22)
	await _shot("tag.png")
	await _tap_control(_element("Hero_ash"))
	await _tap_control(_element("Slot_weapon"))
	await _tap_control(_element("Gear_wpn_red_iron_blade"))
	await _wait_frames(19)
	if not _layout_ok():return
	var effect := _element("FocusDelta") as Label
	if not _check(effect.text.contains("66→60") and effect.text.contains("32→34"), "gear changes focus "+effect.text):return
	await _shot("compare.png")
	await _tap_control(_element("Apply"))
	await _wait_frames(8)
	var fighter := {"id":"ash","team":"player"}
	preload("res://scripts/CombatFocus.gd").prepare(fighter)
	if not _check(fighter.focus == 60 and fighter.focus_gain == 34 and fighter.armor == 3,"equipped stats"):return
	await _key(KEY_B)
	await _wait_frames(14)
	if not _check(pm._active_tab == "bag" and _element("Sell") != null, "bag"):return
	if not _layout_ok():return
	var iron_before := GameState.get_item_count("star_iron")
	await _tap_control(_element("Sell"))
	await _wait_frames(12)
	if not _check(pm._pending_sale == "star_iron", "confirm"):return
	if not _check(pm._masthead.text == "碎星远征" and not GameState._toast_panel.visible, "no checkpoint loop while reading"):return
	if not _layout_ok():return
	await _shot("bag.png")
	await _key(KEY_ESCAPE)
	if not _check(pm._is_open and pm._pending_sale == "" and GameState.get_item_count("star_iron") == iron_before and GameState.gold == gold_before - 100, "escape cancels sale"):return
	await _key(KEY_ESCAPE)
	if not _check(not pm._is_open and GameState._toast_layer.visible and not GameState._toast_panel.visible, "dismiss bag"):return
	GameState.flags.rift_answer = "flare"
	GameState.flags.rift_skiff = "veil"
	GameState.flags.rift_beacon = "flare"
	GameState.flags.kain_counter = "ash"
	if not _check(Journal.entries("ash")[3].title.contains("破印") and Journal.entries("luna")[-3].title.contains("白羽") and Journal.entries("lyra").back().title.contains("铜标"), "flare route"):return
	GameState.trial_session = true
	if not _check(Journal.entries("ash").size() == 4 and Journal.entries("luna").size() == 3, "trial omits main quest"):return
	await _key(KEY_TAB)
	await _tap_control(_element("Hero_ash"))
	await _tap_control(_element("Previous"))
	await _tap_control(_element("Previous"))
	await _wait_frames(25)
	if not _check(pm._note_index == 1 and (_element("JournalPortrait") as TextureRect).texture.resource_path.ends_with("ash_determined.png"), "trial expression"):return
	await _shot("flare.png")
	await _key(KEY_ESCAPE)
	print("PARTY_DONE checks=",checks," failures=",_failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
