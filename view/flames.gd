class_name Flames
extends Node3D
## Fire, smoke, what a power left on the ground, and the water from a firefighter's hose.
## Everything here comes from the snapshot: fires, marks and who is spraying.

const DISCS := {"ice": Color(0.75, 0.93, 1.0, 0.6), "wet": Color(0.18, 0.36, 0.62, 0.4), "acid": Color(0.45, 0.85, 0.15, 0.65)}
const FIRE_COLOURS := [Color("#ffc21a"), Color("#ff6a00"), Color("#e8300c")]

var _flames := _many(_cone(), _paint(null))
var _smoke := _many(_sheet(), _paint(_soft()))
var _water := _many(_drop(), _paint(null))
var _marks := Node3D.new()
var _burning := []        # [ground position, height of the roof over it, or 0]
var _hoses := []          # [person id, what they aim at]
var _was_marks := []
var _t := 0.0


func _init() -> void:
	for n in [_flames, _smoke, _water, _marks]: add_child(n)


func clear() -> void:
	_was_marks = []
	for c in _marks.get_children(): c.queue_free()
	show_scene([], [], [], func(_id): return 0.0)


## roof_of(place, x, z) is the height of the roof that hides that place, or 0 if it is open.
func show_scene(fires: Array, marks: Array, hoses: Array, roof_of: Callable) -> void:
	_burning = fires.map(func(f): return [Vector3(f.pos[0], 0.2, f.pos[1]), float(roof_of.call(int(f.place), f.pos[0], f.pos[1]))])
	_hoses = hoses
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
	for i in _burning.size():
		var at: Vector3 = _burning[i][0]
		var roof: float = _burning[i][1]
		for k in 3 if _burning.size() < 150 else 1:
			var flick := 0.75 + 0.35 * sin(_t * (9.0 + k * 2.3) + i * 1.7 + k * 2.1)
			var off := Vector3(sin(i * 3.1 + k * 2.4) * 0.65, 0, cos(i * 5.3 + k * 1.9) * 0.65)
			flames.append([at + off + Vector3.UP * 0.8 * flick, Vector3(1.35, flick * (1.8 - k * 0.3), 1.35), FIRE_COLOURS[(i + k) % 3]])
		if roof > 0.0 and i % 2 == 0:       # it has broken through the roof
			var flick := 0.8 + 0.4 * sin(_t * 11.0 + i)
			flames.append([at + Vector3.UP * (roof + 0.6 * flick), Vector3(1.3, flick * 1.6, 1.3), FIRE_COLOURS[i % 3]])
		if i % 2 == 0 or _burning.size() < 12:
			for k in 4:
				var u := fposmod(_t * 0.22 + i * 0.37 + k / 4.0, 1.0)
				var rise := maxf(roof, 1.5) + u * 9.0
				var s := 2.2 + u * 4.0
				puffs.append([at + Vector3(sin(u * 4.0 + i) * 0.7 + u * 2.5, rise, cos(u * 3.0 + i) * 0.7), Vector3(s, s, s), Color(0.13, 0.12, 0.12, 0.85 * (1.0 - u * u))])
	var drops := []
	for h in _hoses:
		if not people.has(h[0]) or not people[h[0]].visible: continue
		var from: Vector3 = people[h[0]].position + Vector3.UP * 1.2
		var to: Vector3 = h[1] + Vector3.UP * 0.8
		var high := from.distance_to(to) * 0.18
		for k in 22:
			var u := fposmod(k / 22.0 + _t * 1.6, 1.0)
			var p := from.lerp(to, u) + Vector3.UP * sin(u * PI) * high
			drops.append([p, Vector3.ONE * (0.7 + u), Color("#9fd2ff")])
	_fill(_flames, flames)
	_fill(_smoke, puffs)
	_fill(_water, drops)


static func _fill(node: MultiMeshInstance3D, list: Array) -> void:
	var mm := node.multimesh
	if mm.instance_count < list.size(): mm.instance_count = list.size() + 32
	mm.visible_instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(list[i][1]), list[i][0]))
		mm.set_instance_color(i, list[i][2])


static func _many(mesh: Mesh, paint: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = 32
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2000, -10, -2000), Vector3(4000, 200, 4000))
	return node


static func _paint(tex: Texture2D) -> StandardMaterial3D:
	var p := StandardMaterial3D.new()
	p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.vertex_color_use_as_albedo = true
	if tex:
		p.albedo_texture = tex
		p.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		p.billboard_keep_scale = true
	return p


static func _cone() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = 0.5
	m.height = 1.5
	m.radial_segments = 5
	m.rings = 1
	return m


static func _sheet() -> Mesh:
	var m := QuadMesh.new()
	m.size = Vector2.ONE
	return m


static func _drop() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.14
	return m


static func _soft() -> Texture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.5, Color(1, 1, 1, 0.6))
	var t := GradientTexture2D.new()
	t.gradient = fade
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t
