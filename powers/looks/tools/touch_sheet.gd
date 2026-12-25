extends SceneTree
## One picture of every power that throws nothing, at the moment it takes hold, to look them over side by side.
## xvfb-run godot --path . -s powers/looks/tools/touch_sheet.gd -- <strength> <folder>

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var strength := float(a[0])
	root.size = Vector2i(400, 300)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#a9c4d4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#c8d4e0")
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var road := PowerShow.solid(PlaneMesh.new(), Color("#4a4d57"))
	road.mesh.size = Vector2(60, 60)
	root.add_child(road)
	var cam := Camera3D.new()
	cam.fov = 42
	root.add_child(cam)
	cam.look_at_from_position(Vector3(5.6, 2.6, 1.6), Vector3(0, 0.95, 2.2))
	var show := PowerShow.new()
	root.add_child(show)
	var catalog := EffectWorld.catalog()
	for power in PowerTouch.LOOKS:
		var who := Fighter.new()
		var foe := Fighter.new()
		for f in [who, foe]: root.add_child(f)
		who.setup(0, {"persona": -1, "role": "", "hidden": false, "look": {"coat": "blue", "height": "tall", "build": "slim"}}, Vector3.ZERO, 0.0)
		foe.setup(1, {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}, Vector3(0, 0, 4.4), PI)
		var body := PowerBody.on(power, strength, show, who)
		var did := ""
		for use in catalog[power].uses:
			for c in use.calls: if did == "" and PowerTouch.TAKEN.has(c): did = c
		var t := PowerTouch.of(power, strength, show, who, foe)
		who.pose(t.stance(), 14.0)
		for i in 45:
			if i == 12: t.go(true, foe.middle())
			if i == 24 and did != "": t.landed([did])
			for f in [who, foe]: f.advance(1.0 / 30.0)
			t.tick(1.0 / 30.0)
			if body: body.tick(1.0 / 30.0)
			show.tick(1.0 / 30.0)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [a[1], power])
		t.off()
		if body: body.off()
		for f in [who, foe]: f.queue_free()
		for i in 40: show.tick(0.25)
		await process_frame
	quit()
