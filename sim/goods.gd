extends RefCounted
## Where food and goods come from. Every meal is grown in a bed that somebody watered, carried by somebody, and paid for.
## Every household thing wears out in use, and is mended by somebody and sold again. Nothing here appears by itself.
##   bed -> greenhouse -> driver -> shop -> pantry or plate
##   shelf -> home -> worn out -> handed in -> driver -> workshop -> driver -> shelf

const MIN := 12
const HOUR := 720
const DAY := 17280
const BEDS := 48
const RIPE := 5              # days of water a crop needs
const YIELD := 10            # meals from one bed
const HOLD := 260            # a full store: ripe beds wait
const BEDS_A_ROUND := 2      # beds one person sees to in twenty minutes
const WANT := {"grocery": 130, "diner": 45, "bar": 40, "police": 12}     # meals each keeps in
const START := {"greenhouse": 90, "grocery": 110, "diner": 35, "bar": 35, "police": 10}
const FOOD_PRICE := 4        # what a shop pays for a meal's worth
const CART := 45             # meals one person can move at once
const USES := 50             # evenings a household thing lasts
const MEND := {"car battery": 180, "boiler valve": 120, "copper pipe": 60}       # minutes on the bench; anything else takes 90
const TRADE := {"car battery": 260, "boiler valve": 220, "copper pipe": 150}      # what a shop pays for a mended one; anything else 40

var w


func _init(world) -> void:
	w = world


func open_up() -> void:
	for l in w.places:
		l.food = START.get(l.kind, 0)
		if l.kind == "greenhouse":
			for i in BEDS * big(): l.beds.append([w.rng.randi_range(0, RIPE), -1])      # [days watered, the last day]
	for l in w.places: w.food.start += l.food + l.pantry


## A district with towers holds three times the people, and its greenhouse is run to match.
func big() -> int:
	return 3 if w.map.size in ["downtown", "metro"] else 1


func eat(n: int) -> void:
	w.food.eaten += n


## Every meal grown is in a store, in a pantry, on a cart, eaten or spoiled.
func missing() -> int:
	var t: int = w.food.start + w.food.grown - w.food.eaten - w.food.spoiled
	for l in w.places: t -= l.food + l.pantry
	for p in w.people: t -= p.load.get("food", 0)
	return t


# ---- work at the greenhouse and the bench

func worked(p) -> void:
	var l = w.places[p.job]
	if l.kind == "greenhouse":
		for i in BEDS_A_ROUND: _tend(l)
	elif l.kind == "workshop":
		_mend(l)


func _tend(l) -> void:
	var dry := -1
	for i in l.beds.size():
		var b: Array = l.beds[i]
		if b[0] >= RIPE:
			if l.food < HOLD * big():
				l.food += YIELD
				w.food.grown += YIELD
				l.beds[i] = [0, w.day()]
				return
		elif b[1] < w.day() and (dry < 0 or b[1] < l.beds[dry][1]):
			dry = i
	if dry >= 0:
		l.beds[dry] = [l.beds[dry][0] + 1, w.day()]


func _mend(l) -> void:
	for it in w.items:
		if it.place == l.id and it.kind.begins_with("broken "):
			it.mend = it.get("mend", 0) + 20
			var good: String = it.kind.trim_prefix("broken ")
			if it.mend >= MEND.get(good, 90):
				it.kind = good
				it.mend = 0
				it.used = 0
			return


func midnight() -> void:
	for l in w.places:
		if l.kind != "greenhouse": continue
		var lost := 0
		for i in l.beds.size():
			if l.beds[i][0] > 0 and l.beds[i][0] < RIPE and l.beds[i][1] >= 0 and w.day() - l.beds[i][1] > 3:       # three dry days
				l.beds[i] = [0, l.beds[i][1]]
				lost += 1
		if lost > 0:
			w.event("crop_lost", [], l.id, [_gap(l)], {"beds": lost, "meals": lost * YIELD})
	for p in w.people:
		if not p.load.is_empty() and (p.status != "free" or p.job != p.load.home):
			w.food.spoiled += p.load.food
			p.load = {}


## Why a workplace is short of hands, if it is.
func _gap(l) -> int:
	for p in w.people:
		if p.job == l.id and p.status != "free": return p.arrest_ev
	for i in w.slots.size():
		if w.slots[i].place == l.id and not w.people.any(func(p): return p.slot == i): return w.slots[i].get("ev", -1)
	return -1


# ---- carrying

## What a carrier does next, or false if there is nothing to move.
func carry(p) -> bool:
	if not p.load.is_empty():
		_haul(p)
		return true
	var l = w.places[p.job]
	if l.kind != "greenhouse" or shift_left(p) < HOUR:
		return false
	if p.role != "carrier" and w.people.any(func(q): return q.job == l.id and q.role == "carrier" and q.status == "free" and w.life.shift_at(q, w.tick)):
		return false
	var best := -1
	var need := 0.65
	var far := false             # their own shops first, then any that another greenhouse has let run low
	if l.food >= 10:
		for x in w.places:
			if _want(x) <= 0: continue
			var has: float = float(x.food) / _want(x)
			if has >= 0.65 or x.cash < 10 * FOOD_PRICE and not _cells(x) or not _somebody(x) or w.people.any(func(q): return q.load.get("to", -1) == x.id and q.load.get("food", 0) > 0): continue
			var other: bool = w.nearest("greenhouse", x.front) != l.id
			if other and has >= 0.4: continue
			if best < 0 or far and not other or far == other and (has < need if not other else w.map.apart(x.front, l.front) < w.map.apart(w.places[best].front, l.front)):
				best = x.id
				need = has
				far = other
	if best >= 0:
		_fetch(p, l.id, best)
		return true
	for x in w.places:           # then things: mended ones out, worn ones in
		if x.kind == "workshop" and w.nearest("greenhouse", x.front) == l.id and _somebody(x):
			for shop in w.places:
				if shop.kind in ["hardware", "pawnshop"] and w.nearest("workshop", shop.front) == x.id and _somebody(shop):
					if not _pieces(x, shop).is_empty():
						_fetch(p, x.id, shop.id)
						return true
					if not _pieces(shop, x).is_empty():
						_fetch(p, shop.id, x.id)
						return true
	return false


## What it costs to fill the shelves again. Whoever runs a shop puts this aside before wages,
## because a shop with nothing to sell cannot pay anybody next week either.
func to_restock(l) -> int:
	return maxi(0, WANT.get(l.kind, 0) - l.food) * FOOD_PRICE if l.kind != "police" else 0


func shift_left(p) -> int:
	return w.life.shift_ends(p) - w.tick


## A station, or whatever the police use for one: the city buys what the prisoners eat.
func _cells(l) -> bool: return l.kind == "police" and not w.collapse.is_down(l.id) or not w.fallen.is_empty() and not WANT.has(l.kind) and w.police.desk(l.front) == l.id


func _want(l) -> int: return 0 if w.collapse.is_down(l.id) else WANT.police if _cells(l) else WANT.get(l.kind, 0)


func _somebody(l) -> bool:
	return not w.staff_in(l.id).is_empty() or _cells(l)


## What should move from one place to the other.
func _pieces(from, to) -> Array:
	var out := []
	for it in w.items:
		if it.place != from.id or it.holder >= 0 or it.owner[0] != "l" or it.owner[1] != from.id: continue
		if it.kind.begins_with("paid-for ") or it.kind.begins_with("fitted "): continue       # part of the building, or about to be
		var worn: bool = it.kind.begins_with("broken ")
		if worn if to.kind == "workshop" else (not worn and to.kind == shop_for(it.kind)): out.append(it)
	return out


func shop_for(kind: String) -> String:
	return "pawnshop" if kind.trim_prefix("broken ") in w.Setup.GOODS.pawnshop else "hardware"


func _fetch(p, from: int, to: int) -> void:
	w.go(p, "load", w.map.floor_tile(from, false, w.rng), 8 * MIN, {"from": from, "to": to, "began": w.tick})


func _haul(p) -> void:
	w.go(p, "haul", w.map.floor_tile(p.load.to, false, w.rng), 5 * MIN, {"began": w.tick})


func finish(p, a: Dictionary) -> bool:
	match a.k:
		"load": _load(p, a)
		"haul": _drop_off(p)
		"hand_in": _hand_in(p, a)
		_: return false
	if a.has("began") and p.job >= 0: p.worked += w.tick - a.began
	return true


func _load(p, a: Dictionary) -> void:
	var from = w.places[a.from]
	if p.job < 0 or w.map.place_of(p.pos) != a.from: return
	var food := 0
	var things := []
	if from.kind == "greenhouse":
		food = mini(CART, mini(from.food, _want(w.places[a.to]) - w.places[a.to].food))
		if food <= 0: return
		from.food -= food
	else:
		for it in _pieces(from, w.places[a.to]).slice(0, 5):
			w.give(it, p.id, -1)
			things.append(it.id)
		if things.is_empty(): return
	p.load = {"food": food, "things": things, "from": a.from, "to": a.to, "home": p.job}
	_haul(p)


func _drop_off(p) -> void:
	if p.load.is_empty() or w.map.place_of(p.pos) != p.load.to: return
	var to = w.places[p.load.to]
	var back: bool = p.load.to == p.load.from
	if not back and not _somebody(to):
		_take_back(p)
		return
	if p.load.food > 0:
		var purse: Array = ["c", 0] if _cells(to) else ["l", to.id]
		var n: int = p.load.food if back else mini(p.load.food, w.balance(purse) / FOOD_PRICE)
		if not back: w.pay(purse, ["l", p.load.home], n * FOOD_PRICE)
		to.food += n
		p.load.food -= n
	for id in p.load.things.duplicate():
		var it: Dictionary = w.items[id]
		var from := ["l", p.load.from]
		var cost: int = 0 if back else (8 if to.kind == "workshop" else TRADE.get(it.kind, 40))
		if to.cash < cost: continue
		w.pay(["l", to.id], from, cost)
		it.owner = ["l", to.id]
		w.give(it, -1, to.id)
		p.load.things.erase(id)
		if not back: w.pay(["l", to.id if to.kind == "workshop" else p.load.from], ["l", p.load.home], 6)      # the workshop pays for the carrying
	if p.load.food > 0 or not p.load.things.is_empty(): _take_back(p)
	else: p.load = {}


func _take_back(p) -> void:
	p.load.to = p.load.from
	_haul(p)


# ---- at home

## An evening with something of one's own. In the end it wears out.
func use(p) -> void:
	for it in w.items:
		if it.place == p.home and it.owner[0] == "p" and it.owner[1] == p.id and (it.kind in w.Setup.GOODS.hardware or it.kind in w.Setup.GOODS.pawnshop):
			it.used = it.get("used", 0) + 1
			p.fun = minf(100.0, p.fun + 6.0)
			if it.used >= USES:
				it.history.append(w.event("worn_out", [p.id], p.home, [], {"what": it.kind}))
				it.kind = "broken " + it.kind
			return


## Take a worn thing back to a shop that will give a few dollars for it.
func hand_in(p) -> bool:
	if w.map.place_of(p.pos) != p.home: return false
	for it in w.items:
		if it.place == p.home and it.holder < 0 and it.owner[0] == "p" and it.owner[1] == p.id and it.kind.begins_with("broken "):
			var shop: int = w.nearest(shop_for(it.kind), p.pos)
			if shop == p.job or not w.is_open(shop) or w.places[shop].close - w.hour() < 0.5: continue
			w.give(it, p.id, -1)
			w.go(p, "hand_in", w.map.floor_tile(shop, false, w.rng), 5 * MIN, {"item": it.id})
			return true
	return false


func _hand_in(p, a: Dictionary) -> void:
	var it: Dictionary = w.items[a.item]
	if it.holder != p.id: return
	var shop: int = w.map.place_of(p.pos)
	if shop < 0 or w.staff_in(shop).is_empty():
		w.give(it, -1, p.home)
		return
	w.pay(["l", shop], ["p", p.id], 5)
	it.owner = ["l", shop]
	w.give(it, -1, shop)


## A customer found the shelves bare.
func bare(p, place: int) -> void:
	var l = w.places[place]
	if w.day() < l.bare_day: return
	l.bare_day = w.day() + 4
	var house: int = w.nearest("greenhouse", l.front)
	w.event("sold_out", [p.id], place, [_gap(w.places[house]) if house >= 0 else -1], {})
