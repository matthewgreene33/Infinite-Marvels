class_name PowerSize
extends RefCounted
## Somebody huge or tiny. Call tick() after the Fighter is drawn: it draws them again at their real size, feet on the ground.
## The Fighter's own points keep their usual size, so ask point() where a hand or a foot really is.

var who: Fighter
var goal := 1.0
var now := 1.0
var _seconds := 0.9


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


func point(i: int) -> Vector3: return who.root + (who.pts[i] - who.root) * now

func middle() -> Vector3: return who.root + (who.middle() - who.root) * now


func tick(dt: float) -> void:
	# The same share more each moment, so growing from small to huge looks even.
	now = goal if absf(log(goal / now)) < 0.004 else now * pow(goal / now, 1.0 - exp(-dt * 4.0 / _seconds))
	for p in who._parts:
		var t: Transform3D = p[0].global_transform
		p[0].global_transform = Transform3D(t.basis * now, who.root + (t.origin - who.root) * now)
