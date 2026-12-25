class_name LookPieces
extends RefCounted
## The low poly pieces and icons that power looks are made of. Each is built once and shared.

static var _meshes: Dictionary = {}
static var _many: Dictionary = {}

## Solids turned around the Y axis: sides, then radius and height of each ring.
const LATHE := {
	"flame": [5, 0, -0.5, 0.3, -0.25, 0.22, 0.15, 0, 0.75], "shard": [5, 0, -0.5, 0.17, -0.42, 0.2, 0.2, 0, 0.62], "drop": [6, 0, -0.35, 0.24, -0.2, 0.26, 0.02, 0, 0.5],
	"rock": [5, 0, -0.4, 0.36, -0.22, 0.42, 0.12, 0.2, 0.36, 0, 0.4], "puff": [6, 0, -0.45, 0.38, -0.25, 0.48, 0.05, 0.3, 0.36, 0, 0.44], "blob": [6, 0, -0.4, 0.4, -0.12, 0.36, 0.22, 0, 0.42],
	"bubble": [8, 0, -0.5, 0.35, -0.35, 0.5, 0, 0.35, 0.35, 0, 0.5], "spark": [3, 0, -0.5, 0.09, 0, 0, 0.5], "ray": [4, 0.09, -0.5, 0.0, 0.8], "streak": [4, 0, -0.6, 0.045, 0.2, 0, 0.5],
	"grain": [4, 0, -0.28, 0.26, 0, 0, 0.28], "cap": [7, 0.12, -0.5, 0.1, 0, 0.45, 0.02, 0.3, 0.3, 0, 0.42], "bone": [5, 0, -0.6, 0.17, -0.5, 0.07, -0.35, 0.07, 0.35, 0.17, 0.5, 0, 0.6],
	"wisp": [6, 0, -0.7, 0.12, -0.3, 0.3, 0.15, 0.22, 0.4, 0, 0.5], "string": [3, 0.018, 0, 0.018, 1.0], "beam": [6, 1, -0.5, 1, 0.5], "column": [6, 0.035, 0, 0.008, 1.0], "crack": [3, 0.05, 0, 0.03, 0.5, 0, 1.0],
	"dome": [12, 1, 0, 0.92, 0.38, 0.71, 0.71, 0.38, 0.92, 0, 1], "slab": [10, 1, -0.2, 1, 0, 0, 0],
}
## Thin shapes, drawn like the icons in looks.json but at half the size.
const FLAT := {
	"plate": ["poly -.5 -.35 -.35 -.5 .35 -.5 .5 -.35 .5 .35 .35 .5 -.35 .5 -.5 .35"], "coin": ["disc 0 0 .8 8"], "sliver": ["poly 0 1 .4 -.6 -.3 -.9"], "leaf": ["poly 0 1 .45 .2 .3 -.6 0 -1 -.3 -.6 -.45 .2"],
	"petal": ["poly 0 .7 .4 0 0 -.7 -.4 0"], "plank": ["box -.25 -.9 .5 1.8"], "card": ["box -.5 -.7 1 1.4"], "ribbon": ["poly -.14 -1 .14 -.8 .26 0 .1 1 -.1 .8 0 0"], "hex": ["disc 0 0 .85 6"], "ring": ["ring 0 0 1 .3 8"],
	"disc": ["disc 0 0 1 10"], "tick": ["bar 0 -.8 0 .8 .22", "bar 0 .8 .5 .3 .18"], "feather": ["poly 0 -1 .28 -.3 .3 .5 0 1 -.22 .4 -.2 -.4"], "cog": ["star 0 0 .9 .7 8"], "chainlink": ["ring 0 0 .8 .3 7"], "arc": ["arc 0 -.7 1 50 130 .12"],
}


static func mesh(name: String) -> ArrayMesh:
	if not _meshes.has(name):
		_meshes[name] = _build(name)
	return _meshes[name]


## A shared batch of up to n pieces, each with its own fixed random numbers.
static func many(name: String, n: int) -> MultiMesh:
	var key := "%s %d" % [name, n]
	if not _many.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh(name)
		mm.instance_count = n
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(name)
		for i in n:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), i))
		_many[key] = mm
	return _many[key]


static func _build(name: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(1, 0))  # x: how solid, y: shift toward the third color
	if LATHE.has(name):
		_lathe(st, LATHE[name])
	elif name == "cube":
		for d: Array in [[Vector3.RIGHT, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT]]:
			for s: float in [-0.35, 0.35]:
				var o: Vector3 = d[0].cross(d[1]) * s
				_quad(st, o - d[0] * 0.35 - d[1] * 0.35, o + d[0] * 0.35 - d[1] * 0.35, o + d[0] * 0.35 + d[1] * 0.35, o - d[0] * 0.35 + d[1] * 0.35, o)
	elif name in ["hoop", "hoop_up", "hoop_along"]:
		_hoop(st, 16, 1.0, 0.035 if name == "hoop" else 0.09, name == "hoop_up")
	elif name == "dialface":
		_hoop(st, 20, 1.0, 0.05, false)
		for i in 12:
			var d := Vector3(cos(TAU * i / 12), 0, sin(TAU * i / 12))
			var x: Vector3 = Vector3(-d.z, 0, d.x) * 0.035
			_quad(st, d * 0.75 - x, d * 0.75 + x, d * 0.95 + x, d * 0.95 - x, Vector3.UP)
	elif name == "dialhand":
		for hand: Array in [[Vector3(1, 0, 0), 0.8], [Vector3(-0.3, 0, 0.95), 0.5]]:
			var x: Vector3 = Vector3(-hand[0].z, 0, hand[0].x) * 0.045
			_quad(st, -x, x, hand[0] * hand[1] + x * 0.4, hand[0] * hand[1] - x * 0.4, Vector3.UP)
	elif name == "halo":  # fades out from the middle, through UV.x
		for i in 14:
			for corner: Array in [[Vector3.ZERO, 0.8], [Vector3(cos(TAU * i / 14), sin(TAU * i / 14), 0), 0.0], [Vector3(cos(TAU * (i + 1) / 14), sin(TAU * (i + 1) / 14), 0), 0.0]]:
				st.set_normal(Vector3.BACK)
				st.set_uv(Vector2(corner[1], 0))
				st.add_vertex(corner[0])
	else:
		var parts: Array = FLAT[name] if FLAT.has(name) else PowerLook.looks().icons[name]
		_flat(st, parts, 0.5 if FLAT.has(name) else 1.0)
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
	for p: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(p)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_tri(st, a, b, c, out)
	_tri(st, a, c, d, out)


static func _lathe(st: SurfaceTool, row: Array) -> void:
	var sides: int = row[0]
	for k in range(1, row.size() - 3, 2):
		for i in sides:
			var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
			var low := Vector3(0, row[k + 1], 0)
			var high := Vector3(0, row[k + 3], 0)
			var out := a + b + Vector3(0, (row[k] - row[k + 2]) * 2.0, 0)
			if row[k] > 0.0:
				_tri(st, low + a * row[k], low + b * row[k], high + b * row[k + 2], out)
			if row[k + 2] > 0.0:
				_tri(st, low + a * row[k], high + b * row[k + 2], high + a * row[k + 2], out)


static func _hoop(st: SurfaceTool, sides: int, r: float, thick: float, up: bool) -> void:
	for i in sides:
		for j in 4:
			var p: Array = []
			for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * c[0] / sides
				var b: float = TAU * c[1] / 4
				var flat := (r + cos(b) * thick)
				p.append(Vector3(cos(a) * flat, sin(a) * flat, sin(b) * thick) if up else Vector3(cos(a) * flat, sin(b) * thick, sin(a) * flat))
			var mid: Vector3 = (p[0] + p[2]) * 0.5
			_quad(st, p[0], p[1], p[2], p[3], mid - mid.normalized() * r)


## parts: poly x y..., box x y w h, disc x y r sides, ring x y r width sides, arc x y r from to width, bar x1 y1 x2 y2 width,
## star x y r inner points. A 2 after the name means a second color, in front.
static func _flat(st: SurfaceTool, parts: Array, size: float) -> void:
	for part: String in parts:
		var word := part.get_slice(" ", 0)
		var v: Array = Array(part.split(" ")).slice(1).map(func(s: String) -> float: return s.to_float())
		var front := word.ends_with("2")
		st.set_uv(Vector2(1, 0.5 if front else 0.0))
		var deep := 0.2 if front else 0.13
		for shape: PackedVector2Array in _outline(word.trim_suffix("2"), v):
			var ids := Geometry2D.triangulate_polygon(shape)
			for z: float in [-deep, deep]:
				for i in range(0, ids.size(), 3):
					var p: Array = [0, 1, 2].map(func(k: int) -> Vector3: return Vector3(shape[ids[i + k]].x, shape[ids[i + k]].y, z) * size)
					_tri(st, p[0], p[1], p[2], Vector3(0, 0, z))
			for i in shape.size():
				var a := shape[i]
				var b := shape[(i + 1) % shape.size()]
				var out := Vector3(b.y - a.y, a.x - b.x, 0)
				_quad(st, Vector3(a.x, a.y, -deep) * size, Vector3(b.x, b.y, -deep) * size, Vector3(b.x, b.y, deep) * size, Vector3(a.x, a.y, deep) * size, out * (-1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0))


static func _outline(word: String, v: Array) -> Array:
	var out := PackedVector2Array()
	match word:
		"poly":
			for i in range(0, v.size(), 2):
				out.append(Vector2(v[i], v[i + 1]))
		"box": out = PackedVector2Array([Vector2(v[0], v[1]), Vector2(v[0] + v[2], v[1]), Vector2(v[0] + v[2], v[1] + v[3]), Vector2(v[0], v[1] + v[3])])
		"bar":
			var a := Vector2(v[0], v[1])
			var b := Vector2(v[2], v[3])
			var x: Vector2 = (b - a).normalized().orthogonal() * v[4] * 0.5
			out = PackedVector2Array([a - x, b - x, b + x, a + x])
		"disc":
			for i in int(v[3]):
				out.append(Vector2(v[0], v[1]) + Vector2.from_angle(TAU * (i + 0.5) / v[3]) * v[2])
		"star":
			for i in int(v[4]) * 2:
				out.append(Vector2(v[0], v[1]) + Vector2.from_angle(PI / 2 + PI * i / v[4]) * (v[2] if i % 2 == 0 else v[3]))
		"ring": return _bent(v[0], v[1], v[2] - v[3] * 0.5, 0.0, 360.0, v[3], int(v[4]))
		"arc": return _bent(v[0], v[1], v[2], v[3], v[4], v[5], maxi(3, int(absf(v[4] - v[3]) / 32.0)))
	return [out]


static func _bent(x: float, y: float, r: float, from: float, to: float, wide: float, steps: int) -> Array:
	var out: Array = []
	var at := Vector2(x, y)
	for i in steps:
		var a := Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / steps)))
		var b := Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i + 1) / steps)))
		out.append(PackedVector2Array([at + a * (r - wide * 0.5), at + a * (r + wide * 0.5), at + b * (r + wide * 0.5), at + b * (r - wide * 0.5)]))
	return out
