extends RefCounted
## Everyone else in the street when a fight breaks out: people on foot, drivers, and the officer who is called.
## People only react to what they can really see, and each one decides from their own nerve and how bad it looks.

const MIN := 12
const BUSY := ["fight", "down", "call", "chase", "escort", "respond", "take_in", "rob", "flee", "step_in", "run_off", "take_cover", "duck", "watch", "film", "go_to_hurt", "pull_away", "see_to", "to_fight", "prowl", "flee_fire", "to_fire", "fight_fire"]
const ACT := {"run": "run_off", "hide": "take_cover", "duck": "duck", "watch": "watch", "film": "film", "help": "go_to_hurt"}
const CROWD := ["run_off", "take_cover", "duck", "watch", "film", "go_to_hurt", "pull_away", "see_to", "to_fight"]
const LOOKING := ["watch", "film", "duck"]         # these can still change their mind
const TURNS := 4             # times one person changes their mind in one fight
const SEES := 20             # tiles
const SCREAM := 22           # how far a scream carries on open ground
const HOUR := 720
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
		if f.on or w.tick <= w.events[f.last].t + 2:          # one blow can be the whole fight, and people still saw it
			_how_bad(f)
			_look_round(f)
		if f.has("crowd") and w.tick < w.events[f.last].t + HOUR: _pulled(f)


# ---- people on foot

## Fists are one thing. A gun, a power or a wall coming down is another.
func _how_bad(f: Dictionary) -> void:
	if not f.has("crowd"):
		f.crowd = {}
		f.scare = 0.0
		f.calls = 0
		f.scary = f.start
		f.read = f.start + 1
		f.screams = {}
	for i in range(f.read, w.events.size()):
		var e: Dictionary = w.events[i]
		if e.causes.is_empty() or e.causes[0] != f.start: continue
		var more := 0.0
		if e.kind == "blow":
			if e.d.move == "power" or e.d.move == "clash" and not e.d.small: more = 0.4 if f.scare < 0.4 else 0.05
			elif e.d.move == "shoot": more = 0.5
			if e.d.has("through"): more += 0.15
			if float(e.d.get("metres", 0.0)) >= 3.0: more += 0.25 if f.scare < 0.4 else 0.05        # nobody is thrown that far by hand
		elif e.kind == "bystander":
			more = 0.25
			_struck(f, w.people[e.who[0]], e)
		if more > 0.0:
			f.scare = minf(1.0, f.scare + more)
			f.scary = e.id
	f.read = w.events.size()


## Nobody carries on with their shopping after that. A bad one puts them on the ground.
func _struck(f: Dictionary, p, e: Dictionary) -> void:
	var k: String = p.act.get("k", "")
	if p.status != "free" or p.plan >= 0 or p.role in ["officer", "detective"] or k in BUSY and k not in LOOKING + ["run_off", "take_cover", "go_to_hurt", "see_to"]: return
	w.stop(p)
	if e.d.get("dmg", 0) >= 14:
		p.act = {"k": "down", "dur": 1}
		p.next = w.tick + w.rng.randi_range(8, 20) * MIN
	elif f.crowd.has(p.id): f.crowd[p.id][2] = -2 * MIN         # and they think again at once


## Whoever is in reach of it decides once, and again whenever it gets worse, comes closer or finds them a second time.
func _look_round(f: Dictionary) -> void:
	var here: int = w.map.place_of(w.people[f.b].pos)
	for p in w.people:
		if p.id == f.a or p.id == f.b or p.status != "free": continue
		var foe: Vector2i = _nearer(f, p)
		var near: float = w.map.apart(p.pos, foe)
		var heard: bool = f.scare >= 0.3 and p.id in w.events[f.scary].seen or f.screams.has(p.id)
		if not heard and (near > SEES or f.scare < 0.3 and near > 10): continue
		var k: String = p.act.get("k", "")
		var before: Array = f.crowd.get(p.id, [])
		if not before.is_empty() and before[0] != "heard":
			if k in LOOKING and p.act.fight == f.id:       # already at it: only a shock makes them think again
				if before[3] >= TURNS or f.scare < before[1] + 0.3 and (near > 4 or before[2] == w.tick): continue
				if near <= 4 and f.scare < 0.3 and before[1] == f.scare: continue
			elif k in CROWD or before[3] >= TURNS or w.tick < before[2] + 2 * MIN: continue
		if k in BUSY and k not in LOOKING or p.act.has("car") or w.asleep(p) or w.mask.out(p): continue
		if p.plan >= 0 and w.plans[p.plan].step in ["gather", "act", "flee"]: continue
		var there: int = w.map.place_of(p.pos)
		if f.over == "robbery" and there == here and here >= 0: continue
		var sees: bool = near <= SEES and _sees(f, p)
		if not sees and (not heard or not before.is_empty()): continue
		if p.id not in w.events[f.start].seen: w.events[f.start].seen.append(p.id)
		if p.role in ["officer", "detective"]:
			if not before.is_empty(): continue
			f.crowd[p.id] = ["law", f.scare, w.tick, TURNS]
			if f.over not in ["arrest", "robbery", "stop"] and (p.visitor or w.life.shift_at(p, w.tick)): _go_to(p, f, f.start)
			continue
		_choose(f, p, near, there, sees)


func _nearer(f: Dictionary, p) -> Vector2i:
	var a: Vector2i = w.people[f.a].pos
	var b: Vector2i = w.people[f.b].pos
	return a if w.map.apart(p.pos, a) < w.map.apart(p.pos, b) else b


func _sees(f: Dictionary, p) -> bool:
	return w.can_see(p, w.people[f.a].pos) or w.can_see(p, w.people[f.b].pos)


## What somebody only hears frightens them less, and most carry on with what they were doing.
## Fear sends people running, down behind a car or indoors. Those who keep their heads go to somebody who is hurt,
## step in for somebody they care about, hold up a phone, or look on from where it seems safe.
func _choose(f: Dictionary, p, far: float, there: int, sees: bool) -> void:
	var fear: float = (0.9 if sees else 0.6) * f.scare + 0.35 * maxf(1.0 - far / 20.0, 0.0) + p.injury / 80.0 - 0.75 * p.nerve + w.rng.randf_range(-0.1, 0.1)
	if f.screams.has(p.id): fear += 0.1
	var turns: int = f.crowd[p.id][3] if f.crowd.has(p.id) else 0
	var calls: bool = turns == 0 and f.calls < 2 and f.scare >= 0.3 and w.rng.randf() < (0.2 + 0.4 * p.honesty) * (1.0 if sees else 0.5)
	var other := -1
	var how := "run" if fear > 0.45 else "hide" if fear > 0.2 else "watch"
	if sees and fear < 0.6 and f.scare < 0.9 and _steps_in(f, p, far): how = "step_in"
	elif sees and fear < 0.5:
		other = _hurt_near(f, p)
		if other >= 0: how = "help"
	if how == "watch" and sees and p.age < 65 and w.rng.randf() < 0.15 + 0.35 * p.sharp + 0.3 * p.greed - 0.004 * p.age: how = "film"
	if there >= 0 and how == "run" and f.scare >= 0.3 and there != w.map.place_of(w.people[f.b].pos): how = "hide"
	if not sees and how == "watch" and not calls:
		f.crowd[p.id] = ["heard", f.scare, w.tick, turns]
		return
	var at: Vector2i = p.pos
	if how in ["run", "hide"] and there < 0:         # the nearest thing to get behind, if it is right there
		var low := _behind_a_car(f, p) if turns < 2 and f.scare >= 0.3 and far > 4 else Vector2i(-1, -1)
		if low.x >= 0 and (how == "hide" or w.map.apart(p.pos, low) <= 2):
			how = "duck"
			at = low
	match how:
		"run": at = _away(f, p)
		"hide": at = _cover(f, p, there)
		"watch", "film":
			if sees and far < _safe(f): at = _step_back(f, p, int(_safe(f)))
		"help": at = w.people[other].pos
	if at.x < 0:                 # nowhere to go: down, with their arms over their head
		how = "duck"
		at = p.pos
	var loud: bool = how in ["run", "duck", "hide"] and sees and turns == 0 and f.scare >= 0.3 and fear > 0.4 and w.rng.randf() < 1.0 - p.nerve
	if calls: f.calls += 1
	f.crowd[p.id] = [how, f.scare, w.tick, turns + 1]
	var who := [p.id, f.a, f.b]
	if other >= 0: who.append(other)
	var ev: int = w.event("react", who, there, [f.screams[p.id] if f.screams.has(p.id) and p.id not in w.events[f.scary].seen else f.scary, f.start], {"how": how, "at": [at.x, at.y], "from": [p.pos.x, p.pos.y], "call": calls, "saw": sees, "loud": loud, "again": turns > 0})
	if loud:
		for id in w.who_hears(p.pos, SCREAM):
			if id not in w.events[ev].seen: w.events[ev].seen.append(id)
			if id != p.id and not f.screams.has(id): f.screams[id] = ev
	if how == "step_in":
		w.brawl._comes(f, p)
		return
	w.stop(p)
	p.act = {"k": ACT[how], "speed": _hurry(p) if how not in ["watch", "film"] else 3, "dur": MIN if calls else 1, "fight": f.id, "call": calls, "since": w.tick}
	if other >= 0: p.act.of = other
	p.path = w.map.path(p.pos, at) if at != p.pos else []
	p.act.deadline = w.NEVER
	p.next = w.tick + 1


## Tiles a tick at a run: 10 is 4 m/s.
func _hurry(p) -> int:
	return 4 if p.injury >= 30.0 or w.brawl.has_mark(p, "leg") else 6 if p.age >= 60 else 10


func _safe(f: Dictionary) -> float:
	return 6.0 + 6.0 * f.scare


## A friend, or a job that makes it their business. Only one can be on the way, and only for a fight that somebody can stop.
func _steps_in(f: Dictionary, p, far: float) -> bool:
	if f.help >= 0 or f.over not in ["debt", "grudge", "visit"] or p.plan >= 0: return false
	var warm: float = maxf(p.rel.get(f.a, 0.0), p.rel.get(f.b, 0.0))
	var strong: float = 0.3 if w.powers.state.known.has(p.id) or w.brawl.strength(p) > 20.0 else 0.0
	return 0.5 * p.nerve + 0.007 * warm + (0.4 if p.role in ["bartender", "bar owner", "bank guard"] else 0.0) + strong - 0.5 * f.scare - 0.02 * far - p.injury / 60.0 > 0.55


## Somebody lying hurt that nobody is with. Nobody goes to a robber or a mask, and a friend is worth more risk than a stranger.
func _hurt_near(f: Dictionary, p) -> int:
	var best := -1
	var most := 0.45
	for id in f.bystanders + [f.a, f.b]:
		var q = w.people[id]
		if id == p.id or q.status != "free" or q.act.get("k", "") != "down" or q.act.has("held") or q.hidden or q.plan >= 0 or f.over in ["arrest", "stop"] and id in [f.a, f.b]: continue
		if not w.fires.is_empty() and w.fire.on_fire(w.map.place_of(q.pos)): continue      # that is for the fire crew
		var far: float = w.map.apart(p.pos, q.pos)
		if far > SEES or not w.can_see(p, q.pos) or w.people.any(func(o): return o.act.get("of", -1) == id and o.act.get("k", "") in ["go_to_hurt", "pull_away", "see_to"]): continue
		var will: float = 0.6 * p.honesty + 0.3 * p.nerve + 0.01 * p.rel.get(id, 0.0) + (0.5 if p.role == "doctor" else 0.0) - 0.015 * far - (0.3 * f.scare if f.on else 0.0)
		if will > most:
			most = will
			best = id
	return best


## The far side of a parked car, close by, with the car between them and the fight.
func _behind_a_car(f: Dictionary, p) -> Vector2i:
	var foe := _nearer(f, p)
	var best := Vector2i(-1, -1)
	for c in w.cars:
		if c.spot < 0 or c.driver >= 0 or c.state in ["away", "scrapped"]: continue
		var s: Dictionary = w.map.spots[c.spot]
		if w.map.apart(p.pos, s.tile) > 6: continue
		for side in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			for t in [s.tile, s.tile2]:
				var c2: Vector2i = t + side
				if c2 in [s.tile, s.tile2] or not w.map.inside(c2) or not w.map.walkable(c2) or w.map.place_of(c2) >= 0: continue
				if Vector2(c2 - t).dot(Vector2(t - foe)) <= 0.0: continue
				if best.x < 0 or w.map.apart(p.pos, c2) < w.map.apart(p.pos, best): best = c2
	return best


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
	var foe := _nearer(f, p)
	var way := Vector2(p.pos - foe)
	if way == Vector2.ZERO: way = Vector2.RIGHT
	for i in range(want, 1, -1):
		var c := Vector2i((Vector2(foe) + way.normalized() * i).round())
		if w.map.inside(c) and w.map.walkable(c) and w.map.between(p.pos, c).x == 0: return c
	return p.pos


## Nobody stands like a post at a fight: they give ground when it comes, go after it when it moves off, and shift about for a better look.
func _shift(f: Dictionary, p) -> void:
	var foe := _nearer(f, p)
	var far: float = w.map.apart(p.pos, foe)
	var to: Vector2i = p.pos
	if far < _safe(f) - 1.0: to = _step_back(f, p, int(_safe(f)))
	elif w.map.place_of(p.pos) >= 0: return                      # from the doorway or the window
	elif not _sees(f, p) or far > _safe(f) + 5.0:
		if p.nerve < 0.35 or far > 40.0 or w.map.place_of(foe) >= 0: return
		var way: Array = w.map.path(p.pos, foe)
		if way.size() > _safe(f): to = way[mini(way.size() - int(_safe(f)), 8) - 1]
	elif w.rng.randf() < 0.35:
		var side := Vector2(p.pos - foe).rotated(w.rng.randf_range(-0.5, 0.5))
		var c := Vector2i((Vector2(foe) + side).round())
		if w.map.inside(c) and w.map.walkable(c) and w.map.place_of(c) < 0 and w.map.between(p.pos, c).x == 0: to = c
	if to == p.pos: return
	p.path = w.map.path(p.pos, to)
	p.act.speed = _hurry(p) if far < _safe(f) - 1.0 else 3


func finish(p, a: Dictionary) -> bool:
	if a.k not in CROWD: return false
	var f: Dictionary = w.fights[a.fight]
	match a.k:
		"to_fight":
			_law_arrives(p, f, a)
			return true
		"go_to_hurt", "pull_away", "see_to":
			_with_hurt(p, f, a)
			return true
	if a.get("call", false):
		_call(p, f)
		a.call = false
	if a.k == "run_off": return true
	if a.k == "film": _films(p, f, a)
	if f.on:
		p.act = a
		p.act.dur = 1
		p.next = w.tick + 2
		if a.k in ["watch", "film"]:
			_shift(f, p)
			if not p.path.is_empty(): p.next = w.tick + 1
			elif not _sees(f, p):                                        # it has gone: back to their own day
				a.lost = a.get("lost", 0) + 1
				if a.lost > 6: p.act = {}
			else: a.lost = 0
		return true
	var hurt := _hurt_near(f, p) if (a.k != "take_cover" or a.has("out")) and w.tick < w.events[f.start].t + HOUR else -1
	if hurt >= 0:
		w.event("react", [p.id, f.a, f.b, hurt], w.map.place_of(p.pos), [f.last, f.start], {"how": "help", "at": [w.people[hurt].pos.x, w.people[hurt].pos.y], "from": [p.pos.x, p.pos.y], "call": false, "saw": true, "loud": false, "again": true})
		w.go(p, "go_to_hurt", w.people[hurt].pos, 1, {"fight": f.id, "of": hurt}, _hurry(p))
	elif not a.has("out"):         # a little while before they come out, or stop talking about it
		a.out = true
		p.act = a
		p.act.dur = 1
		p.next = w.tick + w.rng.randi_range(1, 4) * MIN
	return true


## Holding a phone up counts for as long as they really have it in view.
func _films(p, f: Dictionary, a: Dictionary) -> void:
	if f.on:
		if _sees(f, p): a.shot = a.get("shot", 0) + 1
		return
	if a.get("shot", 0) < 1 or a.has("out"): return           # put the phone up too late
	var ev: int = w.event("filmed", [p.id, f.a, f.b], w.map.place_of(p.pos), [f.start, f.last], {"secs": a.shot * 10})
	p.films.append({"fight": f.start, "ev": ev, "sold": false})


## Out of the way first, if it is still going on. Then somebody stays with them until they can stand.
func _with_hurt(p, f: Dictionary, a: Dictionary) -> void:
	var q = w.people[a.of]
	if a.k == "pull_away": q.path = []
	if q.status != "free" or q.act.get("k", "") != "down" or w.map.apart(p.pos, q.pos) > 2: return
	if a.k == "go_to_hurt" and f.on and w.map.apart(q.pos, _nearer(f, q)) < 14 and w.map.place_of(q.pos) < 0:
		var to := _step_back(f, q, 14)
		if to != q.pos:
			w.event("pulls_away", [p.id, q.id], -1, [q.hurt_ev, f.start], {"at": [to.x, to.y], "from": [q.pos.x, q.pos.y]})
			w.go(p, "pull_away", to, 1, {"fight": f.id, "of": q.id}, 3)
			return
	if a.k != "see_to":
		w.go(p, "see_to", p.pos, w.rng.randi_range(3, 7) * MIN, {"fight": f.id, "of": q.id})
		return
	w.event("helped_up", [p.id, q.id], w.map.place_of(q.pos), [q.hurt_ev, f.start], {})
	for x in [[p, q, 6.0], [q, p, 18.0]]: x[0].rel[x[1].id] = clampf(x[0].rel.get(x[1].id, 0.0) + x[2], -100, 100)
	w.stop(q)


## Whoever is being pulled along goes where the one pulling goes.
func _pulled(f: Dictionary) -> void:
	for p in w.people:
		if p.act.get("k", "") == "pull_away" and p.act.fight == f.id:
			var q = w.people[p.act.of]
			if q.status == "free" and q.act.get("k", "") == "down":
				q.pos = p.pos


# ---- the law

func _call(p, f: Dictionary) -> void:
	var best = null
	for o in w.police.on_duty():
		if o.act.get("k", "") not in BUSY and (best == null or w.things._far(o.pos, p.pos) < w.things._far(best.pos, p.pos)): best = o
	var burning: bool = not w.fires.is_empty() and w.fire.on_fire(w.map.place_of(w.people[f.b].pos))
	if burning: best = null          # nobody walks into a fire, so nobody is sent into one
	var ev: int = w.event("fight_call", [p.id], w.map.place_of(p.pos), [f.scary, f.start], {"sent": best != null, "fire": burning})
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
		if c.speed > 0 and who.status == "free" and who.act.get("k", "") in ["fight", "down", "run_off", "take_cover", "duck", "pull_away", "step_in"]:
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
