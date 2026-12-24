extends SceneTree
## Tests power habits inside the real city. Run it from the city's project:
## godot --headless --path . -s powers/tests/check_in_city.gd -- FIRST_SEED LAST_SEED

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 1
	var last := int(args[1]) if args.size() > 1 else 5
	var totals := {"runs": 0, "woke": 0, "runs_used": 0, "uses": 0, "protect": 0, "revenge": 0, "profit": 0, "rule": 0}
	for number in range(first, last + 1):
		_one_city(number, totals)
	_shared_accident(first)
	_after_a_death(first)
	print(JSON.stringify(totals))
	print("%d problems" % _failed)
	quit(1 if _failed else 0)


func _city(number: int) -> RefCounted:
	var w: RefCounted = load("res://sim/world.gd").new()
	w.start(number)
	return w


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  - ", what)


func _one_city(number: int, totals: Dictionary) -> void:
	var w := _city(number)
	w.run_days(30)
	var woke := 0
	var uses := 0
	var altered := {}
	for e: Dictionary in w.events:
		if e.kind == "awakened":
			woke += 1
			totals[e.d.choice] += 1
		elif e.kind == "power":
			uses += 1
			if e.d.target != "memory" or e.d.verb not in ["break", "change"]:
				continue
			for change: Dictionary in e.d.changes:
				var key := [e.who[0], change.person, e.t / w.DAY]
				_check(not altered.has(key), "seed %d: %s altered twice in a day" % [number, key])
				altered[key] = true
	_check(w.habits._living_holders() <= 1, "seed %d has too many powers" % number)
	totals.runs += 1
	totals.woke += woke
	totals.uses += uses
	totals.runs_used += 1 if uses > 0 else 0
	w.close()


## One accident can change several people, and the city keeps running with all of them.
func _shared_accident(number: int) -> void:
	var w := _city(number)
	w.run_days(2)
	var near: Array = range(6)
	var cause: int = w.event("bill", [near[0]], -1, [], {})
	var changed: Array = w.habits.expose(near, "lab_accident", cause, 1.0)
	_check(changed == near, "an accident left someone out: %s" % [changed])
	_check(w.habits.expose(near, "serum", cause, 1.0).is_empty(), "someone was changed twice")
	for id: int in near:
		_check(w.events[w.powers.state.roles[id].ev].causes == [cause], "an accident power has no cause")
	w.events[cause].kind = "test"
	for i in 8 * w.DAY / 60:
		w.habits.step()
		w.tick += 60
	w.close()


func _after_a_death(number: int) -> void:
	var w := _city(number)
	var people: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"])
	var cause: int = w.event("bill", [people[0].id], -1, [], {})
	for i in 400:
		w.habits._maybe_wake(people[i % people.size()].id, "debt", cause)
	_check(w.habits._living_holders() == 1, "a block of 30 has %d powers" % w.habits._living_holders())
	var holder: int = w.powers.state.held.keys()[0]
	w.people[holder].status = "dead"
	for i in 400:
		w.habits._maybe_wake(people[i % people.size()].id, "debt", cause)
	_check(w.habits._living_holders() == 1 and w.powers.state.held.size() == 2, "no new power after the holder died")
	w.close()
