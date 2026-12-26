extends Node
## Runs one attack from wind-up to rest: builds the street, poses the attacker, then hands over to the Stage.

const ForceSim = preload("../sim/force_sim.gd")
const Street = preload("../sim/street.gd")
const Ragdoll = preload("figure.gd")
const Stage = preload("stage.gd")

const HERO := {"suit": Color("2f55b8"), "trim": Color("d83a34"), "skin": Color("c98f63"), "hair": Color("2a1d18"), "cape": Color("d83a34")}
const BRUTE := {"suit": Color("6d3f8f"), "trim": Color("2b2733"), "skin": Color("9fc76b"), "mask": Color("9fc76b"), "sleeve": Color("9fc76b")}
const LOCALS := [
	{"suit": Color("e0a030"), "legs": Color("3b4a66"), "trim": Color("3b2d28"), "skin": Color("e0b08a"), "hair": Color("6b3f22")},
	{"suit": Color("4c9a83"), "legs": Color("4a4038"), "trim": Color("2b2b2b"), "skin": Color("8a5a3c"), "hair": Color("1c1614")},
	{"suit": Color("d9d4c8"), "legs": Color("5a6b8c"), "trim": Color("5c3a2a"), "skin": Color("f0c8a4"), "hair": Color("c98a3a")},
]
const IDLE := {}
const LIFT := {"l": Vector3(0.0, 1.95, -0.3), "r": Vector3(0.0, 1.95, 0.3), "step": 0.5, "drop": 0.06}
const COCK := {"l": Vector3(-0.35, 1.85, -0.3), "r": Vector3(-0.35, 1.85, 0.3), "lean": -0.16, "step": 0.8, "drop": 0.14}
const HURL := {"l": Vector3(0.75, 1.5, -0.25), "r": Vector3(0.75, 1.5, 0.25), "lean": 0.3, "step": 1.1, "drop": 0.18}
const FIST := {"l": Vector3(0.35, 1.25, -0.2), "r": Vector3(-0.3, 1.15, 0.35), "lean": -0.08, "step": 0.8, "drop": 0.14, "twist": -0.13}
const JAB := {"l": Vector3(-0.1, 1.05, -0.35), "r": Vector3(0.78, 1.38, 0.05), "lean": 0.26, "step": 1.15, "drop": 0.18, "twist": 0.16}
const GATHER := {"l": Vector3(0.12, 1.05, -0.16), "r": Vector3(0.12, 1.05, 0.16), "step": 0.7, "drop": 0.16, "lean": 0.02}
const BLAST := {"l": Vector3(0.68, 1.32, -0.13), "r": Vector3(0.68, 1.32, 0.13), "lean": 0.16, "step": 1.1, "drop": 0.2}

var sim: ForceSim
var stage: Stage
var hero: Ragdoll
var kind := "throw"
var t := 0.0
var hit_at := 1.5             # seconds of wind-up
var _glow: MeshInstance3D
var _ring: MeshInstance3D
var _wave: MeshInstance3D


## people: [{at, weight, tough, look}], the first one is the target.
func begin(seed_value: int, attack: String, push: float, aim: Vector3, people: Array, buildings := true) -> void:
	kind = attack
	sim = ForceSim.new(seed_value)
	if buildings:
		Street.build(sim)
	for p: Dictionary in people:
		sim.add_body(p.at, p.get("weight", 80.0), p.get("tough", 1.0))
	if kind == "throw":
		sim.bodies[0].pos = Vector3(0.45, 2.0, 0)
	stage = Stage.new()
	add_child(stage)
	stage.setup(sim)
	for i in people.size():
		stage.add_figure(i, people[i].look, -1.0)
	hero = Ragdoll.new()
	stage.add_child(hero)
	hero.setup(Vector3(0, 0, 0), HERO)
	match kind:
		"throw": sim.throw(0, push, aim)
		"punch": sim.punch(0, push, aim)
		"blast": sim.blast(Vector3(0.7, 1.3, 0), aim, push)
	sim.resolve()
	if kind == "blast":
		_glow = _ball(0.5, Color("7ff0ff"))
		_ring = _ball(1.0, Color(0.5, 0.95, 1.0, 0.35))
		_wave = _ball(1.0, Color(0.75, 1.0, 1.0, 0.25))


## Call every frame with seconds already slowed down or sped up.
func advance(dt: float) -> void:
	t += dt
	var u := t / hit_at
	match kind:
		"throw":
			if u < 0.45:
				hero.blend(LIFT, LIFT, 0.0)
			elif u < 0.8:
				hero.blend(LIFT, COCK, smoothstep(0.45, 0.8, u))
			else:
				hero.blend(COCK, HURL, minf(pow((u - 0.8) / 0.2, 2.0), 1.0))
			if u < 1.0:
				var hands := (hero.pts[Ragdoll.HA_L] + hero.pts[Ragdoll.HA_R]) * 0.5
				stage.figures[0].held(hands + Vector3(0, 0.2, 0), 0.16 + 0.03 * sin(t * 9.0))
		"punch":
			hero.blend(IDLE, FIST, smoothstep(0.2, 0.7, u)) if u < 0.88 else hero.blend(FIST, JAB, minf((u - 0.88) / 0.12, 1.0))
		"blast":
			hero.blend(IDLE, GATHER, smoothstep(0.0, 0.4, u)) if u < 0.88 else hero.blend(GATHER, BLAST, minf((u - 0.88) / 0.12, 1.0))
			_energy(u)
	hero.draw(dt)
	if u < 1.0:
		for id: int in stage.figures:
			stage.figures[id].draw(dt)
	stage.playing = u >= 1.0
	stage.advance(dt)


func finished() -> bool:
	return stage.clock > 0.0 and stage.clock > sim.time + 0.3


func _energy(u: float) -> void:
	var hands := (hero.pts[Ragdoll.HA_L] + hero.pts[Ragdoll.HA_R]) * 0.5
	_glow.position = hands + Vector3(0.12, 0, 0)
	_glow.visible = u < 1.06
	_glow.scale = Vector3.ONE * (0.15 + 0.75 * smoothstep(0.25, 0.95, u) + 0.06 * sin(t * 60.0))
	var w := (t - hit_at) / 0.32
	for n: MeshInstance3D in [_ring, _wave]:
		n.visible = w > 0.0 and w < 1.0
		var lag := 0.8 if n == _wave else 1.0
		var x := clampf(w * lag, 0.0, 1.0) * 14.0
		n.position = Vector3(0.7 + x * 0.6, 1.3, 0)
		n.scale = Vector3(0.6 + x * 0.42, 0.4 + x * 0.4, 0.4 + x * 0.42)
		n.transparency = clampf(w, 0.0, 1.0)


func _ball(r: float, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 14
	mesh.rings = 7
	mesh.radius = r * 0.5 if r < 1.0 else 1.0
	mesh.height = mesh.radius * 2.0
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	stage.add_child(m)
	return m
