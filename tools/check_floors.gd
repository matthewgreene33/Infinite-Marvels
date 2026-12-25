extends SceneTree
## godot --headless --path . -s tools/check_floors.gd -- [cities] [medium|large]
## Cities with real upper floors: everybody can walk from any flat to any other and to the street, one step at a time.

const Map := preload("res://map/district_map.gd")
var bad := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cities := int(a[0]) if a.size() > 0 else 10
	var size: String = a[1] if a.size() > 1 else "medium"
	var trips := 0
	var flats := 0
	var towers := 0
	var top := 0
	var caught := 0
	for s in range(1, cities + 1):
		var m := _make(s, size)
		if m == null:
			_wrong(s, "no valid city")
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var homes: Array = m.lots.filter(func(l): return l.kind == "home")
		var up: Array = homes.filter(func(l): return l.get("level", 0) > 0)
		towers += m.towers.size()
		flats += up.size()
		for l in up:
			top = maxi(top, l.level + 1)
			var g: Vector2i = m.ground(l.safe)
			if m.level(l.safe) != l.level or not m.lots[l.tower].whole.has_point(g): _wrong(s, "flat %d is not over its building" % l.id)
			var other: Dictionary = homes[rng.randi_range(0, homes.size() - 1)]
			var street: Vector2i = m.street_tile(rng)
			for pair in [[street, l.safe], [l.safe, street], [l.safe, other.safe], [other.safe, l.safe]]:
				if pair[0] == pair[1]: continue
				trips += 1
				_follow(s, m, pair[0], pair[1])
			# Nobody sees or hears straight through a floor.
			var below: Vector2i = m.on_floor(m.towers.filter(func(t): return t.place == l.tower)[0], l.level - 1, l.safe - m._patch(l.safe).rect.position)
			if absf(m.apart(l.safe, below) - 1.6) > 0.01: _wrong(s, "a floor is %.2f tiles high" % m.apart(l.safe, below))
			if m.between(l.safe, below).x == 0 or m.between(g, l.safe).x == 0: _wrong(s, "sees through the floor")
			if m.between(l.safe, l.safe + Vector2i(0, 0)).x != 0: _wrong(s, "cannot see its own tile")
		# Break the stairs on purpose, to prove that this would be noticed.
		var t: Dictionary = m.towers[0]
		var foot := m.on_floor(t, 0, t.up)
		m.tiles[foot.x + foot.y * m.W] = m.SOLID
		if not m.problems().is_empty(): caught += 1
	print("%d %s cities, %d apartment buildings up to %d floors, %d flats upstairs, %d trips. %d problems. Blocked stairs noticed in %d" % [cities, size, towers, top, flats, trips, bad, caught])
	quit(1 if bad or caught < cities else 0)

func _make(s: int, size: String) -> Map:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var m := Map.new()
	m.size = size
	m.tall = true
	return m if m.generate(rng, 15) else null

func _follow(s: int, m: Map, from: Vector2i, to: Vector2i) -> void:
	var way := m.path(from, to)
	if way.is_empty() or way[-1] != to: return _wrong(s, "no way from %s to %s" % [from, to])
	var c := from
	for n: Vector2i in way:
		if not m.walkable(n): return _wrong(s, "walks into something at %s" % n)
		if n != c and (n - c).length_squared() != 1 and n not in m._stairs_from(c): return _wrong(s, "jumps from %s to %s" % [c, n])
		if m.apart(c, n) > 2.0: return _wrong(s, "moves %.1f tiles at once" % m.apart(c, n))
		c = n

func _wrong(s: int, what: String) -> void:
	bad += 1
	if bad < 12: print("seed %d: %s" % [s, what])
