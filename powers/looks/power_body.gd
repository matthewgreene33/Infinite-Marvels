class_name PowerBody
extends RefCounted
## What a power makes of the body that has it: claws, a stone skin, spikes, bigger muscles.
## The pieces sit on the limbs and move with them, so it works in every pose and in a fall.
## Make one with on(), then call tick() after the Fighter is drawn. It grows out in about half a second.

const KINDS := {"claws": "claws", "sharp_body": "blade", "bones": "bone", "body_stone": "stone", "earth": "stone", "body_crystal": "crystal",
	"crystal": "crystal", "body_ice": "ice", "body_wood": "wood", "body_junk": "junk", "summon_armor": "suit", "metal_shape": "plate", "spikes": "spikes", "like_hedgehog": "spikes",
	"adapt": "hide", "alien_body": "alien", "tough": "thick", "cocoon": "silk", "sword_master": "sword", "many_heads": "heads",
	"muscles": "muscle", "angry_strength": "rage", "burning_body": "flame", "power_form": "form", "body_guns": "cannon"}

## Plates that cover the body: their colours, how far they stick out, how uneven they are, and what they are made of.
const PLATES := {
	"stone": [["#8d8a84", "#77746f", "#a19d94", "#6a6864"], 0.07, 0.3, Mesher.GRAIN],
	"crystal": [["#49c8e8", "#8fe8ff", "#2f9fd4", "#c9f7ff"], 0.06, 0.55, Mesher.PLAIN],
	"ice": [["#bfe6f7", "#e6f7ff", "#93cdea", "#d2effb"], 0.06, 0.4, Mesher.PLAIN],
	"wood": [["#7a5533", "#66452a", "#8c653f", "#5a3c24"], 0.05, 0.16, Mesher.BOARDS],
	"junk": [["#9a5a34", "#7f8a92", "#c9a23a", "#5b6670", "#4f7f73"], 0.06, 0.35, Mesher.PLAIN],
	"plate": [["#aab6c1", "#8794a0", "#c4ced6", "#97a4b0"], 0.045, 0.12, Mesher.PLAIN],
	"hide": [["#7a6a8a", "#8a7a9c", "#6a5a78", "#5a8a8a"], 0.05, 0.3, Mesher.PLAIN],
	"alien": [["#5ab890", "#74d0a8", "#489a78", "#3a7f8a"], 0.03, 0.1, Mesher.PLAIN],
	"thick": [["#c9946a", "#b98458", "#d6a47c", "#a87650"], 0.035, 0.12, Mesher.PLAIN],
	"silk": [["#f4f0e4", "#e6e0ce", "#ffffff", "#d8d0ba"], 0.06, 0.25, Mesher.PLAIN],
	"suit": [["#2f5fd0", "#e9eef5", "#2a53b5", "#e9eef5"], 0.035, 0.0, Mesher.PLAIN]}

## Bodies that are made of something. See body_skin.gdshader for a, b, glow, holes, edge, grain, flow and sway. sheds: [how, how many, box, colours, glow].
const MADE := {
	"body_fire": {"a": "#ffa81c", "b": "#ff3a08", "glow": 1.1, "holes": 0.12, "grain": 9.0, "flow": Vector3(0, -1.6, 0), "sway": 0.02, "sheds": ["rise", 44, Vector3(0.11, 0.16, 0.11), ["#ffe36a", "#ff9a2a", "#ff4a12"], 0.6]},
	"body_water": {"a": "#7fd8ff", "b": "#2f86d8", "glow": 0.25, "edge": 1.1, "grain": 4.0, "flow": Vector3(0, 1.1, 0), "sway": 0.035, "sheds": ["drip", 34, Vector3(0.07, 0.1, 0.07), ["#9fe4ff", "#4aa8ee"], 0.0, true]},
	"body_sand": {"a": "#e8cf98", "b": "#c49f62", "holes": 0.08, "grain": 26.0, "flow": Vector3(0, 0.5, 0), "sheds": ["fall", 60, Vector3(0.05, 0.05, 0.05), ["#e8cf98", "#c9a76a"], 0.0]},
	"body_smoke": {"a": "#8f939c", "b": "#5d616b", "holes": 0.2, "edge": 0.25, "grain": 6.0, "flow": Vector3(0.2, -0.7, 0), "sway": 0.05, "sheds": ["rise", 40, Vector3(0.36, 0.34, 0.36), ["#8f939c", "#70747e", "#a7abb3"], 0.0, true]},
	"body_lightning": {"a": "#a8d8ff", "b": "#1f6cff", "glow": 0.75, "holes": 0.14, "edge": 0.7, "grain": 8.0, "flow": Vector3(3.0, 5.0, 2.0), "arcs": true},
	"body_shadow": {"a": "#1d1728", "b": "#08060d", "holes": 0.12, "edge": 0.35, "grain": 8.0, "flow": Vector3(0.3, -0.5, 0.2), "sway": 0.04, "sheds": ["rise", 34, Vector3(0.12, 0.2, 0.12), ["#1d1728", "#2c2340"], 0.0]},
	"body_paper": {"a": "#fbf6e6", "b": "#ddd3b8", "grain": 5.0, "sheds": ["fly", 26, Vector3(0.16, 0.22, 0.01), ["#fbf6e6", "#efe6cc"], 0.0]},
	"body_digital": {"a": "#7dffb0", "b": "#0c5a38", "glow": 1.0, "holes": 0.2, "edge": 0.8, "grain": 13.0, "flow": Vector3(0, 1.0, 0), "sheds": ["rise", 34, Vector3(0.07, 0.07, 0.07), ["#7dffb0", "#2fd07a"], 0.4]},
	"body_swarm": {"a": "#2a2420", "b": "#8a6618", "holes": 0.42, "grain": 17.0, "flow": Vector3(0.6, 0.9, -0.5), "sheds": ["buzz", 90, Vector3(0.055, 0.04, 0.07), ["#2a2420", "#f2c230"], 0.0]},
	"ghost": {"a": "#d4e8ff", "b": "#8fb0d8", "glow": 0.45, "holes": 0.34, "edge": 1.3, "grain": 15.0, "flow": Vector3(0, -0.4, 0), "sway": 0.05},
	"phase": {"a": "#8fd0ff", "b": "#5a86d8", "glow": 0.3, "holes": 0.4, "edge": 1.2, "grain": 19.0, "flow": Vector3(0, -0.3, 0), "part": 0.7},
	"density": {"a": "#b8c4d4", "b": "#8a97aa", "holes": 0.4, "edge": 0.6, "grain": 19.0, "flow": Vector3(0, -0.3, 0), "part": 0.6},
	"slime": {"a": "#a2ec5e", "b": "#5fb52a", "glow": 0.2, "edge": 0.9, "grain": 3.0, "flow": Vector3(0, 0.5, 0), "sway": 0.03, "sheds": ["drip", 22, Vector3(0.09, 0.13, 0.09), ["#8fe04a", "#6cc22e"], 0.0, true]},
	"star_power": {"a": "#fff2b0", "b": "#ff9a2a", "glow": 0.9, "edge": 1.0, "grain": 7.0, "flow": Vector3(0.3, -0.8, 0.2), "sheds": ["rise", 30, Vector3(0.06, 0.06, 0.06), ["#fff2b0", "#ffc04a"], 0.4]},
	"all_elements": {"a": "#ff8a3a", "b": "#3a9ae0", "glow": 0.4, "edge": 0.5, "grain": 4.0, "flow": Vector3(0.4, -0.6, 0.3), "sheds": ["rise", 40, Vector3(0.1, 0.1, 0.1), ["#ff8a3a", "#4ab0ff", "#8a7a66", "#e8f4ff"], 0.1]},
	"genie": {"a": "#6ad0ff", "b": "#2f6ad0", "glow": 0.3, "edge": 0.8, "grain": 6.0, "flow": Vector3(0.3, -0.9, 0), "sway": 0.04, "sheds": ["rise", 36, Vector3(0.2, 0.2, 0.2), ["#6ad0ff", "#a8e8ff", "#3a80e0"], 0.0, true]},
	"undead": {"a": "#8fa88a", "b": "#5a6a58", "grain": 7.0, "edge": 0.2, "sheds": ["fall", 14, Vector3(0.05, 0.05, 0.05), ["#5a6a58", "#4a4238"], 0.0]},
	"godlike": {"a": "#fff0b8", "b": "#e8b030", "glow": 0.6, "edge": 1.2, "grain": 5.0, "flow": Vector3(0, -0.5, 0), "part": 0.6},
	"void": {"a": "#2a1640", "b": "#050308", "edge": 1.6, "grain": 6.0, "flow": Vector3(0.6, 0.6, 0.6)}}

const LIMBS := [[Fighter.SH_L, Fighter.EL_L], [Fighter.SH_R, Fighter.EL_R], [Fighter.EL_L, Fighter.HA_L], [Fighter.EL_R, Fighter.HA_R],
	[Fighter.HIP_L, Fighter.KN_L], [Fighter.HIP_R, Fighter.KN_R], [Fighter.KN_L, Fighter.FT_L], [Fighter.KN_R, Fighter.FT_R]]

var kind: String
var strength: float
var show: PowerShow
var who: Fighter
var grown := 0.0
var _pieces: Array = []      # [holder in Fighter._parts, the mesh in it, seconds it starts late, how it moves by itself]
var _clock := 0.0
var _flames := 0.0
var _beast := {}             # the parts of an animal, from Beasts
var _made := {}              # what it is made of, from MADE
var _motes: PowerStream
var _splash: PowerStream
var _through := 9.0          # seconds since something went through it
var _where := Vector3.ZERO
var _way := Vector3.ZERO
var _dice := RandomNumberGenerator.new()


static func has_look(power: String) -> bool: return KINDS.has(power) or Beasts.KINDS.has(power) or Beasts.CALLED.has(power) or MADE.has(power)


static func on(power: String, how_strong: float, with: PowerShow, fighter: Fighter) -> PowerBody:
	if not has_look(power): return null
	var b := PowerBody.new()
	b.kind = KINDS.get(power, "beast" if Beasts.KINDS.has(power) or Beasts.CALLED.has(power) else "made")
	b._made = MADE.get(power, {})
	b._beast = Beasts.KINDS.get(power, Beasts.CALLED.get(power, {}))
	b.strength = how_strong
	b.show = with
	b.who = fighter
	b._dice.seed = 5
	b._build()
	return b


## How far things stick out at this strength.
func size() -> float: return 0.55 + 0.45 * PowerShow.size(strength)


func _build() -> void:
	var k := size()
	match kind:
		"claws":
			for hand in 2: _add(Fighter.EL_L + hand, Fighter.HA_L + hand, "hand", _claws(k))
		"blade": _add(Fighter.EL_R, Fighter.HA_R, "hand", _blade(1.0 * k, 0.2 * k, Color("#c9d4de"), false))
		"bone":
			for hand in 2: _add(Fighter.EL_L + hand, Fighter.HA_L + hand, "hand", _blade(0.66 * k, 0.15 * k, Color("#efe6cf"), true))
		"heads": _more_heads(k)
		"sword": _add(Fighter.EL_R, Fighter.HA_R, "hand", _sword(k))
		"spikes": _spikes(k)
		"cannon": _add(Fighter.EL_R, Fighter.HA_R, "hand", _cannon(k))
	if PLATES.has(kind): _plates(PLATES[kind], k)
	if kind == "beast": _animal(_beast, k)
	if kind == "made": _become(k)


## `moves` is a small motion of its own: [axis, how far in radians, how fast, where in the swing it starts].
func _add(from: int, to: int, seat: String, g: Mesher, late := 0.0, at := Vector3.ZERO, moves := []) -> void:
	if g.v.is_empty(): return
	var holder := Node3D.new()
	who.add_child(holder)
	var mi := g.instance(holder, "Worn")
	mi.scale = Vector3.ONE * 0.001
	mi.position = at
	who._parts.append([holder, from, to, seat])
	_pieces.append([holder, mi, late, moves])


## Takes it all off again.
func off() -> void:
	for p in _pieces:
		who._parts = who._parts.filter(func(q): return q[0] != p[0])
		p[0].queue_free()
	_pieces.clear()
	if _motes: _motes.off()
	if _splash: _splash.off()
	if kind == "made":
		show.skin(who).set_shader_parameter("made", 0.0)
		show.skin(who).set_shader_parameter("hole", 0.0)
	if kind in ["rage", "flame", "form"]: show.skin(who).set_shader_parameter("held", 0.0)


func tick(dt: float) -> void:
	_clock += dt
	grown = minf(grown + dt * 1.6, 1.0)
	for p in _pieces:
		var u := clampf((grown * 1.4 - p[2]) / 0.4, 0.0, 1.0)
		if not p[3].is_empty(): p[1].basis = Basis(p[3][0], sin(_clock * p[3][2] + p[3][3]) * p[3][1])
		p[1].scale = Vector3.ONE * maxf(1.0 - pow(1.0 - u, 3.0) + 0.18 * sin(u * PI), 0.001)
	match kind:
		"muscle": _bulk(1.0 + 0.85 * k_bulk())
		"beast":
			if _beast.has("bulk"): _bulk(1.0 + _beast.bulk * k_bulk())
		"made": _stream(dt)
		"rage":
			_bulk(1.0 + 0.7 * k_bulk())
			_aura(Color("#ff3a24"), 0.35 + 0.12 * sin(_clock * 11.0))
		"form":
			_bulk(1.0 + 0.2 * k_bulk())
			_aura(Color("#ffd23a"), 0.7 + 0.15 * sin(_clock * 17.0))
			_rising("aura", 1.9, dt)
		"flame":
			_aura(Color("#ff7a1c"), 0.8 + 0.2 * sin(_clock * 13.0))
			_rising("burning", 1.9, dt)


## Shrinks everything that grew, for a power that is leaving them. 1 is all there, 0 gone.
func fade(left: float) -> void: grown = clampf(left, 0.0, 1.0) * 0.98 - 0.0001


func k_bulk() -> float: return grown * size()


## Arms, chest and thighs get thicker, never longer.
func _bulk(by: float) -> void:
	for p in who._parts:
		if p[0] is not MeshInstance3D or p[3] in ["head", "foot"] or p[3].begins_with("cape") or p[1] in [Fighter.KN_L, Fighter.KN_R]: continue
		var more := by if p[3] != "torso" else lerpf(1.0, by, 0.5)
		p[0].global_transform.basis = p[0].global_transform.basis.orthonormalized() * Basis.from_scale(Vector3(more, 1.0 if p[3] != "hand" else more, more))


func _aura(colour: Color, how: float) -> void:
	var m := show.skin(who)
	m.set_shader_parameter("held_colour", colour)
	m.set_shader_parameter("held", how * grown)


## Flames last about two seconds, so new ones start before the old ones are gone. One big one, and small ones on the limbs.
func _rising(effect: String, every: float, dt: float) -> void:
	_flames -= dt
	if _flames > 0.0: return
	_flames = every
	show.play(effect, who.middle(), strength, Vector3.ZERO, who.middle)
	for point in [Fighter.HA_L, Fighter.HA_R, Fighter.EL_L, Fighter.EL_R, Fighter.HEAD, Fighter.CHEST, Fighter.KN_L, Fighter.KN_R]:
		var at := func() -> Vector3: return who.pts[point]
		show.play("lick" if effect == "burning" else "aura_lick", at.call(), strength * 0.35, Vector3.ZERO, at)


# --- bodies made of something ---

func _become(k: float) -> void:
	var m := show.skin(who)
	m.set_shader_parameter("made_a", Color(_made.a))
	m.set_shader_parameter("made_b", Color(_made.b))
	for key in ["glow", "holes", "edge", "grain", "sway"]: m.set_shader_parameter("made_" + key, _made.get(key, 0.0))
	m.set_shader_parameter("made_flow", _made.flow if _made.has("flow") else Vector3.ZERO)
	var box := Vector3.ONE * 0.09
	var colours := [_made.a, _made.b]
	if _made.has("sheds"):
		var d: Array = _made.sheds
		box = d[2]
		colours = d[3]
		_motes = PowerStream.make(show, int(d[1] * (0.6 + 0.4 * k)), d[2] * (0.75 + 0.25 * k), d[3], d[4], d.size() > 5)
	_splash = PowerStream.make(show, 40, box * 1.2, colours, 0.4 if _made.get("glow", 0.0) > 0.9 else 0.0, _made.has("sheds") and _made.sheds.size() > 5)


## Something went through it here: it opens, splashes out behind and closes again.
func through(at: Vector3, way: Vector3) -> void:
	_through = 0.0
	_where = at
	_way = way


func _stream(dt: float) -> void:
	var m := show.skin(who)
	m.set_shader_parameter("clock", _clock)
	m.set_shader_parameter("made", grown * _made.get("part", 1.0))
	if _motes: _motes.shed(who, _made.sheds[0], grown, dt)
	if _made.has("arcs"):
		_flames -= dt
		if _flames <= 0.0:
			_flames = 0.16
			var one: Array = LIMBS[_dice.randi() % 8]
			show.between("arc", who.pts[one[1]], who.pts[LIMBS[_dice.randi() % 8][0]] + Vector3(_dice.randf_range(-0.4, 0.4), 0.2, _dice.randf_range(-0.4, 0.4)), strength * 0.3)
	_through += dt
	if _through < 0.75:
		var u := _through / 0.7
		m.set_shader_parameter("hole_at", _where)
		m.set_shader_parameter("hole", 0.24 * sin(minf(u, 1.0) * PI))
		_splash.burst(_where, _way, minf(u, 1.0))
	elif _through < 1.0: m.set_shader_parameter("hole", 0.0)


## Puts an animal together from its parts.
func _animal(d: Dictionary, k: float) -> void:
	var out := 0.0
	if d.has("hide"):
		out = d.hide[1] * k
		_plates([d.hide[0], d.hide[1], maxf(d.hide[2], 0.01), Mesher.PLAIN], k)
	if d.has("stripes"):
		var g := Mesher.new()
		for i in 5: g.box(Vector3(0, 0.22 - i * 0.12, 0), Vector3(0.62, 0.125, 0.4), Color(d.stripes[i % 2]), Mesher.PLAIN, 0.0, true)
		_add(Fighter.PELVIS, Fighter.CHEST, "torso", g)
	_add(Fighter.CHEST, Fighter.HEAD, "head", Beasts.head(d, k, out), 0.7)
	_add(Fighter.PELVIS, Fighter.CHEST, "torso", Beasts.back(d, k, out), 0.4)
	if d.has("tail"): _add(Fighter.PELVIS, Fighter.CHEST, "torso", Beasts.tail(d.tail, k), 0.5, Vector3(0, -0.3, -0.1 - out), [Vector3.UP, 0.22, 3.1, 0.0])
	if d.has("cape"): _add(Fighter.PELVIS, Fighter.CHEST, "torso", Beasts.cape(d.cape, k), 0.3, Vector3(0, 0.27, -0.2), [Vector3.RIGHT, 0.12, 2.4, 0.0])
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		if d.has("wings"): _add(Fighter.PELVIS, Fighter.CHEST, "torso", Beasts.wing(d.wings, side, k), 0.4, Vector3(side * 0.09, 0.14, -0.16 - out), [Vector3.UP, 0.3 * side, 3.6 if d.wings[2] != "clear" else 40.0, 0.0])
		if d.has("arms"):
			for n in int(d.arms[3] / 2.0):
				var look: Array = d.arms.duplicate()
				if look[0] == "skin":
					var c := who.colours
					look[0] = "#" + c.skin.to_html(false)
					look[1] = "#" + c.coat.darkened(0.14).to_html(false)
				var at := Vector3(side * 0.12, 0.12 - n * 0.24, -0.15 - out) if look[2] != "arm" else Vector3(side * 0.24, -0.06, 0.02)
				_add(Fighter.PELVIS, Fighter.CHEST, "torso", Beasts.arm(look, n, side, k), 0.3 + 0.2 * n, at, [Vector3(0.4, 1, 0.3).normalized(), 0.16, 2.6, n * 1.3 + i * 2.0])
		if d.has("pincers"): _add(Fighter.EL_L + i, Fighter.HA_L + i, "hand", Beasts.pincer(Color(d.pincers), k), 0.8)
		if d.has("scythes"): _add(Fighter.EL_L + i, Fighter.HA_L + i, "hand", Beasts.scythe(Color(d.scythes), k), 0.8)
		if d.has("claws"): _add(Fighter.EL_L + i, Fighter.HA_L + i, "hand", _claws(k * d.claws), 0.9)


# --- shapes. A limb's y runs from its end back to its start, and z is forward ---

func _claws(k: float) -> Mesher:
	var g := Mesher.new()
	for i in 3:
		var x := (i - 1) * 0.062
		g.xf = Transform3D(Basis(Vector3.BACK, (i - 1) * 0.12), Vector3(x, -0.07, 0.06))
		var at := Vector3.ZERO
		var lean := 0.0
		for j in 4:
			var long := 0.15 * k
			var wide := 0.036 * (1.0 - j * 0.24)
			lean += 0.17
			var way := Vector3(0, -cos(lean), -sin(lean))
			g.box(at + way * long * 0.5, Vector3(wide * 0.7, long * 1.1, wide * 1.7), Color("#eef3f7") if i != 1 else Color("#d7e0e8"), Mesher.PLAIN, 0.0, true, Basis(Vector3.RIGHT, lean))
			at += way * long
	g.xf = Transform3D.IDENTITY
	return g


## The forearm opened up into a gun barrel.
func _cannon(k: float) -> Mesher:
	var g := Mesher.new()
	var down := Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
	g.xf = down
	g.drum(Vector3(0, -0.24, 0), 0.15 * k, 0.17 * k, 0.26, 8, Color("#3c444e"))
	g.drum(Vector3(0, 0.02, 0), 0.12 * k, 0.12 * k, 0.3 * k, 8, Color("#6d7884"))
	g.drum(Vector3(0, 0.02 + 0.3 * k, 0), 0.16 * k, 0.16 * k, 0.1, 8, Color("#2a3038"))
	g.drum(Vector3(0, 0.125 + 0.3 * k, 0), 0.09 * k, 0.09 * k, 0.012, 8, Color("#ffb347"), Mesher.GLOW)
	g.box(Vector3(0, -0.02, 0.14 * k), Vector3(0.05, 0.22, 0.06), Color("#ffb347"), Mesher.GLOW, 0.0, true)
	g.xf = Transform3D.IDENTITY
	return g


## Another head on each shoulder, with the same face, looking a little to its own side.
func _more_heads(k: float) -> void:
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var g := Mesher.new()
		var big := 0.66 + 0.16 * k
		g.box(Vector3(-side * 0.09, -0.24, 0) * big, Vector3(0.13, 0.34, 0.13) * big, who.colours.skin.darkened(0.12), Mesher.PLAIN, 0.0, true, Basis(Vector3.BACK, -side * 0.5))
		g.box(Vector3.ZERO, Vector3(0.32, 0.32, 0.32) * big, who.colours.skin, Mesher.PLAIN, 0.0, true)
		g.box(Vector3(0, 0.15, -0.03) * big, Vector3(0.35, 0.11, 0.35) * big, who.colours.hair, Mesher.PLAIN, 0.0, true)
		for eye in [-0.07, 0.07]: g.box(Vector3(eye, 0.0, 0.165) * big, Vector3(0.04, 0.05, 0.01) * big, Color("#201a1c"), Mesher.PLAIN, 0.0, true)
		_add(Fighter.PELVIS, Fighter.CHEST, "torso", g, 0.2, Vector3(side * 0.47, 0.5, 0.04), [Vector3(0.2, 1, 0).normalized(), 0.3, 2.3, i * 1.7])


## A long sword held in the fist.
func _sword(k: float) -> Mesher:
	var g := Mesher.new()
	var steel := Color("#dfe8f0")
	g.box(Vector3(0, -0.02, 0.0), Vector3(0.045, 0.05, 0.26), Color("#5a3a24"), Mesher.PLAIN, 0.0, true)
	g.box(Vector3(0, -0.02, 0.15), Vector3(0.05, 0.24, 0.045), Color("#c9a03a"), Mesher.PLAIN, 0.0, true)
	g.box(Vector3(0, -0.02, 0.17 + 0.36 * k), Vector3(0.022, 0.085, 0.72 * k), steel, Mesher.PLAIN, 0.0, true)
	g.box(Vector3(0, -0.02, 0.17 + 0.76 * k), Vector3(0.02, 0.05, 0.1 * k), steel.darkened(0.1), Mesher.PLAIN, 0.0, true)
	return g


## A blade that the forearm turned into. Bone ones have teeth along the back.
func _blade(long: float, wide: float, colour: Color, teeth: bool) -> Mesher:
	var g := Mesher.new()
	g.box(Vector3(0, 0.05, 0), Vector3(0.2, 0.3, 0.22), colour.darkened(0.25), Mesher.PLAIN, 0.0, true)
	var tip := Vector3(0, -long, 0.12 * wide)
	var back := Vector3(0, -0.02, -wide * 0.45)
	var edge := Vector3(0, -0.02, wide * 0.6)
	var belly := Vector3(0, -long * 0.7, wide * 0.72)
	var spine := Vector3(0, -long * 0.72, -wide * 0.3)
	for side in [-1.0, 1.0]:
		var ridge := Vector3(side * 0.035, -0.02, -wide * 0.05)
		var ridge2 := Vector3(side * 0.028, -long * 0.72, wide * 0.05)
		var out := Vector3(side, 0, 0)
		g.quad(ridge, ridge2, spine, back, colour.darkened(0.12), out)
		g.quad(ridge, ridge2, belly, edge, colour.lightened(0.35), out)
		g.tri(ridge2, tip, spine, colour.darkened(0.12), Mesher.PLAIN, 0.0, out)
		g.tri(ridge2, tip, belly, colour.lightened(0.35), Mesher.PLAIN, 0.0, out)
	if teeth:
		for i in 4:
			g.xf = Transform3D(Basis(Vector3.RIGHT, -2.0), Vector3(0, -long * (0.12 + 0.19 * i), -wide * 0.35))
			g.drum(Vector3.ZERO, 0.035, 0.0, 0.13, 4, colour.darkened(0.08))
		g.xf = Transform3D.IDENTITY
	return g


## Slabs over every limb and the chest, thicker the stronger they are, and heavy fists.
func _plates(look: Array, k: float) -> void:
	var out: float = look[1] * k
	var rough: float = look[2]
	var slab := func(g: Mesher, at: Vector3, box: Vector3, turn_most: float) -> void:
		var turn := Basis.from_euler(Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1)) * turn_most * rough)
		g.box(at, box, Color(look[0][_dice.randi() % look[0].size()] if rough > 0.0 else look[0][0 if g.v.is_empty() else 1]), look[3], _dice.randf(), true, turn)
	for i in LIMBS.size():
		var g := Mesher.new()
		var fat := Vector2(0.17, 0.19) if i < 4 else Vector2(0.22, 0.25) if i < 6 else Vector2(0.19, 0.22)
		for j in 2: slab.call(g, Vector3(0, 0.09 - 0.18 * j, 0), Vector3(fat.x + out * 2.0 * _dice.randf_range(0.8, 1.25), 0.2, fat.y + out * 2.0 * _dice.randf_range(0.8, 1.25)), 0.5)
		if i < 2: slab.call(g, Vector3(0, 0.17, 0), Vector3(0.24, 0.17, 0.27) + Vector3.ONE * out * 1.6, 0.8)
		_add(LIMBS[i][0], LIMBS[i][1], "", g, 0.35 if i < 2 or i in [4, 5] else 0.6)
	for hand in 2:
		var g := Mesher.new()
		slab.call(g, Vector3.ZERO, Vector3(0.2, 0.2, 0.21) + Vector3.ONE * out * (2.6 if rough > 0.0 else 1.6), 0.4)
		if rough > 0.0: slab.call(g, Vector3(0, -0.08, 0.05), Vector3(0.18, 0.12, 0.18) + Vector3.ONE * out, 0.8)
		_add(Fighter.EL_L + hand, Fighter.HA_L + hand, "hand", g, 0.8)
	var body := Mesher.new()
	if rough > 0.0:
		for x in [-1, 1]:
			for y in 3: slab.call(body, Vector3(x * 0.135, 0.17 - y * 0.18, 0.0), Vector3(0.29 + out, 0.2, 0.34 + out * 2.0 * _dice.randf_range(0.8, 1.3)), 0.4)
	else:
		body.box(Vector3(0, 0.05, 0), Vector3(0.62, 0.42, 0.4), Color(look[0][0]), look[3], 0.0, true)
		body.box(Vector3(0, 0.12, 0.205), Vector3(0.44, 0.2, 0.05), Color(look[0][1]), look[3], 0.0, true)
		body.box(Vector3(0, 0.12, 0.235), Vector3(0.13, 0.13, 0.04), Color("#8ff0ff"), Mesher.GLOW, 0.0, true)
		body.box(Vector3(0, -0.25, 0), Vector3(0.52, 0.2, 0.36), Color(look[0][1]), look[3], 0.0, true)
	_add(Fighter.PELVIS, Fighter.CHEST, "torso", body)
	var head := Mesher.new()
	if rough > 0.0:      # the face stays free, so it is still somebody
		slab.call(head, Vector3(0, 0.23, -0.01), Vector3(0.44, 0.14, 0.44) + Vector3.ONE * out, 0.3)
		slab.call(head, Vector3(0, 0.0, -0.17), Vector3(0.42, 0.4, 0.12) + Vector3.ONE * out, 0.2)
		for x in [-1, 1]: slab.call(head, Vector3(x * 0.2, -0.04, 0.0), Vector3(0.07 + out, 0.32, 0.34), 0.2)
		slab.call(head, Vector3(0, -0.17, 0.12), Vector3(0.34, 0.1, 0.18) + Vector3.ONE * out * 0.5, 0.2)
	else:
		head.box(Vector3(0, 0.03, 0), Vector3(0.45, 0.5, 0.45), Color(look[0][0]), look[3], 0.0, true)
		head.box(Vector3(0, -0.12, 0.22), Vector3(0.3, 0.16, 0.05), Color(look[0][1]), look[3], 0.0, true)
		head.box(Vector3(0, 0.05, 0.225), Vector3(0.34, 0.08, 0.04), Color("#8ff0ff"), Mesher.GLOW, 0.0, true)
	_add(Fighter.CHEST, Fighter.HEAD, "head", head, 0.9)


## Quills on the back, the shoulders and the arms.
func _spikes(k: float) -> void:
	var one := func(g: Mesher, at: Vector3, way: Vector3, long: float) -> void:
		var y := way.normalized()
		var x := y.cross(Vector3(0.31, 0.2, 0.9)).normalized()
		g.xf = Transform3D(Basis(x, y, x.cross(y)), at)
		g.drum(Vector3.ZERO, 0.04 * k, 0.0, long * k, 5, Color("#3b3330") if _dice.randf() < 0.5 else Color("#e8dcc4"))
		g.xf = Transform3D.IDENTITY
	var body := Mesher.new()
	for y in 4:
		for x in 4: one.call(body, Vector3((x - 1.5) * 0.14, 0.2 - y * 0.13, -0.15), Vector3((x - 1.5) * 0.35, 0.35 + _dice.randf() * 0.3, -1.0), _dice.randf_range(0.3, 0.46))
	_add(Fighter.PELVIS, Fighter.CHEST, "torso", body)
	for i in 4:
		var g := Mesher.new()
		var side := 1.0 if i % 2 == 0 else -1.0
		for j in 4: one.call(g, Vector3(side * 0.06, 0.13 - j * 0.085, -0.02), Vector3(side * 1.0, 0.35, -0.5 + _dice.randf() * 0.5), _dice.randf_range(0.2, 0.32))
		_add(LIMBS[i][0], LIMBS[i][1], "", g, 0.3 + 0.2 * (i / 2))
	var head := Mesher.new()
	for y in 3:
		for x in 3: one.call(head, Vector3((x - 1) * 0.13, 0.24 - y * 0.12, -0.12 - y * 0.05), Vector3((x - 1) * 0.3, 0.9 - y * 0.45, -0.8), _dice.randf_range(0.24, 0.36))
	_add(Fighter.CHEST, Fighter.HEAD, "head", head, 0.5)
