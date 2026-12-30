extends Node

const SAMPLE_RATE := 22050
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var muted: bool = false
var sfx_volume: float = 1.0 # 0.0 to 1.0 linear scale (maps to -36 dB .. 0 dB)


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		muted = true
		return
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = _compute_db()
		add_child(p)
		_players.append(p)
	_build_sfx_bank()


func _compute_db() -> float:
	if sfx_volume <= 0.001:
		return -80.0
	return lerpf(-28.0, 0.0, sfx_volume) - 8.0 * (1.0 - sfx_volume) * 0.0


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	var db := _compute_db()
	for p in _players:
		p.volume_db = db


func set_muted(m: bool) -> void:
	muted = m


func play(sfx_name: String, pitch_scale: float = 1.0) -> void:
	if muted or not _streams.has(sfx_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sfx_name]
			p.pitch_scale = pitch_scale
			p.play()
			return
	if _players.size() > 0:
		_players[0].stream = _streams[sfx_name]
		_players[0].pitch_scale = pitch_scale
		_players[0].play()


func _build_sfx_bank() -> void:
	_streams["click"] = _make_tone(620.0, 480.0, 0.055, "square", 0.25)
	_streams["move"] = _make_tone(240.0, 340.0, 0.09, "triangle", 0.35)
	_streams["slash"] = _make_noise_sweep(780.0, 180.0, 0.14, 0.4)
	_streams["bump"] = _make_tone(150.0, 58.0, 0.16, "square", 0.55)
	_streams["fire"] = _make_noise_sweep(520.0, 120.0, 0.24, 0.45)
	_streams["splash"] = _make_noise_sweep(900.0, 260.0, 0.26, 0.4)
	_streams["lightning"] = _make_noise_sweep(1600.0, 320.0, 0.20, 0.45)
	_streams["void"] = _make_tone(320.0, 95.0, 0.28, "sine", 0.5)
	_streams["frost"] = _make_tone(1280.0, 1760.0, 0.18, "triangle", 0.35)
	_streams["judgment"] = _make_tone(440.0, 880.0, 0.30, "triangle", 0.5)
	_streams["level_up"] = _make_arpeggio([440.0, 554.37, 659.25, 880.0], 0.075, 0.35)
	_streams["coin"] = _make_arpeggio([880.0, 1318.5], 0.06, 0.30)
	_streams["undo"] = _make_tone(420.0, 260.0, 0.08, "triangle", 0.28)
	_streams["death"] = _make_tone(210.0, 62.0, 0.28, "saw", 0.42)


func _make_tone(f0: float, f1: float, dur: float, wave: String, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(max(n, 1))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"triangle":
				s = 2.0 * absf(2.0 * (phase / TAU - floorf(phase / TAU + 0.5))) - 1.0
			"saw":
				s = 2.0 * (phase / TAU - floorf(phase / TAU + 0.5))
			_:
				s = sin(phase)
		var sample := clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


func _make_noise_sweep(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 17.0 + f1)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(max(n, 1))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.5)
		var s := 0.55 * sin(phase) + 0.45 * rng.randf_range(-1.0, 1.0)
		var sample := clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


func _make_arpeggio(notes: Array, step_dur: float, amp: float) -> AudioStreamWAV:
	var step_n := int(SAMPLE_RATE * step_dur)
	var total_n := step_n * notes.size()
	var data := PackedByteArray()
	data.resize(total_n * 2)
	for idx in range(notes.size()):
		var freq: float = float(notes[idx])
		var phase := 0.0
		for i in range(step_n):
			var t := float(i) / float(max(step_n, 1))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := 1.0 - 0.75 * t
			var s := 0.65 * sin(phase) + 0.35 * (1.0 if sin(phase) >= 0.0 else -1.0)
			var sample := clampi(int(s * env * amp * 32767.0), -32768, 32767)
			data.encode_s16((idx * step_n + i) * 2, sample)
	return _wrap_wav(data)


func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
