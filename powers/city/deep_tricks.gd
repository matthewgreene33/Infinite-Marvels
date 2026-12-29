class_name DeepTricks
extends RefCounted
## The rarest things powers do: sickness that spreads, dreams, curses, moving into another body, shutting someone out
## of the world, trading powers, undoing a theft. Like everything else here they only change what the city already
## uses: beliefs, honesty, energy, wounds, money, plans and positions. Each use is one "uses_power" event with its cause.

const DARK := ["profit", "rule"]
const KINDS := ["well_again", "luck_turns", "mishap", "caught_it", "came_back", "set_down"]
const ON_FOE := ["sickness", "curse", "tempt", "slick", "banish", "swap_power", "peace"]
const HARMS := ["judge", "pay_in_blood"]
const EMPTY_MINUTES := 20.0       # how long their own body lies there while they settle into another

var habits: PowerHabits
var life: LifeTricks
var w: Object


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	life = habits.life
	w = habits.w


func _state(key: String) -> Variant:
	return habits.powers.state[key]


func _known(p: Object) -> Dictionary:
	return _state("known").get(p.id, {})


## How big an always-on effect is for this person. 0 if they do not have it.
func on(p: Object, effect: String) -> float:
	var k := _known(p)
	return EffectWorld.value_at(effect, KnownPowers.by(k, effect).strength) if not k.is_empty() and k.does.has(effect) else 0.0


# --- what the city asks ---

## What powers add to how well somebody fights, or take from it.
func skill(p: Object) -> float:
	var out: float = 0.5 * on(p, "skill") + 0.05 * float(_state("taught").get(p.id, 0.0))
	return out - (0.25 if _state("cursed").has(p.id) else 0.0) - (0.15 if _state("ill").has(p.id) else 0.0)


## Strength out of 100 that comes and goes: with wounds, the sun, a crowd that believes in them, or a friend beside them.
func added_strength(p: Object) -> float:
	var k := _known(p)
	if k.is_empty():
		return 0.0
	var out: float = on(p, "rage") * minf(1.0, p.injury / 60.0)
	if k.does.has("sun_fed") and not w.night():
		out += on(p, "sun_fed") * clampf(1.0 - absf(w.hour() - 13.0) / 7.0, 0.1, 1.0)
	if k.does.has("fans"):
		out += on(p, "fans") * minf(1.0, w.people.filter(func(o: Object) -> bool: return o.id != p.id and o.status != "dead" and o.rel.get(p.id, 0.0) >= 25.0).size() / 10.0)
	if k.does.has("join"):
		out += on(p, "join") * w.people.filter(func(o: Object) -> bool: return o.id != p.id and o.status == "free" and o.rel.get(p.id, 0.0) >= 40.0 and life._far(o.pos, p.pos) <= 6.0).size()
	return minf(100.0, out)


## What is left of a blow for somebody whose body learns. `how` is what it was dealt with.
func adapts(p: Object, how: String) -> float:
	var most := on(p, "adapt")
	if most <= 0.0:
		return 1.0
	var met: Dictionary = _state("adapted").get_or_add(p.id, {})
	var left := 1.0 - most * (1.0 - pow(0.5, met.get(how, 0)))
	met[how] = met.get(how, 0) + 1
	return left


## The share of a fall that is left when somebody near can catch people.
func catches(p: Object) -> float:
	var left := 1.0
	for id: int in _state("known"):
		var o: Object = w.people[id]
		if id != p.id and on(o, "catch_fall") > 0.0 and o.status == "free" and not w.asleep(o) and o.rel.get(p.id, 0.0) > -20.0 and life._far(o.pos, p.pos) <= 15.0:
			left = minf(left, 1.0 - on(o, "catch_fall"))
	return left


## Asked when a car is about to hit somebody. True if this driver gets round them.
func swerves(p: Object, q: Object) -> bool:
	var k := _known(p)
	if on(p, "good_driver") <= 0.0 or w.rng.randf() > on(p, "good_driver"):
		return false
	life._used(p, k, "good_driver", [q.id], [q.hurt_ev], {}, q.pos)
	return true


func no_harm_at(at: Vector2i) -> bool:
	return not _state("zones").is_empty() and life._in_zone("peace", at)


## Tiles in a tick, after a short cut, a slippery street, snow or a fever.
func pace(p: Object, tiles: int) -> int:
	var out := float(tiles)
	if _state("folded").has(p.id):
		return 0
	if on(p, "shortcut") > 0.0:
		out *= 1.0 + on(p, "shortcut")
	if _state("ill").has(p.id):
		out *= 0.7
	if w.map.place_of(p.pos) < 0 and _known(p).get("does", {}).get("fly", -9) == -9:
		if w.sky.kind == "snow" and on(p, "coldproof") <= 0.0:
			out *= 0.7
		if life._in_zone("slick", p.pos) and not _known(p).get("does", {}).has("slick"):
			out = minf(out, 1.0)
	return maxi(1, int(out) + int(out > 1.0 and fposmod(out, 1.0) > 0.0 and w.rng.randf() < fposmod(out, 1.0)))


# --- in a fight ---

func useful(me: Object, foe: Object, effect: String) -> bool:
	match effect:
		"sickness": return can_catch(foe)
		"curse": return not _state("cursed").has(foe.id)
		"tempt": return foe.honesty > 0.05
		"judge": return _sins(foe) > 0
		"pay_in_blood": return me.injury < 45.0
		"swap_power": return not _known(foe).is_empty() and not _state("away").has(foe.id) and not _state("away").has(me.id)
		"peace": return not no_harm_at(foe.pos)
	return true


## People they robbed, and the dead count twice.
func _sins(p: Object) -> int:
	var out := 0
	for plan: Dictionary in w.plans:
		if plan.crime_ev >= 0 and p.id in plan.crew:
			out += 2 if plan.mode == "killing" else 1
	return out


func harm_of(effect: String, value: float, foe: Object) -> float:
	return value * 100.0 * (1.0 - pow(0.5, _sins(foe))) if effect == "judge" else value * 100.0


func pay_in_blood(me: Object, value: float, ev: int) -> void:
	var price := int(value * 30.0) + 1
	me.injury = minf(80.0, me.injury + price)
	me.hurt_ev = ev
	w.events[ev].d.paid = price


## Everything that lands on one person in a fight. `ev` is the blow that carried it.
func land(f: Dictionary, me: Object, foe: Object, effect: String, value: float, k: Dictionary, ev: int) -> void:
	match effect:
		"sickness": infect(foe, me.id, value, ev)
		"curse": _state("cursed")[foe.id] = {"until": w.tick + int(value * w.DAY), "ev": ev, "by": me.id, "day": w.day()}
		"tempt": foe.honesty = maxf(0.02, foe.honesty - value * 0.5)
		"slick":
			life._zone("slick", foe.pos, 3.0 + k.strength / 12.0, value, ev)
			f.wait[foe.id] += 1 + int(k.strength / 40.0)
		"peace":
			life._zone("peace", foe.pos, 10.0, value, ev)
			w.brawl._end(f, me.id, "gave_up")
		"banish":
			w.brawl._end(f, me.id, "sent_away")
			banish(foe, value, ev)
			w.events[ev].d.minutes = snappedf(value, 0.1)
		"swap_power":
			var mine := _known(me).duplicate(true)
			var theirs := _known(foe).duplicate(true)
			var until: int = w.tick + FightTricks.share(value)
			for pair: Array in [[me, theirs], [foe, mine]]:
				habits.fight.tricks.set_aside(pair[0].id, until, ev)
				habits.known.give_all(pair[0].id, pair[1], "swapped", ev)
				_state("away")[pair[0].id].borrowed = pair[1].id
			w.events[ev].d.lost = theirs.id


## A use that reaches everybody reaches whoever came with them, too.
func spread(f: Dictionary, me: Object, foe: Object, use: Dictionary, ev: int) -> void:
	var k := KnownPowers.one(_known(me), w.events[ev].d.get("known", ""))
	var most := roundi(EffectWorld.value_in(use, "everyone", k.strength))
	var hit: Array = []
	for o: Object in w.people:
		if hit.size() >= most or o.id in [me.id, foe.id] or o.status != "free" or life._far(o.pos, foe.pos) > 12.0 or w.map.between(o.pos, foe.pos).x > 0 \
				or not (foe.plan >= 0 and o.plan == foe.plan or o.act.get("k", "") == "fight" and o.rel.get(me.id, 0.0) < 0.0):
			continue
		for effect: String in use.calls:
			if w.rng.randf() < habits.fight.tricks.keeps_out(o, effect):
				continue
			var value := EffectWorld.value_in(use, effect, k.strength)
			if FightTricks.HOLDS.has(effect):
				for other: Dictionary in w.fights:
					if other.on and o.id in [other.a, other.b]:
						w.brawl._end(other, other.b if other.a == o.id else other.a, "held")
				_state("stuck")[o.id] = {"kind": effect, "until": w.tick + FightTricks.share(value), "by": me.id, "ev": ev, "hard": float(k.strength)}
			elif effect == "sickness":
				if not can_catch(o):
					continue
				infect(o, me.id, value, ev)
			elif effect == "curse":
				_state("cursed")[o.id] = {"until": w.tick + int(value * w.DAY), "ev": ev, "by": me.id, "day": w.day()}
			elif effect == "block_power" and not _known(o).is_empty():
				habits.fight.tricks.set_aside(o.id, w.tick + FightTricks.share(value), ev)
			else:
				continue
			if o.id not in hit:
				hit.append(o.id)
	if not hit.is_empty():
		w.events[ev].d.everyone = hit
		habits.fight.tricks.keep_still()


# --- carrying somebody to the clinic ---

## Somebody badly hurt nearby gets picked up and taken there. It takes as long as the way there takes.
func _pick_up(p: Object, k: Dictionary) -> void:
	if p.plan >= 0 or p.injury > 40.0 or p.hidden or p.act.has("car") or p.act.get("k", "") not in ["home", "rest", "browse", "stroll", "drink", "wait", "lift", "go_to_them"]:
		return
	var clinic: int = w.nearest("clinic", p.pos)
	if clinic < 0 or not w.is_open(clinic) or w.staff_in(clinic).is_empty() or LifeTricks._streets(life._far(p.pos, w.places[clinic].front)) > on(p, "carry"):
		return
	for o: Object in w.people:
		if o.id == p.id or o.status != "free" or o.injury < 35.0 or o.hurt_ev < 0 or o.plan >= 0 or o.act.has("car") or _state("stuck").has(o.id) or w.brawl.busy(o) \
				or life._far(o.pos, p.pos) > 6.0 or w.map.between(o.pos, p.pos).x > 0 or w.map.place_of(o.pos) == clinic or p.rel.get(o.id, 0.0) < -20.0:
			continue
		if life._far(o.pos, p.pos) > 1.5:  # over to them first
			w.stop(p)
			w.go(p, "lift", o.pos, 1)
			return
		var ev := life._used(p, k, "carry", [o.id], [o.hurt_ev], {"target": clinic}, o.pos)
		w.stop(p)
		o.pos = p.pos
		_state("carried")[o.id] = {"by": p.id, "ev": ev, "to": clinic}
		_state("stuck")[o.id] = {"kind": "carried", "until": w.tick + 2 * w.HOUR, "by": p.id, "ev": ev, "hard": 1000.0}
		habits.fight.tricks.keep_still()
		w.go(p, "carry_to", w.map.floor_tile(clinic, false, w.rng), 12)
		return


## A power that needs a touch is no use at a distance, so they go to whoever needs it: somebody they know is hurt, or
## a close friend, when there has been a crime to worry about. Every few hours at most, and in their own time.
func _go_to_them(p: Object, k: Dictionary) -> void:
	var heals: bool = k.does.has("take_wounds") and p.injury < 35.0 or k.does.has("carry") and p.injury <= 40.0
	var gives: bool = (k.does.has("lend_power") or k.does.has("give_power")) and life._rested(k, "lend_power", 72.0) and life._rested(k, "give_power", 72.0) \
			or k.does.has("awaken") and life._rested(k, "awaken", 60.0 * 24.0)
	if not (heals or gives) or w.tick < k.get("visit", 0) or p.plan >= 0 or p.hidden or p.act.has("car") or p.act.get("k", "") not in ["home", "rest", "browse", "stroll", "drink", "wait"]:
		return
	if w.hour() < 8.0 or w.hour() > 21.0 or w.life.until_shift(p) < 2 * w.HOUR:
		return
	gives = gives and p.beliefs.any(func(b: Dictionary) -> bool: return b.crime >= 0 and w.day() - w.events[b.ev].t / w.DAY <= 5)
	for o: Object in w.people:
		if o.id == p.id or o.status != "free" or w.asleep(o) or o.act.has("car") or o.act.get("k", "") == "dine" or w.brawl.busy(o) or o.get("visitor") or w.reached(p, o):
			continue
		var close: bool = o.home == p.home or p.rel.get(o.id, 0.0) >= 45.0
		var hurt: bool = heals and o.hurt_ev >= 0 and o.injury >= (15.0 if k.does.has("take_wounds") else 35.0) and (close or p.id in w.events[o.hurt_ev].seen)
		var friend: bool = gives and p.rel.get(o.id, 0.0) >= 60.0 and o.honesty > 0.3 and _known(o).is_empty() and not _state("roles").has(o.id) and o.role not in ["officer", "detective"]
		if hurt or friend:
			k.visit = w.tick + 3 * w.HOUR
			w.stop(p)
			w.go(p, "go_to_them", o.pos, 1)
			return


func _carry_along(o: Object, by: Object) -> void:
	if by.act.get("k", "") == "carry_to" and by.status == "free" and o.status == "free":
		o.pos = by.pos
		return
	set_down(o)


func set_down(o: Object) -> void:
	var was: Dictionary = _state("carried")[o.id]
	_state("carried").erase(o.id)
	_state("stuck").erase(o.id)
	if o.status != "free":
		return
	w.stop(o)
	o.next = w.tick + 1
	var there: bool = w.map.place_of(o.pos) == was.to
	w.event("set_down", [was.by, o.id], w.map.place_of(o.pos), [was.ev], {"there": there})
	if there:
		w.go(o, "treat", o.pos, 45 * w.MIN)


# --- sickness, bad luck, and nowhere at all ---

## Nobody gets it twice at once, or again in the two weeks after, and some never do.
func can_catch(p: Object) -> bool:
	return p.status == "free" and not _state("ill").has(p.id) and on(p, "poisonproof") < 1.0 and _state("immune").get(p.id, -1) < w.tick


func infect(p: Object, by: int, days: float, ev: int) -> void:
	var left := days * (1.0 - on(p, "poisonproof"))
	if left > 0.0 and can_catch(p):
		_state("ill")[p.id] = {"until": w.tick + int(left * w.DAY), "ev": ev, "by": by, "last": w.tick, "met": {}}


## Out of the world, the way other people are out of town: nobody can see, meet or arrest them.
func banish(p: Object, minutes: float, ev: int) -> void:
	w.stop(p)
	w.settle(p)
	p.status = "away"
	p.act = {"k": "away"}
	p.next = w.NEVER
	_state("banished")[p.id] = {"until": w.tick + FightTricks.share(minutes), "ev": ev}


func busy() -> bool:
	return ["ill", "cursed", "banished", "folded", "carried"].any(func(key: String) -> bool: return not _state(key).is_empty())


## Every tick while something of this is going on.
func tick() -> void:
	for id: int in _state("banished").keys():
		if _state("banished")[id].until <= w.tick:
			var p: Object = w.people[id]
			var ev: int = _state("banished")[id].ev
			_state("banished").erase(id)
			if p.status == "away":
				p.status = "free"
				p.settled = w.tick
				w.stop(p)
				p.next = w.tick + 1
				w.event("came_back", [id], w.map.place_of(p.pos), [ev], {"minutes": roundi((w.tick - w.events[ev].t) / 12.0)})
	for id: int in _state("folded").keys():
		if _state("folded")[id] <= w.tick:
			_state("folded").erase(id)
	for id: int in _state("carried").keys():
		_carry_along(w.people[id], w.people[_state("carried")[id].by])
	if w.tick % 60 != 0:  # the rest is a matter of hours
		return
	for id: int in _state("ill").keys():
		_be_ill(w.people[id], _state("ill")[id])
	for id: int in _state("cursed").keys():
		_be_cursed(w.people[id], _state("cursed")[id])


func _be_ill(p: Object, on_them: Dictionary) -> void:
	if p.status == "dead" or on_them.until <= w.tick:
		_state("ill").erase(p.id)
		_state("immune")[p.id] = w.tick + 14 * w.DAY  # nobody catches it again right away
		if p.status != "dead":
			w.event("well_again", [p.id], w.map.place_of(p.pos), [on_them.ev], {"days": snappedf((w.tick - w.events[on_them.ev].t) / float(w.DAY), 0.1), "clinic": false})
		return
	if p.status != "free" or w.brawl.busy(p):
		return
	_to_clinic(p, on_them)
	w.settle(p)
	p.energy = maxf(5.0, p.energy - 0.35)  # five minutes of fever
	p.fun = maxf(0.0, p.fun - 0.5)
	if w.asleep(p):
		return
	for o: Object in w.people:  # once a day is enough to catch it from somebody
		if o.id == p.id or not can_catch(o) or on_them.met.get(o.id, -1) == w.day() or life._far(o.pos, p.pos) > 2.0 or w.map.between(o.pos, p.pos).x > 0:
			continue
		on_them.met[o.id] = w.day()
		var days: float = (on_them.until - w.tick) / float(w.DAY) * 0.6
		if days < 0.3 or w.rng.randf() > 0.12 * (1.0 - on(o, "poisonproof")):
			continue
		infect(o, on_them.by, days, w.event("caught_it", [o.id, p.id], w.map.place_of(o.pos), [on_them.ev], {"days": snappedf(days, 0.1)}))


## Once a day, in their own time, somebody who is ill thinks of going to see somebody about it.
func _to_clinic(p: Object, on_them: Dictionary) -> void:
	if on_them.get("asked", -1) == w.day() or p.act.get("k", "") not in ["home", "rest", "browse"] or p.plan >= 0:
		return
	on_them.asked = w.day()
	var clinic: int = w.nearest("clinic", p.pos)
	if clinic < 0 or p.job == clinic or not w.is_open(clinic) or w.life.until_shift(p) < 2 * w.HOUR or w.rng.randf() > 0.5:
		return
	w.go(p, "treat", w.map.floor_tile(clinic, false, w.rng), 45 * w.MIN)


## Asked by the city when somebody's turn at the clinic comes. Poison and fever are treated like wounds: by staff, for money.
func treats(p: Object, clinic: int) -> void:
	var staff: Array = w.staff_in(clinic)
	if staff.is_empty():
		return
	for key: String in ["poison", "ill"]:
		if not _state(key).has(p.id):
			continue
		var was: Dictionary = _state(key)[p.id]
		_state(key).erase(p.id)
		if key == "ill":
			_state("immune")[p.id] = w.tick + 14 * w.DAY
		var paid: int = w.pay(["p", p.id], ["l", clinic], mini(60, maxi(0, p.cash - 40)))
		var ev: int = w.event("poison_out" if key == "poison" else "well_again", [p.id, staff[0]], clinic, [was.ev], {"clinic": true, "amt": 60, "paid": paid, "dmg": was.get("told", 0)})
		if paid < 60:
			w.life.owe(p, "clinic", ["l", clinic], 60 - paid, 5, [ev], "the clinic bill")


## Once a day something small goes wrong: they fall over something, or drop what they carry.
func _be_cursed(p: Object, on_them: Dictionary) -> void:
	if p.status == "dead" or on_them.until <= w.tick:
		_state("cursed").erase(p.id)
		if p.status != "dead":
			w.event("luck_turns", [p.id], w.map.place_of(p.pos), [on_them.ev], {})
		return
	if on_them.day == w.day() or p.status != "free" or w.asleep(p) or w.brawl.busy(p) or p.path.is_empty() or p.act.has("car") or w.rng.randf() > 0.1:
		return
	on_them.day = w.day()
	var dmg: int = w.rng.randi_range(2, 7)
	p.injury = minf(90.0, p.injury + dmg)
	var ev: int = w.event("mishap", [p.id], w.map.place_of(p.pos), [on_them.ev], {"dmg": dmg})
	p.hurt_ev = ev


# --- every few ticks, for whoever has such a power ---

func step(p: Object, k: Dictionary) -> void:
	var choice := life._choice(p)
	if k.does.has("recall"):
		_remember(p, k)
	if k.does.has("random_power") and w.hour() > 6.0 and not _state("away").has(p.id) and life._rested(k, "random_power", 24.0):
		_draw(p, k, choice)
		return
	if k.does.has("link"):
		_share_minds(p, k)
	if k.does.has("rumor"):
		_start_rumor(p, k, choice)
	if k.does.has("dream") and w.night() and life._rested(k, "dream", 20.0):
		_send_dream(p, k, choice)
	if choice in LifeTricks.HELPS:
		if k.does.has("confess"):
			_make_confess(p, k)
		if k.does.has("change_past"):
			_undo(p, k)
		if k.does.has("sense_hurt"):
			_find_dead(p, k)
		if k.does.has("carry"):
			_pick_up(p, k)
		if k.does.has("take_wounds") or k.does.has("teach") or k.does.has("awaken"):
			_give(p, k)
		_go_to_them(p, k)
	if choice in DARK or choice == "revenge":
		_spite(p, k, choice)


## They saw it, so they still see it: every detail a witness could give, and none that was not there.
func _remember(p: Object, k: Dictionary) -> void:
	for b: Dictionary in p.beliefs:
		if b.crime < 0 or b.source != "saw" or b.get("of", -1) < 0 or b.has("recalled") or b.looks.is_empty() or not b.has("real"):
			continue
		b.recalled = true
		var real: Dictionary = b.real  # how they looked then, whatever they look like now
		var fixed: Array = real.keys().filter(func(key: String) -> bool: return b.looks.get(key, "") != real[key] and w.rng.randf() < on(p, "recall"))
		if fixed.is_empty():
			continue
		for key: String in fixed:
			b.looks[key] = real[key]
		# "Every detail" is only so when everybody they saw there is clear to them.
		var all: bool = p.beliefs.all(func(o: Dictionary) -> bool: return o.ev != b.ev or o.source != "saw" or not o.has("real") or o.real.keys().all(func(key: String) -> bool: return o.looks.get(key, "") == o.real[key]))
		life._used(p, k, "recall", [], [b.ev], {"details": fixed, "all": all, "of": b.of, "others": p.beliefs.any(func(o: Dictionary) -> bool: return o.ev == b.ev and o.source == "saw" and o.get("of", -1) not in [-1, b.of]), "target": life._scene_place(w.plans[b.crime])})


## Today's power. It goes at the end of the day, and tomorrow there is another.
func _draw(p: Object, k: Dictionary, choice: String) -> void:
	var strength := maxi(1, roundi(KnownPowers.by(k, "random_power").strength * minf(1.0, on(p, "random_power"))))
	var id: String = habits.known.pick(choice, strength)
	if id in ["", k.id]:
		return
	var ev := life._used(p, k, "random_power", [], [], {"got": id, "at": strength})
	habits.fight.tricks.set_aside(p.id, w.tick + 14 * w.HOUR, ev)
	habits.known.give(p.id, id, strength, "drawn", ev)
	_state("away")[p.id].borrowed = id


func _share_minds(p: Object, k: Dictionary) -> void:
	for id: int in habits.teams.team_of(p.id).get("members", []):
		var o: Object = w.people[id]
		if id == p.id or o.status != "free" or LifeTricks._streets(life._far(o.pos, p.pos)) > on(p, "link"):
			continue
		for pair: Array in [[p, o], [o, p]]:
			for b: Dictionary in pair[0].beliefs:
				if b.crime < 0 or b.who < 0 or b.who == pair[1].id or b.sure < 0.35 or b.get("mask", -1) >= 0 or not w.crime.belief(pair[1], b.crime, b.who).is_empty():
					continue
				var ev := life._used(p, k, "link", [o.id], [b.get("rec_ev", b.ev)], {"who": b.who, "knew": pair[0].id}, o.pos)
				pair[1].beliefs.append({"ev": b.ev, "crime": b.crime, "of": b.who, "who": b.who, "sure": b.sure, "source": "told", "by": pair[0].id, "near": 0, "looks": b.looks.duplicate(), "rec_ev": ev})
				w.death.learned(pair[1], b.who, b.crime, ev)
				return


## A hero spreads what is true. Somebody with something to hide spreads a name that is not theirs.
func _start_rumor(p: Object, k: Dictionary, choice: String) -> void:
	for plan: Dictionary in w.plans:
		if plan.crime_ev < 0 or plan.step != "done" or plan.has("talked") or w.day() - w.events[plan.crime_ev].t / w.DAY > 6:
			continue
		var who := -1
		if choice in LifeTricks.HELPS:
			for b: Dictionary in p.beliefs:
				if b.crime == plan.id and b.who >= 0 and b.sure >= 0.5 and not w.crime._protects(p, b):
					who = b.who
		elif p.id in plan.crew:
			who = habits._most_disliked(p, plan.crew)
		if who < 0 or who == p.id:
			continue
		var near: Array = w.people.filter(func(o: Object) -> bool:
			return o.id not in [p.id, who] and o.status == "free" and not w.asleep(o) and o.id not in plan.crew and life._far(o.pos, p.pos) <= 40.0 and w.crime.belief(o, plan.id, who).is_empty())
		if near.is_empty():
			continue
		plan.talked = true
		near.sort_custom(func(a: Object, b: Object) -> bool: return life._far(a.pos, p.pos) < life._far(b.pos, p.pos))
		near = near.slice(0, roundi(on(p, "rumor")))
		var ev := life._used(p, k, "rumor", [who] + near.map(func(o: Object) -> int: return o.id), [plan.crime_ev], {"target": life._scene_place(plan), "right": who in plan.crew, "heard": near.size()})
		for o: Object in near:
			var b := {"ev": plan.crime_ev, "crime": plan.id, "of": who, "who": who, "sure": 0.3 + 0.004 * KnownPowers.by(k, "rumor").strength, "source": "told", "by": p.id, "near": 0, "looks": {}, "rec_ev": ev}
			o.beliefs.append(b)
			o.rel[who] = o.rel.get(who, 0.0) - 12.0
			w.talk._weigh(o, b)
			w.death.learned(o, who, plan.id, ev)
		return


## What somebody dreams is theirs to act on. The city's own dreams decide what they make of it.
func _send_dream(p: Object, k: Dictionary, choice: String) -> void:
	var tells := ""
	var to := -1
	var about := {}
	for o: Object in w.people:
		if tells != "" or o.id == p.id or o.status != "free" or not w.asleep(o) or w.dreams.has(o.id) or LifeTricks._streets(life._far(o.pos, p.pos)) > on(p, "dream") or w.rng.randf() < on(o, "strong_mind"):
			continue
		if choice in LifeTricks.HELPS:
			for c: Dictionary in w.cases:
				if c.open and o.id in w.plans[c.crime].crew and not w.crime.belief(p, c.crime).is_empty():
					tells = "guilt"
			for g: Dictionary in o.grudges:
				if tells == "" and not g.done and g.heat >= 0.6 and g.who >= 0 and g.who != o.id:
					tells = "peace"
					about = {"who": g.who}
		elif p.plan >= 0 and w.plans[p.plan].step in ["case", "crew", "tool", "wait"] and o.job == w.plans[p.plan].target:
			tells = "danger"
			about = {"place": o.job}
		if tells != "":
			to = o.id
	if to < 0:
		return
	about.force = 0.35 * KnownPowers.by(k, "dream").strength / 100.0
	about.ev = life._used(p, k, "dream", [to], [w.plans[p.plan].ev] if p.plan >= 0 else [], {"tells": tells}, w.people[to].pos)
	w.above.dream(to, tells, about)


## Near this person the truth comes out. Whoever has something on their conscience takes it to the police.
func _make_confess(p: Object, k: Dictionary) -> void:
	for c: Dictionary in w.cases:
		var plan: Dictionary = w.plans[c.crime]
		if not c.open or plan.step != "done":
			continue
		for id: int in plan.crew:
			var o: Object = w.people[id]
			if id == p.id or o.status != "free" or w.asleep(o) or not o.conscience.is_empty() or c.has("told_%d" % id) or o.role in ["officer", "detective"] \
					or LifeTricks._streets(life._far(o.pos, p.pos)) > on(p, "confess") or w.brawl.busy(o):
				continue
			c["told_%d" % id] = w.tick
			if w.rng.randf() < on(o, "strong_mind"):
				continue
			o.conscience = {"case": c.id, "ev": life._used(p, k, "confess", [id], [plan.crime_ev], {"target": life._scene_place(plan)}, o.pos)}
			return


## The money goes back to where it was, and nobody but them remembers it was ever gone. Only while all of it is still
## in the bag, nobody was hurt and nobody was locked up for it.
func _undo(p: Object, k: Dictionary) -> void:
	for plan: Dictionary in w.plans:
		if plan.step != "done" or plan.crime_ev < 0 or plan.loot_ev < 0 or plan.bag < 0 or p.id in plan.crew or plan.has("undone") or plan.get("killed", []).size() > 0:
			continue
		if w.tick - w.events[plan.crime_ev].t > on(p, "change_past") * w.HOUR or w.crime.belief(p, plan.id).is_empty() or w.items[plan.bag].cash < plan.loot:
			continue
		var c: Array = w.cases.filter(func(x: Dictionary) -> bool: return x.crime == plan.id)
		if _left_marks(plan) or c.any(func(x: Dictionary) -> bool: return not x.arrested.is_empty()) or w.items[plan.bag].holder >= 0:
			continue
		var bag: Dictionary = w.items[plan.bag]
		var ev := life._used(p, k, "change_past", [], [plan.crime_ev], {"target": plan.target, "hours": ceili((w.tick - w.events[plan.crime_ev].t) / float(w.HOUR))})
		var amt: int = w.pay(["i", bag.id], ["l", plan.target], bag.cash)
		w.events[ev].d.amt = amt
		plan.undone = ev
		bag.kind = "nothing, once a bag of cash"
		w.give(bag, -1, plan.target, ev)
		for x: Dictionary in c:
			x.open = false
			x.end = "undone"
		if w.places[plan.target].loss_ev == plan.loot_ev:
			w.places[plan.target].loss_ev = -1
		for o: Object in w.people:
			if o.id != p.id:
				o.beliefs = o.beliefs.filter(func(b: Dictionary) -> bool: return b.crime != plan.id)
		return


## Somebody still hurt from it, or something still broken. That much cannot be made not to have happened.
func _left_marks(plan: Dictionary) -> bool:
	if w.smashed.any(func(b: Dictionary) -> bool: return b.place == plan.target and b.ev >= plan.crime_ev):
		return true
	for e: Dictionary in w.events.slice(plan.crime_ev):
		if e.d.get("dmg", 0) > 0 and e.who.size() > 0 and (e.place == plan.target or e.who.any(func(id: int) -> bool: return id in plan.crew)) and w.people[e.who[-1 if e.kind == "blow" else 0]].injury > 0.0:
			return true
	return false


func _find_dead(p: Object, k: Dictionary) -> void:
	for q: Object in w.people:
		if q.status != "dead" or q.found or LifeTricks._streets(life._far(q.pos, p.pos)) > on(p, "sense_hurt"):
			continue
		var plan: Dictionary = w.death._killing(q)
		if not plan.is_empty() and p.id in plan.crew:
			continue
		if _state("felt").has(q.id):
			continue
		_state("felt")[q.id] = p.id
		var ev := life._used(p, k, "sense_hurt", [q.id], [q.died_ev], {"metres": int(life._far(q.pos, p.pos) * w.TILE_METRES)}, q.pos)
		if not plan.is_empty():
			life.warn(p, {"body": q.id, "ev": ev})
		return


## Things a friend gets to keep: fewer wounds, a few good moves, or a power.
func _give(p: Object, k: Dictionary) -> void:
	for o: Object in w.people:
		if o.id == p.id or o.status != "free" or w.asleep(o) or w.brawl.busy(o) or not w.reached(p, o):
			continue
		if k.does.has("take_wounds") and o.injury >= 15.0 and p.injury < 35.0 and o.hurt_ev >= 0 and life._rested(k, "take_wounds", 2.0):
			var takes: float = minf(o.injury * on(p, "take_wounds"), 60.0 - p.injury)
			var ev := life._used(p, k, "take_wounds", [o.id], [o.hurt_ev], {"dmg": int(takes)}, o.pos)
			o.injury -= takes
			p.injury += takes * 0.8
			p.hurt_ev = ev
			return
		if p.rel.get(o.id, 0.0) < 45.0 or o.role in ["officer", "detective"]:
			continue
		var most: float = on(p, "teach") * 6.0
		if k.does.has("teach") and _state("taught").get(o.id, 0.0) < most and life._rested(k, "teach", 20.0):
			_state("taught")[o.id] = minf(most, _state("taught").get(o.id, 0.0) + maxf(0.3, most / 4.0))
			life._used(p, k, "teach", [o.id], [], {"skill": snappedf(_state("taught")[o.id] / 6.0, 0.01)}, o.pos)
			return
		if k.does.has("awaken") and p.rel.get(o.id, 0.0) >= 60.0 and _known(o).is_empty() and not _state("roles").has(o.id) and not o.get("visitor") and life._rested(k, "awaken", 60.0 * 24.0) \
				and p.beliefs.any(func(b: Dictionary) -> bool: return b.crime >= 0):
			var strength := roundi(on(p, "awaken"))
			var id: String = habits.known.pick("protect", strength)
			if id != "":
				var ev := life._used(p, k, "awaken", [o.id], [], {"got": id, "at": strength}, o.pos)
				habits.known.give(o.id, id, strength, "given", ev)
				habits._take_role(o.id, life._choice(p), ev)
				return


## What somebody without much of a conscience does to people they cannot stand, or can use.
func _spite(p: Object, k: Dictionary, choice: String) -> void:
	for effect: String in ["curse", "sickness", "tempt"]:
		if not k.does.has(effect) or not life._rested(k, effect, 24.0):
			continue
		for o: Object in w.people:
			if o.id == p.id or o.status != "free" or w.brawl.busy(o) or life._far(o.pos, p.pos) > (10.0 if KnownPowers.from_afar(KnownPowers.by(k, effect).id) else 2.0) or not w.can_see(p, o.pos):
				continue
			if effect == "tempt":
				if choice not in DARK or o.honesty < 0.25 or o.role in ["officer", "detective"] or w.life.shortfall(o) <= 0 or w.rng.randf() < on(o, "strong_mind"):
					continue
				life._used(p, k, effect, [o.id], [], {"less": snappedf(on(p, "tempt"), 0.01)}, o.pos)
				o.honesty = maxf(0.02, o.honesty - on(p, "tempt"))
				return
			var grudge: Array = p.grudges.filter(func(g: Dictionary) -> bool: return g.who == o.id and not g.done)
			if grudge.is_empty() or not useful(p, o, effect):
				continue
			var ev := life._used(p, k, effect, [o.id], [grudge[0].ev], {"days": snappedf(on(p, effect), 0.1)}, o.pos)
			var hit: Array = [o]
			if k.does.has("everyone"):  # and those closest to them
				hit += w.people.filter(func(q: Object) -> bool: return q.id != p.id and q.status == "free" and q.id != o.id and (o.rel.get(q.id, 0.0) >= 60.0 or q.home == o.home) and (effect != "sickness" or can_catch(q))).slice(0, roundi(on(p, "everyone")) - 1)
				w.events[ev].d.everyone = hit.slice(1).map(func(q: Object) -> int: return q.id)
			for q: Object in hit:
				if effect == "sickness":
					infect(q, p.id, on(p, effect), ev)
				else:
					_state("cursed")[q.id] = {"until": w.tick + int(on(p, effect) * w.DAY), "ev": ev, "by": p.id, "day": -1}
			grudge[0].heat -= 0.4
			grudge[0].done = grudge[0].heat < 0.6
			return


# --- during a robbery ---

## Asked by LifeTricks for the ones who rob. True if they did it.
func in_crime(p: Object, k: Dictionary, effect: String, plan: Dictionary, chased: Array) -> bool:
	match effect:
		"snow":
			if plan.step != "flee" or w.sky.kind == "snow":
				return false
			_let_it_snow(p, k, [plan.crime_ev])
		"slick":
			if plan.step != "flee" or chased.is_empty() or w.map.place_of(p.pos) >= 0:
				return false
			var at: Vector2i = chased[0].pos
			life._zone("slick", at, 4.0 + KnownPowers.by(k, "slick").strength / 12.0, on(p, "slick"), life._used(p, k, effect, [chased[0].id], [plan.crime_ev], {"metres": int(8.0 + KnownPowers.by(k, "slick").strength / 6.0)}, at))
		"hide_others":
			var crew: Array = plan.crew.filter(func(id: int) -> bool: return id != p.id and w.people[id].status == "free" and not _state("unseen").has(id) and life._far(w.people[id].pos, p.pos) <= 10.0)
			crew = crew.slice(0, roundi(on(p, effect)))
			if plan.step != "flee" or crew.is_empty():
				return false
			var ev := life._used(p, k, effect, crew, [plan.crime_ev], {"minutes": 5.0 + KnownPowers.by(k, effect).strength * 0.3})
			for id: int in crew + [p.id]:
				_state("unseen")[id] = {"until": w.tick + FightTricks.share(5.0 + KnownPowers.by(k, effect).strength * 0.3), "ev": ev}
		"hide":
			if plan.step != "flee" or chased.is_empty() or _state("unseen").has(p.id) or chased.any(func(o: Object) -> bool: return w.can_see(o, p.pos)):
				return false
			var minutes := minf(on(p, effect), 15.0)
			_state("unseen")[p.id] = {"until": w.tick + FightTricks.share(minutes), "ev": life._used(p, k, effect, [], [plan.crime_ev], {"minutes": minutes})}
			_state("folded")[p.id] = w.tick + FightTricks.share(minutes)
	return true


func _let_it_snow(p: Object, k: Dictionary, causes: Array) -> void:
	var ev := life._used(p, k, "snow", [], causes, {"hours": snappedf(on(p, "snow"), 0.1)})
	w.sky = {"kind": "snow", "until": w.tick + maxi(1, int(on(p, "snow") * w.HOUR)), "ev": ev, "sent": true}


## Asked for the ones who would stop it. True if they did it.
func against_crime(p: Object, k: Dictionary, r: Object, plan: Dictionary, did: Dictionary) -> bool:
	if k.does.has("peace") and plan.step == "act" and not did.has("peace"):
		did.peace = w.tick
		life._zone("peace", r.pos, 8.0 + KnownPowers.by(k, "peace").strength / 10.0, on(p, "peace"), life._used(p, k, "peace", [r.id], [plan.crime_ev], {"minutes": on(p, "peace"), "target": plan.target}, r.pos))
		return true
	if k.does.has("slick") and plan.step == "flee" and w.map.place_of(r.pos) < 0 and not did.has("slick"):
		did.slick = w.tick
		life._zone("slick", r.pos, 4.0 + KnownPowers.by(k, "slick").strength / 12.0, on(p, "slick"), life._used(p, k, "slick", [r.id], [plan.crime_ev], {"metres": int(8.0 + KnownPowers.by(k, "slick").strength / 6.0)}, r.pos))
		return true
	if k.does.has("snow") and plan.step == "flee" and w.sky.kind != "snow" and not did.has("snow"):
		did.snow = w.tick
		_let_it_snow(p, k, [plan.crime_ev])
		return true
	return false


## Whoever takes over another body leaves their own lying there until they have settled in.
func leaves_body(by: Object, who: Object, ev: int) -> void:
	var k := _known(by)
	if on(by, "possess") <= 0.0 or by.status != "free":
		return
	var minutes := minf(on(by, "possess"), EMPTY_MINUTES)
	var mine := life._used(by, k, "possess", [who.id], [ev], {"minutes": minutes}, who.pos)
	_state("stuck")[by.id] = {"kind": "empty", "until": w.tick + FightTricks.share(minutes), "by": by.id, "ev": mine, "hard": 1000.0}


## Back from the dead, and stronger for it. Returns the points gained.
func after_death(p: Object) -> int:
	var k := _known(p)
	if on(p, "come_back") <= 0.0 or k.strength >= 100:
		return 0
	var more: int = mini(100 - k.strength, maxi(1, roundi(on(p, "come_back"))))
	habits.known.set_strength(p.id, k.strength + more)
	return more


# --- telling it ---

const DREAMS := {"guilt": "what they did", "peace": "letting an old anger go", "danger": "something bad coming to where they work", "anger": "an enemy"}


static func tell(e: Dictionary, name: String, other: String, place: String, use: String) -> String:
	match e.kind:
		"well_again": return "%s is well again%s." % [name, ", with help from the clinic" if e.d.clinic else ""]
		"caught_it": return "%s catches the sickness from %s." % [name, other]
		"set_down": return "%s sets %s down at the clinic." % [name, other] if e.d.there else "%s has to set %s down on the way." % [name, other]
		"luck_turns": return "%s's bad luck is over." % name
		"mishap": return "%s stumbles over nothing and gets hurt. The curse is still on them." % name
		"came_back": return "%s is back in the world after %d minutes, right where they vanished." % [name, e.d.minutes]
	match e.d.effect:
		"recall": return "%s goes over what they saw %s, and remembers the %s%s right%s." % [name, LifeTricks.at(place), " and the ".join(e.d.details), " of one of the people there" if e.d.get("others", false) else "", ". Now they have every detail" if e.d.all else ""]
		"random_power": return "%s has a different power today: %s, at %d out of 100." % [name, KnownPowers.name_of(e.d.got).to_lower(), e.d.at]
		"link": return "%s and %s share a thought, and now both know a name." % [name, other]
		"rumor": return "%s starts a story with \"%s\", and %d %s that %s was behind what happened %s.%s" % [name, use, e.d.heard, "person hears" if e.d.heard == 1 else "people hear", other, LifeTricks.at(place), "" if e.d.right else " It is a lie."]
		"dream": return "%s goes into %s's sleep. They dream of %s." % [name, other, DREAMS[e.d.tells]]
		"confess": return "%s is near, and %s can no longer keep quiet about what happened %s." % [name, other, LifeTricks.at(place)]
		"change_past": return "%s goes back %d hours, and nobody ever robs %s. Only %s remembers." % [name, e.d.hours, place, name]
		"sense_hurt": return "%s feels a death %s away. It is %s." % [name, CityPowers.feet(e.d.metres), other]
		"take_wounds": return "%s takes %s's wounds onto themselves." % [name, other]
		"teach": return "%s shows %s how to fight." % [name, other]
		"awaken": return "%s wakes a power in %s, for good: %s, at %d out of 100." % [name, other, KnownPowers.name_of(e.d.got).to_lower(), e.d.at]
		"tempt": return "%s talks to %s about money, and %s cares a little less about what is right." % [name, other, other]
		"carry": return "%s picks %s up and carries them to %s." % [name, other, place]
		"curse": return "%s puts a curse on %s%s." % [name, other, _and_more(e)]
		"sickness": return "%s makes %s ill%s." % [name, other, _and_more(e)]
		"snow": return "%s fills the streets with snow." % name
		"slick": return "%s makes the street under %s too slippery to stand on." % [name, other]
		"hide_others": return "%s and everyone with them vanish." % name
		"hide": return "%s folds away out of sight for %d minutes." % [name, ceili(e.d.minutes)]
		"peace": return "%s raises a hand, and nobody can hurt anybody at %s." % [name, place]
		"possess": return "%s moves into %s, and their own body drops where it stood." % [name, other]
		"good_driver": return "%s swerves, and just misses %s." % [name, other]
	return ""


static func _and_more(e: Dictionary) -> String:
	var more: int = e.d.get("everyone", []).size()
	return "" if more == 0 else " and %d %s close to them" % [more, "person" if more == 1 else "people"]
