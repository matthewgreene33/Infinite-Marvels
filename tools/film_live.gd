extends SceneTree
## Films a live fight in the city's street.
## godot --path . --write-movie out.avi --fixed-fps 30 -s tools/film_live.gd -- <city seed> <x tile> <y tile> <fight seed> [seconds]

var main: Node3D

func _init() -> void: _go.call_deferred()


static func teams(arena, middle: Vector3) -> void:
	var t := [["Kestrel", "blue", {"flight": 55.0, "speed": 30.0, "strength": 20.0, "skill": 0.75}], ["Bulwark", "blue", {"strength": 72.0, "build": "heavy", "skill": 0.75}], ["Ember", "blue", {"fire": 68.0, "build": "slim", "skill": 0.72}],
		["Anvil", "red", {"strength": 50.0, "metal": true, "build": "slim"}], ["Pulse", "red", {"blast": 55.0, "build": "slim"}], ["Gale", "red", {"flight": 45.0, "strength": 30.0}]]
	for i in 6:
		var d: Dictionary = t[i][2].duplicate()
		d.name = t[i][0]
		d.coat = t[i][1]
		d.team = i / 3
		var at := middle + Vector3(-5.0 if i < 3 else 5.0, 0, (i % 3 - 1) * 3.0)
		arena.add(d, at).face = PI / 2 if i < 3 else -PI / 2


## Open street near a spot with room for six to fight in, with as much roadway and as few trees as can be had.
static func open_ground(arena, near: Vector3) -> Vector3:
	var best := near
	var top := -INF
	var map = arena.map
	for dx in range(-40, 41, 4):
		for dz in range(-40, 41, 4):
			var at := near + Vector3(dx, 0, dz)
			var clear := true
			var road := 0.0
			for x in range(-14, 15, 2):
				for z in range(-12, 13, 2):
					if arena.wall(at.x + x, at.z + z) > 0.0: clear = false
					elif map.tile(Vector2i(floori((at.x + x) / 2.0), floori((at.z + z) / 2.0))) in [map.ROAD, map.CROSSING]: road += 1.0
			if not clear: continue
			var score := road - Vector2(dx, dz).length() * 0.3
			if score > top:
				top = score
				best = at
	return best


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.cam.set_process(false)
	main.open(int(a[0]), "small")
	var w = main.live.w
	while w.hour() < 12.0: w.step()
	main.live.speed = 0.0
	main.bar.visible = false
	main.city.apply_snapshot(main.live.snapshot(), false)
	var middle := Vector3(int(a[1]) * 2.0 + 1.0, 0, int(a[2]) * 2.0 + 1.0)
	var arena := LiveArena.new(int(a[3]), w.map)
	middle = open_ground(arena, middle)
	print("fighting at ", middle)
	teams(arena, middle)
	if OS.get_environment("SCAN") != "":          # play many fights without drawing them
		for seed_ in range(1, int(OS.get_environment("SCAN")) + 1):
			var one := LiveArena.new(seed_, w.map)
			teams(one, middle)
			while one.t < 90.0 and one.over < 0.0: one.tick()
			var c := {}
			for e in one.events: c[e.kind] = c.get(e.kind, 0) + 1
			print("SCAN %d t=%.0f hp=%s %s" % [seed_, one.t, str(one.fighters.map(func(f): return int(f.hp))), str(c)])
		quit()
		return
	for p in w.people:          # the street is theirs
		var figure = main.city.figure_of(p.id)
		if figure and Vector2(p.pos.x * 2.0 - middle.x, p.pos.y * 2.0 - middle.z).length() < 30.0: figure.visible = false
	var view := LiveFight.new()
	root.add_child(view)
	view.begin(main, arena)
	var check := OS.get_environment("CHECK") != ""
	var longest: float = float(a[4]) if a.size() > 4 else 75.0
	while arena.t < longest and (arena.over < 0.0 or arena.t < arena.over + 3.0):
		var known: int = arena.events.size()
		view.tick()
		if check:          # is every counted blow drawn touching?
			for e in arena.events.slice(known):
				if e.kind != "hit": continue
				var me: Fighter = view.cast[e.a]
				var them: Fighter = view.cast[e.b]
				var gap := INF
				for limb in [Fighter.HA_L, Fighter.HA_R, Fighter.FT_L, Fighter.FT_R]: gap = minf(gap, them.gap_to([me.pts[limb], me.pts[limb]])[0])
				print("GAP %.2f %s" % [gap, e.move])
		main.cam.move(LiveArena.DT)
		await process_frame
	var n := {}
	for e in arena.events: n[e.kind] = n.get(e.kind, 0) + 1
	print("ran ", arena.t, " over ", arena.over, " ", n)
	quit()
