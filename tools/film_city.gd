extends SceneTree
## Films a live fight in the running city: its residents, parked cars and buildings are all in it.
## godot --path . --write-movie out.avi --fixed-fps 30 -s tools/film_city.gd -- <fight seed> [seconds]

const SIDES := [["Blur", "blue", {"speed": 100.0, "strength": 35.0, "skill": 0.85, "build": "slim"}],
	["Goliath", "blue", {"strength": 100.0, "size": 2.5, "skill": 0.55, "build": "heavy", "tough": 1.25}],
	["Bulwark", "blue", {"strength": 100.0, "skill": 0.75, "build": "heavy"}],
	["Wyrm", "red", {"flight": 60.0, "strength": 100.0, "fire": 100.0, "dragon": true, "size": 1.45, "skill": 0.85, "build": "heavy", "tough": 0.6}],
	["Anvil", "red", {"strength": 100.0, "metal": true, "skill": 0.8, "tough": 0.65}],
	["Pulse", "red", {"blast": 100.0, "strength": 65.0, "skill": 0.85, "build": "slim", "tough": 0.75}]]


const DUEL := [["Blur", "blue", {"speed": 100.0, "skill": 0.9, "build": "slim", "tough": 1.2}],
	["Titan", "red", {"strength": 100.0, "skill": 0.75, "build": "heavy", "tough": 1.15}]]
const OBSCURE := [["Bramble", "blue", {"spikes": 100.0, "skill": 0.8, "build": "medium", "tough": 0.95}],
	["Lash", "red", {"stretch": 100.0, "skill": 0.8, "build": "slim", "tough": 0.85}]]
const SUPER := [["Bramble", "blue", {"spikes": 100.0, "skill": 0.85, "build": "medium", "tough": 0.55}],
	["Lash", "red", {"stretch": 100.0, "strength": 100.0, "skill": 0.8, "build": "slim", "tough": 1.0}]]
const SKY := [["Cinder", "blue", {"flight": 80.0, "fire": 100.0, "skill": 0.85, "build": "slim", "tough": 0.35}],
	["Lash", "red", {"stretch": 100.0, "strength": 100.0, "skill": 0.8, "build": "slim", "tough": 1.0}]]
const SIZE := "medium"
const HOUR := 17.1


static func metres(tile: Vector2i) -> Vector3: return Vector3(tile.x * 2 + 1, 0, tile.y * 2 + 1)


static func car_at(w, c: Dictionary) -> Vector3:
	if c.spot >= 0: return car_middle(w, c)
	var p := metres(c.pos)
	p.y = LiveArena.CAR.y
	return p


## Where to have it: open street with walls close by, cars about and people about.
static func spot(w) -> Vector3:
	var arena := LiveArena.new(1, w.map)
	var cars = w.cars.filter(func(c): return c.get("kind", "car") == "car" and (c.spot >= 0 or c.driver >= 0))
	var free = w.people.filter(func(q): return q.status == "free" and w.map.level(q.pos) == 0)
	var best := Vector3.ZERO
	var top := -INF
	for x in range(8, w.map.W - 8, 2):
		for y in range(8, w.map.deep - 8, 2):
			var at := metres(Vector2i(x, y))
			var clear := true
			for dx in range(-6, 7, 2):
				for dz in range(-4, 5, 2):
					if arena.wall(at.x + dx, at.z + dz) > 0.0: clear = false
			if not clear: continue
			var walls := 0
			for dx in range(-16, 17, 2):
				for dz in range(-14, 15, 2):
					if arena.wall(at.x + dx, at.z + dz) > 0.0: walls += 1
			var n: int = cars.filter(func(c): return car_at(w, c).distance_to(at) < 22.0).size()
			var people: int = free.filter(func(q): return metres(q.pos).distance_to(at) < 32.0).size()
			var score := mini(n, 6) * 6.0 + mini(people, 20) * 7.0 + minf(walls, 60) * 0.4
			if score > top:
				top = score
				best = at
	return best


static func car_middle(w, c: Dictionary) -> Vector3:
	var s: Dictionary = w.map.spots[c.spot]
	return Vector3((s.tile.x + s.tile2.x) + 1.0, LiveArena.CAR.y, (s.tile.y + s.tile2.y) + 1.0)


## The fight, the cars and the people around it, all taken from the city as it is at this moment. [arena, middle]
static func stage(w, seed_: int) -> Array:
	var middle := spot(w)
	var arena := LiveArena.new(seed_, w.map)
	arena.city = w
	var drivers := []
	for c in w.cars:
		if (c.spot < 0 and c.driver < 0) or c.get("kind", "car") != "car": continue
		var at := car_at(w, c)
		if at.distance_to(middle) > 45.0: continue
		var yaw: float
		if c.spot >= 0:
			var s: Dictionary = w.map.spots[c.spot]
			yaw = atan2(-float(s.tile2.y - s.tile.y), float(s.tile2.x - s.tile.x))
		else: yaw = (1 - c.heading) * PI / 2.0
		if c.driver >= 0:          # they pull up, get out and run
			var driver = w.people[c.driver]
			driver.pos = c.pos
			drivers.append(c.driver)
			c.driver = -1
			c.spot = -1
			c.way = []
			c.stopped = false
			var turn := Quaternion(Vector3.UP, yaw)
			c.rest = [at.x, at.y, at.z, turn.x, turn.y, turn.z, turn.w]
		arena.cars.append({"id": arena.cars.size(), "car": c.id, "pos": at, "from": at, "yaw": yaw, "roll": 0.0, "vel": Vector3.ZERO, "spin": 0.0, "state": "parked", "by": 0, "hit": [], "dents": 0, "bends": c.get("bends", []).duplicate(true), "moved": false, "was": at})
	var sides: Array = SKY if OS.get_environment("DUEL") == "4" else SUPER if OS.get_environment("DUEL") == "3" else OBSCURE if OS.get_environment("DUEL") == "2" else DUEL if OS.get_environment("DUEL") != "" else SIDES
	for i in sides.size():
		var d: Dictionary = sides[i][2].duplicate()
		d.name = sides[i][0]
		d.coat = sides[i][1]
		d.team = 0 if sides[i][1] == "blue" else 1
		var at := middle + Vector3(-7.0 if d.team == 0 else 7.0, 0, 0.0 if sides.size() == 2 else (i % 3 - 1) * 4.0)
		while arena.wall(at.x, at.z) > 0.0 and at.distance_to(middle) > 1.0: at = at.move_toward(middle, 1.0)
		arena.add(d, at).face = PI / 2 if d.team == 0 else -PI / 2
	gather(w, arena, middle)
	return [arena, middle]


## Everybody near, at home or in the street, is part of what happens to it. Called again as people come by.
static func gather(w, arena, middle: Vector3) -> Array:
	var added := []
	var have := {}
	for p in arena.folk: have[p.id] = true
	for p in w.people:
		if have.has(p.id) or p.status != "free" or w.map.level(p.pos) != 0 or p.car >= 0 and w.cars[p.car].driver == p.id: continue          # (owning a car is not being in it)
		var at := metres(p.pos)
		# Wherever the fight has got to by now, not only where it began.
		if at.distance_to(middle) < 30.0 or arena.fighters.any(func(f): return f.pos.distance_to(at) < 26.0):
			arena.add_folk(p.id, at)
			added.append(p.id)
	return added


## What the fight did is written into the city, and stays.
static func settle(w, arena) -> void:
	for c: Dictionary in arena.cars:
		if c.dents == 0 and c.pos.distance_to(c.was) < 0.5: continue
		var car: Dictionary = w.cars[c.car]
		var turn := Quaternion(Vector3.UP, c.yaw) * Quaternion(Vector3.RIGHT, c.roll)
		car.spot = -1
		car.driver = -1
		car.way = []
		car.rest = [c.pos.x, maxf(c.pos.y, LiveArena.CAR.y), c.pos.z, turn.x, turn.y, turn.z, turn.w]
		car.pos = Vector2i(floori(c.pos.x / 2.0), floori(c.pos.z / 2.0))
		car.bends = c.bends
		car.dents += c.dents
		car.state = "wrecked" if c.dents >= 4 or c.get("blown", false) else "bent"
		if c.get("blown", false): car.color = "black"
	for p: Dictionary in arena.folk:
		var person = w.people[p.id]
		var tile := Vector2i(floori(p.pos.x / 2.0), floori(p.pos.z / 2.0))
		if w.map.walkable(tile): person.pos = tile
		person.injury = minf(90.0, person.injury + p.hurt)


func _init() -> void: _go.call_deferred()


var main: Node3D


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.cam.set_process(false)
	main.open(3, SIZE)
	var w = main.live.w
	while w.hour() < HOUR: w.step()
	main.clock.get_parent().visible = false          # the film has its own captions
	main._set_auto(false)
	var made := stage(w, int(a[0]))
	var arena: LiveArena = made[0]
	main.city.apply_snapshot(main.live.snapshot(), false)
	var view := LiveFight.new()
	root.add_child(view)
	view.begin(main, arena)
	print("fighting at ", made[1], " with ", arena.folk.size(), " residents and ", arena.cars.size(), " cars")
	var longest: float = float(a[1]) if a.size() > 1 else 90.0
	var check := OS.get_environment("CHECK") != ""
	var tail := OS.get_environment("TAIL") != ""
	var stills := OS.get_environment("STILLS")          # a folder: draw and keep one frame in every 45
	if stills != "": RenderingServer.render_loop_enabled = false
	var frames := 0
	while arena.t < longest and (arena.over < 0.0 or arena.t < arena.over + 2.5):
		frames += 1
		if stills != "": RenderingServer.render_loop_enabled = frames % 45 >= 42
		main.live.speed = 0.2          # the rest of the city goes about its day, at the pace of the clock
		if main.live.advance(LiveArena.DT) > 0: main.city.apply_snapshot(main.live.snapshot(), true)
		main.city.follow_camera(main.cam)
		var known: int = arena.events.size()
		if int(arena.t / LiveArena.DT) % 10 == 0: view.welcome(gather(w, arena, made[1]))
		view.tick()
		if check:
			for e in arena.events.slice(known):
				if e.kind == "hit": print("GAP %.2f %s %s" % [view.gap(e), e.move, arena.fighters[e.a].name])
		main.cam.move(LiveArena.DT)
		if not tail: await process_frame          # to film only the look round afterwards
		if stills != "" and frames % 45 == 44:          # a frame that is being drawn, or the wait never ends
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/s%03d.png" % [stills, frames / 45 + 1])
	settle(w, arena)
	view.done()
	main.live.speed = 0.0
	main.city.apply_snapshot(main.live.snapshot(), false)
	if stills != "": quit()
	for i in 150:          # a look at what is left
		view.after(i / 150.0)
		await process_frame
	var n := {}
	for e in arena.events: n[e.kind] = n.get(e.kind, 0) + 1
	print("ran ", arena.t, " over ", arena.over, " ", n)
	quit()
