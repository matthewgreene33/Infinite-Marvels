class_name PowerAir
extends RefCounted
## How somebody holds their body in the air. Make one for a Fighter, then call tick() instead of Fighter.advance() for as
## long as they are off the ground. It draws them. Where they are and how fast they go is for the caller to say.
## `at` is the middle of the body, `way` is where they are going, or facing if they hang still.

enum { PELVIS, CHEST, HEAD, SH_L, SH_R, EL_L, EL_R, HA_L, HA_R, HIP_L, HIP_R, KN_L, KN_R, FT_L, FT_R }

## The 15 points of Fighter, each [toward the head, to the left, toward the back] from the middle of the body, for somebody of usual height.
const POSES := {
	"fly": [[-0.24, 0, -0.02], [0.22, 0, 0.05], [0.52, 0, 0.26], [0.31, 0.3, 0.06], [0.35, -0.3, 0.06], [0.03, 0.43, 0.02], [0.65, -0.28, 0.06], [-0.2, 0.42, -0.1], [0.94, -0.18, 0.12],
		[-0.29, 0.13, -0.02], [-0.29, -0.13, -0.02], [-0.64, 0.13, -0.24], [-0.64, -0.13, -0.1], [-0.9, 0.11, 0.0], [-1.0, -0.11, 0.0]],
	"dive": [[-0.24, 0, -0.02], [0.22, 0, 0.05], [0.5, 0, 0.28], [0.38, 0.29, 0.06], [0.24, -0.31, 0.1], [0.6, 0.4, -0.04], [-0.02, -0.4, 0.2], [0.84, 0.24, -0.06], [0.2, -0.46, 0.34],
		[-0.29, 0.13, -0.02], [-0.29, -0.13, -0.02], [-0.6, 0.15, -0.2], [-0.66, -0.13, 0.0], [-0.84, 0.13, 0.08], [-1.03, -0.12, 0.06]],
	"strike": [[-0.24, 0, -0.04], [0.22, 0, 0.04], [0.5, 0, 0.24], [0.2, 0.31, 0.02], [0.42, -0.28, 0.02], [-0.06, 0.45, 0.06], [0.72, -0.2, 0.02], [-0.22, 0.3, -0.08], [1.02, -0.08, 0.02],
		[-0.29, 0.13, -0.04], [-0.29, -0.13, -0.02], [-0.5, 0.17, -0.32], [-0.66, -0.13, 0.02], [-0.8, 0.15, -0.1], [-1.03, -0.12, 0.1]],
	"ram": [[-0.24, 0, 0.0], [0.22, 0, 0.03], [0.55, 0, 0.12], [0.35, 0.27, 0.04], [0.35, -0.27, 0.04], [0.65, 0.25, 0.0], [0.65, -0.25, 0.0], [0.95, 0.11, 0.0], [0.95, -0.11, 0.0],
		[-0.29, 0.12, 0.0], [-0.29, -0.12, 0.0], [-0.67, 0.1, 0.0], [-0.67, -0.1, 0.0], [-1.04, 0.08, 0.02], [-1.04, -0.08, 0.02]],
	"hover": [[-0.24, 0, 0.0], [0.22, 0, 0.0], [0.56, 0, -0.03], [0.33, 0.3, 0.02], [0.33, -0.3, 0.02], [0.06, 0.45, 0.06], [0.06, -0.45, 0.06], [-0.18, 0.5, -0.12], [-0.18, -0.5, -0.12],
		[-0.29, 0.13, 0.0], [-0.29, -0.13, 0.0], [-0.5, 0.16, -0.3], [-0.67, -0.13, -0.04], [-0.84, 0.13, -0.12], [-1.03, -0.12, 0.08]],
	"carry": [[-0.24, 0, 0.06], [0.2, 0, -0.02], [0.52, 0, -0.14], [0.27, 0.29, -0.06], [0.27, -0.29, -0.06], [-0.02, 0.33, -0.12], [-0.02, -0.33, -0.12], [-0.28, 0.2, -0.2], [-0.28, -0.2, -0.2],
		[-0.29, 0.13, 0.06], [-0.29, -0.13, 0.06], [-0.62, 0.14, 0.2], [-0.6, -0.14, 0.26], [-0.9, 0.12, 0.42], [-0.84, -0.12, 0.52]],
	"hang": [[-0.24, 0, 0.0], [0.22, 0, 0.0], [0.5, 0, -0.1], [0.36, 0.25, 0.0], [0.36, -0.25, 0.0], [0.66, 0.24, 0.02], [0.66, -0.24, 0.02], [0.94, 0.2, 0.0], [0.94, -0.2, 0.0],
		[-0.29, 0.13, 0.0], [-0.29, -0.13, 0.0], [-0.63, 0.16, -0.14], [-0.66, -0.12, 0.02], [-0.96, 0.16, 0.06], [-1.02, -0.13, 0.14]]}
const UPRIGHT := ["hover", "carry", "hang"]      # these keep their head up, the others lie along the way they fly

var who: Fighter
var _off := PackedVector3Array()
var _clock := 0.0


func _init(fighter: Fighter) -> void:
	who = fighter
	for p in who.pts: _off.append(p - who.middle())


## `fast` is how quickly they change from one pose to the next.
func tick(dt: float, how: String, at: Vector3, way: Vector3, bank := 0.0, fast := 11.0) -> void:
	_clock += dt
	var goal := PowerAir.points(how, way, bank, _clock, who.tall)
	var u := 1.0 - exp(-fast * dt)
	for i in 15: _off[i] = _off[i].lerp(goal[i], u)
	for turn in 3:                # limbs keep their length while they change
		for i in Fighter.STICKS.size():
			var s: Array = Fighter.STICKS[i]
			var d := _off[s[1]] - _off[s[0]]
			var by := d * ((d.length() - who._len[i]) / maxf(d.length(), 0.001) * 0.5 * (1.0 - u))
			_off[s[0]] += by
			_off[s[1]] -= by
	for i in 15: who.pts[i] = at + _off[i]
	if Vector2(way.x, way.z).length() > 0.05: who.heading = atan2(way.x, way.z)
	who.root = Vector3(at.x, who.root.y, at.z)
	who.draw(dt)


## Where the 15 points are from the middle of the body. Any figure that shares Fighter's points can use this.
static func points(how: String, way: Vector3, bank := 0.0, clock := 0.0, tall := 1.0) -> PackedVector3Array:
	way = way.normalized()
	var axis := way
	var left := Vector3.UP.cross(way)
	left = left.normalized() if left.length() > 0.05 else Vector3.RIGHT
	if how in UPRIGHT:
		var flat := left.cross(Vector3.UP).normalized()
		axis = (Vector3.UP + flat * (0.12 if how == "hover" else 0.0) + (left * sin(clock * 2.1) + flat * sin(clock * 1.6)) * (0.1 if how == "hang" else 0.03)).normalized()
		left = (left - axis * left.dot(axis)).normalized()
	left = left.rotated(way if how not in UPRIGHT else axis, bank if how not in UPRIGHT else 0.0)
	var back := axis.cross(left).normalized()      # up, for somebody who lies on the air
	var bob := sin(clock * (5.0 if how == "fly" else 2.4)) * 0.03
	var out := PackedVector3Array()
	for i in 15:
		var p: Array = POSES[how][i]
		var kick := 0.05 * sin(clock * 6.0 + i * 1.7) if i >= KN_L else 0.0
		out.append((axis * p[0] + left * p[1] + back * (p[2] + kick) + Vector3.UP * bob) * tall)
	return out


## Where the hands are, for somebody who holds on to them.
func hands() -> Vector3: return (who.pts[HA_L] + who.pts[HA_R]) * 0.5
