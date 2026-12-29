extends RefCounted
## What becomes of a car that somebody threw.
##   thrown -> the owner finds it -> the workshop is asked -> the mender works on it where it lies
##          -> bent: on its wheels again, and paid for       -> wrecked: taken apart, and the owner gets the scrap money
## Whoever threw it can be asked for what it cost, see claims.gd. One that nobody comes for is cleared away at the city's expense.
## On the car, besides what thrown_cars.gd leaves there: found (event), job {by, ev, done, city}.

const MIN := 12
const HOUR := 720
const VALUE := 900            # what a car fetches, and what the one in the next town costs
const SCRAP := 120
const CLEARING := 80

var w


func _init(world) -> void:
	w = world


static func lying(c: Dictionary) -> bool:
	return c.has("rest") and c.state in ["bent", "wrecked"]


func _deep(c: Dictionary) -> float:
	return c.bends.reduce(func(t, b): return t + b[6], 0.0)


func _price(c: Dictionary) -> int:
	return snappedi(120 + int(260 * _deep(c)), 10)


func _hours(c: Dictionary) -> int:
	return 3 if c.state == "wrecked" else 1 + ceili(2.5 * _deep(c))


## Somewhere on foot next to it, out of the traffic if there is room.
func _beside(c: Dictionary) -> Vector2i:
	var under: Array = w.thrown.tiles(c)
	var road := Vector2i(-1, -1)
	for reach in range(1, 4):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var t: Vector2i = c.pos + Vector2i(x, y)
				if (reach < 3 or road.x < 0) and maxi(absi(x), absi(y)) == reach and t not in under and w.map.walkable(t) and w.map.place_of(t) < 0:
					if w.map.tile(t) not in [w.map.ROAD, w.map.CROSSING]: return t
					if road.x < 0: road = t
	return road


# ---- the owner

## Enough put by for another car, after losing one.
func can_buy(p) -> bool:
	return p.lost_car >= 0 and p.car < 0 and w.visitors.lot > 0 and p.cash + p.saved >= VALUE + 400 and w.life.open_debts(p).is_empty()


func chores(p) -> bool:
	if p.visitor: return false
	if p.car < 0:
		if not can_buy(p): return false
		if p.cash >= VALUE + 300: return w.guests.day_out(p)
		return w.day() > p.bank_day and w.life._to_bank(p, -mini(p.saved, VALUE + 350 - p.cash))
	var c: Dictionary = w.cars[p.car]
	if not lying(c) or c.owner != p.id or c.has("job"): return false
	if not c.has("found"):
		var at := _beside(c)
		if at.x < 0: return false
		w.go(p, "see_car", at, 5 * MIN, {"of": c.id})
		return true
	return _ask(p, c, false)


func _ask(p, c: Dictionary, city: bool) -> bool:
	var shop: int = w.nearest("workshop", p.pos)
	if shop < 0 or c.get("tried", -1) == w.day(): return false
	c.tried = w.day()
	var open: bool = w.is_open(shop) and w.places[shop].close - w.hour() > 0.5
	w.go(p, "order_car", w.map.floor_tile(shop, false, w.rng) if open else w.places[shop].front, 10 * MIN if open else MIN, {"of": c.id, "city": city, "shop": shop, "note": not open})
	return true


## For an officer: one that has been in the street for a day with nobody to see to it, or for a week whoever it belongs to.
func clear(o) -> bool:
	for c in w.cars:
		if not lying(c) or c.has("job") or w.tick - w.events[c.ev].t < w.DAY: continue
		var v = w.people[c.owner] if c.owner >= 0 else null
		if v == null or v.visitor or v.status == "dead" or w.tick - w.events[c.ev].t > 7 * w.DAY:
			if _ask(o, c, true): return true
	return false


# ---- the mender

## On shift, with a car waiting. The tools come along.
func duty(p) -> bool:
	if p.job < 0 or w.places[p.job].kind != "workshop" or w.goods.shift_left(p) < HOUR or w.sky.kind == "storm": return false
	for c in w.cars:
		if c.has("job") and c.job.by == p.job and lying(c):
			var at := _beside(c)
			if at.x < 0: continue
			w.go(p, "mend_car", at, HOUR, {"of": c.id})
			return true
	return false


func finish(p, a: Dictionary) -> bool:
	if a.k == "park_car": return true
	if a.k not in ["see_car", "order_car", "mend_car"]: return false
	var c: Dictionary = w.cars[a.of]
	if not lying(c): return true
	match a.k:
		"see_car":
			if p.car == c.id and w.map.place_of(p.pos) < 0 and w.map.apart(p.pos, c.pos) <= 10.0:
				c.found = w.event("finds_car", [p.id], -1, [c.ev], {"car": c.id, "state": c.state})
				p.fun = maxf(0.0, p.fun - 30.0)
		"order_car":
			var shop: int = a.shop
			var there: Array = w.staff_in(shop).filter(func(id): return id != p.id)
			if c.has("job") or (w.map.apart(p.pos, w.places[shop].front) > 2.0 if a.note else w.map.place_of(p.pos) != shop or there.is_empty()): return true
			var ev: int = w.event("car_job", [p.id] + ([] if a.note else [there[0]]), shop, [c.get("found", c.ev), c.ev], {"car": c.id, "state": c.state, "amt": _price(c), "city": a.city, "note": a.note})
			c.job = {"by": shop, "ev": ev, "done": 0, "city": a.city}
		"mend_car":
			p.worked += a.dur
			if not c.has("job") or w.map.place_of(p.pos) >= 0 or w.map.apart(p.pos, c.pos) > 10.0: return true
			c.job.done += 1
			if c.job.done >= _hours(c): _done(p, c)
	return true


func _done(p, c: Dictionary) -> void:
	var job: Dictionary = c.job
	var shop: Array = ["l", job.by]
	var v = w.people[c.owner] if c.owner >= 0 else null
	var mine: bool = v != null and v.status != "dead" and not v.visitor and v.car == c.id
	var amt := _price(c)
	var ev := -1
	if c.state == "bent" and mine:
		ev = w.event("car_mended", [p.id, v.id], -1, [job.ev, c.ev], {"car": c.id, "amt": amt, "paid": v.cash >= amt + 40})
		if v.cash >= amt + 40: w.pay(["p", v.id], shop, amt)
		else: w.life.owe(v, "bill", shop, amt, 7, [ev], "the car")
		_whole(c)
		c.state = "fine"
		_put_away(p, c)
	else:
		amt = VALUE
		var got := 0
		if mine: got = w.pay(shop, ["p", v.id], SCRAP)
		amt -= got
		if job.city: w.pay(["c", 0], shop, CLEARING)
		ev = w.event("car_scrapped", [p.id] + ([v.id] if mine else []), -1, [job.ev, c.ev], {"car": c.id, "got": got, "city": job.city})
		_whole(c)
		c.state = "scrapped"
		if mine:
			v.car = -1
			v.lost_car = ev
	if mine: w.court.car_paid(c.id, v, amt, ev)


## Into a space right there, or the mender drives it to the nearest free one, slowly and by the shortest way.
func _put_away(p, c: Dictionary) -> void:
	var spot: int = w.map.spot_near(c.pos, w.things._used())
	var kerb: Vector2i = w.map.spots[spot].kerb
	var from: Vector2i = c.pos if w.map.walkable(c.pos) and w.map.place_of(c.pos) < 0 else p.pos
	var lane: Array = w.map.path(from, kerb) if w.map.apart(c.pos, w.map.spots[spot].tile) > 5.0 else []
	if lane.is_empty():
		w.things._park(c, spot)
		return
	c.own = p.car            # as with a police car: theirs until it is parked
	c.user = p.id
	p.car = c.id
	p.pos = from
	c.merge({"driver": p.id, "pos": from, "spot": -1, "to": spot, "turned": false, "around": [], "waited": 0, "speed": 0}, true)
	p.path = lane + [kerb]
	p.act = {"k": "park_car", "dur": 1, "speed": 3, "car": c.id, "lane": [lane.size() + 1, 1], "deadline": w.tick + lane.size() + 30 * MIN}
	p.next = w.tick + 1


func _whole(c: Dictionary) -> void:
	for k in ["rest", "lies", "bends", "found", "job", "tried", "burnt"]: c.erase(k)
	c.dents = 0
