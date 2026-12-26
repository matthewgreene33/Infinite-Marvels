extends SceneTree
## Shows one power at a time on two people in the real city street, close up. The city around them keeps running.
## How far, how fast and how long all come from the powers' own numbers and from sim/push.gd.
## godot --path . -s powers/looks/tools/act_film.gd -- <act> <strength> [sheet.png [columns [rows]]]
## With a picture name it saves evenly spread frames as one sheet. Without it, run it with --write-movie and --fixed-fps 30.
## With "clip" and a number instead of a picture it leaves out the caption and stops after that many seconds, for the page with all powers.

const Push := preload("res://sim/push.gd")
const CarBody := preload("res://sim/car_body.gd")
const ThrownCars := preload("res://sim/thrown_cars.gd")
const FLOOR := 0.17
const STREET := 40.0
const WALL := 46.0          # the front of the brick house behind them
const ACROSS := 57.0        # the houses on the other side begin behind this
const SIDE := -PI / 2 + 0.42     # over the shoulder of whoever acts, so the camera stays in the street

signal ticked(dt: float)
var main: Node3D
var cam: GodCamera
var show := PowerShow.new()
var s := 30.0
var me: Fighter
var foe: Fighter
var clock := 0.0
var slow := 1.0
var freeze := 0.0
var shake := 0.0
var flights := {}            # Fighter -> [from, to, height, seconds, gone]
var walks := {}              # Fighter -> [from, to, seconds, gone]
var free_bodies := {}        # Fighter whose points an act places itself
var each := Callable()       # called every tick with dt
# What the camera looks at, from how far, from which side and how steeply.
var focus := Callable()
var reach := 9.0
var turn := 0.0
var tilt := 0.2
var lens := 6.0              # how quickly it follows
var worn: PowerBody          # what a power made of the body of whoever has it
var held: PowerHold         # what keeps somebody where they are
var big: PowerSize          # how large whoever has the power is right now
var hurt: PowerWounds
var guard: PowerGuard
var theirs: PowerBody       # what the other one's power makes of them
var far_back := 1.0          # a square picture needs more room
var rates := {}             # Fighter -> how fast time goes for them, 1 if not here
var shots: Array = []
var every := 0
var done := false
var text := Label.new()


func _init() -> void: _go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	s = float(a[1])
	seed(7)
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	cam = main.cam
	main.set_process(false)
	cam.set_process(false)
	main.open(12)
	main._set_auto(false)
	main.live.run_to(main.live.w.tick + int(main.live.w.HOUR * 5))
	main.live.w.above.weather("clear", 600)
	main.city.apply_snapshot(main.live.snapshot(), false)
	main.city.weather.turn("clear", true)
	main.live.speed = 0.3
	for c in main.get_children():
		if c is CanvasLayer: c.visible = false
	main.add_child(show)
	_caption({"rise": "fire", "fire_blast": "fire", "flying_punch": "flight", "carry_off": "flight", "mind_car": "telekinesis"}.get(a[0], a[0]))
	_run(a[0])
	var i := 0
	var step := 1.0 / 30.0
	var clip := a.size() > 3 and a[2] == "clip"
	text.visible = not clip
	if clip: far_back = 1.3
	var sheet := a.size() > 2 and not clip
	var cols := int(a[3]) if a.size() > 3 else 5
	var rows := int(a[4]) if a.size() > 4 else 2
	var gap := float(a[5]) if a.size() > 5 else 0.4
	var next := float(a[6]) if a.size() > 6 else 0.2
	while not done and not (clip and i * step >= float(a[3])) and (not sheet or shots.size() < cols * rows):
		_tick(step)
		i += 1
		if clip and i % 2: continue           # 15 pictures a second are enough there
		if not sheet: await process_frame
		elif i * step >= next:
			next += gap
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			shots.append(im)
		elif i % 6 == 0:
			RenderingServer.render_loop_enabled = false
			await process_frame
			RenderingServer.render_loop_enabled = true
	if sheet and not shots.is_empty():
		var z: Vector2i = shots[0].get_size()
		var all := Image.create(z.x * cols, z.y * rows, false, Image.FORMAT_RGB8)
		for k in shots.size(): all.blit_rect(shots[k], Rect2i(Vector2i.ZERO, z), Vector2i(z.x * (k % cols), z.y * (k / cols)))
		all.save_png(a[2])
	print("%s %d: %.1f s, %d draws" % [a[0], s, i * step, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()


func _run(act: String) -> void:
	if has_method(act): await call(act)
	elif _acts(act): await _any_act(act)
	elif PowerBody.has_look(act) and not (PowerShot.KINDS.has(act) and not _use(act).calls.any(func(c): return c in ["strength", "tough", "spikes", "shield_self"])): await _any_body(act)
	elif PowerShot.KINDS.has(act): await _any_shot(act)
	elif PowerShot.ONLY_WITH.has(act) and _use(act).calls.any(func(c): return c in PowerShot.ONLY_WITH[act][1]): await _any_shot(act)
	elif PowerTouch.LOOKS.has(act) and (PowerTouch.LOOKS[act].way != "none" or _use(act).calls.any(func(c): return PowerTouch.TAKEN.has(c) or c in ["wound", "panic"])): await _any_touch(act)
	else: await _any_deed(act)
	done = true


## The power, how strong it is, and which of its uses this is.
func _caption(id: String) -> void:
	var layer := CanvasLayer.new()
	_say(id)
	text.set_anchors_preset(Control.PRESET_TOP_WIDE)
	text.offset_top = root.get_visible_rect().size.y * 0.08
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_constant_override("outline_size", int(root.get_visible_rect().size.x * 0.018))
	text.add_theme_color_override("font_outline_color", Color("#1c2238"))
	root.add_child(layer)
	layer.add_child(text)


func _say(id: String) -> void:
	var use := ""
	for u in EffectWorld.catalog()[id].uses:
		if u.at <= s: use = u.name
	text.text = "%s  %d\n%s" % [EffectWorld.catalog()[id].name, s, use]
	text.add_theme_font_size_override("font_size", int(root.get_visible_rect().size.x * minf(0.075, 1.5 / text.text.get_slice("\n", 0).length())))


# --- time ---

func _tick(dt: float) -> void:
	main.tick_view(dt)
	freeze -= dt
	var g := 0.0 if freeze > 0.0 else dt * slow
	clock += g
	if g > 0.0:
		if each.is_valid(): each.call(g)
		for f: Fighter in walks.keys():
			var m: Array = walks[f]
			m[3] += g
			f.root = m[0].lerp(m[1], 1.0 - pow(1.0 - minf(m[3] / m[2], 1.0), 2.0))
			if m[3] >= m[2]: walks.erase(f)
		for f: Fighter in [me, foe]:
			if f == null or free_bodies.has(f): continue
			if not f.ragdoll:
				f.advance(g * rates.get(f, 1.0))
				continue
			if flights.has(f):
				var m: Array = flights[f]
				m[4] += g
				var u := minf(m[4] / m[3], 1.0)
				var at: Vector3 = m[0].lerp(m[1], 1.0 - pow(1.0 - u, 1.6))
				at.y = lerpf(m[0].y, FLOOR + 0.27, minf(u * 1.6, 1.0)) + m[2] * 4.0 * maxf(minf(u * 1.6, 1.0) * (1.0 - u * 1.6), 0.0)
				for i in 15: f._vel[i] += Vector3.UP.cross(m[1] - m[0]).normalized().cross(f.pts[i] - f._mid) * -34.0 * (1.0 - u) * g   # tumbles on
				f.follow(at, g)
				if u >= 1.0: flights.erase(f)
			else: f.follow(f._mid, g)
			f.draw(g)
	if g > 0.0:
		for look in [worn, theirs, held, hurt, guard, big]:
			if look: look.tick(g)
	show.tick(g)
	ticked.emit(g)
	_aim(dt)


func wait(seconds: float) -> void:
	while seconds > 0.0: seconds -= await ticked


var _cut := false

## The next picture is from the new place at once.
func cut() -> void: _cut = true


func _aim(dt: float) -> void:
	shake *= exp(-7.0 * dt)
	var at: Vector3 = focus.call()
	var how := 1.0 - exp(-lens * dt) if clock > dt * 1.5 and not _cut else 1.0
	_cut = false
	cam.focus = cam.focus.lerp(at, how)
	cam.reach = lerpf(cam.reach, reach, how)
	cam.turn = lerp_angle(cam.turn, turn, how)
	cam.tilt = lerpf(cam.tilt, tilt, how)
	var off := Vector3(sin(cam.turn) * cos(cam.tilt), sin(cam.tilt), cos(cam.turn) * cos(cam.tilt)) * cam.reach * far_back
	if off.z > 0.0 and cam.focus.y + off.y < 7.0: off *= clampf((ACROSS - cam.focus.z) / off.z, 0.2, 1.0)
	cam.position = cam.focus + off + Vector3.UP * 0.3
	cam.look_at(cam.focus + Vector3.UP * 0.3 + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake)
	main.city.follow_camera(cam)
	for id in main.city._people: main.city._people[id].visible = main.city._people[id].visible and main.city._people[id].position.distance_to(cam.position) > 2.5


# --- people ---

func person(nth: int, at: Vector3, toward: Vector3) -> Fighter:
	var able: Array = main.live.w.people.filter(func(p): return p.status == "free" and p.build == "medium" and p.age >= 18 and p.role not in ["officer", "doctor", "nurse"])
	nth = mini(nth, able.size() - 1)
	var figure: Figure = main.city.figure_of(able[nth].id)
	var f := Fighter.new()
	main.add_child(f)
	var q: Dictionary = figure.seen.duplicate(true)
	q.hidden = false
	f.setup(able[nth].id, q, at, atan2(toward.x - at.x, toward.z - at.z))
	return f


func pair(gap: float, at := Vector3(52, FLOOR, 51.2)) -> void:
	me = person(3, at, at + Vector3.RIGHT)
	foe = person(8, at + Vector3.RIGHT * gap, at)
	me.pose(PowerPoses.GUARD, 8.0)
	foe.pose(PowerPoses.GUARD, 8.0)


func hands(f: Fighter) -> Vector3: return (f.pts[Fighter.HA_L] + f.pts[Fighter.HA_R]) * 0.5

func fist(f: Fighter) -> Vector3: return f.pts[Fighter.HA_R]

func walk(f: Fighter, by: Vector3, seconds: float) -> void: walks[f] = [f.root, f.root + by, seconds, 0.0]


## Off their feet at this speed, as far as sim/push.gd says somebody goes.
func throw(f: Fighter, way: Vector3, push: float, high := 0.5) -> void:
	var v := maxf(push - Push.BRACED, 0.0) / float(Push.KG.medium)
	var far: float = Push.metres_for(v)
	var seconds := clampf(far / 15.0, 0.5, 2.8)
	f.let_go(way * v * 0.4, Vector3.UP.cross(way) * -(2.0 + minf(v * 0.2, 6.0)))
	f.jolt(Fighter.CHEST, way * minf(6.0 + v * 0.4, 14.0) + Vector3.UP * 2.0)
	flights[f] = [f.middle(), f.root + way * far, minf(high + far * 0.03, 2.4), seconds, 0.0]
	_landing(f, seconds * 0.62, far)


func _landing(f: Fighter, after: float, far: float) -> void:
	await wait(after)
	while flights.has(f):
		show.play("step_dust", f.middle() * Vector3(1, 0, 1) + Vector3.UP * FLOOR, minf(20.0 + far, 80.0))
		await wait(0.12)


func hit_stop(seconds: float, how_hard: float) -> void:
	freeze = seconds
	shake = how_hard


func value(effect: String) -> float: return EffectWorld.value_at(effect, s)

func shove(effect := "throw") -> float: return KnownPowers.shot_push(effect, s)


# --- the acts ---

func force_blast() -> void:
	pair(5.2)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = SIDE
	tilt = 0.16
	reach = 6.6
	await wait(0.5)
	me.pose(PowerPoses.GATHER, 9.0)
	show.play("force_charge", hands(me), s, Vector3.ZERO, func(): return hands(me))
	foe.pose(PowerPoses.SCARED, 7.0)
	await wait(0.55)
	me.pose(PowerPoses.THRUST, 34.0)
	await wait(0.09)
	await _bolt(func(): return hands(me), foe)
	throw(foe, Vector3.RIGHT, shove())
	await wait(0.3)               # see it land before the camera goes after them
	focus = func(): return foe.middle() + Vector3.RIGHT * (1.5 if flights.has(foe) else 0.0)
	lens = 7.0
	reach = 6.0
	await wait(0.1)
	me.pose(PowerPoses.GUARD, 5.0)
	await wait(2.8)


## The bolt leaves the hands, crosses the gap and lands on somebody's chest.
func _bolt(from: Callable, on: Fighter) -> void:
	var a: Vector3 = from.call()
	var b := on.pts[Fighter.CHEST]
	var way := ((b - a) * Vector3(1, 0, 1)).normalized()
	show.between("force_bolt", a, b, s)
	show.play("step_dust", me.root - way * 0.4, s)
	shake = 0.05
	me.pose(PowerPoses.RECOIL, 16.0)
	walk(me, -way * (0.25 + s * 0.008), 0.35)
	await wait(0.09)
	show.play("force_hit", b - way * 0.15, s, way)
	hit_stop(0.05, 0.12)


func metal_skin() -> void:
	pair(1.55)
	var steel := show.skin(foe)
	focus = func(): return (me.middle() + foe.middle()) * 0.5 + Vector3.UP * 0.1
	turn = SIDE + 0.55
	tilt = 0.1
	reach = 4.6
	foe.pose(PowerPoses.CHEST_OUT, 6.0)
	each = func(_dt): steel.set_shader_parameter("origin", foe.pts[Fighter.CHEST])
	await wait(0.4)
	steel.set_shader_parameter("heat", 1.0)
	var spread := create_tween()
	spread.kill()
	for i in 24:
		steel.set_shader_parameter("metal", 1.9 * pow((i + 1) / 24.0, 1.5))
		await wait(1.0 / 30.0)
	steel.set_shader_parameter("metal", 9.0)
	await wait(0.25)
	for blow in 2:
		me.pose(PowerPoses.FIST_BACK, 13.0)
		await wait(0.42)
		foe.pose(PowerPoses.BRACE if blow == 1 else PowerPoses.CHEST_OUT, 12.0)
		me.pose(PowerPoses.FIST_OUT, 36.0)
		walk(me, Vector3.RIGHT * 0.3, 0.1)
		await wait(0.1)
		show.play("metal_hit", fist(me) + Vector3.RIGHT * 0.12, s, Vector3.LEFT)
		hit_stop(0.05, 0.05)
		walk(foe, Vector3.RIGHT * 0.05, 0.15)
		await wait(0.09)
		me.pose({"r": Vector3(-0.28, -0.1, 0.24), "l": Vector3(-0.16, -0.08, 0.26), "lean": 0.3, "drop": 0.2, "twist": 0.2, "nod": 0.35}, 14.0)      # that hurt the fist, not the chest
		walk(me, Vector3.LEFT * 0.45, 0.3)
		await wait(0.55)
	foe.pose(PowerPoses.FIST_BACK, 9.0)
	await wait(0.45)
	foe.pose(PowerPoses.FIST_OUT, 36.0)
	walk(foe, Vector3.LEFT * 0.55, 0.12)
	await wait(0.1)
	show.play("metal_hit", fist(foe), s * 0.6, Vector3.LEFT)
	hit_stop(0.06, 0.1)
	throw(me, Vector3.LEFT, 0.6 * Push.of_strength(0.0) + 60.0, 0.2)
	reach = 5.5
	await wait(0.5)
	foe.pose(PowerPoses.CHEST_OUT, 5.0)
	await wait(1.3)


## The run is as fast as the power says, over a stretch long enough to see it. First from beside the runner, who is gone
## in a blink, then from behind the one they are running at.
func speed() -> void:
	var v: float = KnownPowers.run_speed(s)
	var hit: float = 4.0 + 1.33 * pow(40.0, (s - 1.0) / 99.0)      # the same as FightPowers.hits_at()
	pair(80.0, Vector3(20, FLOOR, 51.2))
	focus = func(): return me.middle() + Vector3.RIGHT * 0.8
	turn = PI / 2 - 0.55
	tilt = 0.14
	reach = 6.0
	me.pose(PowerPoses.CROUCH, 7.0)
	await wait(0.9)
	var here := me.middle() + Vector3.RIGHT * 1.5
	focus = func(): return here
	show.play("takeoff", me.root, s * 0.8)
	shake = 0.12
	reach = 7.0
	turn = -PI / 2 + 0.5         # looks along the street after them
	cut()
	var trail := [0.0, 0.0]      # metres run, and where the last print was left
	each = func(dt):
		if walks.has(me): return
		var stop := foe.root.x - 1.4
		var now := minf(v, me.get_meta("v", 0.0) + v * 6.0 * dt)
		now = minf(now, lerpf(hit, v, clampf((stop - me.root.x) / 14.0, 0.0, 1.0)))       # brakes, for their own sake
		me.set_meta("v", now)
		if me.root.x >= stop: return
		var far := minf(now * dt, stop - me.root.x)
		me.root.x += far
		trail[0] += far
		me.pose(PowerPoses.run(trail[0], minf(now, 16.0)), 60.0)
		_running_feet(me, trail[0], minf(now, 16.0))
		while trail[1] < trail[0]:
			trail[1] += 1.3
			show.ghost(me, Color("#58c8ff"), 0.2 + s * 0.004, 0.6, Vector3.RIGHT * (trail[1] - trail[0]))
			show.play("step_dust", me.root + Vector3.RIGHT * (trail[1] - trail[0]), s * 0.8)
	while me.root.x < here.x + 22.0: await ticked
	focus = func(): return foe.middle() + Vector3.LEFT * 0.6
	turn = PI / 2 - 0.42
	reach = 5.2
	cut()
	while me.root.x < foe.root.x - 1.45: await ticked
	each = Callable()
	me.place_feet()
	me.pose(PowerPoses.FIST_OUT, 60.0)
	show.play("blow", foe.pts[Fighter.CHEST], s, Vector3.RIGHT)
	hit_stop(0.1, 0.2)
	await wait(0.03)
	throw(foe, Vector3.RIGHT, Push.work_out("strike", "medium", 0.0, hit, "medium", 0.0, 0.5).push)
	await wait(0.12)
	turn = -PI / 2 + 0.4
	focus = func(): return foe.middle() + Vector3.LEFT
	lens = 9.0
	reach = 7.0
	cut()
	await wait(2.6)


## Feet that belong to the run and not to the ground they left: both swing, one after the other.
func _running_feet(f: Fighter, gone: float, v: float) -> void:
	var hard := clampf(v / 14.0, 0.0, 1.0)
	var phase := gone * PI / lerpf(0.95, 2.6, hard)
	for i in 2:
		var u := phase + (0.0 if i == 0 else PI)
		f._step[i] = 1.0
		f._feet[i] = f.root + f.to_world(Vector3(0.12 if i == 0 else -0.12, maxf(cos(u), 0.0) * lerpf(0.2, 0.5, hard), -sin(u) * lerpf(0.3, 0.62, hard) - 0.12 * hard))


func fire() -> void:
	pair(4.6)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = SIDE
	tilt = 0.15
	reach = 6.2
	var soot := show.skin(foe)
	each = func(_dt): soot.set_shader_parameter("origin", foe.pts[Fighter.CHEST])
	await wait(0.4)
	me.pose(PowerPoses.ARM_BACK, 9.0)
	foe.pose(PowerPoses.SCARED, 6.0)
	await wait(0.4)
	me.pose(PowerPoses.ONE_HAND, 26.0)
	await wait(0.1)
	var jet := show.play("fire_jet", fist(me), s, Vector3.RIGHT, func(): return fist(me))
	await wait(0.35)
	var flame := show.play("burning", foe.middle(), s, Vector3.ZERO, func(): return foe.middle())
	show.play("scorch", foe.root * Vector3(1, 0, 1) + Vector3.UP * 0.03, s)
	for i in 10:
		soot.set_shader_parameter("soot", 0.12 * (i + 1) * PowerShow.size(s))
		foe.pose({"lean": -0.1 + 0.3 * sin(i * 2.1), "side": 0.25 * sin(i * 1.7), "drop": 0.12, "twist": sin(i * 2.4) * 0.8, "l": Vector3(0.4, 0.2 + 0.3 * sin(i * 2.0), 0.3), "r": Vector3(-0.4, 0.2 + 0.3 * cos(i * 2.3), 0.3)}, 16.0)
		walk(foe, Vector3(0.12, 0, 0.1 * sin(i)), 0.14)
		await wait(0.14)
	me.pose(PowerPoses.GUARD, 5.0)
	foe.pose({"lean": 0.5, "drop": 0.4, "nod": 0.3, "side": 0.0, "twist": 0.0, "l": Vector3(0.2, -0.3, 0.3), "r": Vector3(-0.2, -0.3, 0.3)}, 5.0)
	await wait(1.6)


func cold() -> void:
	pair(4.4)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = SIDE
	tilt = 0.17
	reach = 6.2
	var ice := show.skin(foe)
	var at := foe.pts[Fighter.CHEST]
	ice.set_shader_parameter("origin", at)
	await wait(0.4)
	me.pose(PowerPoses.GATHER, 9.0)
	foe.pose(PowerPoses.SCARED, 6.0)
	await wait(0.4)
	me.pose(PowerPoses.THRUST, 26.0)
	await wait(0.1)
	show.play("ice_jet", hands(me), s, Vector3.RIGHT, func(): return hands(me))
	await wait(0.32)
	foe.pose(PowerPoses.COLD, 5.0)
	var grown := false
	for i in 26:
		ice.set_shader_parameter("ice", 1.7 * pow((i + 1) / 26.0, 1.2))
		if i == 14: show.play("ice_rise", foe.root * Vector3(1, 0, 1) + Vector3.UP * 0.04, s)
		await wait(1.0 / 30.0)
	free_bodies[foe] = true       # frozen solid
	shake = 0.04
	me.pose(PowerPoses.GUARD, 5.0)
	reach = 5.0
	focus = func(): return foe.middle() + Vector3.LEFT * 0.8
	lens = 3.0
	await wait(2.4)


func lightning() -> void:
	pair(5.0)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = SIDE
	tilt = 0.14
	reach = 6.2
	var soot := show.skin(foe)
	await wait(0.4)
	me.pose(PowerPoses.ARM_BACK, 9.0)
	foe.pose(PowerPoses.SCARED, 6.0)
	show.play("crackle", fist(me), s * 0.6, Vector3.ZERO, func(): return fist(me))
	await wait(0.5)
	me.pose(PowerPoses.ONE_HAND, 34.0)
	await wait(0.09)
	for i in 3:
		show.between("arc", fist(me), foe.pts[Fighter.CHEST] + Vector3(0, 0.1 - 0.12 * i, 0), s)
		show.play("crackle", foe.middle(), s, Vector3.ZERO, func(): return foe.middle())
		shake = 0.05
		soot.set_shader_parameter("origin", foe.pts[Fighter.CHEST])
		soot.set_shader_parameter("soot", 0.1 + 0.06 * i)
		for k in 6:
			foe.pose(PowerPoses.JOLTED if k % 2 == 0 else PowerPoses.SCARED, 60.0)
			await wait(0.045)
	show.play("scorch", foe.root * Vector3(1, 0, 1) + Vector3.UP * 0.03, s * 0.4)
	foe.let_go(Vector3.RIGHT * 0.5, Vector3(0, 0, -1.0))
	flights[foe] = [foe.middle(), foe.root + Vector3.RIGHT * 0.9, 0.05, 0.6, 0.0]
	me.pose(PowerPoses.GUARD, 5.0)
	await wait(0.5)
	show.play("crackle", foe.middle(), s * 0.6, Vector3.ZERO, func(): return foe.middle())
	await wait(1.4)


func flight() -> void:
	var v: float = maxf(value("fly") * STREET / 60.0, 5.0)
	me = person(3, Vector3(28, FLOOR, 51.5), Vector3(60, FLOOR, 51.5))
	focus = func(): return me.middle()
	turn = -0.9
	tilt = 0.08
	reach = 6.0
	me.pose(PowerPoses.GUARD, 6.0)
	await wait(0.4)
	me.pose(PowerPoses.CROUCH, 8.0)
	await wait(0.55)
	show.play("takeoff", me.root, s)
	shake = 0.08
	free_bodies[me] = true
	lens = maxf(7.0, v * 0.5)      # fast ones would leave the picture
	reach = 5.6
	tilt = 0.05
	var at := me.middle()
	var way := Vector3(0.25, 1.0, 0.0).normalized()
	var now := v * 0.6
	var t := 0.0
	var bank := 0.0
	while t < 4.4:
		var dt: float = await ticked
		t += dt
		now = lerpf(now, v, 1.0 - exp(-2.0 * dt))
		var want := Vector3(0.35, 1.0, 0.0) if t < 1.0 else Vector3(1.0, 0.1, 0.0) if t < 1.7 else Vector3(1.0, -0.12, sin((t - 1.7) * 2.6) * 0.7)
		if t > 3.0: want = Vector3(1.0, -0.55 if at.y > 3.0 else 0.0, 0.0)
		var old := way
		way = way.slerp(want.normalized(), 1.0 - exp(-4.0 * dt)).normalized()
		bank = lerpf(bank, clampf((way - old).z / maxf(dt, 0.001) * -0.5, -1.0, 1.0), 1.0 - exp(-6.0 * dt))
		at += way * now * dt
		at.y = maxf(at.y, 1.6)
		PowerPoses.fly(me, at, way, bank, clock)
		tilt = 0.12 if t > 1.2 else 0.0
		turn = lerpf(-0.9, -PI / 2 + 0.5, smoothstep(0.3, 1.6, t))
	me.heading = atan2(way.x, way.z)
	me.root = Vector3(at.x, FLOOR, at.z)
	free_bodies.erase(me)
	me.place_feet()
	me.now.merge(PowerPoses.LANDED, true)
	me.pose(PowerPoses.LANDED, 20.0)
	show.play("thump", me.root * Vector3(1, 0, 1) + Vector3.UP * 0.04, s)
	walk(me, way * Vector3(1, 0, 1) * 1.6, 0.5)
	shake = 0.12
	await wait(0.7)
	me.pose(PowerPoses.CHEST_OUT, 5.0)
	await wait(0.9)


## A flat roof with room to stand, nearest to this spot in the street. Its y is the height of the roof.
func _roof_near(at: Vector3) -> Vector3:
	var map = main.live.w.map
	var m: float = main.live.w.TILE_METRES
	var best := Vector3.INF
	for x in range(int(at.x) - 24, int(at.x) + 24):
		for z in range(int(at.z) - 24, int(at.z) + 24):
			var tile := Vector2i(int(x / m), int(z / m))
			var place: int = map.place_of(tile) if map.inside(tile) else -1
			if place < 0 or not map.roof_free(place, x, z) or not map.roof_free(place, x + 1.5, z) or not map.roof_free(place, x - 1.5, z): continue
			var spot := Vector3(x, map.roof_height(place, x, z), z)
			if spot.y > 0.0 and spot.distance_to(at) < best.distance_to(at): best = spot
	return best


## Flies from where they are to `to`, speeding up to `top` and slowing down to `arrive` metres a second.
func _soar(air: PowerAir, how: String, to: Vector3, top: float, arrive: float, last := "", near := 0.0) -> void:
	var way := (to - air.who.middle()).normalized()
	var speed_now: float = maxf(air.who.get_meta("air_v", 0.0), 2.0)
	while true:
		var dt: float = await ticked
		if dt <= 0.0: continue
		var at := air.who.middle()
		var left := at.distance_to(to)
		speed_now = minf(minf(speed_now + top * 2.4 * dt, top), sqrt(arrive * arrive + 2.0 * maxf(top * 2.0, 14.0) * left))
		way = way.slerp((to - at).normalized(), 1.0 - exp(-14.0 * dt)).normalized() if left > 0.6 else way
		air.who.set_meta("air_v", speed_now)
		if left <= speed_now * dt + 0.05:
			air.tick(dt, last if last != "" else how, to, way)
			return
		air.tick(dt, last if last != "" and left < near else how, at + (to - at).normalized() * speed_now * dt, way, 0.0, 24.0 if last != "" and left < near else 9.0)


func _stay(air: PowerAir, how: String, seconds: float, face: Vector3) -> void:
	var at := air.who.middle()
	while seconds > 0.0:
		var dt: float = await ticked
		seconds -= dt
		air.tick(dt, how, at, face, 0.0, 7.0)


func _take_off() -> PowerAir:
	me.pose(PowerPoses.CROUCH, 9.0)
	await wait(0.42)
	show.play("takeoff", me.root, s)
	shake = 0.06
	free_bodies[me] = true
	return PowerAir.new(me)


func _touch_down(air: PowerAir, ground: float) -> void:
	free_bodies.erase(air.who)
	air.who.root = Vector3(air.who.middle().x, ground, air.who.middle().z)
	air.who.place_feet()
	air.who.now.merge(PowerPoses.LANDED, true)
	air.who.pose(PowerPoses.LANDED, 20.0)
	show.play("thump", air.who.root + Vector3.UP * 0.04, s)
	shake = 0.1


## Up into the air, a dive with a fist ahead, and then a landing on a roof. They brake before they hit, as the city's rule says.
func flying_punch() -> void:
	text.text = "Flight  %d\nFlying punch" % s
	pair(9.0)
	var v: float = Flying.speed(s)
	focus = func(): return me.middle().lerp(foe.middle(), 0.2)
	turn = SIDE + 0.05
	tilt = 0.06
	reach = 7.5
	foe.pose(PowerPoses.GUARD, 6.0)
	await wait(0.4)
	var air: PowerAir = await _take_off()
	reach = 9.0
	foe.pose(PowerPoses.SCARED, 6.0)
	await _soar(air, "fly", me.middle() + Vector3(0.6, minf(Flying.ceiling(s) - 1.0, 5.5), 0), minf(v, 14.0), 2.0)
	await _stay(air, "hover", 0.7, Vector3(1, -0.1, 0))
	var hit: float = FightPowers.braked(s)
	reach = 6.5
	focus = func(): return me.middle().lerp(foe.middle(), 0.6)
	await _soar(air, "dive", foe.pts[Fighter.CHEST] + Vector3(-0.95, 0.5, 0), v, hit, "strike", 2.2)
	show.play("blow", foe.pts[Fighter.CHEST] + Vector3.LEFT * 0.15, s, Vector3.RIGHT)
	hit_stop(0.08, 0.14)
	throw(foe, Vector3.RIGHT, Push.work_out("strike", "medium", 0.0, hit, "medium", 0.0, 0.5).push)
	slow = 0.5
	focus = func(): return me.middle() + Vector3.RIGHT * 2.0
	reach = 7.0
	await _stay(air, "strike", 0.2, Vector3(1, -0.2, 0))
	slow = 1.0
	await _stay(air, "hover", 0.75, Vector3(1, 0, 0))
	var roof := _roof_near(me.middle())
	focus = func(): return me.middle()
	reach = 7.5
	tilt = 0.3
	await _soar(air, "fly", roof + Vector3(0, 3.4, 0), minf(v, 16.0), 3.0)
	await _soar(air, "hover", roof + Vector3(0, 1.0, 0), 11.0, 9.0)
	_touch_down(air, roof.y)
	await wait(0.9)
	me.pose(PowerPoses.CHEST_OUT, 5.0)
	await wait(1.0)


## Swoops down, takes somebody by the arms, carries them up and lets go. The fall is a real one.
func carry_off() -> void:
	pair(7.0)
	var v: float = Flying.speed(s)
	text.text = "Flight  %d\nPick up and drop" % s
	focus = func(): return me.middle().lerp(foe.middle(), 0.3)
	turn = SIDE + 0.3
	tilt = 0.04
	reach = 8.0
	await wait(0.4)
	var air: PowerAir = await _take_off()
	foe.pose(PowerPoses.SCARED, 6.0)
	await _soar(air, "fly", me.middle() + Vector3(2.0, 3.0, 0), minf(v, 12.0), 3.0)
	await _soar(air, "dive", foe.middle() + Vector3(-0.1, 1.45, 0), v, 4.0, "carry", 1.8)
	free_bodies[foe] = true
	var held := PowerAir.new(foe)
	reach = 7.0
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	var top := FLOOR + 4.5 + 0.75        # as high as most people dare to drop somebody from
	var up := 2.0
	while foe.middle().y < top:
		var dt: float = await ticked
		up = minf(up + 6.0 * dt, minf(v, 4.0))
		air.tick(dt, "carry", me.middle() + Vector3(0.7, up, 0) * dt, Vector3.RIGHT)
		held.tick(dt, "hang", air.hands() - Vector3.UP * 0.94 * foe.tall, Vector3.RIGHT, 0.0, 14.0)
	for i in 14:
		var dt: float = await ticked
		air.tick(dt, "carry", me.middle(), Vector3.RIGHT)
		held.tick(dt, "hang", air.hands() - Vector3.UP * 0.94 * foe.tall, Vector3.RIGHT)
	free_bodies.erase(foe)
	foe.let_go(Vector3.ZERO, Vector3(0.6, 0, 1.4))
	free_bodies[foe] = true
	var fall := 0.0
	var at := foe.middle()
	focus = func(): return foe.middle() + Vector3.UP * 1.2
	while at.y > FLOOR + 0.27:
		var dt: float = await ticked
		fall += Flying.GRAVITY * dt
		at.y = maxf(at.y - fall * dt, FLOOR + 0.27)
		foe.follow(at, dt)
		foe.draw(dt)
		air.tick(dt, "hover", me.middle(), Vector3.RIGHT, 0.0, 6.0)
	free_bodies.erase(foe)
	show.play("step_dust", at * Vector3(1, 0, 1) + Vector3.UP * FLOOR, 60.0)
	shake = 0.08
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	reach = 8.0
	await _stay(air, "hover", 1.6, Vector3(1, -0.2, 0))


func _car(at: Vector3, facing: float) -> Node3D:
	var g := Mesher.new()
	Car.shape(g, 2)
	var c := Node3D.new()
	var mi := g.instance(c, "Shape")
	mi.position.y = 0.0
	main.add_child(c)
	c.position = at
	c.rotation.y = facing
	return c


func strength() -> void:
	me = person(3, Vector3(50, FLOOR, 50), Vector3(60, FLOOR, 50))
	var car := _car(Vector3(51.95, 0.12, 50), PI / 2)
	focus = func(): return me.middle() + Vector3(0.7, 0.5, 0)
	turn = -0.95
	tilt = 0.1
	reach = 8.5
	await wait(0.5)
	me.pose(PowerPoses.SQUAT, 7.0)
	await wait(0.7)
	shake = 0.03
	show.play("step_dust", me.root, s)
	me.pose(PowerPoses.OVERHEAD, 4.5)
	var t := 0.0
	var from := car.position
	while t < 0.95:
		t += await ticked
		var u := smoothstep(0.0, 1.0, t / 0.95)
		var h := hands(me)
		car.position = Vector3(lerpf(from.x, me.root.x, smoothstep(0.45, 1.0, u)), lerpf(from.y, h.y + 0.12, smoothstep(0.0, 0.8, u)), me.root.z)
		car.rotation = Vector3(0, PI / 2, -0.35 * sin(u * PI))
	var hold := func(): car.position = Vector3(me.root.x, hands(me).y + 0.12 + 0.02 * sin(clock * 9.0), me.root.z)
	each = func(_dt): hold.call()
	await wait(0.5)
	for i in 3:
		walk(me, Vector3.RIGHT * 0.8, 0.45)
		await wait(0.42)
		show.play("step_dust", me.root, s * 0.8)
		shake = 0.02
	await wait(0.2)
	each = Callable()
	me.pose(PowerPoses.HEAVE_BACK, 9.0)
	await wait(0.35)
	me.pose(PowerPoses.HEAVE, 22.0)
	await wait(0.06)
	await _car_flies(car, Vector3.RIGHT, ThrownCars.speed_of(value("strength")))
	me.pose(PowerPoses.CHEST_OUT, 6.0)
	await wait(1.2)


## The car leaves at this speed. sim/car_body.gd says how it flies, tumbles and bends, the same as in a fight.
func _car_flies(car: Node3D, way: Vector3, v: float) -> void:
	var b := CarBody.new()
	b.at = car.position + car.basis * BentCar.BODY - Vector3.UP * 0.12
	b.turn = car.basis.get_rotation_quaternion()
	b.speed = way * v * cos(0.32) + Vector3.UP * v * sin(0.32)
	b.spin = Vector3.UP.cross(way) * v * 0.2 + Vector3(0.05, 0.05, -0.04) * v
	var seconds := b.fly()
	var step := CarBody.LOG * CarBody.STEP
	var shape: MeshInstance3D = car.get_child(0)
	var bent := 0
	var t := 0.0
	focus = func(): return car.position + Vector3.UP * 0.5
	turn = -0.75
	reach = 9.5
	lens = 9.0
	while t < seconds:
		t += await ticked
		var i := mini(int(t / step), b.path.size() - 2)
		var u := clampf(t / step - i, 0.0, 1.0)
		var p: Array = b.path[i]
		var q: Array = b.path[i + 1]
		var turned := Quaternion(p[3], p[4], p[5], p[6]).normalized().slerp(Quaternion(q[3], q[4], q[5], q[6]).normalized(), u)
		car.transform = Transform3D(Basis(turned), Vector3(p[0], p[1], p[2]).lerp(Vector3(q[0], q[1], q[2]), u) + Vector3.UP * 0.12 - Basis(turned) * BentCar.BODY)
		var now: Array = b.bends.filter(func(d): return d[7] * CarBody.STEP <= t)
		if now.size() == bent: continue
		var knock: Array = now[-1]
		bent = now.size()
		var g := Mesher.new()
		Car.shape(g, 2)
		BentCar.bend(g, now)
		shape.queue_free()
		shape = g.instance(car, "Shape")
		show.play("thump" if knock[6] > 0.15 else "step_dust", car.transform * (Vector3(knock[0], knock[1], knock[2]) + BentCar.BODY), clampf(knock[6] * 180.0, 15.0, 80.0))
		shake = minf(knock[6] * 0.5, 0.2)


## The mind lifts a parked car over somebody's head and lets it go down the street.
func mind_car() -> void:
	text.text = "Telekinesis  %d" % s
	me = person(3, Vector3(50, FLOOR, 53.6), Vector3(60, FLOOR, 52))
	var car := _car(Vector3(53.2, 0.12, 50.2), PI / 2)
	focus = func(): return me.middle().lerp(car.position, 0.55) + Vector3.UP * 0.4
	turn = SIDE - 0.25
	tilt = 0.1
	reach = 9.0
	await wait(0.5)
	me.pose(PowerPoses.REACH_OUT, 8.0)
	await wait(0.4)
	var skin := show.skin(car)
	show.play("lift_motes", car.position, s)
	me.pose(PowerPoses.RAISE, 3.0)
	var from := car.position
	var t := 0.0
	while t < 1.8:
		t += await ticked
		skin.set_shader_parameter("held", minf(t * 3.0, 1.0) * (0.55 + 0.1 * sin(t * 14.0)))
		var u := smoothstep(0.0, 1.0, t / 1.4)
		car.position = from + Vector3(0, 2.1 * u + 0.06 * sin(t * 5.0) * u, 0)
		car.rotation = Vector3(0.1 * sin(t * 2.3) * u, PI / 2 + 0.25 * u, 0.12 * sin(t * 3.1) * u)
	me.pose(PowerPoses.FLING, 24.0)
	await wait(0.08)
	show.plain(car)
	await _car_flies(car, Vector3.RIGHT, ThrownCars.speed_of(value("throw")))
	me.pose(PowerPoses.CHEST_OUT, 6.0)
	await wait(1.2)


func telekinesis() -> void:
	pair(4.6)
	focus = func(): return (me.middle() + foe.middle()) * 0.5 + Vector3.UP * 0.2
	turn = SIDE
	tilt = 0.1
	reach = 6.8
	var hold := show.skin(foe)
	await wait(0.45)
	me.pose(PowerPoses.REACH_OUT, 8.0)
	foe.pose(PowerPoses.SCARED, 6.0)
	await wait(0.4)
	show.play("lift_motes", foe.root * Vector3(1, 0, 1) + Vector3.UP * 0.05, s)
	me.pose(PowerPoses.RAISE, 3.0)
	foe.let_go(Vector3.ZERO, Vector3(0, 0, 0.6))
	free_bodies[foe] = true
	var from := foe.middle()
	var t := 0.0
	while t < 1.7:
		var dt: float = await ticked
		t += dt
		hold.set_shader_parameter("held", minf(t * 4.0, 1.0) * (0.85 + 0.15 * sin(t * 14.0)))
		foe.follow(from + Vector3(0.1 * sin(t * 3.0), 1.35 * PowerShow.size(s) * smoothstep(0.0, 1.0, t / 1.1) + 0.05 * sin(t * 6.0), 0.08 * cos(t * 2.3)), dt)
		for i in [Fighter.HA_L, Fighter.HA_R, Fighter.FT_L, Fighter.FT_R]: foe.jolt(i, Vector3(sin(t * 11.0 + i), 2.0 + cos(t * 9.0 + i * 2.0), sin(t * 7.0 + i)) * 0.35)
		foe.draw(dt)
	me.pose(PowerPoses.FLING, 24.0)
	free_bodies.erase(foe)
	await wait(0.06)
	throw(foe, Vector3(0.8, 0, -0.1).normalized(), shove() * 0.35)
	shake = 0.06
	focus = func(): return foe.middle()
	reach = 7.0
	t = 0.0
	while t < 0.4:
		t += await ticked
		hold.set_shader_parameter("held", 1.0 - t / 0.4)
	await wait(2.2)


func teleport() -> void:
	pair(6.0)
	focus = func(): return (me.root + foe.root) * 0.5 + Vector3.UP
	turn = SIDE
	tilt = 0.13
	reach = 7.0
	var skin := show.skin(me)
	me.pose(PowerPoses.GUARD, 6.0)
	await wait(0.6)
	for jump in 2:
		me.pose({"lean": 0.25, "drop": 0.22, "l": Vector3(-0.05, 0.0, 0.3), "r": Vector3(0.05, -0.06, 0.3)}, 14.0)
		await wait(0.16)
		show.play("vanish", me.middle(), 50)
		show.play("step_dust", me.root, s * 0.5)
		for i in 6:
			skin.set_shader_parameter("gone", (i + 1) / 6.0)
			await wait(1.0 / 30.0)
		me.visible = false
		await wait(0.16)
		var side := foe.root + (Vector3(1.35, 0, 0) if jump == 0 else Vector3(-1.3, 0, 0.1))
		me.root = side
		me.heading = atan2(foe.root.x - side.x, foe.root.z - side.z)
		me.now.merge(PowerPoses.FIST_BACK, true)
		me.pose(PowerPoses.FIST_BACK, 30.0)
		me.place_feet()
		me.advance(0.001)
		me.visible = true
		show.play("appear", me.middle(), 50)
		for i in 6:
			skin.set_shader_parameter("gone", 1.0 - (i + 1) / 6.0)
			await wait(1.0 / 30.0)
		reach = 6.0
		focus = func(): return foe.middle()
		foe.pose({"twist": 0.9 if jump == 0 else -0.5, "lean": -0.1, "nod": 0.0}, 10.0)
		await wait(0.12)
		me.pose(PowerPoses.FIST_OUT, 40.0)
		await wait(0.09)
		show.play("blow", fist(me), s, me.ahead())
		hit_stop(0.05, 0.06)
		if jump == 0:
			foe.pose(PowerPoses.JOLTED, 30.0)
			walk(foe, me.ahead() * 0.5, 0.3)
			await wait(0.35)
			foe.pose(PowerPoses.GUARD, 7.0)
			foe.heading = PI / 2
			await wait(0.35)
		else:
			throw(foe, me.ahead(), 260.0, 0.2)
	await wait(1.6)


## The same flame at every strength from 1 to 100.
func rise() -> void:
	me = person(3, Vector3(52, FLOOR, 51.2), Vector3(60, FLOOR, 51.2))
	focus = func(): return me.middle() + Vector3.RIGHT * 2.6
	turn = -PI / 2 + 0.55
	tilt = 0.12
	reach = 8.0
	me.pose(PowerPoses.ONE_HAND, 9.0)
	await wait(0.5)
	var flame := show.play("fire_stream", fist(me), s, Vector3.RIGHT, func(): return fist(me))
	var t := 0.0
	while t < 8.6:
		t += await ticked
		s = clampf(floorf(1.0 + 99.0 * t / 7.2), 1.0, 100.0)
		show.resize(flame, s)
		text.text = "Fire  %d" % s


# --- shots: the same PowerShot a fight uses ---

## What they can do with it at this strength.
func _use(power: String) -> Dictionary:
	return EffectWorld.catalog()[power].uses.filter(func(u): return u.at <= s)[-1]


## Winds up, shoots, and the other one takes it. `gap` is how far apart they stand.
func _shot(power: String, wind_up: Dictionary, out: Dictionary, gap := 4.8, near := 6.2) -> PowerShot:
	pair(gap)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = SIDE
	tilt = 0.14
	reach = near
	var right := func() -> Vector3: return fist(me)
	var shot := PowerShot.of(power, s, show, me, (func() -> Vector3: return hands(me)) if out == PowerPoses.THRUST else right, _use(power).calls)
	if PowerBody.has_look(power): worn = PowerBody.on(power, s, show, me)
	await wait(0.4)
	me.pose(wind_up, 9.0)
	foe.pose(PowerPoses.SCARED, 6.0)
	shot.charge()
	await wait(0.55)
	me.pose(out, 32.0)
	await wait(0.09)
	var at := foe.pts[Fighter.CHEST]
	shot.fire(at)
	if PowerShot.LOOKS[shot.kind].has("flies") or shot.kind in ["glass", "cut", "card"]: slow = 0.35      # so the eye can follow a small thing
	await wait(shot.seconds())
	slow = 1.0
	shot.land(at, Vector3.RIGHT, foe)
	return shot


## Knocked back as far as the push goes, with the camera after them once the hit has been seen.
func _sent(effect := "throw") -> void:
	hit_stop(0.05, 0.12)
	throw(foe, Vector3.RIGHT, shove(effect))
	if flights[foe][0].distance_to(flights[foe][1]) > 200.0:      # out of sight: stay, and watch them go down the street
		var here := me.middle() + Vector3.RIGHT * 6.0 + Vector3.UP * 1.2
		focus = func(): return here
		turn = -PI / 2 + 0.3
		reach = 10.0
		lens = 5.0
		await wait(0.35)
	else:
		await wait(0.35)
		focus = func(): return foe.middle() + Vector3.RIGHT * (1.0 if flights.has(foe) else 0.0)
		lens = 14.0
	me.pose(PowerPoses.GUARD, 5.0)
	await wait(2.4)


func _hurt(seconds := 1.6) -> void:
	hit_stop(0.04, 0.08)
	foe.pose({"lean": 0.5, "drop": 0.3, "nod": 0.35, "twist": -0.3, "l": Vector3(-0.04, -0.1, 0.24), "r": Vector3(0.04, -0.16, 0.24)}, 18.0)
	walk(foe, Vector3.RIGHT * 0.5, 0.3)
	await wait(0.5)
	me.pose(PowerPoses.GUARD, 5.0)
	await wait(seconds)


func water() -> void:
	await _shot("water", PowerPoses.GATHER, PowerPoses.THRUST)
	await _sent()

func heat_eyes() -> void:
	await _shot("heat_eyes", {"lean": 0.08, "drop": 0.08, "nod": 0.25, "l": Vector3(0.3, -0.4, 0.06), "r": Vector3(-0.3, -0.4, 0.06)}, {"lean": 0.2, "drop": 0.12, "nod": -0.05, "stance": 0.36, "l": Vector3(0.4, -0.36, -0.12), "r": Vector3(-0.4, -0.36, -0.12)}, 4.6, 5.4)
	await _hurt()

func light() -> void:
	await _shot("light", PowerPoses.ARM_BACK, PowerPoses.ONE_HAND)
	await _hurt()

func life_energy() -> void:
	await _shot("life_energy", PowerPoses.GATHER, PowerPoses.THRUST)
	await _sent()

func explosions() -> void:
	await _shot("explosions", PowerPoses.ARM_BACK, PowerPoses.ONE_HAND, 6.5, 7.6)
	await _sent("blast")

func glass() -> void:
	await _shot("glass", PowerPoses.ARM_BACK, PowerPoses.ONE_HAND)
	await _hurt()

func cutting() -> void:
	await _shot("cutting", PowerPoses.FIST_BACK, PowerPoses.FLING)
	await _hurt()

func charge_things() -> void:
	await _shot("charge_things", PowerPoses.ARM_BACK, PowerPoses.ONE_HAND)
	await _sent()

func scream() -> void:
	await _shot("scream", {"lean": -0.25, "drop": 0.1, "nod": -0.3, "stance": 0.3, "l": Vector3(0.4, -0.2, -0.1), "r": Vector3(-0.4, -0.2, -0.1)}, {"lean": 0.4, "drop": 0.2, "nod": -0.1, "stance": 0.5, "l": Vector3(0.44, -0.3, -0.3), "r": Vector3(-0.44, -0.3, -0.3)})
	await _sent()

func constructs() -> void:
	await _shot("constructs", PowerPoses.HEAVE_BACK, PowerPoses.HEAVE, 2.0 + 0.5 * PowerShow.size(s), 5.6)
	await _sent()

## Nothing crosses the street. One points at their own temple, and the other feels it.
func mind_blast() -> void:
	await _shot("mind_blast", {"lean": 0.0, "nod": 0.2, "drop": 0.04, "l": Vector3(0.3, -0.42, 0.04), "r": Vector3(-0.12, 0.36, 0.12)}, {"lean": 0.14, "nod": 0.0, "drop": 0.08, "l": Vector3(0.3, -0.42, 0.04), "r": Vector3(-0.12, 0.36, 0.12)}, 4.2, 5.4)
	shake = 0.03
	for i in 12:
		foe.pose({"lean": 0.5 + 0.1 * sin(i * 2.0), "side": 0.16 * sin(i * 1.3), "drop": 0.1 + 0.03 * i, "nod": 0.5, "twist": 0.2 * sin(i * 2.6), "l": Vector3(0.12, 0.3, 0.16), "r": Vector3(-0.12, 0.3, 0.16)}, 14.0)
		walk(foe, Vector3(0.08 * sin(i * 1.7), 0, 0.05 * cos(i * 2.2)), 0.12)
		await wait(0.13)
	await wait(1.2)


## Every other power with a shot: a throw for solid things, both hands for a stream, a pointed finger for the mind.
func _any_shot(act: String) -> void:
	var kind: String = PowerShot.KINDS.get(act, PowerShot.ONLY_WITH.get(act, [""])[0])
	if kind in ["breath", "gust"]:
		await _shot(act, {"lean": -0.24, "drop": 0.12, "nod": -0.35, "stance": 0.34, "l": Vector3(0.4, -0.1, -0.12), "r": Vector3(-0.4, -0.1, -0.12)}, {"lean": 0.42, "drop": 0.18, "nod": -0.1, "stance": 0.48, "l": Vector3(0.42, -0.24, -0.26), "r": Vector3(-0.42, -0.24, -0.26)})
	else:
		await _thrown(act, kind)
	var use := _use(act)
	if "throw" in use.calls: await _sent()
	elif "blast" in use.calls: await _sent("blast")
	else: await _hurt()


func _thrown(act: String, kind: String) -> void:
	var both := kind in ["acid", "quills", "steam", "mud", "lava", "wind", "odd_fire", "life", "force"]
	await _shot(act, PowerPoses.GATHER if both else PowerPoses.ARM_BACK, PowerPoses.THRUST if both else PowerPoses.ONE_HAND)


# --- bodies that change: what grows out, then what it is for ---

func _any_body(act: String) -> void:
	pair(1.75)
	focus = func(): return me.middle() + Vector3(0.25, 0.1, 0)
	turn = 0.6
	tilt = 0.1
	reach = 4.0
	me.pose(PowerPoses.SHOW_HANDS, 7.0)
	foe.pose(PowerPoses.SCARED, 6.0)
	await wait(0.35)
	worn = PowerBody.on(act, s, show, me)
	if worn.kind in ["stone", "crystal", "ice", "wood", "junk", "suit", "muscle", "rage"]: show.play("step_dust", me.root, s)
	if worn.kind in ["rage", "form"]: show.play("life_charge" if worn.kind == "form" else "step_dust", me.middle(), s)
	await wait(1.15)
	var calls: Array = _use(act).calls
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = 0.3
	reach = 4.8
	if PowerHold.KINDS.has(act) and _holds(calls): await _held_fast(act)
	elif _guards(act): await _shielded(act)
	elif "phase" in calls or worn._made and "dodge" in calls: await _goes_through()
	elif "drain_life" in calls: await _drained()
	elif "wound" in calls: await _slash()
	elif "throw" in calls and act in ["like_horse", "like_kangaroo"]: await _punched(shove(), PowerPoses.KICK_BACK, PowerPoses.KICK)
	elif act in ["horns", "like_elephant", "unstoppable", "like_beetle"] and ("throw" in calls or "strength" in calls):
		await _punched(shove() if "throw" in calls else Push.work_out("strike", "medium", value("strength"), 0.0, "medium", 0.0, 0.5).push, PowerPoses.CROUCH, PowerPoses.HEAD_DOWN)
	elif "strength" in calls: await _punched(Push.work_out("strike", "medium", value("strength"), 0.0, "medium", 0.0, 0.5).push)
	elif "throw" in calls: await _punched(shove())
	elif ["tough", "shield_self", "spikes", "reflect"].any(func(c): return c in calls): await _withstood()
	elif "dodge" in calls: await _dodged()
	else:                   # what it is for is not shown here, so the film does not name it either
		text.text = text.text.get_slice("\n", 0)
		turn = 0.75
		reach = 4.4
		focus = func(): return me.middle() + Vector3(0.2, 0.1, 0)
		me.pose(PowerPoses.CHEST_OUT, 5.0)
		await wait(1.0)
		turn = -0.9
		await wait(1.6)


## Leans out of the way of two punches, one to each side.
func _dodged() -> void:
	for side in [1.0, -1.0]:
		foe.pose(PowerPoses.FIST_BACK, 13.0)
		await wait(0.4)
		foe.pose(PowerPoses.FIST_OUT, 34.0)
		walk(foe, Vector3.LEFT * 0.3, 0.12)
		me.pose({"lean": -0.35, "side": 0.55 * side, "drop": 0.3, "twist": 0.5 * side, "stance": 0.4, "wide": 0.3, "l": Vector3(0.4, 0.05, 0.2), "r": Vector3(-0.4, 0.05, 0.2)}, 26.0)
		await wait(0.35)
	me.pose(PowerPoses.GUARD, 8.0)
	await wait(1.0)


# --- powers that show in what the body does ---

const HOLDS := ["bind", "petrify", "paralyze", "heavy_other"]
const SHOWN := ["phase", "invisible", "slow_time", "stop_time", "drain_life", "take_power", "block_power", "dodge", "heal", "regenerate", "grow_self", "shrink_self", "shrink_other"]

func _holds(calls: Array) -> bool: return calls.any(func(c): return c in HOLDS)


func _guards(act: String) -> bool: return PowerGuard.KINDS.has(act) and _use(act).calls.any(func(c): return c in ["shield_self", "shield_others", "reflect"])


func _acts(act: String) -> bool:
	if PowerBody.has_look(act) and not (_guards(act) and PowerGuard.only(act)): return false
	var calls: Array = _use(act).calls
	return PowerHold.KINDS.has(act) and _holds(calls) or _guards(act) or not PowerShot.KINDS.has(act) and calls.any(func(c): return c in SHOWN)


func _any_act(act: String) -> void:
	var calls: Array = _use(act).calls
	pair(1.75 if _guards(act) or calls.any(func(c): return c in ["phase", "dodge", "invisible", "slow_time", "stop_time", "drain_life", "take_power", "block_power"]) else 3.4)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = 0.35
	tilt = 0.1
	reach = 5.4
	if PowerHold.KINDS.has(act) and _holds(calls): await _held_fast(act)
	elif _guards(act): await _shielded(act)
	elif "slow_time" in calls or "stop_time" in calls: await _slowed(calls)
	elif "take_power" in calls or "block_power" in calls: await _loses_it("take_power" in calls)
	elif "drain_life" in calls: await _drained()
	elif "invisible" in calls: await _vanishes()
	elif "grow_self" in calls: await _grows()
	elif "shrink_self" in calls: await _shrinks(me)
	elif "shrink_other" in calls: await _shrinks(foe)
	elif "heal" in calls: await _heals()
	elif "regenerate" in calls: await _closes()
	else:
		await wait(0.3)
		await _dodged()


## A shield takes two punches, and the light runs over it from where they landed.
func _shielded(act: String) -> void:
	turn = 0.35
	reach = 4.6 + 0.9 * PowerShow.size(s)
	me.pose(PowerPoses.SHOW_HANDS, 8.0)
	await wait(0.3)
	guard = PowerGuard.on(act, s, show, me)
	walk(foe, Vector3.RIGHT * maxf(guard.size() + 0.75 - 1.75, 0.0), 0.3)
	foe.pose(PowerPoses.SCARED, 6.0)
	await wait(0.9)
	me.pose(PowerPoses.CHEST_OUT, 5.0)
	for i in 2:
		foe.pose(PowerPoses.FIST_BACK, 13.0)
		await wait(0.4)
		foe.pose(PowerPoses.FIST_OUT, 36.0)
		walk(foe, Vector3.LEFT * 0.25, 0.1)
		await wait(0.1)
		guard.hit(fist(foe), 1.0 + 0.3 * i)
		show.play("steel_hit" if guard._look.has("wall") or guard._look.has("round") else "force_hit", fist(foe), s * 0.25, Vector3.RIGHT)
		hit_stop(0.05, 0.05)
		if "reflect" in _use(act).calls and i == 1:
			throw(foe, Vector3.RIGHT, Push.work_out("strike", "medium", 0.0, 0.0, "medium", 0.0, 0.5).push * (1.0 + value("reflect")) + Push.BRACED)
			break
		foe.pose(PowerPoses.RECOIL, 16.0)
		walk(foe, Vector3.RIGHT * 0.3, 0.3)
		await wait(0.5)
	await wait(1.1)


## The fist goes in one side and out of the other.
func _goes_through() -> void:
	# These uses are also a blow that goes through them, but their names promise something else.
	if text.text.get_slice("\n", 1) in ["Keyhole", "Puddle", "On the wall", "Drift", "Step through"]: text.text = text.text.get_slice("\n", 0)
	turn = 0.45
	reach = 4.4
	me.pose(PowerPoses.CHEST_OUT, 6.0)
	for i in 2:
		foe.pose(PowerPoses.FIST_BACK, 13.0)
		await wait(0.42)
		foe.pose(PowerPoses.FIST_OUT, 32.0)
		walk(foe, Vector3.LEFT * (0.75 if i else 0.55), 0.14)
		await wait(0.09)
		worn.through(me.middle() + Vector3(0.05, 0.15 if i else 0.0, 0.0), Vector3.LEFT)
		slow = 0.45
		await wait(0.2)
		slow = 1.0
		await wait(0.3)
		foe.pose({"lean": 0.5, "drop": 0.2, "nod": 0.3, "twist": 0.4}, 10.0)
		await wait(0.25)
		walk(foe, Vector3.RIGHT * 0.5, 0.35)
		foe.pose(PowerPoses.SCARED, 8.0)
		await wait(0.45)
	await wait(0.6)


## Time crawls or stops for the one who swings. Whoever has the power walks around the fist and hits first.
func _slowed(calls: Array) -> void:
	var rate := 0.0 if "stop_time" in calls else clampf(1.0 / (1.5 + value("slow_time") * 1.2), 0.03, 0.5)
	foe.pose(PowerPoses.FIST_BACK, 12.0)
	await wait(0.4)
	foe.pose(PowerPoses.FIST_OUT, 16.0)
	walk(foe, Vector3.LEFT * 0.15, 0.1)
	await wait(0.07)
	rates[foe] = rate
	me.pose(PowerPoses.CHEST_OUT, 8.0)
	await wait(0.45)
	walk(me, Vector3(1.0, 0, 0.95), 0.75)
	turn = 0.0
	for i in 15:
		await wait(0.05)
		me.heading = atan2(foe.root.x - me.root.x, foe.root.z - me.root.z)
	walk(me, Vector3(0.95, 0, -0.35), 0.45)
	for i in 9:
		await wait(0.05)
		me.heading = atan2(foe.root.x - me.root.x, foe.root.z - me.root.z)
	me.pose(PowerPoses.FIST_BACK, 11.0)
	await wait(0.35)
	me.pose(PowerPoses.FIST_OUT, 34.0)
	await wait(0.1)
	show.play("blow", foe.middle(), 40.0, foe.root - me.root)
	hit_stop(0.08, 0.1)
	await wait(0.3)
	rates.erase(foe)
	foe.pose({"lean": 0.7, "drop": 0.4, "nod": 0.4, "twist": -0.5, "l": Vector3(0.4, -0.3, 0.3), "r": Vector3(-0.4, -0.3, 0.3)}, 14.0)
	walk(foe, (foe.root - me.root).normalized() * 0.8, 0.4)
	await wait(1.4)


## Fades until only a shimmer is left. The other one looks around and swings at nothing.
func _vanishes() -> void:
	var skin := show.skin(me)
	skin.set_shader_parameter("gone_colour", Color("#9fd8ff"))
	await wait(0.4)
	var t := 0.0
	while t < 0.8:
		t += await ticked
		skin.set_shader_parameter("gone", lerpf(0.8, 0.97, s / 100.0) * smoothstep(0.0, 0.8, t))
	walk(me, Vector3(0.4, 0, 1.3), 0.8)
	foe.pose(PowerPoses.FIST_BACK, 10.0)
	await wait(0.4)
	foe.pose(PowerPoses.FIST_OUT, 30.0)
	await wait(0.4)
	for side in [1.0, -1.0]:
		foe.pose(PowerPoses.SCARED.merged({"twist": 0.9 * side}, true), 9.0)
		await wait(0.45)
	walk(me, Vector3(1.1, 0, -0.5), 0.5)
	await wait(0.4)
	me.heading = atan2(foe.root.x - me.root.x, foe.root.z - me.root.z)
	me.pose(PowerPoses.FIST_BACK, 14.0)
	await wait(0.25)
	me.pose(PowerPoses.FIST_OUT, 34.0)
	await wait(0.1)
	show.play("blow", foe.middle(), 35.0, foe.root - me.root)
	await _hurt(0.8)


## A hand on them, and their life runs across into whoever takes it.
func _drained() -> void:
	reach = 4.4
	hurt = PowerWounds.on(me, show)
	hurt.left = 0.8
	await wait(0.3)
	me.pose(PowerPoses.REACH_OUT, 16.0)
	walk(me, Vector3.RIGHT * 0.6, 0.25)
	foe.pose(PowerPoses.JOLTED, 16.0)
	await wait(0.3)
	show.pass_over(foe.pts[Fighter.CHEST], me.pts[Fighter.CHEST], s, ["#ff4a5a", "#c81e3a", "#ff8a7a"], me.middle)
	var share := clampf(value("drain_life") * 1.6, 0.15, 1.0)
	var t := 0.0
	while t < 1.9:
		var dt: float = await ticked
		t += dt
		hurt.left = 0.8 * (1.0 - share * t / 1.9)
		foe.pose(PowerPoses.JOLTED.merged({"drop": 0.1 + 0.34 * share * t / 1.9, "nod": 0.5 * t / 1.9, "lean": 0.1, "l": Vector3(0.36, -0.4, 0.16), "r": Vector3(-0.36, -0.4, 0.16)}, true), 6.0)
	me.pose(PowerPoses.CHEST_OUT, 5.0)
	if share > 0.6:
		foe.let_go(Vector3(0.4, 0, 0), Vector3(0, 0, -1.0))
		free_bodies.erase(foe)
	await wait(1.4)


## Their power leaves them. If it is taken and not only stopped, it shows on the other one now.
func _loses_it(taken: bool) -> void:
	theirs = PowerBody.on("body_crystal", 45.0, show, foe)
	await wait(1.0)
	me.pose(PowerPoses.REACH_OUT, 14.0)
	walk(me, Vector3.RIGHT * 0.45, 0.25)
	foe.pose(PowerPoses.JOLTED, 14.0)
	await wait(0.35)
	show.pass_over(foe.pts[Fighter.CHEST], me.pts[Fighter.CHEST] if taken else foe.root + Vector3(-0.35, 0.05, 0.3), s, ["#49c8e8", "#1f7fa8", "#c9f7ff"], me.middle if taken else Callable())
	var t := 0.0
	while t < 1.5:
		var dt: float = await ticked
		t += dt
		theirs.fade(1.0 - t / 1.5)
	theirs.off()
	theirs = null
	foe.pose(PowerPoses.HURT, 8.0)
	if taken:
		worn = PowerBody.on("body_crystal", minf(s, 45.0), show, me)
		me.pose(PowerPoses.SHOW_HANDS, 6.0)
	await wait(1.6)


## Caught, and then they try to get loose.
func _held_fast(act: String) -> void:
	if me.root.distance_to(foe.root) < 2.5: walk(foe, Vector3.RIGHT * 1.3, 0.3)
	turn = 0.35
	reach = 6.4
	focus = func(): return me.middle().lerp(foe.middle(), 0.52)
	await wait(0.4)
	me.pose(PowerPoses.ARM_BACK, 11.0)
	foe.pose(PowerPoses.FIST_BACK, 9.0)
	walk(foe, Vector3.LEFT * 0.35, 0.5)
	await wait(0.4)
	me.pose(PowerPoses.REACH_OUT, 20.0)
	held = PowerHold.on(act, s, show, me, foe)
	var look: Dictionary = held._look
	if look.has("heap") or look.get("strand", "") == "ground": show.play("step_dust", foe.root, s)
	await wait(0.3)
	if held.kind == "weight":
		foe.pose(PowerHold.PINNED, 12.0)
		me.pose({"r": Vector3(-0.2, -0.3, 0.5)}, 10.0)
		await wait(0.25)
		show.play("step_dust", foe.root, s)
		shake = 0.04
		await wait(2.4)
		return
	if held.kind in ["statue", "still"]:             # stops in the middle of the blow
		foe.pose(foe.now.duplicate(), 1.0)
		await wait(1.0)
		me.pose(PowerPoses.CHEST_OUT, 6.0)
		turn = -0.2
		await wait(2.0)
		return
	if look.has("rings"): foe.pose(PowerHold.TIED, 12.0)
	await wait(0.6)
	for i in 6:
		var side := 1.0 if i % 2 else -1.0
		if look.has("rings"): foe.pose({"side": 0.16 * side, "twist": 0.4 * side, "nod": 0.2, "lean": 0.1}, 14.0)
		else: foe.pose({"side": 0.2 * side, "twist": 0.6 * side, "lean": 0.3 * side, "drop": 0.08, "l": Vector3(0.4, 0.1, 0.3), "r": Vector3(-0.4, 0.1, 0.3)}, 10.0)
		await wait(0.32)
	await wait(0.5)


## Grows, then kicks with a foot as strong as that size really is.
func _grows() -> void:
	big = PowerSize.of(me)
	var far := PowerSize.huge(s)
	walk(foe, Vector3.RIGHT * maxf(0.62 * far - 1.7, 0.0), 0.5)
	focus = func(): return Vector3(me.root.x + 0.35 * big.now, FLOOR + 0.95 * big.now, me.root.z)
	reach = 5.5
	turn = PI / 2 - 0.5
	await wait(0.4)
	me.pose(PowerPoses.CROUCH, 8.0)
	await wait(0.35)
	big.to(far, 1.1)
	me.pose(PowerPoses.CHEST_OUT.merged({"nod": 0.35}), 4.0)
	foe.pose(PowerPoses.SCARED.merged({"nod": -0.5}), 5.0)
	reach = 3.4 + 3.0 * far
	tilt = 0.02
	show.play("step_dust", me.root, s)
	await wait(1.5)
	me.pose(PowerPoses.KICK_BACK, 6.0)
	await wait(0.55)
	me.pose(PowerPoses.KICK.merged({"kick": Vector3(-0.02, 1.3 / far + 0.05, 0.85)}), 20.0)
	await wait(0.13)
	show.play("blow", foe.middle(), s, Vector3.RIGHT)
	hit_stop(0.07, 0.15)
	throw(foe, Vector3.RIGHT, Push.work_out("strike", "medium", value("grow_self"), 0.0, "medium", 0.0, 0.5).push)
	await wait(0.4)
	me.pose(PowerPoses.CHEST_OUT.merged({"kicking": 0.0}), 5.0)
	await wait(2.0)


## A swing goes over whoever got small, or somebody else is small now and is looked down at.
func _shrinks(small: Fighter) -> void:
	big = PowerSize.of(small)
	var least := maxf(PowerSize.tiny(s) if small == me else 0.22, 0.02)
	var other := foe if small == me else me
	await wait(0.3)
	if small == me: foe.pose(PowerPoses.FIST_BACK, 9.0)
	else:
		me.pose(PowerPoses.ARM_BACK, 10.0)
		await wait(0.35)
		me.pose(PowerPoses.ONE_HAND, 18.0)
	await wait(0.25)
	big.to(least, 0.5)
	small.pose(PowerPoses.SCARED if small == foe else PowerPoses.GUARD, 6.0)
	focus = func(): return small.root.lerp(other.root, 0.3) + Vector3.UP * (0.45 + 0.4 * big.now)
	reach = 3.6
	tilt = 0.16
	walk(other, (small.root - other.root) * 0.5, 0.5)
	await wait(0.6)
	if small == me:
		foe.pose(PowerPoses.FIST_OUT, 30.0)
		await wait(0.45)
		foe.pose({"lean": 0.5, "nod": 0.6, "drop": 0.2, "twist": 0.0, "l": Vector3(0.34, -0.3, 0.2), "r": Vector3(-0.3, -0.3, 0.26)}, 7.0)
		walk(me, Vector3.RIGHT * 1.9 + Vector3.BACK * 0.5, 1.4)
		await wait(1.8)
		return
	me.pose({"lean": 0.55, "nod": 0.6, "drop": 0.25, "twist": 0.0, "l": Vector3(0.34, -0.36, 0.26), "r": Vector3(-0.3, -0.36, 0.3)}, 7.0)
	for i in 4:
		foe.pose({"lean": 0.2, "l": Vector3(0.4, 0.5 if i % 2 else 0.1, 0.1), "r": Vector3(-0.4, 0.1 if i % 2 else 0.5, 0.1), "nod": -0.5}, 14.0)
		await wait(0.35)


## Hands on somebody who is hurt, until what the power can close is closed.
func _heals() -> void:
	hurt = PowerWounds.on(foe, show)
	foe.pose(PowerPoses.HURT, 20.0)
	foe.heading += 0.9
	focus = func(): return foe.middle() + Vector3(-0.35, 0.0, 0)
	reach = 4.2
	turn = 0.15
	tilt = 0.16
	walk(me, Vector3.RIGHT * 2.3 + Vector3.FORWARD * 0.35, 0.7)
	await wait(0.75)
	me.pose(PowerPoses.HANDS_ON, 7.0)
	await wait(0.5)
	var share := value("heal")
	var t := 0.0
	while t < 1.8:
		t += await ticked
		hurt.left = 1.0 - share * smoothstep(0.1, 1.0, t / 1.8)
		hurt.glow = PowerShow.size(s) * 0.3 * sin(minf(t / 1.8, 1.0) * PI)
	hurt.glow = 0.0
	if share > 0.45:
		foe.pose(PowerPoses.CHEST_OUT.merged({"nod": 0.1}), 4.0)
		me.pose(PowerPoses.CHEST_OUT, 4.0)
	else: foe.pose({"nod": 0.0, "lean": 0.15}, 5.0)
	await wait(1.4)


## Hurt, and it closes by itself. Hours go by in it, so the film says how many.
func _closes() -> void:
	hurt = PowerWounds.on(me, show)
	foe.visible = false
	foe.root += Vector3.RIGHT * 60.0
	me.pose(PowerPoses.HURT, 20.0)
	me.heading -= 0.9
	focus = func(): return me.middle()
	reach = 3.8
	turn = 0.35
	await wait(0.6)
	var hours := 1.0 / value("regenerate")
	var name := text.text
	var t := 0.0
	while t < 2.2:
		t += await ticked
		var u := minf(t / 2.2, 1.0)
		hurt.left = 1.0 - u
		hurt.glow = 0.12 * sin(u * PI)
		var gone := hours * u
		text.text = name + ("\n%d min" % roundi(gone * 60.0) if gone < 1.5 else "\n%d hours" % roundi(gone))
		if u > 0.5: me.pose(PowerPoses.CHEST_OUT.merged({"nod": 0.2}), 4.0)
	hurt.glow = 0.0
	me.pose(PowerPoses.CHEST_OUT, 5.0)
	await wait(1.3)


func _slash() -> void:
	me.pose(PowerPoses.SLASH_BACK, 11.0)
	await wait(0.4)
	me.pose(PowerPoses.SLASH, 26.0)
	walk(me, Vector3.RIGHT * 0.35, 0.12)
	var was := _tip()
	var hit := false
	slow = 0.5
	for i in 9:
		await wait(1.0 / 60.0)
		var now := _tip()
		show.trail(was, now, 0.05, 0.16 * PowerShow.size(s) + 0.1, Color("#f4fbff"), 0.55)
		was = now
		if i == 4 and not hit:
			hit = true
			show.play("cut_hit", foe.pts[Fighter.CHEST] + Vector3.LEFT * 0.15, s, Vector3.RIGHT)
	slow = 1.0
	await _hurt(1.3)


## The end of whatever grew on the right hand.
func _tip() -> Vector3:
	var arm := (me.pts[Fighter.HA_R] - me.pts[Fighter.EL_R]).normalized()
	return me.pts[Fighter.HA_R] + arm * 0.45


## A punch, with the push their strength gives it.
func _punched(push: float, back := PowerPoses.FIST_BACK, out := PowerPoses.FIST_OUT) -> void:
	me.pose(back, 11.0)
	await wait(0.45)
	me.pose(out, 36.0)
	walk(me, Vector3.RIGHT * 0.45, 0.1)
	await wait(0.1)
	show.play("blow", foe.pts[Fighter.CHEST] + Vector3.LEFT * 0.15, s, Vector3.RIGHT)
	hit_stop(0.07, 0.12)
	throw(foe, Vector3.RIGHT, push)
	turn = SIDE
	await wait(0.3)
	if flights.has(foe) and flights[foe][0].distance_to(flights[foe][1]) < 200.0:
		focus = func(): return foe.middle() + Vector3.RIGHT * (1.0 if flights.has(foe) else 0.0)
		reach = 6.2
		lens = 14.0
	me.pose(PowerPoses.GUARD.merged({"kicking": 0.0}), 5.0)
	await wait(2.2)


## They stand there and take it, and it is the fist that gets hurt.
func _withstood() -> void:
	me.pose(PowerPoses.CHEST_OUT, 8.0)
	foe.pose(PowerPoses.FIST_BACK, 13.0)
	await wait(0.42)
	foe.pose(PowerPoses.FIST_OUT, 36.0)
	walk(foe, Vector3.LEFT * 0.45, 0.1)
	await wait(0.1)
	show.play("steel_hit" if worn and worn.kind in ["crystal", "ice", "suit", "spikes"] else "blow", fist(foe), s * 0.6, Vector3.RIGHT)
	hit_stop(0.06, 0.05)
	walk(me, Vector3.LEFT * 0.04, 0.12)
	await wait(0.09)
	foe.pose({"r": Vector3(-0.28, -0.1, 0.24), "l": Vector3(-0.16, -0.08, 0.26), "lean": 0.35, "drop": 0.2, "twist": 0.2, "nod": 0.4}, 14.0)
	walk(foe, Vector3.RIGHT * 0.7, 0.4)
	await wait(1.5)


## Fire strong enough to go off where it lands. Below 75 it only burns.
func fire_blast() -> void:
	await _shot("fire", PowerPoses.GATHER, PowerPoses.THRUST, 6.0, 7.4)
	await _sent("blast")


# --- powers that work from a distance, and powers that do nothing to anybody ---

## What is sent goes over, and shows in the one it reaches.
func _any_touch(act: String) -> void:
	pair(4.2)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = 0.3
	tilt = 0.1
	reach = 5.8
	var calls: Array = _use(act).calls
	var touch := PowerTouch.of(act, s, show, me, foe, calls)
	await wait(0.4)
	touch.act()
	await wait(0.3)
	touch.go(true, foe.middle())
	each = touch.tick
	if "fog" in calls or "illusion" in calls: show.bank(hands(me), func() -> Vector3: return Vector3(foe.root.x, FLOOR, foe.root.z), s)
	await wait(0.4)
	var takes: Array = calls.filter(func(c): return PowerTouch.TAKEN.has(c))
	if not takes.is_empty(): touch.landed([takes[0]])
	elif "throw" in calls:
		await _sent()
		return
	else: foe.pose(PowerPoses.JOLTED if touch._look.way == "send" else PowerPoses.HURT, 14.0)
	await wait(1.3)
	me.pose(PowerPoses.CHEST_OUT, 6.0)
	await wait(1.0)


## How they hold themselves while they listen, look far away or think. The same signs people make in the city, see PowerDeeds.
const SIGNS := {"ear": {"lean": 0.12, "side": 0.12, "twist": 0.35, "nod": 0.05, "drop": 0.05, "l": Vector3(0.36, -0.42, 0.06), "r": Vector3(-0.17, 0.42, 0.04)},
	"shade": {"lean": 0.14, "twist": 0.1, "nod": -0.06, "drop": 0.06, "stance": 0.3, "l": Vector3(0.36, -0.42, 0.0), "r": Vector3(-0.05, 0.5, 0.2)},
	"temple": {"lean": 0.04, "nod": 0.15, "drop": 0.05, "l": Vector3(0.17, 0.4, 0.1), "r": Vector3(-0.17, 0.4, 0.1)}, "touch": PowerPoses.HANDS_ON, "reach": PowerPoses.REACH_OUT, "raise": PowerPoses.RAISE, "chest": PowerPoses.CHEST_OUT}


## Fire, cold, a shock or poison that does nothing to them, by effect.
const IMMUNE := {"fireproof": "fire", "coldproof": "ice", "shockproof": "arc", "poisonproof": "poison_touch"}


func _any_deed(act: String) -> void:
	if IMMUNE.has(act):
		await _immune(IMMUNE[act])
		return
	var calls: Array = _use(act).calls
	_use_calls = calls
	pair(3.0)
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	turn = 0.3
	tilt = 0.1
	reach = 5.0
	for c: String in calls:
		match c:
			"fly":
				_alone()
				await flight()
				return
			"strength", "throw", "move_car":
				if c != "move_car": await _punched(shove() if c == "throw" else Push.work_out("strike", "medium", value("strength"), 0.0, "medium", 0.0, 0.5).push)
				else:
					_alone()
					await strength()
				return
			"tough":
				await _withstood()
				return
			"danger_sense", "see_future", "dodge":
				me.root = foe.root + Vector3.LEFT * 1.6
				me.place_feet()
				await wait(0.3)
				await _dodged()
				return
			"pull_metal", "disarm", "move_thing":
				await _pulls()
				return
			"climb":
				await _climbs()
				return
			"leap", "soft_landing":
				await _leaps()
				return
			"speed":
				_alone()
				await speed()
				return
			"teleport":
				_alone()
				await teleport()
				return
			"portal", "teleport_other", "phase":
				await _through(act)
				return
			"revive", "undying", "come_back":
				await _gets_up()
				return
			"helper", "double":
				await _joined(act, c)
				return
			"make_thing", "mend_thing", "machine", "cut_power", "wall", "break_thing":
				await _on_things(act, c)
				return
			"swim":
				me.play("Glide_Loop")
	for c: String in calls:
		if PowerDeeds.PASSES.has(c):
			await _passes(c)
			return
	await _senses(calls)


var _use_calls: Array = []


func _alone() -> void:
	for f in [me, foe]: f.queue_free()
	me = null
	foe = null


func _passes(what: String) -> void:
	var p: Array = PowerDeeds.PASSES[what]
	await wait(0.4)
	me.pose(SIGNS[PowerDeeds.SIGNS.get(what, "reach")], 12.0)
	foe.pose(PowerPoses.CHEST_OUT, 6.0)
	await wait(0.35)
	var a: Fighter = [me, foe][p[0]]
	var b: Fighter = [me, foe][p[1]]
	show.pass_over(a.pts[Fighter.CHEST], b.pts[Fighter.CHEST], s, p[2], b.middle)
	await wait(0.6)
	if what in ["boost_power", "lend_power", "give_power", "awaken", "haste"]: foe.play("Power_Up", 0.0, 0.5)
	elif what in ["read_mind", "confess"]: foe.pose({"twist": 0.5, "nod": 0.2}, 8.0)
	await wait(1.9)


## Nothing here can be seen but what they do with their body.
func _senses(calls: Array) -> void:
	foe.visible = false
	foe.root += Vector3.RIGHT * 60.0
	focus = func(): return me.pts[Fighter.CHEST]
	turn = 0.9
	reach = 3.4
	var sign := "chest"
	for c in calls:
		if PowerDeeds.SIGNS.get(c, "") != "":
			sign = PowerDeeds.SIGNS[c]
			break
	await wait(0.5)
	me.pose(SIGNS[sign], 9.0)
	await wait(0.9)
	for side in [0.55, -0.45]:
		me.pose({"twist": side}, 4.0)
		await wait(1.1)


func _leaps() -> void:
	foe.visible = false
	foe.root += Vector3.RIGHT * 60.0
	focus = func(): return me.middle()
	turn = -0.5
	reach = 6.5
	me.pose(PowerPoses.CROUCH, 9.0)
	await wait(0.6)
	show.play("takeoff" if s >= 30.0 else "step_dust", me.root, s)
	var high := maxf(value("leap") if "leap" in _use_calls else 1.5, 1.2)
	high = minf(high, 14.0)
	var from := me.root
	var seconds := 2.0 * sqrt(2.0 * high / 9.8)
	var t := 0.0
	while t < seconds:
		t += await ticked
		var u := minf(t / seconds, 1.0)
		me.root = from + Vector3.RIGHT * minf(high * 1.4, 14.0) * u + Vector3.UP * high * 4.0 * u * (1.0 - u)
		me.pose({"lean": 0.25, "drop": 0.0, "stance": 0.5, "l": Vector3(0.5, 0.4, 0.2), "r": Vector3(-0.5, 0.35, 0.1)} if u < 0.6 else {"lean": 0.1, "drop": 0.1, "stance": 0.2, "l": Vector3(0.5, 0.1, 0.2), "r": Vector3(-0.5, 0.1, 0.2)}, 9.0)
	me.root.y = FLOOR
	show.play("thump" if s >= 60.0 else "step_dust", me.root, s)
	me.pose(PowerPoses.LANDED, 26.0)
	shake = 0.05
	await wait(0.6)
	me.pose(PowerPoses.CHEST_OUT, 6.0)
	await wait(0.6)


## In at one place and out at another.
func _through(act: String) -> void:
	foe.root += Vector3.RIGHT * 0.8
	reach = 6.0
	await wait(0.3)
	me.pose(SIGNS.reach, 12.0)
	var gate := 0.8 + 0.004 * s
	var here := me.root + Vector3.RIGHT * 1.1
	var there := foe.root + Vector3(1.0, 0, 0)
	show.resize_to(show.play("portal", here, s, Vector3.FORWARD), gate)
	show.resize_to(show.play("portal", there, s, Vector3.FORWARD), gate)
	await wait(0.55)
	walk(me, Vector3.RIGHT * 1.1, 0.35)
	await wait(0.35)
	me.root = there
	me.heading = -PI / 2
	me.place_feet()
	walk(me, Vector3.LEFT * 0.35, 0.3)
	foe.pose({"twist": 1.1, "lean": -0.1}, 9.0)
	await wait(1.6)


## Down in the street, and up again.
func _gets_up() -> void:
	var who := foe if "revive" in _use_calls else me
	(me if who == foe else foe).root += Vector3.LEFT * 1.0 if who == foe else Vector3.RIGHT * 60.0
	focus = func(): return who.root + Vector3.UP * 0.8
	reach = 4.6
	who.let_go(Vector3(0.3, 0, 0), Vector3(0, 0, -1.4))
	free_bodies.erase(who)
	await wait(1.1)
	if who == foe:
		me.pose(SIGNS.reach, 12.0)
		await wait(0.25)
		show.pass_over(me.pts[Fighter.CHEST], who.middle(), s, PowerDeeds.PASSES.revive[2])
		await wait(0.45)
	show.play("shine", Vector3(who.middle().x, FLOOR + 0.95, who.middle().z), 50.0, Vector3.ZERO, Callable(), ["#ffd86a", "#e0a030", "#fff6d0"])
	await wait(0.4)
	who.rise()
	await wait(1.2)
	who.pose(PowerPoses.CHEST_OUT, 6.0)
	await wait(0.6)


func _joined(act: String, what: String) -> void:
	reach = 5.6
	turn = 0.85
	await wait(0.3)
	me.pose(SIGNS.raise, 12.0)
	await wait(0.3)
	var q := {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}
	var all := []
	if what == "helper": all = [PowerHelper.call_up(act, s, show, me, q)]
	else: for n in 1 + int(s / 30.0): all.append(PowerHelper.copy_of(n, show, me, main.city.figure_of(me.id).seen))
	each = func(dt: float) -> void: for h in all: h.tick(dt)
	foe.pose(PowerPoses.SCARED, 6.0)
	await wait(1.1)
	me.pose(PowerPoses.CHEST_OUT, 7.0)
	await wait(1.4)


## Something is made, mended, switched on or put up.
func _on_things(act: String, what: String) -> void:
	focus = func(): return me.middle() + Vector3(0.5, 0, 0)
	reach = 4.4
	await wait(0.4)
	me.pose(SIGNS.reach, 12.0)
	await wait(0.3)
	if what == "wall":
		guard = PowerGuard.wall(act, s, show, me)
		await wait(0.8)
		walk(foe, Vector3.LEFT * 1.1, 0.4)
		foe.pose(PowerPoses.FIST_BACK, 12.0)
		await wait(0.5)
		foe.pose(PowerPoses.FIST_OUT, 34.0)
		await wait(0.1)
		guard.hit(foe.middle())
		show.play("blow", fist(foe), 40.0, Vector3.LEFT)
		await wait(1.2)
		return
	foe.visible = false
	foe.root += Vector3.RIGHT * 60.0
	var at := me.root + Vector3(1.15, 0.0, 0)
	if what in ["make_thing", "mend_thing"]:
		var made := PowerShow.thing("gear", 0.7) if what == "mend_thing" else PowerShow.thing("sword", 1.0)
		show.add_child(made)
		made.position = at + Vector3.UP * 1.25
		show.play("appear", made.position, 35.0)
		each = func(_dt: float) -> void:
			made.scale = Vector3.ONE * smoothstep(0.0, 0.5, clock - 0.7)
			made.rotation = Vector3(PI / 2 - 0.2, clock * 1.5, 0)
	else:
		# A car does what they want, or stops working.
		var car := _car(at + Vector3(1.6, 0, -0.4), PI / 2)
		focus = func(): return (me.middle() + car.position) * 0.5
		reach = 6.4
		await wait(0.35)
		var from := clock
		var there := car.position.x
		match what:
			"machine": each = func(_dt: float) -> void: car.position.x = there + minf(2.0 * (clock - from) ** 2, 12.0)
			"cut_power": for i in 3:
				show.play("crackle", car.position + Vector3(0.7 * (i - 1), 0.9, 0.5), s)
				await wait(0.18)
			"break_thing":
				show.play("steel_hit", car.position + Vector3.UP * 0.8, s)
				each = func(_dt: float) -> void: car.scale.y = lerpf(1.0, 0.7 - 0.003 * s, smoothstep(0.0, 0.35, clock - from))
	await wait(2.2)


## What would hurt anybody else goes over them, and they stand there.
func _immune(kind: String) -> void:
	pair(3.0)
	turn = 0.3
	tilt = 0.1
	foe.root += Vector3.RIGHT * 1.4
	focus = func(): return (me.middle() + foe.middle()) * 0.5
	reach = 5.8
	await wait(0.3)
	me.pose(PowerPoses.CHEST_OUT, 6.0)
	foe.pose(PowerPoses.ARM_BACK, 10.0)
	await wait(0.4)
	foe.pose(PowerPoses.ONE_HAND, 26.0)
	await wait(0.1)
	if kind == "poison_touch":
		var touch := PowerTouch.of(kind, 60.0, show, foe, me)
		touch._look = PowerTouch.LOOKS["infect"]
		touch.go(true, me.middle())
		each = touch.tick
	else:
		var shot := PowerShot.new()
		shot.kind = kind
		shot.strength = 60.0
		shot.show = show
		shot.body = foe
		shot.hand = func() -> Vector3: return foe.pts[Fighter.HA_R]
		for i in 3 if kind == "arc" else 1:
			shot.fire(me.middle())
			await wait(0.3)
	await wait(1.0)
	me.pose({"twist": 0.3, "nod": -0.1}, 6.0)
	await wait(1.2)


## Metal comes when they reach for it.
func _pulls() -> void:
	foe.visible = false
	foe.root += Vector3.RIGHT * 60.0
	focus = func(): return me.middle() + Vector3(1.2, 0, 0)
	reach = 5.4
	me.pose(SIGNS.reach, 12.0)
	await wait(0.5)
	var what := ["dagger", "gear", "sword", "can", "gear", "dagger"]
	for i in 6:
		var from := me.root + Vector3(4.5, 0.2 + 0.35 * (i % 3), 0.9 * (i % 3) - 0.9)
		var far := PowerShow.thing(what[i], 0.55)
		show.fling(far, from, me.pts[Fighter.HA_R] + Vector3(0.25, 0.25 * (i % 3) - 0.2, 0.25 * (i % 2)), 0.45, Vector3(5, 8, 0))
		await wait(0.28)
	await wait(1.0)


## Hand over hand up the front of the house behind them.
func _climbs() -> void:
	foe.visible = false
	foe.root += Vector3.RIGHT * 60.0
	me.root = Vector3(me.root.x + 4.0, FLOOR, WALL + 0.32)
	me.heading = PI
	me.place_feet()
	focus = func(): return me.middle()
	turn = 0.45
	reach = 5.0
	cut()
	await wait(0.4)
	var t := 0.0
	while t < 3.0:
		var dt: float = await ticked
		t += dt
		me.root.y = minf(me.root.y + (0.9 + 0.012 * s) * dt, 4.6)
		var up := sin(t * 11.0) * 0.28
		me.pose({"lean": 0.12, "drop": 0.1, "nod": -0.35, "l": Vector3(0.22, 0.45 + up, 0.34), "r": Vector3(-0.22, 0.45 - up, 0.34)}, 22.0)
