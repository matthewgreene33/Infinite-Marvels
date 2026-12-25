extends SceneTree
## Plays fights in the city view with no graphics and checks that what is shown is what the simulation decided:
## every blow, move and ending once and in order, and everybody left standing where the simulation has them.
## godot --headless --path . -s tools/check_fights.gd -- <from seed> <to seed> <days> [strength of everybody]

var bad := 0
var fights := 0
var shown := 0
var cuts := 0            # how often the camera jumps during a fight
var jolt := 0.0          # the most it changes speed between two frames, in m/s, cuts left out
var seconds := 0.0
var beats := 0

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	for s in range(int(a[0]), int(a[1]) + 1): await _city(s, int(a[2]))
	print("%d fights, %d events shown, %d problems" % [fights, shown, bad])
	print("camera: %d cuts, roughest change of speed %.2f m/s in a frame. %.2f seconds to show each second" % [cuts, jolt, seconds / maxi(beats, 1)])
	quit(1 if bad else 0)

func _wrong(s: int, f: Dictionary, what: String) -> void:
	bad += 1
	print("seed %d fight %d: %s" % [s, f.id, what])

func _city(s: int, days: int) -> void:
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)    # after _ready, which turns it back on
	main.cam.set_process(false)
	main.open(s)
	var w = main.live.w
	var a := OS.get_cmdline_user_args()
	if a.size() > 3:
		for p in w.people: w.powers.state.strong[p.id] = float(a[3])
	var seen := 0
	while w.tick < days * w.DAY:
		w.step()
		if w.fights.size() == seen: continue
		seen = w.fights.size()
		var f: Dictionary = w.fights[-1]
		if not f.on: continue
		main.story_time = w.events.size()
		main.city.apply_snapshot(main.live.snapshot(), false)
		main._set_auto(true)
		main.live.speed = 1.0
		main._look_for_fight()
		if main.ring == null:
			_wrong(s, f, "is not shown")
			continue
		fights += 1
		var ring = main.ring
		var log: Array = []
		var spots := {}
		var eye: Vector3 = main.cam.position
		var moved := Vector3.INF
		for i in 24 * 300:
			if main.ring == null: break
			main.tick_view(1.0 / 24.0)
			main.cam.move(1.0 / 24.0)
			if main.ring:
				seconds += 1.0 / 24.0
				var now: Vector3 = main.cam.position - eye
				if now.length() > 0.9:
					cuts += 1
					moved = Vector3.INF
				else:
					if moved != Vector3.INF: jolt = maxf(jolt, (now - moved).length() * 24.0)
					moved = now
				eye = main.cam.position
			if main.ring:
				log = ring.log
				for id in [f.a, f.b]: spots[id] = [ring.cast[id].middle(), ring.cast[id].ragdoll, ring._tile(ring._at[id])]
			if i % 40 == 0: await process_frame
		if main.ring:
			_wrong(s, f, "never ends on screen")
			main._stop_fight()
		beats += f.beat
		var want: Array = w.events.filter(func(e): return e.id > f.start and (e.kind == "fight" and e.who == [f.a, f.b] and e.id <= log.max() or f.start in e.causes and e.kind in ["blow", "fight_move", "bystander", "broken_up", "car_thrown", "car_lands"] or e.kind == "car_hit" and e.who[1] in [f.a, f.b] and f.start in e.causes)).map(func(e): return e.id)
		var got := log.duplicate()
		shown += got.size()
		got.sort()
		if got != want: _wrong(s, f, "shows %s but %s happened" % [got, want])
		for b in w.smashed:
			var there: Array = main.city._holes.get(b.place, []) if b.n < 0 else main.city._wrecks.get(b.place, [])
			if (main.live.over_ground(b.at) if b.n < 0 else [b.room, b.n]) not in there: _wrong(s, f, "the broken %s is not shown" % b.what)
		if log.any(func(id): return w.events[id].kind == "fight" and w.events[id].d.how != "fled"):
			for id in spots:
				var off: Vector3 = spots[id][0] - spots[id][2]
				off.y = 0.0
				# Somebody thrown lies on the very spot the blow says, which can be up against a wall.
				var thrown: Array = w.events.filter(func(e): return e.id > f.start and e.kind == "blow" and e.who[1] == id and e.d.has("stop"))
				if not thrown.is_empty() and Vector2(spots[id][0].x - thrown[-1].d.stop[0], spots[id][0].z - thrown[-1].d.stop[1]).length() < 0.6: continue
				if off.length() > 2.9: _wrong(s, f, "%s ends %.1f m from where they are (%s)" % [w.people[id].name, off.length(), w.events[log[-1]].d.how])
	main.queue_free()
	await process_frame
