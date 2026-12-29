extends RefCounted
## Decides what a throw, a punch or a blast does to people and buildings.
## No nodes, no physics engine and no drawing: the same seed and the same calls give the same result.
##
## The one rule: every attack becomes a push (kg m/s). Launch speed = push / body weight.
## Each thing the body goes through costs energy. When the energy runs out, the body stops there.
## Units are metres, seconds, kilograms and joules. The ground is y = 0.

const STEP := 1.0 / 240.0
const GRAVITY := 9.8
const BODY_RADIUS := 0.45
const LYING := 0.25            # height of a body's middle when it lies on the ground
const STANDING := 1.0
const MAX_SECONDS := 20.0
const DEADLY := 250.0           # my guess: past this, the hit kills
const DOWN := 90.0             # same scale as person.injury in the city

# Strength runs from 0, an ordinary person, to 100. See push_for. The powers folder decides how strong a power is.

## hp is the energy in joules that one full-size chunk takes to break. weight is kg.
const MATERIALS := {
	"brick": {"hp": 5200.0, "weight": 280.0},
	"glass": {"hp": 250.0, "weight": 20.0},
	"board": {"hp": 1100.0, "weight": 15.0},
	"slab": {"hp": 6500.0, "weight": 300.0},
	"wood": {"hp": 700.0, "weight": 25.0},
}

const INJURY_PER_KJ := 12.0    # for an ordinary person, whose tough is 1
const WALL_SOAK := 0.35        # share of a wall's breaking energy that the body feels
const PUNCH_FELT := 0.12       # share of a punch's energy that hurts at once
const BLAST_ON_WALL := 0.08    # share of a blast's energy that one chunk receives

var rng := RandomNumberGenerator.new()
var time := 0.0
var bodies: Array = []         # Dictionaries, see add_body
var events: Array = []         # {t, kind, body, pos, ...} in the order they happened

# Chunks, as parallel lists indexed by chunk id
var c_pos := PackedVector3Array()
var c_half := PackedVector3Array()
var c_mat := PackedStringArray()
var c_hp := PackedFloat32Array()
var c_wall := PackedInt32Array()       # which wall it belongs to, -1 for floors and furniture
var c_building := PackedInt32Array()
var c_broken := PackedByteArray()
var walls := 0
var building_chunks: Array = []        # building id -> chunk ids
var _grid := {}                        # Vector3i cell of 2 m -> chunk ids
var _touching := {}                    # building id -> {chunk: neighbours}
var _shaken := {}                      # buildings to check for loose parts


func _init(seed_value: int) -> void:
	rng.seed = seed_value


## Strength 2 throws someone 20 feet, 10 slams them into a wall, 100 sends them through 3 buildings.
static func push_for(strength: float) -> float:
	return 120.0 + 170.5 * pow(clampf(strength, 0.0, 100.0), 0.7413)


## A good upward aim: weak throws need an arc to carry, strong ones fly flat.
static func lift_for(strength: float) -> float:
	return 0.7 if strength < 5.0 else (0.2 if strength < 20.0 else 0.02)


# --- setting up ---

func add_body(feet: Vector3, weight := 80.0, tough := 1.0) -> int:
	bodies.append({"id": bodies.size(), "weight": weight, "tough": tough, "pos": feet + Vector3(0, STANDING, 0),
			"vel": Vector3.ZERO, "injury": 0.0, "state": "still", "walls": {}, "buildings": {}, "from": feet,
			"push": 0.0, "path": PackedVector3Array(), "path_t": 0.0, "met": {}})
	return bodies.size() - 1


func add_chunk(building: int, pos: Vector3, size: Vector3, mat: String, wall := -1) -> int:
	var id := c_pos.size()
	var full: float = 0.15 if mat in ["brick", "slab"] else 0.0
	var part := clampf(size.x * size.y * size.z / full, 0.3, 1.5) if full > 0.0 else 1.0
	c_pos.append(pos)
	c_half.append(size * 0.5)
	c_mat.append(mat)
	c_hp.append(MATERIALS[mat].hp * part * rng.randf_range(0.85, 1.15))
	c_wall.append(wall)
	c_building.append(building)
	c_broken.append(0)
	building_chunks[building].append(id)
	var lo := _cell(pos - size * 0.5)
	var hi := _cell(pos + size * 0.5)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var key := Vector3i(x, y, z)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(id)
	return id


# --- the three attacks ---

func throw(body: int, push: float, aim: Vector3) -> void:
	_launch(body, _wobble(aim) * push, 0.0, "throw")


func punch(body: int, push: float, aim: Vector3) -> void:
	var energy: float = push * push / (2.0 * bodies[body].weight)
	_launch(body, _wobble(aim) * push, energy * PUNCH_FELT, "punch")


## Hits everyone and everything in a cone. Weaker further away.
func blast(origin: Vector3, aim: Vector3, push: float, reach := 14.0, half_angle := 0.45, skip := -1) -> void:
	var dir := aim.normalized()
	_log("blast", -1, origin, {"aim": dir, "push": push, "reach": reach})
	for b: Dictionary in bodies:
		var f := _in_cone(b.pos - origin, dir, reach, half_angle)
		if b.id != skip and f > 0.0:
			var away: Vector3 = (b.pos - origin).normalized() + dir
			_launch(b.id, (away.normalized() + Vector3(0, 0.18, 0)).normalized() * push * f, 0.0, "blast")
	var broke: Array = []
	for id in c_pos.size():
		var f := 0.0 if c_broken[id] else _in_cone(c_pos[id] - origin, dir, reach, half_angle)
		if f > 0.0:
			c_hp[id] -= pow(push * f, 2) / 160.0 * BLAST_ON_WALL
			if c_hp[id] <= 0.0:
				_break(id)
				broke.append(id)
	if not broke.is_empty():
		_log("smash", -1, origin, {"chunks": broke, "loose": [], "vel": dir * push / 200.0, "before": 0.0, "after": 0.0})


## Runs until everybody has stopped. The city can call this inside a single tick.
func resolve() -> void:
	var limit := time + MAX_SECONDS
	while time < limit and bodies.any(func(b: Dictionary) -> bool: return b.state != "still"):
		step()
	_drop_loose()


func step() -> void:
	time += STEP
	for b: Dictionary in bodies:
		if b.state != "still":
			_move(b)
	if int(round(time / STEP)) % 24 == 0:
		_drop_loose()


## What the city needs to know about one person afterwards.
func result(body: int) -> Dictionary:
	var b: Dictionary = bodies[body]
	return {"feet": Vector3(b.pos.x, 0, b.pos.z), "distance": Vector2(b.pos.x - b.from.x, b.pos.z - b.from.z).length(),
			"injury": b.injury, "down": b.injury >= DOWN, "dead": b.injury >= DEADLY, "walls": b.walls.size(), "buildings": b.buildings.size()}


## A number that changes if anything about the outcome changes.
func fingerprint() -> int:
	var all: Array = [c_broken, c_hp]
	for b: Dictionary in bodies:
		all.append([b.pos, b.injury, b.path])
	return hash(var_to_bytes(all))


# --- how it works ---

func _launch(body: int, push: Vector3, felt: float, kind: String) -> void:
	var b: Dictionary = bodies[body]
	b.vel += push / b.weight
	b.push = push.length()
	b.state = "air"
	if b.path.is_empty():
		b.path_t = time
		b.path.append(b.pos)
	_hurt(b, felt)
	_log(kind, body, b.pos, {"vel": b.vel, "push": push.length()})


func _move(b: Dictionary) -> void:
	b.vel.y -= GRAVITY * STEP
	b.pos += b.vel * STEP
	_hit_people(b)
	_hit_chunks(b)
	if b.pos.y <= LYING and b.vel.y <= 0.0:
		_hit_ground(b)
	b.path.append(b.pos)


func _hit_ground(b: Dictionary) -> void:
	b.pos.y = LYING
	var down: float = -b.vel.y
	if down > 1.0:
		_hurt(b, 0.5 * b.weight * down * down)
		_log("land", b.id, b.pos, {"speed": down, "vel": b.vel})
	b.vel.y = down * 0.3 if down > 3.0 else 0.0
	b.state = "air" if b.vel.y > 0.0 else "slide"
	# Rougher at speed, because the body digs into the street
	var flat := Vector3(b.vel.x, 0, b.vel.z)
	var speed := flat.length()
	var drag := (9.0 + speed * 0.45) * STEP if b.state == "slide" else speed * 0.12
	if speed <= drag or speed < 0.05:
		if b.state == "slide":
			b.vel = Vector3.ZERO
			b.state = "still"
			_log("rest", b.id, b.pos, {"injury": b.injury})
		return
	_hurt(b, 0.5 * b.weight * (speed * speed - pow(speed - drag, 2)) * 0.15)
	flat *= (speed - drag) / speed
	b.vel = Vector3(flat.x, b.vel.y, flat.z)


func _hit_chunks(b: Dictionary) -> void:
	var hit := PackedInt32Array()
	var cost := 0.0
	for id in _near(b.pos, BODY_RADIUS):
		if (_closest(id, b.pos) - b.pos).dot(b.vel) > 0.0:
			hit.append(id)
			cost += c_hp[id]
	if hit.is_empty():
		return
	# The whole body meets the wall, not just the first brick it touches
	var ahead: Vector3 = b.pos + b.vel.normalized() * 0.3
	for id in _near(ahead, BODY_RADIUS):
		if id not in hit and (_closest(id, b.pos) - b.pos).dot(b.vel) > 0.0:
			hit.append(id)
			cost += c_hp[id]
	var speed: float = b.vel.length()
	var energy: float = 0.5 * b.weight * speed * speed
	if energy <= cost:
		_stopped_by(b, hit, energy)
		return
	b.vel *= sqrt((energy - cost) / energy)
	_hurt(b, cost * WALL_SOAK)
	var new_wall := false
	for id in hit:
		if c_wall[id] != -1 and not b.walls.has(c_wall[id]):
			b.walls[c_wall[id]] = true
			new_wall = true
			b.buildings[c_building[id]] = true
		_break(id)
	# A harder hit tears a wider hole
	var loose: Array = []
	if new_wall:
		var wide := 0.6 + sqrt(energy) * 0.0018
		for id in _near(b.pos, wide + 1.0):
			var gap := _closest(id, b.pos).distance_to(b.pos)
			var chance := 1.0 if c_mat[id] == "glass" else 1.25 - gap / wide
			if c_mat[id] != "slab" and rng.randf() < chance:
				_break(id)
				loose.append(id)
	_log("smash", b.id, b.pos, {"chunks": Array(hit), "loose": loose, "vel": b.vel, "wall": new_wall,
			"before": speed, "after": b.vel.length()})


func _stopped_by(b: Dictionary, hit: PackedInt32Array, energy: float) -> void:
	var push_out := Vector3.ZERO
	for id in hit:
		var c := _closest(id, b.pos)
		push_out += b.pos - c
		c_hp[id] = maxf(c_hp[id] - energy / hit.size(), 1.0)
	# Walls line up with x, y or z, so the biggest part is the way out
	var axis := push_out.abs().max_axis_index()
	var into: float = b.vel[axis]
	var felt: float = 0.5 * b.weight * into * into
	b.vel[axis] = -into * 0.2
	b.pos[axis] += signf(push_out[axis]) * 0.03
	if absf(into) > 1.0:
		_hurt(b, felt)
		_log("stopped", b.id, b.pos, {"chunks": Array(hit), "speed": absf(into), "vel": b.vel})


## A flying body knocks over whoever it hits and gives them part of its speed.
func _hit_people(b: Dictionary) -> void:
	for o: Dictionary in bodies:
		if o.id == b.id or b.met.has(o.id) or b.vel.length() < 2.0:
			continue
		if o.pos.distance_to(b.pos) > BODY_RADIUS * 2.0:
			continue
		b.met[o.id] = true
		o.met[b.id] = true
		var share: Vector3 = (b.vel - o.vel) * (b.weight * o.weight / (b.weight + o.weight)) * 0.6
		b.vel -= share / b.weight
		var felt: float = share.length_squared() / (2.0 * o.weight) * 0.5
		_hurt(b, felt)
		_launch(o.id, share + Vector3(0, o.weight, 0), felt, "knocked")


func _hurt(b: Dictionary, joules: float) -> void:
	b.injury += joules / 1000.0 * INJURY_PER_KJ / b.tough


func _break(id: int) -> void:
	c_broken[id] = 1
	c_hp[id] = 0.0
	_shaken[c_building[id]] = true


## Anything no longer joined to the ground through other chunks falls.
func _drop_loose() -> void:
	for building: int in _shaken:
		var joined := _joins(building)
		var held := {}
		var todo: Array = []
		for id: int in building_chunks[building]:
			if not c_broken[id] and c_pos[id].y - c_half[id].y < 0.05:
				held[id] = true
				todo.append(id)
		while not todo.is_empty():
			for n: int in joined[todo.pop_back()]:
				if not c_broken[n] and not held.has(n):
					held[n] = true
					todo.append(n)
		var fell: Array = building_chunks[building].filter(func(id: int) -> bool:
			return not c_broken[id] and not held.has(id))
		for id: int in fell:
			c_broken[id] = 1
			c_hp[id] = 0.0
		if not fell.is_empty():
			_log("fall", -1, c_pos[fell[0]], {"chunks": fell, "building": building})
	_shaken.clear()


func _joins(building: int) -> Dictionary:
	if not _touching.has(building):
		var out := {}
		for id: int in building_chunks[building]:
			out[id] = []
			for n in _near(c_pos[id], c_half[id].length() + 0.05, true):
				if n == id or c_building[n] != building:
					continue
				# Faces must touch, not just corners
				var gap := (c_pos[id] - c_pos[n]).abs() - c_half[id] - c_half[n]
				if gap[gap.max_axis_index()] < 0.03 and int(gap.x < -0.03) + int(gap.y < -0.03) + int(gap.z < -0.03) >= 2:
					out[id].append(n)
		_touching[building] = out
	return _touching[building]


func _near(pos: Vector3, r: float, with_broken := false) -> PackedInt32Array:
	var out := PackedInt32Array()
	var lo := _cell(pos - Vector3.ONE * r)
	var hi := _cell(pos + Vector3.ONE * r)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				for id: int in _grid.get(Vector3i(x, y, z), PackedInt32Array()):
					if (with_broken or not c_broken[id]) and id not in out and _closest(id, pos).distance_to(pos) <= r:
						out.append(id)
	return out


func _closest(id: int, pos: Vector3) -> Vector3:
	return pos.clamp(c_pos[id] - c_half[id], c_pos[id] + c_half[id])


func _cell(p: Vector3) -> Vector3i:
	return Vector3i((p * 0.5).floor())


func _in_cone(to: Vector3, dir: Vector3, reach: float, half_angle: float) -> float:
	var d := to.length()
	if d > reach or (d > 0.8 and to.dot(dir) < d * cos(half_angle)):
		return 0.0
	return 1.0 - d / reach


## Nobody aims perfectly.
func _wobble(aim: Vector3) -> Vector3:
	return (aim.normalized() + Vector3(0, rng.randf_range(-0.015, 0.015), rng.randf_range(-0.015, 0.015))).normalized()


func _log(kind: String, body: int, pos: Vector3, d: Dictionary) -> void:
	d.merge({"t": time, "kind": kind, "body": body, "pos": pos})
	events.append(d)
