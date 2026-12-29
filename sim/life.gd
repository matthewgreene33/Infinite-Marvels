extends RefCounted
## Ordinary days: work, food, sleep, friends, bills and what people do when they cannot pay.

const MIN := 12
const HOUR := 720
const DAY := 17280

const MEAL := 9              # a meal's worth of groceries
const TAX := 75
const FLOAT := {"bank": 9000, "bar": 1300, "police": 0, "firehouse": 0, "grocery": 1500, "diner": 1050, "clinic": 1200, "pawnshop": 2600, "hardware": 1100, "greenhouse": 1200, "workshop": 900, "newspaper": 3000}

var w


func _init(world) -> void:
	w = world


# ---- the day's routine

func shift_at(p, t: int) -> bool:
	if p.job < 0:
		return false
	var d := t / DAY
	var h := float(t % DAY) / HOUR
	if h + 24.0 < p.shift.y:   # the tail of last night's shift
		d -= 1
		h += 24.0
	if not p.dread.is_empty() and p.dread.day == d and p.dread.place == p.job:
		return false
	return h >= p.shift.x and h < p.shift.y and (not (d % 7 in p.days_off) or p.extra_day == d)


## Are they rostered for a shift that starts on this day?
func shift_on(p, d: int) -> bool:
	return p.job >= 0 and (not (d % 7 in p.days_off) or p.extra_day == d)


func staff_of(place: int) -> Array:
	var out := []
	for p in w.people:
		if p.job == place:
			out.append(p.id)
	return out


func shift_ends(p) -> int:
	var h: float = w.hour()
	if h + 24.0 < p.shift.y:
		h += 24.0
	return w.tick + int((p.shift.y - h) * HOUR)


## Ticks until the next shift starts, looking a day ahead.
func until_shift(p) -> int:
	for i in range(0, 97):
		if shift_at(p, w.tick + i * 15 * MIN):
			return i * 15 * MIN
	return DAY


func decide(p) -> void:
	var here: int = w.map.place_of(p.pos)
	if p.injury >= 30.0:
		if p.energy < 8.0:
			_sleep(p)
			return
		var clinic: int = w.nearest("clinic", p.pos)
		if w.is_open(clinic) and not w.staff_in(clinic).is_empty() and p.role != "doctor":
			w.go(p, "treat", w.map.floor_tile(clinic, false, w.rng), 45 * MIN)
			return
		if p.injury >= 60.0:         # laid up at home, but still eats and sleeps
			if p.energy < 45.0:
				_sleep(p)
			elif p.hunger > 55.0 and _eat(p):
				return
			else:
				w.go(p, "rest", w.places[p.home].safe, HOUR)
			return
	if p.energy < 8.0:
		_sleep(p)
		return
	if w.death.decide(p):
		return
	if shift_at(p, w.tick + 10 * MIN):
		_work(p)
		return
	var night: bool = w.hour() >= 23.0 or w.hour() < 6.0
	var out: int = _night_out(p)
	if out > 0 and w.hour() >= 18.5 and p.energy < 70.0 and out - w.tick > HOUR:      # a few hours now, to be sharp later
		w.go(p, "sleep", w.places[p.home].safe, out - w.tick)
		return
	if p.energy < 16.0 or (out < 0 and bed_left(p) > 0.3 and p.energy < 93.0):
		_sleep(p)
		return
	if p.hunger > 55.0 and _eat(p):
		return
	if not night and w.hour() >= 7.0 and (w.wrecks.chores(p) or w.ruins.chores(p) or w.paper.chores(p) or w.things.chores(p) or w.walls.chores(p) or w.court.chores(p) or w.goods.hand_in(p) or _money(p) or _score_to_settle(p)):
		return
	if w.places[p.home].pantry < 4 and p.cash >= 45 and w.places[p.home].broken.get("what", "") != "pipes":
		var g: int = _with_food(p, "grocery")
		if _serves(p, g) and not w.above.dreads(p, g) and w.hour() < 20.5:
			w.go(p, "shop", w.map.floor_tile(g, false, w.rng), 15 * MIN)
			return
	# Money to spare gets spent: something for the house, bought over a counter.
	var spare: int = p.cash + p.saved - 600
	if spare > 150 and p.lost_car < 0 and p.cash > 200 and p.dirty == 0 and p.fun < 75.0 and w.day() >= p.treat_day:
		var kind := "hardware" if w.rng.randf() < 0.5 else "pawnshop"
		var store: int = w.paper.advertised(p, kind, w.nearest(kind, p.pos))
		if w.is_open(store) and w.places[store].close - w.hour() > 0.5 and p.job != store:
			p.treat_day = w.day() + w.rng.randi_range(2, 5)
			w.go(p, "browse", w.map.floor_tile(store, false, w.rng), 15 * MIN, {"spend": mini(p.cash - 80, spare * w.rng.randi_range(15, 35) / 100)})
			return
	if w.guests.day_out(p) or w.outings.decide(p): return
	var bar: int = w.nearest("bar", p.pos)
	if p.fun < 55.0 and p.cash > 45 and w.sky.kind != "storm" and not w.above.dreads(p, bar) and w.is_open(bar) and until_shift(p) > 3 * HOUR and p.job != bar and w.hour() > 16.5:
		w.go(p, "drink", w.map.floor_tile(bar, false, w.rng), w.rng.randi_range(40, 110) * MIN)
	elif p.fun < 45.0 and not night and w.sky.kind not in ["rain", "storm"]:
		w.go(p, "stroll", w.map.street_tile(w.rng), w.rng.randi_range(10, 30) * MIN)
	elif here != p.home:
		w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), 30 * MIN)
	else:
		w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), w.rng.randi_range(20, 60) * MIN)


func _work(p) -> void:
	if p.hunger > 78.0 and _eat(p):       # nothing to eat at work: a late lunch
		return
	if w.wrecks.duty(p) or w.ruins.duty(p) or w.paper.duty(p) or w.goods.carry(p) or w.outings.lunch(p):
		return
	var back: bool = p.role in ["cook", "stock clerk", "detective"]
	var left: int = shift_ends(p) - w.tick
	var at: int = p.job if w.fallen.is_empty() or not w.collapse.is_down(p.job) else w.police.desk(p.pos)      # officers without a station
	if w.places[at].kind == "office":            # a desk of their own, for as long as it stands
		var mine: int = w.people.filter(func(q): return q.job == at).map(func(q): return q.id).find(p.id)
		var desks: Array = w.brawl.Furniture.desks(w, at)
		if mine >= 0 and mine < desks.size():
			w.go(p, "work", desks[mine].tile, clampi(left, 1, 2 * HOUR))
			return
	w.go(p, "work", w.places[at].counter if w.rng.randf() < 0.5 and not back else w.map.floor_tile(at, back, w.rng), clampi(20 * MIN, 1, maxi(1, left)))


## The hour this person usually gets up. Work decides it.
func wakes_at(p) -> float:
	if p.job < 0: return 7.0 + p.id % 4 * 0.5
	if p.shift.x <= 9: return p.shift.x - 1.0
	if p.shift.y >= 25: return fmod(p.shift.y + 9.5, 24.0)
	return 7.5 + p.id % 3 * 0.5


## Hours of their usual eight in bed still ahead, or 0 when it is not their bedtime.
func bed_left(p) -> float:
	return maxf(0.0, 8.0 - fposmod(w.hour() - wakes_at(p) + 8.0, 24.0))


## The tick someone means to be up and about tonight, or -1: a mask to put on, or a job to do.
func _night_out(p) -> int:
	var midnight_in := int(fposmod(-w.hour(), 24.0) * HOUR)
	if p.plan >= 0:
		var go: int = w.plans[p.plan].go_at
		if go > w.tick and go - w.tick < 10 * HOUR and w.plans[p.plan].step == "wait": return go - HOUR
	if p.persona >= 0 and w.personas[p.persona].active and (w.hour() >= 18.5 or w.hour() < 3.0) and p.injury <= 22.0 and w.sky.kind != "storm" and p.energy >= 20.0:
		if w.hour() >= 18.5 and w.personas[p.persona].last_night < w.day(): return w.tick + midnight_in - 20 * MIN
	return -1


func _sleep(p) -> void:
	var left := bed_left(p)
	var need: int = int(left * HOUR) + w.rng.randi_range(0, 25) * MIN if left > 0.3 else 2 * HOUR
	var gap := until_shift(p) - HOUR
	# Do not roll out of bed on time for work half dead.
	if gap < need and p.energy >= 8.0:
		need = gap
	w.go(p, "sleep", w.places[p.home].safe, clampi(need, HOUR, 10 * HOUR))


## News the first time in a fortnight.
func _relief(p, here: int, meals: int) -> void:
	if w.day() < p.relief_day + 14: return
	p.relief_day = w.day()
	w.event("food_relief", [p.id], here, [p.lost_job_ev if p.job < 0 else w.places[p.job].short_ev], {"meals": meals})


## The nearest one that has something to sell, or just the nearest.
func _with_food(p, kind: String) -> int:
	var best: int = w.nearest(kind, p.pos)
	if best < 0 or _serves(p, best): return best
	var near := INF
	for l in w.places:
		if l.kind == kind and l.food > 0 and w.map.apart(l.front, p.pos) < near and _serves(p, l.id):
			near = w.map.apart(l.front, p.pos)
			best = l.id
	return best


func _serves(p, shop: int) -> bool:
	return w.is_open(shop) and w.places[shop].food > 0 and p.shut.get(shop, 0) <= w.tick


## Nobody behind the counter: wait a little for them, then try somewhere else.
func _unserved(p, here: int, a: Dictionary) -> bool:
	if here < 0 or w.places[here].food <= 0 or not w.is_open(here): return false
	if a.get("tries", 0) < 2:
		w.go(p, a.k, p.pos, 15 * MIN, {"tries": a.get("tries", 0) + 1})
		return true
	p.shut[here] = w.tick + 3 * HOUR
	return false


## False if there is nothing to eat that they can get to now.
func _eat(p) -> bool:
	var diner: int = w.paper.advertised(p, "diner", _with_food(p, "diner"))
	var home = w.places[p.home]
	var out: bool = w.sky.kind != "storm" and not w.above.dreads(p, diner) and _serves(p, diner) and w.hour() < 20.4 and p.job != diner
	if out and p.cash > 70 and w.rng.randf() < clampf(0.4 + (p.cash + p.saved) / 4000.0, 0.0, 0.9):
		w.go(p, "dine", w.map.floor_tile(diner, false, w.rng), 30 * MIN)
		return true
	if home.pantry > 0:
		w.go(p, "eat", w.map.floor_tile(p.home, false, w.rng), 25 * MIN)
		return true
	var g: int = _with_food(p, "grocery")
	if _serves(p, g) and p.cash >= MEAL and p.job != g:
		w.go(p, "shop", w.map.floor_tile(g, false, w.rng), 15 * MIN)
		return true
	if _serves(p, g) and w.city >= 6 * MEAL:        # too poor to eat: the city pays
		w.go(p, "shop", w.map.floor_tile(g, false, w.rng), 15 * MIN)
		return true
	if _serves(p, diner) and (p.cash >= 22 or w.city >= 22):
		w.go(p, "dine", w.map.floor_tile(diner, false, w.rng), 30 * MIN)
		return true
	return false


func finish(p, a: Dictionary) -> void:
	var here: int = w.map.place_of(p.pos)
	if not p.warned.is_empty():
		w.crime.hear(p, here)
	if a.k in ["work", "dine", "shop", "drink", "home"]:
		w.talk.mingle(p, here)
	match a.k:
		"work":
			p.worked += a.dur
			var l = w.places[p.job] if p.job >= 0 else null
			if l != null and l.unfound >= 0:
				w.crime.discover(p, l)
			elif p.hunger > 58.0:
				var home = w.places[p.home]
				var from = home if home.pantry > 0 else (l if l != null and l.food > 0 else null)
				if from != null:               # a packed lunch, or a plate from the kitchen
					if from == home: home.pantry -= 1
					else: l.food -= 1
					w.goods.eat(1)
					p.hunger = 12.0
			if p.job >= 0: w.goods.worked(p)
		"sleep":
			w.above.woke(p)
			if p.energy < 34.0 and until_shift(p) > 2 * HOUR:
				_sleep(p)
		"eat":
			var h = w.places[p.home]
			if h.pantry > 0:
				h.pantry -= 1
				w.goods.eat(1)
				p.hunger = 8.0
		"dine":
			if here >= 0 and w.places[here].food <= 0: w.goods.bare(p, here)
			if here >= 0 and not w.staff_in(here).is_empty() and w.places[here].food > 0 and (p.cash >= 22 or w.city >= 22):
				if p.cash >= 22: w.pay(["p", p.id], ["l", here], 22)
				else:
					w.pay(["c", 0], ["l", here], 22)
					_relief(p, here, 1)
				w.places[here].food -= 1
				w.goods.eat(1)
				p.hunger = 5.0
				w.paper.offered(p, here)
				p.fun = minf(100.0, p.fun + 10.0)
				_eye_till(p, here)
			elif not _unserved(p, here, a) and not _eat(p):
				w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), 10 * MIN)
		"shop":
			if not w.staff_in(here).is_empty():
				var meals: int = mini(12, mini(w.places[here].food, p.cash / MEAL))
				if w.places[here].food <= 0: w.goods.bare(p, here)
				if meals == 0 and w.places[here].food > 0:
					meals = mini(6, mini(w.places[here].food, w.city / MEAL))
					w.pay(["c", 0], ["l", here], meals * MEAL)
					_relief(p, here, meals)
				else:
					w.pay(["p", p.id], ["l", here], meals * MEAL)
				w.places[here].food -= meals
				w.places[p.home].pantry += meals
				w.paper.offered(p, here)
				_eye_till(p, here)
			elif not _unserved(p, here, a) and not _eat(p):
				w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), HOUR)
		"drink":
			if w.places[here].food <= 0: w.goods.bare(p, here)
			if not w.staff_in(here).is_empty() and w.places[here].food > 0:
				w.pay(["p", p.id], ["l", here], w.rng.randi_range(15, 35))
				w.places[here].food -= 1
				w.goods.eat(1)
				p.fun = minf(100.0, p.fun + 45.0)
				w.paper.offered(p, here)
				_company(p, here)
				_eye_till(p, here)
			else:
				p.fun += 10.0
		"stroll":
			p.fun = minf(100.0, p.fun + 25.0)
		"home":
			p.fun = maxf(p.fun, minf(60.0, p.fun + 4.0))       # an evening in is pleasant, but it is not a night out
			if here == p.home: w.goods.use(p)
		"treat":
			_treated(p, here)
		"ask":
			_asked(p, a)
		"bank_loan":
			_bank_loan(p, a, here)
		"browse":
			var it: Dictionary = {} if here < 0 or w.staff_in(here).is_empty() or a.spend < 20 else w.off_shelf(here, w.Setup.GOODS[w.places[here].kind])
			if not it.is_empty():
				it.paid = w.pay(["p", p.id], ["l", here], a.spend)
				it.owner = ["p", p.id]
				if p.visitor: w.give(it, p.id, -1)         # goes home with them
				else: w.give(it, -1, p.home)
				p.fun = minf(100.0, p.fun + 30.0)
		"savings":
			_savings(p, a, here)
		"pawn":
			_pawn(p, a, here)
		"collect":
			_collect(p, a)
		"confront":
			_confront(p, a)
		"repay":
			var d: Dictionary = w.debts[a.debt]
			if d.open:
				if w.reached(p, w.people[d.to[1]]) and p.cash >= d.amt:
					settle_debt(p, d)
				else:
					d.missed_visits = d.get("missed_visits", 0) + 1


## Time with others at the bar: warmth, and sometimes a card game that goes too far.
func _company(p, here: int) -> void:
	var others := []
	for q in w.people:
		if q.id != p.id and w.map.place_of(q.pos) == here and q.act.get("k", "") == "drink" and q.path.is_empty():
			others.append(q)
	if others.is_empty():
		return
	var q = others[w.rng.randi_range(0, others.size() - 1)]
	var warm: float = w.rng.randf_range(-3.0, 8.0)
	p.rel[q.id] = clampf(p.rel.get(q.id, 0.0) + warm, -100, 100)
	q.rel[p.id] = clampf(q.rel.get(p.id, 0.0) + warm, -100, 100)
	if p.greed + p.nerve > 0.95 and p.cash > 120 and q.cash > 120 and w.rng.randf() < 0.2:
		var win: bool = w.rng.randf() < 0.42 + 0.16 * (p.sharp - q.sharp)
		var loser = q if win else p
		var winner = p if win else q
		var stake := int(minf(loser.cash * w.rng.randf_range(0.4, 0.95), 600.0))
		w.pay(["p", loser.id], ["p", winner.id], stake)
		if stake >= 120:
			var ev: int = w.event("cards", [loser.id, winner.id], here, [], {"amt": stake, "left": loser.cash})
			loser.rel[winner.id] = loser.rel.get(winner.id, 0.0) - 12.0
			for d in w.debts:
				if d.who == loser.id and d.open and ev not in d.why:
					d.why.append(ev)


## A greedy customer may notice how much is in the drawer.
func _eye_till(p, here: int) -> void:
	var l = w.places[here]
	if p.eyed < 0 and p.job != here and l.cash > 700 and p.greed > 0.68 and p.honesty < 0.38 and w.rng.randf() < 0.12:
		p.eyed = w.event("eyed_till", [p.id], here, [], {"amt": l.cash})


# ---- debts: every bill is one record, paid through one door

func owe(p, kind: String, to: Array, amt: int, days: int, why: Array, label := "") -> Dictionary:
	var d := {"id": w.debts.size(), "kind": kind, "who": p.id, "to": to, "amt": amt, "due": w.day() + days, "why": why,
		"label": label, "missed": 0, "tried": [], "open": true, "ev": why[-1] if not why.is_empty() else -1, "visit": 0}
	w.debts.append(d)
	return d


func open_debts(p) -> Array:
	var out := []
	for d in w.debts:
		if d.open and d.who == p.id and not _nobody_to_pay(d):
			out.append(d)
	out.sort_custom(func(a, b): return a.due * 10000 + a.id < b.due * 10000 + b.id)
	return out


func shortfall(p) -> int:
	var t := 0
	for d in open_debts(p):
		if d.due <= w.day() + 4:
			t += d.amt
	return maxi(0, t - p.cash)


## The latest honest money that reached this person, if any.
func last_help(p) -> int:
	for i in range(w.events.size() - 1, maxi(-1, w.events.size() - 150), -1):
		var e: Dictionary = w.events[i]
		if e.who.size() > 0 and e.who[0] == p.id and e.kind in ["friend_loan", "bank_loan", "shark_loan", "pawned", "hired"]:
			return i
	return -1


## A bank or a clinic that lies in ruins takes no money, and asks for none.
func _nobody_to_pay(d: Dictionary) -> bool: return d.to[0] == "l" and not w.fallen.is_empty() and w.collapse.is_down(d.to[1]) and w.places[d.to[1]].owner < 0


## Who gets the money. While a shop is a heap, its till lies under it, and the owner takes what is owed.
func _collects(d: Dictionary) -> Array:
	if d.to[0] != "l" or not w.collapse.is_down(d.to[1]): return d.to
	var owner: int = w.places[d.to[1]].owner
	return ["p", owner] if owner >= 0 and w.people[owner].status != "dead" else d.to


func settle_debt(p, d: Dictionary) -> void:
	var stolen: int = mini(p.dirty, d.amt)     # stolen money goes first
	p.dirty -= stolen
	w.pay(["p", p.id], _collects(d), d.amt)
	_property_tax(d, d.amt)
	d.open = false
	if not d.why.is_empty() or stolen > 0:
		w.event("debt_paid", [p.id] + ([d.to[1]] if d.to[0] == "p" else []), -1, d.why + [p.windfall if stolen > 0 else -1], {"amt": d.amt, "kind": d.kind, "label": d.label, "stolen": stolen})


## The bank owns the homes and pays the city most of the rent as property tax. That is what pays the police and the clinic.
func _property_tax(d: Dictionary, amt: int) -> void:
	if d.kind == "rent": w.pay(d.to, ["c", 0], amt * TAX / 100)


## Rent is not news until someone cannot pay it.
func _trouble(p, d: Dictionary) -> void:
	if d.ev < 0:
		d.ev = w.event("rent_short", [p.id], p.home, [d.get("extra_ev", -1), p.lost_job_ev], {"amt": d.amt, "cash": p.cash, "double": d.has("extra_ev")})
		d.why.append(d.ev)


## Handle money trouble. Returns true if it started an errand.
func _money(p) -> bool:
	if p.role == "pawnbroker" and _collect_round(p):
		return true
	var debts := open_debts(p)
	if debts.is_empty():
		return p.cash > 900 and not w.wrecks.can_buy(p) and p.dirty == 0 and p.role != "pawnbroker" and w.day() > p.bank_day and _to_bank(p, p.cash - 500)
	w.crime.fetch_stash(p)
	for d in debts:
		if p.cash >= d.amt + (10 if w.places[p.home].pantry > 0 else 40) and (d.due <= w.day() + 2 or p.dirty > 0):
			if d.to[0] != "p":
				settle_debt(p, d)
			elif d.get("missed_visits", 0) < 6 and w.people[d.to[1]].status == "free":
				w.go(p, "repay", w.look_for(p, w.people[d.to[1]]), MIN, {"debt": d.id})
				return true
	var short := shortfall(p)
	if short > 0 and p.saved > 0 and w.day() > p.bank_day and _to_bank(p, -mini(p.saved, short + 60)):
		return true
	if short <= 0 or p.errand_day == w.day() or p.role == "pawnbroker":
		return false
	var d: Dictionary = {}
	for x in debts:
		if x.open and (d.is_empty() or x.amt > d.amt):
			d = x
	if d.is_empty():
		return false
	_trouble(p, d)
	if w.crime.tempted(p, d, short):
		p.errand_day = w.day()
		return true
	if "friend" not in d.tried:
		var best = null
		for id in p.rel:
			var q = w.people[id]
			if p.rel[id] >= 40.0 and q.status == "free" and q.role != "pawnbroker" and w.day() - p.said_no.get(id, -99) > 6 and (best == null or p.rel[id] > p.rel[best.id]):
				best = q
		if best != null and short >= 40:
			if d.get("friend_tries", 0) >= 4:
				d.tried.append("friend")
			d.friend_tries = d.get("friend_tries", 0) + 1
			w.go(p, "ask", w.look_for(p, best), 5 * MIN, {"who": best.id, "debt": d.id, "amt": short + 20})
			return true
		d.tried.append("friend")
	if short < 60:
		return false           # wait for payday
	if "bank" not in d.tried and w.day() - p.bank_no_day < (12 if p.job < 0 else 7):
		d.tried.append("bank")
	if "bank" not in d.tried:
		var bank: int = w.nearest("bank", p.pos)
		if w.is_open(bank) and w.hour() < 16.6 and not w.staff_in(bank).is_empty():
			p.errand_day = w.day()
			w.go(p, "bank_loan", w.map.floor_tile(bank, false, w.rng), 20 * MIN, {"debt": d.id, "amt": short + 40})
			return true
		if d.due > w.day() + 1:
			return false       # wait for the bank to open
	if w.is_open(w.nearest("pawnshop", p.pos)) and not ("sell" in d.tried and "shark" in d.tried):
		p.errand_day = w.day()
		w.go(p, "pawn", w.map.floor_tile(w.nearest("pawnshop", p.pos), false, w.rng), 10 * MIN, {"debt": d.id, "amt": short + 20})
		return true
	if p.job >= 0 and p.extra_day != w.day() + 1 and (w.day() + 1) % 7 in p.days_off:
		p.extra_day = w.day() + 1
	return false


## Savings: money over in both directions, at a real counter. The vault can only pay out what is in it.
func _to_bank(p, amt: int) -> bool:
	var bank: int = w.nearest("bank", p.pos)
	if not w.is_open(bank) or w.hour() > 16.6 or w.staff_in(bank).is_empty():
		return false
	p.bank_day = w.day()
	w.go(p, "savings", w.map.floor_tile(bank, false, w.rng), 8 * MIN, {"amt": amt})
	return true


func _savings(p, a: Dictionary, bank: int) -> void:
	if w.staff_in(bank).is_empty():
		return
	if a.amt > 0:
		p.saved += w.pay(["p", p.id], ["l", bank], a.amt)
		return
	var got: int = w.pay(["l", bank], ["p", p.id], -a.amt)
	p.saved -= got
	if got < -a.amt:
		w.event("vault_short", [p.id, w.staff_in(bank)[0]], bank, [w.places[bank].loss_ev], {"amt": got, "want": -a.amt})


func _asked(p, a: Dictionary) -> void:
	var q = w.people[a.who]
	var d: Dictionary = w.debts[a.debt]
	if not w.reached(p, q):
		return
	p.errand_day = w.day()
	d.tried.append("friend")
	var spare: int = (q.cash - shortfall(q) - 120) / 2
	var owes := false
	for x in open_debts(p):
		owes = owes or (x.kind == "friend" and x.to[1] == q.id)
	if spare >= a.amt and not owes and q.rel.get(p.id, 0.0) > 30.0 + 45.0 * q.greed - 15.0 * q.loyalty:
		w.pay(["p", q.id], ["p", p.id], a.amt)
		var ev: int = w.event("friend_loan", [p.id, q.id], w.map.place_of(p.pos), [d.ev], {"amt": a.amt})
		owe(p, "friend", ["p", q.id], a.amt, 12, [ev])
		p.rel[q.id] = minf(100.0, p.rel.get(q.id, 0.0) + 8.0)
	else:
		var ev: int = w.event("friend_refused", [p.id, q.id], w.map.place_of(p.pos), [d.ev], {"amt": a.amt, "broke": spare < a.amt, "owes": owes})
		d.why.append(ev)
		p.said_no[q.id] = w.day()
		p.rel[q.id] = p.rel.get(q.id, 0.0) - (3.0 if spare < a.amt else 14.0)


func _bank_loan(p, a: Dictionary, bank: int) -> void:
	var staff: Array = w.staff_in(bank).filter(func(id): return w.people[id].role != "bank guard")
	var d: Dictionary = w.debts[a.debt]
	if staff.is_empty():
		return
	d.tried.append("bank")
	var owes := false
	for x in open_debts(p):
		owes = owes or x.kind == "bank"
	var no := ""
	if p.job < 0: no = "no job"
	elif p.record > 0: no = "a police record"
	elif owes: no = "a loan still unpaid"
	elif p.bad_debt >= 0: no = "a debt never paid"
	elif a.amt > p.wage * 4: no = "too small a wage"
	elif w.places[bank].cash < a.amt: no = "an empty vault"
	if no == "":
		w.pay(["l", bank], ["p", p.id], a.amt)
		var ev: int = w.event("bank_loan", [p.id, staff[0]], bank, [d.ev], {"amt": a.amt})
		owe(p, "bank", ["l", bank], int(a.amt * 1.08), 14, [ev])
	else:
		var ev: int = w.event("bank_refused", [p.id, staff[0]], bank, [d.ev, p.lost_job_ev if p.job < 0 else -1, w.places[bank].loss_ev if no == "an empty vault" else -1, p.bad_debt if no == "a debt never paid" else -1], {"amt": a.amt, "reason": no})
		d.why.append(ev)
		p.bank_no_day = w.day()
		p.grudges.append({"who": -1, "place": bank, "ev": ev, "heat": 0.4 + 0.5 * p.temper, "done": false})


func _pawn(p, a: Dictionary, shop: int) -> void:
	var d: Dictionary = w.debts[a.debt]
	var staff: Array = w.staff_in(shop)
	if staff.is_empty():
		return
	var it: Dictionary = {}
	for x in w.items:
		if x.holder == p.id and x.owner == ["p", p.id] and x.kind in w.Setup.KEEPSAKES:
			it = x
	if "sell" not in d.tried:
		d.tried.append("sell")
		if not it.is_empty():
			var price: int = w.pay(["l", shop], ["p", p.id], w.rng.randi_range(90, 240))
			var ev: int = w.event("pawned", [p.id, staff[0]], shop, [d.ev], {"item": it.kind, "amt": price})
			w.give(it, -1, shop, ev)
			it.owner = ["l", shop]
			d.why.append(ev)
			if shortfall(p) <= 0:
				return
	var shark = null
	for q in w.people:
		if q.role == "pawnbroker" and q.job == shop:
			shark = q
	if "shark" in d.tried or shark == null or shark.id not in staff:
		return
	d.tried.append("shark")
	for x in open_debts(p):
		if x.kind == "shark":
			return
	var amt: int = w.pay(["p", shark.id], ["p", p.id], shortfall(p) + 20)
	if amt > 0:
		var ev: int = w.event("shark_loan", [p.id, shark.id], shop, d.why.duplicate() if d.why.size() < 5 else [d.ev, d.why[-1]], {"amt": amt, "owe": int(amt * 1.4)})
		owe(p, "shark", ["p", shark.id], int(amt * 1.4), 4, [ev])


# ---- the lender collects

func _collect_round(p) -> bool:
	for d in w.debts:
		if d.open and d.kind == "shark" and d.missed > 0 and d.visit <= w.day() and w.people[d.who].status == "free":
			d.visit = w.day() + 1
			w.go(p, "collect", w.look_for(p, w.people[d.who]), 3 * MIN, {"debt": d.id})
			return true
	return false


func _collect(p, a: Dictionary) -> void:
	var d: Dictionary = w.debts[a.debt]
	var q = w.people[d.who]
	if not d.open or not w.reached(p, q) or w.brawl.busy(q):
		return
	var here: int = w.map.place_of(q.pos)
	if q.cash >= d.amt:
		settle_debt(q, d)
		return
	d.visit = w.day() + 2
	d.stage = d.get("stage", 0) + 1
	match d.stage:
		1:
			var ev: int = w.event("threat", [p.id, q.id], here, d.why, {"amt": d.amt})
			w.events[ev].seen = w.who_sees(q.pos)
			d.why.append(ev)
			d.ev = ev
			d.tried = []
		2:
			w.brawl.start(p, q, [d.ev], "debt", {"debt": d.id})
		_:
			var got: int = w.pay(["p", q.id], ["p", p.id], q.cash)
			d.open = false
			var ev: int = w.event("cleaned_out", [p.id, q.id], here, [d.ev], {"amt": got, "owed": d.amt})
			q.grudges.append({"who": p.id, "place": -1, "ev": ev, "heat": 0.5 + 0.5 * q.temper, "done": false})


func after_debt_fight(_a, _b, after: Dictionary, ev: int) -> void:
	var d: Dictionary = w.debts[after.debt]
	d.why.append(ev)
	d.ev = ev
	d.tried = ["friend", "bank", "shark"]
	d.visit = w.day() + 3


## Some people cannot leave it alone.
func _score_to_settle(p) -> bool:
	var short: float = p.temper + p.nerve
	var hot: bool = w.sky.kind == "heat" and short < 1.15       # the heat gets to people who would have let it lie
	if p.injury > 20.0 or short < (0.95 if hot else 1.15) or p.role in ["officer", "detective"]:
		return false
	for g in p.grudges:
		if g.done or g.who < 0 or g.who == p.id or g.heat < 0.6 or w.people[g.who].status != "free":
			continue
		if g.get("tries", 0) >= 5:
			g.done = true
			continue
		if g.get("day", -1) == w.day():
			continue
		g.day = w.day()
		g.tries = g.get("tries", 0) + 1
		# Someone who has lost a person they loved may not go with empty hands.
		var arm: Dictionary = w.held(p.id, ["pistol", "shotgun", "crowbar", "bat", "kitchen knife"])
		if g.heat < 0.85:
			arm = {}
		elif arm.is_empty() and w.map.place_of(p.pos) == p.home and p.temper > 0.6:
			arm = w.lying(p.home, ["bat", "kitchen knife"])
			if not arm.is_empty(): w.give(arm, p.id, -1, g.ev)
		w.go(p, "confront", w.look_for(p, w.people[g.who]), MIN, {"who": g.who, "ev": g.ev, "heat": w.sky.ev if hot else -1, "tool": arm.get("id", -1)})
		return true
	return false


func _confront(p, a: Dictionary) -> void:
	var q = w.people[a.who]
	if q.status != "free" or not w.reached(p, q) or q.act.get("k", "") in ["rob", "flee", "fight", "down"]:
		return
	for g in p.grudges:
		if g.who == a.who:
			g.done = true
	w.brawl.start(p, q, [a.ev, a.get("heat", -1)], "grudge", {}, a.get("tool", -1) if w.items[a.get("tool", 0)].holder == p.id else -1)


func after_grudge(p, q, ev: int) -> void:
	# One round of payback each way. After that it is only bad blood.
	var rounds := 0
	for e in w.events:
		if e.kind == "fight" and e.d.over == "grudge" and p.id in e.who and q.id in e.who:
			rounds += 1
	if rounds >= 2:
		for g in p.grudges + q.grudges:
			if g.ev == ev:
				g.done = true


func _treated(p, clinic: int) -> void:
	w.habits.deep.treats(p, clinic)
	var staff: Array = w.staff_in(clinic)
	if staff.is_empty():
		p.injury = maxf(0.0, p.injury - 5.0)
		return
	if p.injury < 5.0:            # healed some other way before their turn came
		return
	var bill := int(p.injury * 5.0 + 40)
	var paid: int = w.pay(["p", p.id], ["l", clinic], bill if p.cash >= bill else maxi(0, p.cash - 40))
	p.injury = maxf(0.0, p.injury - 45.0)
	var ev: int = w.event("treated", [p.id, staff[0]], clinic, [p.hurt_ev], {"amt": bill, "paid": paid})
	if p.persona >= 0 and p.hurt_ev >= 0 and w.events[p.hurt_ev].d.get("over", "") in ["stop", "visit"] and w.people[staff[0]].sharp > 0.4:
		w.mask.suspect(w.people[staff[0]], p, w.personas[p.persona], ev, "clinic")
	if paid < bill:
		owe(p, "clinic", ["l", clinic], bill - paid, 5, [ev], "the clinic bill")


# ---- midnight: the books

func midnight() -> void:
	var today: int = w.day()
	for l in w.places:
		if l.owner >= 0 and not w.collapse.is_down(l.id): _owner_pays_in(l)
	for p in w.people:
		if p.job >= 0 and p.worked > 2 * HOUR:
			_payday(p)
		p.worked = 0
		p.late_ev = -1             # yesterday's excuse
	for l in w.places:                 # what a shop earns above its float is its owner's profit
		if l.kind not in FLOAT or l.cash <= FLOAT[l.kind] or w.collapse.is_down(l.id):
			continue
		if l.kind == "clinic": w.pay(["l", l.id], ["c", 0], l.cash - FLOAT.clinic)
		elif l.owner >= 0 and w.people[l.owner].status == "free": w.pay(["l", l.id], ["p", l.owner], l.cash - FLOAT[l.kind])
	if today % 7 == 0:
		_weekly_taxes()
	for l in w.places:                 # the bank is taxed on what it holds beyond its own vault and half its savers' money
		if l.kind == "bank" and today % 7 == 0 and not w.collapse.is_down(l.id):
			w.pay(["l", l.id], ["c", 0], maxi(0, l.cash - FLOAT.bank - w.people.reduce(func(n, p): return n + p.saved, 0) / 2) / 2)
	for p in w.people:
		if p.status == "jailed" and p.release_day <= today:
			w.police.release(p, "served")
		if today % 7 == 1 and p.status == "free" and not p.visitor and not w.collapse.is_down(w.nearest("bank", w.places[p.home].front)):
			var rent := owe(p, "rent", ["l", w.nearest("bank", w.places[p.home].front)], 190 if p.job >= 0 else 95, 2, [], "rent")
			var gone: Array = w.people.filter(func(q): return q.home == p.home and q.id != p.id)
			if not gone.is_empty() and gone.all(func(q): return q.status in ["jailed", "dead"]):         # whoever is left alone pays both halves
				for q in [gone[-1]]:
					rent.amt += 95
					rent.extra_ev = q.arrest_ev if q.status == "jailed" else q.died_ev
		if p.job < 0 and p.status == "free" and not p.visitor:
			w.pay(["c", 0], ["p", p.id], 26)    # benefits
	_overdue(today)
	_hire()
	w.ruins.midnight()
	w.aid.midnight()
	w.guests.midnight()
	w.death.midnight()
	w.above.midnight()
	w.things.midnight()
	w.goods.midnight()
	w.police.midnight()
	w.mask.midnight()
	w.talk.midnight()


## Money left lying at the bank is taxed, and what the city does not need goes back to everyone alike.
func _weekly_taxes() -> void:
	for p in w.people:
		if p.saved > 400 and not w.collapse.is_down(w.nearest("bank", w.places[p.home].front)):
			p.saved -= w.pay(["l", w.nearest("bank", w.places[p.home].front)], ["c", 0], (p.saved - 400) / 8)
	var over: int = w.city - 200 * w.people.filter(func(p): return not p.visitor).size()
	var living: Array = w.people.filter(func(p): return p.status == "free" and not p.visitor)
	if over > 0:
		for p in living: w.pay(["c", 0], ["p", p.id], over / living.size())


## An owner whose till cannot cover the day's wages makes it up out of the profit they took before.
func _owner_pays_in(l) -> void:
	var o = w.people[l.owner]
	var due := 0
	for p in w.people:
		if p.job == l.id and p.worked > 2 * HOUR and p.id != o.id: due += int(p.wage * 1.1)
	if l.cash >= due or w.collapse.is_down(w.nearest("bank", l.front)) or o.status != "free" or o.job != l.id: return
	var gap: int = due - l.cash
	var bank: int = w.nearest("bank", l.front)
	var out: int = w.pay(["l", bank], ["l", l.id], mini(gap, o.saved))       # by transfer
	o.saved -= out
	w.pay(["p", o.id], ["l", l.id], clampi(o.cash - 300, 0, gap - out))


func _payday(p) -> void:
	var l = w.places[p.job]
	var from := ["c", 0] if l.kind in ["police", "clinic", "firehouse"] else ["t", 0] if l.kind == "office" else ["l", l.id]      # "t": the next town, whose work the offices do
	# A shop with a thin till pays what it can, not what it promised.
	var due: int = p.wage if from[0] != "l" else mini(p.wage, maxi(0, l.cash - w.goods.to_restock(l)) / maxi(1, w.people.reduce(func(n, q): return n + int(q.job == l.id and q.worked > 2 * HOUR), 0)))
	var thin: bool = mini(due, w.balance(from)) * 2 < p.wage
	if p.late_ev >= 0:              # hours missed are hours not paid
		var full: float = (p.shift.y - p.shift.x) * HOUR
		var hours := int(p.wage * clampf(p.worked / full + 0.08, 0.0, 1.0))
		var docked: bool = hours < p.wage and hours <= due
		due = mini(due, hours)
		if docked:
			w.event("docked", [p.id], l.id, [p.late_ev], {"amt": due, "wage": p.wage})
		p.late_ev = -1
	var got: int = w.pay(from, ["p", p.id], due)
	if from[0] != "c": w.pay(from, ["c", 0], got / 10)            # payroll tax
	_garnish(p, l, got)
	if not thin:
		l.missed_pay = 0
		return
	l.missed_pay += 1
	if (l.missed_pay == 1 and w.day() >= l.short_day) or l.missed_pay == 4:
		l.short_day = w.day() + 10            # once people know, it is not news every payday
		l.short_ev = w.event("short_pay", [p.id], l.id, [l.loss_ev], {"amt": got, "wage": p.wage})
		var ev: int = l.short_ev
		if l.missed_pay >= 4 and p.id != l.owner and w.balance(from) < p.wage:
			lose_job(p, "laid_off", [ev])


func lose_job(p, kind: String, causes: Array) -> void:
	var ev: int = w.event(kind, [p.id], p.job, causes, {"role": p.role})
	p.lost_job_ev = ev
	if p.slot >= 0:
		w.slots[p.slot].ev = ev
	p.job = -1
	p.slot = -1
	p.role = ""
	p.wage = 0
	p.extra_day = -1
	for d in open_debts(p):
		d.why.append(ev)
		d.tried.erase("bank")


## A creditor who has waited five days is paid out of the debtor's wages before they see them.
func _garnish(p, l, wage: int) -> void:
	for d in open_debts(p):
		if d.missed < (1 if d.kind == "judgment" else 5) or d.to[0] not in ["l", "c"]:
			continue
		var got: int = w.pay(["p", p.id], _collects(d), mini(d.amt, wage / 3))
		if got <= 0: return
		_property_tax(d, got)
		d.amt -= got
		if not d.has("wages_ev"):
			d.wages_ev = w.event("garnished", [p.id], l.id, [d.ev], {"amt": got, "kind": d.kind, "label": d.label, "to": d.to[1] if d.to[0] == "l" else -1})
			d.why.append(d.wages_ev)
		if d.amt <= 0:
			d.open = false
			w.event("debt_paid", [p.id], l.id, [d.wages_ev], {"amt": got, "kind": d.kind, "label": d.label, "wages": true})
		return


func _overdue(today: int) -> void:
	for d in w.debts:
		if not d.open or d.due >= today or _nobody_to_pay(d):
			continue
		var p = w.people[d.who]
		if p.status != "free":
			continue
		d.missed += 1
		_trouble(p, d)
		if d.missed == 1 and d.kind != "shark":
			var ev: int = p.behind[1] if today < p.behind[0] + 4 else w.event("overdue", [p.id] + ([d.to[1]] if d.to[0] == "p" else []), -1, d.why.duplicate(), {"amt": d.amt, "kind": d.kind, "label": d.label})
			if today >= p.behind[0] + 4: p.behind = [today, ev]      # one missed payment after another is one piece of news
			d.why.append(ev)
			d.ev = ev
			d.tried = []
			if d.kind == "friend":
				var q = w.people[d.to[1]]
				q.rel[p.id] = q.rel.get(p.id, 0.0) - 25.0
		elif d.missed > 12:
			d.open = false
			p.bad_debt = w.event("written_off", [p.id], -1, [d.ev], {"amt": d.amt, "kind": d.kind, "label": d.label})


func _hire() -> void:
	var filled := {}
	for p in w.people:
		if p.slot >= 0:
			filled[p.slot] = true
	for i in w.slots.size():
		var skilled: bool = w.slots[i].role in ["officer", "detective", "doctor"]
		if filled.has(i) or skilled and not w.slots[i].has("after") or w.rng.randf() > 0.3:
			continue
		var l = w.places[w.slots[i].place]
		if l.cash < 400 or w.collapse.is_down(l.id):
			continue
		var pool := []
		for p in w.people:
			if p.job < 0 and p.status == "free" and not p.visitor and p.injury < 30.0 and p.plan < 0 and not (skilled and (p.record > 0 or p.persona >= 0)):
				pool.append(p)
		if not pool.is_empty():
			var p = pool[w.rng.randi_range(0, pool.size() - 1)]
			w.Setup.take_job(w, p, i)
			w.event("hired", [p.id], l.id, [w.slots[i].get("ev", -1), p.lost_job_ev], {"role": p.role, "record": p.record, "after": w.slots[i].get("after", -1)})
			w.slots[i].erase("after")
			if l.owner >= 0 and w.people[l.owner].status == "dead" and (p.role.ends_with("owner") or p.role in ["pawnbroker", "grocer", "head grower", "mender", "editor"]):
				l.owner = p.id
			p.lost_job_ev = -1
