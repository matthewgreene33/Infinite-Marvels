extends SceneTree
## Plays the city as it is watched and counts figures drawn inside a wall, or stepping through one.
##   godot --headless --path . -s tools/check_walkers.gd -- [seed] [size] [ticks a second] [seconds on screen]
var main: Node3D

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.open(int(a[0]) if a.size() > 0 else 12, a[1] if a.size() > 1 else "small")
	main.city.set_process(false)
	main.cam.set_process(false)
	var speed := float(a[2]) if a.size() > 2 else 2.0
	var w = main.live.w
	main._set_auto(false)
	var last := {}
	var frames := 0
	var inside := 0
	var through := 0
	var examples := []
	var by_act := {}
	for i in int((float(a[3]) if a.size() > 3 else 600.0) * 30):
		main.live.speed = speed
		if main.bout or main.ring: main._stop_fight()
		main.tick_view(1.0 / 30.0)
		main.city._process(1.0 / 30.0)
		for id in main.city._people:
			var f = main.city._people[id]
			if not f.visible or f.aloft or f.position.y > 1.5:
				last.erase(id)
				continue
			frames += 1
			var at := Vector2(f.position.x, f.position.z)
			var t := Vector2i((at / 2.0).floor())
			if w.map.inside(t) and not w.map.walkable(t):
				inside += 1
				_note(by_act, "in " + str(f._act))
			# Every stretch of a way they have just been given.
			if last.get(id) != f._way:
				last[id] = f._way
				for j in (f._way.size() - 1 if f._gone < 1.0 else 0):
					var from := Vector2(f._way[j].x, f._way[j].z)
					var to := Vector2(f._way[j + 1].x, f._way[j + 1].z)
					if f._way[j].y > 1.0 or f._way[j + 1].y > 1.0: continue
					var n := ceili(from.distance_to(to) / 0.2)
					var ends_out: bool = w.map.walkable(Vector2i((from / 2.0).floor())) and w.map.walkable(Vector2i((to / 2.0).floor()))
					for k in range(1, n):
						var c := Vector2i((from.lerp(to, k / float(n)) / 2.0).floor())
						if ends_out and w.map.inside(c) and not w.map.walkable(c):
							through += 1
							_note(by_act, "through " + str(f._act))
							if examples.size() < 5: examples.append([w.people[id].name, from, to, f._act])
							break
	print("frames of people ", frames, ", inside a wall ", inside, ", steps through a wall ", through)
	print(by_act)
	print(examples)
	quit()

func _note(d: Dictionary, k: String) -> void: d[k] = d.get(k, 0) + 1
