extends RefCounted
## The things that make a room a room: what hangs on the walls, stands in the corners and lies on the floor.
## They stand in the strip along the walls, which nobody walks on, or lie flat. Nothing here stops a body or gets broken:
## the things that do are in sim/furniture.gd, and these keep out of their way.

const BIG := 1.35           # they are drawn this much larger than life, to be made out from above
const DEEP := 1.25          # how far into the room a thing may stand
const WIDE := 2.0           # room along the wall that one thing takes

## Each room gets these, in this order, for as long as there is wall left. The first few are what says what the room is.
const ROOMS := {
	"home home": ["tv", "bookcase", "bath", "toilet", "wardrobe", "lamp", "picture", "plant", "washer", "picture", "boxes", "plant", "picture"],
	"diner front": ["jukebox", "menu", "coats", "plant", "picture", "picture", "plant"],
	"diner back": ["stove", "sink", "shelves", "prep", "stove", "shelves", "picture", "bin", "sacks"],
	"bar front": ["jukebox", "darts", "neon", "barrel", "picture", "coats", "picture"],
	"bar back": ["barrel", "barrel", "shelves", "barrel", "sacks", "barrel", "boxes", "shelves"],
	"police front": ["board", "cooler", "flag", "files", "bench", "picture", "plant", "files"],
	"police back": ["sink", "toilet", "files"],
	"bank front": ["atm", "clock", "atm", "plant", "picture", "bench", "picture"],
	"bank back": ["vault", "files", "files", "boxes", "files"],
	"clinic front": ["cross", "cooler", "medicine", "screen", "plant", "picture", "sink"],
	"clinic back": ["medicine", "bed", "sink", "medicine", "screen", "files", "bed", "shelves"],
	"grocery front": ["produce", "coolers", "produce", "coolers", "produce", "sacks", "produce", "picture"],
	"grocery back": ["shelves", "sacks", "shelves", "boxes", "shelves", "sacks", "shelves", "coolers"],
	"pawnshop front": ["guitar", "clock", "tv", "guitar", "lamp", "picture", "boxes"],
	"pawnshop back": ["shelves", "boxes", "tv", "guitar", "shelves", "lamp", "boxes", "bin"],
	"hardware front": ["tools", "paint", "lumber", "tools", "ladder", "paint"],
	"hardware back": ["lumber", "shelves", "paint", "lumber", "barrel", "boxes", "tools", "ladder"],
	"firehouse front": ["hose", "gear", "ladder", "gear", "hose", "board", "gear"],
	"firehouse back": ["bed", "bed", "gear", "stove", "bed", "tv", "bed"],
	"greenhouse front": ["sacks", "barrel", "tools", "sacks"],
	"greenhouse back": ["sacks", "barrel", "tools", "sacks", "boxes"],
	"workshop front": ["tools", "tires", "paint", "tools", "tires"],
	"workshop back": ["tools", "lumber", "tires", "boxes", "barrel", "shelves"],
	"office front": ["files", "cooler", "board", "plant", "picture", "clock", "plant"],
	"office back": ["files", "files", "shelves", "cooler", "board", "files", "boxes"],
	"hospital front": ["cross", "cooler", "screen", "medicine", "plant", "picture"],
	"hospital back": ["medicine", "screen", "sink", "medicine", "screen"],
	"newspaper front": ["board", "files", "cooler", "clock", "picture", "boxes"],
	"school front": ["bookcase", "board", "clock", "plant", "bookcase", "picture"],
}
const RUGS := {"police front": "#7f93b5", "bar front": "#6f3f4a", "pawnshop front": "#7a5a86", "clinic front": "#8fc4b8", "office front": "#6f7f9a", "newspaper front": "#8a6a4a"}


static func fit(g: Mesher, room: String, w: float, d: float, pieces: Array, doors: Array, counter: Vector2, rng: RandomNumberGenerator) -> void:
	var list: Array = ROOMS.get(room, ["boxes", "shelves", "barrel", "boxes", "picture"]).duplicate()
	var base := g.xf
	if RUGS.has(room): g.box(Vector3(0, 0.02, 0), Vector3(w * 0.5, 0.03, d * 0.42), Color(RUGS[room]))
	for at in doors: g.box(Vector3(at.x, 0.03, at.y), Vector3(1.1, 0.04, 0.7), Color("#6d5a48"))      # a mat
	var taken: Array = pieces.map(func(q): return Rect2(q.at.x - q.size.x / 2, q.at.z - q.size.z / 2, q.size.x, q.size.z).grow(0.1))
	for at in doors: taken.append(Rect2(at - Vector2(1.2, 1.2), Vector2(2.4, 2.4)))
	if counter.is_finite(): taken.append(Rect2(counter - Vector2(1.3, 0.4), Vector2(2.6, 2.2)))
	var hw := w / 2 - 0.15
	var hd := d / 2 - 0.15
	# Every place along the walls: where, and which way is in. The back and the sides come before the front, which hides them.
	var spots := []
	var front := []
	for side in 4:
		var long := w if side % 2 == 0 else d
		var n := int((long - 0.6) / WIDE)
		for i in n:
			var u := (i - (n - 1) / 2.0) * ((long - 0.6) / n)
			var at: Vector2 = [Vector2(u, -hd), Vector2(-hw, u), Vector2(hw, u), Vector2(u, hd)][[0, 1, 3, 2].find(side)]
			var turn: float = [0.0, PI / 2, PI, -PI / 2][side]
			var mid := at + Vector2(0, DEEP / 2).rotated(-turn)
			var span := Vector2(WIDE - 0.3, DEEP) if side % 2 == 0 else Vector2(DEEP, WIDE - 0.3)
			var box := Rect2(mid - span / 2, span)
			if taken.any(func(r): return r.intersects(box)): continue
			(front if side == 2 else spots).append([at, turn, box])
	for i in range(spots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep = spots[i]
		spots[i] = spots[j]
		spots[j] = keep
	for spot: Array in spots + front:
		if list.is_empty(): break
		if taken.any(func(r): return r.intersects(spot[2])): continue      # two walls meet in a corner
		var low: bool = spot in front
		var what: String = ""
		for i in list.size():
			if not low or list[i] in ["plant", "boxes", "sacks", "bench", "barrel", "produce", "tires", "bin", "paint"]:
				what = list.pop_at(i)
				break
		if what == "": continue
		taken.append(spot[2])
		g.xf = base * Transform3D(Basis(Vector3.UP, spot[1]).scaled(Vector3.ONE * BIG), Vector3(spot[0].x, 0, spot[0].y))
		_draw(g, what, rng)
	g.xf = base


## One thing, with its back to a wall at z = 0 and the room toward z+.
static func _draw(g: Mesher, what: String, rng: RandomNumberGenerator) -> void:
	var bright := [Color("#d95d4b"), Color("#3f78c4"), Color("#e8c08a"), Color("#5a9e6f"), Color("#8d63b0"), Color("#f0bf3f")]
	var any := func() -> Color: return bright[rng.randi_range(0, bright.size() - 1)]
	var wood := Color("#8a5f3f")
	var steel: Color = Palettes.STEEL
	var white := Color("#f1f1ec")
	var dark: Color = Palettes.DARK
	match what:
		"tv":
			g.box(Vector3(0, 0.25, 0.3), Vector3(1.3, 0.5, 0.45), wood)
			g.box(Vector3(0, 0.95, 0.2), Vector3(1.2, 0.75, 0.1), dark)
			g.box(Vector3(0, 0.95, 0.26), Vector3(1.05, 0.62, 0.02), Color("#7fc8e8"), Mesher.GLOW)
		"bookcase":
			g.box(Vector3(0, 0.75, 0.2), Vector3(1.2, 1.5, 0.35), wood.darkened(0.2))
			for row in 3:
				var x := -0.52
				while x < 0.5:
					var wide := rng.randf_range(0.07, 0.15)
					g.box(Vector3(x + wide / 2, 0.3 + row * 0.45, 0.34), Vector3(wide, rng.randf_range(0.24, 0.36), 0.12), any.call())
					x += wide + 0.015
		"bath":
			g.box(Vector3(0, 0.3, 0.48), Vector3(1.35, 0.6, 0.85), white)
			g.box(Vector3(0, 0.61, 0.48), Vector3(1.15, 0.02, 0.65), Color("#8fd8e6"))
			g.box(Vector3(-0.6, 0.85, 0.1), Vector3(0.08, 0.35, 0.08), steel)
		"toilet":
			g.box(Vector3(0, 0.6, 0.15), Vector3(0.55, 0.55, 0.22), white)
			g.drum(Vector3(0, 0, 0.5), 0.2, 0.28, 0.45, 8, white)
		"wardrobe":
			g.box(Vector3(0, 0.8, 0.3), Vector3(1.2, 1.6, 0.55), wood)
			g.box(Vector3(0, 0.8, 0.59), Vector3(0.04, 1.45, 0.02), dark)
			for s in [-0.15, 0.15]: g.box(Vector3(s, 0.85, 0.6), Vector3(0.06, 0.2, 0.04), Palettes.GOLD)
		"lamp":
			g.box(Vector3(0, 0.65, 0.35), Vector3(0.07, 1.3, 0.07), dark)
			g.drum(Vector3(0, 1.2, 0.35), 0.34, 0.2, 0.35, 8, Color("#ffe2a0"), Mesher.GLOW)
		"picture":
			var high := rng.randf_range(0.6, 0.85)
			g.box(Vector3(0, high, 0.04), Vector3(rng.randf_range(0.55, 1.0), 0.5, 0.06), Palettes.GOLD)
			g.box(Vector3(0, high, 0.08), Vector3(0.45, 0.36, 0.02), any.call())
		"plant":
			g.drum(Vector3(0, 0, 0.4), 0.26, 0.22, 0.4, 6, Color("#a8744a"))
			g.blob(Vector3(0, 0.8, 0.4), Vector3(0.36, 0.52, 0.36), Color("#5f9a62"), rng.randi_range(0, 9))
		"washer":
			g.box(Vector3(0, 0.45, 0.38), Vector3(0.8, 0.9, 0.65), white)
			g.box(Vector3(0, 0.45, 0.72), Vector3(0.45, 0.45, 0.03), Color("#3c4a58"))
		"boxes":
			for i in 3: g.box(Vector3([-0.32, 0.3, -0.05][i], [0.27, 0.22, 0.72][i], 0.42), Vector3([0.6, 0.55, 0.5][i], [0.54, 0.44, 0.36][i], 0.55), Color("#b98a55").darkened(0.07 * i))
		"jukebox":
			g.box(Vector3(0, 0.7, 0.3), Vector3(0.95, 1.4, 0.5), Color("#a33b3b"))
			g.box(Vector3(0, 1.1, 0.56), Vector3(0.7, 0.35, 0.03), Color("#ffd27a"), Mesher.GLOW)
			for s in [-0.4, 0.4]: g.box(Vector3(s, 0.6, 0.57), Vector3(0.09, 1.0, 0.03), Color("#7fe0ff"), Mesher.GLOW)
		"menu", "board":
			g.box(Vector3(0, 0.85, 0.05), Vector3(1.3, 0.75, 0.08), wood)
			g.box(Vector3(0, 0.85, 0.1), Vector3(1.18, 0.63, 0.02), Color("#2f5f4a") if what == "menu" else Color("#d9c9a0"))
			for i in 7: g.box(Vector3(-0.42 + (i % 4) * 0.28, 1.0 - (i / 4) * 0.28, 0.12), Vector3(0.2, 0.05 if what == "menu" else 0.2, 0.01), white)
		"coats":
			g.box(Vector3(0, 0.7, 0.3), Vector3(0.07, 1.4, 0.07), dark)
			for s in [-0.2, 0.2]: g.box(Vector3(s, 1.0, 0.3), Vector3(0.28, 0.6, 0.18), any.call())
		"stove":
			g.box(Vector3(0, 0.45, 0.38), Vector3(1.2, 0.9, 0.65), steel)
			g.drum(Vector3(-0.3, 0.9, 0.38), 0.2, 0.2, 0.3, 8, dark)
			g.drum(Vector3(0.3, 0.9, 0.38), 0.24, 0.24, 0.07, 10, dark)
			g.box(Vector3(0, 0.35, 0.72), Vector3(0.7, 0.3, 0.02), dark)
			g.box(Vector3(0, 1.5, 0.3), Vector3(1.2, 0.3, 0.5), steel.darkened(0.2))
		"sink":
			g.box(Vector3(0, 0.45, 0.32), Vector3(1.0, 0.9, 0.55), white)
			g.box(Vector3(0, 0.91, 0.34), Vector3(0.65, 0.03, 0.38), Color("#8fd8e6"))
			g.box(Vector3(0, 1.08, 0.12), Vector3(0.07, 0.32, 0.07), steel)
		"prep":
			g.box(Vector3(0, 0.8, 0.45), Vector3(1.35, 0.08, 0.7), steel.lightened(0.2))
			for s in [-0.6, 0.6]: g.box(Vector3(s, 0.4, 0.45), Vector3(0.08, 0.8, 0.6), steel)
			for i in 3: g.blob(Vector3(-0.35 + i * 0.33, 0.95, 0.45), Vector3(0.12, 0.1, 0.12), any.call(), i)
		"shelves":
			for y in [0.1, 0.6, 1.1]:
				g.box(Vector3(0, y, 0.3), Vector3(1.35, 0.06, 0.5), steel)
				for i in 3:
					if rng.randf() < 0.8: g.box(Vector3(-0.44 + i * 0.44, y + 0.18, 0.3), Vector3(0.34, rng.randf_range(0.2, 0.34), 0.34), [Color("#b98a55"), Color("#8fa3b0"), Color("#c98a55")][rng.randi_range(0, 2)])
			for s in [-0.66, 0.66]: g.box(Vector3(s, 0.7, 0.3), Vector3(0.05, 1.4, 0.5), dark)
		"bin": g.drum(Vector3(0, 0, 0.4), 0.28, 0.34, 0.7, 8, Color("#3f6f5f"))
		"sacks":
			for i in 3: g.blob(Vector3([-0.35, 0.32, 0.0][i], [0.28, 0.26, 0.66][i], 0.42), Vector3(0.34, 0.3, 0.32), Color("#cbb27f").darkened(0.06 * i), i + 3)
		"barrel":
			for s in [-0.34, 0.36]:
				g.drum(Vector3(s, 0, 0.4), 0.3, 0.3, 0.8, 10, wood)
				for y in [0.15, 0.6]: g.drum(Vector3(s, y, 0.4), 0.32, 0.32, 0.07, 10, dark)
		"darts":
			g.box(Vector3(0, 0.85, 0.05), Vector3(0.85, 0.85, 0.06), dark)
			for i in 3: g.box(Vector3(0, 0.85, 0.09 + i * 0.012), Vector3.ONE * (0.66 - i * 0.22) * Vector3(1, 1, 0.02), [white, Color("#c43a3a"), Color("#2f8f5f")][i])
		"neon":
			g.box(Vector3(0, 0.95, 0.06), Vector3(1.1, 0.09, 0.05), Color("#ff6fa8"), Mesher.GLOW)
			g.box(Vector3(-0.2, 0.7, 0.06), Vector3(0.6, 0.09, 0.05), Color("#6fe8ff"), Mesher.GLOW)
		"cooler":
			g.box(Vector3(0, 0.5, 0.3), Vector3(0.45, 1.0, 0.4), white)
			g.drum(Vector3(0, 1.0, 0.3), 0.18, 0.18, 0.45, 8, Color("#7fc8e8"))
		"flag":
			g.box(Vector3(-0.35, 0.8, 0.3), Vector3(0.06, 1.6, 0.06), Palettes.GOLD)
			g.box(Vector3(0.08, 1.35, 0.3), Vector3(0.8, 0.45, 0.04), Color("#3a5fa8"))
		"files":
			for i in 3:
				g.box(Vector3(-0.44 + i * 0.44, 0.6, 0.3), Vector3(0.42, 1.2, 0.5), steel.darkened(0.08 * (i % 2)))
				for k in 3: g.box(Vector3(-0.44 + i * 0.44, 0.25 + k * 0.38, 0.57), Vector3(0.18, 0.05, 0.03), dark)
		"bench":
			g.box(Vector3(0, 0.4, 0.4), Vector3(1.35, 0.1, 0.45), wood)
			g.box(Vector3(0, 0.75, 0.14), Vector3(1.35, 0.45, 0.08), wood)
			for s in [-0.55, 0.55]: g.box(Vector3(s, 0.18, 0.4), Vector3(0.1, 0.36, 0.4), dark)
		"atm":
			g.box(Vector3(0, 0.75, 0.25), Vector3(0.75, 1.5, 0.4), Color("#3f78c4"))
			g.box(Vector3(0, 1.1, 0.46), Vector3(0.5, 0.35, 0.02), Color("#bff5ef"), Mesher.GLOW)
			g.box(Vector3(0, 0.75, 0.5), Vector3(0.5, 0.06, 0.12), dark)
		"clock":
			g.box(Vector3(0, 0.9, 0.05), Vector3(0.65, 0.65, 0.07), wood)
			g.box(Vector3(0, 0.9, 0.09), Vector3(0.52, 0.52, 0.02), white)
			g.box(Vector3(0, 0.98, 0.11), Vector3(0.04, 0.2, 0.01), dark)
			g.box(Vector3(0.09, 0.9, 0.11), Vector3(0.18, 0.04, 0.01), dark)
		"vault":
			g.box(Vector3(0, 0.75, 0.1), Vector3(1.45, 1.5, 0.18), dark)
			g.box(Vector3(0, 0.75, 0.24), Vector3(1.15, 1.2, 0.14), steel)
			for a in 3: g.box(Vector3(0, 0.75, 0.34), Vector3(0.75, 0.07, 0.05), Palettes.GOLD, 1.0, 0.0, false, Basis(Vector3.BACK, a * PI / 3))
		"cross":
			g.box(Vector3(0, 0.85, 0.05), Vector3(0.75, 0.75, 0.06), white)
			g.box(Vector3(0, 0.85, 0.09), Vector3(0.5, 0.16, 0.02), Color("#d64545"))
			g.box(Vector3(0, 0.85, 0.095), Vector3(0.16, 0.5, 0.02), Color("#d64545"))
		"medicine":
			g.box(Vector3(0, 0.65, 0.22), Vector3(1.1, 1.3, 0.38), white)
			for i in 8: g.drum(Vector3(-0.38 + (i % 4) * 0.25, 0.55 + (i / 4) * 0.4, 0.42), 0.07, 0.07, 0.18, 6, any.call())
		"screen":
			for s in [-0.45, 0.0, 0.45]: g.box(Vector3(s, 0.7, 0.5), Vector3(0.42, 1.2, 0.05), Color("#bfe3da"), 1.0, 0.0, false, Basis(Vector3.UP, 0.35 if s == 0.0 else -0.25))
		"bed":
			g.box(Vector3(0, 0.3, 0.48), Vector3(1.4, 0.35, 0.8), Color("#dfe6ee"))
			g.box(Vector3(0.12, 0.5, 0.48), Vector3(1.05, 0.08, 0.82), any.call())
			g.box(Vector3(-0.55, 0.54, 0.48), Vector3(0.28, 0.14, 0.55), white)
		"produce":
			g.box(Vector3(0, 0.35, 0.42), Vector3(1.35, 0.7, 0.7), wood)
			var col: Color = [Color("#d8453c"), Color("#f0a13f"), Color("#7fbf5a"), Color("#f0d03f"), Color("#8d63b0")][rng.randi_range(0, 4)]
			for i in 10: g.blob(Vector3(-0.5 + (i % 5) * 0.25, 0.77, 0.25 + (i / 5) * 0.32), Vector3(0.13, 0.12, 0.13), col, i)
		"coolers":
			g.box(Vector3(0, 0.75, 0.25), Vector3(1.35, 1.5, 0.42), white)
			g.box(Vector3(0, 0.75, 0.47), Vector3(1.18, 1.3, 0.02), Color("#9fd8ea"), Mesher.GLOW)
			for i in 12: g.box(Vector3(-0.45 + (i % 4) * 0.3, 0.35 + (i / 4) * 0.42, 0.5), Vector3(0.14, 0.28, 0.03), any.call())
		"guitar":
			g.box(Vector3(0, 0.65, 0.1), Vector3(0.5, 0.55, 0.1), any.call())
			g.box(Vector3(0, 1.15, 0.1), Vector3(0.09, 0.6, 0.06), wood)
			g.box(Vector3(0, 0.65, 0.16), Vector3(0.14, 0.14, 0.02), dark)
		"tools":
			g.box(Vector3(0, 0.8, 0.05), Vector3(1.35, 1.0, 0.08), Color("#c9a878"))
			for i in 5:
				var x := -0.52 + i * 0.26
				g.box(Vector3(x, 0.75, 0.13), Vector3(0.05, 0.55, 0.05), wood.darkened(0.2))
				g.box(Vector3(x, 1.05, 0.13), Vector3([0.2, 0.12, 0.16, 0.08, 0.2][i], 0.12, 0.08), [steel, Color("#d95d4b"), steel, dark, Color("#3f78c4")][i])
		"paint":
			for i in 7: g.drum(Vector3(-0.45 + (i % 4) * 0.3 + (i / 4) * 0.15, (i / 4) * 0.34, 0.4), 0.14, 0.14, 0.32, 8, any.call())
		"lumber":
			for i in 9: g.box(Vector3((i % 3 - 1) * 0.07, 0.07 + (i / 3) * 0.13, 0.22 + (i % 3) * 0.22), Vector3(1.4, 0.1, 0.18), Color("#d9b27a").darkened(0.07 * ((i * 5) % 4)))
		"ladder":
			for s in [-0.25, 0.25]: g.box(Vector3(s, 0.85, 0.2), Vector3(0.07, 1.7, 0.07), Color("#f0bf3f"))
			for i in 5: g.box(Vector3(0, 0.25 + i * 0.3, 0.2), Vector3(0.5, 0.05, 0.06), Color("#f0bf3f"))
		"hose":
			g.drum(Vector3(0, 0, 0.4), 0.35, 0.35, 0.18, 12, Color("#c9b487"))
			g.drum(Vector3(0, 0.18, 0.4), 0.3, 0.3, 0.18, 12, Color("#b8a477"))
			g.drum(Vector3(0, 0.36, 0.4), 0.1, 0.1, 0.12, 8, Palettes.GOLD)
		"gear":
			g.box(Vector3(0, 0.75, 0.15), Vector3(1.2, 1.5, 0.12), Color("#7f221c"))
			for s in [-0.3, 0.3]:
				g.box(Vector3(s, 0.75, 0.3), Vector3(0.42, 0.7, 0.16), Color("#d0a12c"))
				g.blob(Vector3(s, 1.3, 0.3), Vector3(0.19, 0.15, 0.19), Color("#cf2f22"), 1)
				g.box(Vector3(s, 0.12, 0.35), Vector3(0.3, 0.24, 0.3), dark)
		"tires":
			for i in 3: g.drum(Vector3(-0.2, i * 0.22, 0.45), 0.38, 0.38, 0.2, 10, dark)
			g.drum(Vector3(0.45, 0, 0.45), 0.36, 0.36, 0.2, 10, dark)
