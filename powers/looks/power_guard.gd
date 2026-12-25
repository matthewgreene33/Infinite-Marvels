class_name PowerGuard
extends RefCounted
## Something in front of or around somebody that takes the blows for them: a clear shell, a slab of rock, turning sheets of paper.
## Make one with on(), call tick() after the Fighter is drawn, and hit() when it really stopped something.

const KINDS := {"force_field": "field", "constructs": "green", "telekinesis": "mind", "magicproof": "null", "spells": "spell", "bend_space": "space", "void": "hole", "bubbles": "soap",
	"absorb_energy": "soak", "attack_soak": "soak", "turn_back": "null", "mind_shield": "mind", "blessings": "holy", "angel": "holy", "miracles": "holy", "life_link": "green",
	"earth": "rock", "crystal": "shard", "body_ice": "ice", "paper": "sheets", "metal_shape": "plates", "mirrors": "glass", "nanobots": "dots", "body_junk": "scrap", "plastic": "toy"}

## shell: a clear one, all round. wall: solid pieces that come up in front. round: pieces that turn around them.
const LOOKS := {
	"field": {"shell": "#58b4ff"}, "green": {"shell": "#3df08c"}, "mind": {"shell": "#b070ff"}, "null": {"shell": "#f4f0dc"}, "spell": {"shell": "#ff9a2e"}, "space": {"shell": "#5468ff"},
	"hole": {"shell": "#1a1026", "thick": 1.9}, "soap": {"shell": "#bff4ff"}, "soak": {"shell": "#ffc23a"}, "holy": {"shell": "#ffe9a0"},
	"rock": {"wall": 5, "colours": ["#8d8a84", "#77746f", "#a19d94"], "box": Vector3(0.44, 1.5, 0.34), "rough": 0.12},
	"shard": {"wall": 6, "colours": ["#49c8e8", "#8fe8ff", "#2f9fd4"], "box": Vector3(0.36, 1.7, 0.26), "rough": 0.2}, "ice": {"wall": 5, "colours": ["#bfe6f7", "#e6f7ff", "#93cdea"], "box": Vector3(0.42, 1.55, 0.28), "rough": 0.1},
	"glass": {"wall": 3, "colours": ["#cfe4ee", "#e8f4fa"], "box": Vector3(0.66, 1.7, 0.05), "rough": 0.0, "mirror": true}, "scrap": {"wall": 5, "colours": ["#9a5a34", "#7f8a92", "#c9a23a", "#5b6670"], "box": Vector3(0.5, 1.4, 0.2), "rough": 0.25},
	"toy": {"wall": 5, "colours": ["#ff5f9e", "#35b8e8", "#ffd23a"], "box": Vector3(0.42, 1.4, 0.2), "rough": 0.0},
	"plates": {"round": 18, "near": 0.62, "colours": ["#aab6c1", "#8794a0", "#c4ced6"], "box": Vector3(0.36, 0.44, 0.04), "speed": 2.2},
	"sheets": {"round": 26, "colours": ["#fbf6e6", "#f0e9d2"], "box": Vector3(0.26, 0.34, 0.012), "speed": 5.0},
	"dots": {"round": 90, "near": 0.6, "colours": ["#6f7c88", "#9fb0be"], "box": Vector3(0.09, 0.09, 0.04), "speed": 3.0}}

const SHELL := preload("res://powers/looks/shield.gdshader")
static var _ball: ArrayMesh

var kind: String
var strength: float
var show: PowerShow
var who: Fighter
var grown := 0.0
var _look: Dictionary
var _material: ShaderMaterial
var _root: Node3D
var _bits: Array = []        # [node, angle, height, out, how it leans]
var _clock := 0.0
var _hit := 9.0
var _way := Vector3.FORWARD
var _shut := false


## Does the power put something in front of them, and not change their body?
static func only(power: String) -> bool: return KINDS.has(power) and not power.begins_with("body_") and power != "void"


static func on(power: String, how_strong: float, with: PowerShow, fighter: Fighter) -> PowerGuard:
	if not KINDS.has(power): return null
	var g := PowerGuard.new()
	g.kind = KINDS[power]
	g._look = LOOKS[g.kind]
	g.strength = how_strong
	g.show = with
	g.who = fighter
	g._build()
	return g


## How far out it reaches: from just around the body to a dome several people fit under.
func size() -> float: return 0.72 + 0.4 * PowerShow.size(strength)


func _build() -> void:
	_root = Node3D.new()
	show.add_child(_root)
	if _look.has("shell"):
		if _ball == null: _ball = _facets()
		var mi := MeshInstance3D.new()
		mi.mesh = _ball
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_material = ShaderMaterial.new()
		_material.shader = SHELL
		_material.set_shader_parameter("colour", Color(_look.shell))
		_material.set_shader_parameter("thick", _look.get("thick", 1.0) * (0.6 + 0.4 * PowerShow.size(strength)))
		mi.material_override = _material
		_root.add_child(mi)
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var n: int = _look.get("wall", _look.get("round", 0))
	for i in n:
		var g := Mesher.new()
		var box: Vector3 = _look.box
		if _look.has("wall"): box *= Vector3(1, dice.randf_range(0.82, 1.12) if _look.rough > 0.0 else 1.0, 1) * (0.62 + 0.38 * size())
		g.box(Vector3(0, box.y * 0.5 if _look.has("wall") else 0.0, 0), box, Color(_look.colours[i % _look.colours.size()]), Mesher.PLAIN, dice.randf(), true)
		var mi := g.instance(_root, "Bit")
		if _look.get("mirror", false):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#dfeaf2")
			m.metallic = 1.0
			m.roughness = 0.04
			mi.material_override = m
			var f := Mesher.new()              # a dark frame, or it is only a pale board
			for x in [-1.0, 1.0]: f.box(Vector3(x * box.x * 0.5, box.y * 0.5, 0), Vector3(0.05, box.y + 0.05, 0.08), Color("#5a4630"), Mesher.PLAIN, 0.0, true)
			for y in [0.0, 1.0]: f.box(Vector3(0, box.y * y, 0), Vector3(box.x, 0.05, 0.08), Color("#5a4630"), Mesher.PLAIN, 0.0, true)
			f.instance(mi, "Frame")
		mi.scale = Vector3.ONE * 0.001
		if _look.has("wall"): _bits.append([mi, (i - (n - 1) * 0.5) * 0.42, 0.0, 0.0, Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * _look.rough])
		else: _bits.append([mi, i * 2.4, lerpf(0.2, 1.75, (i + 0.5) / n), dice.randf_range(0.92, 1.08), Vector3(dice.randf_range(-0.3, 0.3), dice.randf_range(-0.3, 0.3), 0)])


## A ball of 80 flat pieces. The colour of a corner says which corner it is, so that the shader can draw the seams.
static func _facets() -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, f.size(), 3):
		var a: Vector3 = p[f[i]].normalized()
		var b: Vector3 = p[f[i + 1]].normalized()
		var c: Vector3 = p[f[i + 2]].normalized()
		var ab := (a + b).normalized()
		var bc := (b + c).normalized()
		var ca := (c + a).normalized()
		for q in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
			for k in 3:
				s.set_color([Color.RED, Color.GREEN, Color.BLUE][k])
				s.add_vertex(q[k])
	return s.commit()


## It stopped something that came from there. `hard` is 1 for an ordinary punch.
func hit(from: Vector3, hard := 1.0) -> void:
	_hit = 0.0
	_way = ((from - who.middle()) * Vector3(1, 0.4, 1)).normalized()
	if _material:
		_material.set_shader_parameter("hit_at", who.middle() + _way * size())
		_material.set_shader_parameter("hit_hard", clampf(hard, 0.4, 1.6))


## It goes down, or breaks.
func close() -> void: _shut = true

func gone() -> bool: return _shut and grown <= 0.0

func off() -> void:
	if is_instance_valid(_root): _root.queue_free()
	_bits.clear()


func tick(dt: float) -> void:
	_clock += dt
	_hit += dt
	grown = clampf(grown + (-dt * 3.5 if _shut else dt * 2.8), 0.0, 1.0)
	var out := size()
	if _material:
		_root.global_position = who.middle() + Vector3.UP * 0.02
		_root.scale = Vector3(out, maxf(out, 1.12), out) * (1.0 + 0.05 * exp(-_hit * 9.0) * sin(_hit * 45.0))
		_material.set_shader_parameter("grown", grown)
		_material.set_shader_parameter("hit_age", _hit)
		return
	_root.global_position = Vector3(who.root.x, who.root.y, who.root.z)
	_root.rotation.y = who.heading if _look.has("wall") else 0.0
	var jolt := exp(-_hit * 8.0)
	for i in _bits.size():
		var b: Array = _bits[i]
		var u := smoothstep(0.0, 1.0, clampf(grown * 1.6 - 0.6 * i / _bits.size(), 0.0, 1.0))
		if _look.has("wall"):
			b[0].position = Vector3(b[1], -1.7 * (1.0 - u), 0.72 - 0.35 * absf(b[1]) - 0.1 * jolt)
			b[0].rotation = Vector3(b[4].x - 0.06 * jolt, b[1] * 0.55 + b[4].y, b[4].z)
			b[0].scale = Vector3.ONE * maxf(u, 0.001)
		else:
			var a: float = b[1] + _clock * _look.speed
			# What comes at them is met: the pieces crowd to that side for a moment.
			var toward := atan2(_way.x, _way.z)
			a = lerp_angle(a, toward + (fposmod(b[1], 1.6) - 0.8), 0.75 * exp(-_hit * 4.0))
			b[0].position = Vector3(sin(a), 0, cos(a)) * 0.8 * out * _look.get("near", 1.0) * b[3] + Vector3.UP * (b[2] * (0.7 + 0.3 * out) + 0.05 * sin(_clock * 3.0 + i))
			b[0].rotation = Vector3(b[4].x, a + b[4].y, 0)
			b[0].scale = Vector3.ONE * maxf(u, 0.001)
