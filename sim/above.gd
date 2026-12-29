extends RefCounted
## Influence from above: the weather, dreams and thoughts. None of them tells anyone what to do.
## Weather changes what people can see, hear and stand. A dream is only a thought they wake up with,
## and what they make of it depends on who they are.
##
##   world.above.weather("fog", 6)                                  hours it lasts
##   world.above.dream(person, "who", {"crime": plan, "who": id})   a face for a crime, true or not
##   world.above.dream(person, "danger", {"place": id})             something bad is coming here
##   world.above.dream(person, "peace", {"who": id})                let it go
##   world.above.dream(person, "anger", {"who": id})                they are against you
##   world.above.dream(person, "guilt", {})                         what you did
##
## A thought is the same, but it lands at once, on somebody who is awake. It takes every kind a dream
## does ("danger" is a fear of a place), and two wants:
##   world.above.thought(person, "see", {"who": id})                wants to go and find them
##   world.above.thought(person, "go", {"place": id})               wants to go there
## Returns the "thought" event, whose d.heeded says whether it took, or -1 if it could not be sent.

const HOUR := 720
const MIN := 12
const DAY := 17280
const SIGHT := {"clear": 20, "heat": 20, "rain": 15, "storm": 11, "fog": 7, "snow": 12}
const HUSH := {"clear": 1.0, "heat": 1.0, "rain": 0.8, "storm": 0.55, "fog": 0.9, "snow": 0.5}
const DREAMS := ["who", "danger", "peace", "anger", "guilt"]
const THOUGHTS := ["who", "danger", "peace", "anger", "guilt", "see", "go"]
const IDLE := ["", "home", "stroll", "rest", "browse", "drink", "sit_out", "break", "drop_in", "find_them", "head_to"]   # what a passing want can interrupt

var w


func _init(world) -> void:
	w = world


# ---- weather

func weather(kind: String, hours: int) -> int:
	return _turn(kind, hours, true)


func _turn(kind: String, hours: int, sent: bool) -> int:
	if not SIGHT.has(kind) or kind == w.sky.kind and not sent:
		return -1
	var ev: int = w.event("weather", [], -1, [], {"kind": kind, "was": w.sky.kind, "sent": sent})
	w.sky = {"kind": kind, "until": w.tick + maxi(1, hours) * HOUR, "ev": ev, "sent": sent}
	return ev


## Weather sent from above runs its course before the sky goes back to doing as it likes.
func midnight() -> void:
	if w.sky.sent and w.tick < w.sky.until:
		return
	var r: float = w.rng.randf()
	_turn("clear" if r < 0.6 else ("rain" if r < 0.78 else ("fog" if r < 0.87 else ("heat" if r < 0.94 else "storm"))), 24, false)


func step() -> void:
	if w.sky.sent and w.tick >= w.sky.until:
		_turn("clear", 1, false)


## The event to blame when the weather made a difference, or -1.
func blame(kinds: Array) -> int:
	return w.sky.ev if w.sky.kind in kinds else -1


# ---- dreams

## Waits until they next wake from sleep. One dream a night. Returns false if it cannot be sent.
func dream(who: int, tells: String, about := {}) -> bool:
	if tells not in DREAMS or w.people[who].status in ["dead", "away"] or w.dreams.has(who):
		return false
	if not _complete(who, tells, about):
		return false
	w.dreams[who] = {"tells": tells, "about": about.duplicate()}
	return true


func _complete(who: int, tells: String, about: Dictionary) -> bool:
	return not (tells == "who" and not (about.has("crime") and about.has("who")) or tells in ["danger", "go"] and not about.has("place") or tells in ["peace", "anger", "see"] and about.get("who", who) == who)


## One thought in two hours: a mind pushed again and again would be no choice at all.
func can_think(who: int) -> bool:
	var p = w.people[who]
	return p.status not in ["dead", "away", "trapped"] and not w.asleep(p) and not w.brawl.busy(p) and p.act.get("k", "") not in ["down", "flee_fire", "to_fire", "fight_fire"] and w.tick >= p.thought_at + 2 * HOUR


func thought(who: int, tells: String, about := {}) -> int:
	if tells not in THOUGHTS or not _complete(who, tells, about) or not can_think(who):
		return -1
	var p = w.people[who]
	p.thought_at = w.tick
	var ev: int = w.event("thought", [who] + ([about.who] if about.has("who") else []), w.map.place_of(p.pos), [about.ev] if about.has("ev") else [], {"tells": tells, "place": about.get("place", -1), "crime": about.get("crime", -1), "heeded": false, "sent": true})
	w.events[ev].d.heeded = _land(p, tells, about, ev, _trust(p, about), "thought")
	return ev


# Sharp and steady people are slower to take what drifts into their heads.
func _trust(p, a: Dictionary) -> float:
	return 0.4 + 0.3 * (1.0 - p.sharp) + 0.2 * (1.0 - p.nerve) + 0.4 * w.rng.randf() + a.get("force", 0.0)


func woke(p) -> void:
	if not w.dreams.has(p.id):
		return
	var d: Dictionary = w.dreams[p.id]
	w.dreams.erase(p.id)
	var a: Dictionary = d.about
	var trust: float = _trust(p, a)
	var ev: int = w.event("dream", [p.id] + ([a.who] if a.has("who") else []), p.home, [a.ev] if a.has("ev") else [], {"tells": d.tells, "place": a.get("place", -1), "crime": a.get("crime", -1), "heeded": false})
	w.events[ev].d.heeded = _land(p, d.tells, a, ev, trust, "dream")


## What they make of it. `by` is "dream" or "thought".
func _land(p, tells: String, a: Dictionary, ev: int, trust: float, by: String) -> bool:
	match tells:
		"who": return _name(p, a, ev, trust, by)
		"danger": return trust > 0.72 and _danger(p, a.place, ev, by)
		"peace": return _peace(p, w.people[a.who], trust)
		"anger": return _anger(p, w.people[a.who], ev, trust)
		"guilt": return _guilt(p, ev)
		"see": return trust > 0.6 and _see(p, w.people[a.who])
		"go": return trust > 0.6 and _go(p, a.place)
	return false


func _name(p, a: Dictionary, ev: int, trust: float, by: String) -> bool:
	var plan: Dictionary = w.plans[a.crime]
	if plan.crime_ev < 0 or p.id in plan.crew or a.who == p.id:
		return false
	for b in p.beliefs:
		if b.crime == plan.id and b.who >= 0 and (b.who == a.who or b.sure > 0.6):
			return false                      # they already know better
	# Easier to believe of someone they never liked.
	trust -= clampf(p.rel.get(a.who, 0.0) / 150.0, -0.3, 0.5)
	if trust < 0.72:
		return false
	p.beliefs.append({"ev": plan.crime_ev, "crime": plan.id, "of": a.who, "who": a.who, "sure": 0.5, "source": by, "by": p.id, "near": 0, "looks": {}, "rec_ev": ev})
	if p.role in ["officer", "detective"]:
		for c in w.cases:
			if c.crime == plan.id and c.open:
				c.clues.append({"by": p.id, "who": a.who, "looks": {}, "sure": 0.45, "ev": ev, "basis": by})
	w.death.learned(p, a.who, plan.id, ev)
	return true


func _danger(p, place: int, ev: int, by: String) -> bool:
	var plan: Dictionary = w.crime.plan_of(p)
	if not plan.is_empty() and plan.target == place and plan.leader == p.id and plan.step in ["case", "crew", "tool", "wait"]:
		w.crime._drop(plan, by, [ev])
		return true
	p.dread = {"place": place, "day": w.day()}
	var here: bool = w.map.place_of(p.pos) == place
	# Only a shift that has not begun can be stayed away from.
	if p.job == place and w.life.shift_on(p, w.day()) and (by == "dream" or not here and w.hour() < p.shift.x):
		w.event("stays_away", [p.id], place, [ev], {})
	# Somebody there already, or on the way, turns for home.
	if by == "thought" and p.status == "free" and place != p.home and p.act.get("k", "") in IDLE + ["work", "dine", "shop"] and (here or not p.path.is_empty() and w.map.place_of(p.path[-1]) == place):
		w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), 30 * MIN)
	return true


func dreads(p, place: int) -> bool:
	return place >= 0 and p.dread.get("place", -1) == place and p.dread.day == w.day()


func _peace(p, q, trust: float) -> bool:
	if trust - 0.25 * p.temper < 0.55:
		return false
	p.rel[q.id] = minf(100.0, p.rel.get(q.id, 0.0) + 20.0)
	for g in p.grudges:
		if g.who == q.id and not g.done:
			g.heat -= 0.4
			g.done = g.heat < 0.6
	return true


func _anger(p, q, ev: int, trust: float) -> bool:
	if trust + 0.25 * p.temper - clampf(p.rel.get(q.id, 0.0) / 150.0, -0.3, 0.5) < 0.8:
		return false
	p.rel[q.id] = p.rel.get(q.id, 0.0) - 25.0
	p.grudges.append({"who": q.id, "place": -1, "ev": ev, "heat": 0.3 + 0.5 * p.temper, "day": -1, "done": false})
	return true


## Whether a want can move them now: at liberty, between things, and not due at work.
func _loose(p) -> bool:
	return p.status == "free" and p.act.get("k", "") in IDLE and not w.life.shift_at(p, w.tick + 10 * MIN) and p.injury < 60.0


func _see(p, q) -> bool:
	if not _loose(p) or q.status != "free" or p.rel.get(q.id, 0.0) < -10.0 or w.asleep(q) or dreads(p, w.map.place_of(q.pos)):
		return false
	w.go(p, "find_them", w.look_for(p, q), 10 * MIN, {"who": q.id, "ev": w.events.size() - 1})
	return p.act.get("k", "") == "find_them"


func _go(p, place: int) -> bool:
	if not _loose(p) or dreads(p, place) or place != p.home and not w.is_open(place):
		return false
	w.go(p, "head_to", w.map.floor_tile(place, false, w.rng), 15 * MIN)
	return p.act.get("k", "") == "head_to"


func finish(p, a: Dictionary) -> bool:
	if a.k == "head_to":
		p.fun = minf(100.0, p.fun + 5.0)
		return true
	if a.k != "find_them":
		return false
	var q = w.people[a.who]
	if q.status == "free" and not w.asleep(q) and not w.brawl.busy(q) and w.reached(p, q):
		p.rel[q.id] = minf(100.0, p.rel.get(q.id, 0.0) + 4.0)
		q.rel[p.id] = minf(100.0, q.rel.get(p.id, 0.0) + 4.0)
		p.fun = minf(100.0, p.fun + 10.0)
		var ev: int = w.event("dropped_in", [p.id, q.id], w.map.place_of(p.pos), [a.ev], {})
		w.events[ev].seen = w.who_sees(p.pos)
	return true


## Only the guilty have anything to dream about, and only some of them can be reached.
func _guilt(p, ev: int) -> bool:
	for c in w.cases:
		var plan: Dictionary = w.plans[c.crime]
		if plan.step == "done" and p.id in plan.crew and p.id not in c.arrested and p.status == "free" and 0.6 * p.honesty + 0.25 * (1.0 - p.nerve) + 0.35 * w.rng.randf() > 0.6:
			p.conscience = {"case": c.id, "ev": ev}
			return true
	return false
