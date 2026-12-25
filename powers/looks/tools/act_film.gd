extends SceneTree
## Shows one power at a time on two people in the real city street, close up. The city around them keeps running.
## How far, how fast and how long all come from the powers' own numbers and from sim/push.gd.
## godot --path . -s powers/looks/tools/act_film.gd -- <act> <strength> [sheet.png [columns [rows]]]
## With a picture name it saves evenly spread frames as one sheet. Without it, run it with --write-movie and --fixed-fps 30.

const Push := preload("res://sim/push.gd")
const FLOOR := 0.17
const STREET := 40.0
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
	_caption({"rise": "fire", "fire_blast": "fire", "flying_punch": "flight", "carry_off": "flight"}.get(a[0], a[0]))
	_run(a[0])
	var i := 0
	var step := 1.0 / 30.0
	var sheet := a.size() > 2
	var cols := int(a[3]) if a.size() > 3 else 5
	var rows := int(a[4]) if a.size() > 4 else 2
	var gap := float(a[5]) if a.size() > 5 else 0.4
	var next := float(a[6]) if a.size() > 6 else 0.2
	while not done and (not sheet or shots.size() < cols * rows):
		_tick(step)
		i += 1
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
	elif PowerBody.KINDS.has(act) and not (PowerShot.KINDS.has(act) and not _use(act).calls.any(func(c): return c in ["strength", "tough", "spikes", "shield_self"])): await _any_body(act)
	else: await _any_shot(act)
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
				f.advance(g)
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
	if worn and g > 0.0: worn.tick(g)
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
	cam.position = cam.focus + Vector3(sin(cam.turn) * cos(cam.tilt), sin(cam.tilt), cos(cam.turn) * cos(cam.tilt)) * cam.reach + Vector3.UP * 0.3
	cam.look_at(cam.focus + Vector3.UP * 0.3 + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake)
	main.city.follow_camera(cam)
	for id in main.city._people: main.city._people[id].visible = main.city._people[id].visible and main.city._people[id].position.distance_to(cam.position) > 2.5


# --- people ---

func person(nth: int, at: Vector3, toward: Vector3) -> Fighter:
	var able: Array = main.live.w.people.filter(func(p): return p.status == "free" and p.build == "medium" and p.age >= 18 and p.role not in ["officer", "doctor", "nurse"])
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
	lens = 7.0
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
	from = car.position
	var to := Vector3(me.root.x + 5.0, 0.12, me.root.z)
	t = 0.0
	focus = func(): return me.middle().lerp(car.position, 0.5) + Vector3.UP * 0.3
	while t < 0.75:
		t += await ticked
		var u := minf(t / 0.75, 1.0)
		car.position = from.lerp(to, u) + Vector3.UP * 4.0 * 0.5 * u * (1.0 - u)
		car.rotation = Vector3(0, PI / 2 + u * 0.12, 0.0)
	show.play("thump", to * Vector3(1, 0, 1) + Vector3.UP * 0.04, s)
	hit_stop(0.05, 0.2)
	t = 0.0
	while t < 0.5:
		t += await ticked
		car.position.y = 0.12 + absf(sin(t / 0.25 * PI)) * 0.22 * (0.5 - t)
		car.rotation.z = 0.1 * sin(t * 25.0) * (0.5 - t)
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
	if PowerBody.KINDS.has(power): worn = PowerBody.on(power, s, show, me)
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
	var kind: String = PowerShot.KINDS[act]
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
	if "wound" in calls: await _slash()
	elif "strength" in calls: await _punched()
	else: await _withstood()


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
func _punched() -> void:
	me.pose(PowerPoses.FIST_BACK, 11.0)
	await wait(0.45)
	me.pose(PowerPoses.FIST_OUT, 36.0)
	walk(me, Vector3.RIGHT * 0.45, 0.1)
	await wait(0.1)
	show.play("blow", foe.pts[Fighter.CHEST] + Vector3.LEFT * 0.15, s, Vector3.RIGHT)
	hit_stop(0.07, 0.12)
	throw(foe, Vector3.RIGHT, Push.work_out("strike", "medium", value("strength"), 0.0, "medium", 0.0, 0.5).push)
	turn = SIDE
	await wait(0.3)
	if flights.has(foe) and flights[foe][0].distance_to(flights[foe][1]) < 200.0:
		focus = func(): return foe.middle() + Vector3.RIGHT * (1.0 if flights.has(foe) else 0.0)
		reach = 6.2
		lens = 14.0
	me.pose(PowerPoses.GUARD, 5.0)
	await wait(2.2)


## They stand there and take it, and it is the fist that gets hurt.
func _withstood() -> void:
	me.pose(PowerPoses.CHEST_OUT, 8.0)
	foe.pose(PowerPoses.FIST_BACK, 13.0)
	await wait(0.42)
	foe.pose(PowerPoses.FIST_OUT, 36.0)
	walk(foe, Vector3.LEFT * 0.45, 0.1)
	await wait(0.1)
	show.play("steel_hit" if worn.kind in ["crystal", "ice", "suit", "spikes"] else "blow", fist(foe), s * 0.6, Vector3.RIGHT)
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
