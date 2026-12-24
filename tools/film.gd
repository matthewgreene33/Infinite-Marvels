extends SceneTree
## Films one scene of the real project. Godot's movie writer keeps the frame rate steady.
## godot --path . --write-movie out.avi --fixed-fps 24 -s tools/film.gd -- <seed> <scene>
## Scenes: day, crime, mask, why, power, fight

const FPS := 24.0
var main: Node3D

func _init() -> void: _go.call_deferred()

func _roll(seconds: float, each := Callable()) -> void:
	for i in int(seconds * FPS):
		if each.is_valid(): each.call(i / FPS)
		main.tick_view(1.0 / FPS)
		main.cam.move(1.0 / FPS)
		await process_frame

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	main.set_process(false)
	root.add_child(main)
	main.cam.set_process(false)
	main.open(int(args[0]))
	await call(args[1])
	quit()

func day() -> void:
	main._set_auto(false)
	main.cam.look(Vector3(94, 0, 52), 70, 0.1, 0.35)
	await _roll(9.0, func(t: float):
		main.live.speed = 95.0
		main.cam.zoom_to(lerpf(70.0, 180.0, smoothstep(0.0, 6.0, t)))
		main.cam.tilt = lerpf(0.35, 0.62, smoothstep(0.0, 6.0, t))
		main.cam.turn = 0.1 + t * 0.07)

## Jumps to shortly before the nth event of a kind.
func _before(kind: String, lead: int, nth := 0) -> void:
	var copy = main.live.World.new()
	copy.load_state(main.live.w.save_state())
	var at := -1
	while at < 0:
		copy.step()
		var hits: Array = copy.events.filter(func(e): return e.kind == kind) if copy.events.size() > 0 and copy.events[-1].t == copy.tick else []
		if hits.size() > nth: at = hits[nth].t
	copy.close()
	main.live.run_to(at - lead)
	main.story_time = main.live.w.events.size()
	main.city.apply_snapshot(main.live.snapshot(), false)
	main._set_auto(true)

func crime() -> void:
	_before("holdup", 14)
	main.cam.look(Vector3(94, 0, 52), 150, 0.5, 0.65)
	await _roll(26.0)

func mask() -> void:
	_before("mask_visit", 22)
	main.cam.look(Vector3(94, 0, 52), 120, 0.5, 0.65)
	await _roll(15.0)

func power() -> void:
	_before("power", 5)
	await _roll(8.0)

func fight() -> void:
	_before("fight_start", 6)
	await _roll(14.0)

func why() -> void:
	_before("mask_named", 14)
	for i in 600: main.tick_view(0.05)
	for e in main.live.w.events:
		if e.kind == "mask_named": main.panel.show_event(e.id)
	for i in 80:
		main.tick_view(0.05)
		main.cam.move(0.05)
	await _roll(13.0, func(t: float): main.panel.scroll.scroll_vertical = int(smoothstep(3.0, 11.5, t) * 1100))
