class_name PowerGenerator
extends RefCounted
## Builds powers as plain dictionaries. All randomness comes from the generator passed in,
## so the city can hand over its own world.rng and stay replayable.


## fixed can pin any of: source, verb, target, shape, cost, rank.
static func make(rng: RandomNumberGenerator, fixed: Dictionary = {}) -> Dictionary:
	var d := PowerParts.data()
	for attempt in 500:
		var p := {
			"source": fixed.get("source", PowerParts.pick_weighted(rng, d.sources)),
			"verb": fixed.get("verb", PowerParts.pick(rng, d.verbs.keys())),
			"target": fixed.get("target", PowerParts.pick(rng, d.targets.keys())),
			"shape": fixed.get("shape", PowerParts.pick_weighted(rng, d.shapes)),
			"cost": fixed.get("cost", PowerParts.pick_weighted(rng, d.costs)),
			"flaws": [],
			"rank": int(fixed.get("rank", int(PowerParts.pick_weighted(rng, d.limits.start_rank_weights)))),
			"practice": 0,
			"look": _make_look(rng),
			"item": -1,
			"parent": -1,
		}
		_fill_flaws(rng, p)
		if problems(p).is_empty():
			return p
	push_error("No valid power fits %s" % [fixed])
	return {}


## Every reason this power is not allowed. An empty list means it is valid.
static func problems(p: Dictionary) -> Array[String]:
	var d := PowerParts.data()
	var out: Array[String] = []
	var source: Dictionary = d.sources[p.source]
	if not source.targets.is_empty() and p.target not in source.targets:
		out.append("%s cannot affect %s" % [source.name, p.target])
	if not source.costs.is_empty() and p.cost not in source.costs:
		out.append("%s cannot have the cost %s" % [source.name, p.cost])
	if p.rank > int(source.max_rank):
		out.append("%s stops at rank %d" % [source.name, int(source.max_rank)])
	if p.flaws.size() < int(PowerParts.rank_info(p.rank).flaws):
		out.append("too few flaws for rank %d" % p.rank)
	var kinds: Array = p.flaws.map(func(f: Dictionary) -> String: return f.kind)
	if p.rank >= 3 and "weak_material" not in kinds:
		out.append("rank %d needs a weak material" % p.rank)
	for flaw: Dictionary in p.flaws:
		if p.target == "metal" and flaw.kind == "weak_material" and flaw.material in d.metals:
			out.append("a metal power cannot be weak to metal")
	for ban: Dictionary in d.banned:
		if _matches_ban(p, kinds, ban):
			out.append(ban.why)
	return out


## Practice only comes from real use. Returns true if the power went up a rank.
static func practise(rng: RandomNumberGenerator, p: Dictionary, points: int) -> bool:
	p.practice += points
	var need: Array = PowerParts.data().limits.practice_to_rank
	var next: int = p.rank + 1
	if next >= need.size() or next > int(PowerParts.data().sources[p.source].max_rank):
		return false
	if p.practice < int(need[next]):
		return false
	p.rank = next
	_fill_flaws(rng, p)
	return true


## Changes exactly one part. The verb and target stay, so people still recognise it.
static func mutate(rng: RandomNumberGenerator, p: Dictionary) -> Dictionary:
	var d := PowerParts.data()
	for attempt in 500:
		var next := p.duplicate(true)
		var part: String = PowerParts.pick(rng, ["shape", "cost", "flaw", "look"])
		match part:
			"shape", "cost":
				next[part] = PowerParts.pick_weighted(rng, d[part + "s"])
			"flaw":
				next.flaws.remove_at(rng.randi_range(0, next.flaws.size() - 1))
				_fill_flaws(rng, next)
			"look":
				next.look = _make_look(rng)
		if next != p and problems(next).is_empty():
			return next
	return p


## A child may get the same verb or the same target at rank 1. Empty means nothing passed on.
static func inherit(rng: RandomNumberGenerator, parent: Dictionary, parent_id: int) -> Dictionary:
	if rng.randf() >= float(PowerParts.data().sources[parent.source].inherit):
		return {}
	var keep: String = PowerParts.pick(rng, ["verb", "target"])
	var child := make(rng, {"source": "mutation", keep: parent[keep], "rank": 1})
	child.look.color = parent.look.color
	child.parent = parent_id
	return child


## What each held power adds up to. The city must refuse a power that breaks these.
static func can_add(held: Array, extra: Dictionary) -> bool:
	var limits: Dictionary = PowerParts.data().limits
	var total: int = extra.rank
	for p: Dictionary in held:
		total += p.rank
	return held.size() < int(limits.max_powers_per_person) and total <= int(limits.max_total_rank)


## Only uses what witnesses noticed. clues may hold: verb, target, color, effect, sound.
## An empty result means nobody saw enough to name them.
static func street_name(rng: RandomNumberGenerator, clues: Dictionary, used: Array = []) -> String:
	var words: Dictionary = PowerParts.data().names
	var fronts: Array = []
	var backs: Array = []
	if clues.has("color"):
		fronts.append(words.color[clues.color])
	if clues.has("effect"):
		fronts.append_array(words.effect[clues.effect])
	if clues.has("sound"):
		fronts.append(words.sound[clues.sound])
	if clues.has("verb"):
		backs.append_array(words.verb[clues.verb])
	if clues.has("target"):
		backs.append_array(words.target[clues.target])
	if fronts.is_empty() or backs.is_empty():
		var only: Array = fronts + backs
		return "" if only.is_empty() else "The " + str(PowerParts.pick(rng, only))
	for attempt in 60:
		var name := "%s %s" % [PowerParts.pick(rng, fronts), PowerParts.pick(rng, backs)]
		if name not in used and name not in words.taken:
			return name
	return ""


static func one_line(p: Dictionary) -> String:
	var d := PowerParts.data()
	var flaws: Array = p.flaws.map(func(f: Dictionary) -> String: return flaw_text(f))
	return "%s + %s + %s + %s + %s" % [d.verbs.keys()[d.verbs.keys().find(p.verb)].capitalize(),
			p.target, p.shape, d.costs[p.cost].name.to_lower(), " and ".join(flaws)]


static func flaw_text(flaw: Dictionary) -> String:
	if flaw.kind == "weak_material":
		return "weak to " + str(flaw.material)
	return str(PowerParts.data().flaws[flaw.kind].name).to_lower()


static func _make_look(rng: RandomNumberGenerator) -> Dictionary:
	var look: Dictionary = PowerParts.data().look
	return {
		"color": PowerParts.pick(rng, look.colors),
		"effect": PowerParts.pick(rng, look.effects.keys()),
		"body": PowerParts.pick(rng, look.bodies),
		"sound": PowerParts.pick(rng, look.sounds),
	}


static func _fill_flaws(rng: RandomNumberGenerator, p: Dictionary) -> void:
	var d := PowerParts.data()
	var have: Array = p.flaws.map(func(f: Dictionary) -> String: return f.kind)
	if p.rank >= 3 and "weak_material" not in have:
		p.flaws.append(_make_flaw(rng, p, "weak_material"))
		have.append("weak_material")
	for attempt in 200:
		if p.flaws.size() >= int(PowerParts.rank_info(p.rank).flaws):
			return
		var kind := PowerParts.pick_weighted(rng, d.flaws)
		if kind in have:
			continue
		var banned: bool = d.banned.any(func(ban: Dictionary) -> bool:
			return ban.has("flaw") and _matches_ban(p, [kind], ban))
		if not banned:
			p.flaws.append(_make_flaw(rng, p, kind))
			have.append(kind)


static func _make_flaw(rng: RandomNumberGenerator, p: Dictionary, kind: String) -> Dictionary:
	if kind != "weak_material":
		return {"kind": kind}
	var d := PowerParts.data()
	var choices: Array = d.materials.filter(func(m: String) -> bool:
		return p.target != "metal" or m not in d.metals)
	return {"kind": kind, "material": PowerParts.pick(rng, choices)}


static func _matches_ban(p: Dictionary, flaw_kinds: Array, ban: Dictionary) -> bool:
	for key: String in ban:
		if key == "flaw" and ban.flaw not in flaw_kinds:
			return false
		if key in ["verb", "target", "shape", "cost"] and p[key] != ban[key]:
			return false
	return true
