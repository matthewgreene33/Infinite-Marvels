class_name Interior
extends RefCounted
## The opened-up view of a building: low walls, floors and furniture, drawn from the map's rooms and doors.

const Furniture := preload("res://sim/furniture.gd")
const Decor := preload("res://view/decor.gd")
const HIGH := 1.15
const FLOORS := {"bank front": "#c9b487", "bank back": "#8f98a8", "police front": "#9fb0c9", "police back": "#9aa0a6", "bar front": "#8a5a42",
	"diner front": "#c9bba0", "clinic front": "#a9cbc4", "grocery front": "#c3c99e", "pawnshop front": "#b3a3c4", "hardware front": "#d6b48a", "home home": "#c79a6b", "flats stairs": "#b7b0a2", "greenhouse front": "#b9b48f", "greenhouse back": "#a8a58a", "workshop front": "#a8917a", "workshop back": "#94897c",
	"lab front": "#cfdde2", "lab back": "#9fb8c4", "newspaper front": "#c9b08a", "newspaper back": "#8f8a80", "hospital front": "#bcdcd4", "hospital back": "#d5e2de",
	"firehouse front": "#9a9a98", "school front": "#d9b878", "factory front": "#8f8d88", "factory back": "#7f7d78", "office front": "#a4aebc", "cityhall front": "#d8ccae", "garage front": "#85888c"}

var g := Mesher.new()
var wrecks := []         # smashed furniture: [room kind, number of the piece]
var holes := []          # middles of broken wall tiles, in metres
var stock := []          # the things really for sale here, by kind
var food := 0            # crates of food in store, ten meals each
var papers := 0              # copies of the newspaper on the counter
var sheets := 0              # paper beside the press
var old_papers := 0          # copies nobody bought
var lift := 0.0          # height of the floor
var beds := []           # days of water each greenhouse bed has had. At 5 it is ripe
var rng := RandomNumberGenerator.new()


static func make(m: Dictionary, p: Dictionary, wall: Color, goods := {}, broken := [], smashed := [], level := 0) -> Mesher:
	var it := Interior.new()
	it.stock = goods.get("stock", []).duplicate()
	it.food = goods.get("food", 0)
	it.papers = goods.get("papers", 0)
	it.sheets = goods.get("sheets", 0)
	it.old_papers = goods.get("old_papers", 0)
	it.beds = goods.get("beds", []).duplicate()
	it.wrecks = smashed
	it.lift = level * Geo.FLOOR_H
	for t in broken: it.holes.append(Vector2(t[0] * 2 + 1, t[1] * 2 + 1))
	it.rng.seed = hash([int(m.seed), int(p.id), "inside"])
	for r in m.rooms:
		if int(r.place) == int(p.id) and int(r.get("floor", 0)) == level: it._room(m, p, r, wall)
	return it.g


func _room(m: Dictionary, p: Dictionary, r: Dictionary, wall: Color) -> void:
	var box := Geo.rect(r.rect)
	var c := box.get_center()
	g.xf = Transform3D(Basis.IDENTITY, Vector3(0, lift, 0))
	g.box(Vector3(c.x, 0.17, c.y), Vector3(box.size.x, 0.18, box.size.y), Color(FLOORS.get("%s %s" % [p.kind, r.kind], "#aaa195")), Mesher.BOARDS if p.kind in ["home", "bar", "pawnshop", "hardware", "school", "newspaper", "cityhall"] and r.kind != "back" else Mesher.PAVING if p.kind != "greenhouse" else Mesher.GRAIN)
	if p.kind == "diner" and r.kind == "front":   # a checkered floor
		for i in int(box.size.x / 2):
			for j in int(box.size.y / 2):
				if (i + j) % 2 == 0: g.box(Vector3(box.position.x + i * 2 + 1, 0.2, box.position.y + j * 2 + 1), Vector3(2, 0.14, 2), Color("#a8453f"))
	var gaps := []
	for q in m.doors:
		if q.get("kind", "door") == "door" and int(q.get("floor", 0)) == int(r.get("floor", 0)) and int(r.id) in [int(q.a), int(q.b)]: gaps.append(Geo.v(q.pos))
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var along := (b - a).normalized()
		var inward := along.rotated(PI / 2) * 0.09
		var length := a.distance_to(b)
		var cuts := [0.0]
		var here := []
		for q in gaps:
			var t: float = (q - a).dot(along)
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < 0.6: here.append(t)
		here = here.map(func(t): return [t, 0.75])
		for q in holes:
			var t: float = (q - a).dot(along)
			if t > -0.5 and t < length + 0.5 and Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < 1.1: here.append([t, 1.0])
		here.sort_custom(func(m1, m2): return m1[0] < m2[0])
		for t in here:
			cuts.append(clampf(t[0] - t[1], cuts[-1], length))
			cuts.append(clampf(t[0] + t[1], cuts[-1], length))
		cuts.append(length)
		for k in range(0, cuts.size(), 2):
			var long: float = cuts[k + 1] - cuts[k]
			if long < 0.05: continue
			var mid: Vector2 = a + along * (cuts[k] + cuts[k + 1]) / 2 + inward
			var turn := Basis(Vector3.UP, -along.angle())
			g.box(Vector3(mid.x, HIGH / 2 + 0.15, mid.y), Vector3(long, HIGH, 0.18), wall, 1.0, 0.0, false, turn)
			g.box(Vector3(mid.x, HIGH + 0.18, mid.y), Vector3(long, 0.07, 0.2), Color("#f7f2e6"), 1.0, 0.0, false, turn)
	_furnish(m, p, r, box)


## The pieces come from sim/furniture.gd, because bodies in a fight are stopped by them. How each one looks is decided here.
## Here z+ is toward the front door.
func _furnish(m: Dictionary, p: Dictionary, r: Dictionary, box: Rect2) -> void:
	if r.kind == "stairs": return _stairs(m, p, r, box)
	var w := box.size.x
	var d := box.size.y
	var c := box.get_center()
	g.xf = Transform3D(Basis(Vector3.UP, PI if int(p.facing) == 0 else 0.0), Vector3(c.x, 0.26 + lift, c.y))
	var hw := w / 2 - 0.2
	var hd := d / 2 - 0.2
	var serve: Vector3 = g.xf.affine_inverse() * Vector3(m.nodes[p.points.counter].pos[0], 0.26, m.nodes[p.points.counter].pos[1])
	var cover := _pick(["#d95d4b", "#3f78c4", "#e8c08a", "#5a9e6f", "#8d63b0"])
	var sofa := _pick(["#4f7fa8", "#b0563f", "#5a9e6f", "#8d63b0"])
	var all := Furniture.pieces(p.kind, r.kind, w, d, float(p.door_x), Vector2(serve.x, serve.z))
	for n in all.size():
		var q: Dictionary = all[n]
		if [r.kind, n] in wrecks:
			_wreck(q)
			continue
		var at: Vector3 = q.at
		var size: Vector3 = q.size
		var up := Vector3(0, size.y / 2, 0)
		match q.what:
			"counter" when papers > 0:
				_top(at, size, Color("#8a5f3f"), Palettes.PAINT)
				for i in ceili(papers / 40.0):      # as high as there are copies
					var high := 0.015 * mini(papers - i * 40, 40)
					g.box(at + Vector3(-size.x / 2 + 0.3 + i * 0.42, size.y + 0.07 + high / 2, 0), Vector3(0.32, high, 0.4), Color("#efe9da"))
					g.box(at + Vector3(-size.x / 2 + 0.3 + i * 0.42, size.y + 0.075 + high, -0.08), Vector3(0.26, 0.01, 0.1), Color("#4a4a4a"))
			"counter": _top(at, size, {bank = Color("#7a4b34"), police = Palettes.POLICE, clinic = Color("#8fc4b8"), hospital = Color("#8fc4b8"), lab = Color("#39b8b0"), garage = Palettes.GOLD}.get(p.kind, Color("#8a5f3f")), Palettes.PAINT)
			"bench": _top(at, size, Color("#2f8f83"), Color("#3aa598"))
			"plant":
				g.drum(at, 0.35, 0.3, 0.5, 6, Color("#a8744a"))
				g.blob(at + Vector3(0, 1.1, 0), Vector3(0.5, 0.7, 0.5), Color("#5f9a62"), 2)
			"deposit boxes":
				for k in 3: g.box(at + Vector3(0, 0.3 + k * 0.52, 0), Vector3(size.x, 0.48, size.z), Palettes.STEEL.lightened(0.1 * (k % 2)))
			"locker", "cabinet": g.box(at + up, size, Palettes.STEEL)
			"bars":
				for i in int(w / 0.5): g.box(at + Vector3(-hw + i * 0.5, 0.95, 0), Vector3(0.06, 1.9, 0.06), Palettes.STEEL)
			"bunk": g.box(at + Vector3(0, 0.3, 0), Vector3(1.8, 0.4, 0.8), Color("#5f7fa8"))
			"desk": _desk(at, size.z > size.x)
			"table": _table(at)
			"back bar": g.box(at + up, size, Color("#8a5f3f"))
			"booth": _booth(at)
			"hospital bed":
				_top(at, size, Color("#dfe6ee"), Color("#ffffff"))
				g.box(at + Vector3(0, 0.75, -0.7), Vector3(0.7, 0.14, 0.4), Color("#8fc4b8"))
			"chair": g.box(at + Vector3(0, 0.3, 0), size, Color("#3f8f9f"))
			"lab bench": _top(at, size, Color("#e6eef2"), Palettes.PAINT)
			"press":
				_press(at, size)
				_reams(at + Vector3(size.x / 2 + 0.9, 0, 0))
				_old_papers(at - Vector3(size.x / 2 + 0.9, 0, 0))
			"school desk": _top(at, size, Color("#a8744a"), Color("#e8c08a"))
			"tool chest": _top(at, size, Color("#c43a3a"), Palettes.STEEL)
			"machine":
				g.box(at + up, size, Color("#4f7f78"))
				g.drum(at + Vector3(0, 1.1, 0), 0.4, 0.4, 0.4, 8, Palettes.GOLD)
			"shelf": _shelf(at, size.z)
			"racks": _racks(at, Vector3(size.x / roundf(size.x / 1.1), 0, 0) if size.x > size.z else Vector3(0, 0, size.z / roundf(size.z / 1.1)), roundi(maxf(size.x, size.z) / 1.1))
			"workbench":
				_top(at, size, Color("#8a5f3f"), Palettes.STEEL)
				g.box(at + Vector3(0, 1.05, -size.z * 0.33), Vector3(0.3, 0.25, 0.4), Color("#4f7f78"))   # a vice
			"kitchen counter": _top(at, size, Color("#e9e4d6"), Palettes.STEEL)
			"fridge": g.box(at + up, size, Color("#f1f1ec"))
			"bed":
				_top(at, size, cover, cover.lightened(0.15))
				g.box(at + Vector3(-0.6, 0.65, 0), Vector3(0.45, 0.2, 1.1), Palettes.PAINT)
			"sofa":
				_top(at, Vector3(0.9, 0.5, 2.4), sofa, sofa.lightened(0.1))
				g.box(at + Vector3(0.45, 0.6, 0), Vector3(0.35, 1.0, 2.4), sofa.darkened(0.15))
	# Things nobody can bump into.
	match [r.kind, p.kind]:
		["front", "bank"]: g.box(Vector3(float(p.door_x), 0.03, hd * 0.45), Vector3(1.6, 0.05, hd), Color("#a33b3b"))
		["front", "school"]: g.box(Vector3(0, 0.9, -hd + 0.15), Vector3(w * 0.4, 1.1, 0.1), Color("#2f5f4a"))
		["front", "garage"]:
			var s := 1.0 if float(p.door_x) < 0 else -1.0   # a lift, with room for a car
			for z in [-1.4, 1.4]: g.box(Vector3(s * (hw - 1.3), 0.12, z), Vector3(2.0, 0.24, 0.5), Palettes.GOLD)
		["back", "greenhouse"]: _crates(Vector3(-hw + 0.7, 0, hd - 0.6), 1.0, int(w * 0.35))
		["back", "grocery"], ["back", "diner"], ["back", "bar"], ["back", "police"]: _crates(Vector3(-hw + 0.7, 0, -hd + 0.6), 1.0, int(w / 1.0) - 1)
		["home", _]: g.box(Vector3(0, 0.03, 0.1 * d), Vector3(w * 0.42, 0.05, d * 0.3), _pick(["#d9b45f", "#c97b63", "#7fa8a6"]))
	var doors := []
	for q in m.doors:
		if int(q.get("floor", 0)) != int(r.get("floor", 0)) or not int(r.id) in [int(q.a), int(q.b)]: continue
		var at: Vector3 = g.xf.affine_inverse() * Vector3(q.pos[0], g.xf.origin.y, q.pos[1])
		doors.append(Vector2(at.x, at.z))
	Decor.fit(g, "%s %s" % [p.kind, r.kind], w, d, all, doors, Vector2(serve.x, serve.z) if r.kind == "front" else Vector2.INF, rng)


## Two flights side by side at the back: one that comes up from below, and one that goes on up.
func _stairs(m: Dictionary, p: Dictionary, r: Dictionary, box: Rect2) -> void:
	var c := box.get_center()
	g.xf = Transform3D(Basis(Vector3.UP, PI if int(p.facing) == 0 else 0.0), Vector3(c.x, 0.26 + lift, c.y))
	var back := -box.size.y / 2 + 2.0
	var east := 1.0 if int(p.facing) == 2 else -1.0
	if int(r.floor) < int(p.floors) - 1:
		for i in 6: g.box(Vector3(east, 0.16 + i * 0.16, back + 3.6 - i * 0.55), Vector3(1.6, 0.32 + i * 0.32, 0.55), Color("#b9b2a4"), Mesher.PLAIN)
	if int(r.floor) > 0:
		g.box(Vector3(-east, 0.02, back + 2.0), Vector3(1.6, 0.05, 3.6), Palettes.DARK)
		g.box(Vector3(-east * 0.15, 0.5, back + 2.0), Vector3(0.08, 1.0, 3.6), Palettes.STEEL)


## What is left of a piece: low boards and splinters where it stood.
func _wreck(q: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(q.at)
	for i in 7:
		var at: Vector3 = q.at + Vector3(dice.randf_range(-0.5, 0.5) * q.size.x, 0.05 + 0.03 * (i % 3), dice.randf_range(-0.5, 0.5) * q.size.z)
		g.box(at, Vector3(dice.randf_range(0.25, 0.7), 0.06, dice.randf_range(0.1, 0.25)), Color("#8a6a4a").lightened(dice.randf_range(0.0, 0.3)), 1.0, 0.0, false, Basis(Vector3.UP, dice.randf_range(0.0, PI)))


func _pick(a: Array) -> Color: return Color(a[rng.randi_range(0, a.size() - 1)])

func _top(at: Vector3, size: Vector3, col: Color, top: Color) -> void:
	g.box(at + Vector3(0, size.y / 2, 0), size, col)
	g.box(at + Vector3(0, size.y + 0.03, 0), Vector3(size.x + 0.08, 0.08, size.z + 0.08), top)

func _table(at: Vector3) -> void:
	g.drum(at, 0.12, 0.12, 0.7, 6, Palettes.DARK)
	g.drum(at + Vector3(0, 0.7, 0), 0.65, 0.65, 0.08, 8, Color("#c98a55"))
	for s in [-1.0, 1.0]: g.box(at + Vector3(0, 0.25, s * 0.95), Vector3(0.45, 0.5, 0.45), Color("#6d4a48"))

func _booth(at: Vector3) -> void:
	_top(at, Vector3(1.1, 0.7, 0.7), Palettes.STEEL, Palettes.PAINT)
	for s in [-1.0, 1.0]:      # a seat to slide onto, and a back behind it
		g.box(at + Vector3(0, 0.22, s * 0.68), Vector3(1.2, 0.44, 0.46), Color("#c43a3a"))
		g.box(at + Vector3(0, 0.55, s * 0.9), Vector3(1.2, 1.1, 0.12), Color("#9e2c2c"))

## Paper beside the press, a pack for every 500 sheets.
func _reams(at: Vector3) -> void:
	for i in ceili(sheets / 500.0):
		g.box(at + Vector3((i % 3) * 0.5, 0.12 + (i / 3 % 6) * 0.22, (i / 18) * 0.42), Vector3(0.44, 0.2, 0.36), Color("#f1ece0").darkened(0.05 * (i % 2)))


## Unsold copies on the other side of it, tied up in bundles of 50.
func _old_papers(at: Vector3) -> void:
	for i in ceili(old_papers / 50.0):
		var here := at + Vector3((i % 3) * -0.5, 0.1 + (i / 3 % 6) * 0.17, (i / 18) * 0.42)
		g.box(here, Vector3(0.42, 0.16, 0.36), Color("#d9cfb4").darkened(0.05 * (i % 2)))
		g.box(here, Vector3(0.05, 0.17, 0.37), Color("#7a5a44"))      # string


## Two rollers in a frame, a table where the paper goes in, and one where the copies come out.
func _press(at: Vector3, size: Vector3) -> void:
	var dark := Color("#3c4650")
	g.box(at + Vector3(0, 0.3, 0), Vector3(size.x * 0.5, 0.6, size.z), dark)
	for s in [-1.0, 1.0]:
		g.box(at + Vector3(0, size.y / 2, s * (size.z / 2 - 0.08)), Vector3(size.x * 0.42, size.y, 0.16), Color("#5f7f78"))
		_top(at + Vector3(s * size.x * 0.37, 0, 0), Vector3(size.x * 0.26, 0.8, size.z * 0.8), dark.lightened(0.12), Palettes.STEEL)
	var keep := g.xf
	for s in [-1.0, 1.0]:
		g.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(s * 0.34, 1.02, -size.z / 2 + 0.16))
		g.drum(Vector3.ZERO, 0.32, 0.32, size.z - 0.32, 12, Palettes.STEEL.lightened(0.15))
	g.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(0, 0.75, size.z / 2))
	g.drum(Vector3.ZERO, 0.45, 0.45, 0.08, 14, Palettes.GOLD)
	g.xf = keep


## Turned, it stands along a side wall with its chair toward the middle of the room.
func _desk(at: Vector3, turned := false) -> void:
	if turned:
		var inward := -signf(at.x)
		_top(at, Vector3(0.75, 0.72, 1.5), Color("#6d5a48"), Color("#a8845f"))
		g.box(at + Vector3(-inward * 0.12, 1.0, 0), Vector3(0.08, 0.4, 0.6), Palettes.DARK)
		g.box(at + Vector3(inward * Furniture.CHAIR, 0.25, 0), Vector3(0.45, 0.5, 0.45), Palettes.DARK)
		return
	_top(at, Vector3(1.5, 0.72, 0.75), Color("#6d5a48"), Color("#a8845f"))
	g.box(at + Vector3(0, 1.0, 0), Vector3(0.6, 0.4, 0.08), Palettes.DARK)
	g.box(at + Vector3(0, 0.25, 0.7), Vector3(0.45, 0.5, 0.45), Palettes.DARK)

## Two tiers of beds in a line. Each plant is as tall as the water it has had, and ripe ones turn red.
func _racks(middle: Vector3, step: Vector3, count: int) -> void:
	for i in count:
		for tier in 2:
			var at := middle + step * (i - (count - 1) / 2.0) + Vector3(0, 0.35 + tier * 0.85, 0)
			var size := Vector3(0.75, 0.14, 0.75) + step.abs() * 0.0
			size[0 if step.x > 0.1 else 2] = step.length() * 0.9
			g.box(at, size, Color("#7a5a44"), 1.0, 0.0, true)
			if tier == 0: g.box(at + Vector3(0, 0.3, 0), Vector3(0.07, 1.3, 0.07), Palettes.STEEL)
			if beds.is_empty(): continue
			var days: int = beds.pop_front()
			if days <= 0: continue
			var tall := 0.09 * days
			g.box(at + Vector3(0, 0.07 + tall / 2, 0), Vector3(size.x * 0.8, tall, size.z * 0.8), Color("#7fbf5a").darkened(0.04 * days))
			if days >= 5:
				for k in 3: g.box(at + Vector3(size.x * 0.28 * (k - 1), 0.12 + tall, 0.12 * (k % 2)), Vector3(0.13, 0.13, 0.13), Color("#d8453c"))


func _crates(from: Vector3, step: float, across: int) -> void:
	for i in mini(food, across * 3):
		var at := from + Vector3((i % across) * step, 0.3 + (i / across) * 0.58, 0)
		g.box(at, Vector3(0.85, 0.54, 0.75), Color("#b98a55"))
		g.box(at + Vector3(0, 0.29, 0), Vector3(0.7, 0.08, 0.6), Color("#7fbf5a"))


func _shelf(at: Vector3, length: float) -> void:
	g.box(at + Vector3(0, 0.6, 0), Vector3(0.4, 1.2, length), Color("#8a5f3f"))
	for y in [0.45, 0.85]: g.box(at + Vector3(0, y, 0), Vector3(0.46, 0.05, length - 0.1), Color("#c98a55"))
	var n := int(length / 0.5)
	for i in n:   # one box for each thing on the shelf, coloured by what it is
		if stock.is_empty(): return
		var kind: String = stock.pop_front()
		var tall := 0.2 + (hash(kind) % 4) * 0.07
		g.box(at + Vector3(0, 1.2 + tall / 2, (i + 0.5) * length / n - length / 2), Vector3(0.3, tall, 0.34), Color(Palettes.AWNINGS[hash(kind) % 5]))
