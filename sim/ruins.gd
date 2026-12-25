extends RefCounted
## What follows when a building has come down. collapse.gd brings it down, this deals with the rest.
##   the people who lived there move in elsewhere -> the bank, which owns the homes, signs for the work -> the rubble is cleared by hand
##   -> it is built up again, mostly from its own bricks -> those who lived there move back -> the bank asks whoever did it for the money
## If the bank has no money or the hardware store no bricks, the heap stays a heap.
## Added to an entry of w.fallen: lived [[person, place]], bank, signed (event), left (hours still to do), need / got (loads of bricks), cost.

const MIN := 12
const HOUR := 720
const SPELL := 2              # hours one person works before they look up
const WAGE := 14              # an hour, to somebody without a job
const RATE := 24              # an hour, to the workshop for its mender
const CLEAR := 1.4           # hours for every tile of floor
const BUILD := 5.0            # hours for every piece of wall
const AGAIN := 0.9            # of the bricks can be used once more
const DRIVE := 70              # to somebody without a job, for fetching bricks from the next town
const CITY_KEEPS := 1500      # nor does the city
const RESERVE := 1500         # the bank does not go below this for a building
const HANDS := 6

var w


func _init(world) -> void:
	w = world


## The building has just come down.
func fell(it: Dictionary) -> void:
	it.lived = []
	it.bank = w.nearest("bank", w.places[it.place].front)
	it.city = w.map.lots[it.place].kind in ["clinic", "bank", "police"]        # the city has these built again
	it.signed = -1
	it.left = 0.0
	it.need = 0
	it.got = 0
	it.cost = 0
	for id in it.places:
		w.food.spoiled += w.places[id].pantry + w.places[id].food
		w.places[id].pantry = 0
		w.places[id].food = 0
		w.places[id].broken = {}
	for p in w.people:
		if p.home in it.places and p.status != "dead" and not p.visitor: it.lived.append([p.id, p.home])
	it.worked = []
	it.boss = w.places[it.place].owner if w.map.lots[it.place].kind not in ["home", "flats"] else -1
	w.court.fell(it)


## A shop is a heap: nobody works there now, and nobody will rob it.
func work_gone(it: Dictionary) -> void:
	for p in w.people:
		if p.job not in it.places or p.status == "dead" or w.places[p.job].kind == "police": continue       # officers work on from somewhere else
		it.worked.append([p.id, p.slot])
		w.life.lose_job(p, "job_gone", [it.ev])
	for plan in w.plans:
		if plan.target in it.places and plan.step in ["case", "crew", "tool", "wait", "gather"]: w.crime._drop(plan, "gone", [it.ev])
	for id in it.places:
		w.places[id].papers = {}
		w.places[id].unfound = -1


## A bed for somebody whose home is gone: with the people they like best, or an empty place if they can pay for it.
func rehome(p, ev: int) -> int:
	var best := -1
	var most := -INF
	var had: Array = w.fallen[-1].lived.filter(func(x): return x[1] == p.home).map(func(x): return x[0]) if not w.fallen.is_empty() else []
	for l in w.places:
		if l.kind != "home" or w.collapse.is_down(l.id) or w.groaning.any(func(g): return g.place == w.collapse._shell(l.id)): continue
		var there: Array = w.people.filter(func(q): return q.home == l.id and q.status != "dead")
		var score: float = -w.map.apart(l.front, w.places[p.home].front) * 0.2
		if there.is_empty(): score += 30.0 if p.cash + p.saved >= 190 else -200.0
		else: score += there.reduce(func(m, q): return maxf(m, p.rel.get(q.id, 0.0) + (40.0 if q.id in had else 0.0)), -100.0) - 25.0 * there.size()
		if score > most:
			most = score
			best = l.id
	if best < 0: return -1
	p.home = best
	if p.status in ["free", "trapped"]:
		w.event("moves_in", [p.id] + w.people.filter(func(q): return q.home == best and q.id != p.id and q.status == "free").map(func(q): return q.id).slice(0, 1), best, [ev])
	return best


## Every week something of the loan is paid back, out of the till or else by the owner.
func midnight() -> void:
	for it in w.fallen:          # their bank has gone too, so another one has to do it
		if it.signed < 0 and w.collapse.is_down(it.bank): it.bank = w.nearest("bank", w.places[it.place].front)
	if w.day() % 7 != 2: return
	if not w.city_owes.is_empty() and not w.collapse.is_down(w.city_owes.to) and w.city > 2 * CITY_KEEPS + w.city_owes.rate:
		w.city_owes.left -= w.pay(["c", 0], ["l", w.city_owes.to], mini(w.city_owes.rate, w.city_owes.left))
		if w.city_owes.left <= 0: w.city_owes = {}
	for l in w.places:
		if l.loan.is_empty() or w.collapse.is_down(l.id) or l.loan.to >= 0 and w.collapse.is_down(l.loan.to): continue
		var to: Array = ["l", l.loan.to] if l.loan.to >= 0 else ["c", 0]
		var o = w.people[l.owner] if l.owner >= 0 else null
		var amt: int = mini(l.loan.rate, l.loan.left)
		if l.cash >= amt + 200: l.loan.left -= w.pay(["l", l.id], to, amt)
		elif o != null and o.status == "free" and o.cash >= amt + 100: l.loan.left -= w.pay(["p", o.id], to, amt)
		if l.loan.left > 0: continue
		if o != null: w.event("loan_paid", [o.id], l.id, [l.loan.ev], {})
		l.loan = l.loan.get("then", {})


# ---- who pays

## A bank pays for its own walls as soon as somebody has dug out the vault. Until then the city does.
func _payer(it: Dictionary) -> Array: return ["l", it.place] if _vault(it) else ["c", 0] if it.city else ["l", it.bank]


func _vault(it: Dictionary) -> bool: return w.places[it.place].kind == "bank" and it.state == "building"


func _can_pay(it: Dictionary, more := 0) -> bool:
	if _vault(it): return w.places[it.place].cash >= RESERVE + more
	return w.city >= CITY_KEEPS + more if it.city else not w.collapse.is_down(it.bank) and w.places[it.bank].cash >= RESERVE + more


## An officer on duty goes to look at what is left of a city building or a bank, and signs for the work.
func sign_city(o) -> bool:
	for it in w.fallen:
		if not it.city or it.signed >= 0 or w.tick - it.t < 12 * HOUR or not it.trapped.is_empty() or w.hour() < 7.0 or w.hour() > 18.0 or w.city < 2 * CITY_KEEPS or it.get("tried", -1) == w.day(): continue
		it.tried = w.day()
		w.go(o, "sign_off", w.collapse._beside(w.places[it.place].front, it), 10 * MIN, {"at": it.ev})
		return true
	return false


# ---- work

func _site(p) -> Dictionary:
	if w.hour() < 7.0 or w.hour() > 17.0 or w.sky.kind == "storm" or p.energy < 30.0 or p.hunger > 60.0 or p.injury > 15.0 or p.age > 68 or p.plan >= 0: return {}
	for it in w.fallen:
		if it.signed < 0 or w.above.dreads(p, it.place) or not _can_pay(it): continue
		if it.left <= 0.0 and not _bricks_for_sale(it): continue
		if w.people.filter(func(q): return q.act.get("k", "") in ["clear", "build", "buy_bricks"] and q.act.at == it.ev).size() < HANDS: return it
	return {}


## Does any store in the city still have some?
func _on_sale() -> bool: return w.items.any(func(x): return x.kind == "bricks" and x.holder < 0 and x.place >= 0 and w.places[x.place].kind == "hardware" and not w.collapse.is_down(x.place))


func _bricks_for_sale(it: Dictionary) -> bool: return _store(it) >= 0


## The nearest store that is open and still has bricks, or -1.
func _store(it: Dictionary) -> int:
	var at: Vector2i = w.places[it.place].front
	var best := -1
	for x in w.items:
		if x.kind != "bricks" or x.holder >= 0 or x.place < 0 or x.place == best or x.owner != ["l", x.place]: continue
		if w.places[x.place].kind != "hardware" or not w.is_open(x.place): continue
		if best < 0 or w.map.apart(w.places[x.place].front, at) < w.map.apart(w.places[best].front, at): best = x.place
	return best


## During a shift: whoever is at the bank signs for the work, and a mender goes to do it.
func duty(p) -> bool:
	if w.city < CITY_KEEPS and p.job >= 0 and w.places[p.job].kind == "bank" and w.map.place_of(p.pos) == p.job: _lend_city(p)
	if w.fallen.is_empty() or p.job < 0: return false
	if w.places[p.job].kind == "bank" and w.map.place_of(p.pos) == p.job:
		_sign(p)
		_borrow(p)
	if w.places[p.job].kind != "workshop" or w.goods.shift_left(p) < SPELL * HOUR: return false
	return _work(p)


## The owner of a shop goes to the bank for a loan. Anybody without a job is paid by the day, and so is anybody short of money on their day off.
func chores(p) -> bool:
	if not p.bricks.is_empty():
		for it in w.fallen:
			if it.ev == p.bricks.at:
				w.go(p, "bring_bricks", w.collapse._beside(w.places[it.place].front, it), 20 * MIN, {"at": it.ev})
				return true
		p.bricks = {}
	if w.items.any(func(x): return x.holder == p.id and x.has("dug")):
		w.go(p, "put_away", w.map.floor_tile(p.home, false, w.rng), MIN)
		return true
	for it in w.fallen:
		if it.state == "building" and p.id not in it.fetched and w.items.any(func(x): return _lies(x, it, p.id)):
			it.fetched.append(p.id)
			w.go(p, "fetch_things", w.collapse._beside(w.places[it.place].front, it), 10 * MIN, {"at": it.ev})
			return true
		if it.state == "building" and it.signed >= 0 and _fetches(p, it) and p.car >= 0 and w.cars[p.car].state == "fine" and it.got + _coming(it) < it.need and w.day() > it.get("trip", -9) + 1 and w.visitors.bricks > 0 and _can_pay(it, 640) and not _on_sale():
			if w.guests.day_out(p, true):          # somebody has to fetch the bricks
				it.trip = w.day()
				return true
		if it.boss != p.id or it.signed >= 0 or it.get("tried", -1) == w.day() or w.day() < it.get("refused", -9) + 7 or w.tick - it.t < 12 * HOUR or not it.trapped.is_empty() or not w.is_open(it.bank) or w.hour() > 16.5: continue
		it.tried = w.day()
		w.go(p, "ask_rebuild", w.map.floor_tile(it.bank, false, w.rng), 20 * MIN, {"at": it.ev})
		return true
	return not w.fallen.is_empty() and not p.visitor and (p.job < 0 or p.cash < 300 and w.life.until_shift(p) > (SPELL + 1) * HOUR and p.role not in ["officer", "detective"]) and _work(p)


func _sign(p) -> void:
	for it in w.fallen:
		if it.signed >= 0 or it.city or it.boss >= 0 or w.map.lots[it.place].kind not in ["home", "flats"] or it.bank != p.job or w.tick - it.t < 12 * HOUR or not it.trapped.is_empty() or w.places[it.bank].cash < 2 * RESERVE: continue
		_signed(it, [p.id])


## What it will still cost, as far as anybody can tell.
func _to_come(it: Dictionary) -> int:
	var walls := _tiles(it, func(t): return t == w.map.WALL)
	var need: int = it.need if it.state == "building" else maxi(1, ceili(walls * (1.0 - AGAIN)))
	var missing: int = need - it.got if it.state == "building" else need
	return int((maxf(it.left, 0.0) + walls * BUILD * missing / need) * RATE) + missing * int(w.walls.NEEDS.wall[1])


## A bank that is running out while it builds asks another bank, if there is one with money to spare. It pays that back every week.
func _borrow(p) -> void:
	var bank = w.places[p.job]
	if bank.cash >= 2 * RESERVE or p.role == "bank guard": return
	for it in w.fallen:
		if it.signed < 0 or it.city or it.bank != bank.id: continue
		var other = null
		for l in w.places:
			if l.kind == "bank" and l.id != bank.id and l.cash >= 5 * RESERVE and l.loan.is_empty() and (bank.loan.is_empty() or bank.loan.to == l.id) and not w.staff_in(l.id).is_empty() and (other == null or l.cash > other.cash): other = l
		var them: Array = w.staff_in(other.id).filter(func(id): return w.people[id].role != "bank guard") if other != null else []
		if them.is_empty(): return
		var amt: int = mini(_to_come(it), other.cash / 2)
		if amt < 500: return
		var lent: int = w.pay(["l", other.id], ["l", bank.id], amt)
		amt += bank.loan.get("left", 0)          # one debt, if it is not the first time
		bank.loan = {"to": other.id, "left": amt, "rate": maxi(100, amt / 10), "ev": -1}.merged({"then": bank.loan.then} if bank.loan.has("then") else {})
		bank.loan.ev = w.event("bank_borrows", [p.id, them[0]], bank.id, [it.signed], {"from": other.id, "amt": lent, "place": it.place})
		return


## Building something up again has emptied the city's budget: a bank that can spare it lends the city enough for a week.
func _lend_city(p) -> void:
	var bank = w.places[p.job]
	if p.role == "bank guard" or bank.cash < 4 * RESERVE or not w.city_owes.is_empty() and w.city_owes.to != bank.id: return
	var why := -1
	for i in range(w.events.size() - 1, -1, -1):
		var e: Dictionary = w.events[i]
		if e.t < w.tick - 30 * w.DAY: break
		if e.kind == "signs_for" and e.d.city:
			why = i
			break
	if why < 0: return
	var amt: int = w.pay(["l", bank.id], ["c", 0], mini(5 * CITY_KEEPS, (bank.cash - 2 * RESERVE) / 2))
	var left: int = amt + w.city_owes.get("left", 0)
	w.city_owes = {"to": bank.id, "left": left, "rate": maxi(100, left / 20), "ev": w.event("city_borrows", [p.id], bank.id, [why], {"amt": amt})}


func _signed(it: Dictionary, who: Array) -> void:
	it.left = _tiles(it, func(t): return t not in [w.map.WALL, w.map.WINDOW]) * CLEAR
	it.signed = w.event("signs_for", who, it.place if it.city else it.bank, [it.ev], {"city": it.city, "place": it.place, "hours": ceili(it.left), "loan": who.size() > 1})


func _tiles(it: Dictionary, which: Callable) -> int:
	return it.was.filter(func(t): return which.call(t[2])).size()


func _work(p) -> bool:
	var it := _site(p)
	if it.is_empty(): return false
	if it.state == "building" and it.got < it.need and _bricks_for_sale(it):
		w.go(p, "buy_bricks", w.map.floor_tile(_store(it), false, w.rng), 10 * MIN, {"at": it.ev})
	else:
		w.go(p, "build" if it.state == "building" else "clear", w.collapse._beside(w.habits.fight.flying._street_by(w.places[it.place].front), it), SPELL * HOUR, {"at": it.ev})
	return true


func finish(p, a: Dictionary) -> bool:
	if a.k == "sign_off":
		for it in w.fallen:
			if it.ev == a.at and it.signed < 0 and w.map.apart(p.pos, w.places[it.place].front) < 14.0: _signed(it, [p.id])
		return true
	if a.k not in ["clear", "build", "buy_bricks", "ask_rebuild", "bring_bricks", "fetch_things", "put_away"]: return false
	if a.k == "bring_bricks":
		if not p.bricks.is_empty(): _brings(p)
		return true
	if a.k == "put_away":
		if w.map.place_of(p.pos) == p.home:
			for x in w.items:
				if x.holder == p.id and x.has("dug"):
					w.give(x, -1, p.home)
					x.erase("dug")
		return true
	if a.k == "fetch_things":
		for it in w.fallen:
			if it.ev != a.at: continue
			var mine: Array = w.items.filter(func(x): return _lies(x, it, p.id))
			for x in mine:
				w.give(x, p.id, -1)
				x.dug = true
			if not mine.is_empty(): w.event("fetches_things", [p.id], it.place, [it.cleared], {"n": mine.size(), "broken": mine.filter(func(x): return x.kind.begins_with("broken ")).size()})
			w.go(p, "put_away", w.map.floor_tile(p.home, false, w.rng), MIN)
		return true
	if a.k == "ask_rebuild":
		for it in w.fallen:
			if it.ev != a.at or it.signed >= 0 or w.map.place_of(p.pos) != it.bank: continue
			var staff: Array = w.staff_in(it.bank).filter(func(id): return w.people[id].role != "bank guard" and id != p.id)
			if staff.is_empty(): continue
			if w.places[it.bank].cash >= 3 * RESERVE: _signed(it, [p.id, staff[0]])
			else:
				it.refused = w.day()           # they come back in a week
				w.event("bank_wont_build", [p.id, staff[0]], it.bank, [it.ev, w.places[it.bank].loss_ev], {"place": it.place})
		return true
	for it in w.fallen:
		if it.ev == a.at:
			if a.k == "buy_bricks": _buy(p, it)
			else: _worked(p, it)
			break
	return true


func _buy(p, it: Dictionary) -> void:
	var shop: int = w.map.place_of(p.pos)
	if it.got >= it.need or shop < 0 or w.staff_in(shop).is_empty() or not _can_pay(it): return
	var x: Dictionary = w.off_shelf(shop, ["bricks"])
	if x.is_empty(): return
	var price: int = w.walls.NEEDS.wall[1]
	it.cost += w.pay(_payer(it), ["l", shop], price)
	x.owner = ["l", it.place]
	x.kind = "fitted bricks"
	_loads(it, 1)
	w.give(x, -1, it.place, w.event("buys_bricks", [p.id, w.staff_in(shop)[0]], shop, [it.signed], {"place": it.place, "amt": price, "got": it.got, "need": it.need}))


func _loads(it: Dictionary, n: int) -> void:
	it.got += n
	it.left += _tiles(it, func(t): return t == w.map.WALL) * BUILD * n / it.need


## Somebody with a car is in the next town, and the store here has sold its last bricks: they bring some, and the bank pays for them there.
func shop_over_there(p) -> Dictionary:
	if p.car < 0 or w.visitors.bricks <= 0: return {}
	for it in w.fallen:
		if it.state != "building" or it.got >= it.need or not _can_pay(it, 640): continue
		if _on_sale(): continue
		if not _fetches(p, it) and not (p.job >= 0 and w.places[p.job].kind in ["bank", "hardware", "workshop"]): continue
		var n: int = mini(mini(2, it.need - it.got - _coming(it)), w.visitors.bricks)
		if n <= 0: continue
		w.visitors.bricks -= n
		it.cost += w.pay(_payer(it), ["t", 0], n * w.walls.NEEDS.wall[1])
		return {"at": it.ev, "n": n, "wage": DRIVE if p.job < 0 and it.boss != p.id else 0}
	return {}


## Whoever wants it built again, or needs the money.
func _fetches(p, it: Dictionary) -> bool: return it.boss == p.id or p.job < 0 and not p.visitor or it.lived.any(func(x): return x[0] == p.id)


## Loads that somebody is on the way with.
func _coming(it: Dictionary) -> int:
	var n := 0
	for p in w.people:
		if p.status == "dead": continue
		var load: Dictionary = p.bricks if not p.bricks.is_empty() else w.visitors.out.get(p.id, {}).get("bricks", {})
		if load.get("at", -1) == it.ev: n += load.n
	return n


func _brings(p) -> void:
	var load: Dictionary = p.bricks
	p.bricks = {}
	for it in w.fallen:
		if it.ev != load.at: continue
		_loads(it, load.n)
		var wage: int = w.pay(_payer(it), ["p", p.id], load.get("wage", 0)) if load.get("wage", 0) > 0 else 0
		it.cost += wage
		w.event("brings_bricks", [p.id], -1, [it.cleared], {"wage": wage, "place": it.place, "n": load.n, "town": w.outside.town, "amt": load.n * w.walls.NEEDS.wall[1]})


func _worked(p, it: Dictionary) -> void:
	if w.map.apart(p.pos, w.places[it.place].front) > 8.0 or it.left <= 0.0: return
	p.energy = maxf(0.0, p.energy - 8.0)
	it.left -= SPELL
	if p.job >= 0 and w.places[p.job].kind == "workshop" and w.life.shift_at(p, w.tick):
		p.worked += SPELL * HOUR
		it.cost += w.pay(_payer(it), ["l", p.job], RATE * SPELL)
	else: it.cost += w.pay(_payer(it), ["p", p.id], WAGE * SPELL)
	if it.left > 0.0: return
	if it.state == "heap": _cleared(p, it)
	elif it.got >= it.need: _stands(p, it)


## Something of theirs, dug out and laid beside the site.
func _lies(x: Dictionary, it: Dictionary, who: int) -> bool:
	return x.place in it.places and x.holder < 0 and x.owner[0] == "p" and x.owner[1] == who and not x.kind.begins_with("fitted") and not x.kind.begins_with("paid-for")


func _cleared(p, it: Dictionary) -> void:
	var found := 0
	var broken := 0
	var cash := 0
	for x in w.items:                    # what lay under it
		if x.place not in it.places or x.holder >= 0 or x.kind.begins_with("fitted") or x.kind.begins_with("paid-for"): continue
		if x.cash > 0:
			cash += w.pay(["i", x.id], ["c", 0], x.cash)      # nobody can say whose it is, so the city keeps it
			continue
		if x.owner[0] != "p" or w.people[x.owner[1]].status == "dead" or w.people[x.owner[1]].visitor: continue
		found += 1
		if not x.kind.begins_with("broken ") and x.kind in w.Setup.GOODS.hardware + w.Setup.GOODS.pawnshop and w.rng.randf() < 0.5:
			x.kind = "broken " + x.kind
			broken += 1
	it.state = "building"
	it.lent = it.cost              # what the city has put into a bank by now
	it.fetched = []
	it.need = maxi(1, ceili(_tiles(it, func(t): return t == w.map.WALL) * (1.0 - AGAIN)))
	it.left = 0.0
	it.cleared = w.event("site_cleared", [p.id], it.place, [it.signed, it.ev], {"found": found, "broken": broken, "cash": cash, "vault": w.places[it.place].cash if w.places[it.place].kind == "bank" else 0, "days": (w.tick - it.t) / w.DAY})


func _stands(p, it: Dictionary) -> void:
	w.map.raise_again(it.place, it.was)
	w.fallen.erase(it)
	var ev: int = w.event("rebuilt", [p.id], it.place, [it.cleared, it.ev], {"cost": it.cost, "days": (w.tick - it.t) / w.DAY})
	for x in it.lived:
		var q = w.people[x[0]]
		if q.status == "dead" or q.home == x[1]: continue
		q.home = x[1]
		if q.status == "free": w.event("moves_back", [q.id], x[1], [ev])
	for x in it.worked:                  # those who worked there and have found nothing else
		var q = w.people[x[0]]
		if q.status != "free" or q.job >= 0 or x[1] < 0 or w.people.any(func(o): return o.slot == x[1]): continue
		w.Setup.take_job(w, q, x[1])
		w.event("back_to_work", [q.id], w.slots[x[1]].place, [ev, q.lost_job_ev], {"role": q.role})
		q.lost_job_ev = -1
	if w.places[it.place].kind == "bank":          # the city had it cleared, and gets that back. What people owe the bank can be paid again
		var owes := {"to": -1, "left": it.lent, "rate": maxi(40, it.lent / 8), "ev": it.signed}
		if w.places[it.place].loan.is_empty(): w.places[it.place].loan = owes
		else: w.places[it.place].loan["then"] = owes           # after what it still owes another bank
		for debt in w.debts:
			if debt.open and debt.to == ["l", it.place]: debt.due = maxi(debt.due, w.day() + 3)
	if it.boss >= 0: w.places[it.place].loan = {"to": it.bank, "left": it.cost, "rate": maxi(40, it.cost / 20), "ev": it.signed}
	w.court.built(it, p, ev)
	if w.places[it.place].kind == "police": w.police.cells_open(it.place)
	w.wake = 0
