class_name Weather
extends Node3D
## How the sky the simulation reports looks: light, haze, wet streets, falling rain and distant lightning.
## CityView asks for the numbers; this only blends them and draws the rain.

const LOOK := {
	clear = {gloom = 0.0, haze = 0.0, wet = 0.0, rain = 0.0, warm = 0.0},
	rain = {gloom = 0.45, haze = 0.3, wet = 0.8, rain = 0.5, warm = 0.0},
	storm = {gloom = 0.75, haze = 0.42, wet = 1.0, rain = 1.0, warm = 0.0},
	fog = {gloom = 0.3, haze = 1.0, wet = 0.25, rain = 0.0, warm = 0.0},
	snow = {gloom = 0.2, haze = 0.45, wet = 0.0, rain = 0.55, warm = 0.0, white = 1.0},
	heat = {gloom = 0.0, haze = 0.12, wet = 0.0, rain = 0.0, warm = 1.0}}
const DROPS := 1400
const ROOFS := 8             # as many as in rain.gdshader

var kind := "clear"
var now := {gloom = 0.0, haze = 0.0, wet = 0.0, rain = 0.0, warm = 0.0, white = 0.0}
var flash := 0.0
var _flakes := 0.0           # what is falling, or fell last: 1 for snow
var _next := 5.0
var _mat := ShaderMaterial.new()
var _drops := MeshInstance3D.new()
var _luck := RandomNumberGenerator.new()   # only for how it looks


func _init() -> void:
	_luck.seed = 1
	var spots := PackedVector3Array()
	var ends := PackedVector2Array()
	var turns := PackedVector2Array()
	for i in DROPS:
		var at := Vector3(_luck.randf(), _luck.randf(), _luck.randf())
		for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			spots.append(at)
			ends.append(Vector2(k[0], k[1]))
			turns.append(Vector2(float(i) / DROPS, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = ends
	arrays[Mesh.ARRAY_TEX_UV2] = turns
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mat.shader = load("res://view/rain.gdshader")
	_drops.mesh = mesh
	_drops.material_override = _mat
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)   # the shader moves it, so never cull it
	_drops.hide()
	add_child(_drops)


func turn(to: String, at_once := false) -> void:
	kind = to if LOOK.has(to) else "clear"
	if kind in ["rain", "storm", "snow"]: _flakes = 1.0 if kind == "snow" else 0.0
	if at_once: now = LOOK[kind].merged({white = 0.0})


func tick(dt: float) -> void:
	var k := 1.0 - exp(-0.9 * dt)
	for q in now: now[q] = lerpf(now[q], LOOK[kind].get(q, 0.0), k * (0.35 if q == "white" else 1.0))   # snow takes a while to settle
	flash = maxf(0.0, flash - dt * 2.5)
	if kind == "storm":
		_next -= dt
		if _next < 0.0:
			flash = 1.0
			_next = _luck.randf_range(6.0, 13.0)   # rare and soft, never a strobe


## `under` is the roofs that are open to view, nearest first: [distance, ground they cover, height].
func follow(focus: Vector3, reach: float, under: Array = []) -> void:
	var ground := PackedVector4Array()
	var high := PackedFloat32Array()
	for i in ROOFS:
		ground.append(under[i][1] if i < under.size() else Vector4.ZERO)
		high.append(under[i][2] if i < under.size() else 0.0)
	_mat.set_shader_parameter("under", ground)
	_mat.set_shader_parameter("high", high)
	_drops.visible = now.rain > 0.02
	var wide := clampf(reach * 1.3, 24.0, 420.0)
	_mat.set_shader_parameter("middle", focus)
	_mat.set_shader_parameter("span", Vector3(wide, clampf(reach * 0.8, 20.0, 260.0), wide))
	var near := clampf((reach - 10.0) / 60.0, 0.0, 1.0)      # up close: fewer and finer, so it does not curtain the people off
	_mat.set_shader_parameter("amount", now.rain * lerpf(0.4, 1.0, near))
	_mat.set_shader_parameter("fine", lerpf(0.4, 1.0, near))
	_mat.set_shader_parameter("snow", _flakes)
