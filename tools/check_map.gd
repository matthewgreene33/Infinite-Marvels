extends SceneTree
## godot --headless --path . -s tools/check_map.gd -- 1000 [small|medium|large] [first seed]
## Builds many districts, then breaks good ones on purpose to prove that the checker notices.

const Map := preload("res://map/district_map.gd")

var size := "small"

func _make(s: int) -> Map:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var m := Map.new()
	m.size = size
	return m if m.generate(rng, 15) else null

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var total := int(args[0]) if args.size() > 0 else 1000
	if args.size() > 1: size = args[1]
	var first := int(args[2]) if args.size() > 2 else 1
	var bad := 0
	var tries := 0
	var t := Time.get_ticks_msec()
	for s in range(first, first + total):
		var m := _make(s)
		if m == null or not m.problems().is_empty():
			bad += 1
			print("seed %d has no valid district" % s)
			continue
		tries = maxi(tries, m.attempts)
		if m.lots.size() != 23 and size == "small": print("seed %d has %d buildings" % [s, m.lots.size()])
		# Decoration must never stand in a doorway or on the middle of a tile people use.
		for q in m.to_im_map([], s).props:
			if q.kind in ["container", "fountain", "car"]: continue
			var c := Vector2i(int(q.pos[0] / 2.0), int(q.pos[1] / 2.0))
			var off := Vector2(q.pos[0] - c.x * 2.0 - 1.0, q.pos[1] - c.y * 2.0 - 1.0)
			if m.inside(c) and off.length() < 0.3:
				bad += 1
				print("seed %d: a %s stands in the way at %s" % [s, q.kind, c])
				break
	print("%d cities, size %s, %d failed. At most %d tries each, %d ms on average." % [total, size, bad, tries, (Time.get_ticks_msec() - t) / total])
	var harm := {
		"wall up a front door": func(m): m.tiles[m.lots[0].door.x + m.lots[0].door.y * m.W] = m.WALL,
		"park a car on a doorstep": func(m): m.tiles[m.lots[3].front.x + m.lots[3].front.y * m.W] = Map.SOLID,
		"seal a back room": func(m):
			for l in m.lots:
				if l.kind != "bank": continue
				for i in m.tiles.size():
					if m.place_at[i] == l.id and m.tiles[i] == Map.DOOR and Vector2i(i % m.W, i / m.W) != l.door: m.tiles[i] = m.WALL,
		"remove the police station": func(m):
			for l in m.lots:
				if l.kind == "police":
					l.kind = "home"
					break,
	}
	var missed := 0
	var harm_runs := 50 if size == "small" else 8
	for k in harm:
		var caught := 0
		for s in range(1, harm_runs + 1):
			var m := _make(s)
			harm[k].call(m)
			if not m.problems().is_empty(): caught += 1
		print("sabotage, %s: caught %d of %d" % [k, caught, harm_runs])
		missed += harm_runs - caught
	quit(1 if bad + missed else 0)
