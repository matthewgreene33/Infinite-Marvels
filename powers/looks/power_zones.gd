class_name PowerZones
extends Node3D
## What powers do to a piece of the city for a while: ice or oil on the street, a flood, darkness, daylight at night,
## peace, and walls across the road. It shows the zones and barriers the simulation keeps, and nothing else.
## Silence has no look, because there is nothing to see.

## Colour, how much it hides, and how smooth it is. By power where that matters.
const SLICK := {"slime": ["#7fd64a", 0.85, 0.12], "oil": ["#17161c", 0.94, 0.3], "like_mole": ["#5a4433", 1.0, 0.95], "": ["#c4ecfb", 0.72, 0.05]}
const WALLS := {"cold": ["#bfe6f7", "#e6f7ff", "#93cdea"], "crystal": ["#49c8e8", "#8fe8ff", "#2f9fd4"], "force_field": ["#58b4ff", "#7cc6ff"], "constructs": ["#3df08c", "#6cf5ab"],
	"metal_shape": ["#aab6c1", "#8794a0", "#c4ced6"], "chains": ["#6d747c", "#858d96"], "lava": ["#ff5a1a", "#ffb02e", "#4a2a22"], "mud": ["#6b4a30", "#7d583b"], "shadow": ["#1d1826", "#2b2438"],
	"food": ["#ff8fc0", "#ffffff", "#e0405a"], "clay": ["#b8693f", "#a55c36"], "garbage": ["#6a7a4a", "#8a8f94", "#a8763c"], "paint": ["#f04a5a", "#3aa0f0", "#ffd23a"], "own_ground": ["#c9b48a", "#b39e76"],
	"plants": ["#4f9d45", "#3f8a3a", "#6b4a30"], "grow_things": ["#4f9d45", "#3f8a3a"], "hair": ["#5a3420", "#6e4229"], "like_spider": ["#f1f3f5", "#dfe4e8"], "sticky": ["#f4f0dc", "#e5dfc4"], "inflate": ["#ff6a5a", "#ff8f7a"],
	"stretch": ["#d9a27c", "#c98f69"], "lines": ["#5fe0ff", "#3ab8e8"], "radiation": ["#a8e84a", "#7fc42e"], "signs": ["#ffd23a", "#2b2b30", "#f04a3a"], "doors": ["#8a5a34", "#754a2a"], "trap_maker": ["#a8763c", "#6d747c"],
	"join_things": ["#8a8f94", "#a8763c", "#4a6fd0"], "banish": ["#8f6ae0", "#a98af0"], "bend_space": ["#8f6ae0", "#a98af0"], "limits": ["#e8eef4", "#cfd9e2"]}
const ROCK := ["#8d8a84", "#77746f", "#a19d94"]
const TILE := 2.0
const GROUND := 0.17

var _has := {}               # event -> [node, how far grown, wanted, kind, strength, motes]
var _clock := 0.0


static func wall_colours(power: String) -> Array: return WALLS.get(power, ROCK)


## list: [{ev, kind, known, strength, at: [x, z] and r in metres, or tiles: [[x, z], ...]}]
func update(list: Array) -> void:
	for id in _has: _has[id][2] = false
	for z in list:
		if not _has.has(z.ev):
			var node := _make(z)
			if node == null: continue
			add_child(node)
			_has[z.ev] = [node, 0.0, true, z.kind, float(z.r) if z.has("r") else 0.0]
		_has[z.ev][2] = true


func tick(dt: float) -> void:
	_clock += dt
	for id in _has.keys():
		var h: Array = _has[id]
		h[1] = clampf(h[1] + (dt * 1.4 if h[2] else -dt * 1.0), 0.0, 1.0)
		var u: float = 1.0 - pow(1.0 - h[1], 3.0)
		var node: Node3D = h[0]
		if h[1] <= 0.0 and not h[2]:
			node.queue_free()
			_has.erase(id)
			continue
		match h[3]:
			"wall", "plants":
				node.position.y = -3.2 * (1.0 - u)
			"dark", "light": node.scale = Vector3.ONE * maxf(u, 0.01)
			"flood":
				node.scale = Vector3(maxf(u, 0.01), 1.0, maxf(u, 0.01))
				node.position.y = GROUND + 0.16 * u 
			"peace":
				node.scale = Vector3(maxf(u, 0.01), 1.0, maxf(u, 0.01))
				_drift(node.get_node("Motes"), h[4], u)
			_: node.scale = Vector3(maxf(u, 0.01), 1.0, maxf(u, 0.01))


func _make(z: Dictionary) -> Node3D:
	var out := Node3D.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = int(z.ev) + 7
	if z.has("tiles"):
		if z.kind not in ["wall", "plants"]:
			out.free()
			return null          # a car across the road is drawn as the car it is
		var g := Mesher.new()
		var a: Array = z.tiles[0]
		var b: Array = z.tiles[-1]
		var along := Vector3(b[0] - a[0], 0, b[1] - a[1])          # the way the wall runs, so that its blocks stand shoulder to shoulder
		var step := along.length() / maxf(z.tiles.size() - 1, 1) if along.length() > 0.1 else TILE
		along = along.normalized() if along.length() > 0.1 else Vector3.RIGHT
		var turn := atan2(-along.z, along.x)
		for t in z.tiles:
			var at := Vector3(t[0], GROUND, t[1])
			if z.kind == "plants":
				for i in 5: g.blob(at + Vector3(dice.randf_range(-0.7, 0.7), dice.randf_range(0.5, 2.3), dice.randf_range(-0.7, 0.7)), Vector3.ONE * dice.randf_range(0.9, 1.5), Color(["#3f8a3a", "#4f9d45", "#35763a"][i % 3]), dice.randi(), Mesher.PLAIN)
			else:
				var c := wall_colours(z.known)
				for i in 3:
					var high := dice.randf_range(2.1, 3.0) * (0.75 + 0.25 * PowerShow.size(z.strength))
					g.box(at + along * (i - 1) * step / 3.0 + Vector3(0, high * 0.5, 0) + along.cross(Vector3.UP) * dice.randf_range(-0.12, 0.12), Vector3(step / 3.0 + 0.14, high, 1.1), Color(c[(i + int(t[0])) % c.size()]), Mesher.GRAIN if c == ROCK else Mesher.PLAIN, 0.3, false, Basis(Vector3.UP, turn + dice.randf_range(-0.08, 0.08)))
		g.instance(out, "Wall")
		return out
	out.position = Vector3(z.at[0], GROUND + 0.03, z.at[1])
	match z.kind:
		"slick":
			var s: Array = SLICK.get(z.known, SLICK[""])
			_sheet(out, z.r, dice, Color(s[0], s[1]), s[2], 0.35 if z.known != "oil" else 0.07)
		"flood": _water(out, z.r, dice)
		"dark": _dome(out, z.r, Color("#07060d", 0.8))
		"light":
			_pool(out, z.r)
		"peace":
			_sheet(out, z.r, dice, Color("#ffcf70", 0.18), 1.0, 0.1, true)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			var petal := BoxMesh.new()
			petal.size = Vector3(0.14, 0.02, 0.1)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color("#fff4d2")
			petal.material = m
			mm.mesh = petal
			mm.instance_count = 60
			var mi := MultiMeshInstance3D.new()
			mi.name = "Motes"
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-z.r, 0, -z.r), Vector3(z.r * 2, 8, z.r * 2))
			out.add_child(mi)
		_:
			out.free()
			return null
	return out


## A flat sheet with a ragged edge, in facets that each tilt a little so that they catch the light one by one.
func _sheet(on: Node3D, r: float, dice: RandomNumberGenerator, col: Color, rough: float, tilt: float, lit := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[Vector3.ZERO]]
	for k in 3:
		var ring := []
		for i in 14:
			var far: float = r * [0.38, 0.72, 1.0][k] * dice.randf_range(0.82, 1.08)
			ring.append(Vector3(cos(i * TAU / 14.0 + k * 0.2) * far, 0, sin(i * TAU / 14.0 + k * 0.2) * far))
		rings.append(ring)
	var put := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		st.set_normal(Vector3(dice.randf_range(-tilt, tilt), 1, dice.randf_range(-tilt, tilt)).normalized())
		st.set_color(Color.WHITE.darkened(dice.randf_range(0.0, 0.22)))
		for p in [a, b, c]: st.add_vertex(p)
	for i in 14:
		var j := (i + 1) % 14
		put.call(Vector3.ZERO, rings[1][i], rings[1][j])
		for k in [1, 2]:
			put.call(rings[k][i], rings[k + 1][i], rings[k + 1][j])
			put.call(rings[k][i], rings[k + 1][j], rings[k][j])
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic_specular = 0.9 if rough < 0.2 else (0.35 if rough < 0.5 else 0.1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if col.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if lit:                              # light on the ground adds to what it falls on, and never dulls it
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)


## A sheet fine enough to carry waves. The red in each corner says how close it is to the edge, where the foam is.
func _water(on: Node3D, r: float, dice: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROUND := 36
	var rings := clampi(int(r / 0.8), 6, 18)
	var edge := range(ROUND).map(func(_i: int) -> float: return dice.randf_range(0.86, 1.06))
	var corner := func(k: int, i: int) -> void:
		var u := float(k) / rings
		var far: float = r * u * lerpf(1.0, edge[i % ROUND], u)
		var a := (i + 0.5 * (k % 2)) * TAU / ROUND
		st.set_color(Color(smoothstep(0.86, 1.0, u), 0, 0))
		st.add_vertex(Vector3(cos(a) * far, 0, sin(a) * far))
	for k in rings:
		for i in ROUND:
			for c in [[k, i], [k + 1, i], [k + 1, i + 1], [k, i], [k + 1, i + 1], [k, i + 1]]: corner.call(c[0], c[1])
	var m := ShaderMaterial.new()
	m.shader = preload("res://powers/looks/flood.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)


## A pool of light on the ground that fades to its edge, under the bright ball it comes from.
## Drawn like the pools under the street lamps, because the ground can only take a few real lights at once.
func _pool(on: Node3D, r: float) -> void:
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.55, 1.0]
	fade.colors = [Color(1, 0.95, 0.8, 0.62), Color(1, 0.9, 0.7, 0.45), Color(1, 0.85, 0.6, 0.0)]
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * r * 2.0
	flat.material = m
	var ball := SphereMesh.new()
	ball.radius = 0.32
	ball.height = 0.64
	ball.radial_segments = 8
	ball.rings = 4
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("#fff6d8")
	ball.material = hot
	for q in [[flat, 0.0], [ball, 5.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.position.y = q[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(mi)


func _dome(on: Node3D, r: float, col: Color) -> void:
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r * 1.3
	ball.radial_segments = 14
	ball.rings = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)


func _drift(motes: MultiMeshInstance3D, r: float, u: float) -> void:
	var mm := motes.multimesh
	for i in mm.instance_count:
		var a := i * 2.399
		var far := r * sqrt((i + 0.5) / mm.instance_count) * 0.95
		var t := fposmod(_clock * 0.05 + i * 0.137, 1.0)
		var at := Vector3(cos(a + t) * far, 5.0 * (1.0 - t), sin(a + t) * far)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_clock + i, i, _clock * 0.7)).scaled(Vector3.ONE * maxf(u * sin(t * PI), 0.001)), at))
