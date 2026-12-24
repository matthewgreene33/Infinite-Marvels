class_name PowerFx
extends Node3D
## Draws one power use. It only reads event.d.fx and never touches the simulation.
##   add_child(PowerFx.from_event(event.d.fx, tile_to_metres))
## Frees itself when done. Pass seconds = 0 to keep it, for screenshots.

const TILE := 2.0

var _age := 0.0
var _seconds := 1.6
var _spin: Array[Node3D] = []
var _fade: Array[StandardMaterial3D] = []


## fx is event.d.fx: color, effect, shape, verb, rank, from [x, y], to [[x, y], ...] in tiles.
static func from_event(fx: Dictionary, seconds := 1.6, ground := 0.0) -> PowerFx:
	var node := PowerFx.new()
	node._seconds = seconds
	var start := _metres(fx.from, ground)
	var color := Color(fx.color)
	node._marker(start, color, fx.rank)
	match fx.shape:
		"beam":
			for to: Array in fx.to:
				node._beam(start + Vector3.UP * 1.4, _metres(to, ground) + Vector3.UP * 1.2, color)
		"aura":
			node._ring(start, 7.0, color)
			node._ring(start, 4.0, color)
		_:
			node._ring(start, 1.6, color)
	for to: Array in fx.to:
		node._target_sign(fx.verb, _metres(to, ground), color)
		node._bits(fx.effect, _metres(to, ground), color)
	return node


func _process(delta: float) -> void:
	_age += delta
	for node: Node3D in _spin:
		node.rotate_y(delta * 2.0)
	if _seconds <= 0.0:
		return
	var left := clampf(1.0 - _age / _seconds, 0.0, 1.0)
	for mat: StandardMaterial3D in _fade:
		mat.albedo_color.a = mat.get_meta("alpha") * left
	if left <= 0.0:
		queue_free()


## A thin column that can be found from the skyline. Taller for higher ranks.
func _marker(at: Vector3, color: Color, rank: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.1
	mesh.bottom_radius = 0.35
	mesh.height = 16.0 + 10.0 * rank
	mesh.radial_segments = 6
	_add(mesh, at + Vector3.UP * mesh.height * 0.5, color, 0.45)


func _beam(a: Vector3, b: Vector3, color: Color) -> void:
	if a.distance_to(b) < 0.1:
		return
	for size: Array in [[0.1, 1.0], [0.32, 0.35]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = size[0]
		mesh.bottom_radius = size[0]
		mesh.height = a.distance_to(b)
		mesh.radial_segments = 6
		var node := _add(mesh, (a + b) * 0.5, color, size[1])
		node.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


func _ring(at: Vector3, radius: float, color: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius * 0.93
	mesh.rings = 24
	mesh.ring_segments = 4
	_add(mesh, at + Vector3.UP * 0.15, color, 0.85)


## One simple solid per verb, so what happened can be read without text.
func _target_sign(verb: String, at: Vector3, color: Color) -> void:
	var up := at + Vector3.UP * 3.4
	match verb:
		"move":
			for i in 3:
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.45 - i * 0.08
				cone.height = 0.6
				cone.radial_segments = 4
				_add(cone, up + Vector3.UP * i * 0.65, color, 0.95)
		"break":
			for i in 7:
				var shard := PrismMesh.new()
				shard.size = Vector3(0.35, 1.0, 0.2)
				var angle := TAU * i / 7.0
				var node := _add(shard, at + Vector3(cos(angle) * 1.2, 1.4, sin(angle) * 1.2), color, 0.95)
				node.rotation = Vector3(0.0, -angle, -PI / 3.0)
		"shield":
			var dome := SphereMesh.new()
			dome.radius = 1.7
			dome.height = 3.4
			dome.radial_segments = 8
			dome.rings = 4
			_add(dome, at + Vector3.UP * 1.0, color, 0.4)
		"heal":
			for size: Vector3 in [Vector3(1.3, 0.4, 0.4), Vector3(0.4, 1.3, 0.4)]:
				var bar := BoxMesh.new()
				bar.size = size
				_spin.append(_add(bar, up, color, 0.95))
		"copy":
			for x: float in [-0.45, 0.45]:
				var body := CapsuleMesh.new()
				body.radius = 0.3
				body.height = 1.5
				body.radial_segments = 6
				_add(body, up + Vector3(x, 0, 0), color, 0.95 if x > 0.0 else 0.4)
		"sense", "control":
			for tilt: float in [0.0, PI / 2.0]:
				var ring := TorusMesh.new()
				ring.outer_radius = 0.8
				ring.inner_radius = 0.66
				ring.rings = 12
				ring.ring_segments = 4
				var node := _add(ring, up, color, 0.95)
				node.rotation.x = tilt
				_spin.append(node)
		"change":
			var gem := SphereMesh.new()
			gem.radius = 0.6
			gem.height = 1.5
			gem.radial_segments = 4
			gem.rings = 1
			_spin.append(_add(gem, up, color, 0.95))


## Small pieces that differ by effect: rising, falling or drifting around the target.
func _bits(effect: String, at: Vector3, color: Color) -> void:
	var glows: bool = PowerParts.data().look.effects[effect].glows
	var bits := CPUParticles3D.new()
	var mesh: PrimitiveMesh = BoxMesh.new()
	mesh.size = Vector3.ONE * 0.16
	if effect in ["glass petals", "moth shapes", "frost lace"]:
		mesh = PrismMesh.new()
		mesh.size = Vector3(0.3, 0.3, 0.05)
	elif effect in ["mist", "drifting ink"]:
		mesh = SphereMesh.new()
		mesh.radius = 0.28
		mesh.height = 0.56
		mesh.radial_segments = 6
		mesh.rings = 3
	mesh.material = _material(color if glows else color.darkened(0.25), 0.9)
	bits.mesh = mesh
	bits.amount = 24
	bits.lifetime = 1.2
	bits.preprocess = 0.6
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bits.emission_sphere_radius = 1.0
	bits.gravity = Vector3(0, -3.0 if effect in ["falling dust", "glass petals"] else 1.5, 0)
	bits.initial_velocity_max = 1.5
	bits.spread = 180.0
	bits.angle_max = 360.0
	bits.position = at + Vector3.UP * 1.4
	add_child(bits)


func _add(mesh: PrimitiveMesh, at: Vector3, color: Color, alpha: float) -> MeshInstance3D:
	mesh.material = _material(color, alpha)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _material(color: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.set_meta("alpha", alpha)
	_fade.append(mat)
	return mat


## The middle of a tile, in metres.
static func _metres(tile: Array, ground: float) -> Vector3:
	return Vector3((tile[0] + 0.5) * TILE, ground, (tile[1] + 0.5) * TILE)
