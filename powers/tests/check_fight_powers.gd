extends SceneTree
## Two people in the real city are given powers from above, and one picks a fight. Everything after that is the simulation.
## godot --headless --path . -s powers/tests/check_fight_powers.gd -- FIRST LAST [ID STRENGTH ID STRENGTH] [tell]

var _failed := 0


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	var pairs: Array = [[a[2], int(a[3]), a[4], int(a[5])]] if a.size() > 5 else [
			["force_blast", 30, "metal_skin", 30], ["force_blast", 60, "metal_skin", 45], ["speed", 40, "metal_skin", 40], ["speed", 60, "force_blast", 50], ["lightning", 25, "speed", 30], ["fire", 30, "metal_skin", 30], ["fire", 90, "force_blast", 70]]
	var fights := 0
	var totals := {"shots": 0, "missed": 0, "smashed": 0, "bystanders": 0, "deaths": 0, "broken_by_misses": 0, "farthest": 0.0}
	for number in range(int(a[0]) if a.size() > 0 else 1, (int(a[1]) if a.size() > 1 else 4) + 1):
		for pair: Array in pairs:
			_one(number, pair, totals, "tell" in a)
			fights += 1
	if a.size() < 6:
		_in_a_crowd()
	print("%d fights %s" % [fights, totals])
	print("%d problems" % _failed)
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  - ", what)


func _one(number: int, pair: Array, totals: Dictionary, tell: bool) -> void:
	var w: RefCounted = load("res://sim/world.gd").new()
	var story: RefCounted = load("res://sim/story.gd").new(w)
	w.start(number)
	w.run_days(1)
	while w.hour() < 17.0:
		w.step()
	var able: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and p.injury < 5.0 and p.persona < 0)
	var me: Object = able[0]
	var foe: Object = able[1]
	var gift: int = w.habits.gift(me.id, pair[0], pair[1])
	w.habits.gift(foe.id, pair[2], pair[3])
	_check(w.events[gift].kind == "gift" and w.powers.state.known[me.id].strength == pair[1], "the gift is not logged as one")
	for p: Object in [me, foe]:
		w.stop(p)
		p.energy = 90.0
	me.pos = w.places[w.first_of("grocery")].front
	foe.pos = me.pos
	for d in range(6, 0, -1):
		if w.map.walkable(me.pos + Vector2i(d, 0)):
			foe.pos = me.pos + Vector2i(d, 0)
			break
	w.brawl.start(me, foe, [gift], "grudge")
	var f: Dictionary = w.fights[-1]
	var before := [me.energy, foe.energy]
	while f.on:
		w.step()
	var who := "seed %d %s against %s" % [number, pair[0], pair[2]]
	var shots := {me.id: 0, foe.id: 0}
	for e: Dictionary in w.events.slice(f.start):
		if e.t > w.tick or (e.d.get("beat", -1) < 0):
			continue
		if e.kind == "smashed":
			totals.smashed += 1
			_check(not e.causes.is_empty() and w.events[e.causes[0]].kind in ["blow", "bystander", "car_thrown"], "%s: something broke and no blow did it" % who)
			var by: Dictionary = w.events[e.causes[0]]
			_check(e.d.has("power") == (by.d.get("move", "") == "power" and not by.d.hit), "%s: a wall broken by a miss is told as a body going through it" % who)
			if e.d.has("power"):
				totals.broken_by_misses += 1
				_check(e.who == [by.who[0]] and story.line(e).contains(" misses with "), "%s: %s" % [who, story.line(e)])
				if tell:
					print("   %3d  %s" % [e.d.beat, story.line(e)])
		elif e.kind == "bystander" and e.d.has("power"):
			totals.bystanders += 1
			_check(e.who[0] in w.events[e.causes[1]].d.struck.people, "%s: a bystander is not in the shot that hit them" % who)
		elif e.kind == "death":
			totals.deaths += 1
		elif e.kind == "blow":
			totals.farthest = maxf(totals.farthest, e.d.get("metres", 0.0))
			if e.d.move != "power":
				continue
			totals.shots += 1
			shots[e.who[0]] += 1
			totals.missed += int(not e.d.hit)
			_check(e.d.look.did.size() >= 1 and e.d.look.power == e.d.known and e.d.look.did[0].to.size() == 1, "%s: a shot nobody could draw" % who)
			_check(e.d.hit == (foe.id in e.d.struck.people or me.id in e.d.struck.people), "%s: hit and struck disagree" % who)
			_check(e.d.hit or e.d.dmg == 0, "%s: a miss that hurts" % who)
			if tell:
				print("   %3d  %s" % [e.d.beat, story.line(e)])
	for i in 2:
		var p: Object = [me, foe][i]
		_check(shots[p.id] == 0 or p.energy < before[i], "%s: shots that cost nothing" % who)
		_check(w.map.walkable(p.pos), "%s: somebody ends up inside a wall" % who)
	if tell:
		print(who, ": ", story.line(w.events.filter(func(e: Dictionary) -> bool: return e.kind == "fight")[-1]))
	w.close()


## People stood close by, only for this test: a burst has to reach some of them, and they have to know who did it.
func _in_a_crowd() -> void:
	var hurt := 0
	for number in range(1, 26):
		var w: RefCounted = load("res://sim/world.gd").new()
		w.start(number)
		w.run_days(1)
		while w.hour() < 12.0:
			w.step()
		var able: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and p.persona < 0)
		var at: Vector2i = w.places[w.first_of("grocery")].front
		for p: Object in able.slice(0, 7):
			w.stop(p)
			p.pos = at
			p.energy = 90.0
		w.habits.gift(able[0].id, "force_blast", 60)
		var cause: int = w.habits.gift(able[1].id, "metal_skin", 60)
		w.brawl.start(able[0], able[1], [cause], "grudge")
		while w.fights[-1].on:
			w.step()
		for e: Dictionary in w.events:
			if e.kind == "bystander" and e.d.has("power"):
				hurt += 1
				_check(e.d.dmg > 0 and w.people[e.who[0]].hurt_ev >= 0, "a bystander was hit and is not hurt")
				_check(w.people[e.who[0]].status == "dead" or w.people[e.who[0]].grudges.any(func(g: Dictionary) -> bool: return g.ev == e.id), "a bystander forgives a blast at once")
		w.close()
	_check(hurt > 0, "no burst ever reaches a bystander")
	print("     %d bystanders caught in 25 crowds" % hurt)
