class_name OriginMaker
extends RefCounted
## Example people for showing powers. The city will use its own residents instead.
## The useful part to keep is choose(): the same push sends different people different ways.


static func make_person(rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary = PowerParts.data().people
	var person := {
		"name": "%s %s" % [PowerParts.pick(rng, d.first), PowerParts.pick(rng, d.last)],
		"age": rng.randi_range(18, 64),
		"job": PowerParts.pick(rng, d.jobs),
	}
	for trait_name: String in d.traits:
		person[trait_name] = snappedf(clampf(rng.randfn(0.5, 0.2), 0.0, 1.0), 0.01)
	return person


## Scores every choice and takes the highest. No dice: the reasons can be shown to the player.
## person may be a dictionary or one of the city's own people.
static func choose(person: Variant, push: String, pull := 0.0) -> Dictionary:
	var d := PowerParts.data()
	var pressure: Dictionary = d.pushes[push].adds
	var scores := {}
	var best := ""
	for choice: String in d.choices:
		var rule: Dictionary = d.choices[choice]
		var score := float(rule.base)
		for key: String in rule.from:
			score += float(rule.from[key]) * float(pressure.get(key, 0.0))
		for key: String in rule.traits:
			score += float(rule.traits[key]) * float(person.get(key))
		if choice == "carry_on":
			score -= pull
		scores[choice] = snappedf(score, 0.01)
		if best == "" or scores[choice] > scores[best]:
			best = choice
	return {"choice": best, "scores": scores}


## A scheme has to fit both the motive and what the power is good for.
static func pick_scheme(rng: RandomNumberGenerator, choice: String, power: Dictionary) -> String:
	var d := PowerParts.data()
	if not d.schemes.has(choice):
		return ""
	var fits: Array = PowerParts.cell(power.verb, power.target).uses.filter(
			func(use: String) -> bool: return d.schemes[choice].has(use))
	return "" if fits.is_empty() else str(d.schemes[choice][PowerParts.pick(rng, fits)])


## One full example: person, push, power, choice, a first use tried in the sandbox, and the name it earned.
static func make_example(rng: RandomNumberGenerator, used_names: Array = []) -> Dictionary:
	var d := PowerParts.data()
	var person := make_person(rng)
	var push: String = PowerParts.pick(rng, d.pushes.keys().filter(func(p: String) -> bool: return not d.pushes[p].adds.is_empty()))
	var power := PowerGenerator.make(rng, {"source": PowerParts.pick(rng, d.pushes[push].sources)})
	var decision := choose(person, push)
	var out := {"person": person, "push": push, "power": power, "choice": decision.choice, "scores": decision.scores,
			"scheme": pick_scheme(rng, decision.choice, power), "costume": "", "deed": "", "street_name": ""}
	if decision.choice == "carry_on":
		return out
	out.costume = "%s and %s" % [PowerParts.pick(rng, d.costumes.base), PowerParts.pick(rng, d.costumes.mask)]
	var scene := DemoScene.build(person.name)
	DemoScene.suit(scene, power.verb, power.target)
	var ev: Dictionary = scene.world.cast(power, scene.user, scene.aim)
	out.deed = scene.world.tell(ev)
	out.street_name = PowerGenerator.street_name(rng, clues_from(ev, power), used_names)
	return out


## What onlookers could tell from this one event.
static func clues_from(ev: Dictionary, power: Dictionary) -> Dictionary:
	if ev.seen.is_empty():
		return {}
	var clues := {"color": power.look.color, "effect": power.look.effect, "sound": power.look.sound}
	if not ev.d.changes.is_empty():
		clues.verb = power.verb
		clues.target = power.target
	return clues
