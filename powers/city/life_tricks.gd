class_name LifeTricks
extends RefCounted
## What known powers do outside a fight: sensing crimes, finding out who did one, and helping or hiding.
## Nothing here is made up. A sense only finds what is really going on, a name only comes from who really did it, and
## everything that changes is a field the city already uses. Each use is one "uses_power" event with its cause.

const LOOK_INTO := {"track": "follows a trail", "see_past": "sees what happened here", "read_object": "touches what was left behind",
		"find_metal": "feels where the metal went", "animals": "lets the animals search", "ask_dead": "asks the dead"}
const HELPS := ["protect", "revenge"]   # the ones who would call the police
const TIRED := 14.0

var habits: PowerHabits
var known: KnownPowers
var w: Object


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	known = habits.known
	w = habits.w


func _state(key: String) -> Variant:
	return habits.powers.state[key]


func _has(k: Dictionary, effect: String) -> bool:
	return k.does.has(effect)


func _value(k: Dictionary, effect: String) -> float:
	return EffectWorld.value_at(effect, KnownPowers.by(k, effect).strength)


func _choice(p: Object) -> String:
	return _state("roles").get(p.id, {}).get("choice", "carry_on")


static func _streets(tiles: float) -> float:
	return tiles / KnownPowers.TILES_PER_STREET


func _far(a: Vector2i, b: Vector2i) -> float:
	return w.map.apart(a, b) if w.map.has_method("apart") else Vector2(a - b).length()


## Logs one use, makes it cost something, and lets them get better at it. Whoever sees them do it will know.
func _used(p: Object, k: Dictionary, effect: String, others: Array, causes: Array, facts := {}, at := Vector2i(-1, -1)) -> int:
	var all: Dictionary = k.get("main", k)
	k = KnownPowers.by(all, effect)
	var d := {"known": k.id, "effect": effect, "strength": k.strength, "look": KnownPowers.look(k.id, k.strength, effect, p.pos, [[at.x, at.y]] if at.x >= 0 else [])}
	d.merge(facts)
	var ev: int = w.event("uses_power", [p.id] + others, w.map.place_of(p.pos), causes + [k.ev], d)
	if effect not in ["sight", "hearing", "true_sight", "danger_sense", "see_future", "track", "see_past", "find_metal"]:
		w.events[ev].seen = w.who_sees(p.pos).filter(func(id: int) -> bool: return id != p.id)
	p.energy = maxf(0.0, p.energy - EffectWorld.effort(k.strength) * 40.0)
	all.get_or_add("used", {})[effect] = w.tick
	known.practise(p.id, ev)
	return ev


## Not more than once in this many hours.
func _rested(k: Dictionary, effect: String, hours: float) -> bool:
	return w.tick - k.get("main", k).get("used", {}).get(effect, -w.NEVER) >= hours * KnownPowers.HOUR


# --- every few ticks ---

func step() -> void:
	_run_out()
	for id: int in _state("known").keys():
		var p: Object = w.people[id]
		var k: Dictionary = _state("known")[id]
		if p.status != "free" or w.asleep(p) or p.energy < TIRED or _choice(p) == "carry_on" or p.act.get("k", "") == "down" or w.brawl.busy(p):
			continue
		if w.crime.live:
			_notice(p, k)
			_in_crime(p, k)
			_stop_crime(p, k)
		_see_through(p, k)
		_foresee(p, k)
		_for_others(p, k)
		_look_into(p, k)
		_craft(p, k)
		habits.deep.step(p, k)


func busy() -> bool:
	return not _state("zones").is_empty() or not _state("barriers").is_empty() or not _state("lent").is_empty() or not _state("expects").is_empty() or not _state("made").is_empty()


# --- knowing what happens ---

## A robbery under way that nobody here can see, but they can.
func _notice(p: Object, k: Dictionary) -> void:
	if not _has(k, "sight") and not _has(k, "hearing"):
		return
	for plan: Dictionary in w.plans:
		if plan.step != "act" or plan.crime_ev < 0 or p.id in plan.crew or not w.crime.belief(p, plan.id).is_empty() or w.map.place_of(p.pos) == plan.target:
			continue
		var there: Object = w.people[plan.leader]
		var far := _streets(_far(p.pos, there.pos))
		var by := "sight" if _has(k, "sight") and _value(k, "sight") >= far else ("hearing" if _has(k, "hearing") and _value(k, "hearing") >= far else "")
		if by == "":
			continue
		var ev := _used(p, k, by, [], [plan.crime_ev], {"target": plan.target, "metres": int(far * 40.0)}, there.pos)
		var b := {"ev": plan.crime_ev, "crime": plan.id, "of": there.id, "who": -1, "sure": 0.0, "source": "saw", "near": int(far * 20.0), "rec_ev": ev,
				"looks": {"height": there.height, "build": there.build, "coat": w.coat_of(there)} if by == "sight" else {}}
		p.beliefs.append(b)
		if _choice(p) not in HELPS or p.role in ["officer", "detective"]:
			continue
		if p.persona >= 0 and p.hidden:
			if p.act.get("k", "") == "prowl":
				w.mask.heard(p, w.places[plan.target].front)
		elif plan.calls < 2 and p.act.get("k", "") != "call":
			b.called = true
			plan.calls += 1
			if _has(k, "talk_mind"):  # no phone, no waiting
				w.police.report(p, plan, "mind")
			else:
				w.stop(p)
				p.act = {"k": "call", "plan": plan.id, "how": "power"}
				p.next = w.tick + w.MIN


## They saw somebody in a mask, and a mask does not stop these eyes.
func _see_through(p: Object, k: Dictionary) -> void:
	if not _has(k, "true_sight"):
		return
	for b: Dictionary in p.beliefs:
		if b.crime < 0 or b.who >= 0 or b.source != "saw" or b.get("of", -1) < 0 or b.has("through") or b.looks.is_empty():
			continue
		b.through = true
		if w.rng.randf() > _value(k, "true_sight"):
			continue
		_name(p, w.people[b.of], w.plans[b.crime], _used(p, k, "true_sight", [b.of], [b.ev], {"target": w.plans[b.crime].target}, w.people[b.of].pos), 0.95)


## Now they know who it was. What they do with the name is up to who they are.
func _name(p: Object, who: Object, plan: Dictionary, ev: int, sure: float) -> void:
	var b: Dictionary = w.crime.belief(p, plan.id, who.id)
	if b.is_empty():
		b = {"ev": plan.crime_ev, "crime": plan.id, "of": who.id, "who": -1, "sure": 0.0, "source": "saw", "near": 0, "looks": {}, "rec_ev": ev}
		p.beliefs.append(b)
	b.who = who.id
	b.sure = maxf(b.sure, sure)
	b.rec_ev = ev
	b.given = false
	b.wants_tip = not w.crime._protects(p, b) and _choice(p) in HELPS and p.role not in ["officer", "detective"]
	w.death.learned(p, who.id, plan.id, ev)


## A plan that is only a plan so far. Whoever feels it coming has the police ready when it starts.
func _foresee(p: Object, k: Dictionary) -> void:
	for effect: String in ["see_future", "danger_sense"]:
		if not _has(k, effect) or _choice(p) not in HELPS:
			continue
		for plan: Dictionary in w.plans:
			if plan.step not in ["wait", "gather"] or p.id in plan.crew or _state("expects").has(plan.id) or p.rel.get(plan.leader, 0.0) > 40.0:
				continue
			var hours: float = (plan.go_at - w.tick) / KnownPowers.HOUR
			if hours < 0.0 or hours > _value(k, effect) or effect == "danger_sense" and plan.target not in [p.job, p.home]:
				continue
			var ev := _used(p, k, effect, [], [plan.ev], {"target": plan.target, "hours": snappedf(hours, 0.1)})
			_state("expects")[plan.id] = {"by": p.id, "ev": ev, "told": false}
			warn(p, {"plan": plan.id, "ev": ev})
			return


## A minute on the phone with the police. Nothing comes of it if something stops them.
func warn(p: Object, about: Dictionary) -> void:
	w.stop(p)
	p.act = {"k": "warn"}.merged(about)
	p.next = w.tick + w.MIN


func _warned(p: Object, a: Dictionary) -> void:
	if a.has("body"):
		var q: Object = w.people[a.body]
		var case: Dictionary = w.death._killing(q)
		if q.found or case.is_empty():
			return
		q.found = true
		w.police.dispatch(case, w.event("warned", [p.id, q.id], w.map.place_of(p.pos), [a.ev], {"body": true}), q.pos)
	elif _state("expects").has(a.plan):
		_state("expects")[a.plan].told = true
		_state("expects")[a.plan].ev = w.event("warned", [p.id], w.plans[a.plan].target, [a.ev], {"body": false})


# --- finding out who it was ---

func _evidence(p: Object, k: Dictionary, plan: Dictionary) -> String:
	if plan.crime_ev < 0 or plan.step != "done":
		return ""
	var who: Object = w.people[plan.leader]
	var hours: float = (w.tick - w.events[plan.crime_ev].t) / KnownPowers.HOUR
	var far := _streets(_far(_scene(plan), w.places[who.home].front))
	var tool: Dictionary = w.items[plan.tool] if plan.tool >= 0 else {}
	if who.status != "free" or who.id == p.id or p.id in plan.crew:
		return ""
	if _has(k, "see_past") and hours <= _value(k, "see_past"):
		return "see_past"
	if _has(k, "track") and hours <= 24.0 and far <= _value(k, "track"):
		return "track"
	if _has(k, "ask_dead") and plan.mode == "killing" and hours <= _value(k, "ask_dead"):
		return "ask_dead"
	if _has(k, "animals") and hours <= 24.0 and far <= 1.0 + 0.4 * _value(k, "animals"):
		return "animals"
	if _has(k, "read_object") and not tool.is_empty() and tool.place >= 0 and tool.place == _scene_place(plan) and tool.holder < 0:
		return "read_object"
	if _has(k, "find_metal") and not tool.is_empty() and tool.kind in ["crowbar", "pistol", "shotgun", "kitchen knife"] and far <= _value(k, "find_metal") and (tool.holder == who.id or tool.place == who.home):
		return "find_metal"
	return ""


## Somebody who has heard of a crime and cannot let it go walks over there in their free time.
## Where it happened. A killing out on the street belongs to the nearest place on paper, but that is not where it was.
func _scene(plan: Dictionary) -> Vector2i:
	return plan.at if plan.mode == "killing" and plan.has("at") else w.places[plan.target].front


func _scene_place(plan: Dictionary) -> int:
	return w.map.place_of(plan.at) if plan.mode == "killing" and plan.has("at") else plan.target


func _look_into(p: Object, k: Dictionary) -> void:
	if _choice(p) not in HELPS or p.plan >= 0 or p.hidden or p.role in ["officer", "detective"] or p.act.get("k", "") not in ["home", "rest", "drink", "browse", "wait"]:
		return
	if w.hour() < 7.0 or w.hour() > 22.0 or p.injury > 30.0 or w.life.until_shift(p) < 2 * w.HOUR:
		return
	for b: Dictionary in p.beliefs:
		if b.crime < 0 or b.who >= 0 or b.get("looked", -1) >= w.day():
			continue
		var plan: Dictionary = w.plans[b.crime]
		var how := _evidence(p, k, plan)
		if how == "" or w.people[plan.leader].id == p.id:
			continue
		b.looked = w.day()
		w.stop(p)
		w.go(p, "look_into", _scene(plan), 8 * w.MIN, {"crime": plan.id, "how": how, "ev": b.get("rec_ev", b.ev)})
		return


## The city asks this when somebody finishes what they were doing.
func finish(p: Object, a: Dictionary) -> bool:
	if habits.fight and habits.fight.flying.finish(p, a):
		return true
	if a.k == "warn":
		_warned(p, a)
		return true
	if a.k == "run_to":
		return true
	if a.k == "go_to_them":
		var mine: Dictionary = _state("known").get(p.id, {})
		if not mine.is_empty():
			habits.deep._give(p, mine)
			_share(p, mine)
			if mine.does.has("carry"):
				habits.deep._pick_up(p, mine)
		return true
	if a.k == "lift":
		if _state("known").has(p.id):
			habits.deep._pick_up(p, _state("known")[p.id])
		return true
	if a.k == "carry_to":
		for id: int in _state("carried").keys():
			if _state("carried")[id].by == p.id:
				habits.deep.set_down(w.people[id])
		return true
	if a.k != "look_into":
		return false
	var k: Dictionary = _state("known").get(p.id, {})
	var plan: Dictionary = w.plans[a.crime]
	if k.is_empty() or _evidence(p, k, plan) != a.how:
		return true
	var who: Object = w.people[plan.leader]
	_name(p, who, plan, _used(p, k, a.how, [who.id], [plan.crime_ev, a.ev], {"target": _scene_place(plan)}, w.places[who.home].front if a.how in ["track", "animals", "find_metal"] else p.pos), 0.9)
	return true


# --- crooks at work ---

func _zone(kind: String, at: Vector2i, tiles: float, minutes: float, ev: int) -> void:
	_state("zones").append({"kind": kind, "at": [at.x, at.y], "r": tiles, "until": w.tick + FightTricks.share(minutes), "ev": ev})


func _in_crime(p: Object, k: Dictionary) -> void:
	var plan: Dictionary = w.crime.plan_of(p)
	if plan.is_empty() or plan.crime_ev < 0 or plan.step not in ["act", "flee"]:
		return
	var here := "rob" if plan.step == "act" else "flee"
	if p.act.get("k", "") != here:
		return
	var did: Dictionary = plan.get_or_add("tricks", {})
	for effect: String in ["invisible", "darkness", "silence", "haste", "portal", "wall", "plants", "move_car", "flood", "leap", "climb", "snow", "slick", "hide_others", "hide"]:
		if not _has(k, effect) or did.has(effect) or p.energy < TIRED:
			continue
		var value := _value(k, effect)
		var chased := _chasers(p)
		match effect:
			"snow", "slick", "hide_others", "hide":
				if not habits.deep.in_crime(p, k, effect, plan, chased):
					continue
			"invisible":
				if _state("unseen").has(p.id):
					continue
				_state("unseen")[p.id] = {"until": w.tick + FightTricks.share(value), "ev": _used(p, k, effect, [], [plan.crime_ev], {"minutes": value})}
			"darkness":
				if plan.step != "act" and chased.is_empty():
					continue
				var tiles: float = 3.0 + value * KnownPowers.TILES_PER_STREET
				_zone("dark", p.pos, tiles, 10.0 + KnownPowers.by(k, effect).strength * 0.5, _used(p, k, effect, [], [plan.crime_ev], {"metres": int(tiles * w.TILE_METRES)}))
			"silence":
				if plan.step != "act":
					continue
				_zone("silent", p.pos, 12.0, value, _used(p, k, effect, [], [plan.crime_ev], {"minutes": value}))
			"haste":
				var crew: Array = plan.crew.filter(func(id: int) -> bool: return id != p.id and w.people[id].act.get("k", "") == "flee" and _far(w.people[id].pos, p.pos) < 12.0)
				if plan.step != "flee" or crew.is_empty():
					continue
				_hurry(p, k, crew, [plan.crime_ev])
			"flood":
				if plan.step != "flee" or chased.is_empty():
					continue
				_zone("flood", chased[0].pos, 6.0 + KnownPowers.by(k, effect).strength / 10.0, minf(value, 12.0) * 60.0, _used(p, k, effect, [chased[0].id], [plan.crime_ev], {"metres": int(12 + KnownPowers.by(k, effect).strength / 5.0)}, chased[0].pos))
				w.fire._mark("wet", chased[0].pos, 4, 720, p.id, _state("zones")[-1].ev)
			"leap", "climb":
				if plan.step != "flee" or chased.is_empty() or w.map.place_of(p.pos) >= 0:
					continue
				if _far(p.pos, w.places[p.home].front) < 6.0:
					continue
				_over_the_roofs(p, k, effect, value, plan)
			"portal":
				if plan.step != "flee" or w.map.place_of(p.pos) == p.home:
					continue
				_open_way(p, k, plan)
			_:
				if plan.step != "flee" or chased.is_empty() or not _block(p, k, effect, chased, [plan.crime_ev]):
					continue
		did[effect] = w.tick


func _chasers(p: Object) -> Array:
	return w.people.filter(func(o: Object) -> bool: return o.act.get("k", "") == "chase" and o.act.who == p.id)


func _hurry(p: Object, k: Dictionary, who: Array, causes: Array) -> void:
	var ev := _used(p, k, "haste", who, causes, {"speed": _value(k, "haste")}, w.people[who[0]].pos)
	for id: int in who:
		_state("hasted")[id] = {"until": w.tick + 10 * w.MIN, "ev": ev, "more": _value(k, "haste")}


## Everybody close by goes through, and so can anyone who is right behind them.
func _open_way(p: Object, k: Dictionary, plan: Dictionary) -> void:
	var from: Vector2i = p.pos
	var to: Vector2i = w.places[p.home].safe
	var through: Array = w.people.filter(func(o: Object) -> bool:
		return o != p and o.status == "free" and _far(o.pos, from) <= 3.0 and w.map.between(o.pos, from).x == 0 and (o.id in plan.crew and o.act.get("k", "") == "flee" or o.act.get("k", "") == "chase" and o.act.who in plan.crew))
	for o: Object in [p] + through:
		o.pos = to
		o.path = []
		o.next = w.tick + 1 if o.act.k == "flee" else o.next
	_used(p, k, "portal", through.map(func(o: Object) -> int: return o.id), [plan.crime_ev], {"to": p.home, "followed": through.any(func(o: Object) -> bool: return o.act.k == "chase")}, from)


## Home is that way, whatever stands in between. Climbing takes as long as it takes.
func _over_the_roofs(p: Object, k: Dictionary, effect: String, value: float, plan: Dictionary) -> void:
	var from: Vector2i = p.pos
	var home := Vector2(w.places[p.home].front - from)
	var tiles := minf(home.length(), clampf(value * KnownPowers.TILES_PER_STREET, 10.0, 80.0) if effect == "leap" else 16.0)
	p.pos = habits.fight.flying._street_by(from + Vector2i((home.normalized() * tiles).round()))
	p.path = w.map.path(p.pos, w.places[p.home].safe)
	if effect == "climb":
		_state("climbing")[p.id] = w.tick + maxi(1, int(16.0 * 12.0 / (value * KnownPowers.TILES_PER_STREET)))
	_used(p, k, effect, [], [plan.crime_ev], {"metres": int(_far(from, p.pos) * w.TILE_METRES)}, from)


## Something solid across the way of whoever is behind them. They have to go round it.
func _block(p: Object, k: Dictionary, effect: String, behind: Array, causes: Array) -> bool:
	var chaser: Object = behind[0]
	var way := Vector2(p.pos - chaser.pos)
	if way.length() < 3.0 or w.map.place_of(p.pos) >= 0:
		return false
	var car := {}
	if effect == "move_car":
		for c: Dictionary in w.cars:
			if c.driver < 0 and c.state == "fine" and c.spot >= 0 and _streets(_far(c.pos, p.pos)) <= _value(k, effect) and (car.is_empty() or _far(c.pos, p.pos) < _far(car.pos, p.pos)):
				car = c
		if car.is_empty():
			return false
	var middle := Vector2(chaser.pos).lerp(Vector2(p.pos), 0.5)
	var side := way.normalized().orthogonal()
	var put: Array = []
	var wide: int = 1 if effect == "move_car" else 2 + int(KnownPowers.by(k, effect).strength / 20.0)
	for i in range(-wide, wide + 1):
		var at := Vector2i((middle + side * i).round())
		if not w.map.inside(at) or not w.map.walkable(at) or w.map.place_of(at) >= 0 or put.any(func(t: Dictionary) -> bool: return t.at == [at.x, at.y]):
			continue
		if w.people.any(func(o: Object) -> bool: return o.pos == at or o.act.has("car") and at in o.path) or w.places.any(func(l: Object) -> bool: return l.front == at) or w.map.spots.any(func(s: Dictionary) -> bool: return s.kerb == at):
			continue
		put.append({"at": [at.x, at.y], "was": w.map.tile(at)})
	if put.is_empty():
		return false
	for t: Dictionary in put:
		w.map.change(Vector2i(t.at[0], t.at[1]), w.map.SOLID)
	var hub: Vector2i = w.places[0].front
	if w.places.any(func(l: Object) -> bool: return l.front != hub and w.map.path(hub, l.front).is_empty()) or w.map.path(chaser.pos, hub).is_empty() and chaser.pos != hub:
		for t: Dictionary in put:
			w.map.change(Vector2i(t.at[0], t.at[1]), t.was)
		return false
	var minutes: float = 2.0 + _value(k, effect) / 5.0 if effect == "wall" else (_value(k, effect) if effect == "plants" else 2.0 + KnownPowers.by(k, effect).strength / 5.0)
	var ev := _used(p, k, effect, behind.map(func(o: Object) -> int: return o.id), causes, {"minutes": snappedf(minutes, 0.1), "tiles": put.map(func(t: Dictionary) -> Array: return t.at)}, Vector2i(middle.round()))
	if not car.is_empty():
		w.events[ev].d.car = car.id
		car.merge({"from": car.spot, "spot": -1, "state": "lifted", "pos": Vector2i(put[put.size() / 2].at[0], put[put.size() / 2].at[1])}, true)
	_state("barriers").append({"tiles": put, "until": w.tick + FightTricks.share(minf(minutes, 60.0)), "ev": ev, "kind": effect, "car": car.get("id", -1)})
	_walk_round(put)
	return true


func _walk_round(put: Array) -> void:
	var tiles: Array = put.map(func(t: Dictionary) -> Vector2i: return Vector2i(t.at[0], t.at[1]))
	for o: Object in w.people:
		if not o.path.is_empty() and not o.act.has("car") and tiles.any(func(at: Vector2i) -> bool: return at in o.path):
			o.path = w.map.path(o.pos, o.path[-1])


# --- and those who would stop them ---

func _stop_crime(p: Object, k: Dictionary) -> void:
	if _choice(p) not in HELPS or p.plan >= 0:
		return
	for plan: Dictionary in w.plans:
		if plan.crime_ev < 0 or plan.step not in ["act", "flee"]:
			continue
		var did: Dictionary = plan.get_or_add("tricks", {})
		for id: int in plan.crew:
			var r: Object = w.people[id]
			if r.act.get("k", "") not in ["rob", "flee"] or not w.can_see(p, r.pos):
				continue
			if habits.deep.against_crime(p, k, r, plan, did):
				return
			if _has(k, "light") and w.night() and w.map.place_of(r.pos) < 0 and not did.has("light"):
				did.light = w.tick
				var tiles: float = 4.0 + _value(k, "light") * KnownPowers.TILES_PER_STREET
				_zone("light", r.pos, tiles, 10.0 + KnownPowers.by(k, "light").strength * 0.5, _used(p, k, "light", [id], [plan.crime_ev], {"metres": int(tiles * w.TILE_METRES)}, r.pos))
			if _has(k, "talk_mind") and plan.calls < 2 and not did.has("told") and _streets(_far(p.pos, w.places[w.police.desk(p.pos)].front)) <= _value(k, "talk_mind"):
				did.told = w.tick
				plan.calls += 1
				if w.crime.belief(p, plan.id).is_empty():
					w.crime._glimpse(plan, r)
				_used(p, k, "talk_mind", [], [plan.crime_ev], {"target": plan.target})
				w.police.report(p, plan, "mind")
			var law := _chasers(r)
			if _has(k, "haste") and not law.is_empty() and not did.has("hurried"):
				did.hurried = w.tick
				_hurry(p, k, law.map(func(o: Object) -> int: return o.id), [plan.crime_ev])


# --- for other people ---

func _for_others(p: Object, k: Dictionary) -> void:
	if _choice(p) not in HELPS and habits.teams.team_of(p.id).is_empty():
		return
	var near: Callable = func(o: Object) -> bool: return o.id != p.id and o.status == "free" and _far(o.pos, p.pos) <= 6.0 and w.map.between(o.pos, p.pos).x == 0
	if _has(k, "rewind") and _rested(k, "rewind", 1.0):
		for o: Object in w.people:
			if not (o == p or near.call(o)) or o.injury < 10.0 or o.hurt_ev < 0 or w.tick - w.events[o.hurt_ev].t > _value(k, "rewind") * w.MIN or o.act.has("held"):
				continue
			var lost := 0.0
			for i in range(o.hurt_ev, -1, -1):
				var e: Dictionary = w.events[i]
				if w.tick - e.t > _value(k, "rewind") * w.MIN:
					break
				if e.kind == "blow" and e.who[1] == o.id or e.kind == "bystander" and e.who[0] == o.id:
					lost += e.d.dmg
			if lost >= 1.0:
				_used(p, k, "rewind", [] if o == p else [o.id], [o.hurt_ev], {"dmg": int(minf(lost, o.injury)), "minutes": snappedf(_value(k, "rewind"), 0.1)}, o.pos)
				o.injury = maxf(0.0, o.injury - lost)
				return
	if _has(k, "cure"):
		var ill: Array = w.people.filter(func(o: Object) -> bool: return near.call(o) and ["poison", "blind", "deaf", "stuck", "ill"].any(func(key: String) -> bool: return _state(key).has(o.id) and _state(key)[o.id].get("kind", "") not in ["death", "empty"]))
		if not ill.is_empty():
			var ids: Array = ill.slice(0, int(_value(k, "cure"))).map(func(o: Object) -> int: return o.id)
			var why: Array = []
			var of: Array = []
			for id: int in ids:
				for key: String in ["poison", "blind", "deaf", "stuck", "ill"]:
					if _state(key).has(id):
						why.append(_state(key)[id].ev)
						of.append(FightTricks.HOLDS[_state(key)[id].kind] if key == "stuck" else {"ill": "ill", "poison": "poisoned", "blind": "blind", "deaf": "deaf"}[key])
						_state(key).erase(id)
				if w.people[id].act.has("held"):
					w.stop(w.people[id])
			_used(p, k, "cure", ids, why, {"of": of[0]}, w.people[ids[0]].pos)
	if _has(k, "boost_power") or _has(k, "lend_power") or _has(k, "give_power"):
		_share(p, k)


## A stronger friend, or a friend with a power they never had. It ends.
func _share(p: Object, k: Dictionary) -> void:
	for o: Object in w.people:
		if o.id == p.id or o.status != "free" or w.asleep(o) or w.brawl.busy(o) or _state("lent").has(o.id) or _state("away").has(o.id) or not w.reached(p, o):
			continue
		var theirs: Dictionary = _state("known").get(o.id, {})
		var friend: bool = o.id in habits.teams.team_of(p.id).get("members", []) or p.rel.get(o.id, 0.0) >= 55.0
		if not friend or o.role in ["officer", "detective"]:
			continue
		if _has(k, "boost_power") and not theirs.is_empty() and theirs.strength < 100 and _rested(k, "boost_power", 120.0) \
				and (o.persona >= 0 or o.plan >= 0):  # for somebody with a night ahead of them, not every day
			var more: int = mini(100 - theirs.strength, roundi(_value(k, "boost_power")))
			var ev := _used(p, k, "boost_power", [o.id], [theirs.ev], {"more": more, "theirs": theirs.id, "hours": 12}, o.pos)
			_state("lent")[o.id] = {"until": w.tick + 12 * w.HOUR, "ev": ev, "more": more}
			known.set_strength(o.id, theirs.strength + more)
			return
		for effect: String in ["give_power", "lend_power"]:  # for hours if they can, otherwise for minutes
			if _has(k, effect) and theirs.is_empty() and not _state("roles").has(o.id) and _rested(k, effect, 72.0) and o.honesty > 0.3 \
					and p.beliefs.any(func(b: Dictionary) -> bool: return b.crime >= 0 and w.day() - w.events[b.ev].t / w.DAY <= 5):  # there has to be a reason
				var minutes: float = _value(k, effect) * (60.0 if effect == "give_power" else 1.0)
				var ev := _used(p, k, effect, [o.id], [], {"minutes": minutes}, o.pos)
				_state("lent")[o.id] = {"until": w.tick + FightTricks.share(minutes), "ev": ev, "more": -1}
				known.give(o.id, k.id, k.strength, "lent", ev)
				habits._take_role(o.id, _choice(p), ev)
				return


# --- things ---

func _craft(p: Object, k: Dictionary) -> void:
	var here: int = w.map.place_of(p.pos)
	if _has(k, "mend_thing") and _rested(k, "mend_thing", 1.0):
		for b: Dictionary in w.smashed:
			if b.place != here or here < 0 or b.part >= 0 or b.ev < 0:
				continue
			var at := Vector2i(b.at[0], b.at[1])
			if b.n < 0 and w.people.any(func(o: Object) -> bool: return o.pos == at or at in o.path):
				continue
			b.whole = b.get("whole", 0.0) + _value(k, "mend_thing")
			var done: bool = b.whole >= 1.0
			_used(p, k, "mend_thing", [], [b.ev], {"what": b.what, "done": done, "share": snappedf(minf(1.0, b.whole), 0.01), "at": b.at}, at)
			if done:
				w.smashed.erase(b)
				if b.n < 0:
					w.map.change(at, b.was)
			return
	if not _has(k, "make_thing") or p.plan < 0:
		return
	var plan: Dictionary = w.plans[p.plan]
	if plan.step != "tool" or plan.leader != p.id or _value(k, "make_thing") < 48.0 or w.brawl.busy(p):
		return
	var want: String = "crowbar" if plan.mode == "break-in" else "pistol"
	var it: Dictionary = w.new_item(want, ["p", p.id], p.id, -1)
	if want == "pistol":
		it.charge = 6
	var ev := _used(p, k, "make_thing", [], [plan.ev], {"what": want, "hours": int(_value(k, "make_thing"))})
	it.history.append(ev)
	_state("made")[it.id] = {"until": w.tick + int(_value(k, "make_thing") * w.HOUR), "ev": ev, "by": p.id}
	plan.tool_ev = ev
	w.crime._ready(plan, it.id)


# --- not dying ---

## Asked by the city before anybody dies. True if a power will not have it. They lie there as if dead until it brings them back.
func cheats_death(p: Object, why: int) -> bool:
	if _state("stuck").get(p.id, {}).get("kind", "") == "death":
		return true  # once is enough at a time
	var k: Dictionary = _state("known").get(p.id, {})
	var hours := -1.0
	var ev := -1
	if not k.is_empty() and _has(k, "undying"):
		hours = _value(k, "undying")
		ev = _used(p, k, "undying", [], [why], {"hours": snappedf(hours, 0.1)})
	else:
		for id: int in _state("known"):
			var o: Object = w.people[id]
			var theirs: Dictionary = _state("known")[id]
			if id == p.id or not _has(theirs, "revive") or o.status != "free" or w.asleep(o) or _choice(o) not in HELPS or o.rel.get(p.id, 0.0) < -30.0 or o.energy < TIRED or o.id == w.events[why].who[0]:
				continue
			var steps: int = w.map.path(o.pos, p.pos).size()  # they have to get there, and a body does not wait long
			if steps <= 2 + KnownPowers.by(theirs, "revive").strength / 6 and _far(o.pos, p.pos) <= steps + 1 and w.can_see(o, p.pos) and (steps <= 2 or not w.brawl.busy(o) and not o.act.has("car")):
				var minutes := maxf(1.0, steps / 30.0)
				hours = minutes / 60.0
				if steps > 1:
					w.stop(o)
					w.go(o, "run_to", p.pos, 12, {}, 5)
				ev = _used(o, theirs, "revive", [p.id], [why], {"minutes": snappedf(minutes, 0.1)}, p.pos)
				break
	if ev < 0:
		return false
	w.settle(p)
	if p.act.has("car"):
		w.things.get_out(p)
	_state("stuck")[p.id] = {"kind": "death", "until": w.tick + maxi(1, int(hours * w.HOUR)), "by": w.events[ev].who[0], "ev": ev, "hard": 1000.0}
	for key: String in ["poison", "burning"]:
		_state(key).erase(p.id)
	p.injury = 85.0
	p.hurt_ev = why
	return true


# --- what the rest of the city asks ---

## Whose face this person shows: their own, or that of whoever they have taken the shape of.
func face_of(p: Object) -> Object:
	var shape: Dictionary = _state("shapes").get(p.id, {})
	return p if shape.is_empty() or shape.until <= w.tick else w.people[shape.as]


## How somebody looks to the 3D view. Colours that follow from who they are follow from whose face it is.
func seen_as(p: Object, look: Dictionary) -> Dictionary:
	var face := face_of(p)
	return look if face == p else look.merged({"as": face.id, "role": face.role})


## How far this person sees in the dark, in tiles. Nine is ordinary.
func night_eyes(p: Object, at: Vector2i) -> int:
	var k: Dictionary = _state("known").get(p.id, {})
	var far := 9
	if not k.is_empty() and _has(k, "night_sight"):
		far = maxi(9, 9 + int(_value(k, "night_sight") * KnownPowers.TILES_PER_STREET))
	return maxi(far, 20) if _in_zone("light", at) else far


## Powers that keep a place dark. Up close people still see each other.
func dark(p: Object, at: Vector2i) -> bool:
	if _state("zones").is_empty() or _far(p.pos, at) <= 2.0 or not (_in_zone("dark", at) or _in_zone("dark", p.pos)):
		return false
	var k: Dictionary = _state("known").get(p.id, {})
	return k.is_empty() or not (_has(k, "night_sight") or _has(k, "darkness"))


func silent(at: Vector2i) -> bool:
	return _in_zone("silent", at)


func _in_zone(kind: String, at: Vector2i) -> bool:
	return _state("zones").any(func(z: Dictionary) -> bool: return z.kind == kind and _far(at, Vector2i(z.at[0], z.at[1])) <= z.r)


## Tiles somebody gets through in a tick. Water slows everybody who cannot swim like a fish, and so does a wall they climb.
func pace(p: Object, tiles: int) -> int:
	if _state("burning").has(p.id):
		return 0  # down on the ground, rolling
	if _state("climbing").has(p.id):
		if _state("climbing")[p.id] > w.tick:
			return 0
		_state("climbing").erase(p.id)
	tiles = habits.deep.pace(p, tiles)
	if _state("zones").is_empty() or tiles <= 1 or not _in_zone("flood", p.pos):
		return tiles
	var k: Dictionary = _state("known").get(p.id, {})
	if not k.is_empty() and _has(k, "swim"):
		return maxi(tiles, int(_value(k, "swim") * KnownPowers.TILES_PER_STREET / 12.0))
	return tiles if not k.is_empty() and _has(k, "flood") else 1


# --- what ends ---

func _run_out() -> void:
	habits.powers.state.zones = _state("zones").filter(func(z: Dictionary) -> bool: return z.until > w.tick)
	for id: int in _state("hasted").keys():
		if _state("hasted")[id].until <= w.tick:
			_state("hasted").erase(id)
	for b: Dictionary in _state("barriers").duplicate():
		if b.until <= w.tick:
			for t: Dictionary in b.tiles:
				w.map.change(Vector2i(t.at[0], t.at[1]), t.was)
			_state("barriers").erase(b)
			if b.get("car", -1) >= 0:
				var car: Dictionary = w.cars[b.car]
				var taken: Dictionary = w.things._used()
				w.things._park(car, w.map.spot_near(car.pos, taken) if taken.has(car.from) else car.from)
				car.state = "fine"
				car.erase("from")
			w.event("way_clear", [w.events[b.ev].who[0]], -1, [b.ev], {"kind": b.kind})
	for id: int in _state("lent").keys():
		var on: Dictionary = _state("lent")[id]
		if on.until > w.tick or _state("away").has(id) or w.brawl.busy(w.people[id]):
			continue
		_state("lent").erase(id)
		var k: Dictionary = _state("known").get(id, {})
		if k.is_empty():
			continue
		if on.more < 0:
			for key: String in ["known", "strong", "fast", "roles"]:
				_state(key).erase(id)
			_state("held")[id] = []
		else:
			known.set_strength(id, maxi(1, k.strength - on.more))
		if w.people[id].status != "dead":
			w.event("lent_over", [id, w.events[on.ev].who[0]], w.map.place_of(w.people[id].pos), [on.ev], {"known": k.id, "own": on.more >= 0})
	for id: int in _state("made").keys():
		var on: Dictionary = _state("made")[id]
		if on.until > w.tick or w.fights.any(func(f: Dictionary) -> bool: return f.on and f.tool == id):
			continue
		var it: Dictionary = w.items[id]
		_state("made").erase(id)
		for plan: Dictionary in w.plans:
			if plan.step not in ["done", "dropped"] and plan.get("tool", -1) == id:
				plan.tool = -1
		it.history.append(w.event("faded", [on.by], it.place, [on.ev], {"what": it.kind}))
		it.kind = "nothing, once a " + it.kind
		w.give(it, on.by, -1)
	for id: int in _state("expects").keys():
		var plan: Dictionary = w.plans[id]
		var by: Object = w.people[_state("expects")[id].by]
		if plan.crime_ev >= 0 and _state("expects")[id].told:
			var ev: int = w.event("police_ready", [by.id], plan.target, [plan.crime_ev, _state("expects")[id].ev], {})
			w.police.dispatch(plan, ev)
		if plan.crime_ev >= 0 or plan.step in ["done", "dropped"]:
			_state("expects").erase(id)


# --- telling it ---

static func at(place: String) -> String:
	return "on the street" if place == "the street" else "at " + place


static func tell(e: Dictionary, name: String, other: String, place: String) -> String:
	var here := at(place)
	match e.kind:
		"warned": return "%s calls the police and tells them where to find %s." % [name, other] if e.d.body else "%s calls the police and warns them about %s." % [name, place]
		"police_ready": return "The police know about it at once, because %s had warned them about %s." % [name, place]
		"way_clear": return {"wall": "The wall in the street falls apart.", "plants": "The vines in the street wither.", "move_car": "The car goes back to a parking space."}[e.d.kind]
		"lent_over": return "The extra strength leaves %s." % name if e.d.own else "%s has to give back %s." % [name, KnownPowers.name_of(e.d.known).to_lower()]
		"faded": return "The %s that %s made fades away." % [e.d.what, name]
	var power: String = KnownPowers.name_of(e.d.known).to_lower()
	var use: String = EffectWorld.catalog()[e.d.known].uses[e.d.look.use].name
	match e.d.effect:
		"sight": return "%s sees what is happening at %s, %s away, with \"%s\"." % [name, place, CityPowers.feet(e.d.metres), use]
		"hearing": return "%s hears what is happening at %s, %s away, with \"%s\"." % [name, place, CityPowers.feet(e.d.metres), use]
		"talk_mind": return "%s speaks straight into the minds at the police station about %s." % [name, place]
		"true_sight": return "%s sees who is under the mask: %s." % [name, other]
		"see_future": return "%s knows that %s will be robbed within %d hours." % [name, place, ceili(e.d.hours)]
		"danger_sense": return "%s feels something coming for %s in the next %d hours." % [name, place, ceili(e.d.hours)]
		"track": return "%s follows the trail from %s. It ends at %s's door." % [name, place, other]
		"see_past": return "%s stands %s and sees what happened there. It was %s." % [name, here, other]
		"read_object": return "%s touches what was left %s, and knows whose hands held it. It was %s." % [name, here, other]
		"find_metal": return "%s feels where the metal from %s went. %s has it." % [name, place, other]
		"animals": return "%s sends animals out from %s. They stop at %s's door." % [name, place, other]
		"ask_dead": return "%s asks the dead %s who did it. It was %s." % [name, here, other]
		"invisible": return "%s fades from sight." % name
		"darkness": return "%s lets darkness fall, %s around." % [name, CityPowers.feet(e.d.metres)]
		"light": return "%s lights up the street, %s around." % [name, CityPowers.feet(e.d.metres)]
		"silence": return "%s takes every sound out of the air." % name
		"haste": return "%s makes %s run faster than anyone can." % [name, other]
		"portal": return "%s opens a way home and steps through%s." % [name, ". The police step through behind them" if e.d.followed else (" with %s" % other if e.who.size() > 1 else "")]
		"wall": return "%s puts a wall across the street behind them." % name
		"plants": return "%s closes the street behind them with vines." % name
		"flood": return "%s sends water rushing down the street at %s." % [name, other]
		"leap": return "%s leaps over the roofs, %s in one go." % [name, CityPowers.feet(e.d.metres)]
		"climb": return "%s goes up a wall and away over the roofs." % name
		"rewind": return "%s turns the last %d minutes back for %s. The wounds were never there." % [name, ceili(e.d.minutes), other if e.who.size() > 1 else "their own body"]
		"move_car": return "%s drops a car across the street behind them." % name
		"cure": return "%s lays a hand on %s, who is no longer %s." % [name, other, e.d.of]
		"boost_power": return "%s makes %s stronger, by %d out of 100." % [name, other, e.d.more]
		"lend_power", "give_power": return "%s lets %s have %s for a while." % [name, other, power]
		"mend_thing": return "%s looks at the broken %s, and it is whole again." % [name, e.d.what] if e.d.done else "%s puts part of the broken %s back together." % [name, e.d.what]
		"make_thing": return "%s holds out a hand, and there is a %s in it." % [name, e.d.what]
		"undying": return "%s should be dead. %s will not allow it." % [name, KnownPowers.name_of(e.d.known)]
		"revive": return "%s is with %s in seconds, and will not let them die." % [name, other]
	var says := DeepTricks.tell(e, name, other, place, use)
	return says if says != "" else "%s uses %s." % [name, power]
