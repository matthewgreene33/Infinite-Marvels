extends SceneTree
## godot --headless --path . -s tests/run_tests.gd

var _failed := 0
var _checks := 0


func _init() -> void:
	for test: String in ["_every_mix_does_something", "_generated_powers_are_valid", "_same_seed_same_power",
			"_costs_run_out", "_flaws_stop_powers", "_powers_have_limits", "_reach", "_growth", "_objects_can_be_stolen",
			"_borrowed_effects_end", "_names", "_choices", "_strength_scale"]:
		var before := _failed
		call(test)
		print("%s %s" % ["ok  " if _failed == before else "FAIL", test.trim_prefix("_").replace("_", " ")])
	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		if _failed <= 30:
			print("  - ", what)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _plain(verb: String, target: String, shape: String, rank := 1, cost := "tires") -> Dictionary:
	return {"source": "mutation", "verb": verb, "target": target, "shape": shape, "cost": cost, "flaws": [],
			"rank": rank, "practice": 0, "item": -1, "parent": -1,
			"look": {"color": "teal", "effect": "sparks", "body": "", "sound": "a purr"}}


## The doc's rule: every verb and target must have a real effect. Compares what the rest of
## a city would notice with and without the power, at the weakest rank and at the strongest.
func _every_mix_does_something() -> void:
	var d := PowerParts.data()
	var mixes := 0
	for verb: String in d.verbs:
		for target: String in d.targets:
			for shape: String in d.shapes:
				if d.banned.any(func(b: Dictionary) -> bool: return b.get("shape") == shape and b.target == target):
					continue
				mixes += 1
				for rank: int in [1, 4]:
					var scene := DemoScene.build()
					DemoScene.suit(scene, verb, target)
					var before: Dictionary = scene.world.consequences()
					var ev: Dictionary = scene.world.cast(_plain(verb, target, shape, rank), scene.user, scene.aim)
					_check(not ev.d.changes.is_empty(), "%s %s %s rank %d changed nothing: %s" % [verb, target, shape, rank, ev.d.stopped])
					# Witnesses remembering the event is not an effect of the power itself.
					for person: Dictionary in scene.world.people:
						person.beliefs = person.beliefs.filter(func(b: Dictionary) -> bool: return b.ev != ev.id)
					_check(scene.world.consequences() != before, "%s %s %s rank %d: nobody would notice" % [verb, target, shape, rank])
	print("     %d verb, target and shape mixes tried" % mixes)


func _generated_powers_are_valid() -> void:
	var seen := {}
	for i in 20000:
		var p := PowerGenerator.make(_rng(i))
		_check(not p.is_empty() and PowerGenerator.problems(p).is_empty(), "seed %d: %s" % [i, PowerGenerator.problems(p)])
		seen[[p.source, p.verb, p.target, p.shape, p.cost, p.flaws]] = true
	print("     20000 seeds gave %d different mixes before looks" % seen.size())


func _same_seed_same_power() -> void:
	for i in 500:
		_check(PowerGenerator.make(_rng(i)) == PowerGenerator.make(_rng(i)), "seed %d differs" % i)


func _costs_run_out() -> void:
	for cost: String in PowerParts.data().costs:
		for rank: int in [1, 2, 3, 4]:
			var scene := DemoScene.build()
			var uses := 0
			while uses < 50 and scene.world.cast(_plain("shield", "self", "touch", rank, cost), scene.user).d.stopped == "":
				uses += 1
			_check(uses >= 1 and uses <= 9, "%s at rank %d allows %d uses in a row" % [cost, rank, uses])


func _flaws_stop_powers() -> void:
	var spoil := {
		"weak_material": func(w: PowerSandbox, _u: Dictionary) -> void: w.add_item("salt bag", "salt", 0, -1, ["o", 0]),
		"needs_sight": func(w: PowerSandbox, _u: Dictionary) -> void: w.places[0].grid.level = 0.0,
		"fails_angry": func(_w: PowerSandbox, u: Dictionary) -> void: u.anger = 0.9,
		"needs_hands": func(_w: PowerSandbox, u: Dictionary) -> void: u.bound = true,
		"fails_hurt": func(_w: PowerSandbox, u: Dictionary) -> void: u.level = 0.4,
		"fails_crowd": func(w: PowerSandbox, _u: Dictionary) -> void:
			for i in 6:
				w.add_person("passer-by", 0),
	}
	for kind: String in PowerParts.data().flaws:
		var p := _plain("heal", "people", "touch")
		p.flaws = [{"kind": kind, "material": "salt"}]
		var fine := DemoScene.build()
		_check(not fine.world.cast(p, fine.user).d.changes.is_empty(), "%s fails without its trigger" % kind)
		var scene := DemoScene.build()
		spoil[kind].call(scene.world, scene.world.people[scene.user])
		var ev: Dictionary = scene.world.cast(p, scene.user)
		_check(ev.d.changes.is_empty() and not ev.d.flaw.is_empty(), "%s does not stop the power" % kind)
		_check(scene.world.people[1].beliefs.back().fact.has("flaw"), "a witness did not learn about %s" % kind)


## No power may touch money, raise the dead, act on two places' worth of victims or be free of decay.
func _powers_have_limits() -> void:
	for i in 4000:
		var p := PowerGenerator.make(_rng(i), {"rank": 1 + i % 3})
		var scene := DemoScene.build()
		var w: PowerSandbox = scene.world
		w.people[2].dead = true
		w.people[2].level = 0.0
		var ev: Dictionary = w.cast(p, scene.user, scene.aim)
		_check(w.people.slice(0, 4).all(func(o: Dictionary) -> bool: return o.cash == 40), "seed %d moved money" % i)
		_check(w.people[2].dead and w.people[2].level == 0.0, "seed %d raised the dead" % i)
		_check(ev.d.changes.size() <= int(PowerParts.rank_info(p.rank).max_targets), "seed %d hit too many" % i)
	var scene := DemoScene.build()
	var p := _plain("break", "people", "touch")
	var last := 1.0
	for i in 3:
		var before: float = scene.world.people[1].level
		scene.world.cast(p, scene.user)
		var harm: float = before - scene.world.people[1].level
		_check(harm < last, "repeat %d did not weaken" % i)
		last = harm
	var double := DemoScene.build()
	double.world.cast(_plain("copy", "self", "touch"), double.user, double.aim)
	var twin: int = double.world.people.size() - 1
	_check(double.world.cast(p, twin).d.stopped != "", "a double used a power")
	var strong := {"rank": 4}
	_check(not PowerGenerator.can_add([strong], {"rank": 2}), "rank 4 plus rank 2 allowed")
	_check(PowerGenerator.can_add([strong], {"rank": 1}), "rank 4 plus rank 1 refused")


func _reach() -> void:
	var scene := DemoScene.build()
	_check(scene.world.cast(_plain("break", "electricity", "touch", 4), scene.user, {"place": 2}).d.stopped != "", "touch reached another place")
	_check(scene.world.cast(_plain("break", "electricity", "beam", 2), scene.user, {"place": 2}).d.stopped == "", "beam did not reach next door")
	_check(scene.world.cast(_plain("break", "electricity", "beam", 2), scene.user, {"place": 4}).d.stopped != "", "beam reached too far")
	scene = DemoScene.build()
	scene.world.places[2].blocked = true
	_check(scene.world.cast(_plain("break", "electricity", "summon", 2), scene.user, {"place": 4}).d.stopped != "", "helper crossed a blocked street")
	_check(not scene.world.cast(_plain("move", "self", "touch", 2), scene.user, {"to": 4}).d.changes.is_empty(), "moving yourself was stopped by a block")


func _growth() -> void:
	for i in 2000:
		var rng := _rng(i)
		var p := PowerGenerator.make(rng, {"rank": 1})
		var verb_target: String = p.verb + p.target
		var top := int(PowerParts.data().sources[p.source].max_rank)
		for step in 200:
			PowerGenerator.practise(rng, p, 1)
		_check(p.rank == top, "seed %d stopped at rank %d of %d" % [i, p.rank, top])
		_check(PowerGenerator.problems(p).is_empty(), "seed %d grew into %s" % [i, PowerGenerator.problems(p)])
		var m := PowerGenerator.mutate(rng, p)
		_check(m != p and m.verb + m.target == verb_target and PowerGenerator.problems(m).is_empty(), "seed %d mutated badly" % i)
	var passed := 0
	for i in 2000:
		var parent := PowerGenerator.make(_rng(i), {"source": "mutation"})
		var child := PowerGenerator.inherit(_rng(i + 90000), parent, 7)
		if not child.is_empty():
			passed += 1
			_check(child.rank == 1 and child.parent == 7 and (child.verb == parent.verb or child.target == parent.target), "seed %d bad child" % i)
	_check(passed > 600 and passed < 800, "inherited %d of 2000, expected about 700" % passed)


func _objects_can_be_stolen() -> void:
	var scene := DemoScene.build()
	var w: PowerSandbox = scene.world
	var p := _plain("break", "fire", "touch")
	p.item = w.add_item("strange lens", "glass", -1, scene.user, ["p", scene.user])
	w.items[p.item].power = p
	_check(w.cast(p, scene.user).d.stopped == "", "holder could not use the lens")
	w.items[p.item].holder = 1
	_check(w.cast(p, scene.user).d.stopped != "", "user kept the power after the theft")
	_check(w.cast(p, 1).d.stopped == "", "the thief could not use the lens")
	w.items[p.item].level = 0.0
	_check(w.cast(p, 1).d.stopped != "", "a broken lens still works")


func _borrowed_effects_end() -> void:
	for pair: Array in [["shield", "self"], ["control", "people"], ["change", "people"], ["change", "electricity"], ["copy", "people"], ["control", "memory"]]:
		var scene := DemoScene.build()
		var w: PowerSandbox = scene.world
		var watch := ["guard", "controller", "form", "face", "order"]
		var read := func() -> Array:
			var out: Array = []
			for slots: Dictionary in w.people + w.places.map(func(pl: Dictionary) -> Dictionary: return pl.grid) + [w.people[1].beliefs[0], w.people[2].beliefs[0]]:
				out.append(watch.map(func(k: String) -> Variant: return slots.get(k)))
			return out
		var before: Array = read.call()
		w.cast(_plain(pair[0], pair[1], "touch"), scene.user, scene.aim)
		w.cast(_plain(pair[0], pair[1], "touch"), scene.user, scene.aim)
		_check(read.call() != before, "%s %s did not start" % pair)
		w.advance(11)
		_check(read.call() == before, "%s %s never ended" % pair)


func _names() -> void:
	var used: Array = []
	for i in 300:
		var rng := _rng(i)
		var p := PowerGenerator.make(rng)
		var name := PowerGenerator.street_name(rng, {"color": p.look.color, "effect": p.look.effect, "sound": p.look.sound, "verb": p.verb, "target": p.target}, used)
		_check(name != "" and name not in used, "seed %d: no fresh name" % i)
		used.append(name)
	_check(PowerGenerator.street_name(_rng(1), {}) == "", "named by nobody")


func _choices() -> void:
	var d := PowerParts.data()
	var count := {}
	for i in 8000:
		var rng := _rng(i)
		var push: String = d.pushes.keys()[i % d.pushes.size()]
		var choice: String = OriginMaker.choose(OriginMaker.make_person(rng), push).choice
		count[choice] = count.get(choice, 0) + 1
		if not count.has(push):
			count[push] = {}
		count[push][choice] = count[push].get(choice, 0) + 1
	print("     choices over 8000 pushes: ", count)
	for choice: String in d.choices:
		_check(count.get(choice, 0) > 240, "almost nobody picks %s" % choice)
	_check(count.carry_on > 4000, "most people should carry on")
	for push: String in d.pushes:
		if d.pushes[push].adds.is_empty():
			continue  # nothing happened to them, so there is nothing to be led by
		_check(count[push].size() >= 3, "%s always leads the same way" % push)
	for cell: String in d.cells:
		for choice: String in d.schemes:
			_check(d.cells[cell].uses.any(func(u: String) -> bool: return d.schemes[choice].has(u)), "%s has no use for %s" % [cell, choice])


## Shared with force/: more practice or a higher rank is never weaker, and it stays between 10 and 100.
func _strength_scale() -> void:
	var before := 0.0
	for rank in range(1, 5):
		for practice in [0, 12, 40, 120, 240, 999]:
			if practice < int(PowerParts.data().limits.practice_to_rank[rank]):
				continue
			var p := _plain("break", "self", "touch", rank)
			p.practice = practice
			var now := PowerParts.strength(p)
			_check(now >= 10.0 and now <= 100.0, "rank %d practice %d has strength %.1f" % [rank, practice, now])
			_check(now >= PowerParts.strength(_plain("break", "self", "touch", rank)), "practice made rank %d weaker" % rank)
			before = maxf(before, now)
	_check(PowerParts.strength(_plain("break", "self", "touch")) == 10.0 and before == 100.0, "the scale does not run from 10 to 100")
	_check(PowerParts.hit_kind(_plain("break", "self", "touch")) == "throw" and PowerParts.hit_kind(_plain("sense", "fire", "touch")) == "", "wrong kind of hit")
	var tough := _plain("shield", "self", "touch", 4)
	tough.practice = 240
	_check(is_equal_approx(PowerParts.toughness(tough), 60.0) and PowerParts.toughness(_plain("break", "self", "touch")) == 1.0, "wrong toughness")
