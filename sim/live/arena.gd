class_name LiveArena
extends RefCounted
## A fight with no turns and no chunks. One clock, a thirtieth of a second at a time. Everybody who can act is
## acting, every fist, foot, bolt and slab is somewhere in the street at every instant, and it hurts whoever it
## touches. Being hit stops what you were doing and moves you, so the rest of a combination swings at whatever is
## there now. Whoever draws this reads the same positions, so what is seen is what was judged.
## The same seed always plays out the same way.

const DT := 1.0 / 30.0
const SUB := 3               # contact is tested this many times a tick, so a quick fist does not skip over anybody
const G := 14.0
const FIST := 0.12

## start, active and recovery in seconds; how far it reaches, how high, how wide it swings; harm; how fast it sends
## them in m/s; how long they reel; stamina; which limb
const MOVES := {
	"jab": {"start": 0.11, "active": 0.09, "rest": 0.09, "reach": 0.86, "high": 1.55, "arc": 0.0, "dmg": 3.0, "push": 1.6, "stun": 0.24, "stam": 3.0, "limb": "l"},
	"cross": {"start": 0.13, "active": 0.09, "rest": 0.13, "reach": 0.92, "high": 1.48, "arc": 0.02, "dmg": 4.5, "push": 2.2, "stun": 0.3, "stam": 4.0, "limb": "r"},
	"hook": {"start": 0.16, "active": 0.1, "rest": 0.16, "reach": 0.8, "high": 1.56, "arc": 0.5, "dmg": 6.0, "push": 3.0, "stun": 0.34, "stam": 5.0, "limb": "l"},
	"kick": {"start": 0.2, "active": 0.11, "rest": 0.2, "reach": 1.1, "high": 1.05, "arc": 0.3, "dmg": 7.0, "push": 3.6, "stun": 0.36, "stam": 7.0, "limb": "foot"},
	"launcher": {"start": 0.36, "active": 0.11, "rest": 0.36, "reach": 0.98, "high": 1.35, "arc": 0.2, "dmg": 12.0, "push": 10.0, "stun": 0.6, "stam": 16.0, "limb": "r"},
	"dive": {"start": 0.05, "active": 0.3, "rest": 0.25, "reach": 0.9, "high": 1.1, "arc": 0.0, "dmg": 10.0, "push": 9.0, "stun": 0.6, "stam": 10.0, "limb": "r"},
}
const COMBOS := [["jab", "cross", "hook"], ["jab", "cross", "launcher"], ["jab", "kick"], ["cross", "hook", "launcher"], ["jab", "jab", "kick", "launcher"], ["kick"], ["hook", "launcher"]]

var t := 0.0
var rng := RandomNumberGenerator.new()
var map                      # for walls and roofs; null is open ground
var fighters: Array = []     # of Dictionary
var shots: Array = []        # things in the air: fire, bolts, slabs
var events: Array = []       # {t, kind, a, b, at, ...}, in the order they happened
var over := -1.0             # when one side had nobody left


func _init(seed_: int, district = null) -> void:
	rng.seed = seed_
	map = district


## who: {name, team, coat, strength, flight, speed, fire, blast, metal, skill, build}
func add(who: Dictionary, at: Vector3) -> Dictionary:
	var f := {"name": "", "team": 0, "coat": "blue", "strength": 0.0, "flight": 0.0, "speed": 0.0, "fire": 0.0, "blast": 0.0, "metal": false, "skill": 0.6, "build": "medium"}
	f.merge(who, true)
	f.merge({"id": fighters.size(), "pos": at, "vel": Vector3.ZERO, "face": 0.0, "hp": 100.0, "stam": 100.0, "power": 100.0,
		"state": "free", "since": 0.0, "for": 0.0, "move": "", "combo": [], "step": 0, "serial": 0, "struck": [], "aim": Vector3.ZERO,
		"tip": Vector3.ZERO, "target": -1, "think": 0.0, "saw": {}, "guard": "", "burn": 0.0, "cool": 0.0, "shoot_cool": 1.0, "airy": false,
		"air_for": 0.0, "carry": -1, "held_by": -1, "helping": -1, "last_hit_by": -1, "last_hit_at": -9.0, "combo_hits": 0, "too_heavy": [], "slab": false, "side": 1.0 if fighters.size() % 2 == 0 else -1.0}, true)
	f.mass = {"slim": 62.0, "medium": 78.0, "heavy": 98.0}[f.build] * (2.6 if f.metal else 1.0)
	fighters.append(f)
	return f


# ---- what anybody is ----

static func up(f: Dictionary) -> bool: return f.state != "out"
func flies(f: Dictionary) -> bool: return f.flight > 0.0
func run_speed(f: Dictionary) -> float: return (5.2 + 0.07 * f.speed) * (1.0 if f.stam > 20.0 else 0.6) * (0.85 if f.metal else 1.0)
func quick(f: Dictionary) -> float: return 1.0 + f.speed / 160.0
func ahead(f: Dictionary) -> Vector3: return Vector3(sin(f.face), 0, cos(f.face))
func middle(f: Dictionary) -> Vector3:
	return f.pos + Vector3.UP * (0.35 if f.state in ["down", "out"] else 0.75 if f.state == "guard" and f.guard == "duck" else 1.05)

## The parts of a body as it stands right now, for whatever is flying at it: [name, bottom, top, thickness].
func body(f: Dictionary) -> Array:
	var p: Vector3 = f.pos
	if f.state in ["down", "out"]:
		var along := ahead(f) * 0.6
		return [["body", p - along + Vector3.UP * 0.2, p + along + Vector3.UP * 0.2, 0.22]]
	if f.state == "launched": return [["body", p + Vector3(0, 0.55, 0), p + Vector3(0, 1.45, 0), 0.3]]
	var duck: float = 0.55 if f.state == "guard" and f.guard == "duck" and t - f.since > 0.08 else 0.0
	return [["head", p + Vector3(0, 1.58 - duck, 0), p + Vector3(0, 1.64 - duck, 0), 0.17],
		["body", p + Vector3(0, 0.98 - duck * 0.6, 0), p + Vector3(0, 1.36 - duck * 0.8, 0), 0.22],
		["leg", p + Vector3(0, 0.12, 0), p + Vector3(0, 0.86 - duck * 0.3, 0), 0.15]]


## The part of `f` that a ball of `r` at `at` overlaps, "" for none.
func touching(f: Dictionary, at: Vector3, r: float) -> String:
	for b: Array in body(f):
		if Geometry3D.get_closest_point_to_segment(at, b[1], b[2] + Vector3.UP * 0.001).distance_to(at) <= b[3] + r: return b[0]
	return ""


# ---- the city ----

## How high whatever is built here stands, 0 for open ground.
func wall(x: float, z: float) -> float:
	if map == null: return 0.0
	var tile := Vector2i(floori(x / 2.0), floori(z / 2.0))
	if not map.inside(tile): return 60.0
	var place: int = map.place_of(tile)
	if place < 0: return 0.0
	return maxf(map.roof_height(place, x, z), 0.0)

func floor_under(p: Vector3) -> float:
	var h := wall(p.x, p.z)
	return h if h > 0.0 and p.y >= h - 0.4 else 0.0


func _note(kind: String, a: Dictionary, b := {}, more := {}) -> void:
	var e := {"t": t, "kind": kind, "a": a.id, "b": b.get("id", -1), "at": a.pos}
	e.merge(more, true)
	events.append(e)


func _be(f: Dictionary, state: String, lasts := 0.0) -> void:
	f.state = state
	f.since = t
	f.for = lasts


# ---- the clock ----

func tick() -> void:
	t += DT
	for f: Dictionary in fighters:
		f.stam = minf(100.0, f.stam + (9.0 if f.state in ["free", "guard"] else 4.0) * DT)
		f.power = minf(100.0, f.power + 6.0 * DT)
		f.cool = maxf(0.0, f.cool - DT)
		f.shoot_cool = maxf(0.0, f.shoot_cool - DT)
		if f.burn > 0.0 and f.state != "out":
			f.burn -= DT
			_harm(f, 2.5 * DT, {})
	# The order changes every tick, so nobody always gets to move first.
	var order: Array = range(fighters.size())
	if int(t / DT) % 2: order.reverse()
	for i: int in order: _think(fighters[i])
	for k in SUB:
		var dt := DT / SUB
		var now := t - DT + dt * (k + 1)
		for i: int in order: _move(fighters[i], dt, now)
		_fists(now)
		_shots(dt)
	_apart()
	if over < 0.0:
		for team in 2:
			if fighters.all(func(f): return f.team != team or f.state == "out"): over = t


# ---- deciding ----

func foes(f: Dictionary) -> Array: return fighters.filter(func(o): return o.team != f.team and o.state != "out")


## Who matters most right now. Looked at again several times a second, so it changes as the fight does.
func choose(f: Dictionary) -> int:
	var best := -1
	var top := -INF
	var saving := -1
	for o: Dictionary in foes(f):
		var d: float = f.pos.distance_to(o.pos)
		var score := -d * 0.55
		var on_mate := -1
		if o.target >= 0 and o.target != f.id:
			var m: Dictionary = fighters[o.target]
			if m.team == f.team and m.state != "out" and o.state in ["attack", "shoot", "carry"] and o.pos.distance_to(m.pos) < (30.0 if o.state == "shoot" else 3.0):
				on_mate = m.id
				score += 2.0 + (100.0 - m.hp) / 25.0 + (4.0 if m.state in ["down", "held", "stun"] else 0.0)
		if o.carry >= 0 and fighters[o.carry].team == f.team:
			on_mate = o.carry
			score += 7.0
		if o.target == f.id and d < 4.0: score += 3.0
		score += (100.0 - o.hp) / 30.0
		if o.state == "shoot" and d < 14.0: score += 2.0          # somebody standing still to aim
		if ahead(o).dot((f.pos - o.pos).normalized()) < -0.2 and d < 6.0: score += 2.0          # their back is turned
		if o.state in ["down"]: score -= 3.0
		if o.pos.y > 2.0 and not flies(f) and f.blast <= 0.0 and f.fire <= 0.0: score -= 4.0
		score -= 0.8 * fighters.filter(func(m): return m.team == f.team and m.id != f.id and m.target == o.id and m.state != "out").size()
		if o.id == f.target: score += 1.8          # not flitting about
		score += rng.randf() * 0.6
		if score > top:
			top = score
			best = o.id
			saving = on_mate
	if best >= 0 and best != f.target:
		if saving >= 0: _note("saves", f, fighters[saving], {"from": best})
		elif f.target >= 0 and fighters[f.target].state != "out": _note("switches", f, fighters[best])
	f.helping = saving
	return best


func _think(f: Dictionary) -> void:
	if f.state in ["out", "launched", "down", "stun", "held"]: return
	_watch(f)
	if f.state != "free": return
	f.think -= DT
	if f.think <= 0.0 or f.target < 0 or fighters[f.target].state == "out":
		f.target = choose(f)
		f.think = 0.25 + rng.randf() * 0.15
	if f.target < 0:
		f.vel = Vector3.ZERO
		return
	var o: Dictionary = fighters[f.target]
	var to: Vector3 = o.pos - f.pos
	var flat := Vector3(to.x, 0, to.z)
	var d := flat.length()
	f.face = lerp_angle(f.face, atan2(flat.x, flat.z), 1.0 - exp(-14.0 * DT))
	var facing: bool = ahead(f).dot(flat.normalized()) > 0.7
	var ranged: bool = f.blast > 0.0 or f.fire > 0.0
	# A flier picks its moment in the air: up, then down onto somebody, or off with them.
	if flies(f):
		if f.airy:
			f.air_for -= DT
			if f.air_for <= 0.0 or f.stam < 12.0 or f.power < 8.0: f.airy = false
		elif f.cool <= 0.0 and f.stam > 30.0 and f.power > 30.0 and rng.randf() < 1.4 * DT:
			f.airy = true
			f.air_for = 2.0 + rng.randf() * 2.0
			_note("takes off", f, o)
	if f.airy:
		f.power = maxf(0.0, f.power - 5.0 * DT)
		var high: float = 4.0 + f.flight * 0.04
		if f.cool <= 0.0 and f.pos.y > 2.5 and d < 12.0:
			_attack(f, ["dive"])
			f.aim = (middle(o) + o.vel * 0.25 - middle(f)).normalized()
			return
		var want: Vector3 = o.pos + Vector3(sin(t * 1.3 + f.id), 0, cos(t * 1.3 + f.id)) * 6.0 + Vector3.UP * high
		f.vel = f.vel.lerp((want - f.pos).limit_length(1.0) * (8.0 + f.flight * 0.08), 1.0 - exp(-4.0 * DT))
		return
	if ranged and f.shoot_cool <= 0.0 and f.power >= 22.0 and d > 3.0 and d < 22.0 and facing and _clear(f, o):
		f.shoot_cool = 1.3 + rng.randf()
		_be(f, "shoot", 0.42)
		f.vel = Vector3.ZERO
		return
	var overhead: bool = o.pos.y - f.pos.y > 2.2
	if overhead and not ranged:
		# Nothing to reach them with, so they pull up the street and throw it.
		if f.strength >= 20.0 and f.shoot_cool <= 0.0 and f.stam > 15.0 and d < 20.0 and _clear(f, o):
			f.shoot_cool = 2.2
			f.stam -= 12.0
			f.slab = true
			_be(f, "throw", 0.62)
			f.vel = Vector3.ZERO
			return
		f.vel = f.vel.lerp(Vector3(-flat.z, 0, flat.x).normalized() * f.side * run_speed(f) * 0.8, 1.0 - exp(-8.0 * DT))
		return
	if d < 1.25 and not overhead:
		if o.state == "down":          # they let them up, or keep after them
			f.vel = -flat.normalized() * 1.5
			return
		if f.cool <= 0.0 and f.stam > 6.0 and facing:
			var choices: Array = COMBOS.filter(func(c): return "launcher" not in c or f.stam > 34.0)
			_attack(f, choices[rng.randi_range(0, choices.size() - 1)].duplicate())
			return
		# Between combinations they keep moving round the other one.
		f.vel = f.vel.lerp(Vector3(-flat.z, 0, flat.x).normalized() * f.side * 2.4 - flat.normalized() * (1.5 if f.stam < 20.0 else -0.3 if d > 0.95 else 0.8), 1.0 - exp(-10.0 * DT))
		if rng.randf() < 0.6 * DT: f.side = -f.side
		return
	f.vel = f.vel.lerp(_way(f, o) * run_speed(f), 1.0 - exp(-9.0 * DT))


## Straight at them, or round whatever is in between.
func _way(f: Dictionary, o: Dictionary) -> Vector3:
	var want: Vector3 = ((o.pos - f.pos) * Vector3(1, 0, 1)).normalized()
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var way: Vector3 = want.rotated(Vector3.UP, turn * f.side)
		var ahead_at: Vector3 = f.pos + way * 1.6
		if wall(ahead_at.x, ahead_at.z) <= f.pos.y + 0.3: return way
	return -want


func _clear(f: Dictionary, o: Dictionary) -> bool:
	var a: Vector3 = f.pos + Vector3.UP * 1.5
	var b := middle(o)
	var n := int(a.distance_to(b)) + 1
	for i in range(1, n):
		var p: Vector3 = a.lerp(b, i / float(n))
		if wall(p.x, p.z) > p.y: return false
	return true


func _attack(f: Dictionary, combo: Array) -> void:
	f.combo = combo
	f.step = 0
	f.combo_hits = 0
	_strike(f, combo[0])


func _strike(f: Dictionary, move: String) -> void:
	var m: Dictionary = MOVES[move]
	f.move = move
	f.serial += 1
	f.struck = []
	f.stam = maxf(0.0, f.stam - m.stam * (0.6 if f.strength > 40.0 else 1.0))
	_be(f, "attack", (m.start + m.active + m.rest) / quick(f))
	# Aimed where they are now. Where they are by the time it arrives is their business.
	var o: Dictionary = fighters[f.target] if f.target >= 0 else {}
	var reach: float = m.reach
	if not o.is_empty():
		var lead: Vector3 = o.pos + o.vel * (m.start / quick(f))
		var flat: Vector3 = (lead - f.pos) * Vector3(1, 0, 1)
		f.face = atan2(flat.x, flat.z)
		reach = minf(m.reach, flat.length())
	f.aim = Vector3(0, 0, reach)


## Seeing something coming and doing something about it. They only see what is in front of them, and it takes a moment.
func _watch(f: Dictionary) -> void:
	if f.state not in ["free", "guard"]: return
	if f.state == "guard":
		if t - f.since > f.for: _be(f, "free")
		return
	for o: Dictionary in foes(f):
		if o.state != "attack" or o.move == "dive" and o.pos.distance_to(f.pos) > 6.0 or o.move != "dive" and o.pos.distance_to(f.pos) > 1.7: continue
		if ahead(f).dot((o.pos - f.pos).normalized()) < 0.25: continue          # from behind, or the side: unseen
		var key: int = o.id * 10000 + o.serial
		if f.saw.has(o.id) and f.saw[o.id] == key: continue
		var sees: float = o.since + maxf(0.04, 0.2 - 0.09 * f.skill - f.speed * 0.0012)
		if t < sees: continue
		f.saw[o.id] = key
		# What they choose to do. Whether it works is up to where the fist goes.
		var r := rng.randf()
		if r > 0.25 + 0.5 * f.skill: continue          # too busy with their own
		var high: float = MOVES[o.move].high
		var pick := "block" if o.move in ["jab", "cross"] else "duck" if high > 1.45 and r < 0.4 else "back"
		if o.move == "dive": pick = "side"
		if pick in ["back", "side"]:
			var away: Vector3 = ((f.pos - o.pos) * Vector3(1, 0, 1)).normalized()
			if pick == "side": away = away.rotated(Vector3.UP, f.side * PI / 2)
			f.vel = away * (6.5 + f.speed * 0.05)
		else: f.vel = Vector3.ZERO
		f.guard = pick
		_be(f, "guard", 0.34 if o.move != "dive" else 0.4)
		return
	for s: Dictionary in shots:
		if s.team == f.team or s.saw.has(f.id): continue
		var to: Vector3 = middle(f) - s.pos
		if to.length() > s.vel.length() * 0.3 + 0.5 or to.dot(s.vel) <= 0.0 or ahead(f).dot(-s.vel.normalized()) < 0.2: continue
		s.saw[f.id] = true
		if rng.randf() > 0.3 + 0.4 * f.skill + f.speed * 0.004: continue
		f.vel = s.vel.cross(Vector3.UP).normalized() * f.side * (7.0 + f.speed * 0.05)
		f.guard = "side"
		_be(f, "guard", 0.3)
		return


# ---- moving ----

func _move(f: Dictionary, dt: float, now: float) -> void:
	var held: bool = f.state == "held"
	if held: return
	if f.state == "launched":
		f.vel.y -= G * dt
		f.vel.x *= 1.0 - 0.25 * dt
		f.vel.z *= 1.0 - 0.25 * dt
	elif f.state in ["stun", "attack"] and not f.airy and f.move != "dive":
		f.vel = f.vel.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * dt))
	elif f.state in ["shoot", "throw", "down", "out"]:
		f.vel.x *= exp(-10.0 * dt)
		f.vel.z *= exp(-10.0 * dt)
	var next: Vector3 = f.pos + f.vel * dt
	# Into a wall.
	var high: float = wall(next.x, next.z)
	if high > 0.0 and next.y < high - 0.4:
		var speed: float = Vector2(f.vel.x, f.vel.z).length()
		if f.state == "launched" and speed > 5.0:
			_note("hits a wall", f, {}, {"v": speed, "at": next})
			_harm(f, speed * speed * 0.045, {})
		var x_only: float = wall(next.x, f.pos.z)
		if x_only > 0.0 and next.y < x_only - 0.4: f.vel.x = -f.vel.x * 0.25
		var z_only: float = wall(f.pos.x, next.z)
		if z_only > 0.0 and next.y < z_only - 0.4: f.vel.z = -f.vel.z * 0.25
		next = Vector3(f.pos.x, next.y, f.pos.z)
	var ground := floor_under(next)
	var flying: bool = f.airy and f.state in ["free", "guard", "attack", "carry", "shoot"]
	if next.y <= ground:
		var fall: float = -f.vel.y
		next.y = ground
		f.vel.y = 0.0
		if fall > 4.0: _land(f, fall)
		elif f.state == "launched": _lie(f, 0.35)
		if f.state == "attack" and f.move == "dive": f.vel *= 0.3
	elif not flying and f.state != "launched":
		if next.y > ground + 0.3: f.vel.y -= G * dt
		else: next.y = ground
	f.pos = next
	if f.state == "launched" and Vector2(f.vel.x, f.vel.z).length() < 1.0 and f.pos.y <= ground + 0.01 and t - f.since > 0.25: _lie(f, 0.5)
	if f.state in ["down"] and now - f.since > f.for:
		_be(f, "free")
		f.cool = 0.15
	elif f.state == "stun" and now - f.since > f.for:
		_be(f, "free")
		f.cool = 0.08
	elif f.state == "shoot" and now - f.since > f.for:
		_fire(f)
		_be(f, "free")
		f.cool = 0.2
	elif f.state == "throw" and now - f.since > f.for:
		_hurl(f)
		_be(f, "free")
		f.cool = 0.3
	elif f.state == "carry": _carry(f, dt)
	elif f.state == "attack": _swing(f, now)


func _lie(f: Dictionary, lasts: float) -> void:
	f.vel = Vector3.ZERO
	_be(f, "out" if f.hp <= 0.0 else "down", lasts + (100.0 - f.hp) * 0.004)


## Coming down hard. Somebody heavy takes the street with them.
func _land(f: Dictionary, v: float) -> void:
	if f.airy and f.state != "launched": v *= 0.6
	var flyer_brakes: bool = f.airy and f.state != "launched"
	if not flyer_brakes and v > 7.0:
		_note("slams down", f, {}, {"v": v})
		_harm(f, (v - 7.0) * (v - 7.0) * 0.12 * (0.3 if f.metal else 1.0), {})
	if f.mass >= 150.0 and v >= 5.0:
		var far := clampf(f.mass * v / 700.0, 2.0, 7.0)
		_note("shockwave", f, {}, {"far": far})
		for o: Dictionary in fighters:
			if o.id == f.id or o.state in ["out", "held"] or o.pos.y > 1.0: continue
			var d: float = Vector2(o.pos.x - f.pos.x, o.pos.z - f.pos.z).length()
			if d > far: continue
			var share := 1.0 - d / (far + 1.0)
			var away: Vector3 = ((o.pos - f.pos) * Vector3(1, 0, 1)).normalized()
			_harm(o, 8.0 * share, f)
			_launch(o, away * 6.0 * share * 78.0 / o.mass + Vector3.UP * 4.5 * share * 78.0 / o.mass, f)
	if f.state == "launched":
		if v > 9.0:          # one bounce
			f.vel.y = v * 0.22
			f.vel.x *= 0.6
			f.vel.z *= 0.6
			f.pos.y += 0.02
		else: _lie(f, 0.55)


## Where the end of the arm or leg is at this instant, and whether it is still on its way out.
func tip(f: Dictionary, now: float) -> Dictionary:
	var m: Dictionary = MOVES[f.move]
	var q := quick(f)
	var u: float = clampf((now - f.since - m.start / q) / (m.active / q), 0.0, 1.0)
	var live: bool = now - f.since >= m.start / q and now - f.since <= (m.start + m.active) / q
	var from := Vector3(0.2 if m.limb == "l" else -0.2, 1.4, 0.15)
	if m.limb == "foot": from = Vector3(-0.15, 0.4, 0.1)
	var to := Vector3(0, m.high, f.aim.z)
	var at := from.lerp(to, u * u * (3.0 - 2.0 * u))
	at.x += sin(u * PI) * m.arc * (1.0 if m.limb == "l" else -1.0)
	return {"at": f.pos + Basis(Vector3.UP, f.face) * at, "live": live, "u": u}


func _swing(f: Dictionary, now: float) -> void:
	var m: Dictionary = MOVES[f.move]
	var q := quick(f)
	if f.move == "dive":
		var v: float = 13.0 + f.flight * 0.1
		if now - f.since <= (m.start + m.active) / q:
			f.vel = f.aim * v
			f.tip = middle(f) + f.aim * 0.75
		else:
			f.vel = f.vel.lerp(Vector3.ZERO, 0.1)
	else:
		var tp := tip(f, now)
		f.tip = tp.at
		# A step into it.
		if now - f.since < m.start / q: f.vel = ahead(f) * 1.6
	if now - f.since <= f.for: return
	# The next of the combination comes whether or not they are still there, once. After that it is plainly pointless.
	f.step += 1
	var o: Dictionary = fighters[f.target] if f.target >= 0 else {}
	var gone: bool = o.is_empty() or o.pos.distance_to(f.pos) > 2.0 or o.state in ["out", "down"]
	if f.move != "dive" and f.step < f.combo.size() and f.stam > 4.0 and not (gone and f.combo_hits < 0):
		if gone:
			_note("swings at air", f, o)
			f.combo_hits = -1
		_strike(f, f.combo[f.step])
		return
	if f.move == "dive":
		f.airy = f.airy and f.air_for > 0.6
		f.cool = 0.9
	else: f.cool = 0.12 + 0.25 * rng.randf()
	_be(f, "free")
	f.move = ""


## Fist against fist, then fist against body. Anybody's body: friends are not made of air either.
func _fists(now: float) -> void:
	var live: Array = fighters.filter(func(f): return f.state == "attack" and (tip(f, now).live if f.move != "dive" else now - f.since < 0.35 / quick(f)))
	for i in live.size():
		for j in range(i + 1, live.size()):
			var a: Dictionary = live[i]
			var b: Dictionary = live[j]
			if a.state != "attack" or b.state != "attack" or a.team == b.team or a.tip.distance_to(b.tip) > FIST * 2.4: continue
			var one: float = MOVES[a.move].push * (1.0 + a.strength / 25.0) * a.mass
			var two: float = MOVES[b.move].push * (1.0 + b.strength / 25.0) * b.mass
			_note("clash", a, b, {"at": (a.tip + b.tip) * 0.5})
			var apart: Vector3 = ((a.pos - b.pos) * Vector3(1, 0, 1)).normalized()
			for pair in [[a, one, two, apart], [b, two, one, -apart]]:
				var p: Dictionary = pair[0]
				p.struck.append(b.id if p.id == a.id else a.id)
				if pair[2] > pair[1] * 1.7: _launch(p, pair[3] * minf(10.0, pair[2] / p.mass) + Vector3.UP * 2.0, b if p.id == a.id else a)
				else: p.vel = pair[3] * 2.5
	for f: Dictionary in live:
		if f.state != "attack": continue
		var at: Vector3 = f.tip
		for o: Dictionary in fighters:
			if o.id == f.id or o.state in ["held"] or o.id in f.struck or o.id == f.carry: continue
			var blocked: bool = o.state == "guard" and o.guard == "block" and now - o.since > 0.05 and ahead(o).dot((f.pos - o.pos).normalized()) > 0.4
			if blocked and at.distance_to(o.pos + Vector3.UP * 1.4 + ahead(o) * 0.35) < 0.34:
				f.struck.append(o.id)
				var v: float = MOVES[f.move].push * (1.0 + f.strength / 25.0) * 78.0 / o.mass
				_note("block", o, f, {"at": at})
				_harm(o, MOVES[f.move].dmg * f.strength / 200.0, f)
				o.stam = maxf(0.0, o.stam - MOVES[f.move].dmg)
				o.vel = ahead(f) * minf(v * 0.7, 9.0)
				if v > 11.0: _launch(o, ahead(f) * v * 0.55 + Vector3.UP * 2.0, f)
				continue
			var part := touching(o, at, FIST)
			if part == "": continue
			f.struck.append(o.id)
			_hit(f, o, part, at)


func _harm(f: Dictionary, dmg: float, by: Dictionary) -> void:
	if f.state == "out": return
	f.hp = maxf(0.0, f.hp - dmg * (0.44 if f.metal else 0.52))          # these are people who can take it
	if not by.is_empty(): f.last_hit_by = by.id
	if f.hp <= 0.0 and not f.has("downed"):
		f.downed = t
		_note("goes down", f, by)
		if f.state != "launched": _be(f, "out")
		if f.carry >= 0: _let_go(f)
		f.airy = false


func _hit(f: Dictionary, o: Dictionary, part: String, at: Vector3) -> void:
	var m: Dictionary = MOVES[f.move]
	var strong: float = 1.0 + f.strength / 70.0
	var head := 1.35 if part == "head" else 0.8 if part == "leg" else 1.0
	f.combo_hits = maxi(f.combo_hits, 0) + 1
	var third: bool = o.last_hit_by >= 0 and o.last_hit_by != f.id and t - o.last_hit_at < 0.6 and fighters[o.last_hit_by].team == o.team
	_note("hit", f, o, {"part": part, "move": f.move, "at": at})
	_breaks_up(o, f)
	_harm(o, m.dmg * strong * head * (1.0 if o.pos.y < 1.0 else 1.1), f)
	o.last_hit_at = t
	var way: Vector3 = f.aim if f.move == "dive" else (ahead(f))
	var v: float = m.push * (1.0 + f.strength / 25.0) * 78.0 / o.mass
	if o.carry >= 0: _let_go(o)
	if f.move in ["launcher", "dive"] or v > 8.0 or o.state in ["launched"] or o.hp <= 0.0 or o.pos.y > 1.0:
		_launch(o, way * v + Vector3.UP * (2.5 + v * 0.25 if f.move == "launcher" else 2.0 if o.pos.y < 1.0 else way.y * v), f)
	else:
		o.vel = way * v
		o.move = ""
		_be(o, "stun", m.stun * (0.6 if o.metal else 1.0))


## Somebody else was in the middle of laying into the one who has just been hit, or has just been hit themselves.
func _breaks_up(o: Dictionary, by: Dictionary) -> void:
	for m: Dictionary in fighters:
		if m.id != by.id and m.team != o.team and m.state == "attack" and m.target == o.id and m.combo_hits > 0 and m.combo.size() > m.step + 1:
			_note("cuts in", by, m, {"off": o.id})
	if o.state == "attack" and o.combo_hits > 0 and o.target >= 0 and o.target != by.id:
		_note("breaks up", by, o, {"off": o.target})


func _launch(o: Dictionary, vel: Vector3, by: Dictionary) -> void:
	if o.state == "held": return
	if o.carry >= 0: _let_go(o)
	o.vel = vel
	o.airy = false
	o.move = ""
	o.pos.y += 0.03
	o.cool = 0.3
	_be(o, "launched")
	if Vector2(vel.x, vel.z).length() > 6.0: _note("launches", by, o, {"v": vel.length()})


# ---- what is thrown and shot ----

func _fire(f: Dictionary) -> void:
	if f.target < 0: return
	var o: Dictionary = fighters[f.target]
	var fire: bool = f.fire > f.blast
	var speed: float = 19.0 if fire else 30.0
	var from: Vector3 = f.pos + Vector3.UP * 1.45 + ahead(f) * 0.6
	var lead: float = from.distance_to(middle(o)) / speed
	var aim: Vector3 = middle(o) + o.vel * lead
	var stray: float = (1.0 - f.skill) * 0.9
	aim += Vector3(rng.randfn(0.0, stray), rng.randfn(0.0, stray * 0.5), rng.randfn(0.0, stray))
	f.power -= 22.0
	shots.append({"kind": "fire" if fire else "bolt", "by": f.id, "team": f.team, "pos": from, "vel": (aim - from).normalized() * speed, "r": 0.24 if fire else 0.18, "life": 1.6, "power": f.fire if fire else f.blast, "saw": {}})
	_note("fires" if fire else "blasts", f, o)


func _hurl(f: Dictionary) -> void:
	f.slab = false
	if f.target < 0: return
	var o: Dictionary = fighters[f.target]
	var from: Vector3 = f.pos + Vector3.UP * 1.9
	var speed: float = 17.0 + f.strength * 0.1
	var lead: float = from.distance_to(middle(o)) / speed
	var aim: Vector3 = middle(o) + o.vel * lead + Vector3.UP * (0.5 * G * lead * lead)
	shots.append({"kind": "slab", "by": f.id, "team": f.team, "pos": from, "vel": (aim - from).normalized() * speed, "r": 0.42, "life": 3.0, "power": f.strength, "saw": {}})
	_note("throws", f, o)


func _shots(dt: float) -> void:
	for s: Dictionary in shots.duplicate():
		s.life -= dt
		if s.kind == "slab": s.vel.y -= G * dt
		s.pos += s.vel * dt
		var by: Dictionary = fighters[s.by]
		var met := {}
		var part := ""
		for o: Dictionary in fighters:
			if o.id == s.by or o.state == "out": continue
			part = touching(o, s.pos, s.r)
			if part != "":
				met = o
				break
		if not met.is_empty():
			shots.erase(s)
			var way: Vector3 = s.vel.normalized()
			_note("struck", by, met, {"by_what": s.kind, "at": s.pos, "part": part})
			_breaks_up(met, by)
			met.last_hit_at = t
			if met.carry >= 0: _let_go(met)
			var dmg: float = {"fire": 9.0, "bolt": 8.0, "slab": 14.0}[s.kind] * (0.6 + s.power / 110.0)
			_harm(met, dmg, by)
			if s.kind == "fire":
				met.burn = 3.0
				if met.state != "launched" and met.state != "out":
					met.vel = way * 3.0
					met.move = ""
					_be(met, "stun", 0.45)
			else:
				var v: float = (6.0 + s.power * 0.14) * 78.0 / met.mass * (1.2 if s.kind == "slab" else 1.0)
				_launch(met, way * v + Vector3.UP * (2.0 + v * 0.15), by)
		elif s.life <= 0.0 or s.pos.y < 0.05 or wall(s.pos.x, s.pos.z) > s.pos.y:
			shots.erase(s)
			_note("smashes", by, {}, {"by_what": s.kind, "at": s.pos})


# ---- carrying ----

func can_carry(f: Dictionary) -> float: return 60.0 + 2.2 * f.flight + 3.0 * f.strength


func _carry(f: Dictionary, dt: float) -> void:
	var o: Dictionary = fighters[f.carry]
	var slow: float = clampf(1.3 - o.mass / can_carry(f), 0.3, 1.0)
	f.vel = f.vel.lerp(Vector3(ahead(f).x * 2.0, (4.0 + f.flight * 0.04) * slow, ahead(f).z * 2.0), 1.0 - exp(-5.0 * dt))
	f.power = maxf(0.0, f.power - 14.0 * dt)
	o.pos = f.pos + ahead(f) * 0.55 + Vector3.DOWN * 0.25
	o.vel = f.vel
	if f.pos.y >= (6.0 + f.flight * 0.05) * slow or t - f.since > 1.6 or f.power <= 0.0:
		_note("drops", f, o, {"high": f.pos.y})
		_let_go(f, Vector3(ahead(f).x * 3.0, -6.0, ahead(f).z * 3.0))


func _let_go(f: Dictionary, vel := Vector3.ZERO) -> void:
	var o: Dictionary = fighters[f.carry]
	f.carry = -1
	f.cool = 1.2
	f.airy = false
	if f.state == "carry": _be(f, "free")
	if o.state != "held": return
	o.held_by = -1
	o.vel = vel
	o.last_hit_by = f.id
	_be(o, "launched")


## Nobody stands inside anybody.
func _apart() -> void:
	# A flier at the end of a dive that did not hit takes hold instead, if they are close enough and can lift them.
	for f: Dictionary in fighters:
		if f.state != "attack" or f.move != "dive" or f.flight <= 0.0 or f.carry >= 0 or f.target < 0 or f.power < 30.0: continue
		var o: Dictionary = fighters[f.target]
		if o.state in ["out", "held", "launched", "down"] or o.id in f.struck or middle(f).distance_to(middle(o)) > 1.25 or f.id % 3 == 2: continue
		f.struck.append(o.id)
		if o.mass > can_carry(f):
			if o.id not in f.too_heavy:
				f.too_heavy.append(o.id)
				_note("too heavy", f, o)
			continue
		_note("lifts", f, o)
		_breaks_up(o, f)
		if o.carry >= 0: _let_go(o)
		f.carry = o.id
		f.airy = true
		f.move = ""
		_be(f, "carry")
		o.held_by = f.id
		o.move = ""
		o.airy = false
		_be(o, "held")
	for i in fighters.size():
		for j in range(i + 1, fighters.size()):
			var a: Dictionary = fighters[i]
			var b: Dictionary = fighters[j]
			if a.state in ["out", "down", "held", "carry", "launched"] or b.state in ["out", "down", "held", "carry", "launched"] or absf(a.pos.y - b.pos.y) > 1.5: continue
			var d: Vector3 = (b.pos - a.pos) * Vector3(1, 0, 1)
			var gap := 0.72 - d.length()
			if gap <= 0.0: continue
			var way := d.normalized() if d.length() > 0.001 else Vector3.RIGHT
			for pair in [[a, -way * gap * 0.5], [b, way * gap * 0.5]]:
				var to: Vector3 = pair[0].pos + pair[1]
				if wall(to.x, to.z) <= pair[0].pos.y + 0.3: pair[0].pos = to
