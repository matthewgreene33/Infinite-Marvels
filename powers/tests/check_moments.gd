extends SceneTree
## Rare moments, set up on purpose in the real city: a death, a fire, a hole in a wall, a chase, a dark street.
## Everything is asked of the city itself, and the city has to answer differently because of the power.
## godot --headless --path . -s powers/tests/check_moments.gd -- FIRST LAST

var _failed := 0
var _checks := 0
var w: RefCounted
var story: RefCounted


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for number in range(int(a[0]) if a.size() > 0 else 1, (int(a[1]) if a.size() > 1 else 3) + 1):
		for moment: Callable in [_undying, _revive, _cure, _quench, _mend, _night, _barriers, _evidence, _thoughts, _hunger]:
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
				w.powers.state.barriers[0].until = w.tick
				w.habits.life._run_out()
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
