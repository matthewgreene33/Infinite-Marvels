class_name PowerLook
extends Node3D
## Draws one effect of one catalog power. How it looks is the power's material (fire, ice, mind...) and
## icon, combined with the effect's gestures; both are listed in looks.json.
##
##   for look in PowerLook.from_event(event.d.look): add_child(look)
##
## It draws only what `did` says really happened, and never reads or changes the simulation.
## Everything is measured from the strength, so each point from 1 to 100 looks a little bigger, brighter
## and fuller. Each layer is one draw call that moves on the graphics card.

const TILE := 2.0
const SECONDS := 2.2
const CHEST := Vector3(0, 1.2, 0)
const SMALLEST := 0.28   # metres a look reaches at strength 1
const TIMES := 14.0      # how many times farther it reaches at 100
const FAR := 90.0        # metres from the camera where the beacon starts to show
enum {RISE, BURST, FALL, SWIRL, IMPLODE, RING, PATH, LINK, STAND, SHELL, ORBIT, SIGN, STACK, CLING, FIXED}
enum {TUMBLE, UPRIGHT, ALONG, FACE, OUT}

static var _looks: Dictionary = {}
static var _shaders: Dictionary = {}

var power := ""
var effect := ""
var strength := 1.0
var seconds := SECONDS   # 0 keeps it on, for effects that are always on
var age := 0.0
var _layers: Array = []  # [material, spec]
var _far: Node3D
var _voice: AudioStreamPlayer3D
var _ahead := Vector3.RIGHT  # the way the user faces: toward whoever was hit


# --- making one ---

static func looks() -> Dictionary:
	if _looks.is_empty():
		var folder: String = (PowerLook as Script).resource_path.get_base_dir()
		_looks = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("looks.json")))
	return _looks


## d is {power, use, strength, did: [{effect, from: [x, y], to: [[x, y], ...]}]}, in tiles.
## An entry may also have facing: [x, y], for a runner with no target. Nothing happened, or something unknown: no looks.
static func from_event(d: Dictionary, ground := 0.0, loud := true) -> Array[PowerLook]:
	var out: Array[PowerLook] = []
	for done: Dictionary in d.get("did", []):
		var hits: Array[Vector3] = []
		for tile: Array in done.get("to", []):
			hits.append(_metres(tile, ground))
		var way: Array = done.get("facing", [0, 0])
		var look := make(d.power, done.effect, d.strength, _metres(done.from, ground), hits, SECONDS, loud and out.is_empty(), int(d.get("use", 0)), Vector3(way[0], 0, way[1]))
		if look != null:
			out.append(look)
	return out


## hits are the places on the ground of whoever or whatever the effect really changed. Empty means the user alone.
static func make(id: String, what: String, how_strong: float, from: Vector3, hits: Array[Vector3] = [], lasts := SECONDS, loud := false, use := 0, facing := Vector3.ZERO) -> PowerLook:
	if how_strong <= 0.0 or not looks().powers.has(id) or not looks().effects.has(what):
		return null
	var look := PowerLook.new()
	look.power = id
	look.effect = what
	look.seconds = lasts
	look.position = from
	var kind: PackedStringArray = looks().powers[id].split(" ")
	var m: Dictionary = _material_of(kind[0])
	m.icon = kind[1]
	var ends: Array[Vector3] = []
	for h: Vector3 in hits.slice(0, 6):
		ends.append(h - from)
	var flat := (facing if facing != Vector3.ZERO or ends.is_empty() else ends[0]) * Vector3(1, 0, 1)
	if flat.length() > 0.3:
		look._ahead = flat.normalized()
	for word: String in looks().effects[what].split(" "):
		var side := word.get_slice(".", 0)
		var gesture := word.get_slice(".", 1)
		var sign_name := gesture.get_slice(":", 1) if ":" in gesture else m.icon as String
		gesture = gesture.get_slice(":", 0)
		if side == "u":
			look._gesture(gesture, sign_name, m, Vector3.ZERO, 0.0)
		elif side == "t":
			for to: Vector3 in ends if not ends.is_empty() else [Vector3.ZERO] as Array[Vector3]:
				look._gesture(gesture, sign_name, m, to, 0.35 if not ends.is_empty() else 0.0)
		else:
			for to: Vector3 in ends:
				if to.length() > 0.3:
					look._path(gesture, m, to)
	# One more band at the user's feet for every use unlocked so far.
	for i in mini(use, 8):
		look._add(m, {"mode": ORBIT, "turn": TUMBLE, "piece": m.piece, "n": 6 + i * 2, "r": [0.55 + 0.16 * i, 0.12], "h": [0.12 + 0.1 * i, 0.0], "p": [0.05, 0.03], "spin": 1.6 if i % 2 == 0 else -1.6, "full": true})
	look._beacon(m)
	if loud:
		look._sound(kind[0])
	look.set_strength(how_strong)
	look._tick(0.0)
	return look


static func _material_of(name: String) -> Dictionary:
	var row: Array = looks().materials[name]
	var hex: PackedStringArray = row[0].split(" ")
	return {"a": Color(hex[0]), "b": Color(hex[1]), "c": Color(hex[2]), "piece": row[1], "lands": row[2], "travels": row[3], "glow": row[4]}


# --- strength ---

## Metres. Every point adds the same 2.7%, so 91 is as much more than 90 as 11 is more than 10.
static func reach(s: float) -> float:
	return SMALLEST * pow(TIMES, (clampf(s, 0.0, 100.0) - 1.0) / 99.0)


## Changes the strength of a look that is already showing.
func set_strength(s: float) -> void:
	strength = s
	var k := clampf((s - 1.0) / 99.0, 0.0, 1.0)
	var far := reach(s)
	for layer: Array in _layers:
		var mat: ShaderMaterial = layer[0]
		var spec: Dictionary = layer[1]
		mat.set_shader_parameter("radius", spec.r[0] + spec.r[1] * far)
		mat.set_shader_parameter("tall", spec.h[0] + spec.h[1] * far)
		mat.set_shader_parameter("piece", spec.p[0] + spec.p[1] * far)
		mat.set_shader_parameter("amount", float(spec.n) if spec.get("full", false) else lerpf(minf(5.0, spec.n), spec.n, k))
		mat.set_shader_parameter("bright", lerpf(0.62, 1.3, k))
	if _voice != null:
		_voice.volume_db = lerpf(-20.0, 0.0, k)
		_voice.pitch_scale = lerpf(1.35, 0.75, k)


## What a viewer can measure about it. Tests check that each of these grows at every point.
func measure() -> Dictionary:
	var out := {"radius": 0.0, "piece": 0.0, "bright": 0.0, "amount": 0.0}
	for layer: Array in _layers:
		for key: String in out:
			out[key] += layer[0].get_shader_parameter(key)
	return out


func _process(delta: float) -> void:
	_tick(delta)


func _tick(delta: float) -> void:
	age += delta
	for layer: Array in _layers:
		layer[0].set_shader_parameter("age", age)
	if _far.is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		_far.visible = cam != null and cam.global_position.distance_to(global_position) > FAR
	if seconds > 0.0 and age >= seconds:
		queue_free()


# --- gestures ---

func _lands(m: Dictionary, at: Vector3, wait: float) -> void:
	_gesture(m.lands, "", m, at, wait)


func _gesture(name: String, icon: String, m: Dictionary, at: Vector3, wait: float) -> void:
	var mid := at + CHEST
	var P: String = m.piece
	match name:
		"hit":
			_lands(m, at, wait)
			_flash(m, mid, wait)
		"rise": _add(m, {"mode": RISE, "turn": UPRIGHT, "piece": P, "n": 40, "at": at, "r": [0.25, 0.32], "h": [0.7, 1.0], "p": [0.1, 0.2], "period": 0.9}, wait)
		"blaze":
			_add(m, {"mode": RISE, "turn": UPRIGHT, "piece": P, "n": 60, "at": at, "r": [0.2, 0.5], "h": [0.4, 0.95], "p": [0.12, 0.26], "period": 0.8}, wait)
			_add(m, {"mode": RISE, "turn": TUMBLE, "piece": "grain", "n": 24, "at": at, "r": [0.2, 0.5], "h": [0.8, 1.5], "p": [0.03, 0.03], "period": 1.4}, wait)
			_flash(m, at + Vector3(0, 0.6, 0), wait)
		"burst": _add(m, {"mode": BURST, "turn": ALONG, "piece": P, "n": 44, "at": mid, "r": [0.4, 0.85], "p": [0.08, 0.16], "period": 0.75, "once": true}, wait)
		"splash": _add(m, {"mode": BURST, "turn": ALONG, "piece": P, "n": 44, "at": mid, "r": [0.4, 0.7], "p": [0.07, 0.13], "drop": 2.6, "period": 0.95, "once": true}, wait)
		"shatter": _add(m, {"mode": BURST, "turn": TUMBLE, "piece": "shard", "n": 26, "at": mid, "r": [0.3, 0.55], "p": [0.09, 0.16], "drop": 1.8, "period": 1.0, "once": true, "swap": true}, wait)
		"fall": _add(m, {"mode": FALL, "turn": TUMBLE, "piece": P, "n": 36, "at": at, "r": [0.4, 0.45], "h": [1.9, 0.6], "p": [0.08, 0.13], "period": 1.3}, wait)
		"rain":
			_add(m, {"mode": CLING, "turn": TUMBLE, "piece": "puff", "n": 26, "at": at + Vector3(0, 4.2, 0), "r": [1.0, 1.1], "h": [0.4, 0.25], "p": [0.5, 0.32], "glow": 0.0}, 0.0)
			_add(m, {"mode": FALL, "turn": UPRIGHT, "piece": "streak", "n": 90, "at": at, "r": [0.9, 1.1], "h": [4.0, 0.0], "p": [0.35, 0.08], "period": 0.55}, 0.15)
		"strike": _add(m, {"mode": LINK, "turn": ALONG, "piece": "beam", "n": 9, "full": true, "from": at + Vector3(0.6, 6.5, 0), "to": at, "p": [0.05, 0.06], "jitter": 0.6, "glow": 1.0, "swap": true}, wait)
		"swirl": _add(m, {"mode": SWIRL, "turn": ALONG, "piece": P, "n": 54, "at": at, "r": [0.4, 0.42], "h": [1.4, 0.8], "p": [0.09, 0.15], "period": 1.1}, wait)
		"implode": _add(m, {"mode": IMPLODE, "turn": ALONG, "piece": P, "n": 40, "at": mid, "r": [0.7, 0.75], "p": [0.09, 0.15], "period": 0.8}, wait)
		"ring":
			_add(m, {"mode": RING, "turn": OUT, "piece": P, "n": 30, "at": at + Vector3(0, 0.15, 0), "r": [0.6, 1.0], "p": [0.08, 0.15], "period": 0.8}, wait)
			_hoops(m, at, 2, wait)
		"ripple": _hoops(m, at, 4, wait)
		"pulse":
			_hoops(m, at, 3, wait)
			_add(m, {"mode": RING, "turn": OUT, "piece": P, "n": 24, "at": at + Vector3(0, 0.4, 0), "r": [0.7, 1.25], "p": [0.07, 0.12], "period": 1.0}, wait)
		"stand": _add(m, {"mode": STAND, "turn": OUT, "piece": P, "n": 26, "at": at, "r": [0.45, 0.4], "p": [0.22, 0.3], "lean": 0.45, "full": true}, wait)
		"spikes": _add(m, {"mode": SHELL, "turn": OUT, "piece": "shard", "n": 40, "at": mid, "r": [0.55, 0.2], "p": [0.16, 0.2]}, wait)
		"shell": _add(m, {"mode": SHELL, "turn": OUT, "piece": P, "n": 44, "at": mid, "r": [1.0, 0.25], "p": [0.1, 0.1], "spin": 0.5}, wait)
		"plates": _add(m, {"mode": SHELL, "turn": OUT, "piece": "plate", "n": 30, "full": true, "at": mid, "r": [0.62, 0.12], "p": [0.24, 0.14], "spin": 0.0}, wait)
		"cling": _add(m, {"mode": CLING, "turn": TUMBLE, "piece": P, "n": 46, "at": mid, "r": [0.6, 0.4], "h": [0.8, 0.25], "p": [0.1, 0.16]}, wait)
		"cloud": _add(m, {"mode": CLING, "turn": TUMBLE, "piece": "puff", "n": 60, "at": at + Vector3(0, 1.0, 0), "r": [1.0, 0.6], "h": [0.9, 0.2], "p": [0.42, 0.22]}, wait)
		"calm": _add(m, {"mode": ORBIT, "turn": TUMBLE, "piece": P, "n": 14, "at": at, "r": [0.7, 0.18], "h": [1.0, 0.1], "p": [0.09, 0.07], "spin": 0.6}, wait)
		"halo": _add(m, {"mode": ORBIT, "turn": FACE, "piece": icon, "n": 6, "full": true, "at": at, "r": [0.55, 0.14], "h": [2.2, 0.08], "p": [0.16, 0.09], "spin": 1.2}, wait)
		"sign": _add(m, {"mode": SIGN, "turn": FACE, "piece": icon, "n": 1, "at": at, "h": [2.45, 0.3], "p": [0.3, 0.13]}, wait)
		"lift": _add(m, {"mode": STACK, "turn": UPRIGHT, "piece": "hoop", "n": 5, "full": true, "at": at, "r": [0.5, 0.16], "h": [1.9, 0.45], "period": 1.0}, wait)
		"press": _add(m, {"mode": STACK, "turn": UPRIGHT, "piece": "hoop", "n": 5, "full": true, "at": at, "r": [0.6, 0.2], "h": [2.2, 0.4], "period": -0.8}, wait)
		"rings": _add(m, {"mode": STACK, "turn": UPRIGHT, "piece": "hoop", "n": 3, "full": true, "at": at + Vector3(0, 0.55, 0), "r": [0.5, 0.08], "h": [1.1, 0.0], "p": [1.5, 0.7], "period": 1000.0}, wait)
		"collar": _add(m, {"mode": ORBIT, "turn": ALONG, "piece": P, "n": 16, "at": at, "r": [0.32, 0.07], "h": [1.5, 0.0], "p": [0.1, 0.07], "spin": 3.0}, wait)
		"blindfold": _add(m, {"mode": ORBIT, "turn": OUT, "piece": "plate", "n": 14, "full": true, "at": at, "r": [0.34, 0.08], "h": [1.7, 0.0], "p": [0.16, 0.08], "spin": 0.4, "swap": true}, wait)
		"helm": _add(m, {"mode": SHELL, "turn": OUT, "piece": "hex", "n": 26, "at": at + Vector3(0, 1.75, 0), "r": [0.42, 0.13], "p": [0.13, 0.07], "spin": 0.7}, wait)
		"echo": _add(m, {"mode": STACK, "turn": FACE, "piece": "person", "n": 3, "full": true, "at": at + Vector3(0, 1.0, 0), "r": [1.0, 0.0], "p": [0.0, 1.0], "side": [0.3, 0.13], "period": 1.6, "clear": 0.35}, wait)
		"vanish": _add(m, {"mode": CLING, "turn": TUMBLE, "piece": "grain", "n": 60, "at": mid, "r": [0.4, 0.2], "h": [0.9, 0.12], "p": [0.05, 0.03], "clear": 0.6}, wait)
		"streaks": _add(m, {"mode": PATH, "turn": ALONG, "piece": "streak", "n": 34, "from": mid, "to": mid - _ahead * 3.0, "r": [0.35, 0.12], "p": [0.3, 0.2], "period": 0.45}, wait)
		"steps": _add(m, {"mode": STACK, "turn": UPRIGHT, "piece": "plate", "n": 6, "at": at, "r": [0.4, 0.14], "h": [2.4, 0.7], "p": [1.0, 0.0], "period": 1.4}, wait)
		"cushion": _add(m, {"mode": STACK, "turn": UPRIGHT, "piece": "hoop", "n": 4, "full": true, "at": at, "r": [0.7, 0.3], "h": [0.5, 0.12], "period": 2.4}, wait)
		"gate":
			_add(m, {"mode": FIXED, "turn": FACE, "piece": "hoop_up", "n": 1, "at": at + Vector3(0, 1.3, -0.7), "r": [0.9, 0.3], "p": [1.0, 0.0]}, wait)
			_add(m, {"mode": FIXED, "turn": FACE, "piece": "disc", "n": 1, "at": at + Vector3(0, 1.3, -0.75), "r": [1.7, 0.57], "p": [1.0, 0.0], "clear": 0.55, "swap": true}, wait)
			_add(m, {"mode": IMPLODE, "turn": ALONG, "piece": P, "n": 26, "at": at + Vector3(0, 1.3, -0.6), "r": [0.9, 0.4], "p": [0.06, 0.1], "period": 1.1}, wait)
		"mirror": _add(m, {"mode": ORBIT, "turn": OUT, "piece": "plate", "n": 6, "full": true, "at": at, "r": [1.0, 0.35], "h": [1.2, 0.0], "p": [0.5, 0.2], "spin": 1.5}, wait)
		"dome":
			_add(m, {"mode": FIXED, "turn": UPRIGHT, "piece": "dome", "n": 1, "at": at, "r": [1.15, 0.5], "p": [1.0, 0.0], "clear": 0.3}, wait)
			_add(m, {"mode": SHELL, "turn": OUT, "piece": P, "n": 26, "at": at, "r": [1.2, 0.52], "p": [0.08, 0.1], "spin": 0.3, "half": true}, wait)
		"casing":
			_add(m, {"mode": FIXED, "turn": UPRIGHT, "piece": "shard", "n": 1, "at": mid, "r": [2.3, 0.18], "p": [1.0, 0.0], "clear": 0.5}, wait)
			_add(m, {"mode": STAND, "turn": OUT, "piece": P, "n": 18, "at": at, "r": [0.5, 0.2], "p": [0.14, 0.13], "lean": 0.5}, wait)
		"wall": _add(m, {"mode": STAND, "turn": UPRIGHT, "piece": P, "n": 40, "at": at, "r": [0.8, 0.9], "p": [0.45, 0.45], "line": true, "full": true}, wait)
		"strings": _add(m, {"mode": STAND, "turn": UPRIGHT, "piece": "string", "n": 5, "full": true, "at": at + Vector3(0, 1.4, 0), "r": [0.4, 0.05], "p": [1.8, 0.5]}, wait)
		"knit": _add(m, {"mode": IMPLODE, "turn": TUMBLE, "piece": "cube", "n": 40, "at": mid, "r": [0.5, 0.4], "p": [0.07, 0.09], "period": 1.2}, wait)
		"dial":
			_add(m, {"mode": FIXED, "turn": UPRIGHT, "piece": "dialface", "n": 1, "at": at + Vector3(0, 0.08, 0), "r": [0.9, 0.55], "p": [1.0, 0.0]}, wait)
			_add(m, {"mode": FIXED, "turn": UPRIGHT, "piece": "dialhand", "n": 1, "at": at + Vector3(0, 0.12, 0), "r": [0.9, 0.55], "p": [1.0, 0.0], "spin": 2.6, "swap": true}, wait)
		"pillar": _add(m, {"mode": RISE, "turn": UPRIGHT, "piece": "streak", "n": 46, "at": at, "r": [0.45, 0.2], "h": [2.4, 1.3], "p": [0.5, 0.35], "period": 0.9}, wait)
		"cracks": _add(m, {"mode": STAND, "turn": OUT, "piece": "crack", "n": 12, "at": at + Vector3(0, 0.05, 0), "r": [0.05, 0.02], "p": [0.7, 0.85], "lean": 1.52, "swap": true, "full": true}, wait)
		"gaze": _add(m, {"mode": PATH, "turn": ALONG, "piece": "arc", "n": 9, "full": true, "from": at + Vector3(0, 1.7, 0), "to": at + _ahead * 2.8 + Vector3(0, 1.5, 0), "r": [0.0, 0.0], "p": [0.35, 0.3], "period": 1.3, "widen": 1.0}, wait)
		"hark": _add(m, {"mode": PATH, "turn": ALONG, "piece": "arc", "n": 9, "full": true, "from": at - _ahead * 2.8 + Vector3(0, 1.7, 0), "to": at + Vector3(0, 1.7, 0), "r": [0.0, 0.0], "p": [0.3, 0.26], "period": 1.3, "widen": -1.0}, wait)
		"alarm": _add(m, {"mode": BURST, "turn": ALONG, "piece": "streak", "n": 14, "full": true, "at": at + Vector3(0, 1.85, 0), "r": [0.7, 0.4], "p": [0.2, 0.13], "period": 0.55, "swap": true}, wait)
		"unlock": _add(m, {"mode": BURST, "turn": TUMBLE, "piece": "chainlink", "n": 14, "at": mid, "r": [0.7, 0.35], "p": [0.16, 0.1], "drop": 2.0, "period": 1.1, "once": true}, wait)
		"reach": _add(m, {"mode": LINK, "turn": ALONG, "piece": "beam", "n": 9, "full": true, "from": mid, "to": at + _ahead * 2.7 + Vector3(0, 1.6, 0), "p": [0.09, 0.05], "wave": 0.35}, wait)
		"orb":
			_add(m, {"mode": FIXED, "turn": TUMBLE, "piece": "bubble", "n": 1, "at": at + Vector3(0, 2.9, 0), "r": [0.4, 0.42], "p": [1.0, 0.0], "spin": 0.8}, wait)
			_add(m, {"mode": SHELL, "turn": OUT, "piece": P, "n": 30, "at": at + Vector3(0, 2.9, 0), "r": [0.35, 0.4], "p": [0.1, 0.2], "spin": 0.8}, wait)
			_flash(m, at + Vector3(0, 2.9, 0), wait)
		"pool":
			_add(m, {"mode": FIXED, "turn": UPRIGHT, "piece": "slab", "n": 1, "at": at + Vector3(0, 0.25, 0), "r": [1.0, 1.0], "p": [1.0, 0.0], "clear": 0.6}, wait)
			_add(m, {"mode": CLING, "turn": TUMBLE, "piece": P, "n": 40, "at": at + Vector3(0, 0.25, 0), "r": [0.9, 0.95], "h": [0.12, 0.05], "p": [0.09, 0.12]}, wait)
		_: push_error("PowerLook has no gesture called " + name)


## From the user to whoever was hit.
func _path(name: String, m: Dictionary, to: Vector3) -> void:
	var a := CHEST + to.normalized() * 0.4
	var b := to + CHEST
	var P: String = m.piece
	if name == "shot":
		name = m.travels
	if name == "douse":  # fire goes out by being pulled away, everything else is thrown on it
		name = "drain" if P == "flame" else m.travels
	match name:
		"stream": _add(m, {"mode": PATH, "turn": ALONG, "piece": P, "n": 60, "from": a, "to": b, "r": [0.05, 0.14], "p": [0.1, 0.17], "period": 0.5, "widen": 0.6})
		"shards": _add(m, {"mode": PATH, "turn": ALONG, "piece": P, "n": 18, "from": a, "to": b, "r": [0.1, 0.13], "p": [0.16, 0.22], "period": 0.4})
		"lob": _add(m, {"mode": PATH, "turn": TUMBLE, "piece": P, "n": 16, "from": a, "to": b, "r": [0.05, 0.12], "p": [0.12, 0.2], "period": 0.7, "arc": 1.3})
		"hop": _add(m, {"mode": PATH, "turn": FACE, "piece": P, "n": 12, "from": a, "to": b, "r": [0.05, 0.1], "p": [0.12, 0.16], "period": 1.0, "arc": 0.8})
		"beam":
			_add(m, {"mode": LINK, "turn": ALONG, "piece": "beam", "n": 1, "from": a, "to": b, "p": [0.04, 0.11], "glow": 1.0})
			_add(m, {"mode": PATH, "turn": ALONG, "piece": P, "n": 24, "from": a, "to": b, "r": [0.08, 0.2], "p": [0.05, 0.1], "period": 0.45})
		"jag":
			_add(m, {"mode": LINK, "turn": ALONG, "piece": "beam", "n": 10, "full": true, "from": a, "to": b, "p": [0.035, 0.05], "jitter": 0.35, "glow": 1.0})
			_add(m, {"mode": LINK, "turn": ALONG, "piece": "beam", "n": 10, "full": true, "from": a, "to": b, "p": [0.015, 0.035], "jitter": 0.7, "seed": 5.0, "glow": 1.0, "swap": true})
		"thread":
			for i in 3:
				_add(m, {"mode": LINK, "turn": ALONG, "piece": "beam", "n": 12, "full": true, "from": a + Vector3(0, 0.12 * i, 0), "to": b + Vector3(0, 0.25 * i - 0.2, 0), "p": [0.02, 0.035], "wave": 0.16 + 0.1 * i, "seed": i * 2.1, "swap": i == 1})
		"wave": _add(m, {"mode": PATH, "turn": ALONG, "piece": "arc", "n": 7, "full": true, "from": a, "to": b, "r": [0.0, 0.0], "p": [0.3, 0.33], "period": 0.9, "widen": 0.9})
		"scream": _add(m, {"mode": PATH, "turn": ALONG, "piece": "hoop_along", "n": 9, "full": true, "from": a + Vector3(0, 0.5, 0), "to": b, "r": [0.0, 0.0], "p": [0.2, 0.32], "period": 0.7, "widen": 1.6})
		"punch": _add(m, {"mode": PATH, "turn": ALONG, "piece": "streak", "n": 40, "from": a, "to": b, "r": [0.12, 0.2], "p": [0.3, 0.3], "period": 0.3})
		"gust": _add(m, {"mode": PATH, "turn": ALONG, "piece": "ribbon", "n": 44, "from": a, "to": b * 1.15, "r": [0.2, 0.42], "p": [0.25, 0.24], "period": 0.7})
		"drain": _add(m, {"mode": PATH, "turn": ALONG, "piece": P, "n": 40, "from": b, "to": a, "r": [0.06, 0.13], "p": [0.09, 0.13], "period": 0.8, "arc": 0.5, "widen": -0.6})
		"steps": _add(m, {"mode": PATH, "turn": FACE, "piece": "paw", "n": 9, "full": true, "from": Vector3(0, 0.3, 0), "to": to + Vector3(0, 0.3, 0), "r": [0.05, 0.0], "p": [0.12, 0.06], "period": 1.8})
		"pack": _add(m, {"mode": PATH, "turn": FACE, "piece": "paw", "n": 30, "from": Vector3(0, 0.4, 0), "to": to + Vector3(0, 0.8, 0), "r": [0.3, 0.25], "p": [0.12, 0.1], "period": 0.8, "arc": 0.4})
		_: push_error("PowerLook has no path called " + name)


func _hoops(m: Dictionary, at: Vector3, many: int, wait: float) -> void:
	_add(m, {"mode": RING, "turn": UPRIGHT, "piece": "hoop", "n": many, "full": true, "at": at + Vector3(0, 0.12, 0), "r": [0.7, 1.1], "p": [0.0, 0.0], "hoop": true, "period": 1.0}, wait)


func _flash(m: Dictionary, at: Vector3, wait: float) -> void:
	if m.glow >= 0.5:
		_add(m, {"mode": FIXED, "turn": FACE, "piece": "halo", "n": 1, "at": at, "r": [1.0, 1.1], "p": [1.0, 0.0], "glow": 1.0, "halo": true, "nearer": 0.7}, wait)


## A thin column that shows only from the skyline, where the look itself is a few dots.
func _beacon(m: Dictionary) -> void:
	_add(m, {"mode": FIXED, "turn": UPRIGHT, "piece": "column", "n": 1, "r": [9.0, 5.0], "p": [1.0, 0.0], "clear": 0.45})
	_far = get_child(get_child_count() - 1)
	_far.visible = false


# --- layers ---

func _add(m: Dictionary, spec: Dictionary, wait := 0.0) -> void:
	for key: String in ["r", "h", "p"]:
		spec[key] = spec.get(key, [0.0, 0.0])
	var mat := ShaderMaterial.new()
	mat.shader = _shader("add" if spec.get("halo", false) else "clear" if spec.has("clear") else "solid")
	var colors: Array = [m.b, m.a, m.c] if spec.get("swap", false) else [m.a, m.b, m.c]
	for i in 3:
		mat.set_shader_parameter(["ca", "cb", "cc"][i], Vector3(colors[i].r, colors[i].g, colors[i].b))
	mat.set_shader_parameter("mode", spec.mode)
	mat.set_shader_parameter("turn", spec.turn)
	mat.set_shader_parameter("from", spec.get("from", spec.get("at", Vector3.ZERO)))
	mat.set_shader_parameter("to", spec.get("to", Vector3.ZERO))
	mat.set_shader_parameter("total", float(spec.n))
	mat.set_shader_parameter("glow", spec.get("glow", m.glow))
	mat.set_shader_parameter("wait", wait if seconds > 0.0 else 0.0)
	mat.set_shader_parameter("life", seconds)
	for key: String in ["period", "drop", "spin", "arc", "widen", "jitter", "wave", "seed", "lean", "clear", "nearer"]:
		if spec.has(key):
			mat.set_shader_parameter(key, spec[key])
	for key: String in ["once", "line", "half", "hoop"]:
		mat.set_shader_parameter(key, spec.get(key, false))
	mat.set_shader_parameter("facing", _ahead)
	mat.set_shader_parameter("side", Vector2(spec.side[0], spec.side[1]) if spec.has("side") else Vector2.ZERO)
	var node := MultiMeshInstance3D.new()
	node.multimesh = LookPieces.many(spec.piece, spec.n)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 90, 80))
	add_child(node)
	_layers.append([mat, spec])


static func _shader(kind: String) -> Shader:
	if not _shaders.has(kind):
		var folder: String = (PowerLook as Script).resource_path.get_base_dir()
		var code: String = load(folder.path_join("look.gdshader")).code
		if kind != "solid":
			code = code.replace("//CLEAR ", "").replace("cull_disabled", "cull_disabled, depth_draw_never" + (", blend_add" if kind == "add" else ""))
		var shader := Shader.new()
		shader.code = code
		_shaders[kind] = shader
	return _shaders[kind]


func _sound(material_name: String) -> void:
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = LookSounds.of(material_name, looks().materials[material_name][5])
	_voice.unit_size = 12.0
	_voice.position = CHEST
	_voice.autoplay = true
	add_child(_voice)


static func _metres(tile: Array, ground: float) -> Vector3:
	return Vector3((tile[0] + 0.5) * TILE, ground, (tile[1] + 0.5) * TILE)
