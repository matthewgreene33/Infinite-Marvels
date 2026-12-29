extends RefCounted
## Police act only on what reaches them: an alarm, a call, a tip, or their own eyes.
## The case file holds what they were told, which can be wrong.

const MIN := 12
const HOUR := 720
const DAY := 17280

var w
var chasing := true          # recomputed on the first step after a load


const BACKUP := 2          # more officers than the first, when whoever it is can do real harm


func _init(world) -> void:
	w = world


## The station nearest to someone. When none is left standing, the police work from the clinic, or else the bank.
func desk(at: Vector2i) -> int:
	var there: int = w.nearest("police", at)
	if w.fallen.is_empty() or not w.collapse.is_down(there): return there
	for kind in ["clinic", "bank", "workshop", "greenhouse"]:
		var other: int = w.nearest(kind, at)
		if other >= 0 and not w.collapse.is_down(other): return other
	return there


# ---- when a station falls

func station_fell(it: Dictionary, here: Array) -> void:
	if not it.places.any(func(id): return w.places[id].kind == "police"): return
	for p in w.people:
		if p.visitor and p.home in it.places: p.home = desk(p.pos)
		if p.status not in ["held", "jailed"]: continue
		if p in here:
			p.cell = {"status": p.status, "left": maxi(1, p.release_day - w.day())}
			out_of_cell(p, it.ev, it.place)
		elif not p.path.is_empty(): _to_cell(p)       # on the way there


## Out from under a station that is gone. Whoever dares walks away, and the others let themselves be led off.
func out_of_cell(p, ev: int, from: int) -> void:
	if p.injury < 45.0 and p.nerve + w.rng.randf() * 0.5 > 0.3 + 0.7 * p.honesty:
		p.status = "free"
		p.release_day = -1
		w.stop(p)
		p.cell.merge({"ev": w.event("escapes", [p.id], from, [ev, p.arrest_ev], {"left": p.cell.left}), "tries": 0, "wait": w.tick + 2 * HOUR}, true)
		return
	_locked_up(p)
	w.event("new_cell", [p.id], desk(p.pos), [ev, p.arrest_ev], {"from": from})


func _locked_up(p) -> void:
	p.status = p.cell.status
	p.release_day = w.day() + p.cell.left
	p.cell = {}
	_to_cell(p)


func _to_cell(p) -> void:
	var cell: Vector2i = w.places[desk(p.pos)].safe
	w.stop(p)
	p.act = {"k": "escorted", "speed": 3, "dur": 1}
	p.path = w.map.path(p.pos, cell)
	p.next = w.tick + 1


## The station stands again: everybody in a cell somewhere else is brought over.
func cells_open(_station: int) -> void:
	for p in w.people:
		if p.status in ["held", "jailed"] and w.map.place_of(p.pos) != desk(p.pos): _to_cell(p)


## Somebody who got away from the cells. Every officer knows the face.
func _hunt(o) -> bool:
	for q in w.people:
		if q.cell.is_empty() or q.status != "free" or q.cell.tries >= 12 or w.tick < q.cell.wait or w.brawl.busy(q): continue
		q.cell.wait = w.tick + 3 * HOUR
		q.cell.tries += 1
		w.go(o, "take_back", w.look_for(o, q), 2 * MIN, {"who": q.id}, 5)
		return true
	return false


func _taken_back(o, q) -> void:
	if q.cell.is_empty() or q.status != "free" or w.brawl.busy(q) or not w.reached(o, q): return
	if q.injury < 30.0 and not w.asleep(q) and q.nerve + w.rng.randf() * 0.6 > 1.0:
		w.event("slips_away", [q.id, o.id], w.map.place_of(q.pos), [q.cell.ev], {})
		w.stop(q)
		w.go(q, "stroll", w.map.street_tile(w.rng), HOUR, {}, 6)
		return
	var ev: int = w.event("taken_back", [o.id, q.id], w.map.place_of(q.pos), [q.cell.ev], {"days": q.cell.left})
	if q.job >= 0 and q.cell.status == "jailed": w.life.lose_job(q, "fired", [ev])
	q.hidden = false
	_locked_up(q)
	w.go(o, "escort", w.places[desk(q.pos)].safe, 5 * MIN)


func on_duty() -> Array:
	var out := []
	for p in w.people:
		if p.role in ["officer", "detective"] and p.status == "free" and p.injury < 60.0 and w.life.shift_at(p, w.tick):
			out.append(p)
	return out


func case_for(plan: Dictionary, ev: int) -> Dictionary:
	for c in w.cases:
		if c.crime == plan.id:
			return c
	var c := {"id": w.cases.size(), "crime": plan.id, "place": plan.target, "open": true, "since": w.day(), "clues": [], "tasks": [], "busy": -1,
		"busy_until": 0, "done": [], "sent": false, "ev": ev, "tool_asked": false, "last_ev": ev, "arrested": [], "count": 1, "waiting": -1, "end": ""}
	w.cases.append(c)
	return c


# ---- how they hear about it

func alarm(plan: Dictionary, ev: int) -> void:
	dispatch(plan, ev)


func report(p, plan: Dictionary, how: String) -> void:
	if plan.crime_ev < 0:
		return            # a noise, but nothing had happened yet
	var ev: int = w.event("called", [p.id], plan.target, [plan.get("found_ev", -1) if how == "found" else plan.crime_ev], {"how": how})
	if how in ["saw", "victim", "witness", "power", "mind"]:
		_statement(p, case_for(plan, ev), ev)
	dispatch(plan, ev)


func dispatch(plan: Dictionary, ev: int, at := Vector2i(-1, -1)) -> void:
	var c := case_for(plan, ev)
	if at.x < 0 and plan.has("at"):
		at = plan.at
	if c.sent:
		return
	var best = null
	for o in on_duty():
		if o.act.get("k", "") in ["chase", "escort", "respond", "take_in", "fight"]:
			continue
		if best == null or w.map.apart(o.pos, w.places[plan.target].front) < w.map.apart(best.pos, w.places[plan.target].front):
			best = o
	if best == null:
		c.waiting = ev
		return
	c.sent = true
	c.waiting = -1
	var to: Vector2i = w.places[plan.target].counter if at.x < 0 else at
	w.go(best, "respond", to, MIN, {"case": c.id, "ev": ev}, 5)
	if plan.get("kind", "") != "robbery" or plan.step != "act" or not _dangerous(plan): return
	var spare: Array = on_duty().filter(func(o): return o != best and o.act.get("k", "") not in ["chase", "escort", "respond", "take_in", "fight"])
	spare.sort_custom(func(x, y): return w.map.apart(x.pos, to) * 1000 + x.id < w.map.apart(y.pos, to) * 1000 + y.id)
	for o in spare.slice(0, BACKUP):
		w.go(o, "respond", to, MIN, {"case": c.id, "ev": ev, "backup": true}, 5)


## Is anybody in on it carrying something to hurt with, or able to do more than a person can?
func _dangerous(plan: Dictionary) -> bool:
	if plan.tool >= 0 and w.items[plan.tool].kind != "note" and w.crime.THREAT.has(w.items[plan.tool].kind): return true
	return plan.crew.any(func(id): return not w.powers.state.known.get(id, {}).is_empty())


## An officer sent as well as the first one keeps an eye out and lends a hand. The case is not theirs to write up.
func _back_up(o, c: Dictionary, why: int) -> void:
	if w.plans[c.crime].step != "act" or _spot(o): return
	if o.pos != w.places[c.place].safe:
		w.go(o, "respond", w.places[c.place].safe, 1, {"case": c.id, "ev": why, "backup": true}, 4)


func tipped(p, plan: Dictionary, b: Dictionary) -> void:
	var ev: int = w.event("tipped", [p.id, b.who], desk(p.pos), [b.get("rec_ev", -1)], {})
	var c := case_for(plan, ev)
	c.clues.append({"by": p.id, "who": b.who, "looks": {}, "sure": b.sure, "ev": ev})
	c.done.erase(b.who)
	if not c.open and b.who not in c.arrested:
		c.open = true
		c.end = ""
		c.since = w.day()


## Bar talk reaches an officer. It is written down as talk.
func heard_rumor(_o, b: Dictionary) -> void:
	for c in w.cases:
		if c.crime == b.crime and c.open:
			for cl in c.clues:
				if cl.who == b.who: return
			c.clues.append({"by": b.by, "who": b.who, "looks": {}, "sure": minf(b.sure, 0.5), "ev": b.rec_ev})


## The guilty one walks in. Anyone held in their place walks out.
func owned_up(p, c: Dictionary, why := -1) -> void:
	var o = null
	for x in on_duty():
		if w.map.place_of(x.pos) == desk(p.pos):
			o = x
	if o == null or p.status != "free":
		c.erase("weighed_%d" % p.id)
		if why >= 0 and p.status == "free": p.conscience = {"case": c.id, "ev": why}
		return
	var inno := -1
	for id in c.arrested:
		if id not in w.plans[c.crime].crew: inno = id
	var ev: int = w.event("owned_up", [p.id, o.id] + ([inno] if inno >= 0 else []), desk(p.pos), [why, w.people[inno].arrest_ev if inno >= 0 else -1, w.plans[c.crime].crime_ev], {})
	if not c.open:
		c.open = true
		c.end = ""
	_arrest(o, p, c, "confession", [ev])


func _clear_innocent(c: Dictionary, by, ev: int) -> void:
	for id in c.arrested.duplicate():
		var x = w.people[id]
		if id not in w.plans[c.crime].crew and x.status in ["held", "jailed"] and x.arrest_ev in c.arrest_evs:
			c.arrested.erase(id)
			x.record = maxi(0, x.record - 1)
			w.event("cleared", [id, by.id], desk(x.pos), [ev, x.arrest_ev], {"days": w.day() - w.events[x.arrest_ev].t / DAY, "job": x.job >= 0})
			x.status = "free"
			x.release_day = -1
			x.arrest_ev = -1
			w.stop(x)


## Take down what one person says they saw. They may hold something back.
func _statement(p, c: Dictionary, ev: int) -> void:
	var n := 0
	for b in p.beliefs:
		if b.crime == c.crime and b.source == "saw": n += 1
	c.count = maxi(c.count, n)
	for b in p.beliefs:
		if b.crime != c.crime or b.get("given", false):
			continue
		b.given = true
		var who: int = b.who
		if who >= 0 and w.crime._protects(p, b):
			w.event("kept_quiet", [p.id, who], w.map.place_of(p.pos), [b.get("rec_ev", ev)], {"killing": w.plans[c.crime].mode == "killing"})
			who = -1
		c.clues.append({"by": p.id, "who": who, "looks": b.looks, "sure": b.sure, "ev": ev})
		if who >= 0:
			var e: int = w.event("named", [p.id, who], c.place, [b.get("rec_ev", ev), ev], {"sure": b.sure})
			c.clues[-1].ev = e
			c.done.erase(who)


# ---- what an officer does next

func decide(o) -> bool:
	if o.role not in ["officer", "detective"] or not w.life.shift_at(o, w.tick) or o.energy < 8.0 or o.injury >= 60.0:
		return false
	for c in w.cases:
		if c.waiting >= 0 and not c.sent:
			c.sent = true
			w.go(o, "respond", w.places[c.place].counter, MIN, {"case": c.id, "ev": c.waiting}, 5)
			c.waiting = -1
			return true
	if o.role == "officer" and _hunt(o): return true
	if w.hour() >= 7.5 and w.hour() < 21.5:
		for c in w.cases:
			if c.open and (c.busy < 0 or w.tick > c.busy_until) and _work_case(o, c):
				c.busy = o.id
				c.busy_until = w.tick + 2 * HOUR
				return true
	if o.hunger < 70.0 and (w.ruins.sign_city(o) or w.aid.survey(o) or w.wrecks.clear(o)): return true
	if o.role == "officer" and o.hunger < 70.0 and w.rng.randf() < 0.5 and w.beat.decide(o): return true
	if o.role == "officer" and o.hunger < 70.0 and w.rng.randf() < {"storm": 0.25, "rain": 0.45}.get(w.sky.kind, 0.6):
		w.go(o, "patrol", w.map.street_tile(w.rng), w.rng.randi_range(4, 12) * MIN)
		o.worked += 15 * MIN
		return true
	return false


func _work_case(o, c: Dictionary) -> bool:
	if not c.sent and c.clues.is_empty():
		return false
	while not c.tasks.is_empty():
		var t: Dictionary = c.tasks[0]
		var q = w.people[t.who]
		if q.id == o.id:         # they were there themselves, so they just write it down
			c.tasks.pop_front()
			if t.k == "interview": _statement(o, c, c.last_ev)
			continue
		if t.tries >= 5 or q.status != "free":
			c.tasks.pop_front()
			continue
		if t.get("wait", 0) > w.tick:
			return false
		t.tries += 1
		t.wait = w.tick + 90 * MIN
		w.go(o, t.k, w.look_for(o, q), 5 * MIN, {"case": c.id, "who": q.id})
		return true
	# Out of errands: think.
	for cl in c.clues:
		if cl.who >= 0 and cl.who not in c.done and cl.sure >= 0.4:
			_add_suspect(c, cl.who, cl.ev, cl.get("basis", "named" if cl.sure > 0.55 else "rumor"))
			return _work_case(o, c)
	var plan: Dictionary = w.plans[c.crime]
	if not c.tool_asked and c.get("tool", -1) >= 0:
		c.tool_asked = true
		var sold: int = w.items[c.tool].get("sold", -1)
		if sold >= 0:
			c.tasks.append({"k": "ask_shop", "who": w.events[sold].who[1], "tries": 0})
			return _work_case(o, c)
	# Going door to door on a description takes a day of thinking first.
	if c.done.size() < 3 and w.tick > w.events[c.ev].t + (14 + 10 * c.done.size()) * HOUR:
		var s := _best_match(c)
		if s >= 0:
			_add_suspect(c, s, c.clues[0].ev, "looks")
			return _work_case(o, c)
	if w.day() > c.since + 4:
		c.open = false
		c.end = "cold"
		var told := []
		for id in w.life.staff_of(plan.target):
			told.append(id)
		for cl in c.clues:
			if cl.by not in told and cl.by not in plan.crew and w.people[cl.by].role not in ["officer", "detective"]: told.append(cl.by)
		for dead in plan.get("killed", []):
			for q in w.people:
				if w.death.close(q, w.people[dead]) and q.id not in plan.crew and q.id not in told: told.push_front(q.id)
		told = told.filter(func(id): return id != o.id and w.people[id].status == "free")
		var ev: int = w.event("cold", [o.id], plan.target, [c.last_ev, plan.crime_ev], {"told": told, "victim": plan.killed[0] if plan.mode == "killing" else -1})
		w.mask.failed_by_police(told, ev, plan)
	return false


func _add_suspect(c: Dictionary, who: int, ev: int, basis: String) -> void:
	c.done.append(who)
	c.tasks.append({"k": "question", "who": who, "tries": 0})
	c["why_%d" % who] = {"ev": ev, "basis": basis}


## Compare the descriptions with everyone on the block. The best fit is not always the right one.
func _best_match(c: Dictionary) -> int:
	var by := {}
	var seen := 0
	for cl in c.clues:
		if cl.looks.is_empty():
			continue
		seen += 1
		by[cl.by] = true
	if seen == 0:
		return -1
	var top := 0.0
	var best := -1
	for p in w.people:
		if by.has(p.id) or p.role in ["officer", "detective"] or p.id in c.done or p.status != "free" or p.job == c.place:
			continue
		var s := 0.0
		for cl in c.clues:
			if cl.looks.is_empty():
				continue
			for k in ["height", "build", "coat"]:
				if cl.looks.has(k): s += (1.0 if cl.looks[k] == p.get(k) else -0.8) / seen
			if cl.looks.has("limp"): s += (1.5 if w.brawl.has_mark(p, "leg") else -0.5) / seen
		s += 0.5 * mini(p.record, 2)
		if s > top + 0.01:
			top = s
			best = p.id
	return best if top >= 1.4 else -1


func finish(o, a: Dictionary) -> bool:
	match a.k:
		"respond":
			if a.get("backup", false): _back_up(o, w.cases[a.case], a.ev)
			else: _arrive(o, w.cases[a.case], a.ev)
		"patrol", "chase": pass
		"take_back": _taken_back(o, w.people[a.who])
		"interview":
			var c: Dictionary = w.cases[a.case]
			c.busy = -1
			if w.reached(o, w.people[a.who]):
				_drop_task(c, "interview", a.who)
				_statement(w.people[a.who], c, w.event("interviewed", [o.id, a.who], w.map.place_of(o.pos), [c.ev], {}))
		"ask_shop":
			var c: Dictionary = w.cases[a.case]
			c.busy = -1
			if w.reached(o, w.people[a.who]):
				_drop_task(c, "ask_shop", a.who)
				_ask_shop(o, c, w.people[a.who])
		"question":
			var c: Dictionary = w.cases[a.case]
			c.busy = -1
			var q = w.people[a.who]
			if q.status == "free" and w.reached(o, q) and q.act.get("k", "") != "rob":
				_drop_task(c, "question", a.who)
				_question(o, c, q)
		"take_in": _take_in(o, w.cases[a.case], a.ids, a.ev, a.got)
		"escort":
			if a.has("who"): _booked(o, a)
			for x in a.get("also", []): _booked(o, {"who": x[0], "ev": x[1], "case": a.case})
		_: return false
	return true


func _drop_task(c: Dictionary, k: String, who: int) -> void:
	for t in c.tasks:
		if t.k == k and t.who == who:
			c.tasks.erase(t)
			return


# ---- at the scene

func _arrive(o, c: Dictionary, why: int) -> void:
	var plan: Dictionary = w.plans[c.crime]
	c.arrived = true
	for id in plan.get("killed", []): w.people[id].found = true
	if plan.step == "act" and o.pos != w.places[c.place].safe and not _spot(o):
		w.go(o, "respond", w.places[c.place].safe, 1, {"case": c.id, "ev": why}, 4)
		return
	if o.act.get("k", "") == "chase":
		return
	var down: Array = plan.crew.filter(func(id): return w.people[id].status == "free" and w.people[id].act.get("k", "") == "down" and w.can_see(o, w.people[id].pos))
	if down.is_empty() and _spot(o):
		return
	var ev: int = w.event("arrived", [o.id], c.place, [why], {"late": plan.step != "act", "minutes": (w.tick - w.events[why].t) / MIN, "down": down})
	c.last_ev = ev
	var l = w.places[c.place]
	if plan.mode == "break-in" and l.unfound >= 0 and plan.step != "act":
		l.unfound = -1
		l.forced = false
	for it in w.items:
		if it.place == c.place and not it.history.is_empty() and it.id == plan.tool:
			c.tool = it.id
			w.give(it, -1, desk(o.pos), w.event("found_tool", [o.id], c.place, [plan.get("left_tool", ev), ev], {"item": it.kind}))
			c.tool_ev = it.history[-1]
	if plan.get("shots", 0) > 0 and not c.has("tool") and plan.tool >= 0:
		c.tool = plan.tool
		c.tool_ev = w.event("found_casing", [o.id], c.place, [plan.get("fight_ev", ev), ev], {"shots": plan.shots})
	for it in w.items:
		if it.kind == "bag of cash" and it.id == plan.bag and it.place == c.place and it.cash > 0:
			_recover(it, c.place, ev)
	for p in w.people:
		if p.id != o.id and (w.map.place_of(p.pos) == c.place or plan.mode == "killing" and w.can_see(o, p.pos)) and not w.crime.belief(p, c.crime).is_empty() and p.id not in plan.crew and p.status == "free":
			c.tasks.append({"k": "interview", "who": p.id, "tries": 0})
	for id in w.staff_in(c.place):
		if not w.crime.belief(w.people[id], c.crime).is_empty():
			_statement(w.people[id], c, ev)
	if not down.is_empty(): _take_in(o, c, down, ev, [])


## Goes to each of them in turn, nearest first, and brings them all in together.
func _take_in(o, c: Dictionary, ids: Array, why: int, got: Array) -> void:
	ids = ids.filter(func(id): return w.people[id].status == "free" and w.people[id].act.get("k", "") == "down")
	if ids.is_empty():
		if not got.is_empty(): w.go(o, "escort", w.places[desk(o.pos)].safe, 5 * MIN, {"who": got[0][0], "case": c.id, "ev": got[0][1], "also": got.slice(1)})
		return
	ids.sort_custom(func(a, b): return w.map.apart(w.people[a].pos, o.pos) * 1000 + a < w.map.apart(w.people[b].pos, o.pos) * 1000 + b)
	var q = w.people[ids[0]]
	if (q.pos - o.pos).length_squared() > 2:
		w.go(o, "take_in", q.pos, 1, {"case": c.id, "ids": ids, "ev": why, "got": got}, 5)
		return
	_arrest(o, q, c, "scene", [w.plans[c.crime].end_ev, why])
	_take_in(o, c, ids.slice(1), why, got + [[q.id, q.arrest_ev]])


## Does this officer see someone running with a mask on?
func _spot(o) -> bool:
	for q in w.people:
		if q.hidden and q.status == "free" and q.id != o.id and w.can_see(o, q.pos):
			for c in w.cases:
				if c.crime == q.plan:
					w.event("chase", [o.id, q.id], w.map.place_of(q.pos), [w.plans[q.plan].crime_ev, c.ev], {})
					w.things.get_out(o)      # a car they came in stays at the kerb
					o.act = {"k": "chase", "who": q.id, "case": c.id, "lost": 0}
					chasing = true
					o.path = []
					o.next = w.NEVER
					c.sent = true
					return true
	return false


## Runs every tick: officers notice masked runners, and chases move.
func step() -> void:
	if not w.crime.live and not chasing:
		return
	chasing = _chasing()
	var masked := false
	for q in w.people:
		masked = masked or (q.hidden and q.act.get("k", "") == "flee")
	for o in w.people:
		if o.role not in ["officer", "detective"] or o.status != "free":
			continue
		chasing = chasing or o.act.get("k", "") == "chase"
		var k: String = o.act.get("k", "")
		if k == "chase":
			_chase(o)
		elif masked and k in ["patrol", "respond", "work"] and w.tick % 2 == 0:
			for q in w.people:
				if q.hidden and q.act.get("k", "") == "flee" and w.can_see(o, q.pos):
					var plan: Dictionary = w.crime.plan_of(q)
					if plan.is_empty() or plan.crime_ev < 0:
						continue
					var c := case_for(plan, plan.crime_ev)
					c.sent = true
					w.event("chase", [o.id, q.id], w.map.place_of(q.pos), [plan.crime_ev, c.ev], {})
					w.things.get_out(o)      # a car they came in stays at the kerb
					o.act = {"k": "chase", "who": q.id, "case": c.id, "lost": 0}
					chasing = true
					o.path = []
					o.next = w.NEVER
					break


func _chasing() -> bool:
	for o in w.people:
		if o.act.get("k", "") == "chase":
			return true
	return false


func _chase(o) -> void:
	var q = w.people[o.act.who]
	var c: Dictionary = w.cases[o.act.case]
	if w.can_see(o, q.pos):
		o.act.lost = 0
		o.act.last = q.pos
		o.path = w.map.path(o.pos, q.pos)
	else:
		o.act.lost += 1
	w.move(o, 5)
	var k: String = q.act.get("k", "")
	var here: bool = (o.pos - q.pos).length_squared() <= 2
	if q.status != "free":        # someone else got there first
		w.go(o, "respond", w.places[c.place].counter, MIN, {"case": c.id, "ev": c.ev})
		return
	if k == "down" and here:
		w.stop(o)
		_arrest(o, q, c, "scene", [w.plans[c.crime].end_ev])
		return
	if k == "fight" and here:
		for f: Dictionary in w.fights:          # another officer has hold of them, so pile in
			if f.on and f.a == q.id and f.over == "arrest" and f.b != o.id:
				w.stop(o)
				w.brawl.back_up(f, o, [w.plans[c.crime].crime_ev], {"case": c.id, "plan": c.crime, "backup": true})
				break
		return
	if k == "down" and o.act.lost <= 18:
		return
	var gone: bool = k not in ["flee", "fight", "down"]
	# Getting indoors is no escape from somebody who is looking at you across the room.
	if (o.pos - q.pos).length_squared() <= (4 if gone else 2) and (not gone or o.act.lost == 0):
		_catch(o, q, c)
	elif o.act.lost > 18 or gone:
		w.event("lost_chase", [o.id, q.id], w.map.place_of(o.pos), [w.plans[c.crime].crime_ev, w.above.blame(["fog", "storm"])], {"sky": w.sky.kind})
		o.beliefs.append({"ev": w.plans[c.crime].crime_ev, "crime": c.crime, "of": q.id, "who": -1, "sure": 0.0, "source": "saw", "near": 6,
			"looks": {"height": q.height, "build": q.build, "coat": q.coat}, "given": true})
		c.clues.append({"by": o.id, "who": -1, "looks": {"height": q.height, "build": q.build, "coat": q.coat}, "sure": 0.0, "ev": w.events.size() - 1})
		w.go(o, "respond", w.places[c.place].counter, MIN, {"case": c.id, "ev": c.ev})


func _catch(o, q, c: Dictionary) -> void:
	w.stop(o)
	var causes := [w.plans[c.crime].crime_ev]
	if q.nerve + w.rng.randf() * 0.5 > 1.05:
		var plan: Dictionary = w.plans[c.crime]
		w.brawl.start(q, o, causes, "arrest", {"case": c.id, "plan": plan.id}, plan.tool if plan.tool >= 0 and w.items[plan.tool].holder == q.id else -1)
		return
	_arrest(o, q, c, "chase", causes)


func after_fight(q, o, after: Dictionary, ev: int) -> void:
	var c: Dictionary = w.cases[after.case]
	if w.events[ev].d.winner == o.id and q.status == "free":
		_arrest(o, q, c, "chase", [ev])
		for f: Dictionary in w.fights.duplicate():          # whoever else had hold of them lets go
			if f.on and f.a == q.id and f.over == "arrest": w.brawl._end(f, -1, "broken_off")
		return
	if q.status == "free" and q.act.is_empty() and q.plan >= 0:
		w.crime._send(q, w.places[q.home].safe, "flee", 5)
	if o.status == "free" and o.act.is_empty() and o.injury < 60.0 and not after.get("backup", false):
		w.go(o, "respond", w.places[c.place].counter, MIN, {"case": c.id, "ev": c.ev})


# ---- suspects

func _ask_shop(o, c: Dictionary, seller) -> void:
	var it: Dictionary = w.items[c.tool]
	var buyer: int = w.events[it.sold].who[0]
	var tells: bool = seller.honesty > 0.3
	var ev: int = w.event("asked_shop", [o.id, seller.id, buyer], w.map.place_of(o.pos), [c.get("tool_ev", c.ev), it.sold], {"item": it.kind, "lent": w.events[it.sold].kind == "lent_gun", "tells": tells, "casing": it.place < 0 or w.places[it.place].kind != "police"})
	c.last_ev = ev
	if tells:
		c.done.erase(buyer)
		c.clues.append({"by": seller.id, "who": buyer, "looks": {}, "sure": 0.75, "ev": ev})


func _question(o, c: Dictionary, q) -> void:
	var plan: Dictionary = w.plans[c.crime]
	var why: Dictionary = c["why_%d" % q.id]
	var did: bool = q.id in plan.crew
	var here: int = w.map.place_of(q.pos)
	var ask: int = w.event("questioned", [o.id, q.id], here, [why.ev, c.ev], {"basis": why.basis, "guilty": did})
	c.last_ev = ask
	var t: int = w.events[plan.crime_ev].t
	# A real alibi: someone whose own trail puts them in the same building at that minute.
	var at: int = w.was_at(q, t)
	var friend := -1
	for p in w.people:
		if p.id == q.id or p.id in plan.crew or p.status == "dead":
			continue
		if p.status != "free" or w.asleep(p):
			continue
		if not did and at >= 0 and w.was_at(p, t) == at:
			friend = p.id
			break
		if did and p.home == q.home and w.was_at(p, t) == p.home and p.loyalty > 0.62 and p.rel.get(q.id, 0.0) > 55.0 and p.honesty < 0.6:
			friend = p.id
			break
	if friend >= 0 and why.basis != "named":
		w.event("alibi", [friend, q.id, o.id], at if not did else q.home, [ask], {"lie": did, "phone": not w.reached(o, w.people[friend])})
		return
	# A name is enough to look through the home. A description alone usually is not.
	var bag: Dictionary = {}
	for it in w.items if why.basis == "named" or w.rng.randf() < 0.3 * o.sharp else []:
		if it.kind == "bag of cash" and it.place == q.home and it.cash > 0 and plan.bag == it.id:
			bag = it
	if not bag.is_empty():
		var ev: int = w.event("search_hit", [o.id, q.id], q.home, [ask, plan.loot_ev], {"amt": bag.cash})
		_recover(bag, c.place, ev)
		_arrest(o, q, c, "search", [ev])
		return
	var press: float = o.sharp * 0.6 + (0.35 if why.basis == "named" else 0.0) + w.rng.randf() * 0.4
	if why.basis == "rumor": press += 0.12
	# Someone described a power at the scene, and using one leaves a mark for a day.
	var mark: Dictionary = w.powers.trace_on(q.id)
	if not mark.is_empty() and mark.text != "":
		var told := {}
		for cl in c.clues: told[cl.by] = true
		for e in w.events.slice(plan.crime_ev):
			if e.kind == "power" and e.who[0] == q.id and plan.crime_ev in e.causes and e.seen.any(func(id): return told.has(id) or id == o.id):
				ask = w.event("marked", [o.id, q.id], here, [ask, mark.ev], {"trace": mark.text})
				press += 0.4
				break
	if did and press > 0.45 + q.nerve * 0.6:
		var ev: int = w.event("confessed", [q.id, o.id], here, [ask], {})
		_arrest(o, q, c, "confession", [ev])
		return
	# Tired of the case, short on doubt. This is how the wrong person gets a cell.
	if friend < 0 and w.rng.randf() < 0.55 * (1.0 - o.sharp) + 0.15 * mini(q.record, 1):
		var hunch: int = w.event("hunch", [o.id, q.id], here, [ask], {"guilty": did, "basis": why.basis})
		_arrest(o, q, c, "hunch", [hunch])
		return
	var ev: int = w.event("let_go", [o.id, q.id], here, [ask], {"guilty": did})
	if not did:
		q.grudges.append({"who": o.id, "place": -1, "ev": ev, "heat": 0.3 * q.temper, "done": false})
		for cl in c.clues:
			if cl.who == q.id and cl.by != o.id:
				q.rel[cl.by] = q.rel.get(cl.by, 0.0) - 30.0


func _recover(bag: Dictionary, to: int, ev: int) -> void:
	var amt: int = w.pay(["i", bag.id], ["l", to], bag.cash)
	w.give(bag, -1, desk(w.places[to].front), ev)
	if amt > 0:
		w.event("recovered", [], to, [ev], {"amt": amt})


func _arrest(o, q, c: Dictionary, how: String, causes: Array) -> void:
	var ev: int = w.event("arrest", [o.id, q.id], w.map.place_of(q.pos), causes, {"how": how, "home": o.home == q.home})
	c.last_ev = ev
	c.arrested.append(q.id)
	if not c.has("arrest_evs"): c.arrest_evs = []
	c.arrest_evs.append(ev)
	if q.persona >= 0: w.personas[q.persona].active = false
	for it in w.items:
		if it.holder == q.id and it.kind == "bag of cash":
			_recover(it, c.place, ev)
		elif it.holder == q.id and it.id == w.plans[c.crime].tool:
			w.give(it, -1, desk(q.pos), ev)
	var cell: Vector2i = w.places[desk(q.pos)].safe
	w.stop(q)
	q.status = "held"
	q.hidden = false
	q.arrest_ev = ev
	q.release_day = w.day() + 2
	q.cell = {}
	q.act = {"k": "escorted", "speed": 3, "dur": 1}
	q.path = w.map.path(q.pos, cell)
	q.next = w.tick + 1
	w.go(o, "escort", cell, 5 * MIN, {"who": q.id, "case": c.id, "ev": ev})


## At the station. People who feel no loyalty give up their partners.
func _booked(o, a: Dictionary) -> void:
	var q = w.people[a.who]
	var c: Dictionary = w.cases[a.case]
	var plan: Dictionary = w.plans[c.crime]
	if q.id not in plan.crew:
		w.event("says_innocent", [q.id, o.id], desk(q.pos), [a.ev], {})
		return
	_clear_innocent(c, q, a.ev)
	for id in plan.crew:
		var r = w.people[id]
		if id == q.id or r.status != "free" or c.has("gave_%d" % q.id) or not (w.reached(q, o) or w.reached(o, q)):      # names are given to someone's face
			continue
		c["gave_%d" % q.id] = true
		if q.loyalty + q.rel.get(id, 0.0) / 250.0 + w.rng.randf() * 0.3 < 0.75:
			var ev: int = w.event("gave_up", [q.id, id, o.id], desk(q.pos), [a.ev], {})
			r.rel[q.id] = r.rel.get(q.id, 0.0) - 60.0
			r.grudges.append({"who": q.id, "place": -1, "ev": ev, "heat": 0.4 + 0.5 * r.temper, "done": false})
			c.done.erase(id)
			c.clues.append({"by": q.id, "who": id, "looks": {}, "sure": 0.95, "ev": ev})
		else:
			w.event("held_tongue", [q.id, id], desk(q.pos), [a.ev], {})


func midnight() -> void:
	for p in w.people:
		if p.status != "held":
			continue
		p.status = "jailed"
		p.record += 1
		var hurt := 0
		var since: int = w.tick
		for c in w.cases:
			if p.arrest_ev in c.get("arrest_evs", []): since = mini(since, w.events[w.plans[c.crime].crime_ev].t)
		for e in w.events:
			if e.t >= since and e.kind == "fight" and e.who[0] == p.id and e.d.over in ["robbery", "arrest"] and e.d.winner == p.id:
				hurt += 1
		var killed := false
		for c in w.cases:
			if p.arrest_ev in c.get("arrest_evs", []) and not w.plans[c.crime].get("killed", []).is_empty():
				killed = true
		var days := 75 if killed else 12 + 6 * hurt
		p.release_day = w.day() + days
		var ev: int = w.event("jailed", [p.id], desk(p.pos), [p.arrest_ev], {"days": days, "hurt": hurt > 0, "killed": killed})
		p.plan = -1
		if p.job >= 0:
			w.life.lose_job(p, "fired", [ev])
		var rest: Array = w.people.filter(func(q): return q.home == p.home and q.id != p.id and q.status not in ["dead", "jailed"])
		if rest.size() == 1 and rest[0].status == "free":
			for q in rest:
				w.event("left_alone", [q.id, p.id], q.home, [ev], {"rel": int(q.rel.get(p.id, 0.0))})
	for c in w.cases:
		if not c.open:
			continue
		# Closed when they have as many people as anyone reported seeing. That can be wrong.
		var left := false
		for cl in c.clues:
			left = left or (cl.who >= 0 and cl.sure > 0.55 and cl.who not in c.done)
		if c.arrested.size() >= c.count and not left and c.tasks.is_empty():
			var plan: Dictionary = w.plans[c.crime]
			c.open = false
			c.end = "solved"
			w.event("solved", c.arrested.duplicate(), c.place, [c.last_ev], {"days": w.day() - c.since,
				"wrong": c.arrested.filter(func(id): return id not in plan.crew), "missed": plan.crew.filter(func(id): return id not in c.arrested), "victim": plan.killed[0] if plan.mode == "killing" else -1})
	for plan in w.plans:           # a bag left on the premises is found when the lights come on
		if plan.step == "done" and plan.bag >= 0 and w.items[plan.bag].place == plan.target and w.items[plan.bag].cash > 0:
			_recover(w.items[plan.bag], plan.target, plan.end_ev)


func release(p, _why: String) -> void:
	p.status = "free"
	p.release_day = -1
	p.arrest_ev = -1
	p.quiet_until = w.day() + 6
	var last := -1
	for e in w.events:
		if e.kind == "jailed" and e.who[0] == p.id:
			last = e.id
	w.event("released", [p.id], desk(p.pos), [last], {})
	w.stop(p)
