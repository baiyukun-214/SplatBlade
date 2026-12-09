extends Node
class_name SfxManager

const SAMPLE_RATE: float = 22050.0

func play_ui_confirm() -> void:
	_play_tone_sequence([587.33, 880.0], 0.065, 0.14, "sine")

func play_ui_move() -> void:
	_play_tone_sequence([440.0], 0.035, 0.09, "triangle")

func play_turn_chime() -> void:
	_play_tone_sequence([659.25, 987.77], 0.055, 0.12, "sine")

func play_ultimate_cutin() -> void:
	_play_tone_sequence([392.0, 523.25, 659.25, 783.99, 1046.5], 0.085, 0.19, "triangle")

func play_slash() -> void:
	_play_noise_burst(0.14, 0.22, 950.0, 220.0)

func play_thunder() -> void:
	_play_noise_burst(0.32, 0.28, 1600.0, 110.0)

func play_heal() -> void:
	_play_tone_sequence([523.25, 659.25, 783.99, 1046.5], 0.075, 0.14, "sine")

func play_victory() -> void:
	_play_tone_sequence([523.25, 659.25, 783.99, 1046.5, 987.77, 1046.5], 0.11, 0.16, "triangle")

func play_boom() -> void:
	_play_noise_burst(0.55, 0.30, 140.0, 42.0)

func _play_tone_sequence(freqs: Array, note_dur: float, vol: float, wave: String) -> void:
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

	_emit_pcm(pcm)

func _play_noise_burst(dur: float, vol: float, start_freq: float, end_freq: float) -> void:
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

	_emit_pcm(pcm)

func _emit_pcm(pcm: PackedByteArray) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(SAMPLE_RATE)
	stream.stereo = false
	stream.data = pcm

	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(func() -> void: player.queue_free())
	player.play()
