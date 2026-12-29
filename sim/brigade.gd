extends RefCounted
## The fire service: residents with a station and a wage. Somebody who sees a fire calls it in; those on shift run there,
## spray what is burning within the reach of a hose and carry out whoever cannot walk. A big fire gets the others out of bed.
## w.brigade: {called: {place: event}}. Water comes from the mains, so it does not run out.

const MIN := 12
const HOSE := 9              # tiles
const EVERY := 6             # ticks for one firefighter to put one tile out
const ROLES := ["firefighter", "fire captain"]

var w


func _init(world) -> void:
	w = world


func crew() -> Array:
	return w.people.filter(func(p): return (p.role in ROLES or p.volunteer) and p.status == "free" and p.injury < 45.0)


func step() -> void:
	if w.fires.is_empty():
		if not w.brigade.called.is_empty(): w.brigade.called = {}
		return
	if w.tick % EVERY: return
	var by_place := {}
	for f in w.fires.values(): by_place.get_or_add(f.place, []).append(f)
	for place in by_place:
		if not w.brigade.called.has(place): _call(place, by_place[place])
	_turn_out(by_place)


## Whoever can see the flames and is awake to it.
func _call(place: int, fires: Array) -> void:
	var f: Dictionary = fires[0]
	if w.tick - f.t < MIN and fires.size() < 3: return       # nothing to see yet
	var at := Vector2i(f.at[0], f.at[1])
	for p in w.people:
		if p.status != "free" or p.id == f.by or w.asleep(p) or w.brawl.busy(p): continue
		if w.map.apart(p.pos, at) > 14.0 and w.map.place_of(p.pos) != place: continue
		if w.map.place_of(p.pos) != place and not w.can_see(p, at): continue
		var ev: int = w.event("fire_call", [p.id], place, [f.ev], {})
		w.events[ev].seen = w.who_sees(p.pos)
		w.brigade.called[place] = ev
		return


func _turn_out(by_place: Dictionary) -> void:
	if w.brigade.called.is_empty(): return
	var tiles := 0
	for x in by_place.values(): tiles += x.size()
	for p in crew():
		if p.act.get("k", "") in ["to_fire", "fight_fire"] or w.brawl.busy(p) or p.plan >= 0: continue
		var on: bool = p.role in ROLES and w.life.shift_at(p, w.tick)
		if not on and not p.volunteer and tiles < 12: continue          # the paid ones off shift are only fetched for a big one
		if w.asleep(p) and tiles < 4: continue
		var place: int = w.brigade.called.keys()[0]
		for k in w.brigade.called:
			if by_place.has(k): place = k
		if not by_place.has(place): continue
		w.stop(p)
		var ev: int = w.event("fire_turnout", [p.id], w.map.place_of(p.pos), [w.brigade.called[place]], {"to": place, "called_in": not on})
		w.events[ev].seen = w.who_sees(p.pos)
		w.go(p, "to_fire", w.places[place].front, 1, {"of": place, "ev": ev}, 10)


func finish(p, a: Dictionary) -> bool:
	if a.k not in ["to_fire", "fight_fire"]: return false
	if a.k == "to_fire":
		var ev: int = w.event("fire_arrives", [p.id], a.of, [a.ev], {})
		w.events[ev].seen = w.who_sees(p.pos)
		a = {"k": "fight_fire", "of": a.of, "ev": ev, "dur": 1}
	var near: Array = w.fires.values()
	if near.is_empty():
		return true
	_rescue(p, a)
	var best = null
	var far := 1 << 30
	for f in near:
		var d: int = (Vector2i(f.at[0], f.at[1]) - p.pos).length_squared()
		if d < far:
			far = d
			best = f
	for id in w.car_fires.keys():          # a car in reach of the hose comes first
		if w.thrown.tiles(w.cars[id]).any(func(t): return (t - p.pos).length_squared() <= HOSE * HOSE):
			w.fire._burnt_car(id)
			p.act = a
			p.next = w.tick + EVERY
			return true
	if far <= HOSE * HOSE:
		w.fires.erase(w.fire.key(Vector2i(best.at[0], best.at[1])))
		w.fire.marks_wet(Vector2i(best.at[0], best.at[1]), p.id, a.ev)
		if not w.fire.on_fire(best.place): w.fire.ended(best, "doused", [a.ev])
		p.act = a
		p.next = w.tick + EVERY
	else:          # move up to the next part of it
		w.go(p, "to_fire", w.places[best.place].front, 1, {"of": best.place, "ev": a.ev}, 10)
		if p.path.is_empty():
			p.act = a
			p.next = w.tick + EVERY
	return true


## Somebody lying inside is carried out to the pavement.
func _rescue(p, a: Dictionary) -> void:
	for q in w.people:
		if q.id == p.id or q.status != "free" or q.act.get("k", "") != "down": continue
		var here: int = w.map.place_of(q.pos)
		if here < 0 or not w.fire.on_fire(here) or (q.pos - p.pos).length_squared() > 4 * HOSE * HOSE: continue
		q.pos = w.places[here].front
		var ev: int = w.event("rescued", [p.id, q.id], here, [a.ev, q.hurt_ev], {})
		w.events[ev].seen = w.who_sees(w.places[here].front)
		q.trail.append([w.tick, -1])
		q.rel[p.id] = q.rel.get(p.id, 0.0) + 30.0
		return
