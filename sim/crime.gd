extends RefCounted
## One crime, all the way through: motive, plan, attempt, getaway, and what is left behind.
## Plan steps: case -> crew -> tool -> wait -> gather -> act -> flee -> done | dropped

const MIN := 12
const HOUR := 720
const DAY := 17280

# What an outsider would guess is in the till, and how risky the place looks.
const GUESS := {"bank": 2400, "bar": 800, "grocery": 850, "diner": 700, "pawnshop": 1500, "hardware": 650}
const RISK := {"bank": 0.75, "bar": 0.35, "grocery": 0.2, "diner": 0.25, "pawnshop": 0.5, "hardware": 0.2}
const DRAWER := {"bank": 3200, "pawnshop": 2600}
const Arms := preload("res://sim/arms.gd")
const THREAT := Arms.THREAT          # the police read it too
const SOLD := {"pistol": ["pawnshop", 180], "shotgun": ["pawnshop", 320], "fake gun": ["pawnshop", 25], "bat": ["hardware", 30], "crowbar": ["hardware", 35]}
const STREET_PRICE := {"pistol": 120, "shotgun": 220}

var w
var live := false            # is a robbery happening this tick?
var due := 0                 # the next tick when any plan needs a look


func _init(world) -> void:
	w = world


func plan_of(p) -> Dictionary:
	return w.plans[p.plan] if p.plan >= 0 else {}


# ---- motive

## Would this person rather steal than owe? Traits and pressure decide.
func tempted(p, d: Dictionary, short: int) -> bool:
	if p.plan >= 0 or w.day() < p.quiet_until or p.role in ["officer", "detective", "pawnbroker"] or short < 60 or p.injury > 25.0:
		return false
	var pressure := clampf(short / 900.0, 0.0, 0.45)
	var fear := false
	var spite := -1
	for e in d.why:
		if w.events[e].kind == "threat": pressure += 0.16; fear = true
		if w.events[e].kind == "fight": pressure += 0.14; fear = true
		if w.events[e].kind in ["bank_refused", "friend_refused", "overdue", "laid_off"]: pressure += 0.07
	for g in p.grudges:
		if g.place >= 0 and not g.done:
			spite = g.place
	if "friend" not in d.tried or "bank" not in d.tried:
		pressure -= 0.12
	var will: float = 0.62 * (1.0 - p.honesty) + 0.25 * p.nerve + 0.12 * p.greed + pressure
	if will < 0.8:
		return false
	_make_plan(p, "fear" if fear else "debt", d.why, short, spite)
	return true


func _make_plan(p, motive: String, why: Array, need: int, spite: int) -> void:
	var best := -1
	var top := -99.0
	for l in w.places:
		if not GUESS.has(l.kind) or l.id == p.job or w.collapse.is_down(l.id):
			continue
		var s: float = minf(1.0, float(GUESS[l.kind]) / maxf(300.0, need)) + p.greed * GUESS[l.kind] / 3000.0
		s -= RISK[l.kind] * (1.5 - p.nerve) - w.rng.randf() * 0.6
		if l.id == spite: s += 0.7 * p.temper + 0.2
		if p.eyed >= 0 and w.events[p.eyed].place == l.id: s += 0.8
		if s > top:
			top = s
			best = l.id
	var kind: String = w.places[best].kind
	var mode := "holdup"
	if kind != "bank" and p.nerve + w.rng.randf_range(-0.2, 0.2) < 0.62:
		mode = "break-in"
	if best == spite and motive == "debt":
		motive = "spite"
	var plan := {"id": w.plans.size(), "kind": "robbery", "leader": p.id, "crew": [p.id], "motive": motive, "why": why.duplicate(), "need": need,
		"target": best, "mode": mode, "step": "case", "deadline": w.tick + 4 * DAY, "tries": 0, "asked": [], "tool": -1, "go_at": 0,
		"ev": -1, "crime_ev": -1, "loot_ev": -1, "end_ev": -1, "bag": -1, "next": 0, "phase": "", "until": 0, "rounds": 0, "alarm": false,
		"calls": 0, "loud": false, "split": false, "down": []}
	w.plans.append(plan)
	p.plan = plan.id
	var causes := why.duplicate()
	for g in p.grudges:
		if g.place == best: causes.append(g.ev)
	if p.eyed >= 0 and w.events[p.eyed].place == best: causes.append(p.eyed)
	plan.ev = w.event("plan", [p.id], best, causes, {"motive": motive, "need": need, "mode": mode})


func _drop(plan: Dictionary, why: String, causes := []) -> void:
	for id in plan.crew:
		var p = w.people[id]
		p.plan = -1
		p.quiet_until = w.day() + 7
		p.hidden = false
		if p.act.get("k", "") in ["rob", "lurk", "gather"]:
			w.stop(p)
	plan.step = "dropped"
	plan.end_ev = w.event("dropped", plan.crew.duplicate(), plan.target, [plan.ev] + causes, {"why": why})


# ---- preparation, one errand at a time. Returns true if it took over the person's time.

func decide(p) -> bool:
	if p.plan < 0:
		if p.eyed >= 0 and w.life.shortfall(p) <= 0 and w.day() > w.events[p.eyed].t / DAY and w.day() >= p.quiet_until and p.nerve > 0.45 and p.role not in ["officer", "detective", "pawnbroker"]:
			_make_plan(p, "greed", [p.eyed], 400, -1)
			p.eyed = -1
		elif p.job < 0 or not w.life.shift_at(p, w.tick + 30 * MIN):
			return _share_out(p)
		return false
	var plan := plan_of(p)
	if plan.step == "flee":
		return false
	if plan.leader == p.id and plan.motive != "greed" and plan.step not in ["act", "gather"] and p.greed < 0.8 and w.life.shortfall(p) <= 0:
		_drop(plan, "money turned up", [w.life.last_help(p)])
		return false
	if plan.step in ["wait", "gather"] and w.tick >= plan.go_at - 40 * MIN and w.tick < plan.go_at + 20 * MIN:
		if p.injury > 45.0:
			return false
		var spot := _corner(plan)
		if p.pos == spot:
			p.act = {"k": "lurk"}
			p.next = w.tick + 2 * MIN
			p.last_done = w.tick
		else:
			w.go(p, "gather", spot, 1)
		return true
	if plan.leader != p.id or p.energy < 30.0 or p.hunger > 75.0 or p.injury >= 30.0 or w.life.shift_at(p, w.tick + 60 * MIN):
		return false
	match plan.step:
		"case":
			if w.is_open(plan.target) and w.places[plan.target].close - w.hour() > 0.7:
				w.go(p, "case", w.map.floor_tile(plan.target, false, w.rng), 6 * MIN)
				return true
		"crew":
			if w.hour() < 8.0 or w.hour() > 22.0:
				return false
			var q = _accomplice(p, plan)
			if q == null or plan.asked.size() >= 2:
				plan.step = "tool"
				return false
			if plan.get("ask_day", -1) == w.day() and plan.get("ask_n", 0) >= 3:
				return false
			plan.ask_n = plan.get("ask_n", 0) + 1 if plan.get("ask_day", -1) == w.day() else 1
			plan.ask_day = w.day()
			w.go(p, "recruit", w.look_for(p, q), 8 * MIN, {"who": q.id})
			return true
		"tool":
			return _get_tool(p, plan)
	return false


func _accomplice(p, plan: Dictionary):
	var best = null
	for id in p.rel:
		var q = w.people[id]
		if p.rel[id] >= 28.0 and id not in plan.asked and q.status == "free" and not q.visitor and q.plan < 0 and q.job != plan.target \
				and q.role not in ["officer", "detective", "pawnbroker"] and q.injury < 25.0 and w.day() >= q.quiet_until:
			if best == null or p.rel[id] - 60.0 * q.honesty > p.rel[best.id] - 60.0 * best.honesty:
				best = q
	return best


func _get_tool(p, plan: Dictionary) -> bool:
	var breaking: bool = plan.mode == "break-in"
	var have: Dictionary = w.held(p.id, ["crowbar", "bat"] if breaking else Arms.WEAPONS)
	if not have.is_empty():
		_ready(plan, have.id)
		return false
	# Somebody who is a weapon already carries none. A lock still needs forcing, unless they are strong enough.
	var power := armed_power(p)
	if power != "" and (not breaking or Arms.POWERS[power] == "great strength"):
		plan.power = power
		_ready(plan, -1)
		return false
	if not plan.has("sources"):
		plan.sources = ["buy crowbar"] if breaking else _sources(p, plan)
	while not plan.sources.is_empty():
		var how: String = plan.sources[0]
		var did := _try_source(p, plan, how)
		if did != "no":
			return did == "went"
		plan.sources.pop_front()
	# Nothing else to be had: whatever is in the kitchen drawer, face to face.
	if breaking:
		plan.mode = "holdup"
	var knife: Dictionary = w.lying(p.home, ["kitchen knife"])
	if knife.is_empty():
		_ready(plan, -1)
		return false
	w.go(p, "take_knife", w.places[p.home].safe, MIN, {"item": knife.id})
	return true


## The power they would rely on instead of carrying something, or "".
func armed_power(p) -> String:
	var powers = w.habits.get("powers")
	if powers == null:
		return ""
	for k: Dictionary in KnownPowers.each(powers.state.known.get(p.id, {})):
		if Arms.POWERS.has(k.id):
			return k.id
	return ""


## Ways of getting hold of something, best first. Who they are decides which they think of.
func _sources(p, plan: Dictionary) -> Array:
	var flush: bool = plan.motive == "greed" or plan.need > 360
	var fierce: float = p.temper + p.greed
	var want := {"borrow": 1.2 if fierce > 0.7 else 0.3, "steal": 0.9 if p.nerve > 0.5 and p.honesty < 0.45 else 0.0,
		"street": 1.3 if p.honesty < 0.35 else 0.0, "buy pistol": 1.0 if flush and fierce > 0.75 else 0.0,
		"buy shotgun": 0.8 if flush and fierce > 1.1 else 0.0, "buy fake gun": 1.2 if p.temper < 0.55 else 0.2,
		"bat": 0.4 + p.temper, "knife": 0.7,
		"note": 2.4 - p.nerve - p.temper if w.places[plan.target].kind == "bank" else 0.0}
	var scored := []
	for how in want:
		if want[how] > 0.0:
			scored.append([want[how] * w.rng.randf(), how])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out: Array = scored.map(func(x): return x[1])
	return out.slice(0, out.find("knife"))


## "went" if it set them walking, "done" if the plan has moved on or must wait, "no" if this way is closed to them.
func _try_source(p, plan: Dictionary, how: String) -> String:
	if how == "note":
		_ready(plan, w.new_item("note", ["p", p.id], p.id, -1).id)
		return "done"
	if how == "bat":
		var bat: Dictionary = w.lying(p.home, ["bat"])
		if bat.is_empty():
			return _try_source(p, plan, "buy bat")
		w.go(p, "take_bat", w.places[p.home].safe, MIN, {"item": bat.id})
		return "went"
	if how.begins_with("buy "):
		var what := how.substr(4)
		var shop: int = w.nearest(SOLD[what][0], p.pos)
		var price: int = SOLD[what][1]
		if shop < 0 or p.cash < price + 20 or p.job == shop or plan.get("shop_tries", 0) >= 3:
			return "no"
		if not w.items.any(func(it): return it.kind == what and it.place == shop and it.holder < 0 and it.owner == ["l", shop]):
			return "no"
		if not w.is_open(shop) or w.places[shop].close - w.hour() <= 0.5:
			return "done"
		plan.shop_tries = plan.get("shop_tries", 0) + 1
		w.go(p, "buy_tool", w.map.floor_tile(shop, false, w.rng), 6 * MIN, {"want": what, "price": price})
		return "went"
	plan.asks = plan.get("asks", 0) + 1
	if plan.asks > 4:
		return "no"
	if how == "borrow":
		var gun := _gun_at_a_friends(p, plan)
		if gun.is_empty():
			return "no"
		var friend = w.people[gun.owner[1]]
		w.go(p, "borrow_gun", w.places[friend.home].safe, 3 * MIN, {"who": friend.id, "item": gun.id})
		return "went"
	if how == "steal":
		for it: Dictionary in w.items:
			if it.kind in Arms.GUNS and it.holder < 0 and it.owner[0] == "p" and it.owner[1] != p.id and it.place == w.people[it.owner[1]].home \
					and it.place != p.home and w.inside(it.place).is_empty():
				w.go(p, "steal_gun", w.places[it.place].safe, 4 * MIN, {"item": it.id})
				return "went"
		return "no"
	if how == "street":
		var seller = _dealer(p, plan)
		var what := "shotgun" if p.cash >= 260 and p.temper + p.greed > 1.2 else "pistol"
		if seller == null or p.cash < STREET_PRICE[what] + 10:
			return "no"
		w.go(p, "street_gun", w.look_for(p, seller), 4 * MIN, {"who": seller.id, "want": what})
		return "went"
	return "no"


## A gun lying at the home of somebody who likes them well enough to be asked.
func _gun_at_a_friends(p, plan: Dictionary) -> Dictionary:
	for it: Dictionary in w.items:
		if it.kind not in Arms.GUNS or it.holder >= 0 or it.owner[0] != "p":
			continue
		var q = w.people[it.owner[1]]
		if q.id != p.id and it.place == q.home and p.rel.get(q.id, 0.0) >= 30.0 and q.status == "free" and q.role not in ["officer", "detective"] \
				and q.id not in plan.get("refused_gun", []):
			return it
	return {}


## Somebody who sells what has no receipt: the least honest person around who is not the robber's partner.
func _dealer(p, plan: Dictionary):
	var best = null
	for q in w.people:
		if q.id != p.id and q.id not in plan.crew and q.status == "free" and not q.visitor and q.honesty < 0.25 \
				and q.role not in ["officer", "detective", "pawnbroker"] and (best == null or q.honesty < best.honesty):
			best = q
	return best


func _borrow_gun(p, plan: Dictionary, a: Dictionary) -> void:
	if plan.is_empty() or plan.step != "tool":
		return
	var q = w.people[a.who]
	var it: Dictionary = w.items[a.item]
	if not w.reached(p, q) or it.holder >= 0 or it.place != q.home or w.map.place_of(p.pos) != q.home or w.asleep(q):
		return
	if q.honesty > 0.6 and q.rel.get(p.id, 0.0) < 60.0:
		if not plan.has("refused_gun"): plan.refused_gun = []
		plan.refused_gun.append(q.id)
		w.event("no_loan_gun", [p.id, q.id], q.home, [plan.ev], {"item": it.kind})
		return
	w.give(it, p.id, -1)
	var ev: int = w.event("lent_gun", [p.id, q.id], q.home, [plan.ev], {"item": it.kind})
	_armed_with(plan, it, ev)
	it.sold = ev          # whoever traces it finds the lender, as they would a shopkeeper
	_ready(plan, it.id)


func _steal_gun(p, plan: Dictionary, a: Dictionary) -> void:
	if plan.is_empty() or plan.step != "tool":
		return
	var it: Dictionary = w.items[a.item]
	var home: int = w.map.place_of(p.pos)
	if it.holder >= 0 or it.place != home or w.inside(home).any(func(id): return id != p.id):
		return
	var owner: int = it.owner[1]
	w.give(it, p.id, -1)
	var ev: int = w.event("stole_gun", [p.id, owner], home, [plan.ev], {"item": it.kind})
	it.erase("sold")
	_armed_with(plan, it, ev)
	_ready(plan, it.id)


func _street_gun(p, plan: Dictionary, a: Dictionary) -> void:
	var q = w.people[a.who]
	var price: int = STREET_PRICE[a.want]
	if plan.is_empty() or plan.step != "tool" or not w.reached(p, q) or q.status != "free" or p.cash < price:
		return
	w.pay(["p", p.id], ["p", q.id], price)
	var it: Dictionary = w.new_item(a.want, ["p", p.id], p.id, -1)
	var ev: int = w.event("street_gun", [p.id, q.id], w.map.place_of(p.pos), [plan.ev], {"item": a.want, "amt": price})
	_armed_with(plan, it, ev)
	_ready(plan, it.id)


func _armed_with(plan: Dictionary, it: Dictionary, ev: int) -> void:
	it.history.append(ev)
	if it.kind in Arms.GUNS: it.charge = 2 if it.kind == "shotgun" else 6
	plan.tool_ev = ev


## Pick a time when nobody in the crew is at work.
func _ready(plan: Dictionary, tool: int) -> void:
	plan.tool = tool
	var l = w.places[plan.target]
	for i in 40:
		var d: int = w.day() + 1 + i / 14
		var h: float
		if plan.mode == "break-in":
			h = w.rng.randf_range(1.6, 4.2)
		else:
			h = w.rng.randf_range(l.open + 0.7, l.close - 0.7)
		var t := d * DAY + int(fmod(h, 24.0) * HOUR) + (DAY if h >= 24.0 else 0)
		var ok := true
		for id in plan.crew:
			for off in [-60, 0, 60]:
				ok = ok and not w.life.shift_at(w.people[id], t + off * MIN)
		if ok:
			plan.go_at = t
			plan.step = "wait"
			plan.deadline = t + 2 * HOUR
			for id in plan.crew:
				if w.people[id].act.get("k", "") == "sleep":
					w.stop(w.people[id])
			return
	_drop(plan, "no free hour")


## A spot on the street a little way from the target.
func _corner(plan: Dictionary) -> Vector2i:
	var f: Vector2i = w.places[plan.target].front
	return Vector2i(0 if f.x > w.map.W / 2 and f.x - 14 < 0 else clampi(f.x - 14, 0, w.map.W - 1), f.y)


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"case": _cased(p, plan_of(p))
		"recruit": _recruit(p, plan_of(p), w.people[a.who])
		"buy_tool": _buy_tool(p, plan_of(p), a)
		"take_knife":
			var plan := plan_of(p)
			if not plan.is_empty() and plan.step == "tool":
				w.give(w.items[a.item], p.id, -1)
				_ready(plan, a.item)
		"take_bat":
			var plan := plan_of(p)
			if not plan.is_empty() and plan.step == "tool" and w.items[a.item].holder < 0:
				w.give(w.items[a.item], p.id, -1)
				_ready(plan, a.item)
		"borrow_gun": _borrow_gun(p, plan_of(p), a)
		"steal_gun": _steal_gun(p, plan_of(p), a)
		"street_gun": _street_gun(p, plan_of(p), a)
		"gather", "lurk", "rob", "down": pass
		"flee": _home_safe(p)
		"share": _split(p, a)
		"call":
			if w.plans[a.plan].step in ["act", "flee", "done", "dropped"]:
				w.police.report(p, w.plans[a.plan], a.how)
		"tip": _tip(p, a)
		"own_up": w.police.owned_up(p, w.cases[a.case], a.get("ev", -1))
		_: return false
	return true


func _cased(p, plan: Dictionary) -> void:
	if plan.is_empty() or plan.step != "case":
		return
	var staff: Array = w.staff_in(plan.target)
	var law := false
	for id in w.inside(plan.target):
		law = law or w.people[id].role in ["officer", "detective"]
	var ev: int = w.event("cased", [p.id], plan.target, [plan.ev], {"staff": staff.size(), "guard": staff.any(func(id): return w.people[id].role == "bank guard"), "alarm": w.places[plan.target].alarm})
	plan.case_ev = ev
	if law or RISK[w.places[plan.target].kind] + 0.1 * staff.size() > p.nerve + 0.75:
		_drop(plan, "too risky", [ev])
		return
	plan.step = "crew"


func _recruit(p, plan: Dictionary, q) -> void:
	if plan.is_empty() or plan.step != "crew" or not w.reached(p, q) or q.status != "free" or q.plan >= 0:
		return
	plan.asked.append(q.id)
	var here: int = w.map.place_of(p.pos)
	var pull: float = 0.6 * (1.0 - q.honesty) + 0.2 * q.greed + q.rel.get(p.id, 0.0) / 250.0 + clampf(w.life.shortfall(q) / 1200.0, 0.0, 0.3) + w.rng.randf() * 0.2
	if pull > 0.73:
		plan.crew.append(q.id)
		q.plan = plan.id
		var why := []
		for d in w.life.open_debts(q):
			if d.kind != "rent": why.append(d.ev)
		plan.crew_ev = w.event("joined", [p.id, q.id], here, [plan.ev] + why.slice(0, 1), {"target": plan.target, "broke": w.life.shortfall(q) > 0})
		plan.step = "tool"
	else:
		var ev: int = w.event("refused_job", [p.id, q.id], here, [plan.ev], {"target": plan.target})
		q.warned[plan.id] = ev
		q.rel[p.id] = q.rel.get(p.id, 0.0) - 10.0


func _buy_tool(p, plan: Dictionary, a: Dictionary) -> void:
	var shop: int = w.map.place_of(p.pos)
	var staff: Array = w.staff_in(shop)
	if plan.is_empty() or plan.step != "tool" or staff.is_empty() or p.cash < a.price:
		return
	var it: Dictionary = w.off_shelf(shop, [a.want])
	if it.is_empty():             # sold out
		plan.shop_tries = 3
		return
	w.pay(["p", p.id], ["l", shop], a.price)
	it.owner = ["p", p.id]
	w.give(it, p.id, -1)
	var ev: int = w.event("bought_tool", [p.id, staff[0]], shop, [plan.ev], {"item": a.want, "amt": a.price})
	it.history.append(ev)
	it.sold = ev
	if a.want in Arms.GUNS: it.charge = 2 if a.want == "shotgun" else 6
	plan.tool_ev = ev
	_ready(plan, it.id)


# ---- the attempt

func step() -> void:
	live = false
	due = w.NEVER
	for plan in w.plans:
		if plan.step == "done" or plan.step == "dropped":
			continue
		match plan.step:
			"act", "flee": due = w.tick
			"wait": due = mini(due, mini(plan.go_at - 40 * MIN, plan.deadline))
			"gather": due = mini(due, plan.go_at)
			_: due = mini(due, plan.deadline)
		live = live or plan.step in ["act", "flee"]
		if w.tick > plan.deadline and plan.step not in ["act", "flee"]:
			_drop(plan, "ran out of time")
		elif plan.step == "wait" and w.tick >= plan.go_at - 40 * MIN and w.sky.kind == "storm" and not plan.has("rained_off") and w.people[plan.leader].nerve < 0.6:
			plan.rained_off = true
			w.event("postponed", [plan.leader], plan.target, [plan.ev, w.sky.ev], {"why": "storm", "missing": []})
			plan.go_at += DAY
			plan.deadline = plan.go_at + 2 * HOUR
		elif plan.step == "wait" and w.tick >= plan.go_at - 40 * MIN:
			plan.step = "gather"
			for id in plan.crew:
				if w.people[id].status == "free" and w.people[id].act.get("k", "") in ["sleep", "home", "drink"]:
					w.stop(w.people[id])
		elif plan.step == "gather" and w.tick >= plan.go_at:
			_start(plan)
		elif plan.step == "act" and w.tick >= plan.next:
			_act(plan)
		elif plan.step == "flee" and w.tick >= plan.next:
			_flee(plan)


func _start(plan: Dictionary) -> void:
	var spot := _corner(plan)
	var ready := []
	var missing := []
	for id in plan.crew:
		if w.people[id].status == "free" and w.people[id].pos == spot:
			ready.append(id)
		else:
			missing.append(id)
	if not missing.is_empty() and w.tick < plan.go_at + 15 * MIN:
		return
	var lead = w.people[plan.leader]
	if plan.leader in missing:
		_drop(plan, "never showed up")
		return
	var law := false
	for q in w.people:
		law = law or (q.role in ["officer", "detective"] and q.status == "free" and w.can_see(lead, q.pos))
	if law or (not missing.is_empty() and lead.nerve < 0.55):
		plan.tries += 1
		if plan.tries >= 3:
			_drop(plan, "police around" if law else "partner missing")
		else:
			if plan.tries == 1:
				w.event("postponed", [plan.leader], plan.target, [plan.ev], {"why": "police around" if law else "partner missing", "missing": missing})
			plan.go_at += DAY if not law else 25 * MIN
			plan.deadline = plan.go_at + 2 * HOUR
			plan.step = "wait"
		return
	for id in missing:
		var q = w.people[id]
		q.plan = -1
		plan.crew.erase(id)
		lead.rel[id] = lead.rel.get(id, 0.0) - 30.0
	if plan.mode == "holdup" and not w.is_open(plan.target):
		_drop(plan, "closed")
		return
	if plan.tool >= 0 and w.items[plan.tool].holder not in plan.crew:      # lost in a fight, or taken away
		if plan.mode == "break-in":
			_drop(plan, "no tool")
			return
		plan.tool = w.held(lead.id, Arms.WEAPONS).get("id", -1)
	for id in missing: w.event("no_show", [plan.leader, id], plan.target, [plan.ev], {})      # only now is it sure that they go ahead
	plan.step = "act"
	plan.phase = "enter"
	plan.until = w.tick + 5 * MIN
	plan.next = w.tick + 1
	for id in plan.crew:
		var p = w.people[id]
		p.hidden = true
		_send(p, w.places[plan.target].counter if plan.mode == "holdup" else w.places[plan.target].front, "rob", 4)


func _send(p, to: Vector2i, kind: String, speed: int) -> void:
	p.act = {"k": kind, "speed": speed, "dur": 1 if kind == "flee" else w.NEVER, "deadline": w.NEVER}
	p.path = w.map.path(p.pos, to)
	p.next = w.tick + 1


func _act(plan: Dictionary) -> void:
	plan.next = w.tick + 6
	var l = w.places[plan.target]
	var lead = w.people[plan.leader]
	for id in plan.crew:
		if not w.people[id].path.is_empty() and w.tick < plan.until:
			return
	# An officer in sight ends it at once.
	if plan.crime_ev >= 0:
		for id in plan.crew:
			for q in w.people:
				if q.role in ["officer", "detective"] and q.status == "free" and w.can_see(w.people[id], q.pos) and q.act.get("k", "") in ["respond", "chase", "patrol"]:
					plan.end_ev = w.event("interrupted", plan.crew + [q.id], l.id, [plan.crime_ev, plan.get("alarm_ev", -1)], {})
					_run(plan)
					return
		_witness(plan)
	for id in plan.crew:
		if w.brawl.busy(w.people[id]):
			return
	if plan.mode == "holdup":
		_holdup(plan, l, lead)
	else:
		_break_in(plan, l, lead)


func _tool_kind(plan: Dictionary) -> String:
	return w.items[plan.tool].kind if plan.tool >= 0 else ""


func _holdup(plan: Dictionary, l, lead) -> void:
	var staff: Array = w.staff_in(l.id)
	if plan.phase == "enter":
		var others := []
		for id in w.inside(l.id):
			if id not in plan.crew and id not in staff:
				others.append(id)
		plan.crime_ev = w.event("holdup", plan.crew.duplicate(), l.id, [plan.ev, plan.get("tool_ev", -1), plan.get("crew_ev", -1)], {"tool": _tool_kind(plan), "power": plan.get("power", ""), "staff": staff.duplicate(), "others": others})
		plan.phase = "demand"
		for id in staff + (others if _tool_kind(plan) != "note" else []):      # nobody wanders about with a weapon in the room
			w.people[id].path = []
			w.people[id].next = maxi(w.people[id].next, w.tick + 8 * MIN)
		_witness(plan)
		return
	if staff.is_empty():
		_take(plan, l)
		return
	plan.rounds += 1
	if plan.get("fought", false):          # they have had it out once, and nobody behind the counter wants another go
		plan.clerk = staff[0]
		_take(plan, l)
		return
	var c = w.people[staff[0]]
	for id in staff:
		if w.map.apart(w.people[id].pos, lead.pos) < w.map.apart(c.pos, lead.pos):
			c = w.people[id]
	var kind := _tool_kind(plan)
	if kind == "fake gun" and not plan.has("spotted") and c.sharp + w.rng.randf() * 0.5 > 1.15:
		plan.spotted = w.event("spotted_fake", [c.id, lead.id], l.id, [plan.crime_ev], {})
	var threat: float = Arms.THREAT["power" if plan.has("power") else kind]
	if plan.has("spotted"): threat = 0.05
	var press: float = threat + 0.3 * lead.nerve + 0.12 * (plan.crew.size() - 1)
	# Someone may reach the button.
	if l.alarm and not plan.alarm:
		for id in staff:
			var s = w.people[id]
			if s.nerve * 0.5 + s.sharp * 0.5 + w.rng.randf() * 0.6 > 0.85:
				plan.alarm = true
				plan.alarm_ev = w.event("alarm", [id], l.id, [plan.crime_ev], {"silent": true})
				w.police.alarm(plan, plan.alarm_ev)
				break
	var grit: float = c.nerve * 0.75 + c.temper * 0.2 + (0.2 if c.role == "bank guard" else 0.0) + w.rng.randf() * 0.5 - press
	# A note is quietly refused, and only a hot head makes a scene of it.
	if kind == "note" and grit > 0.4 and lead.temper < 0.5:
		plan.end_ev = w.event("note_refused", [c.id, lead.id], l.id, [plan.crime_ev], {})
		var it: Dictionary = w.items[plan.tool]          # it stays on the counter
		it.history.append(plan.end_ev)
		w.give(it, -1, l.id, plan.end_ev)
		_run(plan)
		return
	if grit > 0.4 and plan.rounds <= 3:
		w.brawl.start(lead, c, [plan.crime_ev], "robbery", {"plan": plan.id}, -1 if kind == "note" else plan.tool)
		return
	elif grit > 0.22 and plan.rounds <= 3:
		if plan.rounds == 1:
			plan.stall_ev = w.event("stalled", [c.id], l.id, [plan.crime_ev], {})
	else:
		plan.clerk = c.id
		_take(plan, l)
	if plan.step == "act" and plan.rounds > 6:
		plan.end_ev = w.event("panicked", [lead.id], l.id, [plan.crime_ev], {})
		_run(plan)


## The fight at the counter is over. The robbery carries on, or it does not.
func after_fight(after: Dictionary, ev: int, lead, c) -> void:
	var plan: Dictionary = w.plans[after.plan]
	var d: Dictionary = w.events[ev].d
	if plan.step != "act":
		return
	plan.fight_ev = ev
	plan.fought = true
	plan.end_ev = ev
	plan.loud = plan.loud or d.shot
	if d.shot: plan.shots = plan.get("shots", 0) + 1
	var l = w.places[plan.target]
	if c.status == "free" and c.act.is_empty():       # nobody walks out from behind the counter yet
		c.act = {"k": "work", "dur": 1}
		c.next = w.tick + 8 * MIN
	if d.winner >= 0 and d.winner != lead.id or lead.status == "dead":
		_leave_tool(plan, l, ev)
		if d.how in ["down", "pinned", "held"] and lead.id not in plan.down:
			plan.down.append(lead.id)
		_run(plan)
		return
	lead.act = {"k": "rob", "speed": 4, "dur": w.NEVER, "deadline": w.NEVER}
	lead.next = w.NEVER
	if plan.tool >= 0:                    # whatever was knocked loose is picked up again
		w.give(w.items[plan.tool], lead.id, -1, ev)
	if not plan.get("killed", []).is_empty() and lead.temper + lead.greed < 1.1:
		plan.end_ev = w.event("panicked", [lead.id], l.id, [w.people[plan.killed[0]].died_ev], {})
		_run(plan)


## A killing outside a robbery, kept in the same form so the police, witnesses and gossip treat it alike.
func open_killing(killer, victim, ev: int) -> Dictionary:
	var here: int = w.map.place_of(victim.pos)
	if here < 0:                          # in the street: known by the nearest door
		for l in w.places:
			if here < 0 or w.map.apart(l.front, victim.pos) < w.map.apart(w.places[here].front, victim.pos):
				here = l.id
	var plan := {"id": w.plans.size(), "kind": "killing", "leader": killer.id, "crew": [killer.id], "motive": w.events[ev].d.over, "why": [], "need": 0,
		"target": here, "mode": "killing", "step": "done", "deadline": w.tick, "tries": 0, "asked": [], "tool": -1, "go_at": w.tick,
		"ev": ev, "crime_ev": ev, "loot_ev": -1, "end_ev": ev, "bag": -1, "next": 0, "phase": "", "until": 0, "rounds": 0, "alarm": false,
		"calls": 0, "loud": false, "split": true, "down": [], "killed": [victim.id], "at": victim.pos}
	w.plans.append(plan)
	return plan


## Would this person look the other way, for the killer's sake?
func is_guarding(p, plan: Dictionary) -> bool:
	var b := belief(p, plan.id)
	return not b.is_empty() and _protects(p, b)


func _break_in(plan: Dictionary, l, lead) -> void:
	match plan.phase:
		"enter":
			plan.phase = "force"
			plan.until = w.tick + 2 * MIN
			plan.next = plan.until
			_noise(plan, l.front, 20, "noise")
		"force":
			plan.crime_ev = w.event("broke_in", plan.crew.duplicate(), l.id, [plan.ev, plan.get("tool_ev", -1), plan.get("crew_ev", -1)], {"tool": _tool_kind(plan)})
			l.forced = true
			_witness(plan)
			if l.alarm:
				plan.alarm = true
				plan.alarm_ev = w.event("alarm", [], l.id, [plan.crime_ev], {"silent": false})
				w.police.alarm(plan, plan.alarm_ev)
				_noise(plan, l.front, 34, "alarm bell")
			plan.phase = "safe"
			plan.until = w.tick + 2 * MIN
			for id in plan.crew:
				_send(w.people[id], l.safe, "rob", 4)
		"safe":
			plan.phase = "open"
			plan.until = w.tick + w.rng.randi_range(4, 9) * MIN / plan.crew.size()
			plan.next = plan.until
			if plan.alarm and lead.nerve < 0.6:
				plan.end_ev = w.event("panicked", [lead.id], l.id, [plan.alarm_ev], {})
				_run(plan)
		"open":
			_take(plan, l)


func _take(plan: Dictionary, l) -> void:
	var lead = w.people[plan.leader]
	var bag: Dictionary = w.new_item("bag of cash", ["l", l.id], lead.id, -1)
	var amt: int = w.pay(["l", l.id], ["i", bag.id], mini(DRAWER.get(l.kind, 9999), int(l.cash * w.rng.randf_range(0.7, 1.0))))
	plan.bag = bag.id
	plan.loot = amt
	plan.loot_ev = w.event("loot", plan.crew.duplicate(), l.id, [plan.crime_ev, plan.ev], {"amt": amt, "need": 0 if plan.motive == "greed" else plan.need, "clerk": plan.get("clerk", -1), "left": l.cash})
	bag.history.append(plan.loot_ev)
	if _tool_kind(plan) == "note" and w.items[plan.tool].holder == lead.id:          # left on the counter
		w.items[plan.tool].history.append(plan.loot_ev)
		w.give(w.items[plan.tool], -1, l.id, plan.loot_ev)
	l.loss_ev = plan.loot_ev
	plan.end_ev = plan.loot_ev
	if plan.mode == "break-in":
		# Tools get forgotten in a hurry.
		if w.rng.randf() < 0.5 - 0.35 * lead.sharp + (0.15 if plan.alarm else 0.0):
			_leave_tool(plan, l, plan.loot_ev)
	_run(plan)


func _leave_tool(plan: Dictionary, l, ev: int) -> void:
	if plan.tool >= 0:
		w.give(w.items[plan.tool], -1, l.id, ev)
		plan.left_tool = w.event("left_tool", [plan.leader], l.id, [ev], {"item": w.items[plan.tool].kind})


func _run(plan: Dictionary) -> void:
	plan.step = "flee"
	plan.next = w.tick + 1
	plan.until = w.tick + 40 * MIN
	var known := false
	for c in w.cases:
		known = known or (c.crime == plan.id and c.get("arrived", false))
	if plan.mode == "break-in" and plan.crime_ev >= 0 and not known:
		w.places[plan.target].unfound = plan.crime_ev
	_witness(plan)
	for id in plan.crew:
		var p = w.people[id]
		if p.status != "free":
			continue
		if id in plan.down:
			p.act = {"k": "down"}
			p.path = []
			p.next = w.tick + 30 * MIN
			p.act.dur = 1
		else:
			_send(p, w.places[p.home].safe, "flee", 5 if p.age < 42 and p.injury < 25.0 else 4)


func _flee(plan: Dictionary) -> void:
	plan.next = w.tick + 3
	var out := false
	for id in plan.crew:
		var p = w.people[id]
		var k: String = p.act.get("k", "")
		if k in ["flee", "down", "fight"]:
			out = true
			if p.hidden and k == "flee" and w.map.place_of(p.pos) != plan.target:
				_glimpse(plan, p)
				# The mask comes off once nobody is looking and the scene is well behind.
				if w.map.apart(p.pos, w.places[plan.target].front) > 20.0 and w.who_sees(p.pos).size() <= 1:
					p.hidden = false
	if out and w.tick < plan.until:
		return
	for id in plan.crew:
		var p = w.people[id]
		p.hidden = false
		p.plan = -1
		p.quiet_until = w.day() + 9
	plan.step = "done"
	_aftermath(plan)


func _home_safe(p) -> void:
	var plan := plan_of(p)
	p.hidden = false
	if plan.is_empty():
		return
	for it in w.items:
		if it.kind == "bag of cash" and it.holder == p.id:
			w.give(it, -1, p.home)
	if plan.loot_ev >= 0 and p.id == plan.leader and w.items[plan.bag].cash > 0:
		w.event("got_home", [p.id], p.home, [plan.loot_ev], {"amt": w.items[plan.bag].cash})


# ---- who noticed

func _noise(plan: Dictionary, at: Vector2i, loud: int, what: String) -> void:
	for id in w.who_hears(at, loud):
		var p = w.people[id]
		if id in plan.crew or p.status != "free" or p.act.get("k", "") in ["rob", "down", "fight"]:
			continue
		if w.mask.out(p):
			if p.act.get("k", "") == "prowl":
				w.mask.heard(p, w.places[plan.target].front)
			continue
		if w.asleep(p) and what != "noise":
			w.stop(p)
		if plan.calls < 2 and p.role not in ["officer", "detective"] and w.map.place_of(p.pos) != plan.target \
				and w.rng.randf() < 0.12 + 0.3 * p.honesty * (0.5 if what == "noise" else 1.0):
			plan.calls += 1
			w.things.get_out(p)
			p.act = {"k": "call", "plan": plan.id, "how": what}
			p.path = []
			p.next = w.tick + MIN


## Everyone who can really see the crew takes in what they can. Masks hide faces, not height or coat.
func _witness(plan: Dictionary) -> void:
	for id in plan.crew:
		_glimpse(plan, w.people[id])


func _glimpse(plan: Dictionary, r) -> void:
	for id in w.who_sees(r.pos):
		if id in plan.crew:
			continue
		var p = w.people[id]
		if w.mask.out(p):
			continue
		if id not in w.events[plan.crime_ev].seen:
			w.events[plan.crime_ev].seen.append(id)
		var b := belief(p, plan.id, r.id)
		if b.is_empty():
			var far: float = w.map.apart(p.pos, r.pos)
			var slip: float = 0.05 + far * 0.015 + 0.12 * (1.0 - p.sharp)
			b = {"ev": plan.crime_ev, "crime": plan.id, "of": r.id, "who": -1, "sure": 0.0, "source": "saw", "near": int(far),
				"real": {"height": r.height, "build": r.build, "coat": w.coat_of(r)},
				"looks": {"height": _misread(r.height, ["short", "average", "tall"], slip), "build": _misread(r.build, ["slim", "medium", "heavy"], slip), "coat": _misread(w.coat_of(r), w.Setup.COATS, slip)}}
			# Fright and distance leave gaps.
			for k in ["height", "build", "coat"]:
				if w.rng.randf() < 0.3 + 0.012 * far - 0.25 * p.sharp:
					b.looks.erase(k)
			if w.brawl.has_mark(r, "leg") and p.sharp + w.rng.randf() * 0.6 > 0.5 + 0.02 * far:
				b.looks.limp = true
			p.beliefs.append(b)
			if r.status == "dead":
				b.who = r.id
				b.sure = 0.95
				b.rec_ev = r.died_ev
				continue
			var f = w.habits.life.face_of(r)      # somebody else, if they took that shape
			var knows: float = p.rel.get(f.id, 0.0)
			var tell: float = 0.0 if absf(knows) < 15.0 else absf(knows) / 260.0 + 0.2 * p.sharp - far * 0.012
			if p.home == f.home: tell += 0.25
			if not r.hidden: tell += 0.5
			if f == p: tell = 0.0
			if w.rng.randf() < tell:
				b.who = f.id
				b.sure = clampf(0.45 + tell, 0.0, 0.95)
				var ev: int = w.event("recognised", [id, f.id], w.map.place_of(p.pos), [plan.crime_ev], {"sure": b.sure, "masked": r.hidden, "right": f == r})
				b.rec_ev = ev
				w.death.learned(p, f.id, plan.id, ev)
				p.rel[f.id] = p.rel.get(f.id, 0.0) - 20.0
		# Bystanders at a safe distance phone it in.
		var at: int = w.map.place_of(p.pos)
		if (at != plan.target or plan.mode == "killing") and not (plan.step == "act" and _tool_kind(plan) == "note") and plan.calls < 2 and not b.has("called") and p.role not in ["officer", "detective"] and p.act.get("k", "") not in ["call", "fight"] and p.status == "free":
			b.called = true
			if w.rng.randf() < 0.25 + 0.6 * p.honesty and not _protects(p, b):
				plan.calls += 1
				w.things.get_out(p)
				p.act = {"k": "call", "plan": plan.id, "how": "witness" if plan.mode == "killing" else "saw"}
				p.path = []
				p.next = w.tick + MIN


func _misread(v: String, options: Array, chance: float) -> String:
	return options[w.rng.randi_range(0, options.size() - 1)] if w.rng.randf() < chance else v


func belief(p, crime: int, about := -2) -> Dictionary:
	for b in p.beliefs:
		if b.crime == crime and (about == -2 or b.get("of", -1) == about):
			return b
	return {}


## Would they keep a name to themselves?
func _protects(p, b: Dictionary) -> bool:
	return b.who >= 0 and p.rel.get(b.who, 0.0) + 40.0 * p.loyalty - 50.0 * p.honesty > 30.0


# ---- what is left behind

func _aftermath(plan: Dictionary) -> void:
	var l = w.places[plan.target]
	for id in w.staff_in(l.id):
		var p = w.people[id]
		var b := belief(p, plan.id)
		if b.is_empty():
			continue
		if plan.calls < (1 if plan.alarm else 2):
			plan.calls += 1
			w.things.get_out(p)
			p.act = {"k": "call", "plan": plan.id, "how": "victim"}
			p.path = []
			p.next = w.tick + MIN
		if p.nerve < 0.3 and l.owner != id and w.rng.randf() < 0.5:
			w.life.lose_job(p, "quit", [plan.crime_ev])
		if b.who >= 0 and p.temper > 0.5 and not _protects(p, b):
			p.grudges.append({"who": b.who, "place": -1, "ev": b.get("rec_ev", plan.crime_ev), "heat": 0.4 + 0.5 * p.temper, "done": false})


## People who were asked and said no can put two and two together, but only once
## someone who knows about the robbery is in the room to tell them.
func hear(p, here: int) -> void:
	if here < 0:
		return
	for id in p.warned.keys():
		var plan: Dictionary = w.plans[id]
		if plan.step == "dropped" and plan.crime_ev < 0:
			p.warned.erase(id)
			continue
		if plan.step != "done" or not belief(p, id, plan.leader).is_empty():
			continue
		for q in w.people:
			if q.id == p.id or q.id in plan.crew or w.map.place_of(q.pos) != here or w.asleep(q) or belief(q, id).is_empty():
				continue
			var ev: int = w.event("put_together", [p.id, plan.leader, q.id], here, [p.warned[id], plan.crime_ev], {"target": plan.target})
			var b := {"ev": plan.crime_ev, "crime": id, "of": plan.leader, "who": plan.leader, "sure": 0.85, "source": "told", "near": 0, "looks": {}, "rec_ev": ev}
			b.wants_tip = not _protects(p, b) and p.honesty > 0.45
			p.beliefs.append(b)
			p.warned.erase(id)
			break


## First worker in the door after a night break-in.
func discover(p, l) -> void:
	var broke: int = l.unfound
	l.unfound = -1
	l.forced = false
	var ev: int = w.event("discovered", [p.id], l.id, [broke], {})
	for plan in w.plans:
		if plan.crime_ev == broke:
			plan.found_ev = ev
			w.things.get_out(p)
			p.act = {"k": "call", "plan": plan.id, "how": "found"}
			p.path = []
			p.next = w.tick + 2 * MIN


# ---- the money afterwards

func _stash(p) -> Dictionary:
	for it in w.items:
		if it.kind == "bag of cash" and it.place == p.home and it.cash > 0:
			for plan in w.plans:
				if plan.bag == it.id and plan.leader == p.id:
					return it
	return {}


## Take what is needed from the hidden bag. Only works at home, where the bag is.
func fetch_stash(p) -> void:
	if w.map.place_of(p.pos) != p.home:
		return
	var bag := _stash(p)
	if bag.is_empty():
		return
	var owed := 0
	for d in w.life.open_debts(p):
		owed += d.amt
	var got: int = w.pay(["i", bag.id], ["p", p.id], maxi(0, owed + 60 - p.cash))
	p.dirty += got
	if got > 0:
		for plan in w.plans:
			if plan.bag == bag.id:
				p.windfall = plan.loot_ev


## Free time after the job: partners settle up, and guilty knowledge comes out.
func _share_out(p) -> bool:
	if w.hour() < 8.0 or w.hour() > 22.0 or p.injury >= 60.0 or p.energy < 20.0 or p.status != "free":
		return false
	for b in p.beliefs:
		if b.get("wants_tip", false):
			b.wants_tip = false
			if w.people[b.who].status != "free":     # everyone knows already
				continue
			w.go(p, "tip", w.map.floor_tile(w.police.desk(p.pos), false, w.rng), 10 * MIN, {"crime": b.crime})
			return true
	if not p.conscience.is_empty():
		var todo: Dictionary = p.conscience
		p.conscience = {}
		if p.id not in w.cases[todo.case].arrested:
			w.go(p, "own_up", w.map.floor_tile(w.police.desk(p.pos), false, w.rng), 5 * MIN, todo)
			return true
	for c in w.cases:            # someone else is in a cell for it
		if p.id not in w.plans[c.crime].crew or p.id in c.arrested or c.has("weighed_%d" % p.id):
			continue
		for id in c.arrested:
			if id in w.plans[c.crime].crew or w.people[id].status != "jailed":
				continue
			c["weighed_%d" % p.id] = true
			if 0.55 * p.honesty + 0.3 * p.loyalty + p.rel.get(id, 0.0) / 250.0 > 0.62:
				w.go(p, "own_up", w.map.floor_tile(w.police.desk(p.pos), false, w.rng), 5 * MIN, {"case": c.id})
				return true
			w.event("lets_them", [p.id, id], w.map.place_of(p.pos), [w.people[id].arrest_ev, w.plans[c.crime].crime_ev], {})
	for plan in w.plans:
		if plan.step != "done" or plan.split or plan.leader != p.id or plan.crew.size() < 2 or plan.loot_ev < 0:
			continue
		var bag: Dictionary = w.items[plan.bag]
		var q = w.people[plan.crew[1]]
		plan.split_tries = plan.get("split_tries", 0) + 1
		if bag.cash <= 0 or bag.place != p.home or q.status != "free" or plan.split_tries > 6:
			plan.split = true
			if q.status == "free" and plan.split_tries > 6:
				_cheated(q, p, w.event("cut_out", [p.id, q.id], -1, [plan.loot_ev], {}), plan)
			return false
		if w.map.place_of(p.pos) != p.home:
			return false
		w.go(p, "share", w.look_for(p, q), 4 * MIN, {"plan": plan.id, "who": q.id})
		return true
	return false


func _split(p, a: Dictionary) -> void:
	var plan: Dictionary = w.plans[a.plan]
	var q = w.people[a.who]
	var bag: Dictionary = w.items[plan.bag]
	if not w.reached(p, q) or plan.split or bag.place != p.home:
		return
	plan.split = true
	var fair := plan.loot / plan.crew.size() as int      # of what was taken, not of what is left in the bag
	var mean: bool = p.greed > 0.55 and p.loyalty < 0.5
	var cut := mini(bag.cash, int(fair * w.rng.randf_range(0.2, 0.45)) if mean else fair)
	w.pay(["i", bag.id], ["p", q.id], cut)
	var ev: int = w.event("shortchanged" if mean else "split", [p.id, q.id], w.map.place_of(q.pos), [plan.loot_ev], {"cut": cut, "total": plan.loot, "even": cut >= fair - 2})
	q.windfall = ev
	q.dirty += cut
	if mean:
		_cheated(q, p, ev, plan)


func _cheated(q, p, ev: int, plan: Dictionary) -> void:
	q.rel[p.id] = q.rel.get(p.id, 0.0) - 50.0
	q.grudges.append({"who": p.id, "place": -1, "ev": ev, "heat": 0.45 + 0.5 * q.temper, "done": false})
	if q.loyalty < 0.4 and q.nerve > 0.35:
		q.beliefs.append({"ev": plan.crime_ev, "crime": plan.id, "of": p.id, "who": p.id, "sure": 1.0, "source": "saw", "near": 0, "looks": {}, "rec_ev": ev, "wants_tip": true})


func _tip(p, a: Dictionary) -> void:
	for b in p.beliefs:
		if b.crime == a.crime and b.who >= 0:
			if w.police.on_duty().any(func(o): return w.map.place_of(o.pos) == w.police.desk(p.pos)):
				w.police.tipped(p, w.plans[a.crime], b)
			else:                     # nobody at the desk: come back another time
				b.tip_tries = b.get("tip_tries", 0) + 1
				b.wants_tip = b.tip_tries < 5
			return
