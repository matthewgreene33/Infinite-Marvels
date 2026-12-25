class_name PowerWounds
extends RefCounted
## Wounds on somebody that close when a power really heals them. `left` is how much of the hurt is still there, 1 to 0.
## Call tick() after the Fighter is drawn. off() takes them away.

const SPOTS := [[Fighter.PELVIS, Fighter.CHEST, "torso", Vector3(0.12, 0.08, 0.17), Vector3(0.2, 0.07, 0.03), 0.5], [Fighter.PELVIS, Fighter.CHEST, "torso", Vector3(-0.1, -0.1, 0.17), Vector3(0.16, 0.06, 0.03), -0.4],
	[Fighter.CHEST, Fighter.HEAD, "head", Vector3(-0.1, 0.1, 0.18), Vector3(0.11, 0.05, 0.03), 0.6], [Fighter.SH_L, Fighter.EL_L, "", Vector3(0.09, 0.0, 0.02), Vector3(0.03, 0.17, 0.08), 0.2],
	[Fighter.HIP_R, Fighter.KN_R, "", Vector3(-0.02, 0.02, 0.13), Vector3(0.12, 0.1, 0.03), 0.3]]

var who: Fighter
var show: PowerShow
var left := 1.0
var glow := 0.0              # how strongly the healing shows on them right now
var _spots: Array = []


static func on(fighter: Fighter, with: PowerShow) -> PowerWounds:
	var w := PowerWounds.new()
	w.who = fighter
	w.show = with
	for s in SPOTS:
		var g := Mesher.new()
		g.box(Vector3.ZERO, s[4], Color("#a81e1e"), Mesher.PLAIN, 0.0, true, Basis(Vector3.BACK, s[5]))
		var holder := Node3D.new()
		fighter.add_child(holder)
		var mi := g.instance(holder, "Wound")
		mi.position = s[3]
		fighter._parts.append([holder, s[0], s[1], s[2]])
		w._spots.append([holder, mi])
	return w


func tick(_dt: float) -> void:
	# They close one after the other.
	for i in _spots.size(): _spots[i][1].scale = Vector3.ONE * clampf(left * _spots.size() - i, 0.001, 1.0)
	var m := show.skin(who)
	m.set_shader_parameter("held_colour", Color("#fff0b8"))
	m.set_shader_parameter("held", glow)


func off() -> void:
	for s in _spots:
		who._parts = who._parts.filter(func(q): return q[0] != s[0])
		s[0].queue_free()
	_spots.clear()
	show.skin(who).set_shader_parameter("held", 0.0)
