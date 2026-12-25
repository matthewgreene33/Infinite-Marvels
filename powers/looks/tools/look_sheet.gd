extends SceneTree
## A still picture: godot --path . -s looks/tools/look_sheet.gd -- out.png columns age id:use:strength ...

func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var cells: Array = Array(a.slice(3)).map(func(s: String) -> Array: return [s.get_slice(":", 0), int(s.get_slice(":", 1)), float(s.get_slice(":", 2))])
	var cols := int(a[1])
	var grid := LookGrid.new()
	root.add_child(grid)
	grid.fill(cells, cols, ceili(float(cells.size()) / cols))
	grid.tick(float(a[2]))
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(a[0])
	quit()
