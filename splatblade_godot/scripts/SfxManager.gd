extends Node
class_name SfxManager

const SAMPLE_RATE: float = 22050.0
const HD_RATE: float = 44100.0

static var _hd_cache: Dictionary = {}

static func clear_cache() -> void:
	_hd_cache.clear()

func stop_all() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			var p := child as AudioStreamPlayer
			p.stop()
			p.stream = null
			p.queue_free()
		elif child is AudioStreamPlayer3D:
			var p3 := child as AudioStreamPlayer3D
			p3.stop()
			p3.stream = null
			p3.queue_free()

func _exit_tree() -> void:
	stop_all()

func _sfx_bus_name() -> StringName:
	return &"SFX" if AudioServer.get_bus_index(&"SFX") != -1 else &"Master"

func _ui_bus_name() -> StringName:
	return &"UI" if AudioServer.get_bus_index(&"UI") != -1 else &"Master"

func _play_cached_hd(key: String, builder: Callable, bus_name: StringName, pitch_jitter: float = 0.03, vol_db: float = -2.0) -> void:
	# Support drop-in custom WAV overrides under res://assets/audio/sfx/<key>.wav
	var override_path: String = "res://assets/audio/sfx/" + key + ".wav"
	var stream: AudioStream = null
	if _hd_cache.has(key):
		stream = _hd_cache[key] as AudioStream
	elif ResourceLoader.exists(override_path):
		stream = ResourceLoader.load(override_path) as AudioStream
		_hd_cache[key] = stream
	else:
		stream = builder.call() as AudioStream
		_hd_cache[key] = stream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus_name
	p.volume_db = vol_db
	if pitch_jitter > 0.0:
		p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _build_wav_44k(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(HD_RATE)
	wav.stereo = false
	wav.data = pcm
	return wav

func play_ui_confirm() -> void:
	# Crystalline harp/celesta golden fifth chime with warm harmonic tail
	_play_cached_hd("ui_confirm", func() -> AudioStreamWAV:
		var dur: float = 0.28
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var s1: float = (sin(TAU * 587.33 * t) * 0.55 + sin(TAU * 1174.66 * t) * 0.28 + sin(TAU * 1762.0 * t) * 0.12) * exp(-t * 14.0) * minf(1.0, t * 240.0)
			var t2: float = maxf(0.0, t - 0.045)
			var s2: float = 0.0
			if t >= 0.045:
				s2 = (sin(TAU * 880.0 * t2) * 0.55 + sin(TAU * 1760.0 * t2) * 0.30 + sin(TAU * 2640.0 * t2) * 0.12) * exp(-t2 * 11.5) * minf(1.0, t2 * 240.0)
			var s: float = (s1 * 0.65 + s2 * 0.80) * 0.24
			pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _ui_bus_name(), 0.02, -3.0)

func play_ui_move() -> void:
	# Soft antique wood-and-glass cursor tick
	_play_cached_hd("ui_move", func() -> AudioStreamWAV:
		var dur: float = 0.065
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var env: float = exp(-t * 58.0) * minf(1.0, t * 500.0)
			var s: float = (sin(TAU * 520.0 * t) * 0.52 + sin(TAU * 1040.0 * t) * 0.28 + sin(TAU * 2080.0 * t) * 0.10) * env * 0.18
			pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _ui_bus_name(), 0.035, -5.0)

func play_turn_chime() -> void:
	# Luminous HD-2D tactical turn bell (D5 -> A5 -> D6 shimmer)
	_play_cached_hd("turn_chime", func() -> AudioStreamWAV:
		var dur: float = 0.42
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var notes: Array[float] = [587.33, 880.0, 1174.66]
		var delays: Array[float] = [0.0, 0.055, 0.11]
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var s: float = 0.0
			for k: int in range(3):
				if t >= delays[k]:
					var lt: float = t - delays[k]
					var f: float = notes[k]
					var env: float = exp(-lt * 9.5) * minf(1.0, lt * 260.0)
					s += (sin(TAU * f * lt) * 0.6 + sin(TAU * f * 2.0 * lt) * 0.26 + sin(TAU * f * 3.0 * lt) * 0.10) * env
			pcm.encode_s16(i * 2, clampi(int(s * 0.15 * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _ui_bus_name(), 0.015, -3.5)

func play_ultimate_cutin() -> void:
	# Dramatic bronze gong + rising astral horn/bell chord for ultimate banner
	_play_cached_hd("ultimate_cutin", func() -> AudioStreamWAV:
		var dur: float = 0.88
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9001
		var chord: Array[float] = [146.83, 220.0, 293.66, 440.0, 659.25, 880.0]
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var gong: float = (sin(TAU * 110.0 * t) * 0.45 + sin(TAU * 165.0 * t) * 0.28 + sin(TAU * 273.0 * t) * 0.18 + rng.randf_range(-1.0, 1.0) * 0.22 * exp(-t * 18.0)) * exp(-t * 2.8) * minf(1.0, t * 140.0)
			var swell: float = 0.0
			for f: float in chord:
				swell += sin(TAU * f * t) * 0.16
			var s_env: float = sin(minf(1.0, t / 0.35) * PI * 0.5) * exp(-maxf(0.0, t - 0.18) * 3.2)
			var s: float = clampf((gong * 0.48 + swell * s_env * 0.52) * 0.42, -0.98, 0.98)
			pcm.encode_s16(i * 2, int(s * 32767.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.015, -1.5)

func play_slash() -> void:
	# Multi-layered steel sword slash: air whoosh + metallic blade ring + crisp impact thump
	_play_cached_hd("slash", func() -> AudioStreamWAV:
		var dur: float = 0.24
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4421
		var lp: float = 0.0
		var ph_sw: float = 0.0
		var ph_th: float = 0.0
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var u: float = t / dur
			var w: float = rng.randf_range(-1.0, 1.0)
			lp = lp * 0.62 + w * 0.38
			# Sharp air slice
			ph_sw += TAU * lerpf(2200.0, 420.0, u) / HD_RATE
			var air: float = (lp * 0.65 + sin(ph_sw) * 0.35) * exp(-t * 17.0) * minf(1.0, t * 300.0)
			# High steel harmonic ring
			var steel: float = (sin(TAU * 2480.0 * t) * 0.45 + sin(TAU * 3710.0 * t) * 0.30 + sin(TAU * 5120.0 * t) * 0.15) * exp(-t * 22.0) * minf(1.0, t * 400.0)
			# Punchy sub impact thump
			ph_th += TAU * lerpf(185.0, 52.0, minf(1.0, t / 0.10)) / HD_RATE
			var thump: float = sin(ph_th) * exp(-t * 28.0) * minf(1.0, t * 420.0)
			var s: float = clampf((air * 0.48 + steel * 0.24 + thump * 0.56) * 0.48, -0.98, 0.98)
			pcm.encode_s16(i * 2, int(s * 32767.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.07, -1.5)

func play_thunder() -> void:
	# Sharp electric crack + deep resonant rolling thunder
	_play_cached_hd("thunder", func() -> AudioStreamWAV:
		var dur: float = 0.78
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7731
		var lp_hi: float = 0.0
		var lp_lo: float = 0.0
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var w: float = rng.randf_range(-1.0, 1.0)
			lp_hi = lp_hi * 0.55 + w * 0.45
			lp_lo = lp_lo * 0.96 + w * 0.04
			var crack: float = lp_hi * exp(-t * 22.0) * minf(1.0, t * 500.0)
			var rumble_mod: float = 0.65 + 0.35 * sin(TAU * 7.5 * t)
			var rumble: float = (lp_lo * 3.2 + sin(TAU * lerpf(78.0, 38.0, t / dur) * t) * 0.35) * exp(-t * 3.1) * rumble_mod
			var s: float = clampf((crack * 0.55 + rumble * 0.65) * 0.46, -0.98, 0.98)
			pcm.encode_s16(i * 2, int(s * 32767.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.05, -1.5)

func play_heal() -> void:
	# Shimmering harp + celesta healing arpeggio (C5-E5-G5-B5-D6-G6)
	_play_cached_hd("heal", func() -> AudioStreamWAV:
		var dur: float = 0.68
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var notes: Array[float] = [523.25, 659.25, 783.99, 987.77, 1174.66, 1567.98]
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var s: float = 0.0
			for k: int in range(notes.size()):
				var d: float = float(k) * 0.055
				if t >= d:
					var lt: float = t - d
					var f: float = notes[k]
					var env: float = exp(-lt * 6.8) * minf(1.0, lt * 220.0)
					s += (sin(TAU * f * lt) * 0.58 + sin(TAU * f * 2.0 * lt) * 0.25 + sin(TAU * f * 3.0 * lt) * 0.09) * env
			pcm.encode_s16(i * 2, clampi(int(s * 0.14 * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.02, -2.5)

func play_victory() -> void:
	# Noble JRPG orchestral bell/brass victory fanfare
	_play_cached_hd("victory", func() -> AudioStreamWAV:
		var dur: float = 1.25
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5, 987.77, 1046.5]
		var times: Array[float] = [0.0, 0.10, 0.20, 0.32, 0.52, 0.66]
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var s: float = 0.0
			for k: int in range(notes.size()):
				if t >= times[k]:
					var lt: float = t - times[k]
					var f: float = notes[k]
					var decay: float = 3.2 if k == 5 else 8.5
					var env: float = exp(-lt * decay) * minf(1.0, lt * 180.0)
					s += (sin(TAU * f * lt) * 0.52 + sin(TAU * f * 2.0 * lt) * 0.24 + sin(TAU * f * 0.5 * lt) * 0.22) * env
			pcm.encode_s16(i * 2, clampi(int(s * 0.16 * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.0, -2.0)

func play_boom() -> void:
	# Deep cinematic sub-drop + warm stone/debris lowpass rumble
	_play_cached_hd("boom", func() -> AudioStreamWAV:
		var dur: float = 0.72
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3119
		var lp: float = 0.0
		var ph: float = 0.0
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var u: float = t / dur
			var w: float = rng.randf_range(-1.0, 1.0)
			lp = lp * 0.94 + w * 0.06
			ph += TAU * lerpf(155.0, 34.0, pow(u, 0.65)) / HD_RATE
			var sub: float = sin(ph) * exp(-t * 4.2) * minf(1.0, t * 280.0)
			var debris: float = lp * 2.6 * exp(-t * 4.8)
			var s: float = clampf((sub * 0.68 + debris * 0.45) * 0.50, -0.98, 0.98)
			pcm.encode_s16(i * 2, int(s * 32767.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.05, -1.0)

func play_coin_clink() -> void:
	# Bright twin gold-coin clink for selling items
	_play_cached_hd("coin_clink", func() -> AudioStreamWAV:
		var dur: float = 0.28
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var c1: float = (sin(TAU * 1975.5 * t) * 0.55 + sin(TAU * 3951.0 * t) * 0.30) * exp(-t * 18.0) * minf(1.0, t * 400.0)
			var c2: float = 0.0
			if t >= 0.055:
				var lt: float = t - 0.055
				c2 = (sin(TAU * 2637.0 * lt) * 0.55 + sin(TAU * 5274.0 * lt) * 0.28) * exp(-lt * 14.0) * minf(1.0, lt * 400.0)
			pcm.encode_s16(i * 2, clampi(int((c1 * 0.65 + c2 * 0.85) * 0.22 * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _ui_bus_name(), 0.03, -3.5)

func play_start_expedition() -> void:
	# Grand rising celestial harp & bell chord for Title Screen "Start Expedition"
	_play_cached_hd("start_expedition", func() -> AudioStreamWAV:
		var dur: float = 1.45
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var notes: Array[float] = [293.66, 440.0, 587.33, 739.99, 880.0, 1174.66, 1760.0]
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var s: float = 0.0
			for k: int in range(notes.size()):
				var d: float = float(k) * 0.065
				if t >= d:
					var lt: float = t - d
					var f: float = notes[k]
					var env: float = exp(-lt * 2.6) * minf(1.0, lt * 180.0)
					s += (sin(TAU * f * lt) * 0.55 + sin(TAU * f * 2.0 * lt) * 0.25 + sin(TAU * f * 3.0 * lt) * 0.10) * env
			pcm.encode_s16(i * 2, clampi(int(s * 0.14 * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _ui_bus_name(), 0.0, -1.5)

func play_footstep_stone() -> void:
	# Crisp wet cobblestone boot tap with subtle water-sheen transient
	_play_cached_hd("footstep_stone", func() -> AudioStreamWAV:
		var dur: float = 0.085
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6123
		var lp: float = 0.0
		var ph: float = 0.0
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			var w: float = rng.randf_range(-1.0, 1.0)
			lp = lp * 0.72 + w * 0.28
			ph += TAU * lerpf(210.0, 72.0, minf(1.0, t / 0.045)) / HD_RATE
			var heel: float = sin(ph) * exp(-t * 54.0) * minf(1.0, t * 600.0)
			var grit: float = lp * exp(-t * 42.0) * minf(1.0, t * 450.0)
			var s: float = (heel * 0.55 + grit * 0.48) * 0.26
			pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.12, -9.0)

func play_menu_open() -> void:
	# Warm parchment journal rustle + soft star bell
	_play_cached_hd("menu_open", func() -> AudioStreamWAV:
		var dur: float = 0.24
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 8191
		var lp: float = 0.0
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			lp = lp * 0.68 + rng.randf_range(-1.0, 1.0) * 0.32
			var rustle: float = lp * sin(minf(1.0, t / 0.12) * PI) * 0.20
			var bell: float = (sin(TAU * 698.46 * t) * 0.55 + sin(TAU * 1396.91 * t) * 0.28) * exp(-t * 14.0) * minf(1.0, t * 240.0) * 0.18
			pcm.encode_s16(i * 2, clampi(int((rustle + bell) * 32767.0), -32767, 32767))
		return _build_wav_44k(pcm)
	, _ui_bus_name(), 0.03, -4.5)

## Three pulses resonate below the same fifth as the mine's answering bell.
func play_dragon_call() -> void:
	_play_cached_hd("dragon_call", func() -> AudioStreamWAV:
		var pcm := PackedByteArray()
		var length := int(HD_RATE * 1.65)
		pcm.resize(length * 2)
		var phase := 0.
		var wind := 0.
		var noise := RandomNumberGenerator.new()
		noise.seed = 7793
		for i in length:
			var t := float(i) / HD_RATE
			phase += TAU * (53. + 38.*exp(-t*2.8) + 4.*sin(t*28.)) / HD_RATE
			var tone := sin(phase) + .53*sin(phase*2.03) + .32*sin(phase*4.93+sin(t*33.))
			wind = lerpf(wind, noise.randf_range(-1.,1.), .072)
			var swell := smoothstep(0.,.16,t)*(1.-smoothstep(.38,1.65,t))
			var bell := sin(TAU*262.5*t)*(.45+.55*cos(TAU*2.5*(t-.15)))
			var sample := ((tone+wind*1.85)*.76 + bell*.26)*swell
			pcm.encode_s16(i*2,int(clampf(sample,-2.,2.)*14000.))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), .018, -3.)

func play_lake_note(index:int) -> void:
	var pitch:float=[293.66,440.,587.33][index]
	_play_cached_hd("lake_%d"%index,func() -> AudioStreamWAV:
		var pcm:=PackedByteArray()
		pcm.resize(int(HD_RATE*1.08)*2)
		for i in int(HD_RATE*1.08):
			var t:=i/HD_RATE
			var wave:=t*pitch*TAU
			var tone:float=sin(wave)*.52+sin(wave*2.017)*.19+sin(wave*4.62)*.09*exp(-6.*t)
			tone+=sin(wave*.5)*.13*exp(-3.*t)
			pcm.encode_s16(i*2,int(30000.*tone*minf(t*800.,1.)*exp(-5.4*t)))
		return _build_wav_44k(pcm)
	,_sfx_bus_name(),0.,-4.)

# Same pitches as the frozen lake, with a low hum and inharmonic bronze overtones.
func play_sanctuary_bell(index:int) -> void:
	var pitch:float=[146.83,220.,293.66][index]
	_play_cached_hd("sanctuary_%d"%index,func() -> AudioStreamWAV:
		var pcm:=PackedByteArray()
		var frames:=int(HD_RATE*1.92)
		pcm.resize(frames*2)
		for i in frames:
			var t:=i/HD_RATE
			var phase:=t*pitch*TAU
			var body:=sin(phase)*.36+sin(phase*2.01)*.26+sin(phase*.5)*.26
			var rim:=sin(phase*2.397)*.19+sin(phase*3.016)*.11+sin(phase*5.21)*.17
			var wave:=body*exp(-t*2.55)+rim*exp(-t*6.)+sin(phase*7.75)*.22*exp(-t*43.)
			var env:=minf(1.,t*710.)*(1.-smoothstep(1.64,1.92,t))
			pcm.encode_s16(i*2,int(26000.*clampf(wave*env,-1.,1.)))
		return _build_wav_44k(pcm)
	,_sfx_bus_name(),0.,-3.)

func play_rail_signal() -> void:
	_play_cached_hd("rail_signal", func() -> AudioStreamWAV:
		var pcm := PackedByteArray()
		var frames := int(HD_RATE * 1.52)
		pcm.resize(frames * 2)
		for i in range(frames):
			var t := float(i) / HD_RATE
			var hit := minf(2.0, floorf(t / 0.40))
			t -= hit * 0.40
			var impact := sin(TAU * 174.0 * t) * exp(-t * 46.0)
			var ring := sin(TAU * 525.0 * t) + 0.48 * sin(TAU * 1392.0 * t)
			var sample := (impact + ring * 0.42 * exp(-t * 10.0)) * minf(1.0, t * 900.0)
			pcm.encode_s16(i * 2, int(sample * (10200.0 + hit * 1500.0)))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.01, -2.0)

func play_mine_release(bolt: bool, dark: bool) -> void:
	var key := "mine_bolt" if bolt else ("mine_hex" if dark else "mine_star")
	_play_cached_hd(key, func() -> AudioStreamWAV:
		var pcm := PackedByteArray()
		var frames := int(HD_RATE * 0.27)
		pcm.resize(frames * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6741
		var hiss := 0.0
		var pitch := 364.0 if dark else 713.0
		for i in frames:
			var t := float(i) / HD_RATE
			hiss = 0.66 * hiss + 0.34 * rng.randf_range(-1.0, 1.0)
			var phase := TAU * pitch * (t + (2.4 if dark else -1.35) * t * t)
			var wave := (sin(phase) + 0.3 * sin(phase * 2.01)) * exp(-t * 13.0)
			if bolt:
				wave = (sin(TAU * 232.0 * t) + hiss * 1.85) * exp(-t * 33.0)
			var s := wave * 0.42 + hiss * sin(t * PI / 0.27) * 0.60
			pcm.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 22400.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.035, -3.5)

func play_mine_hit(solid: bool) -> void:
	_play_cached_hd("mine_thud" if solid else "mine_chime", func() -> AudioStreamWAV:
		var pcm := PackedByteArray()
		var frames := int(HD_RATE * 0.34)
		pcm.resize(frames * 2)
		for i in frames:
			var t := float(i) / HD_RATE
			var low := sin(TAU * (103.0 * t + 3.2 * (1.0 - exp(-t * 65.0)))) * exp(-t * 23.0)
			var high := sin(TAU * (459.0 if solid else 1210.0) * t) * exp(-t * (52.0 if solid else 16.0))
			pcm.encode_s16(i * 2, int((low + high * 0.41) * 16800.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.06, -3.0)

func play_anvil_forge() -> void:
	# Resonant blacksmith hammer-on-anvil ring + hot spark hiss
	_play_cached_hd("anvil_forge", func() -> AudioStreamWAV:
		var dur: float = 0.65
		var n: int = int(HD_RATE * dur)
		var pcm := PackedByteArray()
		pcm.resize(n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5507
		var lp: float = 0.0
		for i: int in range(n):
			var t: float = float(i) / HD_RATE
			lp = lp * 0.55 + rng.randf_range(-1.0, 1.0) * 0.45
			var ring: float = (sin(TAU * 1318.5 * t) * 0.45 + sin(TAU * 2637.0 * t) * 0.30 + sin(TAU * 3890.0 * t) * 0.18 + sin(TAU * 5240.0 * t) * 0.10) * exp(-t * 5.2) * minf(1.0, t * 500.0)
			var impact: float = sin(TAU * lerpf(240.0, 68.0, minf(1.0, t / 0.08)) * t) * exp(-t * 32.0)
			var hiss: float = lp * exp(-t * 9.5) * 0.22
			var s: float = clampf((ring * 0.44 + impact * 0.36 + hiss) * 0.45, -0.98, 0.98)
			pcm.encode_s16(i * 2, int(s * 32767.0))
		return _build_wav_44k(pcm)
	, _sfx_bus_name(), 0.04, -2.0)

func play_ult_charge() -> void:
	# Rising resonant astral energy swell + sub-bass tension build
	var dur: float = 0.68
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var p1: float = 0.0
	var p2: float = 0.0
	var p_sub: float = 0.0
	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		var u: float = t / dur
		p1 += TAU * lerpf(196.0, 784.0, u * u) / SAMPLE_RATE
		p2 += TAU * lerpf(293.66, 1174.66, u * u) / SAMPLE_RATE
		p_sub += TAU * lerpf(55.0, 110.0, u) / SAMPLE_RATE
		var env: float = sin(u * PI * 0.85) * (0.45 + 0.55 * u)
		var s: float = (sin(p1) * 0.42 + sin(p2) * 0.28 + sin(p_sub) * 0.30) * env * 0.28
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name())

func play_meteor_plunge() -> void:
	# Steep descending meteor shriek into deep molten detonation
	var dur: float = 0.72
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec() + 91
	var p_whoosh: float = 0.0
	var p_boom: float = 0.0
	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		var s: float = 0.0
		if t < 0.22:
			var u: float = t / 0.22
			p_whoosh += TAU * lerpf(1650.0, 260.0, u * u) / SAMPLE_RATE
			s = (sin(p_whoosh) * 0.55 + rng.randf_range(-1.0, 1.0) * 0.45) * (0.35 + 0.65 * u) * 0.28
		else:
			var bt: float = t - 0.22
			var bu: float = minf(1.0, bt / 0.50)
			p_boom += TAU * lerpf(160.0, 36.0, bu) / SAMPLE_RATE
			var env: float = exp(-bt * 5.2)
			s = (sin(p_boom) * 0.58 + rng.randf_range(-1.0, 1.0) * 0.42) * env * 0.38
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name())

func play_blade_flurry() -> void:
	# Rapid triple crimson sword-dash slashes
	var dur: float = 0.48
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec() + 131
	var p: float = 0.0
	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		var local_t: float = fmod(t, 0.15)
		var env: float = exp(-local_t * 24.0)
		p += TAU * lerpf(1850.0, 340.0, minf(1.0, local_t / 0.14)) / SAMPLE_RATE
		var s: float = (sin(p) * 0.46 + rng.randf_range(-1.0, 1.0) * 0.54) * env * 0.30
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name())

func play_crystal_crack() -> void:
	# Crisp glass/relic fracture + resonant sub-pulse for cold open
	var dur: float = 1.15
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec()
	var p1: float = 0.0
	var p2: float = 0.0
	var p_sub: float = 0.0

	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		var norm_t: float = t / dur
		p1 += TAU * 2349.32 / SAMPLE_RATE # D7 crystalline harmonic
		p2 += TAU * 3520.0 / SAMPLE_RATE  # A7 shimmer
		p_sub += TAU * lerpf(82.0, 48.0, norm_t) / SAMPLE_RATE
		var crack_env: float = exp(-t * 36.0) if t < 0.14 else 0.0
		var ring_env: float = exp(-t * 3.1) * minf(1.0, t * 80.0)
		var sub_env: float = exp(-t * 2.4) * minf(1.0, t * 18.0)
		var s: float = (
			rng.randf_range(-1.0, 1.0) * crack_env * 0.42
			+ (sin(p1) * 0.55 + sin(p2) * 0.35) * ring_env * 0.22
			+ sin(p_sub) * sub_env * 0.28
		)
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name())

func play_crystal_shatter() -> void:
	# Multi-shard relic fracture with deeper resonant collapse
	var dur: float = 0.95
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec() + 17
	var p_hi: float = 0.0
	var p_lo: float = 0.0

	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		p_hi += TAU * (1760.0 + sin(t * 95.0) * 380.0) / SAMPLE_RATE
		p_lo += TAU * lerpf(110.0, 42.0, t / dur) / SAMPLE_RATE
		var burst: float = exp(-t * 14.0) + (exp(-(t - 0.12) * 22.0) * 0.6 if t > 0.12 else 0.0)
		var ring: float = exp(-t * 3.8)
		var s: float = (
			rng.randf_range(-1.0, 1.0) * burst * 0.34
			+ sin(p_hi) * ring * 0.16
			+ sin(p_lo) * exp(-t * 3.0) * 0.26
		)
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name())

func play_flare_launch(nearby: bool = false, source_position: Vector3 = Vector3.INF) -> void:
	# Ascending distant whistle followed by a muffled sky pop
	var dur: float = 1.05
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec() + 53
	var phase: float = 0.0

	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		var s: float = 0.0
		if t < 0.72:
			var u: float = t / 0.72
			var freq: float = lerpf(420.0, 1280.0, u * u)
			phase += TAU * freq / SAMPLE_RATE
			var env: float = sin(u * PI) * 0.18
			s = (sin(phase) * 0.84 + rng.randf_range(-1.0, 1.0) * (0.26 if nearby else 0.08)) * env
		else:
			var pt: float = t - 0.72
			var pop_env: float = exp(-pt * 15.0) * 0.34
			phase += TAU * lerpf(150.0, 52.0, minf(1.0, pt / 0.33)) / SAMPLE_RATE
			s = (sin(phase) * 0.72 + rng.randf_range(-1.0, 1.0) * (0.56 if nearby else 0.10)) * pop_env
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name(), source_position)

func play_guard_cough(guard_position: Vector3) -> void:
	# Two short, unsteady throaty pulses ending in a breath; both come from the railing.
	var pcm := PackedByteArray()
	var samples := int(0.78 * SAMPLE_RATE)
	pcm.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1069
	var phase := 0.0
	var breath := 0.0
	for i in range(samples):
		var t := float(i) / SAMPLE_RATE
		var age := t if t < 0.31 else t - 0.31
		var strength := 1.0 if t < 0.31 else 0.58
		var envelope := minf(age / 0.018, 1.0) * exp(-age * 13.5) * strength
		phase += TAU * (91.0 + 43.0 * exp(-age * 14.0)) / SAMPLE_RATE
		breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.24)
		var voice := sin(phase) + 0.45 * sin(2.0 * phase) + 0.27 * sin(4.0 * phase)
		var cough := (voice * 0.16 + breath * 0.85) * envelope
		pcm.encode_s16(i * 2, clampi(int(cough * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name(), guard_position, 13.0)

func play_ember_pulse() -> void:
	# Warm golden harmonic swell for Mia's Ember Lantern resonance
	var dur: float = 1.25
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0

	for i: int in range(total_samples):
		var t: float = float(i) / SAMPLE_RATE
		p1 += TAU * 293.66 / SAMPLE_RATE # D4
		p2 += TAU * 440.00 / SAMPLE_RATE # A4
		p3 += TAU * 659.25 / SAMPLE_RATE # E5
		var env: float = minf(1.0, t / 0.18) * exp(-maxf(0.0, t - 0.18) * 2.6)
		var s: float = (sin(p1) * 0.45 + sin(p2) * 0.35 + sin(p3) * 0.20) * env * 0.24
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	_emit_pcm(pcm, _sfx_bus_name())

func _play_tone_sequence(freqs: Array, note_dur: float, vol: float, wave: String, bus_name: StringName = &"Master") -> void:
	var total_samples: int = int(SAMPLE_RATE * note_dur * float(freqs.size()))
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var phase: float = 0.0
	var per_note: int = int(SAMPLE_RATE * note_dur)

	for i: int in range(total_samples):
		var n_idx: int = mini(i / maxi(per_note, 1), freqs.size() - 1)
		var local_t: float = float(i % maxi(per_note, 1)) / float(maxi(per_note, 1))
		var freq: float = float(freqs[n_idx])
		phase += TAU * freq / SAMPLE_RATE
		var env: float = (1.0 - local_t) * minf(1.0, local_t * 14.0)
		var s: float = sin(phase) if wave == "sine" else (asin(sin(phase)) * 0.6366)
		var sample_i16: int = clampi(int(s * env * vol * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, sample_i16)

	_emit_pcm(pcm, bus_name)

func _play_noise_burst(dur: float, vol: float, start_freq: float, end_freq: float, bus_name: StringName = &"Master") -> void:
	var total_samples: int = int(SAMPLE_RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec()

	for i: int in range(total_samples):
		var t: float = float(i) / float(maxi(total_samples, 1))
		var freq: float = lerpf(start_freq, end_freq, t)
		phase += TAU * freq / SAMPLE_RATE
		var env: float = pow(1.0 - t, 1.8)
		var s: float = sin(phase) * 0.45 + rng.randf_range(-1.0, 1.0) * 0.55
		var sample_i16: int = clampi(int(s * env * vol * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, sample_i16)

	_emit_pcm(pcm, bus_name)

func _emit_pcm(pcm: PackedByteArray, bus_name: StringName = &"Master", source_position: Vector3 = Vector3.INF, audible_radius: float = 28.0) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(SAMPLE_RATE)
	stream.stereo = false
	stream.data = pcm

	if source_position.is_finite():
		var spatial := AudioStreamPlayer3D.new()
		spatial.stream = stream
		spatial.bus = bus_name
		spatial.unit_size = audible_radius
		add_child(spatial)
		spatial.global_position = source_position
		spatial.finished.connect(spatial.queue_free)
		spatial.play()
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus_name
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
