extends SceneTree
## Gives several people in the real city a power with one effect, lets them live for two weeks, and counts what they did with it.
## godot --headless --path . -s powers/tests/check_life.gd -- FIRST LAST [tell] [EFFECT ...]

const SILENT := ["night_sight", "no_food", "talk_mind", "quench"]   # these leave no event of their own
var _failed := 0


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	var only: Array = Array(a.slice(2)).filter(func(x: String) -> bool: return x != "tell")
	var seen := {}
	for effect: String in KnownPowers.IN_LIFE:
		if not only.is_empty() and effect not in only:
			continue
		seen[effect] = 0
		for number in range(int(a[0]) if a.size() > 0 else 1, (int(a[1]) if a.size() > 1 else 1) + 1):
			seen[effect] += _one(number, effect, "tell" in a)
	print(seen)
	print("%d problems" % _failed)
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  - ", what)


func _one(number: int, effect: String, tell: bool) -> int:
	var w: RefCounted = load("res://sim/world.gd").new()
	var story: RefCounted = load("res://sim/story.gd").new(w)
	w.start(number)
	w.run_days(1)
	var with: Array = []
	for id: String in EffectWorld.catalog():
		for use: Dictionary in EffectWorld.catalog()[id].uses:
			if effect in use.calls and w.habits.known._shows(use):
				with.append([id, int(use.at)])
				break
	_check(not with.is_empty(), "no power has " + effect)
	if with.is_empty():
		return 0
	var given := 0
	for p: Object in w.people:
		if p.role in ["officer", "detective"] or given >= 12:
			continue
		var pick: Array = with[(given + number) % with.size()]
		w.habits.gift(p.id, pick[0], maxi(int(pick[1]), 20 + given * 6), "profit" if given % 3 == 0 else "protect")
		given += 1
	var from: int = w.events.size()
	w.run_days(14)
	var count := 0
	for e: Dictionary in w.events.slice(from):
		if e.kind in ["uses_power", "way_clear", "lent_over", "faded", "came_down", "got_free"] or e.kind == "called" and e.d.how in ["power", "foresaw"] or e.kind == "fire_out":
			var line: String = story.line(e)
			_check(not line.contains("%") and line != "", "%s: %s" % [effect, line])
			if tell:
				print("   day %d  %s" % [e.t / w.DAY, line])
		if e.kind == "uses_power" and e.d.effect == effect:
			count += 1
			_check(not e.causes.is_empty(), effect + " with no cause")
			if e.d.effect in ["track", "see_past", "read_object", "find_metal", "animals", "ask_dead", "true_sight"]:
				_check(w.plans.any(func(q: Dictionary) -> bool: return e.who[1] in q.crew and q.crime_ev in e.causes) or effect == "true_sight", effect + " named somebody who did not do it")
	for f: Dictionary in w.faults:
		_check(false, "%s: fault %s" % [effect, f])
	w.close()
	return count
