extends RefCounted
## How far a blow sends somebody. The same rule as force/sim/force_sim.gd, kept short enough for a street fight:
## every attack becomes a push (kg m/s), and launch speed = push / body weight.
## A push is what the arm gives, from the strength scale of 0 to 100, plus the weight and speed of whoever runs in.
## Planted feet take the first part of it. What is left moves the body.

const KG := {"slim": 62.0, "medium": 78.0, "heavy": 98.0}
## Share of a full throw the arm gives, share of a running body that goes into it,
## and share of super strength if that differs: a thrown lamp weighs what it weighs, and a bullet does not care.
const KINDS := {"nudge": [0.42, 0.2], "strike": [0.6, 0.5], "shove": [0.85, 0.5], "throw": [1.7, 0.4], "slam": [1.8, 0.4], "smash": [0.6, 0.5],
	"tackle": [0.5, 0.9], "takedown": [0.9, 0.7], "hurl": [0.35, 0.1, 0.08], "shoot": [0.08, 0.0, 0.0]}
const BRACED := 40.0         # what planted feet can take
const RUNNING := 12.0        # caught in mid step
const OFF_FEET := 2.1        # m/s


static func of_strength(s: float) -> float:
	return 120.0 + 170.5 * pow(clampf(s, 0.0, 100.0), 0.7413)


## How far a body slides and tumbles at this speed, and the speed that is left when it still has this far to go.
## Above FAST it is flung about and bounces, which takes the speed off sooner than sliding does.
const FAST := 12.0
const FAST_METRES := 0.3 * FAST + FAST * FAST / 7.0
const TUMBLE := 2.5          # metres for each m/s above that
static func metres_for(v: float) -> float: return FAST_METRES + (v - FAST) * TUMBLE if v > FAST else 0.3 * maxf(v, 0.0) + pow(maxf(v, 0.0), 2) / 7.0
static func speed_for(metres: float) -> float: return FAST + (metres - FAST_METRES) / TUMBLE if metres > FAST_METRES else maxf(-1.05 + sqrt(1.1025 + 7.0 * maxf(metres, 0.0)), 0.0)


## `speed` is how fast they are coming in, in m/s. `foe_speed` is how fast the other one is moving.
static func work_out(move: String, build: String, strength: float, speed: float, foe_build: String, foe_speed: float, luck: float) -> Dictionary:
	var k: Array = KINDS[move]
	# Super strength needs no better grip than a plain throw, so the scale means the same here as in the test scene.
	var arm: float = of_strength(0.0) * k[0] + (of_strength(strength) - of_strength(0.0)) * (k[2] if k.size() > 2 else minf(k[0], 1.0))
	var push: float = (arm + float(KG[build]) * speed * k[1]) * lerpf(0.85, 1.15, luck)
	if speed <= 0.0: push *= lerpf(0.9, 1.1, (float(KG[build]) - 62.0) / 36.0)
	var lift: bool = move in ["throw", "slam"]
	var left := maxf(push - (0.0 if lift else RUNNING if foe_speed > 2.0 else BRACED), 0.0)
	var v: float = left / float(KG[foe_build])
	return {"push": int(push), "v": snappedf(v, 0.01), "metres": snappedf(metres_for(v), 0.01), "down": lift or v >= OFF_FEET}
