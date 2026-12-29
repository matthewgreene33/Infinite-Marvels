extends SceneTree
## Films one scene of the real project. Finish the video at the same 30 frames a second, or it stutters. Godot's movie writer keeps the frame rate steady.
## godot --path . --write-movie out.avi --fixed-fps 30 -s tools/film.gd -- <seed> <scene>
## Scenes: day, crime, mask, why, power, fight, pushes, strong, mend

const FPS := 30.0
var _base: PackedByteArray
var main: Node3D

func _init() -> void: _go.call_deferred()

func _roll(seconds: float, each := Callable()) -> void:
	for i in int(seconds * FPS):
		if each.is_valid(): each.call(i / FPS)
		main.tick_view(1.0 / FPS)
		main.cam.move(1.0 / FPS)
		await process_frame

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)    # after _ready, which turns it back on
	main.cam.set_process(false)
	main.open(int(args[0]), args[10] if args.size() > 10 else "small")
	await call(args[1])
	quit()

func day() -> void:
	main._set_auto(false)
	main.cam.look(Vector3(94, 0, 52), 70, 0.1, 0.35)
	await _roll(9.0, func(t: float):
		main.live.speed = 95.0
		main.cam.zoom_to(lerpf(70.0, 180.0, smoothstep(0.0, 6.0, t)))
		main.cam.tilt = lerpf(0.35, 0.62, smoothstep(0.0, 6.0, t))
		main.cam.turn = 0.1 + t * 0.07)

## Jumps to shortly before the nth event of a kind.
func _before(kind: String, lead: int, nth := 0) -> void:
	var copy = main.live.World.new()
	copy.load_state(main.live.w.save_state())
	var at := -1
	while at < 0:
		copy.step()
		var hits: Array = copy.events.filter(func(e): return e.kind == kind) if copy.events.size() > 0 and copy.events[-1].t == copy.tick else []
		if hits.size() > nth: at = hits[nth].t
	copy.close()
	main.live.run_to(at - lead)
	main.story_time = main.live.w.events.size()
	main.city.apply_snapshot(main.live.snapshot(), false)
	main._set_auto(true)

func crime() -> void:
	_before("holdup", 14)
	main.cam.look(Vector3(94, 0, 52), 150, 0.5, 0.65)
	await _roll(26.0)

func mask() -> void:
	_before("mask_visit", 22)
	main.cam.look(Vector3(94, 0, 52), 120, 0.5, 0.65)
	await _roll(15.0)

func power() -> void:
	_before("power", 5)
	await _roll(8.0)

## The nth fight of the city, from just before it starts until it is over.
func fight() -> void:
	main.bar.visible = false
	var args := OS.get_cmdline_user_args()
	_before("fight_start", 2, int(args[2]) if args.size() > 2 else 0)
	for i in 60:
		if main.ring: break
		await _roll(0.05)
	while main.ring: await _roll(0.05)
	await _roll(0.4)

## Two people are set down in the street with powers and a grudge from above. Everything after that is the simulation.
## powers <day> <hour> <x> <y> <power> <strength> <power> <strength> [small, medium or large] [weather sent from above]
## A power can be several, joined with a plus. After the weather, <name>:<colour> twice puts both of them in a mask and a cape,
## and a last number gives another take of the same fight.
func powers() -> void:
	var takes := OS.get_environment("SCOUT")
	_set_down()
	var w = main.live.w
	if takes != "":
		_scout(int(takes))
		return
	for i in 60:
		if main.ring: break
		await _roll(0.05)
	while main.ring: await _roll(0.05)
	await _roll(0.4)
	# A building that is coming down is part of it.
	for i in 1800:
		if w.groaning.is_empty() and main.city.falling.is_empty(): break
		await _roll(0.05)
	if not w.fallen.is_empty(): await _roll(3.0)

## The same fight, but only the last minutes before somebody is dug out from under what it brought down.
func dug() -> void:
	_set_down()
	_before("dug_out", 60)
	await _roll(18.0)

## What the fight brought down, for as long as it takes to stand again. A day goes by in ten seconds, always drawn at noon.
func rebuilt() -> void:
	_set_down()
	var w = main.live.w
	for i in w.DAY:
		if w.fallen.is_empty(): w.step()
	if w.fallen.is_empty():
		print("nothing came down")
		return
	var id: int = w.fallen[0].place
	main.next_marvels = []
	main._set_auto(false)
	main.live.speed = 0.0
	var p: Dictionary = main.city.map.places[id]
	main.cam.look(Vector3(p.rect[0] + p.rect[2] / 2.0, Geo.FLOOR_H * int(p.floors) * 0.4, p.rect[1] + p.rect[3] / 2.0), 20.0 + 4.0 * int(p.floors) + maxf(p.rect[2], p.rect[3]), [PI, PI / 2, 0.0, -PI / 2][int(p.facing)] + 0.4, 0.5)
	var after := 0
	var said := {}
	var line := ""
	for i in int(75 * FPS):
		for n in 60:
			var known: int = w.events.size()
			w.step()
			for e in w.events.slice(known):
				if e.kind in ["signs_for", "site_cleared", "rebuilt"] or e.kind in ["buys_bricks", "moves_back"] and not said.has(e.kind):
					said[e.kind] = true
					line = main.live.story.line(e)
					print(w.day(), " ", line)
		var s: Dictionary = main.live.snapshot()
		s.minute_of_day = 720
		s.sky = "clear"
		main.city.apply_snapshot(s, false)
		main.waiting = []
		main.next_marvels = []
		main.marvel = {}
		main.story_time = w.events.size()
		main.caption.text = line
		main.caption_left = 9.0 if line != "" else 0.0
		main.tick_view(1.0 / FPS)
		main.cam.move(1.0 / FPS)
		await process_frame
		if w.fallen.is_empty(): after += 1
		if after > 5 * FPS: break

func _set_down() -> void:
	var a := OS.get_cmdline_user_args()
	var w = main.live.w
	main.bar.visible = false
	while w.day() < int(a[2]) or w.hour() < float(a[3]): w.step()
	main.waiting = []
	main.live.speed = 1.0
	if a.size() > 11: w.above.weather(a[11], 24)
	# Every take, scouted or filmed, starts from a city saved and loaded again, so both play out alike.
	_base = w.save_state()
	_stage(Vector2i(int(a[4]), int(a[5])), int(a[14]) if a.size() > 14 else 0)
	main.city.apply_snapshot(main.live.snapshot(), false)
	main._set_auto(true)
	main.story_time = w.events.size() - 1


## Puts the two down at a spot and starts their fight. The same spot and take give the same fight.
func _stage(spot: Vector2i, take: int) -> void:
	var a := OS.get_cmdline_user_args()
	var w = main.live.w
	w.load_state(_base)
	w.rng.seed = 7919 + take
	var able: Array = w.people.filter(func(p): return p.status == "free" and p.role not in ["officer", "detective"] and p.plan < 0 and p.injury < 5.0 and p.persona < 0 and p.age >= 18 and p.act.get("car", -1) < 0)
	able.sort_custom(func(p, q): return (p.pos - spot).length_squared() < (q.pos - spot).length_squared())
	print("day ", w.day(), " hour ", w.hour(), " ", able.slice(0, 2).map(func(p): return [p.name, p.pos]))
	var sides := OS.get_environment("TEAMS")
	if sides != "":
		_teams(able.slice(0, 12), sides, spot)
		return
	var squad := int(OS.get_environment("SQUAD"))
	var gift: int = _gifts(able[0].id, a[6], int(a[7])) if squad == 0 else -1
	var other := _gifts(able[1].id, a[8], int(a[9]))
	if squad > 0: gift = other
	if a.size() > 13:          # names and colours for two who wear a mask, such as Ember:c0392b
		for i in 2:
			if squad == 0 or i == 1: _mask(able[i], a[12 + i].get_slice(":", 0), a[12 + i].get_slice(":", 1))
	for i in 2:
		w.stop(able[i])
		able[i].pos = spot
		for far in ([5, 4, 3, 2, 1] if w.map.level(spot) == 0 else [2, 1]):      # never inside a wall
			for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var to: Vector2i = spot + d * far
				if i == 1 and able[i].pos == spot and w.map.inside(to) and w.map.walkable(to) and w.map.between(spot, to).x == 0 and w.things.car_on(to) < 0: able[i].pos = to
		able[i].energy = 90.0
	if squad > 0: _squad(able, squad, gift)
	else: w.brawl.start(able[0], able[1], [gift], "grudge")
	w.wake = 0


## Two sides of people with powers, facing each other across a few metres. TEAMS is one side, a slash, the other,
## each a list of name|coat|powers|strength, powers joined by +, for example "Kestrel|blue|flight:60+speed:35|60,...".
func _teams(able: Array, spec: String, spot: Vector2i) -> void:
	var w = main.live.w
	var sides := [[], []]
	var next := 0
	var taken: Array = []
	for side in 2:
		var row := 0
		for one: String in spec.get_slice("/", side).split(","):
			var bits := one.split("|")
			var p = able[next]
			next += 1
			w.stop(p)
			for d in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var at: Vector2i = spot + Vector2i(side * 3 - 1, (row - 1) * 2) + d
				if w.map.inside(at) and w.map.walkable(at) and at not in taken and w.map.between(spot, at).x == 0 and w.things.car_on(at) < 0:
					p.pos = at
					break
			taken.append(p.pos)
			row += 1
			_gifts(p.id, bits[2], int(bits[3]))
			_mask(p, bits[0], bits[1])
			p.nerve = 1.0
			p.temper = 0.8
			p.energy = 100.0
			w.powers.state.get_or_add("trained", {})[p.id] = true
			sides[side].append(p)
	w.brawl.clash_of(sides, [0], "grudge")
	w.wake = 0


## Armed officers around the first one, who is the second fighter named, with their powers and training. They are
## townspeople handed a badge and a pistol for the film.
func _squad(able: Array, count: int, gift: int) -> void:
	var w = main.live.w
	var hero = able[1]
	w.powers.state.get_or_add("trained", {})[hero.id] = true
	var cops: Array = [able[0]] + able.slice(2, count + 1)
	var spots := [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(3, 2), Vector2i(-3, 2), Vector2i(2, -2), Vector2i(-2, -2), Vector2i(0, 3), Vector2i(5, 1)]
	hero.nerve = 1.0
	hero.temper = 0.8
	var first := {}
	for p in cops:
		w.stop(p)
		p.role = "officer"
		p.temper = 1.0
		p.honesty = 0.0
		p.nerve = 0.9
		for d in spots:
			var at: Vector2i = hero.pos + d
			if w.map.inside(at) and w.map.walkable(at) and w.map.place_of(at) < 0 and w.map.between(hero.pos, at).x == 0:
				p.pos = at
				spots.erase(d)
				break
		var mine: Dictionary = w._new_item("pistol", p.id, -1, -1) if w.has_method("_new_item") else {}
		if mine.is_empty():
			mine = {"id": w.items.size(), "kind": "pistol", "holder": p.id, "place": -1, "owner": p.id, "cash": 0, "history": []}
			w.items.append(mine)
		mine.charge = 12
		if first.is_empty():
			w.brawl.start(p, hero, [gift], "grudge", {}, mine.id)
			first = w.fights[-1]
		else: w.brawl.join(first, p, [gift], "grudge", mine.id)


## Plays takes outside many buildings without drawing them, and says what each fight came to. SCOUT is how many takes.
func _scout(takes: int) -> void:
	var w = main.live.w
	for kind in ["diner", "grocery", "bar", "bank", "clinic", "cityhall", "hardware", "pawnshop", "school", "newspaper"]:
		var id: int = w.first_of(kind)
		if id < 0: continue
		for take in takes:
			_stage(w.places[id].front, take)
			_report(kind, w.places[id].front, take)


func _report(kind: String, spot: Vector2i, take: int) -> void:
	var w = main.live.w
	if OS.get_environment("SQUAD") != "" or OS.get_environment("TEAMS") != "":
		var squad: Array = w.fights.filter(func(g): return g.on and g.has("group"))
		var steps := 0
		while steps < 80 and squad.any(func(g): return g.on):
			w.step()
			steps += 1
		var n := {}
		for e in w.events:
			if e.kind == "death": n.deaths = n.get("deaths", 0) + 1
			if e.kind == "blow" and squad.any(func(g): return g.start in e.causes):
				var k: String = e.d.move + ("" if e.d.hit else "!")
				n[k] = n.get(k, 0) + 1
		var beats := 0
		for g in squad: beats = maxi(beats, g.beat)
		for e in w.events:          # what the ones on the ground did about the ones in the air
			if e.kind == "fight_move" and (e.d.what in ["too_heavy", "shockwave", "cover", "lift"] or e.d.what == "take" and e.d.thing == "slab of paving"):
				n[e.d.what] = n.get(e.d.what, 0) + 1
		var hero: int = squad[0].b
		var ends := " ".join(squad.map(func(g): var end: Array = w.events.filter(func(e): return e.kind == "fight" and e.who == [g.a, g.b]); return "%s%s" % [end[-1].d.how if not end.is_empty() else "on", "" if end.is_empty() else ("/cop" if end[-1].d.winner == g.a else "/hero" if end[-1].d.winner == hero else "")]))
		print("SCOUT %d | %s %d %d take %d beats %d | %s | hero inj %d | %s" % [beats, kind, spot.x, spot.y, take, beats, ends, w.people[hero].injury, n])
		return
	var f: Dictionary = w.fights[-1]
	for i in 80:
		if not f.on: break
		w.step()
	var seen := {}
	var ways := ""
	var last := -1
	var turns := 0
	var far := 0
	var cars := 0
	var smashed := 0
	var crowd := 0
	var how := ""
	for e in w.events:
		if e.kind == "fight" and e.who == [f.a, f.b]: how = e.d.how
		if f.start not in e.causes and not e.causes.any(func(c): return f.start in w.events[c].causes): continue
		cars += int(e.kind == "car_thrown")
		smashed += int(e.kind == "smashed")
		crowd += int(e.kind == "bystander")
		if e.kind != "blow": continue
		var k: String = e.d.move + ("" if e.d.hit else "!")
		seen[k] = seen.get(k, 0) + 1
		if e.d.hit and e.d.dmg > 0:
			turns += int(last >= 0 and last != e.who[0])
			last = e.who[0]
		far += int(e.d.get("metres", 0.0) >= 4.0)
		ways += ("a" if e.who[0] == f.a else "b") + ("FINISH" + str(e.d.chain) + " " if e.d.has("finisher") else "") + ("k." if e.d.get("limb", "") == "kick" else "q." if e.d.has("effort") else "") + e.d.move + ("" if e.d.hit else "-") + (str(int(e.d.metres)) if e.d.get("metres", 0.0) >= 2.0 else "") + (":%d" % e.d.dmg if e.d.dmg > 0 else "") + " "
	if OS.get_environment("DBG") != "" and f.beat < 5: print("SCOUTDBG ", w.events.filter(func(e): return e.kind in ["fight", "fire_out", "death", "fight_move", "car_hit", "collapse"] and e.t >= w.tick - 2).map(func(e): return [e.kind, e.who, e.d]), " inj ", w.people[f.a].injury, " ", w.people[f.b].injury, " hurt ", f.hurt)
	var score: int = 4 * mini(turns, 8) + 3 * mini(far, 8) + 10 * mini(cars, 2) + 3 * mini(smashed, 8) + mini(crowd, 8) + 2 * seen.size() - 3 * seen.get("pin", 0) - 2 * seen.get("clinch", 0) - maxi(f.beat - 45, 0) - maxi(20 - f.beat, 0) * 2 + (25 if how in ["down", "dead"] else -10)
	ways += "[stam %d/%d power %d/%d]" % [f.stam[f.a], f.stam[f.b], f.power[f.a], f.power[f.b]]
	print("SCOUT %d | %s %d %d take %d beats %d %s cars %d smashed %d | %s" % [score, kind, spot.x, spot.y, take, f.beat, how, cars, smashed, ways])


## Puts a mask, a coat and a name on somebody, as the city does for those who go out at night.
func _mask(p, called: String, coat: String) -> void:
	var w = main.live.w
	p.name = called
	p.persona = w.personas.size()
	p.hidden = true
	w.personas.append({"id": p.persona, "wearer": p.id, "name": called, "coat": coat, "active": true, "since": w.day(), "nights": 0, "last_night": w.day(), "deeds": [], "wrongs": [], "visited": [], "carry": -1, "ev": w.events.size() - 1})


## One power, or several joined with a plus, such as strength+flight.
func _gifts(id: int, all: String, strength: int) -> int:
	var h = main.live.w.habits
	var names := all.split("+")          # each may say its own strength, as in flight:60+speed:30
	var at := func(n: String) -> int: return int(n.get_slice(":", 1)) if ":" in n else strength
	var ev: int = h.gift(id, names[0].get_slice(":", 0), at.call(names[0]))
	for more in names.slice(1): h.known.add(id, more.get_slice(":", 0), at.call(more), "gift", ev)
	return ev


## What a power does to a piece of the street, set off here by hand and kept by the simulation.
## zone <kind> <power> <strength> <x> <y> [hour] [turn]: slick, flood, darkness, light, peace, wall, plants, snow, carry, possess, sickness, heal, give_power,
## use_<effect> for a power that works on the city, or act_<effect> for one that only its owner notices
func zone() -> void:
	var a := OS.get_cmdline_user_args()
	var w = main.live.w
	main.bar.visible = false
	while w.hour() < (float(a[7]) if a.size() > 7 else 11.0): w.step()
	main._set_auto(false)
	main.live.speed = 0.25
	var at := Vector2i(int(a[5]), int(a[6]))
	var free: Array = w.people.filter(func(p): return p.status == "free" and p.plan < 0 and p.act.get("car", -1) < 0 and not p.act.has("car"))
	free.sort_custom(func(p, q): return (p.pos - at).length_squared() < (q.pos - at).length_squared())
	var one = free[0]
	var two = free[1]
	for i in 2:
		w.stop(free[i])
		free[i].pos = at + Vector2i(i * (9 if a[2] in ["wall", "plants"] else (1 if a[2].begins_with("use_") else (6 if a[2].begins_with("act_") else 2))), 0)
	var ev: int = w.habits.gift(one.id, a[3], int(a[4]))
	var k: Dictionary = w.powers.state.known[one.id]
	main.city.apply_snapshot(main.live.snapshot(), false)
	var near: bool = a[2] in ["carry", "possess", "sickness", "heal", "give_power"] or a[2].begins_with("use_") or a[2].begins_with("act_")
	main.cam.look(Vector3((at.x + (0.5 if a[2].begins_with("use_") else (0.0 if a[2].begins_with("act_") else 1.5))) * 2.0, 0.6, at.y * 2.0), 8.0 if near else 22.0, float(a[8]) if a.size() > 8 else 1.35, 0.35)
	await _roll(1.0)
	main.story_time = w.events.size()
	match a[2]:
		"snow": w.habits.deep._let_it_snow(one, k, [ev])
		"wall", "plants": w.habits.life._block(one, k, a[2], [two], [ev])
		"carry":
			two.injury = 60.0
			two.hurt_ev = ev
			one.act = {"k": "rest"}
			w.habits.deep._pick_up(one, k)
		"heal", "give_power":
			two.injury = 40.0
			w.habits.life._used(one, k, a[2], [two.id], [ev], {})
		"possess": w.habits.deep.leaves_body(one, two, ev)
		"sickness":
			w.habits.life._used(one, k, "sickness", [two.id], [ev], {})
			w.habits.deep.infect(two, one.id, 1.0, ev)
		_ when a[2].begins_with("act_"): w.habits.life._used(one, k, a[2].trim_prefix("act_"), [two.id], [ev], {"metres": 400, "target": two.home, "hours": 6.0})
		_ when a[2].begins_with("use_"):
			if a[2] == "use_heal": two.injury = 40.0
			for held in w.powers.powers_of(one.id):
				if w.powers.state.powers[held].get("effect", "") == a[2].trim_prefix("use_"):
					var aim := {"person": two.id, "item": two.wallet if "wallet" in two else -1, "place": two.home}
					print("why not: ", w.powers.why_not(held, one.id, aim))
					w.powers.use(held, one.id, aim, [ev])
		_: w.habits.life._zone({"darkness": "dark"}.get(a[2], a[2]), at, 6.0, 60.0, w.habits.life._used(one, k, a[2], [two.id], [ev], {"metres": 12, "minutes": 60.0, "target": w.places.reduce(func(p, q): return p if (p.front - at).length_squared() < (q.front - at).length_squared() else q).id}))
	main._tell()
	main.city.apply_snapshot(main.live.snapshot(), true)
	await _roll(5.0)


func why() -> void:
	_before("mask_named", 14)
	for i in 600: main.tick_view(0.05)
	for e in main.live.w.events:
		if e.kind == "mask_named": main.panel.show_event(e.id)
	for i in 80:
		main.tick_view(0.05)
		main.cam.move(0.05)
	await _roll(13.0, func(t: float): main.panel.scroll.scroll_vertical = int(smoothstep(3.0, 11.5, t) * 1100))

## The same two people and the same rule: a nudge, a standing punch, a running punch and a running shove.
## The distances come from sim/push.gd, not from here.
func pushes() -> void:
	const Push := preload("res://sim/push.gd")
	main.bar.visible = false
	var w = main.live.w
	while w.hour() < 11.0 or w.hour() > 12.0: w.step()
	w.sky.kind = "clear"
	main.story_time = w.events.size()
	main.waiting = []
	# Two people of the same build, and a long clear stretch of pavement.
	var pair: Array = w.people.filter(func(p): return p.build == "medium" and p.status == "free").slice(0, 2)
	var from := Vector2i.ZERO
	for i in w.map.W * w.map.H:
		var c := Vector2i(i % w.map.W, i / w.map.W)
		if range(-3, 7).all(func(x): return w.map.inside(c + Vector2i(x, 0)) and w.map.walkable(c + Vector2i(x, 0)) and w.map.room_of(c + Vector2i(x, 0)) < 0 and w.map.tile(c + Vector2i(x, 0)) not in [w.map.ROAD, w.map.CROSSING]):
			from = c
	for shot in [["nudge", 0.0, 1.0, "A nudge"], ["strike", 0.0, 1.0, "A standing punch"], ["strike", 6.0, 1.0, "A running punch"], ["shove", 6.0, 1.0, "A running shove"]]:
		pair[0].pos = from - Vector2i(3 if shot[1] > 0.0 else 0, 0)
		pair[1].pos = from + Vector2i(1, 0)
		main.city.apply_snapshot(main.live.snapshot(), false)
		var force: Dictionary = Push.work_out(shot[0], "medium", 0.0, shot[1], "medium", 0.0, 0.5)
		var d := {"move": "shove" if shot[0] == "nudge" else shot[0], "hit": true, "part": "body", "dmg": 4 + int(force.v * 1.7), "tool": "", "from": [from.x, from.y], "to": [from.x + 1 + roundi(force.metres / 2.0), from.y],
			"small": true, "over": "", "into": "", "beat": 0, "held": -1, "pin": false, "speed": shot[1]}
		d.merge(force)
		var ring := FightScene.new()
		main.ring = ring
		main.add_child(ring)
		ring.show_one(main, pair[0].id, pair[1].id, {"id": -1, "kind": "blow", "who": [pair[0].id, pair[1].id], "d": d})
		main.caption.text = "%s: %s" % [shot[3], "%d inches" % roundi(force.metres * 39.4) if force.metres < 0.3 else "%d feet" % roundi(force.metres * 3.281)]
		main.caption_left = 9.0
		await _roll(3.4 if shot[1] > 0.0 else 2.4)
		main._stop_fight()
	await _roll(0.1)


## A throw from inside a building at each strength given: -- <seed> strong 10 30 100
func strong() -> void:
	main.bar.visible = false
	var w = main.live.w
	while w.hour() < 11.0 or w.hour() > 12.0: w.step()
	w.sky.kind = "clear"
	main.waiting = []
	var pair: Array = w.people.filter(func(p): return p.build == "medium" and p.status == "free").slice(0, 2)
	var args := OS.get_cmdline_user_args()
	var place: int = w.places.filter(func(l): return l.kind == "diner")[0].id
	for i in range(2, args.size()):
		var r: Rect2i = w.map.lots[place].rect
		var row: int = w.map.lots[place].counter.y + (2 if w.map.lots[place].front.y > w.map.lots[place].door.y else -2)
		var way := 1 if r.get_center().x < w.map.W / 2 else -1
		var at := Vector2i(r.get_center().x, row)
		pair[0].pos = at
		pair[1].pos = at + Vector2i(way, 0)
		for p in pair:
			p.injury = 0.0
			p.act = {}
			p.path = []
		w.powers.state.strong[pair[0].id] = float(args[i])
		for b in w.smashed:                # every throw starts with whole buildings
			if b.n < 0: w.map.change(Vector2i(b.at[0], b.at[1]), b.was)
		w.smashed.clear()
		main.story_time = w.events.size()
		main.city.apply_snapshot(main.live.snapshot(), false)
		w.brawl.start(pair[0], pair[1], [0], "grudge", {}, -1)
		var f: Dictionary = w.fights[-1]
		var ev: int = w.brawl._wound(f, pair[0], pair[1], "throw", 6, "")
		f.on = false
		var ring := FightScene.new()
		main.ring = ring
		main.add_child(ring)
		main.opened = [place]
		pair[1].pos = at + Vector2i(way, 0)
		main._open_places()
		main.city.apply_snapshot(main.live.snapshot(), false)
		var stop: Array = w.events[ev].d.stop
		ring.show_one(main, pair[0].id, pair[1].id, w.events[ev])
		main.caption.text = "Strength %s: thrown %d feet" % [args[i], roundi(w.events[ev].d.metres * 3.281)]
		main.caption_left = 9.0
		print(args[i], " ", w.events[ev].d)
		await _roll(5.5)
		main._stop_fight()
		pair[1].pos = Vector2i(int(stop[0] / 2), int(stop[1] / 2))
		w.tick += 1


## Somebody mends a hole that a fight left: the last seconds of the work, and the wall back in place.
func mend() -> void:
	main.bar.visible = false
	var w = main.live.w
	while w.hour() < 11.0 or w.hour() > 12.0: w.step()
	var pair: Array = w.people.filter(func(p): return p.build == "medium" and p.status == "free").slice(0, 2)
	var place: int = w.places.filter(func(l): return l.kind == "diner")[0].id
	var r: Rect2i = w.map.lots[place].rect
	var row: int = w.map.lots[place].counter.y + (2 if w.map.lots[place].front.y > w.map.lots[place].door.y else -2)
	var way := 1 if r.get_center().x < w.map.W / 2 else -1
	pair[0].pos = Vector2i(r.get_center().x, row)
	pair[1].pos = pair[0].pos + Vector2i(way, 0)
	w.powers.state.strong[pair[0].id] = 30.0
	w.brawl.start(pair[0], pair[1], [0], "grudge", {}, -1)
	w.brawl._wound(w.fights[-1], pair[0], pair[1], "throw", 6, "")
	w.brawl._end(w.fights[-1], pair[0].id, "down")
	w.wake = 0
	var copy = main.live.World.new()
	copy.load_state(w.save_state())
	var hits := []
	while hits.is_empty() and copy.day() < 12:
		copy.step()
		hits = copy.events.filter(func(e): return e.kind == "mended" and e.d.what == "wall")
	var done: Dictionary = hits[0]
	var line: String = main.live.Story.new(copy).line(done)
	copy.close()
	main.live.run_to(done.t - 5)
	w.sky.kind = "clear"
	main.story_time = w.events.size()
	main.waiting = []
	main._set_auto(false)
	main.opened = [place]
	main.live.speed = 0.0
	main.city.apply_snapshot(main.live.snapshot(), false)
	main._open_places()
	main.cam.look(Vector3(done.d.at[0] * 2 + 1, 0, done.d.at[1] * 2 + 1), 12, -1.0, 0.95)
	print(line, " day ", w.day() + 1, " pays ", w.events.filter(func(e): return e.kind == "got_supplies").map(func(e): return main.live.story.line(e)))
	await _roll(2.0)
	main.live.speed = 1.0
	main.caption.text = line
	await _roll(6.0, func(t: float):
		if t > 4.0: main.caption.text = line
		main.caption_left = 9.0 if t > 4.0 else 0.0)
