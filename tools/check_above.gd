extends SceneTree
## Presses every weather, dream and thought button in the panel and checks that the simulation really took it.
## godot --headless --path . -s tools/check_above.gd -- <first seed> <count>

func _init() -> void: _go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)    # after _ready, which turns it back on
	var sent := 0
	var dreamt := 0
	var thoughts := 0
	var took := 0
	var heeded := 0
	var bad := 0
	for s in range(int(a[0]), int(a[0]) + int(a[1])):
		main.open(s)
		var w = main.live.w
		for day in 12:
			main.live.run_to(w.tick + w.DAY)
			main.panel.show_above()
			var skies := _rows(main).slice(1, 6)   # the first chooses a person
			skies[day % 5].pressed.emit()
			if w.sky.kind != ["clear", "rain", "storm", "fog", "heat"][day % 5]:
				bad += 1
				print("seed %d: sky is %s" % [s, w.sky.kind])
			var p = w.people[(day * 7 + s) % w.people.size()]
			if p.status in ["dead", "away"] or w.dreams.has(p.id): continue   # the panel offers these no dream
			main.panel.show_mind(p.id, "dream")
			var rows := _rows(main).slice(1)   # the first goes back
			rows[day % rows.size()].pressed.emit()
			if w.dreams.has(p.id): sent += 1
			else:
				bad += 1
				print("seed %d day %d: dream not sent to %s: %s" % [s, day, p.name, rows[day % rows.size()].text])
			# A thought for somebody who can take one: every row in turn, over the days.
			for q in w.people:
				if not w.above.can_think((q.id + day * 5 + s) % w.people.size()): continue
				var who: int = (q.id + day * 5 + s) % w.people.size()
				main.panel.show_mind(who, "thought")
				var offers := _rows(main).slice(1)
				var before: int = w.events.size()
				offers[(day + s) % offers.size()].pressed.emit()
				var made: Array = w.events.slice(before).filter(func(e): return e.kind == "thought")
				if made.size() != 1:
					bad += 1
					print("seed %d day %d: thought not planted: %s" % [s, day, offers[(day + s) % offers.size()].text])
				else:
					thoughts += 1
					if made[0].d.heeded: took += 1
				break
		main.live.run_to(w.tick + w.DAY * 2)
		for e in w.events:
			if e.kind != "dream": continue
			dreamt += 1
			if e.d.heeded: heeded += 1
			if main.live.story.line(e) == "": bad += 1
	print("%d dreams sent, %d dreamt, %d believed, %d thoughts planted, %d taken to heart, %d wrong" % [sent, dreamt, heeded, thoughts, took, bad])
	quit(1 if bad else 0)

func _rows(main: Node3D) -> Array: return main.panel.body.get_children().filter(func(c): return c is Button)
