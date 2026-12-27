extends SceneTree
## Starts fights between ordinary people and measures the air between them at the instant each blow lands.
## godot --headless --path . -s tools/check_touch.gd -- <from seed> <to seed> <fights in each> [power strength, given to one of them] [power strength, to the other]
## Also checks that every blow and move is shown once and that nobody ends up far from where the simulation has them.

const FPS := 30.0

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(q): return q != "--tall")
	var tall := "--tall" in OS.get_cmdline_user_args()      # only fights upstairs, in apartment buildings
	var off := 0.0
	var deepest := 0.0
	var through := 0
	var frames := 0
	var hits := {}       # move -> gaps
	var misses := {}
	var bad := 0
	for s in range(int(a[0]), int(a[1]) + 1):
		var main: Node3D = load("res://view/main.tscn").instantiate()
		root.add_child(main)
		main.set_process(false)
		main.cam.set_process(false)
		main.open(s, "medium" if tall else "small")
		var w = main.live.w
		for n in int(a[2]):
			var able: Array = w.people.filter(func(p): return p.status == "free" and p.injury < 5.0 and p.role not in ["officer", "detective"] and p.plan < 0 and w.map.walkable(p.pos))
			if able.size() < 2: break
			var one = able[w.rng.randi_range(0, able.size() - 1)]
			if tall: able = able.filter(func(p): return w.map.level(p.pos) > 0)
			if able.is_empty(): break
			var two = able[w.rng.randi_range(0, able.size() - 1)]
			if one == two: continue
			w.stop(one)
			w.stop(two)
			one.pos = two.pos
			for d in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(1, 0), Vector2i(0, 1)]:
				if w.map.walkable(two.pos + d) and w.map.room_of(two.pos + d) == w.map.room_of(two.pos): one.pos = two.pos + d
			if a.size() > 4: w.habits.gift(one.id, a[3], int(a[4]))
			if a.size() > 6: w.habits.gift(two.id, a[5], int(a[6]))
			w.brawl.start(one, two, [0], "grudge")
			main.story_time = w.events.size()
			main.city.apply_snapshot(main.live.snapshot(), false)
			main._set_auto(true)
			main.live.speed = 1.0
			main._look_for_fight()
			if main.ring == null: continue
			var got: Array = main.ring.touches
			var ring = main.ring
			var log: Array = ring.log
			var off_by := {}
			for i in int(FPS * 200):
				if tall and main.ring:
					for id in [ring.f.a, ring.f.b]: off = maxf(off, absf(ring.cast[id].root.y - ring._spot(id).y) if not ring.cast[id].ragdoll else 0.0)
				if main.ring == null: break
				if main.ring: ring.overlap = 0.0
				main.tick_view(1.0 / FPS)
				if main.ring:
					frames += 1
					deepest = maxf(deepest, ring.overlap)
					through += int(ring.overlap > 0.03)
				main.cam.move(1.0 / FPS)
				if main.ring:
					for id in [ring.f.a, ring.f.b]: off_by[id] = Vector2(ring.cast[id].middle().x - ring._tile(ring._at[id]).x, ring.cast[id].middle().z - ring._tile(ring._at[id]).z).length()
				if i % 40 == 0: await process_frame
			if is_instance_valid(ring) and not ring.worst_of.is_empty(): print("  limbs still in: ", ring.worst_of)
			var f: Dictionary = main.ring.f if main.ring else {}
			if not f.is_empty():
				bad += 1
				print("never ends on screen")
			main._stop_fight() if main.ring else null
			f = w.fights[-1]
			var want: Array = w.events.filter(func(e): return f.start in e.causes and e.kind in ["blow", "fight_move", "bystander", "broken_up", "car_thrown", "car_lands"]).map(func(e): return e.id)
			var missing: Array = want.filter(func(id): return id not in log)
			var twice: Array = log.filter(func(id): return log.count(id) > 1)
			if not missing.is_empty() or not twice.is_empty():
				bad += 1
				print("seed %d fight %d: never shown %s, shown twice %s" % [s, n, missing.map(func(id): return w.events[id].d.get("move", w.events[id].kind)), twice])
			for k in off_by:
				if off_by[k] > 2.9:
					bad += 1
					print("seed %d fight %d: somebody ends %.1f m from where they are, last blow %s" % [s, n, off_by[k], w.events[f.last].d.get("move", w.events[f.last].kind)])
			for t in got:
				var to: Dictionary = hits if t[2] else misses
				to[t[0]] = to.get(t[0], []) + [t[1]]
				if t[2] and t[1] > 0.0 or not t[2] and t[1] <= 0.0:
					bad += 1
					print("touch wrong: ", t)
		main.queue_free()
		await process_frame
	print("overlap: deepest %.3f m, %d of %d frames over 3 cm" % [deepest, through, frames])
	for q in [["lands", hits], ["misses", misses]]:
		for move in q[1]:
			var g: Array = q[1][move]
			g.sort()
			print("%s %s: %d, middle %.2f m, widest %.2f m, narrowest %.2f m, apart %d" % [move, q[0], g.size(), g[g.size() / 2], g[-1], g[0], g.filter(func(x): return x > 0.03).size()])
	if tall:
		print("furthest anybody was from the height of their floor: %.2f m" % off)
		if off > 3.4: bad += 1
	print("%d wrong" % bad)
	quit(1 if bad else 0)
