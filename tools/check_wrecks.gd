extends SceneTree
## Has cars thrown in fights, then plays on in the view until each is repaired or taken apart, and checks that the screen follows.
## godot --headless --path . -s tools/check_wrecks.gd -- <from seed> <to seed> <days>    (with a screen and a folder as 4th: one picture of a repair)

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.city.set_process(false)
	var n := {"thrown": 0, "found": 0, "at work beside it": 0, "farthest from it, m": 0.0, "farthest in the simulation, m": 0.0, "repaired": 0, "taken apart": 0, "still lying there": 0}
	var bad := 0
	for s in range(int(a[0]), int(a[1]) + 1):
		main.open(s)
		main._set_auto(false)
		var w = main.live.w
		while w.hour() < 12.0: w.step()
		var mine := {}               # car -> what it was last
		for k in 60:
			if w.cars.filter(func(x): return not x.get("rest", []).is_empty()).size() >= 4: break
			var c: Dictionary = w.cars[w.rng.randi_range(0, w.cars.size() - 1)]
			if c.spot < 0 or c.driver >= 0 or c.owner < 0: continue
			var able: Array = w.people.filter(func(p): return p.status == "free" and p.injury < 5.0 and p.role not in ["officer", "detective"] and p.plan < 0 and p.persona < 0 and not p.act.has("car") and p.id != c.owner)
			var one = able[w.rng.randi_range(0, able.size() - 1)]
			var two = able[w.rng.randi_range(0, able.size() - 1)]
			if one == two: continue
			for p in [one, two]: w.habits.gift(p.id, "strength", 80)
			for p in [one, two]: w.stop(p)
			one.pos = w.map.spots[c.spot].kerb
			two.pos = one.pos
			for d in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5)]:
				if w.map.walkable(one.pos + d) and w.map.place_of(one.pos + d) < 0 and w.map.between(one.pos, one.pos + d).x == 0: two.pos = one.pos + d
			if two.pos == one.pos: continue
			w.brawl.start(one, two, [0], "grudge")
			w.wake = 0
			while w.fights[-1].on: w.step()
		for c in w.cars:
			if c.get("rest", []).is_empty(): continue
			if mine.size() % 2 == 0: c.state = "bent"      # throws nearly always wreck a car, and a repair has to be seen as well
			mine[c.id] = c.state
		n.thrown += mine.size()
		var end: int = w.tick + int(a[2]) * w.DAY
		while w.tick < end and not mine.is_empty():
			w.step()
			if w.tick % 60: continue
			var now: Dictionary = main.live.snapshot()
			main.city.apply_snapshot(now, true)
			main.city.tick_seconds = 1.0
			for i in 11: main.city._process(0.1)       # everybody has arrived where they are now
			for id in mine.keys():
				var c: Dictionary = w.cars[id]
				var wrong := ""
				if c.state == "scrapped":
					if main.city._cars.has(id): wrong = "is gone, and still drawn"
					n["taken apart"] += 1
					mine.erase(id)
				elif not c.get("rest", []).is_empty():
					var mid: Vector3 = main.city._cars[id].transform * BentCar.BODY
					if mid.distance_to(Vector3(c.rest[0], c.rest[1], c.rest[2])) > 0.05: wrong = "is not drawn where it lies: %.2f m off, state %s, held %s" % [mid.distance_to(Vector3(c.rest[0], c.rest[1], c.rest[2])), c.state, main.city._cars[id].held]
					var at_it: Array = w.people.filter(func(p): return p.act.get("k", "") == "mend_car" and p.act.of == id and p.path.is_empty())
					if not at_it.is_empty():
						n["at work beside it"] += 1
						var gap: float = Vector2(main.city.person_pos(at_it[0].id).x - mid.x, main.city.person_pos(at_it[0].id).z - mid.z).length()
						n["farthest from it, m"] = snappedf(maxf(n["farthest from it, m"], gap), 0.1)
						var real: float = w.map.apart(at_it[0].pos, c.pos) * 2.0
						n["farthest in the simulation, m"] = snappedf(maxf(n["farthest in the simulation, m"], real), 0.1)
						if absf(gap - real) > 4.0: wrong = "is being worked on from %.1f m away. In the simulation it is %.1f" % [gap, real]
						if a.size() > 3 and n["at work beside it"] == 3:
							main.cam.look(mid, 13.0, 0.6, 0.7)
							main.panel.show_person(at_it[0].id)
							for i in 6: await process_frame
							root.get_texture().get_image().save_png(a[3] + "/mend_car.png")
				else:
					var node: Car = main.city._cars[id]
					var at: Array = now.cars.filter(func(q): return q.id == id)[0].pos      # a parked car stands on two tiles
					if c.driver < 0 and Vector2(node.position.x - at[0], node.position.z - at[1]).length() > 0.3: wrong = "is repaired, and drawn %.1f m from where it stands" % Vector2(node.position.x - at[0], node.position.z - at[1]).length()
					if c.driver < 0 and node.transform.basis.y.y < 0.99: wrong = "is repaired, and still lies crooked"
					n.repaired += 1
					mine.erase(id)
				if wrong != "":
					bad += 1
					print("seed %d: car %d %s" % [s, id, wrong])
		n.found += w.events.filter(func(e): return e.kind == "finds_car").size()
		n["still lying there"] += mine.size()
	print(n, ", ", bad, " wrong")
	quit(1 if bad else 0)
