extends SceneTree
## Brings a house or an apartment building down in the view, plays on until it stands again, and checks that the screen follows.
## godot --headless --path . -s tools/check_ruins.gd -- <seed> <home|flats|a kind of shop> <most days> [folder for pictures] --tall
## With --scarce, people's things are inside when it falls and no store has bricks left.

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.city.set_process(false)
	main.open(int(a[0]), "medium")
	main._set_auto(false)
	main.city.tick_seconds = 1.0      # everybody has arrived after a second
	var w = main.live.w
	var city = main.city
	while w.hour() < 12.0: w.step()
	var l: Dictionary = w.map.lots.filter(func(q): return q.kind == a[1] and not q.has("tower"))[0]
	if "--scarce" in a:      # their things are inside when it falls, and no store has bricks left
		var near: Array = w.people.filter(func(p): return p.status == "free" and not p.visitor and (p.home == l.id or p.job == l.id))
		var mine: Array = w.items.filter(func(x): return x.owner[0] == "p" and x.cash == 0 and x.holder < 0 and x.place >= 0)
		for i in mini(5, mine.size()):
			mine[i].owner = ["p", near[i % near.size()].id]
			w.give(mine[i], -1, l.id)
		for x in w.items: if x.kind == "bricks": x.kind = "timber"
	var who = w.people.filter(func(p): return p.status == "free" and p.plan < 0)[-1]
	var start: int = w.event("fight_start", [who.id, who.id], -1, [], {"over": "grudge", "tool": ""})
	var blow: int = w.event("bystander", [who.id, who.id], -1, [start], {"dmg": 0, "tool": "", "over": "grudge", "beat": 0})
	var r: Rect2i = w.collapse.floors(l.id)[0]
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			if w.map.tile(c) == w.map.WALL and w.groaning.is_empty() and (x in [r.position.x, r.end.x - 1] or y in [r.position.y, r.end.y - 1]):
				w.walls.told(w.walls.smash("wall", w.map.place_of(c), c), [who.id, who.id], blow, 0)
	var bad := 0
	var end: int = w.tick + int(a[2]) * w.DAY
	var last := -1
	var shots := 0
	var seen := {}
	var looked := 0
	var carried := {}
	var found := 0
	var most := 0
	var spots := {}
	while w.tick < end:
		w.step()
		if w.tick % 60 and w.groaning.is_empty() or w.tick % 6: continue
		var now: Dictionary = main.live.snapshot()
		city.apply_snapshot(now, true)
		for f in city.falling: if is_instance_valid(f): f._process(60.0)
		city._process(0.1)
		var it: Array = w.fallen.filter(func(q): return q.place == l.id)
		var want: int = 0 if it.is_empty() else 2 if it[0].state == "heap" else 3
		if city.damage.get(l.id, 0) != want:
			bad += 1
			print("  %s: it is %d and drawn as %d" % [w.events[-1].kind, want, city.damage.get(l.id, 0)])
		if want == 0 and last > 0 and city._holes.get(l.id, []) != []:
			bad += 1
			print("  it stands again, with holes")
		var share: int = 0 if want == 0 else int(city._sites.get(l.id, [0.0, 0, 0])[0] * 3.0)
		for p in w.people:
			if p.act.get("k", "") in ["clear", "build"] and p.path.is_empty(): seen[p.act.k] = seen.get(p.act.k, 0) + 1
		var busy: Array = w.people.filter(func(p): return p.act.get("k", "") in ["clear", "build"] and p.path.is_empty())
		if not busy.is_empty() and w.tick % 60 == 0:      # everybody at work can be seen, once, where they really stand
			for i in 12: city._process(0.1)
			for p in busy:
				var f: Figure = city.figure_of(p.id)
				var real := Vector2((p.pos.x + 0.5) * 2.0, (p.pos.y + 0.5) * 2.0)
				var wrong := ""
				if f == null: wrong = "is not drawn"
				elif not f.is_visible_in_tree() or f.doubled: wrong = "is hidden"
				elif Vector2(f.position.x, f.position.z).distance_to(real) > 1.1: wrong = "is drawn %.1f m from where they are" % Vector2(f.position.x, f.position.z).distance_to(real)
				elif absf(f.position.y) > 0.6: wrong = "is %.1f m up" % f.position.y
				elif busy.any(func(o): return o != p and o.pos == p.pos): wrong = "shares a spot with another"
				elif city.map.places.any(func(q): return int(q.id) != l.id and Geo.rect(q.rect).has_point(real)): wrong = "is inside another building"
				spots[p.pos] = true
				looked += 1
				if wrong != "":
					bad += 1
					if bad < 12: print("  %s %s, doing %s" % [p.name, wrong, p.act.k])
			most = maxi(most, busy.size())
		for p in w.people:                # what they carry away from the site, or to it
			var f: Figure = city.figure_of(p.id)
			if f == null: continue
			var has: String = "bricks" if not p.bricks.is_empty() and p.act.get("k", "") == "bring_bricks" else "things" if w.items.any(func(x): return x.holder == p.id and x.has("dug")) else ""
			if has == "": continue
			if has == "bricks" and f.visible and a.size() > 3 and not a[3].begins_with("--") and not carried.has(has):
				for i in 6: city._process(0.05)
				main.cam.look(f.position, 12.0, 0.6, 0.6)
				for i in 30: main.cam._process(0.1)
				for i in 3: await process_frame
				root.get_texture().get_image().save_png("%s/bricks.png" % a[3])
			carried[has] = carried.get(has, 0) + 1
			if f._load != has:
				bad += 1
				print("  %s carries %s, and it is not drawn" % [p.name, has])
		if want == 3: found = maxi(found, city._sites.get(l.id, [0.0, 0, 0])[2])
		if want * 10 + share != last and (want == 0 or last < 0 or not busy.is_empty()):
			last = want * 10 + share
			print("day %d, %02d:00  state %d  %s  at work: %d" % [w.tick / w.DAY, int(w.hour()), want, city._sites.get(l.id), busy.size()])
			if a.size() > 3 and not a[3].begins_with("--"):
				for i in 12: city._process(0.1)
				var g: Rect2 = Geo.rect([l.rect[0], l.rect[1], l.rect[2], l.rect[3]]) if l.rect is Array else Rect2(r.position * 2, r.size * 2)
				main._glide(Vector3(g.get_center().x, 1.5, g.get_center().y), 25.0, 10.0, 0.6, [PI, PI / 2, 0.0, -PI / 2][int(city.map.places[l.id].facing)] + 0.4)
				for i in 3: await process_frame
				root.get_texture().get_image().save_png("%s/ruin%d.png" % [a[3], shots])
				shots += 1
			if want == 0 and w.events.any(func(e): return e.kind == "rebuilt"): break
	print("%d wrong. Seen at work: %s. Looked for them %d times, up to %d at once, on %d spots. Carried: %s. Things dug out: %d" % [bad, seen, looked, most, spots.size(), carried, found])
	quit(1 if bad else 0)
