class_name UseReport
extends RefCounted
## Uses a catalog power in the test world and reports what really changed, by comparing before and after.
## The film and the tests draw from this, so they can never show more than the power did.

const NOT_SEEN := ["past", "id", "name"]


## [{effect, says, people, places, items}] for each effect that changed something. Always-on effects are held, not used.
static func use(w: EffectWorld, id: String, index: int, strength: float) -> Array:
	var u: Dictionary = EffectWorld.catalog()[id].uses[index]
	var out: Array = []
	for effect: String in u.calls:
		if not EffectWorld.effects().has(effect):
			continue
		if EffectWorld.effects()[effect].always_on:
			out.append({"effect": effect, "says": EffectWorld.effects()[effect].does, "always": true, "people": [], "places": [], "items": []})
			continue
		var before := _copy(w)
		var says := EffectMaker.new(w).make(0, effect, EffectWorld.value_in(u, effect, strength), strength)
		if says != "":
			out.append(_changed(w, before, effect, says))
	return out


## The first scene where the use does something, like EffectScene.show: [world, report].
static func try_scenes(id: String, index: int, strength: float) -> Array:
	var best: Array = [EffectScene.make(0), []]
	for setup in EffectScene.SETUPS:
		var w := EffectScene.make(setup)
		var did := use(w, id, index, strength)
		if did.size() > best[1].size():
			best = [w, did]
	return best


static func _copy(w: EffectWorld) -> Dictionary:
	return {"people": w.people.duplicate(true), "places": w.places.duplicate(true), "items": w.items.duplicate(true)}


static func _changed(w: EffectWorld, before: Dictionary, effect: String, says: String) -> Dictionary:
	var out := {"effect": effect, "says": says, "always": false, "people": [], "places": [], "items": []}
	for list: String in ["people", "places", "items"]:
		var now: Array = w.get(list)
		for i in now.size():
			if i >= before[list].size():
				continue  # new since then, such as a copy of the user
			for key: String in now[i]:
				if key not in NOT_SEEN and now[i][key] != before[list][i].get(key):
					out[list].append(i)
					break
	# Learning something changes only the user, but it is about somebody.
	for b: Dictionary in w.people[0].beliefs.slice(before.people[0].beliefs.size()):
		for key: String in ["mind", "person", "powers_of", "dead"]:
			if b.get("fact", {}).has(key) and int(b.fact[key]) not in out.people:
				out.people.append(int(b.fact[key]))
		if b.get("fact", {}).has("item"):
			out.items.append(int(b.fact.item))
	out.people.erase(0)
	# It worked, but on someone who was already like that, such as holding a held person.
	if out.people.is_empty() and out.places.is_empty() and out.items.is_empty() and _same(w.people[0], before.people[0]):
		for p: Dictionary in w.people:
			if p.id != 0 and p.at == w.people[0].at and not p.dead:
				out.people.append(p.id)
				break
	return out


static func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.keys().all(func(key: String) -> bool: return key in NOT_SEEN or a[key] == b.get(key))
