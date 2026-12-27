extends SceneTree
## Tests people with more than one power in the real city: sets, second powers, leaps in strength, and what they can do.
## godot --headless --path . -s powers/tests/check_several.gd -- SEED

var _failed := 0
var _done := 0


func _init() -> void:
	var rules: Dictionary = PowerParts.data().awaken
	rules.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var seed_at := int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 1
	_best_of_each(seed_at)
	_exposed_again(seed_at)
	_struck(seed_at)
	_sets(seed_at)
	_shocked_into_a_mix(seed_at)
	_fights(seed_at)
	print("%d checks, %d problems" % [_done, _failed])
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	_done += 1
	if not ok:
		_failed += 1
		print("  - ", what)


func _city(number: int) -> RefCounted:
	var w: RefCounted = load("res://sim/world.gd").new()
	w.start(number)
	w.run_days(1)
	return w


func _adults(w: RefCounted) -> Array:
	return w.people.filter(func(p: Object) -> bool: return p.status == "free" and not p.get("visitor") and p.role not in ["officer", "detective"])


## Each effect comes from whichever of their powers does it best, and all of it survives a save.
func _best_of_each(number: int) -> void:
	var w := _city(number)
	var p: Object = _adults(w)[0]
	w.habits.gift(p.id, "flight", 40)
	_check(w.habits.gift_more(p.id, "strength", 70) >= 0, "a second power was refused")
	_check(w.habits.gift_more(p.id, "strength", 70) == -1, "the same power twice")
	_check(w.habits.gift_more(p.id, "force_blast", 55) >= 0, "a third power was refused")
	_check(w.habits.gift_more(p.id, "speed", 20) >= 0, "a fourth power was refused")
	_check(w.habits.gift_more(p.id, "fire", 20) == -1, "five powers")
	var k: Dictionary = w.powers.state.known[p.id]
	_check(KnownPowers.each(k).size() == 4 and k.id == "flight", "they do not have the four")
	_check(KnownPowers.by(k, "fly").strength == 40 and KnownPowers.by(k, "strength").strength == 70, "an effect has the strength of another power")
	_check(w.powers.state.strong[p.id] == 70 and w.powers.state.fast[p.id] == 20, "strength or speed is wrong: %s %s" % [w.powers.state.strong.get(p.id), w.powers.state.fast.get(p.id)])
	_check(k.does.has("fly") and k.does.has("blast") and k.does.has("speed"), "something they should do is missing: %s" % [k.does.keys()])
	w.habits.known.stronger(p.id, "force_blast", 9)
	_check(KnownPowers.one(k, "force_blast").strength == 64 and k.strength == 40, "the wrong power grew")
	var again: RefCounted = load("res://sim/world.gd").new()
	again.load_state(w.save_state())
	_check(JSON.stringify(again.powers.state.known[p.id]) == JSON.stringify(k), "a save loses some of it")
	for e: Dictionary in w.events.filter(func(e: Dictionary) -> bool: return e.kind == "gift"):
		_check(w.powers.tell(e.id) != "", "no words for a gift")
	again.close()
	w.close()


## An accident that reaches somebody with a power gives a second one, or makes theirs far stronger. Four is the most.
func _exposed_again(number: int) -> void:
	var w := _city(number)
	var seconds := 0
	var surges := 0
	for p: Object in _adults(w).slice(0, 8):
		var born: int = w.habits.gift(p.id, "flight", 30)
		for i in 8:
			var before: Dictionary = w.powers.state.known[p.id].duplicate(true)
			var from: int = w.events.size()
			w.habits.expose([p.id], "lab_accident", born, 1.0)
			var now: Dictionary = w.powers.state.known[p.id]
			for e: Dictionary in w.events.slice(from):
				if e.kind == "second_power":
					seconds += 1
					_check(KnownPowers.each(now).size() == KnownPowers.each(before).size() + 1 and KnownPowers.one(now, e.d.known).strength == e.d.strength, "a second power that is not there")
				elif e.kind == "power_surge":
					surges += 1
					_check(now.strength == e.d.strength and now.strength > before.strength, "a leap that did not happen")
				if i == 0 or p.id == 0:
					print("     ", w.powers.tell(e.id))
		_check(KnownPowers.each(w.powers.state.known[p.id]).size() <= KnownPowers.MOST, "more than four")
	_check(seconds > 5 and surges > 5, "seconds %d, leaps %d" % [seconds, surges])
	w.close()


## Living through a hard hit from a strong power.
func _struck(number: int) -> void:
	var rules: Dictionary = PowerParts.data().awaken
	var kept: float = rules.shock_again
	rules.shock_again = 5.0
	var w := _city(number)
	var two := _adults(w).slice(0, 2)
	w.habits.gift(two[0].id, "force_blast", 90)
	w.habits.gift(two[1].id, "flight", 30)
	var ev: int = w.event("dream", [two[0].id, two[1].id], -1, [], {"move": "power", "hit": true, "dmg": 30, "known": "force_blast"})
	w.events[ev].kind = "blow"
	var from: int = w.events.size()
	w.habits._struck(w.events[ev])
	var changed: Array = w.events.slice(from).filter(func(e: Dictionary) -> bool: return e.kind in ["second_power", "power_surge"])
	_check(changed.size() == 1 and changed[0].who[0] == two[1].id, "a hard hit changed nobody")
	for e: Dictionary in changed:
		print("     ", w.powers.tell(e.id))
	w.habits._struck(w.events[ev])
	_check(w.events.size() == from + changed.size(), "one fight counted twice")
	w.events[ev].d.dmg = 5
	w.powers.state.shocked.clear()
	w.habits._struck(w.events[ev])
	_check(w.events.size() == from + changed.size(), "a light hit changed somebody")
	rules.shock_again = kept
	w.close()


## Those who wake with several get ones that belong together.
func _sets(number: int) -> void:
	var rules: Dictionary = PowerParts.data().awaken
	var kept: float = rules.set_share
	rules.set_share = 1.0
	rules.known_share = 1.0
	var w := _city(number)
	var several := 0
	var people := _adults(w).slice(0, 14)
	w.habits.expose(people.map(func(p: Object) -> int: return p.id), "lab_accident", 0, 1.0)
	for e: Dictionary in w.events.filter(func(e: Dictionary) -> bool: return e.kind == "awakened"):
		var k: Dictionary = w.powers.state.known.get(e.who[0], {})
		if e.d.has("more"):
			several += 1
			_check(KnownPowers.each(k).size() == e.d.more.size() + 1, "the story says %d, they have %d" % [e.d.more.size() + 1, KnownPowers.each(k).size()])
			print("     ", w.powers.tell(e.id))
	_check(several >= 7, "only %d of 14 woke with several" % several)
	rules.set_share = kept
	w.close()


## Two people with four powers each really use more than one of them in fights.
func _fights(number: int) -> void:
	var used := {}
	for i in 6:
		var w := _city(number + i)
		var two := _adults(w).slice(0, 2)
		for id: String in ["force_blast", "fire", "flight", "strength"]:
			w.habits.gift_more(two[0].id, id, 60)
		for id: String in ["body_ice", "speed", "force_field", "lightning"]:
			w.habits.gift_more(two[1].id, id, 60)
		while w.hour() < 12.0 or w.brawl.busy(two[0]) or w.brawl.busy(two[1]):
			w.step()
		two[0].pos = w.places[w.first_of("grocery")].front
		two[1].pos = two[0].pos + Vector2i(4, 0)
		var on: int = w.fights.size()
		w.brawl.start(two[0], two[1], [0], "grudge")
		for n in 200:
			w.step()
			if not w.fights[on].on:
				break
		for e: Dictionary in w.events:
			if e.kind == "blow" and e.d.get("known", "") != "":
				var k: Dictionary = w.powers.state.known[e.who[0]]
				_check(KnownPowers.each(k).any(func(x: Dictionary) -> bool: return x.id == e.d.known), "uses a power they do not have: %s" % e.d.known)
				used[e.d.known] = used.get(e.d.known, 0) + 1
		w.close()
	print("     used in fights: ", used)
	_check(used.size() >= 3, "too few different powers used")


## A hard hit that wakes somebody with none of the known powers still gives them one.
func _shocked_into_a_mix(number: int) -> void:
	var rules: Dictionary = PowerParts.data().awaken
	var kept: float = rules.known_share
	rules.known_share = 0.0
	var w := _city(number)
	var people := _adults(w).slice(0, 6)
	var changed: Array = w.habits.expose(people.map(func(p: Object) -> int: return p.id), "power_shock", 0, 1.0)
	_check(changed.size() == 6 and changed.all(func(id: int) -> bool: return not w.powers.powers_of(id).is_empty()), "a hard hit left somebody with no power: %s" % [changed])
	rules.known_share = kept
	w.close()
