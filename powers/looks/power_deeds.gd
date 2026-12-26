class_name PowerDeeds
extends Node3D
## What cataloged powers do between people outside a fight, drawn on their Figures in the street.
## Only what the event says happened: something passes from one to the other, or somebody vanishes or comes back.

const KINDS := ["uses_power", "came_back", "caught_it", "mishap", "healed_fast"]
## [who it leaves, who it goes to, colours]: 0 is the one who does it, 1 the other.
const PASSES := {"possess": [0, 1, ["#c9a8ff", "#8f6ae0", "#efe2ff"]], "sickness": [0, 1, ["#9cc75a", "#6f9a3a", "#c4dd8a"]], "curse": [0, 1, ["#3a2148", "#6b2f7d", "#17101e"]],
	"cure": [0, 1, ["#ffffff", "#9ff0b8", "#5fd98a"]], "heal": [0, 1, ["#ffffff", "#9ff0b8", "#5fd98a"]], "take_wounds": [1, 0, ["#d63a4a", "#8f1f2e", "#ff8a7a"]],
	"give_power": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]], "lend_power": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]], "boost_power": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]], "awaken": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]],
	"drain_life": [1, 0, ["#ff4a5a", "#c81e3a", "#ff8a7a"]], "revive": [0, 1, ["#fff6d0", "#ffd86a", "#ffffff"]], "rewind": [0, 1, ["#ffcf5a", "#7fd8ff", "#ffffff"]],
	"haste": [0, 1, ["#ffe06a", "#ffb03a"]], "teach": [0, 1, ["#f6ecd0", "#e4d3a4"]], "link": [0, 1, ["#bfe0ff", "#8fb8e8"]], "read_mind": [1, 0, ["#bfe0ff", "#e8f4ff", "#8fb8e8"]], "confess": [1, 0, ["#bfe0ff", "#e8f4ff"]],
	"control_mind": [0, 1, ["#c77dff", "#8f4fe0"]], "sleep": [0, 1, ["#8fa4ff", "#c3ceff", "#ffe9a8"]], "calm": [0, 1, ["#dff3ff", "#a9d8f5"]], "wipe_memory": [0, 1, ["#9aa4b0", "#c4ccd4"]], "false_memory": [0, 1, ["#ff9fd0", "#bfe0ff"]]}
## What the one who does it does with their body, for powers that have nothing to see but that. See Figure.SIGNS.
const SIGNS := {"hearing": "ear", "sight": "shade", "night_sight": "shade", "true_sight": "shade", "light": "raise", "darkness": "raise", "snow": "raise", "fog": "raise", "rain": "raise", "storm": "raise", "flood": "raise", "wall": "raise", "peace": "raise", "plants": "raise",
	"read_mind": "temple", "talk_mind": "temple", "see_future": "temple", "danger_sense": "temple", "sense_hurt": "temple", "dream": "temple", "recall": "temple", "link": "temple", "control_mind": "temple", "possess": "temple", "wipe_memory": "temple", "false_memory": "temple", "animals": "raise",
	"track": "touch", "see_past": "touch", "read_object": "touch", "find_metal": "touch", "ask_dead": "touch", "mend_thing": "touch", "slick": "touch", "make_thing": "reach", "change_past": "raise", "rewind": "reach",
	"heal": "reach", "cure": "reach", "revive": "reach", "take_wounds": "reach", "sickness": "reach", "curse": "reach", "sleep": "reach", "calm": "reach", "pull_metal": "reach", "disarm": "reach", "move_thing": "reach", "cut_power": "reach", "machine": "reach", "break_thing": "reach", "change_thing": "reach", "tunnel": "touch",
	"give_power": "reach", "lend_power": "reach", "boost_power": "reach", "awaken": "reach", "haste": "reach", "teach": "reach", "portal": "reach", "drain_life": "reach", "move_car": "reach", "rumor": "", "undying": "chest", "random_power": "raise", "confess": "temple"}
## The made-up powers have no effect names, so their verb says how it looks: the effect it is nearest to.
const VERBS := {"heal": "heal", "sense": "read_mind", "control": "control_mind", "lull": "sleep", "calm": "calm", "shield": "boost_power", "cloud": "fog", "copy": "read_mind"}
const SECONDS := 1.8
const AFAR := 25.0           # metres. Beyond this a stream would only be a line across the city

var show := PowerShow.new()
var _streams: Array = []     # [PowerStream, from, to, time gone]. from and to are Figures or places


func _ready() -> void: add_child(show)


func show_one(e: Dictionary, people: Dictionary) -> void:
	var a: Figure = people.get(e.who[0]) if not e.who.is_empty() else null
	var b: Figure = people.get(e.who[1]) if e.who.size() > 1 else null
	if a == null: return
	match e.kind:
		"healed_fast": _close_around(a, ["#d63a4a", "#e8a088", "#f4c8b0"], 70)
		"came_back": show.play("appear", a.position + Vector3.UP, 60.0)
		"mishap": a.play("hurt")
		"caught_it": _pass(b, a, PASSES.sickness[2])
		"uses_power":
			var what: String = e.d.effect
			_sign(a, what)
			if what in ["undying", "random_power"]: show.play("shine", _middle(a), 50.0, Vector3.ZERO, _middle.bind(a), ["#ffd86a", "#e0a030", "#fff6d0"])
			elif what == "make_thing": show.play("appear", a.position + a.basis.z * 0.6 + Vector3.UP * 1.3, 0.3 * e.d.strength)
			elif what == "mend_thing" and e.d.has("at"): _flow(a, _spot(e.d.at) + Vector3.UP * 0.7, ["#c8a878", "#a88458", "#e8d0a8"])
			if PASSES.has(what):
				var p: Array = PASSES[what]
				_pass([a, b][p[0]], [a, b][p[1]], p[2])
			elif what == "portal" and a.visible: show.resize_to(show.play("portal", a.position + a.basis.z * 0.9, 50.0, -a.basis.x), 0.8 + 0.004 * e.d.get("strength", 50))
			elif what in ["hide", "hide_others", "invisible"] and a.visible: show.play("vanish", a.position + Vector3.UP, e.d.get("strength", 50))


## Somebody used a power on something in the street or in a house, and `changes` says what it really did. If that is nothing, only they move.
func show_use(e: Dictionary, people: Dictionary) -> void:
	var a: Figure = people.get(e.who[0])
	if a == null: return
	var d: Dictionary = e.d
	var strong: float = d.look.strength if d.has("look") else 20.0 * d.fx.rank
	var what: String = d.look.did[0].effect if d.has("look") else VERBS.get(d.verb, "")
	var from := _spot(d.fx.from)
	_sign(a, what if what != "" else "move_thing")
	for c in d.changes:
		var b: Figure = people.get(c.get("person", c.get("from_person", -1)))
		if d.verb == "move" and d.target == "self":
			show.play("vanish", from + Vector3.UP, strong)
			show.play("appear", _spot(d.fx.to[0]) + Vector3.UP, strong)
		elif c.has("looks_like"): change_shape(a, Color(d.fx.color))
		elif c.has("item"): _snatch(b.position + Vector3.UP * 1.1 if b and b != a else from + a.basis.z * 2.0 + Vector3.UP * 0.8, a)
		elif c.has("place") and not d.fx.to.is_empty(): show.play("crackle" if d.target == "electricity" else "steel_hit", _spot(d.fx.to[0]) + Vector3.UP * 1.2, strong)
		elif b and d.verb == "break" and d.target == "people":
			b.play("hurt")
			show.play("cut_hit" if what == "wound" else "blow", b.position + Vector3.UP * 1.2, strong, b.position - a.position)
		elif b and b != a and PASSES.has(what):
			var p: Array = PASSES[what]
			_pass([a, b][p[0]], [a, b][p[1]], p[2])
		elif b == a and what in ["heal", "cure"]: show.play("coil", _middle(a), strong, Vector3.ZERO, _middle.bind(a), PowerShow.in_order(PASSES.heal[2]))


## Their first power, the moment it wakes: it goes round them once, in its own colour.
func wakes(who: Figure, colour: Color) -> void:
	who.act_out("chest", SECONDS)
	if who.visible: show.play("coil", _middle(who), 60.0, Vector3.ZERO, _middle.bind(who), [colour.to_html(false), colour.darkened(0.35).to_html(false), colour.lightened(0.5).to_html(false)])


func _sign(who: Figure, what: String) -> void:
	if SIGNS.get(what, "") != "": who.act_out(SIGNS[what], SECONDS)


## A small thing leaves its place and flies into their hand.
func _snatch(from: Vector3, who: Figure) -> void:
	if not who.visible or from.distance_to(who.position) > AFAR: return
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.13, 0.16)
	var thing := PowerShow.solid(box, Color("#6d7884"))
	show.fling(thing, from, who.position + who.basis.z * 0.5 + Vector3.UP * 1.3, 0.45, Vector3(4, 7, 0))


static func _spot(tile: Array) -> Vector3: return Vector3((tile[0] + 0.5) * PowerFx.TILE, 0, (tile[1] + 0.5) * PowerFx.TILE)


## Small pieces close around somebody and fall off again.
func _close_around(who: Figure, colours: Array, many: int) -> void:
	if who.visible: _streams.append([PowerStream.make(show, many, Vector3(0.09, 0.09, 0.05), colours, 0.2), who, who, 0.0])


## A shell of small pieces in their colour closes around them, turns, and falls away from somebody else.
func change_shape(who: Figure, colour: Color) -> void:
	if not who.visible: return
	show.play("appear", who.position + Vector3.UP, 45.0)
	var tints := [colour.to_html(false), colour.lightened(0.35).to_html(false), colour.darkened(0.3).to_html(false)]
	_streams.append([PowerStream.make(show, 120, Vector3(0.13, 0.17, 0.05), tints, 0.25), who, who, 0.0])


func _pass(from: Figure, to: Figure, colours: Array) -> void:
	if from == null or to == null or not from.visible or not to.visible or from.position.distance_to(to.position) > AFAR: return
	for q in [[from, to], [to, from]]:          # whoever does it turns to the other one
		if q[0]._move in Figure.SIGNS and q[0]._move_left > 0.0 and q[0]._gone >= 1.0: q[0].rotation.y = atan2(q[1].position.x - q[0].position.x, q[1].position.z - q[0].position.z)
	_flow(from, to, colours)


func _flow(from: Variant, to: Variant, colours: Array) -> void:
	var dark: bool = Color(colours[0]).get_luminance() < 0.05
	if dark:
		show.home("dark_comets", _chest(from), _chest(to), 50.0, PowerShow.in_order(colours))
		if to is Figure: show.play("dark_coil", _middle(to), 40.0, Vector3.ZERO, _middle.bind(to), PowerShow.in_order(colours))
	else: show.pass_over(_chest(from), _chest(to), 50.0, colours, _middle.bind(to) if to is Figure else Callable())


## Somebody can be gone from the street while something still turns around them.
static func _middle(x: Variant) -> Vector3: return x.position + Vector3.UP * 0.95 * x.scale.y if is_instance_valid(x) else Vector3.DOWN * 50.0


static func _chest(x: Variant) -> Vector3: return x if x is Vector3 else x.position + Vector3.UP * 1.25 * x.scale.y


static func _gone(x: Variant) -> bool: return x is not Vector3 and not is_instance_valid(x)


func tick(dt: float) -> void:
	show.tick(dt)
	for s in _streams.duplicate():
		s[3] += dt
		if s[3] >= SECONDS or _gone(s[1]) or _gone(s[2]):
			s[0].off()
			_streams.erase(s)
			continue
		var u: float = s[3] / SECONDS
		s[0].wrap(s[1].position, 1.85 * s[1].scale.y, smoothstep(0.0, 0.3, u), smoothstep(0.65, 1.0, u), dt)
