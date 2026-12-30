extends Node

const SAMPLE_RATE := 22050
const SFX_FILES: Dictionary = {
	"slash": "res://assets/audio/sfx/slash.wav",                       # FGHTImpt_HIT-Smack_HY_PC-002
	"lightning": "res://assets/audio/sfx/lightning.wav",               # DSGNImpt_EXPLOSION-Electric Hit_HY_PC-004
	"fire": "res://assets/audio/sfx/fire.wav",                         # DSGNImpt_EXPLOSION-Pyro Burst_HY_PC-001
	"kinetic_gauntlet": "res://assets/audio/sfx/kinetic_gauntlet.wav", # DSGNImpt_MELEE-Hollow Punch_HY_PC-006
	"bump": "res://assets/audio/sfx/bump.wav",                         # FGHTImpt_HIT-Strong Smack_HY_PC-003
	"move": "res://assets/audio/sfx/move.wav",                         # FEETMisc_STEP-Boots on Generic Ground 2_HY_PC-002
	"death": "res://assets/audio/sfx/death.wav",                       # FGHTImpt_MELEE-Gut Punch_HY_PC-002
	"void": "res://assets/audio/sfx/void.wav",                         # MAGSpel_CAST-Sphere Up_HY_PC-006
	"judgment": "res://assets/audio/sfx/judgment.wav",                 # DSGNMisc_HIT-Fleeting Hit_HY_PC-006
	"frost": "res://assets/audio/sfx/frost.wav",                       # DSGNSynth_BUFF-Execute On Hit_HY_PC-005
	"coin": "res://assets/audio/sfx/coin.wav",                         # DSGNTonl_USABLE-Coin Toss_HY_PC-002
	"level_up": "res://assets/audio/sfx/level_up.wav",                 # MAGAngl_BUFF-Buff Pickup_HY_PC-005
	"splash": "res://assets/audio/sfx/splash.wav",                     # DSGNImpt_EXPLOSION-Cruncher_HY_PC-004
}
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
	_streams["click"] = _make_soft_thump()
	# Undo intentionally uses the previous procedural move sound.
	_streams["undo"] = _make_tone(240.0, 340.0, 0.09, "triangle", 0.35)
	for sfx_key in SFX_FILES.keys():
		var stream := _load_sfx(str(SFX_FILES[sfx_key]))
		if stream != null:
			_streams[str(sfx_key)] = stream


func _load_sfx(res_path: String) -> AudioStream:
	if not ResourceLoader.exists(res_path):
		push_warning("AudioManager: missing SFX file: %s" % res_path)
		return null
	return load(res_path) as AudioStream


func _make_soft_thump() -> AudioStreamWAV:
	# Audible yet quiet, warm woody tactile thump (no harsh 8-bit square beep or pop)
	var dur := 0.068
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(max(n, 1))
		var freq := lerpf(260.0, 92.0, sqrt(t))
		phase += TAU * freq / float(SAMPLE_RATE)
		var attack := minf(1.0, t / 0.045)
		var decay := exp(-t * 5.2)
		var s := sin(phase) * 0.85 + sin(phase * 2.0) * 0.15
		var sample := clampi(int(s * attack * decay * 0.58 * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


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
