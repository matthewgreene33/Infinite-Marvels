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
const RESERVE := 1500         # the bank does not go below this for a building
const HANDS := 6

var w


func _init(world) -> void:
	w = world


## The building has just come down.
func fell(it: Dictionary) -> void:
	it.lived = []
	it.bank = w.nearest("bank", w.places[it.place].front)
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
	w.court.fell(it)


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


# ---- work

func _site(p) -> Dictionary:
	if w.hour() < 7.0 or w.hour() > 17.0 or w.sky.kind == "storm" or p.energy < 30.0 or p.hunger > 60.0 or p.injury > 15.0 or p.age > 68 or p.plan >= 0: return {}
	for it in w.fallen:
		if it.signed < 0 or w.above.dreads(p, it.place) or w.places[it.bank].cash < RESERVE: continue
		if it.left <= 0.0 and not _bricks_for_sale(it): continue
		if w.people.filter(func(q): return q.act.get("k", "") in ["clear", "build", "buy_bricks"] and q.act.at == it.ev).size() < HANDS: return it
	return {}


func _bricks_for_sale(it: Dictionary) -> bool:
	var shop: int = w.nearest("hardware", w.places[it.place].front)
	return w.is_open(shop) and w.items.any(func(x): return x.place == shop and x.holder < 0 and x.kind == "bricks" and x.owner == ["l", shop])


## During a shift: whoever is at the bank signs for the work, and a mender goes to do it.
func duty(p) -> bool:
	if w.fallen.is_empty() or p.job < 0: return false
	if w.places[p.job].kind == "bank" and w.map.place_of(p.pos) == p.job: _sign(p)
	if w.places[p.job].kind != "workshop" or w.goods.shift_left(p) < SPELL * HOUR: return false
	return _work(p)


## Paid by the day: anybody without a job.
func chores(p) -> bool:
	return not w.fallen.is_empty() and p.job < 0 and not p.visitor and _work(p)


func _sign(p) -> void:
	for it in w.fallen:
		if it.signed >= 0 or it.bank != p.job or w.tick - it.t < 12 * HOUR or not it.trapped.is_empty() or w.places[it.bank].cash < 2 * RESERVE: continue
		it.left = _tiles(it, func(t): return t not in [w.map.WALL, w.map.WINDOW]) * CLEAR
		it.signed = w.event("signs_for", [p.id], it.bank, [it.ev], {"place": it.place, "hours": ceili(it.left)})


func _tiles(it: Dictionary, which: Callable) -> int:
	return it.was.filter(func(t): return which.call(t[2])).size()


func _work(p) -> bool:
	var it := _site(p)
	if it.is_empty(): return false
	if it.state == "building" and it.got < it.need and _bricks_for_sale(it):
		w.go(p, "buy_bricks", w.map.floor_tile(w.nearest("hardware", w.places[it.place].front), false, w.rng), 10 * MIN, {"at": it.ev})
	else:
		w.go(p, "build" if it.state == "building" else "clear", w.collapse._beside(w.habits.fight.flying._street_by(w.places[it.place].front), it), SPELL * HOUR, {"at": it.ev})
	return true


func finish(p, a: Dictionary) -> bool:
	if a.k not in ["clear", "build", "buy_bricks"]: return false
	for it in w.fallen:
		if it.ev == a.at:
			if a.k == "buy_bricks": _buy(p, it)
			else: _worked(p, it)
			break
	return true


func _buy(p, it: Dictionary) -> void:
	var shop: int = w.map.place_of(p.pos)
	if it.got >= it.need or shop < 0 or w.staff_in(shop).is_empty() or w.places[it.bank].cash < RESERVE: return
	var x: Dictionary = w.off_shelf(shop, ["bricks"])
	if x.is_empty(): return
	var price: int = w.walls.NEEDS.wall[1]
	it.cost += w.pay(["l", it.bank], ["l", shop], price)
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
		if it.state != "building" or it.got >= it.need or w.places[it.bank].cash < RESERVE + 640: continue
		if w.items.any(func(x): return x.kind == "bricks" and x.place >= 0 and w.places[x.place].kind == "hardware"): continue
		if not (p.job >= 0 and w.places[p.job].kind in ["bank", "hardware", "workshop"] or it.lived.any(func(x): return x[0] == p.id)): continue
		var n: int = mini(mini(2, it.need - it.got - it.get("coming", 0)), w.visitors.bricks)
		if n <= 0: continue
		w.visitors.bricks -= n
		it.coming = it.get("coming", 0) + n
		it.cost += w.pay(["l", it.bank], ["t", 0], n * w.walls.NEEDS.wall[1])
		return {"at": it.ev, "n": n}
	return {}


func brings(p, load: Dictionary) -> void:
	for it in w.fallen:
		if it.ev != load.at: continue
		it.coming -= load.n
		_loads(it, load.n)
		w.event("brings_bricks", [p.id], -1, [it.cleared], {"place": it.place, "n": load.n, "town": w.outside.town, "amt": load.n * w.walls.NEEDS.wall[1]})


func _worked(p, it: Dictionary) -> void:
	if w.map.apart(p.pos, w.places[it.place].front) > 8.0 or it.left <= 0.0: return
	p.energy = maxf(0.0, p.energy - 8.0)
	it.left -= SPELL
	if p.job >= 0:
		p.worked += SPELL * HOUR
		it.cost += w.pay(["l", it.bank], ["l", p.job], RATE * SPELL)
	else: it.cost += w.pay(["l", it.bank], ["p", p.id], WAGE * SPELL)
	if it.left > 0.0: return
	if it.state == "heap": _cleared(p, it)
	elif it.got >= it.need: _stands(p, it)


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
		x.place = w.people[x.owner[1]].home
	it.state = "building"
	it.need = maxi(1, ceili(_tiles(it, func(t): return t == w.map.WALL) * (1.0 - AGAIN)))
	it.left = 0.0
	it.cleared = w.event("site_cleared", [p.id], it.place, [it.signed, it.ev], {"found": found, "broken": broken, "cash": cash, "days": (w.tick - it.t) / w.DAY})


func _stands(p, it: Dictionary) -> void:
	w.map.raise_again(it.place, it.was)
	w.fallen.erase(it)
	var ev: int = w.event("rebuilt", [p.id], it.place, [it.cleared, it.ev], {"cost": it.cost, "days": (w.tick - it.t) / w.DAY})
	for x in it.lived:
		var q = w.people[x[0]]
		if q.status == "dead" or q.home == x[1]: continue
		q.home = x[1]
		if q.status == "free": w.event("moves_back", [q.id], x[1], [ev])
	w.court.built(it, p, ev)
	w.wake = 0
