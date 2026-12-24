class_name Live
extends RefCounted
## Runs the simulation in fixed ticks and hands the view a picture of it. Only step() moves the world on.

const World := preload("res://sim/world.gd")
const Story := preload("res://sim/story.gd")

var w: World
var story: Story
var speed := 1.0             # ticks per second
var _left := 0.0
var _way := {}               # person id -> tiles walked during the last tick


func start(s: int) -> bool:
	if w: w.close()
	w = World.new()
	if not w.start(s): return false
	story = Story.new(w)
	_left = 0.0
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
		if speed <= 12.0: _step_watched()
		else: w.step()
		n += 1
		if n % 8 == 0 and Time.get_ticks_msec() - t0 > budget_ms:
			_left = 0.0
			break
	return n


func _step_watched() -> void:
	var before := {}
	for p in w.people: before[p.id] = [p.pos, p.path.slice(0, 8)]
	w.step()
	_way.clear()
	for p in w.people:
		if before[p.id][0] == p.pos: continue
		var i: int = before[p.id][1].find(p.pos)
		_way[p.id] = before[p.id][1].slice(0, i + 1) if i >= 0 else w.map.path(before[p.id][0], p.pos).slice(0, 12)


func run_to(tick: int) -> void:
	while w.tick < tick: w.step()
	_way.clear()


func snapshot() -> Dictionary:
	var s := w.snapshot()
	for q in s.people:
		var p = w.people[q.id]
		q.role = p.role
		q.name = w.personas[q.persona].name if q.persona >= 0 and w.personas[q.persona].name != "" else p.name.split(" ")[0]
		if _way.has(q.id) and not _way[q.id].is_empty():
			q.way = _way[q.id].map(func(c): return [(c.x + 0.5) * w.TILE_METRES, (c.y + 0.5) * w.TILE_METRES])
	s.tape = []
	for c in w.cases:
		if c.end == "" and not c.place in s.tape: s.tape.append(c.place)
	return s


## The robbery happening now, or about to. Empty when the streets are calm.
func crime_now() -> Dictionary:
	for q in w.plans:
		if q.step in ["act", "flee", "gather"]: return q
		if q.step == "wait" and q.go_at - w.tick < 40: return q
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
