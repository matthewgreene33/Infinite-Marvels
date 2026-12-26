extends SceneTree
## Fights with pistols, drawn: every bullet that counts has to go into the body on screen, and every one that
## does not has to pass clear of it. Arguments: first seed, last seed, fights each.
const FPS := 30.0

func _init() -> void: _run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 1
	var last := int(args[1]) if args.size() > 1 else 3
	var each := int(args[2]) if args.size() > 2 else 4
	var hits := 0
	var misses := 0
	var wrong := 0
	var tight := INF
	for s in range(first, last + 1):
		var main: Node3D = load("res://view/main.tscn").instantiate()
		root.add_child(main)
		main.set_process(false)
		main.cam.set_process(false)
		main.open(s, "small")
		var w = main.live.w
		for n in each:
			var able: Array = w.people.filter(func(p): return p.status == "free" and p.injury < 5.0 and p.plan < 0 and w.map.walkable(p.pos))
			if able.size() < 2: break
			var one = able[w.rng.randi_range(0, able.size() - 1)]
			var two = able[w.rng.randi_range(0, able.size() - 1)]
			if one == two: continue
			w.stop(one)
			w.stop(two)
			one.pos = two.pos
			for d in [Vector2i(5, 0), Vector2i(0, 5), Vector2i(-4, 0), Vector2i(0, -4), Vector2i(3, 0), Vector2i(0, 3), Vector2i(2, 0)]:
				if w.map.walkable(two.pos + d) and w.map.room_of(two.pos + d) == w.map.room_of(two.pos): one.pos = two.pos + d
			one.temper = 1.0
			one.honesty = 0.0
			var gun: Dictionary = w.new_item("pistol", ["p", one.id], one.id, -1)
			gun.charge = 12
			w.brawl.start(one, two, [0], "grudge", {}, w.items.find(gun))
			main.story_time = w.events.size()
			main.city.apply_snapshot(main.live.snapshot(), false)
			main._set_auto(true)
			main.live.speed = 1.0
			main._look_for_fight()
			if main.ring == null: continue
			var seen := 0
			for i in int(FPS * 120):
				if main.ring == null: break
				main.tick_view(1.0 / FPS)
				if main.ring and not main.ring.last_shot.is_empty() and main.ring.last_shot.n != seen:
					var shot: Dictionary = main.ring.last_shot
					seen = shot.n
					if shot.hit: hits += 1
					else:
						misses += 1
						tight = minf(tight, shot.air)
					if shot.hit != (shot.air <= 0.0):
						wrong += 1
						print("shot wrong: seed %d fight %d, hit %s, air %.2f m" % [s, n, shot.hit, shot.air])
				main.cam.move(1.0 / FPS)
				if i % 40 == 0: await process_frame
			main._stop_fight() if main.ring else null
		main.queue_free()
		await process_frame
	print("%d hits, %d misses (closest %.2f m clear), %d wrong" % [hits, misses, tight, wrong])
	quit()
