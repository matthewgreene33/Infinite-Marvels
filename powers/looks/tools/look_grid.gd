class_name LookGrid
extends Node3D
## Many little streets side by side, each with one use of one power, for pictures and films.

const PITCH := 0.5
var cell := Vector2(10.0, 8.0)
var cam := Camera3D.new()
var stages: Array[LookStage] = []


## cells: [[id, use, strength], ...]
func fill(cells: Array, cols: int, rows: int, seconds := 0.0, loud := 0) -> void:
	for s: LookStage in stages:
		s.queue_free()
	stages.clear()
	if not cam.is_inside_tree():
		_light()
	cam.size = cell.x * cols
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	for i in cells.size():
		var stage := LookStage.new()
		add_child(stage)
		stage.open(cells[i][0], cells[i][1], cells[i][2], seconds, i < loud)
		var x := (i % cols - (cols - 1) * 0.5) * cell.x
		var y := ((rows - 1) * 0.5 - i / cols) * cell.y
		stage.position = cam.basis.x * x + cam.basis.y * y
		for look: PowerLook in stage.shown:
			look.set_process(false)
		stages.append(stage)


func tick(dt: float) -> void:
	for s: LookStage in stages:
		for look: PowerLook in s.shown:
			if is_instance_valid(look) and not look.is_queued_for_deletion():
				look._tick(dt)


func _light() -> void:
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation = Vector3(-PITCH, 0.0, 0.0)
	cam.position = cam.basis.z * 60.0 + Vector3(0, 1.6, 0)
	cam.far = 200.0
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 0.9
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#20242e")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#aebfd8")
	env.environment.ambient_light_energy = 0.55
	add_child(env)
