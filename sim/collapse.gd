extends RefCounted
## What holds a building up, and what happens when too much of it is gone.
## Every floor stands on its outer walls. Brick carries, a window carries a little, a hole carries nothing.
##   walls smashed -> it groans, and whoever is awake inside gets out -> it comes down -> the trapped are dug out
## w.groaning: {place, ev, by, t, at}. w.fallen: {place, places, ev, by, t, state, was, trapped}.
## `place` is the building, `places` that and every flat in it, `was` the tiles as they were: [x, y, tile].
## `trapped` is [{id, left}], with the minutes of digging still to do.
## New homes, jobs, money, clearing and rebuilding belong to ruins.gd.

const MIN := 12
const CARRIES := 0.35                # what a window is worth beside a piece of wall
const HOLDS := 0.6                   # the share of the ground floor's walls that a house needs
const HEAVIER := 0.02                # and how much more for every floor on top
const DIGGERS := 10
const SHIFT := 15                    # minutes one person digs before they look up
const STRONG := 30.0                 # on the strength scale: gets out from under it alone

## Buildings that can fall. The others have steel frames, until the rest of the city can do without them.
const FALLS := ["home", "flats"]

var w


func _init(world) -> void:
	w = world


func _shell(place: int) -> int: return w.map.lots[place].get("tower", place)


## The building and every flat in it.
func parts(shell: int) -> Array:
	var out := [shell]
	for l in w.map.lots:
		if l.get("tower", -1) == shell: out.append(l.id)
	return out


## Where each floor of the building lies on the map, from the ground up.
func floors(shell: int) -> Array:
	for t in w.map.towers:
		if t.place == shell: return range(t.floors).map(func(n): return Rect2i(w.map.on_floor(t, n, Vector2i.ZERO), t.rect.size))
	return [w.map.whole(shell)]


## How much of what carries this floor is still there, from 1 to 0.
func standing(r: Rect2i) -> float:
	var had := 0.0
	var has := 0.0
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			if x > r.position.x and x < r.end.x - 1 and y > r.position.y and y < r.end.y - 1: continue
			var t: int = w.map.tile(Vector2i(x, y))
			if t == w.map.RUBBLE:
				for b in w.smashed:
					if b.n < 0 and b.at[0] == x and b.at[1] == y: had += _carries(b.was)
			else:
				had += _carries(t)
				has += _carries(t)
	return has / maxf(had, 0.01)


func _carries(t: int) -> float: return 1.0 if t == w.map.WALL else CARRIES if t == w.map.WINDOW else 0.0


## How far it is from falling: below 0 it cannot stand.
func spare(shell: int) -> float:
	var all := floors(shell)
	var least := INF
	for n in all.size(): least = minf(least, standing(all[n]) - HOLDS - HEAVIER * (all.size() - 1 - n))
	return least


## A wall has gone. Does the building still stand?
func strain(b: Dictionary, who: int) -> void:
	if b.n >= 0: return
	var shell := _shell(b.place)
	if w.map.lots[shell].kind not in FALLS or is_down(shell) or w.groaning.any(func(g): return g.place == shell) or spare(shell) >= 0.0: return
	var g := {"place": shell, "by": who, "t": w.tick, "at": w.tick + w.rng.randi_range(5, 24), "ev": -1}
	g.ev = w.event("groans", [who], shell, [b.ev], {"floors": floors(shell).size()})
	w.groaning.append(g)
	w.soon.append([g.at, "falls", shell, ""])
	w.soon.sort()
	w.wake = 0
	for p in inside(shell):
		w.events[g.ev].seen.append(p.id)
		if p.status != "free" or w.brawl.busy(p) or _in_a_robbery(p) or p.act.get("k", "") == "down": continue
		if w.asleep(p) and w.rng.randf() > 0.6: continue
		w.stop(p)
		var out: Vector2i = w.habits.fight.flying._street_by(w.places[shell].front)
		w.go(p, "get_out", out, g.at - w.tick + MIN, {"place": shell}, 5)


func is_down(place: int) -> bool: return w.map.fallen.has(_shell(place))


## Everybody alive between its walls, on any floor.
func inside(shell: int) -> Array:
	return w.people.filter(func(p): return p.status not in ["dead", "away", "trapped"] and w.map.place_of(p.pos) >= 0 and _shell(w.map.place_of(p.pos)) == shell)


func _in_a_robbery(p) -> bool: return p.plan >= 0 and w.plans[p.plan].step in ["act", "flee"]


func falls(shell: int) -> void:
	var g: Dictionary = w.groaning.filter(func(q): return q.place == shell)[0]
	var here := inside(shell)
	if here.any(_in_a_robbery):          # it holds that one minute longer
		w.soon.append([w.tick + MIN, "falls", shell, ""])
		w.soon.sort()
		return
	w.groaning.erase(g)
	for f in w.fights.filter(func(q): return q.on):
		if here.any(func(p): return p.id in [f.a, f.b]): w.brawl._end(f, -1, "broken_off")
	here = here.filter(func(p): return p.status != "dead")
	var all := floors(shell)
	var places := parts(shell)
	var why := [g.ev]
	for b in w.smashed:
		if b.place in places and b.n < 0 and b.ev >= 0: why.append(b.ev)
	var ev: int = w.event("collapse", [g.by], shell, why.slice(0, 6), {"floors": all.size(), "inside": here.size(), "walls": why.size() - 1, "died": [], "hurt": [], "trapped": []})
	w.events[ev].seen = w.who_sees(w.habits.fight.flying._street_by(w.places[shell].front))
	var it := {"place": shell, "places": places, "ev": ev, "by": g.by, "t": w.tick, "state": "heap", "was": [], "trapped": []}
	w.fallen.append(it)
	w.smashed = w.smashed.filter(func(b): return b.place not in places)
	w.outside.get("look", {}).get("left", []).assign(w.outside.get("look", {}).get("left", []).filter(func(q): return q not in places))
	it.was = w.map.flatten(shell, all)
	for p in w.people:                   # nobody goes on walking to a door that is not there
		if p not in here and p.status == "free" and (p.path.any(func(c): return not w.map.walkable(c))): w.stop(p)
	for p in here: _caught(p, it, all.size())
	for p in w.people:
		if p.home in places and p.status != "dead": rehome(p, ev)
	w.wake = 0


## One of those inside. A lower floor has more on top of it.
func _caught(p, it: Dictionary, high: int) -> void:
	var d: Dictionary = w.events[it.ev].d
	var up: float = w.powers.state.up.get(p.id, 0.0)
	var over: int = high - 1 - w.map.level(p.pos)
	w.stop(p)
	p.pos = w.habits.fight.flying._street_by(w.map.ground(p.pos))     # where they come out, on whatever legs they have
	p.trail.append([w.tick, -1])
	w.powers.state.up.erase(p.id)
	if up > 0.0 and w.habits.fight.flying.can(p): return
	var dmg := int(minf(w.rng.randf_range(20.0, 85.0) * (1.0 + 0.08 * over) / w.habits.known.tough(p.id), 100.0))
	p.hurt_ev = it.ev
	if p.injury + dmg >= 95.0:
		_dies(p, it)
		if p.status == "dead":
			d.died.append(p.id)
			return
	p.injury = minf(90.0, p.injury + dmg)
	d.hurt.append(p.id)
	if w.brawl.strength(p) >= STRONG or w.rng.randf() > 0.75: return
	d.trapped.append(p.id)
	it.trapped.append({"id": p.id, "left": w.rng.randi_range(30, 90) * (1 + over)})
	if p.status == "free": p.status = "trapped"
	p.act = {"k": "trapped"}
	p.next = w.tick + w.HOUR


func _dies(p, it: Dictionary) -> void:
	var by = w.people[it.by]
	w.death.die(p, by, it.ev, "collapse" if by.id != p.id else "accident", "rubble")
	if p.status == "dead" and p.died_ev >= 0: w.events[p.died_ev].place = it.place


## Until there is a ruins.gd to ask, they move in with whoever they like best that has room.
func rehome(p, ev: int) -> void:
	if w.get("ruins"):
		w.ruins.rehome(p, ev)
		return
	var best := -1
	var most := -INF
	for l in w.places:
		if l.kind != "home" or is_down(l.id): continue
		var there: Array = w.people.filter(func(q): return q.home == l.id and q.status != "dead")
		var warm := 0.0
		for q in there: warm = maxf(warm, p.rel.get(q.id, 0.0))
		var score: float = warm - 25.0 * there.size() - w.map.apart(l.front, w.places[p.home].front) * 0.2
		if score > most:
			most = score
			best = l.id
	if best >= 0:
		p.home = best
		w.event("moves_in", [p.id] + w.people.filter(func(q): return q.home == best and q.id != p.id and q.status == "free").map(func(q): return q.id).slice(0, 1), best, [ev])


# ---- digging

## For anybody free. True if they went to dig.
func decide(p) -> bool:
	for it in w.fallen:
		if it.trapped.is_empty(): continue
		if p.injury >= 25.0 or p.energy < 20.0 or p.hunger > 85.0 or p.age > 75 or p.plan >= 0 or p.hidden: continue
		var knows: bool = p.id in w.events[it.ev].seen or p.role in ["officer", "detective"] or w.map.apart(p.pos, w.places[it.place].front) < 25.0 or it.trapped.any(func(t): return p.rel.get(t.id, 0.0) > 20.0)
		if not knows or w.people.filter(func(q): return q.act.get("k", "") == "dig" and q.act.at == it.ev).size() >= DIGGERS: continue
		# Everybody makes up their mind once.
		var says: Dictionary = it.get_or_add("says", {})
		if not says.has(p.id): says[p.id] = w.rng.randf() < 0.25 + 0.5 * p.loyalty + 0.25 * p.nerve or it.trapped.any(func(t): return p.rel.get(t.id, 0.0) > 20.0)
		if not says[p.id]: continue
		w.go(p, "dig", _beside(w.people[it.trapped[0].id].pos, it), SHIFT * MIN, {"at": it.ev})
		return true
	return false


## A place to kneel at the edge of the heap that no other digger has.
func _beside(at: Vector2i, it: Dictionary) -> Vector2i:
	var heap: Rect2i = w.map.whole(it.place)
	var taken := {}
	for q in w.people:
		if q.act.get("k", "") == "dig" and q.act.at == it.ev: taken[q.path[-1] if not q.path.is_empty() else q.pos] = true
	var best := at
	var least := INF
	for x in range(-3, 4):
		for y in range(-3, 4):
			var c := at + Vector2i(x, y)
			if c == at or taken.has(c) or not w.map.inside(c) or not w.map.walkable(c) or w.map.place_of(c) >= 0 or w.things.car_on(c) >= 0: continue
			var far := Vector2(x, y).length() + 3.0 * Vector2(c - c.clamp(heap.position, heap.end - Vector2i.ONE)).length()
			if far < least and w.map.between(at, c).x == 0:
				least = far
				best = c
	return best


func finish(p, a: Dictionary) -> bool:
	if a.k == "get_out": return true
	if a.k != "dig": return false
	for it in w.fallen:
		if it.ev != a.at or it.trapped.is_empty(): continue
		var t: Dictionary = it.trapped[0]
		t.left -= SHIFT * (1.0 + w.brawl.strength(p) / 15.0)
		p.energy = maxf(p.energy - 3.0, 0.0)
		if t.left <= 0: _out(w.people[t.id], p, it)
	return true


func _out(p, digger, it: Dictionary) -> void:
	it.trapped = it.trapped.filter(func(t): return t.id != p.id)
	if p.status != "trapped": return
	p.status = "free"
	it.out = w.tick
	p.act = {}
	p.next = w.tick + 1
	p.rel[digger.id] = minf(p.rel.get(digger.id, 0.0) + 30.0, 100.0)
	var ev: int = w.event("dug_out", [p.id, digger.id], it.place, [it.ev], {"minutes": (w.tick - it.t) / MIN, "state": int(p.injury)})
	w.events[ev].seen = w.who_sees(p.pos)


## An hour under the rubble.
func wait(p) -> void:
	p.act = {"k": "trapped"}
	p.next = w.tick + w.HOUR
	p.injury += w.rng.randf_range(0.5, 2.5)
	if p.injury < 95.0: return
	for it in w.fallen:
		if not it.trapped.any(func(t): return t.id == p.id): continue
		it.trapped = it.trapped.filter(func(t): return t.id != p.id)
		p.injury = 90.0
		p.status = "free"
		_dies(p, it)
