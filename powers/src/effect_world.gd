class_name EffectWorld
extends HeroWorld
## The test world where every shared effect in data/effects.json really happens.
## A power is {id, strength}. It has every use in data/catalog.json that unlocks at or below its strength,
## and each use calls one or more effects. Effects change people, places and items; the rules at the top of
## this file are what everyone else then has to live with.

## Always-on effects, and the numbers they give. "value" means the effect's own value.
const ALWAYS := {
	"fly": {"fly": 1.0, "speed": "value"}, "speed": {"speed": "value"}, "climb": {"climb": 1.0, "speed": "value"},
	"leap": {"climb": 1.0, "speed": "value"}, "swim": {"swim": 1.0, "speed": "value"}, "phase": {"phase": 1.0, "dodge": "value"},
	"strength": {"strength": "value"}, "tough": {"tough": "value"}, "regenerate": {"heal": "value"}, "dodge": {"dodge": "value"},
	"stretch": {"stretch": "value"}, "sight": {"sight": "value"}, "night_sight": {"night": 1.0, "sight": "value"},
}
const CURABLE := ["asleep", "blind", "deaf", "fooled", "stuck", "stone", "tiny", "pinned"]
const STOPS_ACTING := ["asleep", "stuck", "stone", "stopped", "banished", "empty"]
const HOURS_AWAKE := 20.0
const HOLDS_BREATH := 2.0
const DAYS_UNFED := 3.0

static var _effects: Dictionary = {}
static var _catalog: Dictionary = {}
static var _works: Dictionary = {}


static func effects() -> Dictionary:
	if _effects.is_empty():
		_effects = _read("data/effects.json").effects
	return _effects


## Empty until data/catalog.json exists.
static func catalog() -> Dictionary:
	if _catalog.is_empty() and FileAccess.file_exists(PowerParts._folder().path_join("data/catalog.json")):
		_catalog = _read("data/catalog.json").powers
	return _catalog


static func _read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PowerParts._folder().path_join(file)))


## Whether the tests saw one use of a power do anything. See data/works.json.
static func works(id: String, use: int) -> bool:
	if _works.is_empty():
		_works = _read("data/works.json").works
	return _works.has(id) and _works[id].size() > use and _works[id][use] > 0


## How big an effect is at a strength from 1 to 100.
static func value_at(effect: String, strength: float) -> float:
	var e: Dictionary = effects()[effect]
	var share := clampf((strength - 1.0) / 99.0, 0.0, 1.0)
	if e.at_1 <= 0.0 or effect in ["strength", "throw"]:  # these two are the shared scale itself
		return lerpf(e.at_1, e.at_100, share)
	return e.at_1 * pow(e.at_100 / e.at_1, share)


## The same for one use of a power. A few uses in the catalog name their own value. That is what they give at the
## strength that unlocks them, and it grows by up to half again on the way to 100.
static func value_in(use: Dictionary, effect: String, strength: float) -> float:
	if not use.get("values", {}).has(effect):
		return value_at(effect, strength)
	return use.values[effect] * (1.0 + 0.5 * clampf((strength - use.at) / 99.0, 0.0, 1.0))


## What one effect takes out of whoever makes it, from 0 to 1. Every point of strength makes it a little easier,
## from 7 effects in a row at strength 1 to 50 at strength 100.
static func effort(strength: float) -> float:
	return lerpf(0.14, 0.02, clampf((strength - 1.0) / 99.0, 0.0, 1.0))


## The uses someone with this strength has unlocked.
static func unlocked(power: Dictionary) -> Array:
	return catalog()[power.id].uses.filter(func(u: Dictionary) -> bool: return u.at <= power.strength)


# --- people and places ---

## traits may hold ladder: [{id, strength}], or gifts: [{effect, value, strength}] to test an effect alone.
func add_person(name: String, at: int, traits: Dictionary = {}) -> int:
	var id := super(name, at, {"ladder": [], "gifts": [], "st": {}, "buffs": [], "rel": {}, "poison": 0.0, "shield": 0.0, "reflect": 0.0,
			"age": 30.0, "frail": 0.0, "awake": 4.0, "under": 0.0, "lost_turns": 0, "boost": 0.0, "blocked": false, "lent": [], "died": -1, "killer": -1, "hold": 0.0, "tired": 0.0, "unfed": 0.0, "past": [],
			"taken": {}, "ill": 0.0, "cursed": 0.0, "practice": 0.0, "honesty": 0.8, "sins": 0, "told": false})
	people[id].merge(traits, true)
	return id


func add_spot(name: String, links: Array, kind := "", indoors := false) -> int:
	var id := super(name, links, kind)
	places[id].merge({"indoors": indoors, "integrity": 1.0, "wall": 0.0, "flood": -1, "vines": -1, "ice": -1, "silent": -1, "wet": -1, "fog": -1, "peace": -1, "slick": -1, "portal": {}, "tunnel": {}})
	return id


func add_item(kind: String, material: String, place: int, holder: int, owner: Array) -> int:
	var id := super(kind, material, place, holder, owner)
	items[id].merge({"heavy": false, "past": [holder] if holder >= 0 else [], "gone": false})
	return id


func has(p: Dictionary, what: String) -> bool:
	return p.st.get(what, -1) > now


func can_act(p: Dictionary) -> bool:
	return not p.dead and p.level > DOWN and not is_held(p) and p.form != "afraid" and p.controller in [-1, p.id] \
			and not STOPS_ACTING.any(func(s: String) -> bool: return has(p, s))


## Tied up, and not able to slip out of it.
func is_held(p: Dictionary) -> bool:
	return p.bound and stat(p, "escape") <= p.hold


## Always-on effects a person has now: [{effect, value}].
func gifts_of(p: Dictionary) -> Array:
	if p.dead or p.blocked or p.drained or not _active_flaw({"flaws": p.flaws}, p).is_empty():
		return []
	var out: Array = p.gifts.duplicate()
	for power: Dictionary in p.ladder + p.lent:
		var held := {"id": power.id, "strength": minf(100.0, power.strength + p.boost)}
		for u: Dictionary in unlocked(held):
			for effect: String in u.calls:
				out.append({"effect": effect, "value": value_in(u, effect, held.strength), "strength": held.strength})
	return out


func stat(p: Dictionary, key: String) -> float:
	var best := super(p, key)
	for g: Dictionary in gifts_of(p):
		if ALWAYS.has(g.effect):
			var gives: Variant = ALWAYS[g.effect].get(key, 0.0)
			best = maxf(best, g.value if gives is String else gives)
		elif g.effect == key and effects()[key].always_on:
			best = maxf(best, g.value)
	for b: Dictionary in p.buffs:
		if b.until > now:
			best = maxf(best, b.stats.get(key, 0.0))
	return best


## The same scene, to try something on. Effects that would end later stay as they are in the copy.
func copy() -> EffectWorld:
	var out := EffectWorld.new()
	out.now = now
	out.night = night
	out.people = people.duplicate(true)
	out.places = places.duplicate(true)
	out.items = items.duplicate(true)
	out.events = events.duplicate(true)
	out.plans = plans.duplicate(true)
	return out


# --- moving ---

func can_enter(p: Dictionary, to: int) -> bool:
	var place: Dictionary = places[to]
	var through := stat(p, "phase") > 0.0
	var over := stat(p, "fly") > 0.0 or stat(p, "climb") > 0.0
	if place.wall > 0.0 and not through and not over and stat(p, "strength") < place.wall:
		return false
	if place.vines > now and not through and not over and stat(p, "strength") < 30.0:
		return false
	if place.flood > now and stat(p, "swim") <= 0.0 and stat(p, "fly") <= 0.0 and stat(p, "no_air") <= 0.0:
		return false
	if place.get("kind", "") == "locked" and (stat(p, "luck") >= 0.4 or place.get("opens_for", -1) == p.id or place.integrity < 0.5):
		return true
	return super(p, to)


func within_reach(p: Dictionary) -> Array:
	if not can_act(p) or has(p, "pinned"):
		return [p.at]
	var out := super(p)
	var portal: Dictionary = places[p.at].portal
	for way: Dictionary in [portal, places[p.at].tunnel]:
		if not way.is_empty() and way.until > now and way.to not in out:
			out.append(way.to)
			out.sort()
	return out


# --- seeing, hearing, minds ---

func can_see(p: Dictionary) -> Array:
	if p.dead or has(p, "asleep") or has(p, "blind") or has(p, "stone") or has(p, "stopped"):
		return []
	var sharp := stat(p, "true_sight")
	if has(p, "fooled") and sharp < 0.5:
		return []
	var far := roundi(stat(p, "sight"))
	var out: Array = []
	for o: Dictionary in people:
		if o.id == p.id or o.dead or has(o, "banished") or has(o, "folded"):
			continue
		var steps := distance(p.at, o.at, true)
		if steps == -1 or steps > far or ((places[o.at].fog > now or places[p.at].fog > now) and sharp < 0.5):
			continue
		var hidden := stat(o, "hide") - sharp
		if stat(p, "night") == 0.0:
			hidden += maxf(0.0, darkness(places[o.at]))
		if hidden < HIDES:
			out.append(o.id)
	return out


## Whose face this person sees. True sight goes past a stolen one.
func recognizes(p: Dictionary, o: Dictionary) -> int:
	if o.id not in can_see(p):
		return -1
	var sharp := stat(p, "true_sight") > 0.0
	if o.double_of != -1:
		return -1 if sharp else o.double_of
	return o.face if o.face != -1 and not sharp else o.id


## People whose voices reach this person.
func can_hear(p: Dictionary) -> Array:
	if p.dead or has(p, "deaf") or has(p, "asleep") or has(p, "stopped"):
		return []
	var far := roundi(stat(p, "hearing"))
	return people.filter(func(o: Dictionary) -> bool:
		if o.id == p.id or o.dead or (places[o.at].silent > now or places[p.at].silent > now):
			return false
		var steps := distance(p.at, o.at, true)
		return steps != -1 and steps <= far).map(func(o: Dictionary) -> int: return o.id)


## Plans against this person that they already sense.
func warned_of(p: Dictionary) -> Array:
	var hours := stat(p, "danger_sense")
	return plans.filter(func(plan: Dictionary) -> bool: return hours > 0.0 and plan.target == p.id and (plan.get("at", now) - now) / 60.0 <= hours).map(
			func(plan: Dictionary) -> int: return plan.leader)


func mind_is_open(p: Dictionary, force: float) -> bool:
	return not p.dead and stat(p, "strong_mind") < force


# --- harm ---

## Every kind of harm goes through here: blow, fire, cold, shock, poison, sound, drown.
func take_harm(t: Dictionary, amount: float, kind := "blow", by := -1) -> float:
	if t.dead or amount <= 0.0:
		return 0.0
	_remember(t)
	var harm := _lands(t, amount, kind)
	if kind in ["blow", "shock", "fire", "cold"] and t.shield > 0.0:
		var stopped := minf(t.shield, harm)
		t.shield -= stopped
		harm -= stopped
	if by >= 0 and by != t.id and kind == "blow":
		var back: float = harm * t.reflect
		harm -= back
		back += stat(t, "spikes") if distance(people[by].at, t.at) == 0 else 0.0
		if back > 0.0:
			_hurt(people[by], _lands(people[by], back, "blow"))
	_hurt(t, harm)
	if harm > 0.0:
		t.taken[kind] = t.taken.get(kind, 0) + 1
	if harm > 0.01:
		t.st.erase("asleep")
	if t.level <= 0.0:
		t.dead = true
		t.died = now
		t.killer = by
	return harm


## What is left after dodging, toughness and whatever else this person has.
func _lands(t: Dictionary, amount: float, kind: String) -> float:
	var out := amount
	if t.taken.has(kind):
		out *= 1.0 - stat(t, "adapt") * (1.0 - pow(0.5, t.taken[kind]))
	if kind == "fall":
		for o: Dictionary in people:
			if o.id != t.id and o.at == t.at and can_act(o):
				out *= 1.0 - clampf(stat(o, "catch_fall"), 0.0, 1.0)
	if kind == "blow" and not t.dead:
		out *= 1.0 - minf(0.6, stat(t, "skill") * 0.3 + believers(t) * stat(t, "fans") / 500.0)
	if kind == "blow":
		out = maxf(0.0, out - t.guard) * (1.0 - clampf(stat(t, "dodge") if can_act(t) else 0.0, 0.0, 1.0)) * (1.0 - stat(t, "luck"))
	var proof: String = {"fire": "fireproof", "cold": "coldproof", "shock": "shockproof", "poison": "poisonproof", "fall": "soft_landing"}.get(kind, "")
	if proof != "":
		out *= 1.0 - clampf(stat(t, proof), 0.0, 1.0)
	if has(t, "stone"):
		out *= 0.05
	if kind in ["blow", "fire", "cold", "shock", "sound", "fall"]:
		out = _soften(t, out)
	return out


func hits_for(p: Dictionary) -> float:
	var more: float = stat(p, "rage") * (1.0 - p.level) + (0.0 if night else stat(p, "sun_fed")) + stat(p, "fans") * minf(1.0, believers(p) / 5.0) + stat(p, "join") * friends_here(p).size()
	return (super(p) + more / 100.0) * (1.0 + maxf(stat(p, "skill"), p.practice)) * (0.5 if p.cursed > now else 1.0) * (0.6 if p.ill > now else 1.0) * (1.0 - p.frail) * (0.5 if p.unfed > maxf(DAYS_UNFED, stat(p, "no_food")) else 1.0) * (0.1 if has(p, "tiny") else 1.0) * (0.7 if has(p, "shaken") else 1.0)


## People who think well of someone.
func believers(p: Dictionary) -> int:
	return people.filter(func(o: Dictionary) -> bool: return not o.dead and o.id != p.id and o.rel.get(p.id, 0.0) >= 20.0).size()


func friends_here(p: Dictionary) -> Array:
	return people.filter(func(o: Dictionary) -> bool: return o.id != p.id and o.at == p.at and can_act(o) and o.rel.get(p.id, 0.0) >= 20.0)


## What someone knows, with what their team knows if a power links them: [[event, who, how sure]].
func knows(p: Dictionary) -> Array:
	var sure := func(o: Dictionary, b: Dictionary) -> Array: return [b.ev, b.who, snappedf(b.level + (1.0 - b.level) * stat(o, "recall"), 0.001)]
	var out: Array = p.beliefs.map(func(b: Dictionary) -> Array: return sure.call(p, b))
	for o: Dictionary in people:
		var far := maxf(stat(p, "link"), stat(o, "link"))
		var steps := distance(p.at, o.at, true)
		if o.id != p.id and far > 0.0 and steps != -1 and steps <= roundi(far) and maxf(o.rel.get(p.id, 0.0), p.rel.get(o.id, 0.0)) >= 20.0:
			for b: Dictionary in o.beliefs:
				if sure.call(o, b) not in out:
					out.append(sure.call(o, b))
	return out


func strike(user: int, target: int) -> float:
	var u: Dictionary = people[user]
	var t: Dictionary = people[target]
	if places[u.at].peace > now or places[t.at].peace > now or has(t, "banished"):
		return 0.0
	if places[u.at].slick > now and stat(u, "fly") <= 0.0:
		return 0.0  # flat on their back
	if not can_act(u) or u.rel.get(target, 0.0) > 50.0 or distance(u.at, t.at) not in range(0, 1 + roundi(stat(u, "stretch"))):
		return 0.0
	return take_harm(t, hits_for(u), "blow", user)


## Share of health someone loses in the next hour if nothing changes.
func hourly_harm(p: Dictionary) -> float:
	var place: Dictionary = places[p.at]
	var out := _lands(p, p.poison + (0.02 if p.ill > now else 0.0), "poison")
	if place.fire.form != "cold" and place.fire.controller == -1:
		out += _lands(p, place.fire.level * 0.8, "fire")
	if place.ice > now:
		out += _lands(p, 0.1, "cold")
	if place.flood > now and stat(p, "swim") <= 0.0 and stat(p, "fly") <= 0.0 and stat(p, "no_air") < 60.0:
		out += 0.5
	return out


func advance(minutes: int) -> void:
	for p: Dictionary in people:
		_remember(p)
		p.tired = maxf(0.0, p.tired - minutes / 60.0)
		if p.dead:
			var hours := _undying_hours(p)
			if hours > 0.0 and now + minutes - p.died >= hours * 60.0:
				p.dead = false
				p.level = 0.5
				for power: Dictionary in p.ladder:
					power.strength = minf(100.0, power.strength + stat(p, "come_back"))
			continue
		if p.ill > now:
			for o: Dictionary in _others_at(p, p.at):
				o.ill = maxf(o.ill, now + (p.ill - now) * 0.5 * (1.0 - stat(o, "poisonproof")))
		var harm := hourly_harm(p) * minutes / 60.0
		if harm > 0.0:
			p.level = maxf(0.0, p.level - harm)
			if p.level <= 0.0:
				p.dead = true
				p.died = now
		p.unfed += minutes / 1440.0
		p.awake = 0.0 if has(p, "asleep") else p.awake + minutes / 60.0
		if p.awake > maxf(HOURS_AWAKE, stat(p, "no_sleep")):
			p.st.asleep = now + minutes + 8 * 60
		if p.unfed > maxf(DAYS_UNFED, stat(p, "no_food")) and p.unfed - minutes / 1440.0 <= maxf(DAYS_UNFED, stat(p, "no_food")):
			p.level = minf(p.level, 0.5)
		if p.anger >= 1.0 and can_act(p):
			for o: Dictionary in _others_at(p, p.at).slice(0, 1):
				take_harm(o, hits_for(p), "blow", p.id)
	# Fire was already counted above, so the plain test world must not count it twice.
	var fires: Array = places.map(func(pl: Dictionary) -> int: return pl.fire.controller)
	for pl: Dictionary in places:
		pl.fire.controller = -2
	super(minutes)
	for i in places.size():
		places[i].fire.controller = fires[i]


## Being dead does not switch this one off.
func _undying_hours(p: Dictionary) -> float:
	p.dead = false
	var hours := stat(p, "undying")
	p.dead = true
	return hours


func _remember(p: Dictionary) -> void:
	p.past.append({"t": now, "level": p.level, "at": p.at, "dead": p.dead, "poison": p.poison, "age": p.age, "frail": p.frail})
	if p.past.size() > 200:
		p.past.pop_front()


## What everyone else would notice. A use that changes none of this does nothing.
func consequences() -> Dictionary:
	var out := super()
	for p: Dictionary in people:
		var k := "person %d " % p.id
		out[k + "alive"] = not p.dead
		out[k + "health"] = snappedf(p.level, 0.001)
		out[k + "can act"] = can_act(p)
		out[k + "hits for"] = snappedf(hits_for(p), 0.001)
		out[k + "after a punch"] = snappedf(maxf(0.0, _lands(p, 0.3, "blow") * (1.0 - p.reflect) - p.shield), 0.001)
		out[k + "sends back"] = snappedf(p.reflect + stat(p, "spikes"), 0.001)
		for kind: String in ["fire", "cold", "shock", "poison", "fall"]:
			out[k + "after " + kind] = snappedf(_lands(p, 0.3, kind), 0.001)
		out[k + "loses an hour"] = snappedf(hourly_harm(p), 0.001)
		out[k + "sees"] = can_see(p).map(func(o: int) -> int: return recognizes(p, people[o]))
		out[k + "hears"] = can_hear(p)
		out[k + "warned of"] = warned_of(p)
		out[k + "mind"] = snappedf(stat(p, "strong_mind"), 0.01)
		out[k + "likes"] = p.rel.duplicate()
		out[k + "angry"] = p.anger >= 1.0
		out[k + "air"] = maxf(HOLDS_BREATH, stat(p, "no_air"))
		out[k + "unfed for"] = maxf(DAYS_UNFED, stat(p, "no_food"))
		out[k + "slips holds"] = stat(p, "escape")
		out[k + "awake for"] = maxf(HOURS_AWAKE, stat(p, "no_sleep"))
		out[k + "gets up after"] = _undying_hours(p) if p.dead else stat(p, "undying")
		out[k + "lost turns"] = p.lost_turns
		out[k + "gifts"] = gifts_of(p).size()
		out[k + "boost"] = p.boost
		out[k + "facts"] = p.beliefs.size()
		out[k + "knows of"] = knows(p)
		out[k + "fights like"] = snappedf(maxf(p.practice, stat(p, "skill")), 0.001)
		out[k + "walks"] = snappedf(1.0 + stat(p, "shortcut"), 0.001)
		out[k + "hit by a car"] = snappedf(1.0 - stat(p, "good_driver"), 0.001)
		out[k + "rises with"] = stat(p, "come_back")
		out[k + "troubles"] = [p.ill > now, p.cursed > now, snappedf(p.honesty, 0.001), p.told]
	for it: Dictionary in items:
		out["item %d is" % it.id] = [it.material, it.gone, snappedf(it.level, 0.01)]
	for pl: Dictionary in places:
		var k := "place %d " % pl.id
		out[k + "stands"] = snappedf(pl.integrity, 0.001)
		out[k + "wall"] = pl.wall
		out[k + "state"] = [pl.flood > now, pl.vines > now, pl.ice > now, pl.silent > now, pl.get("kind", ""), pl.get("opens_for", -1), pl.portal.is_empty(), pl.tunnel.is_empty(), pl.fog > now, pl.blocked, pl.peace > now, pl.slick > now]
	return out
