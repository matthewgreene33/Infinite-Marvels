extends SceneTree
## godot --headless --path . -s tools/check_roads.gd -- 20
## Drives between random parking spots in every size of city and checks each step is legal.

const Map := preload("res://map/district_map.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var bad := 0
	var trips := 0
	var longest := 0
	var t := Time.get_ticks_usec()
	for size in Map.SIZES:
		for s in range(1, (int(args[0]) if args.size() > 0 else 20) + 1):
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var m := Map.new()
			m.size = size
			m.generate(rng, 15)
			for i in 200:
				var a := rng.randi_range(0, m.spots.size() - 1)
				var b := rng.randi_range(0, m.spots.size() - 1)
				if a == b: continue
				trips += 1
				var way := m.drive(a, b)
				longest = maxi(longest, way.size())
				var why := _fault(m, m.spots[a], m.spots[b], way)
				# In from outside to one of them, and out again from the other.
				var g: Dictionary = m.gate()
				if why == "": why = _fault(m, {"tile": g.enter, "kerb": g.enter, "heading": 2}, m.spots[b], m.drive_in(b))
				if why == "": why = _fault(m, m.spots[a], {"tile": g.leave, "kerb": g.leave, "heading": 0}, m.drive_out(m._beside(m.spots[a]), m.spots[a].heading))
				if why != "":
					bad += 1
					if bad < 6: print("%s seed %d, spot %d to %d: %s" % [size, s, a, b, why])
			for q in m.spots:
				if m.tile(q.kerb) not in [Map.OUT, Map.GRASS]: bad += 1
	print("%d trips, %d wrong, longest %d tiles, %d microseconds each with map making" % [trips, bad, longest, (Time.get_ticks_usec() - t) / trips])
	quit(1 if bad else 0)

func _fault(m: Map, a: Dictionary, b: Dictionary, way: Array) -> String:
	if way.is_empty(): return "no way there"
	if way[0] != a.tile * 2 - a.kerb or way[-1] != b.tile * 2 - b.kerb: return "starts or ends in the wrong place"
	var was: int = a.heading
	for i in way.size():
		if not m.inside(way[i]) or m.tile(way[i]) not in [Map.ROAD, Map.CROSSING]: return "leaves the road at %s" % way[i]
		if i == 0: continue
		var h := Map.AHEAD.find(way[i] - way[i - 1])
		if h < 0: return "jumps at %s" % way[i]
		if h == (was + 2) % 4: return "turns round at %s" % way[i]
		# Between junctions, check it keeps right.
		var c: Vector2i = way[i]
		var spot := Vector2i(c.x % Map.PITCH.x, c.y % Map.PITCH.y)
		if h % 2 == 1 and spot.x >= Map.ROAD_W and spot.y != Map._lane(h): return "wrong lane at %s" % c
		if h % 2 == 0 and spot.y >= Map.ROAD_W and spot.x != Map._lane(h): return "wrong lane at %s" % c
		was = h
	return "" if was == b.heading else "arrives facing the wrong way"
