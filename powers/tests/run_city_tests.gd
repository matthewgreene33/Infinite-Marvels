extends SceneTree
## Tests the city module alone: godot --headless --path . -s tests/run_city_tests.gd

const AIM := {"person": 1, "item": 0, "place": 0, "blame": 2}

var _failed := 0
var _checks := 0


func _init() -> void:
	for test: String in ["_starter_powers_are_valid", "_every_starter_cell_changes_the_city", "_borrowed_effects_end",
			"_costs_and_flaws", "_ownership", "_saves", "_replays", "_never_touches_money", "_the_dead_are_left_alone", "_spared_people_are_missed"]:
		var before := _failed
		call(test)
		print("%s %s" % ["ok  " if _failed == before else "FAIL", test.trim_prefix("_").replace("_", " ")])
	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("  - ", what)


func _rng(n: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	return rng


func _power(cell: String, shape := "touch", cost := "tires", flaw := "needs_hands") -> Dictionary:
	var p := CityPowers.make_starter(_rng(1), {"source": "mutation", "verb": cell.get_slice(".", 0), "target": cell.get_slice(".", 1), "shape": shape, "cost": cost, "rank": 1})
	p.flaws = [{"kind": flaw}]
	return p


func _aim(cell: String) -> Dictionary:
	var aim := AIM.duplicate()
	if cell == "move.self":
		aim.place = 1
	return aim


func _starter_powers_are_valid() -> void:
	for i in 5000:
		var p := CityPowers.make_starter(_rng(i))
		_check(not p.is_empty() and CityPowers.problems(p).is_empty(), "seed %d" % i)


func _every_starter_cell_changes_the_city() -> void:
	for cell: String in PowerParts.data().starter.cells:
		for shape: String in PowerParts.data().starter.shapes:
			if cell.ends_with(".self") and shape == "beam":
				continue
			var city := FakeCity.new()
			var powers := CityPowers.new(city)
			city.world.people[0].injury = 20.0
			var id := powers.give(0, _power(cell, shape), 0)
			_check(id == 0, "%s refused" % cell)
			var before := city.facts()
			var ev := powers.use(id, 0, _aim(cell), [0])
			if ev == -1:
				_check(false, "%s %s: %s" % [cell, shape, powers.why_not(id, 0, _aim(cell))])
				continue
			_check(0 in city.world.events[ev].causes, "%s has no cause" % cell)
			_check(city.facts() != before, "%s %s: the city did not change" % [cell, shape])
			if shape == "touch":
				print("     ", powers.tell(ev))


func _borrowed_effects_end() -> void:
	for cell: String in ["copy.people", "break.electricity"]:
		var city := FakeCity.new()
		var powers := CityPowers.new(city)
		var before := city.facts()
		var id := powers.give(0, _power(cell), 0)
		powers.use(id, 0, _aim(cell))
		_check(city.facts() != before, "%s did nothing" % cell)
		for i in 121:
			city.world.tick += 1
			powers.tick()
		_check(city.facts() == before, "%s never ended" % cell)


func _costs_and_flaws() -> void:
	for cost: String in PowerParts.data().starter.costs:
		var city := FakeCity.new()
		var powers := CityPowers.new(city)
		city.world.people[0].beliefs = city.world.people[1].beliefs.duplicate(true)
		var id := powers.give(0, _power("break.memory", "touch", cost), 0)
		var uses := 0
		while uses < 60 and powers.use(id, 0, _aim("")) != -1:
			uses += 1
			city.world.people[1].beliefs = city.world.people[2].beliefs.duplicate(true)
		_check(uses >= 1 and uses <= 12, "%s allows %d uses" % [cost, uses])
	var spoil := {
		"needs_hands": func(w: Object) -> void: w.people[0].status = "held",
		"fails_hurt": func(w: Object) -> void: w.people[0].injury = 50.0,
		"fails_angry": func(w: Object) -> void: w.people[0].grudges.append({"who": 2, "ev": 0, "heat": 1.0, "done": false}),
		"fails_crowd": func(w: Object) -> void:
			for i in 6:
				var p := FakeCity.Person.new()
				p.id = w.people.size()
				w.people.append(p),
	}
	for flaw: String in PowerParts.data().starter.flaws:
		var city := FakeCity.new()
		var powers := CityPowers.new(city)
		var id := powers.give(0, _power("heal.people", "touch", "tires", flaw), 0)
		_check(city.world.events[powers.use(id, 0, _aim(""))].d.flaw.is_empty(), "%s fails for no reason" % flaw)
		_check(powers.secrets_about(1, 0).is_empty(), "%s was known before it showed" % flaw)
		_check(powers.trace_on(0).has("text"), "%s: the cost left no trace" % flaw)
		spoil[flaw].call(city.world)
		var ev := powers.use(id, 0, _aim(""))
		_check(not city.world.events[ev].d.flaw.is_empty(), "%s never triggers" % flaw)
		_check(powers.secrets_about(1, 0).size() == 1, "nobody learned about %s" % flaw)


func _ownership() -> void:
	var city := FakeCity.new()
	var powers := CityPowers.new(city)
	var id := powers.give(0, _power("move.metal"), 0)
	var ev := powers.use(id, 0, AIM)
	var gun: Dictionary = city.world.items[0]
	_check(gun.holder == 0 and gun.owner == ["p", 1] and ev in gun.history, "theft by power lost track of the gun")
	_check(powers.use(id, 1, AIM) == -1, "someone used a power that is not theirs")
	_check(powers.powers_for(0, "theft") == [id] and powers.powers_for(0, "rescue") == [], "planner got the wrong powers")


func _saves() -> void:
	var city := FakeCity.new()
	var powers := CityPowers.new(city)
	powers.use(powers.give(0, _power("copy.people"), 0), 0, AIM)
	var again := CityPowers.new(city)
	again.state = str_to_var(var_to_str(powers.state))
	_check(again.state == powers.state, "state changed in a save")
	city.world.tick += 121
	again.tick()
	_check(city.world.people[0].coat == "grey", "a borrowed look outlived a save")


func _replays() -> void:
	var run := func() -> String:
		var city := FakeCity.new()
		var powers := CityPowers.new(city)
		var rng := _rng(99)
		for i in 200:
			var who := rng.randi_range(0, 3)
			if powers.powers_of(who).size() < 3:
				powers.give(who, CityPowers.make_starter(rng), 0)
			for id: int in powers.powers_of(who):
				powers.use(id, who, {"person": rng.randi_range(0, 3), "item": 0, "place": rng.randi_range(0, 1), "blame": rng.randi_range(0, 3)})
			city.world.tick += 50
			for p: FakeCity.Person in city.world.people:
				p.energy = minf(100.0, p.energy + 10.0)
				p.injury = maxf(0.0, p.injury - 5.0)
			powers.tick()
		return var_to_str([city.world.events, city.facts(), powers.state])
	var first: String = run.call()
	_check(first == run.call(), "same seed, different run")
	print("     one run logged %d power events" % first.count("\"kind\": \"power\""))


func _never_touches_money() -> void:
	for i in 1000:
		var city := FakeCity.new()
		var powers := CityPowers.new(city)
		var id := powers.give(0, CityPowers.make_starter(_rng(i)), 0)
		powers.use(id, 0, AIM)
		_check(city.world.people.all(func(p: FakeCity.Person) -> bool: return p.cash == 40), "seed %d moved money" % i)


func _the_dead_are_left_alone() -> void:
	for cell: String in ["break.people", "heal.people", "copy.people", "break.memory", "change.memory", "copy.memory", "sense.memory"]:
		var city := FakeCity.new()
		var powers := CityPowers.new(city)
		var id := powers.give(0, _power(cell), 0)
		_check(powers.why_not(id, 0, AIM) == "", "%s does not work on the living" % cell)
		city.world.people[1].status = "dead"
		_check(powers.use(id, 0, AIM) == -1, "%s worked on someone dead" % cell)
	var after := FakeCity.new()
	var held := CityPowers.new(after)
	var mine := held.give(0, _power("break.people"), 0)
	after.world.people[0].status = "dead"
	_check(held.use(mine, 0, AIM) == -1, "a dead person used a power")


func _spared_people_are_missed() -> void:
	var city := FakeCity.new()
	var powers := CityPowers.new(city)
	var id := powers.give(0, _power("break.people", "aura"), 0)
	var aim := AIM.duplicate()
	aim.spare = [1]
	var ev := powers.use(id, 0, aim)
	_check(ev != -1 and city.world.events[ev].d.changes.all(func(c: Dictionary) -> bool: return c.person != 1), "an aura hit someone it should leave out")
