class_name HeroGear
extends RefCounted
## Gear for people without powers. A masked vigilante, or a robber who got away, saves up and buys a piece that a
## shop really has on its shelf, or something there to rebuild at home. Gear is an ordinary city item with a `charge` and a
## `wear`, so it works for whoever holds it, runs out, breaks from use and can be taken. Nothing makes more of it.
## Prices, shops and numbers are in data/parts.json under "gear".

const CARRY := 3
const LEAST_CASH := 90  # what someone keeps back for food

var habits: PowerHabits
var w: Object


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	w = habits.w


func _rules() -> Dictionary:
	return PowerParts.data().gear


## A pistol has a charge too, so the kind is what counts.
func is_gear(it: Dictionary) -> bool:
	return _rules().kinds.has(it.kind) and it.has("charge")


func works(it: Dictionary) -> bool:
	return is_gear(it) and it.charge > 0 and it.wear < 1.0


## The working piece of this kind that someone carries, or an empty dictionary.
func carried(p: Object, kind: String) -> Dictionary:
	for it: Dictionary in w.items:
		if it.holder == p.id and it.kind == kind and works(it):
			return it
	return {}


func all_of(p: Object) -> Array:
	return w.items.filter(func(it: Dictionary) -> bool: return it.holder == p.id and is_gear(it))


# --- getting it ---

func step() -> void:
	if w.crime.live:
		return
	var why := _customers()
	for id: int in why:
		var p: Object = w.people[id]
		if p.status != "free" or p.hidden or habits.busy(p):
			continue
		match p.act.get("k", ""):
			"buy_gear":
				_at_the_counter(p, why[id])
			"tinker":
				_build(p)
			"home", "stroll":
				_think(p, why[id])


## Who has a use for gear, and the event that gave them one: people behind a mask, and robbers who got away.
func _customers() -> Dictionary:
	var out := {}
	for plan: Dictionary in w.plans:
		if plan.crime_ev >= 0 and plan.step not in ["act", "flee"]:
			for id: int in plan.crew:
				out[id] = plan.crime_ev
	for x: Dictionary in w.personas:
		if x.active:
			out[x.wearer] = x.ev
		else:
			out.erase(x.wearer)
	return out


## Build what they have parts for first, then buy.
func _think(p: Object, why: int) -> void:
	var h: float = w.hour()
	if h < 7.0 or h > 22.0 or p.injury >= 30.0 or w.life.until_shift(p) < 2 * w.HOUR:
		return
	if not _parts(p).is_empty():
		if w.map.place_of(p.pos) == p.home:
			w.stop(p)
			w.go(p, "tinker", w.places[p.home].safe, 2 * w.HOUR)
		return
	var spare: int = p.cash - w.life.shortfall(p) - LEAST_CASH
	if all_of(p).filter(works).size() >= CARRY or all_of(p).any(func(it: Dictionary) -> bool: return w.tick - it.get("since", 0) < int(_rules().days_between) * w.DAY):
		return
	var want := _wish(p, why)
	if not want.is_empty() and spare >= int(_rules().kinds[want.kind].price):
		_go_to_shop(p, _rules().kinds[want.kind].shop, {"want": want.kind, "ev": want.ev})


## What the last fight taught them. The event that taught it becomes the cause of the purchase.
func _wish(p: Object, why: int) -> Dictionary:
	var list: Array = []
	for i in range(w.events.size() - 1, why, -1):
		var e: Dictionary = w.events[i]
		if e.kind != "fight" or p.id not in e.who or e.d.over not in ["stop", "visit", "robbery", "arrest"]:
			continue
		if e.d.tool != "" and e.who[0] == p.id:
			list.append_array([["magnet glove", e.id], ["armored vest", e.id]])
		if e.d.loser == p.id:
			list.append_array([["armored vest", e.id], ["smoke pellets", e.id]])
		if e.d.how == "fled":
			list.append(["foam gun", e.id])
		if e.d.loser == p.id or p.injury > 8.0:
			list.append(["field kit", e.id])
		break
	for kind: String in _rules().first if p.persona >= 0 else _rules().first_for_crooks:
		list.append([kind, why])
	for pair: Array in list:
		var rule: Dictionary = _rules().kinds[pair[0]]
		var has: bool = all_of(p).any(func(it: Dictionary) -> bool: return it.kind == pair[0] and works(it))
		if not has and p.sharp >= float(rule.sharp) and _in_stock(rule.shop, _off_shelf_kind(pair[0])):
			return {"kind": pair[0], "ev": pair[1]}
	return {}


## What has to be on the shelf: the piece itself, or the thing it is built from.
func _off_shelf_kind(kind: String) -> String:
	return _rules().kinds[kind].get("built_from", kind)


func _in_stock(shop_kind: String, what: String) -> bool:
	var shop: int = w.first_of(shop_kind)
	return shop >= 0 and w.items.any(func(it: Dictionary) -> bool:
		return it.place == shop and it.holder < 0 and it.kind == what and it.owner[0] == "l" and it.owner[1] == shop)


func _go_to_shop(p: Object, kind: String, errand: Dictionary) -> bool:
	var shop: int = w.first_of(kind)
	if shop < 0 or shop == p.job or not w.is_open(shop) or w.staff_in(shop).is_empty():
		return false
	w.stop(p)
	w.go(p, "buy_gear", w.map.floor_tile(shop, false, w.rng), 8 * w.MIN, errand)
	return true


## Money only changes hands with someone there to take it, and for something that is on the shelf.
func _at_the_counter(p: Object, why: int) -> void:
	var a: Dictionary = p.act
	var shop: int = w.map.place_of(p.pos)
	var rule: Dictionary = _rules().kinds[a.want]
	if shop < 0 or w.places[shop].kind != rule.shop or w.staff_in(shop).is_empty():
		return
	var it: Dictionary = w.off_shelf(shop, [_off_shelf_kind(a.want)]) if p.cash >= int(rule.price) else {}
	if not it.is_empty():
		var seller: int = w.staff_in(shop)[0]
		w.pay(["p", p.id], ["l", shop], int(rule.price))
		it.owner = ["p", p.id]
		w.give(it, p.id, -1, w.event("bought_gear", [p.id, seller], shop, [a.ev, why], {"what": it.kind, "for": a.want, "amt": int(rule.price)}))
		it.seller = seller
		it.since = w.tick
		if rule.has("built_from"):
			it.merge({"makes": a.want, "hours": 0.0})
		else:
			_ready(it)
	w.stop(p)


func _ready(it: Dictionary) -> void:
	it.charge = int(_rules().kinds[it.kind].charge)
	it.wear = 0.0


func _parts(p: Object) -> Dictionary:
	for it: Dictionary in w.items:
		if it.holder == p.id and it.has("makes"):
			return it
	return {}


## Building takes hours at home, spread over as many days as it needs.
func _build(p: Object) -> void:
	var it := _parts(p)
	if it.is_empty() or w.map.place_of(p.pos) != p.home:
		return
	var now: float = w.tick / float(w.HOUR)
	it.hours += clampf(now - it.get("clock", now), 0.0, 0.2)
	it.clock = now
	if it.hours < float(_rules().kinds[it.makes].build_hours):
		return
	var was: String = it.kind
	it.kind = it.makes
	for key: String in ["makes", "hours", "clock"]:
		it.erase(key)
	_ready(it)
	it.history.append(w.event("built_gear", [p.id], p.home, [it.history.back()], {"what": it.kind, "from": was}))
	w.stop(p)


# --- using it in a fight ---

## Asked before a fighter picks an ordinary move. Returns {} if they use no gear, or {effect, hit, ev}.
## Smoke, and foam on a robber, also end the fight.
func fight_move(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	var power: Dictionary = habits.fight.fight_move(f, me, foe)
	if not power.is_empty() or all_of(me).is_empty():
		return power
	if f.heart[me.id] < 0.3 and me.hidden and f.held != me.id:
		var smoke := carried(me, "smoke pellets")
		if not smoke.is_empty():
			var gone := _used(f, me, foe, smoke, "smoke", true)
			w.brawl._end(f, foe.id, "fled")
			return gone
	if f.n - f.get("gear_used", {}).get(me.id, -9) < int(_rules().wait) or w.rng.randf() > float(_rules().use_chance):
		return {}
	var glove := carried(me, "magnet glove")
	if not glove.is_empty() and f.tool >= 0 and w.items[f.tool].holder == foe.id and _in_range(me, foe, 4):
		var got: bool = w.rng.randf() < float(_rules().glove_hits)
		var pull := _used(f, me, foe, glove, "pull", got, {"taken": w.items[f.tool].kind, "item": f.tool})
		if got:
			w.give(w.items[f.tool], me.id, -1, f.last)
			f.heart[foe.id] -= 0.3
		return pull
	var foam := carried(me, "foam gun")
	if not foam.is_empty() and f.held != foe.id and _in_range(me, foe, 6):
		var stuck: bool = w.rng.randf() < float(_rules().foam_hits)
		var bind := _used(f, me, foe, foam, "bind", stuck, {"beats": int(_rules().foam_beats) if stuck else 0})
		if stuck:
			f.held = foe.id
			f.heart[foe.id] -= 0.5
			if f.over in ["stop", "arrest", "robbery"]:
				w.brawl._end(f, me.id, "pinned")
		return bind
	var baton := carried(me, "shock baton")
	if not baton.is_empty() and w.brawl._near(me, foe):     # it has to touch
		var hit: bool = w.rng.randf() < float(_rules().baton_hits)
		var shock := _used(f, me, foe, baton, "shock", hit)
		if hit:
			# Hurts and frightens, but never kills: it stops short of what a body cannot take.
			var harm := mini(w.rng.randi_range(7, 14), maxi(0, int(84.0 - foe.injury)))
			w.events[f.last].d.dmg = harm
			foe.injury += harm
			foe.hurt_ev = f.last
			f.hurt[foe.id] += harm
			f.heart[foe.id] -= 0.35
		return shock
	return {}


## Close enough, with a clear line and at the same height.
func _in_range(me: Object, foe: Object, tiles: int) -> bool:
	return w.brawl._far(me, foe) <= tiles and habits.fight.flying.level(me, foe) and w.map.between(me.pos, foe.pos).x == 0


## Logs one use, spends a charge, and lets whoever sold the piece recognize it.
func _used(f: Dictionary, me: Object, foe: Object, it: Dictionary, effect: String, hit: bool, more := {}) -> Dictionary:
	var ev: int = w.brawl._blow(f, me, foe, "gadget", hit, "", 0, false, it.kind)
	w.events[ev].d.merge({"effect": effect})
	w.events[ev].d.merge(more)
	w.events[ev].causes.append(it.history.back())
	if not f.has("gear_used"):
		f.gear_used = {}
	f.gear_used[me.id] = f.n
	it.charge -= 1
	it.history.append(ev)
	if it.charge <= 0:
		w.event("gear_empty", [me.id], w.map.place_of(me.pos), [ev], {"what": it.kind})
	var seller: int = it.get("seller", -1)
	if me.hidden and me.persona >= 0 and seller >= 0 and seller != me.id and seller in w.events[ev].seen and _sold_to(it, me.id) and w.people[seller].status != "dead":
		w.mask.suspect(w.people[seller], me, w.personas[me.persona], ev, "gear")
	return {"effect": effect, "hit": hit, "ev": ev}


## Whether this person is the one who bought the piece, and not someone who took it from them.
func _sold_to(it: Dictionary, who: int) -> bool:
	return it.history.any(func(e: int) -> bool: return w.events[e].kind == "bought_gear" and w.events[e].who[0] == who)


## How strong someone is, from 0 for an ordinary person to 100. The city's fights turn it into how far a hit
## sends people. It comes from the catalog's super strength.
func strength(p: Object) -> float:
	return maxf(habits.powers.strength_of(p.id), habits.fight.tricks.strength(p))


## A vest takes part of a blow and wears out from it. Returns the harm that gets through.
func soften(p: Object, dmg: int, _tool: String, f: Dictionary) -> int:
	f.armor = 0
	var harm := dmg
	dmg = roundi(habits.fight.tricks.soften(f, p, dmg / habits.known.tough(p.id)))
	f.shrugged = harm - dmg
	var vest := carried(p, "armored vest")
	if vest.is_empty() or dmg < 4:
		return dmg
	f.armor = int(dmg * float(_rules().vest_stops))
	return dmg - f.armor


## Called with the blow that soften() was asked about, once it has an event.
func mark(f: Dictionary, p: Object, ev: int) -> void:
	habits.fight.tricks.answer(f, p, ev)
	if f.get("shrugged", 0) > 0:
		w.events[ev].d.shrugged = f.shrugged
		w.events[ev].d.guard = habits.known.look_of(p.id, "tough")
		w.events[ev].d.guard.who = p.id
		f.shrugged = 0
	if f.get("armor", 0) <= 0:
		return
	var vest := carried(p, "armored vest")
	w.events[ev].d.armor = f.armor
	vest.wear = minf(1.0, vest.wear + f.armor / float(_rules().vest_lasts))
	vest.history.append(ev)
	if vest.wear >= 1.0:
		w.event("gear_broke", [p.id], w.map.place_of(p.pos), [ev], {"what": vest.kind})
	f.armor = 0


## The winner of a fight takes one piece from someone who is down. Then the hurt see to themselves.
func after_fight(f: Dictionary, ev: int) -> void:
	var d: Dictionary = w.events[ev].d
	if d.how in ["down", "dead"] and d.winner >= 0 and w.brawl._near(w.people[d.winner], w.people[d.loser]):
		var loot: Array = all_of(w.people[d.loser]).filter(works)
		if not loot.is_empty() and w.people[d.winner].status == "free" and w.people[d.winner].role not in ["officer", "detective"]:
			w.give(loot[0], d.winner, -1, w.event("took_gear", [d.winner, d.loser], w.map.place_of(w.people[d.winner].pos), [ev], {"what": loot[0].kind}))
	for id: int in [f.a, f.b]:
		var p: Object = w.people[id]
		var kit := carried(p, "field kit")
		if kit.is_empty() or p.status != "free" or p.injury < 14.0 or d.how == "down" and d.loser == id:
			continue
		var better := minf(p.injury, w.rng.randf_range(10.0, 18.0))
		p.injury -= better
		kit.charge -= 1
		kit.history.append(w.event("patched_up", [id], w.map.place_of(p.pos), [ev, kit.history.back()], {"what": kit.kind, "better": int(better)}))


# --- telling it ---

const KINDS := ["bought_gear", "built_gear", "gear_empty", "gear_broke", "took_gear", "patched_up"]


static func tell(e: Dictionary, name: String, other: String, place: String) -> String:
	var what: String = e.d.get("what", e.d.get("tool", ""))
	match e.kind:
		"bought_gear":
			return "%s buys %s at %s for $%d%s." % [name, _a(what), place, e.d.amt, "" if e.d.for == what else ", to build %s" % _a(e.d.for)]
		"built_gear":
			return "%s turns %s into %s at home." % [name, _a(e.d.from), _a(what)]
		"gear_empty":
			return "That was the last of %s's %s." % [name, what]
		"gear_broke":
			return "%s's %s is wrecked." % [name, what]
		"took_gear":
			return "%s takes the %s off %s." % [name, what, other]
		"patched_up":
			return "%s uses a field kit on the worst of it." % name
	match e.d.effect:
		"smoke":
			return "%s drops a smoke pellet and is gone." % name
		"pull":
			return "%s's glove hums, and the %s jumps out of %s's hand." % [name, e.d.taken, other] if e.d.hit else "%s's glove pulls at the %s, but %s holds on." % [name, e.d.taken, other]
		"bind":
			return "%s fires the foam gun. %s is stuck fast." % [name, other] if e.d.hit else "%s fires the foam gun and hits the ground." % name
		"shock":
			return "%s catches %s with the shock baton." % [name, other] if e.d.hit else "%s swings the shock baton and misses %s." % [name, other]
	return ""


static func _a(what: String) -> String:
	if what == "smoke pellets":
		return what
	return ("an " if what[0] in "aeiou" else "a ") + what
