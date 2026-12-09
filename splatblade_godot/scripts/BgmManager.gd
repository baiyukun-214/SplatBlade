extends Node

# Global BGM Manager Autoload for SplatBlade (碎星远征)
# - Dual AudioStreamPlayer smooth crossfading (1.1s)
# - Automatic scene-aware BGM routing (Title/Bridge, Red Iron Town, Interior, Mine Battle, Boss, Frostlake)
# - Seamless WAV loop enforcement at runtime
# - [F9] quick mute toggle + PartyMenu volume/mute controls

const TRACKS: Dictionary = {
	"title": "res://assets/audio/bgm_title_bridge.wav",
	"town": "res://assets/audio/bgm_red_iron_town.wav",
	"interior": "res://assets/audio/bgm_town_interior.wav",
	"battle": "res://assets/audio/bgm_tactics_battle.wav",
	"boss": "res://assets/audio/bgm_boss_kain.wav",
	"boss_phase2": "res://assets/audio/bgm_boss_kain.wav",
	"frostlake": "res://assets/audio/bgm_frostlake.wav",
	"frostlake_battle": "res://assets/audio/bgm_tactics_battle.wav",
	"wilderness": "res://assets/audio/bgm_frostlake.wav",
	"dragon_boss": "res://assets/audio/bgm_boss_kain.wav",
}

const SCENE_TRACK_MAP: Dictionary = {
	"title_screen.tscn": "title",
	"m0_border_bridge.tscn": "title",
	"act1_red_iron_town.tscn": "town",
	"act1_town_interior.tscn": "interior",
	"act1_red_iron_mine.tscn": "battle",
	"act1_furnace_boss.tscn": "boss",
	"act2_frostlake_village.tscn": "frostlake",
	"act2_frostlake_battle.tscn": "frostlake_battle",
	"act_wilderness_frontier.tscn": "wilderness",
	"act_wilderness_battle.tscn": "battle",
}

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _active_is_a: bool = true
var _current_track: String = ""
var _last_scene_file: String = ""
var _stream_cache: Dictionary = {}
var _fade_tween: Tween

var muted: bool = false
var master_volume_db: float = -7.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player_a = AudioStreamPlayer.new()
	_player_a.volume_db = -80.0
	add_child(_player_a)

	_player_b = AudioStreamPlayer.new()
	_player_b.volume_db = -80.0
	add_child(_player_b)

	call_deferred("_sync_scene_bgm")

func _process(_delta: float) -> void:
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
	if SCENE_TRACK_MAP.has(fname):
		play_track(str(SCENE_TRACK_MAP[fname]))

func play_track(track_id: String, fade_sec: float = 1.1) -> void:
	if not TRACKS.has(track_id):
		return
	if track_id == _current_track:
		return

	var path: String = str(TRACKS[track_id])
	var stream: AudioStream = _load_looping_wav(path)
	if stream == null:
		return

	_current_track = track_id
	var target_pitch: float = 1.07 if track_id == "boss_phase2" else (1.03 if track_id == "frostlake_battle" else 1.0)
	var target_db: float = -80.0 if muted else (master_volume_db + (1.5 if track_id == "boss_phase2" else 0.0))

	var incoming: AudioStreamPlayer = _player_b if _active_is_a else _player_a
	var outgoing: AudioStreamPlayer = _player_a if _active_is_a else _player_b
	_active_is_a = not _active_is_a

	incoming.stop()
	incoming.stream = stream
	incoming.pitch_scale = target_pitch
	incoming.volume_db = -42.0 if not muted else -80.0
	incoming.play()

	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(incoming, "volume_db", target_db, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", -55.0, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_fade_tween.chain().tween_callback(outgoing.stop)

func toggle_mute() -> bool:
	muted = not muted
	var active: AudioStreamPlayer = _player_a if _active_is_a else _player_b
	if active != null and active.playing:
		var target_db: float = -80.0 if muted else master_volume_db
		var tw: Tween = create_tween()
		tw.tween_property(active, "volume_db", target_db, 0.25)
	return muted

func get_current_track_label() -> String:
	var labels: Dictionary = {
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

func _load_looping_wav(res_path: String) -> AudioStream:
	if _stream_cache.has(res_path):
		return _stream_cache[res_path] as AudioStream
	var loaded: AudioStream = null
	if ResourceLoader.exists(res_path):
		loaded = ResourceLoader.load(res_path) as AudioStream
	if loaded == null:
		var abs_p: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			loaded = AudioStreamWAV.load_from_file(abs_p)
	if loaded is AudioStreamWAV:
		var wav: AudioStreamWAV = (loaded as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var bytes_per_frame: int = (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if wav.stereo else 1)
		if bytes_per_frame > 0:
			wav.loop_end = wav.data.size() / bytes_per_frame
		_stream_cache[res_path] = wav
		return wav
	if loaded != null:
		_stream_cache[res_path] = loaded
	return loaded
