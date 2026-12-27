extends RefCounted
## What people say out loud. Like story.gd it only reads: it changes nothing and rolls none of the city's dice.
## Every line starts from an event, and everything a line claims is looked up at that moment and remembered with it
## in `on`: the events it rests on. Nobody can bring up something they did not see, do or hear about.
## A line is {who, to, words, on, loud, thought, weight}. to is -1 when they speak to nobody. weight says how much it matters, 1 to 3.

const POOLS: Dictionary = preload("res://sim/lines.gd").POOLS
const DAY := 17280
const HARSH := 11            # a blow that leaves a mark

## Events with a fixed exchange: [who speaks, to whom, which pool]. The numbers are places in e.who.
const TALKS := {
	"threat": [[0, 1, "threat.a"], [1, 0, "threat.b"]], "cleaned_out": [[0, 1, "cleaned_out.a"], [1, 0, "cleaned_out.b"]],
	"shark_loan": [[0, 1, "shark_loan.a"], [1, 0, "shark_loan.b"]], "friend_loan": [[0, 1, "friend_loan.a"], [1, 0, "friend_loan.b"]],
	"friend_refused": [[0, 1, "friend_refused.a"], [1, 0, "friend_refused.b"]], "joined": [[0, 1, "joined.a"], [1, 0, "joined.b"]],
	"refused_job": [[0, 1, "refused_job.a"], [1, 0, "refused_job.b"]], "panicked": [[0, -1, "panicked.a"]],
	"called": [[0, -1, "called.a"]], "arrived": [[0, -1, "arrived.a"]], "chase": [[0, 1, "chase.a"]], "lost_chase": [[0, -1, "lost_chase.a"]],
	"recognised": [[0, -1, "recognised.a"]], "questioned": [[0, 1, "questioned.a"], [1, 0, "questioned.b"]], "confessed": [[0, 1, "confessed.a"], [1, 0, "confessed.b"]],
	"let_go": [[0, 1, "let_go.a"], [1, 0, "let_go.b"]], "arrest": [[0, 1, "arrest.x"], [1, 0, "arrest.y"]], "mask_visit": [[0, 1, "mask_visit.a"], [1, 0, "mask_visit.b"]],
	"believed": [[0, 1, "believed.a"], [1, 0, "believed.b"]], "gave_back": [[0, 1, "gave_back.a"], [1, 0, "gave_back.b"]], "found_body": [[0, -1, "found_body.a"]],
	"blames": [[0, -1, "blames.a"]], "rumor": [[0, 1, "rumor.a"], [1, 0, "rumor.b"]], "lie": [[0, 1, "lie.a"], [1, 0, "lie.b"]],
	"told_of_mask": [[0, 1, "told_of_mask.a"], [1, 0, "told_of_mask.b"]], "mask_named": [[0, -1, "mask_named.a"]], "mask_up": [[0, -1, "mask_up.a"]],
	"has_power": [[0, -1, "has_power.a"]], "awakened": [[0, -1, "awakened.a"]], "power_surge": [[0, -1, "power_surge.a"]], "second_power": [[0, -1, "second_power.a"]],
	"teamed_up": [[0, 1, "teamed_up.a"], [1, 0, "teamed_up.b"]], "called_hero": [[0, -1, "called_hero.a"]], "react": [[0, -1, "react.a"]],
	"pulls_away": [[0, 1, "pulls_away.a"], [1, 0, "pulls_away.b"]], "helped_up": [[0, 1, "helped_up.a"], [1, 0, "helped_up.b"]], "sells_film": [[0, 1, "sells_film.a"], [1, 0, "sells_film.b"]],
	"fight_call": [[0, -1, "fight_call.a"]], "fight_law": [[0, -1, "fight_law.a"]], "brake": [[0, -1, "brake.a"]], "car_hit": [[0, 1, "car_hit.a"]],
	"dug_out": [[1, 0, "dug_out.b"], [0, 1, "dug_out.a"]], "asks_damage": [[0, 1, "asks_damage.a"], [1, 0, "asks_damage.b"]],
	"demand": [[0, 1, "demand.a"], [1, 0, "demand.b"]], "fired_rumor": [[1, 0, "fired_rumor.b"], [0, 1, "fired_rumor.a"]],
	"escapes": [[0, -1, "escapes.a"]], "taken_back": [[0, 1, "taken_back.a"], [1, 0, "taken_back.b"]], "released": [[0, -1, "released.a"]],
}
## Said to nobody, only in their own head. The view draws these as thoughts, so nobody seems to give a secret away.
const THOUGHTS := ["recognised.a", "has_power.a", "mask_up.a", "blames.a", "called_hero.a", "awakened.a", "power_surge.a", "second_power.a", "released.a"]
const WEIGHTY := ["has_power", "awakened", "second_power", "holdup", "loot", "mask_visit", "arrest", "found_body", "confessed", "collapse", "groans", "threat", "gave_back", "unmasked"]

var w
var story
var _used := {}              # line -> how often it was said, so the city does not repeat itself


func _init(world, teller) -> void:
	w = world
	story = teller


# ---- what the view asks for

## The words before the first blow: the one who came, the other, and the last word.
func opening(f: Dictionary) -> Array:
	var e: Dictionary = w.events[f.start]
	var a = w.people[f.a]
	var b = w.people[f.b]
	var kind: String = f.over if POOLS.has(f.over + ".a") else "any"
	var order: Array = [[b, a, "b"], [a, b, "a"], [b, a, "c"]] if kind == "arrest" else [[a, b, "a"], [b, a, "b"], [a, b, "c"]]
	if kind == "robbery": order.pop_front()      # "nobody move" has been said: the clerk says no, and the robber answers
	var out := []
	for s in order: _say(out, e, s[0], s[1], "%s.%s" % [kind, s[2]], f, 3)
	return out


## What an event makes people say. Empty when nobody has anything to say, or nobody who could.
func said(e: Dictionary) -> Array:
	var out := []
	match e.kind:
		"blow": _of_blow(out, e, _fight_of(e))
		"fight_move": _of_move(out, e, _fight_of(e))
		"fight": _of_end(out, e)
		"bystander":
			var f := _fight_of(e)
			_say(out, e, w.people[e.who[0]], null, "bystander.hurt", f, 3)
			_say(out, e, w.people[e.who[1]], null, "bystander.me", f, 2)
		"car_thrown": _of_car(out, e, _fight_of(e))
		"broken_up": _say(out, e, w.people[e.who[0]], w.people[e.who[1]], "broken_up", {}, 3)
		"smashed":
			var owner: int = w.places[e.place].owner if e.place >= 0 else -1
			if owner >= 0 and owner in w.events[e.causes[0]].seen and owner not in e.who and _hear(e, owner) and (e.who.is_empty() or w.can_see(w.people[owner], w.people[e.who[0]].pos)): _say(out, e, w.people[owner], null, "smashed.owner", {}, 2)
		"holdup", "loot", "stalled", "interrupted": _of_robbery(out, e)
		"unmasked", "groans", "collapse":
			var who = _onlooker(e, w.people[e.who[0]].pos if not e.who.is_empty() else w.places[e.place].front, e.who)
			if who != null: _say(out, e, who, null, e.kind + ".x", {}, 3)
		_:
			for s in TALKS.get(e.kind, []):
				if s[0] < e.who.size(): _say(out, e, w.people[e.who[s[0]]], w.people[e.who[s[1]]] if s[1] >= 0 and s[1] < e.who.size() else null, s[2], {}, 2 if e.kind in WEIGHTY else 1)
	return out


# ---- in a fight

func _fight_of(e: Dictionary) -> Dictionary:
	for i in range(w.fights.size() - 1, -1, -1):
		if w.fights[i].start in e.causes or w.fights[i].last in e.causes: return w.fights[i]
	return {}


func _of_blow(out: Array, e: Dictionary, f: Dictionary) -> void:
	var d: Dictionary = e.d
	var me = w.people[e.who[0]]
	var foe = w.people[e.who[1]]
	if d.has("known"):
		# The first time the other one sees it, it stops everybody short. After that it is only another blow.
		var again := _knew_power(foe, me, e)
		if not again and d.move != "dodge":
			if d.hit or d.move == "power": _say(out, e, foe, me, "power.foe", f, 3)
			_say(out, e, me, foe, "power.me", f, 2)
			if _has_power(foe) and out.size() < 2: _say(out, e, foe, me, "power.both", f, 2)
			var near = _onlooker(e, me.pos, e.who)
			if near != null: _say(out, e, near, null, "power.crowd", f, 2)
			return
	if d.get("both", false): return          # two blows in the same moment leave nobody any breath
	match d.move:
		"catch":
			_say(out, e, foe, me, "catch.me", f, 2)
			if _one_in(e, 2): _say(out, e, me, foe, "catch.foe", f, 2)
		"block" when _one_in(e, 4): _say(out, e, foe, me, "catch.me", f, 1)
		"clash": _say(out, e, me if _pick_of(e, 2) == 0 else foe, foe if _pick_of(e, 2) == 0 else me, "clash.me", f, 2)
		"dodge":
			if _one_in(e, 3): _say(out, e, me, foe, "dodge", f, 1)
		"disarm":
			if d.hit:
				_say(out, e, me, foe, "disarm.me", f, 3)
				_say(out, e, foe, me, "disarm.foe", f, 2)
		"draw":
			_say(out, e, me, foe, "draw.me", f, 2)
			_say(out, e, foe, me, "draw.foe", f, 2)
		"shoot": _say(out, e, foe, me, "shoot.hit" if d.hit else "shoot.miss", f, 3)
		"clinch", "grab", "pin", "takedown", "tackle":
			if d.hit and _one_in(e, 3): _say(out, e, me, foe, "hold.me", f, 1)
			elif d.hit and _one_in(e, 2): _say(out, e, foe, me, "hold.foe", f, 1)
		"break_free":
			if d.hit and _one_in(e, 2): _say(out, e, me, foe, "free", f, 1)
		"surrender": _say(out, e, me, foe, "surrender", f, 3)
		"flee":
			if d.hit:
				_say(out, e, me, foe, "flee.me", f, 2)
				_say(out, e, foe, me, "flee.foe", f, 2)
		"smash", "hurl":
			if d.hit and d.has("thing"):
				_say(out, e, me, foe, "swing.me", f, 2)
				if _one_in(e, 2): _say(out, e, foe, me, "swing.foe", f, 1)
		_ when d.hit and not d.get("through", []).is_empty():
			_say(out, e, foe, me, "wall.foe", f, 3)
			_say(out, e, me, foe, "wall.me", f, 3)
		_ when d.hit and d.dmg >= HARSH:
			if _one_in(e, 2): _say(out, e, me, foe, "hit.me", f, 2)
			else: _say(out, e, foe, me, "hit.foe", f, 2)
		_ when d.hit and d.dmg > 0 and _one_in(e, 5): _say(out, e, me, foe, "hit.me", f, 1)


func _of_move(out: Array, e: Dictionary, f: Dictionary) -> void:
	var me = w.people[e.who[0]]
	var foe = w.people[e.who[1]]
	match e.d.what:
		"cornered": _say(out, e, me, foe, "cornered", f, 3)
		"up" when f.hurt[me.id] > 8.0 and _one_in(e, 2): _say(out, e, me, foe, "up", f, 2)
		"shout": _say(out, e, me, foe, "shout", f, 3)
		"help": _say(out, e, w.people[e.d.who], me, "help.me", f, 3)
		"lift":
			_say(out, e, me, foe, "lift.me", f, 2)
			_say(out, e, foe, me, "lift.foe", f, 3)
		"take_off" when not _knew_power(foe, me, e):
			_say(out, e, foe, me, "fly.foe", f, 3)
			var near = _onlooker(e, me.pos, e.who)
			if near != null: _say(out, e, near, null, "fly.crowd", f, 2)


func _of_car(out: Array, e: Dictionary, f: Dictionary) -> void:
	_say(out, e, w.people[e.who[0]], w.people[e.who[1]], "car.me", f, 3)
	_say(out, e, w.people[e.who[1]], w.people[e.who[0]], "car.foe", f, 3)
	var owner: int = e.who[2] if e.who.size() > 2 else -1
	if owner >= 0 and owner not in e.who.slice(0, 2) and w.can_see(w.people[owner], w.people[e.who[0]].pos): _say(out, e, w.people[owner], null, "car.owner", f, 3)
	else:
		var near = _onlooker(e, w.people[e.who[1]].pos, e.who)
		if near != null: _say(out, e, near, null, "car.crowd", f, 2)


## The last words, and whoever was there to see it.
func _of_end(out: Array, e: Dictionary) -> void:
	var f := _fight_of(e)
	if e.d.winner < 0:
		if e.d.how != "broken_up": _say(out, e, w.people[e.who[_pick_of(e, 2)]], w.people[e.who[1 - _pick_of(e, 2)]], "even", f, 2)
		return
	var won = w.people[e.d.winner]
	var lost = w.people[e.d.loser]
	if e.d.how == "fled": _say(out, e, won, lost, "win", f, 3)
	else:
		if e.d.how in ["gave_up", "pinned", "made_point", "worn_out"]: _say(out, e, lost, won, "lose", f, 3)
		_say(out, e, won, lost, "win", f, 3)
	if lost.status == "dead":
		for p in w.people:
			if p.id != won.id and w.death.close(p, lost) and w.can_see(p, lost.pos):
				_say(out, e, p, null, "after.close", f, 3)
				return
	if e.d.over == "stop" and e.d.winner == e.who[0]:
		var plan: Dictionary = w.plans[f.after.plan]
		for id in _behind_counter(plan):
			if id not in e.who and w.can_see(w.people[id], won.pos) and _say(out, e, w.people[id], won, "after.clerk", f, 3): return
	var near = _onlooker(e, lost.pos, e.who)
	if near != null: _say(out, e, near, null, "after.crowd", f, 2)


func _of_robbery(out: Array, e: Dictionary) -> void:
	var robber = w.people[e.who[0]]
	match e.kind:
		"holdup":
			if e.d.tool == "note": return          # nothing is said out loud
			var staff: Array = e.d.staff.filter(func(id): return _able(w.people[id]))
			_say(out, e, robber, w.people[staff[0]] if not staff.is_empty() else null, "holdup.a", {}, 3)
			if not staff.is_empty(): _say(out, e, w.people[staff[0]], robber, "holdup.b", {}, 3)
		"loot":
			if e.d.clerk >= 0:
				_say(out, e, w.people[e.d.clerk], robber, "loot.b", {}, 3)
				_say(out, e, robber, w.people[e.d.clerk], "loot.a", {}, 3)
			elif e.who.size() > 1: _say(out, e, robber, w.people[e.who[1]], "loot.alone", {}, 2)
		"stalled":
			_say(out, e, robber, null, "stalled.a", {}, 2)
			var hold: Dictionary = w.events[e.causes[0]]
			if hold.kind == "holdup": _say(out, e, w.people[hold.who[0]], robber, "stalled.b", {}, 2)
		"interrupted":
			_say(out, e, w.people[e.who[-1]], robber, "interrupted.a", {}, 2)
			_say(out, e, robber, null, "interrupted.b", {}, 2)


func _behind_counter(plan: Dictionary) -> Array:
	return w.events[plan.crime_ev].d.get("staff", []) if plan.crime_ev >= 0 else []


# ---- who may speak

## Awake, on their feet or at least conscious, and not in a place where no sound carries.
func _able(p) -> bool:
	if p.status in ["dead", "away", "trapped"] or p.act.get("k", "") == "down" or w.asleep(p): return false
	return p.pos.x >= 0 and not w.habits.life.silent(p.pos) and not w.powers.state.stuck.has(p.id)


## Somebody who is near enough to call out about it and really sees it. Those who stopped to watch come first.
func _onlooker(e: Dictionary, at: Vector2i, but: Array):
	var best = null
	var top := 26.0
	for p in w.people:
		if p.id in but or p.status != "free" or p.hidden or p.act.has("car") or p.act.get("k", "") in ["fight", "rob", "flee", "prowl", "swoop"] or not _able(p): continue
		var far: float = w.map.apart(p.pos, at) - (8.0 if p.act.get("k", "") in ["watch", "take_cover", "run_off"] else 0.0) + 4.0 * _said_by.get(p.id, 0)
		if far < top and w.can_see(p, at):
			top = far
			best = p
	if best != null: _said_by[best.id] = _said_by.get(best.id, 0) + 1
	return best

var _said_by := {}


func _hear(e: Dictionary, id: int) -> bool: return id in e.who or w.map.apart(w.people[id].pos, w.people[e.who[0]].pos) < 26.0


# ---- what is true of this moment

## The name somebody would call another by: only one they really know. "" when they do not.
func calls(me, foe) -> String:
	if foe == null: return ""
	if foe.hidden: return mask_name(me, foe)
	if me.rel.has(foe.id) or me.home == foe.home and foe.home >= 0 or me.job == foe.job and foe.job >= 0: return story.n(foe.id)
	return "officer" if foe.role == "officer" else ""


## What the city calls the mask, if this person has heard it.
func mask_name(me, foe) -> String:
	return "" if _heard_of(me, foe) < 0 else _title(w.personas[foe.persona].name)


func _title(name: String) -> String: return name.substr(0, 1).to_upper() + name.substr(1)


## The event this person knows the name of that mask from, or -1.
func _heard_of(me, foe) -> int:
	if foe.persona < 0 or not foe.hidden: return -1
	var x: Dictionary = w.personas[foe.persona]
	if x.name == "": return -1
	var ev: int = w.powers.state.get("names", {}).get(x.id, {}).get("know", {}).get(me.id, -1)
	for e in w.events if ev < 0 else []:
		if e.kind == "mask_named" and e.who[0] == me.id and e.who[1] == foe.id: ev = e.id
	return ev


func _has_power(p) -> bool: return w.powers.state.known.has(p.id) or not w.powers.powers_of(p.id).is_empty()


## They have been shown this power before, or know of it because it is their own housemate's.
func _knew_power(me, foe, now: Dictionary) -> bool:
	for i in range(now.id - 1, -1, -1):
		var e: Dictionary = w.events[i]
		if e.who.is_empty() or e.who[0] != foe.id: continue
		if e.kind == "blow" and e.d.has("known") and (e.who[1] == me.id or me.id in e.seen): return true
		if e.kind == "fight_move" and e.d.what == "take_off" and e.who[1] == me.id: return true
	return false


func manner(p) -> String:
	var of := {"hot": p.temper, "cold": 0.55 * (1.0 - p.temper) + 0.55 * p.nerve, "scared": 1.05 - p.nerve, "dry": 0.95 * p.sharp, "warm": 0.45 * p.honesty + 0.5 * p.loyalty}
	var best := "hot"
	for k in of:
		if of[k] > of[best]: best = k
	return best


## "yesterday", "3 days ago". Never closer than the calendar allows.
func _when(t: int) -> String:
	var days: int = w.day() - t / DAY
	return "earlier today" if days == 0 else "yesterday" if days == 1 else "%d days ago" % days


## "tomorrow", "in three days".
func _later(day: int) -> String:
	var n: int = day - w.day()
	return "today" if n <= 0 else "tomorrow" if n == 1 else "in %d days" % n


func _nth(n: int) -> String:
	return ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"][n] if n <= 10 else str(n)


## Everything that is so and that the speaker knows. name -> [words, the events it rests on]. A flag has no words.
func facts(me, foe, e: Dictionary, f: Dictionary) -> Dictionary:
	var t := {manner(me): ["", []]}
	var here := [e.id]
	var flag := func(name: String, yes: bool, on := here) -> void: if yes: t[name] = ["", on]
	var fact := func(name: String, words, on := here) -> void: if str(words) != "": t[name] = [str(words), on]
	if foe != null:
		fact.call("foe", calls(me, foe) if not foe.hidden else "")
		var known := _heard_of(me, foe)
		if known >= 0: fact.call("mask", mask_name(me, foe), [known])
		if foe.persona >= 0 and foe.hidden:
			flag.call("newmask", known < 0)
			for b in me.beliefs:
				if b.get("mask", -1) == foe.persona and b.who == foe.id and b.sure >= 0.75:
					fact.call("face", story.n(foe.id), [b.rec_ev])
					flag.call("knowsface", true, [b.rec_ev])
	flag.call("mask_me", me.persona >= 0 and me.hidden)
	flag.call("law_me", me.role in ["officer", "detective"] and not me.hidden)
	flag.call("guard", me.role == "bank guard")
	flag.call("record", me.record > 0)
	flag.call("lostjob", me.job < 0 and me.lost_job_ev >= 0, [me.lost_job_ev])
	flag.call("nothing", me.cash == 0)
	flag.call("grudges", me.grudges.any(func(g): return not g.done and g.who >= 0))
	flag.call("protect", w.powers.state.roles.get(me.id, {}).get("choice", "") == "protect")
	fact.call("clock", story.clock(w.tick))
	_from_event(t, me, foe, e, flag, fact)
	if not f.is_empty() and foe != null and foe.id in [f.a, f.b] and me.id in [f.a, f.b]: _from_fight(t, me, foe, e, f, flag, fact)
	if e.kind == "fight": _from_end(t, me, foe, e, f, flag, fact)
	if not f.is_empty(): flag.call("gun", f.shot, [f.scary] if f.get("scary", -1) >= 0 else here)
	for k in t.keys():         # and nobody brings up what they cannot know
		if not t[k][1].all(func(id): return id == e.id or id < 0 or knows(me, w.events[id])): t.erase(k)
	return t


## They took part in it, saw it, were told of it, or it was done to them.
func knows(p, e: Dictionary) -> bool:
	if p.id in e.who or p.id in e.seen or p.id in e.d.get("staff", []) or p.id in e.d.get("others", []) or e.d.get("clerk", -1) == p.id: return true
	if p.beliefs.any(func(b): return b.ev == e.id or b.get("rec_ev", -1) == e.id): return true
	if w.powers.state.get("names", {}).values().any(func(n): return n.get("know", {}).get(p.id, -1) == e.id): return true
	return e.kind == "weather" or p.role in ["officer", "detective"] and e.kind in ["holdup", "broke_in", "death"]       # the police have the case


## The event speaks for itself: yes-or-no answers become flags, sums become words.
func _from_event(t: Dictionary, me, foe, e: Dictionary, flag: Callable, fact: Callable) -> void:
	var d: Dictionary = e.d
	for k in ["owes", "broke", "late", "sent", "doubt", "saw", "shared", "loud", "again"]:
		if d.get(k) is bool: flag.call(k, d[k])
	for k in ["how", "basis", "choice"]:
		if d.get(k) is String: flag.call(d[k], d[k] != "")
	for k in ["amt", "owe"]:
		if d.has(k): fact.call(k, story.money(d[k]))
	for k in ["name", "coat"]:
		if d.get(k) is String: fact.call(k, _title(d[k]) if k == "name" else d[k])
	if d.get("known") is String and e.kind == "blow": for p in d.get("power", []): flag.call("p_" + str(p), d.hit or p in ["speed", "strength", "invisible", "double"])
	if d.has("strength"): flag.call("strong", int(d.strength) >= 60)
	if d.get("thing") is String:
		fact.call("thing", d.thing)
		fact.call("THING", d.thing.to_upper())
	for i in e.who.size(): if e.who[i] >= 0: fact.call("who%d" % i, story.n(e.who[i]))
	if d.get("target", -1) is int and d.get("target", -1) >= 0 and w.places[d.target].kind != "home":
		fact.call("target", _title(story.at(d.target)))
		if d.get("victim", -1) < 0: fact.call("place", _title(story.at(d.target)))
	if d.get("victim", -1) is int and d.get("victim", -1) >= 0: fact.call("victim", story.n(d.victim))
	match e.kind:
		"friend_refused": flag.call("rich", not d.broke and not d.owes)
		"arrived":
			flag.call("ontime", not d.late)
			flag.call("caught", d.late and not d.down.is_empty())
			flag.call("missed", d.late and d.down.is_empty())
		"recognised":
			flag.call("sure", d.sure > 0.7)
			flag.call("unsure", d.sure <= 0.7)
		"loot": flag.call("short", d.amt < d.need)
		"fight_call": flag.call("unsent", not d.sent and not d.get("burning", false))
		"brake":
			flag.call("waits", d.how == "wait" and not d.lying)
			flag.call("turns", d.how != "wait")
		"has_power": flag.call("masked", d.has("coat"))
		"questioned", "let_go":
			flag.call("guilty", d.guilty)
			flag.call("innocent", not d.guilty)
			for c in w.cases:
				if c.ev not in e.causes: continue
				var plan: Dictionary = w.plans[c.crime]
				if plan.mode == "killing": fact.call("victim", story.n(plan.killed[0]), [w.people[plan.killed[0]].died_ev])
				else: fact.call("target", _title(story.at(plan.target)), [plan.crime_ev])
		"mask_visit":
			flag.call("guilty", d.guilty)
			flag.call("innocent", not d.guilty)
		"fired_rumor":
			flag.call("guilty", d.right)
			flag.call("innocent", not d.right)
		"demand": flag.call("wrongone", not d.right)
		"asks_damage" when d.how in ["silent", "stranger"]: t.erase("who2")
		"called":
			for c in e.causes:
				if w.events[c].kind in ["holdup", "broke_in"] and w.events[c].place >= 0: fact.call("scene", _title(story.at(w.events[c].place)), [c])
		"rumor":
			if d.crime >= 0 and w.plans[d.crime].mode != "killing": fact.call("place", _title(story.at(w.plans[d.crime].target)), [w.plans[d.crime].crime_ev, e.id])
		"react":
			var bad: Dictionary = w.events[e.causes[0]]
			flag.call("heard", not d.saw)
			flag.call("power", bad.kind == "blow" and bad.d.has("known"), [bad.id])
			flag.call("gun", bad.kind == "blow" and bad.d.move == "shoot", [bad.id])
			if e.who.size() > 3 and me.rel.has(e.who[3]): fact.call("hurt", story.n(e.who[3]))
			for id in e.who.slice(1, 3):
				var known := _heard_of(me, w.people[id]) if d.saw else -1
				if known >= 0: fact.call("mask", mask_name(me, w.people[id]), [known])
		"holdup":
			if me.id in e.who and d.tool not in ["", "note"] and me.id == e.who[0]: fact.call("mytool", "gun" if d.tool == "fake gun" else d.tool)
	if me.id in _staff_of(e): _robbed_before(me, e, flag, fact)


func _staff_of(e: Dictionary) -> Array:
	if e.kind == "holdup": return e.d.staff
	return [e.who[1]] if e.kind == "fight_start" and e.d.over == "robbery" else []


func _robbed_before(me, now: Dictionary, flag: Callable, fact: Callable) -> void:
	var times := []
	for e in w.events:
		if e.kind == "holdup" and me.id in e.d.staff and e.id != now.id and e.id not in now.causes: times.append(e.id)
	flag.call("robbedbefore", not times.is_empty(), times)
	if not times.is_empty(): fact.call("before", _when(w.events[times[-1]].t), [times[-1]])


func _from_fight(t: Dictionary, me, foe, e: Dictionary, f: Dictionary, flag: Callable, fact: Callable) -> void:
	var start := [f.start]
	flag.call("over_" + f.over, true, start)
	var cause: Dictionary = w.events[f.causes[0]] if f.causes[0] >= 0 else {}
	flag.call("winning", f.hurt[foe.id] > f.hurt[me.id] + 12.0)
	flag.call("losing", f.hurt[me.id] > f.hurt[foe.id] + 12.0)
	if e.kind == "blow" and me.id == e.who[1] and e.d.hit and e.d.dmg >= HARSH: flag.call(e.d.part, e.d.part in ["arm", "leg", "head"])
	if e.kind == "blow" and e.d.move == "disarm": fact.call("gone", e.d.tool)
	if f.tool >= 0:
		if w.items[f.tool].holder == me.id: fact.call("mytool", w.items[f.tool].kind)
		elif w.items[f.tool].holder == foe.id: fact.call("tool", w.items[f.tool].kind)
	match f.over:
		"debt":
			var d: Dictionary = w.debts[f.after.debt]
			if d.open: fact.call("owed", story.money(d.amt), [f.causes[0]])
			flag.call("foe_broke", me.cash > 0 and me.cash < d.amt)
			if me.cash > 0: fact.call("cash", "%s is all I've got" % story.money(me.cash))
			if cause.kind == "threat":
				flag.call("warned", true, [cause.id])
				fact.call("when", _when(cause.t), [cause.id])
			if d.open and d.visit > w.day(): fact.call("later", _later(d.visit))
		"grudge": _from_grudge(me, foe, cause, f, flag, fact)
		"robbery", "stop", "arrest", "visit":
			var plan: Dictionary = w.plans[f.after.plan]
			var why := [plan.crime_ev]
			if plan.mode != "killing" and plan.target >= 0: fact.call("place", _title(story.at(plan.target)), why)
			flag.call("owner", plan.target >= 0 and w.places[plan.target].owner == me.id)
			if me.id in plan.crew and plan.leader == me.id and plan.motive in ["debt", "fear", "spite"] and plan.need > 0:
				fact.call("need", story.money(plan.need), [plan.ev])
				flag.call("desperate", true, [plan.ev])
			flag.call("robber", me.id in plan.crew)
			flag.call("clerk", f.over == "robbery" and me.id not in plan.crew)
			flag.call("bag", w.items.any(func(it): return it.id == plan.get("bag", -1) and it.holder in [me.id, foe.id]), [plan.get("loot_ev", -1)])
			if f.over == "visit":
				flag.call("just", me.id in plan.crew or foe.id in plan.crew)
				flag.call("unjust", not (me.id in plan.crew or foe.id in plan.crew))
				if plan.mode == "killing": fact.call("victim", story.n(plan.killed[0]), why)
			if f.over == "stop" and me.id == f.a:
				var won: Array = _stops(me, f)
				if not won.is_empty(): fact.call("stops", _nth(won.size() + 1) if e.kind != "fight" else _nth(_stops(me, {}).size()), won)
				flag.call("wronged", w.events[w.personas[me.persona].ev].kind == "mask_up", [w.personas[me.persona].ev])
	var met: Array = w.events.filter(func(x): return x.kind == "fight" and x.id < f.start and me.id in x.who and foe.id in x.who and x.d.over in ["stop", "visit"])
	if not met.is_empty() and f.over in ["stop", "visit"]:
		flag.call("seenbefore", me.id == f.a, met.map(func(x): return x.id))
		flag.call("beatenby", met[-1].d.winner == foe.id and me.id == f.b, [met[-1].id])


## Robbers this mask has stopped before this fight.
func _stops(me, f: Dictionary) -> Array:
	return w.events.filter(func(x): return x.kind == "fight" and x.d.over == "stop" and x.d.winner == me.id and x.who[0] == me.id and (f.is_empty() or x.id < f.start)).map(func(x): return x.id)


## What lies between two people, read from the event that started the grudge. a holds it.
func _from_grudge(me, foe, c: Dictionary, f: Dictionary, flag: Callable, fact: Callable) -> void:
	var on := [c.id]
	var a: int = f.a
	var b: int = f.b
	flag.call("heat", w.sky.kind == "heat", [w.sky.ev])
	match c.kind:
		"blames", "death":
			var dead: int = c.who[2] if c.kind == "blames" else c.who[0]
			flag.call("killed", true, on)
			fact.call("dead", story.n(dead), on)
			var right: bool = c.d.get("right", c.kind == "death" and c.who[1] == b)
			flag.call("just", right, on)
			flag.call("unjust", not right, on)
		"fight" when c.d.winner == b and c.d.loser == a:
			flag.call("beaten", true, on)
			fact.call("when", _when(c.t), on)
			flag.call("olden", w.day() > c.t / DAY, on)
		"bystander" when c.who[0] == a:
			flag.call("gothit", true, on)
			fact.call("when", _when(c.t), on)
		"shortchanged":
			flag.call("cheated", true, on)
			fact.call("cut", story.money(c.d.cut), on)
			fact.call("total", story.money(c.d.total), on)
		"fired_rumor":
			flag.call("fired", true, on)
			flag.call("innocent", me.id == a and not c.d.right, on)
		"cleaned_out" when c.d.amt > 0:
			flag.call("robbed", true, on)
			fact.call("took", story.money(c.d.amt), on)
		"gave_up": flag.call("sold", true, on)
		"came_to": flag.call("controlled", c.who[0] == a and c.who[1] == b, on)
		"demand": flag.call("unpaid", c.d.how == "refuses", on)
		"named_in_paper":
			flag.call("printed", true, on)
			flag.call("innocent", me.id == a and not c.d.right, on)


func _from_end(t: Dictionary, me, foe, e: Dictionary, f: Dictionary, flag: Callable, fact: Callable) -> void:
	flag.call("fled", e.d.how == "fled" and me.id == e.d.winner)
	flag.call("powers", w.events.slice(f.start, e.id).any(func(x): return x.kind == "blow" and f.start in x.causes and x.d.has("known")), [f.start])
	if e.d.how == "dead":
		flag.call("killedhim", true, [w.people[e.d.loser].died_ev])
		fact.call("dead", story.n(e.d.loser), [w.people[e.d.loser].died_ev])
	for x in w.events.slice(e.id):
		if e.id not in x.causes and not (x.kind == "mask_down" and me.id == x.who[0]): continue
		if x.kind == "anon_call" and x.who[0] == me.id: flag.call("call", not x.d.dead, [x.id])
		if x.kind == "mask_down" and x.who[0] == me.id: flag.call("quits", true, [x.id])
		if x.kind == "gave_back" and x.who.has(me.id):
			flag.call("gave", true, [x.id])
			fact.call("back", story.money(x.d.amt), [x.id])
	t.erase("bag")
	if e.d.over == "stop" and me.id == e.d.winner and me.id == e.who[0]:
		for it in w.items:
			if it.kind == "bag of cash" and e.id in it.history: flag.call("bag", true, [e.id])
	if foe == null and e.d.over in ["stop", "visit"]:         # somebody who stood by
		var hero = w.people[e.who[0]]
		var known := _heard_of(me, hero)
		if known >= 0: fact.call("mask", mask_name(me, hero), [known])
		else: flag.call("newmask", hero.hidden)


# ---- choosing and filling in

func _pick_of(e: Dictionary, n: int) -> int: return absi(hash([w.seed_used, e.id, "pick"])) % n

func _one_in(e: Dictionary, n: int) -> bool: return absi(hash([w.seed_used, e.id, "speak"])) % n == 0


## Adds what somebody says to `out`. False when they cannot speak, or have nothing to say that would be true.
func _say(out: Array, e: Dictionary, me, foe, pool: String, f: Dictionary, weight: int) -> bool:
	if me == null or not _able(me) or not POOLS.has(pool): return false
	var t := facts(me, foe, e, f)
	if pool.begins_with("help"):
		if foe != null and me.rel.get(foe.id, 0.0) > 20.0 and calls(me, foe) != "": t.friend = [calls(me, foe), [e.id]]
	if pool == "shout" and t.has("foe"): t.named = ["", [e.id]]
	var best := ""
	var top := -INF
	for i in POOLS[pool].size():
		var line: String = POOLS[pool][i]
		var words := line.get_slice("|", 1) if "|" in line else line
		var flags: PackedStringArray = line.get_slice("|", 0).split(" ") if "|" in line else PackedStringArray()
		if not Array(flags).all(func(k): return t.has(k)): continue
		if _fill(words, t).is_empty(): continue
		# What belongs to this moment beats what anybody could say, and what was said before waits its turn.
		var of := Array(flags).filter(func(k): return k not in ["hot", "cold", "scared", "dry", "warm"]).size() + mini(words.count("{"), 2)
		var score: float = 0.8 * of + 0.7 * (flags.size() - Array(flags).filter(func(k): return k not in ["hot", "cold", "scared", "dry", "warm"]).size()) + 1.3 * float(absi(hash([w.seed_used, e.id, me.id, line])) % 1000) / 1000.0 - 1.1 * _used.get(line, 0) - 0.6 * _used.get([me.id, line], 0)
		if score > top:
			top = score
			best = line
	if best == "": return false
	_used[best] = _used.get(best, 0) + 1
	_used[[me.id, best]] = _used.get([me.id, best], 0) + 1
	var got: Array = _fill(best.get_slice("|", 1) if "|" in best else best, t)
	var on: Array = got[1].duplicate()
	if "|" in best:
		for k in best.get_slice("|", 0).split(" "):
			for ev in t[k][1]: if ev not in on: on.append(ev)
	if e.id not in on: on.append(e.id)
	out.append({"who": me.id, "to": foe.id if foe != null else -1, "words": got[0], "on": on, "loud": got[0].contains("!"), "weight": weight, "line": best, "pool": pool, "thought": pool in THOUGHTS})
	return true


## [the words, the events behind them], or empty when a fact is missing.
func _fill(words: String, t: Dictionary) -> Array:
	var on := []
	while "[" in words:
		var from := words.find("[")
		var part := words.substr(from + 1, words.find("]") - from - 1)
		words = words.substr(0, from) + ("" if _fill(part, t).is_empty() else part) + words.substr(words.find("]") + 1)
	while "{" in words:
		var from := words.find("{")
		var key := words.substr(from + 1, words.find("}") - from - 1)
		if not t.has(key) or t[key][0] == "": return []
		for ev in t[key][1]: if ev not in on: on.append(ev)
		words = words.substr(0, from) + t[key][0] + words.substr(words.find("}") + 1)
	# "the Crow" starts with a small letter unless it starts the sentence, and so does "the Blue Plate Diner".
	for i in range(1, words.length() - 4):
		if words.substr(i, 4) == "The " and words[i - 1] == " " and i >= 2 and words[i - 2] not in ".!?": words = words.substr(0, i) + "the " + words.substr(i + 4)
	for v in "aeiou": words = words.replace(" a " + v, " an " + v).replace("A " + v.to_upper(), "AN " + v.to_upper())
	return [words.replace("m..", "m."), on]
