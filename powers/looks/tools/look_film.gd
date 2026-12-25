extends SceneTree
## Films the looks, upright for a phone. Everything on screen really happened in the test world.
## godot --path . --write-movie out.avi --fixed-fps 30 --resolution 1080x1920 -s looks/tools/look_film.gd -- rise fire
## Scenes: rise <power>, near <power> <use> <strength>, best <id:use:strength...>, wall <first page> <last page>

const FPS := 30.0
const WIDE := 1080.0
var grid := LookGrid.new()
var ui := CanvasLayer.new()
var _over := RegEx.create_from_string("loses [1-9]\\d\\d%")  # nobody loses more than all of their health


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	root.add_child(grid)
	root.add_child(ui)
	var ear := AudioListener3D.new()
	grid.add_child(ear)
	ear.make_current()
	var a := OS.get_cmdline_user_args()
	await call(a[0], a.slice(1))
	quit()


func _label(text: String, at: Vector2, size: int, color := Color.WHITE, wide := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("#20242e"))
	l.add_theme_constant_override("outline_size", int(size * 0.3))
	if wide > 0.0:
		l.custom_minimum_size.x = wide
		l.size.x = wide
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_child(l)
	return l


func _clear() -> void:
	for c: Node in ui.get_children():
		c.free()


func _roll(seconds: float) -> void:
	for i in int(seconds * FPS):
		grid.tick(1.0 / FPS)
		await process_frame


func _capital(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## One power through all 100 points. The street is set up and the power used again at each point.
func rise(a: PackedStringArray) -> void:
	var p: Dictionary = EffectWorld.catalog()[a[0]]
	grid.cell = Vector2(9.0, 16.0)
	_label(p.name, Vector2(60, 90), 92)
	var number := _label("", Vector2(60, 200), 230, Color("#ffd24a"))
	var use_name := _label("", Vector2(60, 1290), 72, Color.WHITE, 960)
	var says := _label("", Vector2(60, 1390), 50, Color("#c9d3e2"), 960)
	var bars: Array = []
	for u: Dictionary in p.uses:
		var dot := ColorRect.new()
		dot.position = Vector2(60 + 960 * (u.at - 1) / 99.0 - 3, 1690)
		dot.size = Vector2(6, 60)
		dot.color = Color("#5b6476")
		ui.add_child(dot)
		bars.append(dot)
	var bar := ColorRect.new()
	bar.position = Vector2(60, 1710)
	bar.size = Vector2(0, 20)
	bar.color = Color("#ffd24a")
	ui.add_child(bar)
	_label("Every point is stronger. Marks are new uses.", Vector2(60, 1770), 40, Color("#8e9ab0"))
	var clock := 0.0
	var last := -1
	for s in range(1, 101):
		var index := 0
		for i in p.uses.size():
			if p.uses[i].at <= s:
				index = i
		grid.fill([[a[0], index, float(s)]], 1, 1, 0.0, 1 if index != last else 0)
		if index != last:
			clock = 0.4
		last = index
		grid.tick(clock)
		number.text = str(s)
		use_name.text = p.uses[index].name
		says.text = _all_says(grid.stages[0])
		bar.size.x = 960 * (s - 1) / 99.0
		for i in bars.size():
			bars[i].color = Color.WHITE if i <= index else Color("#5b6476")
		var hold := 1.2 if s == 100 else 0.6 if p.uses[index].at == s else 0.2
		await _roll(hold)
		clock += hold


func _all_says(stage: LookStage) -> String:
	var out: Array = []
	for d: Dictionary in stage.report:
		out.append(_capital(_over.sub(d.says, "loses all")) + ".")
	return " ".join(out.slice(0, 2))


## The same use at one strength and the next, one above the other.
func near(a: PackedStringArray) -> void:
	var s := float(a[2])
	grid.cell = Vector2(9.0, 7.0)
	grid.fill([[a[0], int(a[1]), s], [a[0], int(a[1]), s + 1.0]], 1, 2, 0.0, 1)
	_label("One point apart", Vector2(60, 70), 84)
	for i in 2:
		_label(str(int(s) + i), Vector2(60, 200 + i * 840), 130, Color("#ffd24a"))
		_label("Damage %.1f, where 100 kills" % (100.0 * EffectWorld.value_at("wound", s + i)), Vector2(60, 860 + i * 840), 52, Color("#c9d3e2"))
	_label("%.1f%% bigger" % ((PowerLook.reach(s + 1.0) / PowerLook.reach(s) - 1.0) * 100.0), Vector2(330, 1075), 72)
	await _roll(4.5)


func best(a: PackedStringArray) -> void:
	grid.cell = Vector2(9.0, 5.2)
	for i in range(0, a.size(), 3):
		await _page(Array(a.slice(i, i + 3)).map(func(c: String) -> Array: return [c.get_slice(":", 0), int(c.get_slice(":", 1)), float(c.get_slice(":", 2))]), 1, 3, 52, 2.2)


## Every power in the catalog, 18 to a page, each with the highest use that works.
func wall(a: PackedStringArray) -> void:
	grid.cell = Vector2(9.6, 8.2)
	var cells: Array = []
	for id: String in EffectWorld.catalog():
		var uses: Array = EffectWorld.catalog()[id].uses
		for i in range(uses.size() - 1, -1, -1):
			if EffectWorld.works(id, i):
				cells.append([id, i, float(uses[i].at)])
				break
	for page in range(int(a[0]), int(a[1]) + 1):
		var part := cells.slice(page * 18, page * 18 + 18)
		if part.is_empty():
			return
		await _page(part, 3, 6, 31, 2.1, "%d of %d" % [page * 18 + part.size(), cells.size()])


func _page(cells: Array, cols: int, rows: int, font: int, seconds: float, count := "") -> void:
	_clear()
	grid.fill(cells, cols, rows, PowerLook.SECONDS, 1)
	var one := Vector2(WIDE / cols, WIDE / cols * grid.cell.y / grid.cell.x)
	var top := (1920.0 - one.y * rows) * 0.5
	for i in cells.size():
		var u: Dictionary = EffectWorld.catalog()[cells[i][0]].uses[cells[i][1]]
		var at := Vector2((i % cols) * one.x + font * 0.6, top + (i / cols) * one.y + font * 0.1)
		var title: String = EffectWorld.catalog()[cells[i][0]].name
		_label(title, at, mini(font, int(one.x * 1.75 / title.length())))
		_label("%s, %d" % [u.name, cells[i][2]], at + Vector2(0, one.y - font * 1.5), int(font * 0.76), Color("#ffd24a"))
	if count != "":
		_label(count, Vector2(890, 2), 26, Color("#8e9ab0"))
	await _roll(seconds)
