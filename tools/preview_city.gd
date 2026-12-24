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
	for k in a.slice(4):
		for p in im.places:
			if p.kind != k: continue
			var c := Geo.rect(p.rect).get_center()
			cam.look(Vector3(c.x, p.floors * 1.2, c.y), 34 + p.floors * 2.2, (0.0 if int(p.facing) == 2 else PI) + 0.45, 0.42)
			await _snap(city, cam, "%s/%s.png" % [a[0], k])
			break
	quit()

func _snap(city: CityView, cam: GodCamera, path: String) -> void:
	city.follow_camera(cam)
	cam.settle()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("%s: %d triangles, %d draws" % [path.get_file(), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
