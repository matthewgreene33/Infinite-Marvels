class_name PowerHelper
extends RefCounted
## Whoever fights beside them: something they called up or made, or another one of themselves.
## Copies move exactly as they do. A helper has a will of its own and goes in when the simulation says it strikes.

## What a helper is made of. body is a look from PowerBody, coat its cloth, big how large it is at 50.
const MADE_OF := {"constructs": {"tint": "#3df08c"}, "ink": {"tint": "#1b1a24"}, "smoke_cloud": {"body": "body_smoke"}, "dreams": {"body": "phase"}, "paper": {"body": "body_paper"}, "other_worlds": {"body": "demon"},
	"summon": {"body": "body_wood"}, "wake_dead": {"tint": "#8fa08a"}, "talk_dead": {"body": "ghost"}, "grow_things": {"body": "rat", "big": 1.15}, "alive_things": {"body": "body_stone"}, "gear_sense": {"tint": "#8f9baa"}, "nanobots": {"body": "body_swarm"},
	"drawings": {"body": "body_paper"}, "toys": {"tint": "#ff8a3c", "big": 0.6}, "beast_partner": {"body": "werewolf"}, "make_life": {"body": "slime"}, "stories": {"body": "body_paper"}, "skeleton": {"tint": "#efe6cf"}, "mummy": {"tint": "#d8cba4"},
	"big_spirit": {"body": "ghost", "big": 1.5}, "giant_robot": {"body": "giant_robot", "big": 1.5}, "puppets": {"body": "body_wood", "big": 0.6}, "join_things": {"body": "body_junk"}, "tattoos": {"tint": "#2c5a63"}, "clay": {"tint": "#b8693f"}, "garbage": {"body": "body_junk"}, "super_smart": {"tint": "#aab6c1"}}

var show: PowerShow
var me: Fighter
var body: Fighter
var copy := false
var place := Vector3.ZERO    # where it keeps, from them: x to their left, z forward
var busy := false
var _look: PowerBody
var _size: PowerSize
var _up := 0.0
var _q: Dictionary


static func call_up(power: String, strength: float, on: PowerShow, who: Fighter, q: Dictionary) -> PowerHelper:
	var h := PowerHelper.new()
	var of: Dictionary = MADE_OF.get(power, {"tint": "#9aa3ad"})
	h._start(on, who, q, Vector3(1.25, 0, 1.5), false, of.get("tint", ""))
	if of.has("body"): h._look = PowerBody.on(of.body if PowerBody.has_look(of.body) else "body_stone", strength, on, h.body)
	h._size = PowerSize.of(h.body)
	h._size.now = 0.05
	h._size.to(of.get("big", 1.0) * (0.62 + 0.4 * PowerShow.size(strength)), 0.7)
	return h


static func copy_of(n: int, on: PowerShow, who: Fighter, q: Dictionary) -> PowerHelper:
	var h := PowerHelper.new()
	h._start(on, who, q, [Vector3(1.3, 0, -0.35), Vector3(-1.3, 0, -0.35), Vector3(2.3, 0, -1.2), Vector3(-2.3, 0, -1.2), Vector3(0.2, 0, -1.7)][n % 5], true, "")
	return h


func _start(on: PowerShow, who: Fighter, q: Dictionary, at: Vector3, same: bool, tint: String) -> void:
	show = on
	me = who
	copy = same
	place = at
	_q = q.duplicate(true)
	if not same: _q.merge({"hidden": false, "persona": -1, "role": ""}, true)
	body = Fighter.new()
	on.add_child(body)
	body.setup(who.id if same else who.id * 7 + 3, _q, _spot(), who.heading)
	if tint != "":
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.roughness = 0.7
		for c in body.find_children("*", "MeshInstance3D", true, false): c.material_override = m
	on.play("appear", body.middle(), 30.0)


func _spot() -> Vector3:
	var f := me.ahead()
	return Vector3(me.root.x, me.root.y, me.root.z) + f.cross(Vector3.UP) * -place.x + f * place.z


func tick(dt: float) -> void:
	_up = minf(_up + dt * 2.5, 1.0)
	if copy:
		# Out of the same spot, and then every move the same.
		var off := (_spot() - me.root) * smoothstep(0.0, 1.0, _up)
		body.root = me.root + off
		for i in 15: body.pts[i] = me.pts[i] + off
		body.draw()
		return
	if not busy:
		var far := _spot() - body.root
		body.root += far.limit_length(4.5 * dt)
		body.heading = lerp_angle(body.heading, me.heading, 1.0 - exp(-6.0 * dt))
		body.rest(PowerPoses.GUARD, 6.0)
	body.advance(dt)
	if _look: _look.tick(dt)
	if _size: _size.tick(dt)


## In to them in a few steps and hits. `waits` is a signal that gives the time that passed.
func strike(at: Fighter, waits: Signal) -> void:
	busy = true
	body.pose(PowerPoses.FIST_BACK, 14.0)
	var from := body.root
	var way := ((at.root - from) * Vector3(1, 0, 1)).normalized()
	var to := at.root - way * 0.95
	var t := 0.0
	var time := clampf(from.distance_to(to) / 7.0, 0.2, 0.7)
	while t < time:
		t += await waits
		body.heading = lerp_angle(body.heading, atan2(way.x, way.z), 0.3)
		body.root = from.lerp(to, smoothstep(0.0, 1.0, t / time))
	body.pose(PowerPoses.FIST_OUT, 32.0)
	t = 0.0
	while t < 0.09: t += await waits


func done() -> void: busy = false


func off() -> void:
	if _look: _look.off()
	if is_instance_valid(body): body.queue_free()
