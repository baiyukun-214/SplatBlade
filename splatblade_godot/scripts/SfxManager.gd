extends Node
class_name SfxManager

const SAMPLE_RATE: float = 22050.0

func _sfx_bus_name() -> StringName:
	return &"SFX" if AudioServer.get_bus_index(&"SFX") != -1 else &"Master"

func _ui_bus_name() -> StringName:
	return &"UI" if AudioServer.get_bus_index(&"UI") != -1 else &"Master"

func play_ui_confirm() -> void:
	_play_tone_sequence([587.33, 880.0], 0.065, 0.14, "sine", _ui_bus_name())

func play_ui_move() -> void:
	_play_tone_sequence([440.0], 0.035, 0.09, "triangle", _ui_bus_name())

func play_turn_chime() -> void:
	_play_tone_sequence([659.25, 987.77], 0.055, 0.12, "sine", _ui_bus_name())

func play_ultimate_cutin() -> void:
	_play_tone_sequence([392.0, 523.25, 659.25, 783.99, 1046.5], 0.085, 0.19, "triangle", _sfx_bus_name())

func play_slash() -> void:
	_play_noise_burst(0.16, 0.24, 1150.0, 210.0, _sfx_bus_name())

func play_thunder() -> void:
	_play_noise_burst(0.55, 0.30, 1400.0, 72.0, _sfx_bus_name())

func play_heal() -> void:
	_play_tone_sequence([523.25, 659.25, 783.99, 1046.5], 0.075, 0.14, "sine", _sfx_bus_name())

func play_victory() -> void:
	_play_tone_sequence([523.25, 659.25, 783.99, 1046.5, 987.77, 1046.5], 0.11, 0.16, "triangle", _sfx_bus_name())

func play_boom() -> void:
	_play_noise_burst(0.62, 0.32, 140.0, 38.0, _sfx_bus_name())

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
	player.finished.connect(func() -> void: player.queue_free())
	player.play()
