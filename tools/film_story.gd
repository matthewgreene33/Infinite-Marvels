extends SceneTree
## The story one city wrote on its own (seed 69, small): a refused loan, a robbery, a death and the wrong man blamed.
## godot --path . --write-movie out.avi --fixed-fps 30 -s tools/film_story.gd     (add -- <folder> for test stills)
const FPS := 30.0
var main: Node3D
var stills := ""
var shot := 0
var layer := CanvasLayer.new()
var text := Label.new()
var date := Label.new()
var box := PanelContainer.new()

func _init() -> void: _go.call_deferred()

func _roll(seconds: float, each := Callable()) -> void:
	var n := int(seconds * FPS) if stills == "" else 20
	for i in n:
		if each.is_valid(): each.call()
		main.tick_view(1.0 / FPS)
		main.cam.move(1.0 / FPS)
		await process_frame

func _snap() -> void:
	if stills == "": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d.png" % [stills, shot])
	shot += 1

func _ui() -> void:
	root.add_child(layer)
	layer.layer = 50
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.09, 0.88)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(16)
	box.add_theme_stylebox_override("panel", st)
	layer.add_child(box)
	box.position = Vector2(140, 590)
	box.custom_minimum_size = Vector2(1000, 0)
	box.add_child(text)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(968, 0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 27)
	layer.add_child(date)
	date.position = Vector2(28, 20)
	date.add_theme_font_size_override("font_size", 30)
	date.add_theme_color_override("font_outline_color", Color.BLACK)
	date.add_theme_constant_override("outline_size", 8)

func _card(words: String, seconds: float) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.09)
	bg.size = Vector2(1280, 720)
	var l := Label.new()
	l.text = words
	l.size = Vector2(1280, 720)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	bg.add_child(l)
	layer.add_child(bg)
	await _roll(seconds)
	await _snap()
	bg.queue_free()

func _hide_game_ui() -> void:
	main.bar.visible = false
	main.clock.visible = false
	main.panel.visible = false
	main.caption.get_parent().get_parent().visible = false

## One moment the simulation recorded: go there, look at who it is about, and say it in the game's own words.
func _beat(id: int, who: Array, seconds := 6.0, words := "", dist := 17.0) -> void:
	var w = main.live.w
	var copy = main.live.World.new()
	copy.load_state(w.save_state())
	while copy.events.size() <= id: copy.step()
	var e: Dictionary = copy.events[id]
	var at: int = e.t
	var line: String = words if words != "" else main.live.Story.new(copy).line(e)
	copy.close()
	main._stop_fight()
	main._set_auto(false)
	main.live.speed = 0.0
	main.live.run_to(at)
	main.story_time = w.events.size()
	main.waiting = []
	main.next_marvels = []
	main.marvel = {}
	main.city.apply_snapshot(main.live.snapshot(), false)
	var ids: Array = who if not who.is_empty() else e.who
	var lead: int = ids[0]
	var inside: int = w.map.place_of(w.people[lead].pos)
	main.opened = [inside] if inside >= 0 else []
	main._open_places()
	main.city.apply_snapshot(main.live.snapshot(), false)
	var tint := {}
	for i in ids: tint[i] = Color(1.0, 0.85, 0.3)
	main.city.name_people(tint)
	await process_frame
	var turn := 0.5
	if inside >= 0: turn = [PI, PI / 2, 0.0, -PI / 2][int(main.city.map.places[inside].facing)] + 0.35
	var here: Vector3 = main.city.person_pos(lead)
	main.cam.look(here, dist, turn, 0.8)
	date.text = "Day %d  ·  %s" % [w.day() + 1, main.live.story.clock(w.tick)]
	text.text = line
	box.visible = true
	print("BEAT ", id, " day ", w.day(), " inside ", inside, " ", ids.map(func(i): return w.people[i].name), " ", line)
	var t := [0.0]
	await _roll(seconds, func():
		t[0] += 1.0 / FPS
		_hide_game_ui()
		main.cam.look(here, lerpf(dist * 1.15, dist * 0.9, clampf(t[0] / seconds, 0.0, 1.0)), turn + t[0] * 0.015, 0.8))
	await _snap()

func _robbery(id: int, names: Array) -> void:
	var w = main.live.w
	var copy = main.live.World.new()
	copy.load_state(w.save_state())
	while copy.events.size() <= id: copy.step()
	var at: int = copy.events[id].t
	copy.close()
	main.city.name_people({})
	main.opened = []
	main._open_places()
	main.live.run_to(at - 5)
	main.story_time = w.events.size()
	main.waiting = []
	main.next_marvels = []
	main.city.apply_snapshot(main.live.snapshot(), false)
	var bank: int = w.map.place_of(w.people[names[1]].pos)
	if bank >= 0:
		var r: Array = main.city.map.places[bank].rect
		main.cam.look(Vector3(r[0] + r[2] / 2.0, 0, r[1] + r[3] / 2.0), 34, 0.5, 0.8)
	main._set_auto(true)
	box.visible = false
	var seen := [false, 0, 0]
	for i in int(75 * FPS):
		main.tick_view(1.0 / FPS)
		main.cam.move(1.0 / FPS)
		main.bar.visible = false
		main.clock.visible = false
		main.panel.visible = false
		box.visible = main.caption.text != "" and main.caption_left > 0.0
		text.text = main.caption.text
		main.caption.get_parent().get_parent().visible = false
		var tint := {}
		for n in names: tint[n] = Color(1.0, 0.85, 0.3)
		main.city.name_people(tint)
		date.text = "Day %d  ·  %s" % [w.day() + 1, main.live.story.clock(w.tick)]
		await process_frame
		if main.ring: seen[0] = true
		elif seen[0]: seen[1] += 1
		if stills != "" and i % 90 == 0: await _snap()
		if w.tick >= at and i % 60 == 0: print("ROB frame ", i, " tick ", w.tick, " ring ", main.ring != null, " cap ", main.caption.text)
		if seen[1] > 3 * FPS: break

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: stills = args[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	main.cam.set_process(false)
	main.open(69, "small")
	_ui()
	_hide_game_ui()
	var w = main.live.w
	var who := func(n: String) -> int:
		for p in w.people:
			if p.name.begins_with(n + " ") or p.name == n: return p.id
		push_error("no " + n)
		return 0
	var eli: int = who.call("Eli")
	var anton: int = who.call("Anton")
	var priya: int = who.call("Priya")
	box.visible = false
	main.cam.look(Vector3(94, 0, 52), 170, 0.6, 0.66)
	await _card("Nobody wrote this story.\n\nCity number 69 of Infinite Marvels, left alone.\nEvery line is the simulation's own record.", 4.0)
	await _beat(279, [eli])
	await _beat(287, [eli, anton])
	await _beat(309, [eli, priya])
	await _beat(343, [eli])
	await _robbery(382, [eli, anton, priya])
	await _beat(403, [priya])
	await _beat(412, [priya])
	await _beat(453, [], 6.0)
	await _beat(517, [eli])
	box.visible = false
	date.text = ""
	await _card("Eli was short on rent. Anton said no to a loan.\nNow Anton is dead,\nand Walt, who did nothing, is being blamed.", 5.0)
	quit()
