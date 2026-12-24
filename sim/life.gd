extends RefCounted
## Ordinary days: work, food, sleep, friends, bills and what people do when they cannot pay.

const MIN := 12
const HOUR := 720
const DAY := 17280

const BILLS := [["a burst boiler", 380, 720], ["dental surgery", 220, 480], ["a brother's bail", 400, 900], ["a dead car", 350, 800],
	["a parent's funeral", 600, 1100], ["back taxes", 300, 950], ["a flooded kitchen", 250, 600], ["a sick child in the family", 350, 900]]
const FLOAT := {"bank": 9000, "bar": 1300, "police": 0, "grocery": 1500, "diner": 1050, "clinic": 1200, "pawnshop": 2600, "hardware": 1100}
const TRADE := {"bar": [230, 460], "grocery": [230, 480], "diner": [230, 480], "clinic": [220, 420], "pawnshop": [120, 420], "hardware": [130, 330]}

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
		var clinic: int = w.first_of("clinic")
		if w.is_open(clinic) and not w.staff_in(clinic).is_empty() and p.role != "doctor":
			w.go(p, "treat", w.map.floor_tile(clinic, false, w.rng), 45 * MIN)
			return
		if p.injury >= 60.0:         # laid up at home, but still eats and sleeps
			if p.energy < 45.0:
				_sleep(p)
			elif p.hunger > 55.0:
				w.go(p, "eat", w.places[p.home].counter, 25 * MIN)
			else:
				w.go(p, "rest", w.places[p.home].safe, HOUR)
			return
	if p.energy < 8.0:
		_sleep(p)
		return
	if shift_at(p, w.tick + 10 * MIN):
		_work(p)
		return
	var night: bool = w.hour() >= 23.0 or w.hour() < 6.0
	if p.energy < 34.0 or (night and p.energy < 75.0):
		_sleep(p)
		return
	if p.hunger > 55.0:
		_eat(p)
		return
	if not night and w.hour() >= 7.0 and (_money(p) or _score_to_settle(p)):
		return
	if w.places[p.home].pantry < 3 and p.cash >= 40:
		var g: int = w.first_of("grocery")
		if w.is_open(g) and not w.above.dreads(p, g) and w.hour() < 20.5:
			w.go(p, "shop", w.map.floor_tile(g, false, w.rng), 15 * MIN)
			return
	var bar: int = w.first_of("bar")
	if p.fun < 55.0 and p.cash > 45 and w.sky.kind != "storm" and not w.above.dreads(p, bar) and w.is_open(bar) and until_shift(p) > 3 * HOUR and p.job != bar and w.hour() > 16.5:
		w.go(p, "drink", w.map.floor_tile(bar, false, w.rng), w.rng.randi_range(40, 110) * MIN)
	elif p.fun < 45.0 and not night and w.sky.kind not in ["rain", "storm"]:
		w.go(p, "stroll", w.map.street_tile(w.rng), w.rng.randi_range(10, 30) * MIN)
	elif here != p.home:
		w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), 30 * MIN)
	else:
		w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), w.rng.randi_range(20, 60) * MIN)


func _work(p) -> void:
	var back: bool = p.role in ["cook", "stock clerk", "detective"]
	var left: int = shift_ends(p) - w.tick
	w.go(p, "work", w.places[p.job].counter if w.rng.randf() < 0.5 and not back else w.map.floor_tile(p.job, back, w.rng), clampi(20 * MIN, 1, maxi(1, left)))


func _sleep(p) -> void:
	var need := int((100.0 - p.energy) / 12.0 * HOUR)
	var gap := until_shift(p) - HOUR
	# Do not roll out of bed on time for work half dead.
	if gap < need and p.energy >= 8.0:
		need = gap
	w.go(p, "sleep", w.places[p.home].safe, clampi(need, HOUR, 10 * HOUR))


func _eat(p) -> void:
	var diner: int = w.first_of("diner")
	if p.cash > 70 and w.sky.kind != "storm" and not w.above.dreads(p, diner) and w.is_open(diner) and w.hour() < 20.4 and p.job != diner and w.rng.randf() < 0.45:
		w.go(p, "dine", w.map.floor_tile(diner, false, w.rng), 30 * MIN)
	else:
		w.go(p, "eat", w.map.floor_tile(p.home, false, w.rng), 25 * MIN)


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
			elif p.hunger > 70.0:
				p.hunger = 25.0    # eats a packed lunch on the job
		"sleep":
			w.above.woke(p)
			if p.energy < 34.0 and until_shift(p) > 2 * HOUR:
				_sleep(p)
		"eat":
			var h = w.places[p.home]
			if h.pantry > 0:
				h.pantry -= 1
				p.hunger = 8.0
			else:
				p.hunger = maxf(0.0, p.hunger - 45.0)   # scraps
		"dine":
			if here >= 0 and not w.staff_in(here).is_empty():
				w.pay(["p", p.id], ["l", here], 14)
				p.hunger = 5.0
				p.fun = minf(100.0, p.fun + 10.0)
				_eye_till(p, here)
			else:
				p.hunger = maxf(0.0, p.hunger - 25.0)
				w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), 10 * MIN)
		"shop":
			if not w.staff_in(here).is_empty():
				var paid: int = w.pay(["p", p.id], ["l", here], 40)
				w.places[p.home].pantry += paid / 4
				_eye_till(p, here)
			else:
				w.go(p, "home", w.map.floor_tile(p.home, false, w.rng), HOUR)
		"drink":
			if not w.staff_in(here).is_empty():
				w.pay(["p", p.id], ["l", here], w.rng.randi_range(8, 20))
				p.fun = minf(100.0, p.fun + 45.0)
				_company(p, here)
				_eye_till(p, here)
			else:
				p.fun += 10.0
		"stroll":
			p.fun = minf(100.0, p.fun + 25.0)
		"home":
			p.fun = minf(100.0, p.fun + 4.0)
		"treat":
			_treated(p, here)
		"ask":
			_asked(p, a)
		"bank_loan":
			_bank_loan(p, a, here)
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
		if d.open and d.who == p.id:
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


func settle_debt(p, d: Dictionary) -> void:
	var stolen: int = mini(p.dirty, d.amt)     # stolen money goes first
	p.dirty -= stolen
	w.pay(["p", p.id], d.to, d.amt)
	d.open = false
	if not d.why.is_empty() or stolen > 0:
		w.event("debt_paid", [p.id] + ([d.to[1]] if d.to[0] == "p" else []), -1, d.why + [p.windfall if stolen > 0 else -1], {"amt": d.amt, "kind": d.kind, "label": d.label, "stolen": stolen})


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
		return false
	w.crime.fetch_stash(p)
	for d in debts:
		if p.cash >= d.amt + 10 and (d.due <= w.day() + 2 or p.dirty > 0):
			if d.to[0] != "p":
				settle_debt(p, d)
			elif d.get("missed_visits", 0) < 6 and w.people[d.to[1]].status == "free":
				w.go(p, "repay", w.look_for(p, w.people[d.to[1]]), MIN, {"debt": d.id})
				return true
	var short := shortfall(p)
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
		var bank: int = w.first_of("bank")
		if w.is_open(bank) and w.hour() < 16.6 and not w.staff_in(bank).is_empty():
			p.errand_day = w.day()
			w.go(p, "bank_loan", w.map.floor_tile(bank, false, w.rng), 20 * MIN, {"debt": d.id, "amt": short + 40})
			return true
		if d.due > w.day() + 1:
			return false       # wait for the bank to open
	if w.is_open(w.first_of("pawnshop")) and not ("sell" in d.tried and "shark" in d.tried):
		p.errand_day = w.day()
		w.go(p, "pawn", w.map.floor_tile(w.first_of("pawnshop"), false, w.rng), 10 * MIN, {"debt": d.id, "amt": short + 20})
		return true
	if p.job >= 0 and p.extra_day != w.day() + 1 and (w.day() + 1) % 7 in p.days_off:
		p.extra_day = w.day() + 1
	return false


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
	var staff: Array = w.staff_in(bank)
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
	elif a.amt > p.wage * 4: no = "too small a wage"
	elif w.places[bank].cash < a.amt: no = "an empty vault"
	if no == "":
		w.pay(["l", bank], ["p", p.id], a.amt)
		var ev: int = w.event("bank_loan", [p.id, staff[0]], bank, [d.ev], {"amt": a.amt})
		owe(p, "bank", ["l", bank], int(a.amt * 1.08), 14, [ev])
	else:
		var ev: int = w.event("bank_refused", [p.id, staff[0]], bank, [d.ev, p.lost_job_ev if p.job < 0 else -1, w.places[bank].loss_ev if no == "an empty vault" else -1], {"amt": a.amt, "reason": no})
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
		if q.role == "pawnbroker":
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
		var arm: Dictionary = w.held(p.id, ["pistol", "crowbar", "kitchen knife"])
		if g.heat < 0.85:
			arm = {}
		elif arm.is_empty() and w.map.place_of(p.pos) == p.home and p.temper > 0.6:
			arm = w.lying(p.home, ["kitchen knife"])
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
	var staff: Array = w.staff_in(clinic)
	if staff.is_empty():
		p.injury = maxf(0.0, p.injury - 5.0)
		return
	var bill := int(p.injury * 5.0 + 40)
	var paid: int = w.pay(["p", p.id], ["l", clinic], mini(bill, maxi(0, p.cash - 40)))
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
		if TRADE.has(l.kind):
			w.pay(["o", 0], ["l", l.id], w.rng.randi_range(TRADE[l.kind][0], TRADE[l.kind][1]))
	for p in w.people:
		if p.job >= 0 and p.worked > 2 * HOUR:
			_payday(p)
		p.worked = 0
	for l in w.places:
		if l.kind != "home":
			if l.cash > FLOAT[l.kind]:
				w.pay(["l", l.id], ["o", 0], l.cash - FLOAT[l.kind])
			elif l.kind == "bank":
				w.pay(["o", 0], ["l", l.id], mini(1500, FLOAT.bank - l.cash))
	for p in w.people:
		if p.status == "jailed" and p.release_day <= today:
			w.police.release(p, "served")
		if today % 7 == 1 and p.status == "free":
			var rent := owe(p, "rent", ["o", 0], 190 if p.job >= 0 else 95, 2, [], "rent")
			for q in w.people:         # one of two gone means both halves
				if q.home == p.home and q.id != p.id and (q.status == "jailed" or q.status == "dead" and not q.replaced):
					rent.amt += 95
					rent.extra_ev = q.arrest_ev if q.status == "jailed" else q.died_ev
		if p.job < 0 and p.status == "free":
			w.pay(["o", 0], ["p", p.id], 26)    # benefits
		if p.role != "pawnbroker" and p.status == "free" and today >= 1 and w.rng.randf() < 0.011:
			var b: Array = BILLS[w.rng.randi_range(0, BILLS.size() - 1)]
			var amt: int = snappedi(w.rng.randi_range(b[1], b[2]), 10)
			var ev: int = w.event("bill", [p.id], -1, [], {"label": b[0], "amt": amt, "cash": p.cash})
			owe(p, "bill", ["o", 0], amt, 4, [ev], b[0])
	_overdue(today)
	_hire()
	w.death.midnight()
	w.above.midnight()
	w.police.midnight()
	w.mask.midnight()
	w.talk.midnight()


func _payday(p) -> void:
	var l = w.places[p.job]
	var from := ["o", 0] if l.kind in ["police", "bank"] else ["l", l.id]
	var got: int = w.pay(from, ["p", p.id], p.wage)
	if got == p.wage:
		l.missed_pay = 0
		return
	l.missed_pay += 1
	if l.missed_pay == 1 or l.missed_pay == 4:
		var ev: int = w.event("short_pay", [p.id], l.id, [l.loss_ev], {"amt": got, "wage": p.wage})
		if l.missed_pay >= 4 and p.id != l.owner:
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


func _overdue(today: int) -> void:
	for d in w.debts:
		if not d.open or d.due >= today:
			continue
		var p = w.people[d.who]
		if p.status != "free":
			continue
		d.missed += 1
		_trouble(p, d)
		if d.missed == 1 and d.kind != "shark":
			var ev: int = w.event("overdue", [p.id] + ([d.to[1]] if d.to[0] == "p" else []), -1, d.why.duplicate(), {"amt": d.amt, "kind": d.kind, "label": d.label})
			d.why.append(ev)
			d.ev = ev
			d.tried = []
			if d.kind == "friend":
				var q = w.people[d.to[1]]
				q.rel[p.id] = q.rel.get(p.id, 0.0) - 25.0
		elif d.missed > 12:
			d.open = false
			w.event("written_off", [p.id], -1, [d.ev], {"amt": d.amt, "kind": d.kind, "label": d.label})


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
		if l.cash < 400:
			continue
		var pool := []
		for p in w.people:
			if p.job < 0 and p.status == "free" and p.injury < 30.0 and p.plan < 0 and not (skilled and (p.record > 0 or p.persona >= 0)):
				pool.append(p)
		if not pool.is_empty():
			var p = pool[w.rng.randi_range(0, pool.size() - 1)]
			w.Setup.take_job(w, p, i)
			w.event("hired", [p.id], l.id, [w.slots[i].get("ev", -1), p.lost_job_ev, p.came_ev], {"role": p.role, "record": p.record, "after": w.slots[i].get("after", -1)})
			w.slots[i].erase("after")
			if l.owner >= 0 and w.people[l.owner].status == "dead" and (p.role.ends_with("owner") or p.role in ["pawnbroker", "grocer"]):
				l.owner = p.id
			p.lost_job_ev = -1
