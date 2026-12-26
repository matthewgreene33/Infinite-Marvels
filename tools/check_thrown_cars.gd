extends SceneTree
## Sets two people with powers down beside parked cars, lets them fight, and checks every car that gets thrown.
## godot --headless --path . -s tools/check_thrown_cars.gd -- <from seed> <to seed> <power> <strength> <power> <strength> [tell]

const World := preload("res://sim/world.gd")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := {"fights": 0, "thrown": 0, "hit": 0, "others hit": 0, "walls": 0, "round posts": 0, "people into posts": 0, "cars hit": 0, "wrecked": 0, "deaths": 0, "slowest ms": 0}
	var bad := 0
	for s in range(int(a[0]), int(a[1]) + 1):
		var w = World.new()
		w.start(s)
		while w.hour() < 12.0: w.step()
		for k in 5:
			var c: Dictionary = w.cars[w.rng.randi_range(0, w.cars.size() - 1)]
			if c.spot < 0 or c.driver >= 0: continue
			var at: Vector2i = w.map.spots[c.spot].kerb
			var able: Array = w.people.filter(func(p): return p.status == "free" and p.injury < 5.0 and p.role not in ["officer", "detective"] and p.plan < 0 and p.persona < 0 and p.age >= 18 and not p.act.has("car"))
			var one = able[w.rng.randi_range(0, able.size() - 1)]
			var two = able[w.rng.randi_range(0, able.size() - 1)]
			if one == two: continue
			w.habits.gift(one.id, a[2], int(a[3]))
			w.habits.gift(two.id, a[4], int(a[5]))
			for p in [one, two]: w.stop(p)
			one.pos = at
			for d in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5)]:
				if w.map.inside(at + d) and w.map.walkable(at + d) and w.map.place_of(at + d) < 0 and w.map.between(at, at + d).x == 0: two.pos = at + d
			var from: int = w.events.size()
			w.brawl.start(one, two, [0], "grudge")
			w.wake = 0
			n.fights += 1
			var copy = null
			while w.fights[-1].on:
				if copy == null and w.fights[-1].beat >= 5:
					copy = World.new()
					copy.load_state(w.save_state())
				var t := Time.get_ticks_msec()
				w.step()
				n["slowest ms"] = maxi(n["slowest ms"], Time.get_ticks_msec() - t)
			if copy:
				while copy.tick < w.tick: copy.step()
				if hash(copy.save_state()) != hash(w.save_state()):
					bad += 1
					print("seed %d: a save made in the middle played out differently" % s)
				copy.close()
			var story = load("res://sim/story.gd").new(w)
			for e in w.events.slice(from):
				if a.size() > 6 and e.kind in ["blow", "car_thrown", "car_lands", "smashed", "fight", "bystander", "death"]: print("   ", story.line(e))
				if e.kind == "car_lands": n["hit" if e.who[0] in [one.id, two.id] else "others hit"] += 1
				if e.kind == "car_lands" and w.thrown.under(Vector2i(e.d.to[0], e.d.to[1]), w.cars[e.d.car]) and w.cars[e.d.car].ev == e.causes[0]:
					bad += 1
					print("seed %d: %s ends up inside the car that hit them" % [s, w.people[e.who[0]].name])
				if e.kind == "death": n.deaths += 1
				if e.kind == "car_thrown": n[e.d.counter if e.d.counter != "" else "dodge " + e.d.dodge] = n.get(e.d.counter if e.d.counter != "" else "dodge " + e.d.dodge, 0) + 1
				if e.kind == "blow" and e.d.get("into", "") in ["tree", "lamp post"]: n["people into posts"] += 1
				if e.kind == "blow" and e.d.has("stop"):
					var end := Vector2(e.d.stop[0], e.d.stop[1])
					for q in w.posts.near(Vector2i((end / w.TILE_METRES).floor())):
						if end.distance_to(Vector2(q[0], q[1])) < q[2] + 0.1:
							bad += 1
							print("seed %d: somebody comes to rest inside a %s" % [s, q[4]])
				if e.kind != "car_thrown": continue
				n["round posts"] += int(e.d.has("posts"))
				var worst := 0.0
				for q in e.d.path: worst = maxf(worst, _inside(w, q))
				if worst > 0.35:
					bad += 1
					print("seed %d: the car goes %.2f m into a tree or lamp post" % [s, worst])
				var last: Array = e.d.path[-1]
				var far := Vector2(last[0] - e.d.path[0][0], last[2] - e.d.path[0][2]).length()
				n.thrown += 1
				n.walls += e.d.broke.size()
				n["cars hit"] += e.d.cars.size()
				n.wrecked += int(e.d.state == "wrecked")
				if a.size() > 6: print("    %.1f m/s, %.1f m, %.1f s, ends on its %s, %d bends, %s" % [e.d.speed, far, e.d.seconds, e.d.lies, e.d.bends.size(), e.d.state])
				if is_nan(last[0]) or last[1] < 0.1 or last[1] > 6.0 or far > 90.0 or e.d.seconds >= 9.9:
					bad += 1
					print("seed %d: that car did something no car does: %s after %.1f m and %.1f s" % [s, last, far, e.d.seconds])
		w.close()
	print(n)
	print("%d wrong" % bad)
	quit(1 if bad else 0)


## How deep the nearest trunk is inside the side of a car that lies like this.
func _inside(w, q: Array) -> float:
	var deep := 0.0
	var at := Vector3(q[0], q[1], q[2])
	var back := Quaternion(q[3], q[4], q[5], q[6]).normalized().inverse()
	for p in w.thrown._posts(w.thrown._tile(at)):
		for k in 14:
			var high := 0.1 + k * 0.25
			var on: Vector3 = back * (Vector3(p[0], high, p[1]) - at)
			if high > p[3] or on.y < -0.3 or on.y > 0.25: continue
			deep = maxf(deep, minf(2.1 - absf(on.x), 0.9 - absf(on.z)))
	return deep
