extends SceneTree
func _init() -> void:
	var w = load("res://sim/world.gd").new()
	var Film = load("res://tools/film_city.gd")
	w.start(3, Film.SIZE, true)
	while w.tick < w.HOUR * 7: w.step()
	while w.hour() < Film.HOUR: w.step()
	var saved: PackedByteArray = w.save_state()
	for s in range(1, int(OS.get_cmdline_user_args()[0]) + 1):
		w.load_state(saved)
		var made: Array = Film.stage(w, s)
		var a = made[0]
		while a.t < 100.0 and a.over < 0.0: a.tick()
		var n := {}
		for e in a.events: n[e.kind] = n.get(e.kind, 0) + 1
		print("SCAN %d t=%.0f hp=%s folk %d cars %d at %s %s" % [s, a.t, str(a.fighters.map(func(f): return int(f.hp))), a.folk.size(), a.cars.size(), str(made[1]), str(n)])
	quit()
