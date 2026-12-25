class_name PowerSize
extends RefCounted
## Somebody huge or tiny. Call tick() after the Fighter is drawn: it draws them again at their real size, feet on the ground.
## The Fighter's own points keep their usual size, so ask point() where a hand or a foot really is.

var who: Fighter
var goal := 1.0
var now := 1.0
var _seconds := 0.9
var drawn := PackedVector3Array()     # the 15 points as they were last drawn
var _reach := 0.0
var _hand := Fighter.HA_L
var _target := Vector3.ZERO
var _hop := Vector3.ZERO


## How many times their own height: 1.25 at strength 1, a house at 50, 11 at 100. The same share more for each point.
static func huge(strength: float) -> float: return 1.25 * pow(8.8, (strength - 1.0) / 99.0)

## Half their height at strength 1, a mouse in the thirties, a hundredth of that at 100.
static func tiny(strength: float) -> float: return 0.5 * pow(0.01, (strength - 1.0) / 99.0)


static func of(fighter: Fighter) -> PowerSize:
	var z := PowerSize.new()
	z.who = fighter
	return z


func to(what: float, seconds := 0.9) -> void:
	goal = what
	_seconds = seconds


func point(i: int) -> Vector3: return drawn[i] if not drawn.is_empty() else pivot() + (who.pts[i] - pivot()) * now

func middle() -> Vector3: return (point(Fighter.PELVIS) + point(Fighter.CHEST)) * 0.5


func tick(dt: float) -> void:
	# The same share more each moment, so growing from small to huge looks even.
	now = goal if absf(log(goal / now)) < 0.004 else now * pow(goal / now, 1.0 - exp(-dt * 4.0 / _seconds))
	var pts := _bent() if _reach > 0.0 and now > 0.7 else who.pts
	var from := pivot()
	var at := from + (_hop * _reach if now <= 0.7 else Vector3.ZERO)
	for p in who._parts: _put(p[0], Fighter.seat(pts, p[1], p[2], p[3], who.root.y), from, at)
	if who._tool_node: _put(who._tool_node, who._tool_node.global_transform, from, at)
	drawn = PackedVector3Array()
	for p in pts: drawn.append(at + (p - from) * now)


func _put(node: Node3D, t: Transform3D, from: Vector3, at: Vector3) -> void:
	node.global_transform = Transform3D(t.basis * now, at + (t.origin - from) * now)


## The spot on the ground that stays put while they change size.
func pivot() -> Vector3:
	return who.middle() * Vector3(1, 0, 1) + Vector3.UP * who.root.y if who.ragdoll else who.root


## Somebody huge bends down to what they hit, somebody tiny jumps up to it, and anybody bends down to
## somebody tiny. `share` is how far into the blow they are, 0 to 1, and `hand` is the one that lands.
func reach_for(target: Vector3, hand: int, share: float) -> void:
	_reach = share
	_hand = hand
	_target = target
	if now <= 0.7: _hop = target - (who.root + (who.pts[hand] - who.root) * now)


## Their 15 points at the usual size, bent so that the hand gets to the target once they are drawn `now` times as large.
func _bent() -> PackedVector3Array:
	var pts := who.pts.duplicate()
	var to := who.root + (_target - who.root) / now
	var left := _hand == Fighter.HA_L
	var sh := Fighter.SH_L if left else Fighter.SH_R
	var el := Fighter.EL_L if left else Fighter.EL_R
	var hip := pts[Fighter.PELVIS]
	var ahead := who.ahead()
	var over := Vector3.UP.cross(ahead).normalized()
	var arm := Fighter.ARM * 1.96
	# The least bending that gets there: the back first, then the knees as well.
	var best := [INF, 0.0, 0.0]
	for low in 6:
		for k in 15:
			var down := low * 0.09
			var a := k * 0.1
			var from := hip + (pts[sh] - hip).rotated(over, a) + Vector3.DOWN * down
			var cost := maxf(from.distance_to(to) - arm, 0.0) * 50.0 + a * 0.4 + down
			if cost < best[0]: best = [cost, a, down]
	var a: float = best[1] * _reach
	var down: float = best[2] * _reach
	for i in [Fighter.CHEST, Fighter.HEAD, Fighter.SH_L, Fighter.SH_R, Fighter.EL_L, Fighter.EL_R, Fighter.HA_L, Fighter.HA_R]:
		pts[i] = hip + (pts[i] - hip).rotated(over, a) + Vector3.DOWN * down
	for i in [Fighter.PELVIS, Fighter.HIP_L, Fighter.HIP_R]: pts[i] += Vector3.DOWN * down
	for i in [Fighter.KN_L, Fighter.KN_R]: pts[i] += Vector3.DOWN * down * 0.5 + ahead * down * 0.7
	var way := to - pts[sh]
	var end := pts[sh] + way.limit_length(arm)
	pts[_hand] = pts[_hand].lerp(end, _reach)
	var bend := sqrt(maxf(pow(Fighter.ARM, 2.0) - pow(pts[sh].distance_to(pts[_hand]) * 0.5, 2.0), 0.0))
	var mid := (pts[sh] + pts[_hand]) * 0.5 + over * bend * (1.0 if left else -1.0)
	pts[el] = pts[el].lerp(mid, _reach)
	return pts
