extends RefCounted
## A car that has left its wheels: a stiff box with real weight that flies, bounces, tumbles and slides until it lies still.
## Worked out in small fixed steps from the throw alone, so the same throw always ends the same way.
## It only knows shapes. What a knock does to walls, people and other cars is for the caller to say, through `block` and `touch`.

const KG := 1200.0
const STEP := 1.0 / 120.0
const LONGEST := 1200                 # steps, 10 seconds
const WHEEL := 0.62                   # the middle of the body stands this high when it is on its wheels
const GRAVITY := 9.81
const GRIP := 0.62                    # steel or rubber on the street
const SPRING := 0.22                  # how much of a knock comes back
const DENT := 1.6                     # m/s. Softer knocks leave no mark.
const DEEPEST := 0.55                 # metres
const WRAP := 0.95                    # metres. How far it folds round something thin.
const LOG := 6                        # one step in so many is written down for the picture: 20 a second

## The corners of the body, then of the cabin, then the wheels.
const POINTS: Array[Vector3] = [Vector3(2.1, 0.32, 0.9), Vector3(2.1, 0.32, -0.9), Vector3(-2.1, 0.32, 0.9), Vector3(-2.1, 0.32, -0.9),
	Vector3(2.1, -0.32, 0.9), Vector3(2.1, -0.32, -0.9), Vector3(-2.1, -0.32, 0.9), Vector3(-2.1, -0.32, -0.9),
	Vector3(0.85, 0.95, 0.78), Vector3(0.85, 0.95, -0.78), Vector3(-1.25, 0.95, 0.78), Vector3(-1.25, 0.95, -0.78),
	Vector3(1.26, -WHEEL, 0.85), Vector3(1.26, -WHEEL, -0.85), Vector3(-1.26, -WHEEL, 0.85), Vector3(-1.26, -WHEEL, -0.85)]
const WHEELS := 12                    # from here on the points are wheels, which take a knock without a dent

var at: Vector3
var speed: Vector3
var turn: Quaternion
var spin: Vector3
var bends: Array = []                 # [x, y, z on the body, dx, dy, dz of the push, metres deep, step it happened]
var path: Array = []                  # [x, y, z, qx, qy, qz, qw]
var block := Callable()               # (point, last point, speed) -> {} or {normal, takes}: takes is what it costs to go through, in kg m/s, or -1 if it holds
var posts := Callable()               # (place) -> the trees and lamp posts close by, as [x, z, thick, tall, name]
var met := {}                         # what it hit of those -> how hard, in m/s
var touch := Callable()               # (this) after every step
var steps := 0
var done := false            # somebody has hold of it
var _inertia := Vector3(KG / 12.0 * (1.5 * 1.5 + 1.8 * 1.8), KG / 12.0 * (4.2 * 4.2 + 1.8 * 1.8), KG / 12.0 * (4.2 * 4.2 + 1.5 * 1.5))


## Until it lies still. Says how long that took.
func fly() -> float:
	var still := 0
	_note()
	var stood := at
	var turned := turn
	while steps < LONGEST and still < 24:
		_step()
		steps += 1
		if steps % LOG == 0: _note()
		if done: break
		if steps % 60 == 0:           # leaning on something, it may tremble for ever
			if at.distance_to(stood) < 0.12 and turn.angle_to(turned) < 0.12: break
			stood = at
			turned = turn
		still = still + 1 if speed.length() < 0.25 and spin.length() < 0.35 and _touching() else 0
	if not done: _settle()
	_note()
	return steps * STEP


## Caught: brought down gently from where they met it, onto its wheels, `side` metres further from them.
func set_down(side: Vector3) -> void:
	var from := at
	var from_turn := turn.normalized()
	var ahead: Vector3 = turn * Vector3.RIGHT
	var rest := Vector3(at.x, WHEEL, at.z) + side
	var flat := Quaternion(Vector3.UP, atan2(-ahead.z, ahead.x))
	for k in range(1, 11):
		var u := smoothstep(0.0, 1.0, k / 10.0)
		at = from.lerp(rest, u)
		turn = from_turn.slerp(flat, u)
		steps += LOG
		_note()
	speed = Vector3.ZERO
	spin = Vector3.ZERO


func _note() -> void:
	path.append([snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001), snappedf(turn.x, 0.0001), snappedf(turn.y, 0.0001), snappedf(turn.z, 0.0001), snappedf(turn.w, 0.0001)])


func _touching() -> bool: return POINTS.any(func(p): return (at + turn * p).y < 0.05)


func _step() -> void:
	speed.y -= GRAVITY * STEP
	var was: Array[Vector3] = []
	for p in POINTS: was.append(at + turn * p)
	at += speed * STEP
	if spin.length() > 0.0001: turn = (Quaternion(spin.normalized(), spin.length() * STEP) * turn).normalized()
	spin *= 0.9992 if steps < 240 else 0.99       # nothing rocks for ever
	var low := 0.0
	for round in 3:
		for i in POINTS.size():
			var r := turn * POINTS[i]
			var here := at + r
			if here.y < 0.0:
				_knock(i, r, Vector3.UP, SPRING if speed.y < -1.0 else 0.0, GRIP, round)
				low = minf(low, here.y)
			if round == 0 and block.is_valid():
				var b: Dictionary = block.call(here, was[i], speed + spin.cross(r))
				if b.is_empty(): continue
				if b.takes >= 0.0: _spend(r, -b.normal, b.takes, i)
				else:
					# Flung against it, it comes back a little. Leaning on it, it does not.
					var hard := -(speed + spin.cross(r)).dot(b.normal) > 1.0
					_knock(i, r, b.normal, SPRING if hard else 0.0, 0.4, round)
					at += b.normal * (0.02 if hard else 0.004)
	at.y -= low * 0.6
	if posts.is_valid():
		for p in posts.call(at): _post(p)
	if touch.is_valid(): touch.call(self)


## A fist or a foot to the body work, from the side of `point`, pushing along `way`.
func stove(point: Vector3, way: Vector3, deep: float) -> void:
	var back := turn.inverse()
	var q := (back * (point - at)).clamp(Vector3(-2.1, -0.32, -0.9), Vector3(2.1, 0.95, 0.9))
	var d := back * way.normalized()
	bends.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01), snappedf(d.x, 0.01), snappedf(d.y, 0.01), snappedf(d.z, 0.01), snappedf(deep, 0.01), steps])


## Something thin and upright can meet the body anywhere along its side, not only at the corners.
func _post(p: Array) -> void:
	if Vector2(p[0] - at.x, p[1] - at.z).length() > 2.6: return
	var deepest := 0.0
	var on := Vector3.ZERO
	var n := Vector3.ZERO
	var back := turn.inverse()
	var high := 0.1
	while high < minf(p[3], at.y + 2.4):
		var q := back * (Vector3(p[0], high, p[1]) - at)
		high += 0.25
		var top := 0.32 if q.x > 0.9 or q.x < -1.3 else 0.95
		if q.y < -0.4 or q.y > top or absf(q.x) > 2.1 + p[2] or absf(q.z) > 0.9 + p[2]: continue
		# The shortest way out along the ground, through whichever side of the body faces that way.
		var least := INF
		var by := Vector3.ZERO
		for side in [[Vector3(-1, 0, 0), 2.1 + p[2] + q.x], [Vector3(1, 0, 0), 2.1 + p[2] - q.x], [Vector3(0, 0, -1), 0.9 + p[2] + q.z], [Vector3(0, 0, 1), 0.9 + p[2] - q.z], [Vector3(0, -1, 0), q.y + 0.4], [Vector3(0, 1, 0), top - q.y]]:
			var out: Vector3 = (turn * -(side[0] as Vector3)) * Vector3(1, 0, 1)
			if out.length() < 0.25: continue
			var far: float = side[1] / out.length()
			if far < least:
				least = far
				by = out.normalized()
		if least < INF and least > deepest:
			deepest = least
			on = q
			n = by
	if deepest == 0.0: return
	var r := turn * Vector3(clampf(on.x, -2.1, 2.1), on.y, clampf(on.z, -0.9, 0.9))
	var into := -(speed + spin.cross(r)).dot(n)
	at += n * minf(deepest, 0.12)
	if into <= 0.0: return
	var j := (1.0 + (0.1 if into > 1.0 else 0.0)) * into / _ease_of(r, n)
	_push(r, n * j)
	met[p[4]] = maxf(met.get(p[4], 0.0), into)
	if into < DENT: return
	var d := turn.inverse() * n
	var q := turn.inverse() * r
	bends.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01), snappedf(d.x, 0.01), snappedf(d.y, 0.01), snappedf(d.z, 0.01), snappedf(minf(into * 0.09, WRAP), 0.01), steps])


## One point meets something that does not move.
func _knock(i: int, r: Vector3, n: Vector3, bounce: float, grip: float, round: int) -> void:
	var v := speed + spin.cross(r)
	var into := -v.dot(n)
	if into <= 0.0: return
	var j := (1.0 + bounce) * into / _ease_of(r, n)
	_push(r, n * j)
	if i < WHEELS and round == 0: _dent(i, n, j / KG)
	v = speed + spin.cross(r)
	var along := v - n * v.dot(n)
	if along.length() < 0.001: return
	var t := along.normalized()
	# Wheels roll one way and scrub the other.
	if i >= WHEELS and n.y > 0.9 and absf((turn * Vector3.RIGHT).dot(t)) > 0.8: grip *= 0.12
	_push(r, -t * minf(grip * j, along.length() / _ease_of(r, t)))


## Going through something costs it speed.
func _spend(r: Vector3, way: Vector3, takes: float, i: int) -> void:
	var v := speed + spin.cross(r)
	var j := minf(takes, maxf(v.dot(way), 0.0) / _ease_of(r, way))
	_push(r, -way * j)
	if i < WHEELS: _dent(i, -way, maxf(j / KG * 3.0, 0.0))


func _push(r: Vector3, j: Vector3) -> void:
	speed += j / KG
	spin += _turned(r.cross(j))


func _turned(l: Vector3) -> Vector3:
	var own := turn.inverse() * l
	return turn * (own / _inertia)


func _ease_of(r: Vector3, n: Vector3) -> float: return 1.0 / KG + n.dot(_turned(r.cross(n)).cross(r))


## `hard` is the change of speed in m/s. Knocks on the same corner go deeper into the same bend.
func _dent(i: int, n: Vector3, hard: float) -> void:
	if hard < DENT * 0.35: return
	var p := POINTS[i]
	var d := turn.inverse() * n
	var deep := clampf(hard * 0.11, 0.0, DEEPEST)
	for b in bends:
		if Vector3(b[0], b[1], b[2]).distance_to(p) < 0.5:
			b[6] = snappedf(minf(b[6] + deep * 0.5, DEEPEST), 0.01)
			return
	bends.append([p.x, p.y, p.z, snappedf(d.x, 0.01), snappedf(d.y, 0.01), snappedf(d.z, 0.01), snappedf(deep, 0.01), steps])


## Rocks the last little bit onto the side it is lying on.
func _settle() -> void:
	speed = Vector3.ZERO
	spin = Vector3.ZERO
	var low := INF
	for p in POINTS: low = minf(low, (at + turn * p).y)
	at.y -= low


## Which side it ended on.
func lies() -> String:
	var up := (turn * Vector3.UP).y
	return "wheels" if up > 0.7 else "roof" if up < -0.7 else "side"
