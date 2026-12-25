class_name PowerStream
extends RefCounted
## Small solid motes in one draw call: what runs out of one person into another, or what a body made of something sheds.

var show: PowerShow
var many: int
var node: MultiMeshInstance3D
var _dice := RandomNumberGenerator.new()
var _seeds: Array = []
var clock := 0.0


static func make(on: PowerShow, how_many: int, box: Vector3, colours: Array, glow := 0.0, round := false) -> PowerStream:
	var s := PowerStream.new()
	s.show = on
	s.many = how_many
	s._dice.seed = 9
	var mesh: PrimitiveMesh
	if round:
		mesh = SphereMesh.new()
		mesh.radius = box.x * 0.5
		mesh.height = box.y
		mesh.radial_segments = 6
		mesh.rings = 3
	else:
		mesh = BoxMesh.new()
		mesh.size = box
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	if glow > 0.0: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = how_many
	s.node = MultiMeshInstance3D.new()
	s.node.multimesh = mm
	s.node.top_level = true
	s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.node.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	on.add_child(s.node)
	for i in how_many:
		s._seeds.append([s._dice.randf(), s._dice.randf(), s._dice.randf(), s._dice.randf()])
		mm.set_instance_color(i, Color(colours[i % colours.size()]) * (1.0 + minf(glow, 0.12)))      # more than this turns every colour white
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
	return s


func off() -> void:
	if is_instance_valid(node): node.queue_free()


func _mote(i: int, at: Vector3, big: float, turn := Vector3.ZERO) -> void:
	node.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * maxf(big, 0.001)), at))


## Runs from one place to another for as long as `share` is above 0. It bows out and gathers again at the end.
func flow(from: Vector3, to: Vector3, share: float, dt: float) -> void:
	clock += dt
	var way := (to - from).normalized()
	var side := way.cross(Vector3.UP).normalized()
	for i in many:
		var r: Array = _seeds[i]
		var u := fposmod(r[0] + clock * (0.9 + 0.5 * r[1]), 1.0)
		var a: float = r[2] * TAU + u * 5.0
		var out: float = sin(u * PI) * (0.12 + 0.2 * r[3])
		_mote(i, from.lerp(to, u * u * (3.0 - 2.0 * u)) + (side * cos(a) + Vector3.UP * sin(a)) * out + Vector3.UP * 0.25 * sin(u * PI), share * (0.5 + 0.7 * r[3]) * sin(minf(u * 6.0, 1.0) * PI * 0.5) * minf((1.0 - u) * 7.0, 1.0), Vector3(a, a * 1.7, 0))


## Settles over a spot from above, slowly, as wide as `r`, and goes no lower than `ground`.
func fall(at: Vector3, r: float, ground: float, share: float, dt: float) -> void:
	clock += dt
	for i in many:
		var q: Array = _seeds[i]
		var u := fposmod(q[0] + clock * (0.55 + 0.35 * q[1]), 1.0)
		var a: float = q[2] * TAU + clock * 1.6
		var to := at + Vector3(cos(a) * r * q[3], -u * 1.9, sin(a) * r * q[3])
		to.y = maxf(to.y, ground + 0.03)
		_mote(i, to, share * (0.6 + 0.7 * q[1]) * minf(u * 6.0, 1.0) * minf((1.0 - u) * 4.0, 1.0), Vector3(a, clock * 2.0 + q[0] * 6.0, a * 0.5))


## Closes around a body from the ground up, turns with it, and falls off again. `on` and `gone` go from 0 to 1.
func wrap(foot: Vector3, high: float, on: float, gone: float, dt: float) -> void:
	clock += dt
	for i in many:
		var q: Array = _seeds[i]
		var u := (i + 0.5) / many
		var here := clampf((on * 1.4 - u) * 5.0, 0.0, 1.0)
		var a := i * 2.4 + clock * 5.0
		var wide: float = 0.3 * (1.0 if u < 0.8 else 0.75) + 0.9 * (1.0 - here) + gone * (0.5 + q[1])
		var at := foot + Vector3(cos(a) * wide, u * high * (1.0 - gone * gone), sin(a) * wide)
		_mote(i, at, here * (1.0 - gone) * (0.8 + 0.5 * q[0]), Vector3(0, -a, 0))


## A cloud that rolls over and closes around them. `far` is how much of the way it has come, `r` how wide it is there.
func billow(from: Vector3, to: Vector3, far: float, r: float, share: float, dt: float) -> void:
	clock += dt
	for i in many:
		var q: Array = _seeds[i]
		var u := clampf(far * (1.5 - 0.5 * q[0]), 0.0, 1.0)
		var wide := r * lerpf(0.15, 1.0, u)
		var a: float = q[2] * TAU + clock * (0.8 + q[1])
		_mote(i, from.lerp(to, u) + Vector3(cos(a) * wide * q[3], (q[1] - 0.45) * 1.3 * wide + 0.08 * sin(clock * 3.0 + a), sin(a) * wide * q[3]), share * lerpf(0.35, 1.0, u) * (0.6 + 0.6 * q[0]), Vector3(a, a * 0.6, 0))


## Leaves the body all over. how: "rise", "fall", "fly", "drip" or "buzz".
func shed(who: Fighter, how: String, share: float, dt: float) -> void:
	clock += dt
	for i in many:
		var r: Array = _seeds[i]
		var u := fposmod(r[0] + clock * {"rise": 0.55, "fall": 0.9, "fly": 0.5, "drip": 1.1, "buzz": 0.4}[how] * (0.7 + 0.6 * r[1]), 1.0)
		var stick: Array = PowerBody.LIMBS[i % 8] if i % 3 else [Fighter.PELVIS, Fighter.HEAD]
		var start: Vector3 = who.pts[stick[0]].lerp(who.pts[stick[1]], r[2])
		var a: float = r[3] * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var big: float = share * (0.55 + 0.7 * r[1])
		match how:
			"rise": _mote(i, start + out * (0.12 + 0.14 * u) + Vector3.UP * u * 0.95, big * (0.5 + u) * minf((1.0 - u) * 3.0, 1.0), Vector3(a, u * 2.0, 0))
			"fall", "drip":
				var at := start + out * 0.14 + Vector3.DOWN * u * u * 1.3
				at.y = maxf(at.y, who.root.y + 0.02)
				_mote(i, at, big * minf(u * 8.0, 1.0) * minf((1.0 - u) * 5.0, 1.0), Vector3(a, u * 6.0, 0) if how == "fall" else Vector3.ZERO)
			"fly":
				a += u * 5.0
				_mote(i, start + Vector3(cos(a), 0, sin(a)) * (0.16 + 0.5 * u) + Vector3.UP * (0.45 * u), big * minf(u * 6.0, 1.0) * minf((1.0 - u) * 4.0, 1.0), Vector3(a, clock * 3.0 + r[2] * 6.0, u * 4.0))
			"buzz":
				var t: float = clock * (5.0 + 4.0 * r[1]) + r[2] * 30.0
				_mote(i, start + Vector3(sin(t), sin(t * 1.31 + r[0] * 9.0), cos(t * 0.87)) * (0.14 + 0.16 * r[3]), big, Vector3(0, t, 0))


## Every mote away from one spot and back again, for a body that a blow went through.
func burst(at: Vector3, way: Vector3, u: float) -> void:
	for i in many:
		var r: Array = _seeds[i]
		var out: Vector3 = (way * (0.6 + r[0]) + Vector3(r[1] - 0.5, r[2] - 0.35, r[3] - 0.5) * 1.3)
		_mote(i, at + out * sin(u * PI) * 0.7, (0.6 + 0.8 * r[1]) * sin(u * PI), Vector3(r[1], r[2], r[3]) * 6.0 * u)
