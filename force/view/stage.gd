extends Node3D
## Plays back what ForceSim decided: hides broken chunks, throws rubble and dust, moves the ragdolls.
## Rubble is only drawn. It never changes the result.

const ForceSim = preload("../sim/force_sim.gd")
const Ragdoll = preload("figure.gd")

const COLORS := {
	"slab": Color("c9bfa8"), "board": Color("e6dcc6"), "wood": Color("9a6238"),
}
const BRICKS := [Color("c4553d"), Color("e3b873"), Color("5fa39a")]

var sim: ForceSim
var figures := {}             # body id -> Ragdoll
var clock := 0.0              # simulation time being shown
var playing := false
var smashed_walls := 0
var smashed_buildings := {}
var shake := 0.0
var on_event := Callable()
var _next := 0
var _slot := []               # chunk id -> [MultiMesh, index]
var _static: Array = []       # chunk id -> body that rubble bounces on
var _fx := RandomNumberGenerator.new()
var _mats := {}
var _rubble: Array = []
var _sounds := {}


func setup(s: ForceSim) -> void:
	sim = s
	_fx.seed = 1
	_world()
	_chunks()
	for kind: String in ["boom", "crack", "thud", "whoosh"]:
		_sounds[kind] = _sound(kind)


func add_figure(body: int, look: Dictionary, face := 1.0) -> Ragdoll:
	var f := Ragdoll.new()
	add_child(f)
	f.setup(sim.bodies[body].from, look, face)
	figures[body] = f
	return f


## Shows the next dt seconds.
func advance(dt: float) -> void:
	shake = move_toward(shake, 0.0, get_process_delta_time() * 1.2)
	if not playing:
		return
	clock += dt
	while _next < sim.events.size() and sim.events[_next].t <= clock:
		_show(sim.events[_next])
		_next += 1
	# Rubble right in front of the camera would hide the action
	var cam := get_viewport().get_camera_3d()
	for r: Node3D in _rubble:
		r.visible = cam == null or r.global_position.distance_squared_to(cam.global_position) > 6.0
	for id: int in figures:
		var f: Ragdoll = figures[id]
		if f.ragdoll:
			f.follow(where(id), speed_of(id), dt)
			f.draw(dt)


func where(body: int) -> Vector3:
	var b: Dictionary = sim.bodies[body]
	if b.path.is_empty() or clock <= b.path_t:
		return b.path[0] if not b.path.is_empty() else b.pos
	var at: float = (clock - b.path_t) / ForceSim.STEP
	var i := mini(int(at), b.path.size() - 1)
	return b.path[i].lerp(b.path[mini(i + 1, b.path.size() - 1)], clampf(at - i, 0.0, 1.0))


func speed_of(body: int) -> Vector3:
	var b: Dictionary = sim.bodies[body]
	var i := int((clock - b.path_t) / ForceSim.STEP)
	if i < 0 or i + 2 >= b.path.size():
		return Vector3.ZERO
	return (b.path[i + 2] - b.path[i]) / (2.0 * ForceSim.STEP)


func _show(e: Dictionary) -> void:
	match e.kind:
		"throw", "punch", "blast", "knocked":
			if e.body != -1 and figures.has(e.body):
				var v: Vector3 = e.vel
				figures[e.body].let_go(e.pos, v, Vector3(_fx.randf_range(-2, 2), _fx.randf_range(-2, 2), -signf(v.x + 0.01) * clampf(v.length() * 0.25, 2.0, 7.0)))
			if e.kind != "blast" or e.body == -1:
				play("boom" if e.get("push", 0.0) > 1000.0 else "whoosh", e.pos, 0.0 if e.get("push", 0.0) > 1000.0 else -6.0)
		"smash":
			var v: Vector3 = e.vel
			for id: int in e.chunks:
				_burst(id, v * 0.55, 3)
			for id: int in e.loose:
				_burst(id, v * 0.22, 2)
			if e.has("wall") and e.wall:
				smashed_walls += 1
				smashed_buildings[sim.c_building[e.chunks[0]]] = true
				shake = maxf(shake, 0.5)
				dust(e.pos, v * 0.12, 18, 1.3)
				play("boom", e.pos, 0.0)
				play("crack", e.pos, -4.0)
			elif e.body == -1:
				shake = 0.5
				dust(sim.c_pos[e.chunks[0]], v * 0.1, 10, 0.8)
				play("crack", e.pos, 0.0)
			if figures.has(e.body):
				# A wall never meets a body evenly: one side stops first and the rest swings round it.
				# Drawn a little bigger than life. Where the body goes is still the simulation's.
				var side := 1.0 if _fx.randf() < 0.5 else -1.0
				figures[e.body].knock(Vector3(_fx.randf_range(-6, 6), side * _fx.randf_range(7, 12), side * _fx.randf_range(6, 11)))
				figures[e.body].flail(_fx)
		"fall":
			for id: int in e.chunks:
				_burst(id, Vector3.ZERO, 1)
		"land":
			dust(e.pos - Vector3(0, 0.2, 0), e.vel * 0.15, 4 if e.speed < 7 else 8, 0.45)
			shake = maxf(shake, 0.12)
			play("thud", e.pos, -3.0)
		"stopped":
			for id: int in e.chunks:
				var thin := sim.c_half[id].min_axis_index()
				var inward := Vector3.ZERO
				inward[thin] = signf(sim.c_pos[id][thin] - e.pos[thin])
				_tint(id, _fx.randf_range(0.72, 0.9))
				if e.speed > 6.0:
					_dent(id, inward * 0.07)
					_chips(id, inward * -2.0, 4)
			dust(e.pos, Vector3.ZERO, 6 if e.speed < 6.0 else 14, 0.6)
			play("thud", e.pos, 0.0)
			if e.speed > 6.0:
				shake = maxf(shake, 0.45)
				play("boom", e.pos, -3.0)
				play("crack", e.pos, -6.0)
	if on_event.is_valid():
		on_event.call(e)


# --- buildings ---

func color_of(id: int) -> Color:
	var m: String = sim.c_mat[id]
	if m == "glass":
		return Color(0.42, 0.66, 0.82, 0.55)
	if m == "brick":
		var y := sim.c_pos[id].y
		var top := 0.0
		for other: int in [sim.building_chunks[sim.c_building[id]].back()]:
			top = sim.c_pos[other].y
		if y > top + 1.9:
			return Color("f0e6d2")
		var c: Color = BRICKS[sim.c_building[id] % 3]
		return c.darkened(fmod(id * 0.377, 1.0) * 0.12)
	return COLORS[m].darkened(fmod(id * 0.377, 1.0) * 0.08)


func _chunks() -> void:
	var lists := {"solid": [], "glass": []}
	for id in sim.c_pos.size():
		lists["glass" if sim.c_mat[id] == "glass" else "solid"].append(id)
	_slot.resize(sim.c_pos.size())
	_static.resize(sim.c_pos.size())
	for kind: String in lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = BoxMesh.new()
		mm.instance_count = lists[kind].size()
		for i in lists[kind].size():
			var id: int = lists[kind][i]
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(sim.c_half[id] * 2.0), sim.c_pos[id]))
			mm.set_instance_color(i, color_of(id))
			_slot[id] = [mm, i]
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = _mat("tint", Color.WHITE, kind == "glass")
		add_child(node)
	for id in sim.c_pos.size():
		_static[id] = _block(sim.c_pos[id], sim.c_half[id] * 2.0)


func _block(pos: Vector3, size: Vector3) -> RID:
	var shape := PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(shape, size * 0.5)
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, shape)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), pos))
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	_rids.append(shape)
	_rids.append(body)
	return body

var _rids: Array = []


func _exit_tree() -> void:
	for r: RID in _rids:
		PhysicsServer3D.free_rid(r)
	_rids.clear()


func _tint(id: int, how: float) -> void:
	_slot[id][0].set_instance_color(_slot[id][1], color_of(id).darkened(1.0 - how))


## Pushes a cracked chunk in and leaves it crooked. Only drawn: the simulation keeps it in place.
func _dent(id: int, push_in: Vector3) -> void:
	var turn := Basis.from_euler(Vector3(_fx.randf_range(-0.07, 0.07), _fx.randf_range(-0.07, 0.07), _fx.randf_range(-0.05, 0.05)))
	_slot[id][0].set_instance_transform(_slot[id][1], Transform3D(turn * Basis.from_scale(sim.c_half[id] * 1.94), sim.c_pos[id] + push_in * _fx.randf_range(0.5, 1.4)))


func _chips(id: int, vel: Vector3, count: int) -> void:
	for i in count:
		var s := Vector3.ONE * _fx.randf_range(0.05, 0.14)
		var at := sim.c_pos[id] + vel.normalized() * 0.3 + Vector3(0, _fx.randf_range(-0.25, 0.25), _fx.randf_range(-0.4, 0.4))
		_piece(id, at, s, vel * _fx.randf_range(0.3, 1.4) + Vector3(0, _fx.randf_range(0, 2), _fx.randf_range(-1.5, 1.5)), false)


func _burst(id: int, vel: Vector3, pieces: int) -> void:
	_slot[id][0].set_instance_transform(_slot[id][1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
	PhysicsServer3D.body_set_space(_static[id], RID())
	var size: Vector3 = sim.c_half[id] * 2.0
	var glass: bool = sim.c_mat[id] == "glass"
	if glass:
		pieces = 6
	for i in pieces:
		var s := Vector3(size.x * _fx.randf_range(0.5, 0.9), size.y * _fx.randf_range(0.5, 0.9), size.z * _fx.randf_range(0.5, 0.9))
		if pieces > 1:
			s[size.max_axis_index()] /= pieces * 0.6
		var at := sim.c_pos[id] + Vector3(_fx.randf_range(-0.3, 0.3) * size.x, _fx.randf_range(-0.3, 0.3) * size.y, _fx.randf_range(-0.3, 0.3) * size.z)
		var fan := Vector3(_fx.randf_range(-1, 1), _fx.randf_range(-0.5, 1.2), _fx.randf_range(-1, 1))
		_piece(id, at, s, vel * _fx.randf_range(0.25, 1.0) + fan * (0.5 + vel.length() * 0.14), glass)


## One loose bit of a chunk that falls and bounces.
func _piece(id: int, at: Vector3, s: Vector3, vel: Vector3, glass: bool) -> void:
	var r := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = s
	shape.shape = box_shape
	r.add_child(shape)
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.material_override = _mat("%s%d" % [sim.c_mat[id], sim.c_building[id]], color_of(id).darkened(0.08), glass)
	r.add_child(m)
	r.position = at
	r.collision_layer = 2
	r.collision_mask = 1
	add_child(r)
	r.linear_velocity = vel
	r.angular_velocity = Vector3(_fx.randf_range(-9, 9), _fx.randf_range(-9, 9), _fx.randf_range(-9, 9))
	_rubble.append(r)
	while _rubble.size() > 900:
		_rubble.pop_front().queue_free()


func dust(at: Vector3, vel: Vector3, count: int, size: float) -> void:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.radius = 0.5
	mesh.height = 1.0
	p.mesh = mesh
	p.material_override = _mat("dust", Color(0.86, 0.81, 0.73, 0.5), true)
	p.amount = count
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.direction = vel.normalized() if vel.length() > 0.1 else Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.5 + vel.length() * 0.3
	p.initial_velocity_max = 2.0 + vel.length()
	p.damping_min = 3.0
	p.damping_max = 6.0
	p.gravity = Vector3(0, 0.5, 0)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size * 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.25, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.position = at
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


# --- street, light, sky ---

func _world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("a9d3e2")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b9cfe4")
	e.ambient_light_energy = 0.75
	e.fog_enabled = true
	e.fog_light_color = Color("a9d3e2")
	e.fog_density = 0.004
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -52, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	var floor_body := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(plane)
	add_child(floor_body)
	box(Vector3(40, -0.55, 0), Vector3(400, 1, 300), Color("8fa3ad"))
	box(Vector3(30, -0.05, 0), Vector3(150, 0.1, 40), Color("d8cdb8"))   # paving
	box(Vector3(-2, -0.04, 0), Vector3(14, 0.1, 80), Color("4f5159"))    # cross street in front
	box(Vector3(80, -0.04, 0), Vector3(50, 0.1, 80), Color("4f5159"))    # open lot behind
	for i in range(-9, 10):
		box(Vector3(-2, -0.03, i * 4.0), Vector3(0.2, 0.1, 1.6), Color("f3ecd9"))
	for i in range(-6, 7):
		box(Vector3(80, -0.03, i * 3.0), Vector3(46, 0.1, 0.14), Color("f3ecd9"))
	# Scenery that nothing in this test can break
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in 26:
		var tall := r.randf_range(12, 34)
		var a := i / 26.0 * TAU
		var at := Vector3(40 + cos(a) * r.randf_range(105, 125), 0, sin(a) * r.randf_range(62, 85))
		box(at + Vector3(0, tall / 2, 0), Vector3(r.randf_range(14, 22), tall, r.randf_range(14, 22)), Color("8fb4c6").lightened(r.randf() * 0.15))
	for i in 9:
		for side in [-1, 1]:
			if i == 8 or r.randf() < 0.8:
				_tree(Vector3(6.0 + i * 8.0 + r.randf() * 2, 0, side * (13.0 + r.randf() * 4)), r)
	for c in [[Vector3(-6.5, 0, -11), "e08a2c"], [Vector3(2.5, 0, 12), "3f74c4"], [Vector3(-6.5, 0, 15), "d8433b"],
			[Vector3(66, 0, 10.5), "f0c13c"], [Vector3(76, 0, -10.5), "4d9a62"], [Vector3(88, 0, 10.5), "e9e6df"]]:
		_car(c[0], Color(c[1]), c[0].x < 50)


func box(at: Vector3, size: Vector3, color: Color, parent: Node = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = _mat("box" + color.to_html(), color)
	m.position = at
	parent.add_child(m)
	return m


func _tree(at: Vector3, r: RandomNumberGenerator) -> void:
	box(at + Vector3(0, 0.8, 0), Vector3(0.28, 1.6, 0.28), Color("7a5238"))
	var m := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 3
	mesh.radius = r.randf_range(1.1, 1.6)
	mesh.height = mesh.radius * 2.2
	m.mesh = mesh
	m.material_override = _mat("tree%d" % (r.randi() % 3), Color("4f9e6b").lightened(r.randf() * 0.2))
	m.position = at + Vector3(0, 2.6, 0)
	add_child(m)


func _car(at: Vector3, color: Color, along_z: bool) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = PI / 2 if along_z else 0.0
	add_child(n)
	box(Vector3(0, 0.6, 0), Vector3(4.0, 0.6, 1.75), color, n)
	box(Vector3(-0.15, 1.1, 0), Vector3(2.1, 0.55, 1.5), Color("2f3d4d"), n)
	box(Vector3(-0.15, 1.4, 0), Vector3(1.9, 0.08, 1.5), color, n)
	for x in [-1.25, 1.25]:
		for z in [-0.8, 0.8]:
			box(Vector3(x, 0.32, z), Vector3(0.64, 0.64, 0.25), Color("23262d"), n)


func _mat(key: String, color: Color, clear := false) -> StandardMaterial3D:
	key += "c" if clear else ""
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.95
		m.vertex_color_use_as_albedo = key.begins_with("tint")
		m.vertex_color_is_srgb = true
		if clear:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]


# --- sound, made from noise ---

func play(kind: String, _at: Vector3, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _sounds[kind]
	p.volume_db = db - 4.0
	p.pitch_scale = _fx.randf_range(0.85, 1.15)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _sound(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var spec: Dictionary = {"boom": [1.3, 0.03, 4.0, 48.0], "crack": [0.6, 0.5, 9.0, 0.0],
			"thud": [0.35, 0.06, 14.0, 70.0], "whoosh": [0.5, 0.12, 6.0, 0.0]}
	var s: Array = spec[kind]
	var n := int(rate * s[0])
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in n:
		var t := float(i) / rate
		low = lerpf(low, r.randf_range(-1, 1), s[1])
		var v: float = low / sqrt(s[1]) * 0.9 * exp(-t * s[2])
		if kind == "crack" and r.randf() < 0.004:
			low += r.randf_range(-2, 2)
		if kind == "whoosh":
			v *= minf(t * 8.0, 1.0)
		if s[3] > 0.0:
			v += sin(TAU * (s[3] * t - s[3] * 0.25 * t * t)) * exp(-t * s[2]) * 0.7
		data.encode_s16(i * 2, int(clampf(v * minf(t * 400.0, 1.0), -1, 1) * 28000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
