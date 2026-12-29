extends SceneTree
func _initialize() -> void:
	var w = load("res://sim/world.gd").new()
	w.start(2)
	var read := 0
	var saved: PackedByteArray
	var at := 0
	for i in 30 * w.DAY:
		if i % (2 * w.HOUR) == 0:
			var prev := saved
			saved = w.save_state()
			at = w.tick
		w.step()
		while read < w.events.size():
			var e: Dictionary = w.events[read]
			read += 1
			if e.kind == "two_on_one":
				FileAccess.open("/tmp/two.sav", FileAccess.WRITE).store_var(saved)
				var s = w.sagas[e.d.saga]
				print("tick ", e.t, " from ", at, " hero ", w.people[s.hero].name, " partner ", w.people[e.who[0]].name, " vs ", w.people[e.who[1]].name)
				quit()
				return
	quit()
