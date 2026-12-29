extends Node3D
## The filmed version. godot --path . --write-movie out.avi --fixed-fps 60 -- --reel
## Add --shot N to film one shot only.

const ForceSim = preload("sim/force_sim.gd")
const Street = preload("sim/street.gd")
const Show = preload("view/show.gd")

const FEET := 3.28084
var cam := Camera3D.new()
var title := Label.new()
var stats := Label.new()
var show: Show
var from := Vector3.ZERO
var look := Vector3.ZERO


func _ready() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 16
	add_child(cam)
	cam.far = 400
	var lamp := OmniLight3D.new()   # so the inside of a building is not too dark to follow
	lamp.omni_range = 16.0
	lamp.light_energy = 0.6
	lamp.omni_attenuation = 0.4   # even light, so a wall close to the camera does not turn white
	cam.add_child(lamp)
	var ui := CanvasLayer.new()
	add_child(ui)
	for l: Label in [title, stats]:
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_left = 44
		l.offset_right = -44
		l.offset_top = 30
		l.offset_bottom = -30
		l.add_theme_constant_override("outline_size", 18)
		l.add_theme_color_override("font_outline_color", Color("1b2030"))
		ui.add_child(l)
	title.add_theme_font_size_override("font_size", 58)
	stats.add_theme_font_size_override("font_size", 46)
	stats.add_theme_color_override("font_color", Color("ffd95a"))
	stats.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var only := 0
	var args := OS.get_cmdline_user_args()
	if "--shot" in args:
		only = int(args[args.find("--shot") + 1])
	var shots := [twenty_feet, wall_slam, three_buildings, three_wide, punch, blast]
	for i in shots.size():
		if only == 0 or only == i + 1:
			await shots[i].call()
	get_tree().quit()


func start(text: String, s: int, kind: String, strength: float, people: Array, buildings := true) -> void:
	if show:
		show.queue_free()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	show = Show.new()
	add_child(show)
	show.begin(s, kind, ForceSim.push_for(strength), Vector3(1, 0.0 if kind == "blast" else ForceSim.lift_for(strength), 0), people, buildings)
	title.text = text
	stats.text = ""
	from = Vector3.INF


## Runs until `until` returns true. view returns [camera position, look at, fov, speed].
func roll(view: Callable, until: Callable, soft := 8.0) -> void:
	while not until.call():
		var v: Array = view.call()
		Engine.time_scale = v[3]
		var real := 1.0 / 60.0
		show.advance(real * v[3])
		var w := 1.0 - exp(-real * soft)
		from = v[0] if from == Vector3.INF else from.lerp(v[0], w)
		look = v[1] if from == v[0] else look.lerp(v[1], w)
		cam.fov = v[2]
		var s := show.stage.shake * 0.22
		cam.position = from + Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))
		cam.look_at(look)
		await get_tree().process_frame


func wait(seconds: float) -> Callable:
	var left := [int(seconds * 60)]
	return func() -> bool:
		left[0] -= 1
		return left[0] < 0


func body() -> Vector3:
	return show.stage.where(0)


func mph() -> int:
	return int(show.stage.speed_of(0).length() * 2.237)


func twenty_feet() -> void:
	await start("Strength 2 of 100", 7, "throw", 2, [{"at": Vector3.ZERO, "look": Show.LOCALS[0]}])
	for i in range(1, 6):
		show.stage.box(Vector3(i * 5 / FEET + 0.45, 0.02, 1.2), Vector3(0.09, 0.06, 1.2 if i == 4 else 0.7), Color("ffd95a") if i == 4 else Color.WHITE)
	var view := func() -> Array:
		if show.stage.playing:
			var far: float = Vector2(body().x - 0.45, body().z).length() * FEET
			stats.text = "%d feet" % int(round(far))
		return [Vector3(3.4, 2.1, 7.4), Vector3(3.5, 1.35, 0), 46.0, 1.0 if show.t < show.hit_at + 0.12 else 0.6]
	await roll(view, func() -> bool: return show.finished())
	await roll(view, wait(1.3))


func wall_slam() -> void:
	await start("Strength 10 of 100", 7, "throw", 10, [{"at": Vector3.ZERO, "look": Show.LOCALS[0]}])
	var wide := func() -> Array:
		if show.stage.playing:
			stats.text = "%d mph" % mph()
		return [Vector3(2.6, 2.3, 8.2), Vector3(4.4, 1.5, 0), 56.0, 1.0 if not show.stage.playing else 0.6]
	await roll(wide, func() -> bool: return body().x > 6.2)
	from = Vector3.INF
	var close := func() -> Array:
		var hit: bool = show.stage.shake > 0.0 or body().x < 8.3
		if show.stage.clock > 0.75:
			stats.text = "The wall cracks but holds"
		return [Vector3(4.4, 1.9, 3.4), Vector3(8.6, 1.3, 0), 56.0, 0.3 if hit else 0.5]
	await roll(close, func() -> bool: return show.stage.clock > 0.95)
	var after := func() -> Array:
		return [Vector3(4.4, 1.9, 3.4), Vector3(8.6, 1.1, 0), 56.0, 0.8]
	await roll(after, func() -> bool: return show.finished())
	await roll(after, wait(1.4))


func three_buildings() -> void:
	await start("Strength 100", 7, "throw", 100, [{"at": Vector3.ZERO, "tough": 60.0, "look": Show.BRUTE}])
	var chase := func() -> Array:
		if not show.stage.playing:
			return [Vector3(-4.6, 2.3, 3.4), Vector3(3.5, 1.9, 0), 58.0, 1.0]
		var x := body().x
		var near := false
		for i in 3:
			var a: float = Street.FIRST + i * (Street.DEEP + Street.ALLEY)
			near = near or (x > a - 1.6 and x < a + 2.2) or (x > a + 8.6 and x < a + 13.0)
		stats.text = "%d mph     walls: %d" % [mph(), show.stage.smashed_walls]
		var speed := 0.13 if near and x < 52 else (0.24 if x < 52 else 1.0)
		if x < 7.0:
			speed = 0.35
		var p := body()
		return [Vector3(p.x - 4.4, 2.0, p.z + 0.6), p + Vector3(2, 0.1, 0), 62.0, speed]
	await roll(chase, func() -> bool: return show.finished(), 16.0)
	var end := func() -> Array:
		stats.text = "%d feet     3 buildings" % int(show.sim.result(0).distance * FEET)
		return [body() + Vector3(3.6, 1.7, 3.2), body() + Vector3(-1.5, 0.5, -0.5), 55.0, 1.0]
	from = Vector3.INF
	await roll(end, wait(1.6))


func three_wide() -> void:
	await start("Same throw, full speed", 7, "throw", 100, [{"at": Vector3.ZERO, "tough": 60.0, "look": Show.BRUTE}])
	show.t = 0.7
	var side := func() -> Array:
		return [Vector3(24, 12, 34), Vector3(31, 1.5, 0), 56.0, 1.0]
	await roll(side, func() -> bool: return show.stage.clock > 2.6)
	title.text = "The hole it left"
	from = Vector3.INF
	var began := show.t
	var hole := func() -> Array:
		var u := show.t - began
		return [Vector3(-3.4 + u * 2.6, 2.0, 0.55), Vector3(40, 1.4, 0), 50.0, 1.0]
	await roll(hole, wait(2.6))


func punch() -> void:
	await start("One punch, strength 55", 11, "punch", 55, [{"at": Vector3(0.95, 0, 0), "tough": 60.0, "look": Show.BRUTE}])
	var view := func() -> Array:
		if not show.stage.playing:
			return [Vector3(0.6, 1.7, 4.6), Vector3(0.7, 1.25, 0), 48.0, 1.0]
		var x := body().x
		stats.text = "%d mph     walls: %d" % [mph(), show.stage.smashed_walls]
		if show.stage.clock < 0.035:
			return [Vector3(0.6, 1.7, 4.6), Vector3(0.9, 1.25, 0), 48.0, 0.05]
		return [Vector3(x - 7.0, 4.0, 9.5) if x < 8 else Vector3(x - 2.9 - mph() * 0.02, clampf(body().y + 0.35, 0.75, 1.7), 0.35), body() + Vector3(2, 0, 0), 62.0, 0.35 if x < 8 else 0.25]
	await roll(view, func() -> bool: return show.finished(), 11.0)
	await roll(view, wait(0.9))


func blast() -> void:
	var people := [{"at": Vector3(4.2, 0, 0.2), "look": Show.LOCALS[0]}, {"at": Vector3(5.4, 0, -1.7), "look": Show.LOCALS[1]},
			{"at": Vector3(5.8, 0, 1.9), "look": Show.LOCALS[2], "weight": 60.0}]
	await start("Power blast, strength 25", 5, "blast", 25, people)
	var view := func() -> Array:
		var gone: float = show.t - show.hit_at
		if show.stage.playing:
			stats.text = "Weaker the further away you are"
		return [Vector3(-3.5, 3.0, 7.2), Vector3(4.4, 1.3, 0), 58.0, 1.0 if gone < 0.0 else (0.3 if gone < 0.55 else 0.8)]
	await roll(view, func() -> bool: return show.finished())
	await roll(view, wait(1.5))
