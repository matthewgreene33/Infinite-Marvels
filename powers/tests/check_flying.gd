extends SceneTree
## People who can fly, in fights in the real city. Counts what flight really did, and checks that height is real.
## godot --headless --path . -s powers/tests/check_flying.gd -- FIRST LAST [ID STRENGTH ID STRENGTH] [tell]

const FISTS := ["strike", "shove", "clinch", "takedown", "tackle", "throw", "slam", "pin", "disarm"]
var _failed := 0


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	var pairs: Array = [[a[2], int(a[3]), a[4], int(a[5])]] if a.size() > 5 else [
			["flight", 8, "", 0], ["flight", 30, "", 0], ["flight", 55, "strength", 40], ["flight", 80, "force_blast", 50], ["flight", 90, "flight", 60], ["dragon", 97, "metal_skin", 60]]
	for pair: Array in pairs:
		var totals := {"fights": 0, "won": 0, "dives": 0, "hits": 0, "drops": 0, "falls": 0, "highest_fall": 0.0, "roof": 0, "flew_off": 0, "died": 0, "shots_up": 0}
		for number in range(int(a[0]) if a.size() > 0 else 1, (int(a[1]) if a.size() > 1 else 8) + 1):
			_one(number, pair, totals, "tell" in a)
		print("%s %d against %s %d: %s" % (pair + [totals]))
	_same_after_saving()
	print("%d problems" % _failed)
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  - ", what)


## A city at noon, with two people about to fight in front of the grocery.
func _ready_to_fight(number: int, pair: Array) -> RefCounted:
	var w: RefCounted = load("res://sim/world.gd").new()
	w.start(number)
	w.run_days(1)
	while w.hour() < 12.0:
		w.step()
	var able: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and p.injury < 5.0 and p.persona < 0)
	var me: Object = able[0]
	var foe: Object = able[1]
	var gift: int = w.habits.gift(me.id, pair[0], pair[1])
	if pair[2] != "":
		w.habits.gift(foe.id, pair[2], pair[3])
	for p: Object in [me, foe]:
		w.stop(p)
		p.energy = 90.0
	me.pos = w.places[w.first_of("grocery")].front
	foe.pos = me.pos
	for d in range(4, 0, -1):
		if w.map.walkable(me.pos + Vector2i(d, 0)):
			foe.pos = me.pos + Vector2i(d, 0)
			break
	w.brawl.start(me, foe, [gift], "grudge")
	return w


func _one(number: int, pair: Array, totals: Dictionary, tell: bool) -> void:
	var w := _ready_to_fight(number, pair)
	var story: RefCounted = load("res://sim/story.gd").new(w)
	var f: Dictionary = w.fights[-1]
	var fly: Flying = w.habits.fight.flying
	var up: Dictionary = w.powers.state.up
	var who := "seed %d %s %d against %s %d" % ([number] + pair)
	while f.on:
		w.step()
		for i: int in f.track.size():
			for side in 2:
				if f.track[i][side].size() < 3 or f.track[i][side][2] <= 0.0:
					continue
				var best := 0.0  # one of them may be carrying the other
				for id: int in [f.a, f.b]:
					if fly.can(w.people[id]):
						best = maxf(best, Flying.ceiling(w.powers.state.known[id].strength))
				_check(f.track[i][side][2] <= best + 0.1, "%s: higher than anybody here can fly" % who)
	totals.fights += 1
	var heights := {f.a: 0.0, f.b: 0.0}
	for e: Dictionary in w.events.slice(f.start):
		if not e.kind in ["blow", "fight_move", "death", "fight", "fire_out"] or f.a not in e.who:
			continue
		if tell:
			print("  %3d  %s" % [e.d.get("beat", 0), story.line(e)])
		if e.kind == "fight_move" and e.d.what in Flying.MOVES:
			heights[e.who[0]] = e.d.up
			if e.d.what == "lift" or e.d.has("with"):
				heights[e.who[1]] = e.d.up
			totals.roof += int(e.d.what == "land" and e.d.roof)
			totals.flew_off += int(e.d.what == "fly_off")
			_check(not e.d.what == "land" or e.d.from_up > e.d.up, "%s: lands without coming down" % who)
			if e.d.what == "land" and e.d.roof:
				var at := Vector2i(e.d.at[0], e.d.at[1])
				_check(w.map.roof_free(w.map.place_of(at), at.x * 2.0 + 1.0, at.y * 2.0 + 1.0), "%s: lands where nobody can stand" % who)
		elif e.kind == "death":
			totals.died += 1
		elif e.kind == "blow":
			var flown: bool = "fly" in e.d.get("power", [])
			if e.d.move in FISTS and e.d.hit and not flown:
				_check(absf(heights[e.who[0]] - heights[e.who[1]]) <= 2.0, "%s: fists reach somebody %.1f m up" % [who, heights[e.who[1]]])
			totals.shots_up += int(e.d.move == "power" and heights[e.who[1]] > 2.0 and e.d.hit)
			totals.dives += int(e.d.get("dive", false))
			totals.hits += int(flown and e.d.hit)
			totals.drops += int(e.d.move == "drop")
			if e.d.has("fall"):
				totals.falls += 1
				totals.highest_fall = maxf(totals.highest_fall, e.d.from_up)
				_check(e.d.fall <= sqrt(2.0 * Flying.GRAVITY * e.d.from_up) + 1.6, "%s: falls %.1f m and lands at %.1f m/s" % [who, e.d.from_up, e.d.fall])
				heights[e.who[1]] = e.d.get("up", 0.0)
			if flown and e.d.move != "drop":
				heights[e.who[0]] = e.d.get("up", 0.0) if not e.d.has("fall") else heights[e.who[0]]
	totals.won += int(f.hurt[f.b] > f.hurt[f.a])
	for i in 3:
		w.step()
	for id: int in up:
		_check(w.people[id].act.get("k", "") in ["down", "fight"] or w.people[id].status == "dead", "%s: still in the air when the fight is over" % who)
	for id: int in [f.a, f.b]:
		_check(up.has(id) or w.map.walkable(w.people[id].pos), "%s: ends inside something solid" % who)
	w.close()


## A city saved while somebody is in the air goes on exactly as it would have.
func _same_after_saving() -> void:
	for number in range(1, 7):
		var w := _ready_to_fight(number, ["flight", 60, "strength", 30])
		while w.fights[-1].on and w.powers.state.up.is_empty():
			w.step()
		var other: RefCounted = load("res://sim/world.gd").new()
		other.load_state(w.save_state())
		for i in 200:
			w.step()
			other.step()
		_check(var_to_str(w.events.slice(-30)) == var_to_str(other.events.slice(-30)) and w.events.size() == other.events.size(), "seed %d: a save made in mid-air goes on differently" % number)
