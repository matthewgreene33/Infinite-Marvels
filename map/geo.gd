class_name Geo
extends RefCounted
## Small shared helpers for reading a map. Metres, x east, z south.

const WALK := 2.0        # pavement width
const FLOOR_H := 3.2
const DIRS := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]  # north east south west

static func v(a: Array) -> Vector2: return Vector2(a[0], a[1])
static func rect(a: Array) -> Rect2: return Rect2(a[0], a[1], a[2], a[3])
static func from(r: Rect2) -> Array: return [r.position.x, r.position.y, r.size.x, r.size.y]
## One bay is one wall panel, as wide as one tile of the simulation, so windows line up with what people can see through.
static func bays(length: float) -> int: return maxi(2, roundi(length / 2.0))
