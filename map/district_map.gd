extends RefCounted
## The city: tiles, walls, windows, doors, rooms, roads and parked cars.
## A city is one or more districts of the same shape, joined by the roads between them.
## The simulation walks and looks through these tiles, and the 3D view draws the same ones.
## Nothing else hard-codes a location. It asks this map.

const SIZES := {"small": Vector2i(1, 1), "medium": Vector2i(2, 2), "large": Vector2i(3, 3),
	"downtown": Vector2i(1, 1), "metro": Vector2i(2, 2)}                                   # in districts. Downtown is one, built upward
const DISTRICT := Vector2i(3, 2)                                                             # in blocks
const ROAD_W := 4        # tiles, 2 metres each
const LOTS_W := 24       # tiles of building space along one side of a block
const DEPTH := 8
const BLOCK_W := LOTS_W + 2
const BLOCK_H := DEPTH * 2 + 4
## RUBBLE is where a wall used to be. Feet, eyes and voices get through it.
## From ROAD to SOLID, tiles are outdoors. SOLID is the fountain: it blocks feet, not eyes.
enum { OUT, WALL, WINDOW, DOOR, FLOOR, ROAD, CROSSING, GRASS, SOLID, RUBBLE }
const COST := {ROAD: 5.0, GRASS: 1.4, RUBBLE: 12.0}

const BUSINESSES := ["bank", "bar", "police", "grocery", "diner", "clinic", "pawnshop", "hardware", "firehouse"]
const MAKERS := ["greenhouse", "workshop"]        # where food is grown and worn things are mended
const STREETS := ["Alder", "Mercer", "Juniper", "Foundry", "Quarry", "Harbor", "Lantern", "Tanner", "Orchard", "Cooper"]
const THEMES := ["port", "lab_boom", "old_town"]

## In bigger cities every district has these, and its character decides the rest.
const EVERYWHERE := ["police", "bar", "grocery", "diner"] + MAKERS   # one greenhouse feeds about 30 people
const CHARACTER := {
	"downtown": {"kinds": ["bank", "newspaper", "office", "firehouse", "cityhall"], "homes": 12, "theme": "lab_boom"},
	"science": {"kinds": ["lab", "school", "clinic", "hardware"], "homes": 14, "theme": "lab_boom"},
	"harbor": {"kinds": ["factory", "firehouse", "garage", "hardware"], "homes": 14, "theme": "port"},
	"old_quarter": {"kinds": ["hospital", "bank", "pawnshop", "office"], "homes": 14, "theme": "old_town"},
	"suburb": {"kinds": ["clinic", "school", "garage"], "homes": 17, "theme": "old_town"},
	"midtown": {"kinds": ["office", "garage", "bank", "lab"], "homes": 13, "theme": "port"}}
const WIDE := {"home": [6, 7], "factory": [14, 16], "hospital": [13, 15], "school": [13, 15], "cityhall": [13, 14], "lab": [11, 13]}
const FLATS := {"downtown": [4, 6], "midtown": [3, 5], "old_quarter": [3, 4], "science": [3, 3]}   # floors of the apartment building there
const DOWNTOWN := ["bank", "clinic", "pawnshop", "hardware", "firehouse", "newspaper", "office", "office", "diner", "bar", "grocery"]   # a second of some, and two offices: more people to employ
const TOWERS := 3                    # of them in a downtown city
const HIGH := [7, 11]                # floors of each
## The metro: [towers, lowest, highest, houses left] in each kind of district. The middle one is the skyline.
const METRO := {"downtown": [3, 12, 18, 0], "midtown": [2, 6, 11, 4], "old_quarter": [1, 4, 6, 9], "science": [1, 4, 7, 9], "suburb": [0, 0, 0, 16], "harbor": [0, 0, 0, 10]}
const FLATS_W := 14                  # two flats with a stairwell between them
const STAIRS := 3                    # tiles of walking that one flight takes
const DISTRICT_NAMES := {
	"downtown": ["Downtown", "the Exchange", "Civic Center"], "science": ["Kepler Heights", "the Institute", "Meridian Park"],
	"harbor": ["the Docks", "Saltgate", "Ironwharf"], "old_quarter": ["the Old Quarter", "Gaslight Row", "Bellmarket"],
	"suburb": ["Maple Rise", "Fernhill", "Larkfield", "Orchard End"], "midtown": ["Midtown", "Silver Mile", "Northgate"]}
const CITY_NAMES := [["Port", "Fort", "New", "Saint", "Grand", "Mount"], ["Carrow", "Halden", "Verity", "Marlow", "Ashby", "Corvane", "Ellery", "Sable", "Tamarack", "Winslow"], ["City", "Falls", "Bay", "Point", "Harbor"]]

var size := "small"                  # set this before generate()
var tall := false                    # set this too for apartment buildings with real upper floors. Never in small cities
var COLS := 3                        # blocks across the whole city
var ROWS := 2
var W := 94                          # tiles across the whole city
var H := 52
var deep := 52                       # rows of tiles in all. Upper floors lie below the city, see "upper floors"
var towers: Array = []               # {place, rect, floors, up, down, patches}
var patches: Array = []              # {tower, level, rect, over}: one upper floor each
var patch_at := PackedInt32Array()   # which patch a tile below the city belongs to, counted from row H
var districts: Array = []            # {id, name, kind, rect} with rect in tiles
var city_name := ""
var tiles := PackedByteArray()
var place_at := PackedInt32Array()   # place id per tile, -1 outdoors
var room_at := PackedInt32Array()    # room id per tile, -1 outdoors
var spots: Array = []                # parking: {id, tile, tile2, kerb, heading}
var lots: Array = []                 # what the generator decided, one Dictionary per building
var attempts := 0
var fallen := {}                     # building -> true where only a heap is left
var astar: AStarGrid2D


## `homes` is for the small size only. In bigger cities each district's character decides.
func generate(rng: RandomNumberGenerator, homes: int) -> bool:
	COLS = SIZES[size].x * DISTRICT.x
	ROWS = SIZES[size].y * DISTRICT.y
	W = ROAD_W + (BLOCK_W + ROAD_W) * COLS
	H = ROAD_W + (BLOCK_H + ROAD_W) * ROWS
	for i in 40:
		attempts = i + 1
		if _try(rng, homes) and problems().is_empty():
			return true
	return false


func block_rect(i: int) -> Rect2i:
	return Rect2i(ROAD_W + (i % COLS) * (BLOCK_W + ROAD_W), ROAD_W + (i / COLS) * (BLOCK_H + ROAD_W), BLOCK_W, BLOCK_H)


func _try(rng: RandomNumberGenerator, homes: int) -> bool:
	tiles.resize(W * H); tiles.fill(ROAD)
	place_at.resize(W * H); place_at.fill(-1)
	room_at.resize(W * H); room_at.fill(-1)
	lots = []
	_roofs = {}
	astar = null
	deep = H
	towers = []
	fallen = {}
	patches = []
	patch_at = PackedInt32Array()
	var names: Array = STREETS.duplicate()
	_shuffle(names, rng)
	_plan_districts(rng)
	for d in districts:
		var small: bool = size == "small"
		var kinds: Array = BUSINESSES + MAKERS if small else EVERYWHERE + (DOWNTOWN if size == "downtown" or size == "metro" and d.kind == "downtown" else CHARACTER[d.kind].kinds)
		var done := false
		for i in 60:       # a small town has hardly any room to spare, so a bad shuffle is dealt again
			if _fill_district(d, kinds, homes if small else 0 if size == "downtown" else METRO[d.kind][3] if size == "metro" else CHARACTER[d.kind].homes, names, rng):
				done = true
				break
		if not done: return false
	_raise(rng)
	_mark_parking(rng)
	return true


## What kind of place each district is. The small city is one mixed district and draws no random numbers here.
func _plan_districts(rng: RandomNumberGenerator) -> void:
	districts = []
	var across: Vector2i = SIZES[size]
	var kinds := []
	if size == "downtown":
		kinds = ["downtown"]
	elif size != "small":
		# The first four hold one of every kind of building. Water is to the south, so the harbor is too.
		var rest := ["suburb", "midtown", "suburb", "old_quarter", "science"]
		_shuffle(rest, rng)
		var middle := ["science", "old_quarter"] + rest.slice(0, across.x * across.y - 4)
		_shuffle(middle, rng)
		var harbor := across.x * (across.y - 1) + rng.randi_range(0, across.x - 1)
		var center := (across.x * across.y) / 2 if size == "large" else rng.randi_range(0, across.x - 1)
		if size == "metro":                  # one downtown in the back middle, the harbor on the water, two midtowns beside it
			middle = ["midtown", "old_quarter"]
			_shuffle(middle, rng)
			center = rng.randi_range(0, 1)
		for i in across.x * across.y:
			kinds.append("harbor" if i == harbor else ("downtown" if i == center else middle.pop_back()))
	var used := {}
	for i in across.x * across.y:
		var at := Vector2i(i % across.x, i / across.x)
		var first := block_rect(at.x * DISTRICT.x + at.y * DISTRICT.y * COLS)
		var last := block_rect((at.x + 1) * DISTRICT.x - 1 + ((at.y + 1) * DISTRICT.y - 1) * COLS)
		var name := ""
		if size != "small":
			var free: Array = DISTRICT_NAMES[kinds[i]].filter(func(n): return not used.has(n))
			name = free[rng.randi_range(0, free.size() - 1)]
			used[name] = true
		districts.append({"id": i, "name": name, "kind": kinds[i] if size != "small" else "mixed", "rect": first.merge(last)})


## Lays out one district's six blocks. Returns false if the buildings do not fit; calling it again starts it over.
func _fill_district(d: Dictionary, kinds: Array, homes: int, names: Array, rng: RandomNumberGenerator) -> bool:
	while not lots.is_empty() and lots[-1].district == d.id: lots.pop_back()
	var blocks := []
	for i in COLS * ROWS:
		if d.rect.encloses(block_rect(i)): blocks.append(i)
	var park: int = blocks[rng.randi_range(0, blocks.size() - 1)]
	var rows := []   # one entry for each side of a block that buildings can face
	for i: int in blocks:
		var b := block_rect(i)
		_fill(b, OUT)
		_crossings(b)
		for y in range(b.position.y, b.end.y):
			for x in range(b.position.x, b.end.x):
				place_at[x + y * W] = -1
				room_at[x + y * W] = -1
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
	var wanted: Array = kinds.duplicate()
	var levels := []      # floors of each apartment building here
	if size == "downtown":
		for i in TOWERS: levels.append(rng.randi_range(HIGH[0], HIGH[1]))
	elif size == "metro":
		for i in METRO[d.kind][0]: levels.append(rng.randi_range(METRO[d.kind][1], METRO[d.kind][2]))
	elif tall and size != "small" and FLATS.has(d.kind):
		levels.append(rng.randi_range(FLATS[d.kind][0], FLATS[d.kind][1]))
		homes = maxi(0, homes - levels[0] * 2)   # as many households as before, on less ground
	for n in levels: wanted.append("flats")
	_shuffle(wanted, rng)
	if size != "small": wanted.sort_custom(func(a, b): return WIDE.get(a, [9])[0] > WIDE.get(b, [9])[0])
	for i in homes: wanted.append("home")
	for kind in wanted:
		var span: Array = [FLATS_W, FLATS_W] if kind == "flats" else WIDE.get(kind, [9, 11])
		var wide := rng.randi_range(span[0], span[1])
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
			if k[0] == "flats": _build_flats(x, row, levels.pop_back(), rng, d.id)
			else: _build(k[0], x, row, k[1], rng, d.id)
			x += k[1] + 1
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


## Parking beside the kerb, two tiles each and away from the corners. Every car in the city belongs to somebody,
## so the simulation decides which of these are full.
func _mark_parking(rng: RandomNumberGenerator) -> void:
	spots = []
	for i in COLS * ROWS:
		var b := block_rect(i)
		for y in [b.position.y - 1, b.end.y]:
			for x in range(b.position.x + 3, b.end.x - 4, 3):
				var above: bool = y < b.position.y   # the road is above the block, so this is its south kerb
				_spot(Vector2i(x, y), Vector2i(x + 1, y), Vector2i(0, 1 if above else -1), 1 if above else 3, rng)
		for x in [b.position.x - 1, b.end.x]:
			for y in range(b.position.y + 3, b.end.y - 4, 3):
				var left: bool = x < b.position.x
				_spot(Vector2i(x, y), Vector2i(x, y + 1), Vector2i(1 if left else -1, 0), 0 if left else 2, rng)


func _spot(a: Vector2i, b: Vector2i, to_kerb: Vector2i, heading: int, rng: RandomNumberGenerator) -> void:
	rng.randf()   # once chose a parked car that belonged to nobody; still drawn so that old seeds keep their cities
	spots.append({"id": spots.size(), "tile": a, "tile2": b, "kerb": a + to_kerb, "heading": heading})


## The nearest parking spot that is free. `used` holds the ids that people's own cars stand in.
func spot_near(c: Vector2i, used := {}) -> int:
	var best := -1
	var near := 1 << 30
	for q in spots:
		if used.has(q.id): continue
		var far: int = absi(q.kerb.x - c.x) + absi(q.kerb.y - c.y)
		if far < near:
			near = far
			best = q.id
	return best


# ---- upper floors. Each is a patch of ordinary tiles below the last row of the city, so rooms, doors, walls and paths work
# there as they do on the ground. Only what depends on real distance has to ask level(), ground() or apart().

## An apartment building on the ground: a stairwell with the front door, and a flat on each side of it.
func _build_flats(x: int, row: Dictionary, levels: int, rng: RandomNumberGenerator, district: int) -> void:
	var y: int = row.y
	var fy: int = y + DEPTH - 1 if row.front == 1 else y
	var back: int = y + 1 if row.front == 1 else y + DEPTH - 2
	var address := "%d %s Street" % [x * 2 + (1 if row.front == 1 else 2), row.street]
	var well := lots.size()
	var door := Vector2i(x + 6, fy)
	lots.append({"id": well, "kind": "flats", "district": district, "rect": Rect2i(x + 6, y, 2, DEPTH), "door": door, "front": door + Vector2i(0, row.front),
		"address": address, "safe": Vector2i(x + 7, back + row.front), "counter": Vector2i(x + 7, fy - row.front), "whole": Rect2i(x, y, FLATS_W, DEPTH), "floors": levels, "facing": 2 if row.front == 1 else 0})
	_lay_floor(Vector2i(x, y), row.front, 0, well, rng)
	tiles[door.x + door.y * W] = DOOR
	for i in 2: _flat(Vector2i(x, y), row.front, 0, i, well, address, rng)


## Walls, stairwell and windows of one floor whose north-west corner is `at`.
func _lay_floor(at: Vector2i, front: int, level: int, well: int, rng: RandomNumberGenerator) -> void:
	for ty in DEPTH:
		for tx in FLATS_W:
			var c := at + Vector2i(tx, ty)
			var i := c.x + c.y * W
			var hall: bool = tx in [6, 7]
			var edge: bool = ty in [0, DEPTH - 1] or tx in [0, 5, 8, FLATS_W - 1]
			tiles[i] = WALL if edge else FLOOR
			if edge and not hall and tx % 8 not in [0, 5] and rng.randf() < 0.6: tiles[i] = WINDOW
			if hall:
				place_at[i] = well
				room_at[i] = well * 2
	if level > 0: _put(at.x + 7, at.y + (DEPTH - 1 if front == 1 else 0), WINDOW)


## One household's flat: `side` 0 is west of the stairs, 1 is east.
func _flat(at: Vector2i, front: int, level: int, side: int, well: int, address: String, rng: RandomNumberGenerator) -> void:
	var id := lots.size()
	var r := Rect2i(at + Vector2i(8 * side, 0), Vector2i(6, DEPTH))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			place_at[x + y * W] = id
			room_at[x + y * W] = id * 2
	var fy: int = at.y + (DEPTH - 1 if front == 1 else 0)
	var back: int = at.y + (1 if front == 1 else DEPTH - 2)
	var door := Vector2i(at.x + (5 if side == 0 else 8), fy - front * 2)
	tiles[door.x + door.y * W] = DOOR
	var safe := Vector2i(rng.randi_range(r.position.x + 1, r.end.x - 2), back)
	lots.append({"id": id, "kind": "home", "district": lots[well].district, "rect": r, "door": door, "front": door + Vector2i(1 if side == 0 else -1, 0),
		"address": "%s, flat %d%s" % [address, level + 1, "AB"[side]], "safe": safe, "counter": safe, "tower": well, "level": level, "facing": 2 if front == 1 else 0})


## Adds the upper floors once every building on the ground has its place.
func _raise(rng: RandomNumberGenerator) -> void:
	var wells := lots.filter(func(l): return l.kind == "flats")
	if wells.is_empty(): return
	var room := (W - 1) / (FLATS_W + 1)       # patches side by side
	var count := 0
	for l in wells: count += l.floors - 1
	deep = H + 1 + ceili(count / float(room)) * (DEPTH + 1)
	for a in [tiles, place_at, room_at]: a.resize(W * deep)
	patch_at.resize(W * (deep - H))
	patch_at.fill(-1)
	for i in range(W * H, W * deep):
		tiles[i] = SOLID
		place_at[i] = -1
		room_at[i] = -1
	for l in wells:
		var front: int = l.front.y - l.door.y
		var back: int = 1 if front == 1 else DEPTH - 2
		var t := {"place": l.id, "rect": l.whole, "floors": l.floors, "up": Vector2i(7, back), "down": Vector2i(6, back), "patches": [-1]}
		for level in range(1, l.floors):
			var n := patches.size()
			var at := Vector2i(1 + (n % room) * (FLATS_W + 1), H + 1 + (n / room) * (DEPTH + 1))
			patches.append({"tower": towers.size(), "level": level, "rect": Rect2i(at, l.whole.size), "over": l.whole.position})
			t.patches.append(n)
			_lay_floor(at, front, level, l.id, rng)
			for i in 2: _flat(at, front, level, i, l.id, l.address, rng)
			for y in DEPTH:
				for x in FLATS_W: patch_at[at.x + x + (at.y + y - H) * W] = n
		towers.append(t)


func _patch(c: Vector2i) -> Dictionary:
	if c.y < H or c.y >= deep: return {}
	var n := patch_at[c.x + (c.y - H) * W]
	return patches[n] if n >= 0 else {}

## Which floor a tile is on. 0 is the ground, and everything outdoors.
func level(c: Vector2i) -> int: return 0 if c.y < H else _patch(c).get("level", 0)

## The tile on the ground right under this one, or the tile itself.
func ground(c: Vector2i) -> Vector2i:
	if c.y < H: return c
	var q := _patch(c)
	return c if q.is_empty() else c - q.rect.position + q.over

## How far apart two tiles really are, in tiles, counting height.
func apart(a: Vector2i, b: Vector2i) -> float:
	if a.y < H and b.y < H: return Vector2(a - b).length()
	var d := ground(a) - ground(b)
	return Vector3(d.x, d.y, (level(a) - level(b)) * Geo.FLOOR_H / 2.0).length()

## The tile of a tower's floor at an offset from its north-west corner.
func on_floor(t: Dictionary, floor_nr: int, off: Vector2i) -> Vector2i:
	return off + (t.rect.position if floor_nr == 0 else patches[t.patches[floor_nr]].rect.position)

## The other ends of the stairs that start on this tile.
func _stairs_from(c: Vector2i) -> Array:
	var out := []
	if towers.is_empty() or place_of(c) < 0: return out
	for t in towers:
		if t.place != place_of(c): continue
		var n := level(c)
		if n + 1 < t.floors and c == on_floor(t, n, t.up): out.append(on_floor(t, n + 1, t.down))
		if n > 0 and c == on_floor(t, n, t.down): out.append(on_floor(t, n - 1, t.up))
	return out


# ---- roofs, see map/roofs.gd

var _roofs := {}

func roof(place: int) -> Dictionary:
	place = lots[place].get("tower", place)      # a flat is under its building's roof
	if fallen.has(place): return {"shape": "heap", "peak": minf(1.2 + lots[place].get("floors", 1) * 0.55, 4.0), "blocks": []}
	if not _roofs.has(place): _roofs[place] = Roofs.make(lots[place].kind, place, _metres(whole(place)), facing(place), lots[place].get("floors", 1))
	return _roofs[place]

## The ground the whole building covers. A flat and its stairwell share one.
func whole(place: int) -> Rect2i:
	var l: Dictionary = lots[lots[place].get("tower", place)]
	return l.get("whole", l.rect)

## Which way the front of a building looks: 2 is south, 0 is north.
func facing(place: int) -> int:
	var l: Dictionary = lots[place]
	return l.get("facing", 2 if l.front.y > l.door.y else 0)

## Metres above the ground of the roof at this point, or -1 when it is not over that building.
func roof_height(place: int, x: float, y: float) -> float: return Roofs.height(roof(place), _metres(whole(place)), x, y)

## Can somebody stand on the roof here?
func roof_free(place: int, x: float, y: float) -> bool: return Roofs.standable(roof(place), _metres(whole(place)), x, y)

func _metres(r: Rect2i) -> Array: return [r.position.x * 2.0, r.position.y * 2.0, r.size.x * 2.0, r.size.y * 2.0]


# ---- driving. Roads form a grid: a parking lane on each side and two lanes between, keeping right.

const AHEAD := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]   # north east south west
const PITCH := Vector2i(BLOCK_W + ROAD_W, BLOCK_H + ROAD_W)

## The lane tile for a heading, counted from the road's own first tile.
static func _lane(heading: int) -> int: return 2 if heading <= 1 else 1


## Tiles a car drives over between two parking spots, first the lane beside it, last the lane beside the other.
func drive(from: int, to: int) -> Array:
	if from == to: return []
	return drive_from(_beside(spots[from]), spots[from].heading, to)


## The other lane beside a car on the road, for turning back. (-1, -1) at a crossing.
func other_lane(c: Vector2i, heading: int) -> Vector2i:
	var in_block := c % PITCH
	if heading % 2 == 1:
		return Vector2i(c.x, c.y - in_block.y + 3 - in_block.y) if in_block.x > 3 and in_block.y in [1, 2] else Vector2i(-1, -1)
	return Vector2i(c.x - in_block.x + 3 - in_block.x, c.y) if in_block.y > 3 and in_block.x in [1, 2] else Vector2i(-1, -1)


## The same from any tile in a lane, facing the way that lane goes.
func drive_from(start: Vector2i, heading: int, to: int) -> Array:
	var goal := _beside(spots[to])
	return _route(start, heading, _junction(start, heading, true), goal, spots[to].heading, _junction(goal, spots[to].heading, false))


## The one road out of the city, in the middle of its north side. Cars from outside start on `enter`, facing south (2).
## Cars that leave end on `leave`, facing north (0). People on foot can use either tile.
func gate() -> Dictionary:
	var x := COLS / 2 * PITCH.x
	return {"enter": Vector2i(x + _lane(2), 0), "leave": Vector2i(x + _lane(0), 0)}


## Tiles from the edge of the city to beside a parking spot.
func drive_in(to: int) -> Array:
	var goal := _beside(spots[to])
	return _route(gate().enter, 2, Vector2i(COLS / 2, 0), goal, spots[to].heading, _junction(goal, spots[to].heading, false))


## Tiles from any tile in a lane to the edge of the city.
func drive_out(start: Vector2i, heading: int) -> Array:
	return _route(start, heading, _junction(start, heading, true), gate().leave, 0, Vector2i(COLS / 2, 0))


## From one tile and heading to another, by way of the first and the last junction.
func _route(start: Vector2i, heading: int, first: Vector2i, goal: Vector2i, facing: int, last: Vector2i) -> Array:
	var on: Vector2i = (goal - start) * AHEAD[heading]
	if heading == facing and _same_road(start, goal, heading) and on.x + on.y > 0:
		return _tiles([start, goal])
	# Search junctions, remembering which way the car faces, so it never turns round in the road.
	var came := {Vector3i(first.x, first.y, heading): null}
	var queue: Array = [Vector3i(first.x, first.y, heading)]
	while not queue.is_empty():
		var at: Vector3i = queue.pop_front()
		if at.x == last.x and at.y == last.y and at.z != (facing + 2) % 4:
			var turns: Array = [facing]
			var stops: Array = []
			var k = at
			while k != null:
				stops.push_front(Vector2i(k.x, k.y))
				turns.push_front(k.z)
				k = came[k]
			var corners: Array = [start]
			for i in stops.size():
				if turns[i] % 2 != turns[i + 1] % 2: corners.append(_corner(stops[i], turns[i], turns[i + 1]))
			corners.append(goal)
			return _tiles(corners)
		for h in [at.z, (at.z + 1) % 4, (at.z + 3) % 4]:
			var n := Vector2i(at.x, at.y) + (AHEAD[h] as Vector2i)
			if n.x < 0 or n.y < 0 or n.x > COLS or n.y > ROWS: continue
			var key := Vector3i(n.x, n.y, h)
			if came.has(key): continue
			came[key] = at
			queue.append(key)
	return []


func _beside(q: Dictionary) -> Vector2i: return q.tile + (q.tile - q.kerb)

func _same_road(a: Vector2i, b: Vector2i, heading: int) -> bool: return a.y == b.y if heading % 2 == 1 else a.x == b.x

func _junction(c: Vector2i, heading: int, ahead: bool) -> Vector2i:
	var j := Vector2i(c.x / PITCH.x, c.y / PITCH.y)
	if (heading in [1, 2]) == ahead: j += Vector2i(1, 0) if heading % 2 == 1 else Vector2i(0, 1)
	return j

func _corner(j: Vector2i, came: int, going: int) -> Vector2i:
	var up := came if came % 2 == 0 else going
	var along := going if came % 2 == 0 else came
	return Vector2i(j.x * PITCH.x + _lane(up), j.y * PITCH.y + _lane(along))

func _tiles(corners: Array) -> Array:
	var out: Array = [corners[0]]
	for i in range(1, corners.size()):
		var c: Vector2i = corners[i - 1]
		var way := Vector2i(signi(corners[i].x - c.x), signi(corners[i].y - c.y))
		while c != corners[i]:
			c += way
			out.append(c)
	return out


func _build(kind: String, x: int, row: Dictionary, w: int, rng: RandomNumberGenerator, district: int) -> void:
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
	var lot := {"id": id, "kind": kind, "district": district, "rect": Rect2i(x, y, w, DEPTH), "door": door,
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


## Every kind of building this size of city must have.
func kinds_wanted() -> Array:
	var out: Array = BUSINESSES + ["home"]
	out += MAKERS
	if tall and size != "small" or size == "downtown": out.append("flats")
	if size == "downtown": out += ["newspaper", "firehouse", "office"]
	elif size == "metro": out += ["lab", "newspaper", "hospital", "firehouse", "factory", "office", "garage"]
	elif size != "small": out += ["lab", "newspaper", "hospital", "firehouse", "school", "factory", "office", "cityhall", "garage"]
	return out


## Every fault that would make this district unplayable. Run after everything is placed, cars included.
func problems() -> Array:
	var out := []
	var have := {}
	for l in lots:
		have[l.kind] = true
	for k in kinds_wanted():
		if not have.has(k):
			out.append("no " + k)
	if lots.is_empty(): return out
	for d in districts:
		for k in EVERYWHERE + ["home"]:
			if not lots.any(func(l): return l.district == d.id and l.kind == k): out.append("no %s in district %d" % [k, d.id])
	var seen := PackedByteArray()
	seen.resize(W * deep)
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
		for n: Vector2i in _stairs_from(c):
			if seen[n.x + n.y * W] == 0:
				seen[n.x + n.y * W] = 1
				stack.append(n)
	for i in W * deep:
		if seen[i] == 0 and walkable(Vector2i(i % W, i / W)):
			out.append("nobody can reach tile %d, %d%s" % [i % W, i / W, " in place %d" % place_at[i] if place_at[i] >= 0 else ""])
			break
	for l in lots:
		if not walkable(l.safe) or not walkable(l.counter) or tile(l.front) != (FLOOR if l.has("tower") else OUT):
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


## A wall has come down or gone back up.
func change(c: Vector2i, t: int) -> void:
	tiles[c.x + c.y * W] = t
	if astar:
		astar.set_point_solid(c, _blocked(t))
		astar.set_point_weight_scale(c, COST.get(t, 1.0))


## A building has come down. Nobody gets through what is left. Returns the tiles as they were, for whoever builds it up again.
func flatten(shell: int, floors: Array) -> Array:
	var was := []
	for r: Rect2i in floors:
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				var c := Vector2i(x, y)
				was.append([x, y, tile(c)])
				change(c, SOLID)
	fallen[shell] = true
	return was


func raise_again(shell: int, was: Array) -> void:
	for t in was: change(Vector2i(t[0], t[1]), t[2])
	fallen.erase(shell)


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < deep


func _blocked(t: int) -> bool: return t == WALL or t == WINDOW or t == SOLID


func walkable(c: Vector2i) -> bool:
	return inside(c) and not _blocked(tiles[c.x + c.y * W])


func place_of(c: Vector2i) -> int:
	return place_at[c.x + c.y * W]


func room_of(c: Vector2i) -> int:
	return room_at[c.x + c.y * W]


## The way on foot. Pavements and crossings are cheap, roads are not, so people mostly cross where they should.
## Between floors it goes by the stairs, and stands on each flight for as long as it takes to climb.
func path(a: Vector2i, b: Vector2i) -> Array:
	if a.y < H and b.y < H: return _walk(a, b)
	var out := []
	var here := a
	var from := _patch(a)
	var to := _patch(b)
	if not from.is_empty() and not to.is_empty() and from == to: return _walk(a, b)
	var goal: int = to.level if not to.is_empty() and not from.is_empty() and to.tower == from.tower else 0
	var level: int = from.get("level", 0)
	var t: Dictionary = towers[from.tower] if not from.is_empty() else {}
	while level != goal:
		var by: int = signi(goal - level)
		here = _flight(out, here, t, level, by)
		if here.x < 0: return []
		level += by
	if not to.is_empty() and level != to.level:
		t = towers[to.tower]
		while level != to.level:
			here = _flight(out, here, t, level, 1)
			if here.x < 0: return []
			level += 1
	if here == b: return out
	var last := _walk(here, b)
	if last.is_empty(): return []
	return out + last


## Adds the walk to the stairs and one flight. Returns where they come out, or (-1, -1) if the way is blocked.
func _flight(out: Array, here: Vector2i, t: Dictionary, level: int, by: int) -> Vector2i:
	var foot := on_floor(t, level, t.up if by > 0 else t.down)
	if here != foot:
		var way := _walk(here, foot)
		if way.is_empty(): return Vector2i(-1, -1)
		out.append_array(way)
	for i in STAIRS - 1: out.append(foot)
	var top := on_floor(t, level + by, t.down if by > 0 else t.up)
	out.append(top)
	return top


func _walk(a: Vector2i, b: Vector2i) -> Array:
	if astar == null:
		astar = AStarGrid2D.new()
		astar.region = Rect2i(0, 0, W, deep)
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		astar.update()
		for i in W * deep:
			var c := Vector2i(i % W, i / W)
			if _blocked(tiles[i]): astar.set_point_solid(c)
			elif COST.has(int(tiles[i])): astar.set_point_weight_scale(c, COST[int(tiles[i])])
	var p: Array = astar.get_id_path(a, b)
	p.pop_front()
	return p


## Walks the straight line between two tiles. Returns how many walls and closed doors
## stand between them, and how many of those are only glass.
## Another floor, or the street from an upper floor, counts as behind solid walls.
func between(a: Vector2i, b: Vector2i) -> Vector2i:
	if (a.y >= H or b.y >= H) and _patch(a) != _patch(b): return Vector2i(9, 0)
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
## trees and lamps stand on tile corners. Nothing is shown that has no room behind it, so every building has one floor.
func to_im_map(places: Array, seed_used: int) -> Dictionary:
	var M := 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_used, "decoration"])
	var theme: String = THEMES[posmod(seed_used, 3)]
	var naming := RandomNumberGenerator.new()   # its own numbers, so a name never moves a tree
	naming.seed = hash([seed_used, "name"])
	var ends: Array = CITY_NAMES[1]
	city_name = ends[naming.randi_range(0, ends.size() - 1)]
	if naming.randf() < 0.5: city_name = CITY_NAMES[0][naming.randi_range(0, 5)] + " " + city_name
	else: city_name += " " + CITY_NAMES[2][naming.randi_range(0, 4)]
	var out := {"format": "im-map", "version": 1, "city": city_name, "districts": districts.map(func(d): return {"id": d.id, "name": d.name, "kind": d.kind,
			"theme": theme if size == "small" else CHARACTER[d.kind].theme, "rect": [d.rect.position.x * M, d.rect.position.y * M, d.rect.size.x * M, d.rect.size.y * M]}),
		 "seed": seed_used, "theme": theme, "size": [W * M, H * M], "floor_height": Geo.FLOOR_H,
		"gate": (COLS / 2 * PITCH.x + ROAD_W / 2) * M, "blocks": [], "roads": [], "water": [], "yards": [], "places": [], "rooms": [], "doors": [], "nodes": [], "edges": [], "props": [],
		"tiles": {"w": W, "h": H, "metres": M, "data": Array(tiles), "key": ["outside", "wall", "window", "door", "floor", "road", "crossing", "grass", "solid"]}}
	if theme == "port" or size == "metro":      # a metro always stands on the water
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
	if size != "small": _yards_out(out, M, rng)
	return out


func _place_out(l: Dictionary, places: Array, out: Dictionary, M: float, rng: RandomNumberGenerator) -> void:
	if l.kind == "flats" or l.has("tower"): return _tower_out(l, places, out, M)
	var r: Rect2i = l.rect
	var south: bool = l.front.y > l.door.y
	var shop: bool = l.kind != "home"
	var points := {}
	for spot in [["front", l.front], ["door", l.door], ["counter", l.counter], ["safe", l.safe]]:
		points[spot[0]] = out.nodes.size()
		out.nodes.append({"id": out.nodes.size(), "kind": spot[0], "pos": [(spot[1].x + 0.5) * M, (spot[1].y + 0.5) * M], "floor": 0, "place": -1 if spot[0] == "front" else l.id, "room": room_of(spot[1])})
	var style: String = l.kind
	if not shop: style = "house"
	# The windows are the simulation's own.
	var windows := []
	var wide := r.size.x
	for i in wide:
		var tx := r.position.x + i if south else r.end.x - 1 - i
		if tile(Vector2i(tx, l.door.y)) == WINDOW: windows.append({"side": 0, "floor": 0, "bay": i, "width": 1.3, "room": l.id * 2, "pos": [(tx + 0.5) * M, (l.door.y + 0.5) * M]})
	var ids := [l.id * 2, l.id * 2 + 1] if shop else [l.id * 2]
	out.places.append({"id": l.id, "kind": l.kind, "group": "home" if not shop else (l.kind if l.kind in ["bank", "bar", "police"] else ("civic" if WIDE.has(l.kind) or l.kind in ["office", "newspaper", "firehouse"] else "shop")), "style": style,
		"district": l.district, "theme": out.districts[l.district].theme,
		"name": places[l.id].name if l.id < places.size() else l.address, "address": l.address,
		"rect": [r.position.x * M, r.position.y * M, r.size.x * M, r.size.y * M], "floors": 1, "facing": 2 if south else 0,
		"door_node": points.front, "door_x": ((l.door.x + 0.5) - (r.position.x + r.size.x / 2.0)) * M * (1 if south else -1),
		"points": points, "windows": windows, "rooms": ids, "roof": roof(l.id)})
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


## An apartment building. The stairwell's entry stands for the whole of it and is the one that is drawn.
## Flats have `floors` 0 and name the building in `tower`. Everything is given at its real spot over the ground, with its floor.
func _tower_out(l: Dictionary, places: Array, out: Dictionary, M: float) -> void:
	var n: int = l.get("level", 0)
	var r := Rect2i(ground(l.rect.position), l.rect.size)
	var south: bool = l.facing == 2
	var points := {}
	for spot in [["front", l.front], ["door", l.door], ["counter", l.counter], ["safe", l.safe]]:
		points[spot[0]] = out.nodes.size()
		var c := ground(spot[1])
		out.nodes.append({"id": out.nodes.size(), "kind": spot[0], "pos": [(c.x + 0.5) * M, (c.y + 0.5) * M], "floor": n, "place": place_of(spot[1]), "room": room_of(spot[1])})
	var it := {"id": l.id, "kind": l.kind, "group": "home", "style": "flats", "district": l.district, "theme": out.districts[l.district].theme,
		"name": places[l.id].name if l.id < places.size() else l.address, "address": l.address, "rect": _metres(r), "floors": 0, "facing": l.facing,
		"door_node": points.front, "points": points, "windows": [], "rooms": [l.id * 2], "level": n}
	out.places.append(it)
	if l.has("tower"):
		var gc := ground(l.door)
		it.tower = l.tower
		it.door_x = ((gc.x + 0.5) - (r.position.x + r.size.x / 2.0)) * M * (1 if south else -1)
		out.rooms.append({"id": l.id * 2, "place": l.id, "kind": "home", "floor": n, "rect": _metres(r), "node": points.counter})
		out.doors.append({"a": l.id * 2, "b": l.tower * 2, "floor": n, "kind": "door", "pos": [(r.end.x if gc.x == r.end.x - 1 else r.position.x) * M, (gc.y + 0.5) * M]})
		return
	var all: Rect2i = l.whole
	it.floors = l.floors
	it.rect = _metres(all)
	it.roof = roof(l.id)
	it.door_x = ((l.door.x + 0.5) - (all.position.x + all.size.x / 2.0)) * M * (1 if south else -1)
	out.doors.append({"a": l.id * 2, "b": -1, "floor": 0, "kind": "door", "pos": [(l.door.x + 0.5) * M, (r.end.y if south else r.position.y) * M]})
	var t: Dictionary = towers.filter(func(q): return q.place == l.id)[0]
	for f in t.floors:
		out.rooms.append({"id": l.id * 2, "place": l.id, "kind": "stairs", "floor": f, "rect": _metres(r), "node": points.counter})
		for x in FLATS_W:
			for side in [0, 2]:      # the front and the back
				var off := Vector2i(x, DEPTH - 1 if (side == 0) == south else 0)
				var c := on_floor(t, f, off)
				if tile(c) != WINDOW: continue
				it.windows.append({"side": side, "floor": f, "bay": x if (side == 0) == south else FLATS_W - 1 - x, "width": 1.3, "room": room_of(c), "pos": [(all.position.x + x + 0.5) * M, (all.position.y + off.y + 0.5) * M]})


## Wide gaps between buildings become little gardens. People may still cut across them.
func _yards_out(out: Dictionary, M: float, rng: RandomNumberGenerator) -> void:
	for i in COLS * ROWS:
		var b := block_rect(i)
		if tile(b.position + Vector2i(1, 1)) == GRASS: continue
		for top: int in [b.position.y + 1, b.end.y - 1 - DEPTH]:
			var row := lots.filter(func(l): return l.rect.position.y == top and b.encloses(l.rect))
			row.sort_custom(func(p, q): return p.rect.position.x < q.rect.position.x)
			var from := b.position.x + 1
			for l in row + [null]:
				var to: int = l.rect.position.x if l else b.end.x - 1
				if to - from >= 4:
					var r := Rect2i(from, top, to - from, DEPTH).grow(-1) if to - from > 5 else Rect2i(from, top + 1, to - from, DEPTH - 2)
					out.yards.append({"rect": [r.position.x * M, r.position.y * M, r.size.x * M, r.size.y * M]})
					for x in range(r.position.x + 1, r.end.x, 2):   # on tile corners, so nobody walks through a trunk
						for y in range(r.position.y + 1, r.end.y, 2):
							if rng.randf() < 0.5: out.props.append({"kind": "tree", "pos": [x * M, y * M], "facing": 0, "variant": rng.randi_range(0, 999)})
				if l: from = l.rect.end.x


func _props_out(out: Dictionary, M: float, rng: RandomNumberGenerator) -> void:
	var add := func(kind: String, x: float, y: float, facing: int) -> void:
		out.props.append({"kind": kind, "pos": [x * M, y * M], "facing": facing, "variant": rng.randi_range(0, 999)})
	for i in COLS * ROWS:
		var b := block_rect(i)
		var from: int = out.props.size()
		var near := lots.filter(func(l): return b.encloses(l.rect))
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
					for l in near:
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
				for k in range(from, out.props.size()):   # only this block's props can be near
					var q: Dictionary = out.props[k]
					if absf(q.pos[0] - x * M) + absf(q.pos[1] - y * M) < 3.9: clear = false
				if clear: add.call("tree", x, y, 0)
			for q in [[-3, -3, 0], [4, -3, 0], [-3, 4, 2], [4, 4, 2]]: add.call("bench", c.x + q[0], c.y + q[1], q[2])
		else:
			for t in 7:
				var x := rng.randi_range(b.position.x + 2, b.end.x - 2)
				if t < 3: add.call("dumpster", x, b.position.y + 9.0 + (0.32 if t % 2 else 2 - 0.32), 0)


static func length_x(b: Rect2i) -> float: return b.size.x


## A plain-text picture of the district, for the log.
func picture() -> String:
	const MARK := {"home": "h", "bank": "$", "bar": "b", "police": "P", "grocery": "g", "diner": "d", "clinic": "+", "pawnshop": "w", "hardware": "t",
		"lab": "L", "newspaper": "N", "hospital": "H", "firehouse": "F", "school": "s", "factory": "f", "office": "O", "cityhall": "C",
		"greenhouse": "G", "workshop": "W", "garage": "R", "flats": "A"}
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
