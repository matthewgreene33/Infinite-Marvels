extends SceneTree
## Rare moments, set up on purpose in the real city: a death, a fire, a hole in a wall, a chase, a dark street.
## Everything is asked of the city itself, and the city has to answer differently because of the power.
## godot --headless --path . -s powers/tests/check_moments.gd -- FIRST LAST

var _failed := 0
var _checks := 0
var w: RefCounted
var story: RefCounted


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	for number in range(int(a[0]) if a.size() > 0 else 1, (int(a[1]) if a.size() > 1 else 3) + 1):
		for moment: Callable in [_undying, _revive, _cure, _quench, _mend, _night, _barriers, _evidence, _thoughts, _hunger, _water, _back, _over,
				_fever, _bad_luck, _nowhere, _truth, _dreams, _undone, _body, _gifts, _story, _strong, _streets, _roads, _calm_place, _details, _all_of_them, _to_the_clinic, _warnings, _no_warning, _a_body, _one_mind, _marks_stay, _on_the_street, _sound_asleep, _another_face, _had_it]:
			_start(number)
			moment.call()
			for f: Dictionary in w.faults:
				_check(false, "%s: fault %s" % [moment.get_method(), f])
			w.close()
	print("%d checks, %d problems" % [_checks, _failed])
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("  - ", what)


func _start(number: int) -> void:
	w = load("res://sim/world.gd").new()
	story = load("res://sim/story.gd").new(w)
	w.start(number)
	w.run_days(1)
	while w.hour() < 15.0:
		w.step()


func _able() -> Array:
	return w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and p.persona < 0)


func _hold(p: Object, effect: String, choice := "protect", least := 1) -> Dictionary:
	for id: String in EffectWorld.catalog():
		for use: Dictionary in EffectWorld.catalog()[id].uses:
			if effect in use.calls and w.habits.known._shows(use):
				w.habits.gift(p.id, id, maxi(least, int(use.at)), choice)
				w.stop(p)
				p.energy = 95.0
				return w.powers.state.known[p.id]
	_check(false, "no power has " + effect)
	return {}


func _put(p: Object, at: Vector2i) -> void:
	w.stop(p)
	p.pos = at
	p.path = []
	p.act = {"k": "home", "dur": 1}
	p.next = w.tick + 3 * w.HOUR


func _used(effect: String) -> int:
	return w.events.filter(func(e: Dictionary) -> bool: return e.kind == "uses_power" and e.d.effect == effect).size()


func _undying() -> void:
	var p: Object = _able()[0]
	var k := _hold(p, "undying", "protect", 90)
	var by: Object = _able()[1]
	var ev: int = w.event("blow", [by.id, p.id], -1, [k.ev], {"move": "strike", "hit": true, "dmg": 90})
	w.death.die(p, by, ev, "grudge", "")
	w.wake = 0  # the city sleeps until somebody is due, and this came from outside
	w.step()
	_check(p.status == "free" and p.act.get("k", "") == "down" and w.asleep(p), "undying: does not lie there as if dead")
	for i in 3 * w.HOUR:
		w.step()
	_check(not w.powers.state.stuck.has(p.id) or EffectWorld.value_at("undying", k.strength) > 3.0, "undying: never gets up")
	_check(p.status != "dead" and _used("undying") == 1, "undying: dead after all")


func _revive() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var by: Object = _able()[2]
	var k := _hold(o, "revive")
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	var ev: int = w.event("blow", [by.id, p.id], -1, [k.ev], {"move": "strike", "hit": true, "dmg": 90})
	w.death.die(p, by, ev, "grudge", "")
	_check(p.status != "dead" and _used("revive") == 1, "revive: nobody was saved")
	var q: Object = _able()[3]
	w.powers.state.known.erase(o.id)
	w.death.die(q, by, ev, "grudge", "")
	_check(q.status == "dead", "revive: saved by nobody")


func _cure() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_hold(o, "cure")
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	var ev: int = w.events.size() - 1
	w.powers.state.poison[p.id] = {"rate": 0.2, "until": w.tick + 2 * w.HOUR, "by": o.id, "ev": ev, "dmg": 0.0}
	w.powers.state.blind[p.id] = {"until": w.tick + w.HOUR, "ev": ev}
	_check(not w.can_see(p, p.pos + Vector2i(1, 0)), "blind people see")
	w.habits.due = 0
	w.wake = 0
	for i in 200:
		w.step()
	_check(not w.powers.state.poison.has(p.id) and not w.powers.state.blind.has(p.id) and _used("cure") == 1, "cure: still ill")


func _quench() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_hold(o, "quench", "protect", 100)
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	w.habits.known.set_alight(p.id, _able()[2].id, w.events.size() - 1, 40.0)
	w.habits.known.burn()
	_check(not w.powers.state.burning.has(p.id) and w.events[-1].kind == "fire_out" and w.events[-1].d.quenched, "quench: still burning")
	_check(story.line(w.events[-1]).contains("puts out"), story.line(w.events[-1]))


func _mend() -> void:
	var o: Object = _able()[0]
	_hold(o, "mend_thing", "protect", 100)
	var shop: int = w.first_of("grocery")
	var lot: Rect2i = w.map.lots[shop].rect
	for x in range(lot.position.x, lot.end.x):
		for y in range(lot.position.y, lot.end.y):
			var at := Vector2i(x, y)
			if w.smashed.is_empty() and w.map.tile(at) == w.map.WINDOW:
				w.walls.told(w.walls.smash("window", shop, at), [o.id], w.event("blow", [o.id, _able()[1].id], shop, [w.events.size() - 1], {"move": "strike", "hit": true, "over": "grudge"}), 0)
	var hole: Dictionary = w.smashed[0]
	_put(o, w.map.floor_tile(shop, false, w.rng))
	w.habits.due = 0
	w.wake = 0
	for i in 200:
		w.step()
	_check(w.smashed.is_empty() and w.map.tile(Vector2i(hole.at[0], hole.at[1])) == w.map.WINDOW, "mend_thing: the window is still broken")


func _night() -> void:
	while w.hour() > 1.0:
		w.step()
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_put(p, w.places[w.first_of("grocery")].front)
	var at: Vector2i = p.pos
	for d in range(19, 10, -1):
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c: Vector2i = p.pos + way * d
			if w.map.inside(c) and w.map.walkable(c) and w.map.place_of(c) < 0 and w.map.between(p.pos, c).x == 0 and at == p.pos:
				at = c
	if at == p.pos or w.sky.kind != "clear":
		return
	_check(not w.can_see(p, at), "ordinary eyes see far at night")
	var ev: int = w.events.size() - 1
	w.habits.life._zone("light", at, 5.0, 10.0, ev)
	_check(w.can_see(p, at), "light: the lit street is not seen")
	w.powers.state.zones.clear()
	_hold(p, "night_sight", "protect", 60)
	_check(w.can_see(p, at), "night_sight: sees no further")
	var near: Vector2i = p.pos + Vector2i(signi(at.x - p.pos.x), signi(at.y - p.pos.y)) * 5
	_put(o, p.pos)
	_check(w.can_see(o, near), "nobody sees five steps ahead at night")
	w.habits.life._zone("dark", near, 6.0, 10.0, ev)
	_check(not w.can_see(o, near) and w.can_see(p, near), "darkness: it hides nothing, or hides too much")
	w.powers.state.zones.clear()
	var hear: int = w.who_hears(near, 60).size()
	w.habits.life._zone("silent", near, 6.0, 10.0, ev)
	_check(hear > 0 and w.who_hears(near, 60).size() < hear, "silence: everybody still hears it")


func _barriers() -> void:
	for effect: String in ["wall", "plants", "move_car"]:
		var o: Object = w.people.filter(func(q: Object) -> bool: return q.role == "officer" and q.status == "free")[0]
		var p: Object = _able()[0]
		var k := _hold(p, effect, "profit", 70)
		var done := false
		for place: Object in w.places:
			_put(o, place.front)
			for way: Vector2i in [Vector2i(9, 0), Vector2i(-9, 0)]:
				var at: Vector2i = place.front + way
				if done or not w.map.inside(at) or not w.map.walkable(at) or w.map.place_of(at) >= 0:
					continue
				_put(p, at)
				var before: Array = w.map.path(o.pos, p.pos)
				if not w.habits.life._block(p, k, effect, [o], [w.events.size() - 1]):
					continue
				done = true
				var after: Array = w.map.path(o.pos, p.pos)
				var tiles: Array = w.powers.state.barriers[0].tiles
				_check(not after.is_empty() and after.size() >= before.size(), effect + ": no way round, or a shorter one")
				_check(tiles.all(func(t: Dictionary) -> bool: return Vector2i(t.at[0], t.at[1]) not in after), effect + ": they walk through it")
				var car: Dictionary = w.cars[w.powers.state.barriers[0].car] if effect == "move_car" else {}
				if not car.is_empty():
					_check(car.spot < 0 and tiles.any(func(t: Dictionary) -> bool: return Vector2i(t.at[0], t.at[1]) == car.pos), "move_car: the car is not in the way")
				w.powers.state.barriers[0].until = w.tick
				w.habits.life._run_out()
				if not car.is_empty():
					_check(car.spot >= 0 and car.state == "fine" and car.pos == w.map.spots[car.spot].tile, "move_car: the car never parks again")
				_check(w.powers.state.barriers.is_empty() and w.map.path(o.pos, p.pos).size() == before.size(), effect + ": it never goes away")
		_check(done, effect + ": nowhere in the city to put it")
		w.powers.state.known.erase(p.id)


func _evidence() -> void:
	var p: Object = _able()[0]
	var by: Object = _able()[1]
	var dead: Object = _able()[2]
	var ev: int = w.event("blow", [by.id, dead.id], -1, [w.events.size() - 1], {"move": "strike", "hit": true, "dmg": 90})
	w.death.die(dead, by, ev, "grudge", "")
	var plan: Dictionary = w.plans[-1]
	_check(plan.mode == "killing", "no case was opened")
	var knife: Dictionary = w.new_item("kitchen knife", ["p", by.id], -1, plan.target)
	plan.tool = knife.id
	p.beliefs.append({"ev": plan.crime_ev, "crime": plan.id, "of": -1, "who": -1, "sure": 0.0, "source": "told", "near": 0, "looks": {}, "rec_ev": plan.crime_ev})
	for effect: String in ["ask_dead", "read_object", "see_past", "track", "animals", "find_metal"]:
		var k := _hold(p, effect, "protect", 90)
		knife.place = by.home if effect == "find_metal" else plan.target
		p.beliefs = p.beliefs.filter(func(b: Dictionary) -> bool: return b.of < 0)
		for other: String in ["ask_dead", "read_object", "see_past", "track", "animals", "find_metal"]:
			if other != effect:
				k.does.erase(other)
		_check(w.habits.life._evidence(p, k, plan) == effect, "%s: finds nothing" % effect)
		w.habits.life.finish(p, {"k": "look_into", "crime": plan.id, "how": effect, "ev": plan.crime_ev})
		var b: Dictionary = w.crime.belief(p, plan.id, by.id)
		_check(not b.is_empty() and b.who == by.id and b.rec_ev == w.events.size() - 1 or _used(effect) == 1, effect + ": learned nothing")
		_check(story.line(w.events.filter(func(e: Dictionary) -> bool: return e.kind == "uses_power")[-1]).contains(by.name.get_slice(" ", 0)), effect + ": does not say who")


func _thoughts() -> void:
	var p: Object = _able()[0]
	var r: Object = _able()[1]
	_hold(p, "talk_mind", "protect", 100)
	w.crime._make_plan(r, "greed", [w.events.size() - 1], 400, -1)
	var plan: Dictionary = w.plans[-1]
	plan.crime_ev = w.event("holdup", [r.id], plan.target, [plan.ev], {"staff": [], "others": [], "tool": "", "clerk": -1})
	plan.step = "act"
	plan.next = w.NEVER
	_put(r, w.places[plan.target].front)
	r.act = {"k": "rob", "dur": 1}
	_put(p, r.pos)
	w.habits.life._stop_crime(p, w.powers.state.known[p.id])
	_check(_used("talk_mind") == 1 and w.events[-1].kind != "holdup" and w.cases.any(func(c: Dictionary) -> bool: return c.crime == plan.id), "talk_mind: the police know nothing")
	plan.step = "dropped"
	r.plan = -1


func _hunger() -> void:
	var p: Object = _able()[0]
	_hold(p, "no_food", "protect", 90)
	p.hunger = 50.0
	w.run_days(2)
	_check(p.hunger < 50.0 or p.status != "free", "no_food: hungry all the same, %.0f" % p.hunger)


## A flooded street slows whoever wades through it, and not somebody who swims like a fish.
func _water() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	_hold(o, "swim", "protect", 60)
	var dry: int = w.habits.life.pace(p, 4)
	w.habits.life._zone("flood", p.pos, 8.0, 60.0, w.events.size() - 1)
	_check(w.habits.life.pace(p, 4) < dry, "flood: they run through it as if it were dry")
	_check(w.habits.life.pace(o, 4) > w.habits.life.pace(p, 4), "swim: no better than anybody else in the water")


func _back() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var k := _hold(p, "rewind", "protect", 95)
	_put(o, p.pos)
	var ev: int = w.event("blow", [_able()[2].id, o.id], -1, [w.events.size() - 1], {"move": "strike", "hit": true, "dmg": 20, "over": "grudge"})
	o.injury = 20.0
	o.hurt_ev = ev
	w.habits.life._helps(p, k) if w.habits.life.has_method("_helps") else w.habits.life.step()
	_check(o.injury < 1.0 and w.events.any(func(e: Dictionary) -> bool: return e.kind == "uses_power" and e.d.effect == "rewind" and ev in e.causes), "rewind: still hurt")


## Over the roofs they come down somewhere people can stand, closer to home, and climbing costs them time.
func _over() -> void:
	for effect: String in ["leap", "climb"]:
		var p: Object = _able()[0]
		var k := _hold(p, effect, "profit", 60)
		var far: Object = w.places[0]
		for l: Object in w.places:
			if w.habits.life._far(l.front, w.places[p.home].front) > w.habits.life._far(far.front, w.places[p.home].front):
				far = l
		_put(p, far.front)
		var before: float = w.habits.life._far(p.pos, w.places[p.home].front)
		w.habits.life._over_the_roofs(p, k, effect, w.habits.life._value(k, effect), {"crime_ev": w.events.size() - 1})
		_check(w.map.walkable(p.pos) and w.habits.life._far(p.pos, w.places[p.home].front) < before, effect + ": no closer to home")
		if effect == "climb":
			_check(w.habits.life.pace(p, 4) == 0, "climb: takes no time")
		w.powers.state.known.erase(p.id)


# --- the rarest powers, see city/deep_tricks.gd ---

## A robbery that is over: `by` did it, the money is in a bag at their home, and the police have a case.
func _robbery(by: Object) -> Dictionary:
	var shop: int = w.first_of("grocery")
	w.places[shop].cash = maxi(300, w.places[shop].cash)
	w.crime._make_plan(by, "greed", [w.events.size() - 1], 300, -1)
	var plan: Dictionary = w.plans[-1]
	plan.target = shop
	plan.crime_ev = w.event("robbery", [by.id], shop, [plan.ev], {"mode": plan.mode})
	var bag: Dictionary = w.new_item("bag of cash", ["l", shop], -1, by.home)
	plan.bag = bag.id
	plan.loot = w.pay(["l", shop], ["i", bag.id], 200)
	plan.loot_ev = w.event("loot", [by.id], shop, [plan.crime_ev], {"amt": plan.loot, "need": 0, "clerk": -1, "left": w.places[shop].cash})
	plan.end_ev = plan.loot_ev
	plan.step = "done"
	by.plan = -1
	w.police.case_for(plan, plan.crime_ev)
	return plan


func _knows(p: Object, plan: Dictionary, who: int) -> void:
	p.beliefs.append({"ev": plan.crime_ev, "crime": plan.id, "of": plan.leader, "who": who, "sure": 0.9 if who >= 0 else 0.0, "source": "saw", "near": 3, "looks": {"height": "?", "build": "?", "coat": "?"}, "rec_ev": plan.crime_ev})


func _deep() -> Object:
	return w.habits.deep


func _said(effect: String, has: String) -> void:
	for i in range(w.events.size() - 1, -1, -1):
		var e: Dictionary = w.events[i]
		if e.kind == "uses_power" and e.d.effect == effect:
			_check(story.line(e).contains(has), "%s: the line is \"%s\"" % [effect, story.line(e)])
			return
	_check(false, effect + ": never used")


## Someone ill gives it to whoever stays close, not to somebody it cannot touch, and a cure or a few days end it.
func _fever() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var safe: Object = _able()[2]
	_hold(safe, "poisonproof", "protect", 100)
	_deep().infect(p, o.id, 6.0, w.events.size() - 1)
	var energy: float = p.energy
	for i in 400:
		for q: Object in [p, o, safe]:
			_put(q, w.places[p.home].safe)
			q.act = {"k": "wait"}
		w.tick += 60 - w.tick % 60
		_deep().tick()
		p.settled = w.tick
		if w.powers.state.ill.has(o.id):
			break
		w.powers.state.ill[p.id].met.clear()
	_check(w.powers.state.ill.has(o.id), "sickness: never spreads")
	_check(not w.powers.state.ill.has(safe.id), "sickness: spreads to somebody it cannot touch")
	_check(p.energy < energy, "sickness: takes nothing out of them")
	_check(story.line(w.events[-1]).contains("catches the sickness"), story.line(w.events[-1]))
	w.powers.state.ill[p.id].until = w.tick
	w.tick += 60 - w.tick % 60
	_deep().tick()
	_check(not w.powers.state.ill.has(p.id) and w.events.any(func(e: Dictionary) -> bool: return e.kind == "well_again" and e.who[0] == p.id), "sickness: never ends for %s, %s, %s" % [p.name, p.status, w.powers.state.ill.get(p.id, {})])


func _bad_luck() -> void:
	var p: Object = _able()[0]
	var by: Object = _able()[1]
	var before: float = w.brawl.skill(p)
	var k := _hold(by, "curse", "revenge", 60)
	by.grudges.append({"who": p.id, "place": -1, "ev": w.events.size() - 1, "heat": 0.9, "day": -1, "done": false})
	_put(p, w.places[w.first_of("grocery")].front)
	_put(by, p.pos)
	_deep()._spite(by, k, "revenge")
	_check(w.powers.state.cursed.has(p.id) and w.brawl.skill(p) < before, "curse: changes nothing")
	_said("curse", "curse")


## Nobody can see, meet or arrest them, and then they are back where they were.
func _nowhere() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	var at: Vector2i = p.pos
	_deep().banish(p, 10.0, w.events.size() - 1)
	_check(p.status == "away" and not w.reached(o, p), "banish: still there")
	w.wake = 0
	for i in 130:
		w.step()
	_check(p.status == "free" and w.events.any(func(e: Dictionary) -> bool: return e.kind == "came_back" and e.who[0] == p.id), "banish: never comes back")
	_check(w.habits.life._far(p.pos, at) < 40.0, "banish: comes back somewhere else")


func _truth() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var plan := _robbery(o)
	_put(o, p.pos)
	_deep()._make_confess(p, _hold(p, "confess", "protect", 95))
	_check(not o.conscience.is_empty(), "confess: they keep quiet")
	_said("confess", "no longer keep quiet")
	for i in 17280:
		w.step()
		if w.events.any(func(e: Dictionary) -> bool: return e.kind == "owned_up" and e.who[0] == o.id):
			break
	_check(o.status != "free" or w.events.any(func(e: Dictionary) -> bool: return e.kind == "owned_up" and e.who[0] == o.id) or not w.cases.filter(func(c: Dictionary) -> bool: return c.crime == plan.id)[0].open, "confess: never tells the police")


func _dreams() -> void:
	while w.hour() > 3.0:
		w.step()
	var asleep: Array = _able().filter(func(q: Object) -> bool: return w.asleep(q))
	if asleep.is_empty():
		return
	var o: Object = asleep[0]
	var p: Object = _able().filter(func(q: Object) -> bool: return q.id != o.id)[0]
	var plan := _robbery(o)
	_knows(p, plan, -1)
	_deep()._send_dream(p, _hold(p, "dream", "protect", 100), "protect")
	_check(w.dreams.has(o.id) and w.dreams[o.id].tells == "guilt", "dream: nobody dreams of anything")
	_said("dream", "sleep")
	w.above.woke(o)
	_check(w.events.any(func(e: Dictionary) -> bool: return e.kind == "dream" and e.who[0] == o.id and not e.causes.is_empty()), "dream: it has no cause")


func _undone() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var money: int = w.money_in_world()
	var plan := _robbery(o)
	var till: int = w.places[plan.target].cash
	_knows(p, plan, -1)
	_knows(_able()[2], plan, o.id)
	_deep()._undo(p, _hold(p, "change_past", "protect", 100))
	_check(w.places[plan.target].cash == till + plan.loot, "change_past: the money is not back")
	_check(w.crime.belief(_able()[2], plan.id).is_empty() and not w.crime.belief(p, plan.id).is_empty(), "change_past: the wrong people remember")
	_check(not w.cases.filter(func(c: Dictionary) -> bool: return c.crime == plan.id)[0].open, "change_past: the police still look for them")
	_check(w.money_in_world() <= money + 300, "change_past: made money")
	_said("change_past", "nobody ever robs")


## Their own body lies there while they settle into the other one.
func _body() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_hold(p, "possess", "profit", 60)
	_deep().leaves_body(p, o, w.events.size() - 1)
	w.habits.fight.tricks.keep_still()
	_check(w.asleep(p) and p.act.get("held", "") == "empty", "possess: they are still in their own body")
	_said("possess", "their own body drops")
	for i in 260:
		w.step()
	_check(not w.powers.state.stuck.has(p.id), "possess: never comes back")


func _gifts() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	p.rel[o.id] = 80.0
	var before: float = w.brawl.skill(o)
	_deep()._give(p, _hold(p, "teach", "protect", 80))
	_check(w.brawl.skill(o) > before, "teach: they learn nothing")
	_said("teach", "how to fight")
	o.injury = 50.0
	o.hurt_ev = w.events.size() - 1
	_deep()._give(p, _hold(p, "take_wounds", "protect", 90))
	_check(o.injury < 50.0 and p.injury > 0.0, "take_wounds: nobody is better or worse")
	p.injury = 0.0
	_knows(p, _robbery(_able()[2]), -1)
	_deep()._give(p, _hold(p, "awaken", "protect", 95))
	_check(w.powers.state.known.has(o.id), "awaken: they have no power")
	_said("awaken", "for good")
	var had: String = _hold(p, "random_power", "protect", 95).id
	_deep()._draw(p, w.powers.state.known[p.id], "protect")
	_check(w.powers.state.known[p.id].id != had and w.powers.state.away.has(p.id), "random_power: the same as yesterday")
	_said("random_power", "different power today")
	w.tick += 15 * w.HOUR
	w.habits.fight.tricks.step()
	_check(w.powers.state.known[p.id].id == had, "random_power: it never ends")


func _story() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	p.rel[o.id] = 0.0         # nobody talks about a friend
	var plan := _robbery(o)
	_knows(p, plan, o.id)
	var knew: int = w.people.filter(func(q: Object) -> bool: return not w.crime.belief(q, plan.id, o.id).is_empty()).size()
	_deep()._start_rumor(p, _hold(p, "rumor", "protect", 100), "protect")
	_check(w.people.filter(func(q: Object) -> bool: return not w.crime.belief(q, plan.id, o.id).is_empty()).size() > knew, "rumor: nobody hears it")
	_said("rumor", "was behind what happened")


## Strength that comes and goes with wounds, the hour, a crowd and a friend.
func _strong() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_hold(p, "rage", "protect", 100)
	var calm: float = _deep().added_strength(p)
	p.injury = 40.0
	_check(_deep().added_strength(p) > calm, "rage: wounds do nothing")
	p.injury = 0.0
	w.powers.state.known.erase(p.id)
	_hold(p, "fans", "protect", 80)
	calm = _deep().added_strength(p)
	for q: Object in w.people.slice(0, 20):
		q.rel[p.id] = 60.0
	_check(_deep().added_strength(p) > calm, "fans: a crowd does nothing")
	w.powers.state.known.erase(p.id)
	_hold(p, "join", "protect", 80)
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, w.places[o.home].safe)
	calm = _deep().added_strength(p)
	o.rel[p.id] = 70.0
	_put(o, p.pos)
	_check(_deep().added_strength(p) > calm, "join: a friend does nothing")
	w.powers.state.known.erase(p.id)
	_hold(p, "sun_fed", "protect", 80)
	var day: float = _deep().added_strength(p)
	w.tick += 10 * w.HOUR
	_check(day > 0.0 and _deep().added_strength(p) < day, "sun_fed: as strong at night")
	w.powers.state.known.erase(p.id)
	_hold(p, "adapt", "protect", 80)
	_check(_deep().adapts(p, "pistol") == 1.0 and _deep().adapts(p, "pistol") < 1.0 and _deep().adapts(p, "fists") == 1.0, "adapt: learns nothing, or too much")
	var k := _hold(p, "come_back", "protect", 95)
	k.strength = 95
	_check(_deep().after_death(p) > 0 and k.strength > 95, "come_back: no stronger")


func _streets() -> void:
	var p: Object = _able()[0]
	_put(p, w.places[w.first_of("grocery")].front)
	var tiles := func(q: Object) -> int:
		var sum := 0
		for i in 400:
			sum += w.habits.life.pace(q, 3)
		return sum
	var usual: int = tiles.call(p)
	w.habits.life._zone("slick", p.pos, 6.0, 10.0, w.events.size() - 1)
	_check(tiles.call(p) < usual, "slick: they run as if it were dry")
	w.powers.state.zones.clear()
	w.habits.deep._let_it_snow(p, _hold(p, "snow", "protect", 97), [])
	_check(w.sky.kind == "snow", "snow: the sky is clear")
	w.powers.state.known.erase(p.id)
	_check(tiles.call(p) < usual, "snow: they run as if it were summer")
	_said("snow", "snow")
	w.sky.until = w.tick
	w.above.step()
	_check(w.sky.kind != "snow", "snow: it never ends")
	_hold(p, "shortcut", "protect", 60)
	_check(tiles.call(p) > usual, "shortcut: no faster")


func _roads() -> void:
	var p: Object = _able()[0]
	_hold(p, "good_driver", "protect", 100)
	_check(_deep().swerves(p, _able()[1]), "good_driver: drives straight on")
	_said("good_driver", "swerves")
	_check(not _deep().swerves(_able()[2], p), "good_driver: everybody can do it")


func _calm_place() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	w.habits.life._zone("peace", p.pos, 60.0, 20.0, w.events.size() - 1)
	w.brawl.start(p, o, [w.events.size() - 1], "grudge")
	for i in 300:
		w.step()
	_check(p.injury + o.injury < 1.0, "peace: somebody got hurt")


func _details() -> void:
	var p: Object = _able()[0]
	var plan := _robbery(_able()[1])
	_knows(p, plan, -1)
	var seen: Object = w.people[plan.leader]
	p.beliefs[-1].real = {"height": seen.height, "build": seen.build, "coat": w.coat_of(seen)}
	_deep()._remember(p, _hold(p, "recall", "protect", 100))
	_check(p.beliefs[-1].looks.build == w.people[plan.leader].build, "recall: the details are still wrong")
	_said("recall", "Now they have every detail")


## A power that reaches everybody takes hold of the friend who came along, and of nobody who is only standing there.
func _all_of_them() -> void:
	var able := _able()
	var p: Object = able[0]
	var foe: Object = able[1]
	var friend: Object = able[2]
	var stranger: Object = able[3]
	var k := _hold(p, "everyone", "protect", 95)
	var use := {"at": 1, "calls": ["paralyze", "everyone"]}
	for q: Object in [p, foe, friend, stranger]:
		_put(q, w.places[w.first_of("grocery")].front)
	w.crime._make_plan(foe, "greed", [w.events.size() - 1], 300, -1)
	friend.plan = foe.plan
	w.brawl.start(p, foe, [k.ev], "grudge")
	_deep().spread(w.fights[-1], p, foe, use, w.events.size() - 1)
	_check(w.powers.state.stuck.has(friend.id) and not w.powers.state.stuck.has(stranger.id), "everyone: holds the wrong people")


func _to_the_clinic() -> void:
	var clinic: int = w.first_of("clinic")
	var p: Object = _able().filter(func(q: Object) -> bool: return q.job != clinic)[0]
	var o: Object = _able().filter(func(q: Object) -> bool: return q.job != clinic and q.id != p.id)[0]
	if not w.is_open(clinic) or w.staff_in(clinic).is_empty():
		return
	_hold(p, "carry", "protect", 100)
	_put(p, w.places[w.first_of("grocery")].front)
	_put(o, p.pos)
	p.act = {"k": "wait"}
	o.injury = 60.0
	o.hurt_ev = w.events.size() - 1
	_deep()._pick_up(p, w.powers.state.known[p.id])
	_check(w.powers.state.carried.has(o.id), "carry: leaves them lying there")
	_said("carry", "carries them to")
	var started: int = w.tick
	for i in 720:
		w.step()
		if not w.powers.state.carried.has(o.id):
			break
	_check(w.map.place_of(o.pos) == clinic and w.tick > started, "carry: never gets there")
	for i in 900:
		w.step()
	_check(o.injury < 40.0, "carry: nobody treats them")


## The police are only ready for a robbery if somebody who saw it coming got through to them.
func _coming(told: bool) -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var k := _hold(p, "see_future", "protect", 100)
	_put(p, w.places[p.home].front)
	p.rel[o.id] = 0.0                          # nobody reports a friend
	for q: Dictionary in w.plans:              # and only the robbery made here is coming
		if q.step in ["wait", "gather"]: q.step = "done"
	w.crime._make_plan(o, "greed", [w.events.size() - 1], 300, -1)
	var plan: Dictionary = w.plans[-1]
	plan.step = "wait"
	plan.day = w.day()
	plan.go_at = w.tick + w.HOUR
	w.habits.life._foresee(p, k)
	_check(w.powers.state.expects.has(plan.id) and p.act.get("k", "") == "warn", "see_future: they do not call")
	if not w.powers.state.expects.has(plan.id):
		return
	_check(not w.powers.state.expects[plan.id].told, "see_future: the police know before the call")
	if told:
		w.habits.life.finish(p, p.act)
		_check(w.events[-1].kind == "warned" and story.line(w.events[-1]).contains("warns them"), "see_future: nobody was warned")
	else:
		w.stop(p)
	plan.crime_ev = w.event("robbery", [o.id], plan.target, [plan.ev], {"mode": plan.mode})
	plan.step = "act"
	w.habits.life._run_out()
	var ready: Array = w.events.filter(func(e: Dictionary) -> bool: return e.kind == "police_ready")
	_check(ready.size() == (1 if told else 0), "see_future: the police are%s ready" % (" not" if told else ""))


func _warnings() -> void:
	_coming(true)


func _no_warning() -> void:
	_coming(false)


## Feeling that somebody is dead is not finding them. They have to call, and then an officer goes there.
func _a_body() -> void:
	var p: Object = _able()[0]
	var by: Object = _able()[1]
	var dead: Object = _able()[2]
	var ev: int = w.event("blow", [by.id, dead.id], -1, [w.events.size() - 1], {"move": "strike", "hit": true, "dmg": 90})
	w.death.die(dead, by, ev, "grudge", "")
	dead.found = false
	_put(p, w.places[p.home].front)
	_deep()._find_dead(p, _hold(p, "sense_hurt", "protect", 100))
	_check(not dead.found and p.act.get("k", "") == "warn", "sense_hurt: found from afar, or nobody calls")
	w.habits.life.finish(p, p.act)
	_check(dead.found and w.events[-1].kind == "warned" and story.line(w.events[-1]).contains("where to find"), "sense_hurt: the police do not hear of it")


## What one of the linked knows, the other knows, and nobody is said to have told them.
func _one_mind() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	var plan := _robbery(_able()[2])
	_put(p, w.places[p.home].front)
	_put(o, p.pos)
	p.rel[o.id] = 80.0
	o.rel[p.id] = 80.0
	w.powers.state.teams = [{"id": 0, "name": "The Two", "members": [p.id, o.id], "ev": w.events.size() - 1}]
	_knows(p, plan, plan.leader)
	var from: int = w.events.size()
	_deep()._share_minds(p, _hold(p, "link", "protect", 100))
	var b: Dictionary = w.crime.belief(o, plan.id, plan.leader)
	_check(not b.is_empty() and w.events[b.rec_ev].d.get("effect", "") == "link", "link: they do not know it")
	_check(not w.events.slice(from).any(func(e: Dictionary) -> bool: return e.kind == "told"), "link: somebody is said to have told them")


## A robbery that left somebody hurt cannot be made not to have happened.
func _marks_stay() -> void:
	var p: Object = _able()[0]
	var hurt: Object = _able()[2]
	var plan := _robbery(_able()[1])
	w.event("blow", [plan.leader, hurt.id], plan.target, [plan.crime_ev], {"move": "strike", "hit": true, "dmg": 20})
	hurt.injury = 20.0
	_knows(p, plan, -1)
	_deep()._undo(p, _hold(p, "change_past", "protect", 100))
	_check(_used("change_past") == 0, "change_past: undone although somebody is still hurt")


## Somebody killed out in the street is asked about out in the street, not at the nearest shop.
func _on_the_street() -> void:
	var p: Object = _able()[0]
	var by: Object = _able()[1]
	var dead: Object = _able()[2]
	var door: Vector2i = w.places[w.first_of("grocery")].front
	for way: Vector2i in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5), Vector2i(8, 1), Vector2i(-8, 1)]:
		if w.map.inside(door + way) and w.map.walkable(door + way) and w.map.place_of(door + way) < 0:
			_put(dead, door + way)
	_put(by, dead.pos)
	var ev: int = w.event("blow", [by.id, dead.id], -1, [w.events.size() - 1], {"move": "strike", "hit": true, "dmg": 90})
	w.death.die(dead, by, ev, "grudge", "")
	var plan: Dictionary = w.plans[-1]
	_check(w.map.place_of(dead.pos) < 0 and plan.mode == "killing", "on the street: they did not die there")
	var k := _hold(p, "ask_dead", "protect", 90)
	for other: String in ["see_past", "track", "animals", "read_object", "find_metal"]:
		k.does.erase(other)
	p.act = {"k": "home"}
	p.injury = 0.0
	p.beliefs = [{"ev": plan.crime_ev, "crime": plan.id, "of": -1, "who": -1, "sure": 0.0, "source": "told", "near": 0, "looks": {}, "rec_ev": plan.crime_ev}]
	w.habits.life._look_into(p, k)
	if p.act.get("k", "") == "look_into":
		_check(p.path.is_empty() or p.path[-1] == dead.pos, "ask_dead: goes somewhere else")
	w.habits.life.finish(p, {"k": "look_into", "crime": plan.id, "how": "ask_dead", "ev": plan.crime_ev})
	_said("ask_dead", "asks the dead on the street")


## A power's sleep lasts as long as its line says, even when a fight starts next to them.
func _sound_asleep() -> void:
	var p: Object = _able()[0]
	var user: Object = _able()[1]
	_put(p, w.places[w.first_of("grocery")].front)
	_put(_able()[2], p.pos)
	_put(_able()[3], p.pos)
	var ev: int = w.event("blow", [user.id, p.id], -1, [w.events.size() - 1], {"move": "strike", "hit": false, "dmg": 0})
	w.powers.link.fell_asleep(p, 30 * w.MIN, ev)
	w.wake = 0
	w.step()
	w.brawl.start(_able()[2], _able()[3], [ev], "grudge")
	for i in 15 * w.MIN:
		w.step()
	_check(w.asleep(p), "sleep: a fight wakes them")
	for i in 16 * w.MIN:
		w.step()
	_check(not w.powers.state.stuck.has(p.id), "sleep: it never ends")


## In somebody else's shape they have that face, and whoever knows the face blames the wrong person.
func _another_face() -> void:
	var p: Object = _able()[0]
	var as_who: Object = _able()[1]
	var witness: Object = _able()[2]
	_put(p, w.places[w.first_of("grocery")].front)
	_put(witness, p.pos)
	w.powers.state.shapes[p.id] = {"as": as_who.id, "until": w.tick + w.HOUR}
	var look: Dictionary = w.snapshot().people.filter(func(q: Dictionary) -> bool: return q.id == p.id)[0].look
	_check(look.get("as", -1) == as_who.id, "disguise: the face stays their own")
	witness.rel[as_who.id] = 100.0
	witness.sharp = 1.0
	w.crime._make_plan(p, "greed", [w.events.size() - 1], 300, -1)
	var plan: Dictionary = w.plans[-1]
	plan.crime_ev = w.event("robbery", [p.id], plan.target, [plan.ev], {"mode": plan.mode})
	w.crime._glimpse(plan, p)
	var b: Dictionary = w.crime.belief(witness, plan.id, p.id)
	_check(not b.is_empty() and b.who == as_who.id and b.real.height == p.height, "disguise: they are recognised anyway")
	_check(w.events.any(func(e: Dictionary) -> bool: return e.kind == "recognised" and not e.d.right and story.line(e).contains("somebody who looked like")), "disguise: the line does not say it was somebody else")
	w.powers.state.shapes[p.id].until = w.tick
	_check(w.habits.life.face_of(p) == p, "disguise: it never ends")


## Whoever has just had it cannot be given it again, by a power or by standing next to somebody ill.
func _had_it() -> void:
	var p: Object = _able()[0]
	var o: Object = _able()[1]
	_hold(p, "sickness", "revenge", 90)
	w.powers.state.immune[o.id] = w.tick + 5 * w.DAY
	_check(not _deep().useful(p, o, "sickness"), "sickness: used on somebody who cannot catch it")
	_deep().infect(p, p.id, 5.0, w.events.size() - 1)
	_put(p, w.places[w.first_of("grocery")].front)
	for i in 400:
		p.pos = o.pos
		w.powers.state.ill[p.id].met = {}
		_deep()._be_ill(p, w.powers.state.ill[p.id])
	_check(not w.powers.state.ill.has(o.id) and not w.events.any(func(e: Dictionary) -> bool: return e.kind == "caught_it" and e.who[0] == o.id), "sickness: said to catch it while immune")
	w.powers.state.immune.erase(o.id)
	_check(_deep().useful(p, o, "sickness"), "sickness: no use on anybody")
