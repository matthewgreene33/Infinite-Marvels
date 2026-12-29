extends RefCounted
## The long stories: a protection racket, somebody who puts on a mask to end it, a villain who works out who that
## was, and a kidnapping to get back at them. Nothing here is scripted. Each step needs somebody to really walk
## there, see it, win the fight or pay the money, and any of them can fail.
## `w.sagas` is what has happened (saved). This file is what people do about it.

const MIN := 12
const HOUR := 720
const DAY := 17280

const KINDS := ["racket_demand", "racket_paid", "racket_refused", "racket_beats", "vows_mask", "takes_case",
	"hero_confronts", "boss_beaten", "hero_beaten", "swears_payback", "follows_home", "names_mask", "seizes",
	"locks_up", "ransom_note", "ransom_asked", "ransom_paid", "storms_in", "freed", "mask_broken", "let_go_captive",
	"busted", "tells_police", "ran_off", "comes_back", "sets_on_racket", "sets_on_ransom"]

const NAMES := ["racket_demand", "vows_mask", "seizes"]

var w


func _init(world) -> void:
	w = world


# ---- who is who

func _p(id: int):
	return w.people[id]


func _can_act(p) -> bool:
	return p.status == "free" and p.injury < 60.0 and p.energy > 6.0 and p.plan < 0 and not w.brawl.busy(p)


func _plain(p) -> bool:
	return p.status == "free" and not p.visitor and p.age >= 18 and p.role not in ["officer", "detective"]


## Whether somebody is already in the middle of one of these.
func in_saga(id: int) -> bool:
	for s in w.sagas:
		if s.step != "over" and (s.boss == id or s.hero == id or s.victim == id): return true
	return false


func _powers(id: int) -> String:
	return w.powers.state.roles.get(id, {}).get("choice", "")


## How much somebody would like to be the one everybody pays.
func _ambition(p) -> float:
	var x: float = 0.9 * p.greed + 0.5 * p.temper + 0.6 * p.nerve - 0.8 * p.honesty
	if _powers(p.id) in ["profit", "rule"]: x += 0.8
	if p.record > 0: x += 0.3
	return x


func _new_saga(boss: int) -> Dictionary:
	var s := {"id": w.sagas.size(), "boss": boss, "hero": -1, "victim": -1, "step": "racket", "since": w.day(), "next": w.tick + 2 * HOUR,
		"shops": [], "visits": 0, "paid": 0, "fight": -1, "what": "", "ev": -1, "evs": [], "hide": -1, "due": 0, "trail": [], "suspect": -1,
		"police": -1, "amt": 0, "noted": false, "over_day": -1, "tries": 0, "again": false, "kind": "racket", "taken": false}
	w.sagas.append(s)
	return s


# ---- events

func _say(s: Dictionary, kind: String, who: Array, place: int, causes: Array, d := {}) -> int:
	if causes.is_empty() and s.ev >= 0: causes = [s.ev]
	d.saga = s.id
	var ev: int = w.event(kind, who, place, causes, d)
	var at: Vector2i = _p(who[0]).pos
	w.events[ev].seen = w.who_sees(at)
	for id in who:
		if id not in w.events[ev].seen: w.events[ev].seen.append(id)
	s.ev = ev
	s.evs.append(ev)
	return ev


func _end(s: Dictionary) -> void:
	if s.victim >= 0 and _p(s.victim).status == "captive":
		_release(s)
	s.step = "over"
	s.over_day = w.day()


# ---- once a day

func midnight() -> void:
	for s in w.sagas:
		if s.step == "over":
			_comes_back(s)
			continue
		var boss = _p(s.boss)
		if boss.status in ["dead", "jailed", "away"]:
			_end(s)
		elif s.step == "racket" and w.day() > s.since + 12:
			_end(s)
		elif s.step in ["hunt", "snatch", "march"] and w.day() > s.since + 16:
			_end(s)


## Out of the cells, and they have not forgotten who was under the mask that put them there.
func _comes_back(s: Dictionary) -> void:
	if not s.has("jailed_for") or s.again or s.kind == "return": return
	var boss = _p(s.boss)
	if boss.status != "free": return
	s.again = true
	var hero = _p(s.jailed_for)
	if hero.status != "free" or w.sagas.any(func(x): return x.step != "over"): return
	var t := _new_saga(s.boss)
	t.kind = "return"
	t.hero = hero.id
	t.suspect = hero.id
	t.ev = s.ev
	_say(t, "comes_back", [boss.id, hero.id], w.map.place_of(boss.pos), [s.ev])
	# Not the same person again, if there is anybody else.
	var other = _dearest(hero, [s.boss, hero.id, s.get("had", -1)])
	if other == null:
		_pick_victim(t)
		return
	t.victim = other.id
	t.step = "snatch"
	t.next = w.tick + w.rng.randi_range(10, 30) * HOUR


## Something new starts when nothing is running, and somebody has it in them.
func _begin() -> void:
	if w.day() < 1: return
	for s in w.sagas:
		if s.step != "over" or w.day() - s.over_day < 4: return
	if not w.sagas.is_empty() and w.sagas[-1].kind == "racket" and _begin_ransom(): return
	var best = null
	var most := 1.05
	for p in w.people:
		if not _plain(p) or p.plan >= 0 or p.persona >= 0 or p.injury > 20.0 or w.sagas.any(func(s): return s.boss == p.id): continue
		var x := _ambition(p)
		if x > most:
			most = x
			best = p
	if best != null:
		var s := _new_saga(best.id)
		var had: int = -1
		for e in w.events:
			if e.kind == "has_power" and e.who[0] == best.id: had = e.id
		_say(s, "sets_on_racket", [best.id], w.map.place_of(best.pos), [had] if had >= 0 else [], {"power": had >= 0})


## Somebody short of money, with no scruple about how, takes a person somebody else would pay for.
func _begin_ransom() -> bool:
	var taker = null
	var most := 0.5
	for p in w.people:
		if not _plain(p) or p.plan >= 0 or p.persona >= 0 or p.cash > 250 or p.injury > 20.0: continue
		var x: float = p.greed + 0.5 * p.nerve - p.honesty
		if x > most:
			most = x
			taker = p
	if taker == null: return false
	var payer = null
	var rich := 250
	for p in w.people:
		if p.id == taker.id or not _plain(p) or p.home == taker.home: continue
		if p.cash + p.saved > rich and _dearest(p, [taker.id]) != null:
			rich = p.cash + p.saved
			payer = p
	if payer == null: return false
	var s := _new_saga(taker.id)
	_say(s, "sets_on_ransom", [taker.id], w.map.place_of(taker.pos), [], {"cash": taker.cash})
	s.kind = "ransom"
	s.suspect = payer.id
	s.victim = _dearest(payer, [taker.id]).id
	s.step = "snatch"
	s.next = w.tick + w.rng.randi_range(2, 20) * HOUR
	return true


func _dearest(who, not_these: Array):
	var best = null
	var most := 20.0
	for q in w.people:
		if q.id == who.id or q.id in not_these or not _plain(q) or q.persona >= 0: continue
		var x: float = who.rel.get(q.id, 0.0) + (40.0 if q.home == who.home else 0.0)
		if x > most:
			most = x
			best = q
	return best


# ---- what somebody does next

func decide(p) -> bool:
	for s in w.sagas:
		if s.step == "over": continue
		if p.id == s.boss: return _boss(p, s)
		if p.id == s.hero and _hero(p, s): return true
	if p.role == "officer" or p.role == "detective":
		for s in w.sagas:
			if s.step != "over" and s.police == p.id and _raid(p, s): return true
	return false


func _boss(p, s: Dictionary) -> bool:
	if not _can_act(p) or p.hunger > 85.0: return false
	var h: float = w.hour()
	match s.step:
		"racket":
			if w.tick < s.next or h < 10.0 or h > 21.0: return false
			var shop := _next_shop(p, s)
			if shop < 0: return false
			w.go(p, "lean_on", w.map.floor_tile(shop, false, w.rng), 3 * MIN, {"saga": s.id, "shop": shop})
			return true
		"hunt":
			# Lying in wait for the next night the mask goes out, to follow it home.
			var mask = _p(s.hero)
			if not mask.hidden or w.tick < s.next: return false
			s.next = w.tick + HOUR
			w.go(p, "tail", w.places[mask.home].front, 30 * MIN, {"saga": s.id})
			return true
		"snatch":
			if w.tick < s.next: return false
			var v = _p(s.victim)
			if v.status != "free":
				s.next = w.tick + 2 * HOUR
				return false
			w.go(p, "snatch", w.look_for(p, v), MIN, {"saga": s.id})
			return true
		"note":
			var hero = _p(s.hero if s.hero >= 0 else s.suspect)
			w.go(p, "leave_note", w.places[hero.home].front, MIN, {"saga": s.id}, 4)
			return true
		"held":
			w.go(p, "guard", _apart_from(s.hide), 30 * MIN, {"saga": s.id})
			return true
	return false


func _apart_from(place: int) -> Vector2i:
	var held: Vector2i = w.places[place].safe
	var spot: Vector2i = held
	for i in 8:
		spot = w.map.floor_tile(place, false, w.rng)
		if (spot - held).length_squared() >= 4: break
	return spot


func _hero(p, s: Dictionary) -> bool:
	if not _can_act(p) or p.persona < 0 or not w.personas[p.persona].active: return false
	var h: float = w.hour()
	if s.step == "racket" and w.tick >= s.due and (h >= 17.0 or h < 2.0) and p.injury < 25.0 and s.tries < 3:
		p.hidden = true
		w.go(p, "showdown", w.look_for(p, _p(s.boss)), MIN, {"saga": s.id}, 4)
		return true
	if s.step == "held" and s.noted and w.tick >= s.next:
		p.hidden = true
		w.go(p, "storm_in", w.places[s.hide].safe, MIN, {"saga": s.id}, 4)
		return true
	return false


func _raid(o, s: Dictionary) -> bool:
	if not _can_act(o) or not w.life.shift_at(o, w.tick): return false
	var at: Vector2i = w.places[s.hide].safe if s.step == "held" else _p(s.boss).pos
	w.go(o, "raid", at, MIN, {"saga": s.id}, 5)
	return true


func _next_shop(p, s: Dictionary) -> int:
	var shops: Array = w.places.filter(func(l): return l.kind in ["grocery", "diner", "bar", "pawnshop", "hardware"] and l.owner != p.id and l.id != p.job and l.cash >= 60 and w.is_open(l.id) and not w.staff_in(l.id).is_empty())
	if shops.is_empty(): return -1
	# Back to one that has paid before, more often than not.
	var known: Array = shops.filter(func(l): return l.id in s.shops)
	if not known.is_empty() and w.rng.randf() < 0.5: return known[w.rng.randi_range(0, known.size() - 1)].id
	return shops[w.rng.randi_range(0, shops.size() - 1)].id


# ---- arriving

func finish(p, a: Dictionary) -> bool:
	if a.k not in ["lean_on", "showdown", "snatch", "march", "leave_note", "guard", "storm_in", "raid", "pay_up", "tail"]:
		return false
	var s: Dictionary = w.sagas[a.saga]
	if s.step == "over": return true
	match a.k:
		"lean_on": _lean(p, s, a)
		"showdown": _confront(p, s)
		"snatch": _grab(p, s)
		"march": _lock_up(p, s)
		"leave_note": _note(p, s)
		"storm_in": _storm(p, s)
		"raid": _bust(p, s)
		"pay_up": _pay_up(p, s)
	return true


func _lean(p, s: Dictionary, a: Dictionary) -> void:
	s.next = w.tick + w.rng.randi_range(40, 66) * HOUR
	var shop: int = a.shop
	var staff: Array = w.staff_in(shop).filter(func(id): return id != p.id and w.people[id].role not in ["officer", "detective"])
	if w.map.place_of(p.pos) != shop or staff.is_empty() or w.brawl.busy(p):
		s.next = w.tick + 3 * HOUR
		return
	var clerk = _p(staff[0])
	var till: int = w.places[shop].cash
	var want: int = clampi(till / 4, 30, 200)
	s.visits += 1
	var ev := _say(s, "racket_demand", [p.id, clerk.id], shop, [], {"amt": want, "again": shop in s.shops})
	if shop not in s.shops: s.shops.append(shop)
	clerk.rel[p.id] = clerk.rel.get(p.id, 0.0) - 30.0
	var power: bool = not w.powers.state.known.get(p.id, {}).is_empty()
	if clerk.nerve < (0.66 if power else 0.55):
		var got: int = w.pay(["l", shop], ["p", p.id], want)
		p.dirty += got
		s.paid += got
		p.windfall = _say(s, "racket_paid", [clerk.id, p.id], shop, [ev], {"amt": got})
		_call_for_help(s, clerk, shop)
	else:
		var no := _say(s, "racket_refused", [clerk.id, p.id], shop, [ev])
		_fight(s, p, clerk, [no], "shakedown")


## Somebody who has had to hand it over does something about it: the police, a mask that is already out there,
## or a mask of their own.
func _call_for_help(s: Dictionary, victim, shop: int) -> void:
	if s.taken or s.hero >= 0 and w.personas[_p(s.hero).persona].active: return
	if _masks(s).size() > 0 and s.visits < 3: return      # there is somebody for this, once they hear of it
	# Who would do it: the one behind the counter, the owner, or somebody who loves them.
	var best = null
	var most := 0.9
	for q in w.people:
		if not _plain(q) or q.id == s.boss or q.persona >= 0 or q.plan >= 0 or q.record > 0 or q.age > 65 or q.role == "pawnbroker": continue
		var care: float = 1.0 if q.id == victim.id or w.places[shop].owner == q.id else q.rel.get(victim.id, 0.0) / 100.0
		if care < 0.3: continue
		var x: float = q.nerve + 0.4 * q.loyalty + 0.3 * q.temper + 0.3 * care
		if not w.powers.state.known.get(q.id, {}).is_empty(): x += 0.5
		if x > most:
			most = x
			best = q
	if best != null and s.visits >= 2 and not s.taken:
		var coats: Array = w.mask.NAMES.keys().filter(func(c): return c != best.coat and not w.personas.any(func(x): return x.active and x.coat == c))
		if coats.is_empty(): return
		var x := {"id": w.personas.size(), "wearer": best.id, "name": "", "coat": coats[w.rng.randi_range(0, coats.size() - 1)], "active": true, "since": w.day(),
			"nights": 0, "last_night": w.day() - 1, "deeds": [], "wrongs": [], "visited": [], "carry": -1, "ev": -1}
		x.ev = _say(s, "vows_mask", [best.id, s.boss], w.map.place_of(best.pos), [], {"coat": x.coat, "for": victim.id})
		s.due = w.tick + 6 * HOUR
		w.personas.append(x)
		best.persona = x.id
		s.hero = best.id
	elif s.police < 0 and (s.visits >= 4 and victim.honesty > 0.55 or s.visits >= 6):
		_to_police(s, victim)


func _masks(s: Dictionary) -> Array:
	return w.personas.filter(func(x): return x.active and x.wearer != s.boss and w.people[x.wearer].status == "free")


## A mask that is already out there takes a case up when its wearer saw it, or is near enough to somebody who did.
func _hear(s: Dictionary) -> void:
	if s.taken or s.hero >= 0 and w.personas[_p(s.hero).persona].active: return
	for x in _masks(s):
		var wearer = _p(x.wearer)
		for i in s.evs:
			var e: Dictionary = w.events[i]
			if e.kind not in ["racket_demand", "racket_paid", "racket_beats"]: continue
			var teller := -1
			for id in e.seen:
				if id == x.wearer or id != s.boss and w.reached(wearer, w.people[id]) and not w.asleep(wearer):
					teller = id
					break
			if teller < 0: continue
			s.hero = x.wearer
			s.due = w.tick + 4 * HOUR
			_say(s, "takes_case", [x.wearer, s.boss] + ([teller] if teller != x.wearer else []), w.map.place_of(wearer.pos), [i], {"name": x.name})
			return


func _to_police(s: Dictionary, teller) -> void:
	var cops: Array = w.people.filter(func(o): return o.role in ["officer", "detective"] and _can_act(o) and w.life.shift_at(o, w.tick) and o.id != teller.id and o.id != s.boss)
	if cops.is_empty(): return
	s.police = cops[w.rng.randi_range(0, cops.size() - 1)].id
	_say(s, "tells_police", [teller.id, s.police], w.map.place_of(teller.pos), [], {"about": s.boss, "victim": s.victim})


func _fight(s: Dictionary, a, b, causes: Array, over: String) -> void:
	if a.status != "free" or b.status != "free" or w.brawl.busy(a) or w.brawl.busy(b):
		s.next = w.tick + HOUR
		return
	s.fight = w.fights.size()
	s.what = over
	var tool := -1
	for it in w.items:
		if it.holder == a.id and it.kind in ["kitchen knife", "shock baton", "bat", "crowbar", "pistol"]: tool = it.id
	w.brawl.start(a, b, causes, over, {"saga": s.id}, tool)


func _confront(p, s: Dictionary) -> void:
	var boss = _p(s.boss)
	s.tries += 1
	if not w.reached(p, boss) or w.brawl.busy(boss) or boss.status != "free":
		w.go(p, "unmask", w.places[p.home].safe, 2)
		return
	w.stop(boss)
	var x: Dictionary = w.personas[p.persona]
	if x.name == "": x.name = w.mask.NAMES[x.coat][w.rng.randi_range(0, 1)]
	var ev := _say(s, "hero_confronts", [p.id, boss.id], w.map.place_of(boss.pos), [], {"name": x.name})
	_fight(s, p, boss, [ev], "showdown")


## After the showdown the villain goes after the mask to see where it goes home.
func _follow(s: Dictionary) -> void:
	var boss = _p(s.boss)
	var hero = _p(s.hero)
	s.step = "hunt"
	s.noted = hero.hidden
	s.next = w.tick + DAY / 2
	if boss.status != "free" or hero.status != "free": return
	w.stop(hero)
	w.go(hero, "unmask", w.places[hero.home].safe, 2)
	w.stop(boss)
	if boss.injury >= 55.0: return        # too hurt to follow anybody tonight; there will be other nights
	w.go(boss, "tail", w.places[hero.home].front, 4 * MIN, {"saga": s.id})


## Following: it counts only if they are near enough to see the door at the moment the mask goes in.
func _watch_home(s: Dictionary) -> void:
	var boss = _p(s.boss)
	var hero = _p(s.hero)
	if boss.status != "free" or hero.status != "free" or hero.persona < 0: return
	var inside: bool = w.map.place_of(hero.pos) == hero.home
	if hero.hidden and not inside:
		s.noted = true        # out in the mask, so there is something to follow
		return
	if not s.noted or not inside: return
	s.noted = false
	var door: Vector2i = w.places[hero.home].front
	if boss.act.get("k", "") != "tail" or (boss.pos - door).length_squared() > 196 or w.map.between(boss.pos, door).x > 0:
		return
	var ev := _say(s, "follows_home", [boss.id, hero.id], hero.home, [], {"name": w.personas[hero.persona].name})
	# The villain knows the build and the height of who went in, and nothing more. Two people under one roof can
	# look alike, and then it is a guess.
	var who: Array = w.people.filter(func(q): return q.home == hero.home and _plain(q) and q.height == hero.height and q.build == hero.build)
	if who.is_empty(): who = [hero]
	var named = who[w.rng.randi_range(0, who.size() - 1)]
	s.suspect = named.id
	_say(s, "names_mask", [boss.id, named.id], hero.home, [ev], {"name": w.personas[hero.persona].name, "sure": who.size() == 1, "right": named.id == hero.id})
	_pick_victim(s)


func _pick_victim(s: Dictionary) -> void:
	var named = _p(s.suspect)
	var best = _dearest(named, [s.boss, s.suspect, s.hero])
	if best == null:
		if named.id == s.hero or named.persona >= 0:
			_end(s)
			return
		best = named
	s.victim = best.id
	s.step = "snatch"
	s.noted = false
	s.since = w.day()
	s.next = w.tick + w.rng.randi_range(10, 30) * HOUR


func _grab(p, s: Dictionary) -> void:
	var v = _p(s.victim)
	if not w.reached(p, v) or v.status != "free" or w.brawl.busy(v):
		s.next = w.tick + 3 * HOUR
		return
	var staff: int = w.map.place_of(v.pos)
	w.stop(v)
	var ev := _say(s, "seizes", [p.id, v.id], staff, [], {"of": s.suspect})
	if v.nerve > 0.6:
		_fight(s, p, v, [ev], "snatch")
	else:
		_march(s)


func _march(s: Dictionary) -> void:
	var boss = _p(s.boss)
	var v = _p(s.victim)
	s.step = "march"
	s.taken = true
	s.had = v.id
	s.hide = boss.home
	v.status = "captive"
	v.hidden = false
	v.path = []
	v.act = {"k": "led"}
	v.next = w.NEVER
	s.trail = [v.pos, boss.pos]
	w.stop(boss)
	w.go(boss, "march", w.places[s.hide].safe, 2, {"saga": s.id}, 3)


func _lock_up(p, s: Dictionary) -> void:
	var v = _p(s.victim)
	if v.status != "captive": return
	v.pos = w.places[s.hide].safe
	v.path = []
	v.act = {"k": "tied"}
	v.trail.append([w.tick, s.hide])
	_say(s, "locks_up", [p.id, v.id], s.hide, [])
	s.due = w.tick + 2 * DAY
	s.next = w.tick + HOUR
	if s.suspect >= 0 and s.suspect != s.victim:
		s.step = "note"
	else:
		s.step = "held"


func _note(p, s: Dictionary) -> void:
	var named = _p(s.suspect)
	s.step = "held"
	var wearer: bool = s.hero >= 0 and named.id == s.hero
	if wearer or named.persona >= 0:
		_say(s, "ransom_note", [p.id, named.id], named.home, [], {"victim": s.victim, "at": s.hide})
		s.hero = named.id
		s.noted = true
		s.next = w.tick + w.rng.randi_range(1, 4) * HOUR
		w.stop(named)
	else:
		# They got the wrong one. There is nobody here in a mask, only a frightened family.
		s.amt = w.rng.randi_range(3, 6) * 50
		if s.kind == "ransom": s.amt = clampi((named.cash + named.saved) / 2, 150, 600)
		var ev := _say(s, "ransom_asked", [p.id, named.id], named.home, [], {"victim": s.victim, "amt": s.amt, "at": s.hide})
		if named.cash + named.saved >= s.amt and named.honesty < 0.75:
			w.stop(named)
			w.go(named, "pay_up", w.places[s.hide].safe, MIN, {"saga": s.id, "ev": ev}, 4)
		else:
			_to_police(s, named)
		# The one the mask really is hears of it too, from under the same roof or from a friend. A mask that was
		# never part of it may hear from the family, if they are close enough to tell.
		if s.hero >= 0 and w.personas[_p(s.hero).persona].active:
			if _p(s.hero).rel.get(s.victim, 0.0) > 10.0 or _p(s.hero).home == named.home:
				s.noted = true
				s.next = w.tick + 5 * HOUR
		else:
			for x in _masks(s):
				var masked = _p(x.wearer)
				if masked.id != s.victim and (masked.rel.get(named.id, 0.0) > 15.0 or masked.home == named.home or w.reached(named, masked)):
					s.hero = masked.id
					s.noted = true
					s.next = w.tick + 5 * HOUR
					_say(s, "takes_case", [masked.id, s.boss, named.id], masked.home, [ev], {"name": x.name})
					break


func _pay_up(p, s: Dictionary) -> void:
	if s.step != "held" or w.map.place_of(p.pos) != s.hide: return
	var got: int = w.pay(["p", p.id], ["p", s.boss], s.amt)
	_p(s.boss).dirty += got
	_p(s.boss).windfall = _say(s, "ransom_paid", [p.id, s.boss], s.hide, [], {"amt": got, "victim": s.victim})
	_free(s, "paid", -1)
	_end(s)


func _storm(p, s: Dictionary) -> void:
	var boss = _p(s.boss)
	if s.step != "held" or w.map.place_of(p.pos) != s.hide:
		s.next = w.tick + 2 * HOUR
		return
	var x: Dictionary = w.personas[p.persona]
	if x.name == "": x.name = w.mask.NAMES[x.coat][w.rng.randi_range(0, 1)]
	var ev := _say(s, "storms_in", [p.id, boss.id], s.hide, [], {"name": x.name, "victim": s.victim})
	if w.map.place_of(boss.pos) != s.hide:
		_free(s, "found", p.id)
		_end(s)
		return
	w.stop(boss)
	_fight(s, p, boss, [ev], "rescue")


func _bust(o, s: Dictionary) -> void:
	var boss = _p(s.boss)
	s.police = -1
	if s.step == "held" and w.map.place_of(o.pos) == s.hide:
		_free(s, "police", o.id)
	if not w.reached(o, boss) or boss.status != "free":
		if s.step == "held": s.police = o.id
		return
	_arrest(s, o)


func _arrest(s: Dictionary, o) -> void:
	var boss = _p(s.boss)
	w.stop(boss)
	var ev := _say(s, "busted", [o.id, boss.id], w.map.place_of(boss.pos), [], {"paid": s.paid})
	if s.suspect >= 0 and s.suspect == s.hero: s.jailed_for = s.hero      # they know a name
	boss.status = "held"
	boss.hidden = false
	boss.arrest_ev = ev
	boss.release_day = w.day() + 2
	boss.act = {"k": "escorted", "speed": 3, "dur": 1}
	boss.path = w.map.path(boss.pos, w.places[w.police.desk(boss.pos)].safe)
	boss.next = w.tick + 1
	w.go(o, "patrol", w.places[w.police.desk(o.pos)].safe, 5 * MIN)
	_end(s)


func _release(s: Dictionary) -> void:
	var v = _p(s.victim)
	v.status = "free"
	v.act = {}
	v.path = []
	v.next = w.tick + 1
	v.settled = w.tick
	v.last_done = w.tick


func _free(s: Dictionary, how: String, by: int) -> void:
	var v = _p(s.victim)
	if v.status != "captive": return
	_release(s)
	var who := [v.id]
	if by >= 0: who.append(by)
	_say(s, "freed", who, w.map.place_of(v.pos), [], {"how": how})
	if by >= 0 and by != v.id:
		v.rel[by] = v.rel.get(by, 0.0) + 40.0
	v.rel[s.boss] = v.rel.get(s.boss, 0.0) - 80.0


# ---- every tick something is going on

func step() -> void:
	if w.tick % HOUR == 0:
		_begin()
	for s in w.sagas:
		if s.step == "over": continue
		if s.fight >= 0 and not w.fights[s.fight].on:
			_fought(s)
		elif s.step == "racket" and w.tick % (10 * MIN) == 0:
			_hear(s)
		elif s.step == "march":
			_follow_captor(s)
		elif s.step == "held":
			_held(s)
		elif s.step == "hunt":
			_watch_home(s)


func _follow_captor(s: Dictionary) -> void:
	var boss = _p(s.boss)
	var v = _p(s.victim)
	if v.status != "captive":
		_end(s)
		return
	if boss.act.get("k", "") != "march" or boss.status != "free":
		# Something stopped them on the way, and whoever they had slipped loose.
		_say(s, "ran_off", [v.id, boss.id], w.map.place_of(v.pos), [])
		_end(s)
		return
	if boss.pos != s.trail[-1]:
		s.trail.append(boss.pos)
		while s.trail.size() > 3: s.trail.pop_front()
	var to: Vector2i = s.trail[0]
	if v.pos != to:
		v.path = [to]
		w.walk(v, 1)


func _held(s: Dictionary) -> void:
	var v = _p(s.victim) if s.victim >= 0 else null
	var boss = _p(s.boss)
	if v == null or v.status != "captive":
		_end(s)
		return
	if boss.status != "free":
		_free(s, "alone", -1)
		_end(s)
	elif w.tick > s.due:
		_say(s, "let_go_captive", [boss.id, v.id], w.map.place_of(boss.pos), [])
		_free(s, "let go", -1)
		_end(s)


func _fought(s: Dictionary) -> void:
	var f: Dictionary = w.fights[s.fight]
	s.fight = -1
	var ev := -1
	var winner := -1
	for i in range(w.events.size() - 1, f.start, -1):
		var e: Dictionary = w.events[i]
		if e.kind == "fight" and f.a in e.who and f.b in e.who:
			ev = i
			winner = e.d.winner
			break
	if ev >= 0:
		s.ev = ev
		s.evs.append(ev)
	var boss = _p(s.boss)
	if boss.status == "dead":
		_end(s)
		return
	match s.what:
		"shakedown":
			var clerk = _p(f.b)
			if winner == s.boss and clerk.status != "dead":
				var shop: int = w.map.place_of(boss.pos)
				_say(s, "racket_beats", [s.boss, clerk.id], shop, [])
				if shop >= 0 and w.map.place_of(clerk.pos) == shop:
					var got: int = w.pay(["l", shop], ["p", s.boss], mini(200, w.places[shop].cash / 3))
					if got > 0:
						boss.dirty += got
						s.paid += got
						boss.windfall = _say(s, "racket_paid", [clerk.id, s.boss], shop, [], {"amt": got})
			if clerk.status == "free":
				_call_for_help(s, clerk, w.map.place_of(clerk.pos))
		"showdown":
			var hero = _p(s.hero)
			if hero.status == "dead":
				_end(s)
			elif winner == s.hero:
				_say(s, "boss_beaten", [s.boss, s.hero], w.map.place_of(boss.pos), [], {"name": w.personas[hero.persona].name})
				# Somebody who was told about the racket comes for what is left of it.
				if s.police >= 0 or boss.nerve < 0.4:
					if s.police < 0: _to_police(s, hero)
					s.next = w.NEVER
				else:
					_say(s, "swears_payback", [s.boss, s.hero], w.map.place_of(boss.pos), [], {"name": w.personas[hero.persona].name})
					_follow(s)
			else:
				_say(s, "hero_beaten", [s.hero, s.boss], w.map.place_of(hero.pos), [], {"name": w.personas[hero.persona].name})
				s.next = w.tick + DAY
				s.due = w.tick + 2 * DAY
				if boss.injury < 45.0: _follow(s)
		"snatch":
			var v = _p(s.victim)
			if v.status == "dead":
				_end(s)
			elif winner == s.boss and v.status == "free":
				w.stop(v)
				_march(s)
			else:
				_say(s, "ran_off", [s.victim, s.boss], w.map.place_of(v.pos), [])
				s.next = w.tick + DAY
				s.tries += 1
				if s.tries > 3: _end(s)
		"rescue":
			var hero = _p(s.hero)
			if winner == s.hero:
				_free(s, "rescued", s.hero)
				if boss.status == "free":
					_to_police(s, hero)
					s.step = "racket"
					s.next = w.NEVER
					s.victim = -1
					if s.kind == "ransom" and s.police < 0: _end(s)
			elif hero.status != "dead":
				var x: Dictionary = w.personas[hero.persona]
				x.active = false
				hero.hidden = false
				_say(s, "mask_broken", [s.hero, s.boss], s.hide, [], {"name": x.name, "victim": s.victim})
				_free(s, "bought", -1)
				# Somebody taken from their own street is past keeping quiet about, if they are the telling kind.
				var was = _p(s.victim)
				s.step = "racket"
				s.since = w.day()
				s.next = w.tick + 2 * DAY
				s.hero = -1
				s.victim = -1
				if was.status == "free" and (was.honesty > 0.35 or was.nerve > 0.6): _to_police(s, was)
				if s.kind == "ransom": _end(s)


func busy() -> bool:
	return w.sagas.any(func(s): return s.step == "march" or s.step != "over" and s.fight >= 0)


# ---- words

func line(e: Dictionary, t) -> String:
	var d: Dictionary = e.d
	var a: String = _p(e.who[0]).name
	var b: String = _p(e.who[1]).name if e.who.size() > 1 else ""
	var at: String = t.at(e.place)
	var i: int = e.who[0]
	match e.kind:
		"racket_demand":
			if d.again: return "%s is back at %s for %s." % [a, at, t.money(d.amt)]
			return "%s walks into %s and tells %s it costs %s to stay in one piece." % [a, at, b, t.money(d.amt)]
		"racket_paid": return "%s hands %s %s out of the till." % [a, b, t.money(d.amt)]
		"racket_refused": return "%s tells %s to get out." % [a, b]
		"racket_beats": return "%s leaves %s on the worse side of it, to make the point." % [a, b]
		"takes_case":
			if e.who.size() > 2: return "%s, who goes out at night in a mask, hears from %s what %s has been doing, and means to stop it." % [a, _p(e.who[2]).name, b]
			return "%s, who goes out at night in a mask, has seen what %s is doing, and means to stop it." % [a, b]
		"sets_on_racket": return "%s %s. The shops are going to pay for it." % [a, "did not get a power to stand behind a counter" if d.power else "is done earning it the slow way"]
		"sets_on_ransom": return "%s is down to %s, and starts thinking about who somebody would pay to get back." % [a, t.money(d.cash)]
		"comes_back": return "%s is out of the cells, and has not forgotten %s." % [a, b]
		"vows_mask": return "%s has had enough of seeing %s pushed around by %s, and finds a %s coat to hide in." % [a, _p(d.for).name if d.for != i else "the neighbours", b, d.coat] if d.for != i else "%s is not paying %s ever again. Out comes a %s coat, and a cover for the face." % [a, b, d.coat]
		"hero_confronts": return "%s, masked as %s, comes for %s." % [a, _mask_word(d.name), b]
		"boss_beaten": return "%s is beaten. %s tells them to leave the shops alone." % [a, t.cap(_mask_word(d.name))]
		"hero_beaten": return "%s, masked as %s, gets the worst of it from %s." % [a, _mask_word(d.name), b]
		"swears_payback": return "%s swears %s will pay for this." % [a, _mask_word(d.name)]
		"follows_home": return "%s keeps well back and follows %s all the way home, to %s." % [a, _mask_word(d.name), at]
		"names_mask":
			if d.sure: return "%s knows who lives there and who fits: %s is %s." % [a, b, _mask_word(d.name)]
			return "%s has two or three people under that roof to choose from, and decides %s is %s. %s" % [a, b, _mask_word(d.name), "It is a good guess." if d.right else "It is the wrong one."]
		"seizes": return "%s grabs %s%s." % [a, b, "" if d.of == e.who[1] else " to get at %s" % _p(d.of).name]
		"locks_up": return "%s shuts %s up at %s." % [a, b, at]
		"ransom_note": return "%s leaves a note for %s: come alone to %s, or %s does not come home." % [a, b, t.at(d.at), _p(d.victim).name]
		"ransom_asked": return "%s leaves a note for %s: %s at %s, or %s does not come home." % [a, b, t.money(d.amt), t.at(d.at), _p(d.victim).name]
		"ransom_paid": return "%s takes %s to %s and hands it over for %s." % [a, t.money(d.amt), at, _p(d.victim).name]
		"storms_in": return "%s, masked as %s, breaks in after %s." % [a, _mask_word(d.name), _p(d.victim).name]
		"freed":
			match d.how:
				"rescued": return "%s is out. %s got them." % [a, b]
				"police": return "%s finds %s and cuts them loose." % [b, a]
				"found": return "%s finds %s alone, and takes them out of there." % [b, a]
				"paid": return "%s is let go, paid for." % a
				"bought": return "%s is let go. It cost a mask." % a
				"alone": return "%s works loose with nobody watching, and walks out." % a
				_: return "%s walks free." % a
		"mask_broken": return "%s gives %s word: %s never goes out again. It is the price of %s." % [a, b, _mask_word(d.name), _p(d.victim).name]
		"let_go_captive": return "Nobody has come. %s loses nerve and lets %s go." % [a, b]
		"busted": return "%s takes %s in%s." % [a, b, ". $%d had come out of the shops" % d.paid if d.paid > 0 else ""]
		"tells_police": return "%s tells %s about %s." % [a, b, "%s taking %s" % [_p(d.about).name, _p(d.victim).name] if d.victim >= 0 else "what %s has been doing" % _p(d.about).name]
		"ran_off": return "%s gets away from %s." % [a, b]
	return ""


func _mask_word(n: String) -> String:
	return n if n != "" else "the masked stranger"


## A headline for one of these, from what has happened in it so far.
func title(s: Dictionary, t) -> String:
	var boss: String = _p(s.boss).name
	if s.kind == "ransom" and s.victim < 0 and not s.has("had"): return "%s wants a ransom" % boss
	var kinds: Array = s.evs.map(func(i): return w.events[i].kind)
	if "comes_back" in kinds: return "%s comes back" % boss
	if "mask_broken" in kinds: return "How %s broke a mask" % boss
	if "seizes" in kinds and ("racket_demand" not in kinds or "freed" in kinds):
		var v: String = _p(w.events[s.evs[kinds.find("seizes")]].who[1]).name
		return "The taking of %s" % v
	if "hero_confronts" in kinds:
		var name: String = w.events[s.evs[kinds.find("hero_confronts")]].d.name
		return "%s against %s" % [t.cap(_mask_word(name)), boss]
	if "vows_mask" in kinds: return "A mask for %s" % boss
	return "%s's racket" % boss
