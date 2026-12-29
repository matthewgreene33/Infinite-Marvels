class_name KnownPowers
extends RefCounted
## Powers from data/catalog.json, held by people in the real city. Most who have one have just one, at a strength from
## 1 to 100. A rare few have up to four: the first is their main power, and the others are in `more`, each at its own strength. Every use they have unlocked, and that the city can really show, becomes something they can do.
## A use counts only if every effect it needs is in DOES. Nothing else about a power is claimed.
## All state is in powers.state.known: {person: {id, strength, ev, does, last, worst, worst_ev, more, best}}.
## `does` covers all their powers together. For how strong an effect is, or which power it comes from, ask by().

## Effect -> the verb and target that carry it out in city_powers.gd. An empty verb works all the time by itself.
const DOES := {
	"teleport": ["move", "self"], "pull_metal": ["move", "metal"], "disarm": ["move", "metal"], "wound": ["break", "people"],
	"cut_power": ["break", "electricity"], "disguise": ["copy", "people"], "heal": ["heal", "people"],
	"wipe_memory": ["break", "memory"], "false_memory": ["change", "memory"], "read_mind": ["sense", "memory"],
	"sleep": ["lull", "people"], "calm": ["calm", "people"], "fog": ["cloud", "sky"], "rain": ["cloud", "sky"],
	"regenerate": ["", ""], "no_sleep": ["", ""], "strength": ["", ""], "tough": ["", ""], "speed": ["", ""], "dodge": ["", ""],
	"blast": ["", ""], "shock": ["", ""], "throw": ["", ""],
	"break_thing": ["break", "metal"], "control_mind": ["control", "people"],
	"machine": ["break", "electricity"], "move_thing": ["move", "metal"], "change_thing": ["break", "metal"], "tunnel": ["break", "metal"], "storm": ["cloud", "sky"],
	"ignite": ["", ""], "fly": ["", ""], "carry": ["", ""], "soft_landing": ["", ""],
}
const NEEDS_FIGHTS := ["strength", "tough", "speed", "dodge", "blast", "shock", "throw", "ignite", "fly", "carry", "soft_landing"]  # only the new fights use these
const SUITS := {
	"protect": ["heal", "read_mind", "calm", "sleep", "wound", "disarm", "pull_metal", "strength", "tough", "speed", "blast", "shock", "fly"],
	"revenge": ["wound", "regenerate", "strength", "tough", "speed", "blast", "shock", "fly"],
	"profit": ["teleport", "disguise", "wipe_memory", "false_memory", "fog", "rain", "sleep", "cut_power", "strength", "tough", "speed", "fly"],
	"rule": ["teleport", "disguise", "wipe_memory", "false_memory", "fog", "sleep", "cut_power", "strength", "tough", "blast"],
}
## What city/fight_tricks.gd carries out. It needs the lines in city/tricks_patch.diff.
const IN_FIGHTS := ["bind", "paralyze", "freeze", "petrify", "heavy_other", "plants", "poison", "blind", "deafen", "charm", "panic", "illusion",
		"slow_time", "stop_time", "teleport_other", "block_power", "take_power", "quake", "wind", "scream", "choke", "drain_life",
		"invisible", "shield_self", "heavy_self", "reflect", "shrink_self", "grow_self", "phase", "luck", "spikes", "strong_mind",
		"fireproof", "shockproof", "coldproof", "poisonproof", "no_air", "escape", "leap", "climb", "helper", "double", "copy_power", "read_power", "anger", "age_other", "shrink_other", "stretch",
		"shield_others", "skill", "adapt", "rage", "sun_fed", "fans", "join", "catch_fall", "judge", "pay_in_blood", "sickness", "curse", "tempt", "slick", "banish", "swap_power", "peace"]
## Groups whose powers cross a room. Everything else needs to be at arm's length, apart from the powers below.
const FROM_AFAR := ["fighting", "elements", "mind", "magic", "things", "powers", "reality", "space, time and chance"]
## What city/life_tricks.gd carries out, outside fights. It needs the lines in city/tricks_patch.diff too.
const IN_LIFE := {
	"sight": 1, "hearing": 1, "true_sight": 1, "night_sight": 1, "danger_sense": 1, "see_future": 1, "track": 1, "see_past": 1, "read_object": 1,
	"find_metal": 1, "ask_dead": 1, "animals": 1, "talk_mind": 1, "darkness": 1, "light": 1, "silence": 1, "haste": 1, "portal": 1, "wall": 1, "move_car": 1,
	"cure": 1, "boost_power": 1, "lend_power": 1, "give_power": 1, "mend_thing": 1, "make_thing": 1, "undying": 1, "revive": 1, "no_food": 1, "quench": 1, "rewind": 1, "flood": 1, "swim": 1,
	"recall": 1, "shortcut": 1, "link": 1, "come_back": 1, "good_driver": 1, "confess": 1, "dream": 1, "possess": 1, "hide": 1, "hide_others": 1, "everyone": 1, "rumor": 1,
	"awaken": 1, "random_power": 1, "snow": 1, "change_past": 1, "sense_hurt": 1, "take_wounds": 1, "teach": 1,
}
const FROM_AFAR_TOO := ["breath_weapon", "dragon", "acid", "spikes", "strong_breath", "glow", "ink", "stench", "scent_charm", "voice_copy", "smoke_cloud",
		"animals", "lines", "like_spider", "like_eel", "gorgon", "demon", "mermaid", "ghost", "fairy", "body_light", "body_lightning", "body_fire", "body_sand",
		"body_crystal", "body_swarm", "body_junk", "wake_dead", "sickness", "flesh", "soul", "grow_things", "shrink_things", "robot_body", "big_spirit", "sea_monster",
		"godlike", "vampire", "teleport", "portals", "banish", "summon", "wings", "jets", "wire_travel", "swap_places", "explode_self"]
const TOUCH := ["drain"]
const MOST := 4  # powers one person can hold
const TILES_PER_STREET := 20.0
const HOUR := 720.0
const RUN := 4.0  # metres a second, for anybody
const RUNNING := ["flee", "chase", "respond"]

var powers: CityPowers
var w: Object


func _init(city_powers: CityPowers) -> void:
	powers = city_powers
	w = city_powers.link.world


func _of(person: int) -> Dictionary:
	return powers.state.known.get(person, {})


## The power behind this effect: whichever of theirs does it best. It reads like the entry of somebody with that one power.
static func by(k: Dictionary, effect: String) -> Dictionary:
	var all: Dictionary = k.get("main", k)
	var which: int = all.get("best", {}).get(effect, -1)
	return _part(all, which)


## One of their powers by its id. The main one if they do not have it.
static func one(k: Dictionary, id: String) -> Dictionary:
	var all: Dictionary = k.get("main", k)
	for i in all.get("more", []).size():
		if all.more[i].id == id and all.id != id:
			return _part(all, i)
	return all


## Every power of theirs, the main one first.
static func each(k: Dictionary) -> Array:
	return [] if k.is_empty() else range(-1, k.get("more", []).size()).map(func(i: int) -> Dictionary: return _part(k, i))


static func _part(all: Dictionary, which: int) -> Dictionary:
	return all if which < 0 else all.more[which].merged({"does": all.does, "main": all})


func _fights() -> bool:
	return w.brawl != null and w.brawl.has_method("strength")


func _shows(use: Dictionary) -> bool:
	if use.calls.any(func(e: String) -> bool: return e in IN_FIGHTS or IN_LIFE.has(e)) and not w.has_method("hidden_from"):
		return false  # a city without the lines these need
	return not use.calls.is_empty() and use.missing.is_empty() and use.calls.all(func(e: String) -> bool:
		return (DOES.has(e) or e in IN_FIGHTS or IN_LIFE.has(e)) and (e not in NEEDS_FIGHTS or _fights()) and (e != "fly" or w.map.has_method("roof_height")))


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


## One more power beside what they have. The same one again makes it stronger instead. False if there is no room for it.
func add(person: int, id: String, strength: int, source: String, cause: int) -> bool:
	var k := _of(person)
	if k.is_empty():
		give(person, id, strength, source, cause)
		return true
	var had := one(k, id)
	if had.id == id:
		stronger(person, id, strength / 2)
		return true
	if k.get("more", []).size() >= MOST - 1:
		return false
	k.get_or_add("more", []).append({"id": id, "strength": strength, "ev": cause, "source": source})
	_unlock(person)
	return true


## Everything that somebody else could do, for as long as they have it.
func give_all(person: int, theirs: Dictionary, source: String, cause: int) -> void:
	give(person, theirs.id, theirs.strength, source, cause)
	for other: Dictionary in theirs.get("more", []):
		add(person, other.id, other.strength, source, cause)


## Raises one of their powers. Returns the new uses by name.
func stronger(person: int, id: String, points: int) -> Array:
	var k := _of(person)
	var part: Dictionary = k
	for other: Dictionary in k.get("more", []):
		if other.id == id:
			part = other
	part.strength = clampi(part.strength + points, 1, 100)
	return _unlock(person)


## A power that goes well with what they have: from a set that belongs together, or else from the same family. "" if none.
func fits(person: int, strength: int) -> String:
	var mine: Array = each(_of(person)).map(func(p: Dictionary) -> String: return p.id)
	var all := EffectWorld.catalog()
	var kinds: Array = mine.map(func(id: String) -> String: return str(all[id].get("classic", "")))
	var weights := {}
	for theme: Dictionary in HeroWorld.data().sets.values():
		if theme.must.any(func(c: String) -> bool: return c in kinds) or theme.maybe.any(func(c: String) -> bool: return c in kinds):
			for id: String in all:
				if str(all[id].get("classic", "")) in theme.must + theme.maybe:
					weights[id] = 4.0 if all[id].classic in theme.must else 2.0
	for id: String in all:
		if mine.any(func(m: String) -> bool: return all[m].group == all[id].group):
			weights[id] = weights.get(id, 0.0) + {1: 0.4, 2: 0.2}.get(int(all[id].fame), 0.1)
	for id: String in weights.keys():
		if id in mine or uses_of(id, strength).is_empty():
			weights.erase(id)
	return "" if weights.is_empty() else PowerParts.pick_weighted(w.rng, weights)


## Adds what this strength unlocks, and brings what they already had up to it. Returns the new uses by name.
func _unlock(person: int) -> Array:
	var k := _of(person)
	var added: Array = []
	var uses: Array = uses_of(k.id, k.strength)
	if k.has("more"):
		k.best = {}
		var most := {}
		for i in range(-1, k.more.size()):
			var part: Dictionary = k if i < 0 else k.more[i]
			for use: Dictionary in uses_of(part.id, part.strength):
				if i >= 0:
					uses.append(use)
				for effect: String in use.calls:
					if part.strength > most.get(effect, 0):
						most[effect] = part.strength
						k.best[effect] = i
	for use: Dictionary in uses:
		for effect: String in use.calls:
			if not k.does.has(effect):
				if use.name not in added:
					added.append(use.name)
				k.does[effect] = _add(person, effect) if DOES.get(effect, ["", ""])[0] != "" else -1
	for effect: String in k.does:
		if k.does[effect] >= 0:
			var part := by(k, effect)
			powers.state.powers[k.does[effect]].merge({"strength": part.strength, "rank": 1 if part.strength <= 25 else 2, "known": part.id}, true)
	if k.does.has("strength"):
		powers.state.strong[person] = by(k, "strength").strength
	if k.does.has("speed"):
		powers.state.fast[person] = by(k, "speed").strength
	return added


## A boost to their main power that comes or goes. What the new strength does not unlock is out of reach again.
func set_strength(person: int, strength: int) -> void:
	var k := _of(person)
	k.strength = strength
	var still: Array = []
	for part: Dictionary in each(k):
		for use: Dictionary in uses_of(part.id, part.strength):
			still.append_array(use.calls)
	for effect: String in k.does.keys():
		if effect not in still:
			powers.state.held[person].erase(k.does[effect])
			k.does.erase(effect)
	for pair: Array in [["strength", "strong"], ["speed", "fast"]]:
		if not k.does.has(pair[0]):
			powers.state[pair[1]].erase(person)
	_unlock(person)


func _add(person: int, effect: String) -> int:
	var k := by(_of(person), effect)
	var starter: Dictionary = PowerParts.data().starter
	var near: bool = effect in ["wound", "heal", "sleep"] and (effect == "heal" or not from_afar(k.id))
	var p := {"id": powers.state.powers.size(), "from_event": k.ev, "source": k.source, "verb": DOES[effect][0], "target": DOES[effect][1],
			"shape": "aura" if effect == "calm" else ("touch" if near else "beam"), "cost": "tires", "rank": 1, "practice": 0,
			"flaws": [{"kind": PowerParts.pick(w.rng, starter.flaws)}], "look": PowerGenerator._make_look(w.rng), "item": -1, "parent": -1,
			"known": k.id, "effect": effect, "strength": k.strength}
	powers.state.powers.append(p)
	powers.state.held[person] = powers.powers_of(person) + [p.id]
	return p.id


static func from_afar(id: String) -> bool:
	return id in FROM_AFAR_TOO or EffectWorld.catalog()[id].group in FROM_AFAR and id not in TOUCH


## How far a use reaches in tiles, or -1 where the shape decides.
static func reach(p: Dictionary) -> int:
	if p.effect in ["teleport", "disarm", "pull_metal", "cut_power", "machine", "move_thing"]:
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
	var k := by(_of(person), effect)
	return look(k.id, k.strength, effect, w.people[person].pos, []) if k.get("does", {}).has(effect) else {}


static func value(p: Dictionary) -> float:
	return EffectWorld.value_at(p.effect, p.strength)


## Every time it works they get a little better at it, and now and then that unlocks something.
func practise(person: int, ev: int) -> void:
	var k := _of(person)
	if k.is_empty():
		return
	k = one(k, w.events[ev].d.get("known", k.id))  # the one they used
	if k.strength >= 100:
		return
	var added := stronger(person, k.id, 1)
	k = one(_of(person), k.id)
	if not added.is_empty():
		w.event("power_grew", [person], w.map.place_of(w.people[person].pos), [ev], {"known": k.id, "strength": k.strength, "uses": added})


## Metres a second flat out, from 5 at strength 1 to 537 at 100. Super speed comes on top of an ordinary run.
static func run_speed(strength: float) -> float:
	return RUN + EffectWorld.value_at("speed", strength) * TILES_PER_STREET * 2.0 / 60.0


## How hard a shot shoves, in kg m/s. A fist gets its push from the strength scale. A shot weighs nothing, so it starts
## from nothing: at 30 it knocks someone back about 4 metres, at 50 about 30, and at 100 it pushes as hard as strength 100.
## Flames shove far less than what bursts.
static func shot_push(effect: String, strength: float) -> float:
	return 5180.0 * pow(strength / 100.0, 2.2) * {"throw": 1.0, "blast": 0.8, "wind": 0.6, "ignite": 0.12}.get(effect, 0.0)


## Somebody's clothes catch fire. It keeps burning them until it is out, whatever the fight does.
func set_alight(person: int, by: int, ev: int, strength: float) -> void:
	var on: Dictionary = powers.state.burning.get_or_add(person, {"by": by, "ev": ev, "since": w.tick, "dmg": 0, "hot": 0.0})
	on.hot = maxf(on.hot, EffectWorld.value_at("ignite", strength))


## One tick of burning. They drop and roll, and rain helps.
func burn() -> void:
	for person: int in powers.state.burning.keys():
		var on: Dictionary = powers.state.burning[person]
		var p: Object = w.people[person]
		if p.status != "dead":
			var dmg := maxi(1, int((2.0 + 10.0 * on.hot) * w.rng.randf_range(0.6, 1.2) / tough(person)))
			on.dmg += dmg
			if p.injury + dmg >= 95.0:
				w.death.die(p, w.people[on.by], on.ev, "fire", "")
			p.injury = minf(90.0, p.injury + dmg)
			p.hurt_ev = on.ev
			on.rolled = on.get("rolled", false) or not p.path.is_empty() and not p.act.has("car")  # they stop where they are, see LifeTricks.pace()
			for f: Dictionary in w.fights:  # nobody fights on while their clothes burn: they drop and roll
				if f.on and f.wait.has(person):
					f.wait[person] = maxi(f.wait[person], 3)
					on.rolled = true
		for o: Object in w.people:
			if _of(o.id).get("does", {}).has("quench") and o.status == "free" and not w.asleep(o) and w.can_see(o, p.pos) and w.rng.randf() < EffectWorld.value_at("quench", by(_of(o.id), "quench").strength):
				on.quenched = true
				on.quencher = o.id
				break
		var wet: bool = w.sky.kind in ["rain", "storm"] and w.map.place_of(p.pos) < 0
		if p.status == "dead" or on.has("quenched") or w.rng.randf() < 0.3 + 0.3 * p.sharp + (0.2 if on.get("rolled", false) else 0.0) + (0.25 if wet else 0.0):
			powers.state.burning.erase(person)
			if p.status != "dead":
				w.event("fire_out", [person, on.by], w.map.place_of(p.pos), [on.ev], {"dmg": on.dmg, "ticks": w.tick - on.since + 1, "rain": wet, "quenched": on.has("quenched"), "quencher": on.get("quencher", -1), "rolled": on.get("rolled", false)})


## Metres a second that somebody else's power adds.
func habits_hurry(person: int) -> float:
	return powers.state.hasted[person].more * TILES_PER_STREET * 2.0 / 60.0 if powers.state.hasted.has(person) else 0.0


## Called on every tick the city does not skip: whoever runs, runs as fast as they can. A tick is 5 seconds.
func run() -> void:
	for person: int in powers.state.fast.keys() + powers.state.hasted.keys():
		var p: Object = w.people[person]
		if p.act.get("k", "") in RUNNING and not p.path.is_empty() and p.status == "free":
			p.act.speed = maxi(p.act.get("speed", 0), int((run_speed(powers.state.fast.get(person, 0.0)) if powers.state.fast.has(person) else RUN) * 5.0 + habits_hurry(person) * 5.0 / w.TILE_METRES))


## Effects that never stop: healing fast and hardly tiring.
func step() -> void:
	for person: int in powers.state.known:
		var k := _of(person)
		var p: Object = w.people[person]
		var hours: float = (w.tick - k.last) / HOUR
		k.last = w.tick
		if p.status == "dead" or hours <= 0.0:
			continue
		if k.does.has("no_food"):
			p.hunger = maxf(0.0, p.hunger - 6.0 * hours * (1.0 - 4.0 / EffectWorld.value_at("no_food", by(k, "no_food").strength) * 0.9))
		if k.does.has("no_sleep") and not w.asleep(p) and p.status == "free":
			p.energy = minf(100.0, p.energy + 4.8 * hours * maxf(0.0, 1.0 - 100.0 / 4.8 / EffectWorld.value_at("no_sleep", by(k, "no_sleep").strength)))
		if not k.does.has("regenerate") or p.injury <= 0.0:
			continue
		if p.injury > k.worst:
			k.worst = p.injury
			k.worst_ev = p.hurt_ev
		p.injury = maxf(0.0, p.injury - 100.0 * hours * EffectWorld.value_at("regenerate", by(k, "regenerate").strength))
		if p.injury <= 0.0:
			if k.worst >= 20.0 and k.worst_ev >= 0:
				w.event("healed_fast", [person], w.map.place_of(p.pos), [k.worst_ev, by(k, "regenerate").ev], {"known": by(k, "regenerate").id, "from": roundi(k.worst), "look": look_of(person, "regenerate")})
			k.worst = 0.0
			k.worst_ev = -1


## How many times harder this person is to hurt than most people.
func tough(person: int) -> float:
	var k := _of(person)
	return EffectWorld.value_at("tough", by(k, "tough").strength) if not k.is_empty() and k.does.has("tough") else 1.0


static func name_of(id: String) -> String:
	return EffectWorld.catalog()[id].name


## "Telepathy, 18 out of 100", and what that lets them do.
static func words(d: Dictionary) -> String:
	return "%s, %d out of 100 (%s)" % [name_of(d.known), d.strength, ", ".join(d.uses)]
