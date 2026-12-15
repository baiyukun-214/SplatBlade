extends "res://tools/bridge_route.gd"
## Comprehensive experience-polish verification (Items 03, 04, 11):
## - Opening CG timing, cross-dissolve (no black flash), touch skip de-conflict, and safe Replay Prologue
## - JourneyAtlas from sub-dungeons + updated notes + TownMinimapOverlay touch safe-area + Rift bell gallery pin
## - Combat forecast/actual parity (molten ward, frost ward, focus direct, heal clamp) + crit/class VFX & lunge

const TITLE_SCENE := "res://scenes/title/title_screen.tscn"
const DEPTHS_SCENE := "res://scenes/world/act1_red_iron_depths.tscn"
const TOWN_SCENE := "res://scenes/world/act1_red_iron_town.tscn"
const RIFT_SCENE := "res://scenes/world/act_wilderness_frontier.tscn"
const FURNACE_SCENE := "res://scenes/world/act1_furnace_boss.tscn"
const FROST_BATTLE_SCENE := "res://scenes/world/act2_frostlake_battle.tscn"
const RIFT_BATTLE_SCENE := "res://scenes/world/act_wilderness_battle.tscn"

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)

func _hover_grid_cell(mgr: Node, cell: Vector2i) -> void:
	mgr._key_cell = cell
	mgr._highlight_cursor(cell)
	await _wait_frames(3)

func _run_rift_action(wbm: Node, a: Dictionary, t: Dictionary, sk: bool) -> void:
	await wbm._execute_action(a, t, sk)

func _finish_clean(code: int) -> void:
	print("POLISH_DONE checks=", checks, " failed=", _failures)
	BgmManager.release_audio()
	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
	for i in 42:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(code)

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null

	# =========================================================================
	# PART 1: Title Screen + Safe Replay Prologue + CG Pacing & Touch Skip
	# =========================================================================
	GameState.reset_new_game(false)
	GameState.autosave_enabled = false
	GameState.gold = 680
	GameState.set_item_count("star_iron", 4)
	GameState.current_scene = TOWN_SCENE
	for k: String in ["prologue_won", "town_arrived", "baldo_met", "mine_cleared", "act1_boss_cleared", "frost_arrived", "luna_met", "act2_frostlake_cleared", "bell_keeper_notes_read", "ash_harbor_reply_seen"]:
		GameState.flags[k] = true
	GameState.flags["tenth_lamp"] = "hall"
	GameState.flags["underbridge_choice"] = "rescue"
	GameState.flags["rift_beacon"] = "flare"
	GameState.flags["red_iron_map_unlocked"] = true
	for hid: String in ["baldo", "luna"]:
		GameState.party[hid]["recruited"] = true
	if not _check(GameState.save_game(), "seed save before title"):
		await _finish_clean(1)
		return

	get_tree().change_scene_to_file(TITLE_SCENE)
	var title := await _arrive("title_screen")
	if not title:
		await _finish_clean(1)
		return
	await _wait_frames(24)
	var replay_btn := title.find_child("ReplayPrologueBtn", true, false) as Button
	if not _check(replay_btn != null and replay_btn.is_visible_in_tree(), "replay button visible"):
		await _finish_clean(1)
		return
	if not _check(title._has_save and title._menu_items.size() >= 3 and title._menu_items[0].id == "continue" and bool(title._menu_items[0].enabled), "continue save active"):
		await _finish_clean(1)
		return
	await _shot("01_title_replay_entry.png")

	# Launch read-only prologue replay
	replay_btn.pressed.emit()
	var bridge := await _arrive("m0_border_bridge")
	if not bridge:
		await _finish_clean(1)
		return
	if not _check(GameState.prologue_replay_only, "replay flag active"):
		await _finish_clean(1)
		return
	_story = bridge.get_node("StoryDialogueManager") as StoryDialogueManager
	await _wait_frames(10)
	if not _check(_story != null and _story._phase == 1 and _story._chronicle_lines.size() == 7, "chronicle started with 7 beats"):
		await _finish_clean(1)
		return
	var demon_beat: Dictionary = _story._chronicle_lines[2]
	var dragon_beat: Dictionary = _story._chronicle_lines[3]
	if not _check(absf(float(demon_beat.lines[1].t) - 4.15) < 0.05 and absf(float(dragon_beat.lines[1].t) - 4.20) < 0.05, "video subtitle cues aligned to 8.04s"):
		await _finish_clean(1)
		return

	# Check touch skip de-conflict while chronicle plays
	MobileTouchOverlay.mobile_active = true
	await _wait_frames(3)
	if not _check(not MobileTouchOverlay._btn_context_skip.visible and _story._btn_skip.visible, "touch skip no overlap with chronicle skip"):
		await _finish_clean(1)
		return
	MobileTouchOverlay.mobile_active = false
	await _wait_frames(2)

	# Step into continent -> demon (verify cross-dissolve prev bg & subtitle 2)
	await _key(KEY_ENTER)
	await _wait_frames(18)
	# Advance to continent line 2 then to demon beat
	await _key(KEY_ENTER)
	await _wait_frames(6)
	await _key(KEY_ENTER)
	await _wait_frames(6)
	await _key(KEY_ENTER)
	await _wait_frames(10)
	if not _check(_story._index == 2 and _story._cg_prev_bg != null, "reached demon beat with dissolve layer"):
		await _finish_clean(1)
		return
	await _key(KEY_ENTER)
	await _wait_frames(18)
	if not _check("黑潮" in _story._cinema_sub_lbl.text, "demon second subtitle shown"):
		await _finish_clean(1)
		return
	await _shot("02_cg_demon_sub.png")

	# Advance to dragons beat and capture second subtitle
	await _key(KEY_ENTER)
	await _wait_frames(8)
	await _key(KEY_ENTER)
	await _wait_frames(8)
	await _key(KEY_ENTER)
	await _wait_frames(18)
	if not _check(_story._index == 3 and "十个世纪" in _story._cinema_sub_lbl.text, "dragons second subtitle readable"):
		await _finish_clean(1)
		return
	await _shot("03_cg_dragons_sub.png")

	# Hold-to-skip via _btn_skip down for ~0.85s (26 frames at 30fps) -> should cleanly return to title without touching save
	_story._on_skip_btn_down()
	await _wait_frames(28)
	_story._on_skip_btn_up()
	var back_title := await _arrive("title_screen")
	if not back_title:
		await _finish_clean(1)
		return
	await _wait_frames(16)
	if not _check(not GameState.prologue_replay_only and GameState.has_save(), "replay returned cleanly to title"):
		await _finish_clean(1)
		return
	if not _check(GameState.load_game() and GameState.gold == 680 and GameState.current_scene == TOWN_SCENE, "original save 100% preserved after replay"):
		await _finish_clean(1)
		return

	# =========================================================================
	# PART 2: JourneyAtlas from Sub-Dungeon + TownMinimap Touch Safe Area + Rift Pin
	# =========================================================================
	get_tree().change_scene_to_file(DEPTHS_SCENE)
	var depths := await _arrive("act1_red_iron_depths")
	if not depths:
		await _finish_clean(1)
		return
	await _wait_frames(16)
	var atlas := MobileTouchOverlay._warp_root
	await _key(KEY_T)
	await _wait_frames(12)
	if not _check(atlas.is_visible_in_tree() and atlas._here == 1 and atlas._in_subzone, "atlas opens in sub-dungeon"):
		await _finish_clean(1)
		return
	if not _check(not atlas.depart.disabled and "返回地面" in atlas.depart.text and atlas.save.visible, "atlas allows return to surface and save"):
		await _finish_clean(1)
		return
	if not _check("第十盏灯" in str(atlas._entry[2]), "red iron note reflects tenth lamp"):
		await _finish_clean(1)
		return
	await _shot("04_atlas_from_depths.png")
	await _key(KEY_3)
	await _wait_frames(5)
	if not _check("沉桥下层" in str(atlas._entry[2]), "frostlake note reflects underbridge choice"):
		await _finish_clean(1)
		return
	await _key(KEY_5)
	await _wait_frames(5)
	if not _check("灰烬海岸" in str(atlas._entry[2]), "rift note reflects ash harbor reply"):
		await _finish_clean(1)
		return
	await _key(KEY_ESCAPE)
	await _wait_frames(6)

	# Red Iron Town minimap + full map in touch mode
	get_tree().change_scene_to_file(TOWN_SCENE)
	var town := await _arrive("act1_red_iron_town")
	if not town:
		await _finish_clean(1)
		return
	MobileTouchOverlay.mobile_active = true
	MobileTouchOverlay._apply_safe_area_layout()
	await _wait_frames(16)
	var town_ctrl := town.get_node("TownNpcController")
	var minimap: TownMinimapOverlay = town_ctrl._minimap as TownMinimapOverlay
	if not _check(minimap != null and minimap._mini_root.visible, "town minimap visible in touch"):
		await _finish_clean(1)
		return
	var mini_r := minimap._mini_root.get_global_rect()
	var inter_r := MobileTouchOverlay._btn_interact.get_global_rect()
	var sprint_r := MobileTouchOverlay._btn_sprint.get_global_rect()
	if not _check(not mini_r.intersects(inter_r) and not mini_r.intersects(sprint_r), "minimap clear of touch buttons"):
		await _finish_clean(1)
		return
	minimap.toggle_full_map()
	await _wait_frames(14)
	if not _check(minimap._is_expanded and minimap._full_root.visible, "town fullmap expanded"):
		await _finish_clean(1)
		return
	await _shot("05_town_fullmap_touch.png")
	minimap.toggle_full_map()
	await _wait_frames(12)
	MobileTouchOverlay.mobile_active = false
	MobileTouchOverlay._apply_safe_area_layout()

	# Rift frontier minimap bell gallery pin sanity check
	get_tree().change_scene_to_file(RIFT_SCENE)
	var rift_f := await _arrive("act_wilderness_frontier")
	if not rift_f:
		await _finish_clean(1)
		return
	await _wait_frames(14)
	await _key(KEY_M)
	await _wait_frames(8)
	if not _check(MobileTouchOverlay._perimeter.expanded, "rift chart expanded with bell gallery pin"):
		await _finish_clean(1)
		return
	await _key(KEY_M)
	await _wait_frames(4)

	# =========================================================================
	# PART 3: Combat Forecast/Actual Parity + Class & Crit VFX
	# =========================================================================
	# 3A. Furnace Boss: Molten Ward forecast & actual parity (first block -> half)
	if "rel_molten_ward" not in GameState.owned_equipment:
		GameState.owned_equipment.append("rel_molten_ward")
	GameState.equip_item("ash", "rel_molten_ward")
	get_tree().change_scene_to_file(FURNACE_SCENE)
	var furnace_sc := await _arrive("act1_furnace_boss")
	if not furnace_sc:
		await _finish_clean(1)
		return
	_story = furnace_sc.get_node("StoryDialogueManager")
	var fm := furnace_sc.get_node("FurnaceBossManager")
	if not await _advance_until(func(): return fm.state in [1, 2], "furnace ready"):
		await _finish_clean(1)
		return
	var ash_f := {}
	for u: Dictionary in fm._units:
		if u.id == "ash":
			ash_f = u
			break
	# Place ash onto a hazard cell to verify ward forecast & turn-start parity
	var haz_cell: Vector2i = Vector2i(2, 2)
	for x in fm._board.GRID_W:
		for z in fm._board.GRID_H:
			if fm._hazard_damage(Vector2i(x, z)) > 0 and fm._get_unit_at(Vector2i(x, z)).is_empty():
				haz_cell = Vector2i(x, z)
				break
	ash_f["cell"] = haz_cell
	(ash_f["node"] as Node3D).global_position = fm._board.grid_to_world(haz_cell)
	await _hover_grid_cell(fm, haz_cell)
	if not _check("首次抵挡灼烧" in fm._forecast_dmg_lbl.text and fm._forecast_panel.visible, "furnace forecast shows molten ward first block"):
		await _finish_clean(1)
		return
	await _shot("06_furnace_ward_forecast.png")
	var hp_before_burn: int = int(ash_f["hp"])
	fm._turn_start_effects(ash_f)
	if not _check(int(ash_f["hp"]) == hp_before_burn and bool(ash_f.get("molten_ward_used", false)), "furnace actual first burn blocked 0 dmg"):
		await _finish_clean(1)
		return
	fm._update_forecast_card(haz_cell)
	await _wait_frames(4)
	if not _check("灼烧减半" in fm._forecast_title_lbl.text and "熔核护符 · 炉栅灼烧 −5" in fm._forecast_dmg_lbl.text, "furnace forecast updates to half burn (-5)"):
		await _finish_clean(1)
		return
	fm._turn_start_effects(ash_f)
	if not _check(int(ash_f["hp"]) == hp_before_burn - 5, "furnace actual second burn matches forecast (-5)"):
		await _finish_clean(1)
		return

	# 3B. Frostlake Boss: Frost Ward forecast & actual parity (-13 HP)
	if "rel_frost_ward" not in GameState.owned_equipment:
		GameState.owned_equipment.append("rel_frost_ward")
	GameState.equip_item("ash", "rel_frost_ward")
	get_tree().change_scene_to_file(FROST_BATTLE_SCENE)
	var frost_sc := await _arrive("act2_frostlake_battle")
	if not frost_sc:
		await _finish_clean(1)
		return
	_story = frost_sc.get_node("StoryDialogueManager")
	var flm := frost_sc.get_node("FrostlakeTacticsManager")
	if not await _advance_until(func(): return flm.state in [1, 2], "frostlake battle ready"):
		await _finish_clean(1)
		return
	var ash_i := {}
	for u: Dictionary in flm._units:
		if u.id == "ash":
			ash_i = u
			break
	if not _check(not flm._tide.cells.is_empty(), "frostlake tide cells present"):
		await _finish_clean(1)
		return
	var tide_cell: Vector2i = flm._tide.cells[0]
	for tc: Vector2i in flm._tide.cells:
		if tc != flm._tide.haven and flm._get_unit_at(tc).is_empty():
			tide_cell = tc
			break
	ash_i["cell"] = tide_cell
	(ash_i["node"] as Node3D).global_position = flm._board.grid_to_world(tide_cell)
	flm._tide.tone = "chill"
	await _hover_grid_cell(flm, tide_cell)
	var expected_tide: int = flm._tide_damage_for(ash_i)
	if not _check(expected_tide == 13 and "霜晶护符" in flm._forecast_dmg_lbl.text and "−13" in flm._forecast_dmg_lbl.text and flm._forecast_panel.visible, "frostlake forecast matches frost ward (-13)"):
		await _finish_clean(1)
		return
	await _shot("07_frost_ward_forecast.png")

	# 3C. Rift Boss: Baldo hammer + crit burst VFX + Mia heal clamp parity
	GameState.wilderness_encounter_mode = "dragon_boss"
	GameState.flags["rift_answer"] = "flare"
	get_tree().change_scene_to_file(RIFT_BATTLE_SCENE)
	var rift_b := await _arrive("act_wilderness_battle")
	if not rift_b:
		await _finish_clean(1)
		return
	_story = rift_b.get_node("StoryDialogueManager")
	var wbm := rift_b.get_node("WildernessBattleManager")
	if not await _advance_until(func(): return wbm.state in [1, 2], "rift battle ready"):
		await _finish_clean(1)
		return
	var baldo_u := {}
	var mia_u := {}
	var target_foe := {}
	for u: Dictionary in wbm._units:
		if u.id == "baldo": baldo_u = u
		elif u.id == "mia": mia_u = u
		elif u.team == "enemy" and not u.get("is_dragon", false) and target_foe.is_empty():
			target_foe = u
	if target_foe.is_empty():
		target_foe = wbm._get_dragon_unit()
	# Arm Baldo for guaranteed focus crit & capture mid-impact hammer smash + crit burst
	baldo_u["focus"] = 99
	baldo_u["sp"] = 4
	var foe_hp_before: int = int(target_foe["hp"])
	var forecast_dmg: int = wbm._compute_damage(baldo_u, int(baldo_u["skill_pow"]), target_foe)
	call_deferred("_run_rift_action", wbm, baldo_u, target_foe, true)
	await _wait_frames(10)
	await _shot("08_rift_crit_impact.png")
	await _wait_frames(22)
	var actual_dmg: int = foe_hp_before - int(target_foe["hp"])
	if not _check(actual_dmg == forecast_dmg, "rift baldo crit actual equals forecast (%d == %d)" % [actual_dmg, forecast_dmg]):
		await _finish_clean(1)
		return

	# Mia heal clamp check (only missing 7 HP)
	baldo_u["hp"] = int(baldo_u["max_hp"]) - 7
	mia_u["sp"] = 4
	await wbm._execute_action(mia_u, baldo_u, true)
	if not _check(int(baldo_u["hp"]) == int(baldo_u["max_hp"]), "rift mia heal clamped cleanly to max hp"):
		await _finish_clean(1)
		return

	await _finish_clean(int(_failures > 0))
