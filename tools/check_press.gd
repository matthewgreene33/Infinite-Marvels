extends SceneTree
## Follows the newspaper in the view: writers at their own desks, the printer at the press, the seller with a bundle, copies on the counters.
## godot --headless --path . -s tools/check_press.gd -- <seed> <days> [folder for pictures]

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.cam.set_process(false)
	main.city.set_process(false)
	main.open(int(a[0]), "medium")
	main._set_auto(false)
	main.city.tick_seconds = 1.0
	var w = main.live.w
	var city = main.city
	var n := {"writing": 0, "at a desk": 0, "printing": 0, "carrying": 0, "bringing paper": 0, "counters with copies": 0}
	var bad := 0
	for l in w.places:
		if l.kind != "newspaper": continue
		var desks: Array = main.live.Furniture.desks(w, l.id)
		var tiles := {}
		for d in desks:
			tiles[d.tile] = true
			if not w.map.walkable(d.tile) or w.map.place_of(d.tile) != l.id or w.map.path(w.map.lots[l.id].front, d.tile).is_empty(): bad += _wrong("%s has a desk nobody can reach at %s" % [l.name, d.tile])
		if tiles.size() != 5: bad += _wrong("%s has %d desks with a spot of their own" % [l.name, tiles.size()])
	var shot := {}
	city.open_places(w.places.filter(func(l): return l.kind == "newspaper").map(func(l): return l.id))      # people in closed buildings are not moved
	while w.tick < 4 * w.DAY or w.press.leads.is_empty(): w.step()      # it only prints once there is news
	var end: int = w.tick + int(a[1]) * w.DAY
	while w.tick < end:
		w.step()
		if w.tick % 24: continue
		var busy: Array = w.people.filter(func(p): return p.act.get("k", "") in ["write_up", "print"] and p.path.is_empty() or p.act.get("k", "") == "stack_paper" or p.bundle.get("n", 0) + p.bundle.get("old", 0) > 0)
		if busy.is_empty(): continue
		var s: Dictionary = main.live.snapshot()
		city.apply_snapshot(s, true)
		for i in 12: city._process(0.1)
		for i in 10: city._process(0.05)
		var seats := {}
		for p in busy:
			var k: String = p.act.get("k", "")
			var f: Figure = city.figure_of(p.id)
			if k == "stack_paper":
				n["bringing paper"] += 1
				if f._load != "reams": bad += _wrong("%s brings paper that is not drawn" % p.name)
			elif p.bundle.get("n", 0) + p.bundle.get("old", 0) > 0:
				n.carrying += 1
				if f._load != "papers": bad += _wrong("%s has a bundle that is not drawn" % p.name)
				k = "carry"
			elif k == "print":
				n.printing += 1
				if p.pos != main.live.Furniture.at_press(w, p.job) or not w.map.walkable(p.pos) or w.map.room_of(p.pos) % 2 != 1: bad += _wrong("%s prints, and not at the press" % p.name)
			elif k == "write_up":
				n.writing += 1
				if f.seen.has("chair"):
					n["at a desk"] += 1
					var c: Array = f.seen.chair
					if Vector2(f.position.x - c[0], f.position.z - c[1]).length() > 0.3: bad += _wrong("%s is not on their chair" % p.name)
					if seats.has(c): bad += _wrong("%s shares a chair" % p.name)
					seats[c] = true
				elif main.live.Furniture.desks(w, p.job).size() == 5: bad += _wrong("%s writes, and not at a desk" % p.name)
			if a.size() > 2 and shot.get(k, 0) < 1 and (k not in ["carry", "stack_paper"] or f.room < 0):
				shot[k] = shot.get(k, 0) + 1
				var at: Dictionary = city.map.places[p.job]
				var look: Vector3 = f.position if k in ["carry", "stack_paper"] else Vector3(at.rect[0] + at.rect[2] / 2, 0.5, at.rect[1] + at.rect[3] / 2)
				main.cam.look(look, 13.0 if k in ["carry", "stack_paper"] else 22.0, 0.5 + (PI if int(at.facing) == 0 else 0.0), 0.75)
				for i in 30: main.cam._process(0.1)
				for i in 3: await process_frame
				root.get_texture().get_image().save_png("%s/press_%s.png" % [a[2], k])
		n["counters with copies"] = maxi(n["counters with copies"], s.goods.values().filter(func(g): return g.get("papers", 0) > 0).size())
	var kinds := {}
	for e in w.events: if e.kind in ["press_hears", "tells_press", "suspect_says", "brings_paper", "writes_up", "prints", "papers_come", "takes_ad", "police_notice", "answers_notice", "named_in_paper"]: kinds[e.kind] = kinds.get(e.kind, 0) + 1
	for l in w.places:
		if l.kind != "newspaper": continue
		print("%s has %d sheets and %d old copies" % [l.name, l.sheets, l.old_papers])
		if a.size() < 3: continue
		city.apply_snapshot(main.live.snapshot(), true)
		var at: Dictionary = city.map.places[l.id]
		var south: bool = int(at.facing) == 0
		main.cam.look(Vector3(at.rect[0] + at.rect[2] / 2, 0.5, at.rect[1] + (at.rect[3] - 3.0 if south else 3.0)), 11.0, PI if south else 0.0, 0.8)
		for i in 30: main.cam._process(0.1)
		for i in 3: await process_frame
		root.get_texture().get_image().save_png("%s/press_room.png" % a[2])
	print(n, kinds)
	print("%d wrong" % bad)
	quit(1 if bad else 0)

func _wrong(what: String) -> int:
	print("  ", what)
	return 1
