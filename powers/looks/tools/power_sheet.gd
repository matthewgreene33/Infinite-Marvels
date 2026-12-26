extends SceneTree
## Four pictures of every power that has a look of its own: the wind-up, on its way, when it arrives and just after.
## For judging them side by side. Real fights are filmed with tools/film.gd.
## xvfb-run godot --path . -s powers/looks/tools/power_sheet.gd -- <strength> <folder> <part> <parts> [power ...]

const STEP := 1.0 / 30.0
const SHOTS := [14, 24, 32, 52]

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var strength := float(a[0])
	root.size = Vector2i(320, 240)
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
	cam.look_at_from_position(Vector3(5.8, 2.4, 0.9), Vector3(0, 0.95, 2.1))
	var show := PowerShow.new()
	root.add_child(show)
	show.warm_up()
	for i in 5: await process_frame
	var catalog := EffectWorld.catalog()
	var names: Array = catalog.keys()
	if a.size() > 4: names = Array(a.slice(4))
	for n in range(int(a[2]), names.size(), int(a[3])):
		var power: String = names[n]
		var calls := []
		for use in catalog[power].uses: if use.at <= strength: for c in use.calls: if c not in calls: calls.append(c)
		var who := Fighter.new()
		var foe := Fighter.new()
		for f in [who, foe]: root.add_child(f)
		who.setup(0, {"persona": -1, "role": "", "hidden": false, "look": {"coat": "blue", "height": "tall", "build": "slim"}}, Vector3.ZERO, 0.0)
		foe.setup(1, {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}, Vector3(0, 0, 4.2), PI)
		var body := PowerBody.on(power, strength, show, who)
		var shot := PowerShot.of(power, strength, show, who, Callable(), calls)
		var touch: PowerTouch = null if shot else PowerTouch.of(power, strength, show, who, foe, calls)
		var hold: PowerHold
		var holds: Array = calls.filter(func(c): return FightTricks.HOLDS.has(c))
		if body == null and shot == null and touch == null and holds.is_empty():
			for f in [who, foe]: f.queue_free()
			continue
		var did := ""
		for c in calls: if did == "" and PowerTouch.TAKEN.has(c): did = c
		var strip := Image.create_empty(1280, 240, false, Image.FORMAT_RGB8)
		who.pose({"l": Vector3(0.22, -0.1, 0.1), "r": Vector3(-0.22, -0.1, 0.1), "lean": -0.12, "drop": 0.2, "stance": 0.4}, 12.0)
		if shot: shot.charge()
		for i in SHOTS[-1] + 1:
			if i == 13:
				if touch: touch.act()
				else: who.pose({"l": Vector3(0.1, 0.16, 0.86), "r": Vector3(-0.1, 0.16, 0.86), "lean": 0.24, "drop": 0.16, "stance": 0.44}, 30.0)
			if i == 20:
				if shot: shot.fire(foe.middle())
				if touch: touch.go(true, foe.middle())
			if i == 20 + (ceili(shot.seconds() / STEP) if shot else 9):
				if shot: shot.land(foe.middle(), Vector3.BACK, foe, true)
				if touch and did != "": touch.landed([did])
				if not holds.is_empty(): hold = PowerHold.on(power, strength, show, who, foe, holds[0])
				if hold: foe.pose(hold.pose(), 14.0)
				elif shot: foe.pose(PowerPoses.JOLTED, 20.0)
			for f in [who, foe]: f.advance(STEP)
			for t in [touch, body, hold]: if t: t.tick(STEP)
			show.tick(STEP)
			if i in SHOTS:
				await process_frame
				await process_frame
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				strip.blit_rect(img, Rect2i(0, 0, 320, 240), Vector2i(320 * SHOTS.find(i), 0))
		strip.save_jpg("%s/%s.jpg" % [a[1], power], 0.9)
		for t in [touch, body, hold]: if t: t.off()
		show.plain(foe)
		for f in [who, foe]: f.queue_free()
		for i in 40: show.tick(0.25)
		await process_frame
	quit()
