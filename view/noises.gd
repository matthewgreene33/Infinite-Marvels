class_name Noises
extends Node
## Fight sounds made from noise and low tones, so the project needs no sound files.
## Each is [seconds, how dull the noise is, how fast it fades, pitch of the thump, how much thump, how much noise].

const KINDS := {
	"swish": [0.22, 0.25, 16.0, 0.0, 0.0, 0.35], "block": [0.12, 0.18, 34.0, 170.0, 0.5, 0.45], "step": [0.09, 0.08, 45.0, 90.0, 0.3, 0.3],
	"thud": [0.26, 0.12, 19.0, 120.0, 0.9, 0.7], "heavy": [0.55, 0.07, 9.0, 78.0, 1.1, 0.8], "slam": [0.8, 0.05, 6.5, 55.0, 1.1, 1.0],
	"shot": [0.6, 0.22, 10.0, 95.0, 0.9, 0.7], "crash": [0.8, 0.28, 7.0, 70.0, 0.4, 0.6], "clang": [0.5, 0.3, 13.0, 430.0, 0.3, 0.15], "deep": [1.1, 0.02, 3.2, 40.0, 1.0, 0.5]}
static var _made := {}
var _last := {}


func play(kind: String, db := 0.0, pitch := 1.0) -> void:
	var now := Engine.get_process_frames()
	if now - _last.get(kind, -99) < 4: return          # the same noise twice at once is only louder
	_last[kind] = now
	var p := AudioStreamPlayer.new()
	p.stream = _wave(kind)
	p.volume_db = minf(db, 0.0) - 8.0
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


static func _wave(kind: String) -> AudioStreamWAV:
	if _made.has(kind): return _made[kind]
	var s: Array = KINDS[kind]
	var hz := 22050
	var n := int(hz * s[0])
	var data := PackedByteArray()
	data.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	var low := 0.0
	for i in n:
		var t := float(i) / hz
		low = lerpf(low, r.randf_range(-1, 1), s[1])
		if kind == "crash" and r.randf() < 0.006 * exp(-t * 3.0): low += r.randf_range(-3, 3)
		var fade: float = exp(-t * s[2]) * (minf(t * 14.0, 1.0) if kind == "swish" else 1.0)
		var v: float = low / sqrt(s[1]) * s[5] * fade
		if s[4] > 0.0: v += sin(TAU * s[3] * (t if kind == "clang" else (1.0 - exp(-t * 9.0)) / 9.0 + t * 0.45)) * exp(-t * s[2] * 0.8) * s[4]
		data.encode_s16(i * 2, int(tanh(v * minf(t * 900.0, 1.0)) * 29000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = hz
	w.data = data
	_made[kind] = w
	return w
