class_name HeroMaker
extends RefCounted
## Makes whole heroes and villains: what they are, what they can do, what stops them, and a name.
## All randomness comes from the generator passed in. The same seed always makes the same person.

const SIDES := {"protect": "hero", "revenge": "vigilante", "profit": "villain", "rule": "villain"}


## fixed can pin: kind, set, tier, side.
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
		var fits: Array = SIDES.keys().filter(func(c: String) -> bool: return SIDES[c] == fixed.side)
		choice = PowerParts.pick(rng, fits)
	var side: String = SIDES[choice]
	var tier: int = fixed.get("tier", _tier(rng, rule.tiers))
	var h := {"kind": kind, "person": person, "push": push, "choice": choice, "side": side, "tier": tier, "set": "",
			"powers": [], "skills": [], "gear": [], "flaws": [], "cash": rng.randi_range(int(rule.money[0]), int(rule.money[1]))}
	h.why = str(PowerParts.pick(rng, d.vigilante if side == "vigilante" else rule[side]))
	if rule.powers[1] > 0:
		_add_powers(rng, h, rule, fixed)
	for id: String in _some(rng, rule.skills_from, rule.skills):
		h.skills.append({"id": id, "tier": tier})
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
	if h.powers.is_empty() and h.gear.is_empty() and h.skills.is_empty():
		out.append("can do nothing special")
	if rule.powers[1] == 0 and not h.powers.is_empty():
		out.append("%s must not have powers" % h.kind)
	if h.powers.size() > 4:
		out.append("too many powers")
	if rule.powers[1] > 0 and h.powers.is_empty():
		out.append("%s needs a power" % h.kind)
	if not h.powers.is_empty() and h.flaws.size() < int(PowerParts.rank_info(h.tier).flaws):
		out.append("not enough weaknesses")
	var ids: Array = (h.powers + h.gear + h.skills).map(func(a: Dictionary) -> String: return a.id)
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
			"flaws": h.flaws.duplicate(true), "cash": h.cash, "nerve": 0.8, "sharp": 0.7})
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
		h.powers.append({"id": id, "tier": h.tier})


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
	if h.powers.is_empty():
		return
	var ids: Array = h.powers.map(func(a: Dictionary) -> String: return a.id)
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
			"icon": HeroWorld.ability(_all(h)[0].id).icon, "build": rng.randf()}


static func _alias(rng: RandomNumberGenerator, h: Dictionary, rule: Dictionary, used: Array) -> String:
	var words: Array = []
	for a: Dictionary in _all(h):
		words.append_array(HeroWorld.ability(a.id).words)
	for attempt in 80:
		var word: String = PowerParts.pick(rng, words)
		var name := "The " + word if rng.randf() < 0.3 else "%s %s" % [PowerParts.pick(rng, rule.fronts), word]
		if name not in used and name not in HeroWorld.data().taken:
			return name
	return ""


static func _all(h: Dictionary) -> Array:
	return h.powers + h.gear + h.skills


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
