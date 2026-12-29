extends RefCounted
## What people own and live with: cars, and the heating and pipes at home.
## Nothing here costs money until something real has gone wrong, and paying for it puts it right.
##   wears out in use -> do without -> buy the part off a shelf -> fit it -> used again

const MIN := 12
const HOUR := 720
const DAY := 17280
const PAINT := ["red", "white", "blue", "silver", "green", "black"]
const DRIVES := ["work", "shop", "dine", "home", "eat", "sleep", "treat", "bank_loan", "savings", "browse", "pawn", "buy_part", "drink", "rest", "drop_in"]
const DRIVE_SPEED := 12             # tiles a tick, about 17 km/h: the blocks are short and the streets narrow
const CAR_LIFE := 26000              # tiles a car battery lasts
const HOME_LIFE := {"boiler": 9600, "pipes": 9600}     # hours of use before it gives out
const PARTS := {"car": [480, "the car", "car battery"], "boiler": [420, "the boiler", "boiler valve"], "pipes": [300, "the burst pipe", "copper pipe"]}

var w


func _init(world) -> void:
	w = world


## Four in ten own a car, and most of those who work across town. It starts outside their home.
func hand_out_cars() -> void:
	for p in w.people:
		var far: bool = w.map.size != "small" and p.job >= 0 and w.map.lots[p.job].district != w.map.lots[p.home].district
		if w.rng.randf() < (0.85 if far else 0.4):
			var spot: int = w.map.spot_near(w.places[p.home].front, _used())
			if spot < 0: return
			p.car = w.cars.size()
			w.cars.append({"id": p.car, "owner": p.id, "driver": -1, "spot": spot, "pos": w.map.spots[spot].tile, "heading": w.map.spots[spot].heading, "way": [],
				"state": "fine", "color": PAINT[w.rng.randi_range(0, PAINT.size() - 1)], "ev": -1, "bill": -1, "part": false, "back": -1, "trips": 0, "speed": 0, "stopped": false, "waited": 0, "turned": false, "around": [], "dents": 0, "wear": w.rng.randi_range(0, CAR_LIFE - 1000)})


func _used() -> Dictionary:
	var out := {}
	for c in w.cars:
		out[c.spot if c.driver < 0 else c.to] = true
	return out


## The car standing on this tile, or -1. A parked car covers both tiles of its spot. A moving one covers the tile it is on.
func car_on(c: Vector2i) -> int:
	for q in w.cars:
		if q.driver >= 0:
			if q.pos == c: return q.id
		elif c in w.thrown.tiles(q): return q.id
	return -1


# ---- driving

## Turn a walk into a drive when the car is at hand and the trip is worth it.
## Returns false if they walk. A car that will not start stops the trip altogether.
func drive(p, kind: String, to: Vector2i) -> bool:
	if p.car < 0 or kind not in DRIVES or p.hidden or w.brawl.has_mark(p, "arm"):
		return false
	var c: Dictionary = w.cars[p.car]
	var there: int = w.map.place_of(to)
	if c.state != "fine" or c.driver >= 0 or there < 0:
		return false
	var kerb: Vector2i = w.map.spots[c.spot].kerb
	var walk := _far(p.pos, kerb)
	if walk > 26 or _far(p.pos, to) < (12 if there == p.home else 20) or _far(p.pos, to) < walk + 6:
		return false
	var spot: int = w.map.spot_near(w.places[there].front, _used())
	if spot < 0 or _far(w.map.spots[spot].kerb, to) + walk > _far(p.pos, to):
		return false
	var lane: Array = w.map.drive(c.spot, spot)
	if lane.is_empty():
		return false
	if c.wear >= CAR_LIFE:
		_dead_battery(p, c, kind, kerb)
		return true
	var a: Array = w.map.path(p.pos, kerb)
	var b: Array = w.map.path(w.map.spots[spot].kerb, to)
	p.path = a + lane + b
	p.act.car = c.id
	p.act.lane = [b.size() + lane.size(), b.size()]       # tiles still to go when they get in, and when they get out
	c.to = spot
	return true


func _far(a: Vector2i, b: Vector2i) -> int:
	a = w.map.ground(a)
	b = w.map.ground(b)
	return absi(a.x - b.x) + absi(a.y - b.y)


## One tick of a trip by car: on foot to the kerb, over the road, on foot to the door.
func roll(p, tiles: int) -> void:
	var c: Dictionary = w.cars[p.act.car]
	var left: int = p.path.size()
	c.way = []
	if left > p.act.lane[0]:
		w.walk(p, mini(tiles, left - p.act.lane[0]))
	elif left > p.act.lane[1]:
		if c.driver < 0:
			if c.state != "fine" or c.spot < 0:       # something happened to it while they walked there
				w.stop(p)
				return
			c.driver = p.id
			c.spot = -1
			c.trips += 1
			c.speed = 0
			c.waited = 0
			c.turned = false
			c.around = []
			if c.back >= 0:
				w.event("drives_again", [p.id], w.map.place_of(p.path[-1]), [c.back, c.ev], {"days": w.day() - w.events[c.ev].t / DAY})
				c.back = -1
		var room: int = w.crowd.road_ahead(p, c, left - p.act.lane[1])
		if not p.act.has("car"): return      # they stopped for something and got out of it
		c.speed = mini(w.beat.SLOW if c.has("station") else DRIVE_SPEED, mini(room, p.path.size() - p.act.lane[1]))
		for i in c.speed:
			var n: Vector2i = p.path.pop_front()
			var d: Vector2i = n - p.pos
			if absi(d.x) + absi(d.y) == 1:
				c.heading = (1 if d.x > 0 else 3) if d.x != 0 else (2 if d.y > 0 else 0)
			p.pos = n
			c.pos = n
			if not c.has("station"): c.wear += 1       # a police car wears with every start instead, see beat.gd
			c.way.append(n)
		if p.path.size() <= p.act.lane[1]:
			if c.to < 0: w.aid.out_of_town(p, c)
			else:
				_park(c, c.to)
				p.act.erase("car")
				w.beat.give_back(p)
	else:
		w.walk(p, tiles)


func _park(c: Dictionary, spot: int) -> void:
	c.driver = -1
	c.stopped = false
	c.speed = 0
	c.spot = spot
	c.pos = w.map.spots[spot].tile
	c.heading = w.map.spots[spot].heading


## Something else took over in the middle of a trip. The car goes to the nearest free space.
func get_out(p) -> void:
	if p.car < 0: return
	if w.cars[p.car].driver != p.id:
		w.beat.give_back(p)
		return
	var c: Dictionary = w.cars[p.car]
	_park(c, w.map.spot_near(p.pos, _used()))
	p.pos = w.map.spots[c.spot].kerb
	c.way = []
	w.beat.give_back(p)


func _dead_battery(p, c: Dictionary, kind: String, kerb: Vector2i) -> void:
	c.state = "broken"
	c.part = false
	c.bill = -1
	c.trips = 0
	var late: bool = kind == "work" and w.life.shift_at(p, w.tick + 10 * MIN)
	c.ev = w.event("broke_down", [p.id], w.map.place_of(p.pos), [], {"going": kind, "late": late})
	if late: p.late_ev = c.ev
	w.go(p, "stuck", kerb, w.rng.randi_range(70, 170) * MIN)        # under the bonnet, then on foot


# ---- at home

## Heating and pipes wear out while somebody lives with them. Each gives out in the hour it reaches the end of its life.
func midnight() -> void:
	for l in w.places:
		if l.kind != "home" or not w.people.any(func(p): return p.home == l.id and p.status == "free"):
			continue
		for what in HOME_LIFE:
			var left: int = HOME_LIFE[what] - l.wear.get(what, 0)
			if left <= 24 and l.broken.is_empty(): w.soon.append([w.tick + maxi(1, left) * HOUR - 1, "burst", l.id, what])
			l.wear[what] = l.wear.get(what, 0) + 24
	w.soon.sort()


func strike(t: Array) -> void:
	var l = w.places[t[2]]
	var here: Array = w.people.filter(func(p): return p.home == l.id and p.status == "free").map(func(p): return p.id)
	if here.is_empty() or not l.broken.is_empty(): return
	var ev: int = w.event("burst", here, l.id, [], {"what": t[3], "food": l.pantry if t[3] == "pipes" else 0})
	l.broken = {"what": t[3], "ev": ev, "bill": -1, "part": false}
	if t[3] == "pipes":
		w.food.spoiled += l.pantry
		l.pantry = 0


## How well someone sleeps, in energy an hour.
func rest(p) -> float:
	var r := 12.0
	if w.places[p.home].broken.get("what", "") == "boiler" and w.map.place_of(p.pos) == p.home: r -= 2.5
	return r


# ---- putting it right

## The jobs that wait for free time.
func chores(p) -> bool:
	for t in _broken(p):
		if t.part:
			w.go(p, "fix", w.places[p.home].counter if t.has("what") else w.map.spots[t.spot].kerb, 110 * MIN, {"home": t.has("what")})
			return true
		var shop: int = w.nearest("garage" if not t.has("what") and w.first_of("garage") >= 0 else "hardware", p.pos)
		if w.is_open(shop) and w.places[shop].close - w.hour() > 0.5 and p.job != shop and t.get("try", -1) < w.day():
			t["try"] = w.day()
			w.go(p, "buy_part", w.map.floor_tile(shop, false, w.rng), 15 * MIN, {"home": t.has("what")})
			return true
	return false


func _broken(p) -> Array:
	var out := []
	if p.car >= 0 and w.cars[p.car].state == "broken" and w.cars[p.car].driver < 0: out.append(w.cars[p.car])
	if not w.places[p.home].broken.is_empty(): out.append(w.places[p.home].broken)
	return out


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"stuck", "look_in": pass
		"mourn": w.death.mourned(p, a)
		"buy_part": _buy(p, a)
		"fix": _fix(p, a)
		_: return false
	return true


func _thing(p, home: bool) -> Dictionary:
	for t in _broken(p):
		if t.has("what") == home: return t
	return {}


func _buy(p, a: Dictionary) -> void:
	var t := _thing(p, a.home)
	var shop: int = w.map.place_of(p.pos)
	var staff: Array = w.staff_in(shop) if shop >= 0 else []
	if t.is_empty() or t.part or staff.is_empty():
		return
	var kind: Array = PARTS[t.get("what", "car")]
	var amt: int = kind[0]
	var paid := p.cash >= amt + 60 as bool
	for d in w.debts:          # nobody gets a second part on account before paying for the first
		if d.open and d.who == p.id and d.to == ["l", shop] and not paid:
			return
	var it: Dictionary = w.off_shelf(shop, [kind[2]])
	if it.is_empty():
		return
	it.owner = ["p", p.id]
	w.give(it, -1, p.home)
	t.part = true
	t.item = it.id
	t.bill = w.event("bill", [p.id, staff[0]], shop, [t.ev], {"label": kind[1], "amt": amt, "cash": p.cash, "paid": paid})
	if paid:
		w.pay(["p", p.id], ["l", shop], amt)
	else:
		w.life.owe(p, "bill", ["l", shop], amt, 4, [t.bill], kind[1])
	if not a.home: t.state = "in_repair"
	w.go(p, "fix", w.places[p.home].counter if a.home else w.map.spots[t.spot].kerb, 110 * MIN, {"home": a.home})


func _fix(p, a: Dictionary) -> void:
	if a.home:
		var l = w.places[p.home]
		if l.broken.get("part", false) and w.map.place_of(p.pos) == p.home:
			w.event("fixed", [p.id], p.home, [l.broken.bill, l.broken.ev], {"what": l.broken.what, "days": w.day() - w.events[l.broken.ev].t / DAY})
			l.wear[l.broken.what] = 0
			l.fitted[l.broken.what] = _swap(p, l.broken.item, l.fitted.get(l.broken.what, -1), PARTS[l.broken.what][2])
			l.broken = {}
	elif p.car >= 0 and w.cars[p.car].part and w.cars[p.car].state != "fine":
		var c: Dictionary = w.cars[p.car]
		c.back = w.event("fixed", [p.id], -1, [c.bill, c.ev], {"what": "car", "days": w.day() - w.events[c.ev].t / DAY})
		c.state = "fine"
		c.wear = 0
		c.fitted = _swap(p, c.item, c.get("fitted", -1), "car battery")
		c.part = false


## The new part goes in and the dead one comes out, to be handed in and mended.
func _swap(p, new: int, old: int, kind: String) -> int:
	w.items[new].kind = "fitted " + kind
	var it: Dictionary = w.items[old] if old >= 0 else w.new_item("", ["p", p.id], -1, p.home)     # the one that was there from the start
	it.kind = "broken " + kind
	it.owner = ["p", p.id]
	return new
