class_name PowerShot
extends RefCounted
## One shot from a person to where it really landed, in the redone looks.
## The caller keeps the time: charge() while they wind up, fire() as the arm goes out, land() when it arrives.

## Which redone look a power's shots have. A power that is not here has none yet.
const KINDS := {"force_blast": "force", "fire": "fire", "cold": "ice", "lightning": "arc", "water": "water", "heat_eyes": "eyes", "light": "light", "sun": "light",
	"life_energy": "life", "explosions": "boom", "glass": "glass", "cutting": "cut", "charge_things": "card", "scream": "scream", "constructs": "hammer", "mind_blast": "mind_bolt",
	"pain": "mind", "doll": "mind", "strange_fire": "odd_fire", "heat": "fire", "oil": "fire", "plasma": "plasma", "radiation": "rays", "steam": "steam", "mud": "mud", "lava": "lava",
	"wind": "wind", "spinning": "wind", "pressure": "wind", "push_pull": "wind", "shaking": "wind", "momentum": "force", "absorb_energy": "life", "gold": "coins", "paper": "paper", "cards": "cards",
	"make_weapons": "blades", "sharpen": "blades", "mind_weapon": "mind_blade", "body_guns": "gun", "fireworks": "rocket",
	"breath_weapon": "breath", "dragon": "breath", "strong_breath": "gust", "acid": "acid", "spikes": "quills", "body_light": "light"}

## Powers that throw something only in uses with one of these effects. Otherwise they look like PowerTouch.
const ONLY_WITH := {"star_power": ["light", ["ignite", "blast"]], "all_elements": ["odd_fire", ["ignite", "blast"]], "disaster": ["lava", ["ignite"]], "explode_self": ["boom", ["blast"]],
	"wire_travel": ["arc", ["shock"]], "like_eel": ["arc", ["shock"]], "body_lightning": ["arc", ["shock"]], "trap_maker": ["arc", ["shock"]], "many_heads": ["breath", ["blast"]], "boost": ["life", ["blast"]],
	"power_form": ["life", ["blast"]], "jets": ["fire", ["ignite", "blast"]], "body_fire": ["fire", ["ignite", "blast"]], "burning_body": ["fire", ["ignite"]], "phoenix": ["fire", ["blast", "ignite"]],
	"like_hedgehog": ["quills", ["blast"]], "robot_body": ["eyes", ["blast"]], "giant_robot": ["eyes", ["blast"]], "weather": ["wind", ["wind"]], "speed": ["wind", ["wind"]], "wings": ["wind", ["wind"]], "sound": ["scream", ["scream"]]}

## travel: seconds until it arrives. charge, beam, jet and hit: effects in vfx/. from: the part of the body it leaves.
const LOOKS := {
	"force": {"travel": 0.09, "charge": "force_charge", "beam": "force_bolt", "hit": "force_hit"},
	"life": {"travel": 0.12, "charge": "life_charge", "beam": "life_bolt", "hit": "life_hit"},
	"arc": {"travel": 0.05, "charge": "crackle", "beam": "arc", "hit": "crackle", "skin": "soot", "spread": 0.25},
	"fire": {"travel": 0.35, "jet": "fire_jet", "hit": "burning", "stays": true, "skin": "soot", "spread": 0.45},
	"ice": {"travel": 0.32, "jet": "ice_jet", "skin": "ice", "spread": 0.45},
	"water": {"travel": 0.33, "jet": "water_jet", "hit": "water_hit"},
	"eyes": {"travel": 0.05, "beam": "eye_beam", "from": "eyes", "skin": "soot", "spread": 0.2},
	"light": {"travel": 0.05, "beam": "light_beam", "skin": "soot", "spread": 0.2},
	"boom": {"travel": 0.02, "hit": "boom"},
	"glass": {"travel": 0.3, "hit": "glass_hit"},
	"cut": {"travel": 0.2, "hit": "cut_hit"},
	"card": {"travel": 0.26, "charge": "card_glow", "hit": "card_hit"},
	"scream": {"travel": 0.22, "jet": "scream", "from": "mouth"},
	"odd_fire": {"travel": 0.35, "jet": "odd_fire_jet", "hit": "odd_burning", "stays": true, "skin": "soot", "spread": 0.45},
	"plasma": {"travel": 0.05, "beam": "plasma_beam", "skin": "soot", "spread": 0.3},
	"rays": {"travel": 0.05, "beam": "ray_beam"},
	"steam": {"travel": 0.33, "jet": "steam_jet"},
	"mud": {"travel": 0.33, "jet": "mud_jet", "hit": "mud_hit"},
	"oil": {"travel": 0.33, "jet": "oil_jet", "hit": "oil_hit"},
	"lava": {"travel": 0.33, "jet": "lava_jet", "hit": "burning", "stays": true, "skin": "soot", "spread": 0.45},
	"wind": {"travel": 0.24, "jet": "wind_jet"},
	"coins": {"travel": 0.24, "hit": "gold_hit", "flies": "coin", "colour": "#ffc935", "many": 9},
	"paper": {"travel": 0.34, "hit": "paper_hit", "flies": "sheet", "colour": "#fbf6e6", "many": 9},
	"cards": {"travel": 0.28, "hit": "paper_hit", "flies": "card", "colour": "#ffffff", "many": 5},
	"blades": {"travel": 0.26, "hit": "steel_hit", "flies": "blade", "colour": "#dfe8f0", "many": 4},
	"mind_blade": {"travel": 0.2, "hit": "cut_hit", "flies": "blade", "colour": "#ff6ad0", "glows": true, "many": 1},
	"gun": {"travel": 0.05, "hit": "steel_hit", "muzzle": "muzzle", "flies": "bullet", "colour": "#ffd27a", "glows": true, "many": 3},
	"rocket": {"travel": 0.4, "hit": "sparkle_hit", "flies": "bullet", "colour": "#ffd93d", "glows": true, "many": 1},
	"breath": {"travel": 0.35, "jet": "fire_jet", "hit": "burning", "from": "mouth", "stays": true, "skin": "soot", "spread": 0.45},
	"gust": {"travel": 0.24, "jet": "wind_jet", "from": "mouth"},
	"acid": {"travel": 0.33, "jet": "acid_jet", "hit": "acid_hit"},
	"quills": {"travel": 0.24, "hit": "steel_hit", "flies": "quill", "colour": "#e8dcc4", "many": 7},
	"hammer": {"travel": 0.16, "hit": "blow"},
	"mind": {"travel": 0.05, "wraps": "dark_coil", "colours": ["#8a3a9a", "#3a1448", "#ff8ad8"]},          # nothing crosses the street. What it does shows on the one it hurts
	"mind_bolt": {"travel": 0.4, "fly": "comets", "wraps": "coil", "colours": ["#d070ff", "#7a2ae0", "#ffd0ff"]},
}

var kind: String
var strength: float
var show: PowerShow
var hand: Callable            # where the shot leaves the hand, in the world, right now
var body: Fighter             # whose shot it is
var bursts := false           # this shot is a blast too, so it goes off where it lands
var _hammer: Node3D


static func of(power: String, how_strong: float, on: PowerShow, who: Fighter, from := Callable(), effects := []) -> PowerShot:
	var some: Array = ONLY_WITH.get(power, ["", []])
	if not KINDS.has(power) and not effects.any(func(x: String) -> bool: return x in some[1]): return null
	var s := PowerShot.new()
	s.kind = KINDS.get(power, some[0])
	if power == "oil" and "ignite" not in effects and "blast" not in effects: s.kind = "oil"      # it burns only when it is lit
	s.strength = how_strong
	s.show = on
	s.body = who
	s.bursts = "blast" in effects
	s.hand = from if from.is_valid() else func() -> Vector3: return who.pts[Fighter.HA_L]
	return s


func seconds() -> float: return LOOKS[kind].travel


func start() -> Vector3:
	match LOOKS[kind].get("from", "hand"):
		"eyes": return _face(0.05)
		"mouth": return _face(-0.07)
	return hand.call()


## A spot on the front of the head, this far above its middle.
func _face(up: float) -> Vector3: return body.pts[Fighter.HEAD] + (body.ahead() * 0.2 + Vector3.UP * up) * body.tall


func charge() -> void:
	var look: Dictionary = LOOKS[kind]
	if look.has("charge"): show.play(look.charge, hand.call(), strength * (0.6 if kind == "arc" else 1.0), Vector3.ZERO, hand)
	if kind == "hammer":
		_hammer = _make_hammer(PowerShow.size(strength))
		show.add_child(_hammer)
		show.hold(_hammer, hand, body)


func fire(to: Vector3) -> void:
	var look: Dictionary = LOOKS[kind]
	var from := start()
	var size := PowerShow.size(strength)
	if kind == "eyes":
		var side := (to - from).cross(Vector3.UP).normalized() * 0.075 * body.tall
		show.between("eye_beam", from + side, to, strength)
		show.between("eye_beam", from - side, to, strength)
	elif look.has("beam"): show.between(look.beam, from, to, strength)
	elif look.has("jet"): show.jet(look.jet, from, to, strength, start)
	if look.has("muzzle"): show.play(look.muzzle, from, strength, to - from)
	if look.has("flies"): _volley(look, from, to, size)
	if look.has("fly"): show.home(look.fly, from, to, strength, look.colours)
	match kind:
		"glass":
			for i in roundi(6 + strength * 0.16):
				var off := Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.4), randf_range(-0.3, 0.3)) * size
				var piece := PowerShow.solid(_splinter(randf_range(0.34, 0.62) * (0.6 + 0.5 * size)), Color("#a8f0f6"), 1.1, 0.85)
				show.fling(piece, from + off * 0.5, to + off * 0.7, seconds(), Vector3(0, 0, randf_range(-9, 9)), 1.0, 1.0, 0.02 * i)
		"cut":
			show.fling(PowerShow.crescent(0.95 * size, 0.6), from, to, seconds(), Vector3.ZERO, 0.6, 1.1)
			show.trail(from, to, seconds(), 0.7 * size, Color("#dffcff"), 0.3)
		"card":
			var card := BoxMesh.new()
			card.size = Vector3(0.2, 0.02, 0.29) * (0.8 + 0.4 * size)
			show.fling(PowerShow.solid(card, Color("#ff5cd6"), 3.0), from, to, seconds(), Vector3(0, 30, 0))
			show.trail(from, to, seconds(), 0.16 * size, Color("#ff62d8"))
		"hammer":
			if _hammer: show.swing(_hammer, seconds(), to)


## Solid things on their way, more of them the stronger the shot. Each keeps the shape it has in the hand.
func _volley(look: Dictionary, from: Vector3, to: Vector3, size: float) -> void:
	var many: int = roundi(look.many * (0.7 + strength * 0.012)) if look.many > 1 else 1
	for i in many:
		var off := Vector3(randf_range(-0.3, 0.3), randf_range(-0.35, 0.35), randf_range(-0.3, 0.3)) * size * (1.5 if look.flies == "blade" else 1.0) if many > 1 else Vector3.ZERO
		var steel: bool = look.flies == "blade" and not look.has("glows")
		var piece: MeshInstance3D = PowerShow.thing("dagger" if i % 2 else "sword", 0.62 if i % 2 else 0.95) if steel else PowerShow.solid(_piece(look.flies, size), Color(look.colour), 2.4 if look.has("glows") else 0.25)
		var spin: Vector3 = {"coin": Vector3(24, 0, 0), "sheet": Vector3(5, 9, 7), "card": Vector3(0, 26, 0), "blade": Vector3(0, 0, 14) if steel else Vector3.ZERO}.get(look.flies, Vector3.ZERO)
		var late := 0.05 * i if many > 1 else 0.0        # one after the other, so they don't fly as one lump
		var k := 0.7 + 0.5 * size if steel else 1.0
		show.fling(piece, from + off * 0.3, to + off * 0.6, seconds(), spin * randf_range(0.8, 1.2), k, k, late)
		if look.flies in ["bullet", "coin", "quill", "blade"] or look.has("glows"): show.trail(from + off * 0.3, to + off * 0.6, seconds(), 0.09 * size, Color(look.colour), 0.8, late)


static func _piece(what: String, size: float) -> Mesh:
	var k := 0.7 + 0.5 * size
	if what == "coin":
		var c := CylinderMesh.new()
		c.top_radius = 0.13 * k
		c.bottom_radius = c.top_radius
		c.height = 0.035 * k
		c.radial_segments = 10
		c.rings = 0
		return c
	if what == "blade":      # a short sword: grip, guard and a pointed blade
		var st := SurfaceTool.new()
		for part in [[Vector3(0.05, 0.05, 0.2), 0.38], [Vector3(0.26, 0.05, 0.05), 0.27], [Vector3(0.1, 0.025, 0.7), -0.1]]:
			var b := BoxMesh.new()
			b.size = part[0] * k
			st.append_from(b, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, part[1] * k)))
		var tip := PrismMesh.new()
		tip.size = Vector3(0.1, 0.18, 0.025) * k
		st.append_from(tip, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0, -0.54 * k)))
		return st.commit()
	if what == "quill":
		var q := CylinderMesh.new()
		q.top_radius = 0.0
		q.bottom_radius = 0.035 * k
		q.height = 0.55 * k
		q.radial_segments = 5
		q.rings = 0
		var turned := SurfaceTool.new()
		turned.append_from(q, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
		return turned.commit()
	var b := BoxMesh.new()
	b.size = {"sheet": Vector3(0.2, 0.008, 0.28), "card": Vector3(0.16, 0.012, 0.23), "bullet": Vector3(0.05, 0.05, 0.2)}[what] * k
	return b


## It arrived. `who` is the Fighter it hit, or null if it met a wall, a window or the road.
## Flames stay on somebody only if their clothes really caught fire (`alight`).
func land(at: Vector3, way: Vector3, who: Fighter = null, alight := true) -> void:
	var look: Dictionary = LOOKS[kind]
	if bursts and kind in ["fire", "breath", "acid", "quills", "eyes", "lava", "plasma", "cards", "gun", "rocket"]:
		show.play("boom", Vector3(at.x, who.root.y if who else maxf(at.y - 1.0, 0.0), at.z) - way * 0.4, strength)
	if look.has("hit") and (who and alight or not look.get("stays", false)):
		var spot := at
		if kind == "boom": spot = Vector3(at.x, who.root.y if who else maxf(at.y - 1.0, 0.0), at.z) - way * 0.4
		elif kind in ["force", "life", "card"]: spot = at - way * 0.15
		show.play(look.hit, spot, strength, Vector3.ZERO if kind in ["boom", "fire", "breath", "arc", "odd_fire", "lava"] else way, who.middle if who and kind in ["fire", "breath", "arc", "odd_fire", "lava"] else Callable())
	if who and look.has("wraps"): show.resize_to(show.play(look.wraps, who.middle(), strength, way, who.middle, look.colours), 0.55 + 0.45 * PowerShow.size(strength))
	if who == null or not look.has("skin"): return
	var skin := show.skin(who)
	skin.set_shader_parameter("origin", at)
	skin.set_shader_parameter(look.skin, look.spread * PowerShow.size(strength))


static func _splinter(long: float) -> Mesh:
	var p := PrismMesh.new()
	p.size = Vector3(long * 0.34, long, 0.02)
	var st := SurfaceTool.new()
	st.append_from(p, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
	return st.commit()


## A sledgehammer of solid light, held at the end of its handle.
static func _make_hammer(size: float) -> Node3D:
	var whole := Node3D.new()
	for part in [[Vector3(0.07, 1.0, 0.07), Vector3(0, 0.5, 0)], [Vector3(0.34, 0.36, 0.72), Vector3(0, 1.1, 0)], [Vector3(0.4, 0.42, 0.1), Vector3(0, 1.1, 0.36)], [Vector3(0.4, 0.42, 0.1), Vector3(0, 1.1, -0.36)]]:
		var b := BoxMesh.new()
		b.size = part[0]
		var mi := PowerShow.solid(b, Color("#3df58a"), 0.9, 0.62)
		mi.position = part[1]
		whole.add_child(mi)
	whole.scale = Vector3.ONE * size * 1.1
	return whole
