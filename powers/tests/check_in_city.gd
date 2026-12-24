extends SceneTree
## Tests power habits inside the real city. Run it from the city's project:
## godot --headless --path . -s powers/tests/check_in_city.gd -- FIRST_SEED LAST_SEED

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 1
	var last := int(args[1]) if args.size() > 1 else 5
	var totals := {"runs": 0, "woke": 0, "runs_used": 0, "uses": 0, "protect": 0, "revenge": 0, "profit": 0, "rule": 0, "carry_on": 0, "lab_accident": 0, "took_serum": 0, "sold_vial": 0, "teamed_up": 0, "answers_call": 0}
	for number in range(first, last + 1):
		_one_city(number, totals)
	_shared_accident(first)
	_after_a_death(first)
	_a_crate_breaks(first)
	_a_hero_team(first)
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
			_check_source(w, e, number)
		elif totals.has(e.kind):
			totals[e.kind] += 1
		elif e.kind == "power":
			uses += 1
			if e.d.target != "memory" or e.d.verb not in ["break", "change"]:
				continue
			for change: Dictionary in e.d.changes:
				var key := [e.who[0], change.person, e.t / w.DAY]
				_check(not altered.has(key), "seed %d: %s altered twice in a day" % [number, key])
				altered[key] = true
	var by_themselves: Array = w.powers.state.powers.filter(func(p: Dictionary) -> bool: return p.source == "mutation")
	_check(by_themselves.size() <= 1, "seed %d has too many powers" % number)
	for item: Dictionary in w.items:
		_check((item.holder >= 0) != (item.place >= 0), "seed %d: %s is in two places or none" % [number, item.kind])
	totals.runs += 1
	totals.woke += woke
	totals.uses += uses
	totals.runs_used += 1 if uses > 0 else 0
	w.close()


## A power from an accident or a serum has to lead back to a delivery.
func _check_source(w: RefCounted, e: Dictionary, number: int) -> void:
	var source: String = w.powers.state.powers.filter(func(p: Dictionary) -> bool: return p.from_event == e.id)[0].source
	if source == "mutation":
		return
	var look: Array = [e.id]
	var kinds := {}
	while not look.is_empty():
		var at: Dictionary = w.events[look.pop_back()]
		kinds[at.kind] = true
		look.append_array(at.causes)
	_check(kinds.has("crate") and kinds.has("lab_accident" if source == "lab_accident" else "took_vial"), "seed %d: a %s power with no delivery behind it" % [number, source])


## One accident can change several people, and the city keeps running with all of them.
func _shared_accident(number: int) -> void:
	var w := _city(number)
	w.run_days(2)
	var near: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"]).slice(0, 6) \
			.map(func(p: Object) -> int: return p.id)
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


func _a_crate_breaks(number: int) -> void:
	var w := _city(number)
	w.run_days(1)
	w.tick += 11 * w.HOUR
	var shop: int = w.first_of("hardware")
	var crate_item: Dictionary = w.new_item("lab crate", ["o", 0], -1, shop)
	var crate_ev: int = w.event("crate", [0], shop, [], {})
	var lab: LabCrates = w.habits.lab
	lab.state = w.powers.state.lab
	lab.state.crates.append({"item": crate_item.id, "place": shop, "ev": crate_ev, "open": false, "until": w.tick + w.DAY})
	var inside: Array = [0, 1, 2, 3]
	for p: Object in w.people:
		w.settle(p)
		p.trail = [[0, shop if p.id in inside else p.home]]
	w.tick += 60
	lab._burst(lab.state.crates[-1], w.events[w.event("fight", [0, 1], shop, [crate_ev], {"loser": -1, "winner": -1})])
	var broke: Array = w.events.filter(func(e: Dictionary) -> bool: return e.kind == "lab_accident")
	_check(broke.size() == 1 and broke[0].who == inside, "the wrong people were in the accident")
	for id: int in inside:
		var changed: bool = w.powers.state.roles.has(id)
		var police: bool = w.people[id].role in ["officer", "detective"]
		_check(not (changed and police), "an officer got a power")
		_check(changed or w.people[id].injury > 0.0, "someone breathed it in and nothing happened")
	_check(lab.state.crates[-1].open and crate_item.kind == "broken crate", "the crate can break twice")
	w.close()


## Two heroes from one accident meet, share a name, and one runs to help the other.
func _a_hero_team(number: int) -> void:
	var w := _city(number)
	w.run_days(1)
	var pair: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.plan < 0).slice(0, 2)
	var a: Object = pair[0]
	var b: Object = pair[1]
	var cause: int = w.event("lab_accident", [a.id, b.id], a.home, [], {})
	w.habits.expose([a.id, b.id], "lab_accident", cause, 1.0)
	for p: Object in pair:
		w.powers.state.roles[p.id].choice = "protect"
		w.stop(p)
		p.pos = w.places[a.home].safe
		p.injury = 0.0
	w.tick += w.HOUR
	w.habits.teams.step()
	var team: Dictionary = w.habits.teams.team_of(a.id)
	_check(not team.is_empty() and b.id in team.members and team.side == "heroes", "two heroes from one accident did not team up")
	_check(a.rel.get(b.id, 0.0) >= 65.0, "teammates do not trust each other")
	w.habits.teams.step()
	_check(w.powers.state.teams.size() == 1, "the same pair teamed up twice")
	if not team.is_empty():
		var target: int = w.first_of("grocery")
		var plan := {"leader": a.id, "crew": [], "crime_ev": cause, "target": target, "id": 0}
		w.habits.teams._call_team(team, a, plan)
		_check(b.act.get("k", "") == "backup", "a teammate did not come when called")
		_check(w.events[-1].kind == "answers_call" and cause in w.events[-1].causes, "the call has no cause")
	w.close()
