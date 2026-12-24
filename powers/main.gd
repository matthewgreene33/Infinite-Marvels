extends Control
## Power Lab: one card per seed. The same seed always shows the same person and power.

var _seed_box := SpinBox.new()
var _name := Label.new()
var _card := RichTextLabel.new()
var _swatch := ColorRect.new()


func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color("16191c")
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 32)
	box.add_theme_constant_override("separation", 24)
	add_child(box)
	_swatch.custom_minimum_size.y = 120
	box.add_child(_swatch)
	_name.add_theme_font_size_override("font_size", 52)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_name)
	_card.size_flags_vertical = SIZE_EXPAND_FILL
	_card.add_theme_font_size_override("normal_font_size", 28)
	box.add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_seed_box.max_value = 999999
	_seed_box.prefix = "Seed"
	_seed_box.size_flags_horizontal = SIZE_EXPAND_FILL
	_seed_box.custom_minimum_size.y = 88
	_seed_box.get_line_edit().add_theme_font_size_override("font_size", 28)
	_seed_box.value_changed.connect(func(_v: float) -> void: _show())
	row.add_child(_seed_box)
	var next := Button.new()
	next.text = "Next"
	next.custom_minimum_size = Vector2(200, 88)
	next.add_theme_font_size_override("font_size", 32)
	next.pressed.connect(func() -> void: _seed_box.value += 1)
	row.add_child(next)
	_seed_box.value = 7
	_show()


func _show() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed_box.value)
	var e := OriginMaker.make_example(rng)
	_swatch.color = Color(PowerParts.data().hex[e.power.look.color])
	_name.text = e.street_name if e.street_name != "" else e.person.name
	_card.text = preload("res://powers/tools/show.gd").describe(e).replace("\n", "\n\n")
