class_name FightTricks
extends RefCounted
## What a power does to somebody in a fight besides hurting or pushing them, and what guards people against it.
## Most of it lasts: somebody who is frozen, blinded or poisoned stays so when the fight is over, and the whole city deals
## with them as they are. All of it is saved, in powers.state.

## Effect -> what it leaves somebody as. They lie or stand where they are and can do nothing. Values are minutes.
const HOLDS := {"bind": "tied up", "paralyze": "unable to move", "freeze": "frozen in place", "petrify": "turned to stone",
		"heavy_other": "too heavy to move", "plants": "held fast by vines", "sleep": "asleep", "empty": "lying there with nobody inside", "carried": "in somebody's arms"}
const DEATH := "death"             # what a power that will not let them die leaves them in
const LOOSEN := ["bind", "freeze", "plants"]    # what a passer-by can help somebody out of
const HARMS := ["wound", "blast", "shock", "scream", "choke", "drain_life", "animals", "move_thing", "stretch", "judge", "pay_in_blood"]    # see harm_of()
const PUSHES := ["blast", "throw", "ignite", "wind"]
const MINDS := ["sleep", "calm", "charm", "panic", "illusion"]    # a strong mind can keep these out
const ON_FOE := ["poison", "blind", "deafen", "charm", "calm", "panic", "illusion", "slow_time", "stop_time", "teleport_other",
		"break_thing", "change_thing", "disarm", "block_power", "take_power", "copy_power", "quake", "anger", "age_other", "shrink_other"] + DeepTricks.ON_FOE
## Put up at the start of a fight, or when it is needed. Everything else in GUARDS is always there.
const RAISED := ["invisible", "shield_self", "heavy_self", "reflect", "shrink_self", "grow_self", "wall", "helper", "double", "read_power"]
const GUARDS := RAISED + ["phase", "luck", "spikes", "strong_mind", "fireproof", "shockproof", "coldproof", "poisonproof", "no_air", "escape", "shield_others", "leap", "climb"]
const MOVES := ["guard_up", "slips_out", "swings_wild", "leaps_off", "climbs_off"]
const KINDS := ["got_free", "power_back", "sees_again", "hears_again", "poison_out", "seen_again", "strong_again"]
const POISON_HOURS := 3.0

var fight: FightPowers
var habits: PowerHabits
var w: Object


func _init(fight_powers: FightPowers) -> void:
	fight = fight_powers
	habits = fight.habits
	w = habits.w


func _state(key: String) -> Dictionary:
	return habits.powers.state[key]


## Everything a shot can carry in a fight.
static func active() -> Array:
	return HOLDS.keys().filter(func(e: String) -> bool: return e not in ["empty", "carried"]) + HARMS + PUSHES + ON_FOE


static func share(minutes: float) -> int:
	return maxi(1, int(minutes * CityPowers.TICKS_PER_MINUTE))


# --- does it get through? ---

## A guard this person has, from 0 to 1 and more. 0 if they have none.
func guard(p: Object, effect: String) -> float:
	return fight._value(p, effect)


## The chance that this effect does nothing to them, whoever sends it.
func keeps_out(p: Object, effect: String) -> float:
	var out := 0.0
	if effect in MINDS:
		out = guard(p, "strong_mind")
	elif effect == "freeze":
		out = guard(p, "coldproof")
	elif effect == "shock":
		out = guard(p, "shockproof")
	elif effect == "poison":
		out = guard(p, "poisonproof")
	elif effect == "ignite":
		out = guard(p, "fireproof")
	elif effect == "choke":
		out = 1.0 if guard(p, "no_air") > 0.0 else 0.0
	elif effect == "deafen" or effect == "scream":
		out = 0.7 if _state("deaf").has(p.id) else 0.0
	return clampf(out, 0.0, 1.0)


## Would this do anything to them now? Nobody wastes a power on nothing.
func useful(f: Dictionary, me: Object, foe: Object, effect: String) -> bool:
	if effect in DeepTricks.ON_FOE + DeepTricks.HARMS:
		return habits.deep.useful(me, foe, effect)
	match effect:
		"break_thing", "change_thing", "disarm":
			return f.tool >= 0 and w.items[f.tool].holder == foe.id or f.arms[foe.id] >= 0
		"blind":
			return not _state("blind").has(foe.id)
		"deafen":
			return not _state("deaf").has(foe.id)
		"anger":
			return _pair_near(f, me, foe).size() == 2
		"age_other", "shrink_other":
			return not _state("weak").has(foe.id)
		"copy_power":
			return not fight._known(foe).is_empty() and not _state("away").has(me.id)
		"block_power", "take_power":
			return not fight._known(foe).is_empty()
		"poison":
			return not _state("poison").has(foe.id)
		"quake":
			return not _walls_near(foe.pos, 5).is_empty() and f.over != "robbery"
		"teleport_other":
			return f.over not in ["arrest"]
	return keeps_out(foe, effect) < 1.0


## Harm in points out of 100, after what guards them against this kind.
## Most values are shares of a person's health. Bites, thrown things and long arms do harm by strength.
func harm_of(effect: String, value: float, foe: Object, strength: float) -> float:
	match effect:
		"animals": return minf(3.0 + value * 0.3, 60.0)
		"move_thing": return 4.0 + 0.3 * strength
		"stretch": return 5.0 + 0.1 * strength
		"judge", "pay_in_blood": return habits.deep.harm_of(effect, value, foe)
	return value * 100.0 * (1.0 - keeps_out(foe, effect)) if effect in HARMS else 0.0


## Everything that is not harm or a push. `ev` is the blow that carried it. Writes into that event what really happened.
func land(f: Dictionary, me: Object, foe: Object, use: Dictionary, ev: int) -> void:
	var d: Dictionary = w.events[ev].d
	var k := KnownPowers.one(fight._known(me), d.get("known", ""))
	d.did_to = []
	for effect: String in use.calls:
		if effect == "pay_in_blood":
			habits.deep.pay_in_blood(me, EffectWorld.value_in(use, effect, k.strength), ev)
		if foe.status == "dead":
			return
		if effect in HARMS and effect not in ["scream", "drain_life"] or effect in PUSHES:
			continue
		if not f.on or not useful(f, me, foe, effect):
			continue
		if w.rng.randf() < keeps_out(foe, effect):
			d.did_to.append("kept_out")
			continue
		var value := EffectWorld.value_in(use, effect, k.strength)
		if HOLDS.has(effect):
			_grip(f, me, foe, effect, value, k, ev)
		else:
			_do(f, me, foe, effect, value, k, ev)
	if "everyone" in use.calls:
		habits.deep.spread(f, me, foe, use, ev)


## One hit does not always hold somebody for good. It costs them a moment, and it adds up.
func _grip(f: Dictionary, me: Object, foe: Object, effect: String, minutes: float, k: Dictionary, ev: int) -> void:
	var d: Dictionary = w.events[ev].d
	var grips: Dictionary = f.get_or_add("grip", {})
	var strong: float = maxf(w.brawl.strength(foe), guard(foe, "escape")) if effect != "sleep" else 0.0
	grips[foe.id] = grips.get(foe.id, 0.0) + (0.35 + 0.0065 * k.strength) * w.rng.randf_range(0.7, 1.3) * (1.0 - strong / 125.0)
	d.did_to.append("grip")
	if grips[foe.id] < 1.0:
		f.wait[foe.id] = maxi(f.wait[foe.id], 1 + int(w.rng.randf() < grips[foe.id]))
		return
	d.did_to[-1] = "hold"
	d.held = effect
	d.minutes = snappedf(minutes, 0.1)
	_state("stuck")[foe.id] = {"kind": effect, "until": w.tick + share(minutes), "by": me.id, "ev": ev, "hard": float(k.strength)}
	w.brawl._end(f, me.id, "held")
	keep_still()


func _do(f: Dictionary, me: Object, foe: Object, effect: String, value: float, k: Dictionary, ev: int) -> void:
	var d: Dictionary = w.events[ev].d
	match effect:
		"poison":
			_state("poison")[foe.id] = {"rate": value * (1.0 - guard(foe, "poisonproof")), "until": w.tick + int(POISON_HOURS * KnownPowers.HOUR), "by": me.id, "ev": ev, "dmg": 0.0}
		"blind":
			_state("blind")[foe.id] = {"until": w.tick + share(value), "ev": ev}
		"deafen":
			_state("deaf")[foe.id] = {"until": w.tick + share(value), "ev": ev}
		"scream":
			d.broke = _shake(f, me, foe, ev, int(value * 6.0) + 1, 4, ["window"])
		"quake":
			d.broke = _shake(f, me, foe, ev, 1 + int(value * 14.0), 5, ["window", "wall"])
		"drain_life":
			var got: float = minf(me.injury, float(d.dmg))
			me.injury -= got
			d.took = int(got)
		"charm", "calm":
			var pull: float = value / 100.0 if effect == "charm" else 0.2 + 0.006 * k.strength
			f.heart[foe.id] -= pull * (1.2 - 0.5 * foe.temper)
			foe.rel[me.id] = minf(100.0, foe.rel.get(me.id, 0.0) + pull * 40.0)
			if f.heart[foe.id] <= 0.0:
				w.brawl._end(f, me.id, "gave_up")
		"panic":
			f.heart[foe.id] -= 0.2 + 0.004 * k.strength
			d.ran = _scare_others(f, me, foe, int(value))
		"illusion":
			f.get_or_add("fooled", {})[foe.id] = f.beat + 2 + int(k.strength / 14.0 + w.rng.randf())
			d.ran = _scare_others(f, me, foe, int(value) - 1)
		"slow_time":
			f.wait[foe.id] += int(value * 0.6 + 1.0 + w.rng.randf())
		"stop_time":
			f.wait[foe.id] += int(4.0 * pow(value / 0.1, 0.25) + w.rng.randf())
		"teleport_other":
			d.sent = _send_away(foe, value)
			w.brawl._end(f, me.id, "sent_away")
		"break_thing", "change_thing", "disarm":
			_out_of_hand(f, me, foe, effect != "disarm", ev)
		"anger":
			var pair := _pair_near(f, me, foe)
			d.set_on = pair.map(func(p: Object) -> int: return p.id)
			for p: Object in pair:
				w.stop(p)
			w.brawl.start(pair[0], pair[1], [ev], "grudge")
		"age_other":
			_state("weak")[foe.id] = {"until": w.tick + w.DAY, "ev": ev, "share": minf(0.85, 0.05 + value / 95.0), "kind": effect}
		"shrink_other":
			_state("weak")[foe.id] = {"until": w.tick + share(value), "ev": ev, "share": 0.4 + 0.005 * k.strength, "kind": effect}
		"copy_power":
			var copied: Dictionary = fight._known(foe)
			set_aside(me.id, w.tick + share(10.0 + k.strength * 0.5), ev)
			habits.known.give(me.id, copied.id, maxi(1, roundi(copied.strength * minf(1.0, value))), "copied", ev)
			_state("away")[me.id].borrowed = copied.id
		"block_power", "take_power":
			var theirs: Dictionary = fight._known(foe).duplicate(true)
			d.lost = theirs.id
			set_aside(foe.id, w.tick + share(value), ev)
			if effect == "take_power":
				set_aside(me.id, w.tick + share(value), ev)
				habits.known.give_all(me.id, theirs, "taken", ev)
				_state("away")[me.id].borrowed = theirs.id
	if effect in DeepTricks.ON_FOE:
		habits.deep.land(f, me, foe, effect, value, k, ev)
	d.did_to.append(effect)


# --- pieces of that ---

func _walls_near(at: Vector2i, far: int) -> Array:
	var found: Array = []
	for x in range(-far, far + 1):
		for y in range(-far, far + 1):
			var c := at + Vector2i(x, y)
			if w.map.inside(c) and w.map.place_of(c) >= 0 and w.map.tile(c) in [w.map.WALL, w.map.WINDOW]:
				found.append(c)
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := (a - at).length_squared()
		var db := (b - at).length_squared()
		return da < db or da == db and (a.x < b.x or a.x == b.x and a.y < b.y))
	return found


## Breaks up to `most` walls and windows close to where it lands. Returns [{what, at}].
func _shake(f: Dictionary, me: Object, foe: Object, ev: int, most: int, far: int, kinds: Array) -> Array:
	var broke: Array = []
	if f.over == "robbery":  # a robbery is settled inside the building, so its walls hold
		return broke
	for at: Vector2i in _walls_near(foe.pos, far):
		var what: String = "wall" if w.map.tile(at) == w.map.WALL else "window"
		if what not in kinds:
			continue
		var b: Dictionary = w.walls.smash(what, w.map.place_of(at), at)
		b.far = 0.0
		w.walls.told(b, [me.id], ev, f.beat)
		w.events[b.ev].d.power = w.events[ev].d.get("known", fight._known(me).id)
		w.events[b.ev].d.shaken = true
		broke.append({"what": what, "at": [at.x, at.y]})
		if broke.size() >= most:
			break
	return broke


## The nearest people who can see it run for it. Returns their ids.
func _scare_others(f: Dictionary, me: Object, foe: Object, most: int) -> Array:
	var ran: Array = []
	var near: Array = w.people.filter(func(p: Object) -> bool:
		return p.id not in [me.id, foe.id, f.help] and p.status == "free" and p.role not in ["officer", "detective"] and not w.asleep(p) \
				and p.act.get("k", "") not in ["down", "fight", "rob", "flee", "run_off"] and p.plan < 0 and w.brawl._far_from(p, foe.pos) <= 12 and w.can_see(p, foe.pos))
	near.sort_custom(func(a: Object, b: Object) -> bool: return w.brawl._far_from(a, foe.pos) < w.brawl._far_from(b, foe.pos))
	for p: Object in near:
		if ran.size() >= most:
			break
		if w.rng.randf() < keeps_out(p, "panic"):
			continue
		var to: Vector2i = w.crowd._away(f, p)
		if to.x < 0:
			continue
		w.stop(p)
		w.go(p, "run_off", to, 1, {"fight": f.id, "call": false}, 5)
		ran.append(p.id)
	return ran


## Somewhere outdoors about this many streets away. Returns the metres it really was.
func _send_away(p: Object, streets: float) -> int:
	var want: float = streets * KnownPowers.TILES_PER_STREET
	var best: Vector2i = p.pos
	var off := INF
	for i in 40:
		var at: Vector2i = w.map.street_tile(w.rng)
		var miss: float = absf(Vector2(at - p.pos).length() - want)
		if miss < off and at != p.pos:
			off = miss
			best = at
	var gone: float = Vector2(best - p.pos).length() * w.TILE_METRES
	p.pos = best
	p.path = []
	habits.powers.state.up.erase(p.id)
	return int(gone)


## Two people standing by who like each other least.
func _pair_near(f: Dictionary, me: Object, foe: Object) -> Array:
	var near: Array = w.people.filter(func(p: Object) -> bool:
		return p.id not in [me.id, foe.id, f.help] and p.status == "free" and p.role not in ["officer", "detective"] and not w.asleep(p) and p.injury < 30.0 \
				and p.act.get("k", "") not in ["down", "fight", "rob", "flee", "run_off", "chase"] and p.plan < 0 and not p.act.has("car") and w.brawl._far_from(p, foe.pos) <= 10 and w.can_see(p, foe.pos))
	var best: Array = []
	var worst := 25.0
	for a: Object in near:
		for b: Object in near:
			var likes: float = a.rel.get(b.id, 0.0) + b.rel.get(a.id, 0.0)
			if a.id < b.id and likes < worst and w.brawl._far_from(a, b.pos) <= 6:
				worst = likes
				best = [a, b]
	return best


func _out_of_hand(f: Dictionary, me: Object, foe: Object, breaks: bool, ev: int) -> void:
	var d: Dictionary = w.events[ev].d
	if f.tool >= 0 and w.items[f.tool].holder == foe.id:
		var it: Dictionary = w.items[f.tool]
		d.taken = it.kind
		if breaks:
			it.kind = "broken " + it.kind
			it.history.append(ev)
		else:
			w.give(it, me.id, -1, ev)
		for plan: Dictionary in w.plans:
			if plan.step not in ["done", "dropped"] and plan.get("tool", -1) == f.tool:
				plan.tool = -1
		if breaks:
			f.tool = -1
		f.heart[foe.id] -= 0.25
	else:
		d.taken = f.things[f.arms[foe.id]].kind
		w.brawl._drop(f, foe)


# --- powers that are gone for a while ---

## Everything this person can do is out of their reach until then.
func set_aside(person: int, until: int, ev: int) -> void:
	var s: Dictionary = habits.powers.state
	if s.away.has(person):
		s.away[person].until = maxi(s.away[person].until, until)
		return
	s.unseen.erase(person)
	for f: Dictionary in w.fights:
		if f.on and person in [f.a, f.b]:
			f.get("raised", {}).erase(person)
			if s.up.has(person):
				fight.flying.knocked(f, w.people[person], ev)
	var kept := {"until": until, "ev": ev, "borrowed": ""}
	for key: String in ["known", "held", "strong", "fast"]:
		if s[key].has(person):
			kept[key] = s[key][person]
			s[key].erase(person)
	s.held[person] = []
	s.away[person] = kept


func _give_back(person: int) -> void:
	var s: Dictionary = habits.powers.state
	var kept: Dictionary = s.away[person]
	s.away.erase(person)
	for key: String in ["known", "held", "strong", "fast"]:
		s[key].erase(person)
		if kept.has(key):
			s[key][person] = kept[key]
	if s.known.has(person):
		s.known[person].last = w.tick
	w.event("power_back", [person], w.map.place_of(w.people[person].pos), [kept.ev], {"known": kept.get("known", {}).get("id", ""), "borrowed": kept.borrowed})


# --- guards ---

## Puts up what has to be put up. {} if there is nothing left to raise.
func raise(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	var k := fight._known(me)
	var ups: Dictionary = f.get_or_add("raised", {}).get_or_add(me.id, {})
	for effect: String in RAISED:
		if not k.does.has(effect) or ups.has(effect) or _state("unseen").has(me.id) and effect == "invisible":
			continue
		k = KnownPowers.by(k, effect)
		var value := EffectWorld.value_at(effect, k.strength)
		if effect == "read_power" and fight._known(foe).is_empty():
			continue
		ups[effect] = value * 100.0 if effect == "shield_self" else value
		if effect == "read_power":
			ups[effect] = 0.2 + 0.006 * k.strength
		if effect == "invisible":
			_state("unseen")[me.id] = {"until": w.tick + share(value), "ev": k.ev}
		me.energy = maxf(0.0, me.energy - EffectWorld.effort(k.strength) * 30.0)
		w.brawl._note(f, me, "guard_up", {"effect": effect, "known": k.id, "strength": k.strength, "value": snappedf(value, 0.01),
				"look": KnownPowers.look(k.id, k.strength, effect, me.pos, [])})
		return {"effect": effect, "hit": false, "ev": -1}
	return {}


func raised(f: Dictionary, p: Object, effect: String) -> float:
	return f.get("raised", {}).get(p.id, {}).get(effect, 0.0)


## The share of blows that never land on them.
func slips(f: Dictionary, p: Object, foe: Object) -> float:
	var copies := raised(f, p, "double")
	var open := (1.0 - guard(p, "luck")) * (1.0 - raised(f, p, "shrink_self")) * (1.0 - 0.9 * copies / (copies + 2.0))
	if unseen(p) and guard(foe, "true_sight") <= 0.0:
		open *= 0.35
	return (1.0 - open) * (1.0 - raised(f, foe, "read_power"))


## Takes from a blow what their guards stop. Writes into f.stopped what each one took.
func soften(f: Dictionary, p: Object, dmg: float) -> float:
	var stopped := {}
	var through := dmg
	var other: Object = w.people[f.b if p.id == f.a else f.a]
	if _state("weak").has(other.id):
		through *= 1.0 - _state("weak")[other.id].share
	if habits.deep.no_harm_at(p.pos) or habits.deep.no_harm_at(other.pos):
		f.stopped = {"peace": snappedf(dmg, 0.1)}
		return 0.0
	var was_by: Dictionary = _state("known").get(other.id, {})
	var learned: float = habits.deep.adapts(p, was_by.id if not was_by.is_empty() else (w.items[f.tool].kind if f.tool >= 0 and w.items[f.tool].holder == other.id else "fists"))
	if learned < 1.0:
		stopped.adapt = snappedf(through * (1.0 - learned), 0.1)
		through *= learned
	var knows := 1.0 - raised(f, other, "read_power")  # whoever knows their power hits where it does not help
	for effect: String in ["phase", "heavy_self", "grow_self", "wall", "shield_self", "shield_others"]:
		var was := through
		match effect:
			"phase": through *= 1.0 - guard(p, "phase") * knows
			"shield_others": through = _covered(f, p, other, through)
			"heavy_self": through /= maxf(1.0, raised(f, p, effect))
			"grow_self": through /= 1.0 + raised(f, p, effect) / 25.0
			"shield_self", "wall":
				var left := raised(f, p, effect)
				if left > 0.0:
					var takes := minf(left, through)
					through -= takes
					f.raised[p.id][effect] = left - takes
		if was - through >= 0.5:
			stopped[effect] = snappedf(was - through, 0.1)
	f.stopped = stopped
	return through


## Somebody close by, or they themselves, may hold a barrier over everyone. It gives way in the end.
func _covered(f: Dictionary, p: Object, against: Object, harm: float) -> float:
	for id: int in _state("known"):
		var o: Object = w.people[id]
		if id == against.id or guard(o, "shield_others") <= 0.0 or o.status != "free" or w.asleep(o) or o.act.get("k", "") == "down" or w.brawl._far_from(o, p.pos) > 5 or w.map.between(o.pos, p.pos).x > 0 or o.rel.get(p.id, 0.0) < 0.0:
			continue
		var cover: Dictionary = f.get_or_add("cover", {})
		var left: float = cover.get(id, guard(o, "shield_others") * 100.0)
		var takes := minf(left, harm)
		if takes > 0.0:
			cover[id] = left - takes
			f.covered_by = id
			return harm - takes
	return harm


## The one they called up, or sent out, hits on its own account.
func helper_strikes(f: Dictionary, me: Object, foe: Object) -> void:
	var its := raised(f, me, "helper")
	if its <= 0.0 or w.rng.randf() > 0.25 + its / 400.0 or fight.flying.up(foe) > 2.0:
		return
	var k := KnownPowers.by(fight._known(me), "helper")
	var more := {"known": k.id, "power": ["helper"], "look": KnownPowers.look(k.id, k.strength, "helper", me.pos, [[foe.pos.x, foe.pos.y]])}
	f.n += 1
	if w.rng.randf() < 0.45 + its / 300.0 - fight.slips(foe) * 0.5:
		w.brawl._wound(f, me, foe, "power", fight._held_back(me, foe, (3.0 + its * 0.22) * w.rng.randf_range(0.6, 1.2)), "", "", more.merged({"force": fight._force(its * 6.0, foe)}))
	else:
		w.brawl._blow(f, me, foe, "power", false, "", 0, false, "", "", more)
	w.events[f.last].causes.append(k.ev)
	w.brawl._enough(f, me, foe)


## Onto them from across the street, or away over the roofs. {} if they do neither.
func leap(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	var far: float = guard(me, "leap") * KnownPowers.TILES_PER_STREET
	var gap := habits.life._far(me.pos, foe.pos)
	var k := KnownPowers.by(fight._known(me), "leap" if far > 0.0 else "climb")
	if f.held >= 0 or f.floor == me.id or me.energy < FightPowers.REST or f.over == "robbery" or w.map.place_of(me.pos) >= 0:
		return {}
	if far <= 0.0 and f.run < 0 and guard(me, "climb") > 0.0 and f.heart[me.id] < 0.4:
		f.run = me.id  # losing, with a way out that nobody can follow
	if f.run == me.id:
		var climbs: bool = far <= 0.0 and guard(me, "climb") > 0.0
		if far <= 0.0 and not climbs:
			return {}
		var away := Vector2(me.pos - foe.pos).normalized() if gap > 0.0 else Vector2.RIGHT
		var tiles: float = clampf(far, 12.0, 60.0) if not climbs else 14.0
		if climbs and w.rng.randf() > 0.25 + 0.15 * guard(me, "climb"):
			return {}  # it takes a moment to find the first hold
		for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
			var to := Vector2i((Vector2(me.pos) + away.rotated(turn) * tiles).round())
			if not w.map.inside(to):
				continue
			to = fight.flying._street_by(to)
			if Vector2(to - foe.pos).length() < 9.0:
				continue
			var from: Vector2i = me.pos
			me.pos = to
			w.brawl._note(f, me, "climbs_off" if climbs else "leaps_off", {"from": [from.x, from.y], "to": [to.x, to.y], "metres": int(Vector2(to - from).length() * w.TILE_METRES), "known": k.id, "strength": k.strength})
			w.brawl._end(f, foe.id, "fled")
			return {"effect": "leap", "hit": false, "ev": -1}
		return {}
	if far <= 0.0 or gap < 2.5 or gap > far or f.run == foe.id and not w.brawl._wants_more(f, me, foe) or not fight.flying.sees(me, foe) or fight.flying.up(foe) > 0.0 or f.over == "arrest" and me.id == f.a:
		return {}
	var from: Vector2i = me.pos
	for d: Vector2i in [Vector2i(signi(from.x - foe.pos.x), signi(from.y - foe.pos.y)), Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if d != Vector2i.ZERO and w.map.inside(foe.pos + d) and w.map.walkable(foe.pos + d) and w.map.between(foe.pos + d, foe.pos).x == 0:
			me.pos = foe.pos + d
			break
	if me.pos == from:
		return {}
	me.energy = maxf(0.0, me.energy - EffectWorld.effort(k.strength) * 15.0)
	f.speed = minf(5.0 + gap * 0.8, FightPowers.braked(k.strength))
	f.n += 1
	var more := {"known": k.id, "power": ["leap"], "look": KnownPowers.look(k.id, k.strength, "leap", from, [[me.pos.x, me.pos.y]])}
	var hit: bool = w.rng.randf() < clampf(0.6 + 0.5 * (w.brawl.skill(me) - w.brawl.skill(foe)), 0.2, 0.9) * (1.0 - fight.slips(foe))
	if hit:
		w.brawl._wound(f, me, foe, "strike", w.brawl._punch(me, ""), "", "", more)
	else:
		w.brawl._blow(f, me, foe, "strike", false, "", 0, true, "", "", more)
	w.events[f.last].causes.append(k.ev)
	f.speed = 0.0
	w.brawl._enough(f, me, foe)
	return {"effect": "leap", "hit": hit, "ev": f.last}


## After a blow has landed: what comes back at whoever sent it.
func answer(f: Dictionary, p: Object, ev: int) -> void:
	var e: Dictionary = w.events[ev]
	if not f.get("stopped", {}).is_empty():
		e.d.stopped = f.stopped
		var guards: Array = f.stopped.keys().filter(func(g: String) -> bool: return fight._known(p).get("does", {}).has(g))
		e.d.stopped_by = fight._known(p).get("id", "") if guards.is_empty() else KnownPowers.by(fight._known(p), guards[0]).id
		if f.stopped.has("shield_others"):
			e.d.covered_by = f.covered_by
		f.stopped = {}
	var other: Object = w.people[e.who[0]]
	if other.id == p.id or other.status == "dead":
		return
	var back := 0.0
	if raised(f, p, "reflect") > 0.0:
		back += e.d.dmg * raised(f, p, "reflect")
	if guard(p, "spikes") > 0.0 and e.d.move not in ["power", "shoot", "hurl", "gadget"]:
		back += guard(p, "spikes") * 100.0 * w.rng.randf_range(0.5, 1.0) * (0.15 if e.d.has("effort") else 1.0)      # a quick jab barely touches them
	back /= habits.known.tough(other.id)
	if back < 1.0:
		return
	e.d.back = int(minf(back, maxf(1.0, 80.0 - other.injury)))
	other.injury = minf(90.0, other.injury + e.d.back)
	other.hurt_ev = ev
	f.hurt[other.id] = f.hurt.get(other.id, 0.0) + e.d.back
	f.heart[other.id] = f.heart.get(other.id, 0.5) - e.d.back / 60.0


## Super strength while they are huge.
func strength(p: Object) -> float:
	for f: Dictionary in w.fights:
		if f.on and p.id in [f.a, f.b]:
			return maxf(raised(f, p, "grow_self"), minf(100.0, _state("strong").get(p.id, 0.0) + habits.deep.added_strength(p)))
	return 0.0


## Out of a hold, if they know how. True if it cost them this second.
func wriggle(f: Dictionary, me: Object, foe: Object) -> bool:
	if f.held != me.id or guard(me, "escape") <= 0.0 or w.rng.randf() > 0.3 + guard(me, "escape") / 130.0 - w.brawl.strength(foe) / 200.0:
		return false
	f.held = -1
	f.pin = 0
	if f.floor == me.id:
		f.floor = -1
	w.brawl._note(f, me, "slips_out", {"known": KnownPowers.by(fight._known(me), "escape").id})
	return true


## Hitting at what is not there. True if that was their second.
func swings_at_nothing(f: Dictionary, me: Object) -> bool:
	var fooled: bool = f.get("fooled", {}).get(me.id, -1) >= f.beat
	if not fooled and not (_state("blind").has(me.id) and w.rng.randf() < 0.65):
		return false
	w.brawl._note(f, me, "swings_wild", {"fooled": fooled})
	return true


# --- what the rest of the city asks ---

func unseen(p: Object) -> bool:
	return _state("unseen").has(p.id)


## Asked by world.can_see(). A blind person sees nothing, and nobody sees who is invisible.
func hides(p: Object, at: Vector2i) -> bool:
	if _state("blind").has(p.id):
		return true
	if _state("unseen").is_empty() or guard(p, "true_sight") > 0.0:
		return false
	for id: int in _state("unseen"):
		if id != p.id and w.people[id].pos == at:
			return not w.people.any(func(o: Object) -> bool: return o.pos == at and not _state("unseen").has(o.id))
	return false


func deaf(p: Object) -> bool:
	return _state("deaf").has(p.id)


# --- every tick ---

func busy() -> bool:
	return ["stuck", "poison", "blind", "deaf", "unseen", "away", "weak"].any(func(key: String) -> bool: return not _state(key).is_empty())


func step() -> void:
	keep_still()
	for key: String in ["blind", "deaf", "unseen", "weak"]:
		for id: int in _state(key).keys():
			if _state(key)[id].until <= w.tick or w.people[id].status == "dead":
				var ev: int = _state(key)[id].ev
				_state(key).erase(id)
				if w.people[id].status != "dead":
					w.event({"blind": "sees_again", "deaf": "hears_again", "unseen": "seen_again", "weak": "strong_again"}[key], [id], w.map.place_of(w.people[id].pos), [ev], {})
	for id: int in _state("away").keys():
		if _state("away")[id].until <= w.tick:
			_give_back(id)
	for id: int in _state("poison").keys():
		_sicken(id)


func _sicken(id: int) -> void:
	var on: Dictionary = _state("poison")[id]
	var p: Object = w.people[id]
	if p.status == "dead":
		_state("poison").erase(id)
		return
	on.dmg += 100.0 * on.rate * (w.tick - on.get("last", w.tick)) / KnownPowers.HOUR / habits.known.tough(id)
	on.last = w.tick
	var whole := int(on.dmg - on.get("told", 0))
	if whole > 0:
		if not fight._no_mercy(w.people[on.by]) and p.injury + whole > 80.0:
			whole = maxi(0, int(80.0 - p.injury))  # they never gave enough to kill
		on.told = on.get("told", 0) + whole
		if p.injury + whole >= 95.0:
			_state("poison").erase(id)
			w.death.die(p, w.people[on.by], on.ev, "poison", "")
			return
		p.injury = minf(94.0, p.injury + whole)
		p.hurt_ev = on.ev
	if on.until <= w.tick:
		_state("poison").erase(id)
		w.event("poison_out", [id], w.map.place_of(p.pos), [on.ev], {"dmg": on.get("told", 0), "clinic": false})


## Whoever is held stays where they are until it wears off, they break it, or somebody helps.
func keep_still() -> void:
	for id: int in _state("stuck").keys():
		var on: Dictionary = _state("stuck")[id]
		var p: Object = w.people[id]
		if p.status != "free":
			_state("stuck").erase(id)
			continue
		if w.brawl.busy(p):
			continue
		var how := "time" if on.until <= w.tick else ""
		var by: Array = [id]
		if how == "" and w.tick % CityPowers.TICKS_PER_MINUTE == 0:
			var strong: float = maxf(w.brawl.strength(p), guard(p, "escape"))
			if on.kind not in ["sleep", "empty", "carried", DEATH] and strong > 0.0 and w.rng.randf() < strong / (strong + on.hard * 3.0):
				how = "strength"
			elif on.kind in LOOSEN and p.plan < 0:
				var friend := _helper(p, on)
				if friend >= 0:
					how = "help"
					by.append(friend)
		if how != "":
			_state("stuck").erase(id)
			w.stop(p)
			var more := 0
			if on.kind == DEATH:
				p.injury = 40.0
				more = habits.deep.after_death(p)
			w.event("got_free", by, w.map.place_of(p.pos), [on.ev], {"how": how, "kind": on.kind, "minutes": roundi((w.tick - w.events[on.ev].t) / float(CityPowers.TICKS_PER_MINUTE)), "more": more})
			continue
		if p.act.get("held", "") != on.kind:
			w.stop(p)
			p.act = {"k": "down", "dur": 1, "held": on.kind, "asleep": on.kind in ["sleep", "empty", DEATH]}
		p.next = on.until


func _helper(p: Object, on: Dictionary) -> int:
	for o: Object in w.people:
		if o.id not in [p.id, on.by] and o.status == "free" and o.plan < 0 and not w.asleep(o) and o.act.get("k", "") not in ["down", "fight", "run_off"] \
				and w.brawl._far_from(o, p.pos) <= 2 and o.rel.get(p.id, 0.0) > -20.0 and w.can_see(o, p.pos):
			return o.id
	return -1


# --- telling it ---

const DID := {"copy_power": "copies their powers", "anger": "sets two people nearby on each other", "age_other": "makes them old and weak", "shrink_other": "makes them tiny and weak",
		"change_thing": "turns the %s in their hands into something useless",
		"poison": "poisons them", "blind": "blinds them", "deafen": "leaves them deaf", "charm": "makes them like %s", "calm": "takes the fight out of them",
		"panic": "fills them with fear", "illusion": "makes them see things", "slow_time": "slows them down", "stop_time": "stops time around them",
		"break_thing": "breaks the %s in their hands", "disarm": "takes the %s out of their hands", "block_power": "shuts off their powers",
		"take_power": "takes their powers", "quake": "shakes the buildings", "scream": "", "drain_life": "", "teleport_other": "sends them %s away",
		"sickness": "makes them ill", "curse": "puts a curse on them", "tempt": "makes them a little less honest", "slick": "sends them sliding on ground nobody can stand on",
		"banish": "shuts them out of the world", "swap_power": "swaps powers with them", "peace": "makes it a place where nobody can hurt anybody",
		"kept_out": "but it does not work on them", "grip": "slows them for a moment", "hold": ""}


## What a shot did besides hurting: " Leon is frozen in place." or "".
static func also(e: Dictionary, name: String, other: String) -> String:
	var parts: Array[String] = []
	for did: String in e.d.get("did_to", []):
		if did == "hold":
			return " %s is %s." % [other, HOLDS[e.d.held]]
		var says: String = DID.get(did, "")
		if did == "teleport_other":
			says = says % CityPowers.feet(e.d.sent)
		elif says.contains("%s"):
			says = says % (name if did == "charm" else str(e.d.taken))
		if says != "" and says not in parts:
			parts.append(says.replace("them", other).replace("their", other + "'s"))
	return "" if parts.is_empty() else " It %s." % " and ".join(parts).replace("and but", "but")


static func tell(e: Dictionary, name: String, other: String) -> String:
	match e.kind:
		"got_free":
			if e.d.kind == DEATH:
				return "%s opens their eyes again, %d minutes after they should have died%s." % [name, e.d.minutes, ", stronger than before" if e.d.get("more", 0) > 0 else ""]
			var was: String = HOLDS[e.d.kind]
			match e.d.how:
				"help": return "%s was %s for %s. %s gets them out." % [name, was, CityPowers._time(e.d.minutes), other]
				"strength": return "%s was %s for %s, and breaks out of it." % [name, was, CityPowers._time(e.d.minutes)]
			return "%s was %s for %s. It wears off." % [name, was, CityPowers._time(e.d.minutes)]
		"power_back":
			if e.d.borrowed != "":
				return "%s can no longer use %s. It was never theirs." % [name, KnownPowers.name_of(e.d.borrowed).to_lower()]
			return "%s feels their power come back." % name
		"sees_again": return "%s can see again." % name
		"strong_again": return "%s is as strong as before." % name
		"hears_again": return "%s can hear again." % name
		"seen_again": return "%s can be seen again." % name
		"poison_out":
			return "The clinic gets the poison out of %s." % name if e.d.clinic else "The poison in %s has worn off." % name
	match e.d.what:
		"leaps_off": return "%s leaps away, %s in one go." % [name, CityPowers.feet(e.d.metres)]
		"climbs_off": return "%s goes up the wall and away over the roofs." % name
		"slips_out": return "%s slips out of %s's hands." % [name, other]
		"swings_wild": return "%s %s." % [name, "swings at something that is not there" if e.d.fooled else "cannot see, and swings at nothing"]
	return "%s %s." % [name, {"invisible": "fades from sight", "shield_self": "puts up a shield", "heavy_self": "becomes too heavy to move", "reflect": "gets ready to send it all back",
			"shrink_self": "shrinks", "wall": "puts up a wall to fight behind", "helper": "calls up something to fight beside them", "double": "is suddenly in several places at once",
			"read_power": "sees what %s can do, and what stops it" % other, "grow_self": "grows huge"}[e.d.effect]]
