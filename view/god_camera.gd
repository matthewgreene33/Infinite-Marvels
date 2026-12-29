class_name GodCamera
extends Camera3D
## Free god view, from the whole skyline down to one street.
## Touch: drag to move, pinch to zoom, twist to turn, two fingers up or down to tilt.
## Mouse: left drag moves, right drag turns and tilts, wheel zooms. Keys: WASD or arrows, Q and E.

signal tapped(at: Vector3)
signal touched            # the viewer moved the camera by hand

const NEAR := 7.0
var farthest := 330.0      # grows with the city

var focus := Vector3.ZERO
var reach := 150.0        # distance from the focus
var turn := 0.6
var tilt := 0.75          # radians above the horizon
var limits := Rect2(0, 0, 100, 100)
var _goal_reach := 150.0
var _touches := {}
var _moved := 0.0
var _button := 0
var _fly_to := Vector3.INF


func frame_map(m: Dictionary) -> void:
	limits = Rect2(0, 0, m.size[0], m.size[1])
	focus = Vector3(m.size[0] / 2, 0, m.size[1] / 2)
	farthest = maxf(330.0, maxf(m.size[0], m.size[1]) * 1.25)
	reach = clampf(maxf(m.size[0], m.size[1]) * 1.25, NEAR, farthest)
	_goal_reach = reach
	fov = 40
	far = 570 + farthest
	near = 0.5
	settle()


func look(at: Vector3, distance: float, turn_to: float, tilt_to: float) -> void:
	focus = at
	reach = distance
	_goal_reach = distance
	turn = turn_to
	tilt = tilt_to
	settle()


func zoom_to(distance: float) -> void:
	reach = distance
	_goal_reach = distance


## Moves smoothly to a spot. Any touch takes over.
func fly(at: Vector3, distance: float) -> void:
	_fly_to = at
	_goal_reach = distance


func _hand() -> void:
	_fly_to = Vector3.INF
	touched.emit()


func settle() -> void:
	focus.x = clampf(focus.x, limits.position.x, limits.end.x)
	focus.z = clampf(focus.z, limits.position.y, limits.end.y)
	tilt = clampf(tilt, 0.12, 1.5)
	var dir := Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt))
	position = focus + dir * reach + Vector3(0, 1.2, 0)
	look_at(focus + Vector3(0, 1.2, 0))


func _pan(from: Vector2, to: Vector2) -> void:
	var a := ground_at(from)
	var b := ground_at(to)
	if a.is_finite() and b.is_finite(): focus += (a - b).limit_length(reach * 0.5)


## Where a screen point meets the ground. Infinite when it points at the sky.
func ground_at(screen: Vector2) -> Vector3:
	var hit = Plane(Vector3.UP, 0).intersects_ray(project_ray_origin(screen), project_ray_normal(screen))
	return hit if hit != null else Vector3.INF


func _tap(screen: Vector2) -> void:
	if _moved < 12.0:
		var at := ground_at(screen)
		if at.is_finite(): tapped.emit(at)


func _unhandled_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION: return   # touches are handled as touches
	if e is InputEventScreenTouch:
		if e.pressed:
			if _touches.is_empty(): _moved = 0.0
			_touches[e.index] = e.position
		else:
			if _touches.size() == 1: _tap(e.position)
			_touches.erase(e.index)
	elif e is InputEventScreenDrag and _touches.has(e.index):
		var old := _touches.duplicate()
		_touches[e.index] = e.position
		_moved += e.relative.length()
		if _moved > 12.0: _hand()
		if _touches.size() == 1:
			_pan(old[e.index], e.position)
		elif _touches.size() == 2:
			var k := _touches.keys()
			var was: Vector2 = old[k[1]] - old[k[0]]
			var now: Vector2 = _touches[k[1]] - _touches[k[0]]
			if now.length() > 1.0: _goal_reach *= was.length() / now.length()
			reach = clampf(_goal_reach, NEAR, farthest)
			turn += was.angle_to(now)
			tilt += e.relative.y * 0.002
	elif e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: _hand()
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _goal_reach *= 0.88
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _goal_reach *= 1.14
		elif e.pressed:
			_button = e.button_index
			_moved = 0.0
		else:
			if _button == MOUSE_BUTTON_LEFT: _tap(e.position)
			_button = 0
	elif e is InputEventMouseMotion and _button != 0:
		_moved += e.relative.length()
		if _moved > 12.0: _hand()
		if _button == MOUSE_BUTTON_LEFT:
			_pan(e.position - e.relative, e.position)
		else:
			turn -= e.relative.x * 0.006
			tilt += e.relative.y * 0.005


func _process(dt: float) -> void: move(dt)


func move(dt: float) -> void:
	var go := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if go != Vector2.ZERO: _hand()
	if _fly_to.is_finite():
		focus = focus.lerp(_fly_to, 1.0 - exp(-3.0 * dt))
		if focus.distance_to(_fly_to) < 0.3: _fly_to = Vector3.INF
	focus += Vector3(go.x, 0, go.y).rotated(Vector3.UP, turn) * reach * 0.7 * dt
	turn += (float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))) * 1.5 * dt
	_goal_reach = clampf(_goal_reach, NEAR, farthest)
	reach = lerpf(reach, _goal_reach, 1.0 - exp(-10.0 * dt))
	settle()
