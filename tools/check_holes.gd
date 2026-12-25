extends SceneTree
## Breaks a wall of every kind of building, and checks that what the hole shows is what is inside: rooms, furniture and people.
## godot --headless --path . -s tools/check_holes.gd -- <seed> <size>    (with a screen and a folder as 3rd: pictures, also in the rain)

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.open(int(a[0]), a[1])
	main._set_auto(false)
	main.set_process(false)
	var w = main.live.w
	while w.hour() < 14.0: w.step()
	var bad := 0
	var kinds := {}
	for l in w.places:
		if kinds.has(l.kind) or l.kind == "flats" or w.map.lots[l.id].has("tower"): continue
		if w.inside(l.id).is_empty() and not l.name.begins_with("the empty "): continue
		kinds[l.kind] = l.id
		var r: Rect2i = w.map.lots[l.id].rect
		for x in range(r.position.x + 2, r.end.x - 2): w.smashed.append({"place": l.id, "n": -1, "at": Vector2i(x, w.map.lots[l.id].door.y), "room": "front", "t": 0, "what": "wall", "ev": 0})
	main.city.apply_snapshot(main.live.snapshot(), false)
	for i in 3: main.city._process(0.1)
	for kind in kinds:
		var id: int = kinds[kind]
		if main.city._houses[id].get_node_or_null("Inside") == null or main.city._houses[id].get_node_or_null("Mesh") == null:
			bad += 1
			print("the %s with a hole in it is an empty shell" % kind)
		for q in w.inside(id):
			if not main.city.figure_of(q).visible:
				bad += 1
				print("%s is in the %s, and cannot be seen through the hole" % [w.people[q].name, kind])
	if a.size() > 2:
		for kind in kinds:
			if kind not in ["home", "diner", "grocery"]: continue
			var r := Geo.rect(main.city.map.places[kinds[kind]].rect)
			var south: bool = int(main.city.map.places[kinds[kind]].facing) == 2
			for wet in [false, true]:
				main.city.weather.turn("storm" if wet else "clear", true)
				main.city.set_time(14 * 60)
				main.cam.look(Vector3(r.get_center().x, 1.4, r.end.y if south else r.position.y), 11.0, 0.3 if south else PI + 0.3, 0.16)
				main.city.follow_camera(main.cam)
				if wet and kind == "grocery":
					main.city.open_places([kinds[kind]])
					main.cam.look(Vector3(r.get_center().x, 1.0, r.get_center().y), 26.0, 0.25, 0.9)
					main.city.follow_camera(main.cam)
				for i in 5: await process_frame
				root.get_texture().get_image().save_png("%s/%s%s.png" % [a[2], kind, "_rain" if wet else ""])
	# mended again: only the shell is left
	w.smashed.clear()
	main.city.apply_snapshot(main.live.snapshot(), false)
	for kind in kinds:
		if not main.city._open.has(kinds[kind]) and main.city._houses[kinds[kind]].get_node_or_null("Inside") != null:
			bad += 1
			print("the %s is mended, and its inside is still drawn" % kind)
	print("%d kinds of building, %d wrong" % [kinds.size(), bad])
	quit(1 if bad else 0)
