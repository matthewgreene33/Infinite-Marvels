class_name BentCar
extends RefCounted
## Bends the picture of a car where the simulation says it was hit: the metal gives way there, and what lies around it is dragged along.

const REACH := 1.5            # metres around the knock that move with it
const PIECE := 0.55           # no flat longer than this, or it could not fold
const BODY := Vector3(0, 0.5, 0)     # the middle of the body, as the car is drawn


## `bends` are [x, y, z, dx, dy, dz, deep] on the body, from sim/car_body.gd.
static func bend(g: Mesher, bends: Array) -> void:
	if bends.is_empty(): return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for i in range(0, g.v.size(), 3):
		for t in _cut(g.v[i], g.v[i + 1], g.v[i + 2]):
			var a := _moved(t[0], bends)
			var b := _moved(t[1], bends)
			var d := _moved(t[2], bends)
			var flat := (d - a).cross(b - a).normalized()
			var shade: Color = g.c[i]
			if shade.a > 0.0:         # torn paint, darker the more it was moved
				var kind := shade.a
				shade = shade.darkened(clampf(((a - t[0]).length() + (b - t[1]).length() + (d - t[2]).length()) * 0.28, 0.0, 0.4))
				shade.a = kind
			for p in [a, b, d]:
				v.append(p)
				n.append(flat)
				c.append(shade)
				uv.append(g.uv[i])
	g.v = v
	g.n = n
	g.c = c
	g.uv = uv


static func _cut(a: Vector3, b: Vector3, d: Vector3) -> Array:
	var ab := a.distance_to(b)
	var bd := b.distance_to(d)
	var da := d.distance_to(a)
	var most := maxf(ab, maxf(bd, da))
	if most <= PIECE: return [[a, b, d]]
	if most == ab: return _cut(a, (a + b) / 2, d) + _cut((a + b) / 2, b, d)
	if most == bd: return _cut(a, b, (b + d) / 2) + _cut(a, (b + d) / 2, d)
	return _cut(a, b, (d + a) / 2) + _cut((d + a) / 2, b, d)


static func _moved(p: Vector3, bends: Array) -> Vector3:
	var out := p
	for b in bends:
		var near := p.distance_to(Vector3(b[0], b[1], b[2]) + BODY) / REACH
		if near >= 1.0: continue
		var give := (1.0 - near * near)
		# The metal folds rather than sinking evenly.
		var fold := 0.8 + 0.3 * sin(p.x * 9.0 + p.z * 7.0 + p.y * 5.0)
		out += Vector3(b[3], b[4], b[5]) * float(b[6]) * give * give * fold
	return out
