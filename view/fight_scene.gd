class_name FightScene
extends Node3D
## Plays one fight up close. The simulation runs five seconds of it, this acts them out beat by beat, and only then the next five run.
## It never invents a result: every hit, miss, block, fall, wall, shot and ending comes from an event.
## What it does choose is how a hit in the leg or the head looks, how they step around, and where the camera is.

signal over
signal _ticked(dt: float)

const FLOOR := 0.17
const GUARD := {
	"trained": {"l": Vector3(0.16, 0.14, 0.44), "r": Vector3(-0.15, 0.1, 0.28), "lean": 0.1, "drop": 0.1, "stance": 0.3, "wide": 0.2},
	"masked": {"l": Vector3(0.2, 0.02, 0.46), "r": Vector3(-0.2, 0.16, 0.2), "lean": 0.16, "drop": 0.17, "stance": 0.38, "wide": 0.24},
	"brawler": {"l": Vector3(0.38, -0.02, 0.36), "r": Vector3(-0.4, -0.1, 0.24), "lean": 0.24, "drop": 0.12, "stance": 0.26, "wide": 0.27},
	"plain": {"l": Vector3(0.22, 0.04, 0.36), "r": Vector3(-0.22, 0.0, 0.24), "lean": 0.06, "drop": 0.06, "stance": 0.22, "wide": 0.19},
	"scared": {"l": Vector3(0.12, 0.3, 0.42), "r": Vector3(-0.12, 0.28, 0.38), "lean": -0.12, "drop": 0.08, "stance": 0.3, "wide": 0.16}}
## Each blow: how it is drawn back, how it lands, how far apart they stand, and which hand or foot arrives.
const BLOWS := {
	"cross": [{"r": Vector3(-0.32, 0.02, -0.12), "twist": -0.65, "lean": -0.05}, {"r": Vector3(0.0, 0.34, 0.95), "twist": 0.75, "lean": 0.4, "stance": 0.42}, 1.12, Fighter.HA_R],
	"hook": [{"r": Vector3(-0.66, 0.1, -0.05), "twist": -0.8, "lean": 0.05, "drop": 0.12}, {"r": Vector3(0.2, 0.32, 0.6), "twist": 1.15, "lean": 0.3, "side": 0.12}, 0.95, Fighter.HA_R],
	"uppercut": [{"r": Vector3(-0.2, -0.5, 0.0), "twist": -0.55, "drop": 0.34, "lean": 0.22}, {"r": Vector3(-0.02, 0.62, 0.5), "twist": 0.7, "drop": -0.02, "lean": 0.12}, 0.85, Fighter.HA_R],
	"gut": [{"r": Vector3(-0.3, -0.3, -0.2), "twist": -0.7, "drop": 0.2, "lean": 0.12}, {"r": Vector3(0.0, -0.12, 0.85), "twist": 0.8, "drop": 0.24, "lean": 0.36}, 1.0, Fighter.HA_R],
	"knee": [{"l": Vector3(0.25, 0.1, 0.6), "r": Vector3(-0.25, 0.1, 0.6), "lean": 0.2}, {"l": Vector3(0.2, -0.15, 0.45), "r": Vector3(-0.2, -0.15, 0.45), "lean": 0.02, "kick": Vector3(-0.08, 0.62, 0.32), "kicking": 1.0}, 0.72, Fighter.KN_R],
	"kick": [{"kick": Vector3(-0.4, 0.4, -0.3), "kicking": 0.9, "lean": 0.02, "twist": -0.5}, {"kick": Vector3(0.12, 0.42, 0.85), "kicking": 1.0, "lean": -0.22, "twist": 0.7}, 1.05, Fighter.FT_R],
	"hammer": [{"r": Vector3(-0.25, 0.62, -0.2), "twist": -0.5, "lean": -0.12}, {"r": Vector3(-0.02, 0.0, 0.8), "twist": 0.7, "lean": 0.42, "drop": 0.12}, 1.0, Fighter.HA_R],
	"stab": [{"r": Vector3(-0.34, -0.25, -0.22), "twist": -0.7, "drop": 0.12}, {"r": Vector3(-0.02, -0.02, 0.9), "twist": 0.7, "lean": 0.36, "stance": 0.42}, 1.25, Fighter.HA_R],
	"slash": [{"r": Vector3(-0.66, 0.3, 0.05), "twist": -0.8}, {"r": Vector3(0.35, 0.08, 0.7), "twist": 1.0, "lean": 0.3}, 1.2, Fighter.HA_R],
	"jab": [{"l": Vector3(0.2, 0.05, 0.2)}, {"l": Vector3(0.02, 0.3, 0.95), "twist": -0.45, "lean": 0.26}, 1.15, Fighter.HA_L]}

const BEHIND := 10.5         # metres from the camera to what it looks at, when it stands behind somebody

var _gunline := []           # [shooter, target] while a shot is being shown, so both are in the picture
var last_shot := {}           # how the last bullet was drawn, for the checks
var f: Dictionary            # the fight, as the simulation keeps it
var main: Node
var cast := {}               # person id -> Fighter
var styles := {}
var fallen := {}             # people who end the fight on the ground: id -> Fighter
var log := []                # what was shown, for the check that it matches the events
var touches := []            # [move, metres of air between them at the instant it lands], for the check
var drives := true           # false while the viewer moves the camera by hand
var _noise := Noises.new()
var _slow := 1.0
var _slowed := 1.0           # _slow, reached smoothly
var _tempo := 1.0           # how fast this moment plays, from sim/brawl.gd pace()
var _tempo_goal := 1.0
var _freeze := 0.0
var _clinch := -1            # who is being held
var _busy := {}              # people whose pose a blow is using
var _moves := {}             # id -> [from, to, seconds, passed]
var _flights := {}           # id -> [from, to, height, seconds, passed]
var _tumbles := {}           # id -> PowerAir, for somebody knocked out of the sky
var _followed := -1          # who the camera went to last, and when
var _followed_at := -9.0
var _rush := 0.0             # somebody is racing in through the air: the view widens a little
var _rolls := {}             # id -> how far round somebody in the air has rolled
var _ring := RingMoves.new(self)
var _next := {}              # the blow that follows in the same second, or {}
var _shown := {}             # blows already drawn together with another
var _clash_view := false     # two powers push against each other: the camera stays beside them
var showing := {}            # the event on screen, for the checks
var _clock := 0.0
var _turn := 0.0
var _tilt := 0.5
var _close := 0.0            # 1 when the camera is right on top of a big blow
var _trail: MeshInstance3D
var _trail_of := []          # [fighter, point]
var _trail_pts := []
var _at := {}                # id -> the tile the simulation has them on in the beat being shown
var _going := {}             # id -> [points still to run through, speed]
var _pinned := -1            # who is held on the ground
var _hold := ""              # the kind of hold
var _things := []            # one node for each loose thing, in the order the simulation keeps them
var _helper := -1
var _chase: Car = null         # or with this car
var _goal_up := {}           # id -> metres above the street they are on their way to
var _alt := {}               # and where they are now
var _wings := {}             # id -> PowerAir, for whoever is in the air
var _hold_pose := {}         # id -> the pose they keep in the air while a move is shown
var _aloft := []             # [who carries, who hangs from their hands]
var _solid: Array[Car] = []    # cars thrown in this fight, which nobody passes through
var _fallen := -1            # who lies in the street, while the other is still upstairs
var _follow := -1            # the camera stays with this one while they fly through things
var _lamp: OmniLight3D
var _blocks := []
var _lead := -1              # who shot last
var _behind := false         # the camera is behind them, because the two are far apart
var _aside := 0.38           # and this much to one side
var _clear := 0.0            # metres in front of the camera kept free of trees
var _pools: PoolBars
var _shot_age := 0.0
var _shot_len := 4.0
var _orbit := 1.0
var _held_view := 0.0        # seconds since the camera last chose a new side
var _pull := 3.0             # how closely the camera keeps up
var _drift := {}             # how fast each part of the camera is moving
var _show: PowerShow         # the redone power effects, on the clock of the fight
var _steel := {}             # id -> how far metal has spread over them, for those whose skin really took a blow
var _holds := {}             # id -> [PowerHold, whether they cannot get out of it any more]
var _sizes := {}             # id -> PowerSize of somebody who is not their usual size, or who has to bend down to them
var _quakes: Array = []       # walls coming apart
var _shudder := 0.0           # how hard the ground shakes the picture, in metres
var _touch: PowerTouch        # a power that throws nothing, while it works
var _helpers := {}           # id -> [PowerHelper]: copies of them, or whatever they called up
var _guards := {}            # id -> PowerGuard that is up
var _rates := {}             # id -> [how fast time goes for them, until this moment of _clock]
var _worn := {}              # id -> what a power really made of their body in this fight: stone, claws, flames
var _luck := RandomNumberGenerator.new()


var group: Array = []          # the fights shown here: one, or several that share the person gone for


## Whether something came out of one of the fights on screen.
func mine(e: Dictionary) -> bool: return group.any(func(g): return g.start in e.causes)


func begin(fight: Dictionary, from: Node) -> void:
	f = fight
	main = from
	_luck.seed = f.start
	add_child(_noise)
	main.city.watch_cars(true)
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	var start: Dictionary = main.live.w.events[f.start]
	group = [f]
	if f.has("group"): group = main.live.w.fights.filter(func(g): return g.on and g.get("group", -1) == f.group)
	for g in group: _enter_fight(g)
	for id in cast: cast[id].heading = _toward(cast[id], cast[_other(id)])
	_lamp = OmniLight3D.new()       # so a fight at night can be seen
	_lamp.omni_range = 11.0
	_lamp.light_color = Color("#ffe9cf")
	_lamp.light_energy = 0.0
	add_child(_lamp)
	_show = PowerShow.new()
	add_child(_show)
	for t in f.things: _things.append(_lay(t))
	_choose_view(true)
	if start.d.get("power", "") != "" or cast[f.a].middle().distance_to(cast[f.b].middle()) > 9.0:
		_lead = f.a          # far apart from the start: open from behind the one who came for the other
		_behind = true
		var mid := _look_past(_lead, true)
		if drives:
			main.cam.focus = mid
			main.cam.turn = _turn
			main.cam.tilt = _tilt
			main.cam.zoom_to(BEHIND)
	if drives: main.cam.zoom_to(main.cam.reach * 1.35)       # it draws in while they face each other
	_run()


## Everybody in one of the fights shown here gets a fighter to draw them with.
func _enter_fight(g: Dictionary) -> void:
	var began: Dictionary = main.live.w.events[g.start]
	for i in 2:
		var id: int = [g.a, g.b][i]
		if cast.has(id): continue
		styles[id] = began.d.styles[i] if began.d.has("styles") else "plain"
		_cast(id)
	if began.d.tool != "": cast[g.a].hold(began.d.tool)


## Shows a single blow between two people who are not in a fight. For the film of the force rule.
func show_one(from: Node, a: int, b: int, e: Dictionary) -> void:
	main = from
	f = {"a": a, "b": b, "on": true, "beat": -1, "start": 0, "things": [], "track": []}
	add_child(_noise)
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	add_child(_trail)
	_lamp = OmniLight3D.new()
	add_child(_lamp)
	for id in [a, b]:
		styles[id] = "plain"
		_cast(id)
	for id in cast: cast[id].heading = _toward(cast[id], cast[_other(id)])
	_choose_view(true)
	await _wait(0.6)
	var to := Vector2i(e.d.from[0], e.d.from[1])
	if to != _at[a]:
		_go(a, to)
		await _wait(0.75)
	await _exchange(e)


func _cast(id: int) -> Fighter:
	var figure: Figure = main.city.figure_of(id)
	var g := Fighter.new()
	add_child(g)
	# The figure may still be on its way, or have been sitting in a car. Then start from where they really are.
	var here := _tile(main.live.w.people[id].pos)
	var seen := Vector3(figure.position.x, here.y, figure.position.z)
	g.setup(id, figure.seen, seen if seen.distance_to(here) < 3.0 else here, figure.rotation.y)
	g.limp = main.live.w.brawl.has_mark(main.live.w.people[id], "leg")
	figure.doubled = true
	cast[id] = g
	_at[id] = main.live.w.people[id].pos
	var tag := Label3D.new()
	tag.text = figure.seen.name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 48
	tag.outline_size = 16
	tag.pixel_size = 0.0055
	tag.modulate = Color("#ffd9a0")
	tag.name = "Tag"
	g.add_child(tag)
	return g


func _other(id: int) -> int:
	if id == f.a: return f.b
	if id == f.b: return f.a
	for i in range(group.size() - 1, -1, -1):
		var g: Dictionary = group[i]
		if id == g.a: return g.b
		if id == g.b: return g.a
	return f.a

func _toward(a: Fighter, b: Fighter) -> float: return atan2(b.root.x - a.root.x, b.root.z - a.root.z)


# --- time ---

## Real seconds in; the fighters may get fewer, for a pause or slow motion.
func tick(dt: float) -> void:
	_freeze -= dt
	# Everybody moves at their own pace. Falling is falling, so a body in the air is not slowed as much.
	_tempo = lerpf(_tempo, maxf(_tempo_goal, 0.92) if not _flights.is_empty() else _tempo_goal, 1.0 - exp(-7.0 * dt))
	_slowed = lerpf(_slowed, _slow, 1.0 - exp(-14.0 * dt))
	var g := 0.0 if _freeze > 0.0 else dt * _slowed * _tempo
	_clock += g
	if g > 0.0: _animate(g)
	_film(dt)
	_shake_view(dt)
	for q in _quakes: q.tick(g)
	if _show and g > 0.0:
		for id in _worn: _worn[id].tick(g)
		for id in _holds: _holds[id][0].tick(g)
		if _touch:
			_touch.tick(g)
			if _touch.over: _touch = null
		for id in _helpers:
			for h in _helpers[id]: h.tick(g)
		for id in _guards.keys():
			_guards[id].tick(g)
			if _guards[id].gone():
				_guards[id].off()
				_guards.erase(id)
		_show.tick(g)
		for id in _steel:
			_steel[id] = minf(_steel[id] + g * 5.0, 9.0)
			var skin := _show.skin(cast[id])
			skin.set_shader_parameter("origin", cast[id].pts[Fighter.CHEST])
			skin.set_shader_parameter("metal", _steel[id])
	if g > 0.0: _ticked.emit(g)


func _wait(seconds: float) -> void:
	while seconds > 0.0: seconds -= await _ticked


func _animate(dt: float) -> void:
	for id in _moves.keys():
		var m: Array = _moves[id]
		m[3] += dt
		var u := clampf(m[3] / m[2], 0.0, 1.0)
		cast[id].root = m[0].lerp(m[1], 1.0 - pow(1.0 - u, 2.0) if m[4] else smoothstep(0.0, 1.0, u))
		if u >= 1.0: _moves.erase(id)
	for id in cast: _climb(cast[id], dt)
	for id in _going.keys():
		var g: Fighter = cast[id]
		var m: Array = _going[id]
		# Gets going and slows down again, like anybody with a weight.
		var ahead := 0.0
		var last := g.root
		for q in m[0]:
			ahead += Vector2(q.x - last.x, q.z - last.z).length()
			last = q
		if m.size() < 3: m.append(1.2)
		m[2] = minf(move_toward(m[2], m[1], 16.0 * dt), sqrt(18.0 * ahead) + 0.4)
		var left: float = m[2] * dt
		while left > 0.0 and not m[0].is_empty():
			var way: Vector3 = m[0][0] - g.root
			way.y = 0.0
			if way.length() <= left:
				left -= way.length()
				g.root = Vector3(m[0][0].x, g.root.y, m[0][0].z)
				m[0].pop_front()
			else:
				g.root += way.normalized() * left
				left = 0.0
				if m[1] > 2.6: g.heading = lerp_angle(g.heading, atan2(way.x, way.z), 1.0 - exp(-14.0 * dt))
		if m[0].is_empty(): _going.erase(id)
	for id in cast:
		var g: Fighter = cast[id]
		if g.ragdoll:
			if _flights.has(id):
				var m: Array = _flights[id]
				m[4] += dt
				var u := clampf(m[4] / m[3], 0.0, 1.0)
				var at: Vector3 = m[0].lerp(m[1], u)
				at.y = lerpf(m[0].y, m[1].y if m.size() > 5 else g.root.y + 0.27, u * u) + m[2] * 4.0 * u * (1.0 - u)
				if _tumbles.has(id) and u < 0.86: _tumble(g, at, dt)
				else:
					_tumbles.erase(id)
					g.follow(at, dt)
				if u >= 1.0: _flights.erase(id)
			else: g.follow(g._mid, dt)
			_shoved(g)
			g.draw(dt)
			continue
		if _in_air(g, dt): continue
		g.arms_free = not _busy.has(id) and g.tool == ""
		if not _busy.has(id): _stand_guard(g)
		elif g.clip == "Fight_Idle_Loop": g.let_pose()
		var other: Fighter = cast.get(_other(id))
		var fast: bool = _going.has(id) and _going[id][1] > 2.6
		if fast and not _busy.has(id):
			var swing := sin(_clock * 15.0 + id) * 0.34
			g.rest({"lean": 0.3, "drop": 0.08, "stance": 0.05, "l": Vector3(0.24, -0.16, 0.16 + swing), "r": Vector3(-0.24, -0.16, 0.16 - swing)}, 16.0)
		if other and other != g and not fast and not g.has_meta("away"):
			g.heading = lerp_angle(g.heading, _toward(g, other), 1.0 - exp(-6.0 * dt))
		g.advance(dt * (_rates[id][0] if _rates.has(id) and _clock < _rates[id][1] else 1.0))
		_shoved(g)
	_keep_apart()
	_draw_sizes(dt)
	for id in cast:
		var tag: Label3D = cast[id].get_node("Tag")
		tag.global_position = _head_of(id) + Vector3.UP * (0.55 * maxf(_sizes[id].now if _sizes.has(id) else 1.0, 1.0))
		tag.pixel_size = 0.0055 * clampf(main.cam.global_position.distance_to(tag.global_position) / 13.0, 0.35, 2.6)
	_draw_trail()


const APART := 0.46          # metres between the middles of two bodies, at the closest
var worst_of := {}
var overlap := 0.0           # the deepest any fist, foot or body has been inside another, for the check


## Nothing passes through anybody. Bodies push each other off, and a fist or foot stops at what it meets, which is
## where the hit is.
func _keep_apart() -> void:
	var here: Array = cast.values()
	for i in here.size():
		for k in range(i + 1, here.size()):
			var a: Fighter = here[i]
			var b: Fighter = here[k]
			if a.ragdoll or b.ragdoll or _sizes.has(a.id) or _sizes.has(b.id): continue
			var between := (b.middle() - a.middle()) * Vector3(1, 0, 1)
			var way := between.normalized() if between.length() > 0.001 else a.ahead()
			# Heads and trunks: how far in the worst of them is, which a lean can do with the hips well apart.
			var deep := APART - between.length() if absf(b.middle().y - a.middle().y) <= 0.7 else 0.0
			for at in [Fighter.HEAD, Fighter.CHEST, Fighter.PELVIS]:
				deep = maxf(deep, b.depth(a.pts[at]) + 0.08)
				deep = maxf(deep, a.depth(b.pts[at]) + 0.08)
			if deep <= 0.0: continue
			a.shift(-way * deep * 0.5)
			b.shift(way * deep * 0.5)
	for a: Fighter in here:
		if a.ragdoll or _sizes.has(a.id): continue
		for b: Fighter in here:
			if a != b and not _sizes.has(b.id): a.stop_at(b)
		a.draw()
	# What folding the limb could not clear (the hip or shoulder was already too close) moves the whole of them back.
	for again in 4:
		for a: Fighter in here:
			if a.ragdoll or _sizes.has(a.id): continue
			for b: Fighter in here:
				if a == b or _sizes.has(b.id) or b.middle().distance_to(a.middle()) > 2.6: continue
				var worst := 0.0
				for limb in Fighter.LIMBS: worst = maxf(worst, b.depth(a.pts[limb[0]]))
				if worst > 0.02:
					a.shift(-((b.middle() - a.middle()) * Vector3(1, 0, 1)).normalized() * minf(worst, 0.2))
					a.stop_at(b)
					a.draw()
	for a: Fighter in here:
		if a.ragdoll or _sizes.has(a.id): continue
		for b: Fighter in here:
			if a == b or _sizes.has(b.id) or b.middle().distance_to(a.middle()) > 2.6: continue
			for limb in Fighter.LIMBS:
				var deep := b.depth(a.pts[limb[0]])
				overlap = maxf(overlap, deep)
				if deep > 0.03: worst_of[limb[0]] = worst_of.get(limb[0], 0) + 1


## People who are huge or tiny are drawn again at their real size, and whoever hits really gets a hand to the other.
func _draw_sizes(dt: float) -> void:
	if _sizes.is_empty(): return
	for id in [f.a, f.b]:
		if not _sizes.has(id) and cast.has(id): _sizes[id] = PowerSize.of(cast[id])
	for id in _sizes:
		var g: Fighter = cast[id]
		var z: PowerSize = _sizes[id]
		var foe: Fighter = cast.get(_other(id))
		var share := 0.0
		if foe and not g.ragdoll and _sizes.has(foe.id):
			var fz: PowerSize = _sizes[foe.id]
			var hand := Fighter.HA_L
			var near := INF
			for h in [Fighter.HA_L, Fighter.HA_R]:
				for i in [Fighter.HEAD, Fighter.CHEST, Fighter.PELVIS, Fighter.EL_L, Fighter.EL_R]:
					var far := g.pts[h].distance_to(foe.pts[i])
					if far < near:
						near = far
						hand = h
			share = smoothstep(0.75, 0.3, near)
			var to := fz.pivot() + (foe.middle() - fz.pivot()) * fz.now if fz.now < 0.7 else g.pts[hand]
			z.reach_for(to, hand, share if absf(z.now - 1.0) > 0.05 or fz.now < 0.7 else 0.0)
		else: z.reach_for(Vector3.ZERO, Fighter.HA_L, 0.0)
		z.tick(dt)


func _head_of(id: int) -> Vector3:
	return _sizes[id].point(Fighter.HEAD) if _sizes.has(id) else cast[id].pts[Fighter.HEAD]


## How much larger than usual the largest of them is.
func _larger() -> float:
	var most := 1.0
	for id in _sizes: most = maxf(most, _sizes[id].now)
	return most - 1.0


## The camera comes closer when one of them is tiny, but never so close that the other leaves the picture.
func _nearer() -> float:
	var least := 1.0
	for id in _sizes: least = minf(least, _sizes[id].now)
	return 0.62 + 0.38 * least


## A car pushes whoever is in its way along in front of it or aside.
func _shoved(g: Fighter) -> void:
	for car in _solid:
		if not is_instance_valid(car): continue
		var on: Vector3 = car.transform.affine_inverse() * g.middle() - BentCar.BODY
		var wide := Vector3(2.1, 0.75, 0.9) + Vector3.ONE * (0.3 if g.ragdoll else 0.4)
		if absf(on.x) >= wide.x or absf(on.y) >= wide.y or absf(on.z) >= wide.z: continue
		var best := Vector3.ZERO
		var least := INF
		for k in 3:
			var out := Vector3.ZERO
			out[k] = signf(on[k]) if on[k] != 0.0 else 1.0
			var way: Vector3 = car.basis * out
			if absf(way.y) > 0.75: continue          # not into the ground, nor onto the roof
			var flat := (way * Vector3(1, 0, 1)).normalized() * (wide[k] - absf(on[k])) / Vector2(way.x, way.z).length()
			if flat.length() < least:
				least = flat.length()
				best = flat
		g.shift(best)


## Between blows: weight on the toes, hands up as well as they still can.
func _stand_guard(g: Fighter) -> void:
	if _holds.has(g.id):
		_stand_held(g)
		return
	var how: String = styles.get(g.id, "plain")
	var p: Dictionary = GUARD[how].duplicate()
	g.tired = clampf(main.live.w.people[g.id].injury / 90.0, 0.0, 1.0)
	var pace: float = {"trained": 7.0, "masked": 5.0, "scared": 11.0}.get(how, 6.0)
	var b := sin(_clock * pace + g.id)
	p.drop += 0.03 + b * 0.025 + g.tired * 0.07
	p.side = sin(_clock * pace * 0.5 + g.id) * (0.05 if how != "scared" else 0.02)
	p.lean += g.tired * 0.14
	p.l += Vector3(0, -g.tired * 0.22 + b * 0.02, 0)
	p.r += Vector3(0, -g.tired * 0.2 - b * 0.02, 0)
	if g.id == _helper: p = {"lean": 0.1}
	if _pinned == g.id: return
	# People who know what they are doing stand like boxers. The rest hold their hands up as best they can.
	if how != "scared" and g.tool == "" and _clinch < 0 and _pinned < 0 and g.id != _helper and not _going.has(g.id):
		if g.clip != "Fight_Idle_Loop" or g._clip_goal == 0.0: g.play("Fight_Idle_Loop", _clock + g.id)
	elif g.clip == "Fight_Idle_Loop": g.let_pose()
	if _clinch < 0 and _pinned >= 0 and _pinned == _other(g.id) and g.id != _helper:       # kneeling on them
		g.rest({"drop": 0.46, "lean": 0.5, "stance": 0.24, "wide": 0.3, "l": Vector3(0.2, -0.42, 0.4), "r": Vector3(-0.2, -0.42, 0.4)}, 12.0)
		return
	if g.tool in ["pistol", "shotgun"]: p.r = Vector3(-0.1, 0.14, 0.62)
	elif g.tool != "": p.r += Vector3(-0.08, -0.1, 0.1)
	if _clinch >= 0 and g.id != _helper:
		var held := _clinch == g.id
		p.l = Vector3(0.24, 0.05 if held else 0.12, 0.5)
		p.r = Vector3(-0.24, -0.1 if held else 0.12, 0.5)
		p.side = sin(_clock * 8.0) * 0.1 * (1.0 if held else -0.6)
		p.lean = 0.2
		match _hold:
			"headlock":
				if held: p.merge({"lean": 0.72, "drop": 0.2, "nod": 0.2, "l": Vector3(0.3, -0.25, 0.4), "r": Vector3(-0.3, -0.25, 0.4)}, true)
				else: p.merge({"twist": 0.5, "lean": 0.12, "l": Vector3(0.0, 0.05, 0.42), "r": Vector3(0.05, 0.1, 0.5)}, true)
			"bear hug", "waist lock":
				if held: p.merge({"lean": -0.2, "nod": -0.2, "l": Vector3(0.5, 0.15, 0.3), "r": Vector3(-0.5, 0.15, 0.3)}, true)
				else: p.merge({"lean": 0.3, "drop": 0.16, "l": Vector3(0.05, -0.12, 0.56), "r": Vector3(-0.05, -0.16, 0.56)}, true)
			"arm lock":
				if held: p.merge({"lean": 0.55, "twist": -0.8, "side": -0.15, "r": Vector3(-0.1, 0.0, 0.55)}, true)
				else: p.merge({"lean": 0.08, "twist": 0.4, "l": Vector3(0.1, -0.1, 0.55), "r": Vector3(-0.05, -0.05, 0.6)}, true)
	g.rest(p, 9.0)


# --- the fight, one exchange after another ---

func _run() -> void:
	main.waiting.erase(f.start)
	_pools = PoolBars.new()
	_pools.names = [main.live.w.people[f.a].name, main.live.w.people[f.b].name]
	add_child(_pools)
	main.say(f.start)          # why it starts comes before the first blow, not after it
	await _wait(1.6)
	if "talk" in main and main.SPOKEN: await main.talk.opening(self)
	# Somebody who stepped in the moment it began did so before there was anything to draw it with.
	for id in range(f.start, main.live.w.events.size()):
		var early: Dictionary = main.live.w.events[id]
		if early.kind == "fight_move" and early.d.what == "help" and mine(early) and not log.has(id) and early.d.get("beat", 0) == 0:
			_enter_helper(early.d.who)
			log.append(id)
	while true:
		var fresh: Array = main.fight_tick()
		if f.has("group"):
			for g in main.live.w.fights:
				if g.get("group", -1) == group[0].group and not group.has(g):
					group.append(g)
					_enter_fight(g)
		fresh = fresh.filter(func(e): return e.kind == "fight" and group.any(func(g): return e.who == [g.a, g.b]) or mine(e) and e.kind in ["blow", "fight_move", "bystander", "broken_up", "car_thrown", "car_lands"] or e.kind == "car_hit" and group.any(func(g): return e.who[1] in [g.a, g.b]) and mine(e))
		var last: int = f.beat
		for g in group: last = maxi(last, g.beat)
		var tracks: Array = group.map(func(g): return g.track.duplicate())     # something else may step the city while this waits
		var bars: Array = f.get("bars", []).duplicate()
		var beats := 0
		for t in tracks: beats = maxi(beats, t.size())
		for i in beats:
			var beat: int = last - beats + 1 + i
			if i < bars.size(): _pools.show_bars(bars[i])
			# The others move first; the one they are all after is where the last of these fights left them.
			var there: Array = []
			for k in tracks.size():
				if i >= tracks[k].size(): continue
				if k > 0:
					for side in 2:
						var who: int = [group[k].a, group[k].b][side]
						if i < tracks[0].size() and who in [group[0].a, group[0].b]: continue          # the first fight has them
						var to := Vector2i(tracks[k][i][side][0], tracks[k][i][side][1])
						if to != _at[who] and not cast[who].ragdoll: _go(who, to)
						_at[who] = to
				if group[k].b == group[0].b: there = tracks[k][i][1]
			var track: Array = tracks[0][i].duplicate() if i < tracks[0].size() else [[], [], []]          # the first fight is over: the others have moved
			if i < tracks[0].size() and not there.is_empty(): track[1] = there
			await _show_beat(track, fresh.filter(func(e): return e.d.get("beat", last) == beat))
		if not group.any(func(g): return g.on): break
	await _wait(0.9)
	if "talk" in main and main.SPOKEN: await main.talk.closing(self)
	_leave()


## One second of it. First everybody goes where they went, then whatever they did to each other.
func _show_beat(track: Array, events: Array) -> void:
	var touch := events.filter(func(e): return e.kind == "blow" and e.d.move not in ["flee", "surrender"])
	for e in events:
		if e.kind == "fight_move" and e.d.what == "help": _enter_helper(e.d.who)
		if e.kind == "fight_move" and e.d.what == "pant" and cast.has(e.who[0]): _pant(cast[e.who[0]])
	var runs := false
	var ids := [group[0].a, group[0].b, _helper] if not group.is_empty() else [f.a, f.b, _helper]
	for i in 3:
		if ids[i] < 0 or track[i].is_empty() or not cast.has(ids[i]): continue
		var to := Vector2i(track[i][0], track[i][1])
		# Somebody pushed or thrown gets there by being pushed or thrown.
		if touch.any(func(e): return e.who[1] == ids[i] and e.d.hit and (e.d.move in ["shove", "throw", "slam"] or e.d.get("metres", 0.0) >= 1.0) or ids[i] in e.who and e.d.move in ["block", "clash"] and (e.d.get("metres", 0.0) >= 0.6 or e.d.has("back"))): continue
		# Whoever dives or lifts somebody is still where they were, and so is whoever they take along.
		if events.any(func(e): return ids[i] in e.who and (e.kind == "fight_move" and e.d.what in ["lift", "swoop"] or e.kind == "blow" and (e.d.get("dive", false) or e.d.move == "drop"))): continue
		if track[i].size() > 2 and not events.any(func(e): return ids[i] in e.who): _goal_up[ids[i]] = track[i][2]
		if to != _at[ids[i]] and not cast[ids[i]].ragdoll:
			runs = _go(ids[i], to) or runs
		_at[ids[i]] = to
	_open_doors()
	if events.is_empty():
		await _wait(0.55 if runs else 0.35)
		return
	if runs: await _wait(0.4 if touch.is_empty() else 0.25)
	for i in events.size():
		if _shown.has(events[i].id): continue
		for g in group:
			if g.start in events[i].causes: f = g
		_next = events[i + 1] if i + 1 < events.size() and events[i + 1].kind == "blow" else {}
		await _perform(events[i])
	_next = {}
	# Nobody drifts away from where the simulation has them.
	for i in 2:
		if track[i].is_empty() or not cast.has(ids[i]): continue
		_at[ids[i]] = Vector2i(track[i][0], track[i][1])
		var g: Fighter = cast[ids[i]]
		if track[i].size() > 2: _goal_up[ids[i]] = track[i][2]
		if not g.ragdoll and _clinch < 0 and _pinned < 0 and not _going.has(g.id) and g.root.distance_to(_spot(g.id)) > 1.5:
			_going[g.id] = [[_floor_at(g.root.lerp(_spot(g.id), 0.75), _spot(g.id))], 3.2]


## Runs along the way the simulation would walk it, so nobody cuts through a wall.
func _go(id: int, to: Vector2i) -> bool:
	if _goal_up.get(id, 0.0) > 0.5:          # straight through the air
		var there: Vector3 = _tile(to) + Vector3.UP * _alt.get(id, _goal_up[id])
		var gap: float = cast[id].root.distance_to(there)
		_run_to(id, there, clampf(gap / 14.0, 0.6, 1.2))
		return gap > 1.2
	var way := []
	for c in main.live.w.map.path(_at[id], to): way.append(_tile(c))
	if way.is_empty(): return false
	way[-1] += Vector3(_luck.randf_range(-0.3, 0.3), 0, _luck.randf_range(-0.3, 0.3))
	_moves.erase(id)
	var far: float = cast[id].root.distance_to(way[0]) + 2.0 * (way.size() - 1)
	_going[id] = [way, clampf(far / 0.75, 1.8, 6.5)]
	return far > 1.2


## Buildings open up as the fight runs into them.
func _open_doors() -> void:
	if not drives: return
	var want := []
	for id in [f.a, f.b]:
		if _goal_up.get(id, 0.0) > 0.5: continue       # over it, not in it
		var at: int = main.live.w.map.place_of(_at[id])
		if at >= 0 and at not in want: want.append(at)
	want.sort()
	var levels := {}
	for id in [f.a, f.b]:
		var at: int = main.live.w.map.place_of(_at[id])
		if at in want: levels[main.city._shell.get(at, at)] = main.live.w.map.level(_at[id])
	var other_floor := levels.keys().any(func(id): return main.city.levels.get(id, 0) != levels[id])
	main.city.levels.merge(levels, true)
	if want != main.opened or other_floor:
		main.opened = want
		main._open_places()
		_choose_view(false)


func _enter_helper(id: int) -> void:
	if cast.has(id) or main.city.figure_of(id) == null: return
	_helper = id
	_cast(id)
	styles[id] = "trained"


# --- loose things ---

func _lay(t: Dictionary) -> Node3D:
	var node: Node3D = Loose.shape(t.kind).instance(self, "Thing")
	node.position = _tile(Vector2i(t.at[0], t.at[1])) + Vector3(0, Loose.resting(t.kind), 0)
	node.rotation.y = hash([t.kind, t.at]) % 7
	node.visible = not t.gone and t.by < 0
	return node


## The node lying nearest to where the simulation says that thing was.
func _thing_at(kind: String, at: Array) -> Node3D:
	var best: Node3D = null
	for i in _things.size():
		if f.things[i].kind != kind or not _things[i].visible: continue
		if best == null or _things[i].position.distance_to(_tile(Vector2i(at[0], at[1]))) < best.position.distance_to(_tile(Vector2i(at[0], at[1]))): best = _things[i]
	return best


## Whatever they are holding falls at their feet.
func _let_fall(g: Fighter, at: Vector3) -> void:
	for i in _things.size():
		if f.things[i].kind == g.tool and not _things[i].visible:
			_things[i].visible = true
			_things[i].position = Vector3(at.x, g.root.y + Loose.resting(g.tool), at.z)
			break
	g.hold("")


func _perform(e: Dictionary) -> void:
	log.append(e.id)
	showing = e
	if "talk" in main and main.SPOKEN: main.talk.heard(e)
	if e.d.has("look") and cast.has(e.who[0]): _name_power(cast[e.who[0]], e.d.look.power)
	match e.kind:
		"blow": await _exchange(e)
		"fight_move": await _moved(e)
		"bystander": await _bystander(e)
		"car_hit": await _run_over(e)
		"car_thrown": await _throw_car(e)
		"broken_up":
			main.say(e.id)
			if cast.has(e.who[0]):
				var c: Fighter = cast[e.who[0]]
				_going.erase(c.id)
				var mid: Vector3 = (cast[f.a].middle() + cast[f.b].middle()) * 0.5
				_run_to(c.id, _floor_at(Vector3(mid.x, c.root.y, mid.z), c.root), 0.35)
				_busy[c.id] = true
				c.pose({"l": Vector3(0.75, 0.1, 0.1), "r": Vector3(-0.75, 0.1, 0.1), "drop": 0.1, "wide": 0.3}, 16.0)
				await _wait(0.3)
			_let_loose()
			for id in [f.a, f.b]:
				if cast[id].ragdoll: cast[id].rise()
				_back_off(cast[id], 1.1)
			_noise.play("block", 0.0, 0.7)
			await _wait(1.0)
		"fight": await _ending(e)


## What they did that was not a blow.
func _moved(e: Dictionary) -> void:
	var g: Fighter = cast[e.who[0]]
	match e.d.what:
		"up":
			if g.ragdoll:
				g.rise()
				await _wait(0.3)
		"take":
			await _arrive(g.id)
			_busy[g.id] = true
			g.pose({"drop": 0.46, "lean": 0.62, "r": Vector3(-0.1, -0.7, 0.5)}, 18.0)
			await _wait(0.2)
			var node := _thing_at(e.d.thing, e.d.to)
			if node: node.visible = false
			g.hold(e.d.thing)
			_noise.play("block", -6.0, 1.3)
			_busy.erase(g.id)
			await _wait(0.12)
		"door":
			var at := _tile(Vector2i(e.d.to[0], e.d.to[1]))
			_slam_door(at, absf(g.root.x - at.x) > absf(g.root.z - at.z))
			_noise.play("slam", -2.0, 1.2)
			await _wait(0.2)
		"topple":
			var node := _thing_at(e.d.thing, e.d.to)
			if node:
				node.visible = false
				_bits(node.position + Vector3.UP * 0.3, 12, Loose.colour(e.d.thing))
			_noise.play("crash", -3.0)
			await _wait(0.15)
		"cornered":
			_busy[g.id] = true
			g.pose({"lean": -0.2, "drop": 0.14, "l": Vector3(0.3, 0.2, 0.4), "r": Vector3(-0.3, 0.2, 0.4)}, 20.0)
			main.say(e.id)
			await _wait(0.45)
			_busy.erase(g.id)
		"shout":
			_busy[g.id] = true
			g.pose({"nod": -0.25, "lean": -0.1, "l": Vector3(0.2, 0.5, 0.3)}, 22.0)
			_speech(g, "HELP!")
			await _wait(0.4)
			_busy.erase(g.id)
		"help": main.say(e.id)
		"take_off", "climb", "land", "circle", "fly_off": await _rose(e, g)
		"lift": await _lift(e, g, cast[e.who[1]])
		"too_heavy":
			_busy[g.id] = true
			g.pose({"drop": 0.34, "lean": 0.5, "l": Vector3(0.2, -0.3, 0.5), "r": Vector3(-0.2, -0.3, 0.5), "nod": 0.2}, 18.0)
			main.city.mark(cast[e.who[1]].pts[Fighter.HEAD] + Vector3.UP * 0.6, "TOO HEAVY", Color("#ffd75a"))
			_noise.play("block", -2.0, 0.6)
			await _wait(0.5)
			_busy.erase(g.id)
		"shockwave": await _quake_under(e, g)
		"cover": main.say(e.id)
		"swoop":
			await _dive(e, g, cast[e.who[1]], false)
			_goal_up[g.id] = maxf(e.d.get("from_up", 3.0) * 0.6, 2.0)
			await _wait(0.4)
		"guard_up": await _guard_up(e, g)
		"swings_wild": await _swing_wild(e, g, cast[e.who[1]])
		"leaps_off", "climbs_off": await _over_the_roofs(e, g)


## They cannot tell where the other one is, so they swing at a copy, or at the air beside them.
func _swing_wild(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	if me.ragdoll or _holds.has(me.id): return
	var copies: Array = _helpers.get(foe.id, []).filter(func(h: PowerHelper) -> bool: return h.copy)
	var side := (foe.root - me.root).cross(Vector3.UP).normalized() * (1.0 if e.id % 2 else -1.0)
	var at: Vector3 = copies[e.id % copies.size()].body.root if not copies.is_empty() else me.root + (foe.root - me.root).limit_length(1.6) + side * 1.3
	var way := ((at - me.root) * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO: return
	_busy[me.id] = true
	main.say(e.id)
	var far := minf(maxf(me.root.distance_to(at) - 0.9, 0.0), 2.2)
	var to := _floor_at(me.root + way * far, me.root)
	me.heading = atan2(way.x, way.z)
	me.pose(PowerPoses.FIST_BACK, 15.0)
	_run_to(me.id, to, clampf(far / 5.0, 0.18, 0.45))
	await _wait(clampf(far / 5.0, 0.18, 0.45))
	me.heading = atan2(way.x, way.z)
	me.pose(PowerPoses.FIST_OUT, 32.0)
	_noise.play("swish", -4.0)
	await _wait(0.12)
	me.pose({"lean": 0.62, "twist": 1.2, "drop": 0.2, "side": 0.2}, 12.0)      # nothing there to stop the fist
	await _wait(0.28)
	_busy.erase(me.id)


## Waits until they have run where they were going.
func _arrive(id: int) -> void:
	var left := 1.0
	while _going.has(id) and left > 0.0: left -= await _ticked


func _speech(g: Fighter, words: String) -> void:
	var tag := Label3D.new()
	tag.text = words
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 72
	tag.outline_size = 22
	tag.pixel_size = 0.007
	add_child(tag)
	var left := 0.9
	while left > 0.0:
		left -= await _ticked
		tag.global_position = g.pts[Fighter.HEAD] + Vector3.UP * (1.1 - left * 0.2)
	tag.queue_free()


## Which power is being used, over whoever uses it, so that nobody has to guess where something came from.
func _name_power(g: Fighter, id: String) -> void:
	var tag := Label3D.new()
	tag.text = EffectWorld.catalog()[id].name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 56
	tag.outline_size = 18
	tag.modulate = Color("#8fe8ff")
	add_child(tag)
	var left := 1.8
	while left > 0.0 and is_instance_valid(g):
		left -= await _ticked
		tag.global_position = _head_of(g.id) + Vector3.UP * (1.0 * maxf(_sizes[g.id].now if _sizes.has(g.id) else 1.0, 1.0))
		tag.pixel_size = 0.0055 * clampf(main.cam.global_position.distance_to(tag.global_position) / 13.0, 0.35, 2.6)
	tag.queue_free()


## A door swings shut across the gap and stays shut for as long as it holds them up.
func _slam_door(at: Vector3, along_z: bool) -> void:
	var m := Mesher.new()
	m.box(Vector3(0.65, 1.0, 0), Vector3(1.3, 2.0, 0.1), Color("#a8653c"), 1.0, 0.0, true)
	m.box(Vector3(1.15, 0.95, 0.08), Vector3(0.1, 0.1, 0.1), Palettes.GOLD, 1.0, 0.0, true)
	var node: Node3D = m.instance(self, "Door")
	var shut := PI / 2 if along_z else 0.0
	node.position = at - Vector3(0.65, 0, 0).rotated(Vector3.UP, shut)
	var t := 0.0
	while t < 1.8:
		t += await _ticked
		node.rotation.y = shut + 1.5 * (pow(1.0 - minf(t / 0.12, 1.0), 2.0) + smoothstep(1.4, 1.75, t))
	node.queue_free()


## The middle of the tile the simulation has them on.
func _spot(id: int) -> Vector3: return _tile(_at[id]) + Vector3.UP * _goal_up.get(id, 0.0)

## Tiles upstairs are kept in rows beyond the edge of the city. This is where they really are.
func _tile(t: Vector2i) -> Vector3:
	var on: Vector2i = main.live.w.map.ground(t)
	return Vector3(on.x * 2.0 + 1.0, FLOOR + _storey(t), on.y * 2.0 + 1.0)


## How high the floor of this tile is above the ground floor.
func _storey(t: Vector2i) -> float: return main.live.w.map.level(t) * Geo.FLOOR_H


## A spot the simulation gives in metres on the plan of its floor.
func _on_plan(x: float, z: float) -> Vector3:
	var t := Vector2i(floori(x / 2.0), floori(z / 2.0))
	var on: Vector2i = (main.live.w.map.ground(t) - t) * 2
	return Vector3(x + on.x, FLOOR + _storey(t), z + on.y)


## The nearest place to `at` where there is floor to stand on, in the same room as `near`.
func _floor_at(at: Vector3, near: Vector3) -> Vector3:
	var m = main.live.w.map
	var stood := _cell(near)
	if near.y > FLOOR + 0.5 and m.level(stood) == 0: return Vector3(at.x, near.y, at.z)      # in the air, or on a roof
	var room: int = m.room_of(stood)
	for i in 11:
		var p := at.lerp(near, i / 10.0)
		p.y = near.y
		var ok := true
		for d in [Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(0, 0, 0.35), Vector3(0, 0, -0.35)]:
			var c := _cell(p + d)
			if not m.walkable(c) or m.room_of(c) != room: ok = false
		if ok: return p
	return near

func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(int(floor(p.x / 2.0)), int(floor(p.z / 2.0)))
	var level := roundi((p.y - FLOOR) / Geo.FLOOR_H)
	if level < 1: return c
	for t in main.live.w.map.towers:
		if t.rect.has_point(c) and level < t.floors: return main.live.w.map.on_floor(t, level, c - t.rect.position)
	return c


func _run_to(id: int, to: Vector3, seconds: float, ease_out := false) -> void:
	_going.erase(id)
	_moves[id] = [cast[id].root, to, maxf(seconds, 0.05), 0.0, ease_out]


func _exchange(e: Dictionary) -> void:
	var d: Dictionary = e.d
	var me: Fighter = cast[e.who[0]]
	var foe: Fighter = cast[e.who[1]]
	if d.move == "dodge":       # written from the side of the one who got out of the way
		me = cast[e.who[1]]
		foe = cast[e.who[0]]
	_at[me.id] = Vector2i(d.from[0], d.from[1]) if d.move != "dodge" else Vector2i(d.to[0], d.to[1])
	# Somebody who is about to be knocked away is still standing where they were.
	if d.get("metres", 0.0) < 1.0: _at[foe.id] = Vector2i(d.to[0], d.to[1]) if d.move != "dodge" else Vector2i(d.from[0], d.from[1])
	var ground: bool = _pinned >= 0
	_slip_out(me)
	_rates.erase(me.id)
	if me.ragdoll and not ground:
		me.rise()
		await _wait(0.4)
	_follow = -1
	_tempo_goal = main.live.w.brawl.pace(main.live.w.people[me.id])
	_choose_view(false)
	var hard: bool = d.dmg >= 11 or d.get("down", false) or not f.on and d.hit and d.dmg > 0
	if d.move in ["strike", "dodge", "block", "catch", "clash", "shove", "throw", "clinch", "smash"] and d.get("speed", 0.0) < 4.0 and not d.has("after") and d.get("with", "") != "powers" and me.root.distance_to(foe.root) > 1.7 and not _through_the_air(d, me, foe) and _clinch < 0 and not ground and not foe.ragdoll:
		await _meet(me, foe, 1.25)
	if foe.ragdoll and not ground and d.move in ["shove", "throw", "clinch", "dodge", "block", "catch", "clash"]:
		foe.rise()
		await _wait(0.4)
	# If the other one is coming back at them in the same second, their arm is already on its way.
	if not _next.is_empty() and _next.d.move in ["strike", "shove", "smash"] and _next.who[0] == foe.id and d.move in ["strike", "block", "dodge"] and not foe.ragdoll and not ground and _clinch < 0:
		foe.pose(BLOWS["cross" if hash(_next.id) % 2 else "hook"][0], 11.0)
		_lunge(foe, me, 1.0, 0.3)
	match d.move:
		"strike":
			if ground and _pinned == foe.id: await _ground_punch(e, me, foe)
			elif ground: await _kick_up(e, me, foe)
			else: await _strike(e, me, foe, hard)
		"dodge": await _swing_and_miss(me, foe, e.id)
		"block": await _ring.block(e, me, foe)
		"catch": await _ring.catch_fist(e, me, foe)
		"clash": await _ring.clash(e, me, foe)
		"shove": await _shove(e, me, foe, hard)
		"throw": await _throw(e, me, foe, hard)
		"slam": await _slam(e, me, foe, hard)
		"clinch", "grab": await _grab(e, me, foe)
		"takedown", "tackle": await _bring_down(e, me, foe)
		"pin": await _press(e, me, foe)
		"reverse": await _reverse(e, me, foe)
		"break_free": await _break_free(e, me, foe)
		"smash": await _smash(e, me, foe, hard)
		"hurl": await _hurl(e, me, foe, hard)
		"disarm": await _disarm(e, me, foe)
		"draw": await _draw_gun(e, me, foe)
		"shoot": await _shoot(e, me, foe)
		"flee": await _flee(e, me, foe)
		"surrender": await _surrender(e, me)
		"gadget": await _gadget(e, me, foe)
		"drop": await _let_drop(e, me, foe)
		"power": await _blast(e, me, foe, hard)
	_busy.clear()
	if d.get("metres", 0.0) >= 1.0: _at[foe.id] = Vector2i(d.to[0], d.to[1])
	# What the simulation says about the hold is what stays on screen.
	if d.get("pin", false): _pinned = d.held
	else:
		_pinned = -1
		_clinch = d.held if d.get("held") is int else -1      # a power that holds writes its own name there


# --- wrestling ---

## Up off the feet and down again, or into the wall if one is there.
func _slam(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	_busy = {me.id: true, foe.id: true}
	_lunge(me, foe, 0.6, 0.14)
	me.pose({"drop": 0.36, "lean": 0.36, "l": Vector3(0.12, -0.2, 0.6), "r": Vector3(-0.12, -0.2, 0.6)}, 18.0)
	await _wait(0.2)
	if not e.d.hit:
		foe.pose({"drop": 0.34, "lean": 0.34, "wide": 0.34, "stance": 0.36}, 26.0)
		me.pose({"drop": 0.2, "lean": 0.0}, 9.0)
		_noise.play("block", -3.0, 0.6)
		await _wait(0.4)
		return
	if e.d.get("into", "") != "" or e.d.has("through"):
		me.pose({"drop": 0.06, "lean": 0.5, "l": Vector3(0.2, 0.05, 0.9), "r": Vector3(-0.2, 0.05, 0.9), "stance": 0.44}, 26.0)
		_noise.play("swish", 0.0, 0.6)
		_lunge(me, foe, 0.7, 0.1)
		await _wait(0.08)
		_hit(e, me, foe, await _connect(e, me, foe, Fighter.HA_R, ""), hard)
		await _send(e, me, foe, true, 0.3)
		return
	await _connect(e, me, foe, Fighter.HA_R, "")      # hold of them before they leave the ground
	# Lifted: the body goes up over the shoulder, hangs there, and comes down on its back.
	_let_loose()
	_moves.erase(foe.id)
	_going.erase(foe.id)
	var way := me.ahead()
	foe.let_go(Vector3.UP * 3.0, Vector3.UP.cross(way) * -4.0)
	var top := me.root + Vector3.UP * 1.95 * me.tall - way * 0.1
	_flights[foe.id] = [foe.middle(), Vector3(top.x, top.y, top.z), 0.0, 0.32, 0.0, true]
	me.pose({"drop": 0.0, "lean": -0.12, "l": Vector3(0.24, 0.72, 0.05), "r": Vector3(-0.24, 0.72, 0.05), "wide": 0.26}, 16.0)
	_noise.play("swish", -2.0, 0.6)
	await _wait(0.42)
	var end := _stop(e) if e.d.has("stop") else _floor_at(me.root + way * 1.25, me.root)
	foe.jolt(Fighter.HEAD, way * 6.0 + Vector3.DOWN * 5.0)
	_flights[foe.id] = [foe.middle(), end, 0.12, 0.2, 0.0]
	me.pose({"drop": 0.34, "lean": 0.62, "l": Vector3(0.26, -0.3, 0.62), "r": Vector3(-0.26, -0.3, 0.62)}, 26.0)
	_noise.play("swish", 0.0, 0.5)
	await _wait(0.2)
	_hit(e, me, foe, end + Vector3.UP * 0.2, true)
	_noise.play("slam")
	_dust(end, 12)
	await _wait(0.1)
	_slow = 1.0
	_close = 0.0
	await _wait(0.45)


## Goes in low, from the front or from behind, and they both end up on the ground.
func _bring_down(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_let_loose()
	_busy = {me.id: true, foe.id: true}
	var chase: bool = e.d.move == "tackle"
	if chase:
		await _arrive(me.id)
		foe.set_meta("away", true)
		_run_to(foe.id, _floor_at(foe.root + foe.ahead() * 0.8, _spot(foe.id)), 0.3)
	me.pose({"drop": 0.42, "lean": 0.85, "l": Vector3(0.24, -0.1, 0.85), "r": Vector3(-0.24, -0.1, 0.85), "stance": 0.46}, 24.0)
	_lunge(me, foe, 0.62 if e.d.hit else 1.0, 0.26)
	_noise.play("swish", 0.0, 0.7)
	await _wait(0.26)
	if not e.d.hit:
		if chase:           # nothing but air
			me.let_go(me.ahead() * 4.0, Vector3.UP.cross(me.ahead()) * 3.0)
			_flights[me.id] = [me.middle(), _floor_at(me.root + me.ahead() * 1.4, me.root), 0.1, 0.35, 0.0]
			_drop_sound(0.33, me)
		else:
			foe.pose({"lean": 0.5, "stance": 0.5, "drop": 0.22}, 26.0)
			_back_off(foe, 0.4)
			_noise.play("block", -3.0, 0.8)
		await _wait(0.4)
		foe.remove_meta("away")
		return
	_hit(e, me, foe, await _connect(e, me, foe, Fighter.HA_R, ""), false)
	var way := (foe.root - me.root).normalized()
	_moves.erase(foe.id)
	_going.erase(foe.id)
	foe.let_go(way * 3.0, Vector3.UP.cross(way) * (4.0 if chase else -4.0))
	var end := _floor_at((foe.root + way * 0.9).lerp(_spot(foe.id), 0.35), _spot(foe.id))
	_flights[foe.id] = [foe.middle(), end, 0.25, 0.36, 0.0]
	_drop_sound(0.34, foe)
	await _wait(0.2)
	foe.remove_meta("away")
	_run_to(me.id, end - way * 0.45, 0.3)
	_pinned = foe.id
	_busy.clear()
	await _wait(0.4)


## Keeps them where they are.
func _press(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_let_loose()
	if not foe.ragdoll:
		await _meet(me, foe, 0.8)
		_knock_down(foe, (foe.root - me.root).normalized(), 0.5, Fighter.CHEST)
	var way := foe.middle() - me.root
	way.y = 0.0
	if way.length() > 0.7: _run_to(me.id, _floor_at(me.root + way - way.normalized() * 0.5, me.root), 0.25)
	_pinned = foe.id
	_busy.clear()
	await _wait(0.25)
	foe.jolt(Fighter.FT_L, Vector3(_luck.randf_range(-3, 3), 4, _luck.randf_range(-3, 3)))      # still fighting it
	foe.jolt(Fighter.HA_R, Vector3(_luck.randf_range(-4, 4), 3, _luck.randf_range(-4, 4)))
	_noise.play("block", -6.0, 0.6)
	await _wait(0.4)


func _ground_punch(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_busy[me.id] = true
	me.pose({"drop": 0.42, "lean": 0.3, "twist": -0.7, "r": Vector3(-0.3, 0.6, -0.05)}, 20.0)
	await _wait(0.2)
	me.pose({"drop": 0.48, "lean": 0.72, "twist": 0.6, "r": Vector3(-0.05, -0.5, 0.55)}, 36.0)
	_noise.play("swish", -2.0)
	await _wait(0.09)
	_hit(e, me, foe, await _connect(e, me, foe, Fighter.HA_R, e.d.part), false)
	foe.jolt(_point_id(e.d.part), Vector3(_luck.randf_range(-3, 3), 5, _luck.randf_range(-3, 3)))
	await _wait(0.25)


## From underneath: the knees and elbows still work.
func _kick_up(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_busy[foe.id] = true
	me.jolt(Fighter.KN_R, Vector3.UP * 8.0)
	# They are on their back, so whichever fist, knee or foot is nearest goes up to meet the other one.
	var spent := 0.0
	var met := [INF, Vector3.ZERO]
	while spent < 0.9:
		var with := Fighter.HA_R
		met[0] = INF
		for q in [Fighter.HA_L, Fighter.HA_R, Fighter.KN_L, Fighter.KN_R, Fighter.FT_L, Fighter.FT_R]:
			var g := foe.gap_to(me.striker(q))
			if g[0] < met[0]:
				met = g
				with = q
		if met[0] <= 0.0 and spent > 0.1: break
		me._vel[with] = (met[1] - me.pts[with]).normalized() * 9.0
		if spent > 0.15: foe.shift((me.middle() - foe.middle()).normalized() * Vector3(1, 0, 1) * 0.03)
		spent += await _ticked
	touches.append(["kick up", met[0], true])
	_hit(e, me, foe, met[1], false)
	foe.pose({"lean": 0.1, "nod": -0.4, "side": 0.25}, 30.0)
	await _wait(0.3)


func _reverse(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var ground: bool = _pinned >= 0
	if ground:
		me.jolt(Fighter.CHEST, Vector3(_luck.randf_range(-4, 4), 6, _luck.randf_range(-4, 4)))
		me.jolt(Fighter.KN_L, Vector3.UP * 7.0)
		_noise.play("block", -4.0, 0.7)
		await _wait(0.3)
		if not e.d.hit: return
		var spot := me.middle()           # rolls them over and comes up on top
		_pinned = -1
		foe.let_go(Vector3.UP * 2.0, me.ahead() * 6.0)
		_flights[foe.id] = [foe.middle(), _floor_at((Vector3(spot.x, foe.root.y, spot.z) + foe.to_world(Vector3(0.8, 0, 0))).lerp(_spot(foe.id), 0.35), _spot(foe.id)), 0.35, 0.35, 0.0]
		_drop_sound(0.33, foe)
		me.rise()
		_pinned = foe.id
		await _wait(0.45)
		return
	_busy = {me.id: true, foe.id: true}
	me.pose({"drop": 0.26, "twist": 0.9, "lean": 0.2}, 16.0)
	await _wait(0.18)
	if not e.d.hit:
		foe.pose({"drop": 0.24, "lean": 0.34, "twist": -0.3}, 18.0)
		_noise.play("block", -5.0, 0.7)
		await _wait(0.25)
		return
	_noise.play("swish", -3.0, 0.8)     # ducks under and comes out behind
	var a := me.root
	var b := foe.root
	var mid := (a + b) * 0.5
	for i in 4:
		var turn := PI * (i + 1) / 4.0
		_run_to(me.id, mid + (a - mid).rotated(Vector3.UP, turn), 0.07)
		_run_to(foe.id, mid + (b - mid).rotated(Vector3.UP, turn), 0.07)
		await _wait(0.075)
	_noise.play("block", -1.0, 0.65)
	_hold = "arm lock"
	_clinch = foe.id
	_busy.clear()
	await _wait(0.25)


func _break_free(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var ground: bool = _pinned >= 0
	if ground:
		for i in 2:
			me.jolt(Fighter.CHEST, Vector3(_luck.randf_range(-5, 5), 5, _luck.randf_range(-5, 5)))
			me.jolt([Fighter.KN_L, Fighter.KN_R][i], Vector3.UP * 8.0)
			await _wait(0.16)
		_noise.play("block", -4.0, 0.7)
		if not e.d.hit: return
		_pinned = -1
		foe.pose({"lean": -0.3, "drop": 0.2}, 24.0)
		_back_off(foe, 0.9)
		me.rise()
		await _wait(0.4)
		return
	_busy = {me.id: true, foe.id: true}
	me.pose({"drop": 0.28, "lean": 0.3, "l": Vector3(0.1, 0, 0.35), "r": Vector3(-0.1, 0, 0.35)}, 20.0)
	await _wait(0.18)
	if not e.d.hit:
		_noise.play("block", -5.0, 0.7)
		me.pose({"side": 0.2, "twist": 0.4}, 18.0)
		await _wait(0.2)
		return
	me.pose({"drop": 0.02, "lean": -0.1, "l": Vector3(0.7, 0.25, 0.2), "r": Vector3(-0.7, 0.25, 0.2)}, 34.0)
	foe.pose({"lean": -0.32, "l": Vector3(0.6, 0.3, 0.2), "r": Vector3(-0.6, 0.3, 0.2)}, 30.0)
	_noise.play("block", 0.0, 0.9)
	_let_loose()
	_back_off(me, 0.7)
	_back_off(foe, 0.6)
	await _wait(0.3)


# --- with whatever was lying there ---

func _smash(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	me.hold(e.d.thing)
	await _wind_up(me, foe, "hammer" if e.d.part != "leg" else "hook", hard)
	if not e.d.hit:
		_busy[foe.id] = true
		foe.pose({"drop": 0.42, "lean": 0.28, "side": 0.2}, 26.0)
		_keep_clear(me, foe, Fighter.HA_R, 0.35)
		await _land(me, foe, BLOWS.hammer, true)
		me.pose({"lean": 0.55, "drop": 0.2, "side": 0.2}, 14.0)
		if e.d.get("lost", false): _let_fall(me, me.root + me.ahead() * 0.9)
		await _wait(0.26)
		return
	await _land(me, foe, BLOWS.hammer if e.d.part != "leg" else BLOWS.hook)
	var at: Vector3 = await _connect(e, me, foe, Fighter.HA_R, e.d.part)
	_hit(e, me, foe, at, hard)
	if e.d.broke:
		_noise.play("crash", 1.0)
		_bits(at, 18, Loose.colour(e.d.thing))
		me.hold("")
	else:
		_noise.play("clang", -2.0, 0.8)
		if e.d.get("lost", false): _let_fall(me, foe.root)
	await _after(e, me, foe, hard)


func _hurl(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	me.hold(e.d.thing)
	_busy[me.id] = true
	me.heading = _toward(me, foe)
	me.pose({"r": Vector3(-0.3, 0.6, -0.3), "twist": -0.7, "lean": -0.15, "stance": 0.4}, 18.0)
	await _wait(0.24)
	me.pose({"r": Vector3(0.0, 0.25, 0.9), "twist": 0.8, "lean": 0.42}, 34.0)
	await _wait(0.06)
	me.hold("")
	_noise.play("swish", 1.0, 0.8)
	var node: Node3D = Loose.shape(e.d.thing).instance(self, "Flying")
	var from := me.pts[Fighter.HA_R]
	var aim := _point(foe, e.d.part) if e.d.hit else foe.pts[Fighter.HEAD] + me.ahead() * 1.6 + me.to_world(Vector3(_luck.randf_range(-0.8, 0.8), 0.2, 0))
	if not e.d.hit:
		_busy[foe.id] = true
		foe.pose({"drop": 0.44, "lean": 0.3}, 28.0)
	var need := maxf(from.distance_to(aim) / 13.0, 0.1)
	var t := 0.0
	while t < need:
		t += await _ticked
		var u := minf(t / need, 1.0)
		if e.d.hit: aim = _point(foe, e.d.part)
		node.position = from.lerp(aim, u) + Vector3.UP * sin(u * PI) * 0.35
		node.rotation += Vector3(0.5, 0.2, 0.3)
	node.queue_free()
	if e.d.hit: _hit(e, me, foe, aim, hard)
	if e.d.broke:
		_noise.play("crash")
		_bits(aim, 16, Loose.colour(e.d.thing))
	else:
		_noise.play("clang", -3.0, 0.8)
		for i in _things.size():
			if f.things[i].kind == e.d.thing and not _things[i].visible:
				_things[i].visible = true
				_things[i].position = _floor_at(Vector3(aim.x, foe.root.y, aim.z), foe.root) + Vector3.UP * Loose.resting(e.d.thing)
				break
	if e.d.hit: await _after(e, me, foe, hard)
	else: await _wait(0.25)


## Something out of a belt or a sleeve. What it does is the simulation's; this gives it a throw, a flash and a sound.
func _gadget(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_busy = {me.id: true}
	var kind: String = e.d.get("effect", "")
	var col: Color = {"shock": Color("#8fe3ff"), "smoke": Color("#b8bcc4"), "heal": Color("#8ff0a8"), "bind": Color("#f0e6c8"), "pull": Color("#ffd75a")}.get(kind, Color("#ffffff"))
	me.pose({"r": Vector3(0.0, 0.2, 0.85), "twist": 0.4, "lean": 0.15}, 26.0)
	await _wait(0.2)
	main.say(e.id)
	if kind in ["smoke", "heal"]: _dust(me.root + Vector3.UP * 0.6, 26 if kind == "smoke" else 6)
	else: main.city.flash(me.pts[Fighter.HA_R], foe.pts[Fighter.CHEST])
	_noise.play({"shock": "clang", "smoke": "swish"}.get(kind, "block"), 0.0, 1.2)
	if e.d.hit and kind in ["shock", "bind"]:
		_star(foe.pts[Fighter.CHEST], 0.35, col)
		_busy[foe.id] = true
		foe.pose({"lean": -0.1, "l": Vector3(0.12, -0.3, 0.1), "r": Vector3(-0.12, -0.3, 0.1)} if kind == "bind" else {"lean": -0.3, "nod": -0.4, "l": Vector3(0.6, 0.3, 0), "r": Vector3(-0.6, 0.3, 0)}, 30.0)
	await _wait(0.6)


## A shot of power. It goes where the simulation says it went, and what it met there is what breaks.
func _blast(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	if "helper" in e.d.get("power", []) and not _helpers.get(me.id, []).is_empty():
		await _helper_strikes(e, me, foe, hard)
		return
	if "leap" in e.d.get("power", []):
		await _leap_on(e, me, foe, hard)
		return
	if _slams_down(e, me):
		await _ground_slam(e, me, foe, hard)
		return
	_busy = {me.id: true}
	_lead = me.id
	if foe.ragdoll and not e.d.hit and foe.id != _pinned: foe.rise()
	me.pose({"l": Vector3(0.22, -0.1, 0.1), "r": Vector3(-0.22, -0.1, 0.1), "lean": -0.12, "drop": 0.2, "stance": 0.4}, 12.0)
	me.play("Spell_Simple_Enter")
	_noise.play("swish", -4.0, 0.5)
	var look: Dictionary = e.d.look
	if _show == null:
		_show = PowerShow.new()
		add_child(_show)
	# In the recorded move it is the left palm that points at the target.
	var effects: Array = look.did.map(func(x): return x.effect)
	var shot := PowerShot.of(look.power, look.strength, _show, me, Callable(), effects)
	if shot == null and "wound" in effects and not foe.ragdoll:
		await _cut(e, me, foe, hard)
		return
	if shot: shot.charge()
	if _touch: _touch.off()
	_touch = null if shot else PowerTouch.of(look.power, look.strength, _show, me, foe, effects)
	if e.d.hit and e.d.has("guard") and _is_steel(e.d.guard) and not _steel.has(foe.id): _steel[foe.id] = 0.0
	_wear(look, me)
	if e.d.hit and e.d.has("guard"): _wear(e.d.guard, foe)
	var past := Vector3.ZERO
	if not e.d.hit: past = _tile(Vector2i(look.did[0].to[0][0], look.did[0].to[0][1])) + Vector3.UP * 1.1
	await _wait(0.12 if not e.d.has("clash") else 0.02)
	if not e.d.hit: past = _step_aside(me, foe, past)
	await _wait(0.3 if not e.d.has("clash") else 0.05)      # it is on its way already
	if _touch: _touch.act()
	else: me.play("Spell_Simple_Shoot")
	if _touch == null: me.pose({"l": Vector3(0.1, 0.16, 0.86), "r": Vector3(-0.1, 0.16, 0.86), "lean": 0.24, "drop": 0.16, "stance": 0.44}, 30.0)
	var landed: Vector3 = foe.root
	if not e.d.hit: landed = past - Vector3.UP * 1.1
	main.say(e.id)
	if "fog" in effects or look.power == "fog": _swallow(me, foe, landed, e.d.hit, look.strength)
	if shot:
		await _wait(0.12)        # the arm goes out first
		var end: Vector3 = foe.middle() if e.d.hit else landed + Vector3.UP * 1.1
		if not e.d.hit: end = _judged(e, me, foe) if e.d.has("size") else _wide_of(me, foe, end, not e.d.struck.broke.is_empty())
		shot.fire(end)
		if not e.d.hit: touches.append(["beam" if _seen_apart(foe, me.pts[Fighter.HA_L], end) else "beam, crossing them on screen", _air(foe, me.pts[Fighter.HA_L], end), false])
		await _wait(shot.seconds())
		shot.land(foe.middle() if e.d.hit else end, (end - me.pts[Fighter.HA_L]).normalized(), foe if e.d.hit else null, e.d.get("alight", false))
	elif _touch:
		_touch.go(e.d.hit, landed + Vector3.UP * 1.1)
		await _wait(0.4)
	else: await _wait(0.2)       # nothing crosses the street. What it does shows on the one it is done to.
	if _touch == null: me.pose({"l": Vector3(0.16, 0.3, 0.6), "r": Vector3(-0.16, 0.3, 0.6), "lean": -0.08}, 14.0)
	for b in e.d.struck.broke: _break(b)
	_bring_walls_down(e, foe.root)
	if e.d.hit: _did_to(e, me, foe)
	if e.d.hit and not foe.ragdoll and _takes(e) != "":
		if _touch == null: _touch = PowerTouch.plain(look.power, look.strength, _show, me, foe)
		_touch.landed([_takes(e)])
		_busy[foe.id] = true
	if e.d.hit and e.d.dmg == 0 and e.d.get("metres", 0.0) < 1.0:      # it did not hurt, so nobody reels
		main.say(e.id)
		await _wait(0.9)
	elif e.d.hit:
		_hit(e, me, foe, _point(foe, e.d.part), hard)
		if e.d.get("metres", 0.0) >= 1.0:
			if e.d.metres >= 8.0: _follow = foe.id
			await _send(e, me, foe, true, clampf(e.d.metres / 15.0, 0.4, 2.4))
			_follow = -1
		else: await _after(e, me, foe, hard)
	else:
		_busy[foe.id] = true
		foe.pose({"drop": 0.4, "lean": 0.2, "side": 0.25, "l": Vector3(0.12, 0.45, 0.2), "r": Vector3(-0.12, 0.45, 0.2)}, 26.0)
		await _wait(0.5)


## The effect that shows in how they stand now, or "" if none of them does. Somebody held for good stands as the hold makes them.
func _takes(e: Dictionary) -> String:
	for what in e.d.get("did_to", []):
		if what == "hold": return ""
		if what == "grip":
			for did in e.d.look.did: if did.effect in ["sleep", "paralyze"]: return did.effect
		elif PowerTouch.TAKEN.has(what): return what
	return ""


## Fog, and tricks of the eye: it rolls from the hand that sent it and closes over them. Somebody it takes turns
## about inside it, feeling for the way. Somebody it misses is left standing clear of it.
func _swallow(me: Fighter, foe: Fighter, at: Vector3, took: bool, strength: float) -> void:
	if took:
		_busy[foe.id] = true
		_daze(foe)
	await _show.bank(me.pts[Fighter.HA_L], func() -> Vector3: return foe.middle() * Vector3(1, 0, 1) + Vector3.UP * foe.root.y if took else at, strength)


func _daze(who: Fighter) -> void:
	var was := who.heading
	await _wait(0.5)
	for turn in [1.3, -1.6, 2.4, 0.0]:
		if who.ragdoll: return
		who.heading = was + turn
		who.pose({"l": Vector3(0.2, 0.55, 0.28), "r": Vector3(-0.3, 0.1, 0.55), "lean": 0.18, "drop": 0.18, "side": 0.2 * signf(turn), "stance": 0.42}, 9.0)
		await _wait(0.55)


## Claws, blades and teeth, at arm's length.
func _cut(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	_wear(e.d.look, me)
	if e.d.hit and e.d.has("guard"): _wear(e.d.guard, foe)
	await _meet(me, foe, 1.15)
	_busy[me.id] = true
	me.pose(PowerPoses.SLASH_BACK, 14.0)
	await _wait(0.3)
	me.pose(PowerPoses.SLASH, 28.0)
	_noise.play("swish", 0.0, 1.1)
	if not e.d.hit:
		_busy[foe.id] = true
		foe.pose({"lean": -0.4, "drop": 0.24, "side": 0.2, "stance": 0.4}, 24.0)
	else: _lunge(me, foe, 0.85, 0.1)
	var was: Vector3 = me.pts[Fighter.HA_R]
	for i in 6:
		await _wait(0.02)
		var now: Vector3 = me.pts[Fighter.HA_R] + (me.pts[Fighter.HA_R] - me.pts[Fighter.EL_R]).normalized() * 0.35
		if i > 0: _show.trail(was, now, 0.06, 0.12 * PowerShow.size(e.d.look.strength) + 0.08, Color("#f4fbff"), 0.55)
		was = now
	main.say(e.id)
	if not e.d.hit:
		await _wait(0.4)
		return
	_show.play("cut_hit", foe.pts[Fighter.CHEST], e.d.look.strength, foe.root - me.root)
	_did_to(e, me, foe)
	_hit(e, me, foe, _point(foe, e.d.part), hard)
	await _after(e, me, foe, hard)


## What the simulation says a power left somebody as, besides hurt or thrown.
func _did_to(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var look: Dictionary = e.d.look
	for what in e.d.get("did_to", []):
		match what:
			"grip", "hold":
				for did in look.did:
					if not FightTricks.HOLDS.has(did.effect): continue
					_slip_out(foe)
					if foe.ragdoll: foe.rise()
					var hold := PowerHold.on(look.power, look.strength, _show, me, foe, did.effect)
					if hold: _holds[foe.id] = [hold, what == "hold"]
					break
			"teleport_other":
				if DOORS.has(look.power): _drop_through(foe, Color(DOORS[look.power]), look.strength)
				else:
					_show.play("vanish", foe.middle(), look.strength)
					foe.visible = false
			"banish":
				_show.play("vanish", foe.middle(), look.strength)
				_show.ghost(foe, Color("#b9a4ff"), 0.7, 0.8)
				foe.visible = false
			"sickness":
				_drain(me, foe, PowerDeeds.PASSES.sickness[2])
				foe.pose(PowerPoses.HURT, 8.0)
			"curse":
				_drain(me, foe, PowerDeeds.PASSES.curse[2])
				foe.pose(PowerPoses.COLD, 8.0)
			"slick":
				main.live.shown_broken[e.id] = true
				main.city.zones.update(main.live.zones())
				if not foe.ragdoll: _knock_down(foe, (foe.root - me.root).normalized(), 0.5, Fighter.FT_L, 0.3)
			"peace":
				main.live.shown_broken[e.id] = true
				main.city.zones.update(main.live.zones())
				for g in [me, foe]:
					_busy[g.id] = true
					g.rest({"lean": 0.0, "drop": 0.02}, 4.0)
			"swap_power":
				for id in [me.id, foe.id]:
					if _worn.has(id): _worn[id].off()
					_worn.erase(id)
				_drain(me, foe, ["#ffd23a", "#fff0a8", "#ffb12a"])
				_drain(foe, me, ["#7ad0ff", "#d6f2ff", "#3a9be0"])
			"copy_power": _drain(foe, me, ["#ffd23a", "#fff0a8", "#ffb12a"])
			"shrink_other":
				if not _sizes.has(foe.id): _sizes[foe.id] = PowerSize.of(foe)
				_sizes[foe.id].to(0.75 - 0.0055 * look.strength, 0.9)
			"age_other": foe.pose({"lean": 0.5, "drop": 0.16, "nod": 0.3, "l": Vector3(0.18, -0.3, 0.3), "r": Vector3(-0.18, -0.3, 0.3)}, 5.0)
			"slow_time":
				_rates[foe.id] = [0.12, _clock + 4.0]
				_echo(foe, Color("#ffd98a"), 4.0, 0.3)
			"stop_time":
				_rates[foe.id] = [0.0, _clock + 5.0]
				_echo(foe, Color("#a8e4ff"), 5.0, 0.12)
			"drain_life": _drain(foe, me, ["#ff4a5a", "#c81e3a", "#ff8a7a"])
			"take_power", "block_power":
				var gone: PowerBody = _worn.get(foe.id)
				if gone: gone.off()
				_worn.erase(foe.id)
				if what == "take_power": _drain(foe, me, ["#ffd23a", "#fff0a8", "#ffb12a"])
				foe.pose(PowerPoses.HURT, 10.0)
			"blind": foe.pose({"nod": 0.4, "lean": 0.2, "l": Vector3(-0.06, 0.36, 0.24), "r": Vector3(0.06, 0.36, 0.24)}, 16.0)
			"poison": foe.pose(PowerPoses.COLD, 10.0)
			"panic", "illusion": foe.pose(PowerPoses.SCARED, 16.0)


## Prints of somebody that stay behind in the air while time drags or stands still for them.
func _echo(g: Fighter, colour: Color, seconds: float, every: float) -> void:
	var until := _clock + seconds
	while _clock < until and _rates.has(g.id) and g.visible:
		_show.ghost(g, colour, every * 3.0, 0.42)
		var t := 0.0
		while t < every: t += await _ticked


## Powers that send somebody away through a hole in the ground, and the colour of its edge.
const DOORS := {"portals": "#ffa03a", "bend_space": "#a98af0", "void": "#6a4fd0", "other_worlds": "#5fe0a8", "summon": "#7dffb0", "banish": "#b9a4ff", "drive_out": "#fff0b0"}

## The hole opens under their feet, they fall in, and it closes.
func _drop_through(g: Fighter, colour: Color, strength: float) -> void:
	_busy[g.id] = true
	_moves.erase(g.id)
	_going.erase(g.id)
	if g.ragdoll: g.rise()
	var at := g.root
	var wide := 0.62 + 0.2 * PowerShow.size(strength)
	var hole := CylinderMesh.new()
	hole.top_radius = 1.0
	hole.bottom_radius = 1.0
	hole.height = 0.01
	hole.radial_segments = 14
	var rim := TorusMesh.new()
	rim.inner_radius = 0.94
	rim.outer_radius = 1.12
	rim.rings = 14
	rim.ring_segments = 4
	var parts := [PowerShow.solid(hole, Color("#07060d"), 0.01), PowerShow.solid(rim, colour, 1.0)]
	for p in parts:
		_show.add_child(p)
		p.global_position = Vector3(at.x, at.y + 0.1, at.z)
		p.scale = Vector3.ONE * 0.01
	_noise.play("deep", -2.0, 1.4)
	var t := 0.0
	while t < 1.3:
		t += await _ticked
		for p in parts: p.scale = Vector3(1, 1, 1) * maxf(wide * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.95, 1.25, t)), 0.01)
		var fell := maxf(t - 0.25, 0.0)
		g.pose({"l": Vector3(0.3, 0.62, 0.05), "r": Vector3(-0.3, 0.62, 0.05), "nod": -0.3, "stance": 0.05}, 18.0)
		g.root = Vector3(at.x, at.y - 6.0 * fell * fell, at.z)
		if fell > 0.62: g.visible = false
	g.root.y = at.y
	for p in parts: p.queue_free()


## What they called up goes in and hits, while they stay where they are.
func _helper_strikes(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	var h: PowerHelper = _helpers[me.id][0]
	main.say(e.id)
	if not e.d.hit:
		_busy[foe.id] = true
		foe.pose({"drop": 0.4, "lean": -0.2, "side": 0.4, "l": Vector3(0.2, 0.2, 0.3), "r": Vector3(-0.2, 0.2, 0.3)}, 18.0)
	await h.strike(foe, _ticked)
	if e.d.hit:
		_hit(e, h.body, foe, _point(foe, e.d.part), hard)
		if e.d.get("metres", 0.0) >= 1.0: await _send(e, h.body, foe, true, clampf(e.d.metres / 15.0, 0.4, 2.0))
		else: await _after(e, h.body, foe, hard)
	else: await _wait(0.4)
	h.done()


## Up from across the street and down on top of them.
func _leap_on(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	if me.ragdoll: me.rise()
	var gap := me.root.distance_to(foe.root)
	_busy[me.id] = true
	me.pose({"drop": 0.42, "lean": 0.35, "stance": 0.3, "l": Vector3(0.35, -0.4, -0.3), "r": Vector3(-0.35, -0.4, -0.3)}, 16.0)
	await _wait(0.22)
	_dust(me.root, 8)
	_show.play("takeoff", me.root, e.d.look.strength)
	_busy.erase(me.id)
	_alt[me.id] = 0.0
	_goal_up[me.id] = clampf(gap * 0.35, 2.0, 7.0)
	await _wait(0.4)
	await _dive(e, me, foe, e.d.hit)
	_goal_up[me.id] = 0.0
	if not _broken_by(e).is_empty():
		_strike_road(foe.root, e.d.look.strength)
		_bring_walls_down(e, foe.root)
	if e.d.hit and e.d.get("metres", 0.0) >= 1.0: await _send(e, me, foe, true, clampf(e.d.metres / 15.0, 0.4, 2.0))
	elif e.d.hit: await _after(e, me, foe, hard)
	await _wait(0.3)


# --- shaking the buildings ---

## The walls and windows this use shook loose, as the simulation has them.
func _broken_by(e: Dictionary) -> Array: return e.d.broke if e.d.get("broke") is Array else []


func _slams_down(e: Dictionary, me: Fighter) -> bool:
	return "quake" in e.d.get("power", []) and e.d.look.power in PowerQuake.SLAMS and _goal_up.get(me.id, 0.0) <= 0.3


## Up with both fists, and down on the road. The shaking runs out from there, and what it reaches moves then and not before.
func _ground_slam(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	_let_loose()
	_busy = {me.id: true}
	_lead = me.id
	if me.ragdoll: me.rise()
	if foe.ragdoll and not e.d.hit and foe.id != _pinned: foe.rise()
	if _show == null:
		_show = PowerShow.new()
		add_child(_show)
	var strong: float = e.d.look.strength
	_moves.erase(me.id)
	_going.erase(me.id)
	_wear(e.d.look, me)
	if e.d.hit and e.d.has("guard"): _wear(e.d.guard, foe)
	me.let_pose()
	me.heading = _toward(me, foe)
	if me.root.distance_to(foe.root) < 1.7:      # room to swing both arms
		_back_off(me, 1.9 - me.root.distance_to(foe.root))
	_beside_slam(me, foe)
	me.pose(PowerQuake.COILED, 14.0)
	main.say(e.id)
	await _wait(0.36)
	_moves.erase(me.id)
	_show.play("step_dust", me.root, strong)
	_noise.play("swish", 2.0, 0.55)
	me.pose(PowerQuake.RAISED, 20.0)
	var base := _storey(_at[me.id])
	var high := minf(0.7 + 0.012 * strong, 0.4 if base > 0.0 else 9.0)
	var t := 0.0
	while t < 0.36:
		t += await _ticked
		_raise(me, base + high * sin(minf(t / 0.36, 1.0) * PI / 2))
	await _wait(0.07)            # it hangs there for a moment
	_noise.play("swish", 3.0, 0.4)
	me.pose(PowerQuake.DOWN, 34.0)
	t = 0.0
	while t < 0.13:
		t += await _ticked
		_raise(me, base + high * (1.0 - pow(minf(t / 0.13, 1.0), 2.0)))
	_goal_up[me.id] = 0.0
	var from := me.root + me.ahead() * 0.6
	var broke := not _broken_by(e).is_empty()
	if broke: _strike_road(from, strong)
	else:                        # a heavy landing that breaks nothing
		_show.play("thump", from, strong * 0.6)
		_noise.play("heavy", 0.0, 0.7)
	_bring_walls_down(e, from)
	if not e.d.hit and e.d.get("escape", "") == "jumped":      # up as the wave passes under them
		_busy[foe.id] = true
		await _wait(maxf(PowerQuake.reaches(from, foe.root) - 0.22, 0.0))
		foe.pose({"drop": 0.3, "lean": 0.2, "stance": 0.5, "l": Vector3(0.5, 0.5, 0.1), "r": Vector3(-0.5, 0.5, 0.1)}, 20.0)
		var floor_up := _storey(_at[foe.id])
		var up := 0.0
		while up < 0.6:
			up += await _ticked
			_raise(foe, floor_up + 1.5 * sin(minf(up / 0.6, 1.0) * PI))
		_goal_up[foe.id] = 0.0
		_busy.erase(foe.id)
	elif not e.d.hit and e.d.get("escape", "") in ["above", "short", "phased"]:
		await _wait(0.6)         # it goes under them, past them or stops short
	elif not e.d.hit:              # off to the side before it gets there
		_busy[foe.id] = true
		var side := foe.ahead().cross(Vector3.UP) * (1.0 if _luck.randf() < 0.5 else -1.0)
		_run_to(foe.id, _floor_at(foe.root + side * 1.5, _spot(foe.id)), 0.35, true)
		foe.pose({"drop": 0.4, "lean": 0.2, "side": 0.25, "l": Vector3(0.12, 0.45, 0.2), "r": Vector3(-0.12, 0.45, 0.2)}, 26.0)
		await _wait(0.6)
	else:
		await _wait(PowerQuake.reaches(from, foe.root))
		_did_to(e, me, foe)
		if e.d.dmg > 0 or e.d.get("metres", 0.0) >= 1.0: _hit(e, me, foe, foe.root + Vector3.UP * 0.3, hard)
		if e.d.get("metres", 0.0) >= 1.0:
			if e.d.metres >= 8.0: _follow = foe.id
			await _send(e, me, foe, true, clampf(e.d.metres / 15.0, 0.4, 2.4))
			_follow = -1
		elif e.d.dmg > 0: await _after(e, me, foe, hard)
		elif broke and not foe.ragdoll and foe.id != _pinned:      # no harm done, but nobody stands still on ground that moves
			_busy[foe.id] = true
			for i in 4:
				var s := 1.0 - 2.0 * (i % 2)
				foe.pose({"drop": 0.26, "lean": 0.1, "side": 0.3 * s, "twist": 0.3 * s, "stance": 0.3, "wide": 0.34, "l": Vector3(0.6, 0.12 + 0.2 * s, 0.14), "r": Vector3(-0.6, 0.12 - 0.2 * s, 0.14)}, 15.0)
				await _wait(0.2)
	if broke: await _wait(0.6)   # the walls are still coming down
	me.pose({"lean": 0.2, "drop": 0.2}, 7.0)
	await _wait(0.2)


## The one who slams in full view, the other beside or behind them.
func _beside_slam(me: Fighter, foe: Fighter) -> void:
	var line := atan2(me.root.x - foe.root.x, me.root.z - foe.root.z)      # from the middle toward the one who slams
	var mid := (me.middle() + foe.middle()) * 0.5
	_held_view = 0.0
	_find_blocks(mid)
	var side := 1.6 if me.root.distance_to(foe.root) < 5.0 else 0.6      # far apart they fit one behind the other
	var best := -INF
	for i in 24:
		var t := i * TAU / 24.0
		for up in [0.3, 0.45, 0.65, 0.9]:
			var score: float = absf(sin(t - line)) * side + 0.5 * cos(t - line) - up * 0.9 - absf(angle_difference(t, _turn)) * 0.15 - _in_the_way(mid, t, up) * 4.0
			if score > best:
				best = score
				_turn = t
				_tilt = up
	if drives and absf(angle_difference(_turn, main.cam.turn)) > 1.0:
		main.cam.turn = _turn
		main.cam.tilt = _tilt
		_drift.clear()


func _raise(g: Fighter, to: float) -> void:
	_alt[g.id] = to
	_goal_up[g.id] = to
	g.root.y = FLOOR + to


## Where the shaking starts: the road cracks, stones jump and the picture shakes. More with every point.
func _strike_road(at: Vector3, strong: float) -> void:
	_show.play("slam", Vector3(at.x, at.y + 0.02, at.z), strong)
	_noise.play("slam", 1.0, 0.62)
	_noise.play("deep", 2.0, 0.8)
	_freeze = 0.07
	_shudder = 0.08 + 0.0022 * strong


## Everything it shook loose, each when the shaking gets there. The pieces are the size and the colour of the wall they leave.
func _bring_walls_down(e: Dictionary, from: Vector3) -> void:
	var steps := {}
	for b in _broken_by(e):
		var spot := _tile(Vector2i(b.at[0], b.at[1]))
		var when := snappedf(PowerQuake.reaches(from, spot), 0.09)
		steps.get_or_add(when, []).append(b)
	for when: float in steps: _come_loose(steps[when], from, when, e.d.look.strength)


func _come_loose(these: Array, from: Vector3, when: float, strong: float) -> void:
	var w = main.live.w
	var panels := []
	var spots := []
	for b in these:
		var c := Vector2i(b.at[0], b.at[1])
		var spot := _tile(c)
		var out := Vector3.ZERO
		var place: int = w.map.place_of(c)
		for way: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if w.map.place_of(c + way) == place: continue
			var d := Vector3(way.x, 0, way.y)
			if out == Vector3.ZERO or d.dot(from - spot) > out.dot(from - spot): out = d
		if out == Vector3.ZERO:            # a wall between two rooms
			var line := spot - from
			out = Vector3(signf(line.x), 0, 0) if absf(line.x) > absf(line.z) else Vector3(0, 0, signf(line.z))
		var glass: bool = b.what == "window"
		panels.append([spot + out * 0.9, out, main.city.wall_colour(place), false])
		if glass: panels.append([spot + out * 1.0, out, Color("#cfe6ee"), true])
		spots.append(spot + out * 1.1)
		if when > 0.2: _show.play("step_dust", from.lerp(spot + out * 1.6, 0.5), strong)
	await _wait(when)
	for b in these: _open_hole(b)
	var q := PowerQuake.new()
	add_child(q)
	q.setup(panels, strong)
	_quakes.append(q)
	_noise.play("slam", -3.0, _luck.randf_range(0.7, 0.9))
	_noise.play("crash", -5.0, _luck.randf_range(0.5, 0.65))
	if these.any(func(b): return b.what == "window"): _noise.play("crash", 1.0, 1.35)
	await _wait(0.3)
	for spot in spots: _dust(spot + Vector3.UP * 0.4, 9)
	await _wait(0.35)            # the top of it lands
	_noise.play("heavy", 0.0, _luck.randf_range(0.6, 0.8))
	_noise.play("crash", -6.0, 0.45)


## The ground shakes under whoever is watching, and settles.
func _shake_view(dt: float) -> void:
	if _shudder <= 0.0: return
	_shudder *= exp(-3.4 * dt)
	if _shudder < 0.004: _shudder = 0.0
	main.cam.h_offset = sin(_clock * 61.0) * _shudder * 0.6
	main.cam.v_offset = sin(_clock * 47.0 + 1.0) * _shudder


## Away in one jump, or up a wall and over. They come down where the simulation says they are now.
func _over_the_roofs(e: Dictionary, g: Fighter) -> void:
	_let_loose()
	if g.ragdoll: g.rise()
	_moves.erase(g.id)
	_going.erase(g.id)
	_busy[g.id] = true
	g.set_meta("away", true)
	var from := g.root
	var to := _tile(Vector2i(e.d.to[0], e.d.to[1]))
	var way := ((to - from) * Vector3(1, 0, 1)).normalized()
	g.heading = atan2(way.x, way.z)
	main.say(e.id)
	g.pose({"drop": 0.42, "lean": 0.35, "stance": 0.3, "l": Vector3(0.35, -0.4, -0.3), "r": Vector3(-0.35, -0.4, -0.3)}, 16.0)
	await _wait(0.25)
	var climbs: bool = e.d.what == "climbs_off"
	if not climbs:
		_dust(from, 8)
		if _show: _show.play("takeoff", from, e.d.strength)
		g.pose({"lean": 0.3, "drop": 0.2, "stance": 0.5, "l": Vector3(0.45, 0.3, 0.2), "r": Vector3(-0.45, 0.2, 0.1)}, 14.0)
	_follow = g.id
	var far := from.distance_to(to)
	var seconds := clampf(far / 26.0, 0.8, 2.2) if not climbs else 2.6
	var high := 9.0 + far * 0.12 if not climbs else 8.0
	var t := 0.0
	while t < seconds:
		t += await _ticked
		var u := clampf(t / seconds, 0.0, 1.0)
		if climbs:       # hand over hand to the roof, and across it
			var up := smoothstep(0.0, 0.6, u)
			g.root = from.lerp(to, smoothstep(0.45, 1.0, u)) + Vector3.UP * high * (up - smoothstep(0.8, 1.0, u))
			var reach := sin(t * 14.0) * 0.3
			g.pose({"lean": 0.1, "drop": 0.1, "l": Vector3(0.2, 0.5 + reach, 0.35), "r": Vector3(-0.2, 0.5 - reach, 0.35)}, 20.0)
		else: g.root = from.lerp(to, u) + Vector3.UP * high * 4.0 * u * (1.0 - u)
	g.root = to
	_at[g.id] = Vector2i(e.d.to[0], e.d.to[1])
	_dust(to, 8)
	g.pose({"drop": 0.45, "lean": 0.3, "stance": 0.4}, 20.0)
	_noise.play("thud", 0.0, 0.7)
	await _wait(0.35)
	g.set_meta("gone_over", true)


## Runs from one to the other for a moment.
func _drain(from: Fighter, to: Fighter, colours: Array) -> void:
	_show.pass_over(from.pts[Fighter.CHEST], to.pts[Fighter.CHEST], 60.0, colours, to.middle)
	await _wait(1.3)


## Out of a hold that did not last. Whoever is really caught stays in it.
func _slip_out(g: Fighter) -> void:
	if not _holds.has(g.id) or _holds[g.id][1]: return
	_holds[g.id][0].off()
	_holds.erase(g.id)


## Held people stand as the hold makes them stand, and pull at it if they can.
func _stand_held(g: Fighter) -> void:
	var hold: PowerHold = _holds[g.id][0]
	if hold.stiff():
		if not g.has_meta("stiff"):
			g.set_meta("stiff", true)
			g.pose(g.now.duplicate(), 1.0)
		return
	var side := sin(_clock * 9.0)
	g.pose(hold.pose().merged({} if hold._look.get("down", false) else {"side": 0.13 * side, "twist": 0.35 * side, "nod": 0.18, "lean": 0.1}, true), 12.0)


## A guard goes up. Only what can be seen is shown.
func _guard_up(e: Dictionary, g: Fighter) -> void:
	if _show == null:
		_show = PowerShow.new()
		add_child(_show)
	_busy[g.id] = true
	if not (PowerGuard.only(e.d.known) and e.d.effect in ["shield_self", "reflect"]): _wear(e.d.look, g)
	if _is_steel(e.d.look) and not _steel.has(g.id): _steel[g.id] = 0.0
	g.pose(PowerPoses.CHEST_OUT, 10.0)
	main.say(e.id)
	if e.d.effect == "invisible":
		var skin := _show.skin(g)
		skin.set_shader_parameter("gone_colour", Color("#9fd8ff"))
		var t := 0.0
		while t < 0.6:
			t += await _ticked
			skin.set_shader_parameter("gone", 0.9 * smoothstep(0.0, 0.6, t))
	elif e.d.effect in ["grow_self", "shrink_self"]:
		if not _sizes.has(g.id): _sizes[g.id] = PowerSize.of(g)
		_sizes[g.id].to(PowerSize.huge(e.d.strength) if e.d.effect == "grow_self" else PowerSize.tiny(e.d.strength), 1.1)
		_noise.play("deep" if e.d.effect == "grow_self" else "swish", -4.0, 0.7)
		await _wait(1.2)
	else:
		if e.d.effect in ["shield_self", "reflect", "wall"] and not _guards.has(g.id):
			var up := PowerGuard.wall(e.d.known, e.d.strength, _show, g) if e.d.effect == "wall" else PowerGuard.on(e.d.known, e.d.strength, _show, g)
			if up: _guards[g.id] = up
		if e.d.effect in ["helper", "double"] and not _helpers.has(g.id):
			var q: Dictionary = main.city.figure_of(g.id).seen
			_helpers[g.id] = [PowerHelper.call_up(e.d.known, e.d.strength, _show, g, q)] if e.d.effect == "helper" \
					else range(clampi(roundi(e.d.value), 1, 5)).map(func(n): return PowerHelper.copy_of(n, _show, g, q))
		await _wait(0.6)
	_busy.erase(g.id)


## What their guard took from this blow: the shield lights up, or the fist goes through them.
func _guard_holds(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var stopped: Dictionary = e.d.get("stopped", {})
	if stopped.is_empty(): return
	var known: Dictionary = KnownPowers.one(main.live.w.powers.state.known.get(foe.id, {}), e.d.get("stopped_by", ""))
	if known.is_empty() or known.id != e.d.get("stopped_by", ""): return
	if stopped.has("wall") and not stopped.has("shield_self") and _guards.has(foe.id): _guards[foe.id].hit(me.middle(), clampf(stopped.wall / 12.0, 0.5, 1.5))
	if stopped.has("shield_self"):
		if not _guards.has(foe.id):
			var up := PowerGuard.on(known.id, known.strength, _show, foe)
			if up: _guards[foe.id] = up
		if _guards.has(foe.id): _guards[foe.id].hit(me.middle(), clampf(stopped.shield_self / 12.0, 0.5, 1.5))
	if stopped.has("phase"):
		_wear({"power": known.id, "strength": known.strength}, foe)
		if _worn.has(foe.id) and _worn[foe.id].kind == "made": _worn[foe.id].through(foe.middle(), (foe.root - me.root).normalized())


const BEAM := 0.2             # metres from the middle of a shot to its edge

## A shot that misses has to go past them, so they throw themselves out of its way. Whoever cannot, because
## they are down or a wall is beside them, is missed because the shot is aimed wide.
## Returns where the shot goes.
func _step_aside(me: Fighter, foe: Fighter, end: Vector3) -> Vector3:
	var line := (end - me.root) * Vector3(1, 0, 1)
	if line.length() < 0.1: line = me.ahead()
	var side := line.normalized().cross(Vector3.UP)
	var off: float = (foe.root - me.root).dot(side)
	var way := 1.0 if off >= 0.0 else -1.0
	_busy[foe.id] = true
	if absf(off) >= 1.15: return end
	if not foe.ragdoll and foe.id != _pinned:
		# Right up against the one who shoots, they back off as well, or the hand is already in their chest.
		var back := line.normalized() * maxf(1.4 - (foe.root - me.root).dot(line.normalized()), 0.0)
		for q in [[way, back], [-way, back], [way, Vector3.ZERO], [-way, Vector3.ZERO]]:
			var s: float = q[0]
			var to: Vector3 = foe.root + side * (s * 1.15 - off) + q[1]
			if _floor_at(to, foe.root).distance_to(to) > 0.12: continue
			_run_to(foe.id, to, 0.3, true)
			foe.pose({"drop": 0.3, "lean": 0.1, "side": 0.3 * s, "stance": 0.5, "l": Vector3(0.3, 0.2, 0.2), "r": Vector3(-0.3, 0.2, 0.2)}, 22.0)
			return end
	# As far as where they are, the line has to be wide of them. Beyond that it only gets wider.
	var far := maxf((foe.root - me.root).dot(line.normalized()), 0.6)
	return end + side * (off - way * 1.25) * maxf(line.length() / far, 1.0)


## The last look before it leaves the hand: if it would still touch them, it goes wider until it does not.
func _wide_of(me: Fighter, foe: Fighter, end: Vector3, fixed := false) -> Vector3:
	var hand: Vector3 = me.pts[Fighter.HA_L]
	# Passing in front of them looks the same as going through them, so it is also kept clear of them on screen:
	# over their head or to one side, whichever is the smallest change. What it breaks stays where it was.
	var across := (end - hand).cross(Vector3.UP).normalized()
	var reach := hand.distance_to(end)
	for i in 23:        # up to 66 degrees, three at a time
		for way in [Vector3.ZERO] if i == 0 else ([across, -across] if fixed else [Vector3.UP, across, -across]):
			var to: Vector3 = end + way * reach * tan(deg_to_rad(3.0 * i))
			if _air(foe, hand, to) >= 0.15 and _seen_apart(foe, hand, to): return to
	if _air(foe, hand, end) >= 0.05: return end
	var side := (end - hand).cross(Vector3.UP).normalized()
	if side == Vector3.ZERO: side = me.ahead().cross(Vector3.UP)
	for i in range(1, 40):
		for s in [1.0, -1.0]:
			var to: Vector3 = end + side * s * 0.25 * i
			if _air(foe, hand, to) >= 0.05: return to
	return end


## Where a power that missed went, as the simulation judged it: that far to the side of their middle and that high.
func _judged(e: Dictionary, me: Fighter, foe: Fighter) -> Vector3:
	var hand: Vector3 = me.pts[Fighter.HA_L]
	var middle := foe.pts[Fighter.CHEST].lerp(foe.pts[Fighter.PELVIS], 0.35)
	var right := ((middle - hand) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	var at: Vector3 = middle + right * float(e.d.pass[0]) + Vector3.UP * (float(e.d.pass[1]) - 1.2)
	var to := at
	# Somebody crouched or in the air is not the shape it was judged against, so it is kept as clear of them as it is thick.
	for i in 30:
		to = hand + (at - hand).normalized() * hand.distance_to(at)
		if _air(foe, hand, to) > 0.05: break
		at += right * (0.1 if e.d.pass[0] >= 0.0 else -0.1)
	return to


## Whether a viewer sees a gap between a body and a straight shot.
func _seen_apart(g: Fighter, from: Vector3, to: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return true
	var line := PackedVector2Array()
	for i in 25:
		var p := from.lerp(to, i / 24.0)
		if not cam.is_position_behind(p): line.append(cam.unproject_position(p))
	var up := cam.global_basis.y
	for p in g.pts:
		if cam.is_position_behind(p): continue
		var at := cam.unproject_position(p)
		var need := at.distance_to(cam.unproject_position(p + up * (0.2 + BEAM)))
		for i in range(1, line.size()):
			if Geometry2D.get_closest_point_to_segment(at, line[i - 1], line[i]).distance_to(at) < need: return false
	return true


## Air between a body and a straight shot.
func _air(g: Fighter, from: Vector3, to: Vector3) -> float:
	var least := INF
	for p in g.pts: least = minf(least, Geometry3D.get_closest_point_to_segment(p, from, to).distance_to(p) - 0.12 - BEAM)
	return least


## Their body changes the first time their power really does something in the fight.
func _wear(d: Dictionary, g: Fighter) -> void:
	if _worn.has(g.id) or not d.has("power"): return
	var body := PowerBody.on(d.power, d.strength, _show, g)
	if body: _worn[g.id] = body


static func _is_steel(d: Dictionary) -> bool: return d.get("power", "") == "metal_skin"


## Something a missed shot broke, shown at the moment it is hit.
func _break(b: Dictionary) -> void:
	_open_hole(b)
	var spot := _tile(Vector2i(b.at[0], b.at[1])) + Vector3.UP * 0.9
	_noise.play("crash" if b.what == "window" else "slam", 0.0, 0.8)
	_dust(spot, 14)
	_bits(spot, 20, Color("#cfe6ee") if b.what == "window" else Color("#b5654a"))


func _open_hole(b: Dictionary) -> void:
	for q in main.live.w.smashed:
		if q.what != b.what or Vector2i(q.at[0], q.at[1]) != Vector2i(b.at[0], b.at[1]) or main.live.shown_broken.has(q.ev): continue
		main.live.shown_broken[q.ev] = true
		main.city.smash(q.place, main.live.over_ground(q.at), q.room, q.n)


## Steps in until they are `gap` apart, keeping both near where the simulation has them.
func _meet(me: Fighter, foe: Fighter, gap: float) -> void:
	var home := _spot(foe.id)
	var there := _spot(me.id)
	var mid := (home + there) * 0.5
	var way := foe.root - me.root
	way.y = 0.0
	if way.length() < 0.1: way = me.ahead()
	way = way.normalized().rotated(Vector3.UP, _luck.randf_range(-0.45, 0.45))
	var one := _floor_at(mid - way * gap * 0.5, there)
	var two := _floor_at(mid + way * gap * 0.5, home)
	if one.distance_to(two) < gap * 0.7: one = _floor_at(two - way * gap, there)
	var far := maxf(me.root.distance_to(one), foe.root.distance_to(two) * 0.8)
	var t := clampf(far / 4.2, 0.16, 0.7)
	_run_to(me.id, one, t)
	_run_to(foe.id, two, t)
	await _wait(t)


func _lunge(me: Fighter, foe: Fighter, gap: float, seconds: float) -> void:
	var way := (foe.root - me.root).normalized()
	_run_to(me.id, foe.root - way * gap, seconds)


## Which blow lands on this part. The part is the simulation's; the way it gets there is ours.
func _blow_for(part: String, tool: String, pick: int, close: bool) -> String:
	if tool == "kitchen knife": return ["slash", "stab"][pick % 2]
	if tool != "": return "hammer" if part in ["head", "arm"] else "hook"
	match part:
		"head": return ["hook", "uppercut"][pick % 2] if close else ["cross", "hook", "uppercut"][pick % 3]
		"body": return ["gut", "knee"][pick % 2]
		"leg": return "kick"
	return "hammer"


func _strike(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	var d: Dictionary = e.d
	var kind := _blow_for(d.part, d.tool, hash(e.id) & 0xffff, _clinch == foe.id)
	if _through_the_air(d, me, foe):
		await _dive(e, me, foe, d.hit)
		if d.hit: await _after(e, me, foe, hard)
		return
	if d.get("both", false) and _clinch < 0:
		var other: Dictionary = _next if d.lands == 2 and _next.get("d", {}).get("both", false) and _next.d.move == "strike" and _next.who[0] == foe.id else {}
		if d.lands == 1 or not other.is_empty():
			await _ring.together(e, other, me, foe, hard)
			return
	var running: bool = d.get("speed", 0.0) >= 4.0
	var known := _ring.pick(e, me, hard)
	if known != "" and not running and not foe.ragdoll and _clinch < 0:
		await _ring.strike(e, me, foe, hard, known)
		return
	if d.has("swung") and d.tool == "":
		var sent: String = d.swung
		kind = "kick" if sent.ends_with("kick") else "gut" if sent == "body" else sent if sent in BLOWS else kind
	if running and d.part != "leg" and d.tool == "": kind = "cross"
	var b: Array = BLOWS[kind]
	if running: await _run_in(me, foe, b, d.speed)
	else: await _wind_up(me, foe, kind, hard)
	await _land(me, foe, b)
	_hit(e, me, foe, await _connect(e, me, foe, b[3], d.part), hard)
	await _after(e, me, foe, hard)


func _wind_up(me: Fighter, foe: Fighter, kind: String, hard: bool) -> void:
	var b: Array = BLOWS[kind]
	_busy[me.id] = true
	me.pose(b[0], 15.0)
	if kind == "cross" and me.tool == "": me.play("Punch_Cross", 0.02 if hard else 0.1)
	_lunge(me, foe, b[2] + 0.25, 0.22)
	await _wait(0.3 if hard else 0.2)


## Comes in at a run with the arm already back, and does not slow down for it.
func _run_in(me: Fighter, foe: Fighter, b: Array, speed: float) -> void:
	_busy[me.id] = true
	var far := maxf(me.root.distance_to(foe.root) - b[2] - 0.3, 0.0)
	me.pose(b[0], 12.0)
	me.pose({"lean": 0.34, "stance": 0.05}, 12.0)
	_run_to(me.id, foe.root - (foe.root - me.root).normalized() * (b[2] + 0.3), maxf(far / (speed + 1.0), 0.12))
	_noise.play("step")
	await _wait(maxf(far / (speed + 1.0), 0.12))


## The blow itself. On a big one time slows down just before it lands.
func _land(me: Fighter, foe: Fighter, b: Array, miss := false) -> void:
	me.pose(b[1], 34.0)
	_trail_of = [me, b[3]]
	_trail_pts.clear()
	_noise.play("swish", 0.0, _luck.randf_range(0.8, 1.05))
	_lunge(me, foe, b[2] - (0.25 if miss else 0.0), 0.1)
	await _wait(0.095)


## Nobody is hit until something touches them. The fist, foot or weapon is steered at the part the
## simulation chose, and the body follows it in, until the two really meet. Returns where they meet.
func _connect(e: Dictionary, me: Fighter, foe: Fighter, point: int, part: String) -> Vector3:
	var met := foe.gap_to(me.striker(point), part)
	var spent := 0.0
	if met[0] > 0.0: me.let_pose()
	while met[0] > 0.0 and spent < 1.4:
		if spent > 0.35: part = ""          # they moved, so whatever is nearest
		var to: Vector3 = met[1] - me.pts[Fighter.CHEST]
		if point == Fighter.HA_R and me.tool != "": to -= me.striker(point)[1] - me.pts[Fighter.HA_R]
		var aim := Basis(Vector3.UP, -me.heading) * to / me.tall
		var want := {}
		match point:
			Fighter.HA_R: want.r = aim
			Fighter.HA_L: want.l = aim
			Fighter.FT_R: want = {"kick": Basis(Vector3.UP, -me.heading) * (met[1] - me.root) / me.tall, "kicking": 1.0}
		if met[1].y < me.root.y + 0.65 and point != Fighter.FT_R: want.merge({"drop": 0.46, "lean": 0.7})
		me.pose(want, 34.0)
		var dt: float = await _ticked
		spent += dt
		var way := (foe.middle() - me.root) * Vector3(1, 0, 1)
		var close := 0.42 if spent < 0.5 else 0.2
		if way.length() > close:
			_moves.erase(me.id)
			_going.erase(me.id)
			me.root += way.normalized() * minf(5.0 * dt, way.length() - close)
		# Somebody in the air, or well above or below them, has to get to their height as well.
		var high := foe.middle().y - me.middle().y
		if absf(high) > 0.6: me.root.y += clampf(high, -9.0 * dt, 9.0 * dt)
		met = foe.gap_to(me.striker(point), part)
	for i in 4:          # the last few centimetres, at full stretch
		if met[0] <= 0.0: break
		var line := me.striker(point)
		foe.shift((line[1] - met[1]).normalized() * minf(met[0] + 0.01, 0.1))
		met = foe.gap_to(line)
	# Nothing counts from across a gap. Whatever is left, the one striking covers it, all of them.
	for i in 6:
		if met[0] <= 0.0: break
		var reach := me.striker(point)
		me.shift((met[1] - reach[1]).normalized() * (met[0] + 0.02))
		met = foe.gap_to(me.striker(point))
	touches.append([e.d.move, met[0], true])
	return met[1]


## The other way round: a swing that misses never touches them. They lean and step away from it.
func _keep_clear(me: Fighter, foe: Fighter, point: int, seconds: float) -> void:
	var least := INF
	while seconds > 0.0:
		seconds -= await _ticked
		if foe.ragdoll: return
		var gap: float = foe.gap_to(me.striker(point))[0]
		var away := (foe.root - me.root).normalized()
		for i in 12:
			if gap >= 0.05: break
			_moves.erase(foe.id)
			foe.shift(away * maxf(0.06 - gap, 0.03))
			gap = foe.gap_to(me.striker(point))[0]
		least = minf(least, gap)
	touches.append(["swing", least, false])


func _point(g: Fighter, part: String) -> Vector3:
	match part:
		"head": return g.pts[Fighter.HEAD]
		"arm": return g.pts[Fighter.EL_L]
		"leg": return g.pts[Fighter.KN_L]
	return g.pts[Fighter.CHEST].lerp(g.pts[Fighter.PELVIS], 0.35)


## The instant of contact: everything stops, the camera jumps, and the sound lands.
func _hit(e: Dictionary, me: Fighter, foe: Fighter, at: Vector3, hard: bool) -> void:
	var dmg := maxf(float(e.d.dmg), e.d.get("v", 0.0) * 4.0)
	_freeze = clampf(0.02 + dmg * 0.001, 0.02, 0.06)
	_star(at + (me.root - foe.root).normalized() * 0.16, minf(0.2 + dmg * 0.022, 0.75), Color("#ffd75a"))
	_noise.play("heavy" if hard else "thud", 0.0 if hard else -2.0, _luck.randf_range(0.9, 1.12))
	if e.d.tool in ["crowbar", "bat"]: _noise.play("clang", -6.0)
	if hard:
		_noise.play("deep", -3.0)
		_slow = 0.45
		_close = 1.0
		_bits(at, 8, Color("#fff6d8"))
	if not e.d.small: main.say(e.id)
	_powers_show(e, me, foe)


## What toughness stopped, and the body of somebody who hits with a power's strength.
func _powers_show(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	if _show == null and e.d.has("stopped"):
		_show = PowerShow.new()
		add_child(_show)
	if _show == null: return
	_guard_holds(e, me, foe)
	if e.d.has("guard") and e.d.guard.has("power"):      # without a power it was the vest, or a trick with a sign of its own
		var d: Dictionary = e.d.guard
		var g: Fighter = foe if d.get("who", foe.id) == foe.id else me
		if _is_steel(d) and not _steel.has(g.id): _steel[g.id] = 0.0
		_wear(d, g)
		if _is_steel(d): _show.play("metal_hit", g.middle(), d.strength, me.root - foe.root)
		elif _worn.has(g.id): _show.play("steel_hit" if _worn[g.id].kind in ["crystal", "ice", "suit", "plate", "spikes"] else "blow", g.middle(), d.strength, me.root - foe.root)
		else: _show.play("blow", g.middle(), d.strength, me.root - foe.root)
	var habits = main.live.w.habits
	if e.d.move != "power" and "known" in habits:
		var known: Dictionary = KnownPowers.by(habits.powers.state.known.get(me.id, {}), "strength")
		if not known.is_empty() and known.does.has("strength"): _wear({"power": known.id, "strength": known.strength}, me)


## What the blow does to the one who took it, by where it landed and how hard.
func _after(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	var d: Dictionary = e.d
	_busy[foe.id] = true
	var way := (foe.root - me.root).normalized()
	var far: float = d.get("metres", 0.2)
	if d.get("fall", 0.0) > 0.0 or d.get("dive", false) and far >= 4.0 or far >= 9.0 and _clinch < 0:      # the camera goes along
		_follow = foe.id
		await _send(e, me, foe, true, clampf(0.2 + far * 0.06, 0.2, 1.2 if far < 20.0 else 2.4))
		_follow = -1
		return
	if (d.get("into", "") != "" or d.has("through")) and _clinch < 0:
		await _send(e, me, foe, true, clampf(0.2 + far * 0.08, 0.2, 0.6) if not d.has("through") else clampf(far / 16.0, 0.5, 1.8))
		return
	if hard:
		_let_loose()
		if foe.tool not in ["", "pistol", "crowbar", "shotgun", "bat", "fake gun", "kitchen knife"]: _let_fall(foe, foe.root)
		if d.get("down", false) or not f.on and f.beat == d.beat: _knock_down(foe, way, maxf(far, 0.5), _point_id(d.part), 0.12 + far * 0.09, _stop(e) if d.has("stop") else Vector3.INF)
		else:       # hurt, but still up: reels back
			foe.pose({"lean": -0.4, "nod": -0.4, "drop": 0.2, "side": 0.25, "twist": -0.8, "l": Vector3(0.5, 0.1, 0.1), "r": Vector3(-0.5, -0.1, 0.0)}, 24.0)
			_run_to(foe.id, _floor_at(foe.root + way * maxf(far, 0.25), _spot(foe.id)), 0.4, true)
		await _wait(0.13)          # slowed down, so about half a second to look at
		_slow = 1.0
		_close = 0.0
		_busy.erase(me.id)
		await _wait(0.4 + far * 0.05 if _next.is_empty() else 0.12)
		return
	foe.pose({
		"head": {"nod": -0.45, "roll": 0.3, "lean": -0.3, "twist": -0.6, "l": Vector3(0.35, -0.1, 0.2), "r": Vector3(-0.4, 0.0, 0.1)},
		"body": {"lean": 0.5, "drop": 0.2, "nod": 0.2, "l": Vector3(0.05, -0.35, 0.22), "r": Vector3(-0.05, -0.32, 0.22)},
		"leg": {"drop": 0.27, "side": 0.26, "lean": 0.22, "l": Vector3(0.45, 0.0, 0.1), "r": Vector3(-0.2, -0.5, 0.2)},
		"arm": {"twist": -0.85, "side": -0.18, "lean": -0.1, "l": Vector3(0.1, -0.3, 0.1), "r": Vector3(0.05, -0.12, 0.25)}}[d.part if d.part in ["head", "leg", "arm"] else "body"], 34.0)
	if d.part in ["head", "body"]: foe.play("Hit_Head" if d.part == "head" else "Hit_Chest")
	_run_to(foe.id, _floor_at(foe.root + way * maxf(far, 0.08), _spot(foe.id)), 0.28, true)
	await _wait(0.2 if _next.is_empty() else 0.1)      # the next one comes before they have recovered
	_busy.erase(me.id)
	if _next.is_empty(): await _wait(0.16)


func _point_id(part: String) -> int: return {"head": Fighter.HEAD, "arm": Fighter.SH_L, "leg": Fighter.KN_L}.get(part, Fighter.CHEST)


func _knock_down(foe: Fighter, way: Vector3, far: float, where: int, high := 0.16, stop := Vector3.INF) -> void:
	_moves.erase(foe.id)
	_going.erase(foe.id)
	var end := stop if stop != Vector3.INF else _floor_at(foe.root + way * far, _spot(foe.id))
	var time := clampf(0.42 + far * 0.07, 0.42, 0.9)
	var low := stop.y - FLOOR if stop != Vector3.INF else maxf(_goal_up.get(foe.id, 0.0), _storey(_cell(end)))
	if _hangs_over(foe, low): time = maxf(time, _drop_to(foe, low))
	foe.let_go(way * far / time, Vector3.UP.cross(way) * -(1.5 + far * 0.8))
	foe.jolt(where, (way + Vector3.UP * 0.25) * (6.0 + far))
	_flights[foe.id] = [foe.middle(), end, high, time, 0.0]
	_drop_sound(time * 0.9, foe)


func _drop_sound(after: float, foe: Fighter) -> void:
	await _wait(after)
	_noise.play("thud", -3.0, 0.7)
	_dust(foe.middle(), 5)


func _swing_and_miss(me: Fighter, foe: Fighter, pick: int) -> void:
	if me.tool == "":
		await _slip_past(me, foe, pick)
		return
	var kind: String = "slash" if me.tool == "kitchen knife" else "hammer" if me.tool in ["crowbar", "bat", "fake gun"] else ["cross", "hook"][hash(pick) & 1]
	await _wind_up(me, foe, kind, false)
	_busy[foe.id] = true
	var duck := kind != "cross" and me.tool not in ["crowbar", "bat"]
	foe.pose({"drop": 0.42, "lean": 0.3, "side": 0.12} if duck else {"side": 0.42, "drop": 0.16, "lean": -0.06, "twist": 0.4}, 24.0)
	if not duck: _run_to(foe.id, _floor_at(foe.root + foe.to_world(Vector3(0.35, 0, -0.1)), _spot(foe.id)), 0.2)
	_keep_clear(me, foe, BLOWS[kind][3], 0.35)
	await _wait(0.05)
	await _land(me, foe, BLOWS[kind], true)
	me.pose({"lean": 0.52, "drop": 0.16, "side": 0.2}, 14.0)   # carried past by the swing
	await _wait(0.28)


## Bare hands and feet that find nothing: ducked under, leaned away from, or jumped back out of reach of.
func _slip_past(me: Fighter, foe: Fighter, pick: int) -> void:
	var kind: String = ["cross", "round", "jab", "hook"][(hash(pick) & 0xffff) % 4]
	if styles.get(me.id, "plain") in ["plain", "scared"] and kind == "round": kind = "cross"
	_ring.swing(me, foe, kind, 0.3, 0.3)
	await _wait(0.12)
	_busy[foe.id] = true
	foe.rest({}, 10.0)
	var side := foe.to_world(Vector3(0.42 if (hash(pick) >> 4) & 1 else -0.42, 0, -0.12))
	if kind in ["round", "hook"]:
		foe.play("Dodge_Left", 0.1, 1.0, true)      # under it
		side *= 0.4
	elif (hash(pick) >> 5) & 1:
		foe.play("Dodge_Back", 0.12, 1.2, true)
		side = -foe.ahead() * 0.7
	else:
		foe.let_pose()
		foe.pose({"side": 0.44 * signf(side.dot(foe.to_world(Vector3.RIGHT))), "drop": 0.18, "lean": -0.08, "twist": 0.45}, 24.0)
	_run_to(foe.id, _floor_at(foe.root + side, _spot(foe.id)), 0.24)
	await _keep_clear(me, foe, RingMoves.SWINGS[kind][2], 0.32)
	if _next.is_empty(): await _wait(0.2)


func _shove(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	_busy[me.id] = true
	me.pose({"l": Vector3(0.22, 0.05, 0.16), "r": Vector3(-0.22, 0.05, 0.16), "drop": 0.18, "lean": 0.1}, 16.0)
	_lunge(me, foe, 0.95, 0.2)
	await _wait(0.2)
	me.pose({"l": Vector3(0.2, 0.08, 0.95), "r": Vector3(-0.2, 0.08, 0.95), "drop": 0.12, "lean": 0.46, "stance": 0.44}, 34.0)
	_lunge(me, foe, 0.82, 0.09)
	await _wait(0.09)
	if not e.d.hit:
		_busy[foe.id] = true
		foe.pose({"l": Vector3(0.4, 0.1, 0.5), "r": Vector3(-0.4, 0.1, 0.5), "lean": 0.24, "drop": 0.2, "stance": 0.42}, 30.0)
		_noise.play("block", -4.0, 0.8)
		await _wait(0.3)
		return
	_hit(e, me, foe, await _connect(e, me, foe, Fighter.HA_R, "body"), hard)
	await _send(e, me, foe, hard, clampf(0.25 + e.d.get("metres", 0.0) * 0.08, 0.25, 0.8))


## Sends somebody back to the tile the simulation pushed them to, and into the wall if it says so.
func _send(e: Dictionary, me: Fighter, foe: Fighter, hard: bool, seconds: float) -> void:
	_busy[foe.id] = true
	if e.d.has("out"):
		await _out_of_the_wall(e, me, foe)
		return
	var way := (foe.root - me.root).normalized()
	var end := _floor_at(foe.root + way * maxf(e.d.get("metres", 0.8), 0.1), _spot(foe.id))
	var into: String = e.d.get("into", "")
	var wall := into != ""
	if e.d.has("stop"):
		end = _stop(e)
		way = (end - foe.root).normalized() if end.distance_to(foe.root) > 0.2 else way
	if e.d.has("through"): seconds = clampf(e.d.metres / 16.0, 0.5, 1.8)
	if e.d.get("fall", 0.0) > 0.0 or e.d.get("down", false) and _hangs_over(foe, end.y - FLOOR):       # out of the air: gravity says how long that takes
		seconds = maxf(seconds, _drop_to(foe, end.y - FLOOR if e.d.has("stop") else e.d.get("up", 0.0)))
		end.y = foe.root.y
	if e.d.get("down", false) or e.d.move == "throw" or e.d.get("fall", 0.0) > 0.0:
		_let_loose()
		_moves.erase(foe.id)
		_going.erase(foe.id)
		foe.let_go((end - foe.root) / seconds, Vector3.UP.cross(way) * (-5.0 if e.d.move == "throw" else -2.0))
		_flights[foe.id] = [foe.middle(), end, 0.75 if e.d.move == "throw" else 0.2 + e.d.get("metres", 0.0) * 0.05, seconds, 0.0]
		if e.d.has("through"):
			_flights[foe.id][2] = 0.5
		elif e.d.get("fall", 0.0) > 5.0 and seconds > 0.6: _tumbles[foe.id] = PowerAir.new(foe)
		if e.d.has("through"):
			_go_through(e, foe, foe.root, end, seconds)
		if hard: await _wait(0.1)
		_slow = 0.55 if hard and wall else 1.0
		await _wait(seconds - (0.1 if hard else 0.0))
		_slow = 1.0
		_close = 0.0
	else:
		foe.pose({"lean": -0.34, "nod": 0.2, "drop": 0.1, "l": Vector3(0.62, 0.2, 0.15), "r": Vector3(-0.62, 0.1, 0.2)}, 26.0)
		_run_to(foe.id, end, seconds, true)
		await _wait(seconds * (0.55 if wall else 0.8))
	_slow = 1.0
	_close = 0.0
	_busy.erase(me.id)
	if wall:
		_noise.play("slam" if into == "wall" else "heavy", 0.0, 1.0 if into == "wall" else 0.8)
		if into not in ["wall", "sofa", "bed", "bunk", "hospital bed", "plant"]: _noise.play("crash", -8.0, 0.7)
		_freeze = 0.04
		_dust(end + Vector3.UP * (1.1 if into == "wall" else 0.7), 9)
		if into == "wall": _bits(end + Vector3.UP * 1.2, 7, Color("#e9e2d2"))
		if into == "tree": _bits(end + Vector3.UP * 2.4, 12, Color("#6f9a4e"))
		if not foe.ragdoll:
			foe.pose({"lean": -0.1, "nod": -0.3, "drop": 0.22, "l": Vector3(0.5, -0.2, -0.05), "r": Vector3(-0.5, -0.2, -0.05)}, 30.0)
			await _wait(0.4)
	elif foe.ragdoll:
		_noise.play("heavy", -2.0, 0.8)
		_dust(end, 7)
		if e.d.get("fall", 0.0) > 5.0:       # the harder they come down, the more of the street feels it
			_dust(end, 14)
			_shock(end + Vector3.UP * 0.1, Vector3.UP, clampf(e.d.fall / 9.0, 0.5, 1.6))
			_shudder = maxf(_shudder, clampf(e.d.fall * 0.008, 0.05, 0.14))
			_freeze = 0.05
	await _wait(0.45 if foe.ragdoll else 0.12)


## Across the room, out through the wall of an upper floor, and down to the street.
func _out_of_the_wall(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var d: Dictionary = e.d
	_let_loose()
	_moves.erase(foe.id)
	_going.erase(foe.id)
	var edge := Vector3(d.out[0], foe.root.y, d.out[1])
	var inside := clampf(foe.root.distance_to(edge) / 14.0, 0.15, 0.8)
	var way := (edge - foe.root).normalized()
	foe.let_go((edge - foe.root) / inside, Vector3.UP.cross(way) * -3.0)
	_flights[foe.id] = [foe.middle(), edge + Vector3.UP, 0.1, inside, 0.0, true]
	_go_through(e, foe, foe.root, edge, inside, d.inside if d.has("inside") else 0.0)
	await _wait(inside)
	_slow = 0.6
	_at[foe.id] = Vector2i(d.to[0], d.to[1])
	_fallen = foe.id
	var from := foe.middle()
	var end := _stop(e)
	_look_at_the_fall(from, end, way)
	var seconds := _drop_to(foe, 0.0)
	_flights[foe.id] = [from, end, 0.0, seconds, 0.0]
	await _wait(seconds * 0.4)
	_slow = 1.0
	await _wait(seconds * 0.6)
	_noise.play("slam", 2.0, 0.7)
	_dust(end, 18)
	_bits(end + Vector3.UP * 0.4, 14, Color("#b5654a"))
	_star(foe.middle(), 0.6, Color("#ffd75a"))
	_freeze = 0.05
	await _wait(0.9)
	_close = 0.0
	_follow = -1
	_busy.erase(me.id)


## From out in the street, on the side the camera is on already, wherever the least stands in the way.
func _look_at_the_fall(from: Vector3, end: Vector3, way: Vector3) -> void:
	_find_blocks(end)
	var out := atan2(way.x, way.z)
	var best := INF
	for aside in [0.5, 0.9, 1.3, -0.5, -0.9, -1.3]:
		for up in [0.3, 0.5, 0.75, 1.0]:
			var cost: float = (_in_the_way(end + Vector3.UP, out + aside, up) + _in_the_way((from + end) * 0.5, out + aside, up)) * 4.0 + up * 0.6 + absf(angle_difference(out + aside, main.cam.turn)) * 0.5
			if cost < best:
				best = cost
				_turn = out + aside
				_tilt = up


## Each wall and table gives way at the moment the body reaches it, and sets it spinning.
func _go_through(e: Dictionary, foe: Fighter, from: Vector3, end: Vector3, seconds: float, metres := 0.0) -> void:
	var gone := 0.0
	# Look down from the side, with the buildings they come through opened up.
	_follow = foe.id
	var side := atan2(end.x - from.x, end.z - from.z) + PI / 2
	_turn = side if absf(angle_difference(side, main.cam.turn)) < PI / 2 else side + PI
	_tilt = 0.82
	for b in e.d.get("through", []):
		if b.place not in main.opened: main.opened.append(b.place)
	main._open_places()
	for b in e.d.get("through", []):
		var share := clampf(b.far / maxf(metres if metres > 0.0 else float(e.d.metres), 0.01), 0.0, 1.0)
		await _wait(maxf((share - gone) * seconds, 0.0))
		gone = share
		main.city.smash(b.place, main.live.over_ground(b.at), b.room, b.n)
		for q in main.live.w.smashed:
			if q.place == b.place and q.at == b.at and q.n == b.n: main.live.shown_broken[q.ev] = true
		var spot := from.lerp(end, share) + Vector3.UP * 0.9
		var wall: bool = b.n < 0
		_noise.play("slam" if wall else "crash", 2.0 if wall else -2.0, _luck.randf_range(0.7, 0.9))
		if b.what == "window": _noise.play("crash", 0.0, 1.3)
		_freeze = 0.03
		_dust(spot, 14 if wall else 5)
		_bits(spot, 22 if wall else 10, Color("#cfe6ee") if b.what == "window" else Color("#b5654a") if wall else Color("#9a7550"))
		# A wall never meets a body evenly, so it tumbles on with arms and legs everywhere.
		if foe.ragdoll:
			for p in [Fighter.HEAD, Fighter.HA_L, Fighter.HA_R, Fighter.FT_L, Fighter.FT_R]:
				foe.jolt(p, Vector3(_luck.randf_range(-1, 1), _luck.randf_range(-0.6, 1), _luck.randf_range(-1, 1)) * (9.0 if wall else 4.0))


# --- in the air ---

## How far off the ground, for the camera. Somebody lying down is not below it.
func _over(g: Fighter) -> float: return maxf(g.middle().y - 1.2, 0.0) if _alt.get(g.id, 0.0) > 0.3 or g.ragdoll else 0.0


## Height changes smoothly, and `root` carries it, so every blow and reach works the same up there.
func _climb(g: Fighter, dt: float) -> void:
	if g.ragdoll or not _at.has(g.id): return
	var to: float = maxf(_goal_up.get(g.id, 0.0), _storey(_at[g.id]))
	if to == 0.0 and not _alt.has(g.id): return
	if _goal_up.get(g.id, 0.0) > 0.3: g.set_meta("flew", true)
	var now: float = _alt.get(g.id, g.root.y - FLOOR)
	_alt[g.id] = move_toward(now, to, clampf(absf(to - now) * 4.5, 0.6, 11.0) * dt)
	g.root.y = FLOOR + _alt[g.id]


## End over end through the air. The last stretch is the ragdoll's again, with the speed they had.
func _tumble(g: Fighter, at: Vector3, dt: float) -> void:
	var was := g.pts.duplicate()
	_tumbles[g.id].tick(dt, "tumble", at, g.ahead())
	g._mid = at
	for i in 15: g._vel[i] = (g.pts[i] - was[i]) / maxf(dt, 0.001)


## The roof they are over, or the street.
func _under(g: Fighter) -> float:
	var map = main.live.w.map
	var place: int = map.place_of(_cell(g.root))
	if place < 0: return 0.0
	if _storey(_cell(g.root)) > 0.0: return _storey(_cell(g.root))
	var top: float = map.roof_height(place, g.root.x, g.root.z)
	return top if g.root.y - FLOOR > top - 0.3 else 0.0


## Draws whoever is off the ground. False if they have their feet on something, or are busy with a blow.
func _in_air(g: Fighter, dt: float) -> bool:
	var hangs: bool = _aloft.size() == 2 and _aloft[1] == g.id
	if not hangs and not g.has_meta("flew"):
		g.airborne = false
		return false       # upstairs, or on the stairs
	var up: bool = hangs or _alt[g.id] - _under(g) > 0.35
	g.airborne = up
	if up and _busy.has(g.id) and not _hold_pose.has(g.id) and not hangs: up = false
	if not up:
		if _wings.has(g.id):         # out of the flying pose into the standing one
			_wings.erase(g.id)
			g._was = Vector3.INF
			g._rise = 0.4
			g._rise_from = g.pts.duplicate()
			g.place_feet()
			if g.has_meta("sinking") and g.get_meta("sinking") > 2.5 and not _busy.has(g.id):      # down on one knee and one fist
				g.play("Land_Three_Point", 0.58, 1.0, true)
				_dust(g.root, 14)
				_noise.play("slam", -3.0, 0.9)
				_shudder = maxf(_shudder, 0.05)
		elif _alt[g.id] - _under(g) > 0.35: g.place_feet()
		return false
	if not _wings.has(g.id):
		_wings[g.id] = PowerAir.new(g)
		_wings[g.id].set_meta("last", g.root)
		_wings[g.id].set_meta("speed", Vector3.ZERO)
	var air: PowerAir = _wings[g.id]
	var speed: Vector3 = air.get_meta("speed").lerp((g.root - air.get_meta("last")) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	air.set_meta("last", g.root)
	air.set_meta("speed", speed)
	g.set_meta("sinking", -speed.y)
	var other: Fighter = cast.get(_other(g.id))
	var way := speed
	var how: String = _hold_pose.get(g.id, "rush" if speed.length() > 8.0 else "glide" if speed.length() > 3.0 else "guard" if f.on else "hover")
	if hangs and _wings.has(_aloft[0]):
		var over: PowerAir = _wings[_aloft[0]]
		air.tick(dt, "hang", over.hands() - Vector3.UP * 0.94 * g.tall, cast[_aloft[0]].ahead())
		return true
	if _aloft.size() == 2 and _aloft[0] == g.id: how = "carry"
	if way.length() < 1.0 or (how in PowerAir.UPRIGHT or how in ["guard", "wind"]) and Vector2(way.x, way.z).length() < 1.0 or how == "guard": way = (other.root - g.root) * Vector3(1, 0, 1) if other else g.ahead()
	if _hold_pose.has(g.id) and g.has_meta("way"): way = g.get_meta("way")
	if way.length() < 0.1: way = g.ahead()
	air.tick(dt, how, g.root + Vector3.UP * (0.98 * g.tall + (1.25 if how == "carry" else 0.0)), way, _rolls.get(g.id, 0.0))
	return true


## Up, down or round, in their own time.
func _rose(e: Dictionary, g: Fighter) -> void:
	if g.ragdoll:
		g.rise()
		await _wait(0.3)
	if e.d.has("with"): _aloft = [g.id, e.d.with]
	else: _aloft = []
	var from: float = _alt.get(g.id, 0.0)
	if not _alt.has(g.id): _alt[g.id] = 0.0
	# One of them at a time: the camera does not leave somebody it has only just gone to.
	if e.d.what in ["take_off", "climb"] and not e.d.has("with") and (_followed == g.id or _clock - _followed_at > 3.0):
		_follow = g.id
		_followed = g.id
		_followed_at = _clock
	if e.d.what == "take_off":
		main.say(e.id)
		_busy[g.id] = true
		g.pose({"drop": 0.4, "lean": 0.2, "stance": 0.3, "l": Vector3(0.35, -0.4, -0.2), "r": Vector3(-0.35, -0.4, -0.2)}, 16.0)
		await _wait(0.22)
		_busy.erase(g.id)
		_show.play("takeoff", g.root, e.d.strength)
		var known: Dictionary = KnownPowers.by(main.live.w.powers.state.known.get(g.id, {}), "fly")
		if not known.is_empty(): _wear({"power": known.id, "strength": known.strength}, g)      # wings, or a body that flies
		_noise.play("swish", 1.0, 0.5)
	elif e.d.what in ["fly_off", "land"]: main.say(e.id)
	elif e.d.has("with"): main.say(e.id)
	_goal_up[g.id] = e.d.up
	if e.d.has("with"):
		_goal_up[e.d.with] = e.d.up
		if not _alt.has(e.d.with): _alt[e.d.with] = 0.0
	await _wait(0.45 + clampf(absf(e.d.up - from) * 0.06, 0.0, 0.4))
	if e.d.what == "land":
		_noise.play("thud", -4.0, 0.7)
		_dust(g.root, 6)
	if e.d.what in ["take_off", "climb"]:
		await _wait(0.2)
		_follow = -1


## The lines somebody very fast leaves behind them.
func _streaks(me: Fighter, from: Vector3) -> void:
	if _show == null: return
	for p in [Fighter.HA_R, Fighter.FT_L, Fighter.FT_R, Fighter.SH_L]:
		var off: Vector3 = me.pts[p] - me.root
		_show.trail(from + off, me.pts[p], 0.08, 0.05, Color("#f2fbff"), 0.55)


## Something far heavier than a person comes down: a ring along the ground as wide as it reaches, dust, the
## picture shakes, and whoever it took off their feet goes over.
func _quake_under(e: Dictionary, g: Fighter) -> void:
	var at := Vector3(g.root.x, FLOOR + 0.05, g.root.z) if _alt.get(g.id, 0.0) < 0.5 else g.root
	_shudder = maxf(_shudder, 0.05 * e.d.far)
	_noise.play("slam", 3.0, 0.55)
	_dust(at, 10 + int(e.d.far * 6.0))
	for id in e.d.struck:
		if not cast.has(id) or cast[id].ragdoll: continue
		var way: Vector3 = ((cast[id].root - g.root) * Vector3(1, 0, 1)).normalized()
		if id in e.d.floored: _knock_down(cast[id], way, 1.0, Fighter.PELVIS)
		else: cast[id].jolt(Fighter.CHEST, way * 3.0 + Vector3.UP * 2.0)
	_shock(at, Vector3.UP, 1.0, e.d.far / 2.4)
	await _wait(0.35)


## A ring of pushed air that races outward from where a blow landed, square to the way it went.
func _shock(at: Vector3, way: Vector3, big: float, wide := 0.0) -> void:
	var ring := MeshInstance3D.new()
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.94
	hoop.outer_radius = 1.0
	hoop.rings = 28
	hoop.ring_segments = 4
	ring.mesh = hoop
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(1.0, 0.98, 0.9, 0.8)
	ring.material_override = paint
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.position = at
	var up := way.normalized() if way.length() > 0.1 else Vector3.UP
	ring.basis = Basis(Quaternion(Vector3.UP, up)) if up.y > -0.99 else Basis.IDENTITY
	var flat := ring.basis
	var t := 0.0
	while t < 0.4:
		t += await _ticked
		var u := minf(t / 0.4, 1.0)
		ring.basis = flat * Basis.from_scale(Vector3(1, 0.35, 1) * (wide if wide > 0.0 else minf(big, 1.4)) * lerpf(0.3, 2.4, 1.0 - pow(1.0 - u, 3.0)))
		paint.albedo_color.a = 0.55 * (1.0 - u) * (1.0 - u)
	ring.queue_free()


## Down on them, or up at somebody who is well above.
func _through_the_air(d: Dictionary, me: Fighter, foe: Fighter) -> bool:
	return d.get("dive", false) or "fly" in d.get("power", []) and absf(me.root.y - foe.root.y) > 0.8


## Comes at them in a straight line, fist first, and does not slow down for the ground.
func _dive(e: Dictionary, me: Fighter, foe: Fighter, lands: bool) -> void:
	_let_loose()
	_moves.erase(me.id)
	_going.erase(me.id)
	if not _alt.has(me.id): _alt[me.id] = 0.0
	if e.d.has("from_up") and not e.d.has("fall") and absf(_alt[me.id] - e.d.from_up) > 1.0:
		_goal_up[me.id] = e.d.from_up
		await _wait(0.3)
	var ram: bool = "throw" in e.d.get("power", [])
	var grab: bool = e.kind == "fight_move"
	_busy = {me.id: true}
	_hold_pose[me.id] = "dive"
	# First they draw back, so that it can be seen coming, and the camera goes with them.
	_follow = me.id
	_followed = me.id
	_followed_at = _clock
	_beside_dash(me, foe)
	var back := ((me.root - foe.root) * Vector3(1, 0, 1)).normalized() * 0.7 + Vector3.UP * 0.45
	_hold_pose[me.id] = "wind"
	me.set_meta("way", foe.root - me.root)
	_noise.play("swish", -6.0, 0.35)
	var drawn := 0.0
	while drawn < 0.34:
		var step: float = await _ticked
		drawn += step
		me.root += back * step / 0.34
		_alt[me.id] = me.root.y - FLOOR
		_goal_up[me.id] = _alt[me.id]
	_hold_pose[me.id] = "rush"
	var from := me.root
	var body := Vector3.UP * 0.98 * me.tall
	if not lands:                 # out of its way
		_busy[foe.id] = true
		var side := ((foe.root - me.root) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
		if side == Vector3.ZERO: side = foe.ahead().cross(Vector3.UP)
		me.set_meta("aim", foe.middle())
		if not foe.ragdoll:
			_run_to(foe.id, _floor_at(foe.root + side * 1.5, _spot(foe.id)), 0.42, true)
			foe.pose({"drop": 0.4, "lean": 0.3, "side": 0.25, "l": Vector3(0.3, 0.4, 0.2), "r": Vector3(-0.3, 0.4, 0.2)}, 20.0)
	var aim: Vector3 = me.get_meta("aim") if not lands else foe.middle()
	var seconds := clampf(from.distance_to(foe.root) / maxf(e.d.get("speed", 12.0), 9.0), 0.28, 0.8)
	main.say(e.id)
	_noise.play("swish", 2.0, 0.5)
	_shudder = maxf(_shudder, 0.03)
	_rush = 1.0
	var kicks: bool = e.d.get("part", "") == "leg" and not ram
	var printed := 0.0
	var t := 0.0
	while t < seconds:
		var gone: float = await _ticked
		t += gone
		printed += gone
		if printed > 0.045 and _show:      # prints of themselves, left behind in the air
			printed = 0.0
			_show.ghost(me, Color("#dff1ff"), 0.3, 0.45)
		if lands: aim = foe.middle()
		elif _wings.has(foe.id): _rolls[foe.id] = TAU * smoothstep(0.2, 1.0, t / seconds)
		var line := (aim - from - body).normalized()
		var to := aim - line * 1.05 - body
		var u := clampf(t / seconds, 0.0, 1.0)
		me.root = from.lerp(to, u * u * u * (1.5 - 0.5 * u))
		_alt[me.id] = me.root.y - FLOOR
		_goal_up[me.id] = _alt[me.id]
		me.set_meta("way", line)
		if u > 0.55: _hold_pose[me.id] = "ram" if ram else "carry" if grab else "kick" if kicks else "strike"
	_rush = 0.0
	_rolls.erase(foe.id)
	_streaks(me, from)
	if lands and e.kind == "blow":
		var met := foe.gap_to(me.striker(Fighter.HA_R), "")
		for i in 6:
			if met[0] <= 0.0: break
			var by: Vector3 = (met[1] - me.striker(Fighter.HA_R)[1]).limit_length(met[0] + 0.02)
			me.shift(by)
			_alt[me.id] += by.y
			met = foe.gap_to(me.striker(Fighter.HA_R), "")
		touches.append(["dive", met[0], true])
		_hit(e, me, foe, met[1], true)
		_freeze = 0.09
		_shudder = maxf(_shudder, 0.12)
		_shock(met[1], me.get_meta("way"), clampf(e.d.get("v", 6.0) / 9.0, 0.6, 1.3))
		_show.play("thump", met[1], 60.0)
	else:
		_dust(foe.root, 6)
	# They swing back up on what is left of the speed.
	me.set_meta("way", ((aim - from) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.6)
	_goal_up[me.id] = maxf(_alt[me.id], 0.0) + 0.6
	_hold_pose.erase(me.id)
	_busy.erase(me.id)
	_at[me.id] = _cell(me.root)
	if not lands: await _wait(0.35)
	_follow = -1


## Takes hold of them under the arms and goes up.
func _lift(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_let_loose()
	if foe.ragdoll:
		foe.rise()
		await _wait(0.35)
	for g in [me, foe]:
		_moves.erase(g.id)
		_going.erase(g.id)
		if not _alt.has(g.id): _alt[g.id] = maxf(g.root.y - FLOOR, 0.0)
	_busy = {me.id: true, foe.id: true}
	_hold_pose[me.id] = "carry"
	_run_to(me.id, foe.root, 0.3)
	_goal_up[me.id] = _alt[foe.id]
	await _wait(0.3)
	main.say(e.id)
	_noise.play("block", 0.0, 0.7)
	_hold_pose.erase(me.id)
	_busy.clear()
	_aloft = [me.id, foe.id]
	_goal_up[me.id] = e.d.up
	_goal_up[foe.id] = e.d.up
	_show.play("takeoff", foe.root, e.d.strength)
	await _wait(0.8)


## Lets go, or loses hold of them. Gravity does the rest.
func _let_drop(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	main.say(e.id)
	await _wait(0.25)
	_aloft = []
	_alt[me.id] += 1.25           # they were above the one they carried, and stay there
	_goal_up[me.id] = _alt[me.id]
	foe.root = Vector3(foe.middle().x, foe.root.y, foe.middle().z)
	var seconds := _drop_to(foe, e.d.get("up", 0.0))
	foe.let_go(Vector3.ZERO, Vector3(_luck.randf_range(-2, 2), 0, _luck.randf_range(-2, 2)))
	_wings.erase(foe.id)
	_flights[foe.id] = [foe.middle(), foe.root, 0.0, seconds, 0.0]
	_follow = foe.id
	await _wait(seconds)
	_noise.play("slam", 2.0, 0.8)
	_dust(foe.root, 16)
	_star(foe.middle(), 0.6, Color("#ffd75a"))
	_freeze = 0.05
	await _wait(0.7)
	_follow = -1


## Still on the way down on screen when the simulation has them lower already.
func _hangs_over(g: Fighter, up: float) -> bool: return _alt.get(g.id, 0.0) - up > 0.3


## From here on they are falling to `up`. Says how long that takes.
func _drop_to(g: Fighter, up: float) -> float:
	var high: float = maxf(_alt.get(g.id, 0.0) - up, 0.0)
	_alt[g.id] = up
	_goal_up[g.id] = up
	g.root.y = FLOOR + up
	_hold_pose.erase(g.id)
	return maxf(sqrt(2.0 * high / 9.81), 0.2)


## The very spot where the simulation says the body stopped.
func _stop(e: Dictionary) -> Vector3: return _on_plan(e.d.stop[0], e.d.stop[1]) + Vector3.UP * e.d.get("up", 0.0)


func _throw(e: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	_busy = {me.id: true, foe.id: true}
	me.pose({"l": Vector3(0.28, 0.1, 0.66), "r": Vector3(-0.28, 0.0, 0.66), "lean": 0.22, "drop": 0.12}, 20.0)
	_lunge(me, foe, 0.72, 0.2)
	await _wait(0.22)
	if not e.d.hit:
		foe.pose({"l": Vector3(0.45, 0.2, 0.4), "r": Vector3(-0.45, 0.2, 0.4), "lean": -0.12, "drop": 0.22, "stance": 0.42}, 30.0)
		_noise.play("block", -3.0, 0.8)
		await _wait(0.12)
		_back_off(me, 0.5)
		await _wait(0.25)
		return
	_noise.play("block", -5.0, 0.7)
	me.pose({"drop": 0.34, "twist": -0.7, "lean": 0.3}, 16.0)
	foe.pose({"lean": 0.4, "drop": 0.05}, 16.0)
	await _wait(0.24)
	me.pose({"drop": 0.05, "twist": 1.1, "lean": 0.42, "l": Vector3(0.1, 0.1, 0.8), "r": Vector3(-0.02, 0.2, 0.9)}, 24.0)
	_noise.play("swish", 0.0, 0.7)
	await _wait(0.08)
	_hit(e, me, foe, await _connect(e, me, foe, Fighter.HA_R, ""), hard)
	await _send(e, me, foe, hard, clampf(0.4 + e.d.get("metres", 0.0) * 0.06, 0.45, 0.9))


func _grab(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_busy[me.id] = true
	me.pose({"l": Vector3(0.3, 0.1, 0.7), "r": Vector3(-0.3, 0.1, 0.7), "lean": 0.3, "drop": 0.14}, 22.0)
	_lunge(me, foe, 0.68 if e.d.hit else 0.95, 0.2)
	await _wait(0.2)
	if e.d.hit:
		_noise.play("block", -2.0, 0.65)
		_clinch = foe.id
		_hold = e.d.get("hold", "bear hug")
		if foe.tool != "" and foe.tool not in ["pistol", "crowbar", "shotgun", "bat", "fake gun", "kitchen knife"]: _let_fall(foe, foe.root)
		_busy.clear()
		await _wait(0.45)
		return
	_busy[foe.id] = true
	foe.pose({"l": Vector3(0.5, 0.25, 0.4), "r": Vector3(-0.5, 0.25, 0.4), "lean": -0.15}, 34.0)
	_noise.play("block", -3.0, 1.1)
	_back_off(foe, 0.5)
	await _wait(0.3)


func _let_loose() -> void:
	_clinch = -1
	_pinned = -1


func _back_off(g: Fighter, far: float) -> void:
	_run_to(g.id, _floor_at(g.root - g.ahead() * far, _spot(g.id)), 0.3, true)


func _disarm(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	await _meet(me, foe, 1.1)
	_busy = {me.id: true, foe.id: true}
	foe.pose({"r": Vector3(-0.1, 0.1, 0.6)}, 16.0)
	me.pose({"l": Vector3(0.1, 0.08, 0.62), "r": Vector3(-0.15, 0.05, 0.6), "lean": 0.24}, 24.0)
	_lunge(me, foe, 0.85, 0.16)
	await _wait(0.22)
	_noise.play("block", 0.0, 0.8)
	me.pose({"twist": 0.9 if e.d.hit else 0.4, "drop": 0.2}, 18.0)
	foe.pose({"twist": -0.7 if e.d.hit else 0.5, "side": -0.25, "lean": 0.25}, 18.0)
	await _wait(0.3)
	if e.d.hit:
		foe.hold("")
		me.hold(e.d.tool)
		_noise.play("clang", -4.0)
		_star(me.pts[Fighter.HA_R], 0.2, Color("#ffffff"))
		main.say(e.id)
		_back_off(me, 0.7)
	else:
		_back_off(me, 0.5)
	await _wait(0.3)


func _draw_gun(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	me.hold(e.d.tool)
	_busy = {me.id: true, foe.id: true}
	me.pose({"r": Vector3(0.0, 0.18, 0.8), "l": Vector3(0.1, 0.12, 0.6), "lean": 0.05, "stance": 0.34}, 14.0)
	foe.pose({"l": Vector3(0.36, 0.3, 0.3), "r": Vector3(-0.36, 0.3, 0.3), "lean": -0.18}, 12.0)
	if not e.d.small: main.say(e.id)
	await _wait(0.9)


func _shoot(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	me.hold(e.d.tool)
	_busy = {me.id: true, foe.id: true}
	_gunline = [me, foe]
	_frame_shot(me, foe)
	me.pose({"r": Vector3(0.0, 0.2, 0.85), "l": Vector3(0.1, 0.14, 0.62), "lean": 0.08, "stance": 0.34}, 18.0)
	await _wait(0.45)
	var from := me.pts[Fighter.HA_R] + me.ahead() * 0.25
	# The bullet is drawn where the simulation says it went: into the part it hit, or past them on the side it passed.
	var middle := foe.pts[Fighter.CHEST].lerp(foe.pts[Fighter.PELVIS], 0.35)
	var to := _point(foe, e.d.part)
	if not e.d.hit:
		var past: Array = e.d.get("pass", [0.7, 1.4])
		var right := ((middle - from) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
		var at: Vector3 = middle + right * float(past[0]) + Vector3.UP * (float(past[1]) - 1.2)
		# Somebody crouched or in the air is not the shape it was judged against, so it is kept visibly clear of them.
		for i in 30:
			to = from + (at - from).normalized() * (from.distance_to(at) + 10.0)
			if _air_round(foe, from, to) > 0.15: break
			at += right * (0.1 if past[0] >= 0.0 else -0.1)
	main.city.flash(from, to, 0.4, 0.07)
	last_shot = {"n": e.id, "hit": e.d.hit, "air": _air_round(foe, from, to), "who": foe.id}
	_noise.play("shot", 3.0)
	me.pose({"r": Vector3(-0.05, 0.42, 0.68), "lean": -0.1}, 40.0)
	main.say(e.id)
	if e.d.hit:
		main.city.mark(to, "HIT", Color("#ff5a48"))
		_hit(e, me, foe, to, e.d.dmg >= 11)
		await _after(e, me, foe, e.d.dmg >= 11)
	else:
		main.city.mark(from.lerp(to, from.distance_to(middle) / from.distance_to(to)), "MISS", Color("#ffffff"))
		await _wait(0.4)          # they flinch once it has gone by, not into it
		foe.pose({"drop": 0.4, "lean": 0.2, "l": Vector3(0.12, 0.45, 0.2), "r": Vector3(-0.12, 0.45, 0.2)}, 30.0)
		await _wait(0.3)
	_gunline = []


## Cuts to a view from the side of the line of fire, far enough back that the one with the gun and the one shot at
## are both on screen, with the least in the way.
func _frame_shot(me: Fighter, foe: Fighter) -> void:
	if not drives: return
	var mid := (me.middle() + foe.middle()) * 0.5
	var line := atan2(foe.root.x - me.root.x, foe.root.z - me.root.z)
	var reach := clampf(me.middle().distance_to(foe.middle()) * 1.1 + 3.5, 6.0, 30.0)
	_find_blocks(mid)
	var best := INF
	for aside in [PI * 0.5, -PI * 0.5, PI * 0.36, -PI * 0.36, PI * 0.64, -PI * 0.64]:
		for up in [0.18, 0.4, 0.7, 1.0]:
			var eye := _eye(mid, line + aside, up, reach)
			var cost: float = (_hidden_from(eye) + _in_the_way(mid, line + aside, up)) * 4.0 + up + absf(absf(aside) - PI * 0.5) * 0.5
			if cost < best:
				best = cost
				_turn = line + aside
				_tilt = up
	_shot_age = 0.0
	_held_view = 0.0
	main.cam._fly_to = Vector3.INF
	main.cam.focus = mid
	main.cam.turn = _turn
	main.cam.tilt = _tilt
	main.cam.zoom_to(reach)
	main.cam.fov = 38.0
	_drift.clear()
	_clear = maxf(minf(me.middle().distance_to(_eye(mid, _turn, _tilt, reach)), foe.middle().distance_to(_eye(mid, _turn, _tilt, reach))) - 0.5, 0.0)
	Mesher.material().set_shader_parameter("clear_to", _clear)


## Metres of air between a straight line and the nearest part of a body. Below zero it goes through.
func _air_round(g: Fighter, a: Vector3, b: Vector3) -> float:
	var least := INF
	for name: String in Fighter.BODY:
		for part: Array in Fighter.BODY[name]:
			var near := Geometry3D.get_closest_points_between_segments(a, b, g.pts[part[0]], g.pts[part[1]] + Vector3.UP * 0.001)
			least = minf(least, near[0].distance_to(near[1]) - part[2])
	return least


func _flee(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	_let_loose()
	_busy = {me.id: true}
	if e.d.hit: return                       # they get away: _ending shows them go
	me.set_meta("away", true)                # turns to run and is cut off
	me.heading += PI * 0.8
	me.pose({"lean": 0.3, "drop": 0.12}, 14.0)
	_run_to(me.id, _floor_at(me.root - (foe.root - me.root).normalized() * 0.9, _spot(me.id)), 0.35)
	await _wait(0.35)
	_run_to(foe.id, _floor_at(me.root + me.ahead() * 1.1, _spot(foe.id)), 0.3)
	await _wait(0.32)
	me.remove_meta("away")
	me.pose({"lean": -0.25, "l": Vector3(0.4, 0.2, 0.3), "r": Vector3(-0.4, 0.2, 0.3)}, 20.0)
	await _wait(0.25)


func _surrender(e: Dictionary, me: Fighter) -> void:
	_let_loose()
	_busy[me.id] = true
	me.pose({"l": Vector3(0.36, 0.62, 0.12), "r": Vector3(-0.36, 0.62, 0.12), "drop": 0.12, "lean": -0.08}, 9.0)
	main.say(e.id)
	await _wait(0.8)


## Someone else is hit. They get a stand-in too, for as long as it takes.
func _bystander(e: Dictionary) -> void:
	var id: int = e.who[0]
	var figure: Figure = main.city.figure_of(id)
	if figure == null or cast.has(id): return
	main.say(e.id)
	_star(figure.position + Vector3.UP * 1.1, 0.4, Color("#ffd75a"))
	_noise.play("heavy")
	figure.play("hurt")
	await _wait(0.6)


## A car that could not stop in time.
func _run_over(e: Dictionary) -> void:
	var g: Fighter = cast[e.who[1]]
	_let_loose()
	_pinned = -1
	_moves.erase(g.id)
	_going.erase(g.id)
	var end := _tile(Vector2i(e.d.to[0], e.d.to[1]))
	var way := (end - g.root).normalized() if end.distance_to(g.root) > 0.3 else g.ahead()
	main.say(e.id)
	_noise.play("heavy", 2.0, 0.7)
	_noise.play("crash", -4.0, 0.7)
	_star(g.pts[Fighter.CHEST], 0.5, Color("#ffd75a"))
	_follow = g.id
	var seconds := clampf(g.root.distance_to(end) / maxf(e.d.speed, 3.0), 0.35, 1.6)
	if e.d.get("down", false) or e.d.harm > 0:
		g.let_go(way * e.d.speed, Vector3.UP.cross(way) * 4.0)
		_flights[g.id] = [g.middle(), end, 0.25, seconds, 0.0]
	else: _run_to(g.id, end, seconds, true)
	await _wait(seconds + 0.4)
	_follow = -1
	_at[g.id] = Vector2i(e.d.to[0], e.d.to[1])


## A car picked up and thrown. It flies the path the simulation worked out, bends when it did there,
## and whatever it hits is hit at that moment.
func _throw_car(e: Dictionary) -> void:
	var d: Dictionary = e.d
	var me: Fighter = cast[e.who[0]]
	var foe: Fighter = cast[e.who[1]]
	var car: Car = main.city.car_of(d.car)
	if car == null: return
	var lands: Array = main.live.w.events.slice(e.id).filter(func(q): return q.kind == "car_lands" and q.causes[0] == e.id)
	_let_loose()
	_busy = {me.id: true}
	_lead = me.id
	_solid.append(car)
	if me.ragdoll: me.rise()
	var stood := Vector3(d.stood[0], FLOOR, d.stood[1])
	var by := _tile(Vector2i(d.at[0], d.at[1]))
	var walk := clampf(me.root.distance_to(by) / 4.5, 0.1, 1.2)
	_at[me.id] = Vector2i(d.at[0], d.at[1])
	_solid.erase(car)            # they have their hands on it, and it goes over their head
	_run_to(me.id, by, walk)
	_chase = car
	_beside_throw(stood if d.has("mind") else by, foe.middle())
	await _wait(walk)
	if stood.distance_to(by) > 0.3: me.heading = atan2(stood.x - by.x, stood.z - by.z)
	main.say(e.id)
	var mind: Dictionary = d.get("mind", {})
	var skin: ShaderMaterial
	if mind.is_empty():
		# Down to it, hands under the sill.
		me.pose({"drop": 0.42, "lean": 0.7, "stance": 0.5, "l": Vector3(0.3, -0.55, 0.5), "r": Vector3(-0.3, -0.55, 0.5)}, 12.0)
	else:
		if _show == null:
			_show = PowerShow.new()
			add_child(_show)
		me.pose(PowerPoses.REACH_OUT, 8.0)
		skin = _show.skin(car)
		_show.play("lift_motes", car.position, mind.strength)
	await _wait(0.2)
	_noise.play("clang", -6.0, 0.5)
	var from_at: Vector3 = car.transform * BentCar.BODY
	var from_turn := car.quaternion.normalized()
	var path: Array = d.path
	var up_at := Vector3(path[0][0], path[0][1], path[0][2])
	var up_turn := Quaternion(path[0][3], path[0][4], path[0][5], path[0][6]).normalized()
	var line := foe.root - me.root
	var facing := atan2(line.x, line.z)
	var was := me.heading
	if mind.is_empty(): me.pose({"drop": 0.12, "lean": -0.05, "stance": 0.5, "l": Vector3(0.42, 0.95, 0.05), "r": Vector3(-0.42, 0.95, 0.05)}, 7.0)
	else: me.pose(PowerPoses.RAISE, 4.0)
	# Nobody stands there to watch it go up: they are already on the move, or setting their feet to meet it.
	var goes: bool = d.foe[0] != d.foe[1]
	var counter: String = d.get("counter", "")
	if foe.ragdoll: foe.rise()
	_busy[foe.id] = true
	if goes: _run_to(foe.id, _tile(Vector2i(d.foe[1][0], d.foe[1][1])), 0.7, true)
	else: _brace(foe, me, counter)
	var t := 0.0
	while t < 0.55:
		t += await _ticked
		if skin: skin.set_shader_parameter("held", minf(t * 3.0, 1.0) * (0.55 + 0.1 * sin(t * 14.0)))
		var u := smoothstep(0.0, 1.0, minf(t / 0.55, 1.0))
		me.heading = lerp_angle(was, facing, u)
		# Up first, then over their head.
		car.place(Vector3(lerpf(from_at.x, up_at.x, u * u), lerpf(from_at.y, up_at.y, sin(u * PI / 2)), lerpf(from_at.z, up_at.z, u * u)), from_turn.slerp(up_turn, u))
	await _wait(0.08)
	me.pose({"drop": 0.2, "lean": 0.55, "stance": 0.6, "l": Vector3(0.25, 0.35, 0.8), "r": Vector3(-0.25, 0.35, 0.8)} if mind.is_empty() else PowerPoses.FLING, 26.0)
	if skin: _show.plain(car)
	_noise.play("swish", 2.0, 0.4)
	_at[foe.id] = Vector2i(d.foe[1][0], d.foe[1][1])
	if goes:
		if d.get("dodge", "") == "under": foe.pose({"drop": 0.6, "lean": 0.9, "stance": 0.4, "l": Vector3(0.25, 0.1, 0.6), "r": Vector3(-0.25, 0.1, 0.6)}, 16.0)
		elif d.get("dodge", "") == "side": foe.pose({"drop": 0.35, "lean": 0.5, "side": 0.5, "l": Vector3(0.6, 0.4, 0.2), "r": Vector3(-0.4, 0.3, 0.3)}, 14.0)
	var met: int = d.get("meet", -1)
	var swung := false
	var metal: Array = car.bends.duplicate(true)
	var made: Array = d.bends.duplicate()
	made.sort_custom(func(a, b): return a[7] < b[7])
	var broke: Array = d.broke.duplicate()
	t = 0.0
	while t < d.seconds:
		t += await _ticked
		var k := minf(t * 20.0, path.size() - 1.001)
		var p: Array = path[int(k)]
		var q: Array = path[int(k) + 1]
		var share := k - int(k)
		var at := Vector3(p[0], p[1], p[2]).lerp(Vector3(q[0], q[1], q[2]), share)
		car.place(at, Quaternion(p[3], p[4], p[5], p[6]).normalized().slerp(Quaternion(q[3], q[4], q[5], q[6]).normalized(), share))
		var step := t * 120.0
		if counter != "" and not swung and step >= met - 18:
			swung = true
			foe.pose(PowerPoses.FLING if counter == "punch" else {"drop": 0.35, "lean": 0.6, "stance": 0.6, "l": Vector3(0.25, 0.2, 0.7), "r": Vector3(-0.25, 0.2, 0.7)} if counter == "smash" else {"drop": 0.34, "lean": -0.2, "stance": 0.62, "l": Vector3(0.45, 0.55, 0.55), "r": Vector3(-0.45, 0.55, 0.55)}, 26.0)
		if counter != "" and met >= 0 and step >= met:
			var spot := foe.middle().lerp(car.transform * BentCar.BODY, 0.45)
			_star(spot, 1.1, Color("#ffd75a"))
			_dust(foe.root, 14)
			_noise.play("crash", 2.0, 0.5 if counter == "catch" else 0.8)
			met = -1
		if t > 0.35 and car not in _solid: _solid.append(car)
		var bent := false
		while not made.is_empty() and made[0][7] <= step:
			var b: Array = made.pop_front()
			metal.append(b)
			var spot: Vector3 = car.transform * (Vector3(b[0], b[1], b[2]) + BentCar.BODY)
			_noise.play("crash" if b[6] > 0.25 else "clang", clampf(-8.0 + b[6] * 16.0, -8.0, 2.0), _luck.randf_range(0.55, 0.8))
			_dust(spot, 5)
			_bits(spot, int(6 + b[6] * 20), Color("#cfe6ee"))
			bent = true
		if bent: car.bend_to(metal.duplicate(true))
		for b in broke.duplicate():
			if b.step > step: continue
			_break(b)
			broke.erase(b)
		for hit in lands.duplicate():
			if hit.d.step > step: continue
			_car_lands(hit)
			lands.erase(hit)
	for hit in lands: _car_lands(hit)
	for b in broke: _break(b)
	car.let_go()
	await _wait(0.9)             # long enough to see what is left of it
	_chase = null
	_busy.erase(foe.id)
	_busy.erase(me.id)


## Somebody is under or in front of it.
## Somebody who is not getting out of its way: turned to it, feet set, hands up. Arms over their head if they cannot take it.
func _brace(who: Fighter, from: Fighter, counter: String) -> void:
	who.heading = _toward(who, from)
	match counter:
		"catch": who.pose({"drop": 0.26, "lean": 0.18, "stance": 0.6, "l": Vector3(0.42, 0.5, 0.5), "r": Vector3(-0.42, 0.5, 0.5)}, 12.0)
		"punch": who.pose({"drop": 0.24, "lean": 0.1, "twist": -0.8, "stance": 0.62, "l": Vector3(0.2, 0.5, 0.4), "r": Vector3(-0.5, 0.4, -0.35)}, 12.0)
		"smash": who.pose({"drop": 0.1, "lean": -0.25, "stance": 0.5, "l": Vector3(0.2, 1.0, -0.1), "r": Vector3(-0.2, 1.0, -0.1)}, 12.0)
		_: who.pose({"drop": 0.4, "lean": -0.25, "twist": 0.6, "stance": 0.5, "l": Vector3(0.16, 0.78, 0.36), "r": Vector3(-0.16, 0.7, 0.42)}, 16.0)


func _car_lands(e: Dictionary) -> void:
	main.say(e.id)
	_noise.play("heavy", 2.0, 0.6)
	if not cast.has(e.who[0]):
		var figure: Figure = main.city.figure_of(e.who[0])
		if figure:
			_star(figure.position + Vector3.UP, 0.5, Color("#ffd75a"))
			figure.play("hurt")
		return
	var g: Fighter = cast[e.who[0]]
	var end := _tile(Vector2i(e.d.to[0], e.d.to[1]))
	var way := (end - g.root).normalized() if end.distance_to(g.root) > 0.3 else -g.ahead()
	_star(g.pts[Fighter.CHEST], 0.6, Color("#ffd75a"))
	if _chase:
		# They are rarely right on the middle of their tile, so the last bit is closed here: a hit has to touch.
		var half := Vector3(2.1, 0.75, 0.9)
		var here: Vector3 = _chase.transform.affine_inverse() * g.middle() - BentCar.BODY
		var short: Vector3 = _chase.basis * (here.clamp(-half, half) - here) * Vector3(1, 0, 1)
		if short.length() > 0.3: g.shift(short.normalized() * minf(short.length() - 0.3, 0.6))
		var on: Vector3 = (_chase.transform.affine_inverse() * g.middle() - BentCar.BODY).abs() - half
		touches.append(["car", maxf(maxf(on.x, on.y), maxf(on.z, 0.0)) - 0.3, true])
	_moves.erase(g.id)
	_going.erase(g.id)
	g.let_go(way * e.d.speed, Vector3.UP.cross(way) * 5.0)
	_flights[g.id] = [g.middle(), end, 0.3, clampf(g.root.distance_to(end) / maxf(e.d.speed, 3.0), 0.35, 1.6), 0.0]
	_at[g.id] = Vector2i(e.d.to[0], e.d.to[1])


# --- the end ---

func _ending(e: Dictionary) -> void:
	var d: Dictionary = e.d
	_let_loose()
	_busy.clear()
	var loser: Fighter = cast.get(d.loser)
	var winner: Fighter = cast.get(d.winner)
	main.say(e.id)
	match d.how:
		"held":
			_busy[winner.id] = true
			winner.rest({"lean": 0.04, "drop": 0.04, "l": Vector3(0.34, -0.44, 0.06), "r": Vector3(-0.34, -0.44, 0.06)}, 4.0)
			await _wait(2.4)
		"sent_away": await _wait(1.6)
		"down", "dead":
			if not loser.ragdoll: _knock_down(loser, (loser.root - winner.root).normalized(), 0.7, Fighter.CHEST)
			fallen[loser.id] = loser
			if loser.root.distance_to(winner.root) > 9.0: _follow = loser.id      # too far off to be seen beside the winner
			await _wait(0.6)
			_busy[winner.id] = true
			winner.rest({"lean": 0.22, "drop": 0.08, "l": Vector3(0.34, -0.42, 0.12), "r": Vector3(-0.34, -0.42, 0.12)}, 4.0)
			await _wait(1.0)
			if _follow == loser.id:          # and last of all, whoever is still standing
				_follow = winner.id
				await _wait(1.4)
		"gave_up", "pinned":
			_busy[loser.id] = true
			if d.how == "pinned":
				winner.pose({"l": Vector3(0.2, -0.1, 0.55), "r": Vector3(-0.2, -0.1, 0.55), "drop": 0.2, "lean": 0.32}, 10.0)
				_busy[winner.id] = true
				_lunge(winner, loser, 0.75, 0.3)
			loser.pose({"drop": 0.4, "lean": 0.18, "stance": 0.3, "l": Vector3(0.3, 0.6, 0.15), "r": Vector3(-0.3, 0.6, 0.15)}, 7.0)
			await _wait(1.3)
		"fled" when loser.has_meta("gone_over"): await _wait(0.9)
		"fled":
			_busy[loser.id] = true
			loser.set_meta("away", true)
			var away := (loser.root - winner.root).normalized()
			loser.heading = atan2(away.x, away.z)
			loser.pose({"lean": 0.34, "drop": 0.08, "l": Vector3(0.25, -0.2, 0.35), "r": Vector3(-0.25, -0.2, -0.1)}, 14.0)
			if _alt.get(loser.id, 0.0) > 0.5: _goal_up[loser.id] = _alt[loser.id] + 4.0
			_run_to(loser.id, _floor_at(loser.root + away * (14.0 if _wings.has(loser.id) else 4.0), _spot(loser.id)), 1.0)
			await _wait(1.0)
		_:
			for id in [f.a, f.b]:
				if cast[id].ragdoll: cast[id].rise()
				else: _back_off(cast[id], 0.6)
			await _wait(1.0)


## Hands everybody back to the ordinary view, standing where the fight left them.
func _leave() -> void:
	if _pools: _pools.hide()
	for id in cast:
		var g: Fighter = cast[id]
		g.get_node("Tag").queue_free()
		var figure: Figure = main.city.figure_of(id)
		if figure == null: continue
		var lies: bool = main.live.w.people[id].status == "dead" or main.live.w.people[id].act.get("k", "") == "down"
		if lies and fallen.has(id): continue
		fallen.erase(id)
		figure.stand_at(g.middle() if g.ragdoll else g.root, g.heading)
		figure.doubled = false
	over.emit()


# --- camera ---

## A side-on place for the camera that no other building stands in the way of.
func _choose_view(at_once: bool) -> void:
	if _fallen >= 0 and not at_once: return
	# Once it has a clear view it stays with it. Nothing twitches from blow to blow.
	if not at_once:
		if _held_view < 2.5 or _in_the_way((cast[f.a].middle() + cast[f.b].middle()) * 0.5, main.cam.turn, main.cam.tilt) <= 0.0: return
	_held_view = 0.0
	var a: Fighter = cast[f.a]
	var b: Fighter = cast[f.b]
	var mid := (a.middle() + b.middle()) * 0.5
	var line := atan2(b.root.x - a.root.x, b.root.z - a.root.z)
	_find_blocks(mid)
	var best := -INF
	var turn := _turn
	var tilt := _tilt
	for i in 24:
		var t := i * TAU / 24.0
		for up in [0.14, 0.34, 0.55, 0.85, 1.1] if _wings.is_empty() else [0.02, 0.16, 0.34, 0.55, 0.85]:      # from low down, somebody in the air has the sky behind them
			var score: float = absf(sin(t - line)) * 1.6 - up * 0.9
			if not at_once: score -= absf(angle_difference(t, _turn)) * 1.1
			score -= _in_the_way(mid, t, up) * 4.0
			if score > best:
				best = score
				turn = t
				tilt = up
	_turn = turn
	_tilt = tilt
	if at_once and drives:
		main.cam._fly_to = Vector3.INF     # drop whatever it was on its way to
		main.cam.focus = mid
		main.cam.turn = turn
		main.cam.tilt = tilt
		main.cam.zoom_to(_reach_for_two())
		main.cam.fov = 38.0
		main.cam.h_offset = 0.0
		main.cam.v_offset = 0.0
		_drift.clear()
	elif drives and absf(angle_difference(turn, main.cam.turn)) > 1.3:    # too far to swing round, so cut to it
		main.cam.turn = turn
		main.cam.tilt = tilt
		_drift.clear()


## Down and blowing hard: the chest heaves where they lie or kneel.
func _pant(who: Fighter) -> void:
	for i in 5:
		await _wait(0.45)
		if who.ragdoll: continue
		who.pose({"drop": 0.62 if i % 2 == 0 else 0.54, "lean": 0.5 if i % 2 == 0 else 0.34, "l": Vector3(0.22, -0.45, 0.35), "r": Vector3(-0.22, -0.45, 0.35), "stance": 0.3}, 8.0)


## A new shot from beside the two of them, mostly from low down, that nothing stands in the way of.
func _cut_to_side(mid: Vector3, line: float) -> void:
	_shot_age = 0.0
	_held_view = 0.0
	_shot_len = _luck.randf_range(3.6, 5.6)
	_orbit = -_orbit
	_find_blocks(mid)
	var best := -INF
	var turn := _turn
	var tilt := _tilt
	for i in 24:
		var t := i * TAU / 24.0
		for up in [0.07, 0.18, 0.34, 0.6]:
			var moved := absf(angle_difference(t, _turn))
			var score: float = absf(sin(t - line)) * 2.2 - up * 0.8 - _in_the_way(mid, t, up) * 5.0 + (1.0 if moved > 0.8 and moved < 2.4 else 0.0) + _luck.randf() * 0.5
			if score > best:
				best = score
				turn = t
				tilt = up
	_turn = turn
	_tilt = tilt
	if drives:
		main.cam.turn = turn
		main.cam.tilt = tilt
		main.cam.focus = mid
		main.cam.zoom_to(_reach_for_two() * 1.14)
		_drift.clear()


## A throw is seen from low down, a little to the side and past the one it is meant for, so the car comes towards
## whoever watches. One clean cut at most.
func _beside_throw(from: Vector3, to: Vector3) -> void:
	var line := atan2(to.x - from.x, to.z - from.z)
	var mid := (from + to) * 0.5 * Vector3(1, 0, 1)
	_held_view = 0.0
	_find_blocks(mid)
	var best := -INF
	for i in 24:
		var t := i * TAU / 24.0
		for up in [0.24, 0.4, 0.6, 0.85]:
			var score: float = minf(absf(sin(t - line)), 0.55) * 2.4 + cos(t - line) * 0.5 - up * 2.4 - absf(angle_difference(t, _turn)) * 0.15 - _hidden_from(_eye(mid, t, up, _reach_for_throw())) * 4.0
			if score > best:
				best = score
				_turn = t
				_tilt = up
	if drives and absf(angle_difference(_turn, main.cam.turn)) > 0.6:
		main.cam.focus = _between_throw(from, to)
		main.cam.turn = _turn
		main.cam.tilt = _tilt
		main.cam.zoom_to(_reach_for_throw())
		_drift.clear()


## Halfway between the car and the one it is meant for. Across a long street it stays with the car until that comes close.
func _between_throw(car: Vector3, foe: Vector3) -> Vector3:
	return foe.lerp(car, clampf(0.5 + (car.distance_to(foe) - 13.0) / 30.0, 0.5, 0.92)) * Vector3(1, 0, 1)


func _reach_for_throw() -> float:
	return clampf(8.5 + 0.75 * cast[f.a].middle().distance_to(cast[f.b].middle()), 11.0, 21.0)


## How much stands between the camera and the two of them: 0 is a clear view of both.
func _in_the_way(mid: Vector3, turn: float, tilt: float) -> float:
	return _hidden_from(_eye(mid, turn, tilt, _reach_for_two()))


func _eye(mid: Vector3, turn: float, tilt: float, reach: float) -> Vector3:
	return mid + Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt)) * reach + Vector3.UP * 1.2


func _hidden_from(eye: Vector3) -> float:
	var hidden := 0.0
	for b in _blocks:            # anything is better than standing inside a wall
		if b[2] >= 0 and eye.y < (b[1] if b[2] not in main.opened else 3.6) and b[0].has_point(Vector2(eye.x, eye.z)): return 3.0
	for who: Fighter in [cast[f.a], cast[f.b]]:
		var chest: Vector3 = who.middle() * Vector3(1, 0, 1) + Vector3.UP * (0.9 + _over(who))
		var steps := ceili(chest.distance_to(eye) / 0.8)
		for b in _blocks:
			var top: float = b[1] if b[2] not in main.opened else 3.4      # its roof is off, and its walls still stand
			if b[2] in main.opened and b[0].grow(-1.5).has_point(Vector2(chest.x, chest.z)): continue      # really inside it, not just beside it
			for k in range(1, steps):
				var at := chest.lerp(eye, float(k) / steps)
				if at.y < top and at.y > b[3] and b[0].has_point(Vector2(at.x, at.z)):
					hidden += 0.5
					break
			if hidden >= 1.0: return 1.0
	return hidden


## Everything near here that a camera could end up behind: [ground, top, building or -1, bottom].
func _find_blocks(mid: Vector3) -> void:
	_blocks = []
	var wide := _reach_for_two()
	for p in main.city.map.places:
		var box := Geo.rect(p.rect).grow(1.5)
		if box.grow(wide + 4.0).has_point(Vector2(mid.x, mid.z)): _blocks.append([box, 9.5 if p.style == "house" else 26.0, int(p.id), -1.0])
	for p in main.live.w.people:      # nor behind somebody who stopped to look
		var figure: Figure = main.city.figure_of(p.id)
		if figure and not cast.has(p.id) and figure.position.distance_to(mid) < 9.0:
			_blocks.append([Rect2(figure.position.x - 0.55, figure.position.z - 0.55, 1.1, 1.1), 2.3, -1, -1.0])
	for q in main.city.map.props:
		if q.kind == "car" and Vector2(q.pos[0] - mid.x, q.pos[1] - mid.z).length() < wide + 2.0:
			_blocks.append([Rect2(q.pos[0] - 2.0, q.pos[1] - 2.0, 4.0, 4.0), 1.9, -1, -1.0])
		if q.kind in ["tree", "container", "dumpster"] and Vector2(q.pos[0] - mid.x, q.pos[1] - mid.z).length() < wide + 4.0:
			_blocks.append([Rect2(q.pos[0] - 1.7, q.pos[1] - 1.7, 3.4, 3.4), 7.0 if q.kind == "tree" else 2.6, -1, 0.7 if q.kind == "tree" else -1.0])


func _film(dt: float) -> void:
	var hour: float = main.live.w.hour()
	_lamp.position = (cast[f.a].middle() + cast[f.b].middle()) * 0.5 + Vector3(sin(_turn), 0, cos(_turn)) * 2.5 + Vector3.UP * 3.6
	_lamp.light_energy = lerpf(_lamp.light_energy, 1.6 if hour < 6.5 or hour > 19.5 else 0.0, 1.0 - exp(-3.0 * dt))
	if not drives: return
	if not _gunline.is_empty():          # held on the shooter and the target until the shot has been seen
		var between: Vector3 = (_gunline[0].middle() + _gunline[1].middle()) * 0.5
		main.cam.focus = _ease("focus", main.cam.focus, between, 8.0, dt)
		return
	var a: Vector3 = cast[f.a].middle()
	var b: Vector3 = cast[f.b].middle()
	var with := _follow if _follow >= 0 else _fallen
	var mid := (a + b) * 0.5
	mid.y = -0.15 + 0.75 * _larger() + (_over(cast[f.a]) + _over(cast[f.b])) * 0.5
	if a.distance_to(b) > 10.0 and cast.has(_lead):      # too far apart for one picture: stay with whoever is doing something
		var doer: Fighter = cast[_lead]
		mid = doer.middle().move_toward(cast[_other(_lead)].middle(), 3.0)
		mid.y = -0.15 + 0.75 * _larger() + _over(doer)
	if with >= 0: mid = cast[with].middle() * Vector3(1, 0, 1) + Vector3.UP * _over(cast[with])
	if _chase: mid = _between_throw(_chase.position, cast[_other(_lead)].middle())
	_pull = move_toward(_pull, 26.0 if _rush > 0.0 else 14.0 if _fallen >= 0 else 7.0 if with >= 0 else 5.0 if not _wings.is_empty() else 3.0, (60.0 if _rush > 0.0 else 12.0) * dt)
	var cam: GodCamera = main.cam
	_held_view += dt
	var far := with < 0 and not _clash_view and _chase == null and _lead >= 0 and a.distance_to(b) > (9.0 if _behind else 12.0) and (_wings.is_empty() or absf(a.y - b.y) < 4.0)
	if far: mid = _look_past(_lead, not _behind)
	elif with < 0 and not _clash_view and _chase == null:
		# Cut like a film does: a new side every few seconds, sooner if one of them is standing in front of the other.
		_shot_age += dt
		var line := atan2(b.x - a.x, b.z - a.z)
		if _behind or _shot_age > _shot_len or _shot_age > 1.6 and (absf(sin(_turn - line)) < 0.45 or _in_the_way(mid, _turn, _tilt) > 0.0): _cut_to_side(mid, line)
		_turn += 0.11 * _orbit * dt      # the camera is always slowly going somewhere
	_behind = far
	cam.focus = _ease("focus", cam.focus, mid, _pull, dt)
	cam.turn = _ease("turn", cam.turn, cam.turn + angle_difference(cam.turn, _turn), 1.6 if with < 0 else 3.0, dt)
	cam.tilt = _ease("tilt", cam.tilt, _tilt, 1.6 if with < 0 else 3.0, dt)
	cam.zoom_to(_ease("reach", cam.reach, _follow_reach(with) * clampf(_sizes[with].now if _sizes.has(with) else 1.0, 0.45, 2.4) if with >= 0 else _reach_for_throw() + 2.9 * _larger() if _chase else BEHIND + 5.0 * _larger() if far else _reach_for_two() * lerpf(1.14, 0.9, clampf(_shot_age / _shot_len, 0.0, 1.0)), 1.8 if with < 0 else 3.0, dt))
	cam.fov = _ease("fov", cam.fov, 30.0 if _close > 0.0 else 45.0 if _rush > 0.0 else 38.0, 5.0 if _rush > 0.0 else 3.0, dt)
	# Whatever stands between the camera and the nearest of them fade out of the way.
	var eye := _eye(cam.focus, cam.turn, cam.tilt, cam.reach)
	var near: float = cast[with].middle().distance_to(eye) if with >= 0 else minf(a.distance_to(eye), b.distance_to(eye))
	_clear = maxf(_ease("clear", _clear, near - 0.5, 6.0, dt), 0.0)
	Mesher.material().set_shader_parameter("clear_to", _clear)


## Close to somebody who races in through the air, a little back from somebody who falls out of it.
func _follow_reach(id: int) -> float:
	if _wings.is_empty(): return 11.0 if cast[id].ragdoll and _flights.has(id) else 8.0
	return 10.0 if cast[id].ragdoll else 7.5 if _rush > 0.0 else 9.0


## A place beside the way somebody is about to fly, low down, near to where the camera is already.
func _beside_dash(me: Fighter, foe: Fighter) -> void:
	var line := atan2(foe.root.x - me.root.x, foe.root.z - me.root.z)
	var mid := me.middle().lerp(foe.middle(), 0.5) * Vector3(1, 0, 1) + Vector3.UP * lerpf(_over(me), _over(foe), 0.5)
	_held_view = 0.0
	_find_blocks(mid)
	var best := -INF
	for i in 24:
		var t := i * TAU / 24.0
		for up in [0.05, 0.2, 0.4, 0.7]:
			var score: float = minf(absf(sin(t - line)), 0.8) * 1.6 - up * 0.6 - absf(angle_difference(t, _turn)) * 0.7 - _hidden_from(_eye(mid, t, up, 9.0)) * 4.0
			if score > best:
				best = score
				_turn = t
				_tilt = up


## People with powers fight across a street, so the camera stands farther back for them.
func _reach_for_two() -> float:
	var apart: float = cast[f.a].middle().distance_to(cast[f.b].middle())
	var high := absf(_over(cast[f.a]) - _over(cast[f.b]))
	if not _wings.is_empty(): return clampf(5.5 + apart * 0.95, 8.0, 13.0)
	return clampf(4.4 + apart * 0.95 + high * 0.7, 5.6, 14.0) * (_nearer() if apart < 6.0 and high < 2.0 else 1.0) + 2.9 * _larger()


## Far apart, the camera stands behind the one who shoots and looks past them at the other.
## Returns the point it looks at.
func _look_past(id: int, fresh: bool) -> Vector3:
	var me: Vector3 = cast[id].middle() * Vector3(1, 0, 1) + Vector3.UP * _over(cast[id])
	var foe: Vector3 = cast[_other(id)].middle() * Vector3(1, 0, 1) + Vector3.UP * _over(cast[_other(id)])
	var line := atan2(me.x - foe.x, me.z - foe.z)
	var mid := me.move_toward(foe, minf(me.distance_to(foe) * 0.3, 5.0))
	if fresh or _held_view > 2.5 and _hidden_from(_eye(mid, _turn, _tilt, BEHIND)) > 0.0:
		_held_view = 0.0
		_find_blocks(mid)
		var best := INF
		var ideal := clampf(atan2(me.y - foe.y, maxf(Vector2(me.x - foe.x, me.z - foe.z).length(), 2.0)) * 0.7 + 0.12, 0.0, 1.0)
		for up in [0.22, 0.4, 0.62] if _wings.is_empty() else [ideal, ideal + 0.2, ideal + 0.45]:      # looks up at somebody who hangs above them
			for aside in [0.38, -0.38, 0.65, -0.65]:
				var cost: float = _hidden_from(_eye(mid, line + aside, up, BEHIND)) * 4.0 + up + absf(aside) + 0.4 * absf(angle_difference(line + aside, _turn))
				if cost < best:
					best = cost
					_aside = aside
					_tilt = up
	_turn = line + _aside
	return mid


## Glides to a value: starts gently, never overshoots, never jumps.
func _ease(what: String, at, to, stiff: float, dt: float):
	var off = at - to
	var v = _drift.get(what, off * 0.0)
	var step = (v + off * stiff) * dt
	var fade := exp(-stiff * dt)
	_drift[what] = (v - step * stiff) * fade
	return to + (off + step) * fade


# --- marks in the air ---

## A comic book star. No blood.
func _star(at: Vector3, big: float, col: Color) -> void:
	var g := Mesher.new()
	for i in 7:
		g.xf = Transform3D(Basis(Vector3(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1), _luck.randf_range(-1, 1)).normalized(), _luck.randf() * TAU), Vector3.ZERO)
		g.box(Vector3.ZERO, Vector3(0.09, _luck.randf_range(1.5, 2.7), 0.09), col if i % 2 == 0 else Color("#fff6d8"), Mesher.GLOW, 0.0, true)
	var mi := g.instance(self, "Star")
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * big
	var left := 0.16
	while left > 0.0:
		left -= await _ticked
		mi.scale = Vector3.ONE * maxf(big * left / 0.16, 0.01)
	mi.queue_free()


func _bits(at: Vector3, count: int, col: Color) -> void:
	var mesh := Mesher.new()
	mesh.box(Vector3.ZERO, Vector3.ONE * 0.08, col, 1.0, 0.0, true)
	var all := []
	for i in count:
		var mi := mesh.instance(self, "Bit")
		mi.position = at
		mi.scale = Vector3.ONE * _luck.randf_range(0.5, 1.5)
		all.append([mi, Vector3(_luck.randf_range(-2.4, 2.4), _luck.randf_range(0.6, 3.6), _luck.randf_range(-2.4, 2.4))])
	var left := 0.8
	while left > 0.0:
		var dt: float = await _ticked
		left -= dt
		for b in all:
			b[1].y -= 9.8 * dt
			b[0].position += b[1] * dt
			b[0].rotation += b[1] * dt * 3.0
			var low := FLOOR + 0.05 + (_storey(_at[f.a]) if _at.has(f.a) else 0.0)
			if b[0].position.y < low:
				b[0].position.y = low
				b[1] *= Vector3(0.6, -0.3, 0.6)
	for b in all: b[0].queue_free()


func _dust(at: Vector3, count: int) -> void:
	var all := []
	for i in count:
		var g := Mesher.new()
		g.blob(Vector3.ZERO, Vector3.ONE * 0.16, Color("#d9d0bf"), i)
		var mi := g.instance(self, "Dust")
		mi.position = at
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all.append([mi, Vector3(_luck.randf_range(-1.6, 1.6), _luck.randf_range(0.1, 0.9), _luck.randf_range(-1.6, 1.6))])
	var left := 0.6
	while left > 0.0:
		var dt: float = await _ticked
		left -= dt
		for b in all:
			b[0].position += b[1] * dt
			b[1] *= exp(-3.0 * dt)
			b[0].scale = Vector3.ONE * maxf(sin(clampf(left / 0.6, 0.0, 1.0) * PI * 0.8) * 1.5, 0.01)
	for b in all: b[0].queue_free()


## A bright streak behind the fist or foot that is on its way.
func _draw_trail() -> void:
	var m: ImmediateMesh = _trail.mesh
	m.clear_surfaces()
	if _trail_of.is_empty(): return
	_trail_pts.append(_trail_of[0].pts[_trail_of[1]])
	if _trail_pts.size() > 7: _trail_pts.pop_front()
	if _trail_pts.size() > 2 and _trail_pts[0].distance_to(_trail_pts[-1]) < 0.12:
		_trail_of = []
		return
	if _trail_pts.size() < 3: return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, Mesher.material())
	for i in _trail_pts.size():
		var w := 0.09 * i / _trail_pts.size()
		for s in [-1.0, 1.0]:
			m.surface_set_color(Color(1.0, 0.97, 0.85, Mesher.GLOW))
			m.surface_set_uv(Vector2.ZERO)
			m.surface_set_normal(Vector3.UP)
			m.surface_add_vertex(_trail_pts[i] + Vector3.UP * w * s)
	m.surface_end()
