extends SceneTree
## A city where one person in three has a strong power, to see everything meet everything else for a week.
## Any power can come up. Money must not appear or vanish, nobody may get stuck, and every line has to say something.
## godot --headless --path . -s powers/tests/check_many.gd -- FIRST LAST [DAYS]

class Ears extends Logger:
	var errors: Array = []
	func _log_error(_f: String, _file: String, _line: int, code: String, rationale: String, _e: bool, _t: int, _b: Array) -> void:
		errors.append("%s:%d %s %s" % [_file, _line, code, rationale])

var _failed := 0


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	var ears := Ears.new()
	OS.add_logger(ears)
	var used := {}
	for number in range(int(a[0]), int(a[1]) + 1):
		_one(number, int(a[2]) if a.size() > 2 else 8, used)
	for e: String in ears.errors.slice(0, 8):
		_check(false, e)
	var keys := used.keys()
	keys.sort()
	print("used: ", ", ".join(keys.map(func(k: String) -> String: return "%s %d" % [k, used[k]])))
	print("%d problems" % _failed)
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		if _failed < 25:
			print("  - ", what)


func _one(number: int, days: int, used: Dictionary) -> void:
	var w: RefCounted = load("res://sim/world.gd").new()
	var story: RefCounted = load("res://sim/story.gd").new(w)
	w.start(number)
	w.run_days(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var ids := EffectWorld.catalog().keys()
	var able: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and not p.get("visitor"))
	for i in able.size() / 3:
		w.habits.gift(able[i * 3].id, ids[rng.randi_range(0, ids.size() - 1)], rng.randi_range(60, 100), ["protect", "profit", "rule", "revenge"][i % 4])
	w.run_days(days)
	for e: Dictionary in w.events:
		var line: String = story.line(e)
		_check(line != "" and not line.contains("%") and not line.contains("<null>"), "seed %d: %s says: %s" % [number, e.kind, line])
		if e.kind == "uses_power":
			used[e.d.effect] = used.get(e.d.effect, 0) + 1
			_check(line.contains(" uses ") == false, "seed %d: %s has no line of its own" % [number, e.d.effect])
		elif e.kind in DeepTricks.KINDS:
			used[e.kind] = used.get(e.kind, 0) + 1
		for did: String in e.d.get("did_to", []) if e.kind == "blow" else []:
			used["fight:" + did] = used.get("fight:" + did, 0) + 1
	for f: Dictionary in w.faults:
		_check(false, "seed %d: %s" % [number, f])
	for p: Object in w.people:
		_check(p.status != "free" or p.act.get("held", "") == "" or w.powers.state.stuck.has(p.id), "seed %d: %s is held by nothing" % [number, p.name])
		_check(p.status != "away" or p.get("visitor") or not w.powers.state.banished.has(p.id) or w.powers.state.banished[p.id].until >= w.tick, "seed %d: %s never came back" % [number, p.name])
	w.close()
