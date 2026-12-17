extends "res://tools/bridge_route.gd"

## Isolated end-to-end verification for Item 12: Red Iron Shaft #3 (三号井),
## BossPrepOverlay anti-misclick & cancel, interactive CheckpointMenuOverlay,
## star_iron forge discount, molten ward relic crafting, single-run anti-farm,
## defeat-retreat-to-gate, legacy save migration, and trial isolation.

const DepthsBuilder := preload("res://scripts/RedIronDepthsBuilder.gd")

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)

func _goto_poi(ctrl: RedIronDepthsController, id: String) -> void:
	var pos: Vector3 = DepthsBuilder.POI[id]
	var target := Vector3(pos.x, DepthsBuilder.get_ground_y(pos), pos.z)
	if not DepthsBuilder.is_walkable(target):
		target = DepthsBuilder.safe_landing(target)
	if not _hero._has_ground(target):
		for offset: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
			if _hero._has_ground(target + offset):
				target += offset
				break
	_hero.travel_to_landmark(target)
	await _wait_frames(14)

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

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null
	if OS.has_environment("DEPTHS_TOUCH"):
		MobileTouchOverlay.mobile_active = true
		get_tree().root.content_scale_factor = float(ProjectSettings.get_setting("display/window/stretch/scale.mobile", 1.45))
		await _wait_frames(3)
		MobileTouchOverlay._pad_left = 85.0
		MobileTouchOverlay._pad_right = 65.0
		MobileTouchOverlay._pad_bottom = 54.0

	# --- Phase 1: Fresh save descends from Red Iron Town lift into Shaft #3 ---
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	GameState.flags.prologue_won = true
	GameState.flags.town_arrived = true
	GameState.flags.baldo_met = true
	GameState.flags.lamp_note_workshop = true
	GameState.begin_depths_run("lift", "explore", true)
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_depths.tscn")
	_scene = await _arrive("act1_red_iron_depths")
	if not _scene:
		return
	_hero = _scene.get_node("Party/HeroAsh")
	var ctrl: RedIronDepthsController = _scene.get_node("RedIronDepthsController")
	await _wait_frames(28)

	if not _check(not DepthsBuilder.is_bridge_lowered() and not DepthsBuilder.is_pump_drained() and not DepthsBuilder.is_shift_office_open(), "initial locked state"):
		return
	if not _check(not DepthsBuilder.is_walkable(Vector3(4.0, 0.85, 0.0)), "broken bridge blocks walk"):
		return
	if not _check(not DepthsBuilder.is_walkable(Vector3(1.2, 0.0, 6.5)), "flooded west pump blocks walk"):
		return
	await _shot("01_entry_fork.png")

	# --- Phase 2: Upper North Catwalk -> push cart -> West Vent Gallery (Tom's mark, vein anti-farm, ladder) ---
	await _goto_poi(ctrl, "mine_cart")
	await _key(KEY_F)
	await _wait_frames(18)
	if not _check(bool(GameState.ensure_depths_state().patrol_diverted), "cart diverted patrol"):
		return

	await _goto_poi(ctrl, "tom_mark")
	var gold_before_mark := GameState.gold
	await _key(KEY_F)
	await _wait_frames(12)
	if not _check(bool(GameState.ensure_depths_state().tom_mark_seen) and GameState.gold == gold_before_mark + 40, "tom mark first reward"):
		return
	await _key(KEY_F)
	await _wait_frames(8)
	if not _check(GameState.gold == gold_before_mark + 40, "tom mark no duplicate reward"):
		return

	await _goto_poi(ctrl, "vent_vein")
	var iron_before := GameState.get_item_count("star_iron")
	await _key(KEY_F)
	await _wait_frames(12)
	if not _check(GameState.get_item_count("star_iron") == iron_before + 2 and GameState.has_harvested_depths_node("vent_vein"), "vent vein harvested"):
		return
	# The same key now targets a different landmark after harvesting. Test
	# duplicate rewards at the inventory boundary without entering a battle.
	if not _check(ctrl._nearest_poi != "vent_vein", "spent vein yields focus"):
		return
	var duplicate := GameState.harvest_depths_node("vent_vein", {"star_iron": 2})
	if not _check(duplicate.is_empty() and GameState.get_item_count("star_iron") == iron_before + 2, "vent vein anti-farm same run"):
		return

	await _goto_poi(ctrl, "vent_ladder")
	await _key(KEY_F)
	await _wait_frames(12)
	if not _check(DepthsBuilder.is_vent_ladder_dropped() and DepthsBuilder.is_walkable(Vector3(13.4, 1.25, -4.0)), "vent ladder shortcut unlocked"):
		return
	await _shot("02_north_vent.png")

	# --- Phase 3: Lower Flooded Pump Room -> drain valve -> water drops -> vein & one-time chest ---
	await _goto_poi(ctrl, "pump_valve")
	await _shot("03_pump_flooded.png")
	await _key(KEY_F)
	await _wait_frames(46)
	if not _check(DepthsBuilder.is_pump_drained() and DepthsBuilder.is_walkable(Vector3(1.2, 0.0, 6.5)), "pump drained opens west rails"):
		return
	await _goto_poi(ctrl, "pump_vein")
	await _shot("04_pump_drained.png")
	await _key(KEY_F)
	await _wait_frames(10)
	if not _check(GameState.get_item_count("star_iron") == iron_before + 4, "pump vein harvested"):
		return
	await _goto_poi(ctrl, "tool_chest")
	var vials_before := GameState.get_item_count("stardew_vial")
	var gold_before_chest := GameState.gold
	await _key(KEY_F)
	await _wait_frames(12)
	if not _check(GameState.get_item_count("stardew_vial") == vials_before + 1 and GameState.gold == gold_before_chest + 120, "tool chest opened once"):
		return
	await _key(KEY_F)
	await _wait_frames(8)
	if not _check(GameState.gold == gold_before_chest + 120, "tool chest no duplicate"):
		return

	# --- Phase 4: Twin-Cage Lookout -> lower drawbridge -> anti-misclick prep card + Esc cancel ---
	await _goto_poi(ctrl, "bridge_wheel")
	await _key(KEY_F)
	await _wait_frames(42)
	if not _check(DepthsBuilder.is_bridge_lowered() and DepthsBuilder.is_walkable(Vector3(4.2, 0.85, 0.0)), "drawbridge lowered"):
		return
	await _shot("05_bridge_lowered.png")

	await _goto_poi(ctrl, "cage_gate")
	await _key(KEY_F)
	await _wait_frames(3)
	var prep: BossPrepOverlay = ctrl._prep_card
	if not _check(prep.visible and GameState.exploration_blocked(), "cage prep card open"):
		return
	if not _check(get_viewport().gui_get_focus_owner() == prep.btn_prep, "default focus on safe PrepButton"):
		return
	# Anti-misclick: immediately pressing enter button while debounce active must NOT launch battle
	if not _check(not prep.is_armed(), "debounce active right after open"):
		return
	prep.btn_enter.pressed.emit()
	await _wait_frames(4)
	if not _check(prep.visible and get_tree().current_scene == _scene, "debounce blocked accidental launch"):
		return
	if not _assert_buttons_safe(prep, "cage_prep"):
		return
	await _wait_frames(14)
	if not _check(prep._entry == "north" and not prep._routes[1].disabled, "both entries available"): return
	await _tap_control(prep._routes[1])
	await _wait_frames(4)
	if not _check(prep._entry == "south" and prep._support_lbl.text.contains("两格") and prep.visible, "change route without entering"): return
	await _shot("06_cage_prep_card.png")
	await _key(KEY_ESCAPE)
	await _wait_frames(8)
	if not _check(not prep.visible and not GameState.exploration_blocked() and _hero.input_enabled, "escape cancelled prep cleanly"):
		return

	if not _check(GameState.depths_state.rescue_entry.is_empty(), "cancel keeps previous choice"): return
	# --- Phase 5: Post-rescue Shift Office unlocked + Town Lift Destination Choice ---
	GameState.flags.mine_cleared = true
	GameState.flags.mine_early_crews = 2
	GameState.party.baldo.recruited = true
	GameState.set_item_count("molten_core", 1)
	GameState.gold = 300
	# Verify Town Lift offers Shift Office shortcut
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
	_scene = await _arrive("act1_red_iron_town")
	if not _scene:
		return
	_hero = _scene.get_node("Party/HeroAsh")
	var town = _scene.get_node("TownNpcController")
	await _wait_frames(22)
	_hero.travel_to_landmark(RedIronTownBuilder.LIFT_LANDING)
	await _wait_frames(16)
	await _key(KEY_F)
	await _wait_frames(14)
	var lift_choice: Control = town._ui_layer.get_node_or_null("LiftChoiceOverlay")
	if not _check(lift_choice != null and lift_choice.visible, "post-rescue lift choice shown"):
		return
	await _shot("07_lift_choice.png")
	var btn_shift: Button = lift_choice.find_child("LiftShiftOffice", true, false) as Button
	if not _check(btn_shift != null, "lift shift office button exists"):
		return
	await _tap_control(btn_shift)
	_scene = await _arrive("act1_red_iron_depths")
	if not _scene:
		return
	_hero = _scene.get_node("Party/HeroAsh")
	ctrl = _scene.get_node("RedIronDepthsController")
	await _wait_frames(24)
	if not _check(DepthsBuilder.is_in_safe_zone(_hero.global_position), "arrived inside Shift Office safe zone"):
		return
	await _shot("08_shift_office.png")

	# --- Phase 6: Interactive Checkpoint (Rest+Save, Craft Molten Ward) & Star-Iron Forge ---
	GameState.party.ash.cur_hp = 40
	GameState.party.ash.cur_sp = 1
	await _goto_poi(ctrl, "shift_checkpoint")
	await _key(KEY_F)
	await _wait_frames(12)
	var cp_menu: CheckpointMenuOverlay = ctrl._cp_menu
	if not _check(cp_menu.visible and GameState.exploration_blocked(), "checkpoint menu opened"):
		return
	if not _assert_buttons_safe(cp_menu, "checkpoint_menu"):
		return
	await _tap_control(cp_menu.btn_rest)
	await _wait_frames(10)
	if not _check(int(GameState.party.ash.cur_hp) == GameState.get_hero_max_hp("ash") and int(GameState.party.ash.cur_sp) == 4, "rest restored HP and SP"):
		return
	if not _check(FileAccess.file_exists(GameState.SAVE_PATH), "manual save written at checkpoint"):
		return
	# Craft unique Molten Ward relic from 1 molten_core + 2 star_iron
	var iron_before_craft := GameState.get_item_count("star_iron")
	await _tap_control(cp_menu.btn_craft_molten)
	await _wait_frames(10)
	if not _check("rel_molten_ward" in GameState.owned_equipment and GameState.get_item_count("molten_core") == 0 and GameState.get_item_count("star_iron") == iron_before_craft - 2 and cp_menu.btn_craft_molten.disabled, "molten ward crafted once"):
		return
	await _shot("09_checkpoint_menu.png")
	await _tap_control(cp_menu.btn_gear)
	await _wait_frames(16)
	if not _check(PartyMenuOverlay._is_open and PartyMenuOverlay._active_tab == "equip", "opened party equip from checkpoint"):
		return
	var iron_forge_btn: Button = PartyMenuOverlay._page.find_child("IronForge_ash", true, false) as Button
	if not _check(iron_forge_btn != null and not iron_forge_btn.disabled, "star-iron forge button available"):
		return
	await _shot("10_iron_forge.png")
	var gold_pre_iron := GameState.gold
	var iron_pre_iron := GameState.get_item_count("star_iron")
	await _tap_control(iron_forge_btn)
	await _wait_frames(12)
	if not _check(GameState.party.ash.weapon_level == 1 and GameState.gold == gold_pre_iron - 50 and GameState.get_item_count("star_iron") == iron_pre_iron - 1, "star-iron forge saved 50 gold"):
		return
	await _key(KEY_ESCAPE)
	await _wait_frames(10)

	# --- Phase 7: Kain Furnace Gate Prep Card -> Confirm -> Defeat -> Retreat to Shift Office Gate ---
	# First harvest Caldera low-tide ore vein to prove retreat keeps pre-battle materials & does NOT re-spawn same run
	ctrl._lava_cycle = 0.2
	await _goto_poi(ctrl, "caldera_vein")
	ctrl._lava_cycle = 0.2
	ctrl._lava_high = false
	var iron_before_caldera := GameState.get_item_count("star_iron")
	await _key(KEY_F)
	await _wait_frames(10)
	if not _check(GameState.get_item_count("star_iron") == iron_before_caldera + 2 and GameState.has_harvested_depths_node("caldera_vein"), "caldera vein harvested"):
		return
	# Verify high-tide lava pushes hero onto North safe ridge; Molten Ward prevents burn damage
	GameState.equip_item("ash", "rel_molten_ward")
	var hp_before_tide := int(GameState.party.ash.cur_hp)
	ctrl._lava_cycle = 5.6
	ctrl._lava_burn_cd = 0.0
	await _wait_frames(6)
	if not _check(_hero.global_position.z <= 13.5 and int(GameState.party.ash.cur_hp) == hp_before_tide, "high tide bounced to safe ridge with molten ward protection"):
		return

	await _goto_poi(ctrl, "colossus_gate")
	await _shot("12_caldera_colossus.png")

	await _goto_poi(ctrl, "furnace_gate")
	await _key(KEY_F)
	await _wait_frames(18)
	prep = ctrl._prep_card
	if not _check(prep.visible and prep.is_armed() and prep._support_lbl.text.contains("2 次"), "kain prep shows 2 crew calls"):
		return
	await _shot("11_kain_prep_card.png")
	var purse_pre_boss := GameState.gold
	var iron_pre_boss := GameState.get_item_count("star_iron")
	await _tap_control(prep.btn_enter)
	_scene = await _arrive("act1_furnace_boss")
	if not _scene:
		return
	var boss_mgr = _scene.get_node("FurnaceBossManager")
	_story = _scene.get_node("StoryDialogueManager")
	if not await _advance_until(func(): return boss_mgr.state == 2, "kain battle ready"):
		return
	# Inject defeat -> click Retreat to Gate ("退回门前")
	for u in boss_mgr._units:
		if u.team == "player":
			u.hp = 0
			u.alive = false
			u.node.hide()
	boss_mgr._check_battle_end()
	await _wait_frames(10)
	var retry_panel = boss_mgr._ui_layer.get_node_or_null("WorksRetry")
	if not _check(retry_panel != null and retry_panel.retreat.text == "退回门前", "retry shows retreat to gate"):
		return
	await _tap_control(retry_panel.retreat)
	_scene = await _arrive("act1_red_iron_depths")
	if not _scene:
		return
	_hero = _scene.get_node("Party/HeroAsh")
	await _wait_frames(22)
	if not _check(DepthsBuilder.is_in_safe_zone(_hero.global_position), "retreated cleanly to Shift Office gate"):
		return
	if not _check(GameState.gold == purse_pre_boss and GameState.get_item_count("star_iron") == iron_pre_boss and not GameState.flags.act1_boss_cleared, "retreat kept pre-battle loot and granted no unearned boss reward"):
		return
	if not _check(GameState.has_harvested_depths_node("caldera_vein"), "retreat did NOT respawn harvested vein"):
		return

	# --- Phase 8: Save reload keeps same-run anti-farm; explicit new run resets nodes; trial does not pollute main ---
	if not _check(GameState.save_game() and GameState.load_game(), "save/load roundtrip"):
		return
	if not _check(GameState.has_harvested_depths_node("caldera_vein") and DepthsBuilder.is_bridge_lowered(), "reload preserved anti-farm & shortcuts"):
		return
	var main_run_id := int(GameState.ensure_depths_state().run_id)
	GameState.begin_depths_run("lift", "explore", true)
	if not _check(int(GameState.ensure_depths_state().run_id) == main_run_id + 1 and not GameState.has_harvested_depths_node("caldera_vein") and DepthsBuilder.is_bridge_lowered(), "new explicit run resets veins while keeping permanent shortcuts"):
		return
	# Verify trial session isolation
	GameState.save_game()
	GameState.enter_trial_session()
	if not _check(GameState.trial_session, "entered isolated trial"):
		return
	GameState.trial_session = false
	if not _check(GameState.load_game() and DepthsBuilder.is_bridge_lowered() and bool(GameState.flags.mine_cleared), "trial did not corrupt main campaign"):
		return

	print("DEPTHS_DONE checks=", checks, " failures=", _failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	BgmManager.release_audio()
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
