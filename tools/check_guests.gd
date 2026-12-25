extends SceneTree
## Calls help from the next town the way the simulation does, and checks that guards, heroes and visitors are drawn as what they are.
## godot --headless --path . -s tools/check_guests.gd -- <seed>

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.open(int(OS.get_cmdline_user_args()[0]))
	var w = main.live.w
	var homes: Array = w.places.filter(func(l): return l.kind == "home")
	while w.hour() < 9.0: w.step()
	var many := 0
	for l in homes:      # a night of fights through walls
		var r: Rect2i = w.map.lots[l.id].rect
		for x in [r.position.x + 1, r.position.x + 3]:
			var at := Vector2i(x, w.map.lots[l.id].door.y)
			if at == l.door: continue
			w.walls.told(w.walls.smash("wall", l.id, at), [0, 1], 0, 0)
			many += 1
	var seen := {}
	var bad := 0
	while w.tick < 6 * w.DAY and (seen.get("guard", 0) == 0 or seen.get("visitor", 0) == 0):
		w.step()
		if w.tick % 60: continue
		for q in main.live.snapshot().people:
			var p = w.people[q.id]
			var want: String = p.role if not p.visitor else "hero" if w.outside.hero and not w.outside.people.is_empty() and p.id == w.outside.people[0] else "guard" if p.id in w.outside.people else "visitor"
			seen[want] = seen.get(want, 0) + 1
			if q.role != want:
				bad += 1
				if bad < 4: print("%s is drawn as %s, and is %s" % [p.name, q.role, want])
	print("%d walls broken, %s, %d wrong" % [many, {"guard": seen.get("guard", 0), "hero": seen.get("hero", 0), "visitor": seen.get("visitor", 0)}, bad])
	quit(1 if bad else 0)
