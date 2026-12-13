class_name Sfx
extends Node
## Plays the sim's tone events. Port of web/game.js sound(): an oscillator with an exponential
## frequency ramp and an exponential gain envelope, rendered once to an AudioStreamWAV and cached.

const RATE := 22050
const VOICES := 8

var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(ev: Array) -> void:
	var key := str(ev)
	if not _cache.has(key):
		_cache[key] = synth(ev[0], ev[1], ev[2], ev[3], ev[4])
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
