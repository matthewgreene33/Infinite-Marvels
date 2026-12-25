class_name PowerQuake
extends Node3D
## What a shaken wall does: it cracks loose, topples and lies there. The simulation has already said which walls and windows go.
## Give it time with tick(), like PowerShow. All the pieces are one draw call.

## Powers that shake the buildings with the body itself: up, and down on the road with both fists.
const SLAMS := ["strength", "giant", "angry_strength", "like_elephant", "unstoppable", "horns", "inner_beast", "shaking", "earth", "like_mole"]

## Up on the toes with both fists over the head, then down on one knee with both of them in the road.
const RAISED := {"lean": -0.22, "drop": 0.0, "twist": 0.0, "stance": 0.2, "wide": 0.24, "nod": -0.15, "l": Vector3(0.1, 0.66, 0.02), "r": Vector3(-0.1, 0.66, 0.02)}
const COILED := {"lean": 0.36, "drop": 0.46, "twist": 0.0, "stance": 0.3, "wide": 0.28, "nod": -0.3, "l": Vector3(0.42, -0.36, -0.3), "r": Vector3(-0.42, -0.36, -0.3)}
const DOWN := {"lean": 1.02, "drop": 0.52, "twist": 0.0, "stance": 0.5, "wide": 0.3, "nod": -0.4, "l": Vector3(0.15, -0.5, 0.56), "r": Vector3(-0.15, -0.5, 0.56)}

const FAST := 16.0           # m/s, how fast the shaking runs along the ground
const ACROSS := 5            # pieces in the width of one panel
const UP := 6                # and in its height
const PULL := 9.81

var still := false            # everything has come to rest. It lies there for as long as the fight is watched
var _at := PackedVector3Array()
var _way := PackedVector3Array()
var _turn: Array = []        # [basis, spin, size, seconds until it lets go, floor under it]
var _mm := MultiMesh.new()
var _time := 0.0
var _dice := RandomNumberGenerator.new()


## How long until the shaking has gone from one place to another.
static func reaches(from: Vector3, to: Vector3) -> float: return Vector2(to.x - from.x, to.z - from.z).length() / FAST


## `panels`: [middle of its foot, the way it faces, colour, is it glass]. They let go from the bottom up, so the top comes down on the rest.
func setup(panels: Array, strength: float) -> void:
	top_level = true
	_dice.seed = panels.size() * 31 + int(strength)
	var box := BoxMesh.new()
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.vertex_color_is_srgb = true
	stone.roughness = 0.95
	box.material = stone
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = box
	_mm.instance_count = panels.size() * ACROSS * UP
	var hard := 0.75 + 0.005 * strength
	var n := 0
	for p in panels:
		var out: Vector3 = p[1]
		var side := Vector3.UP.cross(out)
		var glass: bool = p[3]
		for i in UP:
			for k in ACROSS:
				var big := Vector3(2.0 / ACROSS, Geo.FLOOR_H / UP, 0.24) * _dice.randf_range(0.72, 1.0)
				if glass: big = Vector3(big.x * 0.6, big.y * 0.8, 0.04)
				var shift := 0.5 * float(i % 2) - 0.25          # laid like bricks
				_at.append(p[0] + side * ((k + 0.5 + shift) * 2.0 / ACROSS - 1.0) + Vector3.UP * (i + 0.5) * Geo.FLOOR_H / UP)
				_way.append((out * _dice.randf_range(0.2, 1.5) + side * _dice.randf_range(-0.4, 0.4)) * hard + Vector3.UP * _dice.randf_range(-0.3, 1.1))
				_turn.append([Basis(side, Vector3.UP, out), Vector3(_dice.randf_range(-5, 5), _dice.randf_range(-3, 3), _dice.randf_range(-5, 5)), big, 0.045 * i + _dice.randf_range(0.0, 0.1), p[0].y])
				_mm.set_instance_color(n, (p[2] as Color).darkened(_dice.randf_range(0.0, 0.28)))
				n += 1
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	add_child(node)
	_draw()


func tick(dt: float) -> void:
	if still: return
	_time += dt
	var moving := 0
	for i in _at.size():
		var t: Array = _turn[i]
		if _time < t[3]:
			moving += 1
			continue
		var low: float = t[4] + t[2].y * 0.4
		if _at[i].y <= low + 0.001 and _way[i].length() < 0.25: continue
		moving += 1
		_way[i].y -= PULL * dt
		_at[i] += _way[i] * dt
		t[0] = Basis.from_euler(t[1] * dt) * t[0]
		if _at[i].y < low:
			_at[i].y = low
			_way[i] = Vector3(_way[i].x * 0.4, absf(_way[i].y) * 0.22 if absf(_way[i].y) > 1.0 else 0.0, _way[i].z * 0.4)
			t[1] *= 0.35
	_draw()
	still = moving == 0


func _draw() -> void:
	for i in _at.size():
		var t: Array = _turn[i]
		_mm.set_instance_transform(i, Transform3D((t[0] as Basis).orthonormalized() * Basis.from_scale(t[2]), _at[i]))
