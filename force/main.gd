extends Node3D
## Force Lab. Pick an attack and a strength and watch. Run with `-- --reel` to play the filmed version.

const ForceSim = preload("sim/force_sim.gd")
const Show = preload("view/show.gd")

const NAMES := ["Ordinary", "Super strength", "Breaks 1 building", "Breaks 2 buildings", "Breaks 3 buildings"]

var show: Show
var cam := Camera3D.new()
var info := Label.new()
var kind := "throw"
var rank := 1
var seed_value := 7


func _ready() -> void:
	Engine.physics_ticks_per_second = 120   # set here, not in the project, so the city view is not affected
	get_tree().physics_interpolation = true
	if "--reel" in OS.get_cmdline_user_args():
		add_child(preload("reel.gd").new())
		return
	add_child(cam)
	cam.fov = 55
	var ui := CanvasLayer.new()
	add_child(ui)
	var rows := VBoxContainer.new()
	rows.position = Vector2(20, 20)
	ui.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	for k: String in ["throw", "punch", "blast"]:
		_button(top, k.capitalize(), func() -> void: kind = k; go())
	_button(top, "New seed", func() -> void: seed_value += 1; go())
	var low := HBoxContainer.new()
	rows.add_child(low)
	for i in NAMES.size():
		_button(low, NAMES[i], func() -> void: rank = i; go())
	info.add_theme_font_size_override("font_size", 26)
	info.add_theme_constant_override("outline_size", 8)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	rows.add_child(info)
	go()


func _button(into: Node, text: String, what: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(what)
	into.add_child(b)


func go() -> void:
	if show:
		show.queue_free()
	show = Show.new()
	add_child(show)
	var aim := Vector3(1, 0.7, 0) if rank < 2 else Vector3(1, 0.02 if kind == "throw" else 0.06, 0)
	show.begin(seed_value, kind, ForceSim.PUSH[rank], aim, [{"at": Vector3(0.95, 0, 0), "tough": 60.0 if rank > 1 else 1.0, "look": Show.BRUTE}])
	cam.position = Vector3(-7, 4, 9)
	cam.look_at(Vector3(2, 1.3, 0))


func _process(dt: float) -> void:
	if not show:
		return
	show.advance(dt)
	var at := show.stage.where(0)
	cam.position = cam.position.lerp(at + Vector3(-9, 4.5, 11), 1.0 - exp(-dt * 3.0))
	cam.look_at(at + Vector3(1, 0, 0))
	var r := show.sim.result(0)
	info.text = "%s, %s, seed %d\n%.0f feet, %d walls, %d buildings, injury %.0f" % [kind.capitalize(), NAMES[rank], seed_value,
			r.distance * 3.28084, r.walls, r.buildings, r.injury] if show.finished() else ""
