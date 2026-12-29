extends SceneTree
## godot --headless --path . -s tests/run_hero_tests.gd
## Proves that every classic power, skill and piece of gear changes something, number by number.

var _checks := 0
var _failed := 0


func _init() -> void:
	_every_ability()
	_gear_rules()
	_powers_can_be_stopped()
	_heroes()
	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		if _failed <= 25:
			print("FAILED: ", what)


## Person 0 is the one tested, 1 stands beside them with a gun, 2 is next door, 3 is hidden far away.
func _scene(powers: Array, traits: Dictionary = {}) -> HeroWorld:
	var w := HeroWorld.new()
	w.add_spot("street", [1, 2, 3, 4, 5])
	w.add_spot("bank", [0], "locked")
	w.add_spot("roof", [0], "high")
	w.add_spot("river", [0], "water")
	w.add_spot("yard", [0, 6])
	w.add_spot("closed road", [0])
	w.places[5].blocked = true
	var last := 6
	w.add_spot("far road 6", [4, 7])
	for i in range(7, 40):
		w.add_spot("far road %d" % i, [i - 1, i + 1] if i < 39 else [i - 1])
		last = i
	var me := {"level": 0.6, "powers": powers}
	me.merge(traits, true)
	w.add_person("Tester", 0, me)
	w.add_person("Gunman", 0, {"nerve": 0.1, "sharp": 0.1, "level": 0.7, "powers": [{"id": "flight", "tier": 1}]})
	w.add_person("Neighbor", 4)
	w.add_person("Stranger", 7)
	w.add_item("pistol", "iron", -1, 1, ["p", 1])
	var theft := w.add_event("robbery", [3], 0)
	for i in 4:
		w.add_belief(0, theft, -1, 0.7)
	w.add_belief(1, theft, 3, 0.7)
	w.places[0].fire.level = 0.3
	w.places[0].dark.level = 0.1
	w.places[0].grid.level = 1.0
	w.plans.append({"leader": 1, "target": 0})
	return w


func _every_ability() -> void:
	var d := HeroWorld.data()
	for table: String in ["classics", "gear", "skills"]:
		for id: String in d[table]:
			var a: Dictionary = d[table][id]
			_check(not (a.stats.is_empty() and a.acts.is_empty() and a.special.is_empty()), "%s does nothing at all" % id)
			for tier in range(1, 5):
				for key: String in a.stats:
					var row: Array = a.stats[key]
					if row[tier - 1] > 0:
						_check(_stat_matters(id, key, tier), "%s tier %d: %s changes nothing" % [id, tier, key])
				for act: Array in a.acts:
					_check(_act_matters(id, act, tier), "%s tier %d: %s changes nothing" % [id, tier, act[0]])
				for special: String in a.special:
					_check(_special_matters(id, special, tier), "%s tier %d: %s changes nothing" % [id, tier, special])


## Compares the world with this one number against the world without it.
func _stat_matters(id: String, key: String, tier: int) -> bool:
	var a: Dictionary = HeroWorld.ability(id)
	var kept: Dictionary = a.stats
	var out: Array = []
	for stats: Dictionary in [{key: kept[key]}, {}]:
		a.stats = stats
		var w := _scene([{"id": id, "tier": tier}])
		if key == "night":
			w.places[0].dark.level = 1.0
		if key == "tough":
			w.people[0].level = 1.0
		out.append(w.consequences())
	a.stats = kept
	return out[0] != out[1]


func _act_matters(id: String, act: Array, tier: int) -> bool:
	for setup in 3:
		var w := _scene([{"id": id, "tier": tier}])
		if setup == 1:
			w.places[0].dark.level = 0.55
		if setup == 2:
			w.items[0].level = 0.4
		var before := w.consequences()
		var ev := w.use(0, {"id": id, "tier": tier, "item": -1}, act, {"to": 4})
		if not ev.d.changes.is_empty() and before != w.consequences():
			return true
	return false


func _special_matters(id: String, special: String, tier: int) -> bool:
	var w := _scene([{"id": id, "tier": tier}])
	var before := w.consequences()
	match special:
		"bind":
			w.bind(0, 1)
		"drain":
			w.steal_powers(0, 1)
		"deduce":
			w.deduce(0, 0)
	return before != w.consequences()


func _gear_rules() -> void:
	for id: String in HeroWorld.data().gear:
		var w := _scene([], {"cash": HeroWorld.price_of(id, 1) - 1})
		_check(w.buy(0, id, 1) == -1, "%s sold to someone who cannot pay" % id)
		w.people[0].cash += 1
		var item := w.buy(0, id, 1)
		_check(item != -1 and w.people[0].cash == 0, "%s has the wrong price" % id)
		_check(w.working(w.people[0]).size() == 1, "%s does not work for its owner" % id)
		w.items[item].holder = 1
		_check(w.working(w.people[0]).is_empty(), "%s still works after it was stolen" % id)
		_check(w.working(w.people[1]).any(func(a: Dictionary) -> bool: return a.id == id), "%s does not work for the thief" % id)
		w.items[item].holder = 0
		w.items[item].charge = 0.0
		_check(w.working(w.people[0]).is_empty(), "%s works with no charge" % id)
		_check(w.repair(0, item) and w.working(w.people[0]).size() == 1, "%s cannot be recharged" % id)
		w.items[item].level = 0.5
		_check(w.working(w.people[0]).is_empty(), "%s works while broken" % id)
		_check(not w.repair(0, item), "%s was mended for free" % id)
		w.people[0].cash = HeroWorld.price_of(id, 1)
		_check(w.repair(0, item) and w.people[0].cash < HeroWorld.price_of(id, 1), "%s cannot be mended" % id)
	# Armor wears out from being hit, and the wearer is then as soft as anyone.
	var w := _scene([], {"level": 1.0})
	var suit := w.buy(0, "body_armor", 1, true)
	var first := w.strike(1, 0)
	for i in 20:
		w.people[0].level = 1.0
		w.strike(1, 0)
	w.people[0].level = 1.0
	_check(not w.item_works(w.items[suit]) and w.strike(1, 0) > first, "armor never wears out")


func _powers_can_be_stopped() -> void:
	var w := _scene([{"id": "flight", "tier": 2}], {"flaws": [{"kind": "weak_material", "material": "salt"}],
			"skills": [{"id": "fighter", "tier": 2}]})
	_check(w.stat(w.people[0], "fly") == 1.0, "cannot fly")
	w.add_item("sack", "salt", 0, -1, ["n", 0])
	_check(w.stat(w.people[0], "fly") == 0.0, "still flies next to its weak material")
	_check(w.stat(w.people[0], "strength") > 0.0, "a weakness of the power took the training too")
	w = _scene([{"id": "drain", "tier": 1}])
	_check(w.steal_powers(0, 1) and w.stat(w.people[0], "fly") == 1.0 and w.stat(w.people[1], "fly") == 0.0, "the power did not move")
	w.advance(20)
	_check(w.stat(w.people[0], "fly") == 0.0 and w.stat(w.people[1], "fly") == 1.0, "the power never went back")


func _job(h: Dictionary) -> Dictionary:
	return BankJob.run(h) if h.ladder.is_empty() else StreetTest.run(h)


func _heroes() -> void:
	var d := HeroWorld.data()
	var sides := {}
	var wins := {}
	var levels := {}
	var names := {}
	for i in 6000:
		var kind: String = d.kinds.keys()[i % d.kinds.size()]
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		# The first 900 take powers from the catalog, the rest from the 38 classics.
		var fixed := {"kind": kind, "classic": i >= 900}
		var h := HeroMaker.make(rng, fixed)
		var wrong := HeroMaker.problems(h)
		_check(wrong.is_empty(), "seed %d %s: %s" % [i, kind, wrong])
		var job := _job(h)
		kind += "" if h.ladder.is_empty() else " from the catalog"
		_check(not job.lines.is_empty(), "seed %d: nothing happened" % i)
		names[h.alias] = true
		sides[h.side] = sides.get(h.side, 0) + 1
		levels[h.level] = levels.get(h.level, 0) + 1
		_check(h.level in HeroMaker.LEVELS[h.side], "seed %d: %s on side %s" % [i, h.level, h.side])
		if not wins.has(kind):
			wins[kind] = [0, 0]
		wins[kind][0] += int(job.won)
		wins[kind][1] += 1
		if i < 300:
			rng.seed = i
			_check(HeroMaker.make(rng, fixed) == h and _job(h) == job, "seed %d is not repeatable" % i)
	for set_id: String in d.sets:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var h := HeroMaker.make(rng, {"kind": "mutant", "set": set_id})
		_check(HeroMaker.problems(h).is_empty(), "set %s: %s" % [set_id, HeroMaker.problems(h)])
	for side: String in ["hero", "villain"]:
		_check(sides.get(side, 0) > 1500, "too few of side %s" % side)
	for level: String in ["vigilante", "hero", "crook", "villain"]:
		_check(levels.get(level, 0) > 400, "too few at level %s" % level)
	print("     sides: ", sides, "  levels: ", levels, "  different names: ", names.size())
	print("     bank job won: ", wins)
