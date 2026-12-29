class_name Flames
extends Node3D
## Fire, smoke, sparks, what burning leaves behind, what a power left on the ground, and the water from a firefighter's hose.
## Everything here comes from the snapshot: fires, charred tiles, marks and who is spraying.

const DISCS := {"ice": Color(0.75, 0.93, 1.0, 0.6), "wet": Color(0.18, 0.36, 0.62, 0.4), "acid": Color(0.45, 0.85, 0.15, 0.65)}
const LAMPS := 6           # real lights, on the thickest parts of the fire
const FLAMES := 700        # the most tongues of fire drawn at once

var _scorch := _many(_flat(2.7), _shader("scorch"))
var _glow := _many(_flat(1.0), _shader("glow"))
var _flames := _many(_card(0.5), _shader("flame"))
var _smoke := _many(_card(0.0), _shader("smoke"))
var _sparks := _many(_drop(), _paint())
var _water := _many(_drop(), _paint())
var _marks := Node3D.new()
var _lamps: Array[OmniLight3D] = []
var _burning := []        # [ground position, height of the roof over it, or 0, ticks of fuel left, burning car]
var _born := {}           # where -> when it was first seen burning
var _hoses := []          # [person id, what they aim at]
var _was_marks := []
var _was_charred := []
var _t := 0.0


func _init() -> void:
	for n in [_scorch, _glow, _flames, _smoke, _sparks, _water, _marks]: add_child(n)
	_smoke.sorting_offset = -0.5          # flames show through the smoke that rises past them
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color("#ff8a2a")
		l.omni_range = 11.0
		l.omni_attenuation = 1.4
		l.visible = false
		add_child(l)
		_lamps.append(l)


func clear() -> void:
	_was_marks = []
	_was_charred = []
	_born = {}
	for c in _marks.get_children(): c.queue_free()
	_fill(_scorch, [])
	show_scene([], [], [], func(_id, _x, _z): return 0.0)
	tick(0.0, {})


## roof_of(place, x, z) is the height of the roof that hides that place, or 0 if it is open.
func show_scene(fires: Array, marks: Array, hoses: Array, roof_of: Callable, charred: Array = []) -> void:
	var born := {}
	_burning = []
	var hot := {}
	for f in fires:
		var at := Vector3(f.pos[0], 0.2, f.pos[1])
		born[at] = _born.get(at, _t)
		hot[int(f.place)] = true
		_burning.append([at, float(roof_of.call(int(f.place), f.pos[0], f.pos[1])), int(f.left), f.get("car", false)])
	_born = born
	_hoses = hoses
	var black: Array = charred.map(func(c): return [c[0], c[1], hot.has(int(c[2]))])
	if black != _was_charred:
		_was_charred = black
		var list := []
		for c in black: list.append([Vector3(c[0], 0.215 + 0.004 * fposmod(c[0] * 0.37 + c[1] * 0.61, 1.0), c[1]), Vector3.ONE, Color.WHITE, Color(fposmod(c[0] * 0.13 + c[1] * 0.29, 1.0), float(c[2]), 0, 0)])
		_fill(_scorch, list)
	if marks == _was_marks: return
	_was_marks = marks.duplicate(true)
	for c in _marks.get_children(): c.queue_free()
	for m in marks:
		var disc := CylinderMesh.new()
		disc.top_radius = float(m.r) + 1.0
		disc.bottom_radius = disc.top_radius
		disc.height = 0.04
		disc.radial_segments = 12
		var paint := StandardMaterial3D.new()
		paint.albedo_color = DISCS.get(m.kind, DISCS.wet)
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var it := MeshInstance3D.new()
		it.mesh = disc
		it.material_override = paint
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.position = Vector3(m.pos[0], 0.24, m.pos[1])
		_marks.add_child(it)


func tick(dt: float, people: Dictionary) -> void:
	_t += dt
	var flames := []
	var puffs := []
	var sparks := []
	var glows := []
	var n := _burning.size()
	var each := 3 if n < 60 else 2 if n < 150 else 1
	var smoky := maxi(5, n / 12)           # one column of smoke to so many tiles
	var cells := {}                        # thick parts of the fire -> [sum of where, how many]
	var alight := {}                       # tile -> true
	for i in n:
		if flames.size() >= FLAMES: break
		var at: Vector3 = _burning[i][0]
		var roof: float = _burning[i][1]
		var car: bool = _burning[i][3]
		var seed := fposmod(at.x * 0.173 + at.z * 0.367, 1.0)
		var grow := clampf((_t - _born.get(at, 0.0)) / 2.5, 0.0, 1.0) * 0.6 + 0.4
		grow *= clampf(_burning[i][2] / 6.0, 0.45, 1.0)        # it sinks as the fuel runs out
		var flick := 0.88 + 0.12 * sin(_t * 7.0 + seed * 40.0)
		alight[Vector2i(floori(at.x / 2.0), floori(at.z / 2.0))] = true
		for k in each:
			var turn := seed * TAU + k * TAU / 3.0
			var off := Vector3(cos(turn), 0, sin(turn)) * (0.0 if k == 0 else 0.75)
			var high := (3.1 if k == 0 else 1.9) * grow * flick * (0.75 + 0.5 * fposmod(seed * 7.0 + k * 0.31, 1.0))
			flames.append([at + off + Vector3.UP * (0.75 if car else 0.0), Vector3(1.5 + 0.7 * grow, high, 1), Color.WHITE, Color(fposmod(seed + k * 0.37, 1.0), 1.0, 0, 0)])
		if roof > 0.0 and i % 2 == 0 and grow > 0.7:       # it has broken through the roof
			flames.append([at + Vector3.UP * (roof - 0.3), Vector3(2.4, 3.4 * grow * flick, 1), Color.WHITE, Color(fposmod(seed + 0.5, 1.0), 1.0, 0, 0)])
		for k in 2 if n < 100 else 1:            # sparks ride the hot air up and drift off
			var u := fposmod(_t * (0.45 + 0.25 * seed) + seed * 3.0 + k * 0.5, 1.0)
			var drift := Vector3(sin(u * 9.0 + seed * 20.0) * 0.5 + u * u * 2.2, maxf(roof, 0.6) + u * 6.5, cos(u * 7.0 + seed * 30.0 + k) * 0.5)
			sparks.append([at + drift, Vector3.ONE * 1.1 * (1.0 - u) * grow, Color(3.0, 1.1 + 0.8 * (1.0 - u), 0.15)])
		if i % smoky == 0:
			for k in 6 if n < 40 else 4:
				var u := fposmod(_t * 0.13 + seed + k / (6.0 if n < 40 else 4.0), 1.0)
				var rise := maxf(roof, 1.2) + 1.0 + u * (11.0 + minf(n, 60) * 0.12)
				var s := 1.8 + u * (5.0 + minf(n, 60) * 0.04)
				var grey := 0.06 + u * 0.16
				var thick := 0.62 * smoothstep(0.0, 0.12, u) * (1.0 - u * u) * (grow if car or i > 0 else maxf(grow, 0.6))
				puffs.append([at + Vector3(sin(u * 4.0 + seed * 9.0) * 0.9 + u * u * 6.0, rise, cos(u * 3.0 + seed * 7.0) * 0.9 + u * 1.5), Vector3(s, s, s), Color(grey, grey * 0.93, grey * 0.9, thick), Color(fposmod(seed + k * 0.23, 1.0), clampf(1.0 - u * 3.0, 0.0, 1.0), 0, 0)])
		if i % 2 == 0 or n < 20:
			glows.append([at + Vector3.UP * (0.09 + 0.002 * (i % 7)), Vector3.ONE * (6.0 + 0.6 * sin(_t * 8.0 + seed * 30.0)), Color(1.0, 0.36, 0.05, 0.2 * grow)])
		var cell := Vector2i(floori(at.x / 7.0), floori(at.z / 7.0))
		var c: Array = cells.get_or_add(cell, [Vector3.ZERO, 0])
		c[0] += at
		c[1] += 1
	for p in people.values():          # anybody standing in it is alight too
		if alight.is_empty(): break
		if not p.visible or not alight.has(Vector2i(floori(p.position.x / 2.0), floori(p.position.z / 2.0))): continue
		for k in 3:
			flames.append([p.position + Vector3(sin(k * 2.1) * 0.2, 0.2 + k * 0.45, cos(k * 2.1) * 0.2), Vector3(0.55, 0.95, 1), Color.WHITE, Color(fposmod(p.position.x + k * 0.3, 1.0), 0.95, 0, 0)])
	var thick := cells.values()
	thick.sort_custom(func(a, b): return a[1] > b[1])
	for i in LAMPS:
		var lamp := _lamps[i]
		lamp.visible = i < thick.size()
		if not lamp.visible: continue
		lamp.position = thick[i][0] / thick[i][1] + Vector3.UP * 2.6
		lamp.light_energy = (1.3 + 0.25 * minf(thick[i][1], 8)) * (0.85 + 0.1 * sin(_t * 13.0 + i * 2.0) + 0.08 * sin(_t * 23.0 + i))
	var drops := []
	for h in _hoses:
		if not people.has(h[0]) or not people[h[0]].visible: continue
		var from: Vector3 = people[h[0]].position + Vector3.UP * 1.2
		var to: Vector3 = h[1] + Vector3.UP * 0.8
		var high := from.distance_to(to) * 0.18
		for k in 40:
			var u := fposmod(k / 40.0 + _t * 1.6, 1.0)
			var p := from.lerp(to, u) + Vector3.UP * sin(u * PI) * high + Vector3(sin(k * 12.9), sin(k * 7.3), sin(k * 3.1)) * 0.22 * u
			drops.append([p, Vector3.ONE * (0.7 + u), Color("#9fd2ff")])
		for k in 3:          # steam where it lands
			var u := fposmod(_t * 0.8 + k / 3.0, 1.0)
			puffs.append([to + Vector3(sin(k * 2.0), u * 2.2, cos(k * 2.0)) * 1.0, Vector3.ONE * (0.8 + u * 2.0), Color(0.75, 0.77, 0.8, 0.45 * (1.0 - u)), Color(k / 3.0, 0, 0, 0)])
	_fill(_flames, flames)
	_fill(_smoke, puffs)
	_fill(_sparks, sparks)
	_fill(_glow, glows)
	_fill(_water, drops)


static func _fill(node: MultiMeshInstance3D, list: Array) -> void:
	var mm := node.multimesh
	if mm.instance_count < list.size(): mm.instance_count = list.size() + 64
	mm.visible_instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(list[i][1]), list[i][0]))
		mm.set_instance_color(i, list[i][2])
		if list[i].size() > 3: mm.set_instance_custom_data(i, list[i][3])


static func _many(mesh: Mesh, paint: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 64
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2000, -10, -2000), Vector3(4000, 200, 4000))
	return node


static func _shader(named: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/%s.gdshader" % named)
	return m


static func _paint() -> StandardMaterial3D:
	var p := StandardMaterial3D.new()
	p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.vertex_color_use_as_albedo = true
	return p


## An upright sheet. `lift` is how far its middle stands above its foot, in heights.
static func _card(lift: float) -> Mesh:
	var m := QuadMesh.new()
	m.size = Vector2.ONE
	m.center_offset = Vector3(0, lift, 0)
	return m


static func _flat(size: float) -> Mesh:
	var m := PlaneMesh.new()
	m.size = Vector2.ONE * size
	return m


static func _drop() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.14
	return m
