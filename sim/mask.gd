extends RefCounted
## A vigilante is an ordinary person who was wronged, was failed, and has the nerve.
## The persona is its own record. Other people only hold beliefs about who is underneath.

const MIN := 12
const HOUR := 720
const DAY := 17280
const NAMES := {"black": ["the Crow", "Nightcoat"], "red": ["the Red Coat", "Cardinal"], "grey": ["the Grey Walker", "Ashcoat"],
	"green": ["Greenback", "the Hedge Knight"], "blue": ["Bluecoat", "the Kingfisher"], "tan": ["the Fox", "Dustcoat"],
	"purple": ["the Violet", "Nightshade"], "white": ["the Pale Rider", "Whitecoat"], "orange": ["Ember", "the Signal"],
	"teal": ["the Tide", "Heron"], "gold": ["Goldfinch", "the Brass"], "maroon": ["the Claret", "Redwine"],
	"navy": ["the Night Mail", "Midwatch"], "pink": ["the Rose", "Foxglove"]}

var w
var busy := true             # someone is mid-pursuit; recomputed after a load


func _init(world) -> void:
	w = world


func out(p) -> bool:
	return p.persona >= 0 and p.hidden and w.personas[p.persona].active


# ---- how one begins

## The police have just told these people that nobody will be caught.
func failed_by_police(told: Array, cold_ev: int, plan: Dictionary) -> void:
	for x in w.personas:
		if x.active and w.events[x.ev].kind == "mask_up":     # one at a time, beside those who have a power
			return
	for id in told:
		var p = w.people[id]
		if p.visitor or p.persona >= 0 or p.role in ["officer", "detective", "pawnbroker"] or p.record > 0 or p.plan >= 0 or p.status != "free":
			continue
		var wrong := -1
		var push := 0.0
		for i in range(plan.crime_ev, w.events.size()):
			var e: Dictionary = w.events[i]
			var hit := 0.0
			if e.kind == "death" and e.who[0] in plan.get("killed", []) and w.death.close(p, w.people[e.who[0]]): hit = 0.4
			elif e.kind == "fight" and e.d.over == "robbery" and e.d.loser == id: hit = 0.35
			elif e.kind == "loot" and (e.d.clerk == id or w.places[e.place].owner == id) and e.id == plan.loot_ev: hit = 0.22
			elif e.kind in ["quit", "laid_off", "fired_rumor"] and e.who[0] == id: hit = 0.25
			elif e.kind == "discovered" and e.who[0] == id: hit = 0.1
			if hit > 0.0:
				push += hit
				wrong = e.id
		if wrong < 0 or 0.45 * p.nerve + 0.35 * p.honesty + 0.2 * p.temper + push < 0.78:
			continue
		var coats: Array = w.Setup.COATS.filter(func(c): return c != p.coat)
		var x := {"id": w.personas.size(), "wearer": id, "name": "", "coat": coats[w.rng.randi_range(0, coats.size() - 1)], "active": true, "since": w.day(),
			"nights": 0, "last_night": w.day(), "deeds": [], "wrongs": [], "visited": [], "carry": -1, "ev": -1}
		x.ev = w.event("mask_up", [id], -1, [wrong, cold_ev], {"coat": x.coat})
		w.personas.append(x)
		p.persona = x.id
		return


# ---- nights

func decide(p) -> bool:
	if p.persona < 0:
		return false
	var x: Dictionary = w.personas[p.persona]
	var h: float = w.hour()
	if not x.active:
		if p.hidden:              # it is over, but they still have to get home
			w.go(p, "unmask", w.places[p.home].safe, 2)
		return p.hidden
	if p.hidden:
		if x.nights >= 14 or h > 4.6 and h < 20.0 or p.injury > 35.0 or p.energy < 14.0 or p.hunger > 85.0:
			w.go(p, "unmask", w.places[p.home].safe, 2)
			return true
		x.nights += 1
		var spot: Vector2i = w.map.street_tile(w.rng)
		var hit := []
		for b in p.beliefs:
			if b.crime >= 0: hit.append(w.plans[b.crime].target)
		if not hit.is_empty() and w.rng.randf() < 0.6:
			spot = w.places[hit[w.rng.randi_range(0, hit.size() - 1)]].front
		elif w.rng.randf() < 0.7:
			spot = w.places[w.nearest(["bar", "grocery", "diner", "hardware", "pawnshop"][w.rng.randi_range(0, 4)], p.pos)].front
		w.go(p, "prowl", spot, w.rng.randi_range(8, 16) * MIN)
		return true
	var tonight: int = w.day() if h > 12.0 else w.day() - 1
	if (h < 23.6 and h > 3.2) or x.last_night >= tonight or w.sky.kind == "storm" or p.energy < 36.0 or p.hunger > 55.0 or p.injury > 22.0 or w.life.until_shift(p) < 6 * HOUR or w.map.place_of(p.pos) != p.home:
		return false
	x.last_night = tonight + (1 if w.rng.randf() < 0.2 else 0)
	x.nights = 0
	p.hidden = true
	for b in p.beliefs:            # a name to look into, right or wrong
		if b.crime >= 0 and b.who >= 0 and b.sure >= 0.35 and b.who != p.id and w.people[b.who].status == "free" and b.who not in x.visited and p.rel.get(b.who, 0.0) < 45.0 \
				and w.people[b.who].role not in ["officer", "detective"] and w.people[b.who].home != p.home:
			w.go(p, "call_on", w.places[w.people[b.who].home].front, 2 * MIN, {"who": b.who, "crime": b.crime, "ev": b.get("rec_ev", b.ev)})
			return true
	w.go(p, "prowl", w.map.street_tile(w.rng), 5 * MIN)
	return true


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"prowl": pass
		"unmask": _unmask(p)
		"call_on": _call_on(p, a)
		"deliver": _deliver(p, a)
		_: return false
	return true


func _unmask(p) -> void:
	p.hidden = false
	if p.injury < 12.0:
		return
	for q in w.people:         # someone at home who is awake sees them limp in
		if q.id != p.id and q.home == p.home and q.status == "free" and w.map.place_of(q.pos) == p.home and not w.asleep(q):
			suspect(q, p, w.personas[p.persona], p.hurt_ev if p.hurt_ev >= 0 else w.personas[p.persona].ev, "home")


# ---- catching someone in the act

func heard(p, at: Vector2i) -> void:
	p.path = w.map.path(p.pos, at)
	w.things.get_out(p)
	p.act = {"k": "swoop", "until": w.tick + 6 * MIN}
	p.next = w.NEVER
	busy = true


func step() -> void:
	if not w.crime.live and not busy:
		return
	busy = false
	for v in w.people:
		if v.persona < 0 or not v.hidden or v.status != "free":
			continue
		var k: String = v.act.get("k", "")
		if k != "prowl" and k != "swoop":
			continue
		var prey = null
		for plan in w.plans:
			if plan.step in ["act", "flee"] and plan.crime_ev >= 0:
				for id in plan.crew:
					var r = w.people[id]
					if r.hidden and r.status == "free" and r.act.get("k", "") in ["rob", "flee"] and w.can_see(v, r.pos) and (prey == null or (r.pos - v.pos).length_squared() < (prey.pos - v.pos).length_squared()):
						prey = r
		if prey != null:
			if k == "prowl":
				heard(v, prey.pos)
			v.path = w.map.path(v.pos, prey.pos)
		if v.act.get("k", "") != "swoop":
			continue
		busy = true
		w.move(v, 5)
		if prey != null and (v.pos - prey.pos).length_squared() <= 2:
			_stop_them(v, prey, w.crime.plan_of(prey))
		elif w.tick > v.act.until:
			w.stop(v)


func _stop_them(v, r, plan: Dictionary) -> void:
	w.stop(v)
	var x: Dictionary = w.personas[v.persona]
	w.brawl.start(v, r, [plan.crime_ev, x.ev], "stop", {"plan": plan.id, "was": r.act.get("k", "flee")}, plan.tool if plan.tool >= 0 and w.items[plan.tool].holder == r.id else -1)


func after_stop(v, r, after: Dictionary, ev: int) -> void:
	var x: Dictionary = w.personas[v.persona]
	var plan: Dictionary = w.plans[after.plan]
	x.deeds.append(ev)
	_sighted(v, x, ev, r)
	if r.status == "dead":
		_too_far(v, x, r)
	if w.events[ev].d.winner != v.id:
		if r.status == "free" and r.act.is_empty() and r.plan == plan.id:
			if plan.step == "act":
				w.crime._send(r, r.pos, "rob", 4)
				r.next = w.NEVER
			else:
				w.crime._send(r, w.places[r.home].safe, "flee", 4)
		return
	if r.id not in plan.down: plan.down.append(r.id)
	plan.end_ev = ev
	for it in w.items:
		if it.holder == r.id and it.kind == "bag of cash":
			w.give(it, -1, plan.target, ev)
	if plan.step == "act":
		w.crime._run(plan)
	if r.status == "free":
		r.path = []
		r.act = {"k": "down", "dur": 1}
		r.next = w.tick + 45 * MIN
	var call: int = w.event("anon_call", [v.id, r.id], w.map.place_of(r.pos), [ev], {"dead": r.status == "dead"})
	w.police.dispatch(plan, call, r.pos)


## They never meant to kill anyone.
func _too_far(v, x: Dictionary, r) -> void:
	if v.status == "dead" or not x.active:
		return
	x.active = false
	w.event("mask_down", [v.id, r.id], w.map.place_of(v.pos), [r.died_ev, x.ev], {"why": "killed", "name": x.name})


## People see a mask, not a face. The first to talk about it gives it a name.
func _sighted(v, x: Dictionary, ev: int, r) -> void:
	if v.status == "dead":
		return
	var saw: Array = w.events[ev].seen.filter(func(id): return id != v.id and w.people[id].status != "dead")
	if r != null and r.id not in saw and r.status != "dead":
		saw.append(r.id)
	if x.name == "" and not saw.is_empty():
		x.name = NAMES[x.coat][w.rng.randi_range(0, 1)]
		w.event("mask_named", [saw[0], v.id], w.map.place_of(v.pos), [ev], {"name": x.name, "coat": x.coat})
	for id in saw:
		var p = w.people[id]
		var knows: float = absf(p.rel.get(v.id, 0.0))
		if knows > 20.0 and w.rng.randf() < knows / 300.0 + 0.25 * p.sharp - 0.05:
			suspect(p, v, x, ev, "seen")


## One more reason to think it is them. Enough reasons, and they know.
func suspect(p, v, x: Dictionary, why: int, how: String) -> void:
	for b in p.beliefs:
		if b.get("mask", -1) == x.id and b.who == v.id:
			if b.sure < 0.75:
				b.sure = 0.9
				b.rec_ev = w.event("knows_mask", [p.id, v.id], w.map.place_of(p.pos), [why, b.rec_ev], {"how": how})
				_learned(p, v, b)
			return
	var ev: int = w.event("suspects_mask", [p.id, v.id], w.map.place_of(p.pos), [why], {"how": how})
	var b := {"ev": ev, "crime": -1, "mask": x.id, "of": v.id, "who": v.id, "sure": 0.55, "source": "saw", "near": 0, "looks": {}, "rec_ev": ev}
	p.beliefs.append(b)
	for g in p.grudges:                # someone the mask has hurt now has a face to blame
		if g.get("mask", -1) == x.id: _learned(p, v, b)


func _learned(p, v, b: Dictionary) -> void:
	for g in p.grudges:
		if g.get("mask", -1) == b.mask and g.who < 0:
			g.who = v.id
			g.ev = b.rec_ev
			g.done = false


# ---- acting on a name

func _call_on(p, a: Dictionary) -> void:
	var x: Dictionary = w.personas[p.persona]
	var q = w.people[a.who]
	var plan: Dictionary = w.plans[a.crime]
	if q.status != "free" or not w.reached(p, q) or w.brawl.busy(q):
		return
	x.visited.append(q.id)
	var guilty: bool = q.id in plan.crew
	var here: int = w.map.place_of(q.pos)
	var ev: int = w.event("mask_visit", [p.id, q.id], here, [a.ev, x.ev], {"guilty": guilty, "target": plan.target, "victim": plan.killed[0] if plan.mode == "killing" else -1})
	w.stop(q)
	if guilty and q.nerve > 0.42 or not guilty and p.temper > 0.5 and p.sharp < 0.75:
		w.brawl.start(p, q, [ev], "visit", {"plan": plan.id, "guilty": guilty})
		return
	if not guilty:
		w.event("believed", [p.id, q.id], here, [ev], {})
	_sighted(p, x, ev, q)
	if guilty:
		_take_back(p, q, plan, ev)


func after_visit(p, q, after: Dictionary, ev: int) -> void:
	var x: Dictionary = w.personas[p.persona]
	var plan: Dictionary = w.plans[after.plan]
	if p.status == "dead":
		return
	_sighted(p, x, ev, q)
	if q.status == "dead":
		_too_far(p, x, q)
		return
	if not after.guilty:
		x.wrongs.append({"who": q.id, "crime": plan.id, "ev": ev})
	if w.events[ev].d.winner == p.id:
		_take_back(p, q, plan, ev)


func _take_back(p, q, plan: Dictionary, ev: int) -> void:
	for bag in w.items:
		if bag.id == plan.bag and bag.place == q.home and bag.cash > 0 and p.injury < 60.0 and w.map.place_of(q.pos) == q.home and w.reached(p, q):
			var back: int = w.event("gave_back", [q.id, p.id], w.map.place_of(q.pos), [ev, plan.loot_ev], {"amt": bag.cash})
			w.give(bag, p.id, -1, back)
			w.go(p, "deliver", w.places[plan.target].front, 2, {"item": bag.id, "place": plan.target, "ev": back})
			return


func _deliver(p, a: Dictionary) -> void:
	var bag: Dictionary = w.items[a.item]
	var ev: int = w.event("left_on_step", [p.id], a.place, [a.ev], {"amt": bag.cash})
	w.personas[p.persona].deeds.append(ev)
	w.pay(["i", bag.id], ["l", a.place], bag.cash)
	w.give(bag, -1, a.place, ev)


# ---- how one ends

func midnight() -> void:
	for x in w.personas:
		if not x.active:
			continue
		var p = w.people[x.wearer]
		if p.status != "free":
			x.active = false
			continue
		# The police announce an arrest. If it is not who the mask went after, that is a lot to live with.
		for bad in x.wrongs:
			for c in w.cases:
				if c.crime == bad.crime and c.end == "solved" and bad.who not in c.arrested:
					x.active = false
					w.event("mask_down", [p.id, bad.who], p.home, [bad.ev, c.last_ev], {"why": "wrong", "name": x.name})
					break
			if not x.active: break
		if x.active and w.day() - x.since > 14 and p.injury > 40.0 and p.nerve < 0.75:
			x.active = false
			w.event("mask_down", [p.id], p.home, [p.hurt_ev], {"why": "hurt", "name": x.name})
