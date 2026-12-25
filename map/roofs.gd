class_name Roofs
extends RefCounted
## What every roof is like: its shape, how high it is and what stands on it. The simulation lands people on it and the view draws it,
## from this one place, so that nobody stands inside a chimney or in the air.
## All heights are metres above the ground that people walk on. Rects and points are metres on the city's map.

const STEP := 0.02           # the building stands this much lower than people's feet
const DECK := Geo.FLOOR_H + 0.1 - STEP       # the floor of a flat roof
const RIM := Geo.FLOOR_H + 0.65 - STEP       # the top of the low wall round it, 0.27 m thick
const EAVES := 0.45          # how far a pitched roof sticks out
const VENTS := {"police": 2, "bar": 1, "clinic": 2, "diner": 2, "newspaper": 2, "hospital": 1, "school": 1, "garage": 1, "grocery": 2, "hardware": 2, "flats": 2}


## {shape, deck, rim, peak, ridge, flip, vents, blocks}
## shape: "flat" can be stood on anywhere outside the blocks. "pitched" is a house, "glass" a greenhouse, "saw" a factory.
## peak: the highest point of the roof itself. ridge: "x" or "y", the way the top line of a pitched or glass roof runs.
## blocks: [{what, rect: [x, y, wide, deep], high}], things nobody can stand in. `high` is their top.
static func make(kind: String, id: int, rect: Array, facing: int, floors := 1) -> Dictionary:
	var w: float = rect[2]
	var d: float = rect[3]
	var flip := 1.0 if hash([id, rect, "side"]) % 2 == 0 else -1.0     # which side the damaged corner is on. The rest stands on the other
	var more := (floors - 1) * Geo.FLOOR_H
	var h := Geo.FLOOR_H - STEP + more
	var out := {"shape": {"home": "pitched", "greenhouse": "glass", "factory": "saw"}.get(kind, "flat"), "deck": DECK + more, "rim": RIM + more, "peak": DECK + more,
		"ridge": "x", "turned": facing == 0, "flip": flip, "vents": [], "blocks": []}
	var put := func(what: String, x: float, z: float, wide: float, deep: float, high: float) -> void:
		var way := 1.0 if facing == 2 else -1.0
		out.blocks.append({"what": what, "rect": [rect[0] + w / 2 + x * way - wide / 2, rect[1] + d / 2 + z * way - deep / 2, wide, deep], "high": h + high})
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([id, rect, "vents"])
	for i in VENTS.get(kind, 0):
		var v := {"x": (-0.3 + 0.32 * i + dice.randf_range(0.0, 0.22)) * w, "z": dice.randf_range(-0.05, 0.12) * d, "wide": dice.randf_range(1.2, 2.2), "tall": dice.randf_range(0.8, 1.4)}
		out.vents.append(v)
		put.call("vent", v.x, v.z, v.wide, 1.3, 0.6 + v.tall / 2)
	if kind in ["bank", "cityhall"]: put.call("gable", 0.0, d / 2 - 0.6, minf(w - 1.0, 11.0) + 0.8, 1.2, 2.9)
	match kind:
		"home":
			out.ridge = "y" if d > w else "x"
			out.peak = h + minf(w, d) * 0.38 + 0.22
			put.call("chimney", -flip * w * 0.28, -d * 0.12, 0.8, 0.8, w * 0.41)
		"greenhouse": out.peak = h + 2.4
		"factory":
			out.peak = h + 2.3
			for i in 2: put.call("chimney", -flip * w * (0.40 - i * 0.13), -d * 0.32, 2.0, 2.0, 8.0 - i * 1.5)
		"police": put.call("mast", -flip * w * 0.4, -d * 0.38, 1.4, 0.3, 5.0)
		"bar": put.call("sign", -flip * (w / 2 - 0.8), d / 2 - 0.4, 1.7, 1.7, 3.3)
		"clinic": put.call("sign", -flip * w * 0.3, d / 2 - 0.3, 2.1, 0.45, 2.75)
		"pawnshop": put.call("sign", -flip * w * 0.36, d / 2 - 0.4, 2.0, 0.9, 2.5)
		"workshop":
			put.call("chimney", -flip * w * 0.3, -d * 0.3, 1.35, 1.35, 3.2)
			put.call("sign", flip * w * 0.32, d / 2 - 0.4, 2.8, 0.7, 3.0)
		"lab":
			put.call("dome", -flip * w * 0.24, -d * 0.05 + 0.4, 5.8, 6.6, 4.4)
			put.call("dish", flip * w * 0.3, -d * 0.2 + 0.2, 3.2, 3.8, 3.2)
		"newspaper": put.call("sign", 0.0, d / 2 - 1.0, 5.6, 1.2, 6.3)
		"firehouse": put.call("tower", -flip * (w / 2 - 1.8), -d * 0.2, 3.5, 3.5, 7.3)
		"school":
			put.call("tower", 0.0, d / 2 - 1.7, 3.6, 3.6, 6.5)
			put.call("mast", -w * 0.42 + 0.85, d / 2 - 0.6, 2.0, 0.3, 4.8)     # and its flag
		"cityhall": put.call("dome", 0.0, -0.8, 8.0, 8.0, 9.0)
		"flats": put.call("tank", -flip * w * 0.28, -d * 0.25, 2.6, 2.6, 4.1)
		"garage": put.call("sign", -flip * (w / 2 - 1.6), d / 2 - 0.7, 3.0, 0.9, 3.7)
		"office":
			match id % 4:
				0:
					put.call("top", 0.0, 0.0, w * 0.72, d * 0.72, 5.4)
					put.call("mast", 0.0, 0.0, 1.4, 0.3, 12.7)
				1: put.call("top", 0.0, 0.0, minf(w, d) * 0.88, minf(w, d) * 0.88, 9.0)
				3:
					put.call("top", 0.0, 0.0, w * 0.6, d * 0.5 + 0.3, 2.4)
					put.call("tank", -flip * w * 0.28, -d * 0.25, 2.6, 2.6, 4.1)
	return out


## How high the roof is under a point, or -1 outside it. A block counts as its top.
static func height(roof: Dictionary, rect: Array, x: float, y: float) -> float:
	var r := Geo.rect(rect)
	if not r.has_point(Vector2(x, y)): return -1.0
	var top := -1.0
	for b in roof.blocks:
		if Geo.rect(b.rect).has_point(Vector2(x, y)): top = maxf(top, b.high)
	if top > 0.0: return top
	var c := r.get_center()
	match roof.shape:
		"heap": return maxf(0.5, roof.peak * (1.0 - Vector2((x - c.x) / r.size.x, (y - c.y) / r.size.y).length() * 2.0))
		"pitched", "glass":
			var half: float = (r.size.x if roof.ridge == "y" else r.size.y) / 2
			var low: float = Geo.FLOOR_H - STEP
			var out := 0.0
			if roof.shape == "pitched":
				out = EAVES
				low += 0.07
			var off: float = absf(x - c.x) if roof.ridge == "y" else absf(y - c.y)
			return lerpf(roof.peak, low, off / (half + out))
		"saw":
			var n := maxi(3, roundi(r.size.x / 5.0))
			var span := (r.size.x - 1.0) / n
			var along: float = r.end.x - x if roof.turned else x - r.position.x
			return DECK + 2.2 * (1.0 - fposmod((along - 0.5) / span, 1.0)) if along > 0.5 and along < r.size.x - 0.5 and absf(y - c.y) < r.size.y / 2 - 0.6 else DECK
	return roof.deck


## Can somebody stand here? Flat roofs only, clear of the blocks and the rim by `room` metres.
static func standable(roof: Dictionary, rect: Array, x: float, y: float, room := 0.4) -> bool:
	if roof.shape != "flat" or not Geo.rect(rect).grow(-0.3 - room).has_point(Vector2(x, y)): return false
	return not roof.blocks.any(func(b): return Geo.rect(b.rect).grow(room).has_point(Vector2(x, y)))
