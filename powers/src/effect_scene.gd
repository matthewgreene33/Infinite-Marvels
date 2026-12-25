class_name EffectScene
extends RefCounted
## The small street where every use of every power is tried. User is person 0.

const SETUPS := 3


## The user, a gunman with a power, a neighbor, someone far away, someone hurt and someone just dead.
## Each setup makes a different kind of trouble, because no single scene has room for every effect.
static func make(setup: int) -> EffectWorld:
	var w := EffectWorld.new()
	w.add_spot("street", [1, 2, 3, 4, 5, 6])
	w.add_spot("bank", [0], "locked", true)
	w.add_spot("roof", [0], "high")
	w.add_spot("river", [0], "water")
	w.add_spot("closed road", [0])
	w.places[4].blocked = true
	w.add_spot("yard", [0, 7])
	w.add_spot("bar", [0], "", true)
	for i in range(7, 100):
		w.add_spot("road %d" % i, [5 if i == 7 else i - 1] + ([i + 1] if i < 99 else []))
	w.add_person("the user", 0, {"level": 0.6, "gifts": [{"effect": "sight", "value": 0.0, "strength": 1.0}]})
	w.add_person("the gunman", 0, {"level": 0.9, "sharp": 0.2, "nerve": 0.1, "gifts": [{"effect": "leap", "value": 2.0, "strength": 20.0}]})
	w.add_person("the neighbor", 5)
	w.add_person("a stranger", 7)
	w.add_person("the bystander", 0, {"level": 0.5})
	w.add_person("the drinker", 6)
	w.people[0].taken = {"blow": 1, "fire": 1}
	w.people[1].sins = 1
	w.people[4].rel = {0: 40.0}
	w.people[4].taken = {"blow": 1}
	w.people[3].rel = {0: 30.0}
	w.add_item("pistol", "iron", -1, 1, ["p", 1])
	w.add_item("window pane", "glass", 0, -1, ["l", 0])
	var car := w.add_item("car", "iron", 0, -1, ["l", 0])
	w.items[car].heavy = true
	var theft := w.add_event("robbery", [3], 0)
	w.add_belief(0, theft, -1, 0.7)
	w.add_belief(1, theft, 3, 0.7)
	w.plans.append({"leader": 1, "target": 0, "at": 30})
	w.places[0].fire.level = 0.3
	w.events[theft].d = {"amt": 200, "undone": false}
	w.places[0].grid.level = 1.0
	w.night = false
	match setup:
		1:  # night, trouble and sickness
			w.places[0].dark.level = 0.8
			w.places[0].grid.level = 0.0
			w.people[4].poison = 0.2
			w.people[4].st.asleep = 999
			w.people[0].ladder = [{"id": "stretch", "strength": 20.0}]
			w.people[1].form = "afraid"
			w.items[0].level = 0.4
		2:  # a death a moment ago, a stolen face, a hidden neighbor
			w._remember(w.people[4])
			w.people[4].dead = true
			w.people[4].level = 0.0
			w.people[4].died = 0
			w.people[4].killer = 3
			w.people[1].face = 3
			w.places[0].flood = 999
	return w


## What happens when person 0 uses this, in the first setup where it does something: a list of sentences.
static func show(calls: Array, values: Dictionary, strength: float) -> Array:
	var out: Array = []
	for effect: String in calls:
		if EffectWorld.effects()[effect].always_on:
			continue
		var value: float = values.get(effect, EffectWorld.value_at(effect, strength))
		for setup in SETUPS:
			var says := EffectMaker.new(make(setup)).make(0, effect, value, strength)
			if says != "":
				out.append(says)
				break
	return out
