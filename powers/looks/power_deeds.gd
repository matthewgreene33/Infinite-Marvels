class_name PowerDeeds
extends Node3D
## What cataloged powers do between people outside a fight, drawn on their Figures in the street.
## Only what the event says happened: something passes from one to the other, or somebody vanishes or comes back.

const KINDS := ["uses_power", "came_back", "caught_it", "mishap", "well_again"]
## [who it leaves, who it goes to, colours]: 0 is the one who does it, 1 the other.
const PASSES := {"possess": [0, 1, ["#c9a8ff", "#8f6ae0", "#efe2ff"]], "sickness": [0, 1, ["#9cc75a", "#6f9a3a", "#c4dd8a"]], "curse": [0, 1, ["#3a2148", "#6b2f7d", "#17101e"]],
	"cure": [0, 1, ["#ffffff", "#9ff0b8", "#5fd98a"]], "heal": [0, 1, ["#ffffff", "#9ff0b8", "#5fd98a"]], "take_wounds": [1, 0, ["#d63a4a", "#8f1f2e", "#ff8a7a"]],
	"give_power": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]], "lend_power": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]], "boost_power": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]], "awaken": [0, 1, ["#ffd23a", "#fff0a8", "#ffb12a"]],
	"drain_life": [1, 0, ["#ff4a5a", "#c81e3a", "#ff8a7a"]]}
const SECONDS := 1.8
const AFAR := 25.0           # metres. Beyond this a stream would only be a line across the city

var show := PowerShow.new()
var _streams: Array = []     # [PowerStream, from Figure, to Figure, time gone]


func _ready() -> void: add_child(show)


func show_one(e: Dictionary, people: Dictionary) -> void:
	var a: Figure = people.get(e.who[0]) if not e.who.is_empty() else null
	var b: Figure = people.get(e.who[1]) if e.who.size() > 1 else null
	if a == null: return
	match e.kind:
		"came_back": show.play("appear", a.position + Vector3.UP, 60.0)
		"mishap": a.play("hurt")
		"caught_it": _pass(b, a, PASSES.sickness[2])
		"well_again": pass
		"uses_power":
			var what: String = e.d.effect
			if PASSES.has(what):
				var p: Array = PASSES[what]
				_pass([a, b][p[0]], [a, b][p[1]], p[2])
			elif what in ["hide", "hide_others", "portal", "invisible"] and a.visible: show.play("vanish", a.position + Vector3.UP, e.d.get("strength", 50))


## A shell of small pieces in their colour closes around them, turns, and falls away from somebody else.
func change_shape(who: Figure, colour: Color) -> void:
	if not who.visible: return
	show.play("appear", who.position + Vector3.UP, 45.0)
	var tints := [colour.to_html(false), colour.lightened(0.35).to_html(false), colour.darkened(0.3).to_html(false)]
	_streams.append([PowerStream.make(show, 120, Vector3(0.13, 0.17, 0.05), tints, 0.25), who, who, 0.0])


func _pass(from: Figure, to: Figure, colours: Array) -> void:
	if from == null or to == null or not from.visible or not to.visible or from.position.distance_to(to.position) > AFAR: return
	_streams.append([PowerStream.make(show, 40, Vector3.ONE * 0.1, colours, 0.35), from, to, 0.0])


func tick(dt: float) -> void:
	show.tick(dt)
	for s in _streams.duplicate():
		s[3] += dt
		if s[3] >= SECONDS or not is_instance_valid(s[1]) or not is_instance_valid(s[2]):
			s[0].off()
			_streams.erase(s)
			continue
		if s[1] == s[2]:
			var u: float = s[3] / SECONDS
			s[0].wrap(s[1].position, 1.85 * s[1].scale.y, smoothstep(0.0, 0.3, u), smoothstep(0.65, 1.0, u), dt)
			continue
		s[0].flow(s[1].position + Vector3.UP * 1.25 * s[1].scale.y, s[2].position + Vector3.UP * 1.25 * s[2].scale.y, minf(s[3] * 5.0, 1.0) * clampf((SECONDS - s[3]) * 3.0, 0.0, 1.0), dt)
