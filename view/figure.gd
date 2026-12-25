class_name Figure
extends Node3D
## One low poly person. Shows what the simulation says: build, height, coat, uniform, mask, sleep, blows, death.

const COATS := {"red": "#d8453c", "green": "#4f9a5a", "grey": "#8b909c", "black": "#2c2d35", "blue": "#3f74c9", "tan": "#cfa36a"}
const SKIN := ["#f1c9a5", "#c98f63", "#8a5a3c", "#e0ac80", "#5f3e2b"]
const HAIR := ["#2b211d", "#6b4126", "#c99a4b", "#8f8f92", "#8c3a22"]

var id := 0
var room := -1
var _act := ""
var _way := PackedVector3Array()
var _length := 0.0
var _gone := 1.0             # how much of the way is walked, 0 to 1
var _body := Node3D.new()
var _legs: Array = []
var _mask: MeshInstance3D
var _tag := Label3D.new()
var _wearing := []
var _nudge := Vector3.ZERO
var owed := 0.0              # movement not drawn yet, because nobody could see it
var _load := ""              # what they carry
var _crate: MeshInstance3D = null
var foe: Figure = null       # the person they are fighting
var doubled := false         # a Fighter stands in for them
var seen := {}               # the last snapshot of them
var _move := ""              # the blow being shown
var _move_left := 0.0
const MOVE_TIME := 0.7
const REACH := 1.7           # how far apart two fighters stand


func setup(person: int, q: Dictionary) -> void:
	id = person
	seen = q
	add_child(_body)
	add_child(_tag)
	_dress(q)


## Everything about how someone looks that follows from who they are. Fighter dresses its double with this too.
static func colours(person: int, q: Dictionary) -> Dictionary:
	var hero: bool = q.get("persona", -1) >= 0
	var cop: bool = q.get("role", "") == "officer" and not hero
	return {
		hero = hero, cop = cop,
		skin = Color(SKIN[hash([person, 3]) % 5]),
		coat = Palettes.POLICE.darkened(0.15) if cop else Color(COATS.get(q.look.coat, "#8b909c")),
		legs = Color("#1f2a44") if cop else Color(["#36405a", "#5a4a42", "#23262e", "#6f7a8a"][hash([person, 4]) % 4]),
		hair = Color(HAIR[hash([person, 5]) % 5]),
		long_hair = hash([person, 6]) % 2 == 0,
		medic = q.get("role", "") in ["doctor", "nurse"],
		tall = {"short": 0.9, "tall": 1.12}.get(q.look.height, 1.0),
		wide = {"slim": 0.86, "heavy": 1.22}.get(q.look.build, 1.0),
	}


## What they wear. Called again when that changes, such as when a vigilante puts on the mask.
func _dress(q: Dictionary) -> void:
	_wearing = [q.look.coat, q.get("persona", -1)]
	for old in _body.get_children():
		_body.remove_child(old)
		old.queue_free()
	_legs.clear()
	var hero: bool = q.get("persona", -1) >= 0
	name = "Person%d" % id
	# People often share a tile. A small fixed offset keeps them apart.
	_nudge = Vector3(float(hash([id, 1]) % 100) / 100.0 - 0.5, 0, float(hash([id, 2]) % 100) / 100.0 - 0.5) * 1.4
	var c := colours(id, q)
	var cop: bool = c.cop
	var skin: Color = c.skin
	var coat: Color = c.coat
	var legs: Color = c.legs
	var hair: Color = c.hair
	var tall: float = c.tall
	var wide: float = c.wide
	_body.scale = Vector3(1, tall, 1)
	for s in [-1.0, 1.0]:
		var leg := Mesher.new()
		leg.box(Vector3(0, -0.36, 0), Vector3(0.21, 0.76, 0.25), legs)
		leg.box(Vector3(0, -0.72, 0.05), Vector3(0.23, 0.13, 0.36), Palettes.DARK)
		var l := leg.instance(_body, "Leg")
		l.position = Vector3(s * 0.14, 0.78, 0)
		var arm := Mesher.new()
		arm.box(Vector3(0, -0.28, 0), Vector3(0.16, 0.6, 0.2), coat.darkened(0.12))
		arm.box(Vector3(0, -0.62, 0), Vector3(0.15, 0.14, 0.18), skin, 1.0, 0.0, true)
		var a := arm.instance(_body, "Arm")
		a.position = Vector3(s * (0.27 * wide + 0.1), 1.42, 0)
		_legs.append([l, a, s])
	var g := Mesher.new()
	g.box(Vector3(0, 1.12, 0), Vector3(0.54 * wide, 0.74, 0.32 * wide), coat, 1.0, 0.0, true)
	g.box(Vector3(0, 1.68, 0), Vector3(0.36, 0.38, 0.36), skin, 1.0, 0.0, true)
	if cop:
		g.box(Vector3(0, 1.92, 0), Vector3(0.44, 0.14, 0.44), Palettes.POLICE.darkened(0.3))
		g.box(Vector3(0, 1.87, 0.26), Vector3(0.4, 0.05, 0.2), Palettes.DARK)
		g.box(Vector3(-0.13, 1.28, 0.17), Vector3(0.1, 0.12, 0.04), Palettes.GOLD)
	else:
		g.box(Vector3(0, 1.89, -0.02), Vector3(0.41, 0.15, 0.42), hair)
		if c.long_hair: g.box(Vector3(0, 1.66, -0.2), Vector3(0.41, 0.46, 0.1), hair, 1.0, 0.0, true)
		if c.medic: g.box(Vector3(0, 0.95, 0), Vector3(0.6 * wide, 0.62, 0.38 * wide), Color("#f4f6f8"), 1.0, 0.0, true)
	if hero:   # a cape, a hood and a bright emblem, in the persona's colour
		var cape := coat.lightened(0.12)
		g.quad(Vector3(-0.3, 1.5, -0.2), Vector3(0.3, 1.5, -0.2), Vector3(0.52, 0.2, -0.62), Vector3(-0.52, 0.2, -0.62), cape, Vector3(0, 0.3, -1))
		g.quad(Vector3(-0.3, 1.5, -0.19), Vector3(0.3, 1.5, -0.19), Vector3(0.52, 0.2, -0.61), Vector3(-0.52, 0.2, -0.61), cape.darkened(0.35), Vector3(0, -0.3, 1))
		g.box(Vector3(0, 1.2, 0.18), Vector3(0.24, 0.24, 0.05), Palettes.GOLD, Mesher.GLOW)
	g.instance(_body, "Body")
	var m := Mesher.new()
	m.box(Vector3(0, 1.75, -0.01), Vector3(0.5, 0.56, 0.52), coat.darkened(0.25) if hero else Color("#18181d"), 1.0, 0.0, true)
	m.box(Vector3(0, 1.75, 0.25), Vector3(0.34, 0.1, 0.05), Color("#f4f0e6"))
	_mask = m.instance(_body, "Mask")
	_tag.text = str(q.get("name", ""))
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 64
	_tag.outline_size = 20
	_tag.pixel_size = 0.013
	_tag.visible = false


## Rank stacks the names of people who stand together.
func tag(col: Color, rank := 0) -> void:
	_tag.position.y = 2.7 + rank * 1.15
	_tag.visible = col.a > 0.0
	if _tag.visible: _tag.modulate = col


## Puts them somewhere without a walk, such as where a fight left them.
func stand_at(at: Vector3, turn: float) -> void:
	position = Vector3(at.x, position.y, at.z)
	rotation.y = turn
	_way = PackedVector3Array([position - _nudge])
	_gone = 1.0


## Plays one move of a fight. "hurt" and "missed" are what the other person shows.
func play(move: String) -> void:
	_move = move
	_move_left = MOVE_TIME


func update(q: Dictionary, way: PackedVector3Array, smooth: bool) -> void:
	room = int(q.room)
	seen = q
	_act = q.act
	if _wearing != [q.look.coat, q.get("persona", -1)]: _dress(q)
	_mask.visible = q.hidden
	_carry(q.get("carry", ""))
	if visible: owed = 0.0
	elif owed > 0.0:   # catch up before setting off again
		if not _way.is_empty(): position = _way[-1] + _nudge
		owed = 0.0
	if not smooth or _way.is_empty():
		position = way[way.size() - 1] + _nudge
		_way = PackedVector3Array([way[way.size() - 1]])
		_gone = 1.0
		return
	var from := position - _nudge
	_way = PackedVector3Array([from])
	for v in way:
		if v.distance_to(_way[_way.size() - 1]) > 0.02: _way.append(v)
	_length = 0.0
	for i in _way.size() - 1: _length += _way[i].distance_to(_way[i + 1])
	# Someone fallen or fighting has only been pushed a step by the drawing, so they do not walk back.
	_gone = 0.0 if _length > (3.0 if _act in ["fight", "down", "dead"] else 0.02) else 1.0


## A crate in both arms while they are moving food or goods for work.
func _carry(what: String) -> void:
	if what == _load: return
	_load = what
	if _crate: _crate.queue_free()
	_crate = null
	if what == "": return
	var g := Mesher.new()
	g.box(Vector3(0, 1.12, 0.48), Vector3(0.7, 0.46, 0.5), Color("#b98a55"), 1.0, 0.0, true)
	g.box(Vector3(0, 1.38, 0.48), Vector3(0.56, 0.1, 0.38), Color("#7fbf5a") if what == "food" else Color("#5b62b5"))
	_crate = g.instance(self, "Crate")


func advance(share: float, clock: float, size: float, dt := 0.0) -> void:
	scale = Vector3.ONE * size
	var walking := _gone < 1.0
	if walking:
		_gone = minf(1.0, _gone + share)
		var left := _gone * _length
		for i in _way.size() - 1:
			var leg := _way[i].distance_to(_way[i + 1])
			if left <= leg or i == _way.size() - 2:
				position = _way[i].lerp(_way[i + 1], clampf(left / maxf(leg, 0.001), 0, 1)) + _nudge
				var dir := _way[i + 1] - _way[i]
				if dir.length() > 0.01: rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.35)
				break
			left -= leg
	if is_instance_valid(foe) and not walking:
		var to := foe.position - position
		if to.length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.3)
		if to.length() < REACH and to.length() > 0.05: position -= to.normalized() * (REACH - to.length()) * 0.2
	var lying := _act in ["sleep", "down", "dead"] and not walking
	_body.rotation.x = -PI / 2 if lying else 0.0
	_body.position.y = (0.35 if _act == "sleep" else 0.16) if lying else (absf(sin(clock * 9.0 + id)) * 0.06 if walking else 0.0)
	var up := _act in ["rob", "swoop"] and not walking
	for l in _legs:
		var swing: float = sin(clock * 9.0 + id) * 0.6 * l[2] if walking else 0.0
		l[0].rotation.x = swing
		l[1].rotation.x = -swing if not up else (-1.4 if l[2] > 0 else 0.0)
		if _load != "" and not lying: l[1].rotation.x = -1.25
	_body.position.z = 0.0
	if _act == "fight" and not walking:   # guard up, weight shifting
		_body.position.y = absf(sin(clock * 5.0 + id)) * 0.05
		for l in _legs:
			l[0].rotation.x = 0.28 * l[2]
			l[1].rotation.x = -1.9
	_move_left = maxf(0.0, _move_left - dt)
	if _move_left > 0.0 and not lying: _pose(sin((1.0 - _move_left / MOVE_TIME) * PI))


## How far into the move they are, from 0 to 1 and back.
func _pose(k: float) -> void:
	match _move:
		"strike", "disarm":
			_legs[1][1].rotation.x = lerpf(-1.9, -1.45, k) if k > 0.5 else -1.9 + k
			_body.position.z = k * 0.75
			_body.rotation.x = k * 0.22
		"shove", "grab", "throw":
			for l in _legs: l[1].rotation.x = -1.5
			_body.position.z = k * 0.8
			_body.rotation.x = k * 0.3
		"shoot", "draw":
			_legs[1][1].rotation.x = -1.57 - k * 0.25
			_legs[0][1].rotation.x = 0.0
		"surrender":
			for l in _legs: l[1].rotation.x = -3.0
		"dodge", "missed":
			_body.position.z = -k * 0.7
			_body.rotation.x = -k * 0.35
		"hurt":
			_body.position.z = -k * 0.9
			_body.rotation.x = -k * 0.6
