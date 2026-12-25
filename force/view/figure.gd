extends Node3D
## A low poly person drawn between 15 points. Poses move the points by hand. As a ragdoll the points
## swing freely around a middle that the simulation moves, so the display never decides where anyone lands.

enum { PELVIS, CHEST, HEAD, SH_L, SH_R, EL_L, EL_R, HA_L, HA_R, HIP_L, HIP_R, KN_L, KN_R, FT_L, FT_R }

const STICKS := [[PELVIS, CHEST], [CHEST, HEAD], [CHEST, SH_L], [CHEST, SH_R], [SH_L, SH_R], [PELVIS, SH_L], [PELVIS, SH_R],
	[HEAD, SH_L], [HEAD, SH_R], [SH_L, EL_L], [SH_R, EL_R], [EL_L, HA_L], [EL_R, HA_R], [PELVIS, HIP_L], [PELVIS, HIP_R],
	[HIP_L, HIP_R], [CHEST, HIP_L], [CHEST, HIP_R], [HIP_L, KN_L], [HIP_R, KN_R], [KN_L, FT_L], [KN_R, FT_R], [SH_L, HIP_L], [SH_R, HIP_R]]
## Points that may not come closer than this, so nobody folds flat
const APART := [[HEAD, PELVIS, 0.62], [SH_L, HA_L, 0.28], [SH_R, HA_R, 0.28], [HIP_L, FT_L, 0.42], [HIP_R, FT_R, 0.42],
	[FT_L, FT_R, 0.18], [KN_L, KN_R, 0.16], [CHEST, KN_L, 0.5], [CHEST, KN_R, 0.5], [HEAD, HA_L, 0.22], [HEAD, HA_R, 0.22]]
const SUB := 1.0 / 240.0

var pts := PackedVector3Array()      # world positions
var ragdoll := false
var facing := 1.0                    # 1 looks along +x, -1 along -x
var feet := Vector3.ZERO
var _vel := PackedVector3Array()     # relative to the middle
var _len := PackedFloat32Array()
var _mid := Vector3.ZERO
var _mid_vel := Vector3.ZERO
var _parts: Array = []               # [node, a, b, kind]
var _cape: MeshInstance3D
var _cape_pts: Array = []
var _cape_old: Array = []
var _cape_mat: StandardMaterial3D


func setup(at: Vector3, look: Dictionary, face := 1.0) -> void:
	feet = at
	facing = face
	pts = pose({})
	_vel.resize(pts.size())
	for s: Array in STICKS:
		_len.append(pts[s[0]].distance_to(pts[s[1]]))
	var suit: Color = look.suit
	var trim: Color = look.trim
	var skin: Color = look.skin
	_part(PELVIS, CHEST, "torso", suit)
	_part(HIP_L, HIP_R, "belt", trim)
	_part(CHEST, HEAD, "neck", skin)
	_part(CHEST, HEAD, "head", look.get("mask", skin))
	if look.has("hair"):
		_part(CHEST, HEAD, "hair", look.hair)
	for l: Array in [[SH_L, EL_L, 0.15, suit], [SH_R, EL_R, 0.15, suit], [EL_L, HA_L, 0.12, look.get("sleeve", suit)],
			[EL_R, HA_R, 0.12, look.get("sleeve", suit)], [HIP_L, KN_L, 0.19, look.get("legs", suit)],
			[HIP_R, KN_R, 0.19, look.get("legs", suit)], [KN_L, FT_L, 0.15, trim], [KN_R, FT_R, 0.15, trim]]:
		_part(l[0], l[1], l[2], l[3])
	for h: int in [HA_L, HA_R]:
		_part(h, h, "hand", look.get("glove", skin))
	for f: int in [FT_L, FT_R]:
		_part(f, f, "foot", trim.darkened(0.3))
	if look.has("cape"):
		_cape = MeshInstance3D.new()
		_cape.mesh = ImmediateMesh.new()
		_cape_mat = _mat(look.cape)
		_cape_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(_cape)
		for i in 6:
			_cape_pts.append(pts[CHEST] - Vector3(facing * 0.16, i * 0.2 - 0.05, 0))
		_cape_old = _cape_pts.duplicate()
	draw(0.0)


## Keys, all relative to the feet and facing +x: lean (chest forward), drop (crouch), l and r (hands), step (feet apart).
func pose(k: Dictionary) -> PackedVector3Array:
	var lean: float = k.get("lean", 0.0)
	var drop: float = k.get("drop", 0.0)
	var stepv: float = k.get("step", 0.0)
	var twist: float = k.get("twist", 0.0)
	var p := PackedVector3Array()
	p.resize(15)
	p[PELVIS] = Vector3(0, 0.95 - drop, 0)
	p[CHEST] = Vector3(lean, 1.36 - drop, 0)
	p[HEAD] = Vector3(lean * 1.35, 1.7 - drop, 0)
	p[SH_L] = p[CHEST] + Vector3(-twist, 0.06, -0.21)
	p[SH_R] = p[CHEST] + Vector3(twist, 0.06, 0.21)
	p[HA_L] = k.get("l", Vector3(0.06, 0.86, -0.3))
	p[HA_R] = k.get("r", Vector3(0.06, 0.86, 0.3))
	p[HIP_L] = p[PELVIS] + Vector3(0, -0.04, -0.11)
	p[HIP_R] = p[PELVIS] + Vector3(0, -0.04, 0.11)
	p[FT_L] = Vector3(stepv * 0.55, 0.07, -0.15)
	p[FT_R] = Vector3(-stepv * 0.45, 0.07, 0.15)
	p[EL_L] = _bend(p[SH_L], p[HA_L], 0.29, Vector3(-0.5, -0.6, -0.5))
	p[EL_R] = _bend(p[SH_R], p[HA_R], 0.29, Vector3(-0.5, -0.6, 0.5))
	p[KN_L] = _bend(p[HIP_L], p[FT_L], 0.44, Vector3(1, 0.1, 0))
	p[KN_R] = _bend(p[HIP_R], p[FT_R], 0.44, Vector3(1, 0.1, 0))
	for i in 15:
		p[i] = feet + Vector3(p[i].x * facing, p[i].y, p[i].z * facing)
	return p


func blend(a: Dictionary, b: Dictionary, w: float) -> void:
	var pa := pose(a)
	var pb := pose(b)
	for i in 15:
		pts[i] = pa[i].lerp(pb[i], w)


## Being held overhead by somebody: lies across their hands.
func held(at: Vector3, sag: float) -> void:
	var p := pose({})
	for i in 15:
		var rel := (p[i] - feet - Vector3(0, 1.15, 0))
		pts[i] = at + Vector3(rel.x * 0.6 + rel.z * 0.4, 0.0, 0.0) + Vector3(0, rel.x + 0.02 - absf(rel.y) * sag, rel.y)
		pts[i].x += rel.z * 0.6


func let_go(mid: Vector3, vel: Vector3, spin: Vector3) -> void:
	ragdoll = true
	var old := (pts[PELVIS] + pts[CHEST]) * 0.5
	_mid = mid
	_mid_vel = vel
	for i in 15:
		pts[i] += mid - old
		_vel[i] = spin.cross(pts[i] - mid)


func knock(spin: Vector3) -> void:
	for i in 15:
		_vel[i] += spin.cross(pts[i] - _mid)


## Throws the arms and legs about, each its own way.
func flail(dice: RandomNumberGenerator) -> void:
	for i in 15:
		if i > 2: _vel[i] += Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * 9.0


## Moves the ragdoll so its middle is where the simulation says, dt seconds later.
func follow(target: Vector3, vel: Vector3, dt: float) -> void:
	var n := maxi(1, int(round(dt / SUB)))
	var h := dt / n
	if dt <= 0.0:
		return
	var from := _mid
	var jerk := (vel - _mid_vel) / dt
	var calm := vel.length() < 2.0 and target.y < 0.6
	for k in n:
		var next := from.lerp(target, float(k + 1) / n)
		var shift := next - _mid
		_mid = next
		var air := -vel * 1.6 if vel.length() > 3.0 else Vector3.ZERO
		var old := pts.duplicate()
		for i in 15:
			_vel[i] += (Vector3(0, -9.8, 0) - jerk.limit_length(1500.0) + air * (0.6 + 0.8 * fmod(i * 0.37, 1.0))) * h
			_vel[i] = (_vel[i] * (0.93 if calm else 0.9975)).limit_length(24.0)
			old[i] += shift
			pts[i] = old[i] + _vel[i] * h
		for it in 6:
			_solve(next)
		for i in 15:
			_vel[i] = (pts[i] - old[i]) / h
		_mid_vel = vel


func _solve(mid: Vector3) -> void:
	for i in STICKS.size():
		_fix(STICKS[i][0], STICKS[i][1], _len[i], false)
	for a: Array in APART:
		_fix(a[0], a[1], a[2], true)
	var off := mid - (pts[PELVIS] + pts[CHEST]) * 0.5
	for i in 15:
		pts[i] += off
		var low := 0.16 if i in [PELVIS, CHEST, HEAD] else 0.08
		if pts[i].y < low:
			pts[i].y = low


func _fix(a: int, b: int, want: float, only_push: bool) -> void:
	var d := pts[b] - pts[a]
	var l := maxf(d.length(), 0.001)
	if only_push and l >= want:
		return
	d *= (l - want) / l * 0.5
	pts[a] += d
	pts[b] -= d


func draw(dt: float) -> void:
	for p: Array in _parts:
		var node: MeshInstance3D = p[0]
		var a: Vector3 = pts[p[1]]
		var b: Vector3 = pts[p[2]]
		var side := pts[SH_R] - pts[SH_L]
		if p[3] is String:
			var up := (pts[CHEST] - pts[PELVIS]).normalized()
			match p[3]:
				"torso":
					node.global_transform = Transform3D(_basis(up, side), (a + b) * 0.5 + up * 0.03)
				"belt":
					node.global_transform = Transform3D(_basis(up, side), (a + b) * 0.5)
				"neck":
					node.global_transform = Transform3D(_basis(b - a, side), a.lerp(b, 0.5))
				"head", "hair":
					var basis := _basis(b - a, side)
					node.global_transform = Transform3D(basis, b + (basis * Vector3(-0.03, 0.075, 0) if p[3] == "hair" else Vector3.ZERO))
				"hand":
					node.global_position = a
				"foot":
					var shin: Vector3 = pts[p[1] - 2] - a
					var fb := _basis(shin, side)
					node.global_transform = Transform3D(fb, a + fb * Vector3(0.06, 0, 0))
		else:
			node.global_transform = Transform3D(_basis(b - a, side), (a + b) * 0.5)
	if _cape:
		_draw_cape(dt)


func _draw_cape(dt: float) -> void:
	_cape_pts[0] = pts[CHEST] + Vector3(-facing * 0.15, 0.1, 0)
	if dt > 0.0:
		for i in range(1, 6):
			var v: Vector3 = (_cape_pts[i] - _cape_old[i]) * 0.86
			_cape_old[i] = _cape_pts[i]
			_cape_pts[i] += v + Vector3(-facing * 1.2, -9.8, 0) * dt * dt
		for it in 5:
			for i in range(1, 6):
				var d: Vector3 = _cape_pts[i] - _cape_pts[i - 1]
				_cape_pts[i] = _cape_pts[i - 1] + d.normalized() * 0.21
				var back := pts[PELVIS].x - facing * (0.17 + i * 0.02)
				_cape_pts[i].x = minf(_cape_pts[i].x, back) if facing > 0 else maxf(_cape_pts[i].x, back)
				_cape_pts[i].y = maxf(_cape_pts[i].y, 0.05)
	var m: ImmediateMesh = _cape.mesh
	m.clear_surfaces()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _cape_mat)
	for i in 5:
		var w0 := 0.2 + i * 0.045
		var w1 := 0.2 + (i + 1) * 0.045
		var a: Vector3 = _cape_pts[i]
		var b: Vector3 = _cape_pts[i + 1]
		var n := Vector3(-facing, 0.2, 0).normalized()
		for v: Vector3 in [a + Vector3(0, 0, -w0), a + Vector3(0, 0, w0), b + Vector3(0, 0, w1), a + Vector3(0, 0, -w0), b + Vector3(0, 0, w1), b + Vector3(0, 0, -w1)]:
			m.surface_set_normal(n)
			m.surface_add_vertex(v)
	m.surface_end()


func _part(a: int, b: int, kind: Variant, color: Color) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	var l := pts[a].distance_to(pts[b])
	if kind is String:
		match kind:
			"torso": box.size = Vector3(0.25, l + 0.24, 0.42)
			"belt": box.size = Vector3(0.24, 0.12, 0.36)
			"neck": box.size = Vector3(0.12, 0.2, 0.12)
			"head": box.size = Vector3(0.25, 0.28, 0.23)
			"hair": box.size = Vector3(0.27, 0.18, 0.26)
			"hand": box.size = Vector3(0.13, 0.13, 0.13)
			"foot": box.size = Vector3(0.28, 0.12, 0.13)
	else:
		box.size = Vector3(kind, l + 0.05, kind)
	node.mesh = box
	node.material_override = _mat(color)
	add_child(node)
	_parts.append([node, a, b, kind])


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


## y along the limb, z towards the right shoulder, x forward.
static func _basis(up: Vector3, side: Vector3) -> Basis:
	var y := up.normalized() if up.length() > 0.001 else Vector3.UP
	var x := y.cross(side)
	x = x.normalized() if x.length() > 0.001 else y.cross(Vector3(0.3, 0.5, 0.8)).normalized()
	return Basis(x, y, x.cross(y))


static func _bend(a: Vector3, b: Vector3, l: float, way: Vector3) -> Vector3:
	var half := (b - a) * 0.5
	var out := sqrt(maxf(l * l - half.length_squared(), 0.0))
	var dir := half.normalized() if half.length() > 0.001 else Vector3.UP
	return a + half + (way - dir * way.dot(dir)).normalized() * out
