extends SceneTree
## Films what one person gets up to, from a saved city.
##   godot --path . --fixed-fps 30 --write-movie out.avi -s tools/film_incident.gd -- <state> <first name> <from tick> [power strength]
## PROBE=1 draws nothing: it runs the same scene and counts the times somebody is drawn standing inside a wall.
## STILLS=<dir> draws only one frame in every 45, and saves it there.

var main
var w
var who
var f := 0
var seen := 0
var done_at := -1
var inside := {}             # person -> frames spent inside a wall
var names := []


func _init() -> void:
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	go.call_deferred()


func go() -> void:
	var args := OS.get_cmdline_user_args()
	var probe := OS.get_environment("PROBE") == "1"
	var stills := OS.get_environment("STILLS")
	if probe or stills != "": RenderingServer.render_loop_enabled = false
	await process_frame
	main.open(1, "medium")
	w = main.live.w
	w.load_state(FileAccess.open(args[0], FileAccess.READ).get_var())
	who = w.people.filter(func(p): return p.name.get_slice(" ", 0) == args[1])[0]
	if args.size() > 4: w.habits.known.give(who.id, args[3], int(args[4]), "born", -1)
	while w.tick < int(args[2]): w.step()
	main.city.show_map(w.to_im_map())
	main.city.apply_snapshot(main.live.snapshot(), false)
	main.story_time = w.events.size()
	main.waiting.clear()
	seen = w.events.size()
	names = [who.id]
	main._set_auto(false)
	main.bar.hide()
	main.live.speed = 1.0
	main.follow = who.id
	main.cine = true
	main.cam.look(main.city.person_pos(who.id), 16.0, 0.5, 0.75)
	while f < 30 * 180:
		var fighting: bool = main.ring != null or main.bout != null or not main.live.fight_now().is_empty()
		main.auto = fighting
		main.company = names.slice(1)
		if not fighting:
			main.follow = who.id
			# A long run with nobody close is told quickly.
			var alone: bool = who.act.get("k", "") == "flee" and not w.people.any(func(p): return p.act.get("k", "") == "chase" and w.map.apart(p.pos, who.pos) < 7.0)
			main.live.speed = 3.5 if alone else 1.0
		# Only what happens to the people in this story is told.
		main.waiting = main.waiting.filter(func(id): return w.events[id].who.any(func(x): return x in names) and w.events[id].kind not in ["has_power", "awakened", "second_power", "power_surge", "onlookers", "gawk"])
		if stills != "": RenderingServer.render_loop_enabled = f % 45 >= 42
		await process_frame
		f += 1
		if stills != "" and f % 45 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/s%03d.png" % [stills, f / 45])
		if probe: look_in_walls()
		while seen < w.events.size():
			var e = w.events[seen]
			seen += 1
			if e.kind in ["holdup", "fight_start", "interrupted", "chase"] and e.who.has(who.id):
				for x in e.who:
					if x not in names: names.append(x)
				for x in e.d.get("staff", []):
					if x not in names: names.append(x)
			if e.who.has(who.id) and e.kind in ["holdup", "fight_start", "fight", "loot", "chase", "arrest", "lost_chase", "death"]:
				print("FILM %d %s %s" % [f / 30, e.kind, main.live.story.line(e)])
				if e.kind in ["arrest", "lost_chase", "death"] and done_at < 0: done_at = f
		if done_at >= 0 and main.bout == null and main.ring == null and f > done_at + 150: break
	print("FILM end %d s" % (f / 30))
	if probe:
		for id in inside: print("INWALL %s %d frames, e.g. %s" % [w.people[id].name, inside[id][0], inside[id][1]])
	quit()


func look_in_walls() -> void:
	var at := {}
	for id in names:
		var g = main.city._people.get(id)
		if g and g.visible: at[id] = g.position
	if main.bout:
		for one in main.bout.arena.fighters:
			var p: int = one.get("person", -1)
			if p >= 0 and one.state not in ["launched"]: at[p] = one.pos
	for id in at:
		var tile := Vector2i(floori(at[id].x / 2.0), floori(at[id].z / 2.0))
		if at[id].y < 1.5 and w.map.inside(tile) and not w.map.walkable(tile):
			if not inside.has(id): inside[id] = [0, "%s at frame %d, %s" % [at[id].snapped(Vector3.ONE * 0.1), f, "fighting" if main.bout else "walking"]]
			inside[id][0] += 1
