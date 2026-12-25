extends SceneTree
## godot --headless --path . -s tools/check_streets.gd -- <seed> [small|medium|large] [days] [tall]
## Counts who is really out in the streets, hour by hour, and finds the busiest corners. For an empty city this is the first thing to look at.

const World := preload("res://sim/world.gd")
const NEAR := 14.0       # tiles, 28 metres: about what a camera at street level takes in

func _init() -> void:
	_count()
	quit()

func _count() -> void:
	var a := OS.get_cmdline_user_args()
	var size: String = a[1] if a.size() > 1 else "medium"
	var days := int(a[2]) if a.size() > 2 else 3
	var w = World.new()
	if not w.start(int(a[0]), size, "tall" in a): return
	var hours := {}
	var spots := []
	var why := {}
	while w.tick < days * w.DAY:
		w.step()
		if w.tick % 6: continue      # every half minute
		var driving := {}
		var cars := []
		for c in w.cars:
			if c.state == "away" or c.driver < 0: continue
			cars.append(c.pos)
			driving[c.driver] = true
			for r in c.get("riders", []): driving[r] = true
		var out := []
		for p in w.people:
			if p.status != "free" or driving.has(p.id) or w.map.place_of(p.pos) >= 0: continue
			out.append(p.pos)
			why[p.act.get("k", "nothing")] = why.get(p.act.get("k", "nothing"), 0) + 1
		var h := int(w.hour())
		if not hours.has(h): hours[h] = [0, 0, 0]
		hours[h][0] += out.size()
		hours[h][1] += cars.size()
		hours[h][2] += 1
		for o in out:
			var n: int = out.filter(func(q): return Vector2(q - o).length() < NEAR).size()
			var k: int = cars.filter(func(q): return Vector2(q - o).length() < NEAR).size()
			if n + k > 3: spots.append([n + k * 1.5, w.tick, n, k, o])
	var live: int = w.people.filter(func(p): return p.status not in ["dead", "away"]).size()
	print("seed %s, %s, %d days, %d people, %d cars" % [a[0], size, days, live, w.cars.filter(func(c): return c.state != "away").size()])
	var day := [0.0, 0.0, 0]
	for h in range(24):
		if not hours.has(h): continue
		var foot: float = hours[h][0] / float(hours[h][2])
		var wheels: float = hours[h][1] / float(hours[h][2])
		if h >= 7 and h < 21: day = [day[0] + foot, day[1] + wheels, day[2] + 1]
		print("  %02d:00  %5.1f on foot (%4.1f%%)  %4.1f cars moving" % [h, foot, 100.0 * foot / live, wheels])
	print("daytime, 7 to 21: %.1f on foot (%.1f%%), %.1f cars moving" % [day[0] / day[2], 100.0 * day[0] / day[2] / live, day[1] / day[2]])
	var acts: Array = why.keys()
	acts.sort_custom(func(x, y): return why[x] > why[y])
	var all: int = why.values().reduce(func(x, y): return x + y, 0)
	print("why they are out: ", ", ".join(acts.slice(0, 10).map(func(k): return "%s %d%%" % [k, roundi(100.0 * why[k] / all)])))
	spots.sort_custom(func(x, y): return x[0] > y[0])
	var used := {}
	for s in spots:
		if used.has(s[1] / 720): continue     # one for each hour
		used[s[1] / 720] = true
		print("busy: day %d %02d:%02d, %d on foot and %d cars moving near %s" % [s[1] / w.DAY + 1, s[1] % w.DAY / 720, s[1] % 720 / 12, s[2], s[3], s[4]])
		if used.size() == 5: break
