extends SceneTree
## Takes pictures of the real running project.
## godot --path . -s tools/shots.gd -- <folder> <seed> <shot> [shot ...]
## Shots: skyline dusk night crime inside why person stories rubble damaged rebuilding street power fight death

var main: Node3D

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)    # after _ready, which turns it back on
	main.open(int(args[1]))
	main.cam.set_process(false)
	for s in args.slice(2, args.find("--size") if "--size" in args else args.size()):
		await call(s)
		await _snap(args[0], s)
	quit()

func _snap(folder: String, shot: String) -> void:
	main.city.follow_camera(main.cam)
	main.cam.settle()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, shot])
	print("%s: %d triangles, %d draws, day %d" % [shot, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), main.live.w.day() + 1])

func powers() -> void: main.panel.show_powers()

func _ordinary() -> int:
	for p in main.live.w.people:
		if p.status == "free" and not p.visitor and not main.live.w.powers.state.known.has(p.id) and not main.live.w.powers.state.roles.has(p.id): return p.id
	return 0

func pick() -> void: main.panel.show_above()

func everybody() -> void: main.panel.show_people()

func ask() -> void: main.panel.show_person(_ordinary())

func give() -> void:
	main.panel.strength = 60
	main.panel.show_give(_ordinary())

func kind() -> void: main.panel.show_kind(_ordinary(), "well known")

func mind() -> void: main.panel.show_mind(_ordinary(), "thought")

## Plants a thought and runs two game minutes.
func thought() -> void:
	var w = main.live.w
	var who := _ordinary()
	var friend: int = w.people[who].rel.keys().filter(func(q): return w.people[who].rel[q] > 15 and q != who)[0]
	var ev: int = w.above.thought(who, "see", {"who": friend})
	for i in 60: main.tick_view(0.05)
	main.panel.show_person(who, main.live.story.line(w.events[ev]) if ev >= 0 else "not sent")
	print(ev, " ", w.people[who].act.get("k", ""), " ", main.live.story.line(w.events[ev]) if ev >= 0 else "")

## The card of somebody with a wedding ring.
func owns() -> void:
	for it in main.live.w.items:
		if it.kind == "wedding ring" and it.owner[0] == "p":
			main.panel.show_person(it.owner[1])
			break
	await process_frame
	await process_frame
	for c in main.panel.body.get_children():
		if c is Label and c.text == "Belongings": main.panel.scroll.scroll_vertical = int(c.position.y) - 8

## A tower's ground-floor walls are broken until it goes, then pictures on the way down.
func towerfall() -> void:
	var w = main.live.w
	var l = w.map.lots.filter(func(x): return x.kind == "flats")[0]
	var who: int = w.people.filter(func(p): return p.status == "free")[-1].id
	var start: int = w.event("fight_start", [who, who], -1, [], {"over": "grudge", "tool": ""})
	var blow: int = w.event("bystander", [who, who], -1, [start], {"dmg": 0, "tool": "", "over": "grudge", "beat": 0})
	var r: Rect2i = w.collapse.floors(l.id)[0]
	for x in range(r.position.x, r.end.x):
		for y in [r.position.y, r.end.y - 1]:
			var c := Vector2i(x, y)
			if w.map.tile(c) == w.map.WALL and w.groaning.is_empty(): w.walls.told(w.walls.smash("wall", w.map.place_of(c), c), [who, who], blow, 0)
	while not w.groaning.is_empty(): main.live.run_to(w.tick + 1)
	main.city._bring_down(l.id)
	main.caption_left = 0.0
	var p: Dictionary = main.city.map.places[l.id]
	main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2.0, 8.0, p.rect[1] + p.rect[3] / 2.0), 62.0, 0.5 + (PI if int(p.facing) == 0 else 0.0), 0.45)
	for it in main.city.falling: it.set_process(false)
	for n in 3:
		for i in 30:
			for it in main.city.falling: if is_instance_valid(it): it.advance(1.0 / 30.0)
		await _snap(OS.get_cmdline_user_args()[0], "fall%d" % n)

func given() -> void:
	var who := _ordinary()
	main.panel.give(who, "flight")
	for i in 20: main.tick_view(0.05)
	print(main.live.story.line(main.live.w.events[-1]), " | ", main.live.w.powers.state.roles[who].choice)
	print(main.live.gifts(who))

## How a new city opens: the hero, then the villain.
func intro() -> void:
	for i in 60:
		main.tick_view(0.05)
		main.cam._process(0.05)

func intro2() -> void:
	for i in 160:
		main.tick_view(0.05)
		main.cam._process(0.05)

## A lab accident reaches the strongest person who already has a power.
func second() -> void:
	main.next_marvels = []; main.marvel = {}
	var w = main.live.w
	var all: Array = w.people.filter(func(p): return w.powers.state.known.has(p.id) and p.status == "free")
	all.sort_custom(func(a, b): return w.powers.state.known[a.id].strength > w.powers.state.known[b.id].strength)
	w.habits.expose([all[0].id], "lab_accident", w.powers.state.known[all[0].id].ev, 1.0)
	print(main.live.story.line(w.events[-1]))
	main.set("auto", true)
	main._tell()
	intro()

func _until(hour: float) -> void:
	main._set_auto(false)
	main._close_panel()
	var w = main.live.w
	main.live.run_to(w.tick + int(fposmod(hour * w.HOUR - w.tick % w.DAY, w.DAY)))
	main.city.apply_snapshot(main.live.snapshot(), false)
	main.tick_view(0.0)
	main.cam.look(Vector3(main.city.map.size[0] / 2, 0, main.city.map.size[1] * 0.5), 165, 0.5, 0.6)

## People move in the view's own frame step, so a shot has to run both.
func _step() -> void:
	main.tick_view(0.05)
	main.city._process(0.05)

func _play(seconds: float) -> void:
	for i in int(seconds * 20): _step()

func skyline() -> void: _until(14.0)
func dusk() -> void: _until(17.4)
func night() -> void: _until(21.5)
func above() -> void:
	_until(16.0)
	main.panel.show_above()

func dream() -> void:
	main.live.run_to(main.live.next_crime() + 720 * 8)
	_until(12.0)
	for p in main.live.w.people:
		if p.role == "detective": main.panel.show_mind(p.id, "dream")

func _sky(kind: String, hour: float) -> void:
	_until(hour)
	main.live.w.above.weather(kind, 12)
	main.city.apply_snapshot(main.live.snapshot(), false)
	main.city.weather.turn(kind, true)

func rain() -> void:
	_sky("rain", 15.0)
	main.cam.look(Vector3(62, 0, 48), 60, 0.75, 0.6)
func storm() -> void: _sky("storm", 19.0)
func fog() -> void: _sky("fog", 9.0)
func heat() -> void: _sky("heat", 14.0)

## Runs on until some car is in this state, then looks at it.
func _find_car(is_it: Callable) -> Dictionary:
	_until(8.0)
	var w = main.live.w
	for i in 60 * w.DAY:
		main.live.step_watched()
		for c in w.cars:
			if not is_it.call(c) or w.hour() < 7.0 or w.hour() > 19.0: continue
			main.city.apply_snapshot(main.live.snapshot(), false)
			main.city._process(0.05)
			var at: Vector3 = main.city._cars[c.id].position
			main.cam.look(at, 30, main.city._cars[c.id].rotation.y + 0.9, 0.62)
			main.tick_view(0.0)
			return c
	return {}

func broken_car() -> void:
	var c := _find_car(func(c): return c.state == "broken" and c.driver < 0)
	if not c.is_empty(): main.panel.show_person(c.owner)
	main.cam._fly_to = Vector3.INF
func driving() -> void: _find_car(func(c): return c.driver >= 0 and c.way.size() > 5)
func shop() -> void:
	_until(12.0)
	for p in main.city.map.places:
		if p.kind != "hardware": continue
		main.city.open_places([int(p.id)])
		main.panel.show_place(int(p.id))
		main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, 0, p.rect[1] + p.rect[3] / 2), 30, PI if int(p.facing) == 0 else 0.0, 0.95)

func _open(kind: String) -> void:
	for p in main.city.map.places:
		if p.kind != kind: continue
		main.city.open_places([int(p.id)])
		main.panel.show_place(int(p.id))
		main.city._process(0.05)
		main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, 0, p.rect[1] + p.rect[3] / 2), 32, PI if int(p.facing) == 0 else 0.0, 0.95)
		main.cam._fly_to = Vector3.INF
		return

func greenhouse() -> void:
	_until(11.0)
	_open("greenhouse")
func workshop() -> void:
	_until(11.0)
	_open("workshop")
func grocery() -> void:
	_until(12.0)
	_open("grocery")
func outside() -> void:
	_until(14.0)
	for p in main.city.map.places:
		if p.kind == "greenhouse": main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, 0, p.rect[1] + p.rect[3] / 2), 55, (PI if int(p.facing) == 0 else 0.0) + 0.4, 0.55)
## Staged, to look at everybody's moves side by side.
## The busiest corner found in seed 1, medium.
func rush() -> void:
	_until(8.2)
	while main.live.w.hour() < 8.235: main.live.step_watched()
	main.city.apply_snapshot(main.live.snapshot(), false)
	for k in 3: main.city._process(0.05)
	main.cam.look(Vector3(118, 0, 130), 45, 0.5, 0.6)
	main.cam._fly_to = Vector3.INF

## Four views from near the street, to judge the look by.
func _near(kind: String, reach: float, turn: float, tilt: float) -> void:
	main.panel.hide()
	main.city.open_places([])
	for p in main.city.map.places:
		if p.kind != kind: continue
		main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, 0, p.rect[1] + (0.0 if int(p.facing) == 0 else p.rect[3])), reach, (PI if int(p.facing) == 0 else 0.0) + turn, tilt)
		main.cam._fly_to = Vector3.INF
		return

func near_home() -> void:
	_until(9.0)
	_near("home", 34, 0.5, 0.3)
func near_diner() -> void:
	_until(9.2)
	_near("diner", 34, -0.5, 0.3)
func near_bank() -> void:
	_until(17.0)
	_near("bank", 36, 0.6, 0.35)
func near_night() -> void:
	_until(20.5)
	_near("bar", 40, -0.4, 0.35)

## Everybody up on the police station and the bar, on spots the map says are free.
func roofs() -> void:
	_until(14.0)
	var s: Dictionary = main.live.snapshot()
	var m = main.live.w.map
	var i := 0
	for p in main.city.map.places:
		if not p.kind in ["police", "bar", "bank"]: continue
		var n := 0
		for k in 200:
			if n == 9 or i == s.people.size(): break
			var x: float = p.rect[0] + fposmod(k * 7.3, p.rect[2])
			var y: float = p.rect[1] + fposmod(k * 4.9, p.rect[3])
			if not m.roof_free(p.id, x, y): continue
			var q: Dictionary = s.people[i]
			q.act = "stroll"
			q.pos = [x, y]
			q.high = m.roof_height(p.id, x, y)
			q.room = p.id * 2
			q.erase("way")
			n += 1
			i += 1
	main.city.apply_snapshot(s, false)
	_near("police", 30, 0.5, 0.6)
	main.city._people_scale = 1.0
	main.caption.text = "Staged picture"

## The looks of the people and the truck from the next town, before the simulation sends any.
func outside_help() -> void:
	_until(14.0)
	var s: Dictionary = main.live.snapshot()
	var y: float = main.city.map.size[1] - 14.0
	for i in s.people.size():
		var q: Dictionary = s.people[i]
		q.room = -1 if i < 5 else 0
		if i >= 5: continue
		q.role = "guard" if i < 4 else "hero"
		q.look.coat = "green" if i < 4 else "blue"
		q.act = "stroll"
		q.pos = [92.0 + i * 1.7, y]
		q.erase("way")
	s.cars = [{"id": 900, "kind": "army truck", "state": "fine", "color": "green", "pos": [95.0, y - 4.0], "heading": 1, "driver": -1}]
	main.city.apply_snapshot(s, false)
	for q in s.people.slice(0, 5): main.city._people[q.id].rotation.y = 0.3
	main.city._people_scale = 1.0
	main.cam.look(Vector3(95.5, 0, y - 1.0), 15, 0.35, 0.35)
	main.cam._fly_to = Vector3.INF
	main.caption.text = "Staged picture"

## Two in the air over the police station, one flying and one hovering.
func flying() -> void:
	roofs()
	var s: Dictionary = main.live.snapshot()
	var it: Dictionary
	for p in main.city.map.places: if p.kind == "police": it = p
	for i in s.people.size():
		var q: Dictionary = s.people[i]
		q.room = 0
		if i > 1: continue
		q.act = "stroll"
		q.pos = [it.rect[0] + 4.0 + i * 5.0, it.rect[1] + 6.0]
		q.high = 7.0
		q.erase("way")
	main.city.apply_snapshot(s, false)
	s.people[0].way = [s.people[0].pos, [s.people[0].pos[0] + 6.0, s.people[0].pos[1], 9.0]]
	main.city.tick_seconds = 1.0
	main.city.apply_snapshot(s, true)
	main.cam.look(Vector3(it.rect[0] + 8.0, 6.5, it.rect[1] + 6.0), 14, 0.5, 0.25)
	main.cam._fly_to = Vector3.INF
	main.city._people_scale = 1.0
	for i in 20: main.city._process(0.025)

func _tower(hour: float, reach: float, tilt: float) -> Dictionary:
	_until(hour)
	main.panel.hide()
	for p in main.city.map.places:
		if p.style != "flats" or p.floors < 4: continue
		main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, p.floors * 1.3, p.rect[1] + p.rect[3] / 2), reach, (PI if int(p.facing) == 0 else 0.0) + 0.5, tilt)
		main.cam._fly_to = Vector3.INF
		return p
	return {}

func tower_day() -> void: _tower(11.0, 46, 0.35)
func tower_night() -> void: _tower(20.5, 46, 0.35)
func tower_floor() -> void: _inside_tower(2)
func tower_ground() -> void: _inside_tower(0)

func tower_panel() -> void:
	var p := _tower(20.5, 40, 0.6)
	main.panel.show_place(int(p.id))
func tower_flat() -> void:
	var p := _tower(20.5, 40, 0.6)
	for l in main.live.w.map.lots:
		if l.get("tower", -1) == int(p.id) and l.level == 3:
			main.panel.show_place(l.id)
			break
	_play(2.0)

func _inside_tower(level: int) -> void:
	var p := _tower(20.5, 34, 0.95)
	main.city.levels[int(p.id)] = level
	main.city.open_places([int(p.id)])
	main.city.apply_snapshot(main.live.snapshot(), false)
	main.city._people_scale = 1.0

func cities() -> void: main.panel.show_cities()

func poses() -> void:
	_until(14.0)
	var s: Dictionary = main.live.snapshot()
	var acts := ["home", "stroll", "flee", "ask", "mend", "load", "haul", "holdup", "fight", "lurk", "down", "stroll"]
	for i in s.people.size():
		var q: Dictionary = s.people[i]
		if i >= acts.size():
			q.room = 0
			continue
		q.act = acts[i]
		q.room = -1
		q.hidden = acts[i] == "holdup"
		if acts[i] == "haul": q.carry = "food"
		q.pos = [90.0 + (i % 6) * 2.4, main.city.map.size[1] - 16.0 + (i / 6) * 3.2]
		q.erase("way")
	main.city.apply_snapshot(s, false)
	for q in s.people.slice(0, acts.size()):
		if q.act in ["stroll", "flee", "haul"]: q.way = [[q.pos[0], q.pos[1]], [q.pos[0], q.pos[1] + 0.8]]
		main.city._people[q.id].rotation.y = 0.0
	main.city.tick_seconds = 1.0
	main.city.apply_snapshot(s, true)
	main.cam.look(Vector3(96, 0, main.city.map.size[1] - 14.0), 13, 0.2, 0.55)
	main.cam._fly_to = Vector3.INF
	main.city._people_scale = 1.0
	for i in 25: main.city._process(0.025)
	main.caption.text = "Staged picture"
	main.caption_left = 30.0

## Staged, to look at how a car shows that it has stopped and been knocked about.
func knocked() -> void:
	_until(14.0)
	var s: Dictionary = main.live.snapshot()
	var i := 0
	for c in s.cars:
		c.dents = [0, 1, 3, 6][i % 4]
		if i == 0: main.cam.look(Vector3(c.pos[0] + 8, 0, c.pos[1]), 17, 0.9, 0.5)
		c.driver = 0 if i < 4 else -1
		c.stopped = i < 4
		if i < 4: c.pos = [s.cars[0].pos[0] + i * 5.5, s.cars[0].pos[1] + (0 if i % 2 else 2.5)]
		i += 1
	main.city.apply_snapshot(s, false)
	main.cam._fly_to = Vector3.INF
	main.caption.text = "Staged picture"
	main.caption_left = 30.0

func delivery() -> void:
	_until(8.0)
	var w = main.live.w
	for i in 4 * w.DAY:
		main.live.step_watched()
		for q in w.people:
			if q.load.is_empty() or w.map.place_of(q.pos) >= 0: continue
			main.city.apply_snapshot(main.live.snapshot(), false)
			for k in 3: main.city._process(0.05)
			main.panel.show_person(q.id)
			main.tick_view(0.0)
			main.cam.look(main.city.person_pos(q.id), 22, 0.6, 0.6)
			main.cam._fly_to = Vector3.INF
			return

func small_hours() -> void: _until(3.0)
func street() -> void:
	_until(16.0)
	main.cam.look(Vector3(66, 0, 50), 42, 0.5, 0.42)

func crime() -> void:
	await main._next_crime()
	for i in 2000:
		_step()
		var c: Dictionary = main.live.crime_now()
		if not c.is_empty() and c.step == "act" and c.crime_ev >= 0: break
	_play(3.0)

## The first power anyone uses, as the director shows it.
func power() -> void:
	main._set_auto(true)
	var copy = main.live.get_script().new()
	copy.start(main.live.w.seed_used)
	var at := -1
	while at < 0 and copy.w.tick < 30 * copy.w.DAY:
		copy.w.step()
		if not copy.w.events.is_empty() and copy.w.events[-1].kind == "power" and copy.w.events[-1].d.flaw.is_empty(): at = copy.w.tick
	copy.w.close()
	main.live.run_to(at - 4)
	main.story_time = main.live.w.events.size()
	main.city.apply_snapshot(main.live.snapshot(), false)
	for i in 400:
		_step()
		if not main.marvel.is_empty() and main.marvel.left < 2.6: break
	await create_timer(0.4).timeout

func fight() -> void:
	_meet("blow")
	for i in 60: _step()
	for i in 300:
		_step()
		if main.live.w.events[-1].kind == "blow" and main.live.w.events[-1].d.hit: break
	await create_timer(0.1).timeout

func death() -> void:
	_meet("death")
	for i in 900:
		_step()
		if not main.marvel.is_empty() and main.live.w.events[main.marvel.ev].kind == "death" and main.marvel.left < 3.0: break
	await create_timer(0.3).timeout

## Plays on in a copy to find the next event of a kind, then takes the real district to just before it.
func _meet(kind: String) -> void:
	var copy = main.live.World.new()
	copy.load_state(main.live.w.save_state())
	var from: int = copy.events.size()
	var at := -1
	while at < 0 and copy.tick < main.live.w.tick + 60 * copy.DAY:
		copy.step()
		while from < copy.events.size():
			if copy.events[from].kind == kind and at < 0: at = copy.events[from].t
			from += 1
	copy.close()
	main.live.run_to(at - 6)
	main.story_time = main.live.w.events.size()
	main.city.apply_snapshot(main.live.snapshot(), false)
	main._set_auto(true)

func why() -> void:
	var w = main.live.w
	for e in range(w.events.size() - 1, -1, -1):
		if w.events[e].kind in ["holdup", "broke_in"]:
			main.panel.show_event(e)
			break
	for i in 60: main.cam.move(0.05)
	_play(0.5)

func person() -> void:
	var w = main.live.w
	main.panel.show_person(w.plans[-1].leader)
	for i in 60:
		_step()
		main.cam.move(0.05)

func stories() -> void:
	main.live.run_to(main.live.w.tick + main.live.w.DAY * 12)
	main.panel.show_stories()

## The simulation never damages a building, so these pictures say that they are staged.
func _state(i: int) -> void:
	_until(13.0)
	main.caption.text = "Staged picture. Nothing in the simulation damages buildings yet."
	main.caption_left = 30.0
	for p in main.city.map.places:
		if p.kind == "pawnshop":
			main.city.set_damage(int(p.id), i)
			main.city.animate(3.0)
			main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, 5, p.rect[1] + p.rect[3] / 2), 58, 0.6 + (PI if int(p.facing) == 0 else 0.0), 0.5)
			break
func damaged() -> void: _state(1)
func rubble() -> void: _state(2)
func rebuilding() -> void: _state(3)

func inside() -> void:
	_until(12.5)
	main.city.open_places(main.city.map.places.map(func(p): return int(p.id)))
	main.tick_view(0.0)
	main.cam.look(Vector3(66, 0, 34), 75, 0.35, 0.95)

func newspaper() -> void:
	_until(12.5)
	for p in main.city.map.places:
		if p.kind != "newspaper": continue
		main.city.open_places([int(p.id)])
		main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2, 0.5, p.rect[1] + p.rect[3] / 2), 27, 0.35 + (PI if int(p.facing) == 0 else 0.0), 0.85)
		break

## Sets a house alight in the street and waits for the fire service.
func blaze() -> void:
	_until(14.0)
	var w = main.live.w
	var home = w.places.filter(func(l): return l.kind == "home")[1]
	var lit := 0
	var r: Array = main.city.map.places[home.id].rect
	for tx in range(int(r[0] / 2), int((r[0] + r[2]) / 2)):
		for ty in range(int(r[1] / 2), int((r[1] + r[3]) / 2)):
			if lit < 3 and w.fire.light(Vector2i(tx, ty), w.people[0].id, w.events.size() - 1): lit += 1
	print("lit ", lit)
	main.opened = [home.id]
	main._open_places()
	var from: int = w.events.size() - 1
	for i in 900:
		w.step()
		if w.people.any(func(p): return p.act.get("k", "") == "fight_fire"): break
	for i in 6: w.step()
	for e in w.events.slice(from): if e.kind.begins_with("fire") or e.kind in ["burnt", "rescued"]: print((e.t - w.events[from].t) / 12, " min: ", main.live.story.line(e))
	main.live.speed = 1.0
	main.city.apply_snapshot(main.live.snapshot(), false)
	for i in 60: main.city._process(0.05)
	print("fires ", w.fires.size(), " crew ", w.people.filter(func(p): return p.act.get("k", "") == "fight_fire").size())
	main.cam.look(Vector3(r[0] + r[2] / 2.0, 1.0, r[1] + r[3] / 2.0), 34, 0.7, 0.55)
	main.cam._fly_to = Vector3.INF
