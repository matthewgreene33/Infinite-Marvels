class_name CityPowers
extends RefCounted
## Powers for the real city. Each one changes fields the city already uses, so the rest of the
## simulation reacts without knowing powers exist. See city/HOW_TO_CONNECT.md.
##
## All state sits in `state`, which holds only numbers, strings, lists and dictionaries,
## so the city can save it as it is.

const TICKS_PER_MINUTE := 12
const DOWN := 90.0
## Every event kind this module logs. The city's story text calls tell() for these.
const KINDS := ["masks_meet", "confides", "power", "fire_out", "awakened", "teamed_up", "stronger",
		"told_of_mask", "called_hero", "hero_no_more",
		"bought_gear", "built_gear", "gear_empty", "gear_broke", "took_gear", "patched_up",
		"turned", "acts_wrong", "came_to", "power_grew", "healed_fast", "gift",
		"got_free", "power_back", "sees_again", "hears_again", "seen_again", "poison_out", "strong_again", "uses_power",
		"way_clear", "lent_over", "faded", "came_down",
		"well_again", "luck_turns", "mishap", "caught_it", "came_back", "has_power", "second_power", "power_surge", "set_down", "warned", "police_ready"]

var link: CityLink
var state := {"powers": [], "held": {}, "heat": {}, "timers": [], "uses": {}, "roles": {}, "read_to": 0,
		"strong": {}, "traces": {}, "turns": {"strain": {}, "holds": {}}, "teams": [], "names": {}, "known": {}, "fast": {}, "burning": {}, "up": {},
		"stuck": {}, "poison": {}, "blind": {}, "deaf": {}, "unseen": {}, "away": {}, "weak": {},
		"zones": [], "shapes": {}, "shocked": {}, "climbing": {}, "barriers": [], "hasted": {}, "lent": {}, "made": {}, "expects": {},
		"ill": {}, "immune": {}, "felt": {}, "carried": {}, "cursed": {}, "banished": {}, "folded": {}, "adapted": {}, "taught": {}}


func _init(city: CityLink) -> void:
	link = city


# --- giving and finding powers ---

## A power that works on today's city. rng is the city's own generator.
static func make_starter(rng: RandomNumberGenerator, fixed: Dictionary = {}) -> Dictionary:
	var starter: Dictionary = PowerParts.data().starter
	for attempt in 2000:
		var cell: PackedStringArray = str(PowerParts.pick(rng, starter.cells)).split(".")
		var want := {"verb": cell[0], "target": cell[1], "shape": PowerParts.pick(rng, starter.shapes),
				"cost": PowerParts.pick(rng, starter.costs), "rank": 1 if rng.randf() < 0.8 else 2}
		want.merge(fixed, true)
		var p := {"source": want.get("source", PowerParts.pick_weighted(rng, PowerParts.data().sources)),
				"verb": want.verb, "target": want.target, "shape": want.shape, "cost": want.cost,
				"flaws": [{"kind": PowerParts.pick(rng, starter.flaws)}], "rank": int(want.rank), "practice": 0,
				"look": PowerGenerator._make_look(rng), "item": -1, "parent": -1}
		if problems(p).is_empty():
			return p
	push_error("No starter power fits %s" % [fixed])
	return {}


static func problems(p: Dictionary) -> Array[String]:
	var starter: Dictionary = PowerParts.data().starter
	var out := PowerGenerator.problems(p)
	if p.verb + "." + p.target not in starter.cells:
		out.append("%s %s has nothing to act on in the city yet" % [p.verb, p.target])
	if p.shape not in starter.shapes or p.cost not in starter.costs or p.rank > int(starter.max_rank):
		out.append("not in the starter set")
	for flaw: Dictionary in p.flaws:
		if flaw.kind not in starter.flaws:
			out.append("the city cannot check %s yet" % flaw.kind)
	return out


## Returns the power's id, or -1 if this person may not hold it.
func give(person: int, power: Dictionary, cause_event: int) -> int:
	var held: Array = powers_of(person).map(func(id: int) -> Dictionary: return state.powers[id])
	if not problems(power).is_empty() or not PowerGenerator.can_add(held, power):
		return -1
	var p := power.duplicate(true)
	p.id = state.powers.size()
	p.from_event = cause_event
	state.powers.append(p)
	state.held[person] = powers_of(person) + [p.id]
	return p.id


func powers_of(person: int) -> Array:
	return state.held.get(person, [])


## Super strength from the catalog, 0 to 100. Someone whose powers have been lost has none.
func strength_of(person: int) -> float:
	return float(state.get("strong", {}).get(person, 0.0))


## For planners: powers this person holds that suit a job, such as "theft", "escape" or "investigate".
func powers_for(person: int, use: String) -> Array:
	return powers_of(person).filter(func(id: int) -> bool:
		var p: Dictionary = state.powers[id]
		return not p.has("known") and use in PowerParts.cell(p.verb, p.target).uses)


# --- using a power ---

## aim holds what the verb needs: person, item, place or blame (ids).
## An empty string means it can be tried. A flaw is not a reason here: users learn those the hard way.
func why_not(power_id: int, user: int, aim: Dictionary) -> String:
	var p: Dictionary = state.powers[power_id]
	var u: Object = link.world.people[user]
	link.settle(u)
	if power_id not in powers_of(user):
		return "it is not their power"
	if u.injury >= DOWN:
		return "they are down"
	if u.status == "dead":
		return "they are dead"
	if u.status == "jailed":
		return "they are in a cell"
	if p.item != -1 and link.world.items[p.item].holder != user:
		return "they no longer hold the object it comes from"
	var out := _cannot_pay(p, u)
	if out == "" and _targets(p, u, aim).is_empty():
		out = "nothing in reach"
	return out


## Uses the power and returns the event id, or -1 if it could not be tried at all.
## The city is changed first. event.d.changes then lists only what really changed.
func use(power_id: int, user: int, aim: Dictionary, causes: Array = []) -> int:
	if why_not(power_id, user, aim) != "":
		return -1
	var p: Dictionary = state.powers[power_id]
	var u: Object = link.world.people[user]
	var targets := _targets(p, u, aim)
	var start: Vector2i = u.pos
	var place := link.place_at(start)
	var flaw := _active_flaw(p, u)
	_pay(p, u)
	var changes: Array = []
	if flaw.is_empty():
		for t: Dictionary in targets:
			var strength := float(PowerParts.rank_info(p.rank).strength) * float(PowerParts.data().shapes[p.shape].power)
			if p.has("known"):
				strength = KnownPowers.value(p)
			strength *= _tired_of(p, user, t)
			var change := _apply(p, u, t, strength, aim)
			if not change.is_empty():
				changes.append(change)
	var why: Array = causes.duplicate()
	if p.from_event != -1 and p.from_event not in why:
		why.append(p.from_event)
	var glows: bool = PowerParts.data().look.effects[p.look.effect].glows
	var facts := {"power": power_id, "verb": p.verb, "target": p.target, "changes": changes, "flaw": flaw, "known": p.get("known", ""),
			"harmed": changes.filter(func(c: Dictionary) -> bool: return c.get("injury", 0.0) > 0.0 and c.person != aim.get("person", -1)).map(func(c: Dictionary) -> int: return c.person),
			"trace": PowerParts.data().costs[p.cost].trace,
			"fx": _fx(p, start, u, targets)}
	if p.has("known") and not changes.is_empty():
		facts.look = KnownPowers.look(p.known, p.strength, p.effect, start, _changed_at(changes, targets, user))
	var quiet: bool = p.look.sound == "total silence"
	var ev := link.log_event("power", [user], place, why, facts, 0.95 if glows else 0.6, 0.05 if quiet else 0.4)
	for change: Dictionary in changes:
		if change.has("item"):
			link.world.items[change.item].history.append(ev)
		if change.get("injury", 0.0) > 0.0:
			link.struck(link.world.people[change.person], u, ev)
		if change.has("belief_of"):
			for b: Dictionary in link.world.people[change.belief_of].beliefs:
				if b.ev == change.ev and _about_a_crime(b):
					b.rec_ev = ev
	if p.cost == "hurts_user" and "hurt_ev" in u:
		u.hurt_ev = ev
	state.traces[user] = {"text": facts.trace, "ev": ev, "until": link.now() + int(PowerParts.data().starter.trace_minutes) * TICKS_PER_MINUTE}
	for change: Dictionary in changes:
		if change.has("sky"):
			link.world.sky.ev = ev
		if change.has("asleep"):
			link.fell_asleep(link.world.people[change.person], maxi(1, roundi(change.minutes * TICKS_PER_MINUTE)), ev)
	if not changes.is_empty() and p.has("known"):
		link.world.habits.known.practise(user, ev)
	elif not changes.is_empty():
		if p.rank >= int(PowerParts.data().starter.max_rank):
			p.practice += 1  # the city cannot check what a higher rank needs yet
		elif PowerGenerator.practise(link.world.rng, p, 1):
			link.log_event("power_grew", [user], place, [ev], {"power": power_id, "rank": p.rank}, 0.0, 0.0)
	return ev


## Call once per tick. Ends borrowed effects and cools overheated users.
func tick() -> void:
	var t := link.now()
	if state.powers.is_empty():
		return
	for i in range(state.timers.size() - 1, -1, -1):
		var timer: Dictionary = state.timers[i]
		if timer.until <= t:
			_thing(timer.list, timer.id).set(timer.key, timer.back)
			state.timers.remove_at(i)
	if t % (TICKS_PER_MINUTE * 6) == 0:
		for person: int in state.heat:
			state.heat[person] = maxf(0.0, state.heat[person] - 0.01)


## What anyone can see on a person for a day after they used a power: {text, ev}, or {} if nothing.
## A clue to who is behind a mask.
func trace_on(person: int) -> Dictionary:
	var t: Dictionary = state.traces.get(person, {})
	return {} if t.is_empty() or t.until <= link.now() else t


## One sentence made only from what the event recorded.
func tell(event_id: int) -> String:
	var ev: Dictionary = link.world.events[event_id]
	var name := _first(link.world.people[ev.who[0]])
	var place: String = link.world.places[ev.place].name if ev.place >= 0 else "the street"
	var other := _first(link.world.people[ev.who[1]]) if ev.who.size() > 1 else ""
	if ev.kind in ["uses_power", "way_clear", "lent_over", "faded", "warned", "police_ready"]:
		return LifeTricks.tell(ev, name, other, ("the street" if ev.d.target < 0 else str(link.world.places[ev.d.target].name)) if ev.d.has("target") else (place if ev.kind != "uses_power" else ""))
	if ev.kind in DeepTricks.KINDS:
		return DeepTricks.tell(ev, name, other, place, "")
	if ev.kind == "came_down":
		return Flying.tell(ev, name, other)
	if ev.kind in FightTricks.KINDS or ev.kind == "fight_move" and ev.d.what in FightTricks.MOVES:
		return FightTricks.tell(ev, name, other)
	if ev.kind == "fight_move" or ev.kind == "blow" and "fly" in ev.d.get("power", []):
		return Flying.tell(ev, name, other)
	if ev.kind == "smashed" or ev.kind == "blow" and ev.d.move in ["power", "strike"]:
		return FightPowers.tell(ev, name, other, place)
	if ev.kind == "blow" or ev.kind in HeroGear.KINDS:
		return HeroGear.tell(ev, name, other, place)
	if ev.kind in HeroNames.KINDS:
		return HeroNames.tell(ev, name, other)
	if ev.kind in SideTurns.KINDS:
		return SideTurns.tell(ev, name, other)
	match ev.kind:
		"gift":
			return "From above, %s is %sgiven %s." % [name, "also " if ev.d.has("beside") else "", KnownPowers.words(ev.d)]
		"second_power":
			var had: String = _and(ev.d.had.map(func(id: String) -> String: return KnownPowers.name_of(id)))
			return "%s%s now has %s%s." % [_shaken_by(ev), name if ev.d.source != "power_shock" else _he(link.world.people[ev.who[0]]), KnownPowers.words(ev.d), "" if had == "" else ", beside " + had] \
					if link.world.people[ev.who[0]].pro != 2 or ev.d.source != "power_shock" else "%sthey now have %s%s." % [_shaken_by(ev), KnownPowers.words(ev.d), "" if had == "" else ", beside " + had]
		"power_surge":
			return "%s%s is suddenly stronger: from %d to %d out of 100%s." % [_shaken_by(ev), KnownPowers.name_of(ev.d.known) if ev.d.source == "power_shock" else "%s's %s" % [name, KnownPowers.name_of(ev.d.known)],
					ev.d.from, ev.d.strength, "" if ev.d.uses.is_empty() else ", with " + _and(ev.d.uses)]
		"fire_out":
			var how: String = "%s drops and rolls until" % name if ev.d.get("rolled", false) else "At last"
			if ev.d.get("quenched", false):
				var by_who: int = ev.d.get("quencher", -1)
				if by_who == ev.who[0]: return "%s's own power puts out the flames on their clothes." % name
				return "%s puts out the flames on %s's clothes with a power." % [link.world.people[by_who].name, name]
			return "%s the flames on %s clothes are out%s." % [how, _his(link.world.people[ev.who[0]]) if ev.d.get("rolled", false) else name + "'s", ", and the rain helps" if ev.d.rain else ""]
		"healed_fast":
			return "%s's wounds have closed far too fast. That is %s." % [name, KnownPowers.name_of(ev.d.known)]
		"power_grew" when ev.d.has("known"):
			return "%s keeps using it and learns something new: %s." % [name, KnownPowers.words(ev.d)]
		"power_grew":
			return "%s's power is stronger than it was." % name
		"stronger":
			return "%s has also become far stronger than anyone should be: %d on a scale to 100." % [name, ev.d.strength]
		"masks_meet":
			return "%s and %s cross paths with their faces covered, and end the night knowing each other's names." % [name, other]
		"confides":
			return "%s tells %s what they can do. %s can do something too." % [name, other, other]
		"teamed_up":
			return "%s and %s %s. %s" % [name, other, "were both there for the accident" if ev.d.shared else "know about each other now",
					("They decide to look out for the block together." if ev.d.side == "heroes" else "They decide there is money in it.") if ev.d.size == 2 else "The team is now %d." % ev.d.size]
	if ev.kind == "has_power":
		var one_of_them: bool = link.world.people[ev.who[0]].pro == 2
		return "%s has had %s for years: %s. %s %s.%s" % [name, "powers" if ev.d.has("more") else "a power", _and([KnownPowers.words(ev.d)] + ev.d.get("more", []).map(func(d: Dictionary) -> String: return KnownPowers.words(d))), _he(link.world.people[ev.who[0]]).capitalize(), {
				"carry_on": "just live with it" if one_of_them else "just lives with it",
				"protect": "want to use it for other people" if one_of_them else "wants to use it for other people",
				"revenge": "know who deserves it" if one_of_them else "knows who deserves it",
				"profit": "think there is money in it" if one_of_them else "thinks there is money in it",
				"rule": "want to run this town with it" if one_of_them else "wants to run this town with it"}[ev.d.choice], _coat(ev)]
	if ev.kind == "awakened":
		var who: Object = link.world.people[ev.who[0]]
		var known: String = ev.d.get("known", "")
		var can: String = "" if known != "" else str(PowerParts.data().short[ev.d.verb + "." + ev.d.target]).replace("%s", _his(who))
		var one: bool = who.pro != 2
		var finds: String = "%s can %s" % [_he(who), can] if known == "" else "%s %s %s" % [_he(who), "has" if one else "have", KnownPowers.words(ev.d)]
		if ev.d.has("more"):
			finds += ", and with it " + _and(ev.d.more.map(func(d: Dictionary) -> String: return KnownPowers.words(d)))
		return "%s finds out %s. %s %s.%s" % [name, finds, _he(who).capitalize(), {
				"carry_on": "tells nobody and goes back to normal life" if one else "tell nobody and go back to normal life",
				"protect": "wants to use it for other people" if one else "want to use it for other people",
				"revenge": "already knows who deserves it" if one else "already know who deserves it",
				"profit": "thinks about money" if one else "think about money",
				"rule": "thinks about how far it could go" if one else "think about how far it could go"}[ev.d.choice], _coat(ev)]
	if not ev.d.flaw.is_empty():
		return "%s reaches for a power and it fails: %s." % [name, PowerGenerator.flaw_text(ev.d.flaw)]
	if ev.d.changes.is_empty():
		return "%s tries a power and nothing happens." % name
	var says: Array = ev.d.changes.slice(0, 2).map(func(c: Dictionary) -> String: return c.says)
	var more: int = ev.d.changes.size() - says.size()
	var by: String = "" if ev.d.get("known", "") == "" else " uses %s," % KnownPowers.name_of(ev.d.known)
	return "%s%s %s%s." % [name, by, " and ".join(says), " and does the same to %d more" % more if more > 0 else ""]


func _coat(ev: Dictionary) -> String:
	if not ev.d.has("coat"):
		return ""
	var who: Object = link.world.people[ev.who[0]]
	return " At night %s %s %s %s coat and %s %s face." % [_he(who), "wear" if who.pro == 2 else "wears", "an" if ev.d.coat[0] in "aeiou" else "a", ev.d.coat, "cover" if who.pro == 2 else "covers", _his(who)]


## The tiles of the people, items and places that really changed. Empty if only the user did.
func _changed_at(changes: Array, targets: Array, user: int) -> Array:
	var out: Array = []
	for change: Dictionary in changes:
		var at := Vector2i(-1, -1)
		if change.get("person", user) != user:
			at = link.world.people[change.person].pos
		elif change.has("place"):
			at = link.world.places[change.place].front
		elif change.get("from_person", -1) >= 0:
			at = link.world.people[change.from_person].pos
		elif change.has("person") and change.has("to"):
			at = link.arrival_tile(change.to)
		elif change.has("looks_like"):
			at = link.world.people[change.looks_like].pos
		if at.x >= 0:
			out.append([at.x, at.y])
	return out


func _list(ids: Array) -> String:
	var names: Array = ids.map(func(id: int) -> String: return _first(link.world.people[id]))
	if names.size() == 1:
		return names[0]
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


# --- the starter set ---

func _apply(p: Dictionary, u: Object, t: Dictionary, strength: float, aim: Dictionary) -> Dictionary:
	var minutes: float = int(PowerParts.rank_info(p.rank).minutes)
	var harm := strength * 60.0
	if p.has("known"):
		minutes = strength  # these effects are counted in minutes
		harm = strength * 100.0  # and these in shares of a person's health
	match p.verb + "." + p.target:
		"move.self":
			var before: Vector2i = u.pos
			link.put_at(u, aim.place)
			return {"person": u.id, "from": [before.x, before.y], "to": aim.place,
					"says": "vanishes and stands inside %s" % link.world.places[aim.place].name}
		"move.metal":
			var it: Dictionary = link.world.items[t.id]
			var from: int = it.holder
			it.holder = u.id
			it.place = -1
			link.lost_item(from, it.id)
			return {"item": it.id, "from_person": from, "says": ("gets the %s into %s own hand" if p.get("effect", "") == "disarm" else "pulls the %s through the air into %s hand") % [it.kind, _his(u)]}
		"break.people":
			var o: Object = link.world.people[t.id]
			var before: float = o.injury
			o.injury = minf(DOWN, o.injury + harm)
			if o.injury == before:
				return {}
			return {"person": o.id, "injury": o.injury - before, "says": "strikes %s%s" % [_first(o), " to the ground" if o.injury >= DOWN else ""]}
		"break.metal":
			var pl: Object = link.world.places[t.id]
			if pl.forced:
				return {}
			pl.forced = true
			return {"place": pl.id, "says": {"tunnel": "digs a way into %s", "change_thing": "turns the lock at %s into sand"}.get(p.get("effect", ""), "breaks the lock at %s") % pl.name}
		"break.electricity":
			var pl: Object = link.world.places[t.id]
			if not pl.alarm:
				return {}
			_borrow("places", pl.id, "alarm", false, minutes)
			return {"place": pl.id, "says": "kills the alarm at %s for %s" % [pl.name, _time(minutes)]}
		"heal.self", "heal.people":
			var o: Object = link.world.people[t.id]
			if o.injury <= 0.0:
				return {}
			var before: float = o.injury
			o.injury = maxf(0.0, o.injury - harm)
			return {"person": o.id, "injury": o.injury - before, "says": "%s %s wounds" % ["closes" if o.injury <= 0.0 else "eases", _his(u) + " own" if o.id == u.id else _first(o) + "'s"]}
		"control.people":
			var o: Object = link.world.people[t.id]
			var grip: float = p.strength / 100.0 if p.has("known") else strength
			if state.turns.holds.has(o.id) or grip <= (o.nerve + o.sharp) * 0.35:
				return {}
			var role: Dictionary = state.roles.get(o.id, {})
			var hold := {"by": u.id, "ev": -1, "until": link.now() + (int(strength * TICKS_PER_MINUTE) if p.has("known") else int(PowerParts.data().turns.hold_days[p.rank]) * 1440 * TICKS_PER_MINUTE), "injury": o.injury,
					"was": {"honesty": o.honesty, "greed": o.greed}, "choice": role.get("choice", ""), "signs": [], "asked": {}}
			state.turns.holds[o.id] = hold
			o.honesty = 0.05
			o.greed = 0.9
			o.rel[u.id] = maxf(o.rel.get(u.id, 0.0), 80.0)
			u.rel[o.id] = maxf(u.rel.get(o.id, 0.0), 80.0)
			if not role.is_empty():
				role.choice = "profit"
			return {"person": o.id, "held": true, "says": "takes hold of %s's mind" % _first(o)}
		"lull.people":
			var o: Object = link.world.people[t.id]
			if not link.can_fall_asleep(o):
				return {}
			return {"person": o.id, "asleep": true, "minutes": minutes, "says": "puts %s to sleep for %s" % [_first(o), _time(minutes)]}
		"calm.people":
			var o: Object = link.world.people[t.id]
			var hot: Array = o.grudges.filter(func(g: Dictionary) -> bool: return not g.done and g.heat > 0.3)
			if hot.is_empty():
				return {}
			for g: Dictionary in hot:
				g.heat = 0.0
				g.done = true
			return {"person": o.id, "calmed": hot.size(), "says": "calms %s, who lets go of a grudge" % _first(o)}
		"cloud.sky":
			var kind: String = p.effect
			if link.world.sky.kind == kind:
				return {}
			var was: String = link.world.sky.kind
			link.world.sky = {"kind": kind, "until": link.now() + roundi((30.0 + 0.6 * p.strength) * TICKS_PER_MINUTE), "ev": -1, "sent": true}
			if kind == "storm":
				for pl: Object in link.world.places:  # the lightning takes the power out
					if pl.alarm and _gap(u.pos, pl.front) <= strength * KnownPowers.TILES_PER_STREET:
						_borrow("places", pl.id, "alarm", false, 30.0 + 0.6 * p.strength)
			return {"sky": kind, "was": was, "says": {"fog": "brings fog down over the block", "rain": "makes it rain over the block", "storm": "calls a storm down on the block"}[kind]}
		"copy.people":
			var o: Object = link.world.people[t.id]
			for key: String in ["height", "build", "coat"]:
				_borrow("people", u.id, key, link.coat_of(o) if key == "coat" else o.get(key), minutes)
			state.shapes[u.id] = {"as": o.id, "until": link.now() + maxi(1, roundi(minutes * TICKS_PER_MINUTE))}  # face, skin and hair too
			return {"person": u.id, "looks_like": o.id, "says": "takes on the look of %s for %s" % [_first(o), _time(minutes)]}
	return _apply_to_memory(p, u, t, strength, aim)


## A person's beliefs are their memories, so changing one changes what they can tell the police.
func _apply_to_memory(p: Dictionary, u: Object, t: Dictionary, strength: float, aim: Dictionary) -> Dictionary:
	var o: Object = link.world.people[t.id]
	var b: Dictionary = o.beliefs[t.belief]
	match p.verb:
		"break":
			var before: float = b.sure
			b.sure = maxf(0.0, b.sure - strength)
			if b.sure < 0.1:
				o.beliefs.erase(b)
				return {"person": o.id, "ev": b.ev, "says": "wipes what %s remembers" % _first(o)}
			return {"person": o.id, "ev": b.ev, "sure": b.sure - before, "says": "blurs what %s remembers" % _first(o)}
		"change":
			var blame: int = aim.get("blame", -1)
			if blame == -1 or blame == b.who or blame == o.id:
				return {}
			b.who = blame
			b.sure = maxf(b.sure, strength)
			b.wants_tip = o.honesty > 0.45
			return {"person": o.id, "belief_of": o.id, "ev": b.ev, "blames": blame, "says": "twists a memory, and now %s blames %s" % [_first(o), _first(link.world.people[blame])]}
		"copy", "sense":
			if u.beliefs.any(func(mine: Dictionary) -> bool: return mine.ev == b.ev and mine.who == b.who):
				return {}
			var mine := b.duplicate(true)
			for key: String in ["given", "called", "rec_ev"]:
				mine.erase(key)
			mine.sure = minf(b.sure, strength if p.verb == "sense" else 1.0) if not p.has("known") else b.sure * (0.5 + p.strength / 200.0)
			mine.source = "told"
			mine.near = 0
			mine.wants_tip = b.who != -1 and u.honesty > 0.45
			u.beliefs.append(mine)
			return {"person": o.id, "belief_of": u.id, "ev": b.ev, "says": "%s %s's memory and %s" % ["copies" if p.verb == "copy" else "reads", _first(o),
					"finds no face in it" if b.who == -1 else "finds %s in it" % _first(link.world.people[b.who])]}
	return {}


# --- reach, costs, flaws ---

func _targets(p: Dictionary, u: Object, aim: Dictionary) -> Array:
	var ranges: Dictionary = PowerParts.data().starter.range_tiles
	var reach := int(ranges[p.shape][p.rank])
	var out: Array = []
	var far := int(ranges.travel[p.rank])
	if p.has("known") and KnownPowers.reach(p) >= 0:
		reach = KnownPowers.reach(p)
		far = reach
	match p.target:
		"sky":
			return [{"kind": "sky", "id": 0}]
		"self":
			if p.verb != "move":
				return [{"kind": "person", "id": u.id}]
			if aim.has("place") and _gap(u.pos, link.arrival_tile(aim.place)) <= far:
				out.append({"kind": "person", "id": u.id})
		"people", "memory":
			for o: Object in _people_for(p, u, aim, reach):
				if p.target == "people":
					out.append({"kind": "person", "id": o.id})
					continue
				var i := _belief_index(o, aim.get("ev", -1))
				if i != -1:
					out.append({"kind": "memory", "id": o.id, "belief": i})
		"metal":
			if p.verb == "break":
				if aim.has("place") and _gap(u.pos, link.world.places[aim.place].front) <= reach:
					out.append({"kind": "place", "id": aim.place})
			elif aim.has("item"):
				var it: Dictionary = link.world.items[aim.item]
				if it.holder != u.id and it.holder != -1 and _reaches(p, u.pos, link.world.people[it.holder].pos, reach):
					out.append({"kind": "item", "id": it.id})
				elif it.holder == -1 and it.place == link.place_at(u.pos):
					out.append({"kind": "item", "id": it.id})
		"electricity":
			if aim.has("place") and (link.place_at(u.pos) == aim.place or _gap(u.pos, link.world.places[aim.place].front) <= reach):
				out.append({"kind": "place", "id": aim.place})
	return out


func _people_for(p: Dictionary, u: Object, aim: Dictionary, reach: int) -> Array:
	var max_targets := int(PowerParts.rank_info(p.rank).max_targets) if p.shape == "aura" else 1
	if p.has("known") and p.shape == "aura":
		max_targets = int(KnownPowers.value(p))
	if p.verb in ["copy", "control"] and p.target == "people":
		max_targets = 1  # one face to wear, one mind to hold
	var found: Array = link.world.people.filter(func(o: Object) -> bool:
		if o.id == u.id or o.status == "dead" or o.id in aim.get("spare", []) or (p.shape != "aura" and o.id != aim.get("person", -1)):
			return false
		return _reaches(p, u.pos, o.pos, reach))
	found.sort_custom(func(a: Object, b: Object) -> bool:
		var ga := _gap(u.pos, a.pos)
		var gb := _gap(u.pos, b.pos)
		return a.id < b.id if ga == gb else ga < gb)
	return found.slice(0, max_targets)


func _reaches(_p: Dictionary, from: Vector2i, to: Vector2i, reach: int) -> bool:
	return _gap(from, to) <= reach and link.can_see(from, to)


func _belief_index(o: Object, ev: int) -> int:
	var best := -1
	for i in o.beliefs.size():
		if not _about_a_crime(o.beliefs[i]) or (ev != -1 and o.beliefs[i].ev != ev):
			continue
		if best == -1 or o.beliefs[i].sure > o.beliefs[best].sure:
			best = i
	return best


## Beliefs about who is under a mask have crime -1. Powers leave those alone for now.
func _about_a_crime(b: Dictionary) -> bool:
	return b.crime is not int or b.crime >= 0


func _price(p: Dictionary) -> float:
	if p.has("known"):
		return EffectWorld.effort(p.strength) * 2.0  # every point makes it a little easier
	return float(PowerParts.rank_info(p.rank).cost) * float(PowerParts.data().shapes[p.shape].cost)


func _cannot_pay(p: Dictionary, u: Object) -> String:
	var price := _price(p)
	match p.cost:
		"tires":
			return "they are exhausted" if u.energy < price * 100.0 else ""
		"overheats":
			return "it is still too hot" if state.heat.get(u.id, 0.0) + price > 1.0 else ""
		"hurts_user":
			return "their body cannot take it" if u.injury + price * 70.0 >= DOWN else ""
		"forgets":
			return "they have no memory left to give" if u.beliefs.is_empty() else ""
	return ""


func _pay(p: Dictionary, u: Object) -> void:
	var price := _price(p)
	match p.cost:
		"tires":
			u.energy -= price * 100.0
		"overheats":
			state.heat[u.id] = state.heat.get(u.id, 0.0) + price
		"hurts_user":
			u.injury += price * 70.0
		"forgets":
			u.beliefs.pop_front()


func _active_flaw(p: Dictionary, u: Object) -> Dictionary:
	var near: Array = link.world.people.filter(func(o: Object) -> bool:
		return o.id != u.id and _gap(o.pos, u.pos) <= 8 and link.can_see(u.pos, o.pos))
	for flaw: Dictionary in p.flaws:
		var hit := false
		match flaw.kind:
			"fails_hurt":
				hit = u.injury > 45.0
			"fails_crowd":
				hit = near.size() > 5
			"needs_hands":
				hit = u.status == "held"
			"fails_angry":  # someone they hold a live grudge against is in sight
				hit = u.temper >= 0.4 and near.any(func(o: Object) -> bool:
					return u.grudges.any(func(g: Dictionary) -> bool: return g.who == o.id and not g.done))
		if hit:
			return flaw
	return {}


func _tired_of(p: Dictionary, user: int, t: Dictionary) -> float:
	var limits: Dictionary = PowerParts.data().limits
	var key := "%d:%d:%s:%d" % [user, p.id, t.kind, t.id]
	var recent: Array = state.uses.get(key, []).filter(func(at: int) -> bool:
		return link.now() - at < int(limits.repeat_minutes) * TICKS_PER_MINUTE)
	var factor := pow(float(limits.repeat_factor), recent.size())
	recent.append(link.now())
	state.uses[key] = recent
	return factor


## Sets a field for a while. Saved by list, id and field name, never by reference.
func _borrow(list: String, id: int, key: String, value: Variant, minutes: float) -> void:
	var thing: Object = _thing(list, id)
	var back: Variant = thing.get(key)
	for timer: Dictionary in state.timers:
		if timer.list == list and timer.id == id and timer.key == key:
			back = timer.back
			state.timers.erase(timer)
			break
	thing.set(key, value)
	state.timers.append({"until": link.now() + maxi(1, roundi(minutes * TICKS_PER_MINUTE)), "list": list, "id": id, "key": key, "back": back})


func _thing(list: String, id: int) -> Object:
	return link.world.get(list)[id]


func _gap(a: Vector2i, b: Vector2i) -> int:
	var map: Variant = link.world.get("map")
	if map is Object and map.has_method("apart"):  # a city with upper floors
		return ceili(map.apart(a, b))
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## What the 3D view needs to draw this use. Tiles, not metres. See view/power_fx.gd.
func _fx(p: Dictionary, start: Vector2i, u: Object, targets: Array) -> Dictionary:
	var ends: Array = []
	for t: Dictionary in targets:
		var at: Vector2i = u.pos
		match t.kind:
			"person", "memory":
				at = link.world.people[t.id].pos if p.verb != "copy" or t.kind == "memory" else u.pos  # a new shape shows on the one who changes
			"place":
				at = link.world.places[t.id].front
		ends.append([at.x, at.y])
	return {"color": PowerParts.data().hex[p.look.color], "effect": p.look.effect, "shape": p.shape, "verb": "change" if p.verb in ["lull", "calm", "cloud"] else p.verb,
			"rank": p.rank, "from": [start.x, start.y], "to": ends}


## How far, the way people there say it.
static func feet(metres: float) -> String:
	var far := roundi(metres * 3.281)
	return "%d feet" % far if far < 2000 else "%.1f miles" % (far / 5280.0)


## "Leon lives through it, and something in Leon has changed: "
func _shaken_by(ev: Dictionary) -> String:
	if ev.d.source != "power_shock":
		return ""
	return "%s lives through that hit, and it has changed something: " % _first(link.world.people[ev.who[0]])


static func _and(names: Array) -> String:
	return "".join(names) if names.size() < 2 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


static func _time(minutes: float) -> String:
	return "%d seconds" % roundi(minutes * 60.0) if minutes < 1.0 else "%d minute%s" % [roundi(minutes), "" if roundi(minutes) == 1 else "s"]


static func _he(p: Object) -> String:
	return ["she", "he", "they"][p.pro]


static func _his(p: Object) -> String:
	return ["her", "his", "their"][p.pro]


static func _first(p: Object) -> String:
	return str(p.name).get_slice(" ", 0)
