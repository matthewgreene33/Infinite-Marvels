extends RefCounted
## Everyone else in the street when a fight breaks out: people on foot, drivers, and the officer who is called.
## People only react to what they can really see, and each one decides from their own nerve and how bad it looks.

const MIN := 12
const BUSY := ["fight", "down", "call", "chase", "escort", "respond", "take_in", "rob", "flee", "step_in", "run_off", "take_cover", "watch", "to_fight", "prowl"]
const LOOK := 16              # tiles a driver watches ahead
const TILE_SPEED := 0.4       # m/s for each tile a tick
const BRAKES := 7.0           # m/s2

var w
var _at := -1                # nothing here is saved: it is looked up again on every tick with a car on the road
var _out := []
var _cars := []


func _init(world) -> void:
	w = world


func step() -> void:
	for f in w.fights:
		if f.on:
			_how_bad(f)
			_look_round(f)


# ---- people on foot

## Fists are one thing. A gun, a power or a wall coming down is another.
func _how_bad(f: Dictionary) -> void:
	if not f.has("crowd"):
		f.crowd = {}
		f.scare = 0.0
		f.calls = 0
		f.scary = f.start
		f.read = f.start + 1
	for i in range(f.read, w.events.size()):
		var e: Dictionary = w.events[i]
		if e.causes.is_empty() or e.causes[0] != f.start: continue
		var more := 0.0
		if e.kind == "blow":
			if e.d.move == "power" or e.d.move == "clash" and not e.d.small: more = 0.4 if f.scare < 0.4 else 0.05
			elif e.d.move == "shoot": more = 0.5
			if e.d.has("through"): more += 0.15
		elif e.kind == "bystander": more = 0.25
		if more > 0.0:
			f.scare = minf(1.0, f.scare + more)
			f.scary = e.id
	f.read = w.events.size()


func _look_round(f: Dictionary) -> void:
	var a = w.people[f.a]
	var b = w.people[f.b]
	var here: int = w.map.place_of(b.pos)
	for p in w.people:
		if p.id == f.a or p.id == f.b or p.status != "free": continue
		var near: float = pow(minf(w.map.apart(p.pos, a.pos), w.map.apart(p.pos, b.pos)), 2)
		var heard: bool = f.scare >= 0.3 and p.id in w.events[f.scary].seen
		if not heard and (near > 400 or f.scare < 0.3 and near > 100): continue
		var before: Array = f.crowd.get(p.id, [])
		var again: bool = not before.is_empty() and before[0] == "heard"
		if not before.is_empty() and not again and (before[0] != "watch" or f.scare < before[1] + 0.3): continue
		var k: String = p.act.get("k", "")
		if k in BUSY and not (k == "watch" and not before.is_empty()) or p.act.has("car") or w.asleep(p) or w.mask.out(p): continue
		if p.plan >= 0 and w.plans[p.plan].step in ["gather", "act", "flee"]: continue
		var there: int = w.map.place_of(p.pos)
		if f.over == "robbery" and there == here and here >= 0: continue
		var sees: bool = near <= 400 and (w.can_see(p, a.pos) or w.can_see(p, b.pos))
		if not sees and (again or not heard): continue
		if p.id not in w.events[f.start].seen: w.events[f.start].seen.append(p.id)
		if p.role in ["officer", "detective"]:
			f.crowd[p.id] = ["law", f.scare]
			if f.over not in ["arrest", "robbery", "stop"] and (p.visitor or w.life.shift_at(p, w.tick)): _go_to(p, f, f.start)
			continue
		_choose(f, p, sqrt(near), there, sees)


## What somebody only hears frightens them less, and most carry on with what they were doing.
func _choose(f: Dictionary, p, far: float, there: int, sees: bool) -> void:
	var fear: float = (0.9 if sees else 0.6) * f.scare + 0.35 * maxf(1.0 - far / 20.0, 0.0) + p.injury / 80.0 - 0.75 * p.nerve + w.rng.randf_range(-0.1, 0.1)
	var how := "run" if fear > 0.45 else "hide" if fear > 0.2 else "watch"
	if there >= 0 and how == "run" and f.scare >= 0.3 and there != w.map.place_of(w.people[f.b].pos): how = "hide"
	var calls: bool = f.calls < 2 and f.scare >= 0.3 and w.rng.randf() < (0.2 + 0.4 * p.honesty) * (1.0 if sees else 0.5)
	if not sees and how == "watch" and not calls:
		f.crowd[p.id] = ["heard", f.scare]
		return
	var at: Vector2i = p.pos
	match how:
		"run": at = _away(f, p)
		"hide": at = _cover(f, p, there)
		"watch":
			if sees and far < 6.0 + 6.0 * f.scare: at = _step_back(f, p, 6 + int(6.0 * f.scare))
	if at.x < 0:
		how = "watch"
		at = p.pos
	f.crowd[p.id] = [how, f.scare]
	if calls: f.calls += 1
	w.event("react", [p.id, f.a, f.b], there, [f.scary, f.start], {"how": how, "at": [at.x, at.y], "from": [p.pos.x, p.pos.y], "call": calls, "saw": sees})
	w.stop(p)
	p.act = {"k": {"run": "run_off", "hide": "take_cover", "watch": "watch"}[how], "speed": 5 if how != "watch" and p.age < 60 else 3, "dur": MIN if calls else 1, "fight": f.id, "call": calls}
	p.path = w.map.path(p.pos, at) if at != p.pos else []
	p.act.deadline = w.NEVER
	p.next = w.tick + 1


## The nearest door that is well away from it, and that they reach without passing it.
func _away(f: Dictionary, p) -> Vector2i:
	var foe: Vector2i = w.people[f.b].pos
	var best := Vector2i(-1, -1)
	for l in w.places:
		var mine: int = w.things._far(p.pos, l.front)
		if mine <= 3: continue            # already standing at that door
		if w.things._far(foe, l.front) >= 24 and mine < w.things._far(foe, l.front) and (best.x < 0 or mine < w.things._far(p.pos, best)):
			best = l.front
	return best


## Indoors, the back room. Outdoors, any open door close by.
func _cover(f: Dictionary, p, there: int) -> Vector2i:
	if there >= 0: return w.places[there].safe
	var fight: int = w.map.place_of(w.people[f.b].pos)
	var best := Vector2i(-1, -1)
	for l in w.places:
		if l.id != fight and (l.id == p.home or l.kind != "home" and w.is_open(l.id)) and w.things._far(p.pos, l.front) <= 14:
			if best.x < 0 or w.things._far(p.pos, l.front) < w.things._far(p.pos, best): best = l.counter
	return best if best.x >= 0 else _away(f, p)


func _step_back(f: Dictionary, p, want: int) -> Vector2i:
	var foe: Vector2i = w.people[f.b].pos
	var way := Vector2(p.pos - foe)
	if way == Vector2.ZERO: way = Vector2.RIGHT
	for i in range(want, 1, -1):
		var c := Vector2i((Vector2(foe) + way.normalized() * i).round())
		if w.map.inside(c) and w.map.walkable(c) and w.map.between(p.pos, c).x == 0: return c
	return p.pos


func finish(p, a: Dictionary) -> bool:
	if a.k not in ["run_off", "take_cover", "watch", "to_fight"]: return false
	var f: Dictionary = w.fights[a.fight]
	if a.k == "to_fight":
		_law_arrives(p, f, a)
		return true
	if a.get("call", false):
		_call(p, f)
		a.call = false
	if f.on and a.k != "run_off" or a.k == "take_cover" and not a.has("out"):
		if not f.on: a.out = true         # wait a little before coming out
		p.act = a
		p.act.dur = 1
		p.next = w.tick + (2 if f.on else w.rng.randi_range(1, 4) * MIN)
	return true


# ---- the law

func _call(p, f: Dictionary) -> void:
	var best = null
	for o in w.police.on_duty():
		if o.act.get("k", "") not in BUSY and (best == null or w.things._far(o.pos, p.pos) < w.things._far(best.pos, p.pos)): best = o
	var ev: int = w.event("fight_call", [p.id], w.map.place_of(p.pos), [f.scary, f.start], {"sent": best != null})
	if best != null: _go_to(best, f, ev)


func _go_to(o, f: Dictionary, why: int) -> void:
	w.go(o, "to_fight", w.people[f.b].pos, 1, {"fight": f.id, "ev": why, "tries": o.act.get("tries", 0) + 1}, 5)


func _law_arrives(o, f: Dictionary, a: Dictionary) -> void:
	var b = w.people[f.b]
	if f.on and not w.can_see(o, b.pos) and a.tries < 6:
		o.act = a
		_go_to(o, f, a.ev)
		return
	var how := "over"
	if f.on: how = "keeps_back" if f.scare >= 0.6 and not o.visitor or f.help >= 0 else "steps_in"
	w.event("fight_law", [o.id], w.map.place_of(o.pos), [a.ev, f.start], {"how": how})
	if how == "steps_in": w.brawl._comes(f, o)
	elif how == "keeps_back":
		o.act = {"k": "watch", "dur": 1, "speed": 3, "fight": f.id, "deadline": w.NEVER}
		o.next = w.tick + 2
	else: w.death.look(o)


# ---- drivers

## How many tiles this car may go this tick. Brakes for people in the lane and for fights beside it.
## Someone who lands in front of it too late to stop for is hit.
func road_ahead(p, c: Dictionary, left: int) -> int:
	var free: int = left
	var lane := {}
	for i in mini(LOOK, left): lane[p.path[i]] = i
	var who = null
	if _at != w.tick:              # everybody who is out of doors, looked up once a tick for all the drivers together
		_at = w.tick
		_out = w.people.filter(func(q): return q.status not in ["held", "jailed", "away"] and w.map.place_of(q.pos) < 0)
		_cars = w.cars.filter(func(q): return q.state != "away")
	for q in _out:
		var i: int = lane.get(q.pos, -1)       # first the cheap question, since hardly anybody is in the way
		if i < 0: continue
		if q.id == p.id or q.id in c.around or q.status in ["held", "jailed", "away"] or q.status == "dead" and q.buried >= 0 or q.act.has("car") and w.cars[q.car].driver == q.id: continue
		if i < free:
			free = i
			who = q
	var wreck := -1
	var fight := {}
	for f in w.fights:
		if not f.on: continue
		for id in [f.a, f.b]:
			var at: Vector2i = w.people[id].pos
			if w.map.place_of(at) >= 0 or not w.can_see(p, at): continue
			for t in lane:
				if lane[t] < free + 4 and w.things._far(t, at) <= 3:
					fight = f
					free = mini(free, maxi(0, lane[t] - 1))
	for q in _cars:           # and for a car that has stopped in front
		if q.id != c.id and q.stopped and q.heading == c.heading and lane.has(q.pos): free = mini(free, lane[q.pos])
		if q.has("rest") and -1 - q.id not in c.around:       # one lying in the road
			for t in w.thrown.tiles(q):
				if lane.has(t) and maxi(0, lane[t] - 1) < free:
					free = maxi(0, lane[t] - 1)
					wreck = q.id
	if who == null and fight.is_empty() and free >= mini(left, LOOK):
		c.stopped = false
		c.waited = 0
		return left
	if who != null and who.status == "free" and lane[who.pos] == 0 or who != null and _too_late(c, lane[who.pos]):
		if c.speed > 0 and who.status == "free" and who.act.get("k", "") in ["fight", "down", "run_off", "take_cover", "step_in"]:
			if w.habits.deep.swerves(p, who):
				c.around.append(who.id)
				return free
			_hit(p, c, who, lane[who.pos])
			c.stopped = true
			return 0
	if free > 3: return free
	c.stopped = true
	c.waited += 1
	p.act.deadline += 1
	var lying: bool = who != null and (who.status == "dead" or who.act.get("k", "") == "down")
	var again: bool = lying and who.status == "dead" and fight.is_empty() and p.id in who.passed
	if lying and who.status == "dead" and not again: who.passed.append(p.id)
	if c.waited == 1 and not again and (lying or not fight.is_empty()):
		var turn: bool = not fight.is_empty() and not c.turned and 0.9 * fight.get("scare", 0.0) + 0.3 - 0.7 * p.nerve > 0.2 and _turn_back(p, c)
		w.event("brake", [p.id, who.id if lying else fight.a], -1, [w.people[who.id].died_ev if lying and who.status == "dead" else fight.start if not fight.is_empty() else who.hurt_ev],
			{"car": c.id, "at": [p.pos.x, p.pos.y], "how": "turn back" if turn else "wait", "lying": lying and fight.is_empty()})
		if lying and who.status == "dead" and not who.found: w.death.look(p)
		if turn: return 0
	if wreck < 0 and who != null and who.act.get("k", "") == "mend_car": wreck = who.act.of        # and the one at work on it
	if wreck >= 0 and (who == null or who.act.get("k", "") == "mend_car") and fight.is_empty():       # back the other way, or slowly past it
		if c.waited >= 3 and not c.turned and _turn_back(p, c): return 0
		if c.waited >= MIN:
			c.around.append(-1 - wreck)
			if who != null: c.around.append(who.id)
	if lying and c.waited >= 2 * MIN and fight.is_empty(): c.around.append(who.id)       # there is room to drive round
	elif c.waited >= 10 * MIN and not c.turned: _turn_back(p, c)
	elif c.waited >= 15 * MIN and who != null: c.around.append(who.id)
	return maxi(0, free)


func _too_late(c: Dictionary, tiles: int) -> bool:
	return _left_over(c, tiles) > 0.5


## The speed a car still has when it gets there, after a second to react and then the brakes.
func _left_over(c: Dictionary, tiles: int) -> float:
	var v: float = c.speed * TILE_SPEED
	return sqrt(maxf(0.0, v * v - 2.0 * BRAKES * maxf(0.0, tiles * w.TILE_METRES - v)))


func _turn_back(p, c: Dictionary) -> bool:
	var over: Vector2i = w.map.other_lane(p.pos, c.heading)
	if over.x < 0 or not w.map.walkable(over): return false
	var back: int = (c.heading + 2) % 4
	var lane: Array = w.map.drive_from(over, back, c.to) if c.to >= 0 else w.map.drive_out(over, back)
	if lane.is_empty(): return false
	var rest: Array = p.path.slice(p.path.size() - p.act.lane[1])
	p.act.lane[0] = lane.size() + rest.size()
	p.path = lane + rest
	p.act.deadline = w.tick + p.path.size() + 5 * MIN
	c.turned = true
	c.stopped = false
	return true


## A car weighs so much more than a person that they leave at nearly its own speed.
func _hit(p, c: Dictionary, q, tiles: int) -> void:
	var v := _left_over(c, tiles)
	var tough: float = w.habits.known.tough(q.id)
	var dmg := int(v * v * w.rng.randf_range(0.8, 1.2) / tough)
	var f := {}
	for x in w.fights:
		if x.on and q.id in [x.a, x.b]: f = x
	var at: Vector2i = q.pos
	var way: Vector2i = w.map.AHEAD[c.heading]
	for i in int(w.brawl.Push.metres_for(v * 0.9) / w.TILE_METRES):
		if not w.map.inside(q.pos + way) or not w.map.walkable(q.pos + way) or w.map.place_of(q.pos + way) >= 0: break
		q.pos += way
	if tough > 1.5 or v > 3.5: c.dents += 1
	var why: Array = [f.last, f.start] if not f.is_empty() else [w.fights[q.act.fight].start] if q.act.has("fight") else [q.hurt_ev]
	var ev: int = w.event("car_hit", [p.id, q.id], -1, why, {"car": c.id, "at": [at.x, at.y], "to": [q.pos.x, q.pos.y], "harm": dmg, "speed": snappedf(v, 0.1)})
	w.events[ev].seen = w.who_sees(at)
	q.injury = minf(90.0, q.injury + dmg)
	if dmg > 0: q.hurt_ev = ev
	if q.injury >= 90.0:
		if not f.is_empty(): f.dead = q.id
		w.death.die(q, p, ev, "accident", "")
	elif dmg > 0: w.brawl._blame(q, p, ev, 0.2 + 0.4 * q.temper)
	if not f.is_empty():
		f.last = ev
		f.hurt[q.id] += dmg
		f.heart[q.id] -= dmg / 60.0
		if f.floor < 0 and f.held < 0 and dmg > 0: w.brawl._floored(f, q, ev, 3)
	elif q.status == "free":
		q.path = []
		if dmg >= 14:
			q.act = {"k": "down", "dur": 1}
			q.next = w.tick + w.rng.randi_range(5, 15) * MIN
		else: w.stop(q)
