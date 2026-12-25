extends RefCounted
## What has been smashed in the city: walls, windows and furniture. A hole is a real hole. People see, hear and walk through it
## until somebody pays the hardware shop and it is put right.
## Everything broken is in w.broken: {what, place, room, n, at, was, ev, cost, due}.
## `n` is the number of a piece in Furniture.pieces for that room, or -1 for a wall. `was` is the tile that stood there.

const Life := preload("res://sim/life.gd")

const NEVER := 1 << 60
## How hard a body has to hit it, in kg m/s, and how much of that it takes. Brick gives way to a throw of about 25 or 30 on the strength scale.
const HOLDS := {"wall": [1700.0, 650.0], "window": [450.0, 150.0], "table": [600.0, 200.0], "desk": [700.0, 250.0], "school desk": [450.0, 150.0], "chair": [350.0, 100.0],
	"shelf": [650.0, 250.0], "booth": [900.0, 350.0], "bench": [700.0, 250.0], "counter": [1000.0, 400.0], "back bar": [900.0, 350.0], "kitchen counter": [1000.0, 400.0],
	"lab bench": [900.0, 350.0], "sofa": [900.0, 350.0], "bed": [900.0, 350.0], "bunk": [900.0, 350.0], "hospital bed": [700.0, 250.0], "plant": [250.0, 60.0],
	"cabinet": [900.0, 350.0], "locker": [900.0, 350.0], "fridge": [1200.0, 500.0]}
const COST := {"wall": 320, "window": 110, "counter": 180, "kitchen counter": 180, "back bar": 160, "lab bench": 200, "hospital bed": 160, "fridge": 150, "plant": 20, "chair": 30, "school desk": 40}
const OPENS := 9          # the hour repairs are done
const RETRY := 120        # ten minutes, when somebody is standing in the gap

var w


func _init(world) -> void:
	w = world


## Does it give way? Returns how much of the push it takes, or -1 if it holds.
static func gives(what: String, push: float) -> float:
	if not HOLDS.has(what) or push < HOLDS[what][0]: return -1.0
	return HOLDS[what][1]


func standing(place: int, room: String, n: int) -> bool:
	return not w.broken.any(func(b): return b.place == place and b.n == n and b.room == room)


## Knocks it down. The event that says so comes from told(), once the blow has one of its own.
func smash(what: String, place: int, at: Vector2i, room := "", n := -1) -> Dictionary:
	var day_of: int = w.day() + 1
	var b := {"what": what, "place": place, "room": room, "n": n, "at": [at.x, at.y], "was": w.map.tile(at), "ev": -1,
		"cost": COST.get(what, 80), "due": day_of * w.DAY + OPENS * w.HOUR, "t": w.tick}
	w.broken.append(b)
	if n < 0: w.map.change(at, w.map.RUBBLE)
	return b


func told(b: Dictionary, who: Array, blow: int, beat: int) -> void:
	b.ev = w.event("smashed", who, b.place, [blow], {"what": b.what, "at": b.at, "cost": b.cost, "beat": beat})
	w.events[b.ev].seen = w.events[blow].seen.duplicate()


func due() -> int:
	var t := NEVER
	for b in w.broken: t = mini(t, b.due)
	return t


func step() -> void:
	if w.broken.is_empty(): return
	for b in w.broken.duplicate():
		if b.due <= w.tick: _mend(b)


## Shops pay out of the till. The landlord pays for a home, and the town for everything else.
func _mend(b: Dictionary) -> void:
	var at := Vector2i(b.at[0], b.at[1])
	if b.n < 0 and w.people.any(func(p): return p.pos == at or at in p.path):
		b.due = w.tick + RETRY
		return
	var l = w.places[b.place]
	var from: Array = ["l", l.id] if Life.TRADE.has(l.kind) else ["o", 0]
	if w.balance(from) < b.cost:                 # it stays broken until there is money
		b.due += w.DAY
		return
	var shops: Array = w.places.filter(func(q): return q.kind == "hardware")
	var to: Array = ["l", shops[0].id] if not shops.is_empty() else ["o", 0]
	w.pay(from, to, b.cost)
	w.broken.erase(b)
	if b.n < 0: w.map.change(at, b.was)
	w.event("mended", [], b.place, [b.ev], {"what": b.what, "at": b.at, "cost": b.cost, "payer": "till" if from[0] == "l" else "landlord" if l.kind == "home" else "town", "shop": to[1] if to[0] == "l" else -1})
