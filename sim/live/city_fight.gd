class_name CityFight
extends RefCounted
## One fight in the city, run on the live clock. The people in it become live fighters, and what happens to them
## is written back into the city once every tick of the world, a tick's worth of fighting at a time.
## Whoever watches may run the clock ahead one step at a time; the city takes it over at the same moment either
## way, so watching a fight does not change how it comes out.

const Arms := preload("res://sim/arms.gd")
const TICKS := 150            # of the live clock in one tick of the world, which is five seconds
const TIRED := 40             # world ticks, after which they have had enough
## The powers the live clock can act out, by what they make of a body. Anything else is left to the older rules.
const LIVE := {"strength": "strength", "angry_strength": "strength", "speed": "speed", "flight": "flight", "stretch": "stretch", "spikes": "spikes",
	"fire": "fire", "body_fire": "fire", "heat_eyes": "fire", "strange_fire": "fire", "force_blast": "blast", "lightning": "blast",
	"tough": "tough", "regrow": "tough", "danger": "tough", "metal_skin": "metal"}
const COATS := ["red", "blue", "green", "yellow", "black", "white"]

var w
var brawl
var arena: LiveArena
var group := -1
var ids := PackedInt32Array()          # fighter -> person
var ran := 0                           # ticks of the live clock run so far
var due := 0                           # and how many the city has taken in
var seen := 0                          # events taken in
var quiet := 0                         # ticks of the world since anything landed
var pending := {}                      # victim -> the blow being counted
var full := {}                         # victim -> health they came in with
var watcher: Callable                  # whoever draws it hears of residents who come by


func _init(world, brawl_, first: Dictionary) -> void:
	w = world
	brawl = brawl_
	group = first.get("group", first.id)
	arena = LiveArena.new(hash([w.seed_used, group, w.tick]), w.map)          # no draw on the city's dice
	arena.deferred = true
	for f in records():
		for id in [f.a, f.b]:
			_join(f, id)
	_cars()
	_gather()


## Parked cars near enough for somebody strong to pick up.
func _cars() -> void:
	if not arena.fighters.any(func(f): return f.strength >= 70.0): return
	for c: Dictionary in w.cars:
		if c.spot < 0 or c.driver >= 0 or c.get("kind", "car") != "car": continue
		var s: Dictionary = w.map.spots[c.spot]
		var at := Vector3((s.tile.x + s.tile2.x) + 1.0, LiveArena.CAR.y, (s.tile.y + s.tile2.y) + 1.0)
		if not arena.fighters.any(func(f): return f.pos.distance_to(at) < 30.0): continue
		var yaw := atan2(-float(s.tile2.y - s.tile.y), float(s.tile2.x - s.tile.x))
		arena.cars.append({"id": arena.cars.size(), "car": c.id, "pos": at, "from": at, "yaw": yaw, "roll": 0.0, "vel": Vector3.ZERO, "spin": 0.0, "state": "parked", "by": 0, "hit": [], "dents": 0, "bends": c.get("bends", []).duplicate(true), "moved": false, "was": at})


## What happened to the cars stays.
func settle() -> void:
	for c: Dictionary in arena.cars:
		if c.dents == 0 and c.pos.distance_to(c.was) < 0.5: continue
		var car: Dictionary = w.cars[c.car]
		var turn := Quaternion(Vector3.UP, c.yaw) * Quaternion(Vector3.RIGHT, c.roll)
		car.spot = -1
		car.driver = -1
		car.way = []
		car.rest = [c.pos.x, maxf(c.pos.y, LiveArena.CAR.y), c.pos.z, turn.x, turn.y, turn.z, turn.w]
		car.pos = Vector2i(floori(c.pos.x / 2.0), floori(c.pos.z / 2.0))
		car.bends = c.bends
		car.dents += maxi(c.dents, 1)          # thrown about, even one that came down whole has a mark to show for it
		car.state = "wrecked" if c.dents >= 4 or c.get("blown", false) else "bent"
		if c.get("blown", false): car.color = "black"
		_car_left(car, c)


## A car that was damaged here is on the record, so that its owner can ask for the money and whoever
## comes across it later knows how it got there.
func _car_left(car: Dictionary, c: Dictionary) -> void:
	var f: Dictionary = w.fights[group]
	var me = w.people[ids[clampi(c.by, 0, ids.size() - 1)]]
	var other: int = f.a if me.id != f.a else f.b
	var ev: int = w.event("car_wrecked", [me.id, other], -1, [f.last, f.start], {"car": car.id, "state": car.state, "over": f.over})
	w.events[ev].seen = w.who_sees(car.pos)
	car.ev = ev
	w.court.car_hurt(car, me, ev)


func records() -> Array:
	return w.fights.filter(func(f): return f.on and f.get("group", f.id) == group)


func fighter(person: int) -> Dictionary:
	var i := ids.find(person)
	return {} if i < 0 else arena.fighters[i]


static func metres(tile) -> Vector3: return Vector3(tile.x * 2.0 + 1.0, 0, tile.y * 2.0 + 1.0)


## How strong they are in one of the ways above, 0 for not at all.
func _power(p, way: String) -> float:
	var top := 0.0
	if w.habits.get("powers"):
		for k: Dictionary in KnownPowers.each(w.habits.powers.state.known.get(p.id, {})):
			if LIVE.get(k.id, "") == way: top = maxf(top, float(k.strength))
	return top


func _join(f: Dictionary, id: int) -> void:
	if ids.has(id): return
	var p = w.people[id]
	var sides: Array = w.fights[group].get("sides", [])
	var team := 0
	if not sides.is_empty(): team = 1 if id in sides[1] else 0
	elif not ids.is_empty(): team = 1 if id == f.b else 0
	var tool: String = w.items[f.tool].kind if f.tool >= 0 and w.items[f.tool].holder == id else ""
	if tool == "" and w.habits.get("gear") != null and not w.habits.gear.carried(p, "shock baton").is_empty(): tool = "shock baton"
	var gun := false
	if p.role in ["officer", "detective"]:          # on the belt: a baton, and a gun for whoever could do real harm
		if tool == "": tool = "shock baton"
		var them = w.people[f.b if id == f.a else f.a]
		gun = them.role not in ["officer", "detective"] and (f.tool >= 0 and w.crime.THREAT.has(w.items[f.tool].kind) or not w.powers.state.known.get(them.id, {}).is_empty())
	var fire := _power(p, "fire")
	var blast := _power(p, "blast")
	var strength: float = maxf(brawl.strength(p), _power(p, "strength"))
	var speed: float = maxf(brawl.quick(p) * 100.0, _power(p, "speed"))
	var flight := _power(p, "fly")
	var spikes := _power(p, "spikes")
	var stretch := _power(p, "stretch")
	var vest: bool = w.habits.get("gear") != null and not w.habits.gear.carried(p, "armored vest").is_empty()
	var who := {"person": id, "name": p.name, "team": team, "coat": COATS[id % COATS.size()], "build": p.build, "skill": clampf(brawl.skill(p), 0.15, 0.95),
		"strength": strength, "speed": speed, "fire": fire, "blast": blast, "flight": flight, "spikes": spikes, "stretch": stretch, "tool": tool, "gun": gun,
		"powered": maxf(strength, speed) >= 10.0 or fire + blast + spikes + stretch + flight > 0.0 or _power(p, "metal") + _power(p, "tough") > 0.0,
		"metal": _power(p, "metal") > 0.0, "tough": (0.7 if vest else 1.0) / (1.0 + 0.012 * _power(p, "tough")),
		"ordinary": maxf(strength, maxf(speed, fire + blast + stretch + spikes)) < 20.0}
	var at := metres(p.pos)
	var other := ids.find(f.a if id == f.b else f.b)          # two on one tile start a pace apart
	if other >= 0 and arena.fighters[other].pos.distance_to(at) < 1.0:
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			if arena.wall(at.x + way.x * 1.6, at.z + way.z * 1.6) <= 0.0:
				at += way * 1.6
				break
	var made: Dictionary = arena.add(who, at)
	made.hp = clampf(100.0 - p.injury, 15.0, 100.0)
	ids.append(id)
	full[made.id] = made.hp
	var top := 0.0
	for x: Dictionary in arena.fighters:
		top = maxf(top, maxf(x.strength, maxf(x.speed, maxf(x.fire, maxf(x.blast, maxf(x.stretch, x.spikes))))))
	arena.hardness = lerpf(1.0, 0.34, clampf(top / 100.0, 0.0, 1.0))


## Everybody near, at home or in the street, can be knocked into.
func _gather() -> void:
	if arena.fighters.is_empty(): return
	var have := {}
	for x: Dictionary in arena.folk: have[x.id] = true
	var added := []
	for p in w.people:
		if have.has(p.id) or ids.has(p.id) or p.status != "free" or w.map.level(p.pos) != 0 or p.car >= 0 and w.cars[p.car].driver == p.id: continue
		var at := metres(p.pos)
		if arena.fighters.any(func(f): return f.pos.distance_to(at) < 24.0):
			arena.add_folk(p.id, at)
			added.append(p.id)
	if watcher.is_valid() and not added.is_empty(): watcher.call(added)


## One step of the live clock, unless it has run as far as the city's next tick.
func one() -> bool:
	if ran >= due + TICKS or arena.over >= 0.0 and arena.t > arena.over + 1.0: return false
	arena.tick()
	ran += 1
	return true


## Puts anybody newly in it on the live clock. Whoever watches has already run this tick's share when the city
## gets to it, so they come in from the next one, watched or not.
func enlist() -> void:
	var before := ids.size()
	for f in records():
		for id in [f.a, f.b]: _join(f, id)
	if ids.size() > before: arena.over = -1.0


## The world's tick: finish this tick's share of the fight and write it down.
func advance() -> void:
	while one(): pass
	due += TICKS
	_take_in()
	enlist()
	_place()
	_endings()
	_gather()


func _take_in() -> void:
	quiet += 1
	while seen < arena.events.size():
		var e: Dictionary = arena.events[seen]
		seen += 1
		match e.kind:
			"hit", "struck", "car hits", "haymaker lands", "tackles":
				if e.b < 0: continue
				var how: String = e.get("move", e.get("by_what", "car" if e.kind == "car hits" else e.kind))
				var old: Dictionary = pending.get(e.b, {})
				if not old.is_empty() and (old.by != e.a or old.how != how): _flush(e.b)
				if not pending.has(e.b): pending[e.b] = {"by": e.a, "how": how, "part": e.get("part", "body"), "dmg": 0.0}
			"harm":
				if pending.has(e.a) and pending[e.a].by == e.get("by", -1): pending[e.a].dmg += e.n
				elif e.get("by", -1) >= 0 and e.by != e.a: pending[e.a] = {"by": e.by, "how": "blow", "part": "body", "dmg": float(e.n)}
				else: _hurt(e.a, float(e.n))
			"wall breaks":
				if e.a >= 0: _flush_wall(e)
			"bystander hit":
				_bystander(e)
	for b: int in pending.keys(): _flush(b)


## Somebody who only happened to be there. Told and blamed once, however often they are hit.
func _bystander(e: Dictionary) -> void:
	var p = w.people[e.who]
	if p.status == "dead" or e.a < 0 or ids.has(p.id): return
	var me = w.people[ids[e.a]]
	var f := _record(me.id, me.id)
	if f.is_empty(): return
	var by: String = e.by_what
	var dmg: int = 30 if by == "bullet" else 20 if by in ["body", "car"] else 10
	var fatal: bool = p.injury + dmg >= 95.0 and w.rng.randf() < 0.35 or by == "bullet" and w.rng.randf() < 0.2
	p.injury = minf(90.0, p.injury + dmg)
	if p.id in f.bystanders and not fatal: return
	var d := {"dmg": dmg, "tool": "pistol" if by == "bullet" else "", "over": f.over, "beat": f.beat}
	if by in ["fire", "bolt", "breath", "slab", "spike"]: d.power = by
	var ev: int = w.event("bystander", [p.id, me.id], w.map.place_of(p.pos), [f.start, f.last], d)
	w.events[ev].seen = w.events[f.start].seen.duplicate()
	p.hurt_ev = ev
	f.bystanders.append(p.id)
	f.last = ev
	if fatal: f.last = w.death.die(p, me, ev, f.over, d.tool)
	else: brawl._blame(p, me, ev, 0.35 + 0.6 * p.temper)


## The record of a fight that has both of them in it, or else any that has whoever struck.
func _record(by: int, on: int) -> Dictionary:
	var mine := records()
	for f: Dictionary in mine:
		if by in [f.a, f.b] and on in [f.a, f.b]: return f
	for f: Dictionary in mine:
		if on in [f.a, f.b]: return f
	for f: Dictionary in mine:
		if by in [f.a, f.b]: return f
	return {}


func _hurt(victim: int, dmg: float) -> void:
	var p = w.people[ids[victim]]
	p.injury = minf(90.0, p.injury + dmg * 0.7)


func _flush(victim: int) -> void:
	var hit: Dictionary = pending[victim]
	pending.erase(victim)
	quiet = 0
	var me = w.people[ids[hit.by]]
	var foe = w.people[ids[victim]]
	var f := _record(me.id, foe.id)
	if f.is_empty() or f.dead >= 0 or foe.status == "dead": return
	var dmg := int(hit.dmg)
	var how: String = hit.how
	var tool: String = arena.fighters[hit.by].tool
	var limb := ""
	var move := "strike"
	if how == "bullet": move = "shoot"
	elif how in ["fire", "bolt", "breath", "spike", "slab", "car"]: move = how
	if how in ["kick", "lashkick", "stomp", "tail"]: limb = "kick"
	# A blade or a bar counts when the hand holding it lands. A pistol only counts when it fires.
	if how == "bullet" and tool not in Arms.GUNS: tool = "pistol"          # off an officer's belt
	if tool in Arms.GUNS:
		if how != "bullet": tool = ""
	elif how not in ["jab", "cross", "hook", "launcher", "claw", "haymaker"]: tool = ""
	var part: String = hit.part
	var lasting := dmg >= 8
	var more := {"limb": limb, "how": how, "metres": 0.0, "speed": 0.0}
	var ev: int = brawl._blow(f, me, foe, move, true, part, dmg, not lasting, tool, "", more)
	if tool in Arms.GUNS: f.shot = true
	if how in ["fire", "breath"]:          # what misses nothing catches whatever will burn
		w.fire.ignite(foe.pos, me.id, ev, float(arena.fighters[hit.by].fire))
	var fatal: bool = dmg > 0 and brawl._fatal(foe, dmg, part, "" if tool == "shock baton" else tool)
	foe.injury = minf(90.0, foe.injury + dmg * 0.7)
	foe.hurt_ev = ev if lasting or foe.hurt_ev < 0 else foe.hurt_ev
	f.hurt[foe.id] = f.hurt.get(foe.id, 0.0) + dmg
	if lasting:
		if part != "body":
			foe.marks = foe.marks.filter(func(m): return m.part != part)
			foe.marks.append({"part": part, "ev": ev, "until": w.tick + dmg * brawl.DAY / 6})
		if f.big < 0 or dmg > w.events[f.big].d.get("dmg", 0):
			f.big = ev
	if fatal:
		f.dead = foe.id
		f.last = w.death.die(foe, me, ev, f.over, tool)
		var x: Dictionary = arena.fighters[victim]
		x.hp = 0.0
		if not x.has("downed"):
			x.downed = arena.t
			if x.state != "launched": arena._be(x, "out")


func _flush_wall(e: Dictionary) -> void:
	var by := ids[e.a]
	var f := _record(by, by)
	if f.is_empty(): return
	var tile := Vector2i(e.tile[0], e.tile[1])
	var b = w.walls.smash("wall", e.place, tile)
	var ev: int = w.event("blow", [by, f.b if by == f.a else f.a], e.place, [f.start, f.last],
		{"move": "wall", "hit": true, "part": "body", "dmg": 0, "tool": "", "over": f.over, "small": false, "into": "", "beat": f.beat, "held": -1, "pin": false,
		"from": brawl.a_at(by), "to": brawl.a_at(by)})
	w.events[ev].seen = w.events[f.start].seen.duplicate()
	f.last = ev
	w.walls.told(b, [by, f.b if by == f.a else f.a], ev, f.beat)


## People are where the fight has carried them.
func _place() -> void:
	var taken := {}
	for x: Dictionary in arena.fighters:
		var p = w.people[ids[x.id]]
		var tile := Vector2i(floori(x.pos.x / 2.0), floori(x.pos.z / 2.0))
		if p.status != "dead" and w.map.walkable(tile):
			if taken.has(tile):          # two people do not stand inside one another: the second takes the next spot over
				for side in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
					var next: Vector2i = tile + side
					if w.map.walkable(next) and not taken.has(next) and w.map.place_of(next) == w.map.place_of(tile):
						tile = next
						break
			taken[tile] = true
			p.pos = tile
	for c: Dictionary in arena.folk:
		var p = w.people[c.id]
		var tile := Vector2i(floori(c.pos.x / 2.0), floori(c.pos.z / 2.0))
		if p.status == "free" and c.state == "run" and w.map.walkable(tile):
			p.pos = tile
			p.path = []


func _endings() -> void:
	for f: Dictionary in records():
		if not f.on: continue          # ended along with another one just now
		f.beat += brawl.BEATS
		var a := fighter(f.a)
		var b := fighter(f.b)
		if a.is_empty() or b.is_empty(): continue
		if f.dead >= 0:
			brawl._end(f, brawl._other(f, f.dead), "dead")
		elif a.state == "out" or a.hp <= 0.0:
			brawl._end(f, f.b if b.state != "out" else -1, "down")
		elif b.state == "out" or b.hp <= 0.0:
			brawl._end(f, f.a, "down")
		elif _given_up(a, f.a) or _given_up(b, f.b):
			brawl._end(f, f.b if _given_up(a, f.a) else f.a, "worn_out")
		elif quiet >= 8:          # they cannot get at each other
			brawl._end(f, -1, "broken_off")
		elif f.beat >= TIRED * brawl.BEATS:
			brawl._end(f, f.a if a.hp >= b.hp else f.b, "worn_out")


## The less nerve, the sooner somebody has had enough.
func _given_up(x: Dictionary, person: int) -> bool:
	return x.ordinary and x.hp < full[x.id] * (0.55 - 0.45 * w.people[person].nerve) and x.hp < 50.0
