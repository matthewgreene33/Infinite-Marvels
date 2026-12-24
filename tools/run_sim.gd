extends SceneTree
## Watch mode with no graphics: runs one seed and writes the story log.
## godot --headless --path . --script res://tools/run_sim.gd -- --seed 7 --days 30 --out log.txt --json story.json

const World := preload("res://sim/world.gd")
const Story := preload("res://sim/story.gd")


func _initialize() -> void:
	var opt := {"seed": 1, "days": 30, "out": "", "json": ""}
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		var k := args[i].trim_prefix("--")
		opt[k] = args[i + 1] if k in ["out", "json"] else int(args[i + 1])
	var w = World.new()
	w.start(opt.seed)
	w.run_days(opt.days)
	var story = Story.new(w)
	if opt.out != "":
		FileAccess.open(opt.out, FileAccess.WRITE).store_string(story.full_log())
	else:
		print(story.full_log())
	if opt.json != "":
		var all := []
		for plan in w.plans:
			var c: Dictionary = story.chain(plan)
			var cast := []
			var lines := []
			for id in c.ids:
				var e: Dictionary = w.events[id]
				for p in e.who:
					if p not in cast: cast.append(p)
				lines.append({"id": id, "day": e.t / w.DAY + 1, "at": story.clock(e.t), "kind": e.kind, "text": story.line(e), "why": e.causes, "seen": e.seen.map(story.n)})
			all.append({"seed": opt.seed, "title": story.title(plan), "step": plan.step, "cast": cast.map(story.about), "lines": lines, "after": c.after.map(func(x): return story.line(w.events[x]))})
		FileAccess.open(opt.json, FileAccess.WRITE).store_string(JSON.stringify({"seed": opt.seed, "days": opt.days, "stories": all, "map": w.to_im_map(), "people": w.people.map(func(p): return story.about(p.id)),
			"events": w.events.map(func(e): return {"id": e.id, "day": e.t / w.DAY + 1, "at": story.clock(e.t), "kind": e.kind, "who": e.who, "place": e.place, "text": story.line(e), "causes": e.causes, "why": story.why(e.id)})}, "  "))
	w.close()
	quit()
