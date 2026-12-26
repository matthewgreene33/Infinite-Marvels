extends SceneTree
## godot --headless --path . -s tools/check_roofs.gd -- [cities] [small|medium|large] [tall]
## Drops a line onto the roofs as they are drawn, and compares what it meets with what map/roofs.gd tells the simulation.

const Map := preload("res://map/district_map.gd")
const FEET := 0.17

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var cities := int(args[0]) if args.size() > 0 else 10
	var wrong := {}
	var seen := {}
	var spots := 0
	for s in range(1, cities + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var m := Map.new()
		if args.size() > 1: m.size = args[1]
		m.tall = "tall" in args
		if not m.generate(rng, 15): continue
		var map := m.to_im_map([], s)
		var look: Dictionary = Palettes.THEME.port
		for p in map.places:
			if p.style == "park" or p.floors == 0: continue
			var kind: String = p.style
			var mesh: Mesher = Building.make(p, look, s, Building.INTACT)
			var solid := TriangleMesh.new()
			solid.create_from_faces(mesh.v)
			seen[kind] = seen.get(kind, 0) + 1
			for i in 300:
				var x: float = p.rect[0] + rng.randf_range(0.35, p.rect[2] - 0.35)
				var y: float = p.rect[1] + rng.randf_range(0.35, p.rect[3] - 0.35)
				var hit := solid.intersect_ray(Vector3(x, 60, y), Vector3.DOWN)
				var drawn: float = hit.position.y - FEET if hit else -1.0
				var told := m.roof_height(p.id, x, y)
				var problem := ""
				if m.roof_free(p.id, x, y):
					spots += 1
					if absf(drawn - told) > 0.06: problem = "stand at %.2f, drawn %.2f" % [told, drawn]
				elif drawn > told + 0.35: problem = "something %.2f high where the map says %.2f" % [drawn, told]
				elif p.roof.shape != "flat" and not p.roof.blocks.any(func(b): return Geo.rect(b.rect).has_point(Vector2(x, y))) and absf(drawn - told) > 0.35: problem = "%s at %.2f, drawn %.2f" % [p.roof.shape, told, drawn]
				if problem != "":
					var n: Array = wrong.get(kind, [0, "seed %d, place %d: %s at %.1f, %.1f" % [s, p.id, problem, x - p.rect[0] - p.rect[2] / 2, y - p.rect[1] - p.rect[3] / 2]])
					n[0] += 1
					wrong[kind] = n
	for k in wrong: print("%s: %d wrong, first %s" % [k, wrong[k][0], wrong[k][1]])
	print("%d cities, %s, %d places to stand tried, %d kinds of roof wrong" % [cities, seen, spots, wrong.size()])
	quit(1 if wrong else 0)
