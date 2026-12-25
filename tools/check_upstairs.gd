extends SceneTree
## Starts fights on the upper floors of apartment buildings between strong people, and looks for anybody who ends
## up where nobody can be: inside a wall, in the air, or on another floor than their fall took them to.
## godot --headless --path . -s tools/check_upstairs.gd -- <from seed> <to seed> <strength> [tell]

const World := preload("res://sim/world.gd")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := {"fights": 0, "blows": 0, "out": 0, "walls": 0, "deaths": 0, "longest": 0}
	var bad := 0
	for s in range(int(a[0]), int(a[1]) + 1):
		var w = World.new()
		if not w.start(s, "medium", true): continue
		while w.hour() < 19.0: w.step()
		var up: Array = w.people.filter(func(p): return p.status == "free" and w.map.level(p.pos) > 0 and p.persona < 0 and p.plan < 0)
		var story = load("res://sim/story.gd").new(w)
		for i in range(0, up.size() - 1, 2):
			var one = up[i]
			var two = up[i + 1]
			if one.status != "free" or two.status != "free" or w.brawl.busy(one) or w.brawl.busy(two) or w.map.level(two.pos) == 0: continue
			w.habits.gift(one.id, "strength", int(a[2]))
			w.stop(one)
			w.stop(two)
			one.pos = two.pos
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if w.map.walkable(two.pos + d) and w.map.place_of(two.pos + d) == w.map.place_of(two.pos): one.pos = two.pos + d
			var from: int = w.events.size()
			w.brawl.start(one, two, [0], "grudge")
			w.wake = 0
			var f: Dictionary = w.fights[-1]
			n.fights += 1
			while f.on: w.step()
			n.longest = maxi(n.longest, f.beat)
			for e in w.events.slice(from):
				if e.kind == "death": n.deaths += 1
				if e.kind == "smashed": n.walls += 1
				if e.kind != "blow": continue
				n.blows += 1
				if a.size() > 3 and (e.d.has("out") or e.d.has("through")): print("   ", story.line(e))
				var to := Vector2i(e.d.to[0], e.d.to[1])
				if e.d.get("into", "") == "fountain" and w.map.level(Vector2i(e.d.from[0], e.d.from[1])) > 0: bad += _wrong(s, "a fountain upstairs")
				if not e.d.has("out"): continue
				n.out += 1
				if w.map.level(to) != 0 or w.map.place_of(to) >= 0 or not w.map.walkable(to): bad += _wrong(s, "falls out of a wall and ends up at %s" % to)
				if absf(e.d.from_up - Geo.FLOOR_H * w.map.level(Vector2i(e.d.from[0], e.d.from[1]))) > 0.01: bad += _wrong(s, "falls %.1f m from floor %d" % [e.d.from_up, w.map.level(Vector2i(e.d.from[0], e.d.from[1]))])
			for p in [one, two]:
				if not w.map.walkable(p.pos): bad += _wrong(s, "%s is left inside something" % p.name)
		w.close()
	print(n)
	print("%d wrong" % bad)
	quit(1 if bad else 0)

func _wrong(s: int, what: String) -> int:
	print("seed %d: %s" % [s, what])
	return 1
