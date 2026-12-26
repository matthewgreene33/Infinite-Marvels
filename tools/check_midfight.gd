extends SceneTree
## Saves a city in the middle of a fight, loads it, and checks that both play on the same.
## godot --headless --path . --script res://tools/check_midfight.gd -- --from 1 --to 25

const World := preload("res://sim/world.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var saves := 0
	var bad := 0
	for s in range(int(a[1]), int(a[3]) + 1):
		var w = World.new()
		w.start(s)
		var copies := []
		var seen := -1
		while w.tick < 30 * w.DAY:
			w.step()
			for c in copies.duplicate():
				c[0].step()
				if w.tick >= c[1] + w.DAY:
					saves += 1
					if hash(c[0].save_state()) != hash(w.save_state()):
						bad += 1
						print("seed %d: a save made mid-fight at tick %d played out differently" % [s, c[1]])
					c[0].close()
					copies.erase(c)
			if w.brawl.any() and w.fights.size() != seen and copies.size() < 3 and w.fights.any(func(f): return f.on and f.n >= 2):
				seen = w.fights.size()
				var c = World.new()
				c.load_state(w.save_state())
				copies.append([c, w.tick])
			if saves > 0 and copies.is_empty() and w.fights.size() > 4: break
		for c in copies: c[0].close()
		w.close()
	print("%d saves made in the middle of a fight, %d went wrong" % [saves, bad])
	quit(1 if bad else 0)
