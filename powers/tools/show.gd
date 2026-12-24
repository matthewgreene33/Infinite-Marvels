extends SceneTree
## Prints powers and example people.
## godot --headless --path . -s tools/show.gd -- --seed 7 --count 10
## godot --headless --path . -s tools/show.gd -- --json out.json     (everything the phone page shows)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_option(args, "--seed", "1"))
	var json_path := _option(args, "--json", "")
	if json_path != "":
		FileAccess.open(json_path, FileAccess.WRITE).store_string(JSON.stringify(_page_data(rng)))
	else:
		for i in int(_option(args, "--count", "10")):
			print(describe(OriginMaker.make_example(rng)), "\n")
	quit()


static func describe(e: Dictionary) -> String:
	var d := PowerParts.data()
	var p: Dictionary = e.power
	var lines := [
		"%s, %d, %s" % [e.person.name, e.person.age, e.person.job],
		"Push: %s" % d.pushes[e.push].does,
		"Power: %s (%s, %s rank)" % [PowerGenerator.one_line(p), d.sources[p.source].name.to_lower(), PowerParts.rank_info(p.rank).tier],
		"  %s" % PowerParts.cell(p.verb, p.target).does,
		"  Looks like: %s %s, %s, %s" % [p.look.color, p.look.effect, p.look.body, p.look.sound],
	]
	if e.choice == "carry_on":
		lines.append("They go back to their life and tell nobody.")
	else:
		lines.append("Wants: %s. Plan: %s." % [d.choices[e.choice].motive, e.scheme])
		lines.append("First try: %s" % e.deed)
		lines.append("The street calls them: %s" % (e.street_name if e.street_name != "" else "nothing yet, nobody saw enough"))
	return "\n".join(lines)


func _page_data(rng: RandomNumberGenerator) -> Dictionary:
	var d := PowerParts.data()
	var out := {"cells": {}, "people": [], "tally": {}}
	for verb: String in d.verbs:
		for target: String in d.targets:
			var list: Array = []
			for i in 4:
				list.append(PowerGenerator.make(rng, {"verb": verb, "target": target}))
			out.cells[verb + "." + target] = {"does": PowerParts.cell(verb, target).does, "powers": list}
	# The tally counts everyone. The people shown are the first six of each kind who acted.
	var used: Array = []
	var shown := {}
	for i in 400:
		var e := OriginMaker.make_example(rng, used)
		out.tally[e.choice] = out.tally.get(e.choice, 0) + 1
		if e.choice == "carry_on" or shown.get(e.choice, 0) >= 6 or used.has(e.person.name):
			continue
		shown[e.choice] = shown.get(e.choice, 0) + 1
		used.append_array([e.person.name, e.street_name])
		out.people.append(e)
	return out


func _option(args: PackedStringArray, name: String, fallback: String) -> String:
	var at := args.find(name)
	return args[at + 1] if at != -1 and at + 1 < args.size() else fallback
