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
	elif _option(args, "--heroes", "") != "":
		for i in int(_option(args, "--heroes", "12")):
			print(describe_hero(HeroMaker.make(rng)), "\n")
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
	out.heroes = _heroes()
	out.caliber = {}
	for table: String in ["classics", "gear", "skills"]:
		for id: String in HeroWorld.data()[table]:
			out.caliber[id] = range(1, 5).map(func(tier: int) -> Array: return [HeroCaliber.score(id, tier), HeroCaliber.words(id, tier)])
	return out


## Twenty-four of every kind, and forty of those with powers, with every side in turn so the page can always show one. Each has their own try at the same bank robbery.
func _heroes() -> Array:
	var out: Array = []
	var used: Array = []
	var seen: Array = []
	for kind: String in HeroWorld.data().kinds:
		for i in 40 if HeroWorld.data().kinds[kind].powers[1] > 0 else 24:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(kind) + i
			var h := HeroMaker.make(rng, {"kind": kind, "side": ["hero", "villain"][i % 2], "seen": seen}, used)
			seen.append_array(h.ladder.map(func(a: Dictionary) -> String: return a.id))
			used.append(h.alias)
			h.job = BankJob.run(h) if h.ladder.is_empty() else StreetTest.run(h)
			out.append(h)
	return out


## godot --headless --path . -s tools/show.gd -- --heroes 12
static func describe_hero(h: Dictionary) -> String:
	var name := func(a: Dictionary) -> String: return "%s (%s)" % [HeroWorld.ability(a.id).name, HeroCaliber.words(a.id, a.tier)]
	var can: Array = (h.powers + h.gear + h.skills).map(name) + h.ladder.map(func(a: Dictionary) -> String: return "%s (%d of 100)" % [EffectWorld.catalog()[a.id].name, a.strength])
	return "%s (%s, %s)\n%s, %d, %s. %s\nCan do: %s\nThe bank job: %s" % [h.alias, HeroWorld.data().kinds[h.kind].name.to_lower(), h.level,
			h.person.name, h.person.age, h.person.job, h.why, ", ".join(can), " ".join((BankJob.run(h) if h.ladder.is_empty() else StreetTest.run(h)).lines)]


func _option(args: PackedStringArray, name: String, fallback: String) -> String:
	var at := args.find(name)
	return args[at + 1] if at != -1 and at + 1 < args.size() else fallback
