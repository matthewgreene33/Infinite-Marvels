extends RefCounted
## Influence from above: the weather, and dreams. Neither tells anyone what to do.
## Weather changes what people can see, hear and stand. A dream is only a thought they wake up with,
## and what they make of it depends on who they are.
##
##   world.above.weather("fog", 6)                                  hours it lasts
##   world.above.dream(person, "who", {"crime": plan, "who": id})   a face for a crime, true or not
##   world.above.dream(person, "danger", {"place": id})             something bad is coming here
##   world.above.dream(person, "peace", {"who": id})                let it go
##   world.above.dream(person, "anger", {"who": id})                they are against you
##   world.above.dream(person, "guilt", {})                         what you did

const HOUR := 720
const DAY := 17280
const SIGHT := {"clear": 20, "heat": 20, "rain": 15, "storm": 11, "fog": 7, "snow": 12}
const HUSH := {"clear": 1.0, "heat": 1.0, "rain": 0.8, "storm": 0.55, "fog": 0.9, "snow": 0.5}
const DREAMS := ["who", "danger", "peace", "anger", "guilt"]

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
	if tells == "who" and not (about.has("crime") and about.has("who")) or tells == "danger" and not about.has("place") or tells in ["peace", "anger"] and about.get("who", who) == who:
		return false
	w.dreams[who] = {"tells": tells, "about": about.duplicate()}
	return true


func woke(p) -> void:
	if not w.dreams.has(p.id):
		return
	var d: Dictionary = w.dreams[p.id]
	w.dreams.erase(p.id)
	var a: Dictionary = d.about
	# Sharp and steady people know a dream when they have had one.
	var trust: float = 0.4 + 0.3 * (1.0 - p.sharp) + 0.2 * (1.0 - p.nerve) + 0.4 * w.rng.randf() + a.get("force", 0.0)
	var ev: int = w.event("dream", [p.id] + ([a.who] if a.has("who") else []), p.home, [a.ev] if a.has("ev") else [], {"tells": d.tells, "place": a.get("place", -1), "crime": a.get("crime", -1), "heeded": false})
	var did := false
	match d.tells:
		"who": did = _name(p, a, ev, trust)
		"danger": did = trust > 0.72 and _danger(p, a.place, ev)
		"peace": did = _peace(p, w.people[a.who], trust)
		"anger": did = _anger(p, w.people[a.who], ev, trust)
		"guilt": did = _guilt(p, ev)
	w.events[ev].d.heeded = did


func _name(p, a: Dictionary, ev: int, trust: float) -> bool:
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
	p.beliefs.append({"ev": plan.crime_ev, "crime": plan.id, "of": a.who, "who": a.who, "sure": 0.5, "source": "dream", "by": p.id, "near": 0, "looks": {}, "rec_ev": ev})
	if p.role in ["officer", "detective"]:
		for c in w.cases:
			if c.crime == plan.id and c.open:
				c.clues.append({"by": p.id, "who": a.who, "looks": {}, "sure": 0.45, "ev": ev, "basis": "dream"})
	w.death.learned(p, a.who, plan.id, ev)
	return true


func _danger(p, place: int, ev: int) -> bool:
	var plan: Dictionary = w.crime.plan_of(p)
	if not plan.is_empty() and plan.target == place and plan.leader == p.id and plan.step in ["case", "crew", "tool", "wait"]:
		w.crime._drop(plan, "dream", [ev])
		return true
	p.dread = {"place": place, "day": w.day()}
	if p.job == place and w.life.shift_on(p, w.day()):
		w.event("stays_away", [p.id], place, [ev], {})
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


## Only the guilty have anything to dream about, and only some of them can be reached.
func _guilt(p, ev: int) -> bool:
	for c in w.cases:
		var plan: Dictionary = w.plans[c.crime]
		if plan.step == "done" and p.id in plan.crew and p.id not in c.arrested and p.status == "free" and 0.6 * p.honesty + 0.25 * (1.0 - p.nerve) + 0.35 * w.rng.randf() > 0.6:
			p.conscience = {"case": c.id, "ev": ev}
			return true
	return false
