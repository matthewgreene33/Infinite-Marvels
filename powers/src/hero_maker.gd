class_name HeroMaker
extends RefCounted
## Makes whole heroes and villains: what they are, what they can do, what stops them, and a name.
## All randomness comes from the generator passed in. The same seed always makes the same person.

## Revenge can go either way: an honest person goes after the guilty, anyone else goes too far.
const SIDES := {"protect": ["hero"], "revenge": ["hero", "villain"], "profit": ["villain"], "rule": ["villain"]}
## Each side has two levels. Nobody starts at the second one.
const LEVELS := {"hero": ["vigilante", "hero"], "villain": ["crook", "villain"]}


## fixed can pin: kind, set, tier, side. "seen" lists catalog powers to leave out if there are others. Powers come from the catalog, unless a set or "classic" is asked for.
static func make(rng: RandomNumberGenerator, fixed: Dictionary = {}, used: Array = []) -> Dictionary:
	var d := HeroWorld.data()
	var kind: String = fixed.get("kind", PowerParts.pick(rng, d.kinds.keys()))
	var rule: Dictionary = d.kinds[kind]
	var push: String = PowerParts.pick(rng, rule.pushes)
	var person := OriginMaker.make_person(rng)
	if not rule.jobs.is_empty():
		person.job = PowerParts.pick(rng, rule.jobs)
	var choice := _choose(person, push)
	if fixed.has("side"):
		var fits: Array = SIDES.keys().filter(func(c: String) -> bool: return fixed.side in SIDES[c])
		choice = PowerParts.pick(rng, fits)
	var side: String = SIDES[choice][0]
	if choice == "revenge":
		side = fixed.get("side", "hero" if person.honesty >= 0.5 else "villain")
	var tier: int = fixed.get("tier", _tier(rng, rule.tiers))
	var h := {"kind": kind, "person": person, "push": push, "choice": choice, "side": side, "tier": tier, "set": "",
			"powers": [], "ladder": [], "skills": [], "gear": [], "flaws": [], "cash": rng.randi_range(int(rule.money[0]), int(rule.money[1]))}
	h.why = str(PowerParts.pick(rng, d.revenge if choice == "revenge" and side == "hero" else rule[side]))
	h.merge(_standing(rng, side, tier))
	if rule.powers[1] > 0:
		if fixed.has("set") or fixed.get("classic", false) or EffectWorld.catalog().is_empty():
			_add_powers(rng, h, rule, fixed)
		else:
			_add_ladder(rng, h, rule, fixed.get("seen", []))
	for id: String in _some(rng, rule.skills_from, rule.skills):
		h.skills.append({"id": id, "tier": _around(rng, tier)})
	_add_gear(rng, h, rule)
	_add_flaws(rng, h)
	h.look = _look(rng, h, rule)
	h.alias = _alias(rng, h, rule, used)
	return h


## Why a hero is not allowed. An empty list means it is fine.
static func problems(h: Dictionary) -> Array[String]:
	var d := HeroWorld.data()
	var rule: Dictionary = d.kinds[h.kind]
	var out: Array[String] = []
	if h.powers.is_empty() and h.ladder.is_empty() and h.gear.is_empty() and h.skills.is_empty():
		out.append("can do nothing special")
	if rule.powers[1] == 0 and not (h.powers + h.ladder).is_empty():
		out.append("%s must not have powers" % h.kind)
	if (h.powers + h.ladder).size() > 4:
		out.append("too many powers")
	if rule.powers[1] > 0 and (h.powers + h.ladder).is_empty():
		out.append("%s needs a power" % h.kind)
	if not (h.powers + h.ladder).is_empty() and h.flaws.size() < int(PowerParts.rank_info(h.tier).flaws):
		out.append("not enough weaknesses")
	var ids: Array = _all(h).map(func(a: Dictionary) -> String: return a.id)
	for id: String in ids:
		if ids.count(id) > 1:
			out.append("%s twice" % id)
	if h.cash < 0:
		out.append("spent money they do not have")
	if h.alias == "" or h.alias in d.taken:
		out.append("no name of their own")
	return out


## Puts a hero into a test world. Their gear is already paid for.
static func place(world: HeroWorld, h: Dictionary, at: int) -> int:
	var id := world.add_person(h.alias, at, {"powers": h.powers.duplicate(true), "skills": h.skills.duplicate(true),
			"flaws": h.flaws.duplicate(true), "ladder": h.ladder.duplicate(true), "cash": h.cash, "nerve": 0.8, "sharp": 0.7})
	for g: Dictionary in h.gear:
		world.buy(id, g.id, g.tier, true)
	return id


## Like OriginMaker.choose, but going back to a normal life is not on the table.
static func _choose(person: Dictionary, push: String) -> String:
	var scores: Dictionary = OriginMaker.choose(person, push).scores
	var best := "protect"
	for choice: String in SIDES:
		if scores[choice] > scores[best]:
			best = choice
	return best


## How established someone is. Level comes only from deeds and from how many people know and believe in
## them (or fear them), never from how strong they are. Stronger people have usually been at it longer.
static func _standing(rng: RandomNumberGenerator, side: String, tier: int) -> Dictionary:
	var deeds := rng.randi_range(0, 9) + rng.randi_range(0, 8) * tier
	var known := clampi(roundi(deeds * rng.randf_range(1.5, 4.5)), 0, 95)
	return {"deeds": deeds, "known": known, "level": level_of(side, deeds, known)}


static func level_of(side: String, deeds: int, known: int) -> String:
	var needs: Dictionary = HeroWorld.data().level_needs
	return LEVELS[side][1 if deeds >= int(needs.deeds) and known >= int(needs.known) else 0]


## Nobody is equally good at everything: a second gift is often one level weaker.
static func _around(rng: RandomNumberGenerator, tier: int) -> int:
	return maxi(1, tier - int(rng.randf() < 0.45))


static func _tier(rng: RandomNumberGenerator, weights: Array) -> int:
	return int(PowerParts.pick_weighted(rng, {"1": weights[0], "2": weights[1], "3": weights[2], "4": weights[3]}))


static func _add_powers(rng: RandomNumberGenerator, h: Dictionary, rule: Dictionary, fixed: Dictionary) -> void:
	var d := HeroWorld.data()
	var ids: Array = []
	if rule.sets == ["*"] and not fixed.has("set"):
		ids = _some(rng, d.classics.keys(), [2, 3])
	else:
		h.set = fixed.get("set", PowerParts.pick(rng, rule.sets if rule.sets != ["*"] else d.sets.keys()))
		var theme: Dictionary = d.sets[h.set]
		ids = theme.must.duplicate()
		var room := maxi(0, mini(4, int(rule.powers[1]) + 1) - ids.size())
		ids.append_array(_some(rng, theme.maybe, [mini(1, room), room]))
	for id: String in ids:
		h.powers.append({"id": id, "tier": h.tier if h.powers.is_empty() else _around(rng, h.tier)})


## One to four powers from the catalog. Half the time they follow a known theme, otherwise they come from one group.
## Well-known powers come up more often. Only powers that already do something in the test world are given out.
static func _add_ladder(rng: RandomNumberGenerator, h: Dictionary, rule: Dictionary, seen: Array) -> void:
	var d := HeroWorld.data()
	var all := EffectWorld.catalog()
	var ids: Array = []
	if rng.randf() < 0.5 and rule.sets != ["*"]:
		h.set = PowerParts.pick(rng, rule.sets)
		var wanted: Array = d.sets[h.set].must + _some(rng, d.sets[h.set].maybe, [0, 1])
		for classic: String in wanted:
			ids.append_array(all.keys().filter(func(id: String) -> bool: return all[id].classic == classic))
	else:
		var weights := {}
		for id: String in all:
			if all[id].group not in rule.get("not_groups", []) and EffectWorld.works(id, 0):
				weights[id] = [0.0, 6.0, 3.0, 1.0][all[id].fame] * (0.01 if id in seen else 1.0)
		ids.append(PowerParts.pick_weighted(rng, weights))
		var group: String = all[ids[0]].group
		for i in rng.randi_range(int(rule.powers[0]), int(rule.powers[1])) - 1:
			var close := {}
			for id: String in weights:
				if id not in ids:
					close[id] = weights[id] * (4 if all[id].group == group else 1)
			ids.append(PowerParts.pick_weighted(rng, close))
	for id: String in ids.slice(0, 4):
		h.ladder.append({"id": id, "strength": strength_in(rng, h.tier if h.ladder.is_empty() else _around(rng, h.tier))})


## Somewhere from 1 to 100, inside the band of a tier.
static func strength_in(rng: RandomNumberGenerator, tier: int) -> int:
	var bands := [[5, 25], [26, 50], [51, 75], [76, 100]]
	return rng.randi_range(bands[tier - 1][0], bands[tier - 1][1])


## People who build or buy their gear start with the best thing they can pay for. Others were issued it.
static func _add_gear(rng: RandomNumberGenerator, h: Dictionary, rule: Dictionary) -> void:
	var issued: bool = rule.powers[1] > 0
	var wanted := _some(rng, rule.gear_from, rule.gear)
	if h.kind == "armor":
		wanted.erase("powered_armor")
		wanted.push_front("powered_armor")
	for id: String in wanted:
		for tier in range(h.tier, 0, -1):
			var price := 0 if issued else HeroWorld.price_of(id, tier)
			if price <= h.cash:
				h.cash -= price
				h.gear.append({"id": id, "tier": tier, "price": price})
				break


static func _add_flaws(rng: RandomNumberGenerator, h: Dictionary) -> void:
	if (h.powers + h.ladder).is_empty():
		return
	var ids: Array = h.powers.map(func(a: Dictionary) -> String: return a.id)
	ids.append_array(h.ladder.map(func(a: Dictionary) -> String: return EffectWorld.catalog()[a.id].classic))
	var metal := ids.has("magnet") or ids.has("claws")
	var likes_dark := ids.any(func(id: String) -> bool: return id in ["shadow", "invisible", "senses", "see_through", "weather"])
	for attempt in 100:
		if h.flaws.size() >= int(PowerParts.rank_info(h.tier).flaws):
			return
		var kind := "weak_material" if h.tier >= 3 and h.flaws.is_empty() else PowerParts.pick_weighted(rng, PowerParts.data().flaws)
		if h.flaws.any(func(f: Dictionary) -> bool: return f.kind == kind) or (likes_dark and kind == "needs_sight"):
			continue
		h.flaws.append(PowerGenerator._make_flaw(rng, {"target": "metal" if metal else "self"}, kind))


static func _look(rng: RandomNumberGenerator, h: Dictionary, rule: Dictionary) -> Dictionary:
	var colors: Array = PowerParts.data().look.colors
	var main: String = PowerParts.pick(rng, colors)
	return {"color": main, "second": PowerParts.pick(rng, colors.filter(func(c: String) -> bool: return c != main)),
			"head": PowerParts.pick(rng, rule.heads), "body": PowerParts.pick(rng, rule.body),
			"cape": rng.randf() < (0.55 if rule.body != ["metal"] and h.kind != "armor" else 0.0),
			"icon": _icon(_all(h)[0]), "build": rng.randf()}


static func _alias(rng: RandomNumberGenerator, h: Dictionary, rule: Dictionary, used: Array) -> String:
	var words: Array = []
	for a: Dictionary in _all(h):
		words.append_array(_words(a.id))
	if words.is_empty():
		words = HeroWorld.data().spare_words
	for attempt in 80:
		var word: String = PowerParts.pick(rng, words)
		var name := "The " + word if rng.randf() < 0.3 else "%s %s" % [PowerParts.pick(rng, rule.fronts), word]
		if name not in used and name not in HeroWorld.data().taken:
			return name
	return ""


static func _all(h: Dictionary) -> Array:
	return h.powers + h.ladder + h.gear + h.skills


static func _icon(a: Dictionary) -> String:
	if not a.has("strength"):
		return HeroWorld.ability(a.id).icon
	var power: Dictionary = EffectWorld.catalog()[a.id]
	return HeroWorld.data().classics[power.classic].icon if power.classic != "" else HeroWorld.data().group_icons.get(power.group, "star")


## Words a name can be made from. A catalog power lends the names of its own uses, if they sound like one.
static func _words(id: String) -> Array:
	if not EffectWorld.catalog().has(id):
		return HeroWorld.ability(id).words
	var power: Dictionary = EffectWorld.catalog()[id]
	if power.classic != "":
		return HeroWorld.data().classics[power.classic].words
	return power.uses.map(func(u: Dictionary) -> String: return u.name).filter(func(n: String) -> bool: return n in HeroWorld.data().name_words)


static func _some(rng: RandomNumberGenerator, from: Array, count: Array) -> Array:
	var left := from.duplicate()
	var out: Array = []
	for i in rng.randi_range(int(count[0]), int(count[1])):
		if left.is_empty():
			break
		var next: String = PowerParts.pick(rng, left)
		left.erase(next)
		out.append(next)
	return out
