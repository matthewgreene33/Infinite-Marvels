class_name Interior
extends RefCounted
## The opened-up view of a building: low walls, floors and furniture, drawn from the map's rooms and doors.

const HIGH := 1.15
const FLOORS := {"bank front": "#c9b487", "bank back": "#8f98a8", "police front": "#9fb0c9", "police back": "#9aa0a6", "bar front": "#8a5a42",
	"diner front": "#c9bba0", "clinic front": "#a9cbc4", "grocery front": "#c3c99e", "pawnshop front": "#b3a3c4", "hardware front": "#d6b48a", "home home": "#c79a6b", "greenhouse front": "#b9b48f", "greenhouse back": "#a8a58a", "workshop front": "#a8917a", "workshop back": "#94897c",
	"lab front": "#cfdde2", "lab back": "#9fb8c4", "newspaper front": "#c9b08a", "newspaper back": "#8f8a80", "hospital front": "#bcdcd4", "hospital back": "#d5e2de",
	"firehouse front": "#9a9a98", "school front": "#d9b878", "factory front": "#8f8d88", "factory back": "#7f7d78", "office front": "#a4aebc", "cityhall front": "#d8ccae", "garage front": "#85888c"}

var g := Mesher.new()
var stock := []          # the things really for sale here, by kind
var food := 0            # crates of food in store, ten meals each
var beds := []           # days of water each greenhouse bed has had. At 5 it is ripe
var rng := RandomNumberGenerator.new()


static func make(m: Dictionary, p: Dictionary, wall: Color, goods := {}) -> Mesher:
	var it := Interior.new()
	it.stock = goods.get("stock", []).duplicate()
	it.food = goods.get("food", 0)
	it.beds = goods.get("beds", []).duplicate()
	it.rng.seed = hash([int(m.seed), int(p.id), "inside"])
	for r in m.rooms:
		if int(r.place) == int(p.id) and int(r.get("floor", 0)) == 0: it._room(m, p, r, wall)
	return it.g


func _room(m: Dictionary, p: Dictionary, r: Dictionary, wall: Color) -> void:
	var box := Geo.rect(r.rect)
	var c := box.get_center()
	g.xf = Transform3D.IDENTITY
	g.box(Vector3(c.x, 0.17, c.y), Vector3(box.size.x, 0.18, box.size.y), Color(FLOORS.get("%s %s" % [p.kind, r.kind], "#aaa195")))
	if p.kind == "diner" and r.kind == "front":   # a checkered floor
		for i in int(box.size.x / 2):
			for j in int(box.size.y / 2):
				if (i + j) % 2 == 0: g.box(Vector3(box.position.x + i * 2 + 1, 0.2, box.position.y + j * 2 + 1), Vector3(2, 0.14, 2), Color("#a8453f"))
	var gaps := []
	for q in m.doors:
		if q.get("kind", "door") == "door" and int(q.get("floor", 0)) == 0 and int(r.id) in [int(q.a), int(q.b)]: gaps.append(Geo.v(q.pos))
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
		here.sort()
		for t in here:
			cuts.append(maxf(t - 0.75, 0.0))
			cuts.append(minf(t + 0.75, length))
		cuts.append(length)
		for k in range(0, cuts.size(), 2):
			var long: float = cuts[k + 1] - cuts[k]
			if long < 0.05: continue
			var mid: Vector2 = a + along * (cuts[k] + cuts[k + 1]) / 2 + inward
			var turn := Basis(Vector3.UP, -along.angle())
			g.box(Vector3(mid.x, HIGH / 2 + 0.15, mid.y), Vector3(long, HIGH, 0.18), wall, 1.0, 0.0, false, turn)
			g.box(Vector3(mid.x, HIGH + 0.18, mid.y), Vector3(long, 0.07, 0.2), Color("#f7f2e6"), 1.0, 0.0, false, turn)
	_furnish(m, p, r, box)


## Furniture stands in the strip along the walls, where the simulation never puts anybody,
## so nobody has to walk through a table. Here z+ is toward the front door.
func _furnish(m: Dictionary, p: Dictionary, r: Dictionary, box: Rect2) -> void:
	var w := box.size.x
	var d := box.size.y
	var c := box.get_center()
	g.xf = Transform3D(Basis(Vector3.UP, PI if int(p.facing) == 0 else 0.0), Vector3(c.x, 0.26, c.y))
	var hw := w / 2 - 0.2
	var hd := d / 2 - 0.2
	var wood := Color("#8a5f3f")
	if r.kind == "front":
		# The counter stands in front of the spot where staff serve.
		var at: Vector3 = g.xf.affine_inverse() * Vector3(m.nodes[p.points.counter].pos[0], 0.26, m.nodes[p.points.counter].pos[1])
		var top: Color = {bank = Color("#7a4b34"), police = Palettes.POLICE, clinic = Color("#8fc4b8"), hospital = Color("#8fc4b8"), lab = Color("#39b8b0"), garage = Palettes.GOLD}.get(p.kind, wood)
		_top(at + Vector3(0, 0, 1.0), Vector3(1.7, 1.05, 0.5), top, Palettes.PAINT)
	match [r.kind, p.kind]:
		["front", "bank"]:
			for s in [-1.0, 1.0]:
				_top(Vector3(s * (hw - 0.4), 0, 0), Vector3(0.7, 0.45, d * 0.5), Color("#2f8f83"), Color("#3aa598"))
				g.drum(Vector3(s * (hw - 0.4), 0, hd - 0.6), 0.35, 0.3, 0.5, 6, Color("#a8744a"))
				g.blob(Vector3(s * (hw - 0.4), 1.1, hd - 0.6), Vector3(0.5, 0.7, 0.5), Color("#5f9a62"), 2)
			g.box(Vector3(float(p.door_x), 0.03, hd * 0.45), Vector3(1.6, 0.05, hd), Color("#a33b3b"))
		["back", "bank"]:
			for i in 7:
				var x := -hw + 0.8 + i * (hw * 2 - 1.6) / 6
				for k in 3: g.box(Vector3(x, 0.3 + k * 0.52, -hd + 0.5), Vector3(0.95, 0.48, 0.5), Palettes.STEEL.lightened(0.1 * (k % 2)))   # deposit boxes
			for s in [-1.0, 1.0]: g.box(Vector3(s * (hw - 0.35), 0.8, 0.4), Vector3(0.5, 1.6, 1.8), Palettes.STEEL)
		["back", "police"]:
			for i in int(w / 0.5):
				g.box(Vector3(-hw + i * 0.5, 0.95, -hd + 1.55), Vector3(0.06, 1.9, 0.06), Palettes.STEEL)
			for i in 3: g.box(Vector3(-hw + 1.6 + i * (w - 3.4) / 2, 0.3, -hd + 0.6), Vector3(1.8, 0.4, 0.8), Color("#5f7fa8"))
		["front", "police"]:
			for s in 2: _desk(Vector3(hw - 1.0, 0, -hd * 0.3 + s * 2.6))
			g.box(Vector3(-hw + 0.3, 0.7, 0), Vector3(0.4, 1.4, 2.4), Palettes.STEEL)
		["front", "bar"]:
			for s in [-1.0, 1.0]:
				for z in [-0.35, 0.4]: _table(Vector3(s * (hw - 0.8), 0, z * d))
			g.box(Vector3(0, 0.45, -hd + 0.2), Vector3(w - 2.4, 0.9, 0.35), wood)
		["front", "diner"]:
			for s in [-1.0, 1.0]:
				for z in [-0.35, 0.05, 0.42]: _booth(Vector3(s * (hw - 0.8), 0, z * d))
		["front", "clinic"]:
			for z in [-0.3, 0.3]:
				_top(Vector3(hw - 0.6, 0, z * d), Vector3(0.9, 0.55, 1.9), Color("#dfe6ee"), Color("#ffffff"))
				g.box(Vector3(hw - 0.6, 0.75, z * d - 0.7), Vector3(0.7, 0.14, 0.4), Color("#8fc4b8"))
			for z in 4: g.box(Vector3(-hw + 0.4, 0.3, -hd + 1.0 + z * 1.4), Vector3(0.6, 0.55, 0.6), Color("#3f8f9f"))
		["front", "lab"], ["back", "lab"]:
			for z in [-0.28, 0.12]:
				var at := Vector3(hw - 0.8, 0, z * d)
				_top(at, Vector3(1.0, 0.9, 2.2), Color("#e6eef2"), Palettes.PAINT)
		["front", "hospital"], ["back", "hospital"]:
			var n := maxi(2, int(w / 4.0))
			for i in n:
				var at := Vector3(-hw + 1.2 + i * (w - 2.8) / (n - 1), 0, -hd + 1.2)
				_top(at, Vector3(0.95, 0.55, 1.9), Color("#dfe6ee"), Color("#ffffff"))
				g.box(at + Vector3(0, 0.75, -0.7), Vector3(0.7, 0.14, 0.4), Color("#8fc4b8"))
			for s in [-1.0, 1.0]:
				for i in 3: g.box(Vector3(s * (hw - 0.4), 0.3, hd - 0.9 - i * 0.9), Vector3(0.6, 0.55, 0.6), Color("#3f8f9f"))
		["front", "newspaper"], ["front", "office"], ["front", "cityhall"]:
			for s in [-1.0, 1.0]:
				for z in [-0.25, 0.25]: _desk(Vector3(s * (hw - 0.95), 0, z * d))
		["back", "newspaper"]:   # the press
			for i in 3:
				var x := (i - 1) * w * 0.28
				g.box(Vector3(x, 0.5, -hd + 0.8), Vector3(2.2, 1.0, 1.0), Palettes.STEEL)
		["front", "school"]:
			for s in [-1.0, 1.0]:
				for z in [-0.3, 0.0, 0.3]:
					for k in 2: _top(Vector3(s * (hw - 0.6 - k * 1.3), 0, z * d), Vector3(0.9, 0.6, 0.6), Color("#a8744a"), Color("#e8c08a"))
			g.box(Vector3(0, 0.9, -hd + 0.15), Vector3(w * 0.4, 1.1, 0.1), Color("#2f5f4a"))
		["front", "firehouse"]:
			for z in [-0.25, 0.25]: _table(Vector3(-hw + 0.9, 0, z * d))
		["front", "garage"]:
			var s := 1.0 if float(p.door_x) < 0 else -1.0
			var at := Vector3(s * (hw - 1.3), 0, 0)   # a lift, with room for a car
			for z in [-1.4, 1.4]: g.box(at + Vector3(0, 0.12, z), Vector3(2.0, 0.24, 0.5), Palettes.GOLD)
			_top(Vector3(-s * (hw - 0.5), 0, 0.4), Vector3(0.8, 0.95, 2.4), Color("#c43a3a"), Palettes.STEEL)
		["front", "factory"], ["back", "factory"]:
			for z in ([-0.25, 0.25] if r.kind == "front" else [-0.1]):
				for s in [-1.0, 1.0]:
					g.box(Vector3(s * (hw - 1.4), 0.55, z * d), Vector3(2.4, 1.1, 1.1), Color("#4f7f78"))
					g.drum(Vector3(s * (hw - 1.4), 1.1, z * d), 0.4, 0.4, 0.4, 8, Palettes.GOLD)
		["front", "greenhouse"]:
			for s in [-1.0, 1.0]: _racks(Vector3(s * (hw - 0.5), 0, 0), Vector3(0, 0, (d - 1.6) / 6), 6)
		["back", "greenhouse"]:
			_racks(Vector3(0, 0, -hd + 0.5), Vector3((w - 2.0) / 12, 0, 0), 12)
			_crates(Vector3(-hw + 0.7, 0, hd - 0.6), 1.0, int(w * 0.35))
		["front", "workshop"]:
			for s in [-1.0, 1.0]:
				_top(Vector3(s * (hw - 0.6), 0, 0), Vector3(0.9, 0.9, d * 0.55), wood, Palettes.STEEL)
				g.box(Vector3(s * (hw - 0.6), 1.05, -d * 0.18), Vector3(0.3, 0.25, 0.4), Color("#4f7f78"))   # a vice
		["back", "workshop"]:
			_shelf(Vector3(-hw + 0.35, 0, 0), d * 0.7)   # what is waiting to be mended, or to go out
			_shelf(Vector3(hw - 0.35, 0, 0), d * 0.7)
		["front", _]:
			for s in [-1.0, 1.0]: _shelf(Vector3(s * (hw - 0.35), 0, 0), d * 0.8)
			_shelf(Vector3(float(p.door_x) - w * 0.27, 0, hd - 0.7), 0.9)
		["back", _]:
			_crates(Vector3(-hw + 0.7, 0, -hd + 0.6), 1.0, int(w / 1.0) - 1)
		_:
			_top(Vector3(0, 0, -hd + 0.45), Vector3(w * 0.55, 0.95, 0.65), Color("#e9e4d6"), Palettes.STEEL)
			g.box(Vector3(hw - 0.5, 0.8, -hd + 0.5), Vector3(0.75, 1.6, 0.75), Color("#f1f1ec"))
			var cover := _pick(["#d95d4b", "#3f78c4", "#e8c08a", "#5a9e6f", "#8d63b0"])
			for z in [-0.18, 0.12]:
				_top(Vector3(-hw + 0.95, 0, z * d), Vector3(1.8, 0.5, 1.5), cover, cover.lightened(0.15))
				g.box(Vector3(-hw + 0.35, 0.65, z * d), Vector3(0.45, 0.2, 1.1), Palettes.PAINT)
			var sofa := _pick(["#4f7fa8", "#b0563f", "#5a9e6f", "#8d63b0"])
			_top(Vector3(hw - 0.75, 0, 0.1 * d), Vector3(0.9, 0.5, 2.4), sofa, sofa.lightened(0.1))
			g.box(Vector3(hw - 0.3, 0.6, 0.1 * d), Vector3(0.35, 1.0, 2.4), sofa.darkened(0.15))
			g.box(Vector3(0, 0.03, 0.1 * d), Vector3(w * 0.42, 0.05, d * 0.3), _pick(["#d9b45f", "#c97b63", "#7fa8a6"]))
			_table(Vector3(hw - 0.9, 0, -0.2 * d))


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
	for s in [-1.0, 1.0]: g.box(at + Vector3(0, 0.4, s * 0.75), Vector3(1.2, 0.8, 0.35), Color("#c43a3a"))

func _desk(at: Vector3) -> void:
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
