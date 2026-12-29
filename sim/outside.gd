extends RefCounted
## Help from outside. It only comes if an officer has counted the damage with their own eyes and phones for it.
## The next town has a few guards to spare and now and then somebody with a power. They are real people with names, there are only so many,
## the drive takes hours, the city pays each of them by the day, and they go home when the work is done, or the money is.
##   damage -> an officer goes round and counts -> phones -> they drive -> they guard and mend -> they leave
## w.outside: {town, hours, people, state, look, last, ev, due, sent, came}

const MIN := 12
const HOUR := 720
const TOWNS := ["Port Hollis", "Marrow Falls", "Ashby Junction", "Greywater", "Stannard", "Pike Harbor", "Lowell Flats"]
const GUARDS := 6
const WAGE := 120             # a day each, from the city budget
const STAY := 5               # days at most
const FRESH := 6              # damage older than this many days is no emergency

var w


func _init(world) -> void:
	w = world


## Drawn apart from the world's own dice, so that knowing the neighbours changes nothing in the city.
func meet() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed_used, "outside"])
	w.outside = {"town": TOWNS[r.randi_range(0, TOWNS.size() - 1)], "hours": r.randi_range(3, 7), "people": [], "state": "none", "look": {}, "last": -99, "ev": -1, "due": 0, "sent": [], "came": -1, "truck": -1, "riding": [], "hero": r.randf() < 0.35}


func limit() -> int:
	return 6 + w.people.size() / 40


# ---- counting and calling

func _fresh() -> Array:
	return w.smashed.filter(func(b): return b.ev >= 0 and w.tick - b.t < FRESH * w.DAY and b.place >= 0)


## For an officer on duty. True if it started an errand.
func survey(o) -> bool:
	var s: Dictionary = w.outside
	if s.state != "none" or w.hour() < 7.0 or w.hour() > 20.0: return false
	if s.look.is_empty():
		if s.last >= w.day() - 1 or _fresh().size() < limit(): return false
		var places := []
		for b in _fresh():
			if b.place not in places: places.append(b.place)
		s.last = w.day()
		s.look = {"by": o.id, "left": places, "found": 0, "evs": []}
	if s.look.by != o.id:
		if w.people[s.look.by].status == "free" and w.life.shift_at(w.people[s.look.by], w.tick): return false
		s.look.by = o.id
	if not s.look.left.is_empty():
		var at: int = s.look.left[0]
		w.go(o, "survey", w.places[at].counter if w.is_open(at) else w.places[at].front, 8 * MIN, {"at": at})
		return true
	if s.look.found < limit():
		s.look = {}
		return false
	w.go(o, "phone", w.places[w.police.desk(o.pos)].counter, 10 * MIN)
	return true


func _count(o, a: Dictionary) -> void:
	var look: Dictionary = w.outside.look
	if look.is_empty(): return
	look.left.erase(a.at)
	for b in _fresh():
		if b.place == a.at and b.ev not in look.evs and (b.n < 0 or w.map.place_of(o.pos) == a.at or w.can_see(o, Vector2i(b.at[0], b.at[1]))):
			look.found += 1
			look.evs.append(b.ev)


func _phone(o) -> void:
	var s: Dictionary = w.outside
	if s.look.is_empty() or s.state != "none": return
	var able: int = GUARDS - s.people.filter(func(id): return w.people[id].status == "dead").size() if not s.people.is_empty() else GUARDS
	var paid: int = (w.city - 1500) / (WAGE * 3)            # three days for each, and the police still have to be paid
	var n: int = clampi(mini(1 + s.look.found / 3, paid), 0, able)
	s.ev = w.event("asked_outside", [o.id], w.map.place_of(o.pos), [s.look.evs[-1], s.look.evs[0]], {"town": s.town, "found": s.look.found, "n": n, "hours": s.hours, "why": "" if n > 0 else "money" if paid <= 0 else "nobody"})
	s.look = {}
	if n <= 0: return
	s.state = "coming"
	s.n = n
	s.due = w.tick + s.hours * HOUR
	w.soon.append([s.due, "outside", 0, ""])
	w.soon.sort()


# ---- there and back

func arrive() -> void:
	var s: Dictionary = w.outside
	if s.people.is_empty(): _call_up()
	s.sent = s.people.filter(func(id): return w.people[id].status == "away").slice(0, s.n + int(s.hero))
	if s.sent.is_empty():
		s.state = "none"
		return
	s.state = "here"
	s.until = w.day() + STAY
	s.riding = s.sent.duplicate()
	var p = w.people[s.sent[0]]
	var gate: Dictionary = w.map.gate()
	p.status = "free"
	p.pos = gate.enter
	p.settled = w.tick
	_fresh_from_home(p)
	var spot: int = w.map.spot_near(w.places[w.police.desk(gate.enter)].front, w.things._used())
	if spot < 0:                    # nowhere to park: they get out at the edge of town
		_unload(p)
		return
	if s.truck < 0:
		s.truck = w.cars.size()
		w.cars.append(new_car(p.id, "green", "army truck"))
	p.car = s.truck
	w.cars[s.truck].riders = s.sent.filter(func(id): return id != p.id)
	come_in(p, w.cars[s.truck], spot)


## A car that belongs out of town. It is nowhere on the map until somebody drives it in.
func new_car(owner: int, paint: String, kind: String) -> Dictionary:
	return {"id": w.cars.size(), "owner": owner, "driver": -1, "spot": -1, "to": -1, "pos": w.map.gate().enter, "heading": 2, "way": [], "state": "away", "color": paint, "kind": kind, "ev": -1, "bill": -1, "part": false, "back": -1,
		"trips": 0, "speed": 0, "stopped": false, "waited": 0, "turned": false, "around": [], "dents": 0, "wear": 0, "riders": []}


## Over the edge of the map and on to a parking space.
func come_in(p, c: Dictionary, spot: int) -> void:
	c.merge({"owner": p.id, "driver": p.id, "state": "fine", "pos": p.pos, "heading": 2, "spot": -1, "to": spot, "turned": false, "around": [], "waited": 0, "speed": 0}, true)
	var lane: Array = w.map.drive_in(spot)
	p.path = lane + [w.map.spots[spot].kerb]
	p.act = {"k": "come_in", "dur": 1, "speed": 3, "car": c.id, "lane": [lane.size() + 1, 1], "deadline": w.tick + lane.size() + 30 * MIN}
	p.next = w.tick + 1


func _fresh_from_home(p) -> void:
	p.settled = w.tick
	p.last_done = w.tick
	p.energy = 80.0
	p.hunger = 25.0
	p.injury = 0.0
	p.next = w.tick + 1
	p.home = w.police.desk(p.pos)


## Everybody out, wherever the truck stands.
func _unload(p) -> void:
	var s: Dictionary = w.outside
	for id in s.riding:
		var q = w.people[id]
		if q.id == p.id: continue
		q.status = "free"
		q.pos = p.pos
		_fresh_from_home(q)
	for id in s.riding: w.people[id].trail = [[w.tick, w.map.place_of(p.pos)]]
	s.riding = []
	if s.truck >= 0: w.cars[s.truck].riders = []
	s.came = w.event("outside_came", s.sent.duplicate(), -1, [s.ev], {"town": s.town, "at": [p.pos.x, p.pos.y], "hero": s.hero and s.people[0] in s.sent})


## Back to the truck one by one. When the last is in, it drives out of town.
func _go_home(p) -> void:
	var s: Dictionary = w.outside
	var c: Dictionary = w.cars[s.truck] if s.truck >= 0 else {}
	if not c.is_empty() and c.state == "fine" and c.driver < 0 and c.spot >= 0:
		if w.people[c.owner].status != "free":
			w.people[c.owner].car = -1
			c.owner = p.id
			p.car = c.id
		var kerb: Vector2i = w.map.spots[c.spot].kerb
		if p.pos == kerb and c.owner != p.id:
			c.riders.append(p.id)
			_away(p)
			return
		if p.pos == kerb and s.sent.any(func(id): return id != p.id and w.people[id].status == "free" and w.people[id].injury < 60.0):
			w.go(p, "go_home", kerb, 2 * MIN)
			return
		if p.pos != kerb and c.owner != p.id:
			w.go(p, "go_home", kerb, 1)
			return
	drive_home(p, c)


## To the car and out of town. On foot if there is no car to drive.
func drive_home(p, c: Dictionary) -> void:
	var out: Vector2i = w.map.gate().leave
	var lane := []
	if not c.is_empty() and c.state == "fine" and c.driver < 0 and c.spot >= 0 and c.owner == p.id:
		var kerb: Vector2i = w.map.spots[c.spot].kerb
		if p.pos != kerb:
			w.go(p, "go_home", kerb, 1)
			return
		lane = w.map.drive_out(w.map._beside(w.map.spots[c.spot]), w.map.spots[c.spot].heading)
	if lane.is_empty():
		if p.pos == out: _away(p)
		else: w.go(p, "go_home", out, 1)
		return
	c.to = -1
	p.path = lane
	p.act = {"k": "drive_out", "dur": 1, "speed": 3, "car": c.id, "lane": [lane.size(), 0], "deadline": w.tick + lane.size() + 30 * MIN}
	p.next = w.tick + 1


func _away(p) -> void:
	p.status = "away"
	p.next = w.NEVER
	p.path = []
	p.act = {"k": "away"}


## The truck has reached the edge of the map.
func out_of_town(p, c: Dictionary) -> void:
	c.driver = -1
	c.spot = -1
	c.state = "away"
	c.stopped = false
	c.speed = 0
	c.way = []
	p.act.erase("car")


## The ones who can be spared. They have nothing with them that was not there before, and no money of the city's yet.
func _call_up() -> void:
	var s: Dictionary = w.outside
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed_used, "guards"])
	var used := {}
	for p in w.people: used[p.name.split(" ")[0]] = true
	for i in GUARDS + int(s.hero):
		var p = w.Person.new()
		p.id = w.people.size()
		p.pro = r.randi_range(0, 1)
		var pool: Array = (w.Setup.MORE[p.pro] + w.Setup.NAMES[p.pro]).filter(func(x): return not used.has(x))
		var first: String = pool[r.randi_range(0, pool.size() - 1)] if not pool.is_empty() else w.Setup._pick(w.Setup.MORE[p.pro], r) + "-" + w.Setup._pick(w.Setup.NAMES[p.pro], r)
		used[first] = true
		p.name = first + " " + w.Setup.LAST[r.randi_range(0, w.Setup.LAST.size() - 1)]
		w.Setup._nature(p, r)
		p.age = r.randi_range(20, 45)
		p.honesty = maxf(p.honesty, 0.5)
		p.nerve = maxf(p.nerve, 0.6)
		p.coat = "green"
		p.role = "officer"            # they work under the police while they are here
		p.visitor = true
		p.status = "away"
		p.pos = w.map.gate().enter
		p.home = w.police.desk(p.pos)
		p.began = "a guard from " + s.town
		p.next = w.NEVER
		w.people.append(p)
		s.people.append(p.id)
		if s.hero and i == 0:
			p.began = "the one people call in %s when nothing else helps" % s.town
			p.coat = "blue"
			var id: String = w.habits.known.pick("protect", 45)
			if id != "": w.habits.known.give(p.id, id, 45, "outside", s.ev)


func _leave(why: String) -> void:
	var s: Dictionary = w.outside
	s.state = "leaving"
	w.event("outside_left", s.sent.filter(func(id): return w.people[id].status == "free"), -1, [s.came], {"town": s.town, "why": why, "days": w.day() - w.events[s.came].t / w.DAY, "lost": s.sent.filter(func(id): return w.people[id].status == "dead")})


## Wages, and whether they are still needed.
func midnight() -> void:
	var s: Dictionary = w.outside
	if s.state == "leaving" and not s.sent.any(func(id): return w.people[id].status == "free"):
		s.state = "none"
		s.last = w.day()
	if s.state != "here": return
	for id in s.sent:
		if w.people[id].status == "free": w.pay(["c", 0], ["p", id], WAGE)
	if not s.sent.any(func(id): return w.people[id].status == "free"): s.state = "leaving"
	elif w.city < 1500: _leave("money")
	elif _fresh().is_empty(): _leave("done" if w.smashed.is_empty() else "quiet")
	elif w.day() >= s.until: _leave("time")


# ---- what they do while they are here

func decide(p) -> bool:
	if p.id not in w.outside.people or p.status != "free": return false
	var s: Dictionary = w.outside
	if p.id in s.riding:                # something stopped them on the way in
		_unload(p)
	if s.state != "here" and p.injury < 60.0:
		_go_home(p)
		if p.status == "free" and p.act.is_empty(): w.go(p, "go_home", p.pos, 2 * MIN)
		return true
	if p.hunger > 55.0:
		var diner: int = w.nearest("diner", p.pos)
		if w.life._serves(p, diner) and w.city >= 22:
			w.go(p, "ration", w.map.floor_tile(diner, false, w.rng), 25 * MIN)
			return true
	var late: bool = w.hour() >= 22.0 or w.hour() < 6.0
	if p.energy < 25.0 or p.injury > 40.0 or late and p.id % 2 == 0 and p.energy < 85.0:
		w.go(p, "sleep", w.places[p.home].safe, clampi(int((100.0 - p.energy) / 12.0 * HOUR), HOUR, 8 * HOUR))
		return true
	if not late and w.walls.chores(p): return true
	var spots: Array = _fresh()
	var at: Vector2i = w.places[spots[p.id % spots.size()].place].front if not spots.is_empty() else w.map.street_tile(w.rng)
	w.go(p, "patrol", at, w.rng.randi_range(20, 50) * MIN)       # stands guard at the damage
	return true


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"survey": _count(p, a)
		"phone": _phone(p)
		"go_home": pass
		"come_in":
			if p.id in w.outside.riding: _unload(p)
		"drive_out":
			_away(p)
			if w.visitors.out.has(p.id): w.guests.gone(p)
			else: w.guests._home_again(p)
		"ration":
			var here: int = w.map.place_of(p.pos)
			if here >= 0 and w.places[here].food > 0 and not w.staff_in(here).is_empty() and w.city >= 22:
				w.pay(["c", 0], ["l", here], 22)
				w.places[here].food -= 1
				w.goods.eat(1)
				p.hunger = 5.0
			else: p.shut[here] = w.tick + HOUR
		_: return false
	return true
