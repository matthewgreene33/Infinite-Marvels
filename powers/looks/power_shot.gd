class_name PowerShot
extends RefCounted
## One shot from a person's hand to where it really landed, in the redone looks.
## The caller keeps the time: charge() while they wind up, fire() as the arm goes out, land() when it arrives.

## Which redone look a power's shots have. A power that is not here has none yet.
const KINDS := {"force_blast": "force", "fire": "fire", "cold": "ice", "lightning": "arc"}
const TRAVEL := {"force": 0.09, "fire": 0.35, "ice": 0.32, "arc": 0.05}      # seconds until it arrives

var kind: String
var strength: float
var show: PowerShow
var hand: Callable            # where the shot leaves the body, in the world, right now


static func of(power: String, how_strong: float, on: PowerShow, from: Callable) -> PowerShot:
	if not KINDS.has(power): return null
	var s := PowerShot.new()
	s.kind = KINDS[power]
	s.strength = how_strong
	s.show = on
	s.hand = from
	return s


func seconds() -> float: return TRAVEL[kind]


func charge() -> void:
	if kind == "force": show.play("force_charge", hand.call(), strength, Vector3.ZERO, hand)
	elif kind == "arc": show.play("crackle", hand.call(), strength * 0.6, Vector3.ZERO, hand)


func fire(to: Vector3) -> void:
	var from: Vector3 = hand.call()
	match kind:
		"force": show.between("force_bolt", from, to, strength)
		"arc": show.between("arc", from, to, strength)
		"fire": _jet("fire_jet", from, to)
		"ice": _jet("ice_jet", from, to)


## A jet is made to cross about four metres, so a longer way needs a longer jet.
func _jet(effect: String, from: Vector3, to: Vector3) -> void:
	var p := show.play(effect, from, strength, to - from, hand)
	if p: p.basis = p.basis * Basis.from_scale(Vector3(maxf(1.0, from.distance_to(to) / (4.0 * PowerShow.size(strength))), 1, 1))


## It arrived. `who` is the Fighter it hit, or null if it met a wall, a window or the road.
func land(at: Vector3, way: Vector3, who: Fighter = null) -> void:
	match kind:
		"force": show.play("force_hit", at - way * 0.15, strength, way)
		"arc": show.play("crackle", at, strength, Vector3.ZERO, who.middle if who else Callable())
		"fire": if who: show.play("burning", at, strength, Vector3.ZERO, who.middle)
	if who == null or kind == "force": return
	var skin := show.skin(who)
	skin.set_shader_parameter("origin", at)
	skin.set_shader_parameter("ice" if kind == "ice" else "soot", (0.25 if kind == "arc" else 0.45) * PowerShow.size(strength))
