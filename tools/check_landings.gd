extends SceneTree
## Starts fights with people who can fly, and checks that nobody who is knocked limp ever lies still on empty air.
## godot --headless --path . -s tools/check_landings.gd -- <from seed> <to seed> [power strength power strength]

const FPS := 30.0
const STILL := 0.2       # seconds somebody may take to settle
const PAIRS := [["flight", 50, "flight", 50], ["flight", 85, "strength", 45], ["flight", 60, "force_blast", 60]]

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var pairs: Array = [[a[2], int(a[3]), a[4], int(a[5])]] if a.size() > 5 else PAIRS
	var bad := 0
	var limp := 0
	var fell := 0
	for s in range(int(a[0]), int(a[1]) + 1):
		for pair: Array in pairs:
			var main: Node3D = load("res://view/main.tscn").instantiate()
			root.add_child(main)
			main.set_process(false)
			main.cam.set_process(false)
			main.open(s, "small")
			var w = main.live.w
			w.run_days(1)
			while w.hour() < 12.0: w.step()
			var able: Array = w.people.filter(func(p): return p.status == "free" and p.injury < 5.0 and p.role not in ["officer", "detective"] and p.plan < 0 and p.persona < 0)
			var one = able[0]
			var two = able[1]
			for p in [one, two]:
				w.stop(p)
				p.energy = 90.0
			one.pos = w.places[w.first_of("grocery")].front
			two.pos = one.pos
			for d in range(4, 0, -1):
				if w.map.walkable(one.pos + Vector2i(d, 0)):
					two.pos = one.pos + Vector2i(d, 0)
					break
			var gift: int = w.habits.gift(one.id, pair[0], pair[1])
			w.habits.gift(two.id, pair[2], pair[3])
			w.brawl.start(one, two, [gift], "grudge")
			main.story_time = w.events.size()
			main.city.apply_snapshot(main.live.snapshot(), false)
			main._set_auto(true)
			main.live.speed = 1.0
			main._look_for_fight()
			var ring = main.ring
			var still := {}
			var before := {}
			var told := {}
			for i in int(FPS * 240):
				if ring == null or main.ring != ring: break
				main.tick_view(1.0 / FPS)
				main.cam.move(1.0 / FPS)
				if i % 40 == 0: await process_frame
				if main.ring != ring: break
				for id in ring.cast:
					var g = ring.cast[id]
					if not g.ragdoll:
						still.erase(id)
						before.erase(id)
						told.erase(id)
						continue
					var low := INF
					for p in g.pts: low = minf(low, p.y)
					if not before.has(id): limp += 1
					elif low < before[id] - 0.05: fell += 1
					# Done flying and not going down any more, with nothing under them.
					var gap: float = low - 0.17 - _under(main, g.middle())
					still[id] = still.get(id, 0.0) + 1.0 / FPS if before.has(id) and not ring._flights.has(id) and absf(low - before[id]) < 0.02 and gap > 0.5 else 0.0
					before[id] = low
					if still[id] > STILL and not told.has(id):
						told[id] = true
						bad += 1
						print("seed %d %s: %s lies %.1f m up in the air. %s" % [s, pair, w.people[id].name, gap, ring.showing.get("d", {})])
			if ring:
				for t in ring.touches:
					if t[2] and t[1] > 0.1:
						bad += 1
						print("seed %d %s: a %s lands from %.1f m away" % [s, pair, t[0], t[1]])
			if main.ring: main._stop_fight()
			main.queue_free()
			await process_frame
	print("%d went limp, %d frames of falling, %d wrong" % [limp, fell, bad])
	quit(1 if bad or limp == 0 else 0)


## The roof, the upper floor or the street under this spot, in metres.
func _under(main: Node3D, at: Vector3) -> float:
	var map = main.live.w.map
	var place: int = map.place_of(Vector2i(floori(at.x / 2.0), floori(at.z / 2.0)))
	if place < 0: return 0.0
	var top: float = map.roof_height(place, at.x, at.z)
	if at.y > top - 0.3: return top
	return floorf(maxf(at.y - 0.17, 0.0) / 3.2) * 3.2
