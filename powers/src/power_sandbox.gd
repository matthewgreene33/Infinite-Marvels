class_name PowerSandbox
extends RefCounted
## A tiny stand-in world that proves powers do something. It is NOT the city simulation.
## Field names follow city-sim/DATA_SHAPES.md. Marked "new" where the city has no such field yet.
##
## Every target is a "thing" with the same slots: level, guard, controller, form.
## The eight verbs act on those slots, so any verb works on any target.

const ALARM_NEEDS := 0.7
const LIGHT_NEEDS := 0.4
const LOCK_HOLDS := 0.7
const SURE_ENOUGH := 0.6
const HIDES := 0.5
const DOWN := 0.2

var now := 0  # minutes
var night := true
var people: Array = []
var places: Array = []
var items: Array = []
var events: Array = []
var plans: Array = []
var _timers: Array = []  # {until, slots, key, back}
var _uses: Dictionary = {}


# --- building the world ---

func add_place(name: String, links: Array) -> int:
	places.append({"id": places.size(), "name": name, "links": links, "blocked": false,
			"fire": _slots(0.0), "dark": _slots(0.0), "grid": _slots(1.0)})
	return places.size() - 1


func add_person(name: String, at: int, traits: Dictionary = {}) -> int:
	var p := _slots(1.0)
	p.merge({"id": people.size(), "name": name, "at": at, "cash": 40, "dead": false,
			"honesty": 0.5, "nerve": 0.5, "greed": 0.5, "temper": 0.5, "loyalty": 0.5, "sharp": 0.5,
			"energy": 100.0, "cool": 1.0, "fuel": 1.0, "anger": 0.0, "bound": false,
			"surge": 0.0, "order": "", "face": -1, "double_of": -1, "beliefs": []})
	p.merge(traits, true)
	people.append(p)
	return p.id


func add_item(kind: String, material: String, place: int, holder: int, owner: Array) -> int:
	var it := _slots(1.0)
	it.merge({"id": items.size(), "kind": kind, "material": material, "place": place, "holder": holder,
			"owner": owner, "copy_of": -1, "power": {}})
	items.append(it)
	return it.id


func add_belief(person: int, ev: int, who: int, sure: float) -> Dictionary:
	var b := _slots(sure)
	b.merge({"ev": ev, "who": who, "source": "saw", "fact": {}})
	people[person].beliefs.append(b)
	return b


func add_event(kind: String, who: Array, place: int, causes: Array = [], d: Dictionary = {}) -> int:
	events.append({"id": events.size(), "t": now, "kind": kind, "who": who, "place": place,
			"causes": causes, "seen": [], "d": d})
	return events.size() - 1


# --- using a power ---

## aim: {place, to, cause, blame}. place is where the target is, to is where moved or copied things go.
## Returns the event. The world is changed first; event.d.changes lists what really changed.
func cast(p: Dictionary, user: int, aim: Dictionary = {}) -> Dictionary:
	var u: Dictionary = people[user]
	var at: int = aim.get("place", u.at)
	var causes: Array = [aim.cause] if aim.has("cause") else []
	var stop := _why_not(p, u, at)
	var flaw := {} if stop != "" else _active_flaw(p, u)
	var changes: Array = []
	if stop == "" and flaw.is_empty():
		var info := PowerParts.rank_info(p.rank)
		var shape: Dictionary = PowerParts.data().shapes[p.shape]
		_pay(p, u)
		var strength := float(info.strength) * float(shape.power)
		for thing: Dictionary in _find(p, u, at):
			var s := strength * _tired_of(p, user, thing)
			var change := _apply(p, u, thing, s, aim)
			if not change.is_empty():
				changes.append(change)
	var id := add_event("power", [user], u.at, causes,
			{"verb": p.verb, "target": p.target, "aimed_at": at, "changes": changes, "stopped": stop, "flaw": flaw})
	if stop == "":
		_witness(p, u, at, events[id])
	return events[id]


## Lets time pass: fires burn, live wiring shocks, meters refill, borrowed effects end.
func advance(minutes: int) -> void:
	var hours := minutes / 60.0
	for place: Dictionary in places:
		for person: Dictionary in people:
			if person.at != place.id:
				continue
			if place.fire.form != "cold" and place.fire.controller == -1:
				_hurt(person, place.fire.level * 0.8 * hours)
			if place.grid.form == "live":
				_hurt(person, place.grid.level * 0.8 * hours)
	now += minutes
	for person: Dictionary in people:
		var rest := float(PowerParts.data().limits.recover_per_hour) * hours
		person.energy = minf(100.0, person.energy + rest * 100.0)
		person.cool = minf(1.0, person.cool + rest)
	for i in range(_timers.size() - 1, -1, -1):
		var t: Dictionary = _timers[i]
		if t.until <= now:
			t.slots[t.key] = t.back
			_timers.remove_at(i)


## What the rest of a city would notice. If a power changes nothing here, it does nothing.
func consequences() -> Dictionary:
	var out := {}
	for p: Dictionary in people:
		var k := "person %d " % p.id
		out[k + "is at"] = p.at
		out[k + "can act"] = p.level > DOWN and p.form != "afraid" and p.controller in [-1, p.id]
		out[k + "obeys"] = p.order
		out[k + "hits for"] = 0.2 + p.surge
		out[k + "after a blow"] = snappedf(p.level - _blow(p, 0.3), 0.01)
		out[k + "can be controlled"] = p.controller != p.id
		out[k + "can leave"] = places[p.at].dark.form != "solid"
		out[k + "seen as"] = seen_as(p, p.at)
		out[k + "names"] = p.beliefs.filter(func(b: Dictionary) -> bool: return b.source == "saw").map(
				func(b: Dictionary) -> Array: return [b.ev, b.who if b.level >= SURE_ENOUGH and b.controller == -1 else -1])
		out[k + "names after a wipe"] = p.beliefs.map(
				func(b: Dictionary) -> bool: return b.level - maxf(0.0, 0.4 - b.guard) >= SURE_ENOUGH)
		out[k + "knows"] = p.beliefs.filter(func(b: Dictionary) -> bool: return b.source == "sensed").map(
				func(b: Dictionary) -> Dictionary: return b.fact)
	for it: Dictionary in items:
		var k := "item %d " % it.id
		out[k + "is with"] = [it.holder, it.place]
		out[k + "works"] = item_works(it)
		out[k + "works for"] = it.controller
		out[k + "survives a crowbar"] = it.level - maxf(0.0, 0.4 - it.guard) >= LOCK_HOLDS
	for pl: Dictionary in places:
		var k := "place %d " % pl.id
		out[k + "alarm rings"] = pl.grid.level >= ALARM_NEEDS and pl.grid.controller == -1
		out[k + "alarm rings after a cut"] = pl.grid.level - maxf(0.0, 0.7 - pl.grid.guard) >= LIGHT_NEEDS
		out[k + "is dark"] = darkness(pl) >= HIDES
		out[k + "is dark after a torch"] = darkness(pl) - maxf(0.0, 0.3 - pl.dark.guard) >= HIDES
		out[k + "shocks"] = pl.grid.form == "live"
		out[k + "burns"] = snappedf(pl.fire.level, 0.01) if pl.fire.form != "cold" and pl.fire.controller == -1 else 0.0
		out[k + "burns after a bucket"] = snappedf(pl.fire.level - maxf(0.0, 0.3 - pl.fire.guard), 0.01)
	return out


func darkness(place: Dictionary) -> float:
	var unlit := 0.5 if night and place.grid.level < LIGHT_NEEDS else 0.0
	return place.dark.level + unlit


func item_works(it: Dictionary) -> bool:
	return it.level >= LOCK_HOLDS and it.form != "soft"


## Who a witness would say this is. -1 means they cannot tell or see nobody.
func seen_as(p: Dictionary, at: int) -> int:
	var pl: Dictionary = places[at]
	if darkness(pl) >= HIDES or pl.dark.controller == p.id:
		return -1
	if p.double_of != -1:
		return p.double_of
	return p.face if p.face != -1 else p.id


## Steps between places, or -1. Blocked and solid-shadow places stop everything except moving yourself.
func distance(from: int, to: int, through_walls := false) -> int:
	if from == to:
		return 0
	var seen := {from: 0}
	var queue := [from]
	while not queue.is_empty():
		var here: int = queue.pop_front()
		for next: int in places[here].links:
			if seen.has(next):
				continue
			if not through_walls and (places[next].blocked or places[next].dark.form == "solid"):
				continue
			seen[next] = seen[here] + 1
			if next == to:
				return seen[next]
			queue.append(next)
	return -1


## A sentence made only from what the event recorded.
func tell(ev: Dictionary) -> String:
	var name: String = people[ev.who[0]].name
	if ev.d.stopped != "":
		return "%s tries, but %s." % [name, ev.d.stopped]
	if not ev.d.flaw.is_empty():
		return "%s tries, but the power fails: %s." % [name, PowerGenerator.flaw_text(ev.d.flaw)]
	if ev.d.changes.is_empty():
		return "%s tries, and nothing happens." % name
	var parts: Array = ev.d.changes.slice(0, 2).map(func(c: Dictionary) -> String: return c.says)
	var more: int = ev.d.changes.size() - parts.size()
	if str(parts[0]).begins_with(name + " "):
		name = ""
	return "%s%s%s." % [name + ": " if name != "" else "", "; ".join(parts), "; and %d more" % more if more > 0 else ""]


# --- the eight verbs ---

func _apply(p: Dictionary, u: Dictionary, thing: Dictionary, strength: float, aim: Dictionary) -> Dictionary:
	var s: Dictionary = thing.slots
	var says := ""
	# A power never has to beat the user's own guard on the user's own body.
	var guard := 0.0 if thing.owner == u.id and p.target == "self" else float(s.guard)
	var push := maxf(0.0, strength - guard)
	var minutes := int(PowerParts.rank_info(p.rank).minutes)
	# There is no fire, darkness or current here to work on.
	if thing.owner == -1 and s.level <= 0.0 and p.verb not in ["heal", "break", "sense"]:
		return {}
	if push <= 0.0 and p.verb not in ["shield", "sense"]:
		return {}
	match p.verb:
		"break":
			says = _break(p, thing, push, minutes)
		"heal":
			if s.level >= 1.0:
				return {}
			s.level = minf(1.0, s.level + push)
			says = "%s is restored to %d%%" % [thing.name, roundi(s.level * 100)]
		"shield":
			_for_a_while(s, "guard", maxf(s.guard, strength), minutes)
			says = "%s is protected for %d minutes" % [thing.name, minutes]
		"control":
			says = _control(p, u, thing, push, minutes)
		"change":
			says = _change(p, u, thing, push, minutes, aim)
		"sense":
			says = _sense(p, u, thing, strength)
		"move":
			says = _move(p, u, thing, push, aim)
		"copy":
			says = _copy(p, u, thing, push, minutes, aim)
	return {} if says == "" else {"thing": thing.key, "says": says}


func _break(p: Dictionary, thing: Dictionary, push: float, minutes: int) -> String:
	var s: Dictionary = thing.slots
	match p.target:
		"self":
			s.controller = -1
			s.order = ""
			s.bound = false
			_for_a_while(s, "surge", push, minutes)
			_hurt(s, 0.15)
			return "%s breaks free of any hold and hits %d%% harder" % [thing.name, roundi(push * 500)]
		"people":
			var before: float = s.level
			_hurt(s, _soften(s, push * 0.6))
			return "%s is hurt%s" % [thing.name, " and goes down" if before > DOWN and s.level <= DOWN else ""]
	var floor_level := -1.0 if p.target == "shadows" else 0.0
	if s.level <= floor_level:
		return ""
	s.level = maxf(floor_level, s.level - push)
	var says := "%s drops to %d%%" % [thing.name, roundi(maxf(0.0, s.level) * 100)]
	if p.target == "fire" and s.level <= 0.0:
		return "%s goes out" % thing.name
	if p.target == "metal" and not item_works(s):
		says += " and no longer works"
	if p.target == "electricity" and s.level < ALARM_NEEDS:
		says += " and the alarm there is dead"
	return says


func _control(p: Dictionary, u: Dictionary, thing: Dictionary, push: float, minutes: int) -> String:
	var s: Dictionary = thing.slots
	if p.target == "self":
		_for_a_while(s, "controller", s.id, minutes)
		s.anger = 0.0
		return "%s cannot be controlled or enraged for %d minutes" % [thing.name, minutes]
	if p.target == "people":
		if s.controller == s.id or push <= (s.nerve + s.sharp) * 0.4:
			return ""
		_for_a_while(s, "order", "stand still", minutes)
	_for_a_while(s, "controller", u.id, minutes)
	match p.target:
		"people":
			return "%s obeys one order: stand still" % thing.name
		"memory":
			return "%s cannot be recalled for %d minutes" % [thing.name, minutes]
	return "%s answers only to %s for %d minutes" % [thing.name, u.name, minutes]


func _change(p: Dictionary, _u: Dictionary, thing: Dictionary, push: float, minutes: int, aim: Dictionary) -> String:
	var s: Dictionary = thing.slots
	var form: String = PowerParts.cell(p.verb, p.target).form
	if p.target == "people" and push <= s.nerve * 0.6:
		return ""
	if p.target == "memory":
		var blame: int = aim.get("blame", -1)
		if blame == -1 or s.who == blame:
			return ""
		s.who = blame
		s.form = form
		return "%s now names %s" % [thing.name, people[blame].name]
	_for_a_while(s, "form", form, minutes)
	return "%s turns %s for %d minutes" % [thing.name, "hard as stone" if form == "hardened" else form, minutes]


func _sense(p: Dictionary, u: Dictionary, thing: Dictionary, strength: float) -> String:
	var s: Dictionary = thing.slots
	var facts: Array = []
	match p.target:
		"self":
			for plan: Dictionary in plans:
				if plan.target == s.id:
					facts.append({"plan_by": plan.leader, "text": "%s is planning something against them" % people[plan.leader].name})
		"people":
			facts.append({"person": s.id, "at": s.at, "text": "%s is in the %s" % [thing.name, places[s.at].name]})
		"metal":
			facts.append({"item": s.id, "holder": s.holder, "text": "%s is %s" % [thing.name,
					"with " + str(people[s.holder].name) if s.holder != -1 else "in the " + str(places[s.place].name)]})
		"fire":
			if s.level > 0.0:
				facts.append({"fire": thing.place, "cause": s.get("cause", -1), "text": "%s was started by event %d" % [thing.name, s.get("cause", -1)]})
		"shadows":
			for other: Dictionary in people:
				if other.at == thing.place and other.id != u.id and seen_as(other, other.at) == -1:
					facts.append({"hidden": other.id, "text": "%s is hiding in the %s" % [other.name, places[thing.place].name]})
		"electricity":
			facts.append({"alarm": thing.place, "live": s.level >= ALARM_NEEDS, "text": "the %s alarm is %s" % [
					places[thing.place].name, "live" if s.level >= ALARM_NEEDS else "dead"]})
		"memory":
			facts.append({"mind": thing.owner, "ev": s.ev, "who": s.who, "text": "%s blames %s" % [
					people[thing.owner].name, people[s.who].name if s.who != -1 else "nobody"]})
	for fact: Dictionary in facts:
		var b := add_belief(u.id, fact.get("ev", -1), fact.get("who", -1), strength)
		b.source = "sensed"
		b.fact = fact
	if facts.is_empty():
		return ""
	return "%s learns that %s" % [u.name, facts[0].text]


func _move(p: Dictionary, u: Dictionary, thing: Dictionary, push: float, aim: Dictionary) -> String:
	var s: Dictionary = thing.slots
	if p.target == "metal":
		if s.holder == u.id:
			return ""
		s.holder = u.id
		s.place = -1
		return "%s flies into %s's hands" % [thing.name, u.name]
	if p.target == "memory":
		people[thing.owner].beliefs.erase(s)
		s.source = "sensed"
		s.fact = {"mind": thing.owner, "ev": s.ev, "who": s.who}
		u.beliefs.append(s)
		return "%s now belongs to %s" % [thing.name, u.name]
	var to: int = _destination(p, thing.place, aim)
	if to == -1:
		return ""
	if p.target in ["self", "people"]:
		s.at = to
		return "%s is now in the %s" % [thing.name, places[to].name]
	var there: Dictionary = places[to][_field(p.target)]
	var amount := minf(maxf(0.0, s.level), minf(push, 1.0 - there.level))
	if amount <= 0.0:
		return ""
	s.level -= amount
	there.level += amount
	if s.has("cause"):
		there.cause = s.cause
	return "%d%% of %s moves to the %s" % [roundi(amount * 100), thing.name, places[to].name]


func _copy(p: Dictionary, u: Dictionary, thing: Dictionary, push: float, minutes: int, aim: Dictionary) -> String:
	var s: Dictionary = thing.slots
	match p.target:
		"people":
			_for_a_while(u, "face", s.id, minutes)
			return "%s wears %s's face for %d minutes" % [u.name, thing.name, minutes]
		"metal":
			var copy := add_item(s.kind, s.material, -1, u.id, ["p", u.id])
			items[copy].copy_of = s.id
			_for_a_while(items[copy], "level", 1.0, minutes, 0.0)
			return "%s holds a copy of %s" % [u.name, thing.name]
		"memory":
			var b := add_belief(u.id, s.ev, s.who, minf(s.level, push))
			b.fact = {"mind": thing.owner}
			b.source = "sensed"
			return "%s now knows %s too" % [u.name, thing.name]
	var to: int = _destination(p, thing.place, aim)
	if to == -1:
		return ""
	if p.target == "self":
		var twin := add_person(s.name + "'s double", to)
		people[twin].double_of = s.id
		_for_a_while(people[twin], "level", 0.5, minutes, 0.0)
		return "a double of %s stands in the %s" % [thing.name, places[to].name]
	var there: Dictionary = places[to][_field(p.target)]
	var level := minf(s.level, push * 1.5)
	if there.level >= level:
		return ""
	there.level = level
	if s.has("cause"):
		there.cause = s.cause
	return "the %s now has the same %s" % [places[to].name, p.target]


# --- choosing targets, limits, costs, flaws ---

func _find(p: Dictionary, u: Dictionary, at: int) -> Array:
	var found: Array = []
	match p.target:
		"self":
			found.append(_thing("person %d" % u.id, u.name, u, u.at, u.id))
			if p.shape == "aura":
				for o: Dictionary in _others_at(u, u.at):
					found.append(_thing("person %d" % o.id, o.name, o, o.at, o.id))
		"people":
			for o: Dictionary in _others_at(u, at):
				found.append(_thing("person %d" % o.id, o.name, o, o.at, o.id))
		"memory":
			for o: Dictionary in _others_at(u, at):
				if not o.beliefs.is_empty():
					var i: int = o.beliefs.size() - 1
					found.append(_thing("memory %d.%d" % [o.id, i], "%s's memory" % o.name, o.beliefs[i], o.at, o.id))
		"metal":
			for it: Dictionary in items:
				var where: int = it.place if it.holder == -1 else people[it.holder].at
				if where == at and it.material in PowerParts.data().metals and it.power.is_empty():
					found.append(_thing("item %d" % it.id, "the " + str(it.kind), it, at, -1))
		_:
			var field := _field(p.target)
			found.append(_thing("place %d %s" % [at, field], "the %s %s" % [places[at].name,
					{"fire": "fire", "dark": "darkness", "grid": "current"}[field]], places[at][field], at, -1))
	var many: bool = PowerParts.data().shapes[p.shape].many
	if p.verb == "heal":
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.slots.level < b.slots.level)
	elif p.target == "memory":
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.slots.level > b.slots.level)
	return found.slice(0, int(PowerParts.rank_info(p.rank).max_targets) if many else 1)


func _why_not(p: Dictionary, u: Dictionary, at: int) -> String:
	if u.dead or u.level <= DOWN:
		return "they cannot stand"
	if u.double_of != -1:
		return "a double has no powers"
	if p.item != -1 and items[p.item].holder != u.id:
		return "they no longer hold the object it comes from"
	if p.item != -1 and not item_works(items[p.item]):
		return "the object it comes from is broken"
	var reach := int(PowerParts.data().shapes[p.shape].reach[p.rank]) + (1 if p.verb == "sense" else 0)
	var steps := distance(u.at, at)
	if steps == -1:
		return "the way is blocked"
	if steps > reach:
		return "it is too far away"
	return _cannot_pay(p, u)


func _price(p: Dictionary) -> float:
	return float(PowerParts.rank_info(p.rank).cost) * float(PowerParts.data().shapes[p.shape].cost)


func _cannot_pay(p: Dictionary, u: Dictionary) -> String:
	var price := _price(p)
	match p.cost:
		"tires":
			return "they are exhausted" if u.energy < price * 100.0 else ""
		"overheats":
			return "it is still too hot" if u.cool < price else ""
		"needs_fuel":
			return "the fuel has run out" if u.fuel < price else ""
		"hurts_user":
			return "their body cannot take it" if u.level - price * 0.75 <= DOWN else ""
		"forgets":
			return "they have no memory left to give" if u.beliefs.size() < p.rank else ""
	return ""


func _pay(p: Dictionary, u: Dictionary) -> void:
	var price := _price(p)
	match p.cost:
		"tires":
			u.energy -= price * 100.0
		"overheats":
			u.cool -= price
		"needs_fuel":
			u.fuel -= price
		"hurts_user":
			_hurt(u, price * 0.75)
		"forgets":
			for i in p.rank:
				u.beliefs.pop_front()


func _active_flaw(p: Dictionary, u: Dictionary) -> Dictionary:
	for flaw: Dictionary in p.flaws:
		var hit := false
		match flaw.kind:
			"weak_material":
				hit = items.any(func(it: Dictionary) -> bool:
					var where: int = it.place if it.holder == -1 else people[it.holder].at
					return where == u.at and it.material == flaw.material and it.power.is_empty())
			"needs_sight":
				hit = darkness(places[u.at]) >= HIDES
			"fails_angry":
				hit = u.anger >= 0.7
			"needs_hands":
				hit = u.bound
			"fails_hurt":
				hit = u.level < 0.5
			"fails_crowd":
				hit = _others_at(u, u.at).size() > 5
		if hit:
			return flaw
	return {}


## Same power on the same thing within a day gets weaker each time.
func _tired_of(p: Dictionary, user: int, thing: Dictionary) -> float:
	var limits: Dictionary = PowerParts.data().limits
	var key := "%d %s.%s %s" % [user, p.verb, p.target, thing.key]
	var recent: Array = _uses.get(key, []).filter(func(t: int) -> bool: return now - t < int(limits.repeat_minutes))
	var factor := pow(float(limits.repeat_factor), recent.size())
	recent.append(now)
	_uses[key] = recent
	return factor


## Stand-in for the city's own sight and hearing. A power only says how visible and loud it is.
func _witness(p: Dictionary, u: Dictionary, at: int, ev: Dictionary) -> void:
	var glows: bool = PowerParts.data().look.effects[p.look.effect].glows
	for o: Dictionary in people:
		if o.id == u.id or o.level <= DOWN or o.double_of != -1 or o.at not in [u.at, at]:
			continue
		if darkness(places[o.at]) >= HIDES and not glows:
			continue
		ev.seen.append(o.id)
		if o.at == u.at:
			var b := add_belief(o.id, ev.id, seen_as(u, u.at), 0.8)
			if not ev.d.flaw.is_empty():
				b.fact = {"flaw": ev.d.flaw}


func _destination(p: Dictionary, from: int, aim: Dictionary) -> int:
	var to: int = aim.get("to", -1)
	if to == -1 or to == from:
		return -1
	var steps := distance(from, to, p.target == "self")
	return to if steps != -1 and steps <= int(PowerParts.rank_info(p.rank).travel) else -1


func _others_at(u: Dictionary, at: int) -> Array:
	return people.filter(func(o: Dictionary) -> bool: return o.at == at and o.id != u.id and not o.dead and o.double_of == -1)


func _thing(key: String, name: String, slots: Dictionary, place: int, owner: int) -> Dictionary:
	return {"key": key, "name": name, "slots": slots, "place": place, "owner": owner}


func _field(target: String) -> String:
	return {"fire": "fire", "shadows": "dark", "electricity": "grid"}[target]


func _slots(level: float) -> Dictionary:
	return {"level": level, "guard": 0.0, "controller": -1, "form": ""}


func _soften(person: Dictionary, amount: float) -> float:
	return amount * 0.5 if person.form == "hardened" else amount


func _blow(person: Dictionary, amount: float) -> float:
	return _soften(person, maxf(0.0, amount - person.guard))


func _hurt(person: Dictionary, amount: float) -> void:
	person.level = maxf(0.0, person.level - amount)


func _for_a_while(slots: Dictionary, key: String, value: Variant, minutes: float, back: Variant = null) -> void:
	var before: Variant = slots[key] if back == null else back
	for t: Dictionary in _timers:
		if is_same(t.slots, slots) and t.key == key:
			before = t.back
			_timers.erase(t)
			break
	slots[key] = value
	_timers.append({"until": now + minutes, "slots": slots, "key": key, "back": before})
