extends "res://tools/bridge_route.gd"

## Isolated end-to-end verification for Item 12 Expansion (Stage A):
## - Act 2 Frostlake Underbridge (沉桥下层): underwater beacon, sluice water drop,
##   single-run frost_core veins, fisherman vs treasure choice, sanctuary checkpoint +
##   rel_frost_ward crafting, permanent shortcut, BossPrepOverlay safe focus/cancel,
##   and WorksRetry retreat-to-sanctuary routing.
## - Act 3 Rift Bell Gallery (悬钟底层): wind cycle gale pushback & windbreak shelter,
##   east winch permanent catwalk + secret chamber door, single-run dragon_scale veins,
##   one-time Bellkeeper Folio Note (PartyJournal unlock + zero duplicate reward), echo chest.

const FrostBuilder := preload("res://scripts/FrostlakeUnderbridgeBuilder.gd")
const RiftBuilder := preload("res://scripts/RiftBellGalleryBuilder.gd")
const Journal := preload("res://scripts/PartyJournal.gd")

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)

func _goto_pos(pos: Vector3, ground_fn: Callable) -> void:
	var target := Vector3(pos.x, float(ground_fn.call(pos)), pos.z)
	_hero.travel_to_landmark(target)
	await _wait_frames(16)

func _open_scene(path: String, stem: String) -> Node:
	get_tree().change_scene_to_file(path)
	_scene = await _arrive(stem)
	if _scene == null:
		return null
	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	return _scene

func _assert_buttons_safe(root_ctrl: Control, label: String) -> bool:
	var safe := get_viewport().get_visible_rect()
	if MobileTouchOverlay.mobile_active:
		safe.position.x += MobileTouchOverlay._pad_left
		safe.size -= Vector2(MobileTouchOverlay._pad_left + MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
	var btns := root_ctrl.find_children("*", "Button", true, false)
	for b: Button in btns:
		if not b.is_visible_in_tree():
			continue
		var r := b.get_global_rect()
		if not _check(safe.grow(2.0).encloses(r), label + " safe " + b.name):
			return false
		for other: Button in btns:
			if other != b and other.is_visible_in_tree() and r.intersects(other.get_global_rect()):
				return _check(false, label + " overlap " + b.name + " & " + other.name)
	return true

func _has_journal_title(hero_id: String, title_substr: String) -> bool:
	for entry: Dictionary in Journal.entries(hero_id):
		if str(entry.get("title", "")).contains(title_substr):
			return true
	return false

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null

	var is_touch := OS.has_environment("DEPTHS_TOUCH")
	if is_touch:
		MobileTouchOverlay.mobile_active = true
		get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile", 1.45))
		await _wait_frames(3)
		MobileTouchOverlay._pad_left = 85.0
		MobileTouchOverlay._pad_right = 65.0
		MobileTouchOverlay._pad_bottom = 54.0

	# =====================================================================
	# PART 1: Frostlake Village Entry -> Act 2 Frostlake Underbridge
	# =====================================================================
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	for k: String in ["prologue_won", "baldo_met", "mine_cleared", "act1_boss_cleared", "frost_arrived", "luna_met"]:
		GameState.flags[k] = true
	GameState.party["baldo"]["recruited"] = true
	GameState.party["luna"]["recruited"] = true
	GameState.set_item_count("star_iron", 2)
	GameState.set_item_count("frost_core", 0)
	GameState.party["ash"]["cur_hp"] = 85
	GameState.party["ash"]["cur_sp"] = 1

	var village := await _open_scene("res://scenes/world/act2_frostlake_village.tscn", "act2_frostlake_village")
	if village == null: return
	var vctrl := village.get_node("FrostlakeNpcController") as FrostlakeNpcController
	_hero.travel_to_landmark(FrostlakeNpcController.UNDERBRIDGE_ENTRY)
	await _wait_frames(14)
	if not _check(vctrl._near_underbridge, "frostlake village detects underbridge entry"): return
	if not _check(vctrl._prompt.visible and vctrl._prompt.text.contains("沉桥下层"), "village prompt offers underbridge"): return

	GameState.begin_frost_underbridge_run("stairs", true)
	var sub := await _open_scene("res://scenes/world/act2_frostlake_underbridge.tscn", "act2_frostlake_underbridge")
	if sub == null: return
	var fctrl := sub.get_node("FrostlakeUnderbridgeController") as FrostlakeUnderbridgeController
	var fbuild := sub.get_node("FrostUnderbridgeEnvironment") as FrostlakeUnderbridgeBuilder
	await _wait_frames(18)

	if not _check(not FrostBuilder._is_lantern_lit(), "underbridge beacon starts unlit"): return
	if not _check(not FrostBuilder.is_walkable(Vector3(0.0, 0.25, 0.0)), "center island blocked before beacon"): return
	if not _check(not FrostBuilder.is_walkable(Vector3(0.0, -0.35, -7.0)), "ice cavern blocked before sluice"): return

	await _goto_pos(FrostlakeUnderbridgeController.POS_BEACON+Vector3.BACK, FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(18)
	if not _check(FrostBuilder._is_lantern_lit(), "underbridge beacon lit"): return
	if not _check(FrostBuilder.is_walkable(Vector3(0.0, 0.25, 0.0)), "center island unlocked after beacon"): return
	if not _check(not FrostBuilder.is_walkable(Vector3(0.0, -0.35, -7.0)), "ice cavern still submerged before sluice"): return
	await _shot("01_frost_beacon_road.png")

	await _goto_pos(FrostlakeUnderbridgeController.POS_SLUICE+Vector3.BACK, FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(57)
	if not _check(FrostBuilder._is_sluice_lowered(), "sluice wheel lowered"): return
	if not _check(fbuild._water_y_target < -0.5, "water plane target drained below cavern"): return
	if not _check(FrostBuilder.is_walkable(Vector3(0.0, -0.35, -7.0)), "north ice cavern walkable after draining"): return

	var fc0 := GameState.get_item_count("frost_core")
	await _goto_pos(Vector3(-4.0, -0.35, -6.4), FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(14)
	if not _check(GameState.get_item_count("frost_core") == fc0 + 1, "west frost vein grants frost_core +1"): return
	if not _check(GameState.has_harvested_frost_node("frost_vein_west"), "west frost vein recorded harvested"): return
	var again_w := GameState.harvest_frost_node("frost_vein_west", {"frost_core": 1})
	if not _check(again_w.is_empty() and GameState.get_item_count("frost_core") == fc0 + 1, "west frost vein anti-farm blocked"): return

	await _goto_pos(Vector3(4.2, -0.35, -6.0), FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(14)
	if not _check(GameState.get_item_count("frost_core") == fc0 + 2, "east frost vein grants second frost_core"): return
	await _shot("02_frost_ice_cavern.png")

	var gold_before := GameState.gold
	await _goto_pos(FrostlakeUnderbridgeController.POS_FISHERMAN + Vector3.BACK, FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(14)
	if not _check(fctrl._choice_panel != null and fctrl._choice_panel.visible, "cavern choice overlay opened"): return
	if not _assert_buttons_safe(fctrl._choice_panel, "frost_choice"): return
	await _shot("03_frost_choice_modal.png")
	fctrl._resolve_cavern_choice("escort")
	await _wait_frames(16)
	if not _check(str(GameState.ensure_depths_state().get("frost_choice", "")) == "escort", "escort choice saved permanently"): return
	if not _check(bool(GameState.ensure_depths_state().get("frost_shortcut_open", false)), "escort unlocked pier shortcut"): return
	if not _check(GameState.gold == gold_before + 160, "escort granted +160 gold"): return
	if not _check(_has_journal_title("mia", "沉桥下层 · 护送冰渔"), "escort written to Mia PartyJournal"): return

	await _goto_pos(FrostlakeUnderbridgeController.POS_SANCTUARY_CP+Vector3.BACK, FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(14)
	if not _check(fctrl._checkpoint_menu.visible, "underbridge sanctuary checkpoint menu opened"): return
	if not _assert_buttons_safe(fctrl._checkpoint_menu, "frost_checkpoint"): return
	fctrl._checkpoint_menu.btn_rest.pressed.emit()
	await _wait_frames(12)
	if not _check(GameState.party["ash"]["cur_hp"] == GameState.get_hero_max_hp("ash"), "checkpoint healed Ash HP"): return
	if not _check(GameState.party["ash"]["cur_sp"] == 4, "checkpoint restored Ash SP"): return
	if not _check(not fctrl._checkpoint_menu.btn_craft_molten.disabled, "frost ward craft button enabled"): return
	await _shot("04_frost_sanctuary_craft.png")
	fctrl._checkpoint_menu.btn_craft_molten.pressed.emit()
	await _wait_frames(12)
	if not _check("rel_frost_ward" in GameState.owned_equipment, "crafted unique rel_frost_ward at underbridge"): return
	if not _check(fctrl._checkpoint_menu.btn_craft_molten.disabled, "frost ward craft button disabled after unique craft"): return
	fctrl._checkpoint_menu._close()
	await _wait_frames(12)

	if not _check(GameState.save_game() and GameState.load_game(), "underbridge save/load roundtrip"): return
	if not _check(GameState.has_harvested_frost_node("frost_vein_west"), "harvested frost vein persists across load"): return
	if not _check("rel_frost_ward" in GameState.owned_equipment, "crafted frost ward persists across load"): return

	await _goto_pos(FrostlakeUnderbridgeController.POS_BOSS_GATE, FrostBuilder.get_ground_y)
	fctrl._interact()
	await _wait_frames(18)
	if not _check(fctrl._boss_prep.visible, "underbridge BossPrepOverlay opened"): return
	if not _assert_buttons_safe(fctrl._boss_prep, "frost_boss_prep"): return
	if not _check(fctrl._boss_prep.btn_prep.has_focus(), "BossPrepOverlay defaults focus to safe PrepButton"): return
	fctrl._boss_prep._on_cancel_pressed()
	await _wait_frames(10)
	if not _check(not fctrl._boss_prep.visible and _hero.input_enabled, "BossPrepOverlay cancel restores control"): return

	# Verify WorksRetry retreat-to-sanctuary wiring for Frostlake ice battle
	GameState.set_battle_return("res://scenes/world/act2_frostlake_underbridge.tscn", "sanctuary")
	var retry_probe := preload("res://scripts/WorksRetry.gd").new()
	fctrl._ui_layer.add_child(retry_probe)
	retry_probe.present("", 2, "测试退回候船点", true)
	await _wait_frames(4)
	if not _check(retry_probe.fallback == "res://scenes/world/act2_frostlake_underbridge.tscn" and retry_probe.retreat.text == "退回候船点", "WorksRetry routes ice retreat to underbridge sanctuary"): return
	retry_probe.queue_free()
	GameState.clear_battle_return()
	await _wait_frames(4)

	# =====================================================================
	# PART 2: Wilderness Frontier Entry -> Act 3 Rift Bell Gallery
	# =====================================================================
	GameState.flags["act2_frostlake_cleared"] = true
	var wild := await _open_scene("res://scenes/world/act_wilderness_frontier.tscn", "act_wilderness_frontier")
	if wild == null: return
	var wctrl := wild.get_node("WildernessController") as WildernessController
	_hero.travel_to_landmark(WildernessController.BELL_GALLERY_ENTRY)
	await _wait_frames(14)
	if not _check(wctrl._near_bell_gallery, "wilderness detects bell gallery entry"): return
	if not _check(wctrl._field.prompt.visible and wctrl._field.prompt.text.contains("悬钟底层"), "wilderness prompt offers bell gallery"): return

	GameState.begin_rift_bell_run("ladder", true)
	var bell := await _open_scene("res://scenes/world/act_rift_bell_gallery.tscn", "act_rift_bell_gallery")
	if bell == null: return
	var rctrl := bell.get_node("RiftBellGalleryController") as RiftBellGalleryController
	await _wait_frames(18)

	if not _check(not RiftBuilder.is_catwalk_linked(), "bell gallery catwalk starts unlinked"): return
	if not _check(not RiftBuilder.is_walkable(Vector3(9.8, 0.65, -7.8)), "secret chamber locked before winch"): return
	await _shot("05_rift_west_deck.png")

	rctrl._wind_timer = 8.2
	await _goto_pos(Vector3(0.5, 0.30, 0.0), RiftBuilder.get_ground_y)
	var x_before_gale := _hero.global_position.x
	await _wait_frames(18)
	if not _check(_hero.global_position.x < x_before_gale - 0.5, "headwind gale pushes party west in open corridor"): return

	rctrl._wind_timer = 8.2
	await _goto_pos(Vector3(-0.2, 0.30, -2.14), RiftBuilder.get_ground_y)
	var x_shelter := _hero.global_position.x
	await _wait_frames(16)
	if not _check(absf(_hero.global_position.x - x_shelter) < 0.08, "north windbreak alcove shields party from gale"): return

	var ds0 := GameState.get_item_count("dragon_scale")
	await _goto_pos(Vector3(-0.2, 0.30, -2.18), RiftBuilder.get_ground_y)
	rctrl._interact()
	await _wait_frames(14)
	if not _check(GameState.get_item_count("dragon_scale") == ds0 + 1, "gallery vein grants dragon_scale +1"): return
	var again_ds := GameState.harvest_rift_node("rift_vein_gallery", {"dragon_scale": 1})
	if not _check(again_ds.is_empty() and GameState.get_item_count("dragon_scale") == ds0 + 1, "gallery dragon_scale vein anti-farm blocked"): return
	await _shot("06_rift_shelter_gale.png")

	rctrl._wind_timer = 1.0
	await _goto_pos(Vector3(6.52,.45,.08), RiftBuilder.get_ground_y)
	rctrl._interact()
	await _wait_frames(40)
	if not _check(RiftBuilder.is_catwalk_linked(), "east winch permanently linked catwalk & chamber"): return
	if not _check(RiftBuilder.is_walkable(Vector3(0.0, 0.65, 3.5)), "permanent south windbreak catwalk walkable"): return
	if not _check(RiftBuilder.is_walkable(Vector3(9.8, 0.65, -7.8)), "northeast secret chamber walkable"): return

	await _goto_pos(Vector3(10.45, 0.45, 0.6), RiftBuilder.get_ground_y)
	rctrl._interact()
	await _wait_frames(14)
	if not _check(GameState.get_item_count("dragon_scale") == ds0 + 2, "east chime vein grants second dragon_scale"): return
	await _shot("07_rift_winch_catwalk.png")

	await _goto_pos(Vector3(8.73,.65,-6.2), RiftBuilder.get_ground_y)
	var gold_c0 := GameState.gold
	rctrl._interact()
	await _wait_frames(14)
	if not _check(bool(GameState.ensure_depths_state().get("rift_bell_cache_opened", false)), "secret echo chest opened"): return
	if not _check(GameState.gold == gold_c0 + 200, "secret echo chest granted +200 gold"): return

	await _goto_pos(RiftBellGalleryController.POS_SECRET_NOTE, RiftBuilder.get_ground_y)
	var ds_before_note := GameState.get_item_count("dragon_scale")
	rctrl._interact()
	await _wait_frames(14)
	if not _check(rctrl._note_overlay != null and rctrl._note_overlay.visible, "bellkeeper secret note overlay opened"): return
	if not _assert_buttons_safe(rctrl._note_overlay, "bellkeeper_note"): return
	if not _check(bool(GameState.flags.get("rift_bell_note_found", false)), "rift_bell_note_found flag set"): return
	if not _check(GameState.get_item_count("dragon_scale") == ds_before_note + 1, "first note reading grants +1 dragon_scale"): return
	for hero_id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not _check(_has_journal_title(hero_id, "悬钟底层 · 守钟人残页"), "PartyJournal unlocked bell note for " + hero_id): return
	await _shot("08_rift_secret_note.png")
	var close_btn := rctrl._note_overlay.find_child("CloseBellNote", true, false) as Button
	close_btn.pressed.emit()
	await _wait_frames(14)

	var ds_after_first := GameState.get_item_count("dragon_scale")
	rctrl._cooldown = 0.0
	rctrl._interact()
	await _wait_frames(14)
	if not _check(GameState.get_item_count("dragon_scale") == ds_after_first, "re-reading bellkeeper note grants 0 duplicate rewards"): return
	var close_btn2 := rctrl._note_overlay.find_child("CloseBellNote", true, false) as Button
	close_btn2.pressed.emit()
	await _wait_frames(12)

	GameState.begin_rift_bell_run("ladder", true)
	if not _check(not GameState.has_harvested_rift_node("rift_vein_gallery"), "new expedition resets rift veins"): return
	if not _check(RiftBuilder.is_catwalk_linked(), "new expedition keeps permanent catwalk linked"): return
	if not _check(bool(GameState.ensure_depths_state().get("rift_secret_note_found", false)), "new expedition keeps secret note found"): return

	print("DEPTHS_EXT_DONE checks=", checks, " failures=", _failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
