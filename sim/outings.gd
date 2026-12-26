extends RefCounted
## Why people leave the house when nothing makes them: fresh air, company, and a break from work.
## Air runs down indoors and comes back outside, so somebody cooped up for a day wants out, and somebody
## who has just walked home does not. Rain, wounds, fear and a shift about to start keep them in.

const MIN := 12
const HOUR := 720
const OUTSIDE := ["stroll", "sit_out", "break", "patrol"]
const WANTS_AIR := 78.0       # three hours indoors, with nothing that has to be done
const NEAR := 45              # tiles from one corner of a walk to the next

var w


func _init(world) -> void:
	w = world


## Called whenever somebody's needs are brought up to date.
func breathe(p, hours: float) -> void:
	if p.act.get("k", "") in OUTSIDE: p.air = minf(100.0, p.air + 90.0 * hours)
	elif p.act.get("k", "") != "sleep": p.air = maxf(0.0, p.air - 7.0 * hours)


## A free hour, decent weather, and not enough air lately.
func decide(p) -> bool:
	if w.hour() < 6.5 or w.hour() > 21.5 or w.sky.kind in ["rain", "storm"] or p.injury > 20.0 or p.energy < 25.0 or p.hunger > 50.0 or p.visitor or not p.load.is_empty(): return false
	var left: int = w.life.until_shift(p)
	if left < HOUR: return false
	if p.air > WANTS_AIR and p.fun > 50.0: return false
	var r: float = w.rng.randf()
	if r < 0.3 and w.hour() > 9.0 and w.hour() < 20.0 and left > 2 * HOUR and _call_on(p): return true
	if p.air > WANTS_AIR + 5.0: return false
	if r < 0.5 and w.sky.kind != "snow" and _sit(p, w.rng.randi_range(25, 60) * MIN): return true
	return _walk(p, w.tick + mini(w.rng.randi_range(25, 60) * MIN, left - HOUR / 2))


## One leg of a walk. The next one starts where this one ends.
func _walk(p, until: int) -> bool:
	var to := _shops(p) if w.rng.randf() < 0.5 else _spot(p.pos, false, NEAR)
	if to.x < 0: return false
	w.go(p, "stroll", to, w.rng.randi_range(1, 5) * MIN if w.rng.randf() < 0.3 else 1, {"until": until})
	return true


func _sit(p, dur: int) -> bool:
	var to := _spot(p.pos, true, 2 * NEAR)
	if to.x < 0: return false
	w.go(p, "sit_out", to, dur)
	return true


## The pavement in front of somewhere that is open: that is where the people are.
func _shops(p) -> Vector2i:
	var on: Array = w.places.filter(func(l): return l.kind not in ["home", "police", "bank"] and w.is_open(l.id) and w.map.apart(w.map.ground(p.pos), l.front) < 2 * NEAR)
	if on.is_empty(): return _spot(p.pos, false, NEAR)
	var front: Vector2i = on[w.rng.randi_range(0, on.size() - 1)].front
	for i in 12:
		var c: Vector2i = front + Vector2i(w.rng.randi_range(-7, 7), w.rng.randi_range(-7, 7))
		if w.map.inside(c) and w.map.tile(c) == w.map.OUT: return c
	return front


## A tile outside within reach: any pavement, or the grass of a park. (-1, -1) if there is none.
func _spot(from: Vector2i, park: bool, reach: int) -> Vector2i:
	from = w.map.ground(from)
	for i in 30:
		var c: Vector2i = from + Vector2i(w.rng.randi_range(-reach, reach), w.rng.randi_range(-reach, reach))
		if c.x < 0 or c.y < 0 or c.x >= w.map.W or c.y >= w.map.H or c == from: continue
		var t: int = w.map.tile(c)
		if t == w.map.GRASS or not park and t == w.map.OUT: return c
	return Vector2i(-1, -1)


## Somebody they like, who is at home and up. Nobody knocks on an empty flat on purpose, but they may well be gone by then.
func _call_on(p) -> bool:
	var best := -1
	var warm := 25.0
	for id in p.rel:
		var q = w.people[id]
		if p.rel[id] > warm and q.home != p.home and q.status == "free" and not q.visitor and w.map.place_of(q.pos) == q.home and not w.asleep(q) and p.called.get(id, 0) <= w.day() and w.rng.randf() < 0.6:
			best = id
			warm = p.rel[id]
	if best < 0 or w.above.dreads(p, w.people[best].home): return false
	p.called[best] = w.day() + w.rng.randi_range(2, 5)
	w.go(p, "drop_in", w.map.floor_tile(w.people[best].home, false, w.rng), 1, {"who": best})
	return true


## Somebody else can mind the shop for half an hour.
func lunch(p) -> bool:
	if p.break_day == w.day() or p.air > 60.0 or p.hunger < 25.0 or w.hour() < 11.5 or w.hour() > 14.5 or w.sky.kind in ["rain", "storm"] or w.goods.shift_left(p) < HOUR: return false
	if p.role in ["officer", "detective", "bank guard", "doctor"] or w.staff_in(p.job).filter(func(id): return id != p.id).is_empty(): return false
	p.break_day = w.day()
	var to := _spot(w.places[p.job].front, w.rng.randf() < 0.5, 15)
	if to.x < 0: return false
	w.go(p, "break", to, w.rng.randi_range(15, 25) * MIN)
	return true


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"stroll":
			p.fun = minf(100.0, p.fun + 2.0)
			if a.get("until", 0) > w.tick + 2 * MIN and w.sky.kind not in ["rain", "storm"] and p.energy > 15.0 and p.hunger < 60.0: _walk(p, a.until)
		"sit_out":
			p.fun = minf(100.0, p.fun + 8.0)
			_met(p)
		"break":
			_met(p)
			if w.places[p.home].pantry > 0 and p.hunger > 25.0:         # the lunch they brought
				w.places[p.home].pantry -= 1
				w.goods.eat(1)
				p.hunger = 12.0
		"drop_in":
			var q = w.people[a.who]
			if w.map.place_of(p.pos) != q.home or q.status != "free" or w.map.place_of(q.pos) != q.home: return true      # out
			if w.asleep(q) or w.brawl.busy(q) or q.hidden: return true
			if not a.get("in", false):       # they talk for a while
				if q.act.get("k", "") == "home" and q.path.is_empty(): q.next = maxi(q.next, w.tick + 40 * MIN)
				w.go(p, "drop_in", p.pos, w.rng.randi_range(30, 60) * MIN, {"who": q.id, "in": true})
				return true
			w.talk.mingle(p, q.home)
			for x in [[p, q], [q, p]]:
				x[0].rel[x[1].id] = clampf(x[0].rel.get(x[1].id, 0.0) + w.rng.randf_range(-1.0, 5.0), -100, 100)
				x[0].fun = minf(100.0, x[0].fun + 20.0)
		_: return false
	return true


## Whoever sits nearby is somebody they know a little better now.
func _met(p) -> void:
	for q in w.people:
		if q.id != p.id and q.status == "free" and q.act.get("k", "") in ["sit_out", "break"] and q.path.is_empty() and (q.pos - p.pos).length_squared() <= 25:
			var warm: float = w.rng.randf_range(-1.0, 4.0)
			p.rel[q.id] = clampf(p.rel.get(q.id, 0.0) + warm, -100, 100)
			q.rel[p.id] = clampf(q.rel.get(p.id, 0.0) + warm, -100, 100)
			return
