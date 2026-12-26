class_name PoolBars
extends CanvasLayer
## Stamina and Power for the two who are fighting, small in the top corners so a phone still shows the street.

const WIDE := 250.0
const TINT := [Color("#ffc94a"), Color("#6fb7ff")]      # Stamina, Power

var names: Array = ["", ""]
var _goal: Array = []      # [stamina, most, power, most] for each
var _now: Array = []
var _draws: Array = []


func _ready() -> void:
	layer = 1
	for i in 2:
		var d := Control.new()
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.draw.connect(_paint.bind(d, i))
		add_child(d)
		_draws.append(d)


func show_bars(bars: Array) -> void:
	_goal = bars
	if _now.is_empty(): _now = bars.map(func(b): return b.duplicate())


func _process(dt: float) -> void:
	if _goal.is_empty(): return
	var size := get_viewport().get_visible_rect().size
	for i in 2:
		for k in 4: _now[i][k] = lerpf(_now[i][k], _goal[i][k], 1.0 - exp(-8.0 * dt))
		_draws[i].position = Vector2(14.0 if i == 0 else size.x - WIDE - 14.0, 52.0)
		_draws[i].queue_redraw()


func _paint(d: Control, i: int) -> void:
	if _now.is_empty(): return
	var font := ThemeDB.fallback_font
	var has_power: bool = _now[i][3] > 0.5
	d.draw_rect(Rect2(0, 0, WIDE, 76.0 if has_power else 52.0), Color(0.07, 0.09, 0.15, 0.8))
	d.draw_string(font, Vector2(10, 20), names[i], HORIZONTAL_ALIGNMENT_LEFT, WIDE - 20, 17, Color.WHITE)
	for k in (2 if has_power else 1):
		var y := 28.0 + k * 24.0
		var full: float = _now[i][k * 2 + 1]
		d.draw_string(font, Vector2(10, y + 13), ["Stamina", "Power"][k], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TINT[k])
		# The length of the trough is how much they have at their best, out of the most anybody can.
		var long := (WIDE - 90.0) * clampf(full / (100.0 if k == 0 else 140.0), 0.3, 1.0)
		d.draw_rect(Rect2(80, y + 3, long, 11), Color(1, 1, 1, 0.14))
		d.draw_rect(Rect2(80, y + 3, long * clampf(_now[i][k * 2] / maxf(full, 1.0), 0.0, 1.0), 11), TINT[k])
