extends SceneTree
## Breaks the outer walls of houses and apartment buildings one by one until they fall, and follows what happens to the people for days.
## godot --headless --path . -s tools/check_collapse.gd -- <from seed> <to seed> <days after> [tell]

const World := preload("res://sim/world.gd")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := {"groaned": 0, "fell": 0, "inside when it groaned": 0, "inside when it fell": 0, "died": 0, "hurt": 0, "trapped": 0, "dug out": 0, "died waiting": 0, "walls to fell a house": [], "walls to fell a tower": []}
	var bad := 0
	for s in range(int(a[0]), int(a[1]) + 1):
		var w = World.new()
		if not w.start(s, "medium", true): continue
		while w.hour() < [2.0, 12.5, 18.5][s % 3]: w.step()
		var story = load("res://sim/story.gd").new(w)
		var first: int = w.events.size()
		var money: int = _money(w)
		var shells: Array = w.map.lots.filter(func(l): return l.kind == "flats").slice(0, 2) + w.map.lots.filter(func(l): return l.kind == "home" and not l.has("tower")).slice(0, 2) + w.map.lots.filter(func(l): return l.kind in w.collapse.FALLS and l.kind not in ["home", "flats"]).slice(0, 3)
		for l in shells:
			var breaker = w.people.filter(func(p): return p.status == "free" and p.plan < 0)[-1]
			var start: int = w.event("fight_start", [breaker.id, breaker.id], -1, [], {"over": "grudge", "tool": ""})
			var blow: int = w.event("bystander", [breaker.id, breaker.id], -1, [start], {"dmg": 0, "tool": "", "over": "grudge", "beat": 0})
			var count := 0
			for c in _edge(w.collapse.floors(l.id)[0]):
				if w.groaning.any(func(g): return g.place == l.id): break
				if w.map.tile(c) != w.map.WALL: continue
				var b: Dictionary = w.walls.smash("wall", w.map.place_of(c), c)
				count += 1
				w.walls.told(b, [breaker.id, breaker.id], blow, 0)
			if not w.groaning.any(func(g): return g.place == l.id):
				bad += _wrong(s, "%s stands with no walls" % l.address)
				continue
			n["walls to fell a " + ("tower" if l.kind == "flats" else "house")].append(count)
			n.groaned += 1
			n["inside when it groaned"] += w.collapse.inside(l.id).size()
			while w.groaning.any(func(g): return g.place == l.id): w.step()
		var copy = World.new()
		copy.load_state(w.save_state())
		for i in int(a[2]) * w.DAY:
			w.step()
			if i % 60 == 0: bad += _look(w, s)
			if bad > 20: break
		while copy.tick < w.tick: copy.step()
		if hash(copy.save_state()) != hash(w.save_state()): bad += _wrong(s, "a save made among the ruins played out differently")
		copy.close()
		for e in w.events.slice(first):
			if a.size() > 3 and e.kind in ["groans", "collapse", "moves_in", "dug_out", "death"]: print("   %s %s" % [story.clock(e.t) if story.has_method("clock") else e.t, story.line(e)])
			if e.kind == "collapse":
				n.fell += 1
				n["inside when it fell"] += e.d.inside
				for k in ["died", "hurt", "trapped"]: n[k] += e.d[k].size()
			if e.kind == "dug_out": n["dug out"] += 1
			if e.kind == "death" and e.d.tool == "rubble" and w.events[e.causes[0]].t != e.t: n["died waiting"] += 1
		if a.size() > 3: print("   money before and after: %d, %d" % [money, _money(w)])
		var kinds := {}
		for q in w.faults: kinds[str(q)] = kinds.get(str(q), 0) + 1
		for k in kinds.keys().slice(0, 8): bad += _wrong(s, "%s, %d times" % [k, kinds[k]])
		w.close()
	print(n)
	print("%d wrong" % bad)
	quit(1 if bad else 0)

func _edge(r: Rect2i) -> Array:
	var out := []
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			if x == r.position.x or x == r.end.x - 1 or y == r.position.y or y == r.end.y - 1: out.append(Vector2i(x, y))
	return out

func _money(w) -> int: return w.money_in_world() if w.has_method("money_in_world") else 0

func _look(w, s: int) -> int:
	var bad := 0
	for p in w.people:
		if p.status in ["dead", "away", "jailed"]: continue
		if not w.map.walkable(p.pos) and not p.act.has("car") and w.powers.state.up.get(p.id, 0.0) <= 0.0: bad += _wrong(s, "%s stands inside something, doing %s" % [p.name, p.act.get("k", "")])
		if w.collapse.is_down(p.home): bad += _wrong(s, "%s still lives in a heap" % p.name)
		if p.status == "trapped" and not w.fallen.any(func(it): return it.trapped.any(func(t): return t.id == p.id)): bad += _wrong(s, "%s is trapped and nobody can get them out" % p.name)
	return bad

func _wrong(s: int, what: String) -> int:
	print("seed %d: %s" % [s, what])
	return 1
