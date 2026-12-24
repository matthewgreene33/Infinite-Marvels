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


static func make(place: Dictionary, theme: Dictionary, map_seed: int, damage: int) -> Mesher:
	var b := Building.new()
	b.p = place
	b.pal = theme
	b.state = damage
	b.rng.seed = hash([map_seed, int(place.id), "look"])
	b._run()
	return b.g


static func frame(place: Dictionary) -> Transform3D:
	var r := Geo.rect(place.rect)
	var c := r.get_center()
	return Transform3D(Basis(Vector3.UP, [PI, PI / 2, 0.0, -PI / 2][int(place.facing)]), Vector3(c.x, 0.15, c.y))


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
	for q in p.windows:
		windows[Vector3i(int(q.side), int(q.floor), int(q.bay))] = float(q.width)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	hit = Vector3(side * w * 0.42, h * rng.randf_range(0.72, 0.95), d * rng.randf_range(0.2, 0.45))
	reach = clampf(maxf(w, h) * 0.42, 3.4, 6.5)
	match state:
		RUBBLE: _rubble()
		REBUILDING: _rebuilding()
		_: _standing(int(p.floors))


func _pick(a: Array) -> Color: return Color(a[rng.randi_range(0, a.size() - 1)])
func _gone(at: Vector3, scale := 1.0) -> bool: return state == DAMAGED and at.distance_to(hit) < reach * scale
func _burn(col: Color, at: Vector3) -> Color:
	if state != DAMAGED: return col
	return col.lerp(Palettes.DARK, clampf(1.7 - at.distance_to(hit) / reach, 0.0, 0.8))


# --- walls and floors ---

func _standing(levels: int) -> void:
	g.box(Vector3(0, 0.1, 0), Vector3(w + 0.2, 0.3, d + 0.2), Palettes.CONCRETE)
	for f in levels:
		for side in 4: _wall_row(f, side)
		if f > 0: _slab(f * FH, wall.lightened(0.15))
	if state == DAMAGED: _spill()
	_front_door()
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
		var col := _burn(wall if f > 0 or p.group == "home" else wall.darkened(0.08), where)
		g.box(at - Vector3(0, 0, T / 2), Vector3(bw, FH, T), col)
		var key := Vector3i(side, f, i)
		if windows.has(key):
			var ww: float = windows[key]
			var big: bool = f == 0 and side == 0 and p.group in ["shop", "bar"]
			var wh := 2.0 if big else 1.5
			if big: ww = bw - 0.3
			var y := Vector3(0, -0.1 if big else 0.1, 0)
			var smashed := state == DAMAGED and where.distance_to(hit) < reach * 1.8
			g.box(at + y, Vector3(ww + 0.24, wh + 0.24, 0.1), _burn(trim, where))
			g.box(at + y + Vector3(0, 0, 0.03), Vector3(ww, wh, 0.1), Palettes.DARK if smashed else Palettes.GLASS,
				Mesher.PLAIN if smashed else Mesher.WINDOW, 0.05 if big else rng.randf_range(0.01, 1.0))
			if not big and p.style in ["house", "flats", "bank"]:
				g.box(at + Vector3(0, -wh / 2 - 0.06, 0.12), Vector3(ww + 0.4, 0.12, 0.3), _burn(trim, where))
	# A thin band marks each floor on taller buildings.
	if f > 0 and p.floors > 2 and state == INTACT:
		g.box(Vector3(0, f * FH, 0.02), Vector3(length + 0.1, 0.16, 0.14), trim if f == 1 else wall.darkened(0.12))
	g.xf = keep


func _slab(y: float, col: Color) -> void:
	if state != DAMAGED:
		g.box(Vector3(0, y, 0), Vector3(w - T * 2, 0.2, d - T * 2), col)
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
		"bank": _flat_roof(); _pediment()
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
			g.quad(eave + a + up, eave + b + up, top + b + up, top + a + up, col, Vector3(0, 1, s))
			g.quad(eave + a, eave + b, top + b, top + a, col.darkened(0.3), Vector3(0, -1, -s))
			g.quad(eave + a, eave + b, eave + b + up, eave + a + up, trim, Vector3(0, 0, s))
			for e in [[a, -1.0], [b, 1.0]]:
				g.quad(eave + e[0], top + e[0], top + e[0] + up, eave + e[0] + up, col.darkened(0.15), Vector3(e[1], 0, 0))
	for s in [-1.0, 1.0]:
		var x: float = s * (w / 2)
		if _gone(Vector3(x, h + rise * 0.4, 0), 0.9): continue
		for k in [0.0, T]:
			g.tri(Vector3(x - s * k, h - 0.1, -d / 2), Vector3(x - s * k, h - 0.1, d / 2), Vector3(x - s * k, h + rise, 0), wall, Mesher.PLAIN, 0.0, Vector3(s if k == 0.0 else -s, 0, 0))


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
			g.box(Vector3(cx, h + w * 0.2, -d * 0.12), Vector3(0.8, w * 0.42, 0.8), Color("#9a5a48"))
			g.box(Vector3(dx, 2.75, z + 0.6), Vector3(2.4, 0.16, 1.4), roof, Mesher.PLAIN, 0.0, true)
			for s in [-1.0, 1.0]: g.box(Vector3(dx + s * 1.05, 1.4, z + 1.15), Vector3(0.14, 2.7, 0.14), trim)
		"flats":
			_roof_junk(rng.randi_range(1, 3))
			if rng.randf() < 0.6: _water_tank()
			if state == INTACT:
				for f in range(1, int(p.floors)):  # balconies
					var x := -w / 2 + w / Geo.bays(w) * 0.5
					for s in [-1.0, 1.0]:
						g.box(Vector3(s * x, f * FH + 0.12, z + 0.5), Vector3(2.0, 0.14, 1.0), Palettes.CONCRETE, Mesher.PLAIN, 0.0, true)
						g.box(Vector3(s * x, f * FH + 0.6, z + 0.96), Vector3(2.0, 0.75, 0.07), roof)
		"police":
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 1.7, 3.0, z + 0.3), Vector3(0.5, 0.5, 0.5), Color("#4fa3ff"), Mesher.GLOW)
			g.box(Vector3(0, FH, z + 0.1), Vector3(w, 0.5, 0.25), Palettes.POLICE)
			if not _gone(Vector3(0, h, 0), 0.8):
				g.drum(Vector3(0, h + 0.1, -0.5), 3.0, 3.0, 0.2, 16, Color("#56607a"))
				for q in [[-0.7, 0.0, 0.35, 2.2], [0.7, 0.0, 0.35, 2.2], [0.0, 0.0, 1.1, 0.35]]:
					g.box(Vector3(q[0], h + 0.33, q[1] - 0.5), Vector3(q[2], 0.08, q[3]), Palettes.PAINT)
			_mast(Vector3(-signf(hit.x) * w * 0.4, h, -d * 0.38), 5.0)
		"bar":
			_awning(Color("#8f2f4f"))
			var s := -signf(hit.x)
			var x := s * (w / 2 - 0.8)  # a neon glass on a post
			g.box(Vector3(x, h + 1.0, z - 0.4), Vector3(0.12, 2.0, 0.12), Palettes.STEEL)
			g.drum(Vector3(x, h + 2.2, z - 0.4), 0.1, 1.0, 1.1, 4, Palettes.NEON, Mesher.GLOW, PI / 4)
			g.box(Vector3(x, h + 1.9, z - 0.4), Vector3(0.12, 0.9, 0.12), Color("#59e0d0"), Mesher.GLOW)
			g.box(Vector3(x, h + 1.45, z - 0.4), Vector3(0.9, 0.12, 0.9), Color("#59e0d0"), Mesher.GLOW)
			_roof_junk(1)
		"clinic":
			var cx := -signf(hit.x) * w * 0.3
			g.box(Vector3(cx, h + 1.7, z - 0.3), Vector3(0.7, 2.1, 0.4), Color("#ff5a5a"), Mesher.GLOW, 0.0, true)
			g.box(Vector3(cx, h + 1.7, z - 0.3), Vector3(2.1, 0.7, 0.42), Color("#ff5a5a"), Mesher.GLOW, 0.0, true)
			_roof_junk(2)
		"pawnshop":
			_awning(Color("#8d63b0"))
			for q in [Vector3(-0.55, 0, 0), Vector3(0.55, 0, 0), Vector3(0, -0.75, 0)]:
				g.blob(Vector3(-signf(hit.x) * w * 0.36, h + 1.9, d / 2 - 0.4) + q, Vector3.ONE * 0.45, Palettes.GOLD, 0, Mesher.GLOW)
			g.box(Vector3(-signf(hit.x) * w * 0.36, h + 1.3, d / 2 - 0.4), Vector3(0.12, 2.4, 0.12), Palettes.STEEL)
		"diner":
			_awning(Color("#d9544d"))
			for q in [0, 1]: g.box(Vector3(0, FH * (1 + q) * 0.98 - 0.1, z + 0.12), Vector3(w, 0.14, 0.14), Color(["#ff6a5a", "#59e0d0"][q]), Mesher.GLOW)
			_roof_junk(2)
		"bank", "park": pass
		_:
			_awning(Color(Palettes.AWNINGS[int(p.id) % 5]))
			_roof_junk(rng.randi_range(1, 2))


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


func _roof_junk(count: int) -> void:
	for i in count:
		var at := Vector3(rng.randf_range(-0.32, 0.32) * w, h + 0.6, rng.randf_range(-0.35, 0.1) * d)
		var tall := rng.randf_range(0.8, 1.4)
		if _gone(at, 1.1): continue
		g.box(at, Vector3(rng.randf_range(1.2, 2.2), tall, 1.3), Palettes.STEEL)
		g.drum(at + Vector3(0, tall / 2, 0), 0.4, 0.4, 0.12, 8, Palettes.DARK)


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
			var x := (i + 0.5) * length / n - length / 2
			if side == 0 and absf(x) < 1.2: continue
			g.box(Vector3(x, tall / 2, -T / 2), Vector3(length / n, tall, T * 1.4), wall.darkened(rng.randf_range(0.1, 0.35)))
		g.xf = keep
	var peak := minf(1.2 + p.floors * 0.55, 4.0)
	g.blob(Vector3(0, 0, 0), Vector3(w * 0.4, peak * 0.85, d * 0.4), Color("#77716b"), int(p.id))
	for i in int(w * d * 0.55):
		var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var y := maxf(0.0, 1.0 - u.length()) * peak
		_chunk(Vector3(u.x * (w / 2 - 0.4), y + 0.25, u.y * (d / 2 - 0.4)), rng.randf_range(0.4, 1.5),
			[wall.darkened(0.15), wall.darkened(0.3), Palettes.CONCRETE, roof, Color("#5b5753")][i % 5])
	for i in 7:  # bent steel
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)))
		g.box(Vector3(rng.randf_range(-0.3, 0.3) * w, peak * 0.7, rng.randf_range(-0.3, 0.3) * d), Vector3(0.12, 3.2, 0.12), Color("#8a5a3c"), Mesher.PLAIN, 0.0, true, turn)


## Lower floors are finished, the next one is a bare frame, and scaffolding wraps the front.
func _rebuilding() -> void:
	var done := maxi(0, int(p.floors) / 2)
	g.box(Vector3(0, 0.1, 0), Vector3(w + 0.2, 0.3, d + 0.2), Palettes.CONCRETE)
	for f in done:
		for side in 4: _wall_row(f, side)
	if done > 0: _front_door()
	var nx := Geo.bays(w) / 2 + 1
	for f in range(done, int(p.floors)):
		_slab(f * FH + 0.1, Palettes.CONCRETE)
		for i in nx + 1:
			for s in [-1.0, 1.0]:
				g.box(Vector3((float(i) / nx - 0.5) * (w - 0.5), (f + 0.5) * FH, s * (d / 2 - 0.25)), Vector3(0.32, FH, 0.32), Color("#c9854a"))
		for s in [-1.0, 1.0]:
			g.box(Vector3(0, (f + 1) * FH - 0.1, s * (d / 2 - 0.25)), Vector3(w - 0.2, 0.28, 0.28), Color("#c9854a"), Mesher.PLAIN, 0.0, true)
			g.box(Vector3(s * (w / 2 - 0.25), (f + 1) * FH - 0.1, 0), Vector3(0.28, 0.28, d - 0.2), Color("#c9854a"), Mesher.PLAIN, 0.0, true)
	var z := d / 2 + 0.75
	var n := maxi(3, roundi(w / 2.2))
	for i in n + 1:
		g.box(Vector3((float(i) / n - 0.5) * w, h / 2 + 0.5, z), Vector3(0.09, h + 1, 0.09), Palettes.GOLD)
	for f in range(1, int(p.floors) + 1):
		g.box(Vector3(0, f * FH - 0.5, z - 0.3), Vector3(w, 0.1, 0.8), Color("#b98a55"), Mesher.PLAIN, 0.0, true)
		g.box(Vector3(0, f * FH + 0.5, z), Vector3(w, 0.08, 0.08), Palettes.GOLD, Mesher.PLAIN, 0.0, true)
	g.box(Vector3(-w * 0.22, h * 0.62, z + 0.06), Vector3(w * 0.4, h * 0.42, 0.05), Color("#4f9fc4"), Mesher.PLAIN, 0.0, true)
	if p.floors > 1:  # crane
		var at := Vector3(w * 0.32, 0, -d * 0.3)
		var top := h + 7.0
		g.box(at + Vector3(0, top / 2, 0), Vector3(0.6, top, 0.6), Palettes.GOLD)
		g.box(at + Vector3(-w * 0.32, top, 0), Vector3(w + 3, 0.45, 0.45), Palettes.GOLD, Mesher.PLAIN, 0.0, true)
		g.box(at + Vector3(2.4, top - 0.5, 0), Vector3(1.3, 1.1, 1.0), Palettes.DARK, Mesher.PLAIN, 0.0, true)
		g.box(at + Vector3(0, top - 0.8, 0.5), Vector3(0.9, 1.1, 0.9), Palettes.PAINT, Mesher.PLAIN, 0.0, true)
		g.box(at + Vector3(-w * 0.55, top - 2.2, 0), Vector3(0.05, 4.2, 0.05), Palettes.DARK)
		g.box(at + Vector3(-w * 0.55, top - 4.5, 0), Vector3(1.8, 0.4, 0.5), Palettes.STEEL, Mesher.PLAIN, 0.0, true)
