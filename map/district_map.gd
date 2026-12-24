extends RefCounted
## The district: tiles, walls, windows, doors, rooms, roads and parked cars.
## The simulation walks and looks through these tiles, and the 3D view draws the same ones.
## Nothing else hard-codes a location. It asks this map.

const COLS := 3
const ROWS := 2
const ROAD_W := 4        # tiles, 2 metres each
const LOTS_W := 24       # tiles of building space along one side of a block
const DEPTH := 8
const BLOCK_W := LOTS_W + 2
const BLOCK_H := DEPTH * 2 + 4
const W := ROAD_W + (BLOCK_W + ROAD_W) * COLS
const H := ROAD_W + (BLOCK_H + ROAD_W) * ROWS
## From ROAD on, tiles are outdoors. SOLID is a parked car or the fountain: it blocks feet, not eyes.
enum { OUT, WALL, WINDOW, DOOR, FLOOR, ROAD, CROSSING, GRASS, SOLID }
const COST := {ROAD: 5.0, GRASS: 1.4}

const BUSINESSES := ["bank", "bar", "police", "grocery", "diner", "clinic", "pawnshop", "hardware"]
const STREETS := ["Alder", "Mercer", "Juniper", "Foundry", "Quarry", "Harbor", "Lantern", "Tanner", "Orchard", "Cooper"]
const THEMES := ["port", "lab_boom", "old_town"]

var tiles := PackedByteArray()
var place_at := PackedInt32Array()   # place id per tile, -1 outdoors
var room_at := PackedInt32Array()    # room id per tile, -1 outdoors
var lots: Array = []                 # what the generator decided, one Dictionary per building
var attempts := 0
var astar: AStarGrid2D


func generate(rng: RandomNumberGenerator, homes: int) -> bool:
	for i in 40:
		attempts = i + 1
		if _try(rng, homes) and problems().is_empty():
			return true
	return false


static func block_rect(i: int) -> Rect2i:
	return Rect2i(ROAD_W + (i % COLS) * (BLOCK_W + ROAD_W), ROAD_W + (i / COLS) * (BLOCK_H + ROAD_W), BLOCK_W, BLOCK_H)


func _try(rng: RandomNumberGenerator, homes: int) -> bool:
	tiles.resize(W * H); tiles.fill(ROAD)
	place_at.resize(W * H); place_at.fill(-1)
	room_at.resize(W * H); room_at.fill(-1)
	lots = []
	astar = null
	var names: Array = STREETS.duplicate()
	_shuffle(names, rng)
	var park := rng.randi_range(0, COLS * ROWS - 1)
	var rows := []   # one entry for each side of a block that buildings can face
	for i in COLS * ROWS:
		var b := block_rect(i)
		_fill(b, OUT)
		_crossings(b)
		if i == park:
			_fill(b.grow(-1), GRASS)
			var c := b.get_center()
			for x in range(b.position.x + 1, b.end.x - 1): _put(x, c.y, OUT)
			for y in range(b.position.y + 1, b.end.y - 1): _put(c.x, y, OUT)
			_fill(Rect2i(c - Vector2i(2, 2), Vector2i(5, 5)), OUT)
			_fill(Rect2i(c - Vector2i(1, 1), Vector2i(3, 3)), SOLID)
		else:
			var r := i / COLS
			rows.append({"x": b.position.x + 1, "y": b.position.y + 1, "front": -1, "street": names[r], "kinds": [], "left": LOTS_W})
			rows.append({"x": b.position.x + 1, "y": b.end.y - 1 - DEPTH, "front": 1, "street": names[r + 1], "kinds": [], "left": LOTS_W})
	# Shops first because they are wide. Each building goes to a random side that still has room.
	var wanted: Array = BUSINESSES.duplicate()
	_shuffle(wanted, rng)
	for i in homes: wanted.append("home")
	for kind in wanted:
		var wide := rng.randi_range(6, 7) if kind == "home" else rng.randi_range(9, 11)
		var fits := rows.filter(func(q): return q.left >= wide)
		if fits.is_empty(): return false
		var row: Dictionary = fits[rng.randi_range(0, fits.size() - 1)]
		row.kinds.append([kind, wide])
		row.left -= wide + 1
	for row in rows:
		_shuffle(row.kinds, rng)
		var x: int = row.x
		var spare: int = row.left + 1
		for k in row.kinds:
			var gap := rng.randi_range(0, spare)
			spare -= gap
			x += gap
			_build(k[0], x, row, k[1], rng)
			x += k[1] + 1
	_park_cars(rng)
	return true


func _put(x: int, y: int, t: int) -> void: tiles[x + y * W] = t

func _fill(r: Rect2i, t: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x): _put(x, y, t)


func _crossings(b: Rect2i) -> void:
	for k in range(1, ROAD_W + 1):
		if b.end.x + ROAD_W < W:
			_put(b.end.x + k - 1, b.position.y, CROSSING)
			_put(b.end.x + k - 1, b.end.y - 1, CROSSING)
		if b.end.y + ROAD_W < H:
			_put(b.position.x, b.end.y + k - 1, CROSSING)
			_put(b.end.x - 1, b.end.y + k - 1, CROSSING)


## A parked car fills two tiles beside the kerb, away from the corners.
func _park_cars(rng: RandomNumberGenerator) -> void:
	for i in COLS * ROWS:
		var b := block_rect(i)
		for y in [b.position.y - 1, b.end.y]:
			for x in range(b.position.x + 3, b.end.x - 4, 3):
				if rng.randf() < 0.34:
					_put(x, y, SOLID); _put(x + 1, y, SOLID)
		for x in [b.position.x - 1, b.end.x]:
			for y in range(b.position.y + 3, b.end.y - 4, 3):
				if rng.randf() < 0.34:
					_put(x, y, SOLID); _put(x, y + 1, SOLID)


func _build(kind: String, x: int, row: Dictionary, w: int, rng: RandomNumberGenerator) -> void:
	var id := lots.size()
	var y: int = row.y
	for ty in range(y, y + DEPTH):
		for tx in range(x, x + w):
			var edge := tx == x or tx == x + w - 1 or ty == y or ty == y + DEPTH - 1
			tiles[tx + ty * W] = WALL if edge else FLOOR
			place_at[tx + ty * W] = id
			room_at[tx + ty * W] = id * 2
	var fy: int = y + DEPTH - 1 if row.front == 1 else y
	var back: int = y + 1 if row.front == 1 else y + DEPTH - 2
	var door := Vector2i(rng.randi_range(x + 2, x + w - 3) if kind == "home" else x + w / 2, fy)
	for tx in range(x + 1, x + w - 1):
		if absi(tx - door.x) >= 2 and rng.randf() < 0.6:
			tiles[tx + fy * W] = WINDOW
	tiles[door.x + door.y * W] = DOOR
	var lot := {"id": id, "kind": kind, "rect": Rect2i(x, y, w, DEPTH), "door": door,
		"front": door + Vector2i(0, row.front),
		"address": "%d %s Street" % [x * 2 + (1 if row.front == 1 else 2), row.street]}
	if kind != "home":
		# A wall splits the shop floor from a back room that holds the safe (or the cells).
		var wy: int = back + 2 * int(row.front)
		for tx in range(x + 1, x + w - 1):
			tiles[tx + wy * W] = WALL
		tiles[rng.randi_range(x + 1, x + w - 2) + wy * W] = DOOR
		for k in 2:
			for tx in range(x + 1, x + w - 1):
				room_at[tx + (back + k * int(row.front)) * W] = id * 2 + 1
		lot.safe = Vector2i(rng.randi_range(x + 1, x + w - 2), back)
		lot.counter = Vector2i(rng.randi_range(x + 1, x + w - 2), wy + int(row.front))
	else:
		lot.safe = Vector2i(rng.randi_range(x + 1, x + w - 2), back)
		lot.counter = lot.safe
	lots.append(lot)


## Every fault that would make this district unplayable. Run after everything is placed, cars included.
func problems() -> Array:
	var out := []
	var have := {}
	for l in lots:
		have[l.kind] = true
	for k in BUSINESSES + ["home"]:
		if not have.has(k):
			out.append("no " + k)
	if lots.is_empty(): return out
	var seen := PackedByteArray()
	seen.resize(W * H)
	var start: Vector2i = block_rect(0).position
	var stack: Array = [start]
	seen[start.x + start.y * W] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if walkable(n) and seen[n.x + n.y * W] == 0:
				seen[n.x + n.y * W] = 1
				stack.append(n)
	for i in W * H:
		if seen[i] == 0 and walkable(Vector2i(i % W, i / W)):
			out.append("nobody can reach tile %d, %d%s" % [i % W, i / W, " in place %d" % place_at[i] if place_at[i] >= 0 else ""])
			break
	for l in lots:
		if not walkable(l.safe) or not walkable(l.counter) or tile(l.front) != OUT:
			out.append("bad spot in place %d" % l.id)
		var r: Rect2i = l.rect
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if place_at[x + y * W] != l.id:
					out.append("place %d overlaps another" % l.id)
					return out
	return out


func tile(c: Vector2i) -> int:
	return tiles[c.x + c.y * W]


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


func _blocked(t: int) -> bool: return t == WALL or t == WINDOW or t == SOLID


func walkable(c: Vector2i) -> bool:
	return inside(c) and not _blocked(tiles[c.x + c.y * W])


func place_of(c: Vector2i) -> int:
	return place_at[c.x + c.y * W]


func room_of(c: Vector2i) -> int:
	return room_at[c.x + c.y * W]


## The way on foot. Pavements and crossings are cheap, roads are not, so people mostly cross where they should.
func path(a: Vector2i, b: Vector2i) -> Array:
	if astar == null:
		astar = AStarGrid2D.new()
		astar.region = Rect2i(0, 0, W, H)
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.update()
		for i in W * H:
			var c := Vector2i(i % W, i / W)
			if _blocked(tiles[i]): astar.set_point_solid(c)
			elif COST.has(int(tiles[i])): astar.set_point_weight_scale(c, COST[int(tiles[i])])
	var p: Array = astar.get_id_path(a, b)
	p.pop_front()
	return p


## Walks the straight line between two tiles. Returns how many walls and closed doors
## stand between them, and how many of those are only glass.
func between(a: Vector2i, b: Vector2i) -> Vector2i:
	var walls := 0
	var glass := 0
	var d := (b - a).abs()
	var s := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var err := d.x - d.y
	var c := a
	while c != b:
		var e2 := 2 * err
		if e2 > -d.y:
			err -= d.y
			c.x += s.x
		if e2 < d.x:
			err += d.x
			c.y += s.y
		if c == b:
			break
		match tiles[c.x + c.y * W]:
			WALL, DOOR: walls += 1
			WINDOW: glass += 1
	return Vector2i(walls, glass)


func floor_tile(place: int, back: bool, rng: RandomNumberGenerator) -> Vector2i:
	var r: Rect2i = lots[place].rect
	for i in 60:
		var c := Vector2i(rng.randi_range(r.position.x + 1, r.end.x - 2), rng.randi_range(r.position.y + 1, r.end.y - 2))
		if tile(c) == FLOOR and (room_of(c) % 2 == 1) == back:
			return c
	return lots[place].safe if back else lots[place].counter


## Somewhere to stroll or patrol: a pavement, an alley or the park, never the middle of a road.
func street_tile(rng: RandomNumberGenerator) -> Vector2i:
	while true:
		var c := Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1))
		if tile(c) in [OUT, GRASS]:
			return c
	return Vector2i.ZERO


# ---- the shape the 3D view draws. Metres, x east and z south.

## Everything here is read from the tiles, or is decoration that nobody can touch:
## trees and lamps stand on tile corners, and upper floors are only a facade.
func to_im_map(places: Array, seed_used: int) -> Dictionary:
	var M := 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_used, "decoration"])
	var theme: String = THEMES[posmod(seed_used, 3)]
	var out := {"format": "im-map", "version": 1, "seed": seed_used, "theme": theme, "size": [W * M, H * M], "floor_height": Geo.FLOOR_H,
		"blocks": [], "roads": [], "water": [], "places": [], "rooms": [], "doors": [], "nodes": [], "edges": [], "props": [],
		"tiles": {"w": W, "h": H, "metres": M, "data": Array(tiles), "key": ["outside", "wall", "window", "door", "floor", "road", "crossing", "grass", "solid"]}}
	if theme == "port":
		out.water = [0.0, H * M, W * M, 26.0]
		out.size[1] += 26.0
	for i in COLS + 1: out.roads.append({"rect": [i * (BLOCK_W + ROAD_W) * M, 0.0, ROAD_W * M, H * M]})
	for i in ROWS + 1: out.roads.append({"rect": [0.0, i * (BLOCK_H + ROAD_W) * M, W * M, ROAD_W * M]})
	for i in COLS * ROWS:
		var b := block_rect(i)
		var park := tile(b.position + Vector2i(1, 1)) == GRASS
		out.blocks.append({"rect": [b.position.x * M, b.position.y * M, b.size.x * M, b.size.y * M], "kind": "park" if park else "built"})
	for l in lots: _place_out(l, places, out, M, rng)
	_props_out(out, M, rng)
	return out


func _place_out(l: Dictionary, places: Array, out: Dictionary, M: float, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = l.rect
	var south: bool = l.front.y > l.door.y
	var shop: bool = l.kind != "home"
	var points := {}
	for spot in [["front", l.front], ["door", l.door], ["counter", l.counter], ["safe", l.safe]]:
		points[spot[0]] = out.nodes.size()
		out.nodes.append({"id": out.nodes.size(), "kind": spot[0], "pos": [(spot[1].x + 0.5) * M, (spot[1].y + 0.5) * M], "floor": 0, "place": -1 if spot[0] == "front" else l.id, "room": room_of(spot[1])})
	var style: String = l.kind
	var floors := 2
	if l.kind == "home":
		style = "flats" if rng.randf() < 0.42 else "house"
		floors = rng.randi_range(3, 7) if style == "flats" else rng.randi_range(1, 2)
	elif l.kind == "police": floors = 3
	elif l.kind in ["grocery", "hardware", "diner"]: floors = rng.randi_range(1, 3)
	# Windows on the ground floor are the simulation's own. Those above are facade.
	var windows := []
	var wide := r.size.x
	for i in wide:
		var tx := r.position.x + i if south else r.end.x - 1 - i
		if tile(Vector2i(tx, l.door.y)) == WINDOW: windows.append({"side": 0, "floor": 0, "bay": i, "width": 1.3, "room": l.id * 2, "pos": [(tx + 0.5) * M, (l.door.y + 0.5) * M]})
	for f in range(1, floors):
		for side in 4:
			for i in wide if side % 2 == 0 else DEPTH:
				if i % 2 == (1 if side % 2 == 0 else 0) and (side != 0 or i < wide): windows.append({"side": side, "floor": f, "bay": i, "width": 1.3, "room": -1})
	var ids := [l.id * 2, l.id * 2 + 1] if shop else [l.id * 2]
	out.places.append({"id": l.id, "kind": l.kind, "group": "home" if not shop else (l.kind if l.kind in ["bank", "bar", "police"] else "shop"), "style": style,
		"name": places[l.id].name if l.id < places.size() else l.address, "address": l.address,
		"rect": [r.position.x * M, r.position.y * M, r.size.x * M, r.size.y * M], "floors": floors, "facing": 2 if south else 0,
		"door_node": points.front, "door_x": ((l.door.x + 0.5) - (r.position.x + r.size.x / 2.0)) * M * (1 if south else -1),
		"points": points, "windows": windows, "rooms": ids})
	# Outer walls stand on the building line. The inner wall runs down the middle of its tile.
	var deep := 3.5 if shop else 0.0
	var fy: float = r.position.y + deep if south else float(r.position.y)
	out.rooms.append({"id": l.id * 2, "place": l.id, "kind": "front" if shop else "home", "floor": 0, "rect": [r.position.x * M, fy * M, r.size.x * M, (r.size.y - deep) * M], "node": points.counter})
	if shop:
		out.rooms.append({"id": l.id * 2 + 1, "place": l.id, "kind": "back", "floor": 0, "rect": [r.position.x * M, (r.position.y if south else r.end.y - deep) * M, r.size.x * M, deep * M], "node": points.safe})
	out.doors.append({"a": l.id * 2, "b": -1, "floor": 0, "kind": "door", "pos": [(l.door.x + 0.5) * M, (r.end.y if south else r.position.y) * M]})
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if tile(Vector2i(x, y)) == DOOR and Vector2i(x, y) != l.door:
				out.doors.append({"a": l.id * 2, "b": l.id * 2 + 1, "floor": 0, "kind": "door", "pos": [(x + 0.5) * M, (y + 0.5) * M]})


func _props_out(out: Dictionary, M: float, rng: RandomNumberGenerator) -> void:
	var add := func(kind: String, x: float, y: float, facing: int) -> void:
		out.props.append({"kind": kind, "pos": [x * M, y * M], "facing": facing, "variant": rng.randi_range(0, 999)})
	# Cars exactly where the solid tiles are.
	for y in H:
		for x in W:
			if tile(Vector2i(x, y)) != SOLID or place_at[x + y * W] >= 0: continue
			var kerb := tile(Vector2i(x, y - 1)) in [ROAD, OUT] if y > 0 else true
			if inside(Vector2i(x + 1, y)) and tile(Vector2i(x + 1, y)) == SOLID and tile(Vector2i(x - 1, y)) != SOLID and kerb and tile(Vector2i(x, y + 1)) != SOLID:
				add.call("car", x + 1.0, y + 0.5, 0 if rng.randf() < 0.5 else 2)
			elif inside(Vector2i(x, y + 1)) and tile(Vector2i(x, y + 1)) == SOLID and tile(Vector2i(x, y - 1)) != SOLID and tile(Vector2i(x + 1, y)) != SOLID and tile(Vector2i(x - 1, y)) != SOLID:
				add.call("car", x + 0.5, y + 1.0, 1 if rng.randf() < 0.5 else 3)
	for i in COLS * ROWS:
		var b := block_rect(i)
		var park := tile(b.position + Vector2i(1, 1)) == GRASS
		# Trees and lamps along the kerb, on tile corners.
		for side in 4:
			var length := b.size.x if side % 2 == 0 else b.size.y
			var k := 0
			for at in range(3, length - 2, 4):
				var lamp := k % 2 == 0
				k += 1
				var kind: String = "lamp" if lamp else ("tree" if rng.randf() < 0.8 else ["hydrant", "bin"][rng.randi_range(0, 1)])
				var inset := 0.12
				if side % 2 == 0 and not lamp:   # keep trees from hiding front doors
					var x: int = b.position.x + at
					var hides := false
					for l in lots:
						if absi(l.door.x - x) < 3 and l.front.y == (b.position.y if side == 0 else b.end.y - 1): hides = true
					if hides: continue
				var p: Vector2 = [Vector2(at, inset), Vector2(length_x(b) - inset, at), Vector2(at, b.size.y - inset), Vector2(inset, at)][side]
				add.call(kind, b.position.x + p.x, b.position.y + p.y, side)
		if park:
			var c := b.get_center()
			add.call("fountain", c.x + 0.5, c.y + 0.5, 0)
			for t in 44:
				var x := rng.randi_range(b.position.x + 2, b.end.x - 2)
				var y := rng.randi_range(b.position.y + 2, b.end.y - 2)
				var clear := absi(x - c.x) > 1 and absi(y - c.y) > 1 and Vector2(x - c.x, y - c.y).length() > 4.5
				for q in out.props:
					if absf(q.pos[0] - x * M) + absf(q.pos[1] - y * M) < 3.9: clear = false
				if clear: add.call("tree", x, y, 0)
			for q in [[-3, -3, 0], [4, -3, 0], [-3, 4, 2], [4, 4, 2]]: add.call("bench", c.x + q[0], c.y + q[1], q[2])
		else:
			for t in 7:
				var x := rng.randi_range(b.position.x + 2, b.end.x - 2)
				add.call("dumpster" if t < 3 else "crate", x, b.position.y + 9.0 + (0.32 if t % 2 else 2 - 0.32), 0)
	if not out.water.is_empty():
		for i in 9: add.call("container", rng.randf_range(4, W - 4), H + rng.randf_range(1.6, 3.0), 0)


static func length_x(b: Rect2i) -> float: return b.size.x


## A plain-text picture of the district, for the log.
func picture() -> String:
	const MARK := {"home": "h", "bank": "$", "bar": "b", "police": "P", "grocery": "g", "diner": "d", "clinic": "+", "pawnshop": "w", "hardware": "t"}
	var s := ""
	for y in H:
		for x in W:
			match tiles[x + y * W]:
				OUT: s += "."
				WALL: s += "#"
				WINDOW: s += "="
				DOOR: s += "/"
				ROAD: s += " "
				CROSSING: s += "-"
				GRASS: s += ","
				SOLID: s += "o"
				_: s += MARK[lots[place_at[x + y * W]].kind]
		s += "\n"
	return s


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
