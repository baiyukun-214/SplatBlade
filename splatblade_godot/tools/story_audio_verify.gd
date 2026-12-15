extends "res://tools/bridge_route.gd"

## Isolated verification for Stage C (Items 05 & 08):
## - Item 05: Ash Harbor beacon followup in Red Iron Town (both "flare" and "lantern" branches),
##   zero duplicate reward on revisit, Frostlake Torin/Luna revisit dialogue, PartyJournal unlock,
##   side-quest / legacy save (pre-depths_state) safe load & anti-duplicate checks.
## - Item 08: All WAV tracks >= 30s with LOOP_FORWARD, per-track loudness trim calibration,
##   rapid crossfade switching & mute toggle stability, clean BgmManager/SfxManager exit release.

const Journal := preload("res://scripts/PartyJournal.gd")

func _process(delta: float) -> void:
	if not _headless and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, delta)

func _open_scene(path: String, stem: String) -> Node:
	get_tree().change_scene_to_file(path)
	_scene = await _arrive(stem)
	if _scene == null:
		return null
	_hero = _scene.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	return _scene

func _has_journal(hero_id: String, title_sub: String, body_sub: String = "") -> bool:
	for entry: Dictionary in Journal.entries(hero_id):
		if str(entry.get("title", "")).contains(title_sub):
			if body_sub.is_empty() or str(entry.get("body", "")).contains(body_sub):
				return true
	return false

func _find_npc(npcs: Array, id: String) -> Dictionary:
	for n: Dictionary in npcs:
		if str(n.get("id", "")) == id:
			return n
	return {}

func _ready() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("SplatSteamAudit_"):
		get_tree().quit(4)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	await _wait_frames(2)
	get_tree().current_scene = null

	# =====================================================================
	# PART 1: Item 05 - Ash Harbor Followup ("flare" branch) + Revisit Guard
	# =====================================================================
	GameState.reset_new_game(false)
	GameState.autosave_enabled = true
	for k: String in ["prologue_won", "town_arrived", "baldo_met", "mine_cleared", "act1_boss_cleared",
			"frost_arrived", "luna_met", "act2_frostlake_cleared", "lake_note_claimed",
			"rift_aligned", "wild_dragon_defeated"]:
		GameState.flags[k] = true
	GameState.flags["rift_answer"] = "flare"
	GameState.flags["rift_beacon"] = "flare"
	for hid: String in GameState.party:
		GameState.party[hid].recruited = true
		GameState.party[hid].level = 4

	var town := await _open_scene("res://scenes/world/act1_red_iron_town.tscn", "act1_red_iron_town")
	if town == null: return
	var tctrl := town.get_node("TownNpcController") as TownNpcController
	_story = town.get_node("StoryDialogueManager")
	var baldo := _find_npc(tctrl._npcs, "baldo")
	if not _check(not baldo.is_empty(), "found Baldo in Red Iron Town"): return

	var iron0 := GameState.get_item_count("star_iron")
	var scale0 := GameState.get_item_count("dragon_scale")
	var gold0 := GameState.gold

	# Trigger flare followup conversation and advance dialogue cleanly
	tctrl._start_npc_dialogue(baldo)
	await _wait_frames(14)
	await _shot("01_ash_harbor_flare.png")
	if not await _advance_until(func(): return GameState.flags.has("ash_harbor_followup") and not tctrl._talking, "flare followup finished"): return
	await _wait_frames(8)

	if not _check(str(GameState.flags.get("ash_harbor_followup", "")) == "flare", "flare followup flag recorded"): return
	if not _check(GameState.get_item_count("star_iron") == iron0 + 2 and GameState.get_item_count("dragon_scale") == scale0 + 1 and GameState.gold == gold0 + 180, "flare followup granted exact rewards"): return
	for hid: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if not _check(_has_journal(hid, "灰烬海岸 · 旧识回信"), "flare journal unlocked for " + hid): return
	if not _check(_has_journal("ash", "灰烬海岸 · 旧识回信", "冷凿"), "flare journal body matches flare branch"): return

	# Revisit Baldo -> strictly 0 duplicate rewards
	tctrl._start_npc_dialogue(baldo)
	await _wait_frames(10)
	if not _check(GameState.get_item_count("star_iron") == iron0 + 2 and GameState.get_item_count("dragon_scale") == scale0 + 1 and GameState.gold == gold0 + 180, "revisit Baldo grants 0 duplicate rewards"): return
	if not _check(tctrl._field.notice.visible, "revisit Baldo shows warm revisit bark"): return

	# =====================================================================
	# PART 2: Item 05 - Ash Harbor Followup ("lantern" branch) + Frostlake Revisit
	# =====================================================================
	GameState.flags.erase("ash_harbor_followup")
	GameState.flags["rift_answer"] = "lantern"
	GameState.flags["rift_beacon"] = "lantern"
	var vial0 := GameState.get_item_count("stardew_vial")
	var fcore0 := GameState.get_item_count("frost_core")
	var scale1 := GameState.get_item_count("dragon_scale")
	var gold1 := GameState.gold

	tctrl._start_npc_dialogue(baldo)
	await _wait_frames(14)
	await _shot("02_ash_harbor_lantern.png")
	if not await _advance_until(func(): return GameState.flags.has("ash_harbor_followup") and not tctrl._talking, "lantern followup finished"): return
	await _wait_frames(8)

	if not _check(str(GameState.flags.get("ash_harbor_followup", "")) == "lantern", "lantern followup flag recorded"): return
	if not _check(GameState.get_item_count("stardew_vial") == vial0 + 2 and GameState.get_item_count("frost_core") == fcore0 + 1 and GameState.get_item_count("dragon_scale") == scale1 + 1 and GameState.gold == gold1 + 180, "lantern followup granted exact rewards"): return
	if not _check(_has_journal("ash", "灰烬海岸 · 旧识回信", "小船"), "lantern journal body matches lantern branch"): return

	# Side quest idempotency check
	GameState.quests["sq_valve"]["status"] = "ready"
	var g_sq0 := GameState.gold
	GameState.complete_side_quest("sq_valve")
	var g_sq1 := GameState.gold
	GameState.complete_side_quest("sq_valve")
	if not _check(g_sq1 > g_sq0 and GameState.gold == g_sq1, "complete_side_quest blocks duplicate payout"): return

	# Frostlake revisit: Torin & Luna react to Ash Harbor without re-playing intro or duplicating rewards
	var frost := await _open_scene("res://scenes/world/act2_frostlake_village.tscn", "act2_frostlake_village")
	if frost == null: return
	var fctrl := frost.get_node("FrostlakeNpcController") as FrostlakeNpcController
	var torin := _find_npc(fctrl._npcs, "torin")
	var luna := _find_npc(fctrl._npcs, "luna")
	if not _check(not torin.is_empty() and not luna.is_empty(), "found Torin and Luna at Frostlake"): return
	fctrl._talk_to_npc(torin)
	await _wait_frames(8)
	if not _check(fctrl._field.notice.visible and not fctrl._talking, "Torin reacts to Ash Harbor beacon with short bark"): return
	fctrl._talk_to_npc(luna)
	await _wait_frames(8)
	if not _check(fctrl._field.notice.visible and not fctrl._talking, "Luna reacts to Ash Harbor followup with short bark"): return

	# =====================================================================
	# PART 3: Item 05 - Legacy R21 Save Compatibility & Migration
	# =====================================================================
	var legacy_payload := {
		"saved_at_unix": 1734100000,
		"saved_at_millis": 1734100000000,
		"saved_at_text": "12:00:00",
		"reason": "R21 Legacy Save",
		"gold": 555,
		"current_scene": "res://scenes/world/act1_red_iron_town.tscn",
		"dragon_pact_level": 1,
		"owned_equipment": ["wpn_iron_blade"],
		"materials": {"star_iron": 3, "dragon_scale": 1, "frost_core": 0},
		"bag_items": {"stardew_vial": 2},
		"flags": {
			"prologue_won": true,
			"baldo_met": true,
			"mine_cleared": true,
			"act1_boss_cleared": true,
			"chest_frost_pier": true,
			"lake_note_claimed": true,
		},
		"quests": {},
		"party": GameState.party,
	}
	var lf := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
	lf.store_string(JSON.stringify(legacy_payload))
	lf.close()
	if FileAccess.file_exists(GameState.AUTOSAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.AUTOSAVE_PATH))
	if not _check(GameState.load_game(), "loaded legacy R21 save cleanly"): return
	var dst := GameState.ensure_depths_state()
	if not _check(GameState.gold == 555 and bool(dst.get("bridge_lowered", false)) and bool(dst.get("pump_drained", false)), "legacy R21 save migrated depths shortcuts"): return
	if not _check(not bool(dst.get("frost_visited", true)) and not bool(dst.get("rift_catwalk_linked", true)), "legacy R21 save initialized Stage A defaults safely"): return

	# =====================================================================
	# PART 4: Item 08 - Audio Loops, Loudness Balance, Crossfade & Clean Exit
	# =====================================================================
	var wav_tracks := ["town", "interior", "battle", "boss_phase2", "frostlake", "wilderness", "dragon_boss"]
	for tid: String in wav_tracks:
		var stream: AudioStream = BgmManager._load_audio_stream(str(BgmManager.TRACKS[tid]))
		if not _check(stream != null, "loaded BGM track " + tid): return
		if not _check(stream.get_length() >= 30.0, "extended WAV length >= 30s for " + tid + " (got %.1fs)" % stream.get_length()): return
		if stream is AudioStreamWAV:
			if not _check((stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "LOOP_FORWARD enabled for " + tid): return

	for aid: String in ["rain_bridge", "rift_wind"]:
		var astream: AudioStream = BgmManager._load_audio_stream(str(BgmManager.AMBIENCE_TRACKS[aid]))
		if not _check(astream != null and astream.get_length() >= 30.0, "extended ambience >= 30s for " + aid): return

	# Verify loudness calibration keeps all track targets bounded cleanly
	var db_town := BgmManager.get_track_target_db("town")
	var db_int := BgmManager.get_track_target_db("interior")
	var db_val := BgmManager.get_track_target_db("dragon_boss")
	if not _check(db_int > db_town and db_val < db_town, "loudness trim compensates quiet interior and hot valhara"): return

	# Rapid crossfade switch + ambience + mute toggle stress test
	for tid: String in ["title", "town", "interior", "frostlake", "wilderness", "dragon_boss"]:
		BgmManager.play_track(tid, 0.25)
		await _wait_frames(6)
	BgmManager.start_ambience("rift_wind", 0.2)
	await _wait_frames(8)
	var m1 := BgmManager.toggle_mute()
	await _wait_frames(6)
	var m2 := BgmManager.toggle_mute()
	await _wait_frames(6)
	if not _check(m1 and not m2, "mute toggle roundtrip succeeded"): return
	BgmManager.stop_ambience(0.15)
	await _wait_frames(8)

	# Release audio cleanly & confirm zero lingering streams
	BgmManager.release_audio()
	if not _check(BgmManager._player_a.stream == null and BgmManager._player_b.stream == null and BgmManager._ambience_player.stream == null, "BgmManager released all AudioStreamPlayer streams"): return
	if not _check(BgmManager._stream_cache.is_empty() and SfxManager._hd_cache.is_empty(), "BgmManager and SfxManager caches cleared cleanly"): return

	print("STORY_AUDIO_DONE checks=", checks, " failures=", _failures)
	get_tree().current_scene.queue_free()
	await _wait_frames(8)
	for i in 35:
		OS.delay_msec(16)
		await _wait_frames(1)
	get_tree().quit(_failures)
