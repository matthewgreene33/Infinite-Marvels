extends RefCounted
## Loose things a person can snatch up in a fight: stools, bottles, bins, crates.
## The same room of the same city always starts with the same things in the same places, so they need no saving
## until somebody touches one. From then on w.touched keeps where it ended up, or that it is broken for good.

## Harm when it lands, and whether it breaks on them.
const KINDS := {"chair": [7, 15, true], "bar stool": [7, 15, true], "bottle": [5, 12, true], "plate": [3, 8, true], "tin": [3, 9, false],
	"lamp": [5, 12, true], "frying pan": [6, 13, false], "bin lid": [5, 12, false], "crate": [8, 16, true], "plank": [7, 15, true], "tray": [4, 9, false], "toolbox": [8, 16, false], "slab of paving": [14, 26, true]}
## Never something the shop sells: those are real items on its shelf.
const FOUND := {"home": ["chair", "lamp", "frying pan", "plate"], "bar": ["bar stool", "bottle", "bottle", "bar stool"], "diner": ["chair", "plate", "tray", "frying pan"],
	"grocery": ["tin", "crate", "bottle"], "hardware": ["plank", "bin lid", "crate"], "pawnshop": ["chair", "chair", "crate"], "clinic": ["tray", "chair"],
	"bank": ["chair", "lamp"], "police": ["chair", "tray"], "": ["bin lid", "crate", "bottle", "plank"]}
const PATCH := 8        # the street is cut into squares this many tiles wide


## Everything loose within `far` tiles of a spot.
static func near(w, at: Vector2i, far: int) -> Array:
	var out := []
	var room: int = w.map.room_of(at)
	if room >= 0:
		out = in_room(w, room, w.places[w.map.place_of(at)].kind, at)
	else:
		for x in range(floori((at.x - far) / float(PATCH)), floori((at.x + far) / float(PATCH)) + 1):
			for y in range(floori((at.y - far) / float(PATCH)), floori((at.y + far) / float(PATCH)) + 1):
				out.append_array(_in_patch(w, Vector2i(x, y)))
	out = _as_left(w, out)
	return out.filter(func(t): return w.map.room_of(Vector2i(t.at[0], t.at[1])) == room or room < 0 and w.map.room_of(Vector2i(t.at[0], t.at[1])) < 0).filter(func(t): return absi(t.at[0] - at.x) <= far and absi(t.at[1] - at.y) <= far)


## The things as the last fights left them: broken ones are not there, and moved ones are where they landed.
static func _as_left(w, fresh: Array) -> Array:
	var out := fresh.filter(func(t): return not w.touched.has(t.home))
	for home: String in w.touched:
		var t: Dictionary = w.touched[home]
		if not t.gone: out.append({"kind": t.kind, "at": t.at.duplicate(), "by": -1, "gone": false, "home": home})
	return out


## Remembers what a fight did to one of them.
static func leave(w, t: Dictionary) -> void:
	w.touched[t.home] = {"kind": t.kind, "at": t.at.duplicate(), "gone": t.gone}


## `inside` is any tile of the room.
static func in_room(w, room: int, kind: String, inside: Vector2i) -> Array:
	var tiles := []
	var lot: Rect2i = w.map.lots[w.map.place_of(inside)].rect
	for x in range(lot.position.x, lot.end.x):
		for y in range(lot.position.y, lot.end.y):
			var c := Vector2i(x, y)
			if w.map.room_of(c) == room and _floor(w, c): tiles.append(c)
	tiles.sort()
	return _scatter(w, tiles, FOUND.get(kind, FOUND.home), hash([w.seed_used, "room", room]), clampi(tiles.size() / 6, 2, 5))


## A hole in a wall is no place to put things, and does not change where they already are.
static func _floor(w, c: Vector2i) -> bool: return w.map.walkable(c) and w.map.tile(c) != w.map.RUBBLE


static func _in_patch(w, p: Vector2i) -> Array:
	var tiles := []
	for x in PATCH:
		for y in PATCH:
			var c := p * PATCH + Vector2i(x, y)
			if w.map.inside(c) and w.map.walkable(c) and w.map.room_of(c) < 0 and w.map.tile(c) not in [w.map.ROAD, w.map.CROSSING]:
				tiles.append(c)
	return _scatter(w, tiles, FOUND[""], hash([w.seed_used, "street", p.x, p.y]), 2)


static func _scatter(w, tiles: Array, kinds: Array, dice: int, count: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = dice
	var out := []
	# Against a wall if there is one: that is where people put things.
	var edges := tiles.filter(func(c): return not _floor(w, c + Vector2i.LEFT) or not _floor(w, c + Vector2i.RIGHT) or not _floor(w, c + Vector2i.UP) or not _floor(w, c + Vector2i.DOWN))
	if edges.is_empty(): edges = tiles
	for i in count:
		if edges.is_empty(): break
		var c: Vector2i = edges.pop_at(r.randi_range(0, edges.size() - 1))
		out.append({"kind": kinds[r.randi_range(0, kinds.size() - 1)], "at": [c.x, c.y], "by": -1, "gone": false, "home": "%d,%d" % [c.x, c.y]})
	return out
