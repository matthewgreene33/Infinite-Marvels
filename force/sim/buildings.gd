extends RefCounted
## Builds a hollow building out of chunks: brick walls laid like real bricks, windows, floors,
## one inside wall and some furniture. Holes come out ragged because the rows are offset.

const ForceSim = preload("force_sim.gd")

const FLOOR_HEIGHT := 3.0
const ROW := 0.5
const THICK := 0.3


## at is the corner with the smallest x and z. size is metres along x and z.
static func add(sim: ForceSim, at: Vector3, size: Vector2, floors: int) -> int:
	var b := sim.building_chunks.size()
	sim.building_chunks.append([])
	var tall := floors * FLOOR_HEIGHT + ROW * 2
	for side in 2:
		_wall(sim, b, at + Vector3(side * (size.x - THICK), 0, 0), size.y, Vector3.BACK, floors, tall, side == 0)
	for side in 2:
		_wall(sim, b, at + Vector3(THICK, 0, side * (size.y - THICK)), size.x - THICK * 2, Vector3.RIGHT, floors, tall, false)
	var nx := int(size.x) - 1
	var nz := int(size.y) - 1
	var tile := Vector3((size.x - THICK * 2) / nx, 0.2, (size.y - THICK * 2) / nz)
	for f in range(1, floors + 1):
		for i in nx:
			for j in nz:
				sim.add_chunk(b, at + Vector3(THICK + (i + 0.5) * tile.x, f * FLOOR_HEIGHT - 0.1, THICK + (j + 0.5) * tile.z), tile, "slab")
	# A thin inside wall across the middle, with a doorway near one end
	var wall := sim.walls
	sim.walls += 1
	for f in floors:
		for j in nz:
			if j == 1:
				continue
			for k in 3:
				var h := 0.9333
				sim.add_chunk(b, at + Vector3(size.x * 0.55, f * FLOOR_HEIGHT + (k + 0.5) * h, THICK + (j + 0.5) * tile.z),
						Vector3(0.12, h, tile.z), "board", wall)
	# Furniture
	for f in floors:
		for j in range(1, nz, 2):
			var y := f * FLOOR_HEIGHT
			var z := at.z + THICK + (j + 0.5) * tile.z
			sim.add_chunk(b, Vector3(at.x + size.x * 0.3, y + 0.4, z), Vector3(0.7, 0.8, 1.2), "wood")
			sim.add_chunk(b, Vector3(at.x + size.x * 0.82, y + 0.9, z), Vector3(0.4, 1.8, 0.9), "wood")
	return b


static func _wall(sim: ForceSim, b: int, start: Vector3, length: float, along: Vector3, floors: int, tall: float, door: bool) -> void:
	var wall := sim.walls
	sim.walls += 1
	var out := Vector3(THICK, 0, 0) if along == Vector3.BACK else Vector3(0, 0, THICK)
	# Window openings, [from, to] along the wall
	var holes: Array = []
	var n := int(length / 2.8)
	for i in n:
		var mid := (i + 0.5) * length / n
		holes.append([mid - 0.55, mid + 0.55])
	var rows := int(tall / ROW)
	for r in rows:
		var f := r / 6
		var in_floor := r % 6
		var y := (r + 0.5) * ROW
		var open: Array = []
		if f < floors and in_floor >= 2 and in_floor <= 4:
			open = holes
		elif door and r < 2:
			open = holes.slice(0, 1)
		var u := -0.5 if r % 2 == 1 else 0.0
		while u < length - 0.01:
			var a := maxf(u, 0.0)
			var e := minf(u + 1.0, length)
			for piece: Array in _cut(a, e, open):
				_put(sim, b, start, along, out, piece[0], piece[1], y, ROW, THICK, "brick", wall)
			u += 1.0
		if not open.is_empty() and in_floor == 3:
			for h: Array in open:
				_put(sim, b, start, along, out, h[0], h[1], y, ROW * 3, 0.08, "glass", wall)
		if door and r == 0:
			_put(sim, b, start, along, out, holes[0][0], holes[0][1], ROW, ROW * 2, 0.1, "wood", wall)


static func _put(sim: ForceSim, b: int, start: Vector3, along: Vector3, out: Vector3, a: float, e: float, y: float,
		high: float, thick: float, mat: String, wall: int) -> void:
	var size := along * (e - a) + out.normalized() * thick + Vector3(0, high, 0)
	sim.add_chunk(b, start + along * (a + e) * 0.5 + out * 0.5 + Vector3(0, y, 0), size, mat, wall)


static func _cut(a: float, e: float, holes: Array) -> Array:
	var out: Array = [[a, e]]
	for h: Array in holes:
		var next: Array = []
		for p: Array in out:
			if h[1] <= p[0] or h[0] >= p[1]:
				next.append(p)
				continue
			if h[0] - p[0] > 0.05:
				next.append([p[0], h[0]])
			if p[1] - h[1] > 0.05:
				next.append([h[1], p[1]])
		out = next
	return out
