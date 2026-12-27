extends SceneTree
## Does the game ever say something that did not happen? Runs many cities, compares every line with the world at that
## moment, follows every dollar, and checks that the side panel has honest words for what people are doing.
## godot --headless --path . -s tools/truth/check_truth.gd -- --from 1 --to 100 --days 30 --out truth.json

const HERE := "truth_world.gd"
const World := preload("res://sim/world.gd")
const Story := preload("res://sim/story.gd")

var tally := {}
var opt := {"from": 1, "to": 25, "days": 30, "out": "", "above": 0, "gifts": 0, "size": "small", "tall": 0, "only": ""}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		var k := args[i].trim_prefix("--")
		opt[k] = args[i + 1] if k in ["out", "size", "only"] else int(args[i + 1])
	var Watched: GDScript = load((get_script() as Script).resource_path.get_base_dir().path_join(HERE))
	var t := {"seeds": 0, "lines": 0, "false_lines": 0, "wrong": {}, "example": {}, "said": {}, "nowhere": {}, "flows": {}, "away": {}, "books": [], "acts": {}, "kinds_that_lead_nowhere": {}, "crimes": 0, "crimes_from_empty_bills": 0, "bill_lines": 0, "loose": {}, "unstocked": {}, "made": {}, "meals": 0, "city_low": 1 << 40, "town_low": 1 << 40, "effects": {}}
	for s in range(opt.from, opt.to + 1):
		_one(Watched, s, t)
	_panel(t)
	var bad := 0
	print("\n%d cities, %d days each, %d lines read." % [t.seeds, opt.days, t.lines])
	print("crowd and cars: ", ["react", "fight_call", "fight_law", "brake", "car_hit", "smashed", "mended", "fight", "death", "visit", "visit_over", "day_out", "taken_home", "asked_outside", "outside_came", "outside_left", "fire_out", "fight_move", "blow", "car_thrown", "car_lands", "car_wrecked", "got_free", "power_back", "sees_again", "hears_again", "seen_again", "poison_out", "uses_power", "came_down", "well_again", "caught_it", "mishap", "came_back", "set_down", "way_clear", "lent_over", "faded", "strong_again", "asks_damage", "demand", "judgment", "city_covers", "claim_dropped", "finds_car", "car_job", "car_mended", "car_scrapped", "bought_car", "warned", "police_ready", "groans", "collapse", "city_borrows", "filmed", "pulls_away", "helped_up", "sells_film", "second_power", "power_surge", "escapes", "new_cell", "slips_away", "taken_back", "suspect_says", "brings_paper", "bank_borrows", "job_gone", "back_to_work", "bank_wont_build", "loan_paid", "fetches_things", "moves_in", "dug_out", "moves_back", "signs_for", "buys_bricks", "brings_bricks", "site_cleared", "rebuilt", "threat", "shark_loan"].map(func(k): return "%s %d" % [k, tally.get(k, 0)]))
	print("\nLINES THAT ARE NOT TRUE")
	var keys: Array = t.wrong.keys()
	keys.sort_custom(func(a, b): return t.wrong[a] > t.wrong[b])
	for k in keys:
		bad += 1
		print("  %d of %d  %s\n        %s" % [t.wrong[k], t.said.get(k.split(":")[0], t.wrong[k]), k, t.example.get(k, "")])
	if not t.effects.is_empty(): print("\npowers used outside fights: ", JSON.stringify(t.effects))
	print("\nMONEY FROM OR TO NOWHERE")
	for k in t.nowhere:
		bad += 1
		print("  $%d  %s" % [t.nowhere[k], k])
	for k in t.unstocked:
		bad += 1
		print("  %d sales at the %s ($%d) of food or drink that never left a shelf" % [t.unstocked[k][0], k, t.unstocked[k][1]])
	for k in t.made:
		bad += 1
		print("  %d of '%s' appeared out of nothing after the first day" % [t.made[k], k])
	if t.meals != 0:
		bad += 1
		print("  %d meals appeared or vanished" % t.meals)
	if t.city_low < 1 << 40: print("  (the city budget's lowest point in any city: $%d)" % t.city_low)
	if t.town_low < 1 << 40: print("  (the next town's lowest point: $%d)" % t.town_low)
	for b in t.books:
		bad += 1
		print("  " + b)
	if opt.out != "": FileAccess.open(opt.out, FileAccess.WRITE).store_string(JSON.stringify(t, "  "))
	if t.seeds < opt.to - opt.from + 1:
		bad += 1
		print("\nFAILED: only %d of %d cities could be run, so nothing here is a pass" % [t.seeds, opt.to - opt.from + 1])
	print("\n%d kinds of problem" % bad)
	quit(1 if bad or t.seeds < opt.to - opt.from + 1 else 0)          # a check that could not run is not a pass


func _one(Watched: GDScript, s: int, t: Dictionary) -> void:
	var w = Watched.new()
	w.story = Story.new(w)
	if not w.start(s, opt.size, int(opt.tall) > 0):
		w.close()
		return
	var last_fall := -9
	for d in opt.days:
		_nudge(w, s)
		for i in w.DAY:
			w.step()
			if opt.above > 0 and i % (w.DAY / 6) == w.DAY / 12: _think(w, s)
			if opt.gifts in [1, 2, 3] and i % (w.DAY / 6) == w.DAY / 12: _gift(w, s)
			if opt.gifts == 5 and i % (w.DAY / 4) == 0 and d >= last_fall + 5 and w.people.any(func(p): return p.status in ["held", "jailed"] and w.map.place_of(p.pos) >= 0 and w.map.lots[w.map.place_of(p.pos)].kind == "police"):
				last_fall = d
				_knock_down(w, 0, "police")
			if opt.gifts == 4 and i == (w.DAY / 2 if d / 8 % 2 == 1 else w.DAY / 8) and d % 8 == 1: _knock_down(w, d / 8)
			if i == 0: t.meals += absi(w.meals_missing())
			if i % 180 == 0: w.sample_acts()
	w.look_back()
	for k in w.said: tally[k] = tally.get(k, 0) + w.said[k]
	t.seeds += 1
	t.books.append_array(w.books().map(func(b): return "seed %d: %s" % [s, b]))
	if s % 25 == 0 and opt.gifts == 0:          # the witness must not change what it watches
		var plain = World.new()
		if opt.size == "small": plain.start(s)
		else: plain.start(s, opt.size)
		for d in opt.days:
			_nudge(plain, s)
			plain.run_days(1)
		if hash(plain.save_state()) != hash(w.save_state()): t.books.append("seed %d played out differently because it was watched" % s)
		plain.close()
	var bad := {}
	for k in w.wrong:
		t.wrong[k] = t.wrong.get(k, 0) + w.wrong[k].size()
		if not t.example.has(k): t.example[k] = "seed %d, day %d: %s" % [s, w.events[w.wrong[k][0]].t / w.DAY + 1, w.story.line(w.events[w.wrong[k][0]])]
		for id in w.wrong[k]: bad[id] = true
	var cited := {}
	for e in w.events:
		for c in e.causes: cited[c] = true
		if e.causes.size() > 0:
			var c: Dictionary = w.events[e.causes[0]]
			if e.place != c.place and not e.who.any(func(x): return x in c.who):
				var k := "%s < %s" % [e.kind, c.kind]
				t.loose[k] = t.loose.get(k, 0) + 1
	for e in w.events:
		if w.story.minor(e): continue
		t.lines += 1
		if bad.has(e.id): t.false_lines += 1
		if e.d.get("kind", "") == "bill" or e.kind == "bill": t.bill_lines += 1
		t.said[e.kind] = t.said.get(e.kind, 0) + 1
		if not t.kinds_that_lead_nowhere.has(e.kind): t.kinds_that_lead_nowhere[e.kind] = 0
		if cited.has(e.id): t.kinds_that_lead_nowhere[e.kind] += 1
	for plan in w.plans:
		if plan.crime_ev < 0 or plan.mode == "killing": continue
		t.crimes += 1
		if w.story.roots(plan.ev).any(func(x): return w.events[x].kind == "bill"): t.crimes_from_empty_bills += 1
	for k in w.flows:
		t.flows[k] = t.flows.get(k, 0) + w.flows[k][1]
		if "NOWHERE" in k: t.nowhere[k] = t.nowhere.get(k, 0) + w.flows[k][1]
	for k in w.far: t.away[k] = t.away.get(k, 0) + w.far[k][1]
	t.acts.merge(w.acts)
	t.city_low = mini(t.city_low, w.city_low)
	for k in w.effects: t.effects[k] = t.effects.get(k, 0) + w.effects[k]
	t.town_low = mini(t.town_low, w.town_low)
	for k in w.made: t.made[k] = t.made.get(k, 0) + w.made[k]
	for k in w.unstocked:
		if not t.unstocked.has(k): t.unstocked[k] = [0, 0]
		for i in 2: t.unstocked[k][i] += w.unstocked[k][i]
	w.close()


## With --above 1: dreams every night and odd weather, on dice of its own.
## With --above 1: thoughts for whoever can take one, six times a day, on its own dice.
func _think(w, s: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = s * 77777 + w.tick
	var sent := 0
	for n in 30:
		if sent == 6: break
		var who: int = r.randi_range(0, w.people.size() - 1)
		var about := {"who": r.randi_range(0, w.people.size() - 1), "place": r.randi_range(0, w.places.size() - 1)}
		var tells: String = w.above.THOUGHTS[r.randi_range(0, w.above.THOUGHTS.size() - 1)]
		if tells in ["guilt", "danger", "go"]: about.erase("who")
		if tells == "who":
			if w.plans.is_empty(): continue
			about.crime = r.randi_range(0, w.plans.size() - 1)
		if w.above.thought(who, tells, about) >= 0: sent += 1


func _nudge(w, s: int) -> void:
	if opt.above == 0: return
	var r := RandomNumberGenerator.new()
	r.seed = s * 1000 + w.day()
	if r.randf() < 0.4: w.above.weather(["clear", "rain", "fog", "heat", "storm"][r.randi_range(0, 4)], r.randi_range(2, 30))
	for i in 3:
		var about := {"who": r.randi_range(0, w.people.size() - 1), "place": r.randi_range(0, w.places.size() - 1)}
		var tells: String = w.above.DREAMS[r.randi_range(0, 4)]
		if not w.plans.is_empty(): about.crime = r.randi_range(0, w.plans.size() - 1)
		if tells in ["guilt", "danger"]: about.erase("who")
		w.above.dream(r.randi_range(0, w.people.size() - 1), tells, about)


## With --gifts 1: gives two people who are near each other a power from above and has them fight it out, six times a day.
func _gift(w, s: int) -> void:
	if not w.habits.has_method("gift"): return
	var r := RandomNumberGenerator.new()
	r.seed = s * 100000 + w.tick
	var ids := ["force_blast", "strength", "speed", "electricity", "fire", "metal_skin", "telekinesis", "teleport", "ice"].filter(func(x): return EffectWorld.catalog().has(x))
	if opt.gifts == 3:
		_everyday(w, r)
		return
	if opt.gifts > 1:
		_staged(w, r)
		return
	var able: Array = w.people.filter(func(p): return p.status == "free" and p.plan < 0 and p.injury < 30.0 and p.path.is_empty() and not w.asleep(p) and p.role not in ["officer", "detective"] and p.act.get("k", "") in ["work", "home", "dine", "shop", "drink", "stroll"])
	for a in able:
		for b in able:
			if a.id >= b.id or (a.pos - b.pos).length_squared() > 40 or not w.can_see(a, b.pos): continue
			var why := []
			for p in [a, b]:
				if w.powers.state.known.has(p.id): continue
				why.append(w.habits.gift(p.id, ids[r.randi_range(0, ids.size() - 1)], r.randi_range(10, 90)))
				w.stop(p)
			w.brawl.start(a, b, why, "grudge")
			return


## The side panel names what each person is doing. Anything it has no words for shows as "between things".
func _panel(t: Dictionary) -> void:
	if not ResourceLoader.exists("res://view/panel.gd"): return
	var words: Dictionary = load("res://view/panel.gd").get_script_constant_map()
	for k in t.acts:
		if k not in ["", "dead", "escorted"] and not words.DOING.has(k): t.wrong["panel: '%s' is shown as 'between things'" % k] = 1


## With --gifts 2: any power there is, out in the street beside a parked car, so that every trick and every thrown car gets read.
func _staged(w, r: RandomNumberGenerator) -> void:
	var able: Array = w.people.filter(func(p): return p.status == "free" and p.plan < 0 and p.persona < 0 and p.injury < 30.0 and p.path.is_empty() and not p.act.has("car") and not p.visitor and p.role not in ["officer", "detective"] and p.act.get("k", "") in ["work", "home", "dine", "shop", "drink", "stroll"])
	var parked: Array = w.cars.filter(func(c): return c.spot >= 0 and c.driver < 0)
	if able.size() < 2 or parked.is_empty(): return
	var at: Vector2i = w.map.spots[parked[r.randi_range(0, parked.size() - 1)].spot].kerb
	var a = able.pop_at(r.randi_range(0, able.size() - 1))
	var b = able.pop_at(r.randi_range(0, able.size() - 1))
	var ids: Array = EffectWorld.catalog().keys()
	if opt.only != "": ids = ids.filter(func(id): return w.habits.known.uses_of(id, 95).any(func(u): return Array(opt.only.split(",")).any(func(k): return k in u.calls)))
	var why := []
	for p in [a, b]:
		if not w.powers.state.known.has(p.id):
			var ev: int = w.habits.gift(p.id, "strength" if r.randf() < 0.2 else ids[r.randi_range(0, ids.size() - 1)], r.randi_range(20, 95))
			if ev >= 0: why.append(ev)
		w.stop(p)
	if why.is_empty(): return
	a.pos = at
	for d in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5)]:
		if w.map.inside(at + d) and w.map.walkable(at + d) and w.map.place_of(at + d) < 0 and w.map.between(at, at + d).x == 0: b.pos = at + d
	w.brawl.start(a, b, why, "grudge")


## With --gifts 3: powers for people who help and for crooks, and nobody made to fight. This reads what powers do in ordinary days and robberies.
func _everyday(w, r: RandomNumberGenerator) -> void:
	var free: Array = w.people.filter(func(p): return p.status == "free" and not p.visitor and p.role not in ["officer", "detective"] and not w.powers.state.known.has(p.id) and not w.powers.state.away.has(p.id))
	var crooks: Array = free.filter(func(p): return p.plan >= 0)
	var quiet: Array = free.filter(func(p): return p.plan < 0)
	var seen: Array = EffectWorld.catalog().keys()
	for i in mini(3, quiet.size()): crooks.append(quiet.pop_at(r.randi_range(0, quiet.size() - 1)))
	# Go round all the effects a power can have in ordinary life, so that the rare ones come up too.
	var effects: Array = load("res://powers/city/known_powers.gd").get_script_constant_map().get("IN_LIFE", {}).keys() + ["curse", "sickness", "tempt", "carry", "slick", "peace", "invisible", "plants", "leap", "climb"]
	if opt.only != "": effects = Array(opt.only.split(","))        # just these, to read the rare ones often
	for p in crooks:
		var strong := r.randi_range(50, 100)
		var want: String = effects[r.randi_range(0, effects.size() - 1)]
		var fits: Array = seen.filter(func(id): return w.habits.known.uses_of(id, strong).any(func(u): return want in u.calls))
		if fits.is_empty(): fits = seen
		w.habits.gift(p.id, fits[r.randi_range(0, fits.size() - 1)], strong, ["profit", "rule"][r.randi_range(0, 1)] if p.plan >= 0 else ["protect", "protect", "revenge", "profit"][r.randi_range(0, 3)])


## With --gifts 5 it is a police station with somebody in its cells, at most every five days.
## With --gifts 4: somebody breaks the outer walls of a home until it comes down, on day 2 and every eight days after that, by turns at 3 at night and at noon.
func _knock_down(w, nth: int, only := "") -> void:
	var kinds := ["home", "diner", "grocery", "hardware", "bar", "pawnshop", "clinic", "bank", "police"]
	var homes: Array = w.map.lots.filter(func(x): return x.kind == ("flats" if int(opt.tall) > 0 and nth == 0 and only == "" else kinds[(nth + w.seed_used) % kinds.size()] if only == "" else only) and not x.has("tower") and not w.collapse.is_down(x.id))
	if only != "": homes = homes.filter(func(x): return w.people.any(func(p): return p.status in ["held", "jailed"] and w.map.place_of(p.pos) == x.id))
	if homes.is_empty(): return
	var l: Dictionary = homes[nth % homes.size()]
	var by = w.people.filter(func(p): return p.status == "free" and p.plan < 0 and not p.visitor and p.home != l.id and w.map.place_of(p.pos) < 0 and not p.act.has("car"))
	if by.is_empty(): return
	by = by[0]
	var start: int = w.event("fight_start", [by.id, by.id], -1, [], {"over": "grudge", "tool": ""})
	var blow: int = w.event("bystander", [by.id, by.id], -1, [start], {"dmg": 0, "tool": "", "over": "grudge", "beat": 0})
	var r: Rect2i = w.collapse.floors(l.id)[0]
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			if w.groaning.any(func(g): return g.place == l.id) or w.map.tile(c) != w.map.WALL: continue
			if x == r.position.x or x == r.end.x - 1 or y == r.position.y or y == r.end.y - 1: w.walls.told(w.walls.smash("wall", w.map.place_of(c), c), [by.id, by.id], blow, 0)
