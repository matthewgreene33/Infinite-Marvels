extends SceneTree
## Does everybody only say what is true, what they know, and what they are able to say?
## godot --headless --path . -s tools/check_voices.gd -- <from> <to> <days> [small] [--gifts] [--read]
## --gifts hands out a power every few hours, --read prints every conversation. --fights stages many more fights than a
## city has by itself: it puts people with a real grudge, or any two, face to face, and masks beside robbers on the run.
const World := preload("res://sim/world.gd")
const Story := preload("res://sim/story.gd")
const Voices := preload("res://sim/voices.gd")
const PLAIN := ["fight", "fight_start", "blow", "fight_move", "bystander"]

var bad := {}
var used := {}
var lines := 0
var silent := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var size := a[3] if a.size() > 3 and not a[3].begins_with("--") else "small"
	for s in range(int(a[0]), int(a[1]) + 1): _city(s, int(a[2]), size, "--gifts" in a, "--read" in a, "--fights" in a)
	print("\n%d lines said, %d different ones. Pools never used: %s" % [lines, used.size(), Voices.POOLS.keys().filter(func(k): return not silent.has(k))])
	var most: Array = used.keys()
	most.sort_custom(func(x, y): return used[x] > used[y])
	print("said most: ", most.slice(0, 6).map(func(x): return "%dx %s" % [used[x], x]))
	for k in bad: print("WRONG %dx %s\n      %s" % [bad[k][0], k, bad[k][1]])
	print("%d kinds of problem" % bad.size())
	quit(1 if not bad.is_empty() or lines == 0 else 0)

func _city(s: int, days: int, size: String, gifts: bool, read: bool, fights: bool) -> void:
	var w := World.new()
	if not w.start(s, size, size != "small"): return
	var story := Story.new(w)
	var voices := Voices.new(w, story)
	var luck := RandomNumberGenerator.new()
	luck.seed = s
	var ids: Array = EffectWorld.catalog().keys()
	var known: int = 0
	for i in days * w.DAY:
		if gifts and i % (4 * w.HOUR) == 0:
			var p = w.people[luck.randi_range(0, w.people.size() - 1)]
			if p.status == "free" and not w.powers.state.known.has(p.id): w.habits.gift(p.id, ids[luck.randi_range(0, ids.size() - 1)] if i % (12 * w.HOUR) else ["flight", "strength"][luck.randi_range(0, 1)], luck.randi_range(20, 95))
		if fights: _stage(w, luck, i)
		w.step()
		while known < w.events.size():
			var e: Dictionary = w.events[known]
			known += 1
			var dice: int = w.rng.state
			var out := []
			if e.kind == "fight_start": out = voices.opening(w.fights.filter(func(f): return f.start == e.id)[0])
			else: out = voices.said(e)
			if w.rng.state != dice: _wrong("rolled the city's dice", e.kind)
			if read and not out.is_empty(): print("\n%s  %s" % [e.kind, story.line(e)] if e.kind not in ["blow", "fight_move"] else "  (%s)" % e.d.get("move", e.d.get("what", "")))
			for l in out:
				if read: print("      %s: %s" % [story.n(l.who), l.words])
				_look(w, story, e, l)
	w.close()

## Brings two people together who would otherwise have met another day, or not at all.
func _stage(w, luck: RandomNumberGenerator, i: int) -> void:
	for plan in w.plans:
		if plan.step in ["gather", "act", "flee"]:
			for id in plan.crew: w.people[id].nerve = maxf(w.people[id].nerve, 0.9)       # so that more of them stand up to the police
			for p in w.people: if p.job == plan.target: p.nerve = maxf(p.nerve, 0.85)     # and more clerks to them
		if plan.step != "flee" or w.brawl.any(): continue
		var r = w.people[plan.leader]
		if r.status != "free" or not r.hidden or r.act.get("k", "") != "flee" or w.map.place_of(r.pos) >= 0: continue
		for x in w.personas:
			var v = w.people[x.wearer]
			if not x.active or v.status != "free" or v.id in plan.crew or v.plan >= 0 or w.asleep(v) and v.injury > 30.0: continue
			w.stop(v)
			v.hidden = true
			v.injury = 0.0
			v.pos = w.map.path(r.pos, w.places[r.home].front).slice(0, 1)[0] if not w.map.path(r.pos, w.places[r.home].front).is_empty() else r.pos
			w.mask._stop_them(v, r, plan)
			w.wake = 0
			return
	if i % (2 * w.HOUR) != 0 or w.hour() < 8.0 or w.brawl.any(): return
	var able: Array = w.people.filter(func(p): return p.status == "free" and p.plan < 0 and not p.hidden and not w.asleep(p) and p.role not in ["officer", "detective"] and p.act.get("k", "") not in ["down", "fight"] and not p.act.has("car"))
	if able.size() < 2: return
	var a = able[luck.randi_range(0, able.size() - 1)]
	var b = able[luck.randi_range(0, able.size() - 1)]
	var why := 0
	for p in able:
		for g in p.grudges:
			if g.who >= 0 and w.people[g.who] in able and not g.has("staged"):
				a = p
				b = w.people[g.who]
				why = g.ev
	for g in a.grudges: if g.who == b.id: g.staged = true
	if a == b: return
	for p in [a, b]:
		w.stop(p)
		p.injury = 0.0
	var n: int = w.fights.size()
	if n % 3 == 1:         # where there are cars to throw and room to fly
		for p in able: if p != b and w.powers.state.known.get(p.id, {}).get("id", "") in ["strength", "flight"]: a = p
		var parked: Array = w.cars.filter(func(c): return c.driver < 0 and c.spot >= 0 and c.state != "away")
		if not parked.is_empty():
			var off: Array = w.map.path(w.map.spots[parked[luck.randi_range(0, parked.size() - 1)].spot].tile, w.places[0].front)
			if off.size() > 1: b.pos = off[1]
		w.stop(a)
	a.pos = b.pos
	if n % 3 == 1:
		var way: Array = w.map.path(b.pos, w.places[-1].front)
		if way.size() > 5: a.pos = way[4]
	var gun := -1
	if n % 5 == 2:
		var it: Dictionary = w.new_item("pistol", ["p", a.id], a.id, -1)
		it.charge = 6
		gun = it.id
	for d in w.debts:
		if d.open and n % 4 == 3 and d.to[0] == "p" and w.people[d.who] in able and w.people[d.to[1]] in able and w.events[d.ev].kind == "threat":
			w.people[d.to[1]].pos = w.people[d.who].pos
			w.brawl.start(w.people[d.to[1]], w.people[d.who], [d.ev], "debt", {"debt": d.id})
			w.wake = 0
			return
	w.brawl.start(a, b, [why], "grudge", {}, gun)
	w.wake = 0


func _look(w, story, e: Dictionary, l: Dictionary) -> void:
	lines += 1
	used[l.line] = used.get(l.line, 0) + 1
	silent[l.pool] = silent.get(l.pool, 0) + 1
	var p = w.people[l.who]
	var eg := "%s: %s   (%s, %s)" % [story.n(l.who), l.words, l.line, story.line(e)]
	if p.status in ["dead", "away", "trapped"] or w.asleep(p) or p.act.get("k", "") == "down": _wrong("somebody spoke who cannot: " + p.status + " " + p.act.get("k", ""), eg)
	if l.words.contains("{") or l.words.contains("[") or l.words.contains("|") or l.words.strip_edges() == "": _wrong("a gap was left open", eg)
	if l.words.length() > 95: _wrong("too long to read in a fight", eg)
	for id in l.on:
		if not knows(w, p, w.events[id]): _wrong("knows about a %s they had no part in, in %s" % [w.events[id].kind, l.pool], eg)
	for q in w.people:
		if q.id == l.who or not _names(l.words, story.n(q.id)): continue
		if w.people.any(func(r): return r.id != q.id and story.n(r.id) == story.n(q.id) and (p.rel.has(r.id) or l.on.any(func(i): return r.id in w.events[i].who))): continue
		if not p.rel.has(q.id) and q.home != p.home and (q.job != p.job or p.job < 0) and not l.on.any(func(i): return q.id in w.events[i].who or q.id in w.events[i].d.get("killed", []) or w.events[i].d.get("victim", -1) == q.id): _wrong("uses a name they never heard, in " + l.pool, eg)
		if q.id in e.who and q.hidden and q.persona >= 0 and e.kind != "unmasked" and not (e.kind == "recognised" and e.who[0] == l.who) and not p.beliefs.any(func(b): return b.who == q.id and b.get("mask", -1) == q.persona): _wrong("gives away who is under a mask, in " + l.pool, eg)

func _names(words: String, name: String) -> bool:
	var r := RegEx.create_from_string("\\b" + name + "\\b")
	return r.search(words) != null

## They took part in it, saw it, were told of it, or it was done to them.
func knows(w, p, e: Dictionary) -> bool:
	if p.id in e.who or p.id in e.seen or p.id in e.d.get("staff", []) or p.id in e.d.get("others", []) or e.d.get("clerk", -1) == p.id: return true
	if e.d.get("who", -1) is int and e.d.get("who", -1) == p.id: return true       # the one who comes to help
	if e.t == w.tick and w.can_see(p, w.people[e.who[0]].pos if not e.who.is_empty() else p.pos): return true
	if p.beliefs.any(func(b): return b.ev == e.id or b.get("rec_ev", -1) == e.id): return true
	if w.powers.state.get("names", {}).values().any(func(n): return n.get("know", {}).get(p.id, -1) == e.id): return true
	return e.kind == "weather" or p.role in ["officer", "detective"] and e.kind in ["holdup", "broke_in", "death"]      # everybody is out in it; and the police have the case

func _wrong(what: String, eg: String) -> void:
	if not bad.has(what): bad[what] = [0, eg]
	bad[what][0] += 1
