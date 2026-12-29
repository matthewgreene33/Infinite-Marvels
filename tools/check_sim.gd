extends SceneTree
## Runs many seeds with no graphics and reports what broke, in plain words.
## godot --headless --path . --script res://tools/check_sim.gd -- --from 1 --to 100 --days 30 --out report.json

const World := preload("res://sim/world.gd")
const Story := preload("res://sim/story.gd")


# The only things allowed to happen for no recorded reason: luck, and opportunity.
const FIRST := ["broke_down", "burst", "worn_out", "food_relief", "sold_out", "crop_lost", "cards", "eyed_till", "rent_short", "short_pay", "vault_short", "weather", "dream", "thought", "gift", "has_power", "visit", "day_out", "sets_on_racket", "sets_on_ransom"]


class Ears extends Logger:
	var errors: Array = []
	func _log_error(_f, _file, _line, code, rationale, _e, _t, _b) -> void:
		errors.append("%s:%d %s %s" % [_file, _line, code, rationale])


var opt := {"from": 1, "to": 100, "days": 30, "out": "", "replay": 5, "above": 0, "size": "small", "tall": 0}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		var k := args[i].trim_prefix("--")
		opt[k] = args[i + 1] if k in ["out", "size"] else int(args[i + 1])
	var ears := Ears.new()
	OS.add_logger(ears)
	var rows := []
	for s in range(opt.from, opt.to + 1):
		rows.append(check(s, ears))
	if opt.out != "":
		FileAccess.open(opt.out, FileAccess.WRITE).store_string(JSON.stringify(rows))
	var bad := 0
	for r in rows:
		if not r.problems.is_empty():
			bad += 1
			print("seed %d: %s" % [r.seed, "; ".join(r.problems.slice(0, 5))])
	print("%d seeds, %d clean, %d with problems" % [rows.size(), rows.size() - bad, bad])
	quit(1 if bad else 0)


func check(s: int, ears: Ears) -> Dictionary:
	ears.errors.clear()
	var w = World.new()
	var bad := []
	if not w.start(s, opt.size, opt.tall == 1):
		return {"seed": s, "problems": ["the block could not be generated"]}
	var total: int = w.money_in_world()
	var t0 := Time.get_ticks_usec()
	var slowest := 0
	var slow_ticks := 0
	var half: PackedByteArray
	for d in opt.days:
		_nudge(w, s)
		for i in w.DAY:
			var a := Time.get_ticks_usec()
			w.step()
			var took := Time.get_ticks_usec() - a
			slowest = maxi(slowest, took)
			if took > 16000: slow_ticks += 1
			if i % (w.HOUR * 2) == 0:
				_look_over(w, bad)
		if d == opt.days / 2 - 1:
			half = w.save_state()
	var secs := (Time.get_ticks_usec() - t0) / 1000000.0
	if w.money_in_world() != total:
		bad.append("money appeared or vanished: %d became %d" % [total, w.money_in_world()])
	for f in w.faults:
		bad.append("%s: %s, %s, tick %d" % [f.kind, w.people[f.who].name, f.note, f.t])
	_objects(w, bad)
	var story = Story.new(w)
	var said := {}
	var kinds := {}
	for e in w.events:
		kinds[e.kind] = kinds.get(e.kind, 0) + 1
		for c in e.causes:
			if c >= e.id: bad.append("event %d is caused by a later one" % e.id)
		if story.line(e) == "": bad.append("no words for " + e.kind)
		if e.kind in ["interviewed", "questioned", "arrest"] and e.who[0] == e.who[1]: bad.append("does it to themselves: " + story.line(e))
		if e.causes.is_empty() and e.kind not in FIRST: bad.append("no reason given for: " + story.line(e))
		if e.kind not in ["debt_paid", "blow", "fight_move", "smashed", "burnt", "eaten", "mended", "weather", "dream", "thought", "gift", "visit", "day_out"] and e.kind != "treated":
			var key := "%s %s" % [e.kind, e.who]
			if e.kind == "cold": key += " %d" % e.causes[-1]   # one closed file per robbery is not a loop
			# A busy paper is not a loop. Printing or writing up the same news twice still is.
			if e.kind in ["prints", "papers_come", "writes_up", "press_hears", "police_notice", "takes_ad", "recovered"]: key += " %s" % [e.causes]
			said[key] = said.get(key, 0) + 1
	for k in said:
		if said[k] > (12 if k.begins_with("power ") or k.begins_with("worn_out ") else 6) * ceili(opt.days / 30.0): bad.append("repeats %d times: %s" % [said[k], k])
	# The same seed must play out the same, and so must a game saved and loaded halfway.
	var ending := hash(w.save_state())
	if s % opt.replay == 0:
		var b = World.new()
		b.start(s, opt.size, opt.tall == 1)
		_run(b, s, opt.days)
		if hash(b.save_state()) != ending: bad.append("the same seed played out differently")
		b.close()
		var c = World.new()
		c.load_state(half)
		_run(c, s, opt.days - opt.days / 2)
		if hash(c.save_state()) != ending: bad.append("a loaded save played out differently")
		c.close()
	if w.goods.missing() != 0: bad.append("%d meals unaccounted for" % w.goods.missing())
	for e in ears.errors:
		bad.append("error: " + e)
	var out := {"seed": s, "problems": bad, "seconds": secs, "slowest_ms": slowest / 1000.0, "slow_ticks": slow_ticks, "events": w.events.size(), "kinds": kinds,
		"save_kb": w.save_state().size() / 1024, "people": w.people.size(), "map_tries": w.map.attempts, "crimes": [], "free_cash": 0, "last_start": 0}
	for p in w.people: out.free_cash += p.cash + p.saved
	out.town = w.food.grown / float(opt.days)
	out.city = w.city
	out.trips = w.cars.reduce(func(t, c): return t + c.trips, 0)
	for plan in w.plans:
		out.crimes.append({"mode": plan.mode, "target": w.places[plan.target].kind, "motive": plan.motive, "step": plan.step, "end": w.events[plan.end_ev].kind if plan.end_ev >= 0 else "", "why": w.events[plan.end_ev].d.get("why", "") if plan.end_ev >= 0 else "", "loot": plan.get("loot", 0), "crew": plan.crew.size(), "day": w.events[plan.ev].t / w.DAY})
	out.masks = w.personas.size()
	out.solved = w.cases.filter(func(c): return c.end == "solved").size()
	out.cold = w.cases.filter(func(c): return c.end == "cold").size()
	for e in w.events:
		if e.causes.is_empty(): out.last_start = e.t / w.DAY
	w.close()
	return out


func _run(w, s: int, days: int) -> void:
	for d in days:
		_nudge(w, s)
		w.run_days(1)


## Someone above who will not leave the block alone: dreams every night, and odd weather.
func _nudge(w, s: int) -> void:
	if opt.above == 0:
		return
	var r := RandomNumberGenerator.new()          # its own dice, so the block's are untouched
	r.seed = s * 1000 + w.day()
	if r.randf() < 0.4:
		w.above.weather(["clear", "rain", "fog", "heat", "storm"][r.randi_range(0, 4)], r.randi_range(2, 30))
	for i in 3:
		var about := {"who": r.randi_range(0, w.people.size() - 1), "place": r.randi_range(0, w.places.size() - 1)}
		var tells: String = w.above.DREAMS[r.randi_range(0, 4)]
		if not w.plans.is_empty(): about.crime = r.randi_range(0, w.plans.size() - 1)
		if tells in ["guilt", "danger"]: about.erase("who")
		w.above.dream(r.randi_range(0, w.people.size() - 1), tells, about)


## Anyone stuck, exhausted, starving, inside a wall?
func _look_over(w, bad: Array) -> void:
	for p in w.people:
		if not w.map.walkable(p.pos): bad.append("%s is inside a wall" % p.name)
		if p.status == "free":
			if w.tick - p.last_done > 14 * w.HOUR: bad.append("%s stuck doing '%s' since tick %d" % [p.name, p.act.get("k", "nothing"), p.last_done])
			if p.low_since >= 0 and w.tick - p.low_since > 4 * w.HOUR and not w.asleep(p): bad.append("%s exhausted for hours, doing '%s'" % [p.name, p.act.get("k", "")])
			if p.hunger >= 100.0 and p.act.get("k", "") != "sleep": bad.append("%s starving, doing '%s'" % [p.name, p.act.get("k", "")])
			if p.hidden and p.plan < 0 and p.persona < 0 and not p.act.has("saga") and not w.brawl.busy(p): bad.append("%s still masked with no plan" % p.name)
			if p.plan >= 0 and w.plans[p.plan].step in ["done", "dropped"]: bad.append("%s holds a finished plan" % p.name)
		elif p.status == "jailed" and p.path.is_empty() and w.map.place_of(p.pos) != w.police.desk(p.pos) and (w.map.place_of(p.pos) < 0 or w.places[w.map.place_of(p.pos)].kind != "police"): bad.append("%s jailed outside the station" % p.name)
		if p.status == "jailed" and p.release_day < w.day(): bad.append("%s never released" % p.name)
		if p.car >= 0 and w.cars[p.car].driver == p.id and not p.act.has("car"): bad.append("%s is driving and does not know it" % p.name)
		if p.cash < 0: bad.append("%s has negative cash" % p.name)


func _objects(w, bad: Array) -> void:
	for it in w.items:
		if (it.holder >= 0) == (it.place >= 0): bad.append("%s %d is in two places or none" % [it.kind, it.id])
	for plan in w.plans:
		if plan.step in ["act", "flee"] and w.tick - w.events[plan.ev].t > 12 * w.DAY: bad.append("plan %d never ended" % plan.id)
