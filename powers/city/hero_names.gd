class_name HeroNames
extends RefCounted
## How a vigilante becomes a hero. People who saw a mask do good tell others about it, one talk at a time. When
## there are enough deeds, and enough of the city has seen or heard of one, people start to say "hero".
## It is lost when the mask kills someone, beats up the wrong person, or changes sides.
## Numbers are in data/parts.json under "hero_name".

const KINDS := ["told_of_mask", "called_hero", "hero_no_more"]

var habits: PowerHabits
var w: Object


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	w = habits.w


func _rules() -> Dictionary:
	return PowerParts.data().hero_name


## {know: {person: event they know it from}, ev: the event that made them a hero, or -1}
func _of(persona: int) -> Dictionary:
	var all: Dictionary = habits.powers.state.get_or_add("names", {})
	return all.get_or_add(persona, {"know": {}, "ev": -1, "day": {}})


func is_hero(persona: int) -> bool:
	return persona >= 0 and _of(persona).ev >= 0


## Deeds that worked: robbers they stopped, and stolen money they brought back.
func deeds(x: Dictionary) -> Array:
	return x.deeds.filter(func(e: int) -> bool: return w.events[e].kind != "fight" or w.events[e].d.winner == x.wearer)


## Everyone alive who has seen or heard of one of those deeds.
func who_knows(x: Dictionary) -> Array:
	return _of(x.id).know.keys().filter(func(id: int) -> bool: return w.people[id].status != "dead")


func step() -> void:
	for x: Dictionary in w.personas:
		var known := _of(x.id)
		if not x.active:
			if known.ev >= 0:
				_lose(x, known, _last(["mask_down", "death", "turned"], x.wearer))
			continue
		var done := deeds(x)
		for ev: int in done:
			for id: int in w.events[ev].seen:
				if id != x.wearer and not known.know.has(id):
					known.know[id] = ev
		if done.is_empty() or x.name == "":
			continue
		_talk(x, known)
		if known.ev < 0 and done.size() >= int(_rules().deeds) and who_knows(x).size() >= float(_rules().share) * _others(x):
			var tipped: int = who_knows(x).back()
			known.ev = w.event("called_hero", [x.wearer], w.map.place_of(w.people[tipped].pos), done + [known.know[tipped]],
					{"name": x.name, "deeds": done.size(), "know": who_knows(x).size(), "of": _others(x)})


func _others(x: Dictionary) -> int:
	return w.people.filter(func(p: Object) -> bool: return p.status != "dead" and p.id != x.wearer).size()


## Someone who knows of a deed is beside someone who does not. Each person brings it up at most twice a day.
func _talk(x: Dictionary, known: Dictionary) -> void:
	for id: int in who_knows(x):
		var p: Object = w.people[id]
		var today: Array = known.day.get(id, [w.day(), 0])
		if today[0] != w.day():
			today = [w.day(), 0]
		if today[1] >= int(_rules().talks_a_day) or not _can_talk(p) or w.rng.randf() > float(_rules().chance):
			continue
		for q: Object in w.people:
			if q.id == id or q.id == x.wearer or known.know.has(q.id) or not _can_talk(q) or p.rel.get(q.id, 0.0) < 0.0 or not w.reached(p, q):
				continue
			known.know[q.id] = w.event("told_of_mask", [id, q.id], w.map.place_of(p.pos), [known.know[id]], {"name": x.name})
			known.day[id] = [w.day(), today[1] + 1]
			break


func _can_talk(p: Object) -> bool:
	return p.status == "free" and not p.hidden and not habits.busy(p)


func _last(kinds: Array, who: int) -> int:
	for i in range(w.events.size() - 1, -1, -1):
		if w.events[i].kind in kinds and w.events[i].who[0] == who:
			return i
	return -1


func _lose(x: Dictionary, known: Dictionary, why: int) -> void:
	var was: int = known.ev
	known.ev = -1
	# Someone who stops because they are hurt, or dies, is still remembered as a hero.
	if why >= 0 and (w.events[why].kind == "turned" or w.events[why].kind == "mask_down" and w.events[why].d.why in ["killed", "wrong"]):
		w.event("hero_no_more", [x.wearer], -1, [why, was], {"name": x.name})


static func tell(e: Dictionary, name: String, other: String) -> String:
	match e.kind:
		"told_of_mask":
			return "%s tells %s what %s did." % [name, other, e.d.name]
		"called_hero":
			return "%d of %d people have seen or heard what %s has done. They start to say hero." % [e.d.know, e.d.of, e.d.name]
	return "Nobody calls %s a hero any more." % e.d.name
