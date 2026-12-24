extends RefCounted
## What a death does to the people left behind. Nobody comes back.
## The body lies where it fell until midnight; then come the funeral, the empty job and the grief.

const DAY := 17280

var w


func _init(world) -> void:
	w = world


## `why` is the blow that did it. `by` is whoever struck it.
func die(p, by, why: int, over: String, tool: String) -> int:
	w.settle(p)
	var ev: int = w.event("death", [p.id, by.id], w.map.place_of(p.pos), [why], {"over": over, "tool": tool, "masked": p.hidden, "by_masked": by.hidden})
	w.events[ev].seen = w.who_sees(p.pos).filter(func(id): return id != p.id)
	p.status = "dead"
	p.died_ev = ev
	p.act = {"k": "dead"}
	p.path = []
	p.next = w.NEVER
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
	if by.role in ["officer", "detective"] or over == "robbery" and p.plan >= 0 or over == "visit" and p.persona >= 0:
		return
	plan = w.crime.open_killing(by, p, ev)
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
	for p in w.people:
		if p.status == "dead" and p.buried < 0:
			_found(p)
			_bury(p)
			p.buried = w.day()
	_move_in()


## If nobody called it in, somebody comes across the body.
func _found(p) -> void:
	for plan in w.plans:
		if p.id not in plan.get("killed", []):
			continue
		var known := false
		for c in w.cases:
			known = known or c.crime == plan.id
		if known:
			return
		var best = null
		for q in w.people:
			if q.status == "free" and q.id not in plan.crew and not w.crime.is_guarding(q, plan) and (best == null or (q.pos - p.pos).length_squared() < (best.pos - p.pos).length_squared()):
				best = q
		if best != null:
			w.police.dispatch(plan, w.event("found_body", [best.id, p.id], w.map.place_of(p.pos), [p.died_ev], {}))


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
		var cost: int = snappedi(w.rng.randi_range(260, 520), 10)
		var ev: int = w.event("funeral", [kin.id, p.id], -1, [p.died_ev], {"amt": cost, "left": left, "others": mourners.filter(func(id): return id != kin.id).slice(0, 4)})
		w.life.owe(kin, "bill", ["o", 0], cost, 5, [ev], w.people[p.id].name.split(" ")[0] + "'s funeral")
	else:
		w.pay(["p", p.id], ["o", 0], p.cash)
		w.event("buried", [p.id], -1, [p.died_ev], {"others": mourners.slice(0, 4)})
	p.dirty = 0


## An empty bed is let again after a few days.
func _move_in() -> void:
	for p in w.people:
		if p.status != "dead" or p.replaced or w.day() < p.buried + 3 or w.rng.randf() > 0.2:
			continue
		p.replaced = true
		var q = w.Setup.newcomer(w, p.home)
		if q == null:
			continue
		var mates := []
		for x in w.people:
			if x.home == q.home and x.id != q.id and x.status != "dead":
				mates.append(x.id)
				var warm: float = w.rng.randf_range(0, 25)
				x.rel[q.id] = warm
				q.rel[x.id] = warm
		q.came_ev = w.event("moved_in", [q.id] + mates.slice(0, 1), q.home, [p.died_ev], {"after": p.id})
		return
