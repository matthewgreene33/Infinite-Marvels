extends RefCounted
## The police cars. Each station has one from the first day. Whoever is on duty takes it out for a round and brings it back,
## and it needs a new battery now and then like any other car: an officer buys it off a shelf and the city pays.
## p.car is the car somebody has at hand, so an officer's own car waits in c.own until the police car is back.

const MIN := 12
const HOUR := 720
const LEGS := 7               # streets to turn into before heading back
const START_WEAR := 130       # what one start takes out of the battery
const SLOW := 8               # tiles a tick: they are looking around

var w


func _init(world) -> void:
	w = world


func hand_out() -> void:
	for l in w.places:
		if l.kind != "police": continue
		var spot: int = w.map.spot_near(l.front, w.things._used())
		if spot < 0: continue
		var c: Dictionary = w.aid.new_car(-1, "white", "police car")
		c.merge({"spot": spot, "pos": w.map.spots[spot].tile, "heading": w.map.spots[spot].heading, "state": "fine", "station": l.id, "user": -1, "own": -1, "wear": w.rng.randi_range(0, 20000)}, true)
		w.cars.append(c)


func _of(station: int) -> Dictionary:
	for c in w.cars:
		if c.get("station", -1) == station: return c
	return {}


## An officer with nothing better to do. False if the car is out, broken or too far away.
func decide(o) -> bool:
	give_back(o)
	var c := _of(o.job)
	if c.is_empty() or c.user >= 0 or c.driver >= 0 or c.spot < 0 or w.brawl.has_mark(o, "arm"): return false
	var kerb: Vector2i = w.map.spots[c.spot].kerb
	if w.map.apart(o.pos, kerb) > 60.0: return false
	if c.state != "fine": return _mend(o, c, kerb)
	if w.sky.kind == "storm" or w.life.shift_ends(o) - w.tick < 40 * MIN: return false
	if c.wear >= w.things.CAR_LIFE:
		c.state = "broken"
		return _mend(o, c, kerb)
	var lane := []
	var at: int = c.spot
	for i in LEGS:
		var to: int = w.map.spots[w.rng.randi_range(0, w.map.spots.size() - 1)].id
		var leg: Array = w.map.drive(at, to) if to != at else []
		if leg.is_empty(): continue
		if not lane.is_empty(): leg.pop_front()          # it is on that tile already
		lane += leg
		at = to
	var back: int = w.map.spot_near(w.places[o.job].front, w.things._used())
	if back < 0 or back == at or lane.is_empty(): return false
	var last: Array = w.map.drive(at, back)
	if last.is_empty(): return false
	last.pop_front()
	lane += last
	var a: Array = w.map.path(o.pos, kerb)
	if a.is_empty() and o.pos != kerb: return false
	o.path = a + lane + [w.map.spots[back].kerb]
	o.act = {"k": "patrol", "dur": MIN, "speed": 3, "car": c.id, "lane": [lane.size() + 1, 1], "deadline": w.tick + a.size() + lane.size() + 30 * MIN}
	o.next = w.tick + 1
	o.worked += a.size() / 3 + lane.size() / SLOW
	c.own = o.car
	c.user = o.id
	c.to = back
	c.wear += START_WEAR
	o.car = c.id
	return true


## Whatever ended the round, they have their own car again and the next officer can take this one.
func give_back(o) -> void:
	if o.car < 0 or w.cars[o.car].get("user", -1) != o.id: return
	var c: Dictionary = w.cars[o.car]
	o.car = c.own
	c.own = -1
	c.user = -1


func _mend(o, c: Dictionary, kerb: Vector2i) -> bool:
	if c.part:
		w.go(o, "fit_battery", kerb, 40 * MIN, {"of": c.id})
		return true
	var shop: int = w.nearest("hardware", o.pos)
	if not w.is_open(shop) or w.places[shop].close - w.hour() < 0.5 or c.get("tried", -1) == w.day(): return false
	c.tried = w.day()
	w.go(o, "fetch_battery", w.map.floor_tile(shop, false, w.rng), 10 * MIN, {"of": c.id})
	return true


func finish(o, a: Dictionary) -> bool:
	if a.k not in ["fetch_battery", "fit_battery"]: return false
	var c: Dictionary = w.cars[a.of]
	if a.k == "fit_battery":
		if c.part and c.state == "broken":
			var old: int = c.get("fitted", -1)
			w.items[c.item].kind = "fitted car battery"
			var it: Dictionary = w.items[old] if old >= 0 else w.new_item("", ["l", c.station], -1, c.station)      # the one it came with
			it.kind = "broken car battery"
			c.fitted = c.item
			c.merge({"part": false, "state": "fine", "wear": 0}, true)
		return true
	var shop: int = w.map.place_of(o.pos)
	var price: int = w.things.PARTS.car[0]
	if c.part or shop < 0 or w.staff_in(shop).is_empty() or w.city < price + 1000: return true
	var it: Dictionary = w.off_shelf(shop, ["car battery"])
	if it.is_empty(): return true
	w.pay(["c", 0], ["l", shop], price)
	it.owner = ["l", c.station]
	w.give(it, -1, c.station)
	c.part = true
	c.item = it.id
	return true
