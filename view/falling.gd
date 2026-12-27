class_name FallingBuilding
extends Node3D
## A building on its way down. Its lowest floor gives way and the rest comes down on it, faster and faster, into its own dust,
## while the heap grows where it stood. Only the drawing: collapse.gd has already decided who was inside.

const PULL := 6.0            # m/s². Every floor it breaks slows it a little below free fall
const SETTLES := 5.0         # seconds until the dust has gone

var _old: Node3D
var _heap: Node3D
var _middle: Vector3
var _high: float
var _time := 0.0
var _lean: Vector3
var _dust: Array = []        # [node, from, way, big, when]
var _bits: Array = []        # [node, speed, spin]
static var _material: ShaderMaterial
var _noise := Noises.new()
var _knocks: Array = []
var _luck := RandomNumberGenerator.new()


## `old` is the building as it stood, `heap` what is left of it, both drawn where the city has them.
func setup(old: Node3D, heap: Node3D, rect: Rect2, high: float, wall: Color, id: int) -> void:
	_old = old
	_heap = heap
	_luck.seed = id
	_middle = Vector3(rect.get_center().x, 0, rect.get_center().y)
	_high = high
	_lean = Vector3(_luck.randf_range(-0.07, 0.07), 0, _luck.randf_range(-0.07, 0.07))
	add_child(_old)
	add_child(_noise)
	for n in range(1, int(high / Geo.FLOOR_H) + 1): _knocks.append(sqrt(2.0 * n * Geo.FLOOR_H / PULL))
	_heap.scale.y = 0.1
	for i in 70:
		var a := i * TAU / 70.0 + _luck.randf_range(-0.1, 0.1)
		var out := Vector3(cos(a), 0, sin(a))
		var edge := _middle + Vector3(clampf(out.x * 0.75, -0.5, 0.5) * rect.size.x, 0.4, clampf(out.z * 0.75, -0.5, 0.5) * rect.size.y)
		var g := Mesher.new()
		g.blob(Vector3.ZERO, Vector3.ONE, Color("#b9b0a4").lerp(wall, 0.2).darkened(_luck.randf_range(0.0, 0.16)), i)
		if i % 3 == 0: edge = _middle + (edge - _middle) * _luck.randf_range(0.1, 0.8) + Vector3.UP * 1.5     # and up through the middle
		var cloud := _put(g, "Dust%d" % i)
		cloud.material_override = _haze()
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dust.append([cloud, edge, out * _luck.randf_range(3.0, 7.5) + Vector3.UP * _luck.randf_range(0.4, 2.2), _luck.randf_range(2.0, 4.0) * (1.0 + _high * 0.03), _luck.randf_range(0.1, 0.7) * _falls()])
	for i in 40:
		var g := Mesher.new()
		g.box(Vector3.ZERO, Vector3(_luck.randf_range(0.2, 0.8), _luck.randf_range(0.2, 0.5), _luck.randf_range(0.2, 0.7)), wall.darkened(_luck.randf_range(0.0, 0.3)), Mesher.PLAIN, 0.0, true)
		var side := _luck.randf() * TAU
		var way := Vector3(cos(side), 0, sin(side))
		var mi := _put(g, "Bit%d" % i)
		mi.position = _middle + Vector3(clampf(way.x, -0.5, 0.5) * rect.size.x, _luck.randf_range(0.3, 1.0) * _high, clampf(way.z, -0.5, 0.5) * rect.size.y)
		mi.scale = Vector3.ONE
		_bits.append([mi, way * _luck.randf_range(1.0, 4.0) + Vector3.UP * _luck.randf_range(-1.0, 1.5), Vector3(_luck.randf_range(-5, 5), _luck.randf_range(-5, 5), _luck.randf_range(-5, 5))])


## See-through, and thinner toward its edges, so many of them together make one cloud.
static func _haze() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://view/haze.gdshader")
	return _material


func _put(g: Mesher, what: String) -> MeshInstance3D:
	var mi := g.instance(self, what)
	mi.scale = Vector3.ONE * 0.001
	return mi


## Seconds until the roof reaches the ground.
func _falls() -> float: return sqrt(2.0 * _high / PULL)


func _process(dt: float) -> void: advance(dt)


func advance(dt: float) -> void:
	if _time == 0.0:
		_noise.play("slam", 2.0, 0.6)
		_noise.play("crash", 0.0, 0.6)
	for n in _knocks.duplicate():        # one floor after another
		if _time < n: continue
		_knocks.erase(n)
		_noise.play("slam", 1.0, _luck.randf_range(0.5, 0.75))
		_noise.play("deep", 2.0, 0.8)
	_time += dt
	var down := 0.5 * PULL * _time * _time
	if _high > 4.0 * Geo.FLOOR_H:      # a tower goes a storey at a time: each one holds for a moment, then is crushed
		var storeys := down / Geo.FLOOR_H
		down = (floorf(storeys) + smoothstep(0.0, 1.0, pow(storeys - floorf(storeys), 2.0))) * Geo.FLOOR_H
	var share := clampf(down / _high, 0.0, 1.0)
	if is_instance_valid(_old):
		if share >= 1.0: _old.queue_free()
		else:
			var turn := Basis.from_euler(_lean * share)
			_old.transform = Transform3D(turn, _middle - turn * _middle + Vector3(sin(_time * 47.0) * 0.05, -down, cos(_time * 53.0) * 0.05))
	if is_instance_valid(_heap): _heap.scale.y = lerpf(0.1, 1.0, smoothstep(0.35, 1.0, share))
	for d in _dust:
		var t: float = _time - d[4]
		if t <= 0.0: continue
		# Out fast, then it hangs, thins out and is gone.
		d[0].position = d[1] + d[2] * (1.0 - exp(-1.3 * t)) / 1.3
		d[0].scale = Vector3.ONE * maxf(d[3] * (1.0 - exp(-2.0 * t)) * (1.0 + 0.12 * t), 0.001)
		d[0].set_instance_shader_parameter("thick", 1.0 - smoothstep(1.2, SETTLES - 1.2, t))
	for b in _bits:
		var mi: MeshInstance3D = b[0]
		b[1].y -= 9.81 * dt
		mi.position += b[1] * dt
		mi.rotation += b[2] * dt
		if mi.position.y < 0.25:
			mi.position.y = 0.25
			b[1] = Vector3(b[1].x * 0.5, absf(b[1].y) * 0.25, b[1].z * 0.5)
			b[2] *= 0.4
		if _time > SETTLES - 1.0: mi.scale = Vector3.ONE * maxf(SETTLES - _time, 0.001)
	if _time >= SETTLES: queue_free()
