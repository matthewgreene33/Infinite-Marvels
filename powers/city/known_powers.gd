class_name KnownPowers
extends RefCounted
## Powers from data/catalog.json, held by people in the real city. A person has one of them at a strength from
## 1 to 100. Every use they have unlocked, and that the city can really show, becomes something they can do.
## A use counts only if every effect it needs is in DOES. Nothing else about a power is claimed.
## All state is in powers.state.known: {person: {id, strength, ev, does, last, worst, worst_ev}}.

## Effect -> the verb and target that carry it out in city_powers.gd. An empty verb works all the time by itself.
const DOES := {
	"teleport": ["move", "self"], "pull_metal": ["move", "metal"], "disarm": ["move", "metal"], "wound": ["break", "people"],
	"cut_power": ["break", "electricity"], "disguise": ["copy", "people"], "heal": ["heal", "people"],
	"wipe_memory": ["break", "memory"], "false_memory": ["change", "memory"], "read_mind": ["sense", "memory"],
	"sleep": ["lull", "people"], "calm": ["calm", "people"], "fog": ["cloud", "sky"], "rain": ["cloud", "sky"],
	"regenerate": ["", ""], "no_sleep": ["", ""], "strength": ["", ""], "tough": ["", ""], "speed": ["", ""], "dodge": ["", ""],
	"blast": ["", ""], "shock": ["", ""], "throw": ["", ""],
}
const NEEDS_FIGHTS := ["strength", "tough", "speed", "dodge", "blast", "shock", "throw"]  # only the new fights use these
const SUITS := {
	"protect": ["heal", "read_mind", "calm", "sleep", "wound", "disarm", "pull_metal", "strength", "tough", "speed", "blast", "shock"],
	"revenge": ["wound", "regenerate", "strength", "tough", "speed", "blast", "shock"],
	"profit": ["teleport", "disguise", "wipe_memory", "false_memory", "fog", "rain", "sleep", "cut_power", "strength", "tough", "speed"],
	"rule": ["teleport", "disguise", "wipe_memory", "false_memory", "fog", "sleep", "cut_power", "strength", "tough", "blast"],
}
const FROM_AFAR := ["fighting", "elements", "mind", "magic", "things"]  # groups whose harm crosses a room
const TILES_PER_STREET := 20.0
const HOUR := 720.0

var powers: CityPowers
var w: Object


func _init(city_powers: CityPowers) -> void:
	powers = city_powers
	w = city_powers.link.world


func _of(person: int) -> Dictionary:
	return powers.state.known.get(person, {})


func _fights() -> bool:
	return w.brawl != null and w.brawl.has_method("strength")


func _shows(use: Dictionary) -> bool:
	return not use.calls.is_empty() and use.missing.is_empty() and use.calls.all(func(e: String) -> bool:
		return DOES.has(e) and (e not in NEEDS_FIGHTS or _fights()))


## The uses this person can really do in the city now.
func uses_of(id: String, strength: int) -> Array:
	return EffectWorld.unlocked({"id": id, "strength": strength}).filter(_shows)


## Draws a power that suits what they want. Well-known ones come up more often. {} if none fits.
func pick(choice: String, strength: int) -> String:
	var fits: Array = SUITS.get(choice, [])
	var weights := {}
	for id: String in EffectWorld.catalog():
		var does: Array = uses_of(id, strength).map(func(u: Dictionary) -> Array: return u.calls)
		if does.any(func(calls: Array) -> bool: return calls.any(func(e: String) -> bool: return e in fits)):
			weights[id] = {1: 4.0, 2: 2.0}.get(int(EffectWorld.catalog()[id].fame), 1.0)
	return "" if weights.is_empty() else PowerParts.pick_weighted(w.rng, weights)


func give(person: int, id: String, strength: int, source: String, cause: int) -> void:
	powers.state.known[person] = {"id": id, "strength": strength, "ev": cause, "source": source, "does": {},
			"last": w.tick, "worst": 0.0, "worst_ev": -1}
	powers.state.held.get_or_add(person, [])
	_unlock(person)


## Adds what this strength unlocks, and brings what they already had up to it. Returns the new uses by name.
func _unlock(person: int) -> Array:
	var k := _of(person)
	var added: Array = []
	for use: Dictionary in uses_of(k.id, k.strength):
		for effect: String in use.calls:
			if not k.does.has(effect):
				if use.name not in added:
					added.append(use.name)
				k.does[effect] = _add(person, effect) if DOES[effect][0] != "" else -1
	for effect: String in k.does:
		if k.does[effect] >= 0:
			powers.state.powers[k.does[effect]].strength = k.strength
			powers.state.powers[k.does[effect]].rank = 1 if k.strength <= 25 else 2
	if k.does.has("strength"):
		powers.state.strong[person] = k.strength
	if k.does.has("speed"):
		powers.state.fast[person] = k.strength
	return added


func _add(person: int, effect: String) -> int:
	var k := _of(person)
	var starter: Dictionary = PowerParts.data().starter
	var near: bool = effect in ["wound", "heal", "sleep"] and (effect == "heal" or EffectWorld.catalog()[k.id].group not in FROM_AFAR)
	var p := {"id": powers.state.powers.size(), "from_event": k.ev, "source": k.source, "verb": DOES[effect][0], "target": DOES[effect][1],
			"shape": "aura" if effect == "calm" else ("touch" if near else "beam"), "cost": "tires", "rank": 1, "practice": 0,
			"flaws": [{"kind": PowerParts.pick(w.rng, starter.flaws)}], "look": PowerGenerator._make_look(w.rng), "item": -1, "parent": -1,
			"known": k.id, "effect": effect, "strength": k.strength}
	powers.state.powers.append(p)
	powers.state.held[person] = powers.powers_of(person) + [p.id]
	return p.id


## How far a use reaches in tiles, or -1 where the shape decides.
static func reach(p: Dictionary) -> int:
	if p.effect in ["teleport", "disarm", "pull_metal", "cut_power"]:
		return maxi(2, int(EffectWorld.value_at(p.effect, p.strength) * TILES_PER_STREET))
	return -1


## What the 3D view needs to draw a power that just did something. See powers/looks. Tiles, not metres.
static func look(id: String, strength: float, effect: String, from: Vector2i, to: Array) -> Dictionary:
	var which := 0
	var uses: Array = EffectWorld.catalog()[id].uses
	for i in uses.size():
		if uses[i].at <= strength and effect in uses[i].calls:
			which = i
	return {"power": id, "use": which, "strength": float(strength), "did": [{"effect": effect, "from": [from.x, from.y], "to": to}]}


## The look of something that is always on, at the moment it mattered. {} if they do not have it.
func look_of(person: int, effect: String) -> Dictionary:
	var k := _of(person)
	return look(k.id, k.strength, effect, w.people[person].pos, []) if k.get("does", {}).has(effect) else {}


static func value(p: Dictionary) -> float:
	return EffectWorld.value_at(p.effect, p.strength)


## Every time it works they get a little better at it, and now and then that unlocks something.
func practise(person: int, ev: int) -> void:
	var k := _of(person)
	if k.is_empty() or k.strength >= 100:
		return
	k.strength += 1
	var added := _unlock(person)
	if not added.is_empty():
		w.event("power_grew", [person], w.map.place_of(w.people[person].pos), [ev], {"known": k.id, "strength": k.strength, "uses": added})


## Effects that never stop: healing fast and hardly tiring.
func step() -> void:
	for person: int in powers.state.known:
		var k := _of(person)
		var p: Object = w.people[person]
		var hours: float = (w.tick - k.last) / HOUR
		k.last = w.tick
		if p.status == "dead" or hours <= 0.0:
			continue
		if k.does.has("no_sleep") and not w.asleep(p) and p.status == "free":
			p.energy = minf(100.0, p.energy + 4.8 * hours * maxf(0.0, 1.0 - 100.0 / 4.8 / EffectWorld.value_at("no_sleep", k.strength)))
		if not k.does.has("regenerate") or p.injury <= 0.0:
			continue
		if p.injury > k.worst:
			k.worst = p.injury
			k.worst_ev = p.hurt_ev
		p.injury = maxf(0.0, p.injury - 100.0 * hours * EffectWorld.value_at("regenerate", k.strength))
		if p.injury <= 0.0:
			if k.worst >= 20.0 and k.worst_ev >= 0:
				w.event("healed_fast", [person], w.map.place_of(p.pos), [k.worst_ev, k.ev], {"known": k.id, "from": roundi(k.worst), "look": look_of(person, "regenerate")})
			k.worst = 0.0
			k.worst_ev = -1


## How many times harder this person is to hurt than most people.
func tough(person: int) -> float:
	var k := _of(person)
	return EffectWorld.value_at("tough", k.strength) if not k.is_empty() and k.does.has("tough") else 1.0


static func name_of(id: String) -> String:
	return EffectWorld.catalog()[id].name


## "Telepathy, 18 out of 100", and what that lets them do.
static func words(d: Dictionary) -> String:
	return "%s, %d out of 100 (%s)" % [name_of(d.known), d.strength, ", ".join(d.uses)]
