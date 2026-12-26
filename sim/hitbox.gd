class_name Hitbox
extends RefCounted
## Where fists, feet and things thrown actually go, against where the other body actually is. No roll says whether
## something lands: it lands if what was sent overlaps the body. Metres. x runs from the attacker to the other one,
## y is up, z is to the side.

const STEP := 1.0 / 60.0
const FIST := 0.09
## The parts of a standing body: [name, bottom, top, how thick], forward of its own middle by nothing.
const BODY := [["head", 1.58, 1.62, 0.16], ["body", 0.98, 1.36, 0.2], ["leg", 0.12, 0.86, 0.13]]
## A blow: where the fist or foot starts, how high it is going, how far it reaches and which side it comes from.
const MOVES := {
	"jab": {"from": Vector3(0.18, 1.45, -0.06), "high": 1.6, "reach": 0.86, "arc": 0.0},
	"cross": {"from": Vector3(0.05, 1.42, 0.11), "high": 1.55, "reach": 0.9, "arc": 0.02},
	"hook": {"from": Vector3(0.05, 1.45, 0.45), "high": 1.6, "reach": 0.72, "arc": 0.38},
	"body": {"from": Vector3(0.1, 1.2, 0.11), "high": 1.15, "reach": 0.8, "arc": 0.02},
	"kick": {"from": Vector3(0.0, 0.2, 0.18), "high": 1.1, "reach": 1.02, "arc": 0.2},
	"low kick": {"from": Vector3(0.0, 0.15, 0.18), "high": 0.5, "reach": 1.0, "arc": 0.3},
	"high kick": {"from": Vector3(0.0, 0.2, 0.18), "high": 1.62, "reach": 0.98, "arc": 0.35},
	"swing": {"from": Vector3(-0.1, 1.5, 0.6), "high": 1.45, "reach": 1.15, "arc": 0.5},
	"grab": {"from": Vector3(0.15, 1.3, 0.3), "high": 1.25, "reach": 0.85, "arc": 0.1}}


## Where the striking end is, `u` of the way through a blow from 0 to 1, aimed `aim` metres away and `aside` of the middle.
static func path(move: String, u: float, aim: float, aside: float) -> Vector3:
	var m: Dictionary = MOVES[move]
	var from: Vector3 = m.from
	var to := Vector3(minf(aim, m.reach), m.high, aside)
	var at := from.lerp(to, u * u * (3.0 - 2.0 * u))
	at.z += sin(u * PI) * m.arc
	return at


## What somebody has done with their body `u` of the way into a defence: {"duck", "back", "side", "guard"}.
static func stance(kind: String, u: float) -> Dictionary:
	u = clampf(u, 0.0, 1.0)
	return {"duck": 0.42 * u if kind == "duck" else 0.0, "back": 0.34 * u if kind == "lean" else 0.0,
		"side": 0.4 * u if kind == "sidestep" else 0.0, "guard": kind == "guard" and u >= 0.6}


## The part of a body that a ball of `r` at `at` overlaps, "" for none. The body stands at `x`, moved by its stance.
static func part_at(at: Vector3, r: float, x: float, s: Dictionary) -> String:
	for b: Array in BODY:
		var head_down: float = s.duck * (1.0 if b[0] == "head" else 0.7 if b[0] == "body" else 0.0)
		var lean: float = s.back * (1.0 if b[0] == "head" else 0.6 if b[0] == "body" else 0.0)
		var middle := Vector3(x + lean, clampf(at.y, b[1] - head_down, b[2] - head_down), s.side * (1.0 if b[0] != "leg" else 0.5))
		if at.distance_to(middle) <= b[3] + r: return b[0]
	return ""


## Plays out two blows, or one against somebody defending, and says what touched first.
## `a`: {"at": when it starts, "takes": how long it is on its way, "move", "aim": metres, "aside"}
## `b`: the same if they are swinging too, {} if not.
## `guard`: {"kind": "guard"/"duck"/"lean"/"sidestep"/"", "at": when they start to do it}
## `apart` is how far apart their middles are. Returns {"what": "hit"/"blocked"/"met"/"miss", "who": 0 or 1, "part", "t"}.
static func play(a: Dictionary, b: Dictionary, guard: Dictionary, apart: float) -> Dictionary:
	var end: float = a.at + a.takes + 0.08
	if not b.is_empty(): end = maxf(end, b.at + b.takes + 0.08)
	var t: float = minf(a.at, b.get("at", a.at))
	while t <= end:
		var one := Vector3.INF
		var two := Vector3.INF
		if t >= a.at and t <= a.at + a.takes + 0.04: one = path(a.move, clampf((t - a.at) / a.takes, 0.0, 1.0), a.aim, a.aside)
		if not b.is_empty() and t >= b.at and t <= b.at + b.takes + 0.04:
			var p := path(b.move, clampf((t - b.at) / b.takes, 0.0, 1.0), b.aim, b.aside)
			two = Vector3(apart - p.x, p.y, -p.z)          # the other way round
		# Fist against fist, out where neither has reached anybody.
		if one != Vector3.INF and two != Vector3.INF and _arms_meet(one, two, a, b, apart): return {"what": "met", "who": 0, "part": "arm", "t": t}
		if one != Vector3.INF:
			var s := stance(guard.get("kind", ""), (t - guard.get("at", INF)) / 0.1) if guard.get("kind", "") != "" else stance("", 0.0)
			if s.guard and one.x >= apart - 0.34 and one.y >= 1.0: return {"what": "blocked", "who": 0, "part": "arm", "t": t}
			var part := part_at(one, FIST, apart, s)
			if part != "": return {"what": "hit", "who": 0, "part": part, "t": t}
		if two != Vector3.INF:
			var part := part_at(two, FIST, 0.0, stance("", 0.0))
			if part != "": return {"what": "hit", "who": 1, "part": part, "t": t}
		t += STEP
	return {"what": "miss", "who": 0, "part": "", "t": end}


## Whether either fist has run into the other's fist or forearm. Feet and legs count the same way.
static func _arms_meet(one: Vector3, two: Vector3, a: Dictionary, b: Dictionary, apart: float) -> bool:
	var from_a: Vector3 = MOVES[a.move].from
	var theirs: Vector3 = MOVES[b.move].from
	var from_b := Vector3(apart - theirs.x, theirs.y, -theirs.z)
	var fore_a := one.lerp(from_a, 0.4)
	var fore_b := two.lerp(from_b, 0.4)
	return Geometry3D.get_closest_point_to_segment(one, two, fore_b).distance_to(one) <= FIST * 2.2 \
		or Geometry3D.get_closest_point_to_segment(two, one, fore_a).distance_to(two) <= FIST * 2.2


## Something sent through the air. It is aimed at the middle of where the thrower expects them to be; `off` is how far
## the hand or barrel strays there (across, up), and `moved` how far they have got from that spot by the time it arrives.
## `r` is the size of what is flying. Returns the part it meets, "" if it goes past.
static func shot(off: Vector2, moved: float, r: float, aim_high := 1.2) -> String:
	return part_at(Vector3(0.0, aim_high + off.y, off.x - moved), r, 0.0, stance("", 0.0))
