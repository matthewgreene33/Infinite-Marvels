extends SceneTree
## Plays the city in the view and checks that every car stands, drives, breaks and is mended on screen as in the simulation.
## godot --headless --path . -s tools/check_cars.gd -- <first seed> <count> <days>

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.city.set_process(false)
	var bad := 0
	var seen := {"driving": 0, "broken": 0, "parked": 0, "mended": 0}
	for s in range(int(a[0]), int(a[0]) + int(a[1])):
		main.open(s)
		main._set_auto(false)
		var w = main.live.w
		var was := {}
		while w.tick < int(a[2]) * w.DAY:
			var on_road: bool = w.cars.any(func(c): return c.driver >= 0)
			var before := {}
			for c in w.cars: before[c.id] = c.driver >= 0
			if on_road: main.live._step_watched()
			else:
				w.step()
				main.live._way.clear()
				if w.tick % 60 != 0 and not w.cars.any(func(c): return c.driver >= 0): continue
			var q: Dictionary = main.live.snapshot()
			main.city.tick_seconds = 1.0
			main.city.apply_snapshot(q, on_road)
			for i in 11: main.city._process(0.1)
			for c in q.cars:
				var node: Car = main.city._cars[c.id]
				var off := Vector2(node.position.x, node.position.z).distance_to(Vector2(c.pos[0], c.pos[1]))
				var wrong := ""
				if off > 0.3: wrong = "is %.1f m from where it should be" % off
				if (node._smoke.size() > 0) != (c.state == "broken"): wrong = "smokes or not, against the simulation"
				if c.driver >= 0:
					seen.driving += 1
					var t: int = w.map.tile(Vector2i(int(c.pos[0] / 2), int(c.pos[1] / 2)))
					if not t in [5, 6]: wrong = "drives off the road, over tile kind %d" % t
					if main.city._people.has(c.driver) and main.city._people[c.driver].visible: wrong = "shows its driver walking"
				elif c.state == "broken": seen.broken += 1
				else: seen.parked += 1
				if was.get(c.id, "fine") != "fine" and c.state == "fine": seen.mended += 1
				was[c.id] = c.state
				if wrong != "":
					bad += 1
					if bad < 8: print("seed %d day %d car %d %s" % [s, w.day() + 1, c.id, wrong])
	print("%s, %d wrong" % [seen, bad])
	quit(1 if bad else 0)
