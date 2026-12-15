extends Node

# Global BGM & Ambience Manager Autoload for SplatBlade (碎星远征)
# - Commercial 5-bus audio architecture (Master / BGM / Ambience / SFX / UI)
# - Dual AudioStreamPlayer smooth crossfading (1.1s) + Dialogue/Opening BGM ducking
# - Independent Ambience L-Cut channel (with procedural rain+river fallback until custom OGG/WAV is dropped in)
# - Automatic scene-aware BGM routing
# - [F9] quick mute toggle + PartyMenu volume/mute controls

const TRACKS: Dictionary = {
	"opening_overture": "res://assets/audio/bgm_opening_overture.mp3",
	"title": "res://assets/audio/bgm_title_bridge.mp3",
	"town": "res://assets/audio/bgm_red_iron_town.wav",
	"interior": "res://assets/audio/bgm_town_interior.wav",
	"battle": "res://assets/audio/bgm_tactics_battle.wav",
	"boss": "res://assets/audio/bgm_boss_kain.mp3",
	"boss_phase2": "res://assets/audio/bgm_eclipse.wav",
	"frostlake": "res://assets/audio/bgm_frostlake.wav",
	"frostlake_battle": "res://assets/audio/bgm_tactics_battle.wav",
	"wilderness": "res://assets/audio/bgm_rift.wav",
	"dragon_boss": "res://assets/audio/bgm_valhara.wav",
}

const AMBIENCE_TRACKS: Dictionary = {
	"rift_wind": "res://assets/audio/amb_rift.wav",
	"rain_bridge": "res://assets/audio/amb_rain_bridge.wav",
}

const TRACK_TRIM_DB: Dictionary = {
	"opening_overture": 0.0,
	"title": 0.0,
	"town": 1.0,
	"interior": 2.6,
	"battle": 2.4,
	"boss": 0.0,
	"boss_phase2": -0.6,
	"frostlake": 0.6,
	"frostlake_battle": 2.4,
	"wilderness": 0.4,
	"dragon_boss": -1.4,
}

const AMBIENCE_TRIM_DB: Dictionary = {
	"rift_wind": 3.5,
	"rain_bridge": -3.5,
}

const SCENE_TRACK_MAP: Dictionary = {
	"title_screen.tscn": "title",
	"m0_border_bridge.tscn": "title",
	"act1_red_iron_town.tscn": "town",
	"act1_town_interior.tscn": "interior",
	"act1_red_iron_depths.tscn": "interior",
	"act1_red_iron_mine.tscn": "battle",
	"act1_furnace_boss.tscn": "boss",
	"act2_frostlake_village.tscn": "frostlake",
	"act2_frostlake_underbridge.tscn": "frostlake",
	"act2_frostlake_battle.tscn": "frostlake_battle",
	"act_wilderness_frontier.tscn": "wilderness",
	"act_rift_bell_gallery.tscn": "wilderness",
	"act_wilderness_battle.tscn": "battle",
}

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _active_is_a: bool = true
var _current_track: String = ""
var _current_ambience: String = ""
var _last_scene_file: String = ""
var _released: bool = false
var _stream_cache: Dictionary = {}
var _fade_tween: Tween
var _amb_tween: Tween
var _duck_tween: Tween

var muted: bool = false
var master_volume_db: float = -7.0
var ambience_volume_db: float = -13.0
var _bgm_duck_db: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_commercial_audio_buses()

	_player_a = AudioStreamPlayer.new()
	_player_a.bus = &"BGM"
	_player_a.volume_db = -80.0
	add_child(_player_a)

	_player_b = AudioStreamPlayer.new()
	_player_b.bus = &"BGM"
	_player_b.volume_db = -80.0
	add_child(_player_b)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = &"Ambience"
	_ambience_player.volume_db = -80.0
	add_child(_ambience_player)

	call_deferred("_sync_scene_bgm")

func release_audio() -> void:
	_released = true
	for tween: Tween in [_fade_tween, _amb_tween, _duck_tween]:
		if tween != null:
			tween.kill()
	_fade_tween = null
	_amb_tween = null
	_duck_tween = null
	for player: AudioStreamPlayer in [_player_a, _player_b, _ambience_player]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	_current_track = ""
	_current_ambience = ""
	_stream_cache.clear()
	SfxManager.clear_cache()

func _exit_tree() -> void:
	release_audio()

func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE) and is_node_ready():
		release_audio()

func _ensure_commercial_audio_buses() -> void:
	# Ensure Master limiter + BGM / Ambience / SFX / UI buses exist cleanly at runtime
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	if master_idx != -1 and AudioServer.get_bus_effect_count(master_idx) == 0:
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.threshold_db = -2.5
		AudioServer.add_bus_effect(master_idx, limiter)

	for bus_name: StringName in [&"BGM", &"Ambience", &"SFX", &"UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")

func _process(_delta: float) -> void:
	if _released:
		return
	var cur: Node = get_tree().current_scene
	if cur != null:
		var sf: String = cur.scene_file_path
		if sf != "" and sf != _last_scene_file:
			_last_scene_file = sf
			_sync_scene_bgm()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F9:
			toggle_mute()

func _sync_scene_bgm() -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		return
	var fname: String = cur.scene_file_path.get_file()
	if fname != "m0_border_bridge.tscn" and _current_ambience == "rain_bridge":
		stop_ambience(1.2)
	if fname == "m0_border_bridge.tscn" and GameState.pending_prologue_intro:
		# Let prologue_bridge.json drive the opening overture without double-switching
		return
	if fname in ["act_wilderness_frontier.tscn", "act_rift_bell_gallery.tscn"]:
		start_ambience("rift_wind",1.6)
	elif _current_ambience=="rift_wind":
		stop_ambience(.7)
	if fname=="act_wilderness_battle.tscn" and GameState.wilderness_encounter_mode=="dragon_boss":
		play_track("dragon_boss")
		return
	if SCENE_TRACK_MAP.has(fname):
		play_track(str(SCENE_TRACK_MAP[fname]))

func get_track_target_db(track_id: String) -> float:
	if muted:
		return -80.0
	return master_volume_db + float(TRACK_TRIM_DB.get(track_id, 0.0))

func get_ambience_target_db(track_id: String) -> float:
	if muted:
		return -80.0
	return ambience_volume_db + float(AMBIENCE_TRIM_DB.get(track_id, 0.0))

func play_track(track_id: String, fade_sec: float = 1.1) -> void:
	_released = false
	if not TRACKS.has(track_id):
		return
	if track_id == _current_track:
		return

	var path: String = str(TRACKS[track_id])
	var stream: AudioStream = _load_audio_stream(path)
	if stream == null and track_id == "opening_overture":
		# Graceful fallback: try WAV variant, else reuse title bridge suite until custom overture is added
		stream = _load_audio_stream("res://assets/audio/bgm_opening_overture.wav")
		if stream == null:
			path = str(TRACKS["title"])
			stream = _load_audio_stream(path)
	if stream == null:
		return

	_current_track = track_id
	var target_pitch: float = 1.03 if track_id == "frostlake_battle" else 1.0
	var target_db: float = get_track_target_db(track_id)

	var incoming: AudioStreamPlayer = _player_b if _active_is_a else _player_a
	var outgoing: AudioStreamPlayer = _player_a if _active_is_a else _player_b
	_active_is_a = not _active_is_a

	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null
	incoming.stop()
	incoming.stream = stream
	incoming.pitch_scale = target_pitch
	incoming.volume_db = -42.0 if not muted else -80.0
	incoming.play()

	var dur: float = maxf(fade_sec, 0.08)
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(incoming, "volume_db", target_db, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", -58.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_fade_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(outgoing):
				outgoing.stop()
				outgoing.stream = null
		)

func duck_bgm(duck_db: float, fade_sec: float = 0.65) -> void:
	_bgm_duck_db = duck_db
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	if bgm_idx == -1:
		return
	if _duck_tween != null:
		_duck_tween.kill()
	var start_db: float = AudioServer.get_bus_volume_db(bgm_idx)
	_duck_tween = create_tween()
	_duck_tween.tween_method(
		func(v: float) -> void: AudioServer.set_bus_volume_db(bgm_idx, v),
		start_db,
		duck_db,
		maxf(fade_sec, 0.05)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func start_ambience(track_id: String, fade_sec: float = 2.0) -> void:
	_released = false
	if track_id == "" or (track_id == _current_ambience and _ambience_player.playing):
		return
	var stream: AudioStream = null
	if AMBIENCE_TRACKS.has(track_id):
		var base_path: String = str(AMBIENCE_TRACKS[track_id])
		stream = _load_audio_stream(base_path)
		if stream == null:
			stream = _load_audio_stream(base_path.get_basename() + ".wav")
	if stream == null and track_id == "rain_bridge":
		stream = _get_or_build_procedural_rain()
	if stream == null:
		return

	_current_ambience = track_id
	_ambience_player.stop()
	_ambience_player.stream = stream
	_ambience_player.volume_db = -48.0 if not muted else -80.0
	_ambience_player.play()
	if _amb_tween != null:
		_amb_tween.kill()
	if not muted:
		_amb_tween = create_tween()
		_amb_tween.tween_property(_ambience_player, "volume_db", get_ambience_target_db(track_id), maxf(fade_sec, 0.1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func stop_ambience(fade_sec: float = 1.2) -> void:
	_current_ambience = ""
	if not _ambience_player.playing:
		return
	if _amb_tween != null:
		_amb_tween.kill()
	_amb_tween = create_tween()
	_amb_tween.tween_property(_ambience_player, "volume_db", -56.0, maxf(fade_sec, 0.05)).set_trans(Tween.TRANS_SINE)
	_amb_tween.tween_callback(func() -> void:
		if is_instance_valid(_ambience_player):
			_ambience_player.stop()
			_ambience_player.stream = null
	)

func toggle_mute() -> bool:
	muted = not muted
	var active: AudioStreamPlayer = _player_a if _active_is_a else _player_b
	var tw: Tween = create_tween().set_parallel(true)
	if active != null and active.playing:
		var target_db: float = get_track_target_db(_current_track)
		tw.tween_property(active, "volume_db", target_db, 0.25)
	if _ambience_player != null and _ambience_player.playing:
		var amb_db: float = get_ambience_target_db(_current_ambience)
		tw.tween_property(_ambience_player, "volume_db", amb_db, 0.25)
	return muted

func get_current_track_label() -> String:
	var labels: Dictionary = {
		"wilderness": "苍穹裂谷 · 云上回声",
		"dragon_boss": "瓦尔哈拉 · 第三响",
		"opening_overture": "开幕组曲 · 星穹圣骸",
		"title": "黄昏石桥 · 晨星之歌",
		"town": "红铁镇 · 炉火集市",
		"interior": "余烬灯笼 · 炉边华尔兹",
		"battle": "碎星战棋 · 锋刃进行曲",
		"boss": "猎星队长凯恩 · 宿敌决战",
		"boss_phase2": "凯恩觉醒 · 星穹解放",
		"frostlake": "霜冻之湖 · 极光冰风",
		"frostlake_battle": "霜冻之湖 · 冰原战阵",
	}
	return str(labels.get(_current_track, "无"))

func _load_audio_stream(res_path: String) -> AudioStream:
	if _stream_cache.has(res_path):
		return _stream_cache[res_path] as AudioStream
	var base: String = res_path.get_basename()
	var candidates: Array[String] = [res_path]
	for ext: String in [".ogg", ".mp3", ".wav"]:
		var alt: String = base + ext
		if not candidates.has(alt):
			candidates.append(alt)

	var loaded: AudioStream = null
	var chosen_path: String = res_path
	for cand: String in candidates:
		if ResourceLoader.exists(cand):
			loaded = ResourceLoader.load(cand) as AudioStream
			if loaded != null:
				chosen_path = cand
				break
		var abs_p: String = ProjectSettings.globalize_path(cand)
		if FileAccess.file_exists(abs_p):
			if cand.ends_with(".wav"):
				loaded = AudioStreamWAV.load_from_file(abs_p)
			elif cand.ends_with(".mp3"):
				var f := FileAccess.open(abs_p, FileAccess.READ)
				if f != null:
					var mp3 := AudioStreamMP3.new()
					mp3.data = f.get_buffer(f.get_length())
					mp3.loop = true
					loaded = mp3
			if loaded != null:
				chosen_path = cand
				break

	if loaded is AudioStreamWAV:
		var wav: AudioStreamWAV = (loaded as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		# QOA-compressed import bytes do not represent PCM frames.
		wav.loop_end = roundi(loaded.get_length()*wav.mix_rate)
		_stream_cache[res_path] = wav
		_stream_cache[chosen_path] = wav
		return wav
	if loaded is AudioStreamMP3:
		var mp3_dup: AudioStreamMP3 = (loaded as AudioStreamMP3).duplicate() as AudioStreamMP3
		mp3_dup.loop = true
		_stream_cache[res_path] = mp3_dup
		_stream_cache[chosen_path] = mp3_dup
		return mp3_dup
	if loaded is AudioStreamOggVorbis:
		var ogg_dup: AudioStreamOggVorbis = (loaded as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		ogg_dup.loop = true
		_stream_cache[res_path] = ogg_dup
		_stream_cache[chosen_path] = ogg_dup
		return ogg_dup
	if loaded != null:
		_stream_cache[res_path] = loaded
	return loaded

func _get_or_build_procedural_rain() -> AudioStreamWAV:
	const CACHE_KEY := "__proc_rain_bridge__"
	if _stream_cache.has(CACHE_KEY):
		return _stream_cache[CACHE_KEY] as AudioStreamWAV
	# 6.0s seamless stereo pink/brown rain + distant rushing river loop
	var sample_rate: int = 22050
	var frames: int = sample_rate * 6
	var pcm := PackedByteArray()
	pcm.resize(frames * 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	var lp_l: float = 0.0
	var lp_r: float = 0.0
	var river_l: float = 0.0
	var river_r: float = 0.0

	for i: int in range(frames):
		var w_l: float = rng.randf_range(-1.0, 1.0)
		var w_r: float = rng.randf_range(-1.0, 1.0)
		lp_l = lp_l * 0.78 + w_l * 0.22
		lp_r = lp_r * 0.78 + w_r * 0.22
		river_l = river_l * 0.96 + w_l * 0.04
		river_r = river_r * 0.96 + w_r * 0.04
		# Subtle crossfade envelope at loop edges to prevent any click
		var edge_fade: float = 1.0
		if i < 440:
			edge_fade = float(i) / 440.0
		elif i > frames - 440:
			edge_fade = float(frames - i) / 440.0
		var s_l: float = (lp_l * 0.36 + river_l * 0.52 + w_l * 0.05) * edge_fade
		var s_r: float = (lp_r * 0.36 + river_r * 0.52 + w_r * 0.05) * edge_fade
		pcm.encode_s16(i * 4, clampi(int(s_l * 32767.0), -32767, 32767))
		pcm.encode_s16(i * 4 + 2, clampi(int(s_r * 32767.0), -32767, 32767))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = true
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	_stream_cache[CACHE_KEY] = wav
	return wav
