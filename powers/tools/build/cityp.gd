extends SceneTree
func _init() -> void:
	var w = load("res://sim/world.gd").new(); w.start(1); w.run_days(1)
	var out := {}
	for id in EffectWorld.catalog():
		var u = w.habits.known.uses_of(id, 100)
		if not u.is_empty(): out[id] = u.map(func(x): return x.name)
	print(out.size(), " powers, ", out.values().reduce(func(a, b): return a + b.size(), 0), " uses")
	FileAccess.open("res://cp.json", FileAccess.WRITE).store_string(JSON.stringify(out, " "))
	quit()
