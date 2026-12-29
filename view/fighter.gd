class_name Fighter
extends Node3D
## A jointed stand-in for one Figure while a fight is on screen: elbows, knees, planted feet and a ragdoll.
## It has 15 points. Poses place them by hand; as a ragdoll they swing around a middle that FightScene moves,
## so how somebody falls is drawn, but where they end up is not decided here.

enum { PELVIS, CHEST, HEAD, SH_L, SH_R, EL_L, EL_R, HA_L, HA_R, HIP_L, HIP_R, KN_L, KN_R, FT_L, FT_R }

const STICKS := [[PELVIS, CHEST], [CHEST, HEAD], [CHEST, SH_L], [CHEST, SH_R], [SH_L, SH_R], [PELVIS, SH_L], [PELVIS, SH_R],
	[HEAD, SH_L], [HEAD, SH_R], [SH_L, EL_L], [SH_R, EL_R], [EL_L, HA_L], [EL_R, HA_R], [PELVIS, HIP_L], [PELVIS, HIP_R],
	[HIP_L, HIP_R], [CHEST, HIP_L], [CHEST, HIP_R], [HIP_L, KN_L], [HIP_R, KN_R], [KN_L, FT_L], [KN_R, FT_R], [SH_L, HIP_L], [SH_R, HIP_R]]
## Points that may not come closer than this, so nobody folds flat.
const APART := [[HEAD, PELVIS, 0.72], [SH_L, HA_L, 0.3], [SH_R, HA_R, 0.3], [HIP_L, FT_L, 0.42], [HIP_R, FT_R, 0.42],
	[FT_L, FT_R, 0.24], [KN_L, KN_R, 0.22], [CHEST, KN_L, 0.5], [CHEST, KN_R, 0.5], [HEAD, HA_L, 0.28], [HEAD, HA_R, 0.28]]
const ARM := 0.31
const LEG := 0.38
const SUB := 1.0 / 120.0

## What a pose is made of. Hands are measured from the chest and feet from where they stand.
## x is to the side of the leading (left) hand, y up, z forward.
const STAND := {"lean": 0.04, "side": 0.0, "drop": 0.02, "twist": 0.0, "nod": 0.0, "roll": 0.0, "stance": 0.12, "wide": 0.17,
	"l": Vector3(0.36, -0.48, 0.06), "r": Vector3(-0.36, -0.48, 0.06), "kick": Vector3.ZERO, "kicking": 0.0}

var id := -1
var root := Vector3.ZERO     # the ground under them
var heading := 0.0
var pts := PackedVector3Array()
var colours := {}           # skin, coat and the rest, from Figure.colours
var tall := 1.0
var wide := 1.0
var ragdoll := false
var tired := 0.0             # 0 fresh, 1 can hardly stand
var limp := false
var tool := ""
var now := STAND.duplicate()
var goal := STAND.duplicate()
var _speed := {}            # how fast each part of the pose is changing, so that nothing starts or stops with a jerk
var rate := 10.0
var stiff := false           # keeps still, for the frozen moment of a hit
var _feet := [Vector3.ZERO, Vector3.ZERO]
var _step := [1.0, 1.0]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _to := [Vector3.ZERO, Vector3.ZERO]
var _rise := 1.0
var _rise_from := PackedVector3Array()
var _len := PackedFloat32Array()
var _vel := PackedVector3Array()
var _mid := Vector3.ZERO
var _mid_vel := Vector3.ZERO
var clip := ""              # a recorded move from moves.json, laid over the pose
var _clip_at := 0.0         # seconds into it
var _clip_rate := 1.0
var _clip_whole := false
var _clip_on := 0.0         # how much of the upper body follows it, and what that is going to
var _clip_goal := 0.0
var _gait := 0.0            # the same for running legs
var _stride := 0.0          # how far through a stride they are, 0 to 1
var airborne := false       # off the ground under their own power: nothing to run on
var _pace_now := 0.0        # metres a second, forward
var _was := Vector3.INF
var arms_free := true       # false while a blow is using the arms, so a run does not swing them
static var _moves: Dictionary = {}
var _parts: Array = []       # [node, a, b, kind]
var _tool_node: MeshInstance3D


func setup(person: int, q: Dictionary, at: Vector3, facing: float) -> void:
	id = person
	root = at
	heading = facing
	var c := Figure.colours(id, q)
	colours = c
	tall = c.tall
	wide = c.wide
	for i in 2: _feet[i] = _stand_at(i)
	pts = _posed()
	for s in STICKS: _len.append(pts[s[0]].distance_to(pts[s[1]]))
	_vel.resize(15)
	_dress(q, c)
	draw()


func _dress(q: Dictionary, c: Dictionary) -> void:
	_parts = shapes(q, c)
	for p in _parts:
		var g: Mesher = p[0]
		p[0] = g.instance(self, "Part")


## The pieces a body is made of: [Mesher, from point, to point, kind]. Figure builds everybody in the street from these too.
static func shapes(q: Dictionary, c: Dictionary) -> Array:
	var out := []
	var wide: float = c.wide
	var part := func(a: int, b: int, kind: String) -> Mesher:
		var g := Mesher.new()
		out.append([g, a, b, kind])
		return g
	var skin: Color = c.skin
	var coat: Color = c.coat
	var body: Mesher = part.call(PELVIS, CHEST, "torso")
	body.box(Vector3(0, 0.04, 0), Vector3(0.54 * wide, 0.42, 0.32 * wide), coat, 1.0, 0.0, true)
	body.box(Vector3(0, -0.24, 0), Vector3(0.46 * wide, 0.2, 0.29 * wide), coat.darkened(0.1), 1.0, 0.0, true)
	if c.cop: body.box(Vector3(-0.13, 0.1, 0.17 * wide), Vector3(0.1, 0.12, 0.04), Palettes.GOLD)
	if c.guard:   # straps, a pouch each side and a pack
		for s in [-1.0, 1.0]:
			body.box(Vector3(s * 0.15 * wide, 0.05, 0), Vector3(0.07, 0.43, 0.35 * wide), Color("#3c4630"))
			body.box(Vector3(s * 0.17 * wide, -0.2, 0.17 * wide), Vector3(0.14, 0.14, 0.08), Color("#3c4630"))
		body.box(Vector3(0, 0.05, -0.24 * wide), Vector3(0.36, 0.38, 0.18), Color("#4a5538"), 1.0, 0.0, true)
	if c.medic: body.box(Vector3(0, -0.1, 0), Vector3(0.6 * wide, 0.62, 0.38 * wide), Color("#f4f6f8"), 1.0, 0.0, true)
	if c.hero:
		body.box(Vector3(0, 0.06, 0.17 * wide), Vector3(0.24, 0.24, 0.05), Palettes.GOLD, Mesher.GLOW)
		for i in 3: part.call(CHEST, PELVIS, "cape%d" % i).box(Vector3(0, -0.2, 0), Vector3(0.62 + i * 0.16, 0.44, 0.04), coat.lightened(0.12).darkened(0.08 * i), 1.0, 0.0, true)
	var head: Mesher = part.call(CHEST, HEAD, "head")
	if q.hidden:
		head.box(Vector3(0, 0.02, 0), Vector3(0.44, 0.48, 0.44), coat.darkened(0.25) if c.hero else Color("#18181d"), 1.0, 0.0, true)
		head.box(Vector3(0, 0.05, 0.21), Vector3(0.32, 0.1, 0.05), Color("#f4f0e6"))
	else:
		head.box(Vector3.ZERO, Vector3(0.36, 0.38, 0.36), skin, 1.0, 0.0, true)
		for s in [-1.0, 1.0]: head.box(Vector3(s * 0.09, 0.04, 0.175), Vector3(0.05, 0.07, 0.03), Palettes.DARK)
		if c.cop:
			head.box(Vector3(0, 0.24, 0), Vector3(0.44, 0.14, 0.44), Palettes.POLICE.darkened(0.3))
			head.box(Vector3(0, 0.19, 0.26), Vector3(0.4, 0.05, 0.2), Palettes.DARK)
		elif c.guard:
			head.box(Vector3(0, 0.2, 0), Vector3(0.46, 0.2, 0.48), Color("#55623f"), 1.0, 0.0, true)
			head.box(Vector3(0, 0.33, 0), Vector3(0.34, 0.08, 0.36), Color("#55623f").lightened(0.08))
		else:
			head.box(Vector3(0, 0.21, -0.02), Vector3(0.41, 0.15, 0.42), c.hair)
			if c.long_hair: head.box(Vector3(0, -0.02, -0.2), Vector3(0.41, 0.46, 0.1), c.hair, 1.0, 0.0, true)
	for i in 2:
		part.call(SH_L + i, EL_L + i, "").box(Vector3.ZERO, Vector3(0.17, ARM + 0.08, 0.19), coat.darkened(0.12), 1.0, 0.0, true)
		part.call(EL_L + i, HA_L + i, "").box(Vector3.ZERO, Vector3(0.15, ARM + 0.02, 0.16), coat.darkened(0.16), 1.0, 0.0, true)
		part.call(EL_L + i, HA_L + i, "hand").box(Vector3.ZERO, Vector3(0.17, 0.17, 0.18), skin, 1.0, 0.0, true)
		part.call(HIP_L + i, KN_L + i, "").box(Vector3.ZERO, Vector3(0.22, LEG + 0.08, 0.25), c.legs, 1.0, 0.0, true)
		part.call(KN_L + i, FT_L + i, "").box(Vector3.ZERO, Vector3(0.18, LEG + 0.02, 0.21), c.legs.darkened(0.1), 1.0, 0.0, true)
		part.call(KN_L + i, FT_L + i, "foot").box(Vector3(0, 0.0, 0.07), Vector3(0.22, 0.13, 0.36), Palettes.DARK, 1.0, 0.0, true)
	return out


## Puts a weapon in their right hand, or takes it away with "".
func hold(what: String) -> void:
	if what == tool: return
	tool = what
	if _tool_node: _tool_node.queue_free()
	_tool_node = null
	if what == "": return
	_tool_node = Fighter.weapon(what).instance(self, "Tool")
	_draw_tool()


static func weapon(what: String) -> Mesher:
	var g := Mesher.new()
	match what:
		"pistol":
			g.box(Vector3(0, 0.05, 0.12), Vector3(0.07, 0.09, 0.3), Palettes.DARK, 1.0, 0.0, true)
			g.box(Vector3(0, -0.04, 0.02), Vector3(0.06, 0.16, 0.08), Palettes.DARK, 1.0, 0.0, true)
		"kitchen knife":
			g.box(Vector3(0, 0, 0.0), Vector3(0.05, 0.06, 0.16), Color("#4a3328"), 1.0, 0.0, true)
			g.box(Vector3(0, 0.01, 0.24), Vector3(0.02, 0.08, 0.34), Color("#dfe6ea"), 1.0, 0.0, true)
		"shotgun":
			g.box(Vector3(0, 0.05, 0.32), Vector3(0.07, 0.07, 0.7), Palettes.DARK, 1.0, 0.0, true)
			g.box(Vector3(0, 0.0, -0.14), Vector3(0.07, 0.13, 0.3), Color("#6b4a32"), 1.0, 0.0, true)
		"fake gun":
			g.box(Vector3(0, 0.05, 0.12), Vector3(0.07, 0.09, 0.3), Palettes.DARK, 1.0, 0.0, true)
			g.box(Vector3(0, -0.04, 0.02), Vector3(0.06, 0.16, 0.08), Palettes.DARK, 1.0, 0.0, true)
			g.box(Vector3(0, 0.05, 0.28), Vector3(0.08, 0.1, 0.04), Color("#e8742c"), 1.0, 0.0, true)
		"bat":
			g.box(Vector3(0, 0, 0.12), Vector3(0.05, 0.05, 0.36), Color("#5a4030"), 1.0, 0.0, true)
			g.box(Vector3(0, 0, 0.52), Vector3(0.1, 0.1, 0.46), Color("#c49a66"), 1.0, 0.0, true)
		"crowbar":
			g.box(Vector3(0, 0, 0.22), Vector3(0.06, 0.06, 0.72), Color("#a8433a"), 1.0, 0.0, true)
			g.box(Vector3(0, -0.05, 0.57), Vector3(0.06, 0.14, 0.06), Color("#a8433a"), 1.0, 0.0, true)
		"shock baton":
			g.box(Vector3(0, 0, 0.02), Vector3(0.07, 0.07, 0.18), Palettes.DARK, 1.0, 0.0, true)
			g.box(Vector3(0, 0, 0.32), Vector3(0.05, 0.05, 0.46), Color("#2e3440"), 1.0, 0.0, true)
			g.box(Vector3(0, 0, 0.58), Vector3(0.07, 0.07, 0.08), Color("#6fd8ff"), 1.0, 0.0, true)
		_: return Loose.shape(what)
	return g


# --- standing and moving ---

func ahead() -> Vector3: return Vector3(sin(heading), 0, cos(heading))

func to_world(v: Vector3) -> Vector3: return Basis(Vector3.UP, heading) * v

## Changes only the parts of the pose that are named. The rest stays as it is.
func pose(want: Dictionary, how_fast := 10.0) -> void:
	goal.merge(want, true)
	rate = how_fast

func rest(want: Dictionary, how_fast := 8.0) -> void:
	goal = STAND.duplicate()
	pose(want, how_fast)


func advance(dt: float) -> void:
	if dt > 0.0 and not ragdoll:
		# A spring that never overshoots.
		var stiff := rate * 1.25
		var fade := exp(-stiff * dt)
		for key in now:
			var off = now[key] - goal[key]
			var v = _speed.get(key, off * 0.0)
			var step = (v + off * stiff) * dt
			_speed[key] = (v - step * stiff) * fade
			now[key] = goal[key] + (off + step) * fade
		_walk(dt)
		_rise = minf(1.0, _rise + dt / 0.75)
		pts = _posed()
		_record(dt)
		if _rise < 1.0:   # getting up: out of the heap, over one knee, to their feet
			var u := smoothstep(0.0, 1.0, _rise)
			for i in 15: pts[i] = _rise_from[i].lerp(pts[i], u)
			for it in 4:
				for i in STICKS.size(): _fix(STICKS[i][0], STICKS[i][1], _len[i], false)
	draw(dt)


# --- recorded moves ---

## Lays a recorded move over the pose, from a moment in it. It fades out by itself at the end.
## With `whole` the legs follow it too, for a landing or a kick.
func play(what: String, from := 0.0, speed := 1.0, whole := false) -> void:
	_clip_whole = whole
	clip = what
	_clip_at = from
	_clip_rate = speed
	_clip_goal = 1.0

func let_pose() -> void: _clip_goal = 0.0      # the pose takes over again


static func moves() -> Dictionary:
	if _moves.is_empty(): _moves = JSON.parse_string(FileAccess.get_file_as_string("res://view/moves.json"))
	return _moves


## Legs run by themselves, as fast as the ground goes by. A clip moves the rest.
func _record(dt: float) -> void:
	var v := (root - _was) / dt if _was != Vector3.INF else Vector3.ZERO
	_was = root
	_pace_now = lerpf(_pace_now, clampf(v.dot(ahead()), 0.0, 12.0), 1.0 - exp(-14.0 * dt))
	_gait = 0.0 if airborne else move_toward(_gait, smoothstep(1.9, 3.0, _pace_now), 6.0 * dt)
	if airborne:          # legs together and trailing behind, the faster the further
		var drag := clampf(_pace_now / 8.0, 0.0, 1.0)
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			var knee := pts[PELVIS] + to_world(Vector3(0.1 * side, -0.4 + 0.26 * drag, -0.06 - 0.3 * drag - 0.05 * i))
			var foot := knee + to_world(Vector3(0.0, -0.4 + 0.22 * drag + 0.08 * i, -0.08 - 0.3 * drag))
			if clip == "" or not _clip_whole or _clip_on <= 0.0:
				pts[KN_L + i] = knee
				pts[FT_L + i] = foot
	if _gait > 0.0:
		var name := "Sprint_Loop" if _pace_now > 5.4 else "Jog_Fwd_Loop"
		var m: Dictionary = moves()[name]
		_stride = fposmod(_stride + dt * maxf(_pace_now, 2.0) / (m.speed * m.seconds * tall), 1.0)
		_lay_over(_frame(m, _stride), _gait, _gait if arms_free and _clip_goal == 0.0 else 0.0)
		if _gait > 0.5: place_feet()
	_clip_on = move_toward(_clip_on, _clip_goal, (9.0 if _clip_goal > 0.0 else 12.0) * dt)
	if clip == "" or _clip_on <= 0.0: return
	var c: Dictionary = moves()[clip]
	_clip_at += dt * _clip_rate
	if not c.loop and _clip_at > c.seconds - 0.1: _clip_goal = 0.0
	_lay_over(_frame(c, fposmod(_clip_at / c.seconds, 1.0) if c.loop else minf(_clip_at / c.seconds, 1.0)), _clip_on if _clip_whole else 0.0, _clip_on)


func _lay_over(other: PackedVector3Array, legs: float, arms: float) -> void:
	legs = smoothstep(0.0, 1.0, legs)
	arms = smoothstep(0.0, 1.0, arms)
	# When only the arms follow it, they do so from this body's own hips.
	var off := (pts[PELVIS] - other[PELVIS]) * (1.0 - legs)
	for i in 15:
		var low: bool = i == PELVIS or i >= HIP_L
		pts[i] = pts[i].lerp(other[i] if low else other[i] + off, legs if low else arms)
	if legs in [0.0, 1.0] and arms in [0.0, 1.0] and (legs == arms or arms == 1.0): return
	for it in 4:
		for i in STICKS.size(): _fix(STICKS[i][0], STICKS[i][1], _len[i], false)


func _frame(m: Dictionary, u: float) -> PackedVector3Array:
	var p := frame(m, u, tall, wide)
	for i in 15: p[i] = root + to_world(p[i])
	return p


## One moment of a recorded move, on a body with these arms and legs, standing at zero and facing +z.
static func frame(m: Dictionary, u: float, tall: float, wide: float) -> PackedVector3Array:
	var last: int = m.frames.size() - 1
	var at := u * last
	var a: Array = m.frames[int(at)]
	var b: Array = m.frames[mini(int(at) + 1, last)]
	var k := at - int(at)
	var way := func(i: int) -> Vector3:
		return Vector3(lerpf(a[i * 3], b[i * 3], k), lerpf(a[i * 3 + 1], b[i * 3 + 1], k), lerpf(a[i * 3 + 2], b[i * 3 + 2], k))
	var p := PackedVector3Array()
	p.resize(15)
	var hips: Vector3 = way.call(0)
	p[PELVIS] = Vector3(hips.x, hips.y * 0.84, hips.z)
	p[CHEST] = p[PELVIS] + way.call(1).normalized() * 0.47
	p[HEAD] = p[CHEST] + (way.call(2).normalized() + way.call(1).normalized()).normalized() * 0.4      # as recorded the head hangs
	for i in 2:
		p[SH_L + i] = p[CHEST] + way.call(3 + i).normalized() * 0.3 * wide + Vector3.UP * 0.1
		p[EL_L + i] = p[SH_L + i] + way.call(5 + i * 2).normalized() * ARM
		p[HA_L + i] = p[EL_L + i] + way.call(6 + i * 2).normalized() * ARM
		p[HIP_L + i] = p[PELVIS] + way.call(9 + i).normalized() * 0.136
		p[KN_L + i] = p[HIP_L + i] + way.call(11 + i * 2).normalized() * LEG
		p[FT_L + i] = p[KN_L + i] + way.call(12 + i * 2).normalized() * LEG
	var sunk := maxf(0.08 - minf(p[FT_L].y, p[FT_R].y), 0.0)      # no foot goes into the ground
	for i in 15: p[i].y = (p[i].y + sunk) * tall
	return p


func _stand_at(i: int) -> Vector3:
	var s := 1.0 if i == 0 else -1.0
	return root + to_world(Vector3(s * now.wide, 0, s * now.stance))


## Feet stay where they are planted until the body has moved away, then take a step.
func _walk(dt: float) -> void:
	for i in 2:
		if _step[i] < 1.0:
			_step[i] = minf(1.0, _step[i] + dt / (0.2 if limp and i == 1 else 0.13))
			_to[i] = _to[i].lerp(_stand_at(i), 0.3)
			_feet[i] = _from[i].lerp(_to[i], _step[i]) + Vector3.UP * sin(_step[i] * PI) * (0.05 if limp and i == 1 else 0.13)
	for i in 2:
		var gap: float = _feet[i].distance_to(_stand_at(i))
		if _step[i] >= 1.0 and gap > 0.2 and (_step[1 - i] >= 0.6 or gap > 0.55):
			_step[i] = 0.0
			_from[i] = _feet[i]
			_to[i] = _stand_at(i) + (_stand_at(i) - _feet[i]) * 0.35
			break


## Moves the whole body at once, for a small correction that has to show in this very frame.
func shift(by: Vector3) -> void:
	root += by * Vector3(1, 0, 1)
	_mid += by
	for i in 15: pts[i] += by
	draw()


func place_feet() -> void:
	for i in 2:
		_feet[i] = _stand_at(i)
		_step[i] = 1.0


func _posed() -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(15)
	p[PELVIS] = Vector3(now.side * 0.35, 0.86 - now.drop, -now.lean * 0.25)
	p[CHEST] = p[PELVIS] + Vector3(now.side, 0.47, now.lean).normalized() * 0.47
	p[HEAD] = p[CHEST] + Vector3(now.side * 0.7 + now.roll, 0.4, now.lean * 0.8 + now.nod).normalized() * 0.4
	var turn := Basis(Vector3.UP, now.twist)
	var out := 0.3 * wide
	p[SH_L] = p[CHEST] + turn * Vector3(out, 0.1, 0)
	p[SH_R] = p[CHEST] + turn * Vector3(-out, 0.1, 0)
	p[HA_L] = _reach(p[SH_L], p[CHEST] + now.l, ARM * 1.98)
	p[HA_R] = _reach(p[SH_R], p[CHEST] + now.r, ARM * 1.98)
	p[EL_L] = _bend(p[SH_L], p[HA_L], ARM, Vector3(0.7, -0.8, -0.35))
	p[EL_R] = _bend(p[SH_R], p[HA_R], ARM, Vector3(-0.7, -0.8, -0.35))
	p[HIP_L] = p[PELVIS] + turn * Vector3(0.13, -0.04, 0)
	p[HIP_R] = p[PELVIS] + turn * Vector3(-0.13, -0.04, 0)
	var back := Basis(Vector3.UP, -heading)
	for i in 2:
		var f: Vector3 = back * (_feet[i] - root)
		f.y = f.y / tall + 0.08
		if i == 1: f = f.lerp(now.kick, now.kicking)
		p[FT_L + i] = _reach(p[HIP_L + i], f, LEG * 1.99)
		p[KN_L + i] = _bend(p[HIP_L + i], p[FT_L + i], LEG, Vector3(0.25 if i == 0 else -0.25, 0.1, 1))
	for i in 15: p[i] = root + to_world(Vector3(p[i].x, p[i].y * tall, p[i].z))
	return p


static func _reach(a: Vector3, b: Vector3, most: float) -> Vector3: return a + (b - a).limit_length(most)

static func _bend(a: Vector3, b: Vector3, l: float, way: Vector3) -> Vector3:
	var half := (b - a) * 0.5
	var out := sqrt(maxf(l * l - half.length_squared(), 0.0))
	var dir := half.normalized() if half.length() > 0.001 else Vector3.UP
	return a + half + (way - dir * way.dot(dir)).normalized() * out


# --- touching ---

## What can be hit: [from, to, how thick], for each part of the body the simulation knows.
const BODY := {
	"head": [[HEAD, HEAD, 0.2]],
	"body": [[PELVIS, CHEST, 0.21], [SH_L, SH_R, 0.12]],
	"arm": [[SH_L, EL_L, 0.09], [EL_L, HA_L, 0.09], [SH_R, EL_R, 0.09], [EL_R, HA_R, 0.09]],
	"leg": [[HIP_L, KN_L, 0.12], [KN_L, FT_L, 0.1], [HIP_R, KN_R, 0.12], [KN_R, FT_R, 0.1]]}
## What hits: the end of a limb and how thick it is.
const FIST := 0.09
const REACHES := {"pistol": 0.27, "fake gun": 0.3, "shotgun": 0.68, "kitchen knife": 0.41, "crowbar": 0.6, "bat": 0.75}


## The end of a limb, or the weapon in that hand, as a line from [0] to [1].
func striker(point: int) -> Array:
	if point != HA_R or tool == "": return [pts[point], pts[point]]
	return [pts[HA_R], pts[HA_R] + _tool_way() * float(REACHES.get(tool, 0.35))]


## Metres of air between somebody's fist, foot or weapon and one part of this body, "" for any part.
## Returns [gap, where on the body]. At 0 or less they touch.
func gap_to(line: Array, part := "") -> Array:
	var best := [INF, Vector3.ZERO]
	for name: String in ([part] if part != "" else BODY.keys()):
		for b: Array in BODY[name]:
			var near := Geometry3D.get_closest_points_between_segments(line[0], line[1], pts[b[0]], pts[b[1]] + Vector3.UP * 0.001)
			var gap: float = near[0].distance_to(near[1]) - b[2] - FIST
			if gap < best[0]: best = [gap, near[1].move_toward(near[0], b[2])]
	return best


# --- nothing goes through anybody ---

## The ends of the limbs, each with the joint it swings from, the joint between and the length of each half.
const LIMBS := [[HA_L, SH_L, EL_L], [HA_R, SH_R, EL_R], [FT_L, HIP_L, KN_L], [FT_R, HIP_R, KN_R]]


## How deep the end of a limb at `at` would be inside this body, in metres. 0 or less is outside it.
## Arms only count for a fist against a fist: a guard is in the way, not part of what is hit.
func depth(at: Vector3) -> float:
	var worst := -INF
	for name: String in ["head", "body", "leg"]:
		for b: Array in BODY[name]:
			var near := Geometry3D.get_closest_point_to_segment(at, pts[b[0]], pts[b[1]] + Vector3.UP * 0.001)
			worst = maxf(worst, b[2] + FIST - near.distance_to(at))
	for h in [HA_L, HA_R]: worst = maxf(worst, FIST * 1.82 - pts[h].distance_to(at))
	return worst


## Stops each fist and foot where it first meets the other body, on the way out from its own shoulder or hip.
func stop_at(other: Fighter) -> void:
	if other.middle().distance_to(middle()) > 2.6: return
	for limb: Array in LIMBS:
		var from: Vector3 = pts[limb[1]]
		var mid: Vector3 = pts[limb[2]]
		var end: Vector3 = pts[limb[0]]
		var half := from.distance_to(mid)
		var lower := mid.distance_to(end)
		# Out from the shoulder or hip, along the limb: where does it first meet them?
		var hit := -1.0
		var last := 0.0
		for k in range(1, 33):
			var u := k / 32.0
			if other.depth(_along(from, mid, end, u)) > 0.005:
				hit = u
				break
			last = u
		if hit < 0.0: continue
		for i in 6:
			var u := (last + hit) * 0.5
			if other.depth(_along(from, mid, end, u)) > 0.005: hit = u
			else: last = u
		# The limb folds, so the hand ends where it met them and both halves keep their length. The elbow goes
		# round to whichever side is clear.
		var line := _along(from, mid, end, last) - from
		var far := clampf(line.length(), absf(half - lower) + 0.01, half + lower - 0.001)
		var dir := line.normalized() if line.length() > 0.001 else (end - from).normalized() if end.distance_to(from) > 0.001 else Vector3.DOWN
		var along := (half * half - lower * lower + far * far) / (2.0 * far)
		var bend := mid - from
		bend = (bend - dir * bend.dot(dir)).normalized()
		if bend.length() < 0.5: bend = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
		var out := sqrt(maxf(half * half - along * along, 0.0))
		var best := Vector3.ZERO
		var least := INF
		for turn in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
			var at := from + dir * along + bend.rotated(dir, turn) * out
			var deep := maxf(other.depth(at), other.depth(at.lerp(from + dir * far, 0.5)))
			if deep < least:
				least = deep
				best = at
			if deep <= 0.005: break
		pts[limb[2]] = best
		pts[limb[0]] = from + dir * far


static func _along(a: Vector3, b: Vector3, c: Vector3, u: float) -> Vector3:
	return a.lerp(b, u * 2.0) if u < 0.5 else b.lerp(c, u * 2.0 - 1.0)


# --- falling ---

func middle() -> Vector3: return (pts[PELVIS] + pts[CHEST]) * 0.5

func let_go(vel: Vector3, spin: Vector3) -> void:
	ragdoll = true
	_mid = middle()
	_mid_vel = vel
	for i in 15: _vel[i] = spin.cross(pts[i] - _mid)


## A blow to one point while they are in the air or going down.
func jolt(point: int, by: Vector3) -> void: _vel[point] += by


## Moves the ragdoll so its middle reaches target, dt seconds later.
func follow(target: Vector3, dt: float) -> void:
	if dt <= 0.0: return
	var vel := (target - _mid) / dt
	var n := maxi(1, int(ceil(dt / SUB)))
	var h := dt / n
	var from := _mid
	var pull := ((vel - _mid_vel) / dt).limit_length(220.0)
	var low := target.y < root.y + 0.4
	var lying := (pts[PELVIS] - pts[CHEST]) * Vector3(1, 0, 1)
	lying = lying.normalized() if lying.length() > 0.05 else ahead()
	for k in n:
		var next := from.lerp(target, float(k + 1) / n)
		var shift := next - _mid
		_mid = next
		var old := pts.duplicate()
		for i in 15:
			_vel[i] += (Vector3(0, -9.8, 0) - pull) * h
			_vel[i] = (_vel[i] * (0.86 if low and vel.length() < 1.0 else 0.992)).limit_length(15.0)
			old[i] += shift
			pts[i] = old[i] + _vel[i] * h
		if low:                        # nobody comes to rest with their legs in the air
			for i in [KN_L, KN_R, FT_L, FT_R]:
				if pts[i].y > root.y + 0.4: pts[i] += (lying * 1.6 + Vector3.DOWN) * h
		for it in 6:
			for i in STICKS.size(): _fix(STICKS[i][0], STICKS[i][1], _len[i], false)
			for a in APART: _fix(a[0], a[1], a[2], true)
			var off := next - middle()
			for i in 15:
				pts[i] += off
				pts[i].y = maxf(pts[i].y, root.y + (0.2 if i <= HEAD else 0.09))
		for i in 15: _vel[i] = (pts[i] - old[i]) / h
	_mid_vel = vel


func _fix(a: int, b: int, want: float, only_push: bool) -> void:
	var d := pts[b] - pts[a]
	var l := maxf(d.length(), 0.001)
	if only_push and l >= want: return
	d *= (l - want) / l * 0.5
	pts[a] += d
	pts[b] -= d


## Gets up from where they lie.
func rise() -> void:
	ragdoll = false
	_rise = 0.0
	_rise_from = pts.duplicate()
	root = Vector3(_mid.x, root.y, _mid.z)
	place_feet()


# --- drawing ---

func draw(_dt := 0.0) -> void:
	for p in _parts: p[0].global_transform = seat(pts, p[1], p[2], p[3], root.y)
	if _tool_node: _draw_tool()


## Where one piece of the body goes for these 15 points.
static func seat(at: PackedVector3Array, from: int, to: int, kind: String, ground := 0.0) -> Transform3D:
	var side := at[SH_L] - at[SH_R]
	var up := (at[CHEST] - at[PELVIS]).normalized()
	var a := at[from]
	var b := at[to]
	match kind:
		"torso": return Transform3D(_basis(up, side), a.lerp(b, 0.62) + up * 0.08)
		"head": return Transform3D(_basis(b - a, side), b)
		"hand", "foot": return Transform3D(_basis(a - b, side), b)
		"cape0", "cape1", "cape2":
			var i := int(kind.right(1))
			var hang := (-up).lerp(Vector3.DOWN, 0.5 + i * 0.2).normalized()
			var back := _basis(up, side).z * -1.0
			var spot := a + back * (0.2 + i * 0.09) + hang * (0.0 + i * 0.4)
			spot.y = maxf(spot.y, ground + 0.45)
			return Transform3D(_basis(-hang + back * -0.2, side), spot)
	return Transform3D(_basis(a - b, side), (a + b) * 0.5)


func _draw_tool() -> void:
	var way := _tool_way()
	_tool_node.global_transform = Transform3D(_basis(way.cross(pts[SH_L] - pts[SH_R]), pts[SH_L] - pts[SH_R]), pts[HA_R] + way * 0.05)


func _tool_way() -> Vector3:
	var arm := (pts[HA_R] - pts[EL_R]).normalized()
	return arm if tool in ["pistol", "shotgun"] else (arm + Vector3.UP * 0.7).normalized()


## y runs along the limb and x toward the left shoulder, so z is forward.
static func _basis(along: Vector3, side: Vector3) -> Basis:
	var y := along.normalized() if along.length() > 0.001 else Vector3.UP
	var z := side.cross(y)
	z = z.normalized() if z.length() > 0.001 else y.cross(Vector3(0.3, 0.5, 0.8)).normalized()
	return Basis(y.cross(z), y, z)
