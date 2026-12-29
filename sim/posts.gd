extends RefCounted
## The trees and lamp posts along the streets. Nobody and nothing passes through them, and they do not give way.
## They are the ones the map draws, read once from it. They follow from the seed, so no save holds them.

const THICK := {"tree": 0.2, "lamp": 0.09}          # metres, from the middle to the bark
const TALL := {"tree": 3.4, "lamp": 4.2}
const NAMES := {"tree": "tree", "lamp": "lamp post"}
const BODY := 0.25                                  # half as wide as somebody's shoulders

var w
var _tiles := {}             # tile -> the posts on it or at its corners, as [x, z, thick, tall, name]
var _read := false


func _init(world) -> void:
	w = world


## The posts on this tile and at its corners.
func near(t: Vector2i) -> Array:
	if not _read: _find()
	return _tiles.get(t, [])


func _find() -> void:
	_read = true
	var m: float = w.TILE_METRES
	for q in w.map.to_im_map(w.places, w.seed_used).props:
		if not THICK.has(q.kind): continue
		var post := [q.pos[0], q.pos[1], THICK[q.kind], TALL[q.kind], NAMES[q.kind]]
		var middle := Vector2(q.pos[0], q.pos[1]) / m
		# A tile counts if the post is within half a metre of it.
		var from := Vector2i((middle - Vector2.ONE * 0.25).floor())
		var to := Vector2i((middle + Vector2.ONE * 0.25).floor())
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				var t := Vector2i(x, y)
				if not _tiles.has(t): _tiles[t] = []
				_tiles[t].append(post)


## Where somebody going this way for `far` metres meets the first post: {"metres", "what"}, or nothing.
func stop_from(t: Vector2i, at: Vector2, way: Vector2, far: float) -> Dictionary:
	var out := {}
	for p in near(t):
		var to := Vector2(p[0], p[1]) - at
		var along := to.dot(way)
		if along <= 0.0: continue                 # behind them already
		var wide: float = p[2] + BODY
		var aside := absf(to.cross(way))
		if aside >= wide: continue
		var meets := maxf(along - sqrt(wide * wide - aside * aside), 0.0)
		if meets <= far and meets < out.get("metres", INF): out = {"metres": meets, "what": p[4]}
	return out
