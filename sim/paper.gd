extends RefCounted
## The newspaper. It prints what its reporters saw or were told, and nothing else, so it can be wrong.
##   a reporter hears of something, from their own eyes or from an officer at the station -> asks the people who were there -> writes it up
##   (whoever is named is asked as well, and can own up, deny it or blame somebody else)
##   -> the printer runs the press on the paper there is -> the seller takes copies to the shops -> people buy one and read it
## w.press: {leads, stories, editions}. The paper beside each press is on the place itself: sheets.
##   lead    {ev, paper, by, from (who told them, or -1), told (event), asked [], said [[who, names or -1, event]], denied [], step open / written / dropped, day}
##   story   {ev, paper, by, names (or -1), n (how many told them), wrote (event), out (edition or -1)}
##   edition {paper, stories [], ads [places], n, sold, printed (event), day}
## On a shop: papers {ed, n, got}, with got the number it bought.

const MIN := 12
const HOUR := 720
const STILL := 40             # what they pay for a picture of it
const NEWS := ["collapse", "rebuilt", "holdup", "loot", "found_body", "death", "car_thrown", "outside_came", "lab_accident", "arrest", "fight"]
## What people behind a counter tell a reporter about their own place.
const SMALL := ["sold_out", "laid_off", "hired", "crop_lost", "vault_short", "short_pay"]
const CALLS := 4              # shops a reporter looks in on in one day
const DAYS := 3               # older than this is not news
const PRICE := 4
const TRADE := 3              # what a shop pays for a copy
const AD := 45
const NOTICE := 60          # the city pays this for asking witnesses to come forward
const RUN := [24, 160]         # copies in one printing, at least and at most
const SHEETS := 1200          # what lies beside the press on the first day. Nobody makes paper here: more has to be fetched from the next town
const REAMS := 1500            # sheets in one trip
const REAMS_COST := 90

var w


func _init(world) -> void:
	w = world


static func empty() -> Dictionary: return {"leads": [], "stories": [], "editions": []}


func open_up() -> void:
	for l in w.places:
		if l.kind == "newspaper": l.sheets = SHEETS


## During a shift. True if they went to do something other than wait at a desk.
func duty(p) -> bool:
	if p.job < 0 or w.places[p.job].kind != "newspaper": return false
	match p.role:
		"reporter": return w.sky.kind != "storm" and _report(p)
		"printer": return _press(p)
		"newspaper seller": return _round(p)
		"editor": return not _has(p.job, "newspaper seller") and _round(p) or not _has(p.job, "printer") and _press(p)       # nobody else to do it
	return false


func _has(paper: int, role: String) -> bool: return w.people.any(func(q): return q.job == paper and q.role == role and q.status == "free")


# ---- reporters

func _report(p) -> bool:
	var left: int = w.goods.shift_left(p)
	_own_eyes(p)
	var mine: Array = w.press.leads.filter(func(l): return l.by == p.id and l.step == "open")
	if left > 2 * HOUR:
		for l in mine:
			for s in l.said:             # whoever has been named may have something to say
				if s[1] < 0 or s[1] == s[0] or s[1] == p.id or s[1] in l.put or l.put.size() >= 3: continue
				var x = w.people[s[1]]
				if x.status != "free" or w.asleep(x) or w.brawl.busy(x) or w.above.dreads(p, w.map.place_of(x.pos)): continue
				l.put.append(x.id)
				w.go(p, "ask_suspect", w.look_for(p, x), 5 * MIN, {"lead": w.press.leads.find(l), "who": x.id, "ev": s[2]})
				return true
			if w.events[l.ev].kind in SMALL or l.said.size() >= 3 or l.asked.size() >= 6: continue
			for id in _witnesses(l):
				var q = w.people[id]
				if id == p.id or id in l.asked or q.status != "free" or w.asleep(q) or w.brawl.busy(q) or w.above.dreads(p, w.map.place_of(q.pos)): continue
				w.go(p, "ask_news", w.look_for(p, q), 5 * MIN, {"lead": w.press.leads.find(l), "who": id})
				return true
		if p.asked_day < w.day():
			var desk: int = w.police.desk(p.pos)
			if desk >= 0:
				p.asked_day = w.day()
				w.go(p, "ask_station", w.map.floor_tile(desk, false, w.rng), 5 * MIN)
				return true
		if p.calls.get("day", -1) < w.day(): p.calls = {"day": w.day(), "left": CALLS, "been": p.calls.get("been", {})}
		if p.calls.left > 0:
			var shops: Array = w.places.filter(func(s): return s.id != p.job and s.kind in w.life.FLOAT and s.kind != "police" and w.day() - p.calls.been.get(s.id, -9) > 1 and w.is_open(s.id) and not w.above.dreads(p, s.id))
			if not shops.is_empty():
				shops.sort_custom(func(a, b): return w.map.apart(a.front, p.pos) < w.map.apart(b.front, p.pos))
				p.calls.left -= 1
				p.calls.been[shops[0].id] = w.day()
				w.go(p, "ask_shop_news", w.map.floor_tile(shops[0].id, false, w.rng), 5 * MIN)
				return true
	for l in mine:
		if l.said.is_empty() and l.from != p.id and w.day() - l.day < 2: continue        # nobody has told them anything yet
		if left < HOUR: break
		w.go(p, "write_up", desk(p), HOUR, {"lead": w.press.leads.find(l)})
		return true
	return false


## Every reporter has a desk of their own, for as long as it stands. If it is smashed they write on the counter.
func desk(p) -> Vector2i:
	var writers: Array = w.people.filter(func(q): return q.job == p.job and q.role in ["editor", "reporter"]).map(func(q): return q.id)
	var all: Array = w.brawl.Furniture.desks(w, p.job)
	var mine := writers.find(p.id)
	return all[mine].tile if mine >= 0 and mine < all.size() else w.map.floor_tile(p.job, false, w.rng)


func _fresh(kinds := NEWS) -> Array:
	var out := []
	for i in range(w.events.size() - 1, -1, -1):
		var e: Dictionary = w.events[i]
		if e.t < w.tick - DAYS * w.DAY: break
		if e.kind in kinds and not (e.kind == "fight" and e.d.hurt < 10): out.append(e)
	return out


## One story for each thing that happened: not the same crime twice, nor the same small news from one shop within a week.
func _have(paper: int, e: Dictionary) -> bool:
	var plan := _crime(e)
	return w.press.leads.any(func(l):
		var x: Dictionary = w.events[l.ev]
		if l.paper != paper: return false
		if l.ev == e.id or plan >= 0 and _crime(x) == plan: return true
		return e.place >= 0 and x.place == e.place and (absi(x.t - e.t) < HOUR or x.kind == e.kind and e.kind in SMALL and absi(x.t - e.t) < 7 * w.DAY))


func _own_eyes(p) -> void:
	for e in _fresh():
		if (p.id in e.seen or p.id in e.who) and not _have(p.job, e): _lead(p, e, p.id, e.id)


func _lead(p, e: Dictionary, from: int, told: int) -> void:
	w.press.leads.append({"ev": e.id, "paper": p.job, "by": p.id, "from": from, "told": told, "asked": [], "said": [], "put": [], "denied": [], "step": "open", "day": w.day()})


## People who were there, as far as anybody can tell: nobody knows who was under a mask. Whoever did it with their face showing is asked like the rest.
func _witnesses(l: Dictionary) -> Array:
	var e: Dictionary = w.events[l.ev]
	var masked: Array = _did(e).filter(func(id): return id in e.who and (_crime(e) >= 0 or w.people[id].hidden))
	return (e.seen + e.who).filter(func(id): return id not in masked and w.people[id].status == "free")


## Who really did it, for telling whether a witness has it right.
func _did(e: Dictionary) -> Array:
	var plan := _crime(e)
	if plan >= 0: return w.plans[plan].crew
	match e.kind:
		"collapse", "car_thrown": return [e.who[0]]
		"arrest": return [e.who[1]]
	return []


func _crime(e: Dictionary) -> int:
	if e.kind not in ["holdup", "loot"]: return -1
	for x in w.plans:
		if x.crime_ev == e.id or x.loot_ev == e.id: return x.id
	return -1


## Does this officer know of it? From being there, or because there is a case.
func _on_the_books(o, e: Dictionary) -> bool:
	if o.id in e.seen or o.id in e.who or e.kind in ["arrest"]: return true
	var plan := _crime(e)
	return plan >= 0 and w.cases.any(func(c): return c.crime == plan)


func finish(p, a: Dictionary) -> bool:
	if a.k == "stack_paper":
		if not p.reams.is_empty() and w.map.place_of(p.pos) == p.reams.to:
			w.places[p.reams.to].sheets += p.reams.n
			w.event("brings_paper", [p.id], p.reams.to, [p.reams.ev], {"town": w.outside.town, "n": p.reams.n, "amt": p.reams.amt})
			p.reams = {}
		return true
	if a.k not in ["ask_station", "ask_shop_news", "ask_news", "ask_suspect", "write_up", "print", "take_papers"]: return false
	p.worked += a.dur
	var here: int = w.map.place_of(p.pos)
	if p.job < 0 or w.places[p.job].kind != "newspaper": return true
	match a.k:
		"ask_station":
			var on: Array = w.people.filter(func(q): return q.role in ["officer", "detective"] and q.status == "free" and not w.asleep(q) and here >= 0 and here == w.police.desk(p.pos) and w.map.place_of(q.pos) == here)
			if on.is_empty(): return true
			var open: Array = w.cases.filter(func(c): return c.open and c.crime not in w.places[p.job].notices and not w.press.editions.any(func(ed): return ed.paper == p.job and c.crime in ed.notices))
			if not open.is_empty() and w.city > 2000:
				w.pay(["c", 0], ["l", p.job], NOTICE)
				w.places[p.job].notices.append(open[0].crime)
				w.event("police_notice", [on[0].id, p.id], here, [w.plans[open[0].crime].crime_ev], {"at": open[0].place, "amt": NOTICE})
			var told := []
			for e in _fresh():
				if told.size() < 3 and _on_the_books(on[0], e) and not _have(p.job, e): told.append(e)
			if told.is_empty(): return true
			var ev: int = w.event("press_hears", [p.id, on[0].id], here, told.map(func(e): return e.id), {"n": told.size()})
			for e in told:
				if not _have(p.job, e): _lead(p, e, on[0].id, ev)
		"ask_shop_news":
			var on: Array = w.staff_in(here).filter(func(id): return id != p.id and not w.asleep(w.people[id])) if here >= 0 else []
			if on.is_empty(): return true
			var told := []
			for e in _fresh(NEWS + SMALL):
				if told.size() < 2 and not _have(p.job, e) and (e.kind in SMALL and e.place == here or on[0] in e.seen and on[0] not in _did(e)): told.append(e)
			if told.is_empty(): return true
			var ev: int = w.event("press_hears", [p.id, on[0]], here, told.map(func(e): return e.id), {"n": told.size()})
			for e in told:
				if _have(p.job, e): continue
				_lead(p, e, on[0], ev)
				if e.kind in SMALL: w.press.leads[-1].said.append([on[0], -1, ev])
				else: _answer(p, w.people[on[0]], w.press.leads[-1])
		"ask_news":
			var l: Dictionary = w.press.leads[a.lead]
			var q = w.people[a.who]
			l.asked.append(q.id)
			if q.status == "free" and not w.asleep(q) and not w.brawl.busy(q) and w.reached(p, q): _answer(p, q, l)
		"ask_suspect":
			var q = w.people[a.who]
			if q.status == "free" and not w.asleep(q) and not w.brawl.busy(q) and w.reached(p, q): _suspect(p, q, w.press.leads[a.lead], a.ev)
		"write_up":
			var l: Dictionary = w.press.leads[a.lead]
			if here == p.job and l.step == "open": _write(p, l)
		"print": _print(p, here)
		"take_papers": _hand_over(p, a, here)
	return true


func _answer(p, q, l: Dictionary) -> void:
	var e: Dictionary = w.events[l.ev]
	var there: int = w.map.place_of(q.pos)
	var did := _did(e)
	if q.id in did:
		_suspect(p, q, l, -1)
		return
	var plan := _crime(e)
	var names := -1
	var why := -1
	if plan >= 0:
		for b in q.beliefs:
			if b.crime == plan and b.who >= 0 and b.sure >= 0.4 and b.get("mask", -1) < 0:
				names = b.who                  # what they believe, right or wrong
				why = b.get("rec_ev", -1)
	elif not did.is_empty() and q.id in e.seen and not w.people[did[0]].hidden and w.court._knows(q, w.people[did[0]]): names = did[0]
	var x = w.people[names] if names >= 0 else null
	if x != null and (names == p.id or q.rel.get(names, 0.0) + 40.0 * q.loyalty - 50.0 * q.honesty > 30.0):        # they know, and keep it to themselves
		w.event("tells_press", [q.id, p.id], there, [l.told, l.ev], {"how": "silent", "of": e.kind, "at": e.place})
		return
	var film := {}               # a phone held up at the time is worth something to a newspaper
	for x2 in q.films:
		if not x2.sold and not l.has("film") and w.places[p.job].cash >= STILL + 200 and (w.events[x2.ev].causes.size() > 1 and l.ev == w.events[x2.ev].causes[1] or e.kind == "fight" and e.who.slice(0, 2) == w.events[x2.ev].who.slice(1) or x2.fight in e.causes): film = x2
	l.said.append([q.id, names, w.events.size()])
	w.event("tells_press", [q.id, p.id] + ([names] if names >= 0 else []), there, [l.told, l.ev, why], {"how": "names" if names >= 0 else "saw" if q.id in e.seen else "was there", "of": e.kind, "at": e.place})
	if not film.is_empty():
		film.sold = true
		w.pay(["l", p.job], ["p", q.id], STILL)
		l.film = w.event("sells_film", [q.id, p.id], there, [film.ev, w.events.size() - 1], {"amt": STILL, "of": e.kind, "at": e.place})


## Somebody who has been named, or who did it and is asked like anybody else. What they say need not be true.
func _suspect(p, q, l: Dictionary, because: int) -> void:
	var e: Dictionary = w.events[l.ev]
	var did_it: bool = q.id in _did(e)
	var how := "denies"
	var other := -1
	if did_it and _crime(e) < 0 and q.honesty > 0.6: how = "admits"
	elif q.honesty < 0.4:
		for id in q.rel:
			if q.rel[id] < -20.0 and id != p.id and w.people[id].status != "dead" and not w.people[id].visitor and (other < 0 or q.rel[id] < q.rel[other]): other = id
		if other >= 0: how = "blames"
	if how != "admits": l.denied.append(q.id)
	if how != "denies": l.said.append([q.id, q.id if how == "admits" else other, w.events.size()])
	if because >= 0 and not did_it: q.rel[p.id] = q.rel.get(p.id, 0.0) - 8.0
	w.event("suspect_says", [q.id, p.id] + ([other] if other >= 0 else []), w.map.place_of(q.pos), [l.told, l.ev, because], {"how": how, "did_it": did_it, "named": because >= 0, "of": e.kind, "at": e.place})


## The name most of them gave goes in. One person's word is enough for this paper, unless it is about the reporter's friend or the one named denies it.
func _write(p, l: Dictionary) -> void:
	var count := {}
	for s in l.said:
		if s[1] >= 0: count[s[1]] = count.get(s[1], 0) + 1
	var e: Dictionary = w.events[l.ev]
	var names := -1
	for id in count:
		if id in l.denied and count[id] < 2: continue
		if p.rel.get(id, 0.0) < 60.0 and (names < 0 or count[id] > count[names]): names = id
	if e.kind == "arrest": names = e.who[1]
	l.step = "written"
	var did := _did(e)
	var ev: int = w.event("writes_up", [p.id] + ([names] if names >= 0 else []), p.job, [l.told] + ([l.film] if l.has("film") else []) + [l.ev], {"of": e.kind, "at": e.place, "n": l.said.size(), "right": names < 0 or names in did, "picture": l.has("film")})
	w.press.stories.append({"ev": l.ev, "paper": p.job, "by": p.id, "names": names, "n": l.said.size(), "wrote": ev, "out": -1})


# ---- the press and the round

func _press(p) -> bool:
	if w.goods.shift_left(p) < HOUR or p.role == "printer" and w.hour() < 17.0: return false
	if w.places[p.job].sheets < RUN[0] or not w.press.stories.any(func(s): return s.paper == p.job and s.out < 0) and w.places[p.job].notices.is_empty(): return false
	var at: Vector2i = w.brawl.Furniture.at_press(w, p.job)
	if at.x < 0: return false         # no press, no paper
	w.go(p, "print", at, HOUR)
	return true


func _print(p, here: int) -> void:
	if here != p.job: return
	var in_it := []
	for i in w.press.stories.size():
		var s: Dictionary = w.press.stories[i]
		if s.paper == here and s.out < 0:
			in_it.append(i)
			s.out = w.press.editions.size()
	var notices: Array = w.places[here].notices
	if in_it.is_empty() and notices.is_empty(): return
	w.places[here].notices = []
	var orders: int = _shops(p).reduce(func(t, s): return t + _order(s), 0)
	var n: int = mini(clampi(orders + 10, RUN[0], RUN[1]), w.places[here].sheets)
	w.places[here].sheets -= n
	var ads: Array = w.places[here].ads
	w.places[here].ads = []
	var ev: int = w.event("prints", [p.id], here, in_it.map(func(i): return w.press.stories[i].wrote) + notices.map(func(i): return w.plans[i].crime_ev), {"n": n, "stories": in_it.size(), "ads": ads.size(), "notices": notices.size()})
	w.press.editions.append({"paper": here, "stories": in_it, "ads": ads, "notices": notices, "n": n, "sold": 0, "printed": ev, "day": w.day()})
	w.places[here].old_papers += w.places[here].papers.get("n", 0)       # yesterday's come off the counter
	w.places[here].papers = {"ed": w.press.editions.size() - 1, "n": n}


## What a shop asks for: a few more than it sold of the last one.
func _order(l) -> int:
	if l.kind not in ["grocery", "diner", "bar"]: return 0
	return clampi(l.papers.got - l.papers.n + 2, 2, 25) if l.papers.has("got") else 8


## The newest edition goes round the shops nearby, a bundle to each. The seller asks each of them for an advertisement as well.
func _round(p) -> bool:
	var l = w.places[p.job]
	if w.map.place_of(p.pos) != p.job and p.bundle.is_empty(): return false
	if p.bundle.is_empty():
		if l.papers.is_empty() or l.papers.n < 6 or w.goods.shift_left(p) < 2 * HOUR: return false
		var out: Array = _shops(p).filter(func(s): return s.papers.get("ed", -1) != l.papers.ed)
		if out.is_empty(): return false
		p.bundle = {"ed": l.papers.ed, "n": l.papers.n, "to": out.map(func(s): return s.id)}
		l.papers.n = 0
	while not p.bundle.to.is_empty():
		var to: int = p.bundle.to.pop_front()
		if not w.is_open(to): continue
		w.go(p, "take_papers", w.map.floor_tile(to, false, w.rng), 5 * MIN, {"to": to})
		return true
	w.go(p, "take_papers", w.map.floor_tile(p.job, false, w.rng), MIN, {"to": p.job})        # what is left goes on the counter
	return true


func _shops(p) -> Array:
	var out: Array = w.places.filter(func(s): return s.kind in ["grocery", "diner", "bar", "hardware", "pawnshop"])
	out.sort_custom(func(a, b): return w.map.apart(a.front, w.places[p.job].front) < w.map.apart(b.front, w.places[p.job].front))
	return out.slice(0, 10)


func _hand_over(p, a: Dictionary, here: int) -> void:
	if here != a.to or p.bundle.is_empty(): return
	var l = w.places[here]
	if here == p.job:
		l.old_papers += p.bundle.get("old", 0)
		if l.papers.get("ed", -1) == p.bundle.ed: l.papers.n += p.bundle.n
		else: l.old_papers += p.bundle.n            # a newer one is out already
		p.bundle = {}
		return
	if w.staff_in(here).is_empty(): return
	if l.kind in ["grocery", "diner", "bar"]:
		var n: int = mini(mini(p.bundle.n, _order(l)), l.cash / 4 / TRADE)
		if n > 0:
			w.pay(["l", here], ["l", p.job], n * TRADE)
			p.bundle.n -= n
			p.bundle.old = p.bundle.get("old", 0) + l.papers.get("n", 0)        # what they did not sell goes back
			l.papers = {"ed": p.bundle.ed, "n": n, "got": n}
			w.event("papers_come", [p.id, w.staff_in(here)[0]], here, [w.press.editions[p.bundle.ed].printed], {"n": n, "amt": n * TRADE})
	if l.cash > w.life.FLOAT[l.kind] / 2 and here not in w.places[p.job].ads and w.rng.randf() < 0.6:
		w.pay(["l", here], ["l", p.job], AD)
		w.places[p.job].ads.append(here)
		w.event("takes_ad", [w.staff_in(here)[0], p.id], here, [w.press.editions[p.bundle.ed].printed], {"amt": AD})


# ---- paper for the press

## In their own time: somebody from the paper with a car fetches more from the next town.
func chores(p) -> bool:
	if not p.reams.is_empty():
		w.go(p, "stack_paper", w.map.floor_tile(p.reams.to, false, w.rng), 5 * MIN)
		return true
	return _short(p) and w.guests.day_out(p, true, "paper")


func _short(p) -> bool:
	if p.job < 0 or p.car < 0 or w.places[p.job].kind != "newspaper" or w.collapse.is_down(p.job): return false
	return w.places[p.job].sheets < 500 and w.places[p.job].cash >= REAMS_COST + 50 and w.visitors.get("sheets", 0) >= REAMS and not w.people.any(func(q): return q.status != "dead" and (q.reams.get("to", -1) == p.job or w.visitors.out.get(q.id, {}).get("for", "") == "paper" and q.job == p.job))


## Over there, with the newspaper's money. They have only so much of it too.
func shop_over_there(p) -> Dictionary:
	if p.job < 0 or w.places[p.job].kind != "newspaper" or w.visitors.sheets < REAMS or w.places[p.job].cash < REAMS_COST: return {}
	w.visitors.sheets -= REAMS
	w.pay(["l", p.job], ["t", 0], REAMS_COST)
	return {"to": p.job, "n": REAMS, "amt": REAMS_COST}


# ---- readers

## Somebody has just been served in a shop. Is there a paper on the counter they have not read?
func offered(p, here: int) -> void:
	if here < 0: return
	var l = w.places[here]
	if l.papers.is_empty() or l.papers.n <= 0 or p.read == l.papers.ed or p.cash < 40 or p.hidden or w.staff_in(here).is_empty(): return
	var ed: Dictionary = w.press.editions[l.papers.ed]
	if w.day() - ed.day > DAYS or w.rng.randf() > 0.45 + 0.4 * p.sharp: return
	w.pay(["p", p.id], ["l", here], PRICE)
	l.papers.n -= 1
	ed.sold += 1
	p.read = l.papers.ed
	if p.visitor: return
	for b in p.beliefs:                 # the police are looking for witnesses
		if b.crime in ed.notices and b.source == "saw" and not b.get("given", false) and not b.get("wants_tip", false) and p.honesty > 0.3 and p.id not in w.plans[b.crime].crew and not w.crime._protects(p, b):
			b.wants_tip = true
			b.rec_ev = w.event("answers_notice", [p.id], here, [b.get("rec_ev", b.ev), ed.printed], {"at": w.plans[b.crime].target})
	for id in ed.ads: p.ad = {"place": id, "day": w.day()}
	for i in ed.stories: _reads(p, w.press.stories[i], ed, here)


func _reads(p, s: Dictionary, ed: Dictionary, here: int) -> void:
	if s.names < 0: return
	var e: Dictionary = w.events[s.ev]
	var plan := _crime(e)
	if s.names == p.id:
		if s.by != p.id and p.rel.get(s.by, 0.0) > -90.0:
			var right: bool = p.id in _did(e)
			p.rel[s.by] = p.rel.get(s.by, 0.0) - (20.0 if right else 45.0)
			var ev: int = w.event("named_in_paper", [p.id, s.by], here, [ed.printed, s.wrote], {"right": right, "of": e.kind, "at": e.place})
			if not right or p.temper > 0.6: p.grudges.append({"who": s.by, "place": -1, "ev": ev, "heat": 0.2 + 0.4 * p.temper, "day": w.day(), "done": false})
		return
	if plan < 0:
		p.rel[s.names] = p.rel.get(s.names, 0.0) - 8.0
		return
	if p.id in w.plans[plan].crew or p.beliefs.any(func(b): return b.crime == plan and b.who == s.names): return
	var warm: float = p.rel.get(s.names, 0.0)
	var b := {"ev": s.ev, "crime": plan, "of": s.names, "who": s.names, "sure": minf(0.7, 0.35 + 0.1 * s.n) * (0.4 if warm > 60.0 else 1.0), "source": "read", "by": s.by, "near": 0, "looks": {}, "rec_ev": ed.printed}
	p.beliefs.append(b)
	if warm <= 60.0: p.rel[s.names] = warm - 12.0
	w.talk._weigh(p, b)


## An advertisement read in the last few days, for a shop of this kind that is not much further away.
func advertised(p, kind: String, near: int) -> int:
	if p.ad.is_empty() or near < 0 or w.day() - p.ad.day > 4: return near
	var l = w.places[p.ad.place]
	return l.id if l.kind == kind and w.map.apart(p.pos, l.front) < 1.5 * w.map.apart(p.pos, w.places[near].front) + 10.0 else near
