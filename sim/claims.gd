extends RefCounted
## Who answers for what gets smashed. The bill is what the repair really cost, and it goes to whoever did it, if anyone can name them.
##   smashed -> repaired and paid for -> find out who it was -> ask them for the money -> if they refuse, a hearing -> paid, or taken from wages
## Nobody can be billed through a mask. That has to wait until somebody knows whose face is under it.
## w.claims: {id, fight, place, did, mask, plan, saw, evs, amt, payer, by, who, told, step, day, tries, ev}

const MIN := 12
const GIVE_UP := 45           # days

var w


func _init(world) -> void:
	w = world


## Called for every wall, window or piece of furniture that breaks. `did` threw or shot, `at` is where it broke.
func smashed(b: Dictionary, did: int, ev: int) -> void:
	if b.place < 0: return
	var v = w.people[did]
	if v.home == b.place or v.job == b.place and v.role not in ["officer", "detective"]: return
	var start: int = w.events[w.events[ev].causes[0]].causes[0]
	var c := {}
	for x in w.claims:
		if x.fight == start and x.place == b.place and x.did == did and not x.has("car"): c = x
	if c.is_empty():
		c = {"id": w.claims.size(), "fight": start, "place": b.place, "did": did, "hidden": v.hidden, "mask": v.persona if v.hidden and v.plan < 0 else -1, "plan": v.plan, "saw": {}, "evs": [], "amt": 0,
			"payer": [], "by": -1, "who": -1, "told": [], "step": "open", "day": w.day(), "began": w.day(), "tries": 0, "ev": ev,
			"duty": v.role in ["officer", "detective"] and w.events[start].d.over not in ["grudge", "debt"] and (v.get("visitor") == true or w.life.shift_at(v, w.tick))}
		w.claims.append(c)
	c.evs.append(ev)
	for id in w.who_sees(Vector2i(b.at[0], b.at[1])) + w.who_sees(v.pos):
		var p = w.people[id]
		if id == did or c.saw.has(id): continue
		c.saw[id] = not v.hidden and (_knows(p, v) or id in w.events[start].who and w.events[start].d.over in ["debt", "grudge"])
		if (p.home == b.place or p.job == b.place) and p.id not in w.events[w.events[ev].causes[0]].who and (v.hidden or c.saw[id]):
			w.brawl._blame(p, v, ev, 0.15 + 0.3 * p.temper)


## The same for a thrown car. It is the owner who asks, wherever the car was.
func car_hurt(car: Dictionary, v, ev: int) -> void:
	if car.owner < 0 or car.owner == v.id or w.people[car.owner].visitor: return
	var start: int = w.events[ev].causes[-1]
	for x in w.claims:
		if x.get("car", -1) == car.id and x.fight == start and x.did == v.id and x.step != "closed": return
	var c := {"id": w.claims.size(), "car": car.id, "fight": start, "place": w.people[car.owner].home, "did": v.id, "hidden": v.hidden, "mask": v.persona if v.hidden and v.plan < 0 else -1, "plan": v.plan, "saw": {}, "evs": [ev], "amt": 0,
		"payer": [], "by": car.owner, "who": -1, "told": [], "step": "open", "day": w.day(), "began": w.day(), "tries": 0, "ev": ev,
		"duty": v.role in ["officer", "detective"] and w.events[start].d.over not in ["grudge", "debt"] and (v.visitor or w.life.shift_at(v, w.tick))}
	for id in w.events[ev].seen:
		if id != v.id: c.saw[id] = not v.hidden and (_knows(w.people[id], v) or id in w.events[start].who and w.events[start].d.over in ["debt", "grudge"])
	w.claims.append(c)


## What the owner is out of pocket: the repair, or what the car was worth.
func car_paid(car: int, p, amt: int, ev: int) -> void:
	var open: Array = w.claims.filter(func(c): return c.get("car", -1) == car and c.by == p.id and c.step in ["open", "named"] and c.amt == 0)      # not for what somebody did to it later
	var last: Array = open.filter(func(c): return c.evs.any(func(x): return x in w.events[ev].causes))
	for c in last if not last.is_empty() else open.slice(-1):       # one repair is paid for once
		c.amt = amt
		c.payer = ["p", p.id]
		c.day = w.day()
		c.ev = ev


## A whole building. It belongs to the bank, so somebody who works there asks for the money. What was still open for its walls goes with it.
func fell(it: Dictionary) -> void:
	var saw := {}
	for c in w.claims:
		if c.place in it.places and c.step != "closed" and not c.has("car"):
			if it.boss >= 0: c.boss = it.boss
			elif not it.city: c.bank = it.bank
			if c.did == it.by: saw.merge(c.saw)
			if c.amt <= 0: c.step = "closed"
	var v = w.people[it.by]
	var evs: Array = w.events[it.ev].causes.filter(func(e): return w.events[e].kind in ["smashed", "burnt", "eaten", "wiring_blown"])
	if evs.is_empty(): return
	var start: int = w.events[w.events[evs[0]].causes[0]].causes[0]
	var c := {"id": w.claims.size(), "fell": it.ev, "fight": start, "place": it.place, "did": v.id, "hidden": v.hidden, "mask": v.persona if v.hidden and v.plan < 0 else -1, "plan": v.plan, "saw": saw, "evs": evs, "amt": 0,
		"payer": [], "by": -1, "who": -1, "told": [], "step": "open", "day": w.day(), "began": w.day(), "tries": 0, "ev": it.ev,
		"duty": v.role in ["officer", "detective"] and w.events[start].d.over not in ["grudge", "debt"] and (v.visitor or w.life.shift_at(v, w.tick))}
	for e in evs:
		for id in w.events[e].seen:
			if id != v.id and not saw.has(id): saw[id] = not v.hidden and _knows(w.people[id], v)
	if it.boss >= 0: c.boss = it.boss
	elif not it.city: c.bank = it.bank
	w.claims.append(c)


## It stands again, and this is what it cost.
func built(it: Dictionary, _p, ev: int) -> void:
	for c in w.claims:
		if c.get("fell", -1) != it.ev: continue
		c.amt = it.cost
		c.payer = ["l", it.place] if w.places[it.place].kind == "bank" else ["c", 0] if it.city else ["l", it.bank] if it.boss < 0 else ["p", it.boss]
		c.day = w.day()
		c.began = w.day()
		c.ev = ev


## Who may ask: the owner of a car, somebody from the bank for a building, and otherwise anybody who lives or works there.
func _may(p, c: Dictionary) -> bool:
	if c.has("car"): return p.id == c.by
	if c.has("bank"): return p.job == c.bank
	if c.has("boss"): return p.id == c.boss
	return p.home == c.place or p.job == c.place or p.visitor and p.id == c.by


func _harm(c: Dictionary) -> String:
	return "the damage to a car" if c.has("car") else "the damage at " + w.places[c.place].name


## Would they know this face?
func _knows(p, v) -> bool:
	return absf(p.rel.get(v.id, 0.0)) >= 12.0 or p.home == v.home or p.job >= 0 and p.job == v.job


## The repair has a price now, and somebody who paid it.
func paid_for(p, b: Dictionary, amt: int, payer: Array) -> void:
	for c in w.claims:
		if b.ev in c.evs and c.step in ["open", "named"]:
			c.amt += amt
			c.payer = payer
			var mine: Array = c.get_or_add("shares", []).filter(func(x): return x[0] == payer)
			if mine.is_empty(): c.shares.append([payer, amt])
			else: mine[0][1] += amt
			c.by = p.id
			c.day = w.day()
			c.ev = b.part


# ---- free time

func chores(p) -> bool:
	for c in w.claims:
		if c.amt <= 0 or c.step == "closed" or c.day >= w.day() or c.did == p.id: continue
		if c.by != p.id:
			if not _may(p, c) or c.by >= 0 and w.people[c.by].status == "free" and _may(w.people[c.by], c): continue
			c.by = p.id
		if _go(p, c): return true
	return false


func _go(p, c: Dictionary) -> bool:
	c.day = w.day()
	if c.who < 0: _find_out(p, c)
	if c.who >= 0 and w.people[c.who].status == "dead":
		_drop(p, c, "dead")
		return false
	if w.day() > c.began + GIVE_UP or c.tries >= 8:
		_drop(p, c, "unknown" if c.who < 0 else "refused" if c.step == "refused" else "never_in")
		return false
	if c.who < 0:
		var ask: Array = c.saw.keys().filter(func(id): return c.saw[id])       # first whoever has a name, then whoever saw a face
		if not c.hidden: ask += c.saw.keys().filter(func(id): return not c.saw[id])
		for id in ask:
			if id not in c.told and id != p.id and w.people[id].status == "free":
				c.tries += 1
				w.go(p, "ask_damage", w.look_for(p, w.people[id]), 5 * MIN, {"claim": c.id, "who": id})
				return true
		if not c.hidden: _drop(p, c, "unknown")
		return false
	var v = w.people[c.who]
	if v.status != "free" or v.visitor: return false       # no address to go to. Perhaps they come back
	c.tries += 1
	if c.step == "refused":
		var j = judge(c)
		if j == null: return false
		w.go(p, "hearing", w.look_for(p, j), 20 * MIN, {"claim": c.id, "who": j.id})
	else:
		w.go(p, "demand", w.look_for(p, v), 5 * MIN, {"claim": c.id, "who": v.id})
	return true


## What they know themselves, or what everybody knows by now.
func _find_out(p, c: Dictionary) -> void:
	if c.saw.get(p.id, false):
		c.who = c.did
		if p.id not in c.told: c.told.append(p.id)
		return
	if c.mask >= 0:
		for b in p.beliefs:
			if b.get("mask", -1) == c.mask and b.who >= 0 and b.sure >= 0.75:
				c.who = b.who          # right or wrong
				c.told.append(p.id)
				c.ev = b.get("rec_ev", c.ev)
	if c.plan >= 0:
		for x in w.cases:
			if x.crime == c.plan and x.end == "solved" and c.did in x.arrested:
				c.who = c.did
				c.told.append(p.id)
				c.ev = x.last_ev


func _drop(p, c: Dictionary, why: String) -> void:
	if why == "unknown" and c.get("silent", false): why = "silent"
	c.step = "closed"
	c.end = w.event("claim_dropped", [p.id] + ([c.who] if c.who >= 0 else []), c.place, [c.ev, c.evs[0]], {"why": why, "amt": c.amt, "car": c.get("car", -1), "fell": c.has("fell")})


## Nobody here is paid to be a judge. The town asks the most honest person over forty who has no part in it.
func judge(c: Dictionary):
	var best = null
	for q in w.people:
		if q.age < 40 or q.status != "free" or q.record > 0 or q.role in ["officer", "detective"] or q.id in [c.by, c.who, c.did] or _may(q, c) or q.home == w.people[c.who].home: continue
		if best == null or q.honesty > best.honesty: best = q
	return best


func finish(p, a: Dictionary) -> bool:
	if a.k not in ["ask_damage", "demand", "hearing"]: return false
	var c: Dictionary = w.claims[a.claim]
	var q = w.people[a.who]
	if c.step == "closed" or not _may(p, c) or q.status != "free" or w.asleep(q) or w.brawl.busy(q) or q.act.get("k", "") == "down" or not w.reached(p, q): return true
	var here: int = w.map.place_of(p.pos)
	match a.k:
		"ask_damage":
			var told: bool = q.rel.get(c.did, 0.0) + 40.0 * q.loyalty - 50.0 * q.honesty <= 30.0
			c.told.append(q.id)
			var how := "silent" if not told else "names" if c.saw[q.id] else "face" if _knows(p, w.people[c.did]) else "stranger"
			c.ev = w.event("asks_damage", [p.id, q.id, c.did], here, [c.ev, c.evs[0]], {"how": how, "place": c.place, "car": c.get("car", -1), "fell": c.has("fell")})
			if how == "silent": c.silent = true
			if how in ["names", "face"]:
				c.who = c.did
				c.tries = 0
				if not w.people[c.did].hidden: w.brawl._blame(p, w.people[c.did], c.ev, 0.1 + 0.3 * p.temper)
		"demand": _demand(p, q, c, here)
		"hearing": _hearing(p, q, c, here)
	return true


## Who gets how much: the shop, the bank or the city may each have paid for a part of it.
func _shares(c: Dictionary) -> Array: return c.get("shares", [[c.payer, c.amt]])


func _demand(p, v, c: Dictionary, here: int) -> void:
	if c.get("duty", false) and w.city >= c.amt + 1000:       # done on the city's business
		for x in _shares(c):
			if x[0] != ["c", 0]: w.pay(["c", 0], x[0], x[1])
		c.end = w.event("city_covers", [p.id, v.id], here, [c.ev, c.evs[0]], {"amt": c.amt, "place": c.place, "car": c.get("car", -1), "fell": c.has("fell")})
		c.step = "closed"
		return
	var willing: float = 0.35 + 0.6 * v.honesty - 0.25 * v.greed + 0.05 * c.told.size()
	if w.powers.state.roles.get(v.id, {}).get("choice", "") == "protect" and w.events[c.fight].d.over in ["robbery", "stop"]: willing -= 0.2      # they were helping
	if c.who != c.did: willing = 0.0
	var how := "refuses"
	if w.rng.randf() < willing: how = "pays" if v.cash >= c.amt + 40 else "agrees"
	c.ev = w.event("demand", [p.id, v.id], here, [c.ev, c.evs[0]], {"how": how, "amt": c.amt, "place": c.place, "car": c.get("car", -1), "fell": c.has("fell"), "right": c.who == c.did})
	match how:
		"pays":
			for x in _shares(c): w.pay(["p", v.id], x[0], x[1])
			c.step = "closed"
		"agrees":
			for x in _shares(c): w.life.owe(v, "damage", x[0], x[1], 14, [c.ev], _harm(c))
			c.step = "closed"
		"refuses":
			c.step = "refused"
			c.tries = 0
			p.rel[v.id] = p.rel.get(v.id, 0.0) - 25.0
			p.grudges.append({"who": v.id, "place": -1, "ev": c.ev, "heat": 0.25 + 0.4 * p.temper, "day": w.day(), "done": false})


## Heard on the spot. What counts is how many people saw it and will say so, and a judge is only human.
func _hearing(p, j, c: Dictionary, here: int) -> void:
	var v = w.people[c.who]
	var saw: int = c.told.filter(func(id): return c.saw.has(id)).size()
	var odds: float = 0.2 + 0.3 * saw + (0.4 if c.plan >= 0 else 0.0) + (j.rel.get(p.id, 0.0) - j.rel.get(v.id, 0.0)) / 400.0
	var won: bool = w.rng.randf() < clampf(odds, 0.05, 0.95)
	c.end = w.event("judgment", [j.id, p.id, v.id], here, [c.ev, c.evs[0]], {"won": won, "saw": saw, "amt": c.amt, "place": c.place, "car": c.get("car", -1), "fell": c.has("fell")})
	c.step = "closed"
	if won:
		for x in _shares(c): w.life.owe(v, "judgment", x[0], x[1], 7, [c.end], _harm(c))
		v.rel[j.id] = v.rel.get(j.id, 0.0) - 20.0
