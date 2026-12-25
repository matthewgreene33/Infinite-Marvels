extends SceneTree
## Presses every weather and dream button in the panel and checks that the simulation really took it.
## godot --headless --path . -s tools/check_above.gd -- <first seed> <count>

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)    # after _ready, which turns it back on
	var sent := 0
	var dreamt := 0
	var heeded := 0
	var bad := 0
	for s in range(int(a[0]), int(a[0]) + int(a[1])):
		main.open(s)
		var w = main.live.w
		for day in 12:
			main.live.run_to(w.tick + w.DAY)
			main.panel.show_above()
			var skies := _rows(main).slice(0, 5)
			skies[day % 5].pressed.emit()
			if w.sky.kind != ["clear", "rain", "storm", "fog", "heat"][day % 5]:
				bad += 1
				print("seed %d: sky is %s" % [s, w.sky.kind])
			var p = w.people[(day * 7 + s) % w.people.size()]
			if p.status in ["dead", "away"] or w.dreams.has(p.id): continue   # the panel offers these no dream
			main.panel.show_dreams(p.id)
			var rows := _rows(main)
			rows[day % rows.size()].pressed.emit()
			if w.dreams.has(p.id): sent += 1
			else:
				bad += 1
				print("seed %d day %d: dream not sent to %s: %s" % [s, day, p.name, rows[day % rows.size()].text])
		main.live.run_to(w.tick + w.DAY * 2)
		for e in w.events:
			if e.kind != "dream": continue
			dreamt += 1
			if e.d.heeded: heeded += 1
			if main.live.story.line(e) == "": bad += 1
	print("%d dreams sent, %d dreamt, %d believed, %d wrong" % [sent, dreamt, heeded, bad])
	quit(1 if bad else 0)

func _rows(main: Node3D) -> Array: return main.panel.body.get_children().filter(func(c): return c is Button)
