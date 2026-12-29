class_name Car
extends Node3D
## One car that belongs to somebody. The simulation says where it stands, who drives it and whether it is broken.

const COLORS := {red = "#d94f45", white = "#f1f1ec", blue = "#3f78c4", silver = "#a9b2bd", green = "#4fa07a", black = "#343842"}
const PAINTS := ["#d94f45", "#3f78c4", "#f0c04a", "#f1f1ec", "#4d5563", "#4fa07a", "#e88a3f"]

var _way := PackedVector3Array()
var _length := 0.0
var _gone := 1.0
var _state := ""
var _smoke: Array = []
var _beams: MeshInstance3D
var _brakes: MeshInstance3D
var _dents := 0
var moving := false
var kind := "car"
var bends: Array = []        # [x, y, z, dx, dy, dz, deep] where the metal gave way
var held := false            # a fight is showing what happens to it, so the snapshot has to wait
static var watched := false  # a fight is on screen
var _due := {}
var _rest: Array = []
var _look := 0
var _paint := ""
var burnt := false


static func shape(g: Mesher, look: int, open := false, paint := "") -> void:
	var y := -0.12
	var col := Color(COLORS.get(paint, PAINTS[look % 7]))
	var long := 4.2 if look % 5 else 4.9
	g.box(Vector3(0, y + 0.62, 0), Vector3(long, 0.65, 1.8), col, 1.0, 0.0, true)
	g.box(Vector3(-0.2, y + 1.2, 0), Vector3(long * 0.52, 0.56, 1.55), Palettes.GLASS, Mesher.PLAIN)
	g.box(Vector3(-0.2, y + 1.52, 0), Vector3(long * 0.48, 0.1, 1.6), col)
	for x in [-1.0, 1.0]:
		for z in [-0.82, 0.82]:
			g.box(Vector3(x * long * 0.3, y + 0.33, z), Vector3(0.68, 0.62, 0.24), Palettes.DARK)
		g.box(Vector3(x * long / 2, y + 0.68, 0), Vector3(0.06, 0.18, 1.5), Palettes.PAINT if x > 0 else Color("#c43a3a"))
	if open:   # the bonnet is up, and a warning triangle stands behind
		g.box(Vector3(long * 0.36, y + 0.97, 0), Vector3(1.0, 0.06, 1.5), Palettes.DARK)
		g.box(Vector3(long * 0.27, y + 1.45, 0), Vector3(1.1, 0.07, 1.6), col, 1.0, 0.0, true, Basis(Vector3.BACK, 1.15))
		g.tri(Vector3(-long * 0.5 - 1.2, 0.02, -0.4), Vector3(-long * 0.5 - 1.2, 0.02, 0.4), Vector3(-long * 0.5 - 1.2, 0.75, 0), Color("#ff5a2a"), Mesher.GLOW, 0.0, Vector3(-1, 0, 0))
		g.tri(Vector3(-long * 0.5 - 1.19, 0.02, -0.4), Vector3(-long * 0.5 - 1.19, 0.02, 0.4), Vector3(-long * 0.5 - 1.19, 0.75, 0), Color("#ff5a2a"), Mesher.GLOW, 0.0, Vector3(1, 0, 0))


## What makes a car a police car: a blue band along the doors and a light bar on the roof.
static func marked(g: Mesher, look: int) -> void:
	var long := 4.2 if look % 5 else 4.9
	for z in [-0.91, 0.91]: g.box(Vector3(0, 0.5, z), Vector3(long * 0.94, 0.26, 0.04), Color("#2456c8"))
	g.box(Vector3(-0.2, 1.52, 0), Vector3(0.34, 0.12, 1.3), Palettes.DARK)
	g.box(Vector3(-0.2, 1.56, -0.4), Vector3(0.3, 0.16, 0.42), Color("#ff3b30"), Mesher.GLOW)
	g.box(Vector3(-0.2, 1.56, 0.4), Vector3(0.3, 0.16, 0.42), Color("#3f7dff"), Mesher.GLOW)


## The army truck that brings people from the next town: a cab in front and a canvas cover over the back.
static func truck(g: Mesher, open := false) -> void:
	var green := Color("#5b6b45")
	var canvas := Color("#7d8560")
	g.box(Vector3(0, 0.62, 0), Vector3(6.4, 0.3, 1.9), Palettes.DARK, 1.0, 0.0, true)
	g.box(Vector3(2.75, 1.05, 0), Vector3(1.0, 0.75, 1.9), green, 1.0, 0.0, true)               # bonnet
	g.box(Vector3(1.65, 1.45, 0), Vector3(1.3, 1.5, 2.1), green, 1.0, 0.0, true)                # cab
	g.box(Vector3(2.32, 1.75, 0), Vector3(0.06, 0.6, 1.8), Palettes.GLASS)
	for z in [-1.06, 1.06]: g.box(Vector3(1.75, 1.75, z), Vector3(0.8, 0.55, 0.05), Palettes.GLASS)
	g.box(Vector3(-1.15, 1.1, 0), Vector3(4.1, 0.65, 2.2), green.darkened(0.08), 1.0, 0.0, true) # sides of the back
	g.box(Vector3(-1.15, 1.95, 0), Vector3(4.0, 1.1, 2.1), canvas, 1.0, 0.0, true)
	g.box(Vector3(-1.15, 2.56, 0), Vector3(4.0, 0.16, 1.6), canvas.lightened(0.08))
	for i in 4: g.box(Vector3(-2.95 + i * 1.2, 1.98, 0), Vector3(0.08, 1.2, 2.16), canvas.darkened(0.2))
	g.box(Vector3(-3.18, 1.85, 0), Vector3(0.04, 0.9, 1.5), Palettes.DARK)                       # the opening behind
	for x in [2.4, -1.5, -2.5]:
		for z in [-0.95, 0.95]:
			g.box(Vector3(x, 0.42, z), Vector3(0.84, 0.82, 0.3), Palettes.DARK)
			g.box(Vector3(x, 0.42, z * 1.17), Vector3(0.34, 0.34, 0.04), Palettes.STEEL)
	g.box(Vector3(3.28, 0.72, 0), Vector3(0.14, 0.28, 2.0), Palettes.STEEL)
	if open: g.box(Vector3(2.4, 1.85, 0), Vector3(1.0, 0.07, 1.8), green, 1.0, 0.0, true, Basis(Vector3.BACK, 1.15))


## What a fire leaves: bare blackened metal on its rims, empty where the glass was.
static func shell(g: Mesher, look: int) -> void:
	var long := 4.2 if look % 5 else 4.9
	var black := Color("#2c2724")
	var rust := Color("#6a3f28")
	g.box(Vector3(0, 0.45, 0), Vector3(long, 0.58, 1.8), black, 1.0, 0.0, true)
	for i in 5: g.box(Vector3(-long * 0.4 + i * long * 0.2, 0.62 + 0.04 * (i % 3), 0.905 * (1 - 2 * (i % 2))), Vector3(long * 0.13, 0.18, 0.03), rust)
	for x in [-long * 0.24, long * 0.02, long * 0.2]:
		for z in [-0.72, 0.72]: g.box(Vector3(x - 0.2, 1.05, z), Vector3(0.09, 0.62, 0.09), black)
	g.box(Vector3(-0.2, 1.38, 0), Vector3(long * 0.47, 0.08, 1.54), rust.darkened(0.4))
	for x in [-1.0, 1.0]:
		for z in [-0.82, 0.82]: g.box(Vector3(x * long * 0.3, 0.2, z), Vector3(0.42, 0.4, 0.2), Palettes.STEEL.darkened(0.6))


## A picture of the car from the snapshot. `glide` is false when time has jumped.
func update(q: Dictionary, glide: bool) -> void:
	var rest: Array = q.get("rest", [])
	if held or rest != _rest and not rest.is_empty() and watched and glide:
		held = true
		_due = q
		return
	var back := not _rest.is_empty() and rest.is_empty()      # repaired and in a parking space again: nobody drove it there
	_rest = rest
	kind = q.get("kind", "car")
	if burnt != q.get("burnt", false) or _state != q.state or _dents != int(q.get("dents", 0)) or bends != q.get("bends", []):
		_state = q.state
		burnt = q.get("burnt", false)
		_dents = int(q.get("dents", 0))
		bends = q.get("bends", [])
		_dress(int(q.id), q.color)
	var to := Vector3(q.pos[0], 0.12, q.pos[1])
	var was := position
	moving = int(q.get("driver", -1)) >= 0
	_beams.visible = moving
	_brakes.visible = moving and q.get("stopped", false)
	if not rest.is_empty():        # it lies where it was thrown
		moving = false
		_gone = 1.0
		remove_meta("rest")
		place(Vector3(rest[0], rest[1], rest[2]), Quaternion(rest[3], rest[4], rest[5], rest[6]))
		return
	rotation = Vector3(0, rotation.y, 0)
	_way = PackedVector3Array([was])
	for w in q.get("way", []): _way.append(Vector3(w[0], 0.12, w[1]))
	if _way[-1].distance_to(to) > 0.01: _way.append(to)
	_length = 0.0
	for i in range(1, _way.size()): _length += _way[i - 1].distance_to(_way[i])
	_gone = 0.0
	if not glide or back and not moving or _length > 80.0 or _length < 0.01:
		position = to
		_gone = 1.0
	if not moving and (_gone >= 1.0 or not glide): rotation.y = turn_of(int(q.get("heading", 1)))
	set_meta("rest", turn_of(int(q.get("heading", 1))))


## Puts the middle of its body here, turned like this.
func place(at: Vector3, turn: Quaternion) -> void:
	var b := Basis(turn.normalized())
	transform = Transform3D(b, at - b * BentCar.BODY)


## Metal that gave way just now, while it is still flying.
func bend_to(now: Array) -> void:
	bends = now
	_dress(_look, _paint)


## The fight is done with it: from here on it is where the simulation has it.
func let_go() -> void:
	if not held: return
	held = false
	_rest = _due.get("rest", [])
	update(_due, false)


static func turn_of(heading: int) -> float: return (1 - heading) * PI / 2


## The bonnet is up while it is broken or being repaired. Only a broken one smokes.
func _dress(look: int, paint: String) -> void:
	_look = look
	_paint = paint
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_smoke.clear()
	var g := Mesher.new()
	var big := kind == "army truck"
	if burnt:
		shell(g, look)
		BentCar.bend(g, bends)
	elif big: truck(g, _state != "fine")
	else:
		shape(g, look, _state not in ["fine", "burning"] and bends.is_empty(), paint)
		if kind == "police car": marked(g, look)
		_crumple(g, look, paint)
		BentCar.bend(g, bends)
	g.instance(self, "Shape")
	var b := Mesher.new()
	for z in [-0.6, 0.6]: b.box(Vector3(3.37 if big else 2.35, 0.95 if big else 0.56, z), Vector3(0.1, 0.22, 0.34), Color("#fff2c0"), Mesher.GLOW)
	_beams = b.instance(self, "Lights")
	var r := Mesher.new()
	for z in [-0.6, 0.6]: r.box(Vector3(-3.24 if big else -(2.15 if look % 5 else 2.5), 0.62, z), Vector3(0.12, 0.26, 0.42), Color("#ff3a2a"), Mesher.GLOW)
	_brakes = r.instance(self, "Brakes")
	_brakes.visible = false
	if _state != "broken" or burnt: return
	for i in 4:
		var s := Mesher.new()
		s.blob(Vector3.ZERO, Vector3.ONE, Color("#b9bcc4").darkened(i * 0.07), i)
		var mi := s.instance(self, "Smoke%d" % i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.append(mi)


## What knocks have done: the bonnet buckles higher with each one, then a headlight side caves in, then the doors.
func _crumple(g: Mesher, look: int, paint: String) -> void:
	if _dents <= 0: return
	var nose := 2.1 if look % 5 else 2.45
	var col := Color(COLORS.get(paint, PAINTS[look % 7])).darkened(0.18)
	var bend := 0.18 + 0.1 * mini(_dents, 4)
	for s in [-1.0, 1.0]:   # two halves that no longer lie flat
		g.box(Vector3(nose - 0.45 + s * 0.24, 0.83 + sin(bend) * 0.25, 0), Vector3(0.5, 0.06, 1.6), col, 1.0, 0.0, true, Basis(Vector3.BACK, -s * bend))
	if _dents >= 2: g.box(Vector3(nose - 0.02, 0.5, 0.55), Vector3(0.2, 0.62, 0.75), Palettes.DARK, 1.0, 0.0, true, Basis(Vector3.UP, 0.35))
	for i in clampi(_dents - 2, 0, 4):
		var z := 0.9 if i % 2 else -0.9
		g.box(Vector3(0.35 - 0.9 * (i / 2), 0.52, z), Vector3(0.7, 0.4, 0.05), col.darkened(0.35), 1.0, 0.0, true, Basis(Vector3.BACK, 0.15 * (i + 1)))


## Moves it on by a share of one tick.
func advance(share: float, clock: float, dt: float) -> void:
	for i in _smoke.size():
		var k := fposmod(clock * 0.3 + i / 4.0, 1.0)
		_smoke[i].position = Vector3(1.4 + sin(k * 5 + i) * 0.2, 1.1 + k * 2.6, k * 0.5)
		_smoke[i].scale = Vector3.ONE * (0.12 + k * 0.5) * (1.0 - k * k)
	if _gone >= 1.0:
		if not moving and has_meta("rest"): rotation.y = lerp_angle(rotation.y, get_meta("rest"), 1.0 - exp(-8.0 * dt))
		return
	_gone = minf(_gone + share, 1.0)
	var left := _gone * _length
	for i in range(1, _way.size()):
		var step := _way[i - 1].distance_to(_way[i])
		if left <= step or i == _way.size() - 1:
			position = _way[i - 1].lerp(_way[i], clampf(left / maxf(step, 0.001), 0.0, 1.0))
			if step > 0.3:
				var d := _way[i] - _way[i - 1]
				rotation.y = lerp_angle(rotation.y, atan2(-d.z, d.x), 1.0 - exp(-(9.0 + 3.0 * share / maxf(dt, 0.001)) * dt))
			return
		left -= step
