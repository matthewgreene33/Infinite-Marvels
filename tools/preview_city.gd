extends SceneTree
## Draws a city of any size without running the simulation, to look at the map alone.
## godot --path . -s tools/preview_city.gd -- <folder> <seed> <small|medium|large> [hour] [kind ...]
## With no kinds it takes the whole city; with kinds, a close look at the first of each.

const Map := preload("res://map/district_map.gd")

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[1])
	var m := Map.new()
	m.size = a[2]
	if not m.generate(rng, 15):
		print("no city")
		quit(1)
		return
	var cam := GodCamera.new()
	var city := CityView.new()
	root.add_child(city)
	root.add_child(cam)
	cam.current = true
	cam.set_process(false)
	var t := Time.get_ticks_msec()
	var im := m.to_im_map([], int(a[1]))
	for p in im.places: p.name = p.kind
	city.show_map(im)
	print("%s: %s, %d places, drawn in %d ms" % [a[2], im.city, im.places.size(), Time.get_ticks_msec() - t])
	city.set_time(float(a[3] if a.size() > 3 else "15") * 60)
	cam.frame_map(im)
	cam.look(cam.focus, maxf(im.size[0], im.size[1]) * (1.05 if a[2] != "small" else 1.2), 0.6, 0.5)
	await _snap(city, cam, "%s/%s_%s.png" % [a[0], a[2], a[1]])
	if "cars" in a: await _cars(m, im, city, cam, a[0])
	for k in a.slice(4):
		for p in im.places:
			if p.kind != k: continue
			var c := Geo.rect(p.rect).get_center()
			cam.look(Vector3(c.x, p.floors * 1.2, c.y), 34 + p.floors * 2.2, (0.0 if int(p.facing) == 2 else PI) + 0.45, 0.42)
			await _snap(city, cam, "%s/%s.png" % [a[0], k])
			break
	quit()

## Sends cars along real routes, one tile at a time, to see that they keep their lane and turn well.
func _cars(m: Map, im: Dictionary, city: CityView, cam: GodCamera, folder: String) -> void:
	var trips := []
	for i in 24:
		var from: int = m.spot_near(Vector2i(m.W * (i % 6 + 1) / 8, m.H * (i / 6 + 1) / 6))
		var to: int = m.spot_near(Vector2i(m.W * ((i * 5) % 6 + 1) / 8, m.H * ((i * 3) % 4 + 1) / 6))
		trips.append([m.drive(from, to), from])
	city.tick_seconds = 0.5
	cam.look(Vector3(m.W * 0.9, 0, m.H * 0.95), 70, 0.6, 0.9)
	for t in 12:
		var cars := []
		for i in trips.size():
			var way: Array = trips[i][0]
			var q: Dictionary = m.spots[trips[i][1]]
			if i % 4 == 0 or way.is_empty():
				cars.append({"id": i, "owner": i, "driver": -1, "state": "broken" if i % 8 == 0 else "fine", "color": "red", "heading": q.heading, "pos": [q.tile.x + q.tile2.x + 1.0, q.tile.y + q.tile2.y + 1.0]})
				continue
			var at := func(k: int): return [way[mini(k, way.size() - 1)].x * 2 + 1.0, way[mini(k, way.size() - 1)].y * 2 + 1.0]
			cars.append({"id": i, "owner": i, "driver": 1000 + i, "state": "fine", "color": "blue", "heading": 1, "pos": at.call(t * 6), "way": range(maxi(t * 6 - 5, 0), t * 6 + 1).map(at)})
		city.apply_snapshot({"minute_of_day": 1000, "cars": cars}, t > 0)
		for i in 5: city._process(0.1)
		if t == 7:
			for i in 2: city._process(0.1)
		if t in [4, 8]: await _snap(city, cam, "%s/cars%d.png" % [folder, t])


func _snap(city: CityView, cam: GodCamera, path: String) -> void:
	city.follow_camera(cam)
	cam.settle()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("%s: %d triangles, %d draws" % [path.get_file(), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
