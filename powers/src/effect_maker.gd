class_name EffectMaker
extends RefCounted
## Makes the effects that happen when a power is used. Always-on effects are rules in EffectWorld instead.
## make() returns a plain sentence saying what changed, or "" when nothing did.
##
## a is what one effect needs: {value, force, person, place, to, item}. force is 0 to 1 and only matters
## against strong minds.

var w: EffectWorld
var _sure := 0.9


func _init(world: EffectWorld) -> void:
	w = world


## Everything one use of a power does. Returns the sentences.
func use(user: int, u: Dictionary, strength: float, aim: Dictionary = {}) -> Array:
	var out: Array = []
	for effect: String in u.calls:
		if EffectWorld.effects()[effect].always_on:
			continue
		var says := make(user, effect, EffectWorld.value_in(u, effect, strength), strength, aim)
		if says != "":
			out.append(says)
		if "everyone" in u.calls and effect != "everyone" and says != "":
			var many := maxi(1, roundi(EffectWorld.value_in(u, "everyone", strength)))
			for o: Dictionary in _others(w.people[user], w.people[user].at).slice(1, many):
				w.people[user].tired = 0.0  # one effort for all of them
				var again := make(user, effect, EffectWorld.value_in(u, effect, strength), strength, aim.merged({"person": o.id}, true))
				if again != "" and again not in out:
					out.append(again)
	return out


func make(user: int, effect: String, value: float, strength: float, aim: Dictionary = {}) -> String:
	var u: Dictionary = w.people[user]
	if not w.can_act(u):
		return ""
	var a := {"value": value, "force": strength / 100.0 + 0.05, "to": -1, "item": -1, "place": u.at, "person": -1}
	_sure = 0.45 + 0.5 * a.force  # what a power tells them is never quite certain
	a.merge(aim, true)
	if aim.has("to"):
		a.chosen = true
	if a.person != -1 and w.people[a.person].at != u.at and a.person not in w.can_see(u):
		a.person = -1  # out of reach: neither here nor in sight
	elif a.person == -1:
		var near: Array = _others(u, a.place)
		a.person = near[0].id if not near.is_empty() else -1
	if a.to == -1 and not w.places[a.place].links.is_empty():
		a.to = w.places[a.place].links[0]
	var cost := EffectWorld.effort(strength)
	if u.tired + cost > 1.0:
		return ""
	var says: String = call("_" + effect, u, a)
	if says != "":
		u.tired += cost
	return says


# --- helpers ---

func _others(u: Dictionary, at: int) -> Array:
	return w.people.filter(func(o: Dictionary) -> bool: return o.id != u.id and o.at == at and not o.dead and o.double_of != u.id)


## Up to this many others nearby, the target first.
func _crowd(u: Dictionary, a: Dictionary, many: float) -> Array:
	var all := _others(u, a.place)
	all.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.id == a.person and y.id != a.person)
	return all.slice(0, maxi(1, roundi(many)))


func _target(a: Dictionary) -> Dictionary:
	return w.people[a.person] if a.person >= 0 and not w.people[a.person].dead else {}


## Places within this many streets.
func _around(at: int, streets: float) -> Array:
	return w.places.filter(func(p: Dictionary) -> bool:
		var steps := w.distance(at, p.id, true)
		return steps != -1 and steps <= roundi(streets))


## To the exact moment, so that every point of strength buys a little more time.
func _until(minutes: float) -> float:
	return w.now + maxf(0.01, minutes)


func _put(p: Dictionary, what: String, minutes: float) -> bool:
	if minutes <= 0.0:
		return false
	p.st[what] = maxf(p.st.get(what, -1.0), _until(minutes))
	return true


## A fixed time that still grows at every point: about half of it at strength 1, half again as much at 100.
func _longer(a: Dictionary, minutes: float) -> float:
	return minutes * (0.45 + a.force)


## Knocked off balance. They hit less hard until it passes, up to ten minutes later.
func _shake(p: Dictionary, a: Dictionary) -> void:
	_put(p, "shaken", a.force * 10.0)


func _buff(p: Dictionary, stats: Dictionary, minutes: float) -> void:
	p.buffs.append({"until": _until(minutes), "stats": stats})


func _time(minutes: float) -> String:
	if minutes < 1.0:
		return "%d seconds" % maxi(1, roundi(minutes * 60.0))
	if minutes < 90.0:
		return "%d minute%s" % [roundi(minutes), "" if roundi(minutes) == 1 else "s"]
	return "%d hours" % roundi(minutes / 60.0) if minutes < 2880.0 else "%d days" % roundi(minutes / 1440.0)


func _share(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)


func _in(place: int) -> String:
	return "the " + str(w.places[place].name)


func _learn(u: Dictionary, fact: Dictionary) -> bool:
	if u.beliefs.any(func(b: Dictionary) -> bool: return b.source == "sensed" and b.fact == fact):
		return false
	var b := w.add_belief(u.id, fact.get("ev", -1), fact.get("who", -1), _sure)
	b.source = "sensed"
	b.fact = fact
	return true


func _names(list: Array) -> String:
	if list.size() > 3:
		return "%d people" % list.size()
	return " and ".join(list.map(func(p: Dictionary) -> String: return p.name))


func _all_do(list: Array, one: String, many: String) -> String:
	return "%s %s" % [_names(list), one if list.size() == 1 else many]


# --- getting around ---

func _teleport(u: Dictionary, a: Dictionary) -> String:
	var steps := w.distance(u.at, a.to, true)
	if a.to == -1 or a.to == u.at or steps == -1 or steps > maxi(1, roundi(a.value)):
		return ""
	u.at = a.to
	_buff(u, {"dodge": a.force * 0.5}, 1.0)  # gone before the next blow lands
	return "%s is suddenly in %s" % [u.name, _in(a.to)]


func _teleport_other(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or a.to in [-1, t.at] or w.distance(t.at, a.to, true) > maxi(1, roundi(a.value)):
		return ""
	t.at = a.to
	_shake(t, a)
	return "%s vanishes and lands in %s" % [t.name, _in(a.to)]


func _portal(u: Dictionary, a: Dictionary) -> String:
	if a.to in [-1, u.at]:
		return ""
	w.places[u.at].portal = {"to": a.to, "until": _until(a.value)}
	w.places[a.to].portal = {"to": u.at, "until": _until(a.value)}
	return "a doorway opens between %s and %s for %s" % [_in(u.at), _in(a.to), _time(a.value)]


func _carry(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if not a.has("chosen"):
		var ways: Array = w.places[u.at].links.filter(func(to: int) -> bool: return w.can_enter(u, to))
		a.to = ways[0] if not ways.is_empty() else -1
	if t.is_empty() or t.at != u.at or a.to in [-1, u.at] or w.distance(u.at, a.to, true) > maxi(1, roundi(a.value)) or not w.can_enter(u, a.to):
		return ""
	u.at = a.to
	t.at = a.to
	_buff(t, {"dodge": a.force * 0.5}, 1.0)
	return "%s takes %s along to %s" % [u.name, t.name, _in(a.to)]


func _tunnel(u: Dictionary, a: Dictionary) -> String:
	if a.to in [-1, u.at]:
		return ""
	for ends: Array in [[u.at, a.to], [a.to, u.at]]:
		w.places[ends[0]].tunnel = {"to": ends[1], "until": _until(a.value)}
	return "a tunnel now leads from %s to %s" % [_in(u.at), _in(a.to)]


# --- the user's own body ---

func _grow_self(u: Dictionary, a: Dictionary) -> String:
	_buff(u, {"strength": a.value, "tough": 1.0 + a.value / 5.0}, 30.0)
	return "%s grows huge, at strength %d" % [u.name, roundi(a.value)]


func _shrink_self(u: Dictionary, a: Dictionary) -> String:
	_buff(u, {"dodge": a.value, "phase": 1.0, "hide": a.value}, 30.0)
	return "%s shrinks out of sight" % u.name


func _heavy_self(u: Dictionary, a: Dictionary) -> String:
	_buff(u, {"tough": a.value}, 30.0)
	return "%s is %d times harder to hurt for a while" % [u.name, roundi(a.value)]


# --- senses ---

func _track(u: Dictionary, a: Dictionary) -> String:
	var best: Dictionary = {}
	for o: Dictionary in w.people:
		var steps := w.distance(u.at, o.at, true)
		if o.id != u.id and not o.dead and steps > 0 and steps <= maxi(1, roundi(a.value)) and (best.is_empty() or steps > w.distance(u.at, best.at, true)):
			best = o
	if best.is_empty() or not _learn(u, {"person": best.id, "at": best.at}):
		return ""
	return "%s follows a trail to %s in %s" % [u.name, best.name, _in(best.at)]


func _see_past(u: Dictionary, a: Dictionary) -> String:
	for e: Dictionary in w.events:
		if e.place == a.place and e.kind != "power" and (w.now - e.t) / 60.0 <= a.value and _learn(u, {"ev": e.id, "who": e.who[0]}):
			return "%s sees the %s happen again, and it was %s" % [u.name, e.kind, w.people[e.who[0]].name]
	return ""


func _see_future(u: Dictionary, a: Dictionary) -> String:
	for plan: Dictionary in w.plans:
		if (plan.get("at", w.now) - w.now) / 60.0 <= a.value and _learn(u, {"plan_by": plan.leader, "target": plan.target}):
			return "%s sees what %s is going to do" % [u.name, w.people[plan.leader].name]
	return ""


func _find_metal(u: Dictionary, a: Dictionary) -> String:
	var found := 0
	for it: Dictionary in w.items:
		var at: int = it.place if it.holder == -1 else w.people[it.holder].at
		if it.material in PowerParts.data().metals and w.distance(u.at, at, true) <= maxi(1, roundi(a.value)) and _learn(u, {"item": it.id, "holder": it.holder, "at": at}):
			found += 1
	return "" if found == 0 else "%s knows where %d metal thing%s" % [u.name, found, " is" if found == 1 else "s are"]


func _read_power(u: Dictionary, a: Dictionary) -> String:
	for t: Dictionary in w.people:
		var held: Array = t.gifts.map(func(g: Dictionary) -> String: return str(g.effect).replace("_", " "))
		held.append_array((t.ladder + t.lent).map(func(p: Dictionary) -> String: return str(EffectWorld.catalog()[p.id].name).to_lower()))
		var steps := w.distance(u.at, t.at, true)
		if t.id != u.id and not held.is_empty() and steps != -1 and steps <= roundi(a.value) and _learn(u, {"powers_of": t.id, "powers": held, "flaws": t.flaws.duplicate(true)}):
			return "%s knows that %s has a power: %s%s" % [u.name, t.name, " and ".join(held), "" if t.flaws.is_empty() else ", and what stops it"]
	return ""


func _ask_dead(u: Dictionary, a: Dictionary) -> String:
	for t: Dictionary in w.people:
		if t.dead and t.at == u.at and t.killer >= 0 and (w.now - t.died) / 60.0 <= a.value and _learn(u, {"dead": t.id, "killer": t.killer}):
			return "%s tells %s who did it: %s" % [t.name, u.name, w.people[t.killer].name]
	return ""


func _read_object(u: Dictionary, a: Dictionary) -> String:
	for it: Dictionary in w.items:
		var held: Array = it.past.slice(-maxi(1, roundi(a.value)))
		if (a.item in [-1, it.id]) and not held.is_empty() and _learn(u, {"item": it.id, "past": held}):
			return "%s touches the %s and knows it was with %s" % [u.name, it.kind, w.people[held[0]].name]
	return ""


# --- minds ---

func _read_mind(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or not w.mind_is_open(t, a.force):
		return ""
	var got := 0
	for b: Dictionary in t.beliefs.slice(-maxi(1, roundi(a.value))):
		got += int(_learn(u, {"mind": t.id, "ev": b.ev, "who": b.who}))
	return "" if got == 0 else "%s reads %d of %s's memories" % [u.name, got, t.name]


func _talk_mind(u: Dictionary, a: Dictionary) -> String:
	if u.beliefs.is_empty():
		return ""
	for o: Dictionary in w.people:
		var steps := w.distance(u.at, o.at, true)
		if o.id != u.id and not o.dead and steps != -1 and steps <= maxi(1, roundi(a.value)) and _learn(o, {"told_by": u.id, "ev": u.beliefs[0].ev, "who": u.beliefs[0].who}):
			return "%s hears %s's voice inside their head" % [o.name, u.name]
	return ""


func _control_mind(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or t.controller == t.id or not w.mind_is_open(t, a.force):
		return ""
	w._for_a_while(t, "controller", u.id, maxf(0.01, a.value))
	w._for_a_while(t, "order", "stand still", maxf(0.01, a.value))
	return "%s obeys %s for %s" % [t.name, u.name, _time(a.value)]


func _charm(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or not w.mind_is_open(t, a.force):
		return ""
	t.rel[u.id] = minf(100.0, t.rel.get(u.id, 0.0) + a.value)
	return "%s likes %s more, and %s" % [t.name, u.name, "will not hurt them" if t.rel[u.id] > 50.0 else "listens"]


func _calm(u: Dictionary, a: Dictionary) -> String:
	var hit: Array = (_crowd(u, a, 99) + [u]).filter(func(o: Dictionary) -> bool: return o.anger > 0.0 or o.form == "afraid").slice(0, maxi(1, roundi(a.value)))
	for o: Dictionary in hit:
		o.anger = 0.0
		_buff(o, {"strong_mind": a.force * 0.5}, _longer(a, 10.0))  # and it is harder to upset them again
		o.form = "" if o.form == "afraid" else o.form
	return "" if hit.is_empty() else _all_do(hit, "calms down", "calm down")


func _panic(u: Dictionary, a: Dictionary) -> String:
	var hit: Array = _crowd(u, a, a.value).filter(func(o: Dictionary) -> bool: return w.mind_is_open(o, a.force) and o.form != "afraid")
	for o: Dictionary in hit:
		w._for_a_while(o, "form", "afraid", _longer(a, 10.0))
	return "" if hit.is_empty() else _all_do(hit, "runs in fear", "run in fear")


func _anger(u: Dictionary, a: Dictionary) -> String:
	var hit: Array = _crowd(u, a, a.value).filter(func(o: Dictionary) -> bool: return w.mind_is_open(o, a.force))
	for o: Dictionary in hit:
		w._for_a_while(o, "anger", 1.0, _longer(a, 10.0))
	return "" if hit.is_empty() else _all_do(hit, "turns on whoever is closest", "turn on whoever is closest")


func _sleep(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or not _put(t, "asleep", a.value):
		return ""
	return "%s falls asleep for %s" % [t.name, _time(a.value)]


func _wipe_memory(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or t.beliefs.is_empty() or not w.mind_is_open(t, a.force):
		return ""
	var b: Dictionary = t.beliefs.back()
	b.level -= a.value
	if b.level <= 0.05:
		t.beliefs.erase(b)
		return "%s forgets it completely" % t.name
	return "%s is no longer so sure what they saw" % t.name


func _false_memory(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or t.beliefs.is_empty() or not w.mind_is_open(t, a.force):
		return ""
	var b: Dictionary = t.beliefs.back()
	var blame: int = w.people.filter(func(o: Dictionary) -> bool: return o.id not in [u.id, t.id, b.who])[0].id
	b.who = blame
	b.level = minf(1.0, b.level + (1.0 - b.level) * a.value)
	return "%s now remembers %s" % [t.name, w.people[blame].name]


func _illusion(u: Dictionary, a: Dictionary) -> String:
	var hit: Array = _crowd(u, a, a.value).filter(func(o: Dictionary) -> bool: return w.stat(o, "true_sight") < 0.5)
	for o: Dictionary in hit:
		_put(o, "fooled", _longer(a, 10.0))
	return "" if hit.is_empty() else _all_do(hit, "sees something that is not there", "see something that is not there")


func _paralyze(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or not _put(t, "stuck", a.value):
		return ""
	return "%s cannot move for %s" % [t.name, _time(a.value)]


# --- fighting ---

func _wound(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	var harm := w.take_harm(t, a.value, "blow", u.id)
	return "" if harm <= 0.0 else "%s loses %s of their health%s" % [t.name, _share(harm), ", and dies" if t.dead else ""]


func _choke(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or w.stat(t, "no_air") > 0.0:
		return ""
	return "%s cannot breathe and loses %s of their health" % [t.name, _share(w.take_harm(t, a.value, "air", u.id))]


func _blast(u: Dictionary, a: Dictionary) -> String:
	var place: Dictionary = w.places[a.place]
	var hit := _others(u, a.place)
	for o: Dictionary in hit:
		w.take_harm(o, a.value, "blow", u.id)
	place.integrity = maxf(0.0, place.integrity - a.value * 0.4)
	return "%s takes a blast. %d %s hit, and %s of the building still stands" % [_in(a.place), hit.size(), "person is" if hit.size() == 1 else "people are", _share(place.integrity)]


func _throw(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	var place: Dictionary = w.places[t.at]
	w.take_harm(t, (0.02 + a.value / 60.0) * 0.5, "blow", u.id)
	w.take_harm(t, (0.02 + a.value / 60.0) * 0.5, "fall", u.id)
	if a.value >= 10.0:
		place.integrity = maxf(0.0, place.integrity - a.value / 200.0)
	if a.value >= 30.0 and a.to != -1:
		t.at = a.to
		return "%s goes through a wall and lands in %s" % [t.name, _in(a.to)]
	return "%s is thrown %s" % [t.name, "into a wall, which cracks" if a.value >= 10.0 else "across the street"]


func _bind(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or w.stat(t, "phase") > 0.0 or w.stat(t, "strength") > a.force * 100.0:
		return ""
	w._for_a_while(t, "bound", true, maxf(0.01, a.value))
	t.hold = a.force * 100.0
	return "%s is held for %s" % [t.name, _time(a.value)]


func _disarm(u: Dictionary, a: Dictionary) -> String:
	for it: Dictionary in w.items:
		if it.holder >= 0 and it.holder != u.id and w.distance(u.at, w.people[it.holder].at, true) <= roundi(a.value):
			var from: Dictionary = w.people[it.holder]
			it.holder = -1
			it.place = from.at
			_shake(from, a)
			return "the %s flies out of %s's hand" % [it.kind, from.name]
	return ""


func _blind(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	return "%s cannot see for %s" % [t.name, _time(a.value)] if not t.is_empty() and _put(t, "blind", a.value) else ""


func _deafen(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	return "%s cannot hear for %s" % [t.name, _time(a.value)] if not t.is_empty() and _put(t, "deaf", a.value) else ""


func _poison(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or w.stat(t, "poisonproof") >= 1.0:
		return ""
	t.poison = maxf(t.poison, a.value)
	return "%s is poisoned, and will lose %s of their health every hour" % [t.name, _share(w._lands(t, t.poison, "poison"))]


func _drain_life(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	var got := w.take_harm(t, minf(a.value, t.level), "drain", u.id)
	u.level = minf(1.0, u.level + got)
	return "%s takes %s of %s's health" % [u.name, _share(got), t.name]


func _age_other(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	w._remember(t)
	t.age += a.value
	t.frail = clampf((t.age - 30.0) / 100.0, 0.0, 0.9)
	t.level = minf(t.level, 1.0 - t.frail * 0.6)
	return "%s is suddenly %d years old" % [t.name, roundi(t.age)]


func _petrify(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	return "%s turns to stone for %s" % [t.name, _time(a.value)] if not t.is_empty() and _put(t, "stone", a.value) else ""


func _shrink_other(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	return "%s is tiny for %s" % [t.name, _time(a.value)] if not t.is_empty() and _put(t, "tiny", a.value) else ""


# --- protecting and healing ---

func _shield_self(u: Dictionary, a: Dictionary) -> String:
	u.shield = maxf(u.shield, a.value)
	return "a barrier covers %s" % u.name


func _shield_others(u: Dictionary, a: Dictionary) -> String:
	var hit := _others(u, a.place)
	for o: Dictionary in hit:
		o.shield = maxf(o.shield, a.value)
	return "" if hit.is_empty() else "a barrier covers %s" % _names(hit)


func _reflect(u: Dictionary, a: Dictionary) -> String:
	w._for_a_while(u, "reflect", a.value, 10)
	return "%s of every blow goes back to whoever threw it" % _share(a.value)


func _wall(_u: Dictionary, a: Dictionary) -> String:
	var at: int = a.to if a.to != -1 else a.place
	w.places[at].wall = maxf(w.places[at].wall, a.value)
	return "a wall closes off %s" % _in(at)


func _heal(u: Dictionary, a: Dictionary) -> String:
	var hurt: Array = (_others(u, a.place) + [u]).filter(func(o: Dictionary) -> bool: return o.level < 1.0)
	if hurt.is_empty():
		return ""
	hurt.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.level < y.level)
	hurt[0].level = minf(1.0, hurt[0].level + a.value)
	return "%s is back to %s of their health" % [hurt[0].name, _share(hurt[0].level)]


func _cure(u: Dictionary, a: Dictionary) -> String:
	var sick: Array = (_others(u, a.place) + [u]).filter(func(o: Dictionary) -> bool:
		return o.poison > 0.0 or EffectWorld.CURABLE.any(func(s: String) -> bool: return w.has(o, s))).slice(0, maxi(1, roundi(a.value)))
	for o: Dictionary in sick:
		o.poison = 0.0
		o.level = minf(1.0, o.level + a.force * 0.2)
		for s: String in EffectWorld.CURABLE:
			o.st.erase(s)
	return "" if sick.is_empty() else _all_do(sick, "is well again", "are well again")


func _revive(u: Dictionary, a: Dictionary) -> String:
	for o: Dictionary in w.people:
		if o.dead and o.at == u.at and w.now - o.died <= maxf(0.01, a.value):
			o.dead = false
			o.level = 0.1 + 0.6 * a.force
			return "%s breathes again" % o.name
	return ""


# --- fire, cold, power, light and sound ---

func _ignite(_u: Dictionary, a: Dictionary) -> String:
	var fire: Dictionary = w.places[a.place].fire
	if w.places[a.place].wet > w.now or w.places[a.place].flood > w.now or fire.level >= 1.0:
		return ""
	fire.level = minf(1.0, fire.level + a.value)
	return "the fire in %s is at %s" % [_in(a.place), _share(fire.level)]


func _quench(_u: Dictionary, a: Dictionary) -> String:
	var fire: Dictionary = w.places[a.place].fire
	if fire.level <= 0.0:
		return ""
	fire.level = maxf(0.0, fire.level - a.value)
	return "the fire in %s %s" % [_in(a.place), "goes out" if fire.level <= 0.0 else "drops to " + _share(fire.level)]


func _freeze(_u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].ice = _until(a.value)
	var t := _target(a)
	var minutes: float = 0.0 if t.is_empty() else a.value * (1.0 - clampf(w.stat(t, "coldproof"), 0.0, 1.0))
	if minutes <= 0.0:
		return "%s is covered in ice" % _in(a.place)
	_put(t, "stuck", minutes)
	return "%s is frozen in place for %s" % [t.name, _time(minutes)]


func _shock(u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].grid.level = 0.0
	var t := _target(a)
	if t.is_empty():
		return "every machine in %s dies" % _in(a.place)
	var harm := w.take_harm(t, a.value, "shock", u.id)
	if harm > 0.0:
		_put(t, "stuck", 1.0)
	return "%s takes a shock, and the machines in %s die" % [t.name, _in(a.place)]


func _cut_power(_u: Dictionary, a: Dictionary) -> String:
	var dark := 0
	for pl: Dictionary in _around(a.place, a.value):
		dark += int(pl.grid.level > 0.0)
		w._for_a_while(pl.grid, "level", 0.0, _longer(a, 60.0))
	return "" if dark == 0 else "the lights and alarms go dead in %d place%s" % [dark, "" if dark == 1 else "s"]


func _give_power(_u: Dictionary, a: Dictionary) -> String:
	var grid: Dictionary = w.places[a.place].grid
	if grid.level >= 1.0:
		return ""
	w._for_a_while(grid, "level", 1.0, maxf(0.01, a.value * 60.0))
	return "%s has power again for %s" % [_in(a.place), _time(a.value * 60.0)]


func _light(_u: Dictionary, a: Dictionary) -> String:
	for pl: Dictionary in _around(a.place, a.value):
		w._for_a_while(pl.dark, "level", -1.0, _longer(a, 30.0))
	return "%s is as bright as day" % _in(a.place)


func _darkness(_u: Dictionary, a: Dictionary) -> String:
	for pl: Dictionary in _around(a.place, a.value):
		w._for_a_while(pl.dark, "level", 1.0, _longer(a, 30.0))
	return "%s goes completely dark" % _in(a.place)


func _silence(_u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].silent = _until(a.value)
	return "no sound leaves %s for %s" % [_in(a.place), _time(a.value)]


func _scream(u: Dictionary, a: Dictionary) -> String:
	var hit := _others(u, a.place)
	for o: Dictionary in hit:
		w.take_harm(o, a.value, "sound", u.id)
		_put(o, "deaf", 1.0 + a.value * 30.0)
	for it: Dictionary in w.items:
		if (it.place if it.holder == -1 else w.people[it.holder].at) == a.place and it.material in PowerParts.data().metals + ["glass"]:
			it.level = maxf(0.0, it.level - a.value)
	return "the scream hits %s" % (_names(hit) if not hit.is_empty() else _in(a.place))


# --- weather, water, earth and life ---

func _fog(_u: Dictionary, a: Dictionary) -> String:
	for pl: Dictionary in _around(a.place, a.value):
		pl.fog = _until(_longer(a, 30.0))
	return "fog hides %s" % _in(a.place)


func _rain(_u: Dictionary, a: Dictionary) -> String:
	var out := 0
	for pl: Dictionary in _around(a.place, a.value):
		if not pl.indoors:
			pl.wet = _until(_longer(a, 60.0))
			out += int(pl.fire.level > 0.0)
			pl.fire.level = 0.0
	return "rain falls%s" % (", and %d fire%s out" % [out, " goes" if out == 1 else "s go"] if out > 0 else "")


func _wind(u: Dictionary, a: Dictionary) -> String:
	var hit: Array = _others(u, a.place).filter(func(o: Dictionary) -> bool: return w.stat(o, "strength") < 60.0)
	if hit.is_empty() or a.to == -1:
		return ""
	for o: Dictionary in hit:
		o.at = a.to
		_shake(o, a)
	return "the wind carries %s into %s" % [_names(hit), _in(a.to)]


func _storm(u: Dictionary, a: Dictionary) -> String:
	for pl: Dictionary in _around(a.place, a.value):
		w._for_a_while(pl.grid, "level", 0.0, _longer(a, 60.0))
	var t := _target(a)
	if not t.is_empty() and not w.places[a.place].indoors:
		w.take_harm(t, 0.2 + 0.6 * a.force, "shock", u.id)
	return "a storm breaks over %s and the power fails" % _in(a.place)


func _flood(_u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].flood = _until(a.value * 60.0)
	w.places[a.place].fire.level = 0.0
	return "%s is under water for %s" % [_in(a.place), _time(a.value * 60.0)]


func _quake(u: Dictionary, a: Dictionary) -> String:
	for pl: Dictionary in _around(a.place, a.value * 5.0):
		pl.integrity = maxf(0.0, pl.integrity - a.value)
		if pl.indoors and pl.integrity < 0.5:
			for o: Dictionary in _others(u, pl.id):
				w.take_harm(o, a.value, "blow")
	return "the ground shakes, and %s of %s still stands" % [_share(w.places[a.place].integrity), _in(a.place)]


func _plants(u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].vines = _until(a.value)
	var t := _target(a)
	if not t.is_empty() and w.stat(t, "strength") < 30.0:
		w._for_a_while(t, "bound", true, maxf(0.01, a.value))
		t.hold = a.force * 100.0
		return "vines hold %s and fill %s" % [t.name, _in(a.place)]
	return "vines fill %s around %s" % [_in(a.place), u.name]


func _animals(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return _track(u, a)
	var harm := w.take_harm(t, a.value / 150.0, "blow")
	return "" if harm <= 0.0 else "%d animal%s for %s" % [maxi(1, roundi(a.value)), " goes" if roundi(a.value) <= 1 else "s go", t.name]


# --- things and machines ---

func _item_near(u: Dictionary, a: Dictionary, far: float, fits: Callable) -> Dictionary:
	for it: Dictionary in w.items:
		var at: int = it.place if it.holder == -1 else w.people[it.holder].at
		if a.item in [-1, it.id] and not it.gone and not it.heavy and w.distance(u.at, at, true) <= roundi(far) and fits.call(it):
			return it
	return {}


func _pull_metal(u: Dictionary, a: Dictionary) -> String:
	var it := _item_near(u, a, a.value, func(i: Dictionary) -> bool: return i.material in PowerParts.data().metals and i.holder != u.id)
	if it.is_empty():
		return ""
	if it.holder >= 0:
		_shake(w.people[it.holder], a)
	it.holder = u.id
	it.place = -1
	it.past.append(u.id)
	return "the %s flies into %s's hand" % [it.kind, u.name]


func _break_thing(u: Dictionary, a: Dictionary) -> String:
	var it := _item_near(u, a, 0.0, func(i: Dictionary) -> bool: return i.level > 0.0 and i.holder != u.id)
	if it.is_empty():
		return ""
	it.level = maxf(0.0, it.level - a.value)
	return "the %s %s" % [it.kind, "is damaged" if w.item_works(it) else "no longer works"]


func _mend_thing(u: Dictionary, a: Dictionary) -> String:
	var it := _item_near(u, a, 0.0, func(i: Dictionary) -> bool: return i.level < 1.0)
	if not it.is_empty():
		it.level = minf(1.0, it.level + a.value)
		return "the %s %s" % [it.kind, "works again" if w.item_works(it) else "is partly mended"]
	var place: Dictionary = w.places[a.place]
	if place.integrity >= 1.0:
		return ""
	place.integrity = minf(1.0, place.integrity + a.value)
	return "%s is %s whole again" % [_in(a.place), _share(place.integrity)]


func _make_thing(u: Dictionary, a: Dictionary) -> String:
	var it: Dictionary = w.items[w.add_item("made tool", "light", -1, u.id, ["p", u.id])]
	w._for_a_while(it, "gone", false, maxf(0.01, a.value * 60.0), true)
	return "%s makes a tool that lasts %s" % [u.name, _time(a.value * 60.0)]


func _change_thing(u: Dictionary, a: Dictionary) -> String:
	var it := _item_near(u, a, 0.0, func(i: Dictionary) -> bool: return i.material != "glass")
	if it.is_empty():
		return ""
	var before: String = it.material
	w._for_a_while(it, "material", "glass", maxf(0.01, a.value * 60.0))
	return "the %s turns from %s to glass" % [it.kind, before]


func _machine(u: Dictionary, a: Dictionary) -> String:
	var got := _around(a.place, a.value)
	for pl: Dictionary in got:
		w._for_a_while(pl.grid, "controller", u.id, _longer(a, 60.0))
		pl.opens_for = u.id
	return "the locks, lights and alarms in %d place%s answer to %s" % [got.size(), "" if got.size() == 1 else "s", u.name]


func _move_car(u: Dictionary, a: Dictionary) -> String:
	for it: Dictionary in w.items:
		if it.heavy and not it.gone and a.to not in [-1, it.place] and w.distance(u.at, it.place, true) <= roundi(a.value):
			w.places[it.place].blocked = false
			it.place = a.to
			w.places[a.to].blocked = true
			w.places[a.to].integrity = maxf(0.0, w.places[a.to].integrity - a.force * 0.2)
			return "a car lands across the way into %s" % _in(a.to)
	return ""


func _move_thing(u: Dictionary, a: Dictionary) -> String:
	var it := _item_near(u, a, a.value, func(i: Dictionary) -> bool: return i.holder != u.id and (i.holder >= 0 or i.place != a.to))
	if it.is_empty() or a.to == -1:
		return ""
	it.holder = -1
	it.place = a.to
	return "the %s drifts away to %s" % [it.kind, _in(a.to)]


# --- shapes and copies ---

func _disguise(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	w._for_a_while(u, "face", t.id, maxf(0.01, a.value))
	return "%s looks exactly like %s for %s" % [u.name, t.name, _time(a.value)]


func _invisible(u: Dictionary, a: Dictionary) -> String:
	_buff(u, {"hide": 1.0}, a.value)
	return "nobody can see %s for %s" % [u.name, _time(a.value)]


func _double(u: Dictionary, a: Dictionary) -> String:
	var many := maxi(1, roundi(a.value))
	for i in many:
		var twin: Dictionary = w.people[w.add_person(u.name, a.to if a.to != -1 else u.at)]
		twin.double_of = u.id
		twin.level = 0.3 + 0.4 * a.force
	return "%d more of %s appear%s" % [many, u.name, "s" if many == 1 else ""]


func _helper(u: Dictionary, a: Dictionary) -> String:
	var h: Dictionary = w.people[w.add_person("the helper", u.at)]
	h.buffs.append({"until": w.now + 60, "stats": {"strength": a.value}})
	h.rel[u.id] = 100.0
	var t := _target(a)
	if not t.is_empty() and t.id != h.id:
		w.strike(h.id, t.id)
		return "a helper appears and goes for %s" % t.name
	return "a helper appears beside %s" % u.name


# --- powers, luck and time ---

func _powered(a: Dictionary) -> Dictionary:
	var t := _target(a)
	return {} if t.is_empty() or t.blocked or (t.ladder + t.gifts + t.powers).is_empty() else t


func _take_power(u: Dictionary, a: Dictionary) -> String:
	var t := _powered(a)
	if t.is_empty():
		return ""
	var minutes: float = maxf(0.01, a.value)
	w._for_a_while(u, "gifts", u.gifts + t.gifts, minutes)
	w._for_a_while(u, "lent", t.ladder.duplicate(true), minutes)
	w._for_a_while(t, "blocked", true, minutes)
	return "%s has %s's powers for %s" % [u.name, t.name, _time(a.value)]


func _copy_power(u: Dictionary, a: Dictionary) -> String:
	var t := _powered(a)
	if t.is_empty():
		return ""
	var lent: Array = t.ladder.map(func(p: Dictionary) -> Dictionary: return {"id": p.id, "strength": p.strength * a.value})
	var gifts: Array = t.gifts.map(func(g: Dictionary) -> Dictionary: return {"effect": g.effect, "value": EffectWorld.value_at(g.effect, g.strength * a.value), "strength": g.strength * a.value})
	w._for_a_while(u, "lent", lent, 60)
	w._for_a_while(u, "gifts", u.gifts + gifts, 60)
	return "%s can do what %s can, at %s strength" % [u.name, t.name, _share(a.value)]


func _block_power(_u: Dictionary, a: Dictionary) -> String:
	var t := _powered(a)
	if t.is_empty():
		return ""
	w._for_a_while(t, "blocked", true, maxf(0.01, a.value))
	return "%s's powers stop for %s" % [t.name, _time(a.value)]


func _lend_power(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	var own: Dictionary = u.gifts[0] if not u.gifts.is_empty() else {}
	if t.is_empty() or (own.is_empty() and u.ladder.is_empty()):
		return ""
	var minutes: float = maxf(0.01, a.value)
	if own.is_empty():
		w._for_a_while(t, "lent", t.lent + [u.ladder[0].duplicate()], minutes)
	else:
		w._for_a_while(t, "gifts", t.gifts + [own.duplicate()], minutes)
	return "%s can do what %s can for %s" % [t.name, u.name, _time(a.value)]


func _boost_power(_u: Dictionary, a: Dictionary) -> String:
	var t := _powered(a)
	if t.is_empty():
		return ""
	w._for_a_while(t, "boost", a.value, 30)
	return "%s's powers rise by %.1f points" % [t.name, t.boost]


func _slow_time(u: Dictionary, a: Dictionary) -> String:
	var hit := _others(u, a.place)
	for o: Dictionary in hit:
		o.lost_turns += maxi(1, roundi(a.value))
		_shake(o, a)
	return "" if hit.is_empty() else _all_do(hit, "loses", "lose") + " %d turn%s" % [maxi(1, roundi(a.value)), "" if roundi(a.value) <= 1 else "s"]


func _stop_time(u: Dictionary, a: Dictionary) -> String:
	for o: Dictionary in w.people:
		if o.id != u.id:
			_put(o, "stopped", a.value)
	return "everyone but %s stands still for %s" % [u.name, _time(a.value)]


func _rewind(u: Dictionary, a: Dictionary) -> String:
	for t: Dictionary in [_target(a), u] + w.people:
		if t.is_empty():
			continue
		for old: Dictionary in t.past:
			if w.now - old.t <= maxf(0.01, a.value) and (old.level != t.level or old.dead != t.dead or old.at != t.at):
				for key: String in ["level", "at", "dead", "poison", "age", "frail"]:
					t[key] = old[key]
				return "%s is as they were %s ago" % [t.name, _time(maxf(1.0, w.now - old.t))]
	return ""


func _haste(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	var fast: float = w.stat(t, "speed") + a.value
	_buff(t, {"speed": fast}, 30.0)
	return "%s can suddenly cross %d streets a minute" % [t.name, roundi(fast)]


func _heavy_other(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	return "%s is too heavy to lift a foot for %s" % [t.name, _time(a.value)] if not t.is_empty() and w.stat(t, "strength") < 60.0 and _put(t, "pinned", a.value) else ""


# --- skills, sickness, dreams and fate ---

func _pay_in_blood(u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	var price: float = minf(a.value * 0.5, u.level * 0.8)
	if t.is_empty() or price <= 0.0:
		return ""
	w._hurt(u, price)
	var harm := w.take_harm(t, price * 2.0, "blow", u.id)
	_shake(t, a)
	return "%s bleeds for it, and %s loses %s of their health" % [u.name, t.name, _share(harm)]


func _slick(_u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].slick = _until(a.value)
	return "nobody can stand in %s for %s" % [_in(a.place), _time(a.value)]


func _confess(u: Dictionary, a: Dictionary) -> String:
	var far := 0
	for id: int in _around(u.at, a.value).map(func(p: Dictionary) -> int: return p.id):
		for t: Dictionary in _others(u, id):
			if t.sins > 0 and not t.told and w.mind_is_open(t, a.force):
				t.told = true
				t.honesty = minf(1.0, t.honesty + 0.1 * a.force)
				far += 1
	return "" if far == 0 else "%d %s what they did" % [far, "person tells everyone" if far == 1 else "people tell everyone"]


func _tempt(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or not w.mind_is_open(t, a.force):
		return ""
	t.honesty = maxf(0.0, t.honesty - a.value)
	return "%s cares %s less about what is right" % [t.name, _share(a.value)]


func _judge(u: Dictionary, a: Dictionary) -> String:
	for t: Dictionary in _crowd(u, a, 99):
		if t.sins > 0:
			var harm := w.take_harm(t, a.value * (1.0 - pow(0.5, t.sins)), "judgment", u.id)
			_shake(t, a)
			return "%s feels all they did to others, and loses %s of their health" % [t.name, _share(harm)]
	return ""


func _curse(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty():
		return ""
	t.cursed = _until(a.value * 1440.0)
	return "nothing goes right for %s for %s" % [t.name, _time(a.value * 1440.0)]


func _sickness(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	var takes := 0.0 if t.is_empty() else 1.0 - w.stat(t, "poisonproof")
	if takes <= 0.0:
		return ""
	t.ill = _until(a.value * takes * 1440.0)
	return "%s is ill for %s" % [t.name, _time(a.value * takes * 1440.0)]


## Only sleepers dream.
func _dream(u: Dictionary, a: Dictionary) -> String:
	for id: int in _around(u.at, a.value).map(func(p: Dictionary) -> int: return p.id):
		for t: Dictionary in _others(u, id):
			if w.has(t, "asleep") and w.mind_is_open(t, a.force):
				t.rel[u.id] = t.rel.get(u.id, 0.0) + 30.0 * a.force
				_learn(t, {"what": "a dream", "who": u.id})
				return "%s dreams of %s, and wakes up thinking about it" % [t.name, u.name]
	return ""


func _possess(u: Dictionary, a: Dictionary) -> String:
	var says := _control_mind(u, a)
	if says == "" or not _put(u, "empty", a.value):
		return ""
	return "%s is inside %s for %s, and their own body lies empty" % [u.name, _target(a).name, _time(a.value)]


func _banish(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	return "%s is nowhere for %s" % [t.name, _time(a.value)] if not t.is_empty() and _put(t, "banished", a.value) else ""


func _hide(u: Dictionary, a: Dictionary) -> String:
	return "%s is where nobody looks for %s" % [u.name, _time(a.value)] if _put(u, "folded", a.value) else ""


func _hide_others(u: Dictionary, a: Dictionary) -> String:
	var hidden: Array = _crowd(u, a, a.value) + [u]
	for o: Dictionary in hidden:
		_put(o, "folded", _longer(a, 10.0))
	return _all_do(hidden, "vanishes", "vanish")


## By itself it only makes everyone look up. Beside another effect it carries that to all of them. See use().
func _everyone(u: Dictionary, a: Dictionary) -> String:
	var hit := _crowd(u, a, a.value)
	for o: Dictionary in hit:
		o.lost_turns += 1
		_shake(o, a)
	return "" if hit.is_empty() or _others(u, a.place).is_empty() else _all_do(hit, "stops and stares", "stop and stare")


func _rumor(u: Dictionary, a: Dictionary) -> String:
	if w.events.is_empty() or a.person < 0:
		return ""
	var near: Array = w.people.filter(func(o: Dictionary) -> bool: return o.id not in [u.id, a.person] and not o.dead)
	near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return w.distance(u.at, x.at, true) < w.distance(u.at, y.at, true))
	var told: Array = near.slice(0, maxi(1, roundi(a.value)))
	for o: Dictionary in told:
		w.add_belief(o.id, 0, a.person, 0.3 + 0.4 * a.force).source = "told"
		o.rel[a.person] = o.rel.get(a.person, 0.0) - 20.0 * a.force
	return "%s that %s did it" % [_all_do(told, "hears", "hear"), w.people[a.person].name]


func _awaken(u: Dictionary, a: Dictionary) -> String:
	for t: Dictionary in _crowd(u, a, 99):
		if t.ladder.is_empty():
			t.ladder = [{"id": u.ladder[0].id if not u.ladder.is_empty() else "strength", "strength": a.value}]
			return "%s has a power of their own now, at %d out of 100" % [t.name, roundi(a.value)]
	return ""


func _swap_power(u: Dictionary, a: Dictionary) -> String:
	var t := _powered(a)
	if t.is_empty():
		return ""
	var mine := [u.gifts, u.ladder]
	for pair: Array in [["gifts", t.gifts, mine[0]], ["ladder", t.ladder, mine[1]]]:
		w._for_a_while(u, pair[0], pair[1].duplicate(true), a.value)
		w._for_a_while(t, pair[0], pair[2].duplicate(true), a.value)
	return "%s and %s have each other's powers for %s" % [u.name, t.name, _time(a.value)]


func _random_power(u: Dictionary, a: Dictionary) -> String:
	var ids: Array = EffectWorld.catalog().keys()
	var id: String = ids[(w.now * 7 + u.id * 131 + w.events.size() * 17) % ids.size()]
	w._for_a_while(u, "lent", [{"id": id, "strength": clampf(a.value * a.force * 100.0, 1.0, 100.0)}], _longer(a, 720.0))
	return "today %s has \"%s\"" % [u.name, EffectWorld.catalog()[id].name]


## People move half as fast in it, and it is cold.
func _snow(_u: Dictionary, a: Dictionary) -> String:
	for p: Dictionary in _around(a.place, 3.0):
		if not p.indoors:
			p.ice = _until(a.value * 60.0)
	return "snow lies in the streets for %s" % _time(a.value * 60.0)


func _peace(_u: Dictionary, a: Dictionary) -> String:
	w.places[a.place].peace = _until(a.value)
	return "nobody can hurt anybody in %s for %s" % [_in(a.place), _time(a.value)]


func _change_past(u: Dictionary, a: Dictionary) -> String:
	for ev: Dictionary in w.events:
		if ev.kind == "robbery" and not ev.d.get("undone", false) and w.now - ev.t <= a.value * 60.0:
			ev.d.undone = true
			_buff(u, {"dodge": a.force * 0.3}, _longer(a, 5.0))  # they have seen these minutes before
			return "the robbery never happened, and the money is where it was"
	return ""


func _sense_hurt(u: Dictionary, a: Dictionary) -> String:
	var out: Array = []
	for p: Dictionary in _around(u.at, a.value):
		for o: Dictionary in w.people:
			if o.id != u.id and o.at == p.id and (o.dead or o.level < 0.55) and _learn(u, {"what": "hurt" if not o.dead else "dead", "who": o.id, "at": p.id}):
				out.append(o)
	return "" if out.is_empty() else "%s knows that %s in trouble" % [u.name, _all_do(out, "is", "are")]


func _take_wounds(u: Dictionary, a: Dictionary) -> String:
	for t: Dictionary in _others(u, a.place):
		var takes: float = minf((1.0 - t.level) * a.value, u.level * 0.8 * a.value)
		if takes > 0.0:
			t.level = minf(1.0, t.level + takes)
			w._hurt(u, takes * (1.0 - 0.3 * a.force))
			return "%s takes %s of %s's wounds" % [u.name, _share(takes), t.name]
	return ""


func _teach(_u: Dictionary, a: Dictionary) -> String:
	var t := _target(a)
	if t.is_empty() or t.practice >= a.value:
		return ""
	t.practice = a.value
	return "%s learns to fight, with %s of a master's skill" % [t.name, _share(a.value)]
