extends RefCounted
## Trouble between two people, second by second. A tick is five seconds, so each tick of it is five beats.
## Nobody is locked into trading blows: on every beat both decide what to do from what they want, how hurt and
## scared they are, and what is around them. They close in, back off, circle, run, slam doors, shout for help,
## snatch things up, wrestle and get away. Blows are not traded in turns either: a punch can be blocked or caught
## and answered in the same second, followed by another, or thrown by both at once. When it ends, whoever started it is told the result
## and the rest of the city carries on from there.

const MIN := 12
const DAY := 17280
const PARTS := ["head", "body", "body", "body", "arm", "arm", "leg", "leg"]
const HARM := {"": [4, 12], "kitchen knife": [10, 24], "crowbar": [12, 26], "bat": [11, 24], "fake gun": [5, 13], "pistol": [32, 58], "shotgun": [46, 76]}
const Arms := preload("res://sim/arms.gd")
const LONGEST := 60          # blows
const BEATS := 5             # in one tick
const TIRED_OUT := 150       # beats
const STUCK := 12            # beats in which nothing at all happens
const HOLDS := ["headlock", "bear hug", "waist lock", "arm lock"]
const Push := preload("res://sim/push.gd")
const Things := preload("res://sim/loose_things.gd")
const Furniture := preload("res://sim/furniture.gd")
const Walls := preload("res://sim/walls.gd")

var w


func _init(world) -> void:
	w = world


# ---- what a life teaches

func skill(p) -> float:
	var s: float = 0.3 + 0.2 * p.sharp + 0.03 * mini(p.scraps, 6) + w.habits.deep.skill(p)
	if p.role in ["officer", "bank guard"]: s += 0.28
	elif p.role in ["detective", "bartender", "bar owner"]: s += 0.14
	elif p.record > 0: s += 0.12
	if p.age > 45: s -= 0.012 * (p.age - 45)
	return s - (0.12 if has_mark(p, "arm") else 0.0) - (0.08 if has_mark(p, "leg") else 0.0) - p.injury / 220.0


## Super speed, from 0 for nearly everybody to 1 for the fastest there is.
func quick(p) -> float:
	return clampf(float(w.powers.state.get("fast", {}).get(p.id, 0.0)) / 100.0, 0.0, 1.0)


## How fast somebody moves in a fight, for whoever draws it. Around 1 is an ordinary person, and only super speed gets past 1.1.
func pace(p) -> float:
	return clampf(1.02 + 0.1 * (skill(p) - 0.4) - 0.05 * weight(p) - 0.12 * p.injury / 90.0, 0.85, 1.1) + 0.9 * quick(p)


## 0 is an ordinary person and 100 is the strongest anybody gets.
func strength(p) -> float:
	var gear = w.habits.get("gear")
	return gear.strength(p) if gear and gear.has_method("strength") else 0.0


func weight(p) -> float:
	return {"slim": 0.0, "medium": 0.5, "heavy": 1.0}[p.build]


const DENSE := ["metal_skin", "body_stone", "body_crystal", "density"]     # a body made of something heavier than a body
const SHOCKS := 150.0        # kg. Anybody this heavy who comes down hard shakes the ground


## What there is to shift, in kg. Metal and stone are far heavier than flesh, and so is somebody grown huge.
func mass(p) -> float:
	var kg: float = Push.KG[p.build]
	var known: Dictionary = w.powers.state.get("known", {}).get(p.id, {})
	if KnownPowers.each(known).any(func(k): return k.id in DENSE): kg *= 2.8
	for g: Dictionary in w.fights:
		if not g.on or p.id not in [g.a, g.b]: continue
		var grown: float = w.habits.fight.tricks.raised(g, p, "grow_self")
		if grown > 0.0: kg *= pow(1.25 * pow(8.8, (grown - 1.0) / 99.0), 2.5)          # the size they are drawn at
	return kg


## The same push moves a heavier body less.
func _heavier(force: Dictionary, p) -> void:
	var share: float = float(Push.KG[p.build]) / mass(p)
	if share >= 1.0: return
	force.v = snappedf(force.v * share, 0.01)
	force.metres = snappedf(Push.metres_for(force.v), 0.01)
	force.down = force.down and force.v >= Push.OFF_FEET


## A heavy body hitting the ground at `v` metres a second. Whoever stands close is thrown off their feet and
## whatever is loose there breaks. The wider the harder and the heavier.
func shockwave(f: Dictionary, p, ev: int, v: float) -> void:
	var kg: float = mass(p)
	if kg < SHOCKS or v < 5.0 or w.habits.fight.flying.up(p) > 1.0: return
	var far: float = clampf(kg * v / 800.0, 1.5, 8.0)
	var struck := []
	var floored := []
	for q in w.people:
		var metres: float = Vector2(q.pos - p.pos).length() * w.TILE_METRES
		if q.id == p.id or q.status == "dead" or metres > far or w.habits.fight.flying.up(q) > 1.0 or w.map.room_of(q.pos) != w.map.room_of(p.pos): continue
		var share: float = 1.0 - metres / (far + 1.0)
		var dmg := int(clampf(kg * v / 200.0, 3.0, 22.0) * share * minf(1.0, KG_OF_A_MAN / mass(q)))
		struck.append(q.id)
		q.injury = minf(90.0, q.injury + dmg)
		for g: Dictionary in w.fights:
			if not g.on or q.id not in [g.a, g.b] or g.a != q.id and g.b != q.id: continue
			g.hurt[q.id] = g.hurt.get(q.id, 0.0) + dmg
			if share > 0.35 and g.floor < 0 and g.held < 0 and mass(q) < SHOCKS:
				g.floor = q.id
				g.wait[q.id] = 1
				floored.append(q.id)
			break
	for t in f.things:
		if not t.gone and t.by < 0 and Vector2(t.at[0] - p.pos.x, t.at[1] - p.pos.y).length() * w.TILE_METRES <= far:
			t.gone = true
			Things.leave(w, t)
	_note(f, p, "shockwave", {"by": p.id, "far": snappedf(far, 0.01), "struck": struck, "floored": floored})


const KG_OF_A_MAN := 78.0


## Somebody with their feet on the ground and somebody else overhead. They throw what they can, and if there is
## nothing to throw they get a roof over their head, so that the other one has to come down.
func _against_flier(f: Dictionary, me, foe) -> bool:
	var inside: bool = w.map.place_of(me.pos) >= 0
	var sees: bool = w.habits.fight.flying.sees(me, foe)
	var got: int = f.arms[me.id]
	if got >= 0 and sees and _far(me, foe) <= 9: return _swing_thing(f, me, foe, true)
	if w.thrown.use(f, me, foe):
		_enough(f, me, foe)
		return true
	var cover := _cover(me)
	# The hurt and the careful go for a door first. So does anybody who has been at this a while.
	var hide: bool = cover.x >= 0 and (f.hurt[me.id] >= 24.0 + 24.0 * me.nerve or w.rng.randf() < 0.3 - 0.2 * me.nerve)
	if not inside and got < 0 and sees and not hide and _far(me, foe) <= 9:
		if strength(me) >= 20.0:
			f.things.append({"kind": "slab of paving", "at": a_at(me.id), "by": me.id, "gone": false, "home": "slab %d" % w.events.size()})
			f.arms[me.id] = f.things.size() - 1
			_note(f, me, "take", {"thing": "slab of paving", "to": a_at(me.id)})
			return false
		if _reach_for(f, me, foe, true): return false
	if not inside and cover.x >= 0:
		if f.get("hid", -1) != me.id:
			f.hid = me.id
			_note(f, me, "cover", {"to": [cover.x, cover.y]})
		_walk(f, me, cover, _pace(me))
	return false


## The nearest way indoors, or (-1, -1) if there is none close.
func _cover(me) -> Vector2i:
	var best := Vector2i(-1, -1)
	var near := 16.0
	for l in w.places:
		var far: float = Vector2(l.safe - me.pos).length()
		if far < near and w.map.walkable(l.safe) and w.map.place_of(l.safe) >= 0 and not w.collapse.is_down(w.map.place_of(l.safe)):
			near = far
			best = l.safe
	return best


func has_mark(p, part: String) -> bool:
	for m in p.marks:
		if m.part == part and w.tick < m.until:
			return true
	return false


## How they carry themselves in a fight. For whoever draws it: it changes no odds.
func style(p) -> String:
	if p.role in ["officer", "bank guard", "detective"] or w.powers.state.get("trained", {}).has(p.id): return "trained"
	if p.persona >= 0 and p.hidden: return "masked"
	if p.scraps >= 3 or p.record > 0 or p.role in ["bartender", "bar owner"]: return "brawler"
	return "scared" if p.nerve < 0.4 else "plain"


## How many beats they can run for.
func _wind(p) -> int:
	return int(clampf(26.0 - 0.25 * maxf(p.age - 25, 0.0) - p.injury / 8.0 - 4.0 * weight(p), 6.0, 26.0))


func busy(p) -> bool:
	return p.act.get("k", "") == "fight"


# ---- starting and stopping

## `after` is handed back with the result, so the caller can pick up where it left off.
func start(a, b, causes: Array, over: String, after := {}, tool := -1) -> void:
	var here: int = w.map.place_of(b.pos)
	if tool >= 0 and w.items[tool].kind not in Arms.WEAPONS: tool = -1          # a note is no weapon
	var kind: String = w.items[tool].kind if tool >= 0 else ""
	var ev: int = w.event("fight_start", [a.id, b.id], here, causes, {"over": over, "tool": kind, "styles": [style(a), style(b)]})
	w.events[ev].seen = w.who_sees(b.pos)
	for id in w.who_hears(b.pos, 14):
		if id not in w.events[ev].seen:
			w.events[ev].seen.append(id)
		if w.asleep(w.people[id]) and id != a.id and id != b.id:
			w.stop(w.people[id])
	# How much each will take before they have had enough.
	var push: float = {"debt": 0.2, "arrest": 0.15, "robbery": 0.05, "stop": 0.15, "visit": 0.1, "grudge": 0.25}.get(over, 0.1)
	var f := {"id": w.fights.size(), "on": true, "a": a.id, "b": b.id, "over": over, "after": after, "tool": tool, "causes": causes.duplicate(), "start": ev, "last": ev, "big": -1, "beat": 0,
		"n": 0, "heart": {a.id: 0.55 + 0.6 * a.nerve + 0.25 * a.temper + push, b.id: 0.5 + 0.6 * b.nerve + 0.25 * b.temper}, "hurt": {a.id: 0.0, b.id: 0.0},
		"held": -1, "shot": false, "bystanders": [], "dead": -1, "next": w.tick + 1,
		"wait": {a.id: 0, b.id: 0}, "floor": -1, "pin": 0, "run": -1, "goal": [], "lead": 0, "cornered": [], "shouted": [], "help": -1, "dash": {a.id: [], b.id: []},
		"breath": {a.id: _wind(a), b.id: _wind(b)}, "things": [], "arms": {a.id: -1, b.id: -1}, "track": [], "ran": {a.id: 0.0, b.id: 0.0}, "speed": 0.0}
	f.things = Things.near(w, b.pos, 7)
	Pools.start(w, f)
	w.fights.append(f)
	for p in [a, b]:
		w.things.get_out(p)       # nobody fights from behind a wheel
		w.settle(p)
		p.path = []
		p.act = {"k": "fight"}
		p.next = w.NEVER
		p.scraps += 1


## Fights on the live clock, by the group they belong to. A power the clock cannot act out yet goes unused.
## The rules below only finish fights that were saved half way through them.
var live := {}


func _go_live() -> void:
	for f in w.fights:
		if not f.on or f.has("old"): continue
		var group: int = f.get("group", f.id)
		if live.has(group): continue
		live[group] = CityFight.new(w, self, f)


func step() -> void:
	for group: int in live.keys():
		live[group].advance()
		if live[group].records().is_empty():
			live[group].settle()
			live.erase(group)
		else: _pile_in(group)
	var due: Array = w.fights.filter(func(f): return f.on and f.has("old") and w.tick >= f.next)
	for f in due:
		f.track = []
		f.bars = []
		if f.has("group"):          # nor is anybody still going where a finished part of it last had them
			for g in w.fights:
				if not g.on and g.get("group", -1) == f.group: g.track = []
	for i in BEATS:
		for f in due:
			if not f.on: continue
			_beat(f)
			Pools.rest(f)
			if f.has("group"): _one_body(f)
			if f.has("stam"): f.bars.append(Pools.shown(f))
			f.track.append([a_at(f.a), a_at(f.b), a_at(f.help) if f.help >= 0 else []])
			if f.get("flew", false):      # from the first flight on, height in metres is the third number
				for who in 2: f.track[-1][who].append(w.powers.state.up.get([f.a, f.b][who], 0.0))
	var groups := {}
	for f in due:
		if f.has("group"): groups[f.group] = true
	for g in groups:
		if not live.has(g): _pile_in(g)
	_go_live()          # last, so that whoever watches can start on it before the next tick


## Somebody else goes for the same person. `first` is the fight they are joining, and the one gone for is its second.
func join(first: Dictionary, a, causes: Array, over: String, tool := -1) -> void:
	start(a, w.people[first.b], causes, over, {}, tool)
	first.group = first.id
	w.fights[-1].group = first.id


## Another officer goes for somebody who is already fighting one.
func back_up(first: Dictionary, o, causes: Array, after: Dictionary) -> void:
	var group: int = first.get("group", first.id)
	var head: Dictionary = w.fights[group]
	if not head.has("sides"): head.sides = [[head.a], [head.b]]
	head.sides[1 if head.a in head.sides[0] else 0].append(o.id)
	head.group = group
	first.group = group
	start(w.people[first.a], o, causes, "arrest", after, first.tool)
	w.fights[-1].group = group


## Two sides go for each other, pair by pair, all of it one fight. `sides` is two lists of people of the same length.
func clash_of(sides: Array, causes: Array, over: String) -> Array:
	var first := {}
	for i in sides[0].size():
		start(sides[0][i], sides[1][i], causes, over)
		var f: Dictionary = w.fights[-1]
		if first.is_empty():
			first = f
			f.sides = [sides[0].map(func(p): return p.id), sides[1].map(func(p): return p.id)]
		f.group = first.id
	return w.fights.filter(func(g): return g.get("group", -1) == first.id)


## Whoever has put their own one down goes to help a teammate who is still at it.
func _pile_in(group: int) -> void:
	var first: Dictionary = w.fights[group]
	if not first.has("sides"): return
	var all: Array = w.fights.filter(func(g): return g.get("group", -1) == group)
	var on: Array = all.filter(func(g): return g.on)
	for side in 2:
		for id: int in first.sides[side]:
			var p = w.people[id]
			if p.status != "free" or p.act.get("k", "") == "down" or on.any(func(g): return id in [g.a, g.b]): continue
			var theirs: Array = all.filter(func(g): return id in [g.a, g.b])
			var last: Dictionary = theirs[-1]
			if w.events[last.last].kind != "fight" or w.events[last.last].d.winner != id: continue          # only the one who won goes on
			var foes: Array = first.sides[1 - side].filter(func(other): return on.any(func(g): return other in [g.a, g.b]))
			if foes.is_empty(): continue
			foes.sort_custom(func(x, y): return (w.people[x].pos - p.pos).length_squared() < (w.people[y].pos - p.pos).length_squared())
			start(p, w.people[foes[0]], [last.last], last.over)
			var g: Dictionary = w.fights[-1]
			g.group = group
			for h: Dictionary in all: g.beat = maxi(g.beat, h.beat)          # one clock for all of it
			if last.has("stam"):          # as winded as the last one left them
				g.stam[id] = last.stam[id]
				g.power[id] = last.power[id]
			on.append(g)


## One person in several fights has one body: what one takes out of it is gone from them all.
func _one_body(f: Dictionary) -> void:
	for g in w.fights:
		if g.on and g.id != f.id and g.get("group", -1) == f.group and g.has("stam"):
			for id in [f.a, f.b]:
				if id in [g.a, g.b]:
					g.stam[id] = f.stam[id]
					g.power[id] = f.power[id]
					g.used[id] = f.used.get(id, -9)


## Whether it is their moment in this one of several. Ordinary speed is one of them a second; the very fast get to more.
func _turns_to(f: Dictionary, p) -> bool:
	var all: Array = w.fights.filter(func(g): return g.on and g.get("group", -1) == f.group and p.id in [g.a, g.b])
	if all.size() < 2: return true
	if all.any(func(g): return g.floor == p.id or g.held == p.id): return f.floor == p.id or f.held == p.id
	var at: int = all.find(f)
	return posmod(at - f.beat, all.size()) < 1 + int(quick(p) * 4.0)


func a_at(id: int) -> Array:
	return [w.people[id].pos.x, w.people[id].pos.y]


func any() -> bool:
	for f in w.fights:
		if f.on: return true
	return false


## Whether something that happened since `since` has just knocked them across the street.
func _sent_flying(f: Dictionary, p, since: int) -> bool:
	if f.last == since: return false
	var e: Dictionary = w.events[f.last]
	return e.kind == "blow" and e.who.size() > 1 and e.who[1] == p.id and e.d.hit and e.d.get("metres", 0.0) >= 1.0


# ---- where a blow or a throw goes, against where the other one is

## Whether they get themselves out of the way of a lunge, a grab or a dive: they start to move when they have seen it,
## and it either still reaches where they have got to or it does not. Somebody flat, held or reeling stays where they are.
func gets_clear(f: Dictionary, me, foe, takes: float, move := "grab") -> bool:
	if slipped(f, foe): return true
	var guard := {}
	if f.floor != foe.id and f.held != foe.id and f.wait.get(foe.id, 0) == 0:
		var sees: float = maxf(0.1, 0.34 - 0.2 * skill(foe) - 0.1 * quick(foe) + (0.1 if Pools.spent(f, foe.id) else 0.0))
		guard = {"kind": "sidestep" if move != "swing" or w.rng.randf() < 0.5 else "duck", "at": sees * w.rng.randf_range(0.7, 1.3) + 0.04 * (skill(me) - skill(foe))}
	var reach: float = Hitbox.MOVES[move].reach
	var blow := {"at": 0.0, "takes": takes, "move": move, "aim": reach, "aside": w.rng.randfn(0.0, 0.08 * (1.3 - clampf(skill(me), 0.0, 1.0)))}
	return Hitbox.play(blow, {}, guard, reach - 0.08).what != "hit"


## Whether a power takes them out of the way of what would otherwise reach them: passing through it, not being quite
## where they seem, fortune. No roll. They do it for as long as they have the Power to pay, and the surer the power the
## less each time costs. Somebody flat or held cannot. Speed is not counted here: it is how soon and how far they move.
func slipped(f: Dictionary, p) -> bool:
	var share: float = w.habits.fight.slips(p)
	if share <= 0.01 or f.floor == p.id or f.held == p.id: return false
	var cost: float = 6.0 + 30.0 * (1.0 - share)
	if f.get("power", {}).has(p.id):
		if f.power_full.get(p.id, 0.0) <= 0.0:          # nothing but the knack: it draws on their wind
			if Pools.stamina(f, p.id) < cost: return false
			Pools.use(f, p.id, cost)
			return true
		if f.power[p.id] < cost: return false
		f.power[p.id] -= cost
		f.used[p.id] = f.beat
	return true


## How much goes into a contest of holding on and getting loose: muscle, practice, weight and what wind is left.
func grip(f: Dictionary, p) -> float:
	var all: float = 1.0 + strength(p) / 12.0 + 0.8 * skill(p) + 0.25 * (weight(p) + 1.0)
	return all * (0.6 if Pools.spent(f, p.id) else 1.0)


## A second of working at a hold. True once enough has gone into it, which the stronger one manages sooner.
func worked(f: Dictionary, me, foe, against := 1.0) -> bool:
	var at: Dictionary = f.get_or_add("loose", {})
	var mine := grip(f, me)
	at[me.id] = at.get(me.id, 0.0) + mine / (mine + grip(f, foe) * against)
	if at[me.id] < 1.0: return false
	at[me.id] = 0.0
	return true


var passed := [0.0, 1.2]          # where the last thing sent went, see on_target

## Something sent through the air at where they are heading, `speed` metres a second. The part it meets, "" if none.
## `strays` is how far the arm or barrel is out for each metre, `size` how thick the thing is. They move aside if they
## see it early enough, and only so far as there is time for.
func on_target(f: Dictionary, me, foe, strays: float, size: float, speed: float) -> String:
	var flying = w.habits.fight.flying
	var metres: float = Vector2(Vector2(me.pos - foe.pos).length() * w.TILE_METRES, flying.up(me) - flying.up(foe)).length()
	var flies: float = metres / speed
	var spread: float = strays * (1.3 - clampf(skill(me), 0.0, 1.0)) * metres
	var off := Vector2(w.rng.randfn(0.0, spread), w.rng.randfn(0.0, spread))
	# Their lead on a runner is a guess; on somebody standing it is where they are.
	var moved: float = w.rng.randfn(0.0, 0.12 * f.ran.get(foe.id, 0.0) * flies * 4.0)
	if f.floor != foe.id and f.held != foe.id and f.wait.get(foe.id, 0) == 0:
		var sees: float = maxf(0.08, 0.34 - 0.2 * skill(foe) - 0.16 * quick(foe))
		moved += maxf(flies - sees, 0.0) * (1.6 + 6.0 * quick(foe)) * (1.0 if w.rng.randf() < 0.5 else -1.0)
	# Where it goes past them, to the side of their middle and off the ground, so that it can be drawn there.
	passed = [snappedf(off.x - moved, 0.01), snappedf(1.2 + off.y, 0.01)]
	if slipped(f, foe):
		passed[0] = 0.7 if off.x >= 0.0 else -0.7
		return ""
	return Hitbox.shot(off, moved, size)


## One of them was pulled out of it: arrested, moved, or told to run.
func _broken_off(f: Dictionary) -> bool:
	var a = w.people[f.a]
	var b = w.people[f.b]
	var far: float = w.habits.fight.reach(f)
	if f.has("group") and w.fights[f.group].has("sides"): far *= 3.0          # with friends still in it, they come back for more
	if busy(a) and busy(b) and a.status == "free" and b.status == "free" and (a.pos - b.pos).length_squared() < far * far:
		return false
	var last: Dictionary = w.events[f.last]
	if busy(a) and busy(b) and last.kind == "blow" and last.d.has("out"):      # one of them is down in the street, the other still up there
		_end(f, last.who[0], "down")
		return true
	_end(f, -1, "broken_off")
	return true


# ---- one beat

func _beat(f: Dictionary) -> void:
	f.beat += 1
	if _broken_off(f) or _helped(f):
		return
	var a = w.people[f.a]
	var b = w.people[f.b]
	# After a clash people need a moment: they circle, get their hands up and look for an opening.
	if f.get("breather", 0) > 0:
		f.breather -= 1
		if f.held < 0 and f.run < 0 and f.floor < 0 and _near(a, b) and not w.powers.state.up.has(a.id) and not w.powers.state.up.has(b.id):
			for me in [a, b]:
				f.ran[me.id] = 0.0
				if f.wait[me.id] > 0: f.wait[me.id] -= 1
				elif w.rng.randf() < 0.35: _step_round(f, me, b if me == a else a, w.rng.randf() < 0.4)
			return
	# Nobody takes turns: both act every second. Whoever is quicker gets there first, and only being sent flying stops the other.
	var order := [a, b]
	if skill(b) + w.rng.randf() * 0.9 > skill(a) + w.rng.randf() * 0.9 + (0.3 if f.beat == 1 else 0.0): order = [b, a]
	var stood := [a.pos, b.pos, f.n, f.last]
	for me in order:
		if not f.on: return
		if _sent_flying(f, me, stood[3]): continue
		if f.has("group") and not _turns_to(f, me): continue
		if f.wait[me.id] > 0:
			f.wait[me.id] -= 1
			if f.wait[me.id] == 0 and f.floor == me.id and f.pin == 0:
				f.floor = -1
				f.get("pant", []).erase(me.id)
				_note(f, me, "up")
				f.get_or_add("rose", {})[me.id] = f.beat          # and they come back angry
				f.heart[me.id] += 0.12 * me.nerve
			continue
		if _decide(f, me, order[1] if me == order[0] else order[0]):
			if me == order[1] or f.get("breather", 0) == 0: f.breather = int(w.rng.randf() < 0.12 * (1.0 - maxf(quick(a), quick(b))))
	# Two who cannot get at each other do not stand there glaring for ever.
	f.stuck = int(f.get("stuck", 0)) + 1 if f.held < 0 and f.pin == 0 and stood == [a.pos, b.pos, f.n, f.last] else 0
	if f.on and f.stuck >= STUCK:
		_end(f, -1, "broken_off")
	if f.on and (f.n >= LONGEST or f.beat >= TIRED_OUT):
		if f.run >= 0: _end(f, _other(f, f.run), "fled")
		else: _end(f, f.a if f.heart[f.a] >= f.heart[f.b] else f.b, "worn_out")


func _other(f: Dictionary, id: int) -> int:
	return f.b if id == f.a else f.a


func _far(p, q) -> int:
	return maxi(absi(p.pos.x - q.pos.x), absi(p.pos.y - q.pos.y))


func _far_from(p, at: Vector2i) -> int:
	return maxi(absi(p.pos.x - at.x), absi(p.pos.y - at.y))


## Within reach, with no wall between.
func _near(p, q) -> bool:
	return (p.pos - q.pos).length_squared() <= 2 and w.map.between(p.pos, q.pos).x == 0 and w.habits.fight.flying.level(p, q)


func _armed(f: Dictionary, p) -> String:
	return w.items[f.tool].kind if f.tool >= 0 and w.items[f.tool].holder == p.id else ""


## What one person does with this second. True when it touched the other one.
func _decide(f: Dictionary, me, foe) -> bool:
	f.speed = f.ran[me.id]          # how fast they are already going when they act
	f.ran[me.id] = 0.0
	var gear: Dictionary = w.habits.gear.fight_move(f, me, foe) if w.habits.get("gear") else {}
	if not gear.is_empty():
		return true
	if f.held >= 0 and f.pin == 0 and not _near(me, foe):      # stuck in foam, and the other one is not there yet
		if f.held == foe.id:
			_walk(f, me, foe.pos, _pace(me), true)
			return false
		f.stuck = f.get("stuck", 0.0) + 0.12 + 0.1 * strength(me) / 30.0
		var free: bool = f.stuck >= 1.0
		if free: f.stuck = 0.0
		if free: f.held = -1
		_blow(f, me, foe, "break_free", free, "", 0, true)
		return true
	if f.held == me.id:
		return _struggle(f, me, foe)
	if f.held == foe.id:
		return _wrestle(f, me, foe)
	if f.heart[me.id] <= (0.18 if _armed(f, me) == "" else 0.0) or f.run == me.id:
		return _get_away(f, me, foe)
	if f.run == foe.id:
		return _give_chase(f, me, foe)
	if not f.dash[me.id].is_empty():
		return _dash(f, me, foe)
	if f.heart[me.id] < 0.5 and me.id not in f.shouted and w.habits.fight.sturdy(me) < 1.5 and w.rng.randf() < 0.35:
		_shout(f, me)
		return false
	if _armed(f, me) in Arms.GUNS:
		return _aim(f, me, foe)
	var flying = w.habits.fight.flying
	if flying.up(foe) > 1.5 and flying.up(me) <= 0.0 and not flying.can(me):
		return _against_flier(f, me, foe)
	if not _near(me, foe):
		if w.thrown.use(f, me, foe):
			_enough(f, me, foe)
			return true
		return _close_in(f, me, foe)
	return _in_reach(f, me, foe)


# ---- moving about

## Says that something happened that is not a blow. Kept out of the printed story.
func _note(f: Dictionary, me, what: String, d := {}) -> void:
	d.merge({"what": what, "beat": f.beat, "at": a_at(me.id), "over": f.over})
	w.events[w.event("fight_move", [me.id, _other(f, me.id)], w.map.place_of(me.pos), [f.start, f.last], d)].seen = w.events[f.start].seen.duplicate()


## The tiles that parked cars stand on. Nobody in a fight walks or flies through a car.
func _cars() -> Dictionary:
	var out := {}
	for c in w.cars:
		if c.driver >= 0: continue
		for t in w.thrown.tiles(c): out[t] = c.id
	return out


## The way on foot from one tile to another, round the parked cars.
func _way(a: Vector2i, b: Vector2i) -> Array:
	var plain: Array = w.map.path(a, b)
	var cars := _cars()
	if not plain.any(func(c): return cars.has(c) and c != b): return plain
	for c in cars:
		if c != a and c != b: w.map.astar.set_point_solid(c, true)
	var round_them: Array = w.map.path(a, b)
	for c in cars: w.map.astar.set_point_solid(c, false)
	return plain if round_them.is_empty() else round_them


func _walk(f: Dictionary, me, to: Vector2i, tiles: int, stop_short := false) -> void:
	var way: Array = _way(me.pos, to)
	if stop_short and not way.is_empty(): way.pop_back()
	me.path = way
	var was: int = way.size()
	w.move(me, mini(tiles, way.size()))
	if f.ran.has(me.id): f.ran[me.id] = float(w.TILE_METRES * (was - me.path.size()))     # metres in one second
	me.path = []


## Two tiles a second is a run, three a sprint. A bad leg turns a run into a hobble.
func _pace(me) -> int:
	return 2 + int(w.rng.randf() < 0.45 - 0.012 * maxf(me.age - 25, 0.0) - 0.15 * weight(me) + 0.15 * me.nerve) + w.habits.fight.extra_tiles(me)


func _close_in(f: Dictionary, me, foe) -> bool:
	var far := _far(me, foe)
	var got: int = f.arms[me.id]
	if got >= 0 and far <= 5 and w.habits.fight.flying.sees(me, foe) and w.rng.randf() < 0.6:
		return _swing_thing(f, me, foe, true)
	# Someone who did not want this lets the other come to them, and looks for something to hold.
	if got < 0 and _armed(f, me) == "" and w.rng.randf() < 0.3 + 0.3 * float(_armed(f, foe) != "") and _reach_for(f, me, foe):
		return false
	if me.id == f.b and w.rng.randf() < 0.25 and f.over not in ["arrest"]:
		return false
	_walk(f, me, foe.pos, 2, true)
	return false


## One step that keeps them close but not standing still: around the other, or back out of reach.
func _step_round(f: Dictionary, me, foe, back: bool) -> void:
	var best := me.pos as Vector2i
	var top := -INF
	var cars := _cars()
	for x in range(-1, 2):
		for y in range(-1, 2):
			var c: Vector2i = me.pos + Vector2i(x, y)
			if c == me.pos or c == foe.pos or cars.has(c) or not w.map.walkable(c) or w.map.room_of(c) != w.map.room_of(me.pos): continue
			if w.map.room_of(c) < 0 and w.map.tile(c) == w.map.ROAD and w.map.tile(me.pos) != w.map.ROAD and w.rng.randf() < 0.6: continue
			if x != 0 and y != 0 and not (w.map.walkable(me.pos + Vector2i(x, 0)) and w.map.walkable(me.pos + Vector2i(0, y))): continue
			var d: int = (c - foe.pos).length_squared()
			var score: float = w.rng.randf() * 1.5 + (float(d) if back else -absf(d - 1.5))
			if score > top:
				top = score
				best = c
	me.pos = best


## Breaks off for a few seconds to somewhere better: across the room, behind something, out of the door.
## They have not given up. The other one has to come after them.
func _break_off(f: Dictionary, me, foe) -> bool:
	var here: int = w.map.place_of(me.pos)
	var best := Vector2i.ZERO
	var top := 2.5
	var cars := _cars()
	var spots := []
	for i in 7: spots.append(me.pos + Vector2i(w.rng.randi_range(-7, 7), w.rng.randi_range(-7, 7)))
	if here >= 0 and f.over != "robbery": spots.append(w.places[here].front)
	for c in spots:
		if not w.map.walkable(c) or cars.has(c) or w.map.place_of(c) != here and c != spots[-1] or w.map.tile(c) == w.map.ROAD and w.rng.randf() < 0.7: continue
		var score: float = Vector2(c - foe.pos).length() - 0.4 * Vector2(c - me.pos).length() + 2.0 * float(w.map.room_of(c) != w.map.room_of(me.pos))
		if score > top:
			var way: Array = _way(me.pos, c)
			if way.is_empty() or way.size() > 12 or foe.pos in way.slice(0, 2): continue
			top = score
			best = c
	if top <= 2.5: return false
	f.dash[me.id] = [best.x, best.y, w.rng.randi_range(2, 5)]
	return true


func _dash(f: Dictionary, me, foe) -> bool:
	var d: Array = f.dash[me.id]
	var to := Vector2i(d[0], d[1])
	d[2] -= 1
	_walk(f, me, to, _pace(me))
	if d[2] <= 0 or me.pos == to or _far(me, foe) > 6: f.dash[me.id] = []
	return false


## A place to run to with the other one not in the way. Empty when they are cornered.
func _way_out(me, foe) -> Array:
	var found := []
	for l in w.places:
		var at: Vector2i = l.safe if l.id == me.home else l.front
		var mine: float = w.map.apart(at, me.pos)
		if mine < 6.0: continue
		var score: float = w.map.apart(at, foe.pos) - mine - absf(mine - 16.0) * 0.25 + (4.0 if l.id == me.home else 0.0) + (3.0 if l.kind == "police" and me.plan < 0 else 0.0)
		found.append([score, l.id, at])
	found.sort()
	for i in range(1, mini(4, found.size()) + 1):
		var way: Array = _way(me.pos, found[-i][2])
		if way.is_empty() or foe.pos in way.slice(0, 3): continue
		return [found[-i][2].x, found[-i][2].y]
	return []


func _get_away(f: Dictionary, me, foe) -> bool:
	if f.goal.is_empty() or f.run != me.id:
		f.goal = _way_out(me, foe)
		if f.goal.is_empty() or _near(me, foe) and w.rng.randf() < 0.12:
			return _cornered(f, me, foe)
		f.run = me.id
		f.lead = 0
		if f.floor == me.id: f.floor = -1
		if f.arms[me.id] >= 0 and _near(me, foe) and w.rng.randf() < 0.6:       # throws it at them and goes
			return _swing_thing(f, me, foe, true)
		if _near(me, foe) and w.rng.randf() < (0.4 if has_mark(me, "leg") else 0.18) and f.wait[foe.id] == 0:
			f.run = -1
			_blow(f, me, foe, "flee", false, "", 0, true)
			return true
		_blow(f, me, foe, "flee", true, "", 0, true)
	var was: Vector2i = me.pos
	var to := Vector2i(f.goal[0], f.goal[1])
	_walk(f, me, to, _pace(me))
	f.breath[me.id] -= 1
	# A door between them buys a second or two.
	if _near(me, foe) == false and w.map.room_of(was) >= 0 and w.map.room_of(me.pos) != w.map.room_of(was) and f.lead < 2 and w.map.tile(_door_between(was, me.pos)) == w.map.DOOR and w.rng.randf() < 0.55:
		f.lead += 1
		f.wait[foe.id] = maxi(f.wait[foe.id], 2)
		var door := _door_between(was, me.pos)
		_note(f, me, "door", {"to": [door.x, door.y]})
	elif _far(me, foe) <= 3 and f.wait[foe.id] == 0 and w.rng.randf() < 0.16 + 0.1 * me.sharp:      # pulls something over behind them
		for t in f.things:
			if not t.gone and t.by < 0 and maxi(absi(t.at[0] - me.pos.x), absi(t.at[1] - me.pos.y)) <= 1:
				t.gone = true
				Things.leave(w, t)
				f.wait[foe.id] = 1
				_note(f, me, "topple", {"thing": t.kind, "to": t.at.duplicate()})
				break
	if me.pos == to or _far(me, foe) >= 9 or _far(me, foe) >= 6 and not w.can_see(foe, me.pos) or f.breath[foe.id] <= 0:
		_end(f, foe.id, "fled")
	return false


func _door_between(a: Vector2i, b: Vector2i) -> Vector2i:
	for c in [a] + _way(a, b):
		if w.map.tile(c) == w.map.DOOR: return c
	return a


## Nowhere to go. Some put their hands up. Some find out what they can do.
func _cornered(f: Dictionary, me, foe) -> bool:
	f.run = -1
	if me.id in f.cornered or w.rng.randf() > 0.25 + 0.5 * me.nerve:
		_blow(f, me, foe, "surrender", true, "", 0, true)
		_end(f, foe.id, "gave_up")
		return true
	f.cornered.append(me.id)
	f.heart[me.id] = 0.2 + 0.2 * me.temper
	_note(f, me, "cornered")
	return false


## Do they go after someone who runs?
func _wants_more(f: Dictionary, me, foe) -> bool:
	match f.over:
		"arrest", "stop": return me.id == (f.b if f.over == "arrest" else f.a)
		"robbery": return false
		"visit": return me.id == f.a and w.map.place_of(foe.pos) >= 0
	return f.heart[me.id] > 0.3 and me.temper + (0.3 if me.id == f.a else 0.0) > 0.55 and f.hurt[foe.id] < 24.0


func _give_chase(f: Dictionary, me, foe) -> bool:
	if not _wants_more(f, me, foe):
		if _far(me, foe) >= 4 or w.map.room_of(me.pos) != w.map.room_of(foe.pos):
			_end(f, me.id, "fled")
		return false
	if _armed(f, me) in Arms.GUNS and f.over != "stop" and me.temper > 0.6 and w.can_see(me, foe.pos) and w.rng.randf() < 0.15:
		return _aim(f, me, foe)
	if _far(me, foe) > 1: _walk(f, me, foe.pos, _pace(me), true)
	f.breath[me.id] -= 1
	if _far(me, foe) in [2, 3] and f.arms[me.id] >= 0 and w.can_see(me, foe.pos):
		return _swing_thing(f, me, foe, true)
	if not _near(me, foe): return false
	# Close enough to bring them down.
	f.n += 1
	f.run = -1
	if not gets_clear(f, me, foe, 0.26 + 0.05 * weight(me)):
		f.held = foe.id
		f.pin = 1
		_floored(f, foe, _wound(f, me, foe, "tackle", w.rng.randi_range(2, 6), ""), 1)
	else:
		f.run = foe.id
		f.wait[me.id] = 2
		_blow(f, me, foe, "tackle", false, "", 0, true)
	_enough(f, me, foe)
	return true


# ---- help

func _shout(f: Dictionary, me) -> void:
	f.shouted.append(me.id)
	_note(f, me, "shout")
	if f.over not in ["debt", "grudge", "visit"] or f.help >= 0:
		return
	var best := 0.55
	for id in w.who_hears(me.pos, 16):
		var p = w.people[id]
		if id in [f.a, f.b] or p.status != "free" or w.asleep(p) or p.plan >= 0 or p.act.get("k", "") in ["fight", "down", "call", "chase", "escort", "respond", "rob", "flee", "step_in"]:
			continue
		var will: float = 0.5 * p.nerve + 0.006 * p.rel.get(me.id, 0.0) + (0.5 if p.role in ["officer", "bartender", "bar owner", "bank guard"] else 0.0) - 0.02 * _far(p, me) - p.injury / 60.0
		if will > best:
			best = will
			f.help = id
	if f.help >= 0: _comes(f, w.people[f.help])


func _comes(f: Dictionary, p) -> void:
	if not f.on:          # it finished in the same second, so there is nothing to step into
		f.help = -1
		return
	f.help = p.id
	w.stop(p)
	w.things.get_out(p)
	p.act = {"k": "step_in"}
	p.next = w.NEVER
	_note(f, w.people[f.a], "help", {"who": p.id})


## Somebody is on their way to pull them apart. True when they get there.
func _helped(f: Dictionary) -> bool:
	var a = w.people[f.a]
	if f.help < 0 and f.over in ["debt", "grudge"] and f.beat % BEATS == 1:       # the law may walk by
		for o in w.people:
			if o.role == "officer" and o.id != f.a and o.id != f.b and o.status == "free" and o.act.get("k", "") == "patrol" and w.can_see(o, a.pos):
				_comes(f, o)
				break
	if f.help < 0: return false
	var p = w.people[f.help]
	if p.status != "free" or p.act.get("k", "") != "step_in":
		f.help = -1
		return false
	var b = w.people[f.b]
	var who = a if _far(p, a) < _far(p, b) else b
	if _far(p, who) > 1:
		_walk(f, p, who.pos, 3, true)
	if _far(p, who) > 1 or _far(a, b) > 3: return false
	f.last = w.event("broken_up", [p.id, f.a, f.b], w.map.place_of(who.pos), [f.start, f.last], {"law": p.role == "officer", "beat": f.beat})
	_end(f, -1, "broken_up")
	return true


# ---- loose things

func _reach_for(f: Dictionary, me, foe, overhead := false) -> bool:
	if strength(me) >= 20.0 and not overhead: return false      # nobody who can throw a car picks up a crate
	var keen: float = {"scared": 0.75, "brawler": 0.6, "plain": 0.5, "masked": 0.35, "trained": 0.12}[style(me)] - 0.35 * me.honesty * float(f.hurt[me.id] < 5.0)
	if not overhead and w.rng.randf() > keen: return false
	var best := -1
	var near := 4
	for i in f.things.size():
		var t: Dictionary = f.things[i]
		var at := Vector2i(t.at[0], t.at[1])
		var d: int = maxi(absi(at.x - me.pos.x), absi(at.y - me.pos.y))
		if t.gone or t.by >= 0 or d >= near or w.map.room_of(at) != w.map.room_of(me.pos) or d > maxi(absi(at.x - foe.pos.x), absi(at.y - foe.pos.y)): continue
		near = d
		best = i
	if best < 0: return false
	var t: Dictionary = f.things[best]
	_walk(f, me, Vector2i(t.at[0], t.at[1]), 2)
	if a_at(me.id) == t.at:
		t.by = me.id
		f.arms[me.id] = best
		_note(f, me, "take", {"thing": t.kind, "to": t.at.duplicate()})
	return true


## Hits them with it, or hurls it.
func _swing_thing(f: Dictionary, me, foe, hurl: bool) -> bool:
	var t: Dictionary = f.things[f.arms[me.id]]
	var kind: Array = Things.KINDS[t.kind]
	f.n += 1
	var move := "hurl" if hurl else "smash"
	var met: String = on_target(f, me, foe, 0.09, 0.2, 13.0) if hurl else ""
	var hit: bool = met != "" if hurl else not gets_clear(f, me, foe, 0.3, "swing")
	var let_go: bool = hurl or hit and (kind[2] or w.rng.randf() < 0.5) or not hit and w.rng.randf() < 0.2
	if let_go:
		t.by = -1
		t.at = a_at(foe.id)
		t.gone = kind[2] and (hit or hurl)
		Things.leave(w, t)
		f.arms[me.id] = -1
	if hit: _wound(f, me, foe, move, w.rng.randi_range(kind[0], kind[1]), "", "", {"thing": t.kind, "broke": let_go and kind[2] and (hit or hurl), "lost": let_go})
	else:
		_blow(f, me, foe, move, false, "", 0, true, "", "", {"thing": t.kind, "broke": let_go and kind[2] and (hit or hurl), "lost": let_go})
		if hurl: _stray(f, me, foe, "")
	_enough(f, me, foe)
	return true


func _drop(f: Dictionary, p) -> void:
	if f.arms[p.id] < 0: return
	f.things[f.arms[p.id]].by = -1
	f.things[f.arms[p.id]].at = a_at(p.id)
	Things.leave(w, f.things[f.arms[p.id]])
	f.arms[p.id] = -1


# ---- a gun

func _aim(f: Dictionary, me, foe) -> bool:
	if _far(me, foe) > 6 or not w.habits.fight.flying.sees(me, foe):
		_walk(f, me, foe.pos, 2, true)
		return false
	f.wait[me.id] = 3
	var met: String = on_target(f, me, foe, 0.05, 0.02, 90.0 if quick(foe) < 0.01 else 90.0 - 70.0 * quick(foe))          # the very fast see it as something slower
	var hit: bool = met != ""
	# Most people with a gun do not want to fire it.
	var gun: Dictionary = w.items[f.tool]
	var empty: bool = gun.get("charge", 1) <= 0
	if empty or f.heart[me.id] >= 0.55 and w.rng.randf() >= 0.14 + 0.35 * me.temper * (1.0 - me.honesty):
		f.heart[foe.id] -= 0.12 + 0.18 * w.rng.randf()       # pointing it is enough for some
		f.n += 1
		_blow(f, me, foe, "draw", true, "", 0, f.n > 1, gun.kind)
		return true
	f.shot = true
	f.n += 1
	if gun.has("charge"): gun.charge -= 1
	if hit: _wound(f, me, foe, "shoot", w.rng.randi_range(HARM[gun.kind][0], HARM[gun.kind][1]), gun.kind, "", {"part": met, "pass": passed.duplicate()})
	else:
		var past: Array = passed.duplicate()
		_blow(f, me, foe, "shoot", false, "", 0, false, gun.kind, "", {"pass": past})
		_in_the_way(f, me, foe, past[0])
	f.heart[foe.id] -= 0.4
	if f.over in ["robbery", "stop", "arrest"]: w.crime._noise(w.plans[f.after.plan], me.pos, 60, "shot")
	_enough(f, me, foe)
	return true


# ---- within reach

func _in_reach(f: Dictionary, me, foe) -> bool:
	var how := style(me)
	var tool := _armed(f, me)
	var against := _armed(f, foe)
	var law: bool = f.over == "arrest" and me.id == f.b or f.over == "stop" and me.id == f.a
	if f.floor == foe.id:                 # the other one is on the ground
		if law or w.rng.randf() < 0.35 + 0.3 * me.temper: return _pin(f, me, foe)
		if w.rng.randf() < 0.6:            # lets them get up, or gets some room
			_step_round(f, me, foe, true)
			return false
	# Safety first: the hurt, the frightened and the unarmed do not stand there and take it.
	var careful: float = 0.05 + 0.35 * clampf(0.6 - f.heart[me.id], 0.0, 0.6) + (0.2 if against != "" and tool == "" else 0.0) + (0.1 if how == "scared" else 0.0) + f.hurt[me.id] / 250.0
	var charge: bool = f.speed >= 4.0 and f.arms[me.id] < 0 and w.rng.randf() < 0.7       # they came to hit, not to stop
	var r: float = 1.0 if charge else w.rng.randf()
	if r < careful:
		if not law and w.rng.randf() < 0.35 and _break_off(f, me, foe): return _dash(f, me, foe)
		_step_round(f, me, foe, true)
		return false
	if r < careful + {"trained": 0.05, "masked": 0.08, "plain": 0.05, "brawler": 0.02, "scared": 0.1}[how]:
		_step_round(f, me, foe, false)
		return false
	if f.arms[me.id] >= 0: return _swing_thing(f, me, foe, false)
	if tool == "" and not charge and _reach_for(f, me, foe): return false
	f.n += 1
	var move := "strike"
	r = w.rng.randf()
	if charge and tool == "": move = "strike" if r < 0.6 else ("shove" if r < 0.8 else "takedown")
	elif against != "" and tool == "" and r < 0.3 + 0.2 * me.nerve: move = "disarm"
	elif law and r < 0.55: move = "clinch"
	elif tool == "" and r < {"trained": 0.4, "masked": 0.35, "brawler": 0.32, "plain": 0.24, "scared": 0.12}[how] * (0.3 if strength(me) >= 20.0 else 1.0) + 0.12 * weight(me): move = "clinch"      # the very strong would rather hit
	elif tool == "" and weight(me) >= weight(foe) and r > 0.9: move = "throw"
	elif tool == "" and r > 0.84: move = "shove"
	if move == "strike":
		_trade(f, me, foe, tool)
		return true
	var hit: bool = not gets_clear(f, me, foe, 0.28)
	match move:
		"disarm":
			if hit:
				w.give(w.items[f.tool], me.id, -1, f.last)
				f.heart[foe.id] -= 0.25
				f.heart[me.id] += 0.1
			_blow(f, me, foe, "disarm", hit, "", 0, not hit, w.items[f.tool].kind)
		"clinch":
			if hit:
				f.held = foe.id
				f.pin = 0
				f.heart[foe.id] -= 0.06
				_drop(f, foe)
			_blow(f, me, foe, "clinch", hit, "", 0, true, "", "", {"hold": HOLDS[w.rng.randi_range(0, HOLDS.size() - 1)]})
		"shove", "throw": _hurl_body(f, me, foe, move, hit)
		"takedown": _take_down(f, me, foe, hit)
	_enough(f, me, foe)
	return true


# ---- blows that are answered

## Can they do anything about the next blow?
func _ready(f: Dictionary, p) -> bool:
	return f.on and f.held < 0 and f.pin == 0 and f.floor != p.id and f.wait[p.id] == 0 and p.status == "free" and _armed(f, p) not in Arms.GUNS


## A second of real fighting, both at once. Nothing here is a roll to hit. Each of them throws their own quick blows at
## their own pace, and where the fists are at each moment settles it: two that are out together meet, a blow that arrives
## while the other is still pulling back an arm goes in, and one there was time to see coming is blocked or ducked.
const TOGETHER := 0.15       # seconds apart or less, and the two blows meet
const MATCH := 1.7           # neither goes through the other unless it has this many times the weight behind it


func _trade(f: Dictionary, me, foe, tool: String) -> void:
	if f.get("traded", -1) == f.beat: return          # they were already in it together this second
	f.traded = f.beat
	var back: bool = _ready(f, foe) and f.heart[foe.id] > 0.2 and f.ran[foe.id] < 4.0 and Pools.stamina(f, foe.id) >= 6.0
	var rose: Dictionary = f.get("rose", {})
	var side := {}
	for p in [me, foe]:
		var seeing: float = maxf(0.1, 0.34 - 0.2 * skill(p) - 0.1 * quick(p) - 0.05 * Pools.training(w, p) + (0.1 if Pools.spent(f, p.id) else 0.0))
		side[p.id] = {"react": seeing, "takes": 0.3 / clampf(pace(p), 0.7, 2.0), "links": 0, "thrown": 0, "most": maxi(1, Pools.chain(w, p)),
			"at": INF, "free": -1.0, "tool": _armed(f, p), "luck": 0.6 if rose.get(p.id, -9) >= f.beat - 4 else 1.0}
	# Who gets going first: the one who chose this moment, unless the other was waiting for them.
	side[me.id].at = w.rng.randf_range(0.0, 0.16)
	side[me.id].tool = tool
	if back: side[foe.id].at = w.rng.randf_range(0.0, 0.16) + side[foe.id].react * 0.5 * side[foe.id].luck
	for p in [me, foe]: side[p.id].next = _swing(f, p, side[p.id])
	for i in 10:
		var by = me if side[me.id].at <= side[foe.id].at else foe
		var to = foe if by == me else me
		var a: Dictionary = side[by.id]
		var b: Dictionary = side[to.id]
		if a.at == INF or a.at > 1.6: return          # a second is all there is
		if i > 0 and i % 2 == 0: f.n += 1
		var mine: Dictionary = a.next
		var theirs: Dictionary = b.next if b.at != INF and absf(a.at - b.at) < mine.takes else {}
		var apart: float = w.rng.randf_range(0.78, 0.96)
		var one := _thrown(by, mine, a.at, apart)
		var two := _thrown(to, theirs, b.at, apart) if not theirs.is_empty() else {}
		# What the other one chooses to do about it, if they are free to and see it coming in time.
		var guard := {}
		if theirs.is_empty() and b.free <= a.at - mine.takes * 0.5:
			guard = _defence(to, mine, a.at, b.react / a.luck)
			# Or throw their own straight into it, which is what somebody who is still in the exchange does.
			if b.at != INF and not b.next.is_empty() and mine.tool == "" and b.next.tool == "" and w.rng.randf() < 0.3 + 0.3 * clampf(skill(to), 0.0, 1.0):
				theirs = b.next
				two = _thrown(to, theirs, maxf(guard.at, a.at), apart)
				b.at = two.at
				guard = {}
		var met: Dictionary = Hitbox.play(one, two, guard, apart)
		if met.what != "miss" and slipped(f, to): met = {"what": "miss", "who": 0}          # it reaches them and a power takes them out of its way
		if met.what == "met":
			var more_mine := _weight(by, mine, f)
			var more_theirs := _weight(to, theirs, f)
			if mine.tool == "" and theirs.tool == "" and maxf(more_mine, more_theirs) < MATCH * minf(more_mine, more_theirs):
				_fists_meet(f, by, to, minf(strength(by), strength(to)))
				if not f.on or f.floor >= 0 or not _near(by, to): return
				_after_swing(f, by, a, mine)
				_after_swing(f, to, b, theirs)
				continue
			# One goes straight through the other, and only that one lands.
			if more_theirs > more_mine or theirs.tool == "blade" and mine.tool != "blade":
				var was = by
				by = to
				to = was
				a = side[by.id]
				b = side[to.id]
				mine = a.next
			b.at += b.takes          # theirs is knocked aside
			mine.more.part = "arm" if strength(by) <= strength(to) else "body"
			_lands(f, by, to, a, mine, true)
		elif met.what == "hit":
			if met.who == 1:          # theirs got there
				var was = by
				by = to
				to = was
				a = side[by.id]
				b = side[to.id]
				mine = a.next
			mine.more.part = met.part
			_lands(f, by, to, a, mine, false)
		else:
			# It met their guard, or the air where they had been.
			var how := "block" if met.what == "blocked" else "dodge"
			_stopped(f, by, to, how, mine.tool, mine.more)
			f.speed = 0.0
			a.links = 0
			b.free = a.at + 0.1
			if not f.on or not _near(by, to) or not _ready(f, to): return
			b.at = a.at + maxf(b.react, 0.12) + TOGETHER          # and straight back with their own
			if b.next.is_empty(): b.next = _swing(f, to, b)
			_after_swing(f, by, a, mine)
			continue
		if not f.on or mine.more.has("finisher") or f.floor == to.id or not _near(by, to): return
		b.at = maxf(b.at, a.at + b.react)          # being hit puts them off their own
		b.free = a.at + 0.15
		_after_swing(f, by, a, mine)
		if Pools.stamina(f, by.id) < 6.0: a.at = INF          # out of breath


## One blow as it will travel: the move, where it is aimed and how long it is on the way.
func _thrown(p, swing: Dictionary, at: float, apart: float) -> Dictionary:
	var kind: String = swing.get("move", "jab")
	# A practised hand puts it where it is meant to go.
	var stray: float = 0.07 * (1.3 - clampf(skill(p), 0.0, 1.0))
	return {"at": at, "takes": swing.takes, "move": kind, "aim": apart + 0.06 + w.rng.randfn(0.0, stray), "aside": w.rng.randfn(0.0, stray)}


## What somebody does about a blow they can see: hands up, under it, away from it or to the side. The quick and the
## practised read where it is going and pick what gets them clear of that; others just do something.
func _defence(p, coming: Dictionary, at: float, react: float) -> Dictionary:
	var high: float = Hitbox.MOVES[coming.move].high
	var kinds := ["guard", "lean", "sidestep", "duck"]
	var best: Array = ["duck", "guard"] if high > 1.45 else ["guard", "lean"] if high > 0.9 else ["lean", "sidestep"]
	var reads: bool = w.rng.randf() < 0.25 + 0.6 * clampf(skill(p), 0.0, 1.0)
	var kind: String = best[w.rng.randi_range(0, 1)] if reads else kinds[w.rng.randi_range(0, 3)]
	return {"kind": kind, "at": at + react * w.rng.randf_range(0.5, 1.1) - 0.1}


## How much of themselves is behind a blow, from 0 to 1: what wind they have left. A tired arm sends nobody as far.
func behind(f: Dictionary, p) -> float:
	var full: float = f.get("stam_full", {}).get(p.id, 0.0)
	return clampf(Pools.stamina(f, p.id) / full, 0.0, 1.0) if full > 0.0 else 0.5


## The blow met a guard or nothing: written down, and what it did to their nerve.
func _stopped(f: Dictionary, me, foe, how: String, tool: String, more: Dictionary) -> void:
	if how == "dodge":
		_blow(f, foe, me, "dodge", true, "", 0, true, "", "", more)
		_stray(f, me, foe, tool)
		return
	var force: Dictionary = Push.work_out("strike", me.build, strength(me), f.speed, foe.build, f.ran[foe.id], behind(f, me))
	_heavier(force, foe)
	# Arms take the half of it, and strong ones more than that.
	var v := maxf(force.push * 0.5 - Push.BRACED - 0.2 * (Push.of_strength(strength(foe)) - Push.of_strength(0.0)), 0.0) / float(Push.KG[foe.build])
	var d := more.duplicate()
	d.merge(_slide(f, me, foe, v))
	var ev := _blow(f, me, foe, "block", false, "", 0, true, "", d.get("into", ""), d)
	for b in d.get("through", []): w.walls.told(b, [me.id, foe.id], ev, f.beat)
	f.heart[foe.id] += 0.02
	f.heart[me.id] -= 0.02


## The next thing somebody throws: quick hands and feet while there is wind for them, then the big one they were for.
func _swing(f: Dictionary, p, s: Dictionary) -> Dictionary:
	var tool: String = s.tool
	var more := {}
	var takes: float = s.takes
	var chained: bool = tool == "" and s.most >= 3
	if chained and s.links >= 2 and Pools.stamina(f, p.id) >= 16.0 and (s.thrown >= s.most - 1 or Pools.stamina(f, p.id) < Pools.SPENT + 8.0 or w.rng.randf() < 0.22):
		more = {"finisher": true, "chain": s.links}
		takes *= 1.5          # a wind-up anybody quick can see
	elif chained:
		more = {"effort": snappedf(w.rng.randf_range(0.22, 0.38), 0.01)}
		if w.rng.randf() < 0.32: more.limb = "kick"
	if s.thrown > 0: more.after = f.last
	var move: String = "swing" if tool != "" else ["jab", "cross", "hook", "body"][w.rng.randi_range(0, 3)]
	if more.get("limb", "") == "kick": move = ["kick", "low kick", "high kick"][w.rng.randi_range(0, 2)]
	if more.has("finisher"): move = "high kick" if w.rng.randf() < 0.3 else "hook"
	more.swung = move          # so it is drawn as the same blow that connected
	return {"more": more, "takes": takes, "tool": tool, "move": move}


## What is behind a blow, to set one against another.
func _weight(p, swing: Dictionary, f: Dictionary) -> float:
	var full: float = 1.25 if swing.more.has("finisher") else float(swing.more.get("effort", 1.0))
	return Push.of_strength(strength(p)) * full * (0.65 + 0.35 * Pools.stamina(f, p.id) / 100.0) * (1.0 + f.speed / 8.0)


func _lands(f: Dictionary, by, to, a: Dictionary, swing: Dictionary, through: bool) -> void:
	var more: Dictionary = swing.more
	if through: more.merge({"through_theirs": true})
	_wound(f, by, to, "strike", maxi(2, roundi(_punch(by, swing.tool) * (0.55 if more.has("effort") else 1.0))), swing.tool, "", more)
	_enough(f, by, to)
	f.speed = 0.0          # the run went into the first one
	a.links += 1


func _after_swing(f: Dictionary, p, s: Dictionary, swing: Dictionary) -> void:
	s.thrown += 1
	s.free = maxf(s.free, s.at + 0.1)
	if swing.more.has("finisher") or s.thrown >= s.most or swing.tool == "" and s.most < 3 and w.rng.randf() > 0.45 + 0.15 * p.temper:
		s.at = INF
		return
	s.at += swing.takes + w.rng.randf_range(0.0, 0.08)
	s.next = _swing(f, p, s)


## A caught fist: they have the one who threw it.
func _turned_round(f: Dictionary, by, to) -> bool:
	f.n += 1
	var r: float = w.rng.randf()
	if r >= 0.75: return false
	if r < 0.45: _hurl_body(f, to, by, "throw", true)
	else:
		f.held = by.id
		_drop(f, by)
		_blow(f, to, by, "clinch", true, "", 0, true, "", "", {"hold": "arm lock"})
	_enough(f, to, by)
	return true


## What the other one does about a blow that does not land: gets out of its way, takes it on the arms, or catches the
## fist. Nobody blocks a blade, and nobody stops a fist that would go straight through them.
func _stop_it(f: Dictionary, me, foe, tool: String, more: Dictionary) -> String:
	var how := "dodge"
	var winded: bool = Pools.spent(f, foe.id)          # too tired to get their arms up in time, more often than not
	var force: Dictionary = Push.work_out("strike", me.build, strength(me), f.speed, foe.build, f.ran[foe.id], behind(f, me))
	_heavier(force, foe)
	# Arms and legs take the half of it, and strong ones more than that.
	force.v = maxf(force.push * 0.5 - Push.BRACED - 0.2 * (Push.of_strength(strength(foe)) - Push.of_strength(0.0)), 0.0) / Push.KG[foe.build]
	if tool == "" and _ready(f, foe) and w.habits.fight.flying.level(me, foe):
		var r: float = w.rng.randf()
		var hands := 0.12 + 0.3 * (skill(foe) - 0.4) + 0.004 * maxf(strength(foe) - strength(me), 0.0)
		if strength(me) > strength(foe) + 12.0 or f.speed >= 4.0 or _armed(f, foe) != "": hands = 0.0
		if r < hands: how = "catch"
		elif force.v < 6.0 and r < hands + {"trained": 0.55, "masked": 0.35, "brawler": 0.5, "plain": 0.4, "scared": 0.5}[style(foe)] * (0.5 if winded else 1.0): how = "block"
	if how == "dodge":
		_blow(f, foe, me, "dodge", true, "", 0, true, "", "", more)
		_stray(f, me, foe, tool)
		return how if _ready(f, foe) else ""
	var d := more.duplicate()
	if how == "block": d.merge(_slide(f, me, foe, force.v))
	var ev := _blow(f, me, foe, how, false, "", 0, how == "block", "", d.get("into", ""), d)
	for b in d.get("through", []): w.walls.told(b, [me.id, foe.id], ev, f.beat)
	f.heart[foe.id] += 0.02
	f.heart[me.id] -= 0.02 if how == "block" else 0.06
	return how


## Pushed back on their feet, at this speed. {} if it is not even a step.
func _slide(f: Dictionary, me, foe, v: float) -> Dictionary:
	if Push.metres_for(v) < 0.6: return {}
	var gone := _push(f, me, foe, {"metres": minf(Push.metres_for(v), 9.0)})
	var d := {"v": snappedf(v, 0.01), "metres": gone.metres, "stop": gone.stop, "into": gone.what}
	if gone.has("out"): d.merge({"out": gone.out, "inside": gone.inside, "fall": gone.fell, "from_up": gone.high, "down": true})
	if not gone.through.is_empty(): d.through = gone.through
	return d


## Fist against fist. Between ordinary people it hurts their hands. Between the very strong the air itself gives way:
## both are pushed apart, and windows near them break.
func _fists_meet(f: Dictionary, me, foe, least: float) -> void:
	var d := {"with": "fists", "both": true, "strengths": [strength(me), strength(foe)]}
	var ev := _blow(f, me, foe, "clash", false, "", 0, least < 20.0, "", "", d)
	f.speed = 0.0
	if least < 20.0: return
	f.met = f.beat
	_thrown_apart(f, me, foe, ev, Push.of_strength(strength(me)) * 0.3, Push.of_strength(strength(foe)) * 0.3)
	w.events[ev].d.broke = w.habits.fight.clashes.windows(f, me, foe, ev, 1 + int(least / 15.0), 2 + int(least / 14.0))


## Both go backwards from where the two met, each by what the other put into it.
func _thrown_apart(f: Dictionary, me, foe, ev: int, mine: float, theirs: float) -> void:
	var d: Dictionary = w.events[ev].d
	var here: Vector2i = me.pos
	var far := _slide(f, me, foe, maxf(mine - Push.BRACED, 0.0) / Push.KG[foe.build])
	d.merge(far, true)
	var there: Vector2i = foe.pos
	foe.pos = Vector2i(d.to[0], d.to[1])          # it pushes from where they stood
	me.pos = here
	var back := _slide(f, foe, me, maxf(theirs - Push.BRACED, 0.0) / Push.KG[me.build])
	foe.pos = there
	if not back.is_empty(): d.back = back
	for q in [far, back]:
		for b in q.get("through", []): w.walls.told(b, [me.id, foe.id], ev, f.beat)


func _punch(me, tool: String) -> int:
	var h: Array = HARM[tool]
	return int(w.rng.randf_range(h[0], h[1])) if tool != "" else w.rng.randi_range(3, 10)


func _hurl_body(f: Dictionary, me, foe, move: String, hit: bool) -> void:
	if not hit:
		_blow(f, me, foe, move, false, "", 0, true)
		return
	f.held = -1
	f.pin = 0
	_wound(f, me, foe, move, w.rng.randi_range(2, 5) + (3 if move == "slam" else 0), "")


func _take_down(f: Dictionary, me, foe, hit: bool) -> void:
	if not hit:
		_blow(f, me, foe, "takedown", false, "", 0, true)
		return
	_drop(f, foe)
	f.held = foe.id
	f.pin = 1
	_floored(f, foe, _wound(f, me, foe, "takedown", w.rng.randi_range(2, 5), ""), 0)


func _pin(f: Dictionary, me, foe) -> bool:
	f.n += 1
	f.held = foe.id
	f.pin = 1
	f.floor = foe.id
	f.wait[foe.id] = 0
	f.heart[foe.id] -= 0.1
	_blow(f, me, foe, "pin", true, "", 0, true)
	return true


# ---- wrestling

## The one with the hold: hit, slam, take down, keep them there.
func _wrestle(f: Dictionary, me, foe) -> bool:
	f.n += 1
	if f.pin > 0:
		f.pin += 1
		if f.over in ["arrest", "stop"] and f.pin >= 4 and me.id == (f.b if f.over == "arrest" else f.a):
			_blow(f, me, foe, "pin", true, "", 0, false)
			_end(f, me.id, "pinned")
			return true
		if f.pin >= 5 and f.heart[foe.id] < 0.45:
			_blow(f, foe, me, "surrender", true, "", 0, true)
			_end(f, me.id, "gave_up")
			return true
		f.heart[foe.id] -= 0.06
		if w.rng.randf() < 0.3 + 0.5 * me.temper - 0.3 * float(me.role in ["officer", "detective"]): _wound(f, me, foe, "strike", _punch(me, ""), "")
		else: _blow(f, me, foe, "pin", true, "", 0, true)
		_enough(f, me, foe)
		return true
	var r: float = w.rng.randf()
	var good: bool = grip(f, me) * 1.35 >= grip(f, foe)          # they already have hold of them
	if r < 0.3: _hurl_body(f, me, foe, "slam", good)
	elif r < 0.5: _hurl_body(f, me, foe, "throw", good)
	elif r < 0.72:
		_take_down(f, me, foe, good)
	elif good: _wound(f, me, foe, "strike", _punch(me, ""), "")
	else: _blow(f, me, foe, "clinch", true, "", 0, true, "", "", {"hold": HOLDS[w.rng.randi_range(0, HOLDS.size() - 1)]})
	_enough(f, me, foe)
	return true


## The one being held: slip out, turn it round, or hit back from where they are.
func _struggle(f: Dictionary, me, foe) -> bool:
	f.n += 1
	var r: float = w.rng.randf()
	var good: bool = worked(f, me, foe, 2.0 if f.pin > 0 else 1.4)
	if f.heart[me.id] <= 0.0 and w.rng.randf() < 0.4:
		_blow(f, me, foe, "surrender", true, "", 0, true)
		_end(f, foe.id, "gave_up")
		return true
	if r < 0.4 or good and skill(me) > skill(foe) + 0.15:
		if good:
			f.held = foe.id
			f.heart[me.id] += 0.08
			f.heart[foe.id] -= 0.08
			f.floor = foe.id if f.pin > 0 else -1
			f.pin = mini(f.pin, 1)
		_blow(f, me, foe, "reverse", good, "", 0, true)
	elif r < 0.8 or f.pin > 0:
		if good:
			f.held = -1
			f.pin = 0
			f.floor = -1
		_blow(f, me, foe, "break_free", good, "", 0, true)
		if good: _step_round(f, me, foe, true)
	elif good or grip(f, me) >= grip(f, foe): _wound(f, me, foe, "strike", maxi(2, _punch(me, "") - 3), "")          # room enough to hit back from where they are
	else: _blow(f, me, foe, "break_free", false, "", 0, true)
	_enough(f, me, foe)
	return true


## Has either had enough, or got what they came for?
func _enough(f: Dictionary, me, foe) -> void:
	if not f.on: return
	if f.dead >= 0:
		_end(f, _other(f, f.dead), "dead")
		return
	for p in [foe, me]:
		if p.injury >= 85.0 or f.hurt[p.id] >= 60.0:
			_end(f, _other(f, p.id), "down")
			return
	var a = w.people[f.a]
	# Two with powers have more to settle, and more to settle it with.
	var more: float = 1.0 + 0.7 * minf(w.habits.fight.sturdy(a) - 1.0, w.habits.fight.sturdy(w.people[f.b]) - 1.0)
	if f.over == "debt" and f.hurt[f.b] >= (18.0 + 14.0 * a.temper) * more or f.over in ["grudge", "visit"] and f.hurt[f.b] >= (20.0 + 25.0 * a.temper) * more:
		_end(f, f.a, "made_point")


func _blow(f: Dictionary, me, foe, move: String, hit: bool, part: String, dmg: int, small: bool, tool := "", into := "", more := {}) -> int:
	var d := {"move": move, "hit": hit, "part": part, "dmg": dmg, "tool": tool, "from": a_at(me.id), "to": a_at(foe.id), "small": small, "over": f.over,
		"into": into, "beat": f.beat, "held": f.held, "pin": f.pin > 0}
	d.merge(more, true)
	if w.powers.state.up.get(me.id, 0.0) > 0.0: d.aloft = true
	# What it took out of them. Stopping a blow costs the one who stops it too.
	match move:
		"dodge":
			Pools.use(f, me.id, 4.0)
			Pools.use(f, foe.id, Pools.COSTS.strike)
		"block", "catch":
			Pools.use(f, me.id, Pools.KICK if d.get("limb", "") == "kick" else Pools.COSTS.strike)
			Pools.use(f, foe.id, 3.0 if move == "block" else 4.0)
		"strike":
			Pools.use(f, me.id, Pools.FINISHER if d.has("finisher") else Pools.KICK if d.get("limb", "") == "kick" else Pools.COSTS.strike)
		_:
			Pools.use(f, me.id, Pools.COSTS.get(move, 0.0))
	var ev: int = w.event("blow", [me.id, foe.id], w.map.place_of(foe.pos), [f.start, f.last], d)
	w.events[ev].seen = w.events[f.start].seen.duplicate()
	f.last = ev
	return ev


func _wound(f: Dictionary, me, foe, move: String, dmg: int, tool: String, into := "", more := {}) -> int:
	var part: String = more.get("part", "")
	if part == "": part = PARTS[w.rng.randi_range(0, PARTS.size() - 1)]
	var through := []
	if part == "head": dmg = int(dmg * 1.25)
	# How hard it really was: arm, body weight and running speed against their weight and footing.
	var force: Dictionary = more.force if more.has("force") else Push.work_out(move, me.build, strength(me), f.speed, foe.build, f.ran[foe.id], behind(f, me))
	_heavier(force, foe)
	# A quick jab does not have the whole body behind it. That matters most to those who could knock down a wall.
	if more.has("effort"):
		force.v = snappedf(minf(force.v * more.effort, 2.2), 0.01)      # it stings and rocks them; the launch comes later
		force.metres = snappedf(Push.metres_for(force.v), 0.01)
		force.down = force.v >= Push.OFF_FEET
	if move in ["strike", "shove", "smash"] and strength(foe) > 0.0:      # legs that strong hold their ground for longer
		force.v = snappedf(maxf(force.v - 0.3 * (Push.of_strength(strength(foe)) - Push.of_strength(0.0)) / Push.KG[foe.build], 0.0), 0.01)
		force.metres = snappedf(Push.metres_for(force.v), 0.01)
		force.down = force.v >= Push.OFF_FEET
	# Tired arms and legs hit softer. The blow a chain was building to has everything behind it.
	if move in ["strike", "shove", "smash"] and not more.has("force"):
		force.v = snappedf(force.v * (0.65 + 0.35 * Pools.stamina(f, me.id) / 100.0) * (1.25 if more.has("finisher") else 1.0), 0.01)
		force.metres = snappedf(Push.metres_for(force.v), 0.01)
		force.down = force.v >= Push.OFF_FEET
	force.speed = f.speed
	force.part = part
	dmg += int(minf(force.v * (0.0 if move == "hurl" else 0.6 if tool != "" or more.has("effort") else 1.7), 40.0))
	if f.held < 0 or move in ["slam", "throw"]:
		var gone: Dictionary = w.habits.fight.flying.fling(f, me, foe, force) if w.powers.state.up.has(foe.id) else _push(f, me, foe, force)
		if gone.has("out"):          # out of the building, from an upper floor
			force.down = true
			force.merge({"out": gone.out, "inside": gone.inside, "fall": gone.fell, "from_up": gone.high}, true)
		force.metres = gone.metres
		force.stop = gone.stop
		through = gone.through
		if not through.is_empty():
			force.down = true
			force.through = through.map(func(b): return {"what": b.what, "place": b.place, "at": b.at, "room": b.room, "n": b.n, "far": b.far})
			dmg += int(minf(gone.lost * 1.2, 30.0))
		if gone.what != "":
			into = gone.what
			dmg += int(minf(gone.v * (0.8 if gone.what in Furniture.SOFT else 2.0), 40.0))
	else:                              # nobody flies off out of a hold
		force.down = false
		force.metres = 0.0
	force.merge(more)
	force.erase("force")
	if w.habits.get("gear"): dmg = w.habits.gear.soften(foe, dmg, tool, f)
	dmg = int(ceilf(dmg / w.habits.fight.sturdy(foe)))
	var lasting := dmg >= 11
	var ev := _blow(f, me, foe, move, true, part, dmg, not lasting, tool, into, force)
	# Being launched knocks the wind out of them, more for a harder landing.
	if force.get("metres", 0.0) >= 2.0 or not through.is_empty():
		var lost := roundi(10.0 + minf(30.0, force.get("metres", 0.0) * 1.5 + through.size() * 8.0))
		w.events[ev].d.winded = lost
		Pools.use(f, foe.id, lost)
	for b in through: w.walls.told(b, [me.id, foe.id], ev, f.beat)
	if w.habits.get("gear"): w.habits.gear.mark(f, foe, ev)
	var fatal: bool = foe.injury + dmg >= 95.0 if move == "power" else _fatal(foe, dmg, part, tool)
	foe.injury = minf(90.0, foe.injury + dmg)
	foe.hurt_ev = ev if lasting or foe.hurt_ev < 0 else foe.hurt_ev
	f.hurt[foe.id] += dmg
	f.heart[foe.id] -= dmg / (130.0 if more.has("effort") else 60.0) + (0.12 if part == "head" and not more.has("effort") else 0.0)
	f.heart[me.id] += 0.01 if more.has("effort") else 0.03
	if part == "arm" and lasting: _drop(f, foe)
	if (dmg >= 14 or force.down) and f.floor < 0 and f.held < 0:       # off their feet
		_floored(f, foe, ev, 2)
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
	return ev


func _floored(f: Dictionary, p, ev: int, beats: int) -> void:
	f.floor = p.id
	f.wait[p.id] = beats
	w.events[ev].d.down = true
	w.habits.fight.flying.knocked(f, p, ev)
	# Short of wind, most stay down and pant. It comes back far faster, and leaves them open. The bold get up early.
	if Pools.stamina(f, p.id) < 55.0 and not w.powers.state.up.has(p.id) and p.status == "free" and w.rng.randf() < 1.0 - 0.65 * p.nerve:
		f.wait[p.id] = beats + 2
		f.pant.append(p.id)
		_note(f, p, "pant")


## Weapons kill. Fists almost never do, and then only someone already in a bad way.
func _fatal(p, dmg: int, part: String, tool: String) -> bool:
	var total: float = p.injury + dmg
	if tool in Arms.GUNS:
		return total >= 95.0 or w.rng.randf() < {"head": 0.55, "body": 0.22}.get(part, 0.0)
	if tool != "":
		return total >= 95.0 or total >= 82.0 and w.rng.randf() < 0.35 or part in ["head", "body"] and dmg >= 16 and w.rng.randf() < 0.3
	return total >= 95.0 and part == "head" and w.rng.randf() < 0.3


## Moves them as far as the push carries, or until something that holds is in the way. What does not hold is smashed.
## Says how far that was, what stopped them, how fast they met it, the spot in metres, and everything they went through.
func _push(f: Dictionary, me, foe, force: Dictionary) -> Dictionary:
	var way := Vector2(foe.pos - me.pos)
	if way == Vector2.ZERO: way = Vector2([Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][w.rng.randi_range(0, 3)])
	way = way.normalized()
	var m: float = w.TILE_METRES
	var kg: float = Push.KG[foe.build]
	var from: Vector2 = (Vector2(foe.pos) + Vector2(0.5, 0.5)) * m
	var gone := 0.0
	var reach: float = force.metres
	var out := {"what": "", "v": 0.0, "lost": 0.0, "through": []}
	var cars := _cars()
	# In short steps, so that a doorway lets them through and the next room has its own furniture.
	for i in 1000:
		if gone >= reach: break
		var step := minf(0.5, reach - gone)
		var at := from + way * gone
		var what := ""
		var hit := {}
		if w.map.place_of(foe.pos) >= 0:
			hit = Furniture.stop_from(w, foe.pos, at, way, step)
			step = hit.metres
			what = hit.what
		else:
			hit = w.posts.stop_from(foe.pos, at, way, step)
			if not hit.is_empty():
				gone += hit.metres
				out.what = hit.what
				out.v = Push.speed_for(reach - gone)
				break
		var next := Vector2i(((at + way * step) / m).floor())
		if not w.map.inside(next): break
		if what == "" and next != foe.pos:
			if cars.has(next) and not cars.has(foe.pos):
				out.what = "car"
				out.v = Push.speed_for(reach - gone)
				break
			var side: bool = next.x != foe.pos.x and next.y != foe.pos.y and not (w.map.walkable(Vector2i(next.x, foe.pos.y)) and w.map.walkable(Vector2i(foe.pos.x, next.y)))
			var leaves: bool = w.map.place_of(next) != w.map.place_of(foe.pos)
			if f.over == "robbery" and leaves: break
			if w.map.walkable(next) and (not side or w.map.tile(next) == w.map.RUBBLE): foe.pos = next
			elif w.map.level(foe.pos) > 0 and w.map.place_of(next) < 0:
				_over_the_edge(foe, at, way, Push.speed_for(reach - gone), gone, out)
				return out
			elif w.map.place_of(foe.pos) < 0 or leaves:
				# Round a corner, the wall is on one of the two sides.
				var cell := next
				if w.map.walkable(next): cell = Vector2i(next.x, foe.pos.y) if not w.map.walkable(Vector2i(next.x, foe.pos.y)) else Vector2i(foe.pos.x, next.y)
				what = {w.map.WALL: "wall", w.map.WINDOW: "window"}.get(w.map.tile(cell), "heap of rubble" if w.map.place_of(cell) >= 0 else "fountain")
				hit = {"n": -1, "at": cell, "room": ""}
				step = 0.0
		gone += step
		if what == "": continue
		var v := Push.speed_for(reach - gone)
		var takes := Walls.gives(what, v * kg)
		if hit.n < 0 and what in ["wall", "window"] and w.map.place_of(hit.at) < 0: takes = -1.0
		# A robbery is settled inside the building, so its walls hold.
		if f.over == "robbery" and hit.n < 0: takes = -1.0
		if takes < 0.0:
			out.what = what
			out.v = v
			break
		var b: Dictionary = w.walls.smash(what, w.map.place_of(hit.at if hit.n < 0 else foe.pos), hit.at if hit.n < 0 else foe.pos, hit.room, hit.n)
		b.far = snappedf(gone, 0.01)
		out.through.append(b)
		out.lost += takes / kg
		reach = gone + Push.metres_for(v - takes / kg)
	# Nobody is left inside a wall, whatever the angle.
	out.metres = snappedf(gone, 0.01)
	out.stop = [snappedf(from.x + way.x * gone, 0.01), snappedf(from.y + way.y * gone, 0.01)]
	return out


## Through the outside wall of an upper floor. They keep the speed they had, and fall in an arc to the street.
func _over_the_edge(foe, at: Vector2, way: Vector2, v: float, gone: float, out: Dictionary) -> void:
	var m: float = w.TILE_METRES
	var high: float = w.map.level(foe.pos) * Geo.FLOOR_H
	var shift := Vector2(w.map.ground(foe.pos) - foe.pos) * m
	var edge := at + shift
	var home: int = w.map.place_of(w.map.ground(foe.pos))
	# Clear of the wall at the least, and no farther than whatever stands across the street.
	var far := maxf(v * sqrt(2.0 * high / 9.81), 2.5)
	var spot := edge
	var where := Vector2i(-1, -1)
	var air := 0.0
	while air < far + 6.0:
		air += 0.5
		var p := edge + way * air
		var t := Vector2i((p / m).floor())
		if not w.map.inside(t): break
		if w.map.place_of(t) >= 0 and w.map.place_of(t) != home: break
		if w.map.place_of(t) >= 0 or not w.map.walkable(t): continue
		spot = p
		where = t
		if air >= far: break
	if where.x < 0:
		where = w.habits.fight.flying._street_by(w.map.ground(foe.pos))
		spot = (Vector2(where) + Vector2(0.5, 0.5)) * m
	foe.pos = where
	out.out = [snappedf(edge.x, 0.01), snappedf(edge.y, 0.01)]
	out.inside = snappedf(gone, 0.01)
	out.high = high
	out.fell = snappedf(sqrt(2.0 * 9.81 * high), 0.1)
	out.metres = snappedf(gone + edge.distance_to(spot), 0.01)
	out.stop = [snappedf(spot.x, 0.01), snappedf(spot.y, 0.01)]


## Whoever is standing too close.
## A shot that missed goes on. It hits somebody else only if they are standing where it goes.
func _in_the_way(f: Dictionary, me, foe, side: float, tool := "pistol", as_far := 8.0) -> void:
	var from: Vector2 = Vector2(me.pos)
	var ahead: Vector2 = (Vector2(foe.pos) - from).normalized()
	var ray: Vector2 = (Vector2(foe.pos) + Vector2(-ahead.y, ahead.x) * side / w.TILE_METRES - from).normalized()
	var near := INF
	var who = null
	for p in w.people:
		if p.id == me.id or p.id == foe.id or p.status != "free" or w.asleep(p) or w.map.room_of(p.pos) != w.map.room_of(foe.pos): continue
		var rel: Vector2 = Vector2(p.pos) - from
		var along: float = rel.dot(ray)
		if along <= 0.0 or along > as_far or along >= near or absf(rel.cross(ray)) * w.TILE_METRES > 0.25: continue
		near = along
		who = p
	if who != null: _struck_by_stray(f, me, foe, who, tool)


## A fist, blade or thrown thing that missed carries on a little way. Whoever stands right there, on its line, gets it.
func _stray(f: Dictionary, me, foe, tool: String) -> void:
	_in_the_way(f, me, foe, 0.0, tool, Vector2(foe.pos - me.pos).length() + 0.6)


func _struck_by_stray(f: Dictionary, me, foe, p, tool: String) -> void:
	var h: Array = HARM[tool]
	var dmg: int = w.rng.randi_range(h[0], h[1])
	var ev: int = w.event("bystander", [p.id, me.id], w.map.place_of(p.pos), [f.start, f.last], {"dmg": dmg, "tool": tool, "over": f.over, "beat": f.beat})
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


# ---- the end of it

func _end(f: Dictionary, winner: int, how: String) -> void:
	for id in [f.a, f.b]: _drop(f, w.people[id])       # nothing stays in a hand that has no more use for it
	f.on = false
	if f.help >= 0 and w.people[f.help].act.get("k", "") == "step_in":
		w.stop(w.people[f.help])
	var a = w.people[f.a]
	var b = w.people[f.b]
	for p in [a, b]:
		if busy(p) and not w.fights.any(func(g): return g.on and p.id in [g.a, g.b]):      # still in it with somebody else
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
	if w.habits.get("gear"): w.habits.gear.after_fight(f, ev)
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
