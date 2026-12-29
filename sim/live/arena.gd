class_name LiveArena
extends RefCounted
## A fight with no turns and no chunks. One clock, a thirtieth of a second at a time. Everybody who can act is
## acting, every fist, foot, bolt and slab is somewhere in the street at every instant, and it hurts whoever it
## touches. Being hit stops what you were doing and moves you, so the rest of a combination swings at whatever is
## there now. Whoever draws this reads the same positions, so what is seen is what was judged.
## The same seed always plays out the same way.

const Arms := preload("res://sim/arms.gd")
const SWUNG := {"kitchen knife": 2.2, "crowbar": 2.4, "bat": 2.3, "fake gun": 1.5, "shock baton": 2.0}     # what a hand holding it multiplies a blow by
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
	"claw": {"start": 0.15, "active": 0.11, "rest": 0.14, "reach": 1.05, "high": 1.4, "arc": 0.55, "dmg": 7.0, "push": 3.2, "stun": 0.34, "stam": 4.0, "limb": "r"},
	"tail": {"start": 0.28, "active": 0.22, "rest": 0.3, "reach": 2.3, "high": 0.5, "arc": 0.0, "dmg": 8.0, "push": 6.0, "stun": 0.5, "stam": 9.0, "limb": "tail"},
	"stomp": {"start": 0.55, "active": 0.14, "rest": 0.5, "reach": 0.55, "high": 0.1, "arc": 0.0, "dmg": 10.0, "push": 5.0, "stun": 0.5, "stam": 10.0, "limb": "foot"},
	"clap": {"start": 0.42, "active": 0.08, "rest": 0.4, "reach": 0.7, "high": 1.4, "arc": 0.0, "dmg": 0.0, "push": 6.0, "stun": 0.5, "stam": 12.0, "limb": "r"},
	"lash": {"start": 0.2, "active": 0.14, "rest": 0.22, "reach": 6.5, "high": 1.4, "arc": 0.9, "dmg": 12.0, "push": 3.4, "stun": 0.32, "stam": 4.0, "limb": "r"},
	"yank": {"start": 0.3, "active": 0.14, "rest": 0.3, "reach": 6.5, "high": 1.2, "arc": 0.4, "dmg": 2.0, "push": 0.0, "stun": 0.3, "stam": 9.0, "limb": "l"},
	"lashkick": {"start": 0.24, "active": 0.16, "rest": 0.26, "reach": 6.0, "high": 1.0, "arc": 0.6, "dmg": 12.0, "push": 5.0, "stun": 0.36, "stam": 5.0, "limb": "foot"},
	"haymaker": {"start": 0.8, "active": 0.16, "rest": 0.5, "reach": 8.0, "high": 1.35, "arc": 0.25, "dmg": 16.0, "push": 9.0, "stun": 0.7, "stam": 14.0, "limb": "r"},
	"sling": {"start": 0.65, "active": 0.55, "rest": 0.25, "reach": 0.9, "high": 1.1, "arc": 0.0, "dmg": 12.0, "push": 9.0, "stun": 0.6, "stam": 10.0, "limb": "r"},
	"dive": {"start": 0.05, "active": 0.3, "rest": 0.25, "reach": 0.9, "high": 1.1, "arc": 0.0, "dmg": 10.0, "push": 9.0, "stun": 0.6, "stam": 10.0, "limb": "r"},
}
const COMBOS := [["jab", "cross", "hook"], ["jab", "cross", "launcher"], ["jab", "kick"], ["cross", "hook", "launcher"], ["jab", "jab", "kick", "launcher"], ["kick"], ["hook", "launcher"]]

var t := 0.0
var rng := RandomNumberGenerator.new()
var map                      # for walls and roofs; null is open ground
var fighters: Array = []     # of Dictionary
var quills: Array = []       # spikes lying where they fell, for whoever treads on them: {id, pos, by}
var waves: Array = []        # shocks still travelling along the ground: {by, at, r, hit}
var shots: Array = []        # things in the air: fire, bolts, slabs
var events: Array = []       # {t, kind, a, b, at, ...}, in the order they happened
var over := -1.0             # when one side had nobody left
var deferred := false        # the city takes what happens from the events, on its own clock
var city                     # the running world, when there is one: walls, cars and people stay as they are left
var cars: Array = []         # {id, pos, yaw, vel, spin, roll, state: parked/held/flying/resting, by, hit, dents, bends}
var folk: Array = []         # everybody else who is out here: {id, pos, vel, state: watch/run/in/hurt}
var broken := {}             # wall tiles that have been broken through
var hardness := 0.34         # these are fighters at the top of the scale: a share of every harm that gets through
const CAR := Vector3(2.2, 0.6, 1.0)          # half a car: long, high, wide


func _init(seed_: int, district = null) -> void:
	rng.seed = seed_
	map = district


## who: {name, team, coat, strength, flight, speed, fire, blast, metal, skill, build}
func add(who: Dictionary, at: Vector3) -> Dictionary:
	var f := {"name": "", "team": 0, "coat": "blue", "strength": 0.0, "flight": 0.0, "speed": 0.0, "fire": 0.0, "blast": 0.0, "metal": false, "skill": 0.6, "build": "medium", "size": 1.0, "dragon": false, "spikes": 0.0, "stretch": 0.0, "tool": "", "gun": false, "powered": false, "ordinary": false}
	f.merge(who, true)
	f.merge({"id": fighters.size(), "pos": at, "vel": Vector3.ZERO, "face": 0.0, "hp": 100.0, "stam": 100.0, "power": 100.0,
		"state": "free", "since": 0.0, "for": 0.0, "move": "", "combo": [], "step": 0, "serial": 0, "struck": [], "aim": Vector3.ZERO,
		"tip": Vector3.ZERO, "target": -1, "think": 0.0, "saw": {}, "guard": "", "burn": 0.0, "cool": 0.0, "shoot_cool": 1.0, "airy": false,
		"air_for": 0.0, "carry": -1, "held_by": -1, "helping": -1, "last_hit_by": -1, "last_hit_at": -9.0, "combo_hits": 0, "too_heavy": [], "slab": false, "car": -1, "spent_out": false, "plan": "circle", "plan_t": 0.0, "slam_at": 2.0, "clap_at": 3.0, "run_hit": -9.0, "fetch": -1, "fetch_at": 3.0, "hid": -99.0, "cover": Vector3.INF, "path": [], "pathed": -9.0, "side": 1.0 if fighters.size() % 2 == 0 else -1.0}, true)
	f.mass = {"slim": 62.0, "medium": 78.0, "heavy": 98.0}[f.build] * (2.6 if f.metal else 1.0) * pow(f.size, 2.4)
	fighters.append(f)
	return f


# ---- what anybody is ----

static func up(f: Dictionary) -> bool: return f.state != "out"
func flies(f: Dictionary) -> bool: return f.flight > 0.0
static func fast(f: Dictionary) -> bool: return f.speed >= 90.0
static func mighty(f: Dictionary) -> bool: return f.strength >= 90.0 and f.speed < 90.0 and f.size < 1.5 and not f.dragon and not f.metal
func run_speed(f: Dictionary) -> float: return (5.2 + 0.11 * f.speed) * (1.0 if f.stam > 20.0 else 0.6) * (0.85 if f.metal else 1.0)
func quick(f: Dictionary) -> float: return (1.0 + f.speed / (32.0 if f.speed >= 90.0 else 110.0)) / pow(f.size, 0.25)          # a speedster's hands are a blur
func ahead(f: Dictionary) -> Vector3: return Vector3(sin(f.face), 0, cos(f.face))
func middle(f: Dictionary) -> Vector3:
	return f.pos + Vector3.UP * (0.35 if f.state in ["down", "out", "pinned"] else 0.75 if f.state == "guard" and f.guard == "duck" else 1.05) * f.size

## The parts of a body as it stands right now, for whatever is flying at it: [name, bottom, top, thickness].
func body(f: Dictionary) -> Array:
	var p: Vector3 = f.pos
	var k: float = f.size
	if f.state in ["down", "out", "pinned"]:
		var along := ahead(f) * 0.6 * k
		return [["body", p - along + Vector3.UP * 0.2 * k, p + along + Vector3.UP * 0.2 * k, 0.22 * k]]
	if f.state == "launched": return [["body", p + Vector3(0, 0.55, 0) * k, p + Vector3(0, 1.45, 0) * k, 0.3 * k]]
	var duck: float = 0.55 if f.state == "guard" and f.guard == "duck" and t - f.since > 0.08 else 0.0
	return [["head", p + Vector3(0, 1.58 - duck, 0) * k, p + Vector3(0, 1.64 - duck, 0) * k, 0.17 * k],
		["body", p + Vector3(0, 0.98 - duck * 0.6, 0) * k, p + Vector3(0, 1.36 - duck * 0.8, 0) * k, 0.22 * k],
		["leg", p + Vector3(0, 0.12, 0) * k, p + Vector3(0, 0.86 - duck * 0.3, 0) * k, 0.15 * k]]


## The part of `f` that a ball of `r` at `at` overlaps, "" for none.
func touching(f: Dictionary, at: Vector3, r: float) -> String:
	for b: Array in body(f):
		if Geometry3D.get_closest_point_to_segment(at, b[1], b[2] + Vector3.UP * 0.001).distance_to(at) <= b[3] + r: return b[0]
	return ""


# ---- the city ----

## How high whatever is built here stands, 0 for open ground. The floor inside a building is open: it is the
## walls that are in the way.
func wall(x: float, z: float) -> float:
	if map == null: return 0.0
	var tile := Vector2i(floori(x / 2.0), floori(z / 2.0))
	if not map.inside(tile): return 60.0
	var place: int = map.place_of(tile)
	if place < 0 or broken.has(tile) or map.walkable(tile): return 0.0
	return maxf(map.roof_height(place, x, z), 3.0)

func floor_under(_p: Vector3) -> float: return 0.0

func indoors(p: Vector3) -> bool:
	if map == null: return false
	var tile := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
	return map.inside(tile) and map.place_of(tile) >= 0


const GIRTH := 0.32          # metres from the middle of a body to its side


## Nothing that moves a body (a shove, a grab, a skid) may leave any of it inside a wall that is standing.
func _keep_out(f: Dictionary) -> void:
	if map == null: return
	var p: Vector3 = f.pos
	if wall(p.x, p.z) > p.y + 0.4:          # the middle of them is in it: out the nearest side that is open
		var tx := floorf(p.x / 2.0) * 2.0
		var tz := floorf(p.z / 2.0) * 2.0
		var best := Vector3.INF
		for out: Vector3 in [Vector3(tx - GIRTH, p.y, p.z), Vector3(tx + 2.0 + GIRTH, p.y, p.z), Vector3(p.x, p.y, tz - GIRTH), Vector3(p.x, p.y, tz + 2.0 + GIRTH)]:
			if wall(out.x, out.z) <= p.y + 0.4 and out.distance_squared_to(p) < best.distance_squared_to(p): best = out
		if best.x != INF: p = best
	for side: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var edge := Vector2(p.x, p.z) + side * GIRTH
		if wall(edge.x, edge.y) <= p.y + 0.4: continue
		if side.x > 0: p.x = floorf(edge.x / 2.0) * 2.0 - GIRTH - 0.001
		elif side.x < 0: p.x = floorf(edge.x / 2.0) * 2.0 + 2.0 + GIRTH + 0.001
		elif side.y > 0: p.z = floorf(edge.y / 2.0) * 2.0 - GIRTH - 0.001
		else: p.z = floorf(edge.y / 2.0) * 2.0 + 2.0 + GIRTH + 0.001
	f.pos = p


## Something hits a wall hard enough to go through it. The hole is the city's from now on.
func smash_wall(x: float, z: float, by: Dictionary, how := "body") -> bool:
	var tile := Vector2i(floori(x / 2.0), floori(z / 2.0))
	if map == null or not map.inside(tile) or map.place_of(tile) < 0 or map.walkable(tile): return false
	var place: int = map.place_of(tile)
	broken[tile] = true
	if city: city.walls.smash("wall", place, tile)
	elif not deferred: map.change(tile, map.RUBBLE)
	_note("wall breaks", by, {}, {"at": Vector3(tile.x * 2.0 + 1.0, 1.2, tile.y * 2.0 + 1.0), "place": place, "tile": [tile.x, tile.y], "how": how})
	var hole := Vector3(tile.x * 2.0 + 1.0, 0, tile.y * 2.0 + 1.0)
	for p: Dictionary in folk:
		if p.state != "hurt" and p.pos.distance_to(hole) < 2.6: _knock(p, (p.pos - hole).normalized() * 3.0, 15.0)
	return true


func _note(kind: String, a: Dictionary, b := {}, more := {}) -> void:
	var e := {"t": t, "kind": kind, "a": a.id, "b": b.get("id", -1), "at": a.pos}
	e.merge(more, true)
	events.append(e)


func _be(f: Dictionary, state: String, lasts := 0.0) -> void:
	f.state = state
	f.since = t
	f.for = lasts


# ---- the clock ----

const PIN_REACH := 1.3          # metres, from where somebody can drop onto whoever is lying there


func tick() -> void:
	t += DT
	for f: Dictionary in fighters:
		f.stam = minf(100.0, f.stam + (9.0 if f.state in ["free", "guard"] else 4.0) * DT)
		f.power = minf(100.0, f.power + (3.0 if fast(f) else 4.5 if mighty(f) else 6.0) * DT)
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
		_waves(dt)
		_tread()
		_cars(dt)
		_bystanders(now)
		for f: Dictionary in fighters: _keep_out(f)
	_apart()
	for f: Dictionary in fighters: _keep_out(f)
	_folk(DT)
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
	if f.state in ["out", "launched", "down", "stun", "held", "pinned", "pin", "wrap", "skid"]: return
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
	# Somebody on their back is there to be got on top of.
	if o.state == "down" and edge(f, o) >= 1.0 and d < 4.0 and o.pos.y < 0.3 and f.pos.y < 0.3 and f.size < 1.5 and o.size < 1.5 and f.stam > 12.0 and t > f.get("pin_at", 0.0) and wall(o.pos.x, o.pos.z) <= 0.0:
		if d >= PIN_REACH:          # they have to get there first
			f.face = atan2(flat.x, flat.z)
			f.vel = f.vel.lerp(_toward(f, o.pos) * run_speed(f), 1.0 - exp(-12.0 * DT))
			return
		f.pin_at = t + 6.0
		f.target = o.id
		f.vel = Vector3.ZERO
		f.blows = 0
		_be(f, "pin", 1.8)
		o.pinned_by = f.id
		_be(o, "pinned")
		_note("pins", f, o, {"at": o.pos})
		return
	# Somebody heavy cannot spin as fast as a speedster can run round them.
	f.face = lerp_angle(f.face, atan2(flat.x, flat.z), 1.0 - exp((-4.5 if mighty(f) and fast(o) else -14.0) * DT))
	if fast(f):
		_speedster(f, o, flat, d)
		return
	if mighty(f) and fast(o):
		_against_speed(f, o, flat, d)
		return
	var facing: bool = ahead(f).dot(flat.normalized()) > 0.7
	if f.stretch > 0.0:
		_stretcher(f, o, flat, d)
		return
	if f.spikes > 0.0 and d < 5.5 and f.power >= 26.0 and t > f.get("burst_at", 4.0):
		f.burst_at = t + 8.0
		f.burst = true
		f.vel = Vector3.ZERO
		_be(f, "shoot", 0.55)
		_note("bristles", f, o)
		return
	var ranged: bool = f.blast > 0.0 or f.fire > 0.0 or f.spikes > 0.0 or has_gun(f)
	var big: float = maxf(f.size, o.size)
	var close: float = 1.25 if big <= 1.0 else 0.85 * f.size if f.size > 1.5 else 0.8 + 0.2 * o.size
	# Badly hurt, or faced with something far bigger: get a wall between, or a door.
	if f.size < 1.5 and t - f.hid > 14.0 and (f.hp < 45.0 or o.size > 1.5 and f.hp < 75.0 and rng.randf() < 0.5 * DT):
		var door := _door_near(f.pos)
		if door != Vector3.INF:
			f.cover = door
			f.hid = t
			_note("ducks inside", f, o, {"at": door})
	if f.cover != Vector3.INF:
		if indoors(f.pos) and f.pos.distance_to(f.cover) < 1.5 or t - f.hid > 7.0: f.cover = Vector3.INF
		else:
			f.vel = f.vel.lerp(_toward(f, f.cover) * run_speed(f), 1.0 - exp(-9.0 * DT))
			f.face = atan2(f.vel.x, f.vel.z)
			return
	# Somebody strong enough goes and gets a car, and puts it on somebody.
	if f.strength >= 70.0 or f.size > 1.5:
		if f.fetch < 0 and t > f.fetch_at and f.stam > 30.0 and d > 3.0:
			var near := 14.0
			for c: Dictionary in cars:
				var far: float = Vector2(c.pos.x - f.pos.x, c.pos.z - f.pos.z).length()
				if c.state in ["parked", "resting"] and not c.get("blown", false) and far < near and fighters.all(func(m): return m.fetch != c.id):
					near = far
					f.fetch = c.id
			f.fetch_at = t + 2.0
		if f.fetch >= 0:
			var c: Dictionary = cars[f.fetch]
			var far: float = Vector2(c.pos.x - f.pos.x, c.pos.z - f.pos.z).length()
			if c.get("blown", false) or c.state not in ["parked", "resting"] or t > f.fetch_at + 3.0 or d < 2.0:
				f.fetch = -1
				f.fetch_at = t + 4.0
			elif far < 2.6 + 1.4 * f.size:
				c.state = "held"
				c.by = f.id
				c.from = c.pos
				f.car = c.id
				f.fetch = -1
				f.fetch_at = t + 12.0
				f.stam -= 14.0
				_be(f, "hoist", 0.75)
				f.vel = Vector3.ZERO
				_note("picks up a car", f, o)
				return
			else:
				f.vel = f.vel.lerp(_toward(f, c.pos) * run_speed(f), 1.0 - exp(-9.0 * DT))
				f.face = atan2(f.vel.x, f.vel.z)
				return
	# A flier picks its moment in the air: up, then down onto somebody, or off with them.
	if flies(f):
		if f.airy:
			f.air_for -= DT
			if f.air_for <= 0.0 or f.stam < 12.0 or f.power < 8.0: f.airy = false
		elif f.cool <= 0.0 and f.stam > 30.0 and f.power > 30.0 and rng.randf() < 1.4 * DT:
			f.airy = true
			f.air_for = 2.0 + rng.randf() * 2.0
			if f.dragon: f.air_for += 2.0
			_note("takes off", f, o)
	if f.airy:
		f.power = maxf(0.0, f.power - 5.0 * DT)
		var high: float = 4.0 + f.flight * 0.04
		var shooter: bool = not f.dragon and (f.fire > 0.0 or f.blast > 0.0)
		if shooter and f.shoot_cool <= 0.0 and f.power >= 22.0 and f.pos.y > 2.0 and d < 20.0 and _clear(f, o):
			f.shoot_cool = 1.4 + rng.randf()
			f.face = atan2(flat.x, flat.z)
			f.vel *= 0.15
			_be(f, "shoot", 0.42)
			return
		if f.cool <= 0.0 and f.pos.y > 2.5 and d < 12.0 and (not f.dragon or f.air_for < 1.0) and (not shooter or f.air_for < 1.2):
			_attack(f, ["dive"])
			f.aim = (middle(o) + o.vel * 0.25 - middle(f)).normalized()
			return
		var want: Vector3 = o.pos + Vector3(sin(t * 1.3 + f.id), 0, cos(t * 1.3 + f.id)) * 6.0 + Vector3.UP * high
		f.vel = f.vel.lerp((want - f.pos).limit_length(1.0) * (8.0 + f.flight * 0.08), 1.0 - exp(-4.0 * DT))
		if f.dragon and f.shoot_cool <= 0.0 and f.power >= 22.0 and f.pos.y > 2.0 and d < 18.0:
			f.shoot_cool = 3.0
			_be(f, "shoot", 1.3)
			_note("breathes fire", f, o)
		return
	if ranged and f.shoot_cool <= 0.0 and (f.power >= 22.0 or has_gun(f)) and d > (0.8 if f.blast > 0.0 or f.fire > 0.0 or f.spikes > 0.0 else 1.2) and d < 22.0 and facing and _clear(f, o):
		f.shoot_cool = (2.6 if f.dragon else 1.2 if f.spikes > 0.0 else 2.5 if f.gun else 2.0 if f.tool == "shotgun" else 1.3) + rng.randf()
		_be(f, "shoot", 1.3 if f.dragon else 0.42)
		if f.dragon: _note("breathes fire", f, o)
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
	# The very fast go through somebody rather than up to them.
	if f.speed >= 60.0 and d > 4.0 and d < 16.0 and f.cool <= 0.0 and f.stam > 30.0 and facing and rng.randf() < 2.5 * DT and _clear(f, o):
		_attack(f, ["dive"])
		f.aim = ((o.pos - f.pos) * Vector3(1, 0, 1)).normalized()
		_note("streaks in", f, o)
		return
	if d < close and not overhead:
		if o.state == "down":          # they let them up, or keep after them
			f.vel = -flat.normalized() * 1.5
			return
		if f.cool <= 0.0 and f.stam > 6.0 and facing:
			var choices: Array = COMBOS.filter(func(c): return "launcher" not in c or f.stam > 34.0)
			if f.size > 1.5: choices = [["hook"], ["stomp"], ["cross", "hook"], ["kick"], ["launcher"]]
			elif f.dragon: choices = [["claw", "claw", "tail"], ["claw", "claw", "launcher"], ["tail"], ["kick", "claw"]]
			elif f.speed >= 60.0: choices = [["jab", "jab", "cross", "jab", "cross", "kick"], ["jab", "cross", "hook", "jab", "kick", "launcher"], ["jab", "jab", "jab", "hook"]]
			_attack(f, choices[rng.randi_range(0, choices.size() - 1)].duplicate())
			return
		# Between combinations they keep moving round the other one.
		f.vel = f.vel.lerp(Vector3(-flat.z, 0, flat.x).normalized() * f.side * (7.0 if f.speed >= 60.0 else 2.4) - flat.normalized() * (1.5 if f.stam < 20.0 else -0.3 if d > close - 0.3 else 0.8), 1.0 - exp(-10.0 * DT))
		if rng.randf() < 0.6 * DT: f.side = -f.side
		return
	f.vel = f.vel.lerp(_toward(f, o.pos) * run_speed(f), 1.0 - exp(-9.0 * DT))


## Straight there if the way is open, and by the doors and corners if not.
func _toward(f: Dictionary, to: Vector3) -> Vector3:
	var want: Vector3 = ((to - f.pos) * Vector3(1, 0, 1)).normalized()
	var far: float = Vector2(to.x - f.pos.x, to.z - f.pos.z).length()
	# A car in the way is walked round: out past the nearer end of it.
	if f.size <= 1.5 and f.pos.y < 0.5:
		for c: Dictionary in cars:
			if c.state not in ["parked", "resting"]: continue
			var off: Vector3 = (c.pos - f.pos) * Vector3(1, 0, 1)
			var along := off.dot(want)
			var aside := off - want * along
			if along <= 0.0 or along >= far or aside.length() > 2.0: continue
			var side: Vector3 = -aside.normalized() if aside.length() > 0.1 else Vector3(-want.z, 0, want.x) * f.side
			return ((off + side * 3.0) * Vector3(1, 0, 1)).normalized()
	if map == null: return want
	var open := true
	for i in range(1, int(far) + 1):
		var p: Vector3 = f.pos + want * i
		if wall(p.x, p.z) > 0.0: open = false
	if open or f.size > 1.5: return want          # a giant goes through what is in the way
	if t - f.pathed > 0.5:
		f.pathed = t
		f.path = map.path(Vector2i(floori(f.pos.x / 2.0), floori(f.pos.z / 2.0)), Vector2i(floori(to.x / 2.0), floori(to.z / 2.0))).duplicate()
	while not f.path.is_empty() and Vector2(f.path[0].x * 2.0 + 1.0 - f.pos.x, f.path[0].y * 2.0 + 1.0 - f.pos.z).length() < 1.2: f.path.pop_front()
	if f.path.is_empty(): return want
	return Vector3(f.path[0].x * 2.0 + 1.0 - f.pos.x, 0, f.path[0].y * 2.0 + 1.0 - f.pos.z).normalized()


## The nearest floor inside a building, or INF.
func _door_near(at: Vector3) -> Vector3:
	var best := Vector3.INF
	var near := 22.0
	if city == null: return best
	for l in city.places:
		var p := Vector3(l.safe.x * 2.0 + 1.0, 0, l.safe.y * 2.0 + 1.0)
		var far := p.distance_to(at)
		if far < near and map.walkable(l.safe) and map.place_of(l.safe) >= 0:
			near = far
			best = p
	return best


func _sight(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 9):
		var q: Vector3 = a.lerp(b, i / 8.0)
		if wall(q.x, q.z) > 0.0: return false
	return true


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
	f.stam = maxf(0.0, f.stam - m.stam * (0.5 if f.strength > 40.0 or f.speed >= 60.0 else 1.0))
	_be(f, "attack", (m.start + m.active + m.rest) / quick(f))
	# Aimed where they are now. Where they are by the time it arrives is their business.
	var o: Dictionary = fighters[f.target] if f.target >= 0 else {}
	var reach: float = m.reach * f.size
	var high: float = m.high
	if not o.is_empty():
		var lead: Vector3 = o.pos + o.vel * (m.start / quick(f))
		var flat: Vector3 = (lead - f.pos) * Vector3(1, 0, 1)
		f.face = atan2(flat.x, flat.z)
		reach = minf(m.reach * f.size, maxf(flat.length(), 0.5 * f.size))
		# Somebody big has to come down to whoever they are hitting.
		if f.size > 1.0 and move not in ["stomp", "tail"]: high = clampf((middle(o).y + 0.2) / f.size, 0.35, m.high)
	if move == "tail": reach = m.reach
	f.aim = Vector3(0, high, reach / f.size)          # in their own body's measure


## Seeing something coming and doing something about it. They only see what is in front of them, and it takes a moment.
func _watch(f: Dictionary) -> void:
	if f.state not in ["free", "guard"]: return
	if f.state == "guard":
		if t - f.since > f.for: _be(f, "free")
		return
	for o: Dictionary in foes(f):
		if o.state != "attack" or o.move in ["dive", "sling"] and o.pos.distance_to(f.pos) > 6.0 or o.move not in ["dive", "sling"] and o.pos.distance_to(f.pos) > maxf(1.7 * maxf(o.size, f.size), MOVES[o.move].reach * o.size + 0.5): continue
		if ahead(f).dot((o.pos - f.pos).normalized()) < 0.25: continue          # from behind, or the side: unseen
		var key: int = o.id * 10000 + o.serial
		if f.saw.has(o.id) and f.saw[o.id] == key: continue
		var sees: float = o.since + maxf(0.01, 0.2 - 0.09 * f.skill - f.speed * 0.0018)
		if t < sees: continue
		f.saw[o.id] = key
		if fast(f) and f.power > 4.0:          # they have all the time in the world to get out of its way
			if rng.randf() < 0.75:          # quick is not the same as never there
				f.power = maxf(0.0, f.power - 4.0)
				var out: Vector3 = ((f.pos - o.pos) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, f.side * rng.randf_range(0.5, 1.3))
				f.vel = out * 14.0
				f.guard = "side"
				f.plan = "out"
				f.plan_t = t
				_be(f, "guard", 0.22)
				_note("slips", f, o)
			return
		# What they choose to do. Whether it works is up to where the fist goes.
		var r := rng.randf()
		# Two who hit as hard as this would as soon meet it with their own, started the same instant.
		if f.state == "free" and o.move in ["jab", "cross", "hook", "claw", "launcher"] and f.strength >= 60.0 and o.strength >= 60.0 and f.stam > 8.0 and r < 0.5 and f.size < 1.5 and o.size < 1.5 and f.pos.distance_to(o.pos) < 2.0:
			f.target = o.id
			f.cool = 0.0
			_attack(f, ["claw" if f.dragon else o.move if o.move != "claw" else "hook"])
			f.since = o.since
			return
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
	if f.state == "held":
		var by: int = f.get("wrapped_by", -1)
		if by >= 0 and (fighters[by].state != "wrap" or fighters[by].target != f.id):          # let go of
			f.wrapped_by = -1
			_be(f, "free")
		else: return
	if f.state == "launched":
		f.vel.y -= G * dt
		f.vel.x *= 1.0 - 0.25 * dt
		f.vel.z *= 1.0 - 0.25 * dt
	elif f.state in ["stun", "attack"] and not f.airy and f.move not in ["dive", "sling"]:
		f.vel = f.vel.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * dt))
	elif f.state in ["shoot", "throw", "hoist", "down", "out"]:
		f.vel.x *= exp(-10.0 * dt)
		f.vel.z *= exp(-10.0 * dt)
	var next: Vector3 = f.pos + f.vel * dt
	# Into a wall.
	var high: float = wall(next.x, next.z)
	var speed: float = Vector2(f.vel.x, f.vel.z).length()
	var through: bool = f.state == "launched" and speed > 9.0 or f.size > 1.5 and f.state in ["free", "attack"] and speed > 0.5
	if high > 0.0 and next.y < high - 0.4 and through and smash_wall(next.x, next.z, f):
		if f.state == "launched": _harm(f, speed * 0.6, {})
		f.vel.x *= 0.6
		f.vel.z *= 0.6
	elif high > 0.0 and next.y < high - 0.4:
		if f.state == "launched" and speed > 5.0:
			_note("hits a wall", f, {}, {"v": speed, "at": next})
			_harm(f, speed * speed * 0.045, {})
		var x_only: float = wall(next.x, f.pos.z)
		if x_only > 0.0 and next.y < x_only - 0.4: f.vel.x = -f.vel.x * 0.25
		var z_only: float = wall(f.pos.x, next.z)
		if z_only > 0.0 and next.y < z_only - 0.4: f.vel.z = -f.vel.z * 0.25
		next = Vector3(f.pos.x, next.y, f.pos.z)
	var ground := floor_under(next)
	var flying: bool = f.airy and f.state in ["free", "guard", "attack", "carry", "shoot"] or f.state == "attack" and f.move == "sling" and f.vel.y > 0.0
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
	elif f.state == "hoist" and now - f.since > f.for:
		_heave(f)
		_be(f, "free")
		f.cool = 1.4
	elif f.state == "shoot" and f.dragon and now - f.since <= f.for:
		_breathe(f, now)
	elif f.state == "shoot" and now - f.since > f.for:
		if not f.dragon: _fire(f)
		_be(f, "free")
		f.cool = 0.2
	elif f.state == "throw" and now - f.since > f.for:
		_hurl(f)
		_be(f, "free")
		f.cool = 0.3
	elif f.state == "carry": _carry(f, dt)
	elif f.state == "pin": _pinning(f, now)
	elif f.state == "wrap": _wrapping(f, now)
	elif f.state == "skid": _skidding(f, dt, now)
	elif f.state == "pinned":          # up again if whoever was on them is not any more
		var on: Dictionary = fighters[f.pinned_by]
		if on.state not in ["pin", "skid"] or on.target != f.id: _be(f, "down", 0.3)
	elif f.state == "attack": _swing(f, now)


func _lie(f: Dictionary, lasts: float) -> void:
	f.vel = Vector3.ZERO
	_be(f, "out" if f.hp <= 0.0 else "down", lasts + (100.0 - f.hp) * 0.004)


## Coming down hard. Somebody heavy takes the street with them.
func _land(f: Dictionary, v: float) -> void:
	if f.airy and f.state != "launched": v *= 0.6
	var flyer_brakes: bool = f.airy and f.state != "launched"
	# The ground hits back, as hard as they arrive: what they were falling at, and a share of what they were travelling at.
	var impact: float = sqrt(v * v + pow(0.3 * Vector2(f.vel.x, f.vel.z).length(), 2.0))
	if not flyer_brakes and impact > 5.0:
		_note("slams down", f, {}, {"v": impact})
		_harm(f, (impact - 5.0) * 2.2 * (0.3 if f.metal or f.stretch > 0.0 else 1.0), {})
	if f.mass >= 130.0 and v >= 5.0:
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
		if impact > 7.0 and f.get("bounces", 0) < (6 if f.stretch > 0.0 else 3):          # up again, and down again, each one smaller
			f.bounces = f.get("bounces", 0) + 1
			f.vel.y = impact * (0.6 if f.stretch > 0.0 else 0.34)          # rubber
			f.vel.x *= 0.7
			f.vel.z *= 0.7
			f.pos.y += 0.02
		else: _lie(f, 0.55)


## Where the end of the arm or leg is at this instant, and whether it is still on its way out.
func tip(f: Dictionary, now: float) -> Dictionary:
	var m: Dictionary = MOVES[f.move]
	var q := quick(f)
	var u: float = clampf((now - f.since - m.start / q) / (m.active / q), 0.0, 1.0)
	var live: bool = now - f.since >= m.start / q and now - f.since <= (m.start + m.active) / q
	if m.limb == "tail":          # all the way round behind them and across
		var turn: float = f.face + PI * 0.6 + u * TAU * 0.9
		return {"at": f.pos + Vector3(sin(turn), 0, cos(turn)) * m.reach * f.size + Vector3.UP * m.high, "live": live, "u": u}
	var from := Vector3(0.2 if m.limb == "l" else -0.2, 1.4, 0.15)
	if m.limb == "foot": from = Vector3(-0.15, 0.4, 0.1)
	var to := Vector3(0, f.aim.y, f.aim.z)
	var at := from.lerp(to, u * u * (3.0 - 2.0 * u))
	at.x += sin(u * PI) * m.arc * (1.0 if m.limb == "l" else -1.0)
	return {"at": f.pos + Basis(Vector3.UP, f.face) * at * f.size, "live": live, "u": u}


func _swing(f: Dictionary, now: float) -> void:
	var m: Dictionary = MOVES[f.move]
	var q := quick(f)
	if f.move == "haymaker" and now - f.since < m.start / q and f.target >= 0:          # still choosing where, right up to letting go
		var at: Dictionary = fighters[f.target]
		var lead: Vector3 = (at.pos + at.vel * 0.1 - f.pos) * Vector3(1, 0, 1)
		f.face = atan2(lead.x, lead.z)
		f.aim = Vector3(0, clampf(middle(at).y + 0.2, 0.35, m.high), minf(m.reach, maxf(lead.length(), 0.5)) / f.size)
	# A rubber arm can be steered until it is let go, and follows somebody all the way down to the ground.
	if f.move in ["lash", "lashkick", "yank"] and now - f.since < m.start / q and f.target >= 0 and fighters[f.target].state != "out":
		var at: Dictionary = fighters[f.target]
		var lead: Vector3 = (at.pos + at.vel * 0.1 - f.pos) * Vector3(1, 0, 1)
		f.face = atan2(lead.x, lead.z)
		f.aim = Vector3(0, clampf(middle(at).y - f.pos.y, 0.3, 8.0 if at.pos.y > 1.2 else m.high), minf(m.reach, maxf(lead.length(), 0.5)) / f.size)
	if f.move == "sling":          # dug in at the far end, leaning back against it, and then let go
		var gone_for: float = now - f.since
		if gone_for < m.start / q and f.target >= 0:          # the far end goes where they are now
			var lead: Vector3 = (fighters[f.target].pos + fighters[f.target].vel * 0.2 - f.pos) * Vector3(1, 0, 1)
			var up: Dictionary = fighters[f.target]
			if lead.length() > 0.5:
				f.aim = lead.normalized()
				f.face = atan2(lead.x, lead.z)
				f.anchor = f.pos + f.aim * minf(lead.length() + 1.5, 12.0) + Vector3.UP * 1.3
				if up.pos.y > 1.8:          # flung up at them
					var at_them: Vector3 = up.pos + up.vel * 0.25 - f.pos
					f.aim = at_them.normalized()
					f.anchor = f.pos + f.aim * (at_them.length() + 1.5) + Vector3.UP * 1.3
		if gone_for < m.start / q: f.vel = -f.aim * Vector3(1, 0, 1) * 1.8
		elif gone_for <= (m.start + m.active) / q and Vector2(f.pos.x - f.anchor.x, f.pos.z - f.anchor.z).length() > 1.0:
			if f.aim.y > 0.15 and f.target >= 0 and -1 not in f.struck:          # hauling on one arm or the other to steer
				var up: Dictionary = fighters[f.target]
				var at_them: Vector3 = middle(up) + up.vel * 0.1 - middle(f)
				if at_them.length() > 1.0:
					f.aim = f.aim.slerp(at_them.normalized(), 1.0 - exp(-9.0 * DT))
					f.anchor = f.pos + f.aim * (at_them.length() + 1.5) + Vector3.UP * 1.3
			f.vel = f.aim * (17.0 + (f.strength * 0.08 if f.aim.y > 0.15 else 0.0))
		else: f.vel = f.vel.lerp(Vector3.ZERO, 0.15)
		f.tip = middle(f) + f.aim * 0.75
	elif f.move == "dive":
		var v: float = 13.0 + f.flight * 0.1 + f.speed * 0.12 + f.stretch * 0.11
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
		if f.move == "clap" and tp.u >= 1.0 and -1 not in f.struck:          # the air goes out in front of them
			f.struck.append(-1)
			_clap(f)
		if f.move == "stomp" and tp.u >= 1.0 and -1 not in f.struck:          # the street jumps under it
			f.struck.append(-1)
			if not (mighty(f) or f.size > 1.5): _pulse(f, f.tip, 2.5 + f.size, 9.0, 6.0)
			if mighty(f) or f.size > 1.5:
				waves.append({"by": f.id, "at": Vector3(f.tip.x, 0.0, f.tip.z), "r": 0.0, "hit": [f.id]})
				_shake_walls(f, f.tip, 3.0)
				_shake_cars(f, f.tip, 5.0, Vector3.ZERO)
				_note("ground cracks", f, {}, {"at": Vector3(f.tip.x, 0.0, f.tip.z)})
		if f.get("kick_car", -1) >= 0 and tp.u >= 1.0: _boot_car(f)
	if now - f.since <= f.for: return
	# The next of the combination comes whether or not they are still there, once. After that it is plainly pointless.
	f.step += 1
	var o: Dictionary = fighters[f.target] if f.target >= 0 else {}
	var gone: bool = o.is_empty() or o.pos.distance_to(f.pos) > maxf(2.0, MOVES[f.move].reach + 0.5) or o.state in ["out", "down"]
	if f.move != "dive" and f.step < f.combo.size() and f.stam > 4.0 and not (gone and f.combo_hits < 0):
		if gone:
			_note("swings at air", f, o)
			f.combo_hits = -1
		_strike(f, f.combo[f.step])
		return
	if f.move == "sling": f.cool = 0.7
	elif f.move == "dive":
		f.airy = f.airy and f.air_for > 0.6
		f.cool = 0.9
	else: f.cool = 0.02 if fast(f) else 0.12 + 0.25 * rng.randf()
	_be(f, "free")
	f.move = ""


## Fist against fist, then fist against body. Anybody's body: friends are not made of air either.
func _fists(now: float) -> void:
	var live: Array = fighters.filter(func(f): return f.state == "attack" and f.move != "clap" and (now - f.since >= MOVES.sling.start / quick(f) and now - f.since <= (MOVES.sling.start + MOVES.sling.active) / quick(f) if f.move == "sling" else tip(f, now).live if f.move != "dive" else now - f.since < 0.35 / quick(f)))
	for i in live.size():
		for j in range(i + 1, live.size()):
			var a: Dictionary = live[i]
			var b: Dictionary = live[j]
			if a.state != "attack" or b.state != "attack" or a.team == b.team or a.tip.distance_to(b.tip) > FIST * 2.4 * maxf(1.0, (a.size + b.size) * 0.5) or b.id in a.struck or a.id in b.struck: continue
			var one: float = MOVES[a.move].push * (1.0 + a.strength / 25.0) * sqrt(a.mass)
			var two: float = MOVES[b.move].push * (1.0 + b.strength / 25.0) * sqrt(b.mass)
			var force: float = clampf((a.strength + b.strength) / 60.0 + a.size + b.size - 2.0, 0.5, 6.0)
			_note("clash", a, b, {"at": (a.tip + b.tip) * 0.5, "force": force})
			_pulse(a, (a.tip + b.tip) * 0.5, 1.5 + force, 0.0, 2.0 + force, [a.id, b.id])
			var apart: Vector3 = ((a.pos - b.pos) * Vector3(1, 0, 1)).normalized()
			for pair in [[a, one, two, apart], [b, two, one, -apart]]:
				var p: Dictionary = pair[0]
				p.struck.append(b.id if p.id == a.id else a.id)
				if pair[2] > pair[1] * 1.7: _launch(p, pair[3] * minf(14.0, pair[2] / sqrt(p.mass) / 3.0) + Vector3.UP * 2.0, b if p.id == a.id else a)
				else:
					p.vel = pair[3] * (3.0 + force)
					p.move = ""
					_be(p, "stun", 0.18)
	for f: Dictionary in live:
		if f.state != "attack": continue
		var at: Vector3 = f.tip
		_punch_car(f, at)
		for o: Dictionary in fighters:
			if o.id == f.id or o.state in ["held"] or o.id in f.struck or o.id == f.carry: continue
			var blocked: bool = o.state == "guard" and o.guard == "block" and now - o.since > 0.05 and ahead(o).dot((f.pos - o.pos).normalized()) > 0.4
			if blocked and at.distance_to(o.pos + (Vector3.UP * 1.4 + ahead(o) * 0.35) * o.size) < 0.34 * o.size:
				f.struck.append(o.id)
				var v: float = MOVES[f.move].push * (1.0 + f.strength / 25.0) * 78.0 / o.mass
				_note("block", o, f, {"at": at})
				_harm(o, MOVES[f.move].dmg * f.strength / 200.0, f)
				o.stam = maxf(0.0, o.stam - MOVES[f.move].dmg)
				o.vel = ahead(f) * minf(v * 0.7, 9.0)
				if v > 11.0: _launch(o, ahead(f) * v * 0.55 + Vector3.UP * 2.0, f)
				continue
			var part := touching(o, at, FIST * f.size)
			# Somebody flung across the street is all of them arriving: nothing slips past underneath or alongside.
			if f.move == "sling" and Vector2(o.pos.x - f.pos.x, o.pos.z - f.pos.z).length() < 0.75 * maxf(f.size, o.size) and absf(o.pos.y - f.pos.y) < 1.5: part = "body"
			if part == "": continue
			f.struck.append(o.id)
			_hit(f, o, part, at)


## Hand to hand, somebody with powers is not somebody an ordinary person can beat: what ordinary fists and batons
## do to them is slight, and theirs land harder. Guns are another matter.
static func edge(f: Dictionary, o: Dictionary) -> float:
	if o.powered and not f.powered: return 0.3
	if f.powered and not o.powered: return 1.5
	return 1.0


func _harm(f: Dictionary, dmg: float, by: Dictionary) -> void:
	if f.state == "out": return
	var before: float = f.hp
	var takes: float = 1.0 if not by.is_empty() and by.powered and not f.powered else hardness          # an ordinary body is no harder for who they face
	f.hp = maxf(0.0, f.hp - dmg * takes * (0.65 if f.metal or f.dragon else 0.95 if f.size > 1.5 else 1.0) / (1.0 + f.strength / 250.0) * f.get("tough", 1.0) * (0.35 if not by.is_empty() and by.id != f.id and by.team == f.team else 1.0))
	if not by.is_empty(): f.last_hit_by = by.id
	f.shown = f.get("shown", 0.0) + before - f.hp          # said as soon as it adds up to something
	if f.shown >= 1.0:
		_note("harm", f, {}, {"n": int(f.shown), "at": f.pos, "by": by.get("id", -1)})
		f.shown -= int(f.shown)
	if f.hp <= 0.0 and not f.has("downed"):
		f.downed = t
		_note("goes down", f, by)
		if f.state != "launched": _be(f, "out")
		if f.carry >= 0: _let_go(f)
		f.airy = false


func _hit(f: Dictionary, o: Dictionary, part: String, at: Vector3) -> void:
	var m: Dictionary = MOVES[f.move]
	var strong: float = 1.0 + f.strength / 70.0
	if mighty(f): strong *= 1.6          # one of these arriving is the worst thing that can happen to anybody
	if f.strength >= 90.0 and f.move in ["launcher", "hook", "cross", "stomp", "claw", "kick"]:
		if f.power < 4.0: strong = 1.6
		f.power = maxf(0.0, f.power - 4.0)
	var head := 1.35 if part == "head" else 0.8 if part == "leg" else 1.0
	f.combo_hits = maxi(f.combo_hits, 0) + 1
	var third: bool = o.last_hit_by >= 0 and o.last_hit_by != f.id and t - o.last_hit_at < 0.6 and fighters[o.last_hit_by].team == o.team
	_note("hit", f, o, {"part": part, "move": f.move, "at": at})
	_breaks_up(o, f)
	if o.spikes > 0.0:          # whoever punches them regrets it
		_note("pricked", f, o, {"at": at})
		_harm(f, 3.0, o)
	if f.move == "yank":          # got hold: up, over, and down on the other side
		_note("wraps up", f, o, {"at": at})
		f.haul = [o.id, t]
		_harm(o, 4.0, f)
		var over: Vector3 = ((f.pos - o.pos) * Vector3(1, 0, 1)).normalized()
		_be(f, "wrap", 0.95)
		f.target = o.id
		f.vel = Vector3.ZERO
		f.swing_from = o.pos
		if o.car >= 0: _drop_car(o)
		if o.carry >= 0: _let_go(o)
		o.wrapped_by = f.id
		o.vel = Vector3.ZERO
		o.move = ""
		_be(o, "held")
		return
	if f.move == "sling" and o.pos.y > 1.2:          # met in mid air, and driven back down with everything behind it
		_note("tackles in the air", f, o, {"at": at})
		_harm(o, 12.0 * (1.0 + f.strength / 100.0), f)
		o.held_by = -1
		var down: Vector3 = (f.aim * Vector3(1, 0, 1)).normalized() * 7.0 + Vector3.DOWN * 17.0
		_launch(o, down, f)
		f.vel = Vector3(f.aim.x, 0.2, f.aim.z) * 5.0
		f.move = ""
		f.cool = 0.7
		_be(f, "free")
		return
	if f.move == "sling":          # they arrive on top of them and the two of them slide
		_note("tackles", f, o, {"at": at})
		_harm(o, 9.0 * (1.0 + f.strength / 100.0), f)
		o.pinned_by = f.id
		o.vel = Vector3.ZERO
		o.move = ""
		o.face = atan2(-f.aim.x, -f.aim.z)
		_be(o, "pinned")
		f.target = o.id
		f.blows = 0
		f.move = ""
		f.vel = f.aim * 13.0
		f.pos = o.pos
		_be(f, "skid", 0.7)
		return
	if f.move == "haymaker":          # the whole stretched arm coming home at once
		_note("haymaker lands", f, o, {"at": at})
		_pulse(f, at, 4.0, 0.0, 5.0, [f.id, o.id])
		_shake_walls(f, at, 2.5)
	var run: float = 1.0
	if f.tool in SWUNG and m.limb in ["l", "r"]: run = SWUNG[f.tool]
	if fast(f): run = 1.0 + (1.2 if t - f.run_hit < 1.0 else 0.0)
	_harm(o, m.dmg * strong * head * run * (minf(1.0, edge(f, o)) if run > 1.0 else edge(f, o)) * (0.7 if mighty(o) and not mighty(f) else 1.0) *          # hitting one of those is hitting a wall
		 (1.0 if o.pos.y < 1.0 else 1.1), f)
	o.last_hit_at = t
	if t - f.get("sonic", -9.0) < 0.5:          # everything they were carrying, arriving at once
		f.sonic = -9.0
		_note("hits at full speed", f, o, {"at": at})
		_harm(o, 30.0, f)
		_launch(o, ahead(f) * 15.0 * sqrt(78.0 / o.mass) + Vector3.UP * 4.0, f)
		_pulse(f, at, 5.0, 0.0, 7.0, [f.id, o.id])
		_shake_walls(f, at, 3.0)
		return
	if o.state == "down" and not mighty(f): return          # hit where they lie, and they stay lying
	var way: Vector3 = f.aim if f.move in ["dive", "sling"] else (ahead(f))
	# The strong stand up to the strong: what sends an ordinary body across the street rocks one of these on its heels.
	var v: float = m.push * (1.0 + f.strength / 25.0) * 78.0 / o.mass / (1.0 + o.strength / 60.0)
	if f.ordinary: v *= 0.5          # an ordinary arm knocks somebody down, not across the street
	v *= minf(1.0, edge(f, o))
	if mighty(f) and o.size < 2.0: v *= 2.0          # there is no such thing as a light tap from this one
	if o.car >= 0: _drop_car(o)
	if o.carry >= 0: _let_go(o)
	if o.size < 2.0 and (mighty(f) or f.move in ["launcher", "dive", "tail"] or v > 8.0 or o.state == "launched" or o.pos.y > 1.0) or o.hp <= 0.0 or v > 6.0:
		_launch(o, way * v + Vector3.UP * (minf(2.5 + v * 0.25, 9.0) if f.move == "launcher" else 2.0 if o.pos.y < 1.0 else way.y * v), f)
	else:
		o.vel = way * v
		if o.size > 1.5 and f.move not in ["launcher", "dive", "kick"]: return          # it takes more than that to stop a giant
		# Somebody that strong is not stopped by a light blow, only rocked.
		if mighty(o) and v < 2.0:
			o.rocked = o.get("rocked", 0) + 1 if t - o.get("rocked_at", -9.0) < 0.5 else 1          # unless they keep coming
			o.rocked_at = t
			if o.rocked < 4: return
			o.rocked = 0
			_note("staggers", o, f)
			o.move = ""
			_be(o, "stun", 0.4)
			return
		o.move = ""
		_be(o, "stun", m.stun * (0.6 if o.metal or o.dragon else 1.0))


## Somebody else was in the middle of laying into the one who has just been hit, or has just been hit themselves.
func _breaks_up(o: Dictionary, by: Dictionary) -> void:
	for m: Dictionary in fighters:
		if m.id != by.id and m.team != o.team and m.state == "attack" and m.target == o.id and m.combo_hits > 0 and m.combo.size() > m.step + 1:
			_note("cuts in", by, m, {"off": o.id})
	if o.state == "attack" and o.combo_hits > 0 and o.target >= 0 and o.target != by.id:
		_note("breaks up", by, o, {"off": o.target})


func _launch(o: Dictionary, vel: Vector3, by: Dictionary) -> void:
	if o.state == "held": return
	if o.car >= 0: _drop_car(o)
	if o.carry >= 0: _let_go(o)
	var flat: float = Vector2(vel.x, vel.z).length()
	var most: float = 45.0 if not by.is_empty() and mighty(by) else 24.0          # from the very strongest, clean across the block and through what is on it
	if flat > most:
		vel.x *= most / flat
		vel.z *= most / flat
	o.vel = vel
	o.bounces = 0
	o.airy = false
	o.move = ""
	o.pos.y += 0.03
	o.cool = 0.3
	_be(o, "launched")
	if Vector2(vel.x, vel.z).length() > 6.0: _note("launches", by, o, {"v": vel.length()})


# ---- what is thrown and shot ----

func _fire(f: Dictionary) -> void:
	if f.get("burst", false):
		f.burst = false
		_burst_spikes(f)
		return
	if f.target < 0: return
	var o: Dictionary = fighters[f.target]
	if f.spikes > 0.0:
		var out: Vector3 = f.pos + Vector3.UP * 1.4 + ahead(f) * 0.5
		var soon: Vector3 = middle(o) + o.vel * (out.distance_to(middle(o)) / 30.0)
		for turn: float in [-0.07, 0.0, 0.07]:          # three at once, a little apart
			_loose(f, out, (soon - out).normalized().rotated(Vector3.UP, turn + rng.randfn(0.0, 0.03)) * 30.0, 1.2)
		f.power -= 9.0
		_note("throws spikes", f, o)
		return
	if has_gun(f) and f.blast <= 0.0 and f.fire <= 0.0:
		var muzzle: Vector3 = f.pos + Vector3.UP * 1.4 + ahead(f) * 0.6
		var spread: float = (1.0 - f.skill) * 0.7
		var at: Vector3 = middle(o) + o.vel * (muzzle.distance_to(middle(o)) / 75.0) + Vector3(rng.randfn(0.0, spread), rng.randfn(0.0, spread * 0.5), rng.randfn(0.0, spread))
		shots.append({"kind": "bullet", "by": f.id, "team": f.team, "pos": muzzle, "vel": (at - muzzle).normalized() * 75.0, "r": 0.05, "life": 0.7, "power": 80.0 if f.tool == "shotgun" else 40.0, "saw": {}})
		_note("fires", f, o)
		return
	var fire: bool = f.fire > f.blast
	var speed: float = 19.0 if fire else 30.0
	var from: Vector3 = f.pos + Vector3.UP * 1.45 + ahead(f) * 0.6
	var lead: float = from.distance_to(middle(o)) / speed
	var aim: Vector3 = middle(o) + o.vel * lead
	var stray: float = (1.0 - f.skill) * 0.9 * clampf(from.distance_to(middle(o)) / 12.0, 0.08, 1.0)
	aim += Vector3(rng.randfn(0.0, stray), rng.randfn(0.0, stray * 0.5), rng.randfn(0.0, stray))
	f.power -= 22.0
	shots.append({"kind": "fire" if fire else "bolt", "by": f.id, "team": f.team, "pos": from, "vel": (aim - from).normalized() * speed, "r": 0.24 if fire else 0.18, "life": 1.6, "power": f.fire if fire else f.blast, "saw": {}})
	_note("fires" if fire else "blasts", f, o)


## In the hand, or on the hip of somebody who is also carrying a baton.
static func has_gun(f: Dictionary) -> bool: return f.tool in Arms.GUNS or f.gun


func _loose(f: Dictionary, from: Vector3, vel: Vector3, life: float) -> void:
	shots.append({"kind": "spike", "by": f.id, "team": f.team, "pos": from, "vel": vel, "r": 0.09, "life": life, "power": f.spikes, "saw": {}})


## Every quill on them at once, in every direction.
func _burst_spikes(f: Dictionary) -> void:
	f.power = maxf(0.0, f.power - 26.0)
	for i in 20:
		var turn: float = i * TAU / 20.0 + rng.randf() * 0.1
		_loose(f, f.pos + Vector3.UP * (1.4 if i % 2 == 0 else 0.9) + Vector3(sin(turn), 0, cos(turn)) * 0.4, Vector3(sin(turn), 0.02, cos(turn)) * 26.0, 0.55)
	_note("spike burst", f, {}, {"at": f.pos + Vector3.UP})


## A body that goes as far as it likes: hit from across the street, haul people over the top, throw itself.
func _stretcher(f: Dictionary, o: Dictionary, flat: Vector3, d: float) -> void:
	var to := flat.normalized()
	var facing: bool = ahead(f).dot(to) > 0.7
	if o.pos.y > 1.8 and f.cool <= 0.0 and f.stam > 8.0 and facing and _clear(f, o):
		# Up there is not out of reach.
		var span: float = (middle(o) - f.pos - Vector3.UP * 1.4).length()
		if span < 6.3 and t > f.get("yank_at", 3.0) and o.state != "launched":
			f.yank_at = t + 4.0
			_attack(f, ["yank"])
			_note("reaches up", f, o)
			return
		if d < 12.0 and t > f.get("sling_at", 5.0) and f.stam > 25.0 and o.state != "launched":
			f.sling_at = t + 6.0
			_attack(f, ["sling"])
			f.aim = (middle(o) - middle(f)).normalized()
			f.anchor = f.pos + f.aim * (span + 1.5) + Vector3.UP * 1.3
			_note("slingshots up", f, o)
			return
		if span < 6.3:
			_attack(f, [["lash"], ["lash", "lash"], ["lash", "lash", "lash"]][rng.randi_range(0, 2)].duplicate())
			return
	if f.cool <= 0.0 and f.stam > 8.0 and facing and o.state != "down" and o.pos.y <= 1.8 and _clear(f, o):
		# They know how far they go: nothing is thrown at somebody out of reach.
		if d > 1.5 and d < 5.8 and t > f.get("yank_at", 3.0) and o.state != "launched":
			f.yank_at = t + 4.0
			_attack(f, ["yank"])
			return
		if d > 5.0 and d < 13.0 and t > f.get("sling_at", 5.0) and f.stam > 25.0:
			f.sling_at = t + 9.0
			_attack(f, ["sling"])
			f.aim = to
			f.anchor = f.pos + to * minf(d + 1.0, 11.0) + Vector3.UP * 1.3
			_note("slingshots", f, o)
			return
		if mighty(f) and d > 2.5 and d < 7.6 and t > f.get("big_at", 2.0) and f.stam > 20.0:
			f.big_at = t + 6.5
			_attack(f, ["haymaker"])
			_note("winds up", f, o)
			return
		if d < 6.0:
			var kicks: bool = d < 5.4
			_attack(f, ([["lash"], ["lash", "lash"], ["lashkick"], ["lash", "lashkick"], ["lash", "lash", "lashkick"]] if kicks else [["lash"], ["lash", "lash"]])[rng.randi_range(0, 4 if kicks else 1)].duplicate())
			return
	# Just out of reach of anything but them.
	var want: Vector3 = to * clampf(d - 4.5, -1.0, 1.0) + Vector3(-to.z, 0, to.x) * f.side * 0.7
	f.vel = f.vel.lerp((_toward(f, o.pos) if d > 8.0 else want.normalized()) * run_speed(f), 1.0 - exp(-9.0 * DT))
	if rng.randf() < 0.5 * DT: f.side = -f.side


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
		var from: Vector3 = s.pos
		s.pos += s.vel * dt
		var by: Dictionary = fighters[s.by]
		var met := {}
		var part := ""
		for o: Dictionary in fighters:
			if o.id == s.by or o.state == "out": continue
			for k in range(1, 5):          # all along the way it has just come, so nothing skips through
				var p: Vector3 = from.lerp(s.pos, k / 4.0)
				part = touching(o, p, s.r)
				if part != "":
					s.pos = p
					break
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
			var dmg: float = {"fire": 20.0, "bolt": 22.0, "slab": 20.0, "breath": 4.0, "spike": 7.0, "bullet": 38.0}[s.kind] * (0.6 + s.power / 110.0)
			if s.kind == "bullet" and part == "head": dmg *= 3.0          # one lucky shot
			_harm(met, dmg, by)
			if s.kind == "spike":          # in, and it stings
				if met.state not in ["launched", "out"]:
					met.vel += way * 1.0
					if s.power > 0.0 and met.stretch > 0.0: _note("sticks", met, by)
					met.move = ""
					_be(met, "stun", 0.14)
			elif s.kind == "breath":          # it burns and drives them back; it does not knock them flat
				met.burn = 2.0
				met.vel += way * 1.2
			elif s.kind == "fire":
				met.burn = 3.0
				if met.state != "launched" and met.state != "out" and not (met.state == "attack" and met.move == "sling"):          # flung that hard, a fireball does not stop them
					met.vel = way * 3.0
					met.move = ""
					_be(met, "stun", 0.45)
			else:
				var v: float = (6.0 + s.power * 0.14) * 78.0 / met.mass * (1.2 if s.kind == "slab" else 1.0)
				_launch(met, way * v + Vector3.UP * (2.0 + v * 0.15), by)
		elif s.life <= 0.0 or s.pos.y < 0.05 or wall(s.pos.x, s.pos.z) > s.pos.y:
			shots.erase(s)
			var more := {"by_what": s.kind, "at": s.pos, "way": s.vel.normalized()}
			if s.kind == "spike" and wall(s.pos.x, s.pos.z) <= s.pos.y:          # down in the street, point up
				more.quill = quills.size() + int(t * 1000.0) * 100
				quills.append({"id": more.quill, "pos": Vector3(s.pos.x, 0, s.pos.z), "by": s.by})
				if quills.size() > 80: _note("quill gone", by, {}, {"quill": quills.pop_front().id})
			_note("smashes", by, {}, more)


## A stamp that hard goes out along the ground as a ring. Whoever is standing where it passes is thrown off
## their feet, parked cars hop, and only being in the air or further off than it reaches saves anybody.
const QUAKE := 11.0

func _waves(dt: float) -> void:
	for w: Dictionary in waves.duplicate():
		var was: float = w.r
		w.r += 24.0 * dt
		var by: Dictionary = fighters[w.by]
		for o: Dictionary in fighters:
			if o.id in w.hit or o.state in ["held", "out"] or o.pos.y > 0.5: continue
			var off: Vector3 = (o.pos - w.at) * Vector3(1, 0, 1)
			var d: float = off.length()
			if d > w.r or d < was - 0.6 or d > QUAKE: continue
			w.hit.append(o.id)
			var share: float = 1.0 - d / (QUAKE + 3.0)
			_note("knocked off their feet", o, by)
			_breaks_up(o, by)
			_harm(o, 11.0 * share, by)
			_launch(o, off.normalized() * 9.0 * share + Vector3.UP * 10.0 * share * sqrt(78.0 / o.mass), by)
		for p: Dictionary in folk:
			var off: Vector3 = (p.pos - w.at) * Vector3(1, 0, 1)
			if p.state != "hurt" and off.length() <= w.r and off.length() >= was - 0.6 and off.length() < QUAKE * 0.7: _knock(p, off.normalized() * 4.0, 8.0)
		for c: Dictionary in cars:
			var off: Vector3 = (c.pos - w.at) * Vector3(1, 0, 1)
			if c.state not in ["parked", "resting"] or off.length() > w.r or off.length() < was - 0.6 or off.length() > QUAKE: continue
			c.state = "flying"
			c.by = w.by
			c.hit = [w.by]
			c.vel = off.normalized() * 3.0 + Vector3.UP * 6.0
			c.spin = rng.randf_range(-1.5, 1.5)
		if w.r >= QUAKE: waves.erase(w)


## Coiled round them: drawn in, up over the top, and down into the street on the far side.
func _wrapping(f: Dictionary, now: float) -> void:
	var o: Dictionary = fighters[f.target]
	if o.state != "held" or o.get("wrapped_by", -1) != f.id:
		_be(f, "free")
		return
	f.vel = Vector3.ZERO
	var off: Vector3 = (f.swing_from - f.pos) * Vector3(1, 0, 1)
	var u: float = clampf((now - f.since - 0.25) / (f.for - 0.25), 0.0, 1.0)
	var turn: float = u * u * (3.0 - 2.0 * u) * PI
	var far: float = lerpf(off.length(), 2.4, minf(1.0, u * 2.0))
	var way := off.normalized()
	var at: Vector3 = f.pos + way * cos(turn) * far + Vector3.UP * (sin(turn) * 3.2 + maxf(0.0, f.swing_from.y) * (1.0 - u))
	if wall(at.x, at.z) <= at.y or at.y > 2.8: o.pos = at
	o.airy = false
	f.face = atan2(o.pos.x - f.pos.x, o.pos.z - f.pos.z) if absf(cos(turn)) > 0.3 else f.face
	if u >= 1.0:
		o.wrapped_by = -1
		_be(o, "free")
		_note("slams over", f, o, {"at": o.pos})
		o.pos.y = maxf(o.pos.y, 0.4)
		_launch(o, -way * 5.0 + Vector3.DOWN * (13.0 + f.strength * 0.08), f)
		_be(f, "free")
		f.cool = 0.5


## Riding them along the ground until the slide runs out, then staying on top.
func _skidding(f: Dictionary, dt: float, now: float) -> void:
	var o: Dictionary = fighters[f.target]
	if o.state != "pinned" or o.pinned_by != f.id:
		_be(f, "free")
		return
	f.vel *= exp(-4.5 * dt)
	var next: Vector3 = f.pos + f.aim * 1.2          # the slide stops short of a wall, with room for both of them
	if wall(next.x, next.z) > 0.0: f.vel = Vector3.ZERO
	o.pos = f.pos
	if now - f.since > f.for: _be(f, "pin", 1.1)


## Sat on top and hitting. It ends when somebody stronger throws them off, somebody quicker wriggles out,
## somebody else knocks them off, or they run out of time.
func _pinning(f: Dictionary, now: float) -> void:
	var o: Dictionary = fighters[f.target]
	if o.state != "pinned" or o.pinned_by != f.id:
		_be(f, "free")
		return
	f.pos = f.pos.move_toward(o.pos, 3.0 * DT)          # the last step down onto them, a third of this each part of a tick
	f.vel = Vector3.ZERO
	var on: float = now - f.since
	if f.blows < int((on - 0.15) / (0.16 if fast(f) else 0.34)) + 1 and on > 0.15:
		f.blows += 1
		f.stam = maxf(0.0, f.stam - 1.5)
		_note("ground punch", f, o, {"at": o.pos + Vector3.UP * 0.35})
		if o.spikes > 0.0: _harm(f, 1.5, o)
		_harm(o, 3.0 * (1.0 + f.strength / 70.0) * (1.6 if mighty(f) else 1.0) * (0.7 if mighty(o) and not mighty(f) else 1.0), f)
	if o.hp <= 0.0:
		_be(o, "out")
		_be(f, "free")
	elif o.strength > f.strength + 30.0 and on > 0.45:
		_note("throws them off", o, f, {"at": o.pos})
		_be(o, "free")
		_launch(f, Vector3(sin(o.face), 0, cos(o.face)) * 10.0 + Vector3.UP * 8.0, o)
	elif fast(o) and on > 0.7:
		_note("wriggles free", o, f, {"at": o.pos})
		o.pos += Vector3(sin(o.face), 0, cos(o.face)) * 1.6 if wall(o.pos.x + sin(o.face) * 1.6, o.pos.z + cos(o.face) * 1.6) <= 0.0 else Vector3.ZERO
		_be(o, "free")
		_be(f, "free")
		f.cool = 0.4
	elif on > f.for:
		_be(o, "down", 0.3)
		_be(f, "free")


## A quill in the street goes into the next foot, or back, that lands on it.
func _tread() -> void:
	for q: Dictionary in quills.duplicate():
		for o: Dictionary in fighters:
			if o.id == q.by or o.state in ["out", "held"] or o.pos.y > 0.25: continue
			if Vector2(o.pos.x - q.pos.x, o.pos.z - q.pos.z).length() > 0.45: continue
			quills.erase(q)
			_note("treads on a quill", o, fighters[q.by], {"at": q.pos, "quill": q.id})
			_harm(o, 5.0, fighters[q.by])
			if o.state == "free": _be(o, "stun", 0.22)
			break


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
## Down, carried, flying, or one on top of the other on purpose: nobody shoves these apart.
const APART_NOT := ["out", "down", "held", "carry", "launched", "pin", "pinned", "skid", "wrap"]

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
			if a.state in APART_NOT or b.state in APART_NOT or absf(a.pos.y - b.pos.y) > 1.5: continue
			var d: Vector3 = (b.pos - a.pos) * Vector3(1, 0, 1)
			var gap: float = 0.36 * (a.size + b.size) - d.length()
			if gap <= 0.0: continue
			var way := d.normalized() if d.length() > 0.001 else Vector3.RIGHT
			var share: float = b.mass / (a.mass + b.mass)
			for pair in [[a, -way * gap * share], [b, way * gap * (1.0 - share)]]:
				var to: Vector3 = pair[0].pos + pair[1]
				if wall(to.x, to.z) <= pair[0].pos.y + 0.3: pair[0].pos = to


# ---- fire, shock, cars

func _breathe(f: Dictionary, now: float) -> void:
	if f.target < 0 or int(now * 12.0) == int((now - DT / SUB) * 12.0) or now - f.since < 0.25: return
	var o: Dictionary = fighters[f.target]
	var from: Vector3 = f.pos + Vector3.UP * 1.5 + ahead(f) * 0.5
	var aim: Vector3 = (middle(o) - from).normalized()
	aim = aim.rotated(Vector3.UP, sin((now - f.since) * 5.0) * 0.22 + rng.randfn(0.0, 0.05))          # swept across them
	f.face = lerp_angle(f.face, atan2(aim.x, aim.z), 0.3)
	f.power = maxf(0.0, f.power - 1.2)
	shots.append({"kind": "breath", "by": f.id, "team": f.team, "pos": from, "vel": aim * 17.0, "r": 0.35, "life": 0.7, "power": f.fire, "saw": {}})


## Something that hits the air so hard that it goes out in a ring and takes people and loose things with it.
func _pulse(by: Dictionary, at: Vector3, far: float, dmg: float, push: float, spare := []) -> void:
	_note("pulse", by, {}, {"at": at, "far": far})
	for o: Dictionary in fighters:
		if o.id == by.id or o.id in spare or o.state == "held" or o.pos.y > 2.0: continue
		var d: float = Vector2(o.pos.x - at.x, o.pos.z - at.z).length()
		if d > far: continue
		var share := 1.0 - d / (far + 1.0)
		var away: Vector3 = Vector3(o.pos.x - at.x, 0, o.pos.z - at.z).normalized()
		if o.team != by.team and dmg > 0.0: _harm(o, dmg * share, by)
		if o.size < 1.5:
			if dmg > 0.0 and share > 0.35: _launch(o, away * push * share + Vector3.UP * 3.0 * share, by)
			else: o.vel += away * push * share
	for p: Dictionary in folk:
		if p.pos.distance_to(at) < far and p.state != "hurt": _knock(p, Vector3(p.pos.x - at.x, 0, p.pos.z - at.z).normalized() * push, 6.0 * (1.0 - p.pos.distance_to(at) / (far + 1.0)))


func _box(c: Dictionary, at: Vector3) -> Vector3: return Basis(Vector3.UP, c.yaw).inverse() * (at - c.pos)


## The nearest point of a car to `at`.
func car_point(c: Dictionary, at: Vector3) -> Vector3:
	return c.pos + Basis(Vector3.UP, c.yaw) * _box(c, at).clamp(-CAR, CAR)


func _heave(f: Dictionary) -> void:
	if f.car < 0: return
	var c: Dictionary = cars[f.car]
	f.car = -1
	c.state = "flying"
	c.by = f.id
	c.hit = []
	if f.target < 0: return
	var o: Dictionary = fighters[f.target]
	var speed := 20.0
	var lead: float = c.pos.distance_to(middle(o)) / speed
	var aim: Vector3 = middle(o) + o.vel * lead + Vector3.UP * (0.5 * G * lead * lead)
	c.vel = (aim - c.pos).normalized() * speed
	c.spin = rng.randf_range(2.0, 4.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	_note("throws a car", f, o, {"at": c.pos})


func _drop_car(f: Dictionary) -> void:
	var c: Dictionary = cars[f.car]
	f.car = -1
	c.state = "flying"
	c.vel = Vector3.ZERO
	c.hit = [f.id]
	if f.state == "hoist": _be(f, "free")


## A fist strong enough sends a flying car back the way it came.
func _punch_car(f: Dictionary, at: Vector3) -> void:
	if f.strength < 60.0 and f.size < 1.5: return
	for c: Dictionary in cars:
		if c.state != "flying" or c.by == f.id or f.id in c.hit or car_point(c, at).distance_to(at) > 0.3 * f.size: continue
		c.hit = [f.id]
		c.by = f.id
		c.vel = ahead(f) * maxf(16.0, Vector3(c.vel).length()) + Vector3.UP * 4.0
		c.spin = -c.spin
		_dent(c, at, ahead(f), 0.5)
		_note("punches the car back", f, {}, {"at": at})
		_pulse(f, at, 3.5, 0.0, 4.0, [f.id])


func _dent(c: Dictionary, at: Vector3, way: Vector3, deep: float) -> void:
	var l := _box(c, at).clamp(-CAR, CAR)
	var d := Basis(Vector3.UP, c.yaw).inverse() * way
	if c.bends.size() < 14: c.bends.append([snappedf(l.x, 0.01), snappedf(l.y, 0.01), snappedf(l.z, 0.01), snappedf(d.x, 0.01), snappedf(d.y, 0.01), snappedf(d.z, 0.01), snappedf(deep, 0.01)])
	c.dents += 1
	c.wear = c.get("wear", 0.0) + deep
	if c.wear >= 1.3 and not c.get("blown", false): _explode(c)


func _cars(dt: float) -> void:
	for c: Dictionary in cars:
		if c.state == "held":
			var f: Dictionary = fighters[c.by]
			var up: float = clampf((t - f.since) / 0.4, 0.0, 1.0)
			c.pos = Vector3(c.from).lerp(f.pos + Vector3.UP * (2.45 * f.size + CAR.y * 0.4), up)
			c.yaw = lerp_angle(c.yaw, f.face + PI / 2, 0.15)
			continue
		if c.state == "flying":
			c.vel.y -= G * dt
			c.pos += c.vel * dt
			c.roll += c.spin * dt
			var speed: float = Vector3(c.vel).length()
			if speed > 6.0:
				for o: Dictionary in fighters:
					if o.id == c.by or o.id in c.hit or o.state in ["held", "out"]: continue
					var near := car_point(c, middle(o))
					if touching(o, near, 0.15) == "": continue
					c.hit.append(o.id)
					_note("car hits", fighters[c.by], o, {"at": near})
					_breaks_up(o, fighters[c.by])
					_harm(o, speed * 1.5, fighters[c.by])
					var send: float = minf(speed * 0.8 * 78.0 / o.mass * 1.6, 16.0)
					if o.size < 2.0 or send > 4.0: _launch(o, Vector3(c.vel).normalized() * send + Vector3.UP * 3.0, fighters[c.by])
					_dent(c, near, -Vector3(c.vel).normalized(), 0.35)
					c.vel *= 0.65
				for p: Dictionary in folk:
					if p.state != "hurt" and car_point(c, p.pos + Vector3.UP).distance_to(p.pos + Vector3.UP) < 0.55: _knock(p, Vector3(c.vel) * 0.5, 40.0)
			for x in [-1.0, 1.0]:          # either end into a wall
				var end: Vector3 = c.pos + Basis(Vector3.UP, c.yaw) * Vector3(CAR.x * x, 0, 0)
				var high := wall(end.x, end.z)
				if high > end.y:
					if speed > 8.0 and smash_wall(end.x, end.z, fighters[c.by], "car"):
						c.vel *= 0.55
						_dent(c, end, -Vector3(c.vel).normalized(), 0.3)
					else:
						c.pos -= Vector3(c.vel.x, 0, c.vel.z) * dt * 2.0
						c.vel = Vector3(-c.vel.x * 0.2, c.vel.y, -c.vel.z * 0.2)
			if c.pos.y <= CAR.y:
				c.pos.y = CAR.y
				if c.vel.y < -5.0:
					_note("car lands", fighters[c.by], {}, {"at": c.pos, "v": -c.vel.y})
					_dent(c, c.pos + Vector3.DOWN * CAR.y, Vector3.UP, 0.25)
					c.vel.y *= -0.28
				else: c.vel.y = 0.0
				c.vel.x *= exp(-2.2 * dt)
				c.vel.z *= exp(-2.2 * dt)
				c.spin *= exp(-4.0 * dt)
				c.roll = lerp_angle(c.roll, roundf(c.roll / PI) * PI, 1.0 - exp(-7.0 * dt))          # onto its wheels or its back
				if Vector3(c.vel).length() < 0.6: c.state = "resting"
			continue
		# A car that stands there is solid. Bodies flung into it dent it and shove it, and a giant kicks it aside.
		for f: Dictionary in fighters:
			if f.state == "held" or f.car == c.id or f.pos.y > 1.3: continue
			var l := _box(c, f.pos)
			var r: float = 0.3 * f.size
			if absf(l.x) >= CAR.x + r or absf(l.z) >= CAR.z + r: continue
			var speed: float = Vector2(f.vel.x, f.vel.z).length()
			if f.size > 1.5 and speed > 1.0 or f.state == "launched" and speed > 6.0:
				c.state = "flying"
				c.by = f.id if f.last_hit_by < 0 or f.size > 1.5 else f.last_hit_by
				c.hit = [f.id]
				c.vel = f.vel * (1.3 if f.size > 1.5 else 0.5) + Vector3.UP * (5.0 if f.size > 1.5 else 2.0)
				c.spin = rng.randf_range(-3.0, 3.0)
				_dent(c, f.pos + Vector3.UP * 0.6, f.vel.normalized(), 0.4)
				_note("into a car", f, {}, {"at": f.pos + Vector3.UP * 0.6, "v": speed})
				if f.state == "launched":
					_harm(f, speed * 0.7, {})
					f.vel *= -0.2
				break
			if absf(l.x) - CAR.x > absf(l.z) - CAR.z: l.x = signf(l.x) * (CAR.x + r)
			else: l.z = signf(l.z) * (CAR.z + r)
			var out: Vector3 = c.pos + Basis(Vector3.UP, c.yaw) * l
			if wall(out.x, out.z) <= 0.0: f.pos = Vector3(out.x, f.pos.y, out.z)


# ---- everybody else

func add_folk(id: int, at: Vector3) -> void:
	folk.append({"id": id, "pos": at, "vel": Vector3.ZERO, "state": "watch", "face": 0.0, "goal": Vector3.INF, "path": [], "hurt": 0.0, "since": 0.0, "nerve": (id * 37 % 101) / 101.0})


func _knock(p: Dictionary, vel: Vector3, dmg: float) -> void:
	if dmg < 2.0:
		p.state = "run"
		return
	p.state = "hurt"
	p.vel = vel + Vector3.UP * 3.0
	p.hurt = minf(90.0, p.hurt + dmg)
	p.since = t
	events.append({"t": t, "kind": "bystander hurt", "a": -1, "b": -1, "at": p.pos, "who": p.id})


## A body's thickness does not care whose side somebody is on, or whether they are in the fight at all: any fist,
## foot, shot, slab or flung body that reaches where they are, hits them.
func _bystanders(now: float) -> void:
	for p: Dictionary in folk:
		if p.state == "hurt": continue
		var low: Vector3 = p.pos + Vector3.UP * 0.2
		var top: Vector3 = p.pos + Vector3.UP * 1.65
		for f: Dictionary in fighters:
			if f.state == "attack" and f.move != "clap" and (tip(f, now).live if f.move != "dive" else now - f.since < 0.35 / quick(f)):
				if Geometry3D.get_closest_point_to_segment(f.tip, low, top).distance_to(f.tip) > 0.3 + FIST * f.size: continue
				var v: float = MOVES[f.move].push * (1.0 + f.strength / 25.0)
				_knock(p, ahead(f) * minf(v, 14.0), 8.0 + v * 2.0)
				_note("bystander hit", f, {}, {"at": f.tip, "who": p.id, "by_what": f.move})
				break
			elif f.state == "launched" and Vector3(f.vel).length() > 4.0 and middle(f).distance_to(p.pos + Vector3.UP) < 0.45 + 0.35 * f.size:
				_knock(p, Vector3(f.vel) * 0.6, Vector3(f.vel).length() * 3.0 * sqrt(f.size))
				_note("bystander hit", f, {}, {"at": p.pos + Vector3.UP, "who": p.id, "by_what": "body"})
				f.vel *= 0.8
				break
		if p.state == "hurt": continue
		for s: Dictionary in shots:
			if Geometry3D.get_closest_point_to_segment(s.pos, low, top).distance_to(s.pos) > 0.25 + s.r: continue
			_knock(p, Vector3(s.vel).normalized() * 4.0, 20.0)
			_note("bystander hit", fighters[s.by], {}, {"at": s.pos, "who": p.id, "by_what": s.kind})
			break


## Nobody carries on with their evening next to this. They get away from it: out of the door if they are indoors,
## by the streets, as far as they can get, and if it follows them or the wall comes in they go again.
func _folk(dt: float) -> void:
	for p: Dictionary in folk:
		if p.state == "hurt":
			p.vel.y -= G * dt
			var to: Vector3 = p.pos + p.vel * dt
			if wall(to.x, to.z) <= 0.0: p.pos = to
			if p.pos.y <= 0.0:
				p.pos.y = 0.0
				p.vel = Vector3.ZERO
			continue
		var near := INF
		var from := Vector3.ZERO
		for f: Dictionary in fighters:
			var d: float = f.pos.distance_to(p.pos)
			if d < near and f.state != "out":
				near = d
				from = f.pos
		var alarm: float = 16.0 + 8.0 * (1.0 - p.nerve)
		if p.state != "run" and near < alarm and t > 0.2 + p.nerve:
			p.state = "run"
			p.path = _away(p.pos, from)
			p.since = t
			events.append({"t": t, "kind": "flees", "a": -1, "b": -1, "at": p.pos, "who": p.id})
		if p.state == "run":
			while not p.path.is_empty() and Vector2(p.path[0].x * 2.0 + 1.0 - p.pos.x, p.path[0].y * 2.0 + 1.0 - p.pos.z).length() < 0.7: p.path.pop_front()
			if p.path.is_empty() or near < 8.0 and t - p.since > 1.0:
				p.since = t
				p.path = _away(p.pos, from)
			if p.path.is_empty() or near > 30.0:          # nowhere to go, or far enough: down behind something
				p.state = "cower"
				p.vel = Vector3.ZERO
				continue
			var way := Vector3(p.path[0].x * 2.0 + 1.0 - p.pos.x, 0, p.path[0].y * 2.0 + 1.0 - p.pos.z).normalized()
			p.vel = way * (4.2 + p.nerve * 1.5)
			p.face = atan2(way.x, way.z)
			var next: Vector3 = p.pos + p.vel * dt
			if wall(next.x, next.z) <= 0.0: p.pos = next
			else: p.path = []
		else: p.face = atan2(from.x - p.pos.x, from.z - p.pos.z)


## The way to the best place to be that can be walked to: far from `from`, and not back past it.
func _away(at: Vector3, from: Vector3) -> Array:
	if map == null: return []
	var here := Vector2i(floori(at.x / 2.0), floori(at.z / 2.0))
	var away: Vector3 = ((at - from) * Vector3(1, 0, 1)).normalized()
	for reach: float in [24.0, 14.0, 7.0]:
		for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
			var to: Vector3 = at + away.rotated(Vector3.UP, turn) * reach
			var tile := Vector2i(floori(to.x / 2.0), floori(to.z / 2.0))
			if not map.inside(tile) or not map.walkable(tile): continue
			var path: Array = map.path(here, tile)
			if not path.is_empty() and path.size() < reach * 3.0: return path.duplicate()          # the way out of a room is not straight
	return []

# ---- a car that has had too much

func _explode(c: Dictionary) -> void:
	c.blown = true
	if c.state == "held":          # in somebody's hands when it goes
		var holder: Dictionary = fighters[c.by]
		holder.car = -1
		if holder.state == "hoist": _be(holder, "free")
	c.state = "flying"
	c.vel = Vector3(c.vel) * 0.3 + Vector3.UP * 7.0
	c.spin = rng.randf_range(-5.0, 5.0)
	_note("car explodes", fighters[c.by], {}, {"at": c.pos})
	for o: Dictionary in fighters:
		var d: float = o.pos.distance_to(c.pos)
		if d > 6.0 or o.state == "held": continue
		var share := 1.0 - d / 7.0
		var away: Vector3 = ((o.pos - c.pos) * Vector3(1, 0, 1)).normalized()
		_harm(o, 34.0 * share, {})
		o.burn = 1.5 * share
		if o.size < 2.0: _launch(o, away * 13.0 * share * sqrt(78.0 / o.mass) + Vector3.UP * 6.0 * share, fighters[c.by])
	for p: Dictionary in folk:
		if p.pos.distance_to(c.pos) < 7.0 and p.state != "hurt": _knock(p, (p.pos - c.pos).normalized() * 7.0, 30.0)


# ---- super speed against super strength

## A heading that does not run into a wall.
func _clear_way(f: Dictionary, want: Vector3) -> Vector3:
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var way: Vector3 = want.rotated(Vector3.UP, turn * f.side)
		if wall(f.pos.x + way.x * 2.5, f.pos.z + way.z * 2.5) <= 0.0 and wall(f.pos.x + way.x * 5.0, f.pos.z + way.z * 5.0) <= 0.0: return way
	return -want


func _plan(f: Dictionary, what: String) -> void:
	f.plan = what
	f.plan_t = t


## Speed is for choosing when. Stay out of reach and moving, make them swing at where you were, and go in when
## their back is turned, their arm is still out or their hands are full. In, a burst, and gone before the answer.
func _speedster(f: Dictionary, o: Dictionary, flat: Vector3, d: float) -> void:
	var to := flat.normalized()
	var round: Vector3 = Vector3(-to.z, 0, to.x) * f.side
	var behind: bool = ahead(o).dot(-to) < 0.1
	var spent: bool = o.state == "attack" and t - o.since > (MOVES[o.move].start + MOVES[o.move].active) / quick(o)
	var busy: bool = o.state in ["hoist", "stun", "shoot", "down"] or spent
	if f.power < 6.0: f.spent_out = true
	elif f.power > 35.0: f.spent_out = false
	var top: float = 17.0 if f.stam > 25.0 and not f.spent_out else 6.5
	var want := Vector3.ZERO
	# What they can see coming that is bigger than a fist: hands drawing together, a foot coming down, a car.
	var danger := Vector3.ZERO
	if o.state == "attack" and t - o.since < MOVES[o.move].start:
		if o.move == "clap" and d < 10.0 and ahead(o).dot(-to) > 0.6: danger = Vector3(-ahead(o).z, 0, ahead(o).x) * (1.0 if ahead(o).cross(-to).y < 0.0 else -1.0)
		elif o.move == "stomp" and d < 5.5: danger = -to
	for c: Dictionary in cars:
		if c.state == "flying" and c.by != f.id and c.pos.distance_to(f.pos) < 9.0 and Vector3(c.vel).dot(f.pos - c.pos) > 0.0:
			danger = Vector3(-c.vel.z, 0, c.vel.x).normalized() * f.side
	if danger != Vector3.ZERO:
		if f.plan != "dodge":
			_note("gets out of the way", f, o)
			_plan(f, "dodge")
		f.vel = f.vel.lerp(_clear_way(f, danger.normalized()) * 17.0, 1.0 - exp(-22.0 * DT))
		f.face = atan2(f.vel.x, f.vel.z)
		return
	match f.plan:
		"dodge": _plan(f, "circle")
		"circle":
			want = (round + to * clampf((d - 7.0) / 4.0, -1.0, 1.0)).normalized() * top * 0.75
			f.face = atan2(want.x, want.z)
			if f.power >= 30.0 and t > f.get("ring_at", 7.0) and d < 10.0 and o.state not in ["down", "launched"]:
				f.ring_at = t + 13.0
				_plan(f, "ring")
				_note("runs rings round", f, o)
			elif f.power >= 24.0 and t > f.get("run_up_at", 3.0) and o.state != "down":
				f.run_up_at = t + 11.0
				_plan(f, "back off")
				_note("takes a run up", f, o)
			elif f.stam > 30.0 and o.state != "down" and (busy or behind and t - f.plan_t > 0.4):
				_plan(f, "in")
				_note("sees an opening", f, o, {"why": "behind" if behind else "spent" if spent else "busy"})
			elif f.stam > 30.0 and t - f.plan_t > 1.1 + rng.randf(): _plan(f, "feint")
		"ring":          # round and round them, faster than they can turn, until the air takes their feet
			want = (round + to * clampf(d - 2.6, -1.0, 1.0)).normalized() * 17.0
			f.face = atan2(want.x, want.z)
			if t - f.plan_t > 1.5:
				if d < 4.5 and o.pos.y < 1.5: _whirlwind(f, o)
				_plan(f, "out")
		"back off":          # room to get up to speed
			want = -to * 17.0
			f.face = atan2(want.x, want.z)
			if d > 11.0 or t - f.plan_t > 0.8: _plan(f, "charge")
		"charge":          # all of it, in a straight line, into one blow
			want = to * 24.0
			f.face = atan2(flat.x, flat.z)
			if d < 2.0:
				f.sonic = t
				f.run_hit = t
				f.power = maxf(0.0, f.power - 24.0)
				_attack(f, ["launcher"])
				_plan(f, "hit")
				return
			if t - f.plan_t > 1.6: _plan(f, "circle")
		"feint":          # straight at them, and away just outside their reach, to draw the swing
			want = to * top
			f.face = atan2(want.x, want.z)
			if d < 3.3:
				_note("feints", f, o)
				f.side = -f.side
				_plan(f, "out")
		"in":
			var spot: Vector3 = o.pos - ahead(o) * 0.9
			var gap: Vector3 = (spot - f.pos) * Vector3(1, 0, 1)
			# A pass at full speed, fist out, straight through where they stand.
			if d > 4.0 and d < 8.0 and t - f.plan_t < 2.0 * DT and rng.randf() < 0.45 and _clear(f, o):
				f.run_hit = t
				_attack(f, ["dive"])
				f.aim = to
				_note("rushes past", f, o)
				_plan(f, "hit")
				return
			# Round them rather than through them.
			if not behind and d < 4.0 and d > 2.0: gap = round * 1.5 + to
			want = gap.normalized() * top
			f.face = atan2(flat.x, flat.z)
			if d < 1.45:
				f.run_hit = t
				_attack(f, [["jab", "cross", "jab", "cross", "jab", "cross", "jab", "cross", "hook", "kick"], ["jab", "jab", "cross", "jab", "jab", "cross", "jab", "launcher"], ["cross", "jab", "hook", "jab", "cross", "jab", "hook", "kick"]][rng.randi_range(0, 2)].duplicate())
				_note("flurry", f, o)
				_plan(f, "hit")
				return
			if t - f.plan_t > 1.6: _plan(f, "circle")
		"hit":          # the burst is over
			_plan(f, "out")
		"out":
			want = (-to * 0.8 + round * 0.6).normalized() * top
			f.face = atan2(want.x, want.z)
			if d > 7.0 or t - f.plan_t > 0.7: _plan(f, "circle")
	if f.stam < 22.0 and f.plan != "out":          # out of breath: stand well off until it comes back
		want = -to * 6.0 if d < 11.0 else Vector3.ZERO
		f.face = atan2(flat.x, flat.z)
		if f.plan != "circle": _plan(f, "circle")
	# The fight is here. Keeping out of reach is not leaving: they turn back before they are half a street off.
	if d > 13.0 and f.plan != "back off":
		f.vel = f.vel.lerp(_toward(f, o.pos) * maxf(want.length(), 10.0), 1.0 - exp(-13.0 * DT))          # by the streets
		f.face = atan2(f.vel.x, f.vel.z)
		return
	if want.length() > 0.1:
		var way := _clear_way(f, want.normalized())
		f.vel = f.vel.lerp(way * want.length(), 1.0 - exp(-13.0 * DT))
		f.stam = maxf(0.0, f.stam - want.length() * 0.3 * DT)
		f.power = maxf(0.0, f.power - maxf(0.0, f.vel.length() - 6.5) * 1.35 * DT)
	else: f.vel = f.vel.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * DT))


## They cannot be caught by running after them. So: keep turning to face them, swing at where they are going to be,
## clap or stamp to hit everywhere at once, and throw something big into their path.
func _against_speed(f: Dictionary, o: Dictionary, flat: Vector3, d: float) -> void:
	var to := flat.normalized()
	var facing: bool = ahead(f).dot(to) > 0.6
	var closing: float = -o.vel.dot(to)
	var soon: Vector3 = o.pos + o.vel * 0.2
	var there: float = Vector2(soon.x - f.pos.x, soon.z - f.pos.z).length()
	if f.cool <= 0.0 and f.stam > 10.0:
		for c: Dictionary in cars:          # is there a car between us, close enough to put a boot to?
			if c.state not in ["parked", "resting"] or d > 12.0: continue
			var near := car_point(c, f.pos + Vector3.UP * 0.6)
			if Vector2(near.x - f.pos.x, near.z - f.pos.z).length() > 1.4 or to.dot(((c.pos - f.pos) * Vector3(1, 0, 1)).normalized()) < 0.6: continue
			if ((o.pos - c.pos) * Vector3(1, 0, 1)).dot(to) <= 0.0: continue
			f.face = atan2(to.x, to.z)
			f.kick_car = c.id
			_attack(f, ["kick"])
			return
		# Crowded from behind or the side: stamp, and everything near goes up.
		if t > f.slam_at and d < 7.0 and o.pos.y < 0.5 and f.power >= 30.0:
			f.slam_at = t + 8.0
			f.power -= 30.0
			_attack(f, ["stomp"])
			_note("stamps", f, o)
			return
		if t > f.clap_at and facing and d > 3.0 and d < 9.0 and o.pos.y < 1.5 and f.power >= 22.0:
			f.clap_at = t + 6.5
			f.power -= 22.0
			_attack(f, ["clap"])
			_note("claps", f, o)
			return
		if there < 1.7 and closing > 1.0 or d < 1.5:
			f.face = atan2(soon.x - f.pos.x, soon.z - f.pos.z)
			_attack(f, [["launcher"], ["hook"], ["cross", "launcher"]][rng.randi_range(0, 2)].duplicate())
			return
	if t > f.fetch_at and f.stam > 30.0 and f.power >= 14.0 and d > 5.0:
		var near := 9.0
		for c: Dictionary in cars:
			var far: float = Vector2(c.pos.x - f.pos.x, c.pos.z - f.pos.z).length()
			if c.state in ["parked", "resting"] and not c.get("blown", false) and far < near:
				near = far
				f.fetch = c.id
		f.fetch_at = t + 5.0
	if f.fetch >= 0:
		var c: Dictionary = cars[f.fetch]
		var far: float = Vector2(c.pos.x - f.pos.x, c.pos.z - f.pos.z).length()
		if c.get("blown", false) or c.state not in ["parked", "resting"] or d < 3.0: f.fetch = -1
		elif far < 4.0:
			c.state = "held"
			c.by = f.id
			c.from = c.pos
			f.car = c.id
			f.fetch = -1
			f.fetch_at = t + 7.0
			f.stam -= 10.0
			f.power = maxf(0.0, f.power - 14.0)
			_be(f, "hoist", 0.7)
			f.vel = Vector3.ZERO
			_note("picks up a car", f, o)
			return
		else:
			f.vel = f.vel.lerp(_toward(f, c.pos) * run_speed(f), 1.0 - exp(-9.0 * DT))
			return
	# Walk them down, slowly, always facing.
	f.vel = f.vel.lerp(_toward(f, o.pos) * (3.6 if d > 3.0 else 0.0), 1.0 - exp(-6.0 * DT))


## A blow through the ground: walls right by it come down.
func _shake_walls(f: Dictionary, at: Vector3, far: float) -> void:
	for i in 8:
		var p: Vector3 = at + Vector3(sin(i * TAU / 8.0), 0, cos(i * TAU / 8.0)) * far * 0.75
		if wall(p.x, p.z) > 0.0: smash_wall(p.x, p.z, f, "blow")


## And cars by it jump off their wheels, dented. `way` is which way they are thrown; none is straight out from it.
func _shake_cars(f: Dictionary, at: Vector3, far: float, way: Vector3) -> void:
	for c: Dictionary in cars:
		if c.state not in ["parked", "resting"]: continue
		var off: Vector3 = (c.pos - at) * Vector3(1, 0, 1)
		if off.length() > far: continue
		var out: Vector3 = way if way != Vector3.ZERO else off.normalized()
		c.state = "flying"
		c.by = f.id
		c.hit = [f.id]
		c.vel = out * 6.0 + Vector3.UP * 5.0
		c.spin = rng.randf_range(-2.0, 2.0)
		_dent(c, c.pos - out * CAR.z, out, 0.25)


## A car in the way is not a reason to swing at nothing. It goes, at whoever is behind it.
func _boot_car(f: Dictionary) -> void:
	var c: Dictionary = cars[f.kick_car]
	f.kick_car = -1
	if c.state not in ["parked", "resting"] or f.target < 0: return
	var o: Dictionary = fighters[f.target]
	var way: Vector3 = ((o.pos - c.pos) * Vector3(1, 0, 1)).normalized()
	c.state = "flying"
	c.by = f.id
	c.hit = [f.id]
	c.vel = way * 19.0 + Vector3.UP * 2.5
	c.spin = rng.randf_range(-2.0, 2.0)
	_dent(c, f.pos + Vector3.UP, way, 0.3)
	_note("kicks the car", f, o, {"at": c.pos})


## The air spun up round somebody by a runner who does not stop.
func _whirlwind(f: Dictionary, o: Dictionary) -> void:
	f.power = maxf(0.0, f.power - 30.0)
	_note("whirlwind", f, o, {"at": o.pos})
	_harm(o, 26.0, f)
	_launch(o, Vector3.UP * 10.0 * sqrt(78.0 / o.mass) + ahead(f) * 3.0, f)
	_pulse(f, o.pos, 4.0, 0.0, 3.0, [f.id, o.id])


## Hands brought together so hard that the air in front of them hits like a wall.
func _clap(f: Dictionary) -> void:
	for p: Dictionary in folk:
		var off: Vector3 = (p.pos - f.pos) * Vector3(1, 0, 1)
		if p.state != "hurt" and off.length() < 9.0 and ahead(f).dot(off.normalized()) > 0.75 and _sight(f.pos, p.pos): _knock(p, off.normalized() * 8.0, 18.0)
	_note("clap lands", f, {}, {"at": f.pos + ahead(f) * 1.0 + Vector3.UP * 1.3, "way": ahead(f)})
	for turn: float in [-0.5, 0.0, 0.5]:          # what is close by gives way; further off it only rattles
		for far: float in [2.0, 3.5]:
			var p: Vector3 = f.pos + ahead(f).rotated(Vector3.UP, turn) * far
			if wall(p.x, p.z) > 0.0: smash_wall(p.x, p.z, f, "blow")
	_shake_cars(f, f.pos + ahead(f) * 3.0, 4.5, ahead(f))
	for o: Dictionary in fighters:
		if o.id == f.id or o.state == "held": continue
		var to: Vector3 = (o.pos - f.pos) * Vector3(1, 0, 1)
		if to.length() > 9.0 or ahead(f).dot(to.normalized()) < 0.75: continue
		var share := 1.0 - to.length() / 12.0
		_harm(o, 16.0 * share, f)
		_launch(o, to.normalized() * 12.0 * share + Vector3.UP * 4.0 * share, f)
