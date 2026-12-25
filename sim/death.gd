extends RefCounted
## What a death does to the people left behind. Nobody comes back.
## The body lies where it fell until midnight; then come the funeral, the empty job and the grief.

const MIN := 12
const DAY := 17280

var w


func _init(world) -> void:
	w = world


## `why` is the blow that did it. `by` is whoever struck it.
func die(p, by, why: int, over: String, tool: String) -> int:
	if w.habits.life.cheats_death(p, why):
		return why
	w.settle(p)
	var ev: int = w.event("death", [p.id, by.id], w.map.place_of(p.pos), [why], {"over": over, "tool": tool, "masked": p.hidden, "by_masked": by.hidden})
	w.events[ev].seen = w.who_sees(p.pos).filter(func(id): return id != p.id)
	p.status = "dead"
	p.died_ev = ev
	p.act = {"k": "dead"}
	p.path = []
	p.next = w.NEVER
	p.found = w.events[ev].seen.any(func(id): return id != by.id and w.people[id].plan < 0 and not w.asleep(w.people[id]))
	_leave_crime(p, ev)
	if p.hidden and p.plan >= 0:          # a robber's mask comes off, and nobody has to guess any more
		var bare: int = w.event("unmasked", [p.id], w.map.place_of(p.pos), [ev], {"name": ""})
		for id in w.events[ev].seen:
			for b in w.people[id].beliefs:
				if b.crime == p.plan and b.get("of", -1) == p.id:
					b.who = p.id
					b.sure = 0.95
					b.rec_ev = bare
	if p.persona >= 0 and w.personas[p.persona].active:
		w.personas[p.persona].active = false
		if p.hidden:
			var saw: Array = w.events[ev].seen
			w.event("unmasked", [p.id] + saw.slice(0, 1), w.map.place_of(p.pos), [ev], {"name": w.personas[p.persona].name})
	p.hidden = false
	_to_the_police(p, by, ev, over)
	return ev


func _leave_crime(p, ev: int) -> void:
	if p.plan < 0:
		return
	var plan: Dictionary = w.plans[p.plan]
	if plan.step in ["act", "flee"]:
		if p.id not in plan.down: plan.down.append(p.id)
	elif plan.leader == p.id:
		w.crime._drop(plan, "dead", [ev])
	else:
		plan.crew.erase(p.id)
		p.plan = -1


## A death during a robbery belongs to that robbery. Any other killing is a crime of its own.
## Killing a robber or a masked intruder in self-defence is neither.
func _to_the_police(p, by, ev: int, over: String) -> void:
	var plan: Dictionary = w.crime.plan_of(by)
	if not plan.is_empty() and plan.crime_ev >= 0:
		if not plan.has("killed"): plan.killed = []
		plan.killed.append(p.id)
		w.crime._glimpse(plan, by)
		return
	if over == "accident" or by.role in ["officer", "detective"] or over == "robbery" and p.plan >= 0 or over == "visit" and p.persona >= 0:
		return
	plan = w.crime.open_killing(by, p, ev)
	if over == "poison":                  # whoever did it is long gone
		return
	w.crime._glimpse(plan, by)


## People who cared about the dead hold it against whoever they believe did it, right or wrong.
func learned(q, who: int, crime: int, ev: int) -> void:
	if who < 0 or who == q.id or q.role in ["officer", "detective"]:
		return
	for id in w.plans[crime].get("killed", []):
		if id == who or not close(q, w.people[id]):
			continue
		for g in q.grudges:
			if g.who == who and g.heat >= 0.65:
				return
		q.rel[who] = q.rel.get(who, 0.0) - 80.0
		var blame: int = w.event("blames", [q.id, who, id], w.map.place_of(q.pos), [ev, w.people[id].died_ev], {"right": who in w.plans[crime].crew})
		q.grudges.append({"who": who, "place": -1, "ev": blame, "heat": 0.65 + 0.35 * q.temper, "done": false})
		return


func close(q, dead) -> bool:
	return q.id != dead.id and q.status != "dead" and (q.home == dead.home and q.rel.get(dead.id, 0.0) > 0.0 or q.rel.get(dead.id, 0.0) > 45.0)


# ---- midnight

func midnight() -> void:
	w.wakes = w.wakes.filter(func(k): return w.tick < k.at + DAY)
	for p in w.people:
		if p.status == "dead" and p.buried < 0:
			if not p.found and w.day() > w.events[p.died_ev].t / DAY + 1:
				_look_in(p)
			if p.found:
				_bury(p)
				p.buried = w.day()


## Called when anyone gets where they were going: is there a body here nobody knows about?
func look(p) -> void:
	if p.status != "free" or w.asleep(p):
		return
	for q in w.people:
		if q.status == "dead" and not q.found and w.can_see(p, q.pos):
			var plan := _killing(q)
			if not plan.is_empty() and (p.id in plan.crew or w.crime.is_guarding(p, plan)):
				continue
			q.found = true
			var ev: int = w.event("found_body", [p.id, q.id], w.map.place_of(q.pos), [q.died_ev], {})
			if not plan.is_empty():
				w.police.dispatch(plan, ev, q.pos)


func any_unfound() -> bool:
	for q in w.people:
		if q.status == "dead" and not q.found: return true
	return false


func _killing(dead) -> Dictionary:
	for plan in w.plans:
		if dead.id in plan.get("killed", []): return plan
	return {}


## Missed for a day or more: an officer goes to look.
func _look_in(p) -> void:
	for o in w.police.on_duty():
		if o.act.get("k", "") in ["patrol", "work"]:
			w.go(o, "look_in", p.pos, MIN)
			return


# ---- the wake

func decide(p) -> bool:
	for k in w.wakes:
		if p.id in k.asked and w.tick > k.at - 40 * MIN and w.tick < k.at + 10 * MIN and not w.life.shift_at(p, w.tick):
			k.asked.erase(p.id)
			w.go(p, "mourn", w.map.floor_tile(k.place, false, w.rng), maxi(MIN, k.at + 50 * MIN - w.tick), {"wake": k.dead})
			return true
	return false


## The first to stand up says who was there.
func mourned(p, a: Dictionary) -> void:
	for k in w.wakes:
		if k.dead == a.wake and k.ev < 0 and w.map.place_of(p.pos) == k.place and w.tick >= k.at:
			var came := [p.id]
			for q in w.people:
				if q.id != p.id and q.act.get("k", "") == "mourn" and w.map.place_of(q.pos) == k.place: came.append(q.id)
			k.ev = w.event("wake", came, k.place, [w.people[k.dead].died_ev], {"dead": k.dead})


func _bury(p) -> void:
	# A dead robber is one the police no longer have to look for.
	for c in w.cases:
		if c.open and p.id in w.plans[c.crime].crew and p.id not in c.arrested:
			c.arrested.append(p.id)
	for it in w.items:
		if it.holder == p.id:
			var to: int = p.home
			if it.kind == "bag of cash":
				for plan in w.plans:
					if plan.bag == it.id: to = plan.target
			w.give(it, -1, to, p.died_ev)
	if p.slot >= 0:
		w.slots[p.slot].ev = p.died_ev
		w.slots[p.slot].after = p.id
	p.job = -1
	p.slot = -1
	p.role = ""
	p.wage = 0
	for d in w.debts:
		if not d.open:
			continue
		if d.who == p.id:
			d.open = false
			if d.kind in ["friend", "shark", "clinic"]:
				w.event("debt_dies", [p.id] + ([d.to[1]] if d.to[0] == "p" else []), -1, [p.died_ev, d.ev], {"amt": d.amt, "kind": d.kind, "label": d.label, "owed_to": false})
		elif d.to == ["p", p.id]:
			d.open = false
			w.event("debt_dies", [d.who, p.id], -1, [p.died_ev, d.ev], {"amt": d.amt, "kind": d.kind, "label": d.label, "owed_to": true})
	if p.visitor:
		w.event("taken_home", [p.id], -1, [p.died_ev], {"town": w.outside.town})
		if p.car >= 0 and w.cars[p.car].get("kind", "car") == "car": w.cars[p.car].merge({"driver": -1, "spot": -1, "state": "away"}, true)
		p.dirty = 0
		return
	var kin = null
	var mourners := []
	for q in w.people:
		if not close(q, p):
			continue
		mourners.append(q.id)
		q.fun = 0.0
		if q.home == p.home and q.status == "free": kin = q
	mourners.sort_custom(func(a, b): return w.people[a].rel.get(p.id, 0.0) > w.people[b].rel.get(p.id, 0.0))
	if kin != null:
		var left: int = w.pay(["p", p.id], ["p", kin.id], p.cash)
		kin.dirty += mini(p.dirty, left)
		kin.saved += p.saved
		p.saved = 0
		var cost: int = snappedi(w.rng.randi_range(260, 520), 10)
		var ev: int = w.event("funeral", [kin.id, p.id], -1, [p.died_ev], {"amt": cost, "left": left})
		w.wakes.append({"dead": p.id, "place": p.home, "at": w.tick + w.rng.randi_range(18, 20) * 720, "asked": mourners.duplicate(), "ev": -1})
		w.life.owe(kin, "bill", ["c", 0], cost, 5, [ev], w.people[p.id].name.split(" ")[0] + "'s funeral")
	else:
		w.pay(["p", p.id], ["c", 0], p.cash)
		p.saved = 0
		w.event("buried", [p.id], -1, [p.died_ev], {})
	p.dirty = 0
	if p.car >= 0:
		w.things.get_out(p)
		w.cars[p.car].owner = kin.id if kin != null and kin.car < 0 else -1
		if kin != null and kin.car < 0: kin.car = p.car
		p.car = -1
