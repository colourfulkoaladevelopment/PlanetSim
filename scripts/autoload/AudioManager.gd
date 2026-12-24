extends Node

const SAMPLE_RATE: int = 22050
var player: AudioStreamPlayer
var streams: Dictionary = {}

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.volume_db = -8.0
	add_child(player)
	streams["click"] = _synth_tone(660.0, 880.0, 0.06, "sine")
	streams["build"] = _synth_tone(220.0, 140.0, 0.12, "square")
	streams["era_up"] = _synth_chord([440.0, 554.37, 659.25, 880.0], 0.45)
	streams["alert"] = _synth_tone(520.0, 260.0, 0.28, "saw")

func play_sfx(sfx_name: String) -> void:
	if streams.has(sfx_name) and player != null:
		player.stream = streams[sfx_name]
		player.play()

func _synth_tone(f_start: float, f_end: float, dur: float, wave: String) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(maxi(1, count))
		var freq: float = lerpf(f_start, f_end, t)
		var env: float = (1.0 - t) * minf(1.0, t * 20.0)
		phase += (freq * TAU) / float(SAMPLE_RATE)
		var s: float = sin(phase)
		if wave == "square":
			s = 1.0 if s >= 0.0 else -1.0
		elif wave == "saw":
			s = fmod(phase / PI, 2.0) - 1.0
		buf.encode_s16(i * 2, int(clampf(s * env * 0.45, -1.0, 1.0) * 32767.0))
	return _make_wav(buf)

func _synth_chord(freqs: Array, dur: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(maxi(1, count))
		var env: float = (1.0 - t) * minf(1.0, t * 15.0)
		var mix: float = 0.0
		for f in freqs:
			mix += sin((float(i) / float(SAMPLE_RATE)) * float(f) * TAU)
		mix /= maxf(1.0, float(freqs.size()))
		buf.encode_s16(i * 2, int(clampf(mix * env * 0.55, -1.0, 1.0) * 32767.0))
	return _make_wav(buf)

func _make_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav