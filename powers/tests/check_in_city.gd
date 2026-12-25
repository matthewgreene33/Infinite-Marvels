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
	_common(first, last)
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	_known_powers(first)
	_a_robber_asleep(first, last)
	PowerParts.data().awaken.known_share = 0.0  # the rest is about the invented mixes
	_shared_accident(first)
	_after_a_death(first)
	_a_hero_team(first)
	_a_change_of_heart(first)
	_a_mind_held(first)
	_a_name_for_a_mask(first)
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
	var by_themselves: Array = w.powers.state.held.keys()
	_check(w.habits._living_holders() <= w.habits._room_for(PowerParts.data().awaken) + 1, "seed %d has too many powers" % number)  # one of those who left room may have died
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
	var first: Array = near.map(func(id: int) -> int: return w.powers.state.roles[id].ev)
	w.habits.expose(near, "serum", cause, 1.0)  # a second dose changes what they have, and makes nobody start over
	_check(near.map(func(id: int) -> int: return w.powers.state.roles[id].ev) == first, "a second dose woke someone again")
	for id: int in near:
		_check(w.events[w.powers.state.roles[id].ev].causes == [cause], "an accident power has no cause")
	w.events[cause].kind = "test"
	for i in 8 * w.DAY / 60:
		w.habits.step()
		w.tick += 60
	w.close()


func _after_a_death(number: int) -> void:
	PowerParts.data().awaken.at_least = 1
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


## Three good deeds that a few people saw. Word spreads by talk until enough of the block knows, and one killing ends it.
func _a_name_for_a_mask(number: int) -> void:
	var w := _city(number)
	w.run_days(1)
	var p: Object = w.people.filter(func(q: Object) -> bool: return q.role not in ["officer", "detective"] and q.persona < 0)[0]
	var others: Array = w.people.filter(func(q: Object) -> bool: return q.id != p.id).map(func(q: Object) -> int: return q.id)
	var up: int = w.event("mask_up", [p.id], -1, [], {"coat": "red"})
	var x := {"id": w.personas.size(), "wearer": p.id, "name": "Cardinal", "coat": "red", "active": true, "since": w.day(), "nights": 0,
			"last_night": w.day() + 99, "deeds": [], "wrongs": [], "visited": [], "carry": -1, "ev": up}
	w.personas.append(x)
	p.persona = x.id
	for i in 2:
		x.deeds.append(w.event("left_on_step", [p.id], 0, [up], {"amt": 5}))
		w.events[x.deeds[-1]].seen = others.slice(0, 2)
	x.deeds.append(w.event("fight", [others[5], p.id], 0, [up], {"winner": others[5], "loser": p.id, "over": "stop", "how": "fled", "tool": ""}))
	w.events[x.deeds[-1]].seen = [others[4]]
	var names: HeroNames = w.habits.names
	names.step()
	_check(names.deeds(x).size() == 2 and names.who_knows(x).size() == 2, "a lost fight counts as a deed")
	x.deeds.append(w.event("left_on_step", [p.id], 0, [up], {"amt": 5}))
	names.step()
	_check(not names.is_hero(x.id), "a hero that hardly anybody has heard of")
	for day in 12:
		w.run_days(1)
		if names.is_hero(x.id):
			break
	_check(names.is_hero(x.id), "word never got around: %d know" % names.who_knows(x).size())
	var named: Array = w.events.filter(func(e: Dictionary) -> bool: return e.kind == "called_hero")
	_check(named.size() == 1 and named[0].d.know >= 0.4 * named[0].d.of and x.deeds[0] in named[0].causes, "called a hero for no reason")
	for e: Dictionary in w.events:
		if e.kind == "told_of_mask":
			_check(e.causes.size() == 1 and (e.who[0] in w.events[e.causes[0]].seen or e.who[0] in w.events[e.causes[0]].who), "someone passed on what they never heard")
	x.active = false
	w.event("mask_down", [p.id, others[0]], 0, [up], {"why": "killed", "name": x.name})
	names.step()
	_check(not names.is_hero(x.id) and w.events[-1].kind == "hero_no_more", "still a hero after a killing")
	print("     hero name: %s" % (w.powers.tell(named[0].id) if not named.is_empty() else "none"))
	w.close()


## Every effect a catalog power can have in the city, used once on something real.
func _known_powers(number: int) -> void:
	var w := _city(number)
	w.run_days(1)
	while w.hour() < 12.0:
		w.step()
	var people: Array = w.people.filter(func(q: Object) -> bool: return q.role not in ["officer", "detective"] and q.plan < 0)
	var a: Object = people[0]
	var b: Object = people[1]
	var known: KnownPowers = w.habits.known
	for case: Array in [["teleport", 30], ["disarm", 30], ["wound", 30], ["heal", 30], ["wipe_memory", 30], ["false_memory", 30], ["read_mind", 30],
			["sleep", 45], ["calm", 30], ["fog", 30], ["rain", 30], ["disguise", 30]]:
		var id := _power_with(case[0], w)
		known.give(a.id, id, case[1], "mutation", 0)
		if not w.powers.state.known[a.id].does.has(case[0]):
			known.give(a.id, id, 100, "mutation", 0)
		_check(w.powers.state.known[a.id].does.has(case[0]), "%s does not give %s" % [id, case[0]])
		var pw: int = w.powers.state.known[a.id].does.get(case[0], -1)
		if pw < 0:
			continue
		w.powers.state.powers[pw].flaws = []
		for p: Object in [a, b]:
			w.stop(p)
			w.settle(p)
			p.pos = w.places[a.home].safe
			p.energy = 100.0
			p.injury = 0.0
		b.act = {"k": "home", "dur": 9999, "speed": 3}
		b.next = w.tick + 9999
		var crime: int = w.event("holdup", [a.id, b.id], a.home, [], {"staff": [], "others": []})
		b.beliefs = [{"ev": crime, "crime": 0, "who": people[2].id, "looks": {}, "sure": 0.9, "source": "saw", "near": 0}]
		a.beliefs = []
		b.grudges = [{"who": people[2].id, "place": -1, "ev": crime, "heat": 0.9, "done": false}]
		if case[0] == "heal":
			b.injury = 50.0
			b.hurt_ev = crime
		var item: Dictionary = w.items[0]
		w.give(item, b.id, -1, crime)
		w.sky = {"kind": "clear", "until": 0, "ev": -1, "sent": false}
		var aim := {"person": b.id, "ev": crime, "blame": people[3].id}
		if case[0] == "disarm":
			aim = {"item": item.id}
		elif case[0] == "teleport":
			aim = {"place": w.places.filter(func(l: Object) -> bool: return l.id != a.home and w.powers._gap(a.pos, l.safe) <= KnownPowers.reach(w.powers.state.powers[pw]))[0].id}
		var strength: int = w.powers.state.known[a.id].strength
		var ev: int = w.powers.use(pw, a.id, aim, [crime])
		_check(ev >= 0 and not w.events[ev].d.changes.is_empty(), "%s did nothing in the city" % case[0])
		if ev < 0:
			continue
		print("     %s" % w.powers.tell(ev))
		var seen: Dictionary = w.events[ev].d.look
		_check(seen.did.size() == 1 and seen.did[0].effect == case[0] and case[0] in EffectWorld.catalog()[seen.power].uses[seen.use].calls and seen.strength == float(strength), "%s is drawn as something else" % case[0])
		_check(strength == 100 or w.powers.state.known[a.id].strength == strength + 1, "%s did not get better with use" % case[0])
		match case[0]:
			"teleport": _check(w.map.place_of(a.pos) == aim.place, "teleport went nowhere")
			"disarm": _check(item.holder == a.id, "disarm took nothing")
			"wound": _check(b.injury > 0.0 and b.hurt_ev == ev, "wound hurt nobody")
			"heal": _check(b.injury < 50.0, "heal closed nothing")
			"wipe_memory": _check(b.beliefs.is_empty() or b.beliefs[0].sure < 0.9, "wipe left the memory")
			"false_memory": _check(b.beliefs[0].who == people[3].id, "false memory changed nothing")
			"read_mind": _check(a.beliefs.size() == 1 and a.beliefs[0].who == people[2].id, "read nothing")
			"calm": _check(b.grudges[0].done, "still angry")
			"disguise": _check(a.height == b.height and a.build == b.build, "looks the same")
			"fog", "rain":
				_check(w.sky.kind == case[0] and w.above.blame([case[0]]) == ev, "the sky does not know why")
				for i in 721:
					w.step()
				_check(w.sky.kind == "clear", "the weather never ends")
			"sleep":
				_check(w.asleep(b) and not w.can_see(b, a.pos), "not asleep")
				for i in ceili(w.events[ev].d.changes[0].minutes * 12.0) + 3:
					w.step()
				_check(b.act.get("k", "") != "sleep" or b.next > w.tick + 24 or b.energy < 40.0, "never woke")
	# Healing fast and hardly tiring need no choice.
	for effect: String in ["regenerate", "no_sleep"]:
		known.give(b.id, _power_with(effect, w), 60, "mutation", 0)
		b.injury = 40.0
		b.hurt_ev = 0
		b.energy = 50.0
		var plain: Object = people[4]
		plain.injury = 40.0
		w.settle(b)
		known.step()
		b.act = {"k": "home", "dur": 9999, "speed": 3}
		b.next = w.tick + 9999
		for i in 720 * 2:
			w.step()
		w.settle(b)
		if effect == "regenerate":
			_check(b.injury < 5.0, "healed no faster: %.1f" % b.injury)
			_check(w.events.any(func(e: Dictionary) -> bool: return e.kind == "healed_fast" and e.who[0] == b.id), "nobody can trace the healing")
	w.close()


func _power_with(effect: String, w: RefCounted) -> String:
	for strength: int in [30, 60, 100]:
		for id: String in EffectWorld.catalog():
			if w.habits.known.uses_of(id, strength).any(func(u: Dictionary) -> bool: return effect in u.calls):
				return id
	return ""


## A robber put to sleep in the middle of it is asleep: they see and hear nothing, and get up when the time is over.
## In a city that cannot show that, the power does not work on them.
func _a_robber_asleep(first: int, last: int) -> void:
	var tried := 0
	for number in range(first, last + 8):
		var w := _city(number)
		for i in 25 * w.DAY:
			w.step()
			var live: Array = w.plans.filter(func(p: Dictionary) -> bool: return p.step == "act" and p.crime_ev >= 0 and w.people[p.leader].act.get("k", "") == "rob")
			if live.is_empty() or not w.people[live[0].leader].path.is_empty():
				continue
			var thief: Object = w.people[live[0].leader]
			if not w.powers.link.can_fall_asleep(thief):
				_check(not w.powers.link._knows_out_cold(), "seed %d: a robber who cannot nod off" % number)
				break
			tried += 1
			var ev: int = w.event("power", [thief.id], live[0].target, [live[0].crime_ev], {"verb": "lull", "target": "people", "changes": [], "flaw": {}, "harmed": []})
			w.powers.link.fell_asleep(thief, 60, ev)
			_check(w.asleep(thief) and not w.can_see(thief, thief.pos + Vector2i(1, 0)), "seed %d: a sleeping robber still sees" % number)
			_check(live[0].step != "act" and thief.act.k == "down", "seed %d: the robbery goes on without them" % number)
			for t in 70:
				w.step()
				_check(t >= 58 or thief.status != "free" or w.asleep(thief), "seed %d: woke too soon" % number)
			_check(not w.asleep(thief) or thief.status != "free", "seed %d: a robber who never wakes" % number)
			break
		w.close()
	print("     %d robbers put to sleep in the act" % tried)



## Every city starts with a few: somebody who helps, somebody who takes, and somebody who just lives with it.
func _common(first: int, last: int) -> void:
	for number in range(first, last + 1):
		var w := _city(number)
		w.run_days(1)
		var had: Array = w.events.filter(func(e: Dictionary) -> bool: return e.kind == "has_power")
		_check(had.size() >= 2 and had[0].t < w.HOUR, "seed %d starts with %d powers" % [number, had.size()])
		var wants: Array = had.map(func(e: Dictionary) -> String: return e.d.choice)
		_check("protect" in wants and ("profit" in wants or "rule" in wants), "seed %d has no hero or no villain: %s" % [number, wants])
		for e: Dictionary in had:
			_check(w.powers.state.known.has(e.who[0]) and w.powers.tell(e.id).contains("for years"), "seed %d: a power that is not there" % number)
		w.close()
