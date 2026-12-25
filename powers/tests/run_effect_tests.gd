extends SceneTree
## godot --headless --path . -s tests/run_effect_tests.gd
## Runs every effect at seven strengths, and every use in data/catalog.json at the strength that unlocks it.
## A use works if every effect it calls leaves the test world different, and works partly if the catalog says
## something is still missing for it. Writes data/works.json.

const STRENGTHS := [1, 5, 10, 25, 50, 75, 100]

var _checks := 0
var _failed := 0
var _tried: Dictionary = {}  # effect and value: did it change anything


func _init() -> void:
	for effect: String in EffectWorld.effects():
		for strength: int in STRENGTHS:
			_check(_changes([effect], {}, strength), "%s at %d changes nothing" % [effect, strength])
	_bigger_is_never_smaller()
	_rules()
	_every_point_counts()
	_catalog()
	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		if _failed <= 40:
			print("FAILED: ", what)


## True if someone with these effects, or who uses them, leaves the world different.
func _changes(calls: Array, values: Dictionary, strength: float) -> bool:
	for setup in EffectScene.SETUPS:
		var w := EffectScene.make(setup)
		var before := w.consequences()
		for effect: String in calls:
			if EffectWorld.effects()[effect].always_on:
				w.people[0].gifts.append({"effect": effect, "value": values.get(effect, EffectWorld.value_at(effect, strength)), "strength": strength})
		# Having a power is not a change by itself.
		var after := w.consequences()
		after["person 0 gifts"] = before["person 0 gifts"]
		if after != before:
			return true
		var says := EffectMaker.new(w).use(0, {"calls": calls, "values": values, "at": strength}, strength)
		after = w.consequences()
		after["person 0 gifts"] = before["person 0 gifts"]
		if not says.is_empty() and after != before:
			return true
	return false


func _bigger_is_never_smaller() -> void:
	for effect: String in EffectWorld.effects():
		var shrinks: bool = effect == "undying"  # hours until they get up
		for i in range(1, STRENGTHS.size()):
			var low := EffectWorld.value_at(effect, STRENGTHS[i - 1])
			var high := EffectWorld.value_at(effect, STRENGTHS[i])
			_check(high < low if shrinks else high > low, "%s does not grow" % effect)


## One more point always makes a use stronger. Its value grows, it takes less out of the user, and what it does to
## the test world is different, unless there was nothing left to gain (a wound that already killed, for one).
func _every_point_counts() -> void:
	const ONLY_REACH := ["move_thing", "rewind"]  # one point shows only as reach and as effort
	const HAS_A_CEILING := ["wipe_memory", "wound", "choke", "drain_life", "heal", "ignite", "quench", "shock", "animals", "mend_thing"]
	var steps := 0
	for id: String in EffectWorld.catalog():
		for u: Dictionary in EffectWorld.catalog()[id].uses:
			for effect: String in u.calls:
				var shrinks: bool = effect == "undying"
				for s in range(int(u.at), 100):
					var low := EffectWorld.value_in(u, effect, s)
					var high := EffectWorld.value_in(u, effect, s + 1)
					steps += 1
					_check((high < low if shrinks else high > low) and EffectWorld.effort(s + 1) < EffectWorld.effort(s), "%s, %s: %d is no better than %d" % [id, effect, s + 1, s])
	for effect: String in EffectWorld.effects():
		if EffectWorld.effects()[effect].always_on or effect in ONLY_REACH:
			continue
		var before := ""
		var same := 0
		for s in range(1, 101):
			var after := _left_behind(effect, s)
			same += int(after == before)
			before = after
		_check(same == 0 or effect in HAS_A_CEILING and same < 45, "%s does the same at %d strengths" % [effect, same])
	print("     %d single points checked across the catalog" % steps)


func _left_behind(effect: String, strength: int) -> String:
	var out := ""
	for setup in EffectScene.SETUPS:
		var w := EffectScene.make(setup)
		var says := EffectMaker.new(w).make(0, effect, EffectWorld.value_at(effect, strength), strength)
		for p: Dictionary in w.people:
			p.erase("tired")
		out += "" if says == "" else str([w.people, w.places.slice(0, 60), w.items, w._timers.map(func(t: Dictionary) -> Array: return [t.key, t.until])])
	return out


## The rules other people live by, tried directly.
func _rules() -> void:
	var w := EffectScene.make(0)
	var m := EffectMaker.new(w)
	m.make(0, "sleep", 60.0, 50.0, {"person": 1})
	_check(not w.can_act(w.people[1]) and w.can_see(w.people[1]).is_empty() and w.strike(1, 0) == 0.0, "a sleeper acts")
	w.take_harm(w.people[1], 0.1)
	_check(w.can_act(w.people[1]), "pain does not wake a sleeper")
	w.people[1].gifts = [{"effect": "strong_mind", "value": 0.8, "strength": 70.0}]
	_check(m.make(0, "control_mind", 10.0, 50.0, {"person": 1}) == "", "a strong mind gives in to a weaker power")
	_check(m.make(0, "control_mind", 10.0, 95.0, {"person": 1}) != "", "a strong mind can never be controlled")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "invisible", 10.0, 50.0)
	_check(0 not in w.can_see(w.people[4]), "seen while invisible")
	w.people[4].gifts = [{"effect": "true_sight", "value": 1.0, "strength": 90.0}]
	_check(0 in w.can_see(w.people[4]), "true sight does not see the invisible")
	w.advance(11)
	w.people[4].gifts = []
	_check(0 in w.can_see(w.people[4]), "invisible forever")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "wound", 3.0, 100.0, {"person": 4})
	_check(w.people[4].dead, "three times someone's health does not kill")
	_check(m.make(0, "revive", 5.0, 10.0) != "" and not w.people[4].dead, "cannot bring back the newly dead")
	w.people[4].dead = true
	w.people[4].died = -500
	_check(m.make(0, "revive", 5.0, 10.0) == "", "brought back someone long dead")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "take_power", 10.0, 50.0, {"person": 1})
	_check(w.stat(w.people[0], "climb") > 0.0 and w.stat(w.people[1], "climb") == 0.0, "a stolen power did not move")
	w.advance(11)
	_check(w.stat(w.people[0], "climb") == 0.0 and w.stat(w.people[1], "climb") > 0.0, "a stolen power never went back")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "flood", 2.0, 50.0)
	var fish: Dictionary = w.people[0]
	fish.gifts = [{"effect": "no_air", "value": 9999.0, "strength": 80.0}]
	w.advance(60)
	_check(w.people[4].level < 0.5 and fish.level > 0.59, "water drowns the wrong people")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "reflect", 1.0, 100.0)
	var before: float = w.people[1].level
	w.strike(1, 0)
	_check(w.people[0].level == 0.6 and w.people[1].level < before, "a blow was not sent back")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "bind", 60.0, 40.0, {"person": 1})
	_check(not w.can_act(w.people[1]), "a bound person acts")
	w.people[1].gifts = [{"effect": "escape", "value": 90.0, "strength": 90.0}]
	_check(w.can_act(w.people[1]), "an escape artist stays bound")
	w = EffectScene.make(0)
	m = EffectMaker.new(w)
	m.make(0, "fog", 0.0, 20.0)
	w.people[1].gifts = [{"effect": "night_sight", "value": 5.0, "strength": 50.0}]
	_check(w.can_see(w.people[1]).is_empty(), "someone sees through fog")
	m.make(0, "choke", 0.3, 40.0, {"person": 4})
	_check(w.people[4].level < 0.5, "nobody is out of breath")
	w.people[4].gifts = [{"effect": "no_air", "value": 9.0, "strength": 20.0}]
	_check(m.make(0, "choke", 0.3, 40.0, {"person": 4}) == "", "choked someone who needs no air")
	m.make(0, "tunnel", 60.0, 40.0, {"to": 1})
	_check(1 in w.within_reach(w.people[1]), "nobody else can use the tunnel")
	m.make(0, "stop_time", 5.0, 50.0)
	_check(w.can_act(w.people[0]) and not w.can_act(w.people[1]), "stopping time stops the wrong people")


func _works(effect: String, u: Dictionary) -> bool:
	var value: float = u.get("values", {}).get(effect, EffectWorld.value_at(effect, u.at))
	var key := "%s %s %s" % [effect, value, u.at]
	if not _tried.has(key):
		_tried[key] = _changes([effect], {effect: value}, u.at)
	return _tried[key]


## Every use in the catalog, at the strength that unlocks it.
func _catalog() -> void:
	var powers := EffectWorld.catalog()
	if powers.is_empty():
		print("     no data/catalog.json yet")
		return
	var works := {}
	var uses := 0
	var missing := {}
	for id: String in powers:
		var list: Array = []
		var last := 0
		for u: Dictionary in powers[id].uses:
			uses += 1
			_check(u.at >= last and u.at >= 1 and u.at <= 100, "%s: uses are out of order at %s" % [id, u.at])
			last = u.at
			var unknown: Array = u.calls.filter(func(c: String) -> bool: return not EffectWorld.effects().has(c))
			_check(unknown.is_empty(), "%s: no effect called %s" % [id, unknown])
			var idle: Array = u.calls.filter(func(c: String) -> bool: return c not in unknown and not _works(c, u))
			_check(idle.is_empty(), "%s at %d: %s changes nothing" % [id, u.at, idle])
			var ok: bool = unknown.is_empty() and idle.is_empty() and not u.calls.is_empty()
			list.append(0 if not ok else 1 if not u.get("missing", []).is_empty() else 2)
			for word: String in u.get("missing", []):
				missing[word] = missing.get(word, 0) + 1
		works[id] = list
	var full: int = works.values().reduce(func(sum: int, l: Array) -> int: return sum + l.count(2), 0)
	var partly: int = works.values().reduce(func(sum: int, l: Array) -> int: return sum + l.count(1), 0)
	print("     %d powers, %d uses: %d work in the test world, %d work partly, %d do nothing yet" % [powers.size(), uses, full, partly, uses - full - partly])
	var order: Array = missing.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return missing[a] > missing[b])
	print("     most wanted: ", order.slice(0, 30).map(func(k: String) -> String: return "%s %d" % [k, missing[k]]))
	FileAccess.open("res://powers/data/works.json", FileAccess.WRITE).store_string(JSON.stringify({"note": "Written by tests/run_effect_tests.gd. One number for each use, in order: 2 works in the test world, 1 works but something is missing, 0 does nothing yet.", "works": works}, " "))
