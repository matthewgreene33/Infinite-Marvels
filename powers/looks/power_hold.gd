class_name PowerHold
extends RefCounted
## What keeps somebody where they are: vines, chains, webs, a tail around the chest, mud around the legs, stone all over.
## Make one with on(), then call tick() after both Fighters are drawn. off() lets them go.

## Which look a power's hold has. A power that is not here has none yet.
const KINDS := {"plants": "vine", "nature": "vine", "body_wood": "root", "chains": "chain", "sealing": "chain", "like_spider": "web", "threads": "thread", "trap_maker": "rope", "hunter": "rope",
	"tentacles": "tentacle", "like_octopus": "octopus", "sea_monster": "sea", "like_snake": "snake", "tail": "tail", "tongue": "tongue", "hair": "hair", "stretch": "arm", "mummy": "wrap",
	"metal_shape": "band", "constructs": "light", "lines": "light", "shadow": "shadow", "slime": "slime", "sticky": "glue", "oil": "tar", "plastic": "plastic", "gold": "gold",
	"mud": "mud", "earth": "rock", "like_mole": "rock", "sand": "sand", "clay": "clay", "garbage": "scrap", "crystal": "crystal",
	"gorgon": "statue", "flesh": "statue", "transmute": "statue", "freeze_body": "still", "gravity": "weight"}

## strand: it reaches them from the hand, the back, the mouth or the ground. rings: how it lies around them. heap: what climbs up their legs.
const LOOKS := {
	"vine": {"strand": "ground", "rings": 6, "thick": 0.055, "colours": ["#3f7d34", "#569a45"], "leaves": "#7cc552"},
	"root": {"strand": "hand", "rings": 5, "thick": 0.08, "colours": ["#6b4a2e", "#80593a"], "leaves": "#6aa84a"},
	"chain": {"strand": "hand", "rings": 5, "thick": 0.06, "colours": ["#8d98a3", "#5f6a75"], "links": true},
	"web": {"strand": "hand", "rings": 8, "thick": 0.028, "colours": ["#f6f9fc", "#dfe7ee"], "crossed": 0.45},
	"thread": {"strand": "hand", "rings": 9, "thick": 0.016, "colours": ["#e23b52", "#c92e45"], "crossed": 0.3},
	"rope": {"strand": "ground", "rings": 6, "thick": 0.045, "colours": ["#c6a36a", "#ab8a55"], "crossed": 0.12},
	"tentacle": {"strand": "back", "rings": 3, "thick": 0.12, "colours": ["#5a8f7a", "#a9d6c0"]}, "octopus": {"strand": "back", "rings": 3, "thick": 0.12, "colours": ["#b0507a", "#e8a0b8"]},
	"sea": {"strand": "back", "rings": 3, "thick": 0.14, "colours": ["#2f6f6a", "#7fd0b8"]}, "snake": {"strand": "hips", "rings": 4, "thick": 0.14, "colours": ["#4f8a3a", "#6ba34c"]},
	"tail": {"strand": "hips", "rings": 3, "thick": 0.08, "colours": ["#a8784a", "#b88858"]}, "tongue": {"strand": "mouth", "rings": 3, "thick": 0.07, "colours": ["#e0607a", "#ee7f95"]},
	"hair": {"strand": "mouth", "rings": 6, "thick": 0.06, "colours": ["#3a2a22", "#4c382d"], "crossed": 0.25}, "arm": {"strand": "hand", "rings": 3, "thick": 0.12, "colours": ["#b5835f", "#c4906b"]},
	"wrap": {"strand": "hand", "rings": 9, "thick": 0.075, "colours": ["#efe8d2", "#d6caa8"], "crossed": 0.2, "flat": true},
	"band": {"rings": 4, "thick": 0.085, "colours": ["#aab6c1", "#8794a0"], "flat": true}, "light": {"strand": "hand", "rings": 4, "thick": 0.04, "colours": ["#54f0a0", "#b4ffd8"], "glows": true},
	"shadow": {"strand": "ground", "rings": 5, "thick": 0.09, "colours": ["#17121f", "#2b2238"]},
	"slime": {"heap": 0.95, "colours": ["#7ed63c", "#a2ec5e", "#66bd2e"]}, "glue": {"heap": 0.4, "colours": ["#f4f0dc", "#fffbe9", "#e5dfc4"]}, "tar": {"heap": 0.4, "colours": ["#1b1a1e", "#2a282f", "#121115"]},
	"plastic": {"rings": 6, "thick": 0.07, "colours": ["#ff5f9e", "#35b8e8"], "flat": true}, "gold": {"heap": 1.0, "colours": ["#ffc935", "#ffdf7a", "#e0a51e"]},
	"mud": {"heap": 0.6, "colours": ["#6b4c33", "#7d5b3f", "#573d29"]}, "rock": {"heap": 0.75, "colours": ["#85817a", "#716d67", "#98938b"], "sharp": true},
	"sand": {"heap": 0.8, "colours": ["#dcc08a", "#e8d0a0", "#c9ac75"]}, "clay": {"heap": 0.7, "colours": ["#b8694a", "#c97a59", "#a35a3e"]},
	"scrap": {"heap": 0.8, "colours": ["#9a5a34", "#7f8a92", "#c9a23a", "#5b6670"], "sharp": true}, "crystal": {"heap": 0.9, "colours": ["#49c8e8", "#8fe8ff", "#2f9fd4"], "sharp": true},
	"frozen": {"heap": 0.45, "colours": ["#bfe6f7", "#e6f7ff", "#93cdea"], "sharp": true, "ice": true},
	"statue": {"stone": true}, "still": {}, "grab": {"arms": true}, "weight": {"down": true}, "asleep": {"down": true}}

## What the other ways to hold somebody look like, whoever does it. Only "bind" and "plants" look different for each power.
const BY_EFFECT := {"bind": "grab", "plants": "vine", "freeze": "frozen", "petrify": "statue", "paralyze": "still", "heavy_other": "weight", "sleep": "asleep"}

## Arms against the sides, and down on one knee under their own weight.
const TIED := {"lean": 0.05, "drop": 0.06, "twist": 0.0, "stance": 0.03, "wide": 0.1, "nod": 0.0, "l": Vector3(0.27, -0.5, 0.04), "r": Vector3(-0.27, -0.5, 0.04)}
const PINNED := {"lean": 0.85, "drop": 0.47, "twist": 0.0, "stance": 0.3, "wide": 0.24, "nod": 0.35, "l": Vector3(0.3, -0.5, 0.36), "r": Vector3(-0.3, -0.5, 0.36)}
const LINKS := 9

var kind: String
var strength: float
var show: PowerShow
var by: Fighter              # who does it
var who: Fighter             # who is held
var grown := 0.0             # 0 to 1: the strand arrives in the first third, then it closes around them
var _look: Dictionary
var _clock := 0.0
var _rings: Array = []       # [holder in who._parts, mesh, when]
var _strand: Array = []
var _heap: Array = []        # [mesh, place, size, when]


## `effect` is what really held them, for a power that can do it in more than one way.
static func on(power: String, how_strong: float, with: PowerShow, from: Fighter, held: Fighter, effect := "") -> PowerHold:
	var h := PowerHold.new()
	h.kind = KINDS.get(power, "") if effect in ["", "bind", "plants"] else ""
	if h.kind == "" or effect == "bind" and h.kind in ["statue", "still", "weight"]: h.kind = BY_EFFECT.get(effect, "")
	if h.kind == "": return null
	h._look = LOOKS[h.kind]
	h.strength = how_strong
	h.show = with
	h.by = from
	h.who = held
	h._build()
	return h


## Thicker and higher with every point.
func size() -> float: return 0.6 + 0.4 * PowerShow.size(strength)


func _build() -> void:
	var k := size()
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	if _look.has("rings"):
		var n: int = _look.rings
		for i in n:
			var u := (i + 0.5) / n
			var low := u > 0.62                      # the last ones go around the legs
			var g := _ring(dice, 0.2 if low else 0.38, 0.17 if low else 0.23, k, i)
			var holder := Node3D.new()
			who.add_child(holder)
			var mi := g.instance(holder, "Ring")
			# On the torso from the shoulders to the hips, on the legs from one hip down.
			var spot := lerpf(0.2, -0.34, u / 0.62) if not low else 0.0
			mi.position.y = spot
			who._parts.append([holder, Fighter.PELVIS, Fighter.CHEST, "torso"] if not low else [holder, Fighter.HIP_L, Fighter.KN_L, ""])
			_rings.append([holder, mi, 0.35 + 0.5 * u, low, (u - 0.62) / 0.38])
	if _look.has("strand"):
		for i in LINKS:
			var g := Mesher.new()
			var wide: float = _look.thick * k
			g.box(Vector3.ZERO, Vector3(wide, wide, 1.12) if not _look.get("links", false) else Vector3(wide * (1.6 if i % 2 else 0.7), wide * (0.7 if i % 2 else 1.6), 1.05), Color(_look.colours[i % 2]), Mesher.GLOW if _look.get("glows", false) else Mesher.PLAIN, 0.0, true)
			var mi := g.instance(who, "Strand")
			mi.top_level = true
			mi.visible = false
			_strand.append(mi)
	if _look.has("heap"):
		var high: float = minf(_look.heap * k, 1.25)
		for i in 26:
			var u := i / 25.0
			var a := i * 2.4
			var out := lerpf(0.42 * k, 0.2, u)
			var g := Mesher.new()
			var c := Color(_look.colours[dice.randi() % _look.colours.size()])
			var box := Vector3(dice.randf_range(0.26, 0.4), dice.randf_range(0.22, 0.34), dice.randf_range(0.26, 0.4)) * lerpf(1.1, 0.8, u)
			if _look.get("sharp", false): box *= Vector3(0.75, 1.5, 0.75)
			g.box(Vector3.ZERO, box, c, Mesher.PLAIN, 0.0, true, Basis.from_euler(Vector3(dice.randf_range(-0.4, 0.4), a, dice.randf_range(-0.4, 0.4))))
			var mi := g.instance(who, "Heap")
			mi.top_level = true
			mi.scale = Vector3.ONE * 0.001
			_heap.append([mi, Vector3(cos(a) * out, u * high, sin(a) * out), 0.2 + 0.6 * u])


## One turn around the body, wider than deep.
func _ring(dice: RandomNumberGenerator, wide: float, deep: float, k: float, n: int) -> Mesher:
	var g := Mesher.new()
	var thick: float = _look.thick * k
	var tilt := Basis(Vector3.BACK, (dice.randf_range(-1, 1) if not _look.has("crossed") else (1.0 if n % 2 else -1.0)) * _look.get("crossed", 0.08))
	var sides := 12
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := tilt * Vector3(cos(a) * (wide + thick * 0.4), 0, sin(a) * (deep + thick * 0.4))
		var q := tilt * Vector3(cos(b) * (wide + thick * 0.4), 0, sin(b) * (deep + thick * 0.4))
		var box := Vector3(thick, thick, p.distance_to(q) * 1.15)
		if _look.get("flat", false): box = Vector3(thick * 0.35, thick * 1.7, box.z)
		if _look.get("links", false): box = Vector3(thick * (0.6 if i % 2 else 1.3), thick * (1.3 if i % 2 else 0.6), box.z)
		g.box((p + q) * 0.5, box, Color(_look.colours[i % 2]), Mesher.GLOW if _look.get("glows", false) else Mesher.PLAIN, 0.0, true, Basis.looking_at(q - p, Vector3.UP))
		if _look.has("leaves") and i % 3 == n % 3:
			var out := p.normalized()
			g.box(p + out * 0.07, Vector3(0.09, 0.025, 0.13), Color(_look.leaves), Mesher.PLAIN, 0.0, true, Basis.from_euler(Vector3(0.5, a, 0.4)))
	return g


## The pose of somebody it has caught, so whoever moves them can use it.
func pose() -> Dictionary:
	if _look.get("down", false): return PINNED
	if _look.has("rings") or _look.get("arms", false): return TIED
	return {}


## Nobody moves in this one, not even to get loose.
func stiff() -> bool: return kind in ["statue", "still", "frozen"]


func off() -> void:
	for r in _rings:
		who._parts = who._parts.filter(func(q): return q[0] != r[0])
		r[0].queue_free()
	for m in _strand: m.queue_free()
	for h in _heap: h[0].queue_free()
	_rings.clear()
	_strand.clear()
	_heap.clear()
	if _look.get("stone", false): show.skin(who).set_shader_parameter("stone", -100.0)
	if _look.get("ice", false): show.skin(who).set_shader_parameter("ice", 0.0)


func tick(dt: float) -> void:
	_clock += dt
	grown = minf(grown + dt * 1.5, 1.0)
	for r in _rings:
		var u := smoothstep(0.0, 1.0, (grown - r[2]) / 0.2)
		if r[3]:                        # around both legs at once, wherever they are
			var top := (who.pts[Fighter.HIP_L] + who.pts[Fighter.HIP_R]) * 0.5
			var foot := (who.pts[Fighter.FT_L] + who.pts[Fighter.FT_R]) * 0.5
			var side := who.pts[Fighter.HIP_L] - who.pts[Fighter.HIP_R]
			r[0].global_transform = Transform3D(Fighter._basis(top - foot, side), top.lerp(foot, 0.15 + 0.6 * r[4]))
		r[1].scale = Vector3.ONE * maxf(lerpf(1.7, 1.0, u) if u > 0.0 else 0.0, 0.001)
	for h in _heap:
		var u := smoothstep(0.0, 1.0, (grown - h[2]) / 0.2)
		h[0].global_position = Vector3(who.root.x, who.root.y, who.root.z) + h[1] * Vector3(1, lerpf(0.4, 1.0, u), 1)
		h[0].scale = Vector3.ONE * maxf(u, 0.001)
	if not _strand.is_empty(): _reach()
	if _look.get("ice", false):
		show.skin(who).set_shader_parameter("origin", who.middle())
		show.skin(who).set_shader_parameter("ice", 2.0 * grown)
	if _look.get("stone", false): show.skin(who).set_shader_parameter("stone", who.root.y - 0.1 + 2.2 * smoothstep(0.1, 1.0, grown))


## The strand from where it starts to their chest. It hangs while it is loose and is tight once it holds.
func _reach() -> void:
	var to: Vector3 = who.middle()
	var from := to
	match _look.strand:
		"hand": from = by.pts[Fighter.HA_R]
		"mouth": from = by.pts[Fighter.HEAD] + by.ahead() * 0.2
		"back": from = by.pts[Fighter.CHEST] - by.ahead() * 0.16
		"hips": from = by.pts[Fighter.PELVIS] - by.ahead() * 0.14
		"ground": from = who.root + who.to_world(Vector3(0.75, 0.0, 0.35))
	var out := clampf(grown / 0.35, 0.0, 1.0)
	var bow := Vector3.UP * (0.5 if _look.strand in ["back", "hips"] else 0.25) * (1.0 - 0.6 * smoothstep(0.35, 1.0, grown))
	if _look.strand == "hips": bow = by.to_world(Vector3(0.7, -0.3, 0))
	var spot := func(u: float) -> Vector3: return from.lerp(to, u) + bow * 4.0 * u * (1.0 - u) + Vector3.UP * 0.03 * sin(u * 9.0 - _clock * 10.0) * (1.0 - u)
	for i in LINKS:
		var a: Vector3 = spot.call(out * i / LINKS)
		var b: Vector3 = spot.call(out * (i + 1) / LINKS)
		var long := a.distance_to(b)
		_strand[i].visible = long > 0.005
		if long <= 0.005: continue
		var way := (b - a) / long
		_strand[i].global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, long)), (a + b) * 0.5)
