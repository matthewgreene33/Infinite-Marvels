extends RefCounted
## Where the heavy furniture stands. The simulation stops bodies with it and the view draws it, from this one list,
## so nobody goes through a table that is really there.
## It stands in the strip along the walls, which nobody walks on.
## Positions are metres from the middle of the room, with z toward the front door.

const BUILDING_WALL := 0.3     # how far inside the building line a body's middle stops
const BODY := 0.35
const CHAIR := 0.75           # from the middle of a desk that stands against a side wall
const SOFT := ["sofa", "bed", "bunk", "hospital bed", "plant"]


## Everything solid in one room: [{what, at: Vector3, size: Vector3}]. `at` is on the floor under its middle.
static func pieces(kind: String, room: String, w: float, d: float, door_x: float, counter: Vector2) -> Array:
	var out := []
	var hw := w / 2 - 0.2
	var hd := d / 2 - 0.2
	if room == "front": _put(out, "counter", counter.x, counter.y + 1.0, 1.7, 1.05, 0.5)
	match [room, kind]:
		["front", "bank"]:
			for s in [-1.0, 1.0]:
				_put(out, "bench", s * (hw - 0.4), 0.0, 0.7, 0.45, d * 0.5)
				_put(out, "plant", s * (hw - 0.4), hd - 0.6, 0.6, 1.4, 0.6)
		["back", "bank"]:
			for i in 7: _put(out, "deposit boxes", -hw + 0.8 + i * (hw * 2 - 1.6) / 6, -hd + 0.5, 0.95, 1.6, 0.5)
			for s in [-1.0, 1.0]: _put(out, "locker", s * (hw - 0.35), 0.4, 0.5, 1.6, 1.8)
		["back", "police"]:
			_put(out, "bars", 0.0, -hd + 1.55, w - 0.4, 1.9, 0.06)
			for i in 3: _put(out, "bunk", -hw + 1.6 + i * (w - 3.4) / 2, -hd + 0.6, 1.8, 0.5, 0.8)
		["front", "police"]:
			for s in 2: _put(out, "desk", hw - 1.0, -hd * 0.3 + s * 2.6, 1.5, 0.72, 0.75)
			_put(out, "cabinet", -hw + 0.3, 0.0, 0.4, 1.4, 2.4)
		["front", "bar"]:
			for s in [-1.0, 1.0]:
				for z in [-0.35, 0.4]: _put(out, "table", s * (hw - 0.8), z * d, 1.3, 0.75, 2.3)
			_put(out, "back bar", 0.0, -hd + 0.2, w - 2.4, 0.9, 0.35)
		["front", "diner"]:
			for s in [-1.0, 1.0]:
				for z in [-0.35, 0.05, 0.42]: _put(out, "booth", s * (hw - 0.8), z * d, 1.2, 0.8, 1.85)
		["front", "clinic"]:
			for z in [-0.3, 0.3]: _put(out, "hospital bed", hw - 0.6, z * d, 0.9, 0.55, 1.9)
			for z in 4: _put(out, "chair", -hw + 0.4, -hd + 1.0 + z * 1.4, 0.6, 0.55, 0.6)
		["front", "lab"], ["back", "lab"]:
			for z in [-0.28, 0.12]: _put(out, "lab bench", hw - 0.8, z * d, 1.0, 0.9, 2.2)
		["front", "hospital"], ["back", "hospital"]:
			var n := maxi(2, int(w / 4.0))
			for i in n: _put(out, "hospital bed", -hw + 1.2 + i * (w - 2.8) / (n - 1), -hd + 1.2, 0.95, 0.55, 1.9)
			for s in [-1.0, 1.0]:
				for i in 3: _put(out, "chair", s * (hw - 0.4), hd - 0.9 - i * 0.9, 0.6, 0.55, 0.6)
		["front", "newspaper"]:   # the editor and two reporters, and two desks for whoever comes next
			for z in [2.0, 4.0, 6.0]: _put(out, "desk", -hw + 1.1, z - d / 2, 0.75, 0.72, 1.5)      # each beside its own tile, see desks()
			for z in [2.0, 6.0]: _put(out, "desk", hw - 1.1, z - d / 2, 0.75, 0.72, 1.5)
		["front", "office"], ["front", "cityhall"]:
			for s in [-1.0, 1.0]:
				for z in [-0.25, 0.25]: _put(out, "desk", s * (hw - 0.95), z * d, 1.5, 0.72, 0.75)
		["back", "office"]:
			for s in [-1.0, 1.0]:
				for z in [-0.25, 0.25]: _put(out, "desk", s * (hw - 0.95), z * d, 1.5, 0.72, 0.75)
		["back", "newspaper"]:
			_put(out, "press", 0.0, -hd + 0.75, 3.6, 1.5, 1.3)
			for s in [-1.0, 1.0]: _put(out, "shelf", s * (hw - 0.35), 0.0, 0.46, 1.2, d * 0.7)      # for the paper
		["front", "school"]:
			for s in [-1.0, 1.0]:
				for z in [-0.3, 0.0, 0.3]:
					for k in 2: _put(out, "school desk", s * (hw - 0.6 - k * 1.3), z * d, 0.9, 0.6, 0.6)
		["front", "firehouse"]:
			for z in [-0.25, 0.25]: _put(out, "table", -hw + 0.9, z * d, 1.3, 0.75, 2.3)
		["front", "garage"]:
			var s := 1.0 if door_x < 0 else -1.0
			_put(out, "tool chest", -s * (hw - 0.5), 0.4, 0.8, 0.95, 2.4)
		["front", "factory"], ["back", "factory"]:
			for z in ([-0.25, 0.25] if room == "front" else [-0.1]):
				for s in [-1.0, 1.0]: _put(out, "machine", s * (hw - 1.4), z * d, 2.4, 1.1, 1.1)
		["front", "greenhouse"]:
			for s in [-1.0, 1.0]: _put(out, "racks", s * (hw - 0.5), 0.0, 0.75, 1.4, d - 1.6)
		["back", "greenhouse"]: _put(out, "racks", 0.0, -hd + 0.5, w - 2.0, 1.4, 0.75)
		["front", "workshop"]:
			for s in [-1.0, 1.0]: _put(out, "workbench", s * (hw - 0.6), 0.0, 0.9, 0.9, d * 0.55)
		["back", "workshop"]:   # what is waiting to be mended, or to go out
			for s in [-1.0, 1.0]: _put(out, "shelf", s * (hw - 0.35), 0.0, 0.46, 1.2, d * 0.7)
		["front", _]:
			for s in [-1.0, 1.0]: _put(out, "shelf", s * (hw - 0.35), 0.0, 0.46, 1.2, d * 0.8)
			_put(out, "shelf", door_x - w * 0.27, hd - 0.7, 0.46, 1.2, 0.9)
		["home", _]:
			_put(out, "kitchen counter", 0.0, -hd + 0.45, w * 0.55, 0.95, 0.65)
			_put(out, "fridge", hw - 0.5, -hd + 0.5, 0.75, 1.6, 0.75)
			for z in [-0.18, 0.12]: _put(out, "bed", -hw + 0.95, z * d, 1.8, 0.5, 1.5)
			_put(out, "sofa", hw - 0.75, 0.1 * d, 0.9, 1.1, 2.4)
			_put(out, "table", hw - 0.9, -0.2 * d, 1.3, 0.75, 2.3)
	return out


static func _put(out: Array, what: String, x: float, z: float, wide: float, high: float, deep: float) -> void:
	out.append({"what": what, "at": Vector3(x, 0, z), "size": Vector3(wide, high, deep)})


## The same pieces as rectangles on the city's ground, in metres, plus the room itself: {room: Rect2, kind, solid: [{what, n, box}]}.
static func in_room(w, tile: Vector2i) -> Dictionary:
	var place: int = w.map.place_of(tile)
	var l: Dictionary = w.map.lots[place]
	var south: bool = w.map.facing(place) == 2
	var m: float = w.TILE_METRES
	var r := Rect2(Vector2(l.rect.position) * m, Vector2(l.rect.size) * m)
	var room := "home"
	if l.kind != "home":
		# The inner wall runs down the middle of its tile.
		var deep := 3.5 * m
		room = "back" if w.map.room_of(tile) % 2 == 1 else "front"
		var at_top: bool = south == (room == "back")
		var high: float = deep if room == "back" else r.size.y - deep
		r = Rect2(r.position.x, r.position.y if at_top else r.end.y - high, r.size.x, high)
	var mid := r.get_center()
	var way := 1.0 if south else -1.0
	var stands: Vector2 = ((Vector2(l.counter) + Vector2(0.5, 0.5)) * m - mid) * way
	var door_x: float = ((l.door.x + 0.5) * m - mid.x) * way
	var out := []
	var all := pieces(l.kind, room, r.size.x, r.size.y, door_x, stands)
	for n in all.size():
		if not w.walls.standing(place, room, n): continue
		var p: Dictionary = all[n]
		var size := Vector2(p.size.x, p.size.z)
		out.append({"what": p.what, "n": n, "box": Rect2(mid + Vector2(p.at.x, p.at.z) * way - size / 2, size)})
	return {"room": r, "kind": room, "solid": out}


## The desks of a newspaper: [{tile (where its writer stands or sits), chair, desk, n}], the last two in metres on the ground.
static func desks(w, place: int) -> Array:
	var out := []
	var lot: Dictionary = w.map.lots[place]
	var pieces: Array = in_room(w, lot.counter).solid
	if lot.kind == "office": pieces = pieces + in_room(w, lot.safe).solid
	for q in pieces:
		if q.what != "desk": continue
		var mid: Vector2 = q.box.get_center()
		var inward := signf(w.map.lots[place].rect.get_center().x * w.TILE_METRES + 1.0 - mid.x)
		var chair := mid + Vector2(inward * CHAIR, 0)
		var tile := Vector2i(((mid + Vector2(inward * 1.5, 0)) / w.TILE_METRES).floor())
		if w.map.walkable(tile): out.append({"tile": tile, "chair": chair, "desk": mid, "n": q.n})      # not one jammed against a wall
	return out


## Where the printer stands: in front of the press.
static func at_press(w, place: int) -> Vector2i:
	for q in in_room(w, w.map.lots[place].safe).solid:
		if q.what == "press": return Vector2i(((q.box.get_center() + Vector2(0, 2.2 if w.map.facing(place) == 2 else -2.2)) / w.TILE_METRES).floor())
	return Vector2i(-1, -1)      # it is smashed


## Sends a body from `from`, in the room that `tile` is part of, along `dir` for `metres`. Returns how far it gets inside this room and what stops it:
## {metres, what, room, n, at}. `n` is the number of the piece and `at` the tile of the wall. `what` is "" when it is still moving at the end.
static func stop_from(w, tile: Vector2i, from: Vector2, dir: Vector2, metres: float) -> Dictionary:
	var here := in_room(w, tile)
	var best := {"metres": metres, "what": "", "room": here.kind, "n": -1, "at": tile}
	var inner: Rect2 = here.room.grow(-BUILDING_WALL - BODY)
	for i in 2:
		if absf(dir[i]) < 0.001: continue
		var edge: float = inner.end[i] if dir[i] > 0 else inner.position[i]
		var far: float = maxf((edge - from[i]) / dir[i], 0.0)
		if far >= best.metres: continue
		var cell := Vector2i(((from + dir * (far + 0.1)) / float(w.TILE_METRES)).floor())
		if w.map.tile(cell) not in [w.map.WALL, w.map.WINDOW]: continue
		best.merge({"metres": far, "what": "window" if w.map.tile(cell) == w.map.WINDOW else "wall", "n": -1, "at": cell}, true)
	for s in here.solid:
		var far := _enter(from, dir, s.box.grow(BODY))
		if far >= 0.0 and far < best.metres: best.merge({"metres": far, "what": s.what, "n": s.n}, true)
	return best


## Distance at which a ray enters a box, or -1. Somebody already standing against it is not stopped by it.
static func _enter(from: Vector2, dir: Vector2, box: Rect2) -> float:
	if box.has_point(from): return -1.0
	var near := 0.0
	var far := INF
	for i in 2:
		if absf(dir[i]) < 0.001:
			if from[i] < box.position[i] or from[i] > box.end[i]: return -1.0
			continue
		var a: float = (box.position[i] - from[i]) / dir[i]
		var b: float = (box.end[i] - from[i]) / dir[i]
		near = maxf(near, minf(a, b))
		far = minf(far, maxf(a, b))
	return near if near <= far else -1.0
