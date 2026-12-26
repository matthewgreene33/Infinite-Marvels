extends RefCounted
## News passes between people who are in the same room. It loses certainty as it goes,
## picks up guesses, and some people lie. A rumor is only ever a belief in someone's head.

var w


func _init(world) -> void:
	w = world


## Called when someone finishes something in company.
func mingle(p, here: int) -> void:
	if here < 0 or w.rng.randf() > 0.4 or (w.places[here].kind == "home" and w.hour() < 6.5):
		return
	var near := []
	for q in w.people:
		if q.id != p.id and q.status == "free" and w.map.place_of(q.pos) == here and not w.asleep(q) and not q.hidden:
			near.append(q)
	if near.is_empty() or p.hidden:
		return
	var q = near[w.rng.randi_range(0, near.size() - 1)]
	var mark: Dictionary = w.powers.trace_on(q.id)     # the same mark the masked stranger had
	if q.persona >= 0 and w.personas[q.persona].active and not mark.is_empty() and w.events[mark.ev].d.get("masked", false) and p.id in w.events[mark.ev].seen:
		w.mask.suspect(p, q, w.personas[q.persona], mark.ev, "mark")
	if _deflect(p, q, here):
		return
	for i in range(p.beliefs.size() - 1, -1, -1):
		var b: Dictionary = p.beliefs[i]
		if w.day() - w.events[b.ev].t / w.DAY > 10 or b.who == q.id or b.who == p.id or w.crime._protects(p, b):
			continue
		if b.get("mask", -1) >= 0 and p.rel.get(b.who, 0.0) > -10.0 and p.loyalty > 0.35:
			continue          # a secret kept
		if b.crime >= 0 and p.id in w.plans[b.crime].crew:
			continue
		if b.who < 0:
			_guess(p, b, here)
		if _tell(p, q, b, here):
			return


## Nobody saw a face, but this person thinks they know anyway.
func _guess(p, b: Dictionary, here: int) -> void:
	if p.role in ["officer", "detective"] or b.crime < 0 or b.source != "saw" or w.plans[b.crime].get("guesses", 0) >= 2 or b.get("guessed", false) or b.looks.size() < 2 or w.rng.randf() > 0.13 - 0.1 * p.sharp:
		return
	b.guessed = true
	for id in p.rel:
		var x = w.people[id]
		if p.rel[id] > 5.0 or x.role in ["officer", "detective"] or x.status != "free":
			continue
		var fits := true
		for k in b.looks:
			fits = fits and (w.brawl.has_mark(x, "leg") if k == "limp" else x.get(k) == b.looks[k])
		if fits:
			w.plans[b.crime].guesses = w.plans[b.crime].get("guesses", 0) + 1
			b.who = id
			b.sure = 0.45
			b.rec_ev = w.event("guess", [p.id, id], here, [b.get("rec_ev", b.ev)], {"right": id in w.plans[b.crime].crew, "looks": b.looks.duplicate()})
			return


func _tell(p, q, b: Dictionary, here: int) -> bool:
	var mask: int = b.get("mask", -1)
	for x in q.beliefs:
		if x.crime == b.crime and x.get("mask", -1) == mask and (x.who == b.who or b.who < 0):
			return false
	if b.crime >= 0 and q.id in w.plans[b.crime].crew:
		return false
	var sure: float = b.sure * (0.62 + 0.25 * p.honesty)
	if b.who >= 0 and sure < 0.2:
		return false
	var c := {"ev": b.ev, "crime": b.crime, "of": -3 if b.who < 0 else b.who, "who": b.who, "sure": sure, "source": "told", "by": p.id, "near": 0, "looks": b.looks.duplicate(), "rec_ev": b.get("rec_ev", b.ev)}
	if mask >= 0:
		c.mask = mask
	if b.who >= 0:
		var said := 0
		for e in w.events:
			if e.kind == "rumor" and e.who[2] == b.who and e.d.crime == b.crime:
				said += 1
		var warm: float = q.rel.get(b.who, 0.0)
		if warm > 60.0:            # not about a friend, not without proof
			c.sure *= 0.4
		else:
			q.rel[b.who] = warm - 18.0 * sure
		if said < 3:
			c.rec_ev = w.event("rumor", [p.id, q.id, b.who], here, [c.rec_ev], {"crime": b.crime, "mask": mask, "right": (b.who in w.plans[b.crime].crew) if mask < 0 else w.personas[mask].wearer == b.who, "doubt": warm > 60.0})
		_weigh(q, c)
		if b.crime >= 0:
			w.death.learned(q, b.who, b.crime, c.rec_ev)
	q.beliefs.append(c)
	return true


## What hearing a name makes the listener do.
func _weigh(q, c: Dictionary) -> void:
	if c.get("mask", -1) >= 0:
		return
	var x = w.people[c.who]
	if q.role in ["officer", "detective"]:
		w.police.heard_rumor(q, c)
	elif x.job >= 0 and w.places[x.job].owner == q.id and c.sure > 0.3 and q.loyalty < 0.5 and q.rel.get(x.id, 0.0) < 30.0 and x.id != q.id and x.plan < 0:
		w.life.lose_job(x, "fired_rumor", [c.rec_ev])
		w.events[-1].who.append(q.id)
		w.events[-1].d.right = c.who in w.plans[c.crime].crew
		x.grudges.append({"who": q.id, "place": -1, "ev": x.lost_job_ev, "heat": 0.4 + 0.5 * x.temper, "done": false})


## The guilty can point somewhere else.
func _deflect(p, q, here: int) -> bool:
	if p.honesty > 0.42:
		return false
	for c in w.cases:
		var plan: Dictionary = w.plans[c.crime]
		if not c.open or plan.step != "done" or p.id not in plan.crew or q.id in plan.crew or plan.has("deflected") or w.rng.randf() > 0.12:
			continue
		var worst := -1
		for id in p.rel:
			if p.rel[id] < 0.0 and id != q.id and id not in plan.crew and w.people[id].status == "free" and w.people[id].role not in ["officer", "detective"] and (worst < 0 or p.rel[id] < p.rel[worst]):
				worst = id
		if worst < 0:
			continue
		plan.deflected = true
		var ev: int = w.event("lie", [p.id, q.id, worst], here, [plan.crime_ev], {"target": plan.target, "victim": plan.killed[0] if plan.mode == "killing" else -1})
		var b := {"ev": plan.crime_ev, "crime": plan.id, "of": worst, "who": worst, "sure": 0.6, "source": "told", "by": p.id, "near": 0, "looks": {}, "rec_ev": ev}
		q.beliefs.append(b)
		q.rel[worst] = q.rel.get(worst, 0.0) - 12.0
		_weigh(q, b)
		w.death.learned(q, worst, plan.id, ev)
		return true
	return false


## Old memories fade.
func midnight() -> void:
	for p in w.people:
		p.beliefs = p.beliefs.filter(func(b): return w.day() - w.events[b.ev].t / w.DAY < 25 or b.get("mask", -1) >= 0)
