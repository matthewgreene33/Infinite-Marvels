class_name PowerPoses
extends RefCounted
## How a body uses a power. Every pose is for Fighter.pose() or Fighter.rest(): hands are measured from the chest,
## x to the side of the left hand, y up, z forward.

# --- something leaves the hands ---
const GATHER := {"lean": -0.16, "drop": 0.24, "twist": -0.75, "stance": 0.42, "wide": 0.26, "nod": 0.12, "l": Vector3(-0.32, -0.2, 0.3), "r": Vector3(-0.5, -0.24, 0.12)}
const THRUST := {"lean": 0.34, "drop": 0.2, "twist": 0.15, "stance": 0.5, "wide": 0.24, "nod": 0.0, "l": Vector3(0.09, 0.1, 0.64), "r": Vector3(-0.09, 0.1, 0.64)}
const RECOIL := {"lean": -0.22, "drop": 0.14, "twist": 0.0, "stance": 0.46, "wide": 0.24, "nod": 0.1, "l": Vector3(0.2, 0.3, 0.42), "r": Vector3(-0.2, 0.3, 0.42)}
const ONE_HAND := {"lean": 0.12, "drop": 0.12, "twist": 0.65, "stance": 0.34, "wide": 0.22, "nod": 0.0, "l": Vector3(0.5, -0.12, -0.2), "r": Vector3(0.0, 0.12, 0.66)}
const ARM_BACK := {"lean": -0.14, "drop": 0.16, "twist": -0.8, "stance": 0.36, "wide": 0.24, "nod": 0.0, "l": Vector3(0.12, 0.1, 0.52), "r": Vector3(-0.5, 0.36, -0.28)}

# --- taking it ---
const BRACE := {"lean": 0.2, "drop": 0.26, "twist": -0.3, "stance": 0.46, "wide": 0.3, "nod": 0.12, "l": Vector3(-0.12, 0.2, 0.34), "r": Vector3(0.12, 0.08, 0.38)}
const CHEST_OUT := {"lean": 0.0, "side": 0.0, "drop": 0.04, "twist": 0.0, "stance": 0.16, "wide": 0.32, "nod": 0.04, "l": Vector3(0.52, -0.4, 0.02), "r": Vector3(-0.52, -0.4, 0.02)}
const JOLTED := {"lean": -0.3, "drop": 0.1, "twist": 0.0, "stance": 0.1, "wide": 0.2, "nod": -0.4, "l": Vector3(0.56, 0.16, 0.1), "r": Vector3(-0.56, 0.12, 0.14)}
const COLD := {"lean": 0.16, "drop": 0.14, "twist": 0.1, "stance": 0.14, "wide": 0.13, "nod": 0.25, "l": Vector3(-0.16, -0.02, 0.26), "r": Vector3(0.16, -0.1, 0.24)}
const SCARED := {"lean": -0.2, "drop": 0.16, "twist": 0.2, "stance": -0.3, "wide": 0.2, "nod": -0.05, "l": Vector3(0.18, 0.18, 0.4), "r": Vector3(-0.2, 0.22, 0.36)}
const GUARD := {"lean": 0.1, "drop": 0.12, "twist": -0.35, "stance": 0.3, "wide": 0.2, "nod": 0.0, "l": Vector3(0.1, 0.08, 0.36), "r": Vector3(-0.14, 0.04, 0.26)}

# --- fists and weights ---
const FIST_BACK := {"lean": 0.0, "drop": 0.2, "twist": -0.95, "stance": 0.4, "wide": 0.24, "nod": 0.0, "l": Vector3(0.1, 0.1, 0.44), "r": Vector3(-0.42, 0.02, -0.26)}
const FIST_OUT := {"lean": 0.34, "drop": 0.18, "twist": 0.95, "stance": 0.5, "wide": 0.22, "nod": 0.0, "l": Vector3(0.24, -0.04, 0.06), "r": Vector3(0.02, 0.12, 0.7)}
const KICK_BACK := {"lean": 0.1, "drop": 0.16, "twist": 0.35, "stance": 0.42, "wide": 0.16, "nod": 0.0, "l": Vector3(0.16, 0.08, 0.36), "r": Vector3(-0.24, 0.02, 0.24), "kicking": 0.0}
const KICK := {"lean": -0.5, "drop": 0.02, "twist": -0.5, "stance": 0.1, "wide": 0.08, "nod": 0.3, "l": Vector3(0.4, 0.0, 0.1), "r": Vector3(-0.44, -0.12, -0.2), "kick": Vector3(-0.02, 1.02, 0.95), "kicking": 1.0}
const HEAD_DOWN := {"lean": 0.8, "drop": 0.3, "twist": 0.0, "stance": 0.5, "wide": 0.2, "nod": 0.5, "l": Vector3(0.42, -0.2, -0.24), "r": Vector3(-0.42, -0.2, -0.24)}
const HANDS_ON := {"lean": 0.5, "drop": 0.4, "twist": 0.0, "stance": 0.3, "wide": 0.2, "nod": 0.25, "l": Vector3(0.12, -0.12, 0.56), "r": Vector3(-0.12, -0.12, 0.56)}
const HURT := {"lean": -0.02, "side": 0.14, "drop": 0.42, "twist": 0.0, "stance": 0.3, "wide": 0.22, "nod": 0.28, "l": Vector3(0.42, -0.42, 0.12), "r": Vector3(-0.42, -0.42, 0.12)}
const SLASH_BACK := {"lean": -0.04, "drop": 0.22, "twist": -1.0, "stance": 0.4, "wide": 0.26, "nod": 0.0, "l": Vector3(0.3, -0.1, 0.3), "r": Vector3(-0.56, 0.42, 0.06)}
const SLASH := {"lean": 0.36, "drop": 0.2, "twist": 1.0, "stance": 0.52, "wide": 0.24, "nod": 0.0, "l": Vector3(0.4, -0.2, -0.16), "r": Vector3(0.28, -0.1, 0.56)}
const SHOW_HANDS := {"lean": 0.04, "drop": 0.14, "twist": 0.0, "stance": 0.24, "wide": 0.3, "nod": 0.1, "l": Vector3(0.44, 0.02, 0.36), "r": Vector3(-0.44, 0.02, 0.36)}
const SQUAT := {"lean": 0.42, "drop": 0.44, "twist": 0.0, "stance": 0.06, "wide": 0.32, "nod": -0.25, "l": Vector3(0.36, -0.42, 0.36), "r": Vector3(-0.36, -0.42, 0.36)}
const OVERHEAD := {"lean": -0.02, "drop": 0.1, "twist": 0.0, "stance": 0.12, "wide": 0.3, "nod": -0.2, "l": Vector3(0.36, 0.62, 0.02), "r": Vector3(-0.36, 0.62, 0.02)}
const HEAVE_BACK := {"lean": -0.26, "drop": 0.2, "twist": 0.0, "stance": 0.34, "wide": 0.3, "nod": -0.1, "l": Vector3(0.34, 0.58, -0.16), "r": Vector3(-0.34, 0.58, -0.16)}
const HEAVE := {"lean": 0.46, "drop": 0.2, "twist": 0.0, "stance": 0.48, "wide": 0.28, "nod": -0.1, "l": Vector3(0.28, 0.24, 0.6), "r": Vector3(-0.28, 0.24, 0.6)}

# --- the mind, and the air ---
const REACH_OUT := {"lean": 0.06, "drop": 0.08, "twist": 0.45, "stance": 0.28, "wide": 0.22, "nod": 0.0, "l": Vector3(0.4, -0.34, -0.04), "r": Vector3(-0.06, 0.04, 0.6)}
const RAISE := {"lean": -0.08, "drop": 0.04, "twist": 0.35, "stance": 0.28, "wide": 0.22, "nod": -0.2, "l": Vector3(0.42, -0.3, 0.0), "r": Vector3(-0.1, 0.5, 0.44)}
const FLING := {"lean": 0.3, "drop": 0.14, "twist": 0.7, "stance": 0.44, "wide": 0.22, "nod": 0.0, "l": Vector3(0.44, -0.2, -0.2), "r": Vector3(0.2, 0.06, 0.62)}
const CROUCH := {"lean": 0.5, "drop": 0.42, "twist": 0.0, "stance": 0.12, "wide": 0.18, "nod": -0.35, "l": Vector3(0.34, -0.36, -0.3), "r": Vector3(-0.34, -0.36, -0.3)}
const LANDED := {"lean": 0.56, "drop": 0.46, "twist": 0.0, "stance": 0.3, "wide": 0.24, "nod": -0.2, "l": Vector3(0.5, 0.06, -0.2), "r": Vector3(-0.12, -0.56, 0.36)}


## A run at this many metres a second. `far` is how many metres they have run, so feet and ground agree.
static func run(far: float, speed: float) -> Dictionary:
	var hard := clampf(speed / 14.0, 0.0, 1.0)
	var s := sin(far * PI / lerpf(0.95, 2.6, hard))
	return {"lean": lerpf(0.16, 0.62, hard), "drop": lerpf(0.05, 0.14, hard), "side": 0.0, "nod": lerpf(0.0, -0.3, hard), "twist": s * 0.3, "wide": 0.12, "stance": 0.0,
		"l": Vector3(0.26, -0.18 + 0.1 * s, 0.12 + 0.42 * s), "r": Vector3(-0.26, -0.18 - 0.1 * s, 0.12 - 0.42 * s)}


## Places somebody in the air, flying along `way`, chest first, one fist ahead and the legs trailing.
static func fly(f: Fighter, at: Vector3, way: Vector3, bank: float, clock: float) -> void:
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else Vector3(cos(f.heading), 0, -sin(f.heading))
	side = -side.rotated(way, bank)
	var up := way.cross(side).normalized()
	if up.y < 0.0 and absf(way.y) < 0.9: up = -up
	var bob := sin(clock * 5.0) * 0.03
	var p := func(along: float, across: float, above: float) -> Vector3: return at + (way * along + side * across + up * (above + bob)) * f.tall
	var pts := PackedVector3Array()
	pts.resize(15)
	pts[Fighter.PELVIS] = p.call(-0.24, 0.0, -0.02)
	pts[Fighter.CHEST] = p.call(0.22, 0.0, 0.05)
	pts[Fighter.HEAD] = p.call(0.52, 0.0, 0.26)
	pts[Fighter.SH_L] = p.call(0.31, 0.3, 0.06)
	pts[Fighter.SH_R] = p.call(0.35, -0.3, 0.06)
	pts[Fighter.HA_R] = p.call(0.94, -0.18, 0.12)
	pts[Fighter.EL_R] = p.call(0.65, -0.28, 0.06)
	pts[Fighter.HA_L] = p.call(-0.2, 0.42, -0.1)
	pts[Fighter.EL_L] = p.call(0.03, 0.43, 0.02)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		pts[Fighter.HIP_L + i] = p.call(-0.29, s * 0.13, -0.02)
		pts[Fighter.KN_L + i] = p.call(-0.64, s * 0.13, -0.1 - (0.14 if i == 0 else 0.0))
		pts[Fighter.FT_L + i] = p.call(-1.0 + (0.1 if i == 0 else 0.0), s * 0.11, 0.0 + 0.04 * sin(clock * 7.0 + i))
	f.pts = pts
	f.heading = atan2(way.x, way.z)
	f.draw()
