class_name LookStage
extends Node3D
## A small piece of street that shows the test world as it is, and draws one use of one power on it.

const SPOTS := {0: Vector3(0.6, 0, 1.0), 1: Vector3(3.3, 0, -1.9), 2: Vector3(-2.9, 3.0, -3.2), 3: Vector3(-0.5, 0, 3.6), 4: Vector3(4.4, 0, 1.8), 5: Vector3(-4.2, 0, 1.6), 6: Vector3(0.2, 0, -2.2)}
const STANDS := [Vector3(-2.1, 0, 0.3), Vector3(2.0, 0, 0.2), Vector3(0, 0, 0), Vector3(0.6, 0, 0.4), Vector3(1.0, 0, -1.3), Vector3(-0.5, 0, 0.3)]
const COATS := ["#3f74c9", "#d8453c", "#cfa36a", "#4f9a5a", "#8b909c", "#7a5aa8"]
const SKIN := ["#c98f63", "#f1c9a5", "#8a5a3c", "#e0ac80", "#5f3e2b", "#e0ac80"]
const HAIR := ["#2b211d", "#6b4126", "#c99a4b", "#8f8f92", "#8c3a22", "#2b211d"]

var world: EffectWorld
var report: Array = []
var shown: Array[PowerLook] = []
var _people: Dictionary = {}
var _strength := 1.0
static var _plain: Dictionary = {}


## before is the world as it was, so people can be seen where they stood. Returns false when nothing happened.
func open(id: String, index: int, strength: float, seconds := PowerLook.SECONDS, loud := false) -> bool:
	_ground()
	_strength = strength
	var tried := UseReport.try_scenes(id, index, strength)
	world = tried[0]
	report = tried[1]
	for p: Dictionary in world.people:
		if p.at <= 6 and (p.id < 2 or p.id == 4 or _is_in_report(p.id)):
			_people[p.id] = _person(p)
	for done: Dictionary in report:
		var hits: Array[Vector3] = []
		for i: int in done.people:
			hits.append(where(world.people[i]))
		if hits.is_empty():
			for i: int in done.places:
				if i <= 6 and hits.size() < 4:
					hits.append(SPOTS[i] * Vector3(1, 0, 1))
		if hits.is_empty() and not done.items.is_empty() and done.effect != "make_thing":
			hits.append(where(world.people[1]))
		var look := PowerLook.make(id, done.effect, strength, where(world.people[0]) * Vector3(1, 1, 1), hits, seconds, loud and shown.is_empty(), index if shown.is_empty() else 0)
		add_child(look)
		shown.append(look)
	return not report.is_empty()


func set_strength(s: float) -> void:
	for look: PowerLook in shown:
		look.set_strength(s)


func says() -> String:
	for done: Dictionary in report:
		if not done.always:
			return done.says
	return "" if report.is_empty() else str(report[0].says)


func _is_in_report(id: int) -> bool:
	return report.any(func(d: Dictionary) -> bool: return id in d.people)


func where(p: Dictionary) -> Vector3:
	if p.at == 0:
		return STANDS[p.id % 6] + (Vector3(1.1, 0, 0.9) if p.id >= 6 else Vector3.ZERO)
	return SPOTS.get(p.at, Vector3(4.6, 0, -0.6)) + Vector3(0.3 * (p.id % 3), 0, 0)


## Dressed and posed by the test world: hurt people lie down, stone is grey, the tiny are tiny.
func _person(p: Dictionary) -> Node3D:
	var node := Node3D.new()
	var body := Node3D.new()
	node.add_child(body)
	var i: int = p.id % 6
	var stone := world.has(p, "stone")
	var hidden := world.stat(p, "hide") >= 1.0
	var paint := func(hex: String) -> Color: return Color(Color("#8d8f94") if stone else Color(hex), 0.18 if hidden else 1.0)
	for s: float in [-1.0, 1.0]:
		_box(body, Vector3(s * 0.14, 0.4, 0), Vector3(0.21, 0.8, 0.25), paint.call("#36405a"))
		_box(body, Vector3(s * 0.36, 1.12, 0), Vector3(0.16, 0.7, 0.2), (paint.call(COATS[i]) as Color).darkened(0.12))
	_box(body, Vector3(0, 1.12, 0), Vector3(0.54, 0.74, 0.32), paint.call(COATS[i]))
	_box(body, Vector3(0, 1.68, 0), Vector3(0.36, 0.38, 0.36), paint.call(SKIN[i]))
	_box(body, Vector3(0, 1.9, -0.02), Vector3(0.41, 0.14, 0.42), paint.call(HAIR[i]))
	if p.id == 0:
		_box(body, Vector3(0, 0.95, -0.24), Vector3(0.6, 1.15, 0.05), paint.call("#f0bf3f"))
	node.position = where(p)
	node.rotation.y = PI / 2 if p.id == 0 else -PI / 2
	if p.dead or p.level <= EffectWorld.DOWN or world.has(p, "asleep"):
		body.rotation.x = -PI / 2
		body.position.y = 0.16
	if world.has(p, "tiny"):
		node.scale = Vector3.ONE * 0.35
	if p.id == 0 and report.any(func(d: Dictionary) -> bool: return d.effect == "grow_self"):
		node.scale = Vector3.ONE * (1.1 + 0.4 * PowerLook.reach(_strength))
	if p.id == 0 and report.any(func(d: Dictionary) -> bool: return d.effect == "shrink_self"):
		node.scale = Vector3.ONE * (0.55 - 0.1 * PowerLook.reach(_strength))
	add_child(node)
	return node


func _ground() -> void:
	_box(self, Vector3(0, -0.15, 0), Vector3(9.4, 0.3, 7.4), Color("#4a4e59"))
	_box(self, Vector3(0, -0.02, -3.0), Vector3(9.4, 0.2, 1.4), Color("#c9c4b8"))
	for x: float in [-3.4, -0.6, 2.2]:
		_box(self, Vector3(x, 0.005, 1.7), Vector3(1.3, 0.02, 0.14), Color("#efe9d8"))


func _box(to: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var key := color.to_html()
	if not _plain.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.95
		if color.a < 1.0:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_plain[key] = mat
	mesh.material = _plain[key]
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	to.add_child(node)
