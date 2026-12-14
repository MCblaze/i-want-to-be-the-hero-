class_name Sfx
extends Node
## Plays the sim's tone events. Port of web/game.js sound(): an oscillator with an exponential
## frequency ramp and an exponential gain envelope, rendered once to an AudioStreamWAV and cached.

const RATE := 22050
const VOICES := 8

var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var rich: bool = false  # layered synthesis for the new level; the legacy level keeps the original single oscillator
var _amb: AudioStreamPlayer


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(ev: Array) -> void:
	var key := str(ev) + ("r" if rich else "")
	if not _cache.has(key):
		_cache[key] = synth_rich(ev[0], ev[1], ev[2], ev[3], ev[4]) if rich else synth(ev[0], ev[1], ev[2], ev[3], ev[4])
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _cache[key]
	p.play()


static func synth(freq: float, end_freq: float, duration: float, type: String, volume: float) -> AudioStreamWAV:
	var n := maxi(1, int(duration * RATE))
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var ratio := end_freq / freq
	var gain_ratio := 0.0001 / volume
	for i in n:
		var t := float(i) / float(n)
		phase += freq * pow(ratio, t) / RATE
		var f := phase - floorf(phase)
		var w := 0.0
		match type:
			"square":
				w = 1.0 if f < 0.5 else -1.0
			"sawtooth":
				w = 2.0 * f - 1.0
			"triangle":
				w = 4.0 * absf(f - 0.5) - 1.0
			_:
				w = sin(TAU * phase)
		var s := int(clampf(w * volume * pow(gain_ratio, t), -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _osc(type: String, phase: float) -> float:
	var f := phase - floorf(phase)
	match type:
		"square":
			return 1.0 if f < 0.5 else -1.0
		"sawtooth":
			return 2.0 * f - 1.0
		"triangle":
			return 4.0 * absf(f - 0.5) - 1.0
	return sin(TAU * phase)


## Layered version of one tone event: soft attack, fundamental, an octave partial and a detuned copy for body,
## a noise burst on falling (impact) or rough (sawtooth) events, a one-pole smoothing of harsh waves, and a short echo.
## Deterministic: the noise comes from a fixed-seed generator so the same event always renders the same samples.
static func synth_rich(freq: float, end_freq: float, duration: float, type: String, volume: float) -> AudioStreamWAV:
	var tail := 0.12
	var n := maxi(1, int((duration + tail) * RATE))
	var body := maxi(1, int(duration * RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratio := end_freq / freq
	var gain_ratio := 0.0001 / volume
	var impact := end_freq < freq * 0.8 or type == "sawtooth"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq * 7.0 + end_freq * 3.0 + duration * 1000.0)
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var lp := 0.0
	var nlp := 0.0
	for i in body:
		var t := float(i) / float(body)
		var fr := freq * pow(ratio, t)
		ph1 += fr / RATE
		ph2 += fr * 2.0 / RATE
		ph3 += fr * 1.006 / RATE
		var w := _osc(type, ph1) * 0.62 + sin(TAU * ph2) * 0.2 + _osc(type, ph3) * 0.3
		if type == "square" or type == "sawtooth":
			lp += (w - lp) * 0.38
			w = lp
		if impact:
			var nz := rng.randf_range(-1.0, 1.0)
			nlp += (nz - nlp) * (0.25 + 0.5 * (1.0 - t))
			w += nlp * (0.9 * (1.0 - t))
		var att := minf(1.0, float(i) / 90.0)
		buf[i] = w * volume * pow(gain_ratio, t) * att * 1.25
	# echo tail
	var d1 := int(0.045 * RATE)
	var d2 := int(0.09 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := buf[i]
		if i >= d1:
			v += buf[i - d1] * 0.28
		if i >= d2:
			v += buf[i - d2] * 0.14
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A seamless, quiet looping bed of soft wind with a slow swell. Ambient only: never part of the sim.
static func ambient_loop(seconds: float = 6.0) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		var swell := 0.55 + 0.45 * sin(TAU * t * 2.0)
		var edge := minf(1.0, minf(t, 1.0 - t) * 40.0)  # fade at the loop seam so there is no click
		data.encode_s16(i * 2, int(clampf(lp * 2.2 * swell * edge * 0.18, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


func start_ambient() -> void:
	if _amb != null:
		return
	_amb = AudioStreamPlayer.new()
	_amb.stream = ambient_loop()
	_amb.volume_db = -6.0
	add_child(_amb)
	_amb.play()
