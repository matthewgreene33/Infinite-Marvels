class_name LookSounds
extends RefCounted
## One short sound per material, worked out from six numbers in looks.json. Made once, then kept.

const RATE := 22050
static var _made: Dictionary = {}


## row: wave, start Hz, end Hz, share of noise, seconds, wobble Hz.
static func of(name: String, row: Array) -> AudioStreamWAV:
	if _made.has(name):
		return _made[name]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var count := int(row[4] * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var turn := 0.0
	var hiss := 0.0
	var smooth := clampf(row[1] / 2500.0, 0.06, 0.9)  # low sounds rumble, high sounds hiss
	for i in count:
		var x := float(i) / count
		turn += lerpf(row[1], row[2], x) / RATE
		var tone := sin(turn * TAU) + 0.3 * sin(turn * TAU * 2.01)
		if row[0] == "saw":
			tone = fposmod(turn, 1.0) * 1.4 - 0.7
		elif row[0] == "square":
			tone = 0.6 if fposmod(turn, 1.0) < 0.5 else -0.6
		hiss = lerpf(hiss, rng.randf_range(-1.0, 1.0), smooth)
		var wobble := 1.0 - 0.45 * (0.5 + 0.5 * sin(x * row[4] * TAU * row[5])) if row[5] > 0 else 1.0
		var loud := minf(1.0, x * 40.0) * pow(1.0 - x, 1.6) * wobble
		data.encode_s16(i * 2, int(clampf(lerpf(tone * 0.5, hiss * 0.9 / sqrt(smooth), row[3]) * loud, -1.0, 1.0) * 26000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	_made[name] = wav
	return wav
