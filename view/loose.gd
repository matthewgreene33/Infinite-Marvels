class_name Loose
extends RefCounted
## The shapes of things that get picked up, swung and thrown. The handle is at the origin and z points away from the hand.

static func shape(kind: String) -> Mesher:
	var g := Mesher.new()
	var wood := Color("#9a6a44")
	var steel := Color("#aeb9c2")
	match kind:
		"chair", "bar stool":
			g.box(Vector3(0, 0, 0.42), Vector3(0.46, 0.08, 0.46), wood, 1.0, 0.0, true)
			for x in [-0.18, 0.18]:
				for z in [0.24, 0.6]: g.box(Vector3(x, -0.27, z), Vector3(0.06, 0.5, 0.06), wood.darkened(0.2), 1.0, 0.0, true)
			if kind == "chair": g.box(Vector3(0, 0.28, 0.2), Vector3(0.46, 0.5, 0.06), wood.lightened(0.1), 1.0, 0.0, true)
		"bottle":
			g.drum(Vector3(0, 0, 0.0), 0.04, 0.04, 0.16, 6, Color("#4fa07a"))
			g.drum(Vector3(0, 0.12, 0.0), 0.09, 0.09, 0.26, 6, Color("#4fa07a"))
		"plate", "tray": g.drum(Vector3(0, 0, 0.18), 0.2 if kind == "plate" else 0.27, 0.2 if kind == "plate" else 0.27, 0.05, 10, Color("#f4f1e8") if kind == "plate" else steel)
		"tin": g.drum(Vector3(0, 0, 0.08), 0.1, 0.1, 0.24, 8, Color("#d64545"))
		"lamp":
			g.box(Vector3(0, 0, 0.2), Vector3(0.06, 0.06, 0.5), Color("#5b4a3c"), 1.0, 0.0, true)
			g.box(Vector3(0, 0, 0.52), Vector3(0.3, 0.3, 0.26), Color("#ffe2a0"), Mesher.GLOW, 0.0, true)
		"frying pan":
			g.box(Vector3(0, 0, 0.1), Vector3(0.05, 0.05, 0.34), Color("#2c2c30"), 1.0, 0.0, true)
			g.drum(Vector3(0, 0, 0.42), 0.2, 0.2, 0.07, 10, Color("#3a3a40"))
		"bin lid": g.drum(Vector3(0, 0, 0.2), 0.33, 0.33, 0.07, 10, steel)
		"slab of paving": g.box(Vector3(0, 0, 0.3), Vector3(0.62, 0.18, 0.52), Color("#8d8f94"), 1.0, 0.0, true)
		"crate": g.box(Vector3(0, 0, 0.34), Vector3(0.5, 0.46, 0.5), Color("#b98a55"), 1.0, 0.0, true)
		"plank": g.box(Vector3(0, 0, 0.42), Vector3(0.14, 0.05, 1.2), Color("#c79a6b"), 1.0, 0.0, true)
		"toolbox":
			g.box(Vector3(0, -0.12, 0.22), Vector3(0.24, 0.22, 0.48), Color("#c8453c"), 1.0, 0.0, true)
			g.box(Vector3(0, 0.03, 0.22), Vector3(0.05, 0.08, 0.3), Palettes.DARK, 1.0, 0.0, true)
	return g


static func colour(kind: String) -> Color:
	return {"bottle": Color("#4fa07a"), "plate": Color("#f4f1e8"), "lamp": Color("#ffe2a0"), "tin": Color("#d64545"), "slab of paving": Color("#8d8f94")}.get(kind, Color("#b98a55"))


static func resting(kind: String) -> float:
	return {"chair": 0.52, "bar stool": 0.52, "bottle": 0.1, "tin": 0.13, "lamp": 0.16, "crate": 0.24, "toolbox": 0.24}.get(kind, 0.05)
