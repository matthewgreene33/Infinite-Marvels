extends RefCounted
## People from the next town who drive in, spend some of their own money and go home again.
## They are real: each has a name, a car and a purse. What they spend was earned in their own town, whose money is counted
## in w.visitors.cash and can run out. While they are here they see, hear and suffer whatever happens, like anyone else.
## The money comes back the same way: people from here who can afford it drive over there for a day out.
## w.visitors: {cash, people, trips: {id: {stops, had, ev, scared}}}

const MIN := 12
const HOUR := 720
const PURSE := 650            # what the next town has to spend here, for each person in the city
const PAINT := ["red", "white", "blue", "silver", "green", "black"]

var w


func _init(world) -> void:
	w = world


func meet() -> void:
	w.visitors = {"cash": PURSE * w.people.size(), "people": [], "trips": {}, "out": {}, "dead": [], "lot": maxi(3, w.people.size() / 10), "bricks": maxi(20, w.people.size() / 4), "sheets": 60 * w.people.size(), "size": w.people.size() * 6 / 5}
	for i in w.visitors.size: _new_one()          # everyone who will ever come exists from the first day, with what they own


# ---- who comes today

## Fewer come after a week with deaths and smashed walls in it, and more at the weekend.
func midnight() -> void:
	var v: Dictionary = w.visitors
	for id in v.dead: w.soon.append([w.tick + w.rng.randi_range(9, 11) * HOUR, "fetch", 0, ""])
	var locals: int = w.people.filter(func(p): return not p.visitor and p.status != "dead").size()
	var many: float = locals * (0.4 if w.day() % 7 in [5, 6] else 0.25)
	var bad: int = w.smashed.size()
	for i in range(w.events.size() - 1, -1, -1):
		var e: Dictionary = w.events[i]
		if e.t < w.tick - 7 * w.DAY: break
		if e.kind == "death": bad += 4
	many /= 1.0 + bad / 12.0
	for i in int(many + w.rng.randf()):
		var at: float = w.rng.randf_range(16.5, 21.5) if w.rng.randf() < 0.5 else w.rng.randf_range(9.0, 16.5)
		w.soon.append([w.tick + int(at * HOUR), "visit", i, ""])
	w.soon.sort()


func _new_one() -> void:
	var v: Dictionary = w.visitors
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed_used, "visitor", v.people.size()])
	var used := {}
	for p in w.people: used[p.name.split(" ")[0]] = true
	var p = w.Person.new()
	p.id = w.people.size()
	p.pro = r.randi_range(0, 1)
	var pool: Array = (w.Setup.MORE[p.pro] + w.Setup.NAMES[p.pro]).filter(func(x): return not used.has(x))
	var first: String = pool[r.randi_range(0, pool.size() - 1)] if not pool.is_empty() else ""
	while first == "" or used.has(first): first = w.Setup._pick(w.Setup.MORE[p.pro], r) + "-" + w.Setup._pick(w.Setup.NAMES[p.pro], r)
	p.name = first + " " + w.Setup._pick(w.Setup.LAST, r)
	w.Setup._nature(p, r)
	p.visitor = true
	p.status = "away"
	p.act = {"k": "away"}
	p.next = w.NEVER
	p.pos = w.map.gate().enter
	p.home = w.police.desk(p.pos)
	p.began = "lives in " + w.outside.town
	p.car = w.cars.size()
	w.people.append(p)
	v.people.append(p.id)
	var c: Dictionary = w.aid.new_car(p.id, PAINT[r.randi_range(0, 5)], "car")
	w.cars.append(c)
	for i in r.randi_range(0, 2): w.new_item(w.Setup._pick(w.Setup.GOODS.pawnshop, r), ["p", p.id], p.id, -1)


## Somebody sets out. They only come for something that is really to be had now.
func set_out() -> void:
	var v: Dictionary = w.visitors
	if w.sky.kind == "storm" or v.cash < 80: return
	var at_home: Array = v.people.filter(func(id): return w.people[id].status == "away" and w.day() >= w.people[id].out_day and w.cars[w.people[id].car].state == "away")
	var id: int = at_home[w.rng.randi_range(0, at_home.size() - 1)] if not at_home.is_empty() else -1
	if id < 0: return
	var stops := []
	for kind in ["diner", "pawnshop", "hardware", "bar"]:
		var all: Array = w.places.filter(func(l): return l.kind == kind and _good(l.id, kind))
		if not all.is_empty() and w.rng.randf() < {"diner": 0.6, "pawnshop": 0.55, "hardware": 0.25, "bar": 0.7}[kind]: stops.append(all[w.rng.randi_range(0, all.size() - 1)].id)
	if stops.is_empty(): return
	var p = w.people[id]
	var pawn: int = w.nearest("pawnshop", p.pos)
	var sells: bool = w.rng.randf() < 0.4 and not _to_sell(p).is_empty() and w.is_open(pawn) and w.places[pawn].cash > 200
	if sells and pawn not in stops: stops.push_front(pawn)
	var spot: int = w.map.spot_near(w.places[stops[0]].front, w.things._used())
	if spot < 0: return             # nowhere to park, so they drive on
	w.pay(["t", 0], ["p", id], clampi(w.rng.randi_range(120, 320) - p.cash, 0, 320))
	p.out_day = w.day() + w.rng.randi_range(5, 9)       # they have a life over there as well
	p.status = "free"
	p.pos = w.map.gate().enter
	w.aid._fresh_from_home(p)
	p.hunger = w.rng.randf_range(30.0, 60.0)
	p.fun = 40.0
	p.trail = [[w.tick, -1]]
	v.trips[id] = {"sells": sells, "stops": stops, "had": p.cash, "paid": 0, "ev": -1, "scared": false}
	w.aid.come_in(p, w.cars[p.car], spot)


## Open for a while yet, with something to sell. Nobody drives an hour to an empty shelf.
func _good(place: int, kind: String) -> bool:
	if not w.is_open(place): return false
	var l = w.places[place]
	var left: float = l.close - w.hour()
	if left < 0.0: left += 24.0
	if left < 1.0: return false
	if kind in ["diner", "bar"]: return l.food >= 8
	return w.items.filter(func(it): return it.place == place and it.owner == ["l", place] and it.kind in w.Setup.GOODS[kind]).size() >= 3


## Things of their own that a pawnshop would take.
func _to_sell(p) -> Array:
	return w.items.filter(func(it): return it.holder == p.id and it.owner == ["p", p.id] and it.kind in w.Setup.GOODS.pawnshop)


## Somebody died here who lived over there. A person from their town is dropped at the city limits, asks at the clinic,
## and takes the dead home, in the car the dead came in if it still runs.
func fetch() -> void:
	var v: Dictionary = w.visitors
	var able: Array = v.people.filter(func(id): return w.people[id].status == "away" and w.cars[w.people[id].car].state == "away")
	var alone: Array = v.dead.filter(func(id): return not v.trips.values().any(func(t): return t.get("for", -1) == id))
	if alone.is_empty() or able.is_empty(): return            # tomorrow, then
	var p = w.people[able[w.rng.randi_range(0, able.size() - 1)]]
	p.status = "free"
	p.pos = w.map.gate().enter
	w.aid._fresh_from_home(p)
	p.trail = [[w.tick, -1]]
	v.trips[p.id] = {"sells": false, "stops": [], "had": p.cash, "paid": 0, "ev": w.people[alone[0]].died_ev, "scared": false, "own": p.car, "for": alone[0], "asked": false}


func _collect(p) -> void:
	var v: Dictionary = w.visitors
	var id: int = v.trips[p.id]["for"]
	if id not in v.dead: return
	var q = w.people[id]
	v.dead.erase(id)
	w.event("taken_home", [p.id, id], w.map.place_of(p.pos), [q.died_ev], {"town": w.outside.town})
	w.pay(["p", id], ["p", p.id], q.cash)
	q.dirty = 0
	var c: Dictionary = w.cars[q.car] if q.car >= 0 else {}
	if not c.is_empty() and c.get("kind", "car") == "car" and c.state == "fine" and c.driver < 0 and c.spot >= 0 and c.owner == id:
		c.owner = p.id
		p.car = c.id


# ---- while they are here

func decide(p) -> bool:
	if not p.visitor or p.status != "free" or p.id in w.outside.people: return false
	var trip: Dictionary = w.visitors.trips.get(p.id, {})
	if not trip.is_empty():
		if trip.ev < 0:
			trip.ev = w.event("visit", [p.id], -1, [], {"town": w.outside.town, "for": trip.stops.duplicate()})
		if not trip.scared and w.fights.slice(-6).any(func(f): return f.start > trip.ev and (f.get("crowd", {}).get(p.id, ["", 0.0])[0] in ["run", "hide"] or p.id in f.bystanders or p.id in [f.a, f.b])):
			trip.scared = true
			trip.stops.clear()
	if p.injury >= 30.0:
		var clinic: int = w.nearest("clinic", p.pos)
		if p.cash >= 40 and w.is_open(clinic) and not w.staff_in(clinic).is_empty() and p.shut.get(clinic, 0) <= w.tick:
			p.shut[clinic] = w.tick + 12 * HOUR
			w.go(p, "treat", w.map.floor_tile(clinic, false, w.rng), 45 * MIN)
			return true
	if trip.has("own") and not trip.asked and not w.collapse.is_down(w.nearest("clinic", p.pos)) and p.injury < 60.0:
		trip.asked = true
		w.go(p, "fetch_dead", w.map.floor_tile(w.nearest("clinic", p.pos), false, w.rng), 30 * MIN)
		return true
	while not trip.is_empty() and not trip.stops.is_empty():
		var at: int = trip.stops.pop_front()
		var kind: String = w.places[at].kind
		if kind == "pawnshop" and trip.sells and w.is_open(at):
			trip.sells = false
			trip.stops.push_front(at)
			w.go(p, "sell_own", w.map.floor_tile(at, false, w.rng), 10 * MIN)
			return true
		if not _good(at, kind) or p.cash < 40: continue
		match kind:
			"diner": w.go(p, "dine", w.map.floor_tile(at, false, w.rng), 30 * MIN)
			"bar":
				trip.rounds = trip.get("rounds", w.rng.randi_range(1, 3)) - 1
				if trip.rounds > 0: trip.stops.push_front(at)
				w.go(p, "drink", w.map.floor_tile(at, false, w.rng) if w.map.place_of(p.pos) != at else p.pos, w.rng.randi_range(25, 45) * MIN)
			_: w.go(p, "browse", w.map.floor_tile(at, false, w.rng), 15 * MIN, {"spend": mini(p.cash - 35, w.rng.randi_range(40, 140))})
		return true
	w.aid.drive_home(p, w.cars[p.car])
	if p.status == "away": _home_again(p)
	elif p.act.is_empty(): w.go(p, "go_home", p.pos, 2 * MIN)
	return true


## Out of town. What is left in their purse stays theirs.
func _home_again(p) -> void:
	var trip: Dictionary = w.visitors.trips.get(p.id, {})
	if trip.is_empty(): return
	if trip.has("own"):
		p.car = trip.own
		w.visitors.trips.erase(p.id)
		return
	w.event("visit_over", [p.id], -1, [trip.ev], {"town": w.outside.town, "spent": trip.paid, "scared": trip.scared})
	w.visitors.trips.erase(p.id)


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"sell_own":
			var here: int = w.map.place_of(p.pos)
			if here < 0 or w.staff_in(here).is_empty(): return true
			var mine := _to_sell(p)
			var price: int = w.rng.randi_range(25, 55)
			if mine.is_empty() or w.places[here].cash < price + 100: return true
			w.pay(["l", here], ["p", p.id], price)
			mine[0].owner = ["l", here]
			w.give(mine[0], -1, here)
		"fetch_dead":
			var there: int = w.map.place_of(p.pos)
			if there >= 0 and w.places[there].kind == "clinic": _collect(p)
		"day_out": pass
		_: return false
	return true


# ---- the other way round

## A day off, a car that runs and money to spare: a day out in the next town.
func day_out(p, errand := false, what := "bricks") -> bool:
	if p.cash < 350 and not errand or p.dirty > 0 or (not errand and p.fun > 75.0 and not w.wrecks.can_buy(p)) or p.injury > 10.0 or p.plan >= 0 or p.persona >= 0 or not p.load.is_empty(): return false
	if w.hour() < 9.0 or w.hour() > 13.0 or w.sky.kind == "storm" or w.life.until_shift(p) < 8 * HOUR + HOUR / 2 or (not errand and w.day() < p.out_day and not w.wrecks.can_buy(p)) or p.role in ["officer", "detective"]: return false
	var c: Dictionary = w.cars[p.car] if p.car >= 0 else {}
	if errand and (c.is_empty() or c.state != "fine" or c.driver >= 0 or c.spot < 0 or c.owner != p.id): return false
	if c.is_empty() or c.state != "fine" or c.driver >= 0 or c.spot < 0 or c.owner != p.id or c.wear > 25000 and not errand:      # no car: on foot, along the road out
		p.out_day = w.day() + w.rng.randi_range(6, 14)
		w.visitors.out[p.id] = {"spot": -1, "ev": -1}
		w.go(p, "day_out", w.map.gate().leave, 1)
		return true
	p.out_day = w.day() + w.rng.randi_range(3, 7)
	w.visitors.out[p.id] = {"spot": c.spot, "ev": -1, "errand": errand}
	if errand: w.visitors.out[p.id]["for"] = what
	w.go(p, "day_out", w.map.spots[c.spot].kerb, 1)
	return true


## At the car already: over the edge of the map and gone for some hours.
func off_they_go(p) -> bool:
	if not w.visitors.out.has(p.id): return false
	if w.visitors.out[p.id].spot < 0:
		if p.pos != w.map.gate().leave:        # something got in the way
			w.visitors.out.erase(p.id)
			return false
		w.aid._away(p)
		gone(p)
		return true
	var c: Dictionary = w.cars[p.car] if p.car >= 0 else {}
	if c.is_empty() or c.state != "fine" or c.spot < 0 or p.pos != w.map.spots[c.spot].kerb:
		w.visitors.out.erase(p.id)
		return false
	w.aid.drive_home(p, c)
	return true


## They have crossed the edge. What they spend over there is what the people there have to spend here.
func gone(p) -> void:
	if w.wrecks.can_buy(p) and p.cash >= w.wrecks.VALUE + 300:        # the dealer over there has only so many
		w.visitors.lot -= 1
		w.pay(["p", p.id], ["t", 0], w.wrecks.VALUE)
		p.car = w.cars.size()
		w.cars.append(w.aid.new_car(p.id, PAINT[w.rng.randi_range(0, 5)], "car"))
		w.event("bought_car", [p.id], -1, [p.lost_car], {"town": w.outside.town, "amt": w.wrecks.VALUE, "car": p.car})
		p.lost_car = -1
		w.visitors.out[p.id].drove = true
	var errand: bool = w.visitors.out[p.id].get("errand", false)
	var spent: int = 0 if errand else w.pay(["p", p.id], ["t", 0], clampi(p.cash * w.rng.randi_range(30, 60) / 100, 60, 900))
	w.visitors.out[p.id].ev = w.event("day_out", [p.id], -1, [], {"town": w.outside.town, "spent": spent, "on_foot": w.visitors.out[p.id].spot < 0, "errand": errand})
	w.visitors.out[p.id].spent = spent
	var what: String = w.visitors.out[p.id].get("for", "")
	if errand: w.events[w.visitors.out[p.id].ev].d["for"] = what
	if what == "paper":
		var reams: Dictionary = w.paper.shop_over_there(p)
		if not reams.is_empty(): w.visitors.out[p.id].reams = reams.merged({"ev": w.visitors.out[p.id].ev})
	if w.visitors.out[p.id].spot >= 0 and what != "paper":
		var load: Dictionary = w.ruins.shop_over_there(p)
		if not load.is_empty(): w.visitors.out[p.id].bricks = load
	w.soon.append([w.tick + w.rng.randi_range(4, 7) * HOUR, "back", p.id, ""])
	w.soon.sort()


func back(id: int) -> void:
	var p = w.people[id]
	if p.status != "away": return
	var on_foot: bool = w.visitors.out[id].spot < 0 and not w.visitors.out[id].has("drove")
	var load: Dictionary = w.visitors.out[id].get("bricks", {})
	var reams: Dictionary = w.visitors.out[id].get("reams", {})
	w.visitors.out.erase(id)
	p.status = "free"
	if not load.is_empty(): p.bricks = load
	if not reams.is_empty(): p.reams = reams
	p.pos = w.map.gate().enter
	p.settled = w.tick
	p.last_done = w.tick
	p.energy = maxf(20.0, p.energy - 25.0)
	p.hunger = 30.0                # they ate over there
	p.fun = 100.0
	if on_foot:
		p.act = {}
		p.path = []
		p.next = w.tick + 1
		return
	var spot: int = w.map.spot_near(w.places[p.home].front, w.things._used())
	if spot < 0: spot = w.map.spot_near(p.pos, w.things._used())
	if spot < 0:                    # not one free space in the whole city: the car waits outside
		p.next = w.tick + 1
		return
	w.aid.come_in(p, w.cars[p.car], spot)
