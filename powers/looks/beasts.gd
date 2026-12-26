class_name Beasts
extends RefCounted
## The animals and monsters somebody can take after, put together from shared parts: a hide, ears, a snout, a tail, wings.
## PowerBody puts the parts on. x is to their left, y up and z forward, from the middle of the chest or of the head.

## What each one has. hide: [colours, thickness, unevenness, face free]. The other lists start with a colour.
## Animals that no power turns somebody into, but that one can call up.
const CALLED := {"rat": {"hide": [["#6f6a68", "#827c79", "#5d5856"], 0.05, 0.3], "ears": ["#d9a0a0", "round", 0.17], "snout": ["#827c79", 0.28, 0.13], "tail": ["#d9a0a0", 1.4, 0.05, "down"], "claws": 0.3}}
const KINDS := {
	"like_bear": {"hide": [["#5d3d26", "#6b472d", "#52351f"], 0.075, 0.3], "ears": ["#5d3d26", "round", 0.13], "snout": ["#9a7450", 0.16, 0.2], "claws": 0.5},
	"like_dog": {"hide": [["#7b7f86", "#6a6e76", "#8d9198"], 0.045, 0.3], "ears": ["#6a6e76", "point", 0.2], "snout": ["#8d9198", 0.26, 0.15], "tail": ["#7b7f86", 0.75, 0.13, "up"]},
	"werewolf": {"hide": [["#4a4038", "#5a4d42", "#3c342e"], 0.07, 0.4], "ears": ["#3c342e", "point", 0.24], "snout": ["#5a4d42", 0.3, 0.17], "teeth": 1, "tail": ["#4a4038", 0.8, 0.15, "down"], "claws": 0.8},
	"like_cat": {"ears": ["#d08a3c", "point", 0.18], "tail": ["#d08a3c", 1.0, 0.06, "up"], "claws": 0.45},
	"like_bird": {"wings": ["#8a5a34", "#e8dcc4", "feather", 1.5], "beak": "#f0a52a"},
	"wings": {"wings": ["#f2f4f8", "#cfd8e6", "feather", 1.6]},
	"angel": {"wings": ["#ffffff", "#f3e3b0", "feather", 1.8]},
	"like_bat": {"wings": ["#3d3344", "#5b4a63", "skin", 1.6], "ears": ["#3d3344", "point", 0.3]},
	"like_snake": {"hide": [["#4f8a3a", "#6ba34c", "#3f7030"], 0.03, 0.12], "snout": ["#6ba34c", 0.14, 0.24], "teeth": 1, "tail": ["#4f8a3a", 1.2, 0.13, "down"]},
	"like_lizard": {"hide": [["#5aa05a", "#74b86b", "#498a4b"], 0.035, 0.15], "snout": ["#74b86b", 0.2, 0.2], "tail": ["#5aa05a", 1.2, 0.15, "down"]},
	"like_crocodile": {"hide": [["#48603a", "#566f45", "#3c5030"], 0.06, 0.25], "snout": ["#566f45", 0.46, 0.22], "teeth": 3, "tail": ["#48603a", 1.3, 0.24, "down"], "ridge": "#36482b"},
	"like_dinosaur": {"hide": [["#7a8a3c", "#91a04b", "#657330"], 0.06, 0.25], "snout": ["#91a04b", 0.34, 0.26], "teeth": 2, "tail": ["#7a8a3c", 1.4, 0.26, "down"], "ridge": "#d06a2c"},
	"dragon": {"hide": [["#a82c2c", "#c23a32", "#8c2225"], 0.055, 0.25], "snout": ["#c23a32", 0.32, 0.21], "teeth": 2, "horns": ["#e8d9b8", "back"], "tail": ["#a82c2c", 1.4, 0.2, "down"], "ridge": "#e0a03a", "wings": ["#8c2225", "#d9683a", "skin", 1.7]},
	"like_turtle": {"hide": [["#6f9350", "#7fa35e", "#5f8044"], 0.03, 0.12], "shell": ["#5b4a2c", "#8a7340"]},
	"like_shark": {"hide": [["#5f7384", "#6d8293", "#e4ebef"], 0.04, 0.12], "snout": ["#6d8293", 0.3, 0.26], "teeth": 3, "fin": "#52646f", "tail": ["#5f7384", 0.9, 0.18, "fin"]},
	"like_octopus": {"arms": ["#b0507a", "#e8a0b8", "coil", 4]}, "tentacles": {"arms": ["#5a8f7a", "#a9d6c0", "coil", 4]}, "sea_monster": {"hide": [["#2f6f6a", "#3d857c", "#265b58"], 0.05, 0.3], "arms": ["#2f6f6a", "#7fd0b8", "coil", 4]},
	"like_spider": {"arms": ["#2a2630", "#a02c2c", "leg", 4], "eyes": "#d03030"},
	"like_crab": {"hide": [["#d0512f", "#e0683f", "#b84426"], 0.05, 0.12], "pincers": "#d0512f", "arms": ["#b84426", "#e0683f", "leg", 4]},
	"like_scorpion": {"hide": [["#8a6a34", "#9d7b40", "#75592a"], 0.05, 0.12], "pincers": "#8a6a34", "tail": ["#8a6a34", 1.7, 0.16, "sting"]},
	"like_bee": {"stripes": ["#f2c230", "#2a2420"], "wings": ["#dff2fa", "#ffffff", "clear", 0.9], "feelers": "#2a2420", "tail": ["#2a2420", 0.35, 0.2, "sting_down"]},
	"like_ant": {"hide": [["#6b2f20", "#7d3a28", "#592619"], 0.045, 0.08], "feelers": "#592619", "jaws": "#3a1810"},
	"like_beetle": {"hide": [["#1f5f52", "#2a7565", "#184a41"], 0.05, 0.08], "shell": ["#1f7a5c", "#3aa37c"], "horns": ["#184a41", "one"]},
	"like_moth": {"wings": ["#b89a78", "#5f4632", "moth", 1.5], "feelers": "#e8dcc4"},
	"like_frog": {"hide": [["#59a83a", "#6cbd48", "#4a9030"], 0.035, 0.12], "eyes_up": "#f2d23a"},
	"like_elephant": {"hide": [["#8b8d94", "#989aa1", "#7b7d85"], 0.09, 0.2], "ears": ["#8b8d94", "flap", 0.45], "trunk": "#989aa1", "tusks": "#f4ecd6"},
	"like_horse": {"hide": [["#7a4a2a", "#8a5633", "#6b3f22"], 0.03, 0.12], "ears": ["#7a4a2a", "point", 0.15], "snout": ["#8a5633", 0.32, 0.19], "mane": "#2e2018", "tail": ["#2e2018", 0.8, 0.14, "down"]},
	"like_ape": {"hide": [["#2f2b2c", "#3a3536", "#262223"], 0.075, 0.35], "snout": ["#6b5a52", 0.1, 0.24], "bulk": 0.6},
	"like_mole": {"hide": [["#4f433f", "#5c4e49"], 0.05, 0.3], "snout": ["#e59a9a", 0.18, 0.1], "claws": 1.1},
	"like_squirrel": {"ears": ["#b5602a", "point", 0.16], "tail": ["#c4703a", 1.2, 0.3, "curl"]},
	"like_mantis": {"hide": [["#7cb83a", "#8fca4a", "#6aa02f"], 0.035, 0.1], "scythes": "#a9dc62", "eyes_up": "#d9f08a", "feelers": "#6aa02f"},
	"like_kangaroo": {"hide": [["#b07b4a", "#c08a57", "#9c6b3e"], 0.04, 0.2], "ears": ["#b07b4a", "point", 0.32], "snout": ["#c08a57", 0.2, 0.15], "tail": ["#b07b4a", 1.2, 0.2, "down"]},
	"like_eel": {"hide": [["#27506b", "#326480", "#1f4258"], 0.025, 0.08], "fin": "#58c0d8", "tail": ["#27506b", 1.2, 0.12, "fin"]},
	"demon": {"hide": [["#7a1c22", "#8f252b", "#64161b"], 0.05, 0.2], "horns": ["#241a1c", "bull"], "tail": ["#7a1c22", 1.2, 0.07, "arrow"], "wings": ["#4c1218", "#7a1c22", "skin", 1.4], "claws": 0.6},
	"phoenix": {"wings": ["#ff6a1f", "#ffd23a", "fire", 1.8], "tail": ["#ff8a2a", 1.0, 0.2, "down"]},
	"vampire": {"cape": ["#17131c", "#8a1226"], "teeth": 2, "pale": "#dcd6dc"}, "reaper": {"cape": ["#141318", "#26242e"], "hood": "#141318"},
	"gorgon": {"hide": [["#7fa06a", "#8db077"], 0.02, 0.08], "snakes": "#4f8a3a"},
	"evolve": {"hide": [["#4a7a9a", "#5a90b0", "#3c6884"], 0.035, 0.1], "fin": "#7ad0e0", "tail": ["#4a7a9a", 1.0, 0.13, "fin"], "claws": 0.4}, "bite": {"snout": ["#c9946a", 0.14, 0.2], "teeth": 3}, "eat_all": {"snout": ["#b98458", 0.16, 0.26], "teeth": 3},
	"horns": {"horns": ["#e8dcc0", "bull"]}, "tail": {"tail": ["#a8784a", 1.3, 0.08, "up"]},
	"many_arms": {"arms": ["skin", "coat", "arm", 2]},
	"mummy": {"hide": [["#e6dcc0", "#d6caa8", "#efe8d2", "#c9bc98"], 0.03, 0.22]},
	"skeleton": {"hide": [["#f0ead8", "#e4dcc4", "#2a2628"], 0.02, 0.3]},
	"giant_robot": {"hide": [["#4a6fd0", "#d8dee6", "#3a56a8"], 0.07, 0.02], "eyes": "#ffd23a", "horns": ["#ffd23a", "back"]},
	"robot_body": {"hide": [["#9aa6b2", "#7d8a97", "#b3bec9"], 0.045, 0.02], "eyes": "#4ff0ff"},
	"unstoppable": {"hide": [["#8f3a2a", "#a34632", "#7c3022"], 0.08, 0.02], "bulk": 0.4}}

const UP := Vector3.UP


## A chain of boxes that gets thinner: a tail, a tentacle, a trunk. `bend` turns the way it goes, a bit at each joint.
static func chain(g: Mesher, from: Vector3, way: Vector3, bend: Basis, long: float, wide: float, thin: float, many: int, a: Color, b: Color, glow := Mesher.PLAIN) -> Array:
	var at := from
	way = way.normalized()
	for i in many:
		var u := i / float(many - 1)
		var w := lerpf(wide, wide * thin, u)
		var step := long / many
		var side := way.cross(Vector3(0.02, 0.1, 1.0)).normalized()
		g.box(at + way * step * 0.5, Vector3(w, step * 1.25, w), a if i % 2 == 0 else b, glow, 0.0, true, Basis(side, way, side.cross(way)))
		at += way * step
		way = (bend * way).normalized()
	return [at, way]


## A flat shape with two faces, from its corners in order.
static func sheet(g: Mesher, corners: Array, colour: Color, glow := Mesher.PLAIN) -> void:
	for i in range(1, corners.size() - 1):
		var n: Vector3 = (corners[i] - corners[0]).cross(corners[i + 1] - corners[0]).normalized()
		g.tri(corners[0], corners[i], corners[i + 1], colour, glow, 0.0, n)
		g.tri(corners[0] - n * 0.012, corners[i] - n * 0.012, corners[i + 1] - n * 0.012, colour.darkened(0.12), glow, 0.0, -n)


static func cone(g: Mesher, at: Vector3, way: Vector3, wide: float, long: float, colour: Color, sides := 5) -> void:
	var y := way.normalized()
	var x := y.cross(Vector3(0.31, 0.2, 0.9)).normalized()
	g.xf = Transform3D(Basis(x, y, x.cross(y)), at)
	g.drum(Vector3.ZERO, wide, 0.0, long, sides, colour)
	g.xf = Transform3D.IDENTITY


## Everything on the head, in one mesh. `out` is how thick the hide is there.
static func head(d: Dictionary, k: float, out: float) -> Mesher:
	var g := Mesher.new()
	var front := 0.18 + out
	var top := 0.29 + out
	if d.has("ears"):
		var c := Color(d.ears[0])
		var e: float = d.ears[2] * k
		for s in [-1.0, 1.0]:
			match d.ears[1]:
				"round": g.box(Vector3(s * 0.17, top + e * 0.3, 0), Vector3(e, e, 0.07), c, Mesher.PLAIN, 0.0, true)
				"point":
					cone(g, Vector3(s * 0.14, top - 0.04, 0), Vector3(s * 0.25, 1, -0.05), 0.085, e * 1.4, c, 4)
				"flap": sheet(g, [Vector3(s * (0.18 + out), 0.2, 0), Vector3(s * (0.24 + e), 0.3, -0.12), Vector3(s * (0.3 + e), -0.05, -0.16), Vector3(s * (0.2 + e * 0.5), -0.3, -0.08), Vector3(s * (0.18 + out), -0.12, 0)], c)
	if d.has("snout"):
		var c := Color(d.snout[0])
		var long: float = d.snout[1] * (0.7 + 0.3 * k)
		var wide: float = d.snout[2]
		g.box(Vector3(0, -0.05, front + long * 0.5 - 0.02), Vector3(wide, 0.12, long), c, Mesher.PLAIN, 0.0, true)
		g.box(Vector3(0, -0.145, front + long * 0.42 - 0.02), Vector3(wide * 0.85, 0.06, long * 0.85), c.darkened(0.2), Mesher.PLAIN, 0.0, true)
		g.box(Vector3(0, 0.0, front + long - 0.02), Vector3(wide * 0.45, 0.05, 0.05), Color("#1c1618"), Mesher.PLAIN, 0.0, true)
		for i in d.get("teeth", 0):
			for s in [-1.0, 1.0]: cone(g, Vector3(s * wide * 0.42, -0.1, front + long * (0.9 - i * 0.28)), Vector3(0, -1, 0), 0.022, 0.09, Color("#fbf7ea"), 4)
	if d.has("beak"): cone(g, Vector3(0, -0.03, front - 0.02), Vector3(0, -0.25, 1), 0.1, 0.26 * k, Color(d.beak), 4)
	if d.has("trunk"): chain(g, Vector3(0, -0.02, front - 0.03), Vector3(0, -0.35, 1), Basis(Vector3.RIGHT, 0.27), 0.75 * k, 0.15, 0.5, 6, Color(d.trunk), Color(d.trunk).darkened(0.08))
	if d.has("tusks"):
		for s in [-1.0, 1.0]: chain(g, Vector3(s * 0.12, -0.14, front - 0.04), Vector3(s * 0.15, -0.3, 1), Basis(Vector3.RIGHT, -0.28), 0.4 * k, 0.055, 0.3, 4, Color(d.tusks), Color(d.tusks))
	if d.has("horns"):
		var c := Color(d.horns[0])
		match d.horns[1]:
			"bull":
				for s in [-1.0, 1.0]: chain(g, Vector3(s * 0.17, top - 0.1, 0.02), Vector3(s, 0.25, 0.15), Basis(Vector3.BACK, s * 0.27), 0.62 * k, 0.13, 0.25, 6, c, c.darkened(0.1))
			"back":
				for s in [-1.0, 1.0]: chain(g, Vector3(s * 0.12, top - 0.06, -0.02), Vector3(s * 0.2, 0.9, -0.6), Basis(Vector3.RIGHT, -0.15), 0.45 * k, 0.085, 0.25, 4, c, c.darkened(0.1))
			"one": chain(g, Vector3(0, 0.1, front - 0.03), Vector3(0, 0.45, 1), Basis(Vector3.RIGHT, -0.2), 0.6 * k, 0.1, 0.4, 5, c, c.lightened(0.1))
	if d.has("feelers"):
		for s in [-1.0, 1.0]: chain(g, Vector3(s * 0.08, top - 0.03, 0.1), Vector3(s * 0.4, 1, 0.3), Basis(Vector3.RIGHT, 0.25), 0.42 * k, 0.03, 0.8, 4, Color(d.feelers), Color(d.feelers))
	if d.has("jaws"):
		for s in [-1.0, 1.0]: chain(g, Vector3(s * 0.13, -0.12, front - 0.03), Vector3(s * 0.5, 0, 1), Basis(UP, -s * 0.5), 0.26 * k, 0.06, 0.4, 3, Color(d.jaws), Color(d.jaws))
	if d.has("pale"):
		g.box(Vector3(0, -0.02, 0.0), Vector3(0.375, 0.35, 0.375), Color(d.pale), Mesher.PLAIN, 0.0, true)
		for s in [-1.0, 1.0]:
			g.box(Vector3(s * 0.09, 0.04, 0.19), Vector3(0.06, 0.06, 0.02), Color("#e02030"), Mesher.GLOW, 0.0, true)
			cone(g, Vector3(s * 0.06, -0.1, 0.195), Vector3(0, -1, 0), 0.022, 0.1, Color("#ffffff"), 4)
	if d.has("hood"):
		g.box(Vector3(0, 0.08, -0.05), Vector3(0.48, 0.44, 0.44), Color(d.hood), Mesher.PLAIN, 0.0, true)
		g.box(Vector3(0, 0.0, 0.175), Vector3(0.34, 0.32, 0.03), Color("#050407"), Mesher.PLAIN, 0.0, true)
	if d.has("eyes_up"):
		for s in [-1.0, 1.0]:
			g.box(Vector3(s * 0.15, top, 0.06), Vector3(0.15, 0.15, 0.15) * (0.7 + 0.3 * k), Color(d.eyes_up), Mesher.PLAIN, 0.0, true)
			g.box(Vector3(s * 0.15, top, 0.06 + 0.075 * (0.7 + 0.3 * k)), Vector3(0.05, 0.09, 0.02), Color("#1c1618"), Mesher.PLAIN, 0.0, true)
	if d.has("eyes"):
		if d.has("hide"): g.box(Vector3(0, 0.05, front), Vector3(0.32, 0.07, 0.05), Color(d.eyes), Mesher.GLOW, 0.0, true)
		else:
			for i in 4: g.box(Vector3((i - 1.5) * 0.08, 0.13 + 0.03 * absf(i - 1.5), front + 0.005), Vector3(0.045, 0.045, 0.03), Color(d.eyes), Mesher.GLOW, 0.0, true)
	if d.has("mane"):
		for i in 5: g.box(Vector3(0, top - i * 0.13, -0.12 - out - (0.0 if i else -0.08)), Vector3(0.1, 0.17, 0.14), Color(d.mane).lightened(0.04 * (i % 2)), Mesher.PLAIN, 0.0, true)
	if d.has("snakes"):
		for i in 11:
			var a := i * 2.4
			var spread := 0.16 if i % 3 else 0.07
			var end := chain(g, Vector3(cos(a) * spread, top - 0.06, sin(a) * spread - 0.02), Vector3(cos(a) * 0.8, 0.9, sin(a) * 0.8), Basis(Vector3(sin(a), 0.4, -cos(a)).normalized(), 0.4 if i % 2 else -0.25), 0.4 * k, 0.06, 0.7, 5, Color(d.snakes), Color(d.snakes).lightened(0.15))
			g.box(end[0], Vector3(0.08, 0.07, 0.08), Color(d.snakes).lightened(0.2), Mesher.PLAIN, 0.0, true)
	return g


## A tail. The mesh starts at 0, where it sits on the lower back, so that it can swing from there.
static func tail(t: Array, k: float) -> Mesher:
	var g := Mesher.new()
	var a := Color(t[0])
	var b := a.lightened(0.08)
	var long: float = t[1] * (0.6 + 0.4 * k)
	var wide: float = t[2] * (0.8 + 0.2 * k)
	match t[3]:
		"up": chain(g, Vector3.ZERO, Vector3(0, -0.5, -1), Basis(Vector3.RIGHT, 0.3), long, wide, 0.6, 8, a, b)
		"curl":
			chain(g, Vector3.ZERO, Vector3(0, 0.15, -1), Basis(Vector3.RIGHT, 0.36), long, wide * 0.7, 1.5, 8, a, b)
		"sting", "sting_down":
			var end := chain(g, Vector3.ZERO, Vector3(0, 0.2, -1), Basis(Vector3.RIGHT, 0.36), long, wide, 0.6, 8, a, b) if t[3] == "sting" else chain(g, Vector3.ZERO, Vector3(0, -0.4, -1), Basis.IDENTITY, long, wide, 0.6, 3, a, Color("#f2c230"))
			cone(g, end[0], end[1], 0.07, 0.26 * k, Color("#241c18"), 5)
		_:
			var end := chain(g, Vector3.ZERO, Vector3(0, -0.75, -1), Basis(Vector3.RIGHT, 0.09), long, wide, 0.25, 8, a, b)
			if t[3] == "arrow": cone(g, end[0], end[1], 0.11, 0.2, a.lightened(0.1), 4)
			if t[3] == "fin": sheet(g, [end[0] - end[1] * 0.12, end[0] + Vector3(0, 0.3, -0.16) * k, end[0] + end[1] * 0.04, end[0] + Vector3(0, -0.2, -0.14) * k], a.lightened(0.1))
	return g


## One wing for this side, starting at the shoulder blade.
static func wing(w: Array, side: float, k: float) -> Mesher:
	var g := Mesher.new()
	var a := Color(w[0])
	var b := Color(w[1])
	var z: float = w[3] * (0.55 + 0.45 * k)
	var p := func(x: float, y: float, back: float) -> Vector3: return Vector3(side * x, y, -back) * z
	match w[2]:
		"feather", "fire":
			var glow := Mesher.GLOW if w[2] == "fire" else Mesher.PLAIN
			sheet(g, [p.call(0, 0, 0), p.call(0.3, 0.32, 0.12), p.call(0.62, 0.36, 0.2), p.call(0.55, 0.2, 0.2), p.call(0.2, -0.08, 0.1)], a, glow)
			for i in 8:
				var u := i / 7.0
				var root: Vector3 = p.call(lerpf(0.06, 0.6, u), lerpf(-0.04, 0.32, pow(u, 0.7)), lerpf(0.05, 0.2, u))
				var way := Vector3(side * lerpf(0.12, 0.85, u), lerpf(-1.0, -0.35, u), -0.12)
				var long := z * lerpf(0.42, 0.62, sin(u * 2.4))
				var across := Vector3(side * 0.055, 0.012, 0) * z
				sheet(g, [root - across, root + across, root + across * 0.9 + way * long * 0.8, root + way * long, root - across * 0.9 + way * long * 0.8], (b if i % 2 else a).lerp(b, u * 0.4), glow)
		"skin":
			var bones := [p.call(0.36, 0.42, 0.16), p.call(1.0, 0.3, 0.3), p.call(0.8, -0.22, 0.26), p.call(0.46, -0.4, 0.2), p.call(0.08, -0.36, 0.06)]
			for i in 4: sheet(g, [bones[0] if i else Vector3.ZERO, bones[i], (bones[i] + bones[i + 1]) * 0.5 + (bones[0] - (bones[i] + bones[i + 1]) * 0.5) * 0.18, bones[i + 1]] if i else [Vector3.ZERO, bones[0], bones[4]], b)
			for i in 5:
				var from: Vector3 = Vector3.ZERO if i == 0 or i == 4 else bones[0]
				chain(g, from, bones[i] - from, Basis.IDENTITY, (bones[i] - from).length(), 0.05, 0.5, 3, a, a)
		_:
			var glow := Mesher.PLAIN
			sheet(g, [p.call(0, 0, 0), p.call(0.35, 0.5, 0.14), p.call(0.85, 0.52, 0.22), p.call(0.8, 0.12, 0.2), p.call(0.3, -0.04, 0.08)], a, glow)
			sheet(g, [p.call(0.02, -0.04, 0), p.call(0.36, -0.02, 0.1), p.call(0.66, -0.1, 0.18), p.call(0.5, -0.5, 0.16), p.call(0.18, -0.4, 0.08)], a.darkened(0.06), glow)
			if w[2] == "moth":
				for spot in [p.call(0.58, 0.32, 0.165), p.call(0.4, -0.22, 0.125)]: g.box(spot, Vector3(0.2, 0.2, 0.05), b, glow, 0.0, true, Basis(UP, side * 0.25))
	return g


## One more limb from the back: a tentacle, an insect's leg or an arm. `n` counts from the top, `side` is -1 or 1.
static func arm(look: Array, n: int, side: float, k: float) -> Mesher:
	var g := Mesher.new()
	var a := Color(look[0])
	var b := Color(look[1])
	var up := 0.75 - n * 1.0
	match look[2]:
		"coil": chain(g, Vector3.ZERO, Vector3(side, up, -0.35), Basis(Vector3(0.25, side * -0.75, side * 0.35 * (1 if n == 0 else -1)).normalized(), 0.3), 1.5 * (0.6 + 0.4 * k), 0.15, 0.3, 10, a, b)
		"leg":
			var end := chain(g, Vector3.ZERO, Vector3(side, 0.9 - n * 0.5, -0.4), Basis.IDENTITY, 0.72 * (0.6 + 0.4 * k), 0.1, 0.8, 3, a, a)
			g.box(end[0], Vector3.ONE * 0.12, b, Mesher.PLAIN, 0.0, true)
			chain(g, end[0], Vector3(side * 0.45, -1.0, 0.75 - n * 0.2), Basis.IDENTITY, 0.95 * (0.6 + 0.4 * k), 0.08, 0.25, 4, a, a)
		"arm":
			var end := chain(g, Vector3.ZERO, Vector3(side, -0.5 - n * 0.4, 0.15), Basis.IDENTITY, 0.42, 0.17, 0.95, 2, b, b)
			end = chain(g, end[0], Vector3(side * 0.45, 0.6, 0.8), Basis.IDENTITY, 0.42, 0.15, 0.95, 2, b, b)
			g.box(end[0] + end[1] * 0.05, Vector3(0.17, 0.17, 0.18), a, Mesher.PLAIN, 0.0, true)
	return g


## What covers the back: a shell in rings, a fin or a ridge of plates.
static func back(d: Dictionary, k: float, out: float) -> Mesher:
	var g := Mesher.new()
	if d.has("shell"):
		for i in 4:
			var u := 1.0 - i * 0.24
			g.box(Vector3(0, -0.02, -0.17 - out - i * 0.085 * k), Vector3(0.78 * u, 0.95 * u, 0.12 * k), Color(d.shell[i % 2]), Mesher.PLAIN, 0.0, true, Basis(Vector3.BACK, 0.785 * (i % 2) * 0.0))
	if d.has("fin"): sheet(g, [Vector3(0, 0.26, -0.14 - out), Vector3(0, 0.3, -0.62 * k), Vector3(0, -0.02, -0.28 - out), Vector3(0, -0.2, -0.14 - out)], Color(d.fin))
	if d.has("ridge"):
		for i in 5: sheet(g, [Vector3(0, 0.32 - i * 0.13, -0.13 - out), Vector3(0, 0.3 - i * 0.13, -0.36 * k), Vector3(0, 0.17 - i * 0.13, -0.13 - out)], Color(d.ridge))
	return g


## A cape from the shoulders to the knees with a high collar. It hangs from 0, where it is fastened.
static func cape(c: Array, k: float) -> Mesher:
	var g := Mesher.new()
	var long := 0.95 * (0.8 + 0.2 * k)
	for i in 5:
		var x := (i - 2) * 0.17
		for j in 3:
			var y0 := -long * j / 3.0
			var y1 := -long * (j + 1) / 3.0
			var f0 := 1.0 + 0.16 * j
			var f1 := 1.0 + 0.16 * (j + 1)
			var z := func(n: float, q: int) -> float: return -0.05 * q - 0.05 * (int(absf(n)) % 2)
			var a := [Vector3((x - 0.085) * f0, y0, z.call(i, j)), Vector3((x + 0.085) * f0, y0, z.call(i + 1, j)), Vector3((x + 0.085) * f1, y1, z.call(i + 1, j + 1)), Vector3((x - 0.085) * f1, y1, z.call(i, j + 1))]
			for t in [[0, 1, 2], [0, 2, 3]]:
				g.tri(a[t[0]], a[t[1]], a[t[2]], Color(c[0]), Mesher.PLAIN, 0.0, Vector3(0, 0, -1))
				g.tri(a[t[0]] + Vector3(0, 0, 0.015), a[t[1]] + Vector3(0, 0, 0.015), a[t[2]] + Vector3(0, 0, 0.015), Color(c[1]), Mesher.PLAIN, 0.0, Vector3(0, 0, 1))
	for s in [-1.0, 1.0]: g.box(Vector3(s * 0.2, 0.1, 0.08), Vector3(0.05, 0.3, 0.26), Color(c[1]), Mesher.PLAIN, 0.0, true, Basis(Vector3.BACK, -s * 0.35))
	return g


static func pincer(colour: Color, k: float) -> Mesher:
	var g := Mesher.new()
	g.box(Vector3(0, -0.06, 0), Vector3(0.3, 0.26, 0.24) * (0.7 + 0.3 * k), colour, Mesher.PLAIN, 0.0, true)
	for s in [-1.0, 1.0]: chain(g, Vector3(s * 0.1, -0.16, 0), Vector3(s * 0.55, -1, 0), Basis(Vector3.BACK, -s * 0.34), 0.42 * k, 0.15 if s > 0 else 0.11, 0.3, 4, colour, colour.lightened(0.08))
	return g


## A fold-out arm like a mantis has: up from the wrist, then a toothed blade.
static func scythe(colour: Color, k: float) -> Mesher:
	var g := Mesher.new()
	var end := chain(g, Vector3.ZERO, Vector3(0, -1, 0.5), Basis(Vector3.RIGHT, 0.24), 0.75 * k, 0.1, 0.25, 6, colour, colour.lightened(0.1))
	for i in 4: cone(g, Vector3(0, -0.12 - i * 0.11, 0.05 + i * 0.035), Vector3(0, -0.2, -1), 0.025, 0.1, colour.darkened(0.3), 4)
	cone(g, end[0], end[1], 0.03, 0.12, colour.darkened(0.2), 4)
	return g
