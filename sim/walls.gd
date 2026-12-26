extends RefCounted
## What has been smashed in the city: walls, windows and furniture. A hole is a real hole: people see, hear and walk through it.
## It stays until somebody who lives or works there buys what it takes off the hardware shelf and mends it in their free time.
##   smashed -> bought at the shop -> mended by hand
## Everything broken is in w.smashed: {what, place, room, n, at, was, ev, t, part, item, try}.
## `n` is the number of a piece in Furniture.pieces for that room, or -1 for a wall. `was` is the tile that stood there.

const MIN := 12
## What it takes, and the price.
const NEEDS := {"wall": ["bricks", 320], "window": ["window glass", 110], "wiring": ["cable", 120], "": ["timber", 90]}
## How hard a body has to hit it, in kg m/s, and how much of that it takes. Brick gives way to a throw of about 20 to 30 on the strength scale.
const HOLDS := {"wall": [1450.0, 500.0], "window": [450.0, 150.0], "table": [600.0, 200.0], "desk": [700.0, 250.0], "school desk": [450.0, 150.0], "chair": [350.0, 100.0],
	"shelf": [650.0, 250.0], "booth": [900.0, 250.0], "bench": [700.0, 250.0], "counter": [1000.0, 400.0], "back bar": [900.0, 350.0], "kitchen counter": [1000.0, 400.0],
	"lab bench": [900.0, 350.0], "sofa": [900.0, 350.0], "bed": [900.0, 350.0], "bunk": [900.0, 350.0], "hospital bed": [700.0, 250.0], "plant": [250.0, 60.0],
	"cabinet": [900.0, 350.0], "locker": [900.0, 350.0], "fridge": [1200.0, 500.0]}

var w


func _init(world) -> void:
	w = world


## Does it give way? Returns how much of the push it takes, or -1 if it holds.
static func gives(what: String, push: float) -> float:
	if not HOLDS.has(what) or push < HOLDS[what][0]: return -1.0
	return HOLDS[what][1]


func standing(place: int, room: String, n: int) -> bool:
	return not w.smashed.any(func(b): return b.place == place and b.n == n and b.room == room)


## Knocks it down. The event that says so comes from told(), once the blow has one of its own.
func smash(what: String, place: int, at: Vector2i, room := "", n := -1) -> Dictionary:
	var b := {"what": what, "place": place, "room": room, "n": n, "at": [at.x, at.y], "was": w.map.tile(at), "ev": -1, "t": w.tick, "part": -1, "try": -1}
	w.smashed.append(b)
	if n < 0: w.map.change(at, w.map.RUBBLE)
	return b


func told(b: Dictionary, who: Array, blow: int, beat: int) -> void:
	b.ev = w.event("smashed", who, b.place, [blow], {"what": b.what, "at": b.at, "beat": beat})
	w.events[b.ev].seen = w.events[blow].seen.duplicate()
	w.court.smashed(b, who[0], b.ev)
	w.collapse.strain(b, who[0])


# ---- putting it right

## Whose job it is: the people who live there, or work there.
func chores(p) -> bool:
	for b in w.smashed:
		if b.place != p.home and b.place != p.job and not p.visitor or not w.fires.is_empty() and w.fire.on_fire(b.place): continue
		if p.visitor and w.map.path(p.pos, _beside(b)).is_empty(): continue
		if b.part >= 0:
			_go_mend(p, b, 90 * MIN)
			return true
		var shop: int = w.nearest("hardware", p.pos)
		if shop < 0 or b.try >= w.day() or p.job == shop and b.place != shop: continue
		if not w.is_open(shop) or w.places[shop].close - w.hour() <= 0.5 or w.balance((_payer(b) if not p.visitor else [["c", 0]])[0]) < _needs(b)[1] + (1500 if p.visitor else 0): continue
		b.try = w.day()
		w.go(p, "get_supplies", w.map.floor_tile(shop, false, w.rng), 15 * MIN, {"ev": b.ev})
		return true
	return false


func _needs(b: Dictionary) -> Array: return NEEDS.get(b.what, NEEDS[""])


## A shop pays out of its own till, the bank for the homes it owns, and the city for the police station.
func _payer(b: Dictionary) -> Array:
	match w.places[b.place].kind:
		"home", "flats": return [["l", w.nearest("bank", w.places[b.place].front)], "bank"]
		"police", "firehouse": return [["c", 0], "city"]
	return [["l", b.place], "till"]


func _which(ev: int) -> Dictionary:
	for b in w.smashed:
		if b.ev == ev: return b
	return {}


func finish(p, a: Dictionary) -> bool:
	if a.k not in ["get_supplies", "mend"]: return false
	var b := _which(a.ev)
	if not b.is_empty():
		if a.k == "mend": _mend(p, b)
		elif b.part < 0: _buy(p, b)
	return true


func _buy(p, b: Dictionary) -> void:
	var shop: int = w.map.place_of(p.pos)
	var from := _payer(b) if not p.visitor else [["c", 0], "city"]
	var need := _needs(b)
	if shop < 0 or w.staff_in(shop).is_empty() or w.balance(from[0]) < need[1]: return
	var it: Dictionary = w.off_shelf(shop, [need[0]])
	if it.is_empty(): return            # sold out, so the hole stays
	w.pay(from[0], ["l", shop], need[1])
	it.owner = ["l", b.place]
	it.kind = "paid-for " + it.kind      # it may lie in the very shop that sold it
	b.part = w.event("got_supplies", [p.id, w.staff_in(shop)[0]], shop, [b.ev], {"label": need[0], "amt": need[1], "payer": from[1], "place": b.place})
	b.item = it.id
	w.court.paid_for(p, b, need[1], from[0])
	w.give(it, -1, b.place, b.part)
	_go_mend(p, b, 90 * MIN)


func _go_mend(p, b: Dictionary, dur: int) -> void:
	w.go(p, "mend", _beside(b), dur, {"ev": b.ev})


## The nearest floor to stand on while working on it.
func _beside(b: Dictionary) -> Vector2i:
	var at := Vector2i(b.at[0], b.at[1])
	var best := at
	var near := 1 << 30
	var lot: Rect2i = w.map.lots[b.place].rect
	for x in range(lot.position.x, lot.end.x):
		for y in range(lot.position.y, lot.end.y):
			var c := Vector2i(x, y)
			var far: int = (c - at).length_squared()
			if far < near and w.map.tile(c) == w.map.FLOOR and (b.n < 0 or w.map.room_of(c) == w.map.room_of(at)):
				near = far
				best = c
	return best


func _mend(p, b: Dictionary) -> void:
	var at := Vector2i(b.at[0], b.at[1])
	if w.map.place_of(p.pos) != b.place: return
	if p.visitor and w.outside.state != "here": return        # time to go home. Somebody who lives here can finish it
	if b.n == -1 and w.people.any(func(q): return q.status != "away" and q.buried < 0 and (q.pos == at or at in q.path)):     # not with somebody in the gap
		_go_mend(p, b, 10 * MIN)
		return
	w.smashed.erase(b)
	if b.n == -1: w.map.change(at, b.was)
	w.fire.mended(b)
	w.items[b.item].kind = w.items[b.item].kind.replace("paid-for", "fitted")
	w.event("mended", [p.id], b.place, [b.part, b.ev], {"what": b.what, "at": b.at, "days": w.day() - w.events[b.ev].t / w.DAY})
