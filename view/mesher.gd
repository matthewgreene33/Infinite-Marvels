class_name Mesher
extends RefCounted
## Collects flat-coloured shapes into one mesh, so a whole building is one draw call.
## Vertex alpha tells the shader what a surface is: 1 plain, 0.5 window, 0 always glowing.
## The ones in between are things that stand still, so the shader can draw their bricks, boards or grain on them.

const PLAIN := 1.0
const BRICK := 0.95
const BOARDS := 0.9
const TILES := 0.85
const PAVING := 0.8
const GRAIN := 0.77
const WINDOW := 0.5
const GLOW := 0.0

var xf := Transform3D.IDENTITY
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://view/flat.gdshader")
	return _material


func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, kind := PLAIN, luck := 0.0, out := Vector3.ZERO) -> void:
	a = xf * a
	b = xf * b
	d = xf * d
	var normal := (d - a).cross(b - a).normalized()
	if out != Vector3.ZERO and normal.dot(xf.basis * out) < 0:
		var t := b
		b = d
		d = t
		normal = -normal
	col.a = kind
	for p in [a, b, d]:
		v.append(p)
		n.append(normal)
		c.append(col)
		uv.append(Vector2(luck, 0))


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, out: Vector3, kind := PLAIN, luck := 0.0) -> void:
	tri(a, b, d, col, kind, luck, out)
	tri(a, d, e, col, kind, luck, out)


## A box given by its centre and size. The underside is skipped unless asked for.
func box(at: Vector3, size: Vector3, col: Color, kind := PLAIN, luck := 0.0, under := false, turn := Basis.IDENTITY) -> void:
	var keep := xf
	xf = xf * Transform3D(turn, at)
	var h := size / 2
	for i in 3:
		for s in [-1.0, 1.0]:
			if i == 1 and s < 0 and not under: continue
			var out := Vector3.ZERO
			out[i] = s
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(i + 1) % 3] = h[(i + 1) % 3]
			b[(i + 2) % 3] = h[(i + 2) % 3]
			var o := out * h[i]
			quad(o - a - b, o + a - b, o + a + b, o - a + b, col, out, kind, luck)
	xf = keep


## A tapered column with flat sides. top = 0 makes a cone.
func drum(at: Vector3, base: float, top: float, height: float, sides: int, col: Color, kind := PLAIN, spin := 0.0) -> void:
	for i in sides:
		var a := spin + TAU * i / sides
		var b := spin + TAU * (i + 1) / sides
		var pa := Vector3(cos(a), 0, sin(a))
		var pb := Vector3(cos(b), 0, sin(b))
		var up := Vector3(0, height, 0)
		var out := (pa + pb).normalized()
		tri(at + pa * base, at + pb * base, at + pb * top + up, col, kind, 0.0, out)
		if top > 0.0:
			tri(at + pa * base, at + pb * top + up, at + pa * top + up, col, kind, 0.0, out)
			tri(at + up, at + pa * top + up, at + pb * top + up, col, kind, 0.0, Vector3.UP)


## A lumpy ball: tree crowns, smoke, rocks.
func blob(at: Vector3, size: Vector3, col: Color, seed_value := 0, kind := PLAIN) -> void:
	var rows := [Vector2(0, -1), Vector2(0.85, -0.5), Vector2(0.95, 0.25), Vector2(0.5, 0.85), Vector2(0, 1)]
	var pts := []
	for r in rows.size():
		var ring := []
		for i in 6:
			var a := TAU * (i + r * 0.5) / 6
			var wob := 1.0 + 0.16 * sin(seed_value * 1.7 + i * 2.3 + r * 4.1)
			ring.append(at + Vector3(cos(a) * rows[r].x * wob, rows[r].y, sin(a) * rows[r].x * wob) * size)
		pts.append(ring)
	for r in rows.size() - 1:
		for i in 6:
			var j := (i + 1) % 6
			var p: Vector3 = pts[r][i]
			var q: Vector3 = pts[r][j]
			var s: Vector3 = pts[r + 1][i]
			var t: Vector3 = pts[r + 1][j]
			var shade: Color = col.lightened(0.05 * ((i + r + seed_value) % 3))
			if r > 0: tri(p, q, s, shade, kind, 0.0, (p + q + s) / 3 - at)
			if r < rows.size() - 2: tri(q, t, s, shade, kind, 0.0, (q + t + s) / 3 - at)


func build(uv2 := PackedVector2Array()) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if v.is_empty(): return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty(): arrays[Mesh.ARRAY_TEX_UV2] = uv2
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	return mesh


func instance(parent: Node, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build()
	mi.name = node_name
	parent.add_child(mi)
	return mi
