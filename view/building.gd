class_name Building
extends RefCounted
## Turns one place from the map into a mesh, in any of the four damage states.
## Everything is made of bays (wall panels) and floor tiles, so damage simply leaves parts out.
## Uses its own random numbers, seeded from the place. It never changes the map.

enum {INTACT, DAMAGED, RUBBLE, REBUILDING}
const FH := Geo.FLOOR_H
const T := 0.22  # wall thickness

var p: Dictionary
var pal: Dictionary
var state: int
var g := Mesher.new()
var rng := RandomNumberGenerator.new()
var w: float
var d: float
var h: float
var wall: Color
var roof: Color
var trim: Color
var hit := Vector3.ZERO     # centre of the blast
var reach := 0.0
var windows := {}
var skin := 1.0
var panes := {}               # room -> its window glass, for buildings where every flat has its own light
var cut := -1                 # only this many floors, with the one above taken off
var done := 0.0               # of clearing the rubble, or of building it up again
var waiting := 0              # loads of bricks
var found := 0                # things dug out that nobody has fetched yet
var holes := {}               # broken wall panels: Vector3i(side, floor, bay)
var look := -1                # for a tower of seven floors or more: which of the four ways it is built
enum {GLASS_TOWER, STONE_TOWER, BRICK_TOWER, BALCONY_TOWER}


## `site` belongs to a building that has come down: how much of the work is done, 0 to 1, how many loads of bricks lie there, and how many things.
static func make(place: Dictionary, theme: Dictionary, map_seed: int, damage: int, broken := [], site := [0.0, 0, 0]) -> Mesher:
	var b := Building.new()
	b.done = site[0]
	b.waiting = site[1]
	b.found = site[2]
	b.p = place
	b.pal = theme
	b.state = damage
	b.rng.seed = hash([map_seed, int(place.id), "look"])
	for t in broken: b._break(Vector2i(t[0], t[1]))
	b._run()
	return b.g


## The same for a building of flats: the glass comes apart from the rest, by room.
static func tower(place: Dictionary, theme: Dictionary, map_seed: int, damage: int, only := -1, broken := [], site := [0.0, 0, 0]) -> Building:
	var b := Building.new()
	b.done = site[0]
	b.waiting = site[1]
	b.found = site[2]
	b.p = place
	b.pal = theme
	b.state = damage
	b.cut = only
	b.rng.seed = hash([map_seed, int(place.id), "look"])
	for q in place.windows: b.panes[int(q.room)] = Mesher.new()
	for t in broken: b._break(Vector2i(t[0], t[1]), t[2])
	b._run()
	return b


static func frame(place: Dictionary) -> Transform3D:
	var r := Geo.rect(place.rect)
	var c := r.get_center()
	return Transform3D(Basis(Vector3.UP, [PI, PI / 2, 0.0, -PI / 2][int(place.facing)]), Vector3(c.x, 0.15, c.y))


## A broken wall tile opens the panel in front of it, or two at a corner. Bays count from the left, seen from outside.
func _break(t: Vector2i, level := 0) -> void:
	var r := Rect2i(int(p.rect[0] / 2), int(p.rect[1] / 2), int(p.rect[2] / 2), int(p.rect[3] / 2))
	var at := t - r.position
	if int(p.facing) == 0: at = r.size - Vector2i.ONE - at   # turned round to face north
	if at.y == r.size.y - 1: holes[Vector3i(0, level, at.x)] = true
	if at.x == r.size.x - 1: holes[Vector3i(1, level, r.size.y - 1 - at.y)] = true
	if at.y == 0: holes[Vector3i(2, level, r.size.x - 1 - at.x)] = true
	if at.x == 0: holes[Vector3i(3, level, at.y)] = true


func _run() -> void:
	var r := Geo.rect(p.rect)
	var side_on := int(p.facing) % 2 == 1
	w = r.size.y if side_on else r.size.x
	d = r.size.x if side_on else r.size.y
	h = p.floors * FH
	g.xf = frame(p)
	wall = _pick(pal.walls)
	roof = _pick(pal.roofs)
	trim = Color(pal.trim)
	match p.style:
		"bank": wall = Color("#e9dfc6"); roof = Color("#5d8f86")
		"police": wall = Color("#dfe6ee"); roof = Color("#3f4f6b"); trim = Palettes.POLICE
		"bar": wall = Color("#5b3a4a"); roof = Color("#3a2c3a")
		"grocery": wall = Color("#cfe0b4"); roof = Color("#5d7f4e")
		"diner": wall = Color("#e8eef0"); roof = Color("#b8443f"); trim = Color("#d9544d")
		"pawnshop": wall = Color("#6a5a86"); roof = Color("#40385a")
		"hardware": wall = Color("#e08a3c"); roof = Color("#5a4a40")
		"clinic": wall = Color("#f4f4ef"); roof = Color("#7fa39a"); trim = Color("#d64545")
		"lab": wall = Color("#e6eef2"); roof = Color("#4f6f86"); trim = Color("#39b8b0")
		"newspaper": wall = Color("#c98f5f"); roof = Color("#5a4238"); trim = Color("#f3e6c8")
		"hospital": wall = Color("#f2f5f3"); roof = Color("#8fb0a8"); trim = Color("#7fc4b6")
		"firehouse": wall = Color("#b8453a"); roof = Color("#5a3030"); trim = Color("#f4ead6")
		"school": wall = Color("#dcae62"); roof = Color("#8a4b3c"); trim = Color("#fff4dc")
		"factory": wall = Color("#a5685a"); roof = Color("#5b6068"); trim = Color("#d9cdbb")
		"cityhall": wall = Color("#ece5d3"); roof = Color("#6fa08e"); trim = Color("#ffffff")
		"garage": wall = Color("#4f88a8"); roof = Color("#3c4a58"); trim = Color("#f0bf3f")
		"greenhouse": wall = Color("#dfeee6"); roof = Color("#9fd0c8"); trim = Color("#f4f8f4")
		"workshop": wall = Color("#8a6a52"); roof = Color("#3f5560"); trim = Color("#e0c9a0")
		"office":
			wall = _pick(["#7f9db5", "#5f7f9c", "#a9b8c4", "#8a93b0", "#c7b8a4"])
			roof = Color("#4a5566"); trim = wall.lightened(0.35)
	skin = _skin()
	if p.style == "flats" and int(p.floors) >= 7:
		look = (int(p.id) / 3 + int(p.rect[0]) / 2) % 4
		match look:
			GLASS_TOWER: wall = _pick(["#4f7fa8", "#3f8a8f", "#59719c"]); trim = Color("#dbe8f0"); roof = Color("#33465c"); skin = Mesher.PLAIN
			STONE_TOWER: wall = _pick(["#e6d7b4", "#d9c6a5", "#cfc7bb"]); trim = Color("#f6ecd4"); roof = Color("#5d7a70"); skin = Mesher.PLAIN
			BRICK_TOWER: wall = _pick(["#a8503e", "#8f4a44", "#b8704a"]); trim = Color("#efe2c4"); roof = Color("#4a3d3d"); skin = Mesher.BRICK
			BALCONY_TOWER: wall = _pick(["#eef0ee", "#f2e4d2", "#d7e2e6"]); trim = _pick(["#e0814c", "#3f9e93", "#c9556a"]); roof = Color("#4d5b72"); skin = Mesher.PLAIN
	for q in p.windows:
		windows[Vector3i(int(q.side), int(q.floor), int(q.bay))] = [float(q.width), int(q.room)]
	var side: float = p.roof.flip
	hit = Vector3(side * w * 0.42, h * rng.randf_range(0.72, 0.95), d * rng.randf_range(0.2, 0.45))
	reach = clampf(maxf(w, h) * 0.42, 3.4, 6.5)
	match state:
		RUBBLE: _rubble()
		REBUILDING: _rebuilding()
		_: _standing(int(p.floors) if cut < 0 else cut)


## What the walls are made of.
func _skin() -> float:
	if p.group == "home": return [Mesher.BRICK, Mesher.BOARDS][int(p.id) % 2]
	return Mesher.BRICK if p.style in ["bar", "pawnshop", "hardware", "workshop", "firehouse", "school", "factory", "newspaper"] else Mesher.PLAIN


func _pick(a: Array) -> Color: return Color(a[rng.randi_range(0, a.size() - 1)])
func _gone(at: Vector3, scale := 1.0) -> bool: return state == DAMAGED and at.distance_to(hit) < reach * scale
func _burn(col: Color, at: Vector3) -> Color:
	if state != DAMAGED: return col
	return col.lerp(Palettes.DARK, clampf(1.7 - at.distance_to(hit) / reach, 0.0, 0.8))


# --- walls and floors ---

func _standing(levels: int) -> void:
	if cut == 0: return     # the ground floor is being looked into
	if holes.is_empty(): g.box(Vector3(0, 0.1, 0), Vector3(w + 0.2, 0.3, d + 0.2), Palettes.CONCRETE)
	else:      # only its edge, because the real floor shows
		for s in [-1.0, 1.0]:
			g.box(Vector3(0, 0.1, s * d / 2), Vector3(w + 0.2, 0.3, 0.2), Palettes.CONCRETE)
			g.box(Vector3(s * w / 2, 0.1, 0), Vector3(0.2, 0.3, d + 0.2), Palettes.CONCRETE)
	for f in levels:
		for side in 4: _wall_row(f, side)
		if f > 0: _slab(f * FH, wall.lightened(0.15))
	if state == DAMAGED: _spill()
	_front_door()
	if cut >= 0: return
	_roof()
	_extras()


## Local frame of a wall: x runs along it, z points out of the building.
func _side(side: int) -> Transform3D:
	var half := d / 2 if side % 2 == 0 else w / 2
	var turn := Basis(Vector3.UP, PI / 2 * side)
	return Transform3D(turn, turn * Vector3(0, 0, half))


func _wall_row(f: int, side: int) -> void:
	var length := w if side % 2 == 0 else d
	var n := Geo.bays(length)
	var bw := length / n
	var s := _side(side)
	var keep := g.xf
	g.xf = keep * s
	for i in n:
		var at := Vector3((i + 0.5) * bw - length / 2, (f + 0.5) * FH, 0)
		var where := s * at
		if _gone(where): continue
		if holes.has(Vector3i(side, f, i)):   # jagged ends, a sill of rubble, and daylight
			for e in [-1.0, 1.0]:
				for k in 3: g.box(at + Vector3(e * (bw / 2 - 0.14 - 0.1 * (k % 2)), (k - 1) * FH / 3, -T / 2), Vector3(0.28 + 0.2 * (k % 2), FH / 3, T), wall.darkened(0.3))
			for k in 5: _chunk(Vector3(at.x + rng.randf_range(-0.8, 0.8), f * FH + 0.32, rng.randf_range(-0.9, 0.7)), rng.randf_range(0.25, 0.5), [wall.darkened(0.2), Palettes.CONCRETE][k % 2])
			continue
		var col := _burn(wall if f > 0 or p.group == "home" else wall.darkened(0.08), where)
		g.box(at - Vector3(0, 0, T / 2), Vector3(bw, FH, T), col, skin)
		var key := Vector3i(side, f, i)
		if windows.has(key):
			var ww: float = windows[key][0]
			var glass: Mesher = panes.get(windows[key][1], g)
			glass.xf = g.xf
			var big: bool = f == 0 and side == 0 and p.group in ["shop", "bar"]
			var wh := 2.0 if big else 1.5
			if big: ww = bw - 0.3
			elif look == GLASS_TOWER:
				ww = bw - 0.32
				wh = 2.3
			var y := Vector3(0, -0.1 if big else 0.1, 0)
			var smashed := state == DAMAGED and where.distance_to(hit) < reach * 1.8
			g.box(at + y, Vector3(ww + 0.24, wh + 0.24, 0.1), _burn(trim, where))
			glass.box(at + y + Vector3(0, 0, 0.03), Vector3(ww, wh, 0.1), Palettes.DARK if smashed else Palettes.GLASS,
				Mesher.PLAIN if smashed else Mesher.WINDOW, 0.05 if big else rng.randf_range(0.01, 1.0))
			if not big and p.style in ["house", "flats", "bank"]:
				g.box(at + Vector3(0, -wh / 2 - 0.06, 0.12), Vector3(ww + 0.4, 0.12, 0.3), _burn(trim, where))
	# A thin band marks each floor on taller buildings.
	if f > 0 and p.floors > 2 and state == INTACT:
		g.box(Vector3(0, f * FH, 0.02), Vector3(length + 0.1, 0.16, 0.14), trim if f == 1 else wall.darkened(0.12))
	if look >= 0 and state != DAMAGED: _trim_wall(f, length, n, bw)
	g.xf = keep


## What runs up and along a tower's walls. Drawn on top of the real windows and changes nothing behind them.
func _trim_wall(f: int, length: float, n: int, bw: float) -> void:
	var y := (f + 0.5) * FH
	match look:
		GLASS_TOWER:
			for i in n + 1: g.box(Vector3(i * bw - length / 2, y, 0.05), Vector3(0.1, FH, 0.1), trim)
			g.box(Vector3(0, f * FH + 0.05, 0.06), Vector3(length + 0.1, 0.12, 0.12), trim)
		STONE_TOWER:     # piers from the pavement to the sky
			for i in range(0, n + 1, 2): g.box(Vector3(i * bw - length / 2, y, 0.14), Vector3(0.42, FH, 0.3), wall.lightened(0.18))
			if f == 1 or f == int(p.floors) - 1: g.box(Vector3(0, f * FH, 0.2), Vector3(length + 0.7, 0.34, 0.44), trim, Mesher.PLAIN, 0.0, true)
		BRICK_TOWER:
			if f > 0 and f % 3 == 0: g.box(Vector3(0, f * FH, 0.14), Vector3(length + 0.45, 0.26, 0.32), trim, Mesher.PLAIN, 0.0, true)
		BALCONY_TOWER:
			if f > 0 and length > 8.0:
				for i in range(1, n - 1, 3):
					var x := (i + 1.0) * bw - length / 2
					g.box(Vector3(x, f * FH + 0.06, 0.5), Vector3(bw * 1.8, 0.14, 1.0), Palettes.CONCRETE, Mesher.PLAIN, 0.0, true)
					g.box(Vector3(x, f * FH + 0.62, 0.98), Vector3(bw * 1.8, 0.9, 0.07), trim, Mesher.PLAIN, 0.0, true)


## The top of a tower, which is what you know it by from across the city. Plant rooms and ornament: nobody lives up there.
func _crown() -> void:
	if _gone(Vector3(0, h, 0), 0.9): return
	match look:
		GLASS_TOWER:
			g.box(Vector3(0, h + 0.9, 0), Vector3(w * 0.72, 1.8, d * 0.72), wall.darkened(0.2))
			g.box(Vector3(0, h + 1.9, 0), Vector3(w * 0.74, 0.2, d * 0.74), Color("#7ff0e0"), Mesher.GLOW)
			_mast(Vector3(0, h + 1.8, 0), 7.0)
		STONE_TOWER:
			var at := h
			for k in 3:
				var s := 0.7 - k * 0.2
				var tall := 2.2 - k * 0.4
				g.box(Vector3(0, at + tall / 2, 0), Vector3(w * s, tall, d * s), wall.lightened(0.05 * k))
				g.box(Vector3(0, at + tall, 0), Vector3(w * s + 0.4, 0.22, d * s + 0.4), trim)
				at += tall
			g.drum(Vector3(0, at, 0), 1.1, 0.0, 4.5, 4, roof, Mesher.PLAIN, PI / 4)
			g.box(Vector3(0, at + 5.2, 0), Vector3(0.16, 1.8, 0.16), Palettes.GOLD, Mesher.GLOW)
		BRICK_TOWER:
			g.box(Vector3(0, h + 0.55, d / 2 - 0.05), Vector3(w + 0.9, 0.42, 1.0), trim, Mesher.PLAIN, 0.0, true)
			g.box(Vector3(0, h + 0.55, -d / 2 + 0.05), Vector3(w + 0.9, 0.42, 1.0), trim, Mesher.PLAIN, 0.0, true)
			_roof_junk()
			_water_tank()
		BALCONY_TOWER:       # a garden on the roof
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * w * 0.28, h + 0.35, 0), Vector3(w * 0.3, 0.5, d * 0.6), Color("#8a5a44"))
				for k in 3: g.blob(Vector3(s * w * 0.28, h + 1.2, (k - 1) * d * 0.2), Vector3(0.9, 0.8, 0.9), Color(pal.leaf[k % 3]), k)
			g.box(Vector3(0, h + 1.1, -d * 0.3), Vector3(3.0, 2.0, 2.4), wall.darkened(0.15))
	# A red lamp for aircraft on anything this tall.
	if int(p.floors) >= 12: g.blob(Vector3(w * 0.42, h + 1.4, -d * 0.42), Vector3.ONE * 0.32, Color("#ff3b30"), 0, Mesher.GLOW)


func _slab(y: float, col: Color) -> void:
	if state != DAMAGED:
		g.box(Vector3(0, y, 0), Vector3(w - T * 2, 0.2, d - T * 2), col, Mesher.GRAIN)
		return
	var nx := maxi(2, roundi(w / 1.6))
	var nz := maxi(2, roundi(d / 1.6))
	for i in nx:
		for j in nz:
			var at := Vector3((i + 0.5) * w / nx - w / 2, y, (j + 0.5) * d / nz - d / 2)
			if not _gone(at, rng.randf_range(0.75, 0.95)):
				g.box(at, Vector3(w / nx, 0.24, d / nz), _burn(col, at), Mesher.PLAIN, 0.0, true)


func _front_door() -> void:
	var wide := 2.0 if p.group != "home" else 1.2
	var z := d / 2
	var col := Color("#7a4a35") if p.group == "home" else Palettes.GLASS
	if p.style == "police": col = Palettes.POLICE
	var x: float = p.get("door_x", 0.0)
	g.box(Vector3(x, 1.25, z + 0.03), Vector3(wide + 0.3, 2.5, 0.14), trim)
	g.box(Vector3(x, 1.17, z + 0.07), Vector3(wide, 2.3, 0.14), col, Mesher.WINDOW if col == Palettes.GLASS else Mesher.PLAIN, 0.1)


# --- roofs ---

func _roof() -> void:
	match p.style:
		"house":
			# The ridge runs along the longer side.
			if d > w:
				var keep := g.xf
				g.xf = keep * Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)
				var was := [w, d, hit]
				w = was[1]; d = was[0]; hit = Vector3(-hit.z, hit.y, hit.x)
				_gable()
				w = was[0]; d = was[1]; hit = was[2]
				g.xf = keep
			else: _gable()
		"greenhouse": _glass_roof()
		"bank", "cityhall": _flat_roof(); _pediment()
		"factory": _flat_roof(); _sawtooth()
		_: _flat_roof()


func _flat_roof() -> void:
	_slab(h, roof)
	for side in 4:
		var length := w if side % 2 == 0 else d
		var n := Geo.bays(length)
		var s := _side(side)
		var keep := g.xf
		g.xf = keep * s
		for i in n:
			var at := Vector3((i + 0.5) * length / n - length / 2, h + 0.3, -0.1)
			if not _gone(s * at, 1.05): g.box(at, Vector3(length / n + 0.02, 0.7, 0.34), _burn(trim, s * at))
		g.xf = keep


## Panes on white bars.
func _glass_roof() -> void:
	var rise := 2.4
	var n := maxi(4, roundi(w / 2.0))
	for i in n:
		var a := i * w / n - w / 2
		var b := a + w / n
		for s in [-1.0, 1.0]:
			var pane := Color("#a9d8cf").lightened(0.06 * (i % 2))
			g.quad(Vector3(a, h, s * d / 2), Vector3(b, h, s * d / 2), Vector3(b, h + rise, 0), Vector3(a, h + rise, 0), pane, Vector3(0, 1, s), Mesher.WINDOW, 0.3)
	for i in n + 1:
		var x := i * w / n - w / 2
		for s in [-1.0, 1.0]:
			var slope := Vector2(d / 2, rise)
			g.box(Vector3(x, h + rise / 2 + 0.04, s * d / 4), Vector3(0.14, 0.14, slope.length()), trim, 1.0, 0.0, true, Basis(Vector3.RIGHT, s * atan2(rise, d / 2)))
	g.box(Vector3(0, h + rise + 0.05, 0), Vector3(w + 0.2, 0.18, 0.3), trim)
	for s in [-1.0, 1.0]: g.tri(Vector3(s * w / 2, h, -d / 2), Vector3(s * w / 2, h, d / 2), Vector3(s * w / 2, h + rise, 0), Color("#a9d8cf"), Mesher.WINDOW, 0.3, Vector3(s, 0, 0))


func _gable() -> void:
	var rise := d * 0.38
	var over := 0.45
	var n := maxi(3, roundi(w / 1.5))
	var full := w + over * 2
	for i in n:
		var x0 := i * full / n - full / 2
		var x1 := x0 + full / n
		for s in [-1.0, 1.0]:
			var mid := Vector3((x0 + x1) / 2, h + rise * 0.4, s * d * 0.25)
			if _gone(mid, 0.95): continue
			var eave := Vector3(0, h - 0.15, s * (d / 2 + over))
			var top := Vector3(0, h + rise, 0)
			var up := Vector3(0, 0.22, 0)
			var a := Vector3(x0, 0, 0)
			var b := Vector3(x1, 0, 0)
			var col := _burn(roof.lightened(0.03 * (i % 2)), mid)
			g.quad(eave + a + up, eave + b + up, top + b + up, top + a + up, col, Vector3(0, 1, s), Mesher.TILES)
			g.quad(eave + a, eave + b, top + b, top + a, col.darkened(0.3), Vector3(0, -1, -s))
			g.quad(eave + a, eave + b, eave + b + up, eave + a + up, trim, Vector3(0, 0, s))
			for e in [[a, -1.0], [b, 1.0]]:
				g.quad(eave + e[0], top + e[0], top + e[0] + up, eave + e[0] + up, col.darkened(0.15), Vector3(e[1], 0, 0))
	for s in [-1.0, 1.0]:
		var x: float = s * (w / 2)
		if _gone(Vector3(x, h + rise * 0.4, 0), 0.9): continue
		for k in [0.0, T]:
			g.tri(Vector3(x - s * k, h - 0.1, -d / 2), Vector3(x - s * k, h - 0.1, d / 2), Vector3(x - s * k, h + rise, 0), wall, skin, 0.0, Vector3(s if k == 0.0 else -s, 0, 0))


func _pediment() -> void:
	var z := d / 2
	if _gone(Vector3(0, h, z), 0.6): return
	var ww := minf(w - 1.0, 11.0) / 2
	var n := 4
	for i in n:
		var x := (i / (n - 1.0) * 2 - 1) * (ww - 0.6)
		if absf(x - float(p.get("door_x", 0.0))) < 1.5: continue
		g.drum(Vector3(x, 0.4, z + 0.5), 0.42, 0.34, h - 0.7, 8, trim)
		g.box(Vector3(x, 0.3, z + 0.5), Vector3(1.0, 0.4, 0.9), trim)
		g.box(Vector3(x, h - 0.2, z + 0.5), Vector3(1.0, 0.3, 0.9), trim)
	g.box(Vector3(0, h + 0.35, z + 0.35), Vector3(ww * 2 + 0.4, 0.8, 1.4), trim, Mesher.PLAIN, 0.0, true)
	var y := h + 0.75
	for q in [z + 1.0, z - 1.2]:
		g.tri(Vector3(-ww - 0.2, y, q), Vector3(ww + 0.2, y, q), Vector3(0, y + 1.9, q), wall, Mesher.PLAIN, 0.0, Vector3(0, 0, 1 if q > z else -1))
	for s in [-1.0, 1.0]:
		g.quad(Vector3(s * (ww + 0.4), y, z + 1.1), Vector3(s * (ww + 0.4), y, z - 1.2), Vector3(0, y + 2.1, z - 1.2), Vector3(0, y + 2.1, z + 1.1), roof, Vector3(s, 1, 0))
	var turn := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, y + 0.8, z + 1.0))
	var keep := g.xf
	g.xf = keep * turn
	g.drum(Vector3.ZERO, 0.55, 0.55, 0.16, 12, Palettes.GOLD, Mesher.GLOW)
	g.xf = keep


# --- what makes each kind recognisable ---

func _extras() -> void:
	var z := d / 2
	match p.style:
		"house":
			var cx := -signf(hit.x) * w * 0.28
			var dx: float = p.get("door_x", 0.0)
			g.box(Vector3(cx, h + w * 0.2, -d * 0.12), Vector3(0.8, w * 0.42, 0.8), Color("#9a5a48"), Mesher.BRICK)
			g.box(Vector3(dx, 2.75, z + 0.6), Vector3(2.4, 0.16, 1.4), roof, Mesher.PLAIN, 0.0, true)
			for s in [-1.0, 1.0]: g.box(Vector3(dx + s * 1.05, 1.4, z + 1.15), Vector3(0.14, 2.7, 0.14), trim)
		"flats":
			if look >= 0: _crown()
			else:
				_roof_junk()
				_water_tank()
			g.box(Vector3(float(p.door_x), 2.75, z + 0.6), Vector3(3.0, 0.18, 1.5), roof, Mesher.PLAIN, 0.0, true)   # a porch
		"police":
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 1.7, 3.0, z + 0.3), Vector3(0.5, 0.5, 0.5), Color("#4fa3ff"), Mesher.GLOW)
			g.box(Vector3(0, FH, z + 0.1), Vector3(w, 0.5, 0.25), Palettes.POLICE)
			_roof_junk()
			_mast(Vector3(-signf(hit.x) * w * 0.4, h, -d * 0.38), 5.0)
		"bar":
			_awning(Color("#8f2f4f"))
			var s := -signf(hit.x)
			var x := s * (w / 2 - 0.8)  # a neon glass on a post
			g.box(Vector3(x, h + 1.0, z - 0.4), Vector3(0.12, 2.0, 0.12), Palettes.STEEL)
			g.drum(Vector3(x, h + 2.2, z - 0.4), 0.1, 1.0, 1.1, 4, Palettes.NEON, Mesher.GLOW, PI / 4)
			g.box(Vector3(x, h + 1.9, z - 0.4), Vector3(0.12, 0.9, 0.12), Color("#59e0d0"), Mesher.GLOW)
			g.box(Vector3(x, h + 1.45, z - 0.4), Vector3(0.9, 0.12, 0.9), Color("#59e0d0"), Mesher.GLOW)
			_roof_junk()
		"clinic":
			var cx := -signf(hit.x) * w * 0.3
			g.box(Vector3(cx, h + 1.7, z - 0.3), Vector3(0.7, 2.1, 0.4), Color("#ff5a5a"), Mesher.GLOW, 0.0, true)
			g.box(Vector3(cx, h + 1.7, z - 0.3), Vector3(2.1, 0.7, 0.42), Color("#ff5a5a"), Mesher.GLOW, 0.0, true)
			_roof_junk()
		"pawnshop":
			_awning(Color("#8d63b0"))
			for q in [Vector3(-0.55, 0, 0), Vector3(0.55, 0, 0), Vector3(0, -0.75, 0)]:
				g.blob(Vector3(-signf(hit.x) * w * 0.36, h + 1.9, d / 2 - 0.4) + q, Vector3.ONE * 0.45, Palettes.GOLD, 0, Mesher.GLOW)
			g.box(Vector3(-signf(hit.x) * w * 0.36, h + 1.3, d / 2 - 0.4), Vector3(0.12, 2.4, 0.12), Palettes.STEEL)
		"diner":
			_awning(Color("#d9544d"))
			for q in [0, 1]: g.box(Vector3(0, h + 0.05 + q * 0.5, z + 0.12), Vector3(w, 0.12, 0.14), Color(["#ff6a5a", "#59e0d0"][q]), Mesher.GLOW)
			_roof_junk()
		"lab":
			if not _gone(Vector3(0, h, 0), 0.8):   # an observatory with its slit open
				var at := Vector3(-signf(hit.x) * w * 0.24, h, -d * 0.05)
				g.drum(at, 2.9, 2.9, 1.5, 12, trim)
				_dome(at + Vector3(0, 1.5, 0), 2.8, Color("#f4f8fa"))
				g.box(at + Vector3(0.7, 3.0, 1.9), Vector3(0.7, 2.0, 1.4), Color("#59e0d0"), Mesher.GLOW, 0.0, true, Basis(Vector3.RIGHT, -0.7))
			var dish := Vector3(signf(hit.x) * w * 0.3, h, -d * 0.2)
			g.box(dish + Vector3(0, 0.8, 0), Vector3(0.25, 1.6, 0.25), Palettes.STEEL)
			var keep := g.xf
			g.xf = keep * Transform3D(Basis(Vector3.RIGHT, 0.8), dish + Vector3(0, 1.7, 0))
			g.drum(Vector3.ZERO, 0.3, 1.5, 0.6, 10, Color("#f4f8fa"))
			g.box(Vector3(0, 1.0, 0), Vector3(0.12, 1.2, 0.12), Color("#ff4a3d"), Mesher.GLOW)
			g.xf = keep
			for i in 3: g.box(Vector3(0, FH * (i + 1) - 0.1, z + 0.14), Vector3(w, 0.12, 0.1), Color("#59e0d0"), Mesher.GLOW)
		"newspaper":
			_roof_junk()
			if not _gone(Vector3(0, h + 2, z), 0.7):   # the front page, up on the roof
				var at := Vector3(0, h + 3.6, z - 1.0)
				for s in [-1.0, 1.0]: g.box(at + Vector3(s * 2.2, -2.0, -0.3), Vector3(0.18, 4.4, 0.18), Palettes.STEEL)
				g.box(at, Vector3(5.6, 5.4, 0.3), Color("#f6f0dc"), Mesher.PLAIN, 0.0, true)
				g.box(at + Vector3(0, 2.0, 0.17), Vector3(5.0, 0.75, 0.06), Palettes.DARK)
				g.box(at + Vector3(0, 1.3, 0.17), Vector3(5.0, 0.12, 0.06), Color("#c43a3a"), Mesher.GLOW)
				g.box(at + Vector3(-1.2, -0.1, 0.17), Vector3(2.5, 2.1, 0.06), Color("#8a93a0"))
				for i in 5: g.box(at + Vector3(1.5, 0.8 - i * 0.42, 0.17), Vector3(2.0, 0.16, 0.06), Color("#8d8678"))
				for i in 3: g.box(at + Vector3(0, -1.55 - i * 0.4, 0.17), Vector3(5.0, 0.16, 0.06), Color("#8d8678"))
				for s in [-1.8, 0.0, 1.8]: g.box(at + Vector3(s, -2.9, 0.9), Vector3(0.4, 0.2, 0.3), Color("#ffe2a0"), Mesher.GLOW, 0.0, true)
		"hospital":
			g.box(Vector3(float(p.get("door_x", 0.0)), 3.1, z + 1.0), Vector3(6.0, 0.3, 2.2), Color("#d64545"), Mesher.PLAIN, 0.0, true)
			for s in [-1.0, 1.0]:
				var at := Vector3(s * w * 0.4, h - 2.0, z + 0.15)
				if _gone(at): continue
				g.box(at, Vector3(0.8, 2.6, 0.25), Color("#ff5a5a"), Mesher.GLOW)
				g.box(at, Vector3(2.6, 0.8, 0.27), Color("#ff5a5a"), Mesher.GLOW)
			if not _gone(Vector3(0, h, 0), 0.8): _helipad(Color("#b8463f"))
			_roof_junk()
		"firehouse":
			var dx: float = p.get("door_x", 0.0)
			for s in [-1.0, 1.0]:   # doors for the engines
				var x: float = dx + s * 4.2
				if absf(x) > w / 2 - 1.7: continue
				g.box(Vector3(x, 1.55, z + 0.06), Vector3(3.2, 3.1, 0.14), trim)
				g.box(Vector3(x, 1.45, z + 0.1), Vector3(2.8, 2.8, 0.14), Color("#d6382f"))
				for i in 3: g.box(Vector3(x, 0.9 + i * 0.7, z + 0.18), Vector3(2.7, 0.07, 0.04), Color("#8f2620"))
			var tower := Vector3(-signf(hit.x) * (w / 2 - 1.8), h, -d * 0.2)
			g.box(tower + Vector3(0, 2.6, 0), Vector3(2.8, 5.2, 2.8), wall)
			g.drum(tower + Vector3(0, 5.2, 0), 2.4, 0.0, 1.6, 4, roof, Mesher.PLAIN, PI / 4)
			for s in [0.0, PI / 2]: g.box(tower + Vector3(0, 4.0, 0), Vector3(1.0, 1.4, 2.95), Palettes.DARK, Mesher.PLAIN, 0.0, false, Basis(Vector3.UP, s))
			g.box(tower + Vector3(0, 7.0, 0), Vector3(0.4, 0.5, 0.4), Color("#ff4a3d"), Mesher.GLOW)
		"school":
			var at := Vector3(0, h, z - 1.7)
			if not _gone(at, 0.7):   # a clock and a bell
				g.box(at + Vector3(0, 1.9, 0), Vector3(3.2, 3.8, 3.0), wall)
				g.drum(at + Vector3(0, 3.8, 0), 2.5, 0.0, 2.6, 4, roof, Mesher.PLAIN, PI / 4)
				_clock_face(at + Vector3(0, 2.5, 1.52), 1.0)
			g.box(Vector3(-w * 0.42, h + 2.4, z - 0.6), Vector3(0.1, 4.8, 0.1), Palettes.STEEL)
			g.box(Vector3(-w * 0.42 + 0.95, h + 4.2, z - 0.6), Vector3(1.8, 1.0, 0.05), Color("#3f78c4"))
			_roof_junk()
		"factory":
			for i in 2:
				var at := Vector3(-signf(hit.x) * w * (0.40 - i * 0.13), h, -d * 0.32)
				g.drum(at, 1.0, 0.75, 8.0 - i * 1.5, 10, Color("#8f5a4c"))
				for k in 2: g.drum(at + Vector3(0, 6.6 - i * 1.5 - k * 1.3, 0), 0.92, 0.88, 0.55, 10, Palettes.PAINT)
		"cityhall":
			if not _gone(Vector3(0, h, 0), 0.8):
				g.drum(Vector3(0, h, -0.8), 3.6, 3.6, 2.2, 14, wall)
				for i in 10:
					var a := TAU * i / 10
					g.box(Vector3(cos(a) * 3.7, h + 1.1, sin(a) * 3.7 - 0.8), Vector3(0.35, 2.2, 0.35), trim)
				g.drum(Vector3(0, h + 2.2, -0.8), 4.0, 4.0, 0.3, 14, trim)
				_dome(Vector3(0, h + 2.5, -0.8), 3.5, roof)
				g.drum(Vector3(0, h + 5.9, -0.8), 0.6, 0.5, 1.3, 8, trim)
				g.drum(Vector3(0, h + 7.2, -0.8), 0.55, 0.0, 1.8, 8, Palettes.GOLD, Mesher.GLOW)
		"garage":
			var dx: float = p.get("door_x", 0.0)
			for s in [-1.0, 1.0]:   # roller doors in warning stripes
				var x: float = dx + s * 3.6
				if absf(x) > w / 2 - 1.6: continue
				g.box(Vector3(x, 1.4, z + 0.08), Vector3(3.0, 2.8, 0.14), Color("#cfd6dc"))
				for i in 4: g.box(Vector3(x, 0.5 + i * 0.62, z + 0.16), Vector3(2.9, 0.08, 0.04), Palettes.STEEL)
				for i in 6: g.box(Vector3(x - 1.25 + i * 0.5, 2.72, z + 0.17), Vector3(0.5, 0.26, 0.05), Palettes.GOLD if i % 2 == 0 else Palettes.DARK)
			var at := Vector3(-signf(hit.x) * (w / 2 - 1.6), h + 1.9, z - 0.7)   # a giant tyre
			g.box(at - Vector3(0, 1.2, 0), Vector3(0.2, 1.6, 0.2), Palettes.STEEL)
			var keep := g.xf
			g.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(0, 0.3, -0.35))
			g.drum(Vector3.ZERO, 1.5, 1.5, 0.7, 14, Palettes.DARK)
			g.drum(Vector3(0, 0.68, 0), 0.85, 0.85, 0.08, 12, Palettes.GOLD, Mesher.GLOW)
			g.xf = keep
			_roof_junk()
		"greenhouse":
			for side in 4:   # glass from the ground up
				var length := w if side % 2 == 0 else d
				var n := Geo.bays(length)
				var keep := g.xf
				g.xf = keep * _side(side)
				for i in n:
					var x := (i + 0.5) * length / n - length / 2
					if holes.has(Vector2i(side, i)): continue
					if side == 0 and absf(x - float(p.get("door_x", 0.0))) < 1.9: continue
					g.box(Vector3(x, 1.75, 0.02), Vector3(length / n - 0.22, 2.3, 0.1), Color("#a9d8cf"), Mesher.WINDOW, 0.3)
				g.xf = keep
		"workshop":
			_awning(Color("#e0a03f"))
			var at := Vector3(-signf(hit.x) * w * 0.3, h, -d * 0.3)
			g.box(at + Vector3(0, 1.5, 0), Vector3(1.1, 3.0, 1.1), Color("#9a5a48"))
			g.box(at + Vector3(0, 3.05, 0), Vector3(1.35, 0.25, 1.35), trim)
			var keep := g.xf   # a cog over the door
			g.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(signf(hit.x) * w * 0.32, h + 1.6, z - 0.4))
			g.drum(Vector3.ZERO, 0.95, 0.95, 0.3, 12, Palettes.STEEL)
			for i in 8: g.box(Vector3(cos(i * TAU / 8) * 1.05, 0.15, sin(i * TAU / 8) * 1.05), Vector3(0.4, 0.3, 0.4), Palettes.STEEL, 1.0, 0.0, true, Basis(Vector3.UP, -i * TAU / 8))
			g.drum(Vector3(0, 0.28, 0), 0.4, 0.4, 0.06, 10, Palettes.GOLD, Mesher.GLOW)
			g.xf = keep
			g.box(Vector3(signf(hit.x) * w * 0.32, h + 0.4, z - 0.25), Vector3(0.14, 0.9, 0.14), Palettes.STEEL)
		"office": _tower_top()
		"bank", "park": pass
		_:
			_awning(Color(Palettes.AWNINGS[int(p.id) % 5]))
			_roof_junk()


func _dome(at: Vector3, size: float, col: Color) -> void:
	var last := size
	for i in range(1, 5):
		var a := PI / 2 * i / 4.0
		var now := size * cos(a)
		g.drum(at + Vector3(0, size * sin(a - PI / 8), 0), last, maxf(now, 0.0), size * (sin(a) - sin(a - PI / 8)), 14, col.darkened(0.04 * (i % 2)))
		last = now


## Saw teeth with glass on the steep side, the way factories let in light.
func _sawtooth() -> void:
	var n := maxi(3, roundi(w / 5.0))
	var span := (w - 1.0) / n
	var zz := d / 2 - 0.6
	for i in n:
		var a := i * span - w / 2 + 0.5
		var b := a + span
		if _gone(Vector3((a + b) / 2, h, 0), 1.0): continue
		var y := h + 0.1
		g.quad(Vector3(a, y, -zz), Vector3(a, y, zz), Vector3(a, y + 2.2, zz), Vector3(a, y + 2.2, -zz), Palettes.GLASS, Vector3(-1, 0, 0), Mesher.WINDOW, 0.2 + 0.1 * i)
		g.quad(Vector3(a, y + 2.2, -zz), Vector3(a, y + 2.2, zz), Vector3(b, y, zz), Vector3(b, y, -zz), roof.lightened(0.08), Vector3(1, 1, 0))
		for s in [-1.0, 1.0]: g.tri(Vector3(a, y, s * zz), Vector3(b, y, s * zz), Vector3(a, y + 2.2, s * zz), wall, Mesher.PLAIN, 0.0, Vector3(0, 0, s))


## Each tower ends its own way, so the skyline is not a row of boxes.
func _tower_top() -> void:
	if _gone(Vector3(0, h, 0), 0.9): return
	match int(p.id) % 4:
		0:
			for i in 3: g.box(Vector3(0, h + 0.9 + i * 1.8, 0), Vector3(w * (0.72 - i * 0.18), 1.8, d * (0.72 - i * 0.18)), wall.lightened(0.05 * i))
			_mast(Vector3(0, h + 5.4, 0), 7.0)
		1:
			g.drum(Vector3(0, h, 0), minf(w, d) * 0.62, 0.0, 8.0, 4, trim, Mesher.PLAIN, PI / 4)
			g.box(Vector3(0, h + 8.0, 0), Vector3(0.3, 1.6, 0.3), Color("#ff4a3d"), Mesher.GLOW)
		2: _helipad(Color("#3f6f9c"))
		3:
			g.box(Vector3(0, h + 1.2, 0), Vector3(w * 0.6, 2.4, d * 0.5), roof)
			for s in [-1.0, 1.0]: g.box(Vector3(0, h + 2.0, s * d * 0.25), Vector3(w * 0.6, 0.35, 0.12), Color("#59e0d0"), Mesher.GLOW)
			_water_tank()
	for i in int(p.floors):   # bright corners make them read as towers from far off
		for s in [-1.0, 1.0]: g.box(Vector3(s * (w / 2), (i + 0.5) * FH, d / 2), Vector3(0.4, FH, 0.4), trim)


func _helipad(col: Color) -> void:
	g.drum(Vector3(0, h + 0.1, -0.5), 3.4, 3.4, 0.02, 16, col)   # painted on, so people can stand on it
	g.drum(Vector3(0, h + 0.12, -0.5), 2.9, 2.9, 0.01, 16, col.darkened(0.15))
	for q in [[-0.8, 0.0, 0.4, 2.6], [0.8, 0.0, 0.4, 2.6], [0.0, 0.0, 1.3, 0.4]]:
		g.box(Vector3(q[0], h + 0.12, q[1] - 0.5), Vector3(q[2], 0.05, q[3]), Palettes.PAINT)


func _clock_face(at: Vector3, size: float) -> void:
	var keep := g.xf
	g.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI / 2), at)
	g.drum(Vector3.ZERO, size, size, 0.1, 12, Color("#fff0c4"), Mesher.GLOW)
	g.xf = keep
	g.box(at + Vector3(0, size * 0.3, 0.13), Vector3(0.1, size * 0.65, 0.05), Palettes.DARK)
	g.box(at + Vector3(size * 0.22, 0, 0.13), Vector3(size * 0.5, 0.1, 0.05), Palettes.DARK)


func _awning(col: Color) -> void:
	var n := int(w / 0.9)
	var z := d / 2
	for i in n:
		var x0 := i * w / n - w / 2
		var x1 := x0 + w / n
		if _gone(Vector3(x0, 2.7, z), 0.9): continue
		var tint := col if i % 2 == 0 else Palettes.PAINT
		g.quad(Vector3(x0, 3.05, z), Vector3(x1, 3.05, z), Vector3(x1, 2.55, z + 1.3), Vector3(x0, 2.55, z + 1.3), tint, Vector3(0, 1, 0.4))
		g.quad(Vector3(x0, 3.04, z), Vector3(x1, 3.04, z), Vector3(x1, 2.54, z + 1.3), Vector3(x0, 2.54, z + 1.3), tint.darkened(0.3), Vector3(0, -1, -0.4))
		g.quad(Vector3(x0, 2.3, z + 1.3), Vector3(x1, 2.3, z + 1.3), Vector3(x1, 2.55, z + 1.3), Vector3(x0, 2.55, z + 1.3), tint, Vector3(0, 0, 1))


func _roof_junk() -> void:
	for v in p.roof.vents:
		var at := Vector3(v.x, h + 0.6, v.z)
		if _gone(at, 1.1): continue
		g.box(at, Vector3(v.wide, v.tall, 1.3), Palettes.STEEL)
		g.drum(at + Vector3(0, v.tall / 2, 0), 0.4, 0.4, 0.12, 8, Palettes.DARK)


func _water_tank() -> void:
	var at := Vector3(-signf(hit.x) * w * 0.28, h, -d * 0.25)
	for s in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
		g.box(at + s * 0.7 + Vector3(0, 0.8, 0), Vector3(0.14, 1.6, 0.14), Palettes.DARK)
	g.drum(at + Vector3(0, 1.5, 0), 1.15, 1.15, 1.8, 10, Color("#94694a"))
	g.drum(at + Vector3(0, 3.3, 0), 1.3, 0.0, 0.8, 10, roof)


func _mast(at: Vector3, tall: float) -> void:
	g.box(at + Vector3(0, tall / 2, 0), Vector3(0.14, tall, 0.14), Palettes.STEEL)
	for i in 3: g.box(at + Vector3(0, tall * (0.5 + i * 0.17), 0), Vector3(1.4 - i * 0.35, 0.08, 0.08), Palettes.STEEL)
	g.box(at + Vector3(0, tall, 0), Vector3(0.26, 0.26, 0.26), Color("#ff4a3d"), Mesher.GLOW)


# --- damage ---

func _chunk(at: Vector3, size: float, col: Color) -> void:
	var turn := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
	g.box(at, Vector3(size * rng.randf_range(0.7, 1.5), size * rng.randf_range(0.3, 0.6), size), col, Mesher.PLAIN, 0.0, true, turn)


## Broken pieces under the hole. They stay within a step of the wall, off the pavement.
func _spill() -> void:
	for i in 26:
		var at := Vector3(hit.x + rng.randf_range(-1, 1) * reach * 0.7, 0.35, hit.z + rng.randf_range(-1, 1) * reach * 0.7)
		at.x = clampf(at.x, -w / 2 - 0.6, w / 2 + 0.6)
		at.z = clampf(at.z, -d / 2, d / 2 + 0.6)
		if absf(at.x) < 1.6 and at.z > d / 2 - 1.0: continue  # keep the doorway clear
		_chunk(at, rng.randf_range(0.35, 0.95), [wall.darkened(0.2), Palettes.CONCRETE, roof, Palettes.DARK][i % 4])


func _rubble() -> void:
	g.box(Vector3(0, 0.05, 0), Vector3(w + 0.2, 0.2, d + 0.2), Color("#6f6a64"))
	# Stubs of the old walls, still in the building's own colours.
	for side in 4:
		var length := w if side % 2 == 0 else d
		var n := Geo.bays(length) * 2
		var keep := g.xf
		g.xf = keep * _side(side)
		for i in n:
			var tall := rng.randf_range(0.2, 1.3)
			if rng.randf() < 0.18: tall = rng.randf_range(1.8, 3.4)
			tall *= maxf(1.0 - done, 0.05)
			var x := (i + 0.5) * length / n - length / 2
			if side == 0 and absf(x) < 1.2: continue
			g.box(Vector3(x, tall / 2, -T / 2), Vector3(length / n, tall, T * 1.4), wall.darkened(rng.randf_range(0.1, 0.35)))
		g.xf = keep
	var left := 1.0 - done
	var peak := minf(1.2 + p.floors * 0.55, 4.0) * lerpf(0.25, 1.0, left)
	if left > 0.0: g.blob(Vector3(0, 0, 0), Vector3(w * 0.4 * sqrt(left) + 0.1, peak * 0.85, d * 0.4 * sqrt(left) + 0.1), Color("#77716b"), int(p.id))
	for i in int(w * d * 0.55 * left):
		var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var y := maxf(0.0, 1.0 - u.length()) * peak
		_chunk(Vector3(u.x * (w / 2 - 0.4), y + 0.25, u.y * (d / 2 - 0.4)), rng.randf_range(0.4, 1.5),
			[wall.darkened(0.15), wall.darkened(0.3), Palettes.CONCRETE, roof, Color("#5b5753")][i % 5])
	for i in ceili(7 * left):  # bent steel
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)))
		g.box(Vector3(rng.randf_range(-0.3, 0.3) * w, peak * 0.7, rng.randf_range(-0.3, 0.3) * d), Vector3(0.12, 3.2, 0.12), Color("#8a5a3c"), Mesher.PLAIN, 0.0, true, turn)


## The walls stand as high as the work has got, and the bricks that are paid for but not laid yet wait beside the door.
func _rebuilding() -> void:
	g.box(Vector3(0, 0.05, 0), Vector3(w + 0.2, 0.2, d + 0.2), Palettes.CONCRETE)
	var up: float = done * h
	var whole := int(up / FH)
	for f in whole:
		for side in 4: _wall_row(f, side)
		if f + 1 < int(p.floors): _slab((f + 1) * FH, Palettes.CONCRETE)
	var part := up - whole * FH
	if whole > 0: _front_door()
	if whole < int(p.floors) and part > 0.1:
		for side in 4:
			var length := w if side % 2 == 0 else d
			var n := Geo.bays(length)
			var bw := length / n
			var keep := g.xf
			g.xf = keep * _side(side)
			for i in n:
				var tall := minf(part, 0.9) if windows.has(Vector3i(side, whole, i)) else part
				var from: float = (i * bw) - length / 2
				var parts := [[from, from + bw]]
				if side == 0 and whole == 0:      # nobody bricks up the doorway
					var x: float = p.get("door_x", 0.0)
					parts = [[from, minf(from + bw, x - 1.0)], [maxf(from, x + 1.0), from + bw]]
				for q in parts:
					if q[1] - q[0] > 0.05: g.box(Vector3((q[0] + q[1]) / 2, whole * FH + tall / 2, -T / 2), Vector3(q[1] - q[0], tall, T), wall, Mesher.BRICK)
			g.xf = keep
	for k in mini(found, 24):      # laid out along the front, on the other side of the door
		var at := Vector3(clampf(p.get("door_x", 0.0) - 1.9, -w / 2 + 1.0, w / 2) - (k % 6) * 0.62, 0.35 + (k / 12) * 0.42, d / 2 - 0.9 - (k / 6 % 2) * 0.6)
		g.box(at, Vector3(0.44, 0.38, 0.4), [Color("#b98a55"), Color("#7f8fa6"), Color("#a86a5a")][k % 3])
	for k in waiting:
		var x: float = clampf(p.get("door_x", 0.0) + 2.6, 0.0, w / 2 - 1.2)
		g.box(Vector3(x + (k % 2) * 1.05, 0.4 + (k / 2 % 3) * 0.62, d / 2 - 1.0 - (k / 6) * 1.0), Vector3(0.95, 0.6, 0.8), wall.darkened(0.08 * (k % 3)), Mesher.BRICK)
