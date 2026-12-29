extends RefCounted
## Fire in buildings, and what other powers leave behind on them.
## A burning tile has fuel for some half minutes. It takes the tiles beside it, sometimes jumps the gap to the next
## building, and when a wall or window has burned out it is a real hole: smashed, billed, mended and able to bring the
## house down like any other. w.fires: {"x,y": {at, place, left, ev, by, blow}}. w.charred: tiles with nothing left to burn.
## w.marks: {kind, place, at, until, ev, by}: "ice", "wet", "acid". A building whose wiring is burnt out is in w.smashed
## with what "wiring", because it is mended like the rest.
## Cars burn too. w.car_fires: {car id: {left, ev, by, blow}}. A burnt-out car is a wreck like a thrown one, see wrecks.gd.

const MIN := 12
const EVERY := 6                  # ticks between one step of the fire and the next: half a minute
const FUEL := {"floor": 14, "wall": 40, "window": 8, "door": 16}
const TAKES := {"floor": 0.13, "wall": 0.04, "window": 0.09, "door": 0.1}   # the chance, each step, that a burning neighbour lights it
const JUMP := 0.004              # per burning tile and step, across a gap of one or two tiles
const WEATHER := {"clear": 1.0, "heat": 1.5, "fog": 0.7, "rain": 0.45, "storm": 0.35, "snow": 0.45}
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const ACID_TAKES := 2 * MIN
const CAR_FUEL := 40              # steps: a bit over three minutes
const CAR_REACH := 3              # tiles the heat of a fire crosses to reach a car
const CAR_TAKES := 0.02           # per burning tile in reach, each step
const CAR_SPREADS := 0.03         # per burning car, each step, to the wall or car beside it

var w


func _init(world) -> void:
	w = world


func live() -> bool: return not w.fires.is_empty() or not w.car_fires.is_empty() or w.marks.any(func(m): return m.kind == "acid")

func key(c: Vector2i) -> String: return "%d,%d" % [c.x, c.y]

func burning(c: Vector2i) -> bool: return w.fires.has(key(c))

func on_fire(place: int) -> bool: return w.fires.values().any(func(f): return f.place == place)


func material(c: Vector2i) -> String:
	if not w.map.inside(c) or w.map.place_of(c) < 0: return ""
	return {w.map.FLOOR: "floor", w.map.WALL: "wall", w.map.WINDOW: "window", w.map.DOOR: "door"}.get(w.map.tile(c), "")


func _iced(c: Vector2i) -> bool: return marked("ice", c)

func marked(kind: String, c: Vector2i) -> bool:
	return w.marks.any(func(m): return m.kind == kind and absi(m.at[0] - c.x) <= m.r and absi(m.at[1] - c.y) <= m.r)


## A tile catches. Returns false if there is nothing there to burn.
func light(c: Vector2i, by: int, blow: int, ev := -1) -> bool:
	var m := material(c)
	if m == "" or burning(c) or w.charred.has(key(c)) or _iced(c) or marked("wet", c): return false
	var place: int = w.map.place_of(c)
	if w.collapse.is_down(place): return false
	if ev < 0:
		for f in w.fires.values():
			if f.place == place: ev = f.ev
	if ev < 0:
		ev = w.event("fire_starts", [by], place, [blow], {"at": [c.x, c.y]})
		w.events[ev].seen = w.who_sees(c)
		_wake(c, 12)
	w.fires[key(c)] = {"at": [c.x, c.y], "place": place, "left": FUEL[m], "ev": ev, "by": by, "blow": blow, "t": w.tick}
	w.wake = 0
	return true


## Flames or heat from a shot: it catches where it lands, or on the nearest thing beside it.
func ignite(at: Vector2i, by: int, blow: int, strength: float) -> void:
	if w.rng.randf() > 0.25 + strength / 150.0: return
	var car: int = w.things.car_on(at)
	if car >= 0 and light_car(car, by, blow): return
	for c in [at, at + SIDES[0], at + SIDES[1], at + SIDES[2], at + SIDES[3]]:
		if light(c, by, blow): return


## What a shot leaves behind, apart from what it does to whoever it hits.
func shot(effects: Array, id: String, at: Vector2i, strength: float, by: int, blow: int) -> void:
	if "ignite" in effects: ignite(at, by, blow, strength)
	var r: int = 1 + int(strength / 45.0)
	if "freeze" in effects:
		_thaw_fire(at, r, "frozen", blow)
		_mark("ice", at, r, 4 * 720, by, blow)
	if "flood" in effects or "rain" in effects:
		_thaw_fire(at, r + 1, "doused", blow)
		_mark("wet", at, r + 1, 720, by, blow)
	if "quench" in effects: _thaw_fire(at, r + 2, "doused", blow)
	if "shock" in effects: _shock(at, strength, by, blow)
	if "acid" in effects or "acid" in id: _acid(at, by, blow)


func _mark(kind: String, at: Vector2i, r: int, ticks: int, by: int, blow: int) -> void:
	var place: int = w.map.place_of(at)
	for m in w.marks:
		if m.kind == kind and m.at == [at.x, at.y]:
			m.until = w.tick + ticks
			return
	var ev: int = w.event({"ice": "iced", "wet": "soaked", "acid": "acid_bites"}[kind], [by], place, [blow], {"at": [at.x, at.y], "r": r})
	w.events[ev].seen = w.who_sees(at)
	w.marks.append({"kind": kind, "place": place, "at": [at.x, at.y], "r": r, "until": w.tick + ticks, "ev": ev, "by": by, "blow": blow})


## Puts out every flame within r tiles.
func _thaw_fire(at: Vector2i, r: int, how: String, blow: int) -> void:
	var out := {}
	for k in w.fires.keys():
		var f: Dictionary = w.fires[k]
		if absi(f.at[0] - at.x) <= r and absi(f.at[1] - at.y) <= r:
			out[f.place] = f
			w.fires.erase(k)
	for place in out:
		if not on_fire(place): ended(out[place], how, [blow])
	for id in w.car_fires.keys():
		if w.thrown.tiles(w.cars[id]).any(func(t): return absi(t.x - at.x) <= r and absi(t.y - at.y) <= r): _burnt_car(id)


## Electricity: it burns out a building's wiring, and runs through water to whoever stands in it.
func _shock(at: Vector2i, strength: float, by: int, blow: int) -> void:
	var near: int = -1
	for c in [at, at + SIDES[0], at + SIDES[1], at + SIDES[2], at + SIDES[3]]:
		if w.map.inside(c) and w.map.place_of(c) >= 0:
			near = w.map.place_of(c)
			break
	if marked("wet", at):
		var wet: Array = w.marks.filter(func(m): return m.kind == "wet")
		for p in w.people:
			if p.status != "free" or p.id == by or w.map.apart(p.pos, at) > 6.0 or not marked("wet", p.pos): continue
			var dmg := int(strength * w.rng.randf_range(0.2, 0.4))
			var ev: int = w.event("zapped", [p.id, by], w.map.place_of(p.pos), [blow, wet[0].ev], {"dmg": dmg})
			w.events[ev].seen = w.who_sees(p.pos)
			_hurt(p, by, ev, dmg)
	if near >= 0 and w.rng.randf() < 0.2 + strength / 150.0 and w.walls.standing(near, "wiring", -2):
		var l = w.places[near]
		var b := {"what": "wiring", "place": near, "room": "wiring", "n": -2, "at": [l.counter.x, l.counter.y], "was": w.map.tile(l.counter), "ev": -1, "t": w.tick, "part": -1, "try": -1, "alarm": l.alarm}
		l.alarm = false          # dead before anybody is told that it is
		w.smashed.append(b)
		b.ev = w.event("wiring_blown", [by], near, [blow], {"what": "wiring", "at": b.at})
		w.events[b.ev].seen = w.who_sees(at)
		w.court.smashed(b, by, b.ev)
		if w.rng.randf() < strength / 300.0: ignite(l.counter, by, blow, strength)


## Acid eats a hole in the nearest wall, slowly.
func _acid(at: Vector2i, by: int, blow: int) -> void:
	for c in [at, at + SIDES[0], at + SIDES[1], at + SIDES[2], at + SIDES[3]]:
		if material(c) in ["wall", "window", "door"]:
			_mark("acid", c, 0, ACID_TAKES, by, blow)
			return


func _gives_way(c: Vector2i, by: int, blow: int, cause: int, kind: String) -> void:
	var m := material(c)
	if m not in ["wall", "window"]: return
	var place: int = w.map.place_of(c)
	var b: Dictionary = w.walls.smash(m, place, c)
	b.ev = w.event(kind, [by], place, [blow, cause], {"what": m, "at": b.at})
	w.events[b.ev].seen = w.who_sees(c)
	w.court.smashed(b, by, b.ev)
	w.collapse.strain(b, by)


func step() -> void:
	_marks()
	if w.tick % EVERY or w.fires.is_empty() and w.car_fires.is_empty(): return
	_cars()
	if w.fires.is_empty(): return
	var air: float = WEATHER.get(w.sky.kind, 1.0)
	var fresh := []
	var spent := []
	var ended := {}
	for k in w.fires.keys():
		var f: Dictionary = w.fires[k]
		var c := Vector2i(f.at[0], f.at[1])
		for s in SIDES:
			var n: Vector2i = c + s
			var m := material(n)
			if m != "" and w.map.place_of(n) == f.place:
				if w.rng.randf() < TAKES[m] * (air if m != "floor" else sqrt(air)): fresh.append([n, f, f.ev])
		if w.rng.randf() < JUMP * air * air:
			var far: Vector2i = c + SIDES[w.rng.randi_range(0, 3)] * w.rng.randi_range(2, 3)
			if material(far) != "" and w.map.place_of(far) != f.place: fresh.append([far, f, -1])
		f.left -= 1
		if f.left <= 0 or w.sky.kind == "storm" and material(c) != "floor" and w.rng.randf() < 0.05: spent.append(k)
	for x in fresh:
		var f: Dictionary = x[1]
		var was: int = w.events.size()
		if light(x[0], f.by, f.blow, x[2]) and x[2] < 0 and w.events.size() > was:
			w.events[-1].causes.append(f.ev)
	for k in spent:
		if not w.fires.has(k): continue
		var f: Dictionary = w.fires[k]
		var c := Vector2i(f.at[0], f.at[1])
		ended[f.place] = f
		w.fires.erase(k)
		if f.left <= 0:
			w.charred[k] = f.place
			_gives_way(c, f.by, f.blow, f.ev, "burnt")
	for place in ended:
		if w.collapse.is_down(place):
			for k in w.fires.keys():
				if w.fires[k].place == place: w.fires.erase(k)
		if not on_fire(place): ended(ended[place], "rain" if w.sky.kind in ["storm", "rain"] else "burned out", [])
	_stock()
	_heat()


func ended(f: Dictionary, how: String, more: Array) -> void:
	var lost := 0
	for k in w.charred:
		if w.charred[k] == f.place: lost += 1
	var ev: int = w.event("fire_out_in", [f.by], f.place, [f.ev] + more, {"how": how, "tiles": lost})
	w.events[ev].seen = w.who_sees(Vector2i(f.at[0], f.at[1]))


# ---- cars

## A parked car, or one lying where it was thrown, catches.
func light_car(id: int, by: int, blow: int, cause := -1) -> bool:
	var c: Dictionary = w.cars[id]
	if w.car_fires.has(id) or c.has("burnt") or c.owner < 0 or c.driver >= 0 or c.get("kind", "car") != "car" or c.state in ["away", "scrapped"]: return false
	var under: Array = w.thrown.tiles(c)
	if under.is_empty() or under.any(func(t): return marked("wet", t) or marked("ice", t)): return false
	var ev: int = w.event("car_burns", [c.owner], -1, [cause if cause >= 0 else blow], {"car": id, "at": [under[0].x, under[0].y]})
	w.events[ev].seen = w.who_sees(under[0])
	c.state = "burning"          # nobody drives off in it
	w.car_fires[id] = {"left": CAR_FUEL, "ev": ev, "by": by, "blow": blow}
	w.wake = 0
	return true


## Heat crosses the pavement to what is parked there, and a car alight can set the wall or the car beside it going.
func _cars() -> void:
	var air: float = WEATHER.get(w.sky.kind, 1.0)
	var heat := {}           # tile -> a fire close enough to set a car there alight
	for f in w.fires.values():
		for x in range(-CAR_REACH, CAR_REACH + 1):
			for y in range(-CAR_REACH, CAR_REACH + 1):
				heat[Vector2i(f.at[0] + x, f.at[1] + y)] = f
	for id in w.car_fires:
		for t in w.thrown.tiles(w.cars[id]):
			for s in SIDES:
				if not heat.has(t + s): heat[t + s] = w.car_fires[id]
	if not heat.is_empty():
		for c in w.cars:
			if w.car_fires.has(c.id): continue
			for t in w.thrown.tiles(c):
				if not heat.has(t): continue
				var f: Dictionary = heat[t]
				if w.rng.randf() < CAR_TAKES * air: light_car(c.id, f.by, f.blow, f.ev)
				break
	for id in w.car_fires.keys():
		var f: Dictionary = w.car_fires[id]
		var under: Array = w.thrown.tiles(w.cars[id])
		if w.rng.randf() < CAR_SPREADS * air:
			var far: Vector2i = under[w.rng.randi_range(0, under.size() - 1)] + SIDES[w.rng.randi_range(0, 3)] * w.rng.randi_range(1, 2)
			if material(far) != "":
				var was: int = w.events.size()
				if light(far, f.by, f.blow) and w.events.size() > was: w.events[-1].causes.append(f.ev)
		for p in w.people:          # nobody stands that close and stays whole
			if p.status != "free" or p.role in ["firefighter", "fire captain"] or w.map.place_of(p.pos) >= 0: continue
			if not under.any(func(t): return (t - p.pos).length_squared() <= 1): continue
			var ev: int = w.event("scorched", [p.id, f.by], -1, [f.ev], {"dmg": 4})
			w.events[ev].seen = w.who_sees(p.pos)
			_hurt(p, f.by, ev, 4)
		f.left -= 1
		if f.left <= 0 or w.sky.kind in ["rain", "storm"] and w.rng.randf() < 0.08: _burnt_car(id)


## Out, one way or another. What is left is a black shell that the owner has to have taken away.
func _burnt_car(id: int) -> void:
	var f: Dictionary = w.car_fires[id]
	var c: Dictionary = w.cars[id]
	w.car_fires.erase(id)
	if c.driver >= 0 or c.state in ["away", "scrapped"]: return
	if c.spot >= 0:          # it stays where it was parked
		var under: Array = w.thrown.tiles(c)
		var mid: Vector2 = (Vector2(under[0]) + Vector2(under[1]) + Vector2.ONE) * 0.5 * w.TILE_METRES
		var turn := Quaternion(Vector3.UP, (1 - int(c.heading)) * PI / 2)
		c.rest = [mid.x, 0.74, mid.y, turn.x, turn.y, turn.z, turn.w]
		c.lies = [c.pos.x, c.pos.y]
		c.spot = -1
	c.bends = c.get("bends", [])
	c.state = "wrecked"
	c.burnt = true
	c.part = false
	c.bill = -1
	for k in ["found", "job", "tried"]: c.erase(k)
	c.ev = w.event("car_burnt", [c.owner], -1, [f.ev], {"car": id})
	w.events[c.ev].seen = w.who_sees(c.pos)


## Once a fire has taken hold, what is kept in the building goes with it.
func _stock() -> void:
	var count := {}
	for f in w.fires.values(): count[f.place] = count.get(f.place, 0) + 1
	for place in count:
		if count[place] < 12: continue
		var first: Dictionary = w.fires.values().filter(func(f): return f.place == place)[0]
		var l = w.places[place]
		if w.events[first.ev].d.has("lost"): continue
		var things: Array = w.items.filter(func(it): return it.place == place and it.holder < 0 and not it.kind.begins_with("burnt ") and not it.kind.begins_with("paid-for"))
		var food: int = l.food + l.pantry
		for it in things: it.kind = "burnt " + it.kind
		w.food.spoiled += food
		l.food = 0
		l.pantry = 0
		w.events[first.ev].d.lost = things.size()
		var ev: int = w.event("stock_burned", [first.by], place, [first.ev], {"things": things.size(), "food": food})
		w.events[ev].seen = w.events[first.ev].seen.duplicate()


## Heat and smoke. People inside wake and get out; whoever cannot is hurt, and may die.
func _heat() -> void:
	var count := {}
	for f in w.fires.values(): count[f.place] = count.get(f.place, 0) + 1
	for p in w.people:
		if p.status not in ["free", "jailed", "held"]: continue
		var here: int = w.map.place_of(p.pos)
		if not count.has(here): continue
		var room: int = w.map.room_of(p.pos)
		var close := burning(p.pos) or SIDES.any(func(s): return burning(p.pos + s))
		var smoke: int = w.fires.values().filter(func(f): return w.map.room_of(Vector2i(f.at[0], f.at[1])) == room).size()
		var fire: Dictionary = w.fires.values().filter(func(f): return f.place == here)[0]
		var dmg: int = (6 if close else 0) + mini(3, smoke / 6)
		if p.role in ["firefighter", "fire captain"] or p.volunteer and p.act.get("k", "") == "fight_fire": dmg /= 6        # helmet, coat and air
		if w.asleep(p) and p.status == "free" and w.rng.randf() < 0.35:
			w.stop(p)
		if dmg > 0:
			var ev: int = p.hurt_ev
			if ev < 0 or w.events[ev].kind != "scorched" or w.events[ev].causes[0] != fire.ev:
				ev = w.event("scorched", [p.id, fire.by], here, [fire.ev], {"dmg": dmg})
				w.events[ev].seen = w.who_sees(p.pos)
			else:
				w.events[ev].d.dmg += dmg
			_hurt(p, fire.by, ev, dmg)
			if p.status == "dead": continue
		var k: String = p.act.get("k", "")
		if p.status != "free" or w.asleep(p) or w.brawl.busy(p) or p.role in ["firefighter", "fire captain"]: continue
		if k in ["flee_fire", "to_fire", "fight_fire", "down"]: continue
		var out: Vector2i = w.places[here].front
		w.stop(p)
		if p.injury >= 45.0: continue          # too hurt to walk: somebody has to carry them
		var fled: Array = w.events[fire.ev].d.get_or_add("fled", [])
		if p.id not in fled:
			fled.append(p.id)
			w.event("flees_fire", [p.id], here, [fire.ev], {})
		w.go(p, "flee_fire", out, MIN, {}, 8)


## Where a hose has been, nothing catches again for a while.
func marks_wet(c: Vector2i, by: int, cause: int) -> void:
	for m in w.marks:
		if m.kind == "wet" and m.at == [c.x, c.y]: return
	w.marks.append({"kind": "wet", "place": w.map.place_of(c), "at": [c.x, c.y], "r": 0, "until": w.tick + 60 * MIN, "ev": cause, "by": by, "blow": -1})


func _hurt(p, by: int, ev: int, dmg: int) -> void:
	p.injury = minf(95.0, p.injury + dmg)
	p.hurt_ev = ev
	if p.injury >= 90.0:
		w.death.die(p, w.people[by], ev, "blaze", "")
	elif p.injury >= 45.0 and p.status == "free" and p.act.get("k", "") != "down" and not w.brawl.busy(p):
		w.stop(p)
		p.act = {"k": "down", "dur": 1}
		p.next = w.tick + w.rng.randi_range(5, 15) * MIN


func _wake(at: Vector2i, loud: int) -> void:
	for id in w.who_hears(at, loud):
		var p = w.people[id]
		if w.asleep(p) and p.status == "free": w.stop(p)


func _marks() -> void:
	for i in range(w.marks.size() - 1, -1, -1):
		var m: Dictionary = w.marks[i]
		if m.until > w.tick: continue
		w.marks.remove_at(i)
		if m.kind == "acid": _gives_way(Vector2i(m.at[0], m.at[1]), m.by, m.blow, m.ev, "eaten")


## A building that has been mended or rebuilt has something to burn again.
func midnight() -> void:
	for k in w.charred.keys():
		var place: int = w.charred[k]
		if not on_fire(place) and not w.smashed.any(func(b): return b.place == place) and not w.collapse.is_down(place): w.charred.erase(k)


## Whoever lives or works there mends burnt-out wiring like anything else.
func mended(b: Dictionary) -> void:
	if b.what == "wiring": w.places[b.place].alarm = b.alarm


func finish(_p, a: Dictionary) -> bool:
	return a.k == "flee_fire"
