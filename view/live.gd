class_name Live
extends RefCounted
## Runs the simulation in fixed ticks and hands the view a picture of it. Only step() moves the world on.

const World := preload("res://sim/world.gd")
const Story := preload("res://sim/story.gd")

const Furniture := preload("res://sim/furniture.gd")
var w: World
var story: Story
var speed := 1.0             # ticks per second
var halt_on := []             # kinds of event that end a fast run at once, so the viewer can see them
var shown_broken := {}       # events of things the viewer has already seen break
var waits := false           # a fight scene still has to show what happened in this tick
var _left := 0.0
var _jumped := []             # moved by a power, not on foot
var _way := {}               # person id -> tiles walked during the last tick


func start(s: int, size := "small", tall := false) -> bool:
	if w: w.close()
	w = World.new()
	if not w.start(s, size, tall): return false
	story = Story.new(w)
	_left = 0.0
	shown_broken.clear()
	_way.clear()
	return true


## Moves time on by dt real seconds. Returns how many ticks passed. Never spends longer than the budget,
## so on a slow device time runs slower but plays out exactly the same.
func advance(dt: float, budget_ms := 11) -> int:
	_left += dt * speed
	var n := 0
	var t0 := Time.get_ticks_msec()
	while _left >= 1.0:
		_left -= 1.0
		var known: int = w.events.size()
		if speed <= 12.0: step_watched(n > 0)
		else: w.step()
		n += 1
		if not halt_on.is_empty() and w.events.slice(known).any(func(e): return e.kind in halt_on):
			_left = 0.0
			break
		if n % 8 == 0 and Time.get_ticks_msec() - t0 > budget_ms:
			_left = 0.0
			break
	return n


## With `more`, what was walked in this tick is added to what was walked in the ones before it in the same picture,
## so that two ticks in one frame are not a leap.
func step_watched(more := false) -> void:
	var before := {}
	for p in w.people: before[p.id] = [p.pos, p.path.slice(0, 8)]
	var known: int = w.events.size()
	w.step()
	if not more:
		_way.clear()
		_jumped = []
	var power: bool = w.events.slice(known).any(func(e): return e.kind == "power")
	for p in w.people:
		if not before.has(p.id) or before[p.id][0] == p.pos: continue
		var i: int = before[p.id][1].find(p.pos)
		if i < 0 and power:
			_jumped.append(p.id)
			continue
		_way[p.id] = _way.get(p.id, []) + (before[p.id][1].slice(0, i + 1) if i >= 0 else w.map.path(before[p.id][0], p.pos).slice(0, 12))


func run_to(tick: int) -> void:
	while w.tick < tick: w.step()
	_way.clear()


## A tile as the view knows it: the spot on the ground under it, and the floor.
func over_ground(t: Array) -> Array:
	var c := Vector2i(t[0], t[1])
	var under: Vector2i = w.map.ground(c)
	return [under.x, under.y, w.map.level(c)]


## How much of the clearing or the building is done, 0 to 1 in steps you can see, the loads of bricks waiting to be laid,
## and how many things that people owned were dug out and not fetched yet.
func site(it: Dictionary) -> Array:
	if it.signed < 0: return [0.0, 0, 0]
	var walls: float = it.was.filter(func(t): return t[2] == w.map.WALL).size() * w.ruins.BUILD
	if it.state == "heap":
		var all: float = it.was.filter(func(t): return t[2] not in [w.map.WALL, w.map.WINDOW]).size() * w.ruins.CLEAR
		return [snappedf(clampf(1.0 - it.left / all, 0.0, 1.0), 0.05), 0, 0]
	var share: float = float(it.got) / it.need - it.left / walls
	return [snappedf(clampf(share, 0.0, 1.0), 0.05), ceili(it.left / walls * it.need), w.items.filter(func(x): return x.owner[0] == "p" and w.ruins._lies(x, it, x.owner[1])).size()]


func snapshot() -> Dictionary:
	var s := w.snapshot()
	Figure.ground = w.map
	# What broke in this very tick waits until the fight scene gets to it, or for the next tick when nobody is watching.
	if waits:
		s.held = w.fallen.filter(func(it): return it.t == w.tick).map(func(it): return it.place)
		for id in s.held: s.damage.erase(id)
	for b in w.smashed:
		if b.t < w.tick or shown_broken.has(b.ev): continue
		if b.n < 0: s.damage[b.place].erase(b.at)
		else: s.wrecks[b.place].erase([b.room, b.n])
	s.sites = {}
	for it in w.fallen:          # the heap shrinks and the walls grow with the hours put in
		if not s.damage.has(it.place): continue
		s.damage[it.place] = 2 if it.state == "heap" else 3
		s.sites[it.place] = site(it)
	for id in s.damage:          # holes upstairs, seen from outside: over which spot on the ground, and on which floor
		if s.damage[id] is Array: s.damage[id] = s.damage[id].map(over_ground)
	var beds := {}            # home -> [its places to lie down, how many are taken]
	var seats := {}           # room -> [its places to sit, how many are taken]
	var diggers := {}         # who is carrying something dug out of a heap
	for x in w.items:
		if x.holder >= 0 and x.has("dug"): diggers[x.holder] = true
	for q in s.people:
		var p = w.people[q.id]
		q.name = w.personas[q.persona].name if q.persona >= 0 and w.personas[q.persona].name != "" else p.name.split(" ")[0]
		if q.act == "rob" and p.path.is_empty() and p.plan >= 0: _at_work(q, p)
		if not p.load.is_empty(): q.carry = "food" if p.load.food > 0 else "things"
		if diggers.has(p.id): q.carry = "things"
		if not p.bricks.is_empty() and p.act.get("k", "") == "bring_bricks": q.carry = "bricks"
		if p.bundle.get("n", 0) + p.bundle.get("old", 0) > 0: q.carry = "papers"
		if not p.reams.is_empty() and p.act.get("k", "") == "stack_paper": q.carry = "reams"
		if q.act == "fight_fire" and not s.get("fires", []).is_empty():
			var best = null
			for f in s.fires:
				var d := Vector2(f.pos[0] - q.pos[0], f.pos[1] - q.pos[1]).length()
				if best == null or d < best[0]: best = [d, f.pos]
			if best[0] <= 19.0:           # within the reach of the hose
				q.spray = best[1]
				q.toward = best[1]
		if p.act.get("k", "") == "print" and p.path.is_empty(): q.toward = [q.pos[0], q.pos[1] + (-2.0 if w.map.facing(p.job) == 2 else 2.0)]
		if (p.act.get("k", "") == "write_up" or p.act.get("k", "") == "work" and p.job >= 0 and w.places[p.job].kind == "office") and p.path.is_empty():
			for d in Furniture.desks(w, p.job):
				if d.tile == p.pos: q.chair = [d.chair.x, d.chair.y, d.desk.x, d.desk.y]
		q.jumped = q.id in _jumped
		if p.path.is_empty() and q.status == "free":
			if q.act == "sleep": _to_bed(q, p, beds)
			elif q.act in SITS: _to_seat(q, p, seats)
			elif q.act == "sit_out": _to_bench(q, p, seats)
			elif q.act in ["work", "shop", "browse"] and not q.has("chair"): _at_something(q, p)
		if q.act in ["dig", "clear", "build"]:           # with their face to the heap
			for it in w.fallen:
				if it.ev != p.act.at: continue
				var heap: Rect2i = w.map.whole(it.place)
				var at: Vector2i = p.pos.clamp(heap.position, heap.end - Vector2i.ONE)
				q.toward = [(at.x + 0.5) * w.TILE_METRES, (at.y + 0.5) * w.TILE_METRES]
		if _way.has(q.id) and not _way[q.id].is_empty():
			q.way = _way[q.id].map(func(c):
				var at: Vector2i = w.map.ground(c)
				return [(at.x + 0.5) * w.TILE_METRES, (at.y + 0.5) * w.TILE_METRES, w.map.level(c) * Geo.FLOOR_H + float(q.get("high", 0.0))])
	# Windows light up only where somebody is awake inside.
	s.lit = {}
	for q in s.people:
		if q.room >= 0 and q.status == "free" and not q.act in ["sleep", "dead", "down"]: s.lit[q.room / 2] = true
	for id in s.get("no_power", []): s.lit.erase(id)      # the wiring is burnt out
	# A parked car fills both tiles of its spot. While driving it is wherever it has got to.
	for c in s.get("cars", []):
		if c.driver >= 0 or c.spot < 0: continue
		var at: Dictionary = w.map.spots[c.spot]
		c.pos = [(at.tile.x + at.tile2.x + 1) * w.TILE_METRES / 2.0, (at.tile.y + at.tile2.y + 1) * w.TILE_METRES / 2.0]
	s.goods = {}   # what is really inside each place
	for l in w.places:
		var has := {}
		if l.food > 0: has.food = ceili(l.food / 10.0)
		if l.papers.get("n", 0) > 0: has.papers = l.papers.n
		if l.sheets > 0: has.sheets = l.sheets
		if l.old_papers > 0: has.old_papers = l.old_papers
		if not l.beds.is_empty(): has.beds = l.beds.map(func(b): return b[0])
		if not has.is_empty(): s.goods[l.id] = has
	for it in w.items:
		if it.holder < 0 and it.place >= 0 and it.owner[0] == "l" and it.owner[1] == it.place:
			if not s.goods.has(it.place): s.goods[it.place] = {}
			if not s.goods[it.place].has("stock"): s.goods[it.place].stock = []
			s.goods[it.place].stock.append(it.kind)
	s.zones = zones()
	for q in s.people:
		if w.powers.state.ill.has(q.id): q.ill = true
		if w.powers.state.stuck.get(q.id, {}).get("kind", "") in ["empty", "death"] and q.status == "free": q.act = "down"   # nobody is in there
		if w.powers.state.carried.has(q.id): q.borne = w.powers.state.carried[q.id].by
	s.tape = []
	for c in w.cases:
		if c.end == "" and not c.place in s.tape: s.tape.append(c.place)
	return s


## What each of a break-in crew is busy with, so that nobody stands about: the leader works the lock and then the safe,
## the others keep watch outside and search inside.
func _at_work(q: Dictionary, p) -> void:
	var plan: Dictionary = w.plans[p.plan]
	if plan.mode != "break-in" or plan.step != "act": return
	var l = w.places[plan.target]
	var lead: bool = p.id == plan.leader
	var inside: bool = plan.phase in ["safe", "open"]
	q.job = ("crack" if lead else "search") if inside else ("force" if lead else "watch_out")
	var at := Vector2(l.safe if inside else l.counter) + Vector2(0.5, 0.5)
	if q.job == "watch_out": at = (Vector2(p.pos) + Vector2(0.5, 0.5)) * 2.0 - at       # their back to the door
	if Vector2i(at) != p.pos: q.toward = [at.x * w.TILE_METRES, at.y * w.TILE_METRES]
	if lead: return
	# The others work a step to one side, not inside the leader.
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var next: Vector2i = p.pos + step
		if w.map.walkable(next) and w.map.place_of(next) == w.map.place_of(p.pos):
			q.pos = [(next.x + 0.5) * w.TILE_METRES, (next.y + 0.5) * w.TILE_METRES]
			return


## Places and barriers that a power keeps up at the moment, in metres.

## Sleepers lie on the beds that are drawn, then the sofa: [where the feet go (x, z), which way to turn].
func _to_bed(q: Dictionary, p, beds: Dictionary) -> void:
	var place: int = w.map.place_of(p.pos)
	if place < 0 or w.map.lots[place].kind != "home" or w.map.level(p.pos) != 0: return
	if not beds.has(place):
		var way := 1.0 if w.map.facing(place) == 2 else -1.0
		var found := []
		var pieces: Array = Furniture.in_room(w, p.pos).solid
		for what in ["bed", "sofa"]:
			for x in pieces:
				if x.what != what: continue
				var head := Vector2(-way, 0) if what == "bed" else Vector2(0, -way)      # where the pillow is
				var feet: Vector2 = x.box.get_center() - head * 0.85
				found.append([feet.x, feet.y, atan2(head.x, head.y) + PI])
		beds[place] = [found, 0]
	var there: Array = beds[place]
	if there[1] < there[0].size(): q.bed = there[0][there[1]]
	there[1] += 1


## What brings somebody to a seat, and in what sort of building.
const SITS := {"home": "home", "rest": "home", "eat": "home", "dine": "diner", "drink": "bar"}
const WORKED_AT := ["counter", "shelf", "workbench", "racks", "kitchen counter", "machine", "lab bench", "tool chest", "cabinet", "locker", "back bar", "deposit boxes", "fridge"]


## Somebody at home, eating out or drinking sits down to it, on the furniture that is drawn: a chair is [x, z, looking at x, z].
func _to_seat(q: Dictionary, p, seats: Dictionary) -> void:
	var place: int = w.map.place_of(p.pos)
	if place < 0 or w.map.lots[place].kind != SITS[q.act] or w.map.level(p.pos) != 0: return
	var key := "%d %s" % [place, q.act == "eat"]
	var room: int = w.map.room_of(p.pos)
	if not seats.has(key):
		var way := 1.0 if w.map.facing(place) == 2 else -1.0
		var sofas := []
		var tables := []
		for x in Furniture.in_room(w, p.pos).solid:
			var c: Vector2 = x.box.get_center()
			match x.what:
				"sofa":
					for z in [-0.75, 0.75, 0.0]: sofas.append([c.x - 0.36 * way, c.y + z * way, c.x - 2.0 * way, c.y + z * way, true])
				"table":
					for side in [-1.0, 1.0]: tables.append([c.x, c.y + side * 0.95, c.x, c.y, false])
				"booth":
					for side in [-1.0, 1.0]:
						for along in [-0.3, 0.3]: tables.append([c.x + along, c.y + side * 0.66, c.x + along, c.y, false])
		# A meal is had at the table, and an evening on the sofa. The four seats of a booth fill one after the other.
		seats[key] = [tables + sofas if q.act == "eat" else sofas + tables, 0]
	var there: Array = seats[key]
	var other := "%d %s" % [place, q.act != "eat"]
	var taken: int = there[1] + (seats[other][1] if seats.has(other) else 0)
	if room < 0 or taken >= there[0].size(): return
	q.chair = there[0][there[1]].slice(0, 4)
	q.lounge = there[0][there[1]][4]
	there[1] += 1


var _benches := []          # where the city has them drawn
var _benches_of: Object


## Somebody sitting out takes the bench beside them, two to a bench, and the grass when there is none.
func _to_bench(q: Dictionary, p, seats: Dictionary) -> void:
	var here := (Vector2(p.pos) + Vector2(0.5, 0.5)) * float(w.TILE_METRES)
	if _benches_of != w:
		_benches_of = w
		_benches = w.to_im_map().props.filter(func(o): return o.kind == "bench")
	for o in _benches:
		var at := Vector2(o.pos[0], o.pos[1])
		if at.distance_to(here) > 5.0: continue
		var key := "bench %d %d" % [int(at.x), int(at.y)]
		var taken: int = seats.get(key, 0)
		if taken >= 2: continue
		var front := 1.0 if int(o.facing) == 0 else -1.0
		var x := at.x + (-0.4 if taken == 0 else 0.4)
		q.chair = [x, at.y + 0.1 * front, x, at.y + 2.0 * front]
		q.lounge = true
		seats[key] = taken + 1
		return


## Somebody working or shopping does it at the nearest thing there is, not at the empty air.
func _at_something(q: Dictionary, p) -> void:
	var place: int = w.map.place_of(p.pos)
	if place < 0 or w.map.lots[place].kind in ["home", "park"] or w.map.level(p.pos) != 0 or w.map.room_of(p.pos) < 0: return
	var here := (Vector2(p.pos) + Vector2(0.5, 0.5)) * float(w.TILE_METRES)
	var best := 3.5
	for x in Furniture.in_room(w, p.pos).solid:
		if x.what not in WORKED_AT: continue
		var near: Vector2 = here.clamp(x.box.position, x.box.end)
		if near.distance_to(here) >= best or near.distance_to(here) < 0.05: continue
		best = near.distance_to(here)
		q.toward = [near.x, near.y]
	if best < 3.5: q.toil = true

func zones() -> Array:
	var out := []
	var m: float = w.TILE_METRES
	for z in w.powers.state.zones:
		var by: Dictionary = w.events[z.ev].d
		if z.kind == "silent" or w.events[z.ev].kind == "blow" and w.events[z.ev].t >= w.tick and not shown_broken.has(z.ev): continue      # the fight has not got to it yet
		out.append({"ev": z.ev, "kind": z.kind, "at": [(z.at[0] + 0.5) * m, (z.at[1] + 0.5) * m], "r": z.r * m, "known": by.get("known", ""), "strength": by.get("strength", 50)})
	for b in w.powers.state.barriers:
		var by: Dictionary = w.events[b.ev].d
		out.append({"ev": b.ev, "kind": b.kind, "tiles": b.tiles.map(func(t): return [(t.at[0] + 0.5) * m, (t.at[1] + 0.5) * m]), "known": by.get("known", ""), "strength": by.get("strength", 50)})
	return out


## The robbery happening now, or about to. Empty when the streets are calm.
func crime_now() -> Dictionary:
	for q in w.plans:
		if q.step in ["act", "flee", "gather"]: return q
		if q.step == "wait" and q.go_at - w.tick < 40: return q
	return {}


## The fight going on now. Empty when there is none.
func fight_now() -> Dictionary:
	for f in w.fights:
		if f.on: return f
	return {}


## The vigilante, while they are out in the mask and after somebody. -1 when nobody is.
func hero_now() -> int:
	for x in w.personas:
		var p = w.people[x.wearer]
		if x.active and p.hidden and p.act.get("k", "") in ["swoop", "call_on", "deliver"]: return p.id
	return -1


## Someone is preparing a robbery within the next hour or two.
func crime_near() -> bool:
	for q in w.plans:
		if q.step == "wait" and q.go_at - w.tick < w.HOUR: return true
	return false


## Looks for the next robbery in a copy of the world, so the real one is untouched until it gets there.
func next_crime(days := 25) -> int:
	var copy := World.new()
	copy.load_state(w.save_state())
	var known := {}
	for q in copy.plans:
		if q.step in ["act", "flee"]: known[q.id] = true
	var found := -1
	while copy.tick < w.tick + days * w.DAY and found < 0:
		copy.step()
		for q in copy.plans:
			if q.step == "act" and not known.has(q.id): found = copy.tick
	copy.close()
	return found


## What a power lets this person do, such as "pull metal through the air".
## Everything somebody can do by a power, as [words, the event it came from].
func gifts(id: int) -> Array:
	var out := []
	if w.powers.state.known.has(id):   # one from the catalog, with the uses they have found so far
		for k: Dictionary in KnownPowers.each(w.powers.state.known[id]):
			var uses: Array = w.habits.known.uses_of(k.id, k.strength).map(func(u): return u.name)
			out.append(["Has " + KnownPowers.words({"known": k.id, "strength": k.strength, "uses": uses}), k.ev])
	for i in w.powers.powers_of(id):
		var power: Dictionary = w.powers.state.powers[i]
		if not power.has("known"): out.append(["Can " + can(id, power), power.from_event])
	return out


func can(id: int, power: Dictionary) -> String:
	return PowerParts.data().short[power.verb + "." + power.target].replace("%s", ["her", "his", "their"][w.people[id].pro])


## An awakening has no effect of its own, so it is drawn as a ring in the colours of the new power.
func first_glow(e: Dictionary) -> Dictionary:
	var at: Vector2i = w.people[e.who[0]].pos
	var fx := {color = "#4fe0d0", effect = "", shape = "aura", verb = "", rank = 1, from = [at.x, at.y], to = []}
	if e.d.has("known"): return fx
	for power in w.powers.state.powers:
		if power.from_event == e.id:
			fx.color = PowerParts.data().hex[power.look.color]
			fx.effect = power.look.effect
	return fx


## The events that led to this one, oldest first, ending with the event itself.
## Rumours can pull in half the district, so a long history is cut to its one straight line back.
func why(id: int) -> Array:
	var seen := {}
	var todo := [id]
	while not todo.is_empty():
		var e: int = todo.pop_back()
		if seen.has(e): continue
		seen[e] = true
		todo.append_array(w.events[e].causes)
	var out: Array = seen.keys() if seen.size() <= 12 else story.why(id)
	out.sort()
	return out


func led_to(id: int) -> Array:
	var out := []
	for i in range(id + 1, w.events.size()):
		if id in w.events[i].causes: out.append(i)
	return out
