extends SceneTree
## Tests power habits inside the real city. Run it from the city's project:
## godot --headless --path . -s powers/tests/check_in_city.gd -- FIRST_SEED LAST_SEED

var _failed := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 1
	var last := int(args[1]) if args.size() > 1 else 5
	var totals := {"runs": 0, "woke": 0, "runs_used": 0, "uses": 0, "protect": 0, "revenge": 0, "profit": 0, "rule": 0, "carry_on": 0, "teamed_up": 0, "turned": 0, "acts_wrong": 0, "came_to": 0, "power_grew": 0}
	for number in range(first, last + 1):
		_one_city(number, totals)
	_shared_accident(first)
	_after_a_death(first)
	_a_hero_team(first)
	_a_change_of_heart(first)
	_a_mind_held(first)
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
			_check(w.powers.state.powers.all(func(p: Dictionary) -> bool: return p.source == "mutation"), "seed %d: an accident or serum nobody caused" % number)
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


## Two heroes from one accident meet, share a name.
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
	w.close()


func _someone_with(w: RefCounted, choice: String, power: Dictionary, not_these: Array = []) -> Object:
	for p: Object in w.people:
		if p.role in ["officer", "detective", "pawnbroker"] or p.plan >= 0 or p.id in not_these or p.persona >= 0:
			continue
		var cause: int = w.event("holdup", [p.id], p.home, [], {"staff": [], "others": []})
		w.habits._wake(p.id, "threat", {"choice": choice, "scores": {}}, "mutation", cause)
		if not power.is_empty():
			var id: int = w.powers.powers_of(p.id)[0]
			w.powers.state.powers[id].merge(power, true)
		return p
	return null


## One kind of trouble never turns a hero, however often it comes. Two kinds can, and all of it is the cause.
func _a_change_of_heart(number: int) -> void:
	var w := _city(number)
	w.run_days(1)
	var p := _someone_with(w, "protect", {})
	p.honesty = 0.5
	var turns: SideTurns = w.habits.turns
	for i in 5:
		turns._feel(p.id, "betrayed", w.event("cut_out", [0, p.id], -1, [], {}))
	turns.step()
	_check(turns.side_of(p.id) == "good", "one kind of trouble turned a hero")
	var last: int = w.event("jailed", [p.id], -1, [], {"days": 1, "hurt": false, "killed": false})
	turns._feel(p.id, "jailed", last)
	turns.step()
	var turned: Array = w.events.filter(func(e: Dictionary) -> bool: return e.kind == "turned")
	_check(turned.size() == 1 and turns.side_of(p.id) == "dark", "enough trouble did not turn a hero")
	_check(turned.size() == 1 and turned[0].causes.size() == 2 and last in turned[0].causes, "turning does not lead back to its causes")
	_check(p.honesty < 0.2, "the city would still see an honest person")
	turns._feel(p.id, "grief", w.event("hears", [p.id], -1, [], {}))
	turns._feel(p.id, "healed", w.event("hears", [p.id], -1, [], {}))
	turns.step()
	_check(turns.side_of(p.id) == "good", "a villain cannot turn good")
	w.close()


## A held hero joins a robbery through the city's own planning, comes round, and remembers.
func _a_mind_held(number: int) -> void:
	for how: String in ["knock", "time", "controller", "loved"]:
		var w := _city(number)
		w.run_days(1)
		var hero := _someone_with(w, "protect", {})
		var boss := _someone_with(w, "rule", {"verb": "control", "target": "people", "shape": "touch", "cost": "tires", "rank": 1, "flaws": [{"kind": "fails_angry"}]}, [hero.id])
		var before := [hero.honesty, hero.greed]
		for p: Object in [hero, boss]:
			w.stop(p)
			w.settle(p)
			p.pos = w.places[boss.home].safe
			p.injury = 0.0
			p.energy = 90.0
		hero.nerve = 0.4
		hero.sharp = 0.4
		var ev: int = w.powers.use(w.powers.powers_of(boss.id)[0], boss.id, {"person": hero.id}, [])
		_check(ev >= 0 and w.powers.state.turns.holds.has(hero.id), "the hold did not take")
		if ev < 0:
			w.close()
			continue
		w.habits.turns.notice(w.events[ev])
		_check(w.habits.turns.side_of(hero.id) == "dark" and hero.honesty < 0.1, "a held hero still acts like one")
		var plan := {"id": w.plans.size(), "leader": boss.id, "crew": [boss.id], "asked": [], "step": "crew", "ev": ev, "target": w.first_of("grocery"), "crime_ev": -1}
		w.plans.append(plan)
		w.crime._recruit(boss, plan, hero)
		_check(hero.id in plan.crew, "a held hero refused the job")
		plan.crime_ev = w.event("holdup", [boss.id, hero.id], plan.target, [ev], {"staff": [], "others": []})
		plan.step = "done"
		hero.plan = -1
		match how:
			"knock":
				hero.injury = 25.0
				hero.hurt_ev = ev
			"time":
				w.tick += 4 * w.DAY
			"controller":
				boss.status = "jailed"
				boss.arrest_ev = ev
			"loved":
				w.powers.state.turns.holds[hero.id].signs = [ev, ev, ev]
		w.habits.turns.step()
		var woke: Array = w.events.filter(func(e: Dictionary) -> bool: return e.kind == "came_to")
		_check(woke.size() == 1 and woke[0].d.how == how and woke[0].d.did == 1 and plan.crime_ev in woke[0].causes, "%s did not break the hold" % how)
		_check([hero.honesty, hero.greed] == before and w.powers.state.roles[hero.id].choice == "protect", "%s: they did not get themselves back" % how)
		_check(hero.beliefs.any(func(b: Dictionary) -> bool: return b.who == boss.id and b.sure == 1.0), "%s: they do not know who did it" % how)
		_check(hero.rel[boss.id] < 0.0, "%s: no hard feelings" % how)
		w.close()
