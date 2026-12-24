extends RefCounted
## Fights, one exchange per tick. Each side wants something, fights the way their life taught them,
## and stops when they have it, lose heart, or cannot go on. When it ends, whoever started it
## is told the result and the rest of the city carries on from there.

const MIN := 12
const DAY := 17280
const PARTS := ["head", "body", "body", "body", "arm", "arm", "leg", "leg"]
const HARM := {"": [4, 12], "kitchen knife": [10, 24], "crowbar": [12, 26], "pistol": [32, 58]}
const LONGEST := 36

var w


func _init(world) -> void:
	w = world


# ---- what a life teaches

func skill(p) -> float:
	var s: float = 0.3 + 0.2 * p.sharp + 0.03 * mini(p.scraps, 6)
	if p.role in ["officer", "bank guard"]: s += 0.28
	elif p.role in ["detective", "bartender", "bar owner"]: s += 0.14
	elif p.record > 0: s += 0.12
	if p.age > 45: s -= 0.012 * (p.age - 45)
	return s - (0.12 if has_mark(p, "arm") else 0.0) - (0.08 if has_mark(p, "leg") else 0.0) - p.injury / 220.0


func weight(p) -> float:
	return {"slim": 0.0, "medium": 0.5, "heavy": 1.0}[p.build]


func has_mark(p, part: String) -> bool:
	for m in p.marks:
		if m.part == part and w.tick < m.until:
			return true
	return false


func busy(p) -> bool:
	return p.act.get("k", "") == "fight"


# ---- starting and stopping

## `after` is handed back with the result, so the caller can pick up where it left off.
func start(a, b, causes: Array, over: String, after := {}, tool := -1) -> void:
	var here: int = w.map.place_of(b.pos)
	var kind: String = w.items[tool].kind if tool >= 0 else ""
	var ev: int = w.event("fight_start", [a.id, b.id], here, causes, {"over": over, "tool": kind})
	w.events[ev].seen = w.who_sees(b.pos)
	for id in w.who_hears(b.pos, 14):
		if id not in w.events[ev].seen:
			w.events[ev].seen.append(id)
		if w.asleep(w.people[id]) and id != a.id and id != b.id:
			w.stop(w.people[id])
	# How much each will take before they have had enough.
	var push: float = {"debt": 0.2, "arrest": 0.15, "robbery": 0.05, "stop": 0.15, "visit": 0.1, "grudge": 0.25}.get(over, 0.1)
	var f := {"id": w.fights.size(), "on": true, "a": a.id, "b": b.id, "over": over, "after": after, "tool": tool, "causes": causes.duplicate(), "start": ev, "last": ev, "big": -1,
		"n": 0, "heart": {a.id: 0.35 + 0.6 * a.nerve + 0.25 * a.temper + push, b.id: 0.3 + 0.6 * b.nerve + 0.25 * b.temper}, "hurt": {a.id: 0.0, b.id: 0.0},
		"held": -1, "shot": false, "bystanders": [], "dead": -1, "chase": 0, "next": w.tick + 1}
	w.fights.append(f)
	for p in [a, b]:
		w.settle(p)
		p.path = []
		p.act = {"k": "fight"}
		p.next = w.NEVER
		p.scraps += 1


func step() -> void:
	for f in w.fights:
		if f.on and w.tick >= f.next:
			_exchange(f)


func any() -> bool:
	for f in w.fights:
		if f.on: return true
	return false


## One of them was pulled out of it: arrested, moved, or told to run.
func _broken_off(f: Dictionary) -> bool:
	var a = w.people[f.a]
	var b = w.people[f.b]
	if busy(a) and busy(b) and a.status == "free" and b.status == "free" and (a.pos - b.pos).length_squared() < 90:
		return false
	_end(f, -1, "broken_off")
	return true


# ---- one exchange

func _exchange(f: Dictionary) -> void:
	if _broken_off(f):
		return
	f.next = w.tick + 1
	var a = w.people[f.a]
	var b = w.people[f.b]
	# Close the distance first. A gun does not need to get as near.
	var gun: bool = f.tool >= 0 and w.items[f.tool].kind == "pistol" and w.items[f.tool].holder == a.id
	if (a.pos - b.pos).length_squared() > (16 if gun else 2):
		f.chase += 1
		a.path = w.map.path(a.pos, b.pos)
		w.move(a, mini(3, a.path.size() - 1))
		a.path = []
		if f.chase > 20:
			_end(f, -1, "broken_off")
		return
	f.n += 1
	if f.over in ["debt", "grudge"] and f.n > 1:       # the law may walk by
		for o in w.people:
			if o.role == "officer" and o.id != a.id and o.id != b.id and o.status == "free" and o.act.get("k", "") == "patrol" and w.can_see(o, a.pos):
				f.last = w.event("broken_up", [o.id, a.id, b.id], w.map.place_of(a.pos), [f.start], {})
				_end(f, -1, "broken_up")
				return
	var me = a
	var foe = b
	if skill(b) + w.rng.randf() * 0.9 + (0.25 if f.held == a.id else 0.0) > skill(a) + w.rng.randf() * 0.9 + (0.1 if f.n == 1 else 0.0) + (0.25 if f.held == b.id else 0.0):
		me = b
		foe = a
	# Lost heart: out if there is a way out.
	if f.heart[foe.id] <= 0.0 and f.heart[me.id] > 0.0 and w.rng.randf() < 0.6:
		var x = me
		me = foe
		foe = x
	if f.heart[me.id] <= 0.0:
		if f.held == me.id or w.rng.randf() < 0.3:
			_blow(f, me, foe, "surrender", true, "", 0, true)
			_end(f, foe.id, "gave_up")
		elif w.rng.randf() < (0.45 if has_mark(me, "leg") else 0.7):
			_blow(f, me, foe, "flee", true, "", 0, true)
			_end(f, foe.id, "fled")
		else:
			_blow(f, me, foe, "flee", false, "", 0, true)
		return
	var armed: bool = f.tool >= 0 and w.items[f.tool].holder == me.id
	var facing: bool = f.tool >= 0 and w.items[f.tool].holder == foe.id
	if f.held == foe.id and f.over in ["arrest", "stop"]:
		_blow(f, me, foe, "grab", true, "", 0, false)
		_end(f, me.id, "pinned")
		return
	var move := "strike"
	var r: float = w.rng.randf()
	if facing and r < 0.3 + 0.2 * me.nerve: move = "disarm"
	elif armed and w.items[f.tool].kind == "pistol":
		# Most people with a gun do not want to fire it.
		if f.heart[me.id] < 0.55 or r < 0.2 + 0.4 * me.temper * (1.0 - me.honesty): move = "shoot"
		else: move = "draw"
	elif f.over in ["arrest", "stop"] and me.id != f.b and r < 0.55: move = "grab"
	elif me.role in ["officer", "bank guard", "bartender", "bar owner"] and r < 0.45: move = "grab"
	elif weight(me) > weight(foe) and r < 0.25: move = "throw"
	elif r < 0.4 and not armed: move = "shove"
	if move == "grab" and f.held == foe.id: move = "throw" if weight(me) >= weight(foe) and not armed else "strike"
	var tool: String = w.items[f.tool].kind if armed else ""
	var odds: float = 0.55 + 0.6 * (skill(me) - skill(foe)) + (0.25 if f.held == foe.id else 0.0) - (0.15 if f.held == me.id else 0.0)
	var hit: bool = w.rng.randf() < clampf(odds, 0.12, 0.92)
	match move:
		"draw":      # pointing it is enough for some
			f.heart[foe.id] -= 0.12 + 0.18 * w.rng.randf()
			_blow(f, me, foe, "draw", true, "", 0, f.n > 1, tool)
		"disarm":
			if hit:
				w.give(w.items[f.tool], me.id, -1, f.last)
				f.heart[foe.id] -= 0.25
				f.heart[me.id] += 0.1
				_blow(f, me, foe, "disarm", true, "", 0, false, w.items[f.tool].kind)
			else:
				_blow(f, me, foe, "disarm", false, "", 0, true, w.items[f.tool].kind)
		"grab":
			if hit:
				f.held = foe.id
				f.heart[foe.id] -= 0.12
			_blow(f, me, foe, "grab", hit, "", 0, true)
		"shove", "throw":
			if hit:
				if f.held == me.id: f.held = -1
				_push(me, foe, 1 if move == "shove" else 2)
				var d := int(w.rng.randf_range(2, 6) + (6.0 * weight(me) if move == "throw" else 0.0))
				_wound(f, me, foe, move, d, "")
				_breakage(f, foe)
			else:
				_blow(f, me, foe, move, false, "", 0, true)
		"shoot":
			f.shot = true
			f.next = w.tick + 2
			if hit:
				_wound(f, me, foe, "shoot", w.rng.randi_range(HARM.pistol[0], HARM.pistol[1]), tool)
			else:
				_blow(f, me, foe, "shoot", false, "", 0, false, tool)
				_stray(f, me, foe, 0.45, tool)
			f.heart[foe.id] -= 0.4
			if f.over in ["robbery", "stop", "arrest"]: w.crime._noise(w.plans[f.after.plan], me.pos, 60, "shot")
		_:
			if hit:
				var h: Array = HARM[tool]
				_wound(f, me, foe, "strike", int(w.rng.randf_range(h[0], h[1]) + 4.0 * weight(me) * float(tool == "")), tool)
			else:
				if f.held == me.id and w.rng.randf() < 0.4: f.held = -1
				_blow(f, foe, me, "dodge", true, "", 0, true)
				_stray(f, me, foe, 0.1 if tool != "" else 0.04, tool)
	if f.dead >= 0:
		_end(f, f.a if f.dead == f.b else f.b, "dead")
		return
	# Enough?
	for p in [foe, me]:
		if p.injury >= 85.0 or f.hurt[p.id] >= 60.0:
			_end(f, me.id if p.id == foe.id else foe.id, "down")
			return
	if f.over == "debt" and f.hurt[f.b] >= 18.0 + 14.0 * a.temper or f.over in ["grudge", "visit"] and f.hurt[f.b] >= 20.0 + 25.0 * a.temper:
		_end(f, f.a, "made_point")
	elif f.n >= LONGEST:
		_end(f, f.a if f.heart[f.a] >= f.heart[f.b] else f.b, "worn_out")


func _blow(f: Dictionary, me, foe, move: String, hit: bool, part: String, dmg: int, small: bool, tool := "") -> int:
	var ev: int = w.event("blow", [me.id, foe.id], w.map.place_of(foe.pos), [f.start, f.last], {"move": move, "hit": hit, "part": part, "dmg": dmg, "tool": tool,
		"from": [me.pos.x, me.pos.y], "to": [foe.pos.x, foe.pos.y], "small": small, "over": f.over})
	w.events[ev].seen = w.events[f.start].seen.duplicate()
	f.last = ev
	return ev


func _wound(f: Dictionary, me, foe, move: String, dmg: int, tool: String) -> void:
	var part: String = PARTS[w.rng.randi_range(0, PARTS.size() - 1)]
	if part == "head": dmg = int(dmg * 1.25)
	var lasting := dmg >= 11
	var ev := _blow(f, me, foe, move, true, part, dmg, not lasting, tool)
	var fatal := _fatal(foe, dmg, part, tool)
	foe.injury = minf(90.0, foe.injury + dmg)
	foe.hurt_ev = ev if lasting or foe.hurt_ev < 0 else foe.hurt_ev
	f.hurt[foe.id] += dmg
	f.heart[foe.id] -= dmg / 60.0 + (0.12 if part == "head" else 0.0)
	f.heart[me.id] += 0.03
	if lasting:
		if part != "body":
			foe.marks = foe.marks.filter(func(m): return m.part != part)
			foe.marks.append({"part": part, "ev": ev, "until": w.tick + dmg * DAY / 6})
		if f.big < 0 or dmg > w.events[f.big].d.dmg:
			f.big = ev
		# A hurt arm cannot hold on to anything.
		if part == "arm" and f.tool >= 0 and w.items[f.tool].holder == foe.id and w.rng.randf() < 0.6 and w.map.place_of(foe.pos) >= 0:
			w.give(w.items[f.tool], -1, w.map.place_of(foe.pos), ev)
	if fatal:
		f.dead = foe.id
		f.last = w.death.die(foe, me, ev, f.over, tool)


## Weapons kill. Fists almost never do, and then only someone already in a bad way.
func _fatal(p, dmg: int, part: String, tool: String) -> bool:
	var total: float = p.injury + dmg
	if tool == "pistol":
		return total >= 95.0 or w.rng.randf() < {"head": 0.55, "body": 0.22}.get(part, 0.0)
	if tool != "":
		return total >= 95.0 or total >= 82.0 and w.rng.randf() < 0.35 or part in ["head", "body"] and dmg >= 16 and w.rng.randf() < 0.3
	return total >= 95.0 and part == "head" and w.rng.randf() < 0.3


## Shoved a step back, if there is floor to stand on.
func _push(me, foe, far: int) -> void:
	var d := Vector2i(signi(foe.pos.x - me.pos.x), signi(foe.pos.y - me.pos.y))
	if d == Vector2i.ZERO:
		d = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][w.rng.randi_range(0, 3)]
	for i in far:
		var to: Vector2i = foe.pos + d
		if not w.map.walkable(to) or w.map.room_of(to) != w.map.room_of(foe.pos):
			return
		foe.pos = to


## Whoever is standing too close.
func _stray(f: Dictionary, me, foe, chance: float, tool: String) -> void:
	for p in w.people:
		if p.id == me.id or p.id == foe.id or p.status != "free" or w.map.room_of(p.pos) != w.map.room_of(foe.pos):
			continue
		if (p.pos - foe.pos).length_squared() > (25 if tool == "pistol" else 2) or w.asleep(p) or w.rng.randf() > chance:
			continue
		var h: Array = HARM[tool]
		var dmg: int = w.rng.randi_range(h[0], h[1])
		var ev: int = w.event("bystander", [p.id, me.id], w.map.place_of(p.pos), [f.start, f.last], {"dmg": dmg, "tool": tool, "over": f.over})
		w.events[ev].seen = w.events[f.start].seen.duplicate()
		var fatal := _fatal(p, dmg, "body", tool)
		p.injury = minf(90.0, p.injury + dmg)
		p.hurt_ev = ev
		f.bystanders.append(p.id)
		f.last = ev
		if fatal:
			f.last = w.death.die(p, me, ev, f.over, tool)
			f.heart[me.id] -= 0.5
			f.heart[foe.id] -= 0.5
			return
		_blame(p, me, ev, 0.35 + 0.6 * p.temper)
		return


## A mask is blamed as a mask, a known face as a person, and a stranger's face not at all.
func _blame(p, who, ev: int, heat: float) -> void:
	if who.hidden:
		if who.persona >= 0 and who.plan < 0:
			p.grudges.append({"who": -1, "mask": who.persona, "place": -1, "ev": ev, "heat": heat, "day": w.day(), "done": false})
			for b in p.beliefs:
				if b.get("mask", -1) == who.persona: w.mask._learned(p, who, b)
	else:
		p.rel[who.id] = p.rel.get(who.id, 0.0) - 45.0
		p.grudges.append({"who": who.id, "place": -1, "ev": ev, "heat": heat, "day": w.day(), "done": false})


func _breakage(f: Dictionary, foe) -> void:
	var here: int = w.map.place_of(foe.pos)
	if here < 0 or w.places[here].kind in ["home", "police"] or f.has("broke") or w.rng.randf() > 0.3:
		return
	f.broke = true
	var cost: int = w.pay(["l", here], ["o", 0], w.rng.randi_range(4, 18) * 10)
	if cost > 0:
		var what: String = {"bar": "a shelf of bottles", "diner": "the pie case", "grocery": "a stack of shelves", "bank": "the glass at the counter", "clinic": "a cabinet", "pawnshop": "the watch case", "hardware": "a paint display"}[w.places[here].kind]
		w.events[w.event("breakage", [f.a, f.b], here, [f.start, f.last], {"what": what, "cost": cost})].seen = w.events[f.start].seen.duplicate()


# ---- the end of it

func _end(f: Dictionary, winner: int, how: String) -> void:
	f.on = false
	var a = w.people[f.a]
	var b = w.people[f.b]
	for p in [a, b]:
		if busy(p):
			w.stop(p)
			p.last_done = w.tick
	var loser: int = -1 if winner < 0 else (f.b if winner == f.a else f.a)
	if how == "down" and w.people[loser].status == "free":      # it takes a while to get up from that
		w.people[loser].act = {"k": "down", "dur": 1}
		w.people[loser].next = w.tick + w.rng.randi_range(12, 25) * MIN
	var tool: String = w.items[f.tool].kind if f.tool >= 0 else ""
	var causes: Array = f.causes.duplicate()
	causes.append(f.last)
	var ev: int = w.event("fight", [f.a, f.b], w.map.place_of(b.pos), causes, {"winner": winner, "loser": loser, "hurt": int(f.hurt[loser]) if loser >= 0 else int(maxf(f.hurt[f.a], f.hurt[f.b])),
		"state": int(w.people[loser].injury) if loser >= 0 else 0, "over": f.over, "tool": tool, "how": how, "shot": f.shot, "blows": f.n, "big": f.big, "bystanders": f.bystanders.duplicate()})
	var seen: Array = w.events[f.start].seen.duplicate()
	for id in w.who_sees(b.pos):
		if id not in seen: seen.append(id)
	w.events[ev].seen = seen
	if winner >= 0 and b.status != "dead" and a.status != "dead":
		if f.over == "visit" or f.over != "arrest" and not b.hidden and not a.hidden and (winner == f.a or b.temper > 0.5):
			_blame(b, a, ev, 0.3 + 0.6 * b.temper)
	match f.over:
		"debt": w.life.after_debt_fight(a, b, f.after, ev)
		"grudge": w.life.after_grudge(a, b, ev)
		"robbery": w.crime.after_fight(f.after, ev, a, b)
		"arrest": w.police.after_fight(a, b, f.after, ev)
		"stop": w.mask.after_stop(a, b, f.after, ev)
		"visit": w.mask.after_visit(a, b, f.after, ev)
