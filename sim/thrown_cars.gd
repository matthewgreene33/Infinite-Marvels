extends RefCounted
## Cars picked up and thrown. The arm does the same work on a car as on a person, so the car, fifteen times
## as heavy, leaves about four times as slowly. Everything after that is sim/car_body.gd: it flies, tumbles
## and slides, and what it meets on the way is really broken, bent or hurt.
## The car stays where it lands: spot -1, driver -1, `lies` its tile, `rest` its place and turn, `bends` its metal.
## Mending, towing and paying for it belong to things.gd.

const Body := preload("res://sim/car_body.gd")
const Push := preload("res://sim/push.gd")
const Walls := preload("res://sim/walls.gd")
const Pools := preload("res://sim/pools.gd")
const LIFTS := 30.0          # on the strength scale. Below this nobody gets a car off the ground.
const ABOVE := 2.55          # metres. A car held overhead.
const ROOF := 1.45           # how tall a car is that another one hits
const MINDS := ["telekinesis", "magnet"]      # powers that move things from where they stand
const MIND_REACHES := 8.0    # tiles from them to a car they lift by thought
const WRECK := 1.8           # metres of bends in all that no garage puts right. A car that lands on its side or roof stands less

var w


func _init(world) -> void:
	w = world


## How fast somebody this strong throws a car, in m/s.
static func speed_of(strength: float) -> float:
	return Push.of_strength(strength) / sqrt(float(Push.KG.medium) * Body.KG)


## In a fight: is there a car at hand, and do they use it? True if it was thrown.
func use(f: Dictionary, me, foe) -> bool:
	var s: float = w.brawl.strength(me)
	var mind := by_mind(me)
	var far_off: bool = not mind.is_empty() and mind.strength > s
	if far_off: s = mind.strength
	if s < LIFTS or w.map.place_of(me.pos) >= 0 or w.map.place_of(foe.pos) >= 0 or f.over in ["arrest", "robbery"]: return false
	var far: float = Vector2(me.pos - foe.pos).length() * w.TILE_METRES
	if far < 5.0 or far > reach(speed_of(s)) + 6.0 or f.arms[me.id] >= 0 or not w.can_see(me, foe.pos): return false
	var best := {}
	var near := MIND_REACHES if far_off else 3.0
	for c in w.cars:
		if c.driver >= 0 or c.spot < 0 and not c.has("rest") or c.state == "away" or c.get("kind", "car") != "car": continue
		var d := INF
		for t in tiles(c): d = minf(d, Vector2(t - me.pos).length())
		if d < near:
			if far_off and not w.can_see(me, tiles(c)[0]): continue
			near = d
			best = c
	# Somebody who cares about others thinks twice about doing this to a stranger's car.
	if best.is_empty() or w.rng.randf() > 0.55 + 0.3 * me.temper - 0.4 * me.honesty: return false
	# Nor does anybody throw one straight into the nearest tree.
	if not _clear(_spot(tiles(best)[0]), _spot(foe.pos)) if far_off else _stand(tiles(best), me, foe).x < 0: return false
	throw(f, me, foe, best, speed_of(s), mind if far_off else {})
	return true


## The power that lets them throw a car without touching it, or {}. It has to be one that already throws people from afar.
func by_mind(me) -> Dictionary:
	var k: Dictionary = w.powers.state.get("known", {}).get(me.id, {})
	for one: Dictionary in KnownPowers.each(k):
		if one.id in MINDS and k.does.has("throw"): return one
	return {}


## The best a throw can reach before it starts to slide.
static func reach(v: float) -> float: return v * v / Body.GRAVITY + 2.0


## The tiles a car that is not being driven stands or lies on.
func tiles(c: Dictionary) -> Array:
	if c.spot >= 0: return [w.map.spots[c.spot].tile, w.map.spots[c.spot].tile2]
	if not c.has("rest"): return []
	var out := []
	var ahead: Vector3 = Quaternion(c.rest[3], c.rest[4], c.rest[5], c.rest[6]).normalized() * Vector3.RIGHT
	for k in [-1.4, 0.0, 1.4]:
		var t := _tile(Vector3(c.rest[0], 0, c.rest[2]) + ahead * k)
		if t not in out: out.append(t)
	return out


func _tile(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / w.TILE_METRES), floori(p.z / w.TILE_METRES))


func _spot(t: Vector2i) -> Vector3: return Vector3((t.x + 0.5) * w.TILE_METRES, 0, (t.y + 0.5) * w.TILE_METRES)


## Beside the car, as near as can be, with no tree or lamp post between them and the one they aim at.
func _stand(stood: Array, me, foe) -> Vector2i:
	var best := Vector2i(-1, -1)
	for t in stood:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var at: Vector2i = t + d
			if at in stood or not w.map.walkable(at) or w.map.place_of(at) >= 0 or at == foe.pos: continue
			if best.x >= 0 and (at - me.pos).length_squared() >= (best - me.pos).length_squared(): continue
			if _clear(_spot(at), _spot(foe.pos)): best = at
	return best


## Whether a car held side on can go this way.
func _clear(from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for k in ceili(a.distance_to(b)) + 1:
		var at := a.move_toward(b, k)
		for p in _posts(_tile(Vector3(at.x, 0, at.y))):
			var post := Vector2(p[0], p[1])
			if Geometry2D.get_closest_point_to_segment(post, a, b).distance_to(post) < 1.7: return false
	return true


## Throws it at them, `v` metres a second. Says which event that was.
## `mind` is the power that lifts it, when no hands do. Then it goes up from where it stands, and they stay where they are.
func throw(f: Dictionary, me, foe, c: Dictionary, v: float, mind := {}) -> int:
	f.n += 1
	var stood: Array = tiles(c)
	var from := _spot(stood[0])
	if stood.size() > 1: from = (from + _spot(stood[-1])) * 0.5
	# They walk up to it before they lift it.
	var next := _stand(stood, me, foe)
	if next.x >= 0 and mind.is_empty(): me.pos = next
	var b := Body.new()
	var hands := _spot(me.pos) if mind.is_empty() else from
	b.at = Vector3(hands.x, ABOVE, hands.z)
	# They see it go up and do something about it. The strong meet it. Everybody else moves, and the throw follows them.
	var was := a_at(foe.pos)
	# Thrown at where they are heading, on what the thrower can see now. What they do next is theirs.
	var aim := _spot(foe.pos)
	if not f.get("track", []).is_empty():
		var before: Array = f.track[-1][0 if foe.id == f.a else 1]
		var going := Vector2(foe.pos - Vector2i(before[0], before[1])).limit_length(2.0)
		var lead: float = clampf(Vector2(foe.pos - me.pos).length() * w.TILE_METRES / maxf(v, 1.0), 0.0, 1.2)
		aim += Vector3(going.x, 0, going.y) * w.TILE_METRES * lead
	var might: float = w.brawl.strength(foe)
	var able: bool = foe.id != f.floor and foe.id != f.held and f.wait[foe.id] <= 1 and Pools.stamina(f, foe.id) >= 10.0
	var counter := ""
	var dodge := ""
	if able:
		if might >= 70.0: counter = "catch"
		elif might >= 45.0: counter = "punch" if w.rng.randf() < 0.55 else "smash"          # which they go for is theirs to choose
		else:          # everybody else tries to be somewhere else, and whether they are is up to where the car comes down
			var under := _under(me, foe, hands, v)
			if under.x >= 0 and w.brawl.skill(foe) >= 0.45:
				dodge = "under"
				foe.pos = under
			else:
				var clear := _jump(me, foe)
				if clear.x >= 0:
					dodge = "side"
					foe.pos = clear
		if counter == "" and dodge == "":          # too slow to get clear, but not standing there for it
			var off := _flee(me, foe)
			if off.x >= 0:
				dodge = "late"
				foe.pos = off
	var line := aim - hands
	var far := maxf(line.length(), 0.5)
	# As flat as gets it there.
	var drop: float = ABOVE - 0.7
	var g: float = Body.GRAVITY
	var up := 0.7
	for a in 24:
		var t := 0.04 + a * 0.035
		var air := (v * sin(t) + sqrt(pow(v * sin(t), 2) + 2.0 * g * drop)) / g
		if v * cos(t) * air >= far:
			up = t
			break
	var wide: float = w.rng.randfn(0.0, 0.11 - 0.06 * clampf(w.brawl.skill(me), 0.0, 1.0))
	var way := line.normalized().rotated(Vector3.UP, wide)
	b.speed = way * v * cos(up) + Vector3.UP * v * sin(up)
	b.turn = Quaternion(Vector3.UP, atan2(-way.z, way.x) + w.rng.randf_range(0.9, 1.6))      # side on, the way it is easiest to hold
	var over := Vector3.UP.cross(way)
	b.spin = over * v * w.rng.randf_range(0.12, 0.3) + Vector3(w.rng.randf_range(-1, 1), w.rng.randf_range(-1, 1), w.rng.randf_range(-1, 1)) * v * 0.06
	var air := far / maxf(v * cos(up), 0.5)
	var hit := {}                 # who was hit -> [speed, step]
	var struck := {}              # other cars -> how hard
	var broke := []
	var standing := {}
	for q in w.cars:
		if q.id == c.id: continue
		if q.driver >= 0: standing[q.pos] = q.id
		else: for t in tiles(q): standing[t] = q.id
	var met := {}                 # the step at which they met it
	var near: Array = w.people.filter(func(p): return (p.id != foe.id or dodge != "under") and p.id != me.id and p.status == "free" and not (p.act.has("car") and w.cars[p.car].driver == p.id) and w.powers.state.up.get(p.id, 0.0) < 2.0 and Vector2(p.pos - me.pos).length() < 45.0)
	b.block = func(here: Vector3, last: Vector3, going: Vector3) -> Dictionary: return _block(f, here, last, going, standing, struck, broke, b)
	b.posts = func(p: Vector3) -> Array: return _posts(_tile(p))
	b.touch = func(body) -> void:
		if body.steps % 4 != 0: return
		for p in near:
			if hit.has(p.id): continue
			var at := _spot(p.pos)
			if absf(at.x - body.at.x) > 3.0 or absf(at.z - body.at.z) > 3.0: continue
			for h in [0.4, 1.0, 1.5]:
				var on: Vector3 = body.turn.inverse() * (at + Vector3.UP * h - body.at)
				if absf(on.x) < 2.35 and absf(on.z) < 1.15 and on.y > -0.85 and on.y < 1.2:
					if body.speed.length() < 1.0: continue
					if p.id == foe.id and counter != "":
						if not met.has(p.id): _meet(body, p, at, counter, met, near, me)
						break
					hit[p.id] = [body.speed.length(), body.steps, Vector2(body.speed.x, body.speed.z).normalized()]
					body.speed *= Body.KG / (Body.KG + float(Push.KG[p.build]))
					break
	var seconds: float = b.fly()
	if b.done:
		b.set_down(Vector3.ZERO)
		seconds = b.steps * Body.STEP
	if counter != "" and not met.has(foe.id): counter = ""
	if counter != "": Pools.use(f, foe.id, {"catch": 14.0, "punch": 12.0, "smash": 12.0}[counter])
	c.spot = -1
	c.driver = -1
	c.stopped = false
	c.way = []
	c.rest = b.path[-1]
	c.pos = _tile(b.at)
	c.lies = a_at(c.pos)
	c.bends = _add(c.get("bends", []), b.bends)
	var deep := 0.0
	for q in c.bends: deep += q[6]
	if c.state != "wrecked": c.state = "wrecked" if deep >= WRECK or b.lies() != "wheels" and deep > WRECK * 0.6 else "bent"
	var owner: int = c.owner
	var ev: int = w.event("car_thrown", [me.id, foe.id, owner], -1, [f.last, f.start], {"car": c.id, "beat": f.beat, "over": f.over, "at": a_at(me.pos), "stood": [snappedf(from.x, 0.01), snappedf(from.z, 0.01)], "heading": c.heading,
		"foe": [was, a_at(foe.pos)], "speed": snappedf(v, 0.1), "path": b.path, "seconds": snappedf(seconds, 0.01), "bends": b.bends, "lies": b.lies(), "state": c.state, "hit": hit.has(foe.id), "counter": counter, "dodge": dodge, "meet": met.get(foe.id, -1)})
	if not mind.is_empty(): w.events[ev].d.mind = {"power": mind.id, "strength": mind.strength}
	w.events[ev].seen = w.who_sees(me.pos)
	c.ev = ev
	w.court.car_hurt(c, me, ev)
	f.last = ev
	for q in broke:
		w.walls.told(q, [me.id, foe.id], ev, f.beat)
		w.events[q.ev].d.car = c.id
	w.events[ev].d.broke = broke.map(func(q): return {"what": q.what, "place": q.place, "at": q.at, "room": q.room, "n": q.n, "step": q.step})
	w.events[ev].d.cars = struck.keys()
	var folds: Array = b.met.keys().filter(func(q): return b.met[q] >= 4.0)      # slower than that it only knocks against it
	if not folds.is_empty(): w.events[ev].d.posts = folds
	for id in struck:
		var q: Dictionary = w.cars[id]
		q.dents += 1
		if struck[id] > 5.0: q.dents += 1
	var order := hit.keys()
	order.sort_custom(func(x, y): return hit[x][1] < hit[y][1])
	for id in order: _hurt(f, me if id != me.id else foe, w.people[id], hit[id], ev, c.id)
	if counter != "":
		f.heart[me.id] -= 0.15                             # it did not even slow them down
		f.heart[foe.id] += 0.05
	elif not hit.has(foe.id): f.heart[foe.id] -= 0.08          # a car just missed them
	f.wait[me.id] = 1 + int(seconds > 3.0)
	return ev


func a_at(t: Vector2i) -> Array: return [t.x, t.y]


## Whether somebody on this tile would be inside or under a car that has come to rest.
func under(t: Vector2i, c: Dictionary) -> bool:
	if c.spot >= 0 or not c.has("rest"): return false
	var r: Array = c.rest
	var on: Vector3 = Quaternion(r[3], r[4], r[5], r[6]).normalized().inverse() * (_spot(t) + Vector3.UP * 0.5 - Vector3(r[0], r[1], r[2]))
	return absf(on.x) < 2.5 and absf(on.z) < 1.35 and absf(on.y) < 1.6


## The nearest open tile clear of the car, rather in front of it than behind: it shoves them along or aside.
func _beside(t: Vector2i, c: Dictionary, way: Vector2) -> Vector2i:
	var best := t
	var least := INF
	for x in range(-3, 4):
		for y in range(-3, 4):
			var to := t + Vector2i(x, y)
			if not w.map.inside(to) or not w.map.walkable(to) or w.map.place_of(to) != w.map.place_of(t) or under(to, c) or w.things.car_on(to) >= 0: continue
			if w.map.between(t, to).x != 0: continue
			var cost := Vector2(x, y).length() - Vector2(x, y).normalized().dot(way) * 0.8
			if cost < least:
				least = cost
				best = to
	return best


## The moment somebody strong gets their hands, or a fist, to it.
func _meet(body, p, at: Vector3, how: String, met: Dictionary, near: Array, me) -> void:
	met[p.id] = body.steps
	var back := Vector3(at.x - body.at.x, 0, at.z - body.at.z).normalized() * -1.0      # from them towards the car
	var v: float = body.speed.length()
	match how:
		"catch":
			body.done = true
		"punch":
			body.stove(at + Vector3.UP * 1.2, -back, 0.45)
			body.speed = back * maxf(v * 0.8, 9.0) + Vector3.UP * 3.5
			body.spin = -body.spin + back.cross(Vector3.UP) * 3.0
			if me not in near: near.append(me)          # it can come back on whoever threw it
		"smash":
			body.stove(body.at + Vector3.UP * 0.9, Vector3.DOWN, 0.55)
			body.speed = Vector3.DOWN * 6.0 + back * 0.5
			body.spin *= 0.2


## Low and forward, under it while it is still high: two or three steps nearer the one who threw it, or (-1, -1).
func _under(me, foe, hands: Vector3, v: float) -> Vector2i:
	var line := _spot(foe.pos) - hands
	var far := line.length()
	for n in [3, 2]:
		var to := Vector2i(Vector2(foe.pos).move_toward(Vector2(me.pos), n).round())
		if to == foe.pos or to == me.pos or not w.map.inside(to) or not w.map.walkable(to) or w.things.car_on(to) >= 0 or w.map.between(foe.pos, to).x != 0: continue
		var d: float = Vector2(to - me.pos).length() * w.TILE_METRES
		# The height of the car over that spot, thrown as flat as reaches the other side of them.
		var up := atan2(Body.GRAVITY * far, 2.0 * v * v)
		var t: float = d / maxf(v * cos(up), 0.5)
		if ABOVE + v * sin(up) * t - 0.5 * Body.GRAVITY * t * t > 1.9 and far - d > 2.5: return to
	return Vector2i(-1, -1)


## One step away from it: better than nothing.
func _flee(me, foe) -> Vector2i:
	var line := Vector2(foe.pos - me.pos).normalized()
	var side := Vector2(-line.y, line.x) * (1.0 if w.rng.randf() < 0.5 else -1.0)
	for s in [(line + side).normalized(), (line - side).normalized(), line, side, -side]:
		var to := Vector2i((Vector2(foe.pos) + s * 1.3).round())
		if to != foe.pos and w.map.inside(to) and w.map.walkable(to) and w.things.car_on(to) < 0 and w.map.between(foe.pos, to).x == 0: return to
	return Vector2i(-1, -1)


## Out of its way: two steps to the side, if there is room.
func _jump(me, foe) -> Vector2i:
	var line := Vector2(foe.pos - me.pos).normalized()
	var side := Vector2(-line.y, line.x) * (1.0 if w.rng.randf() < 0.5 else -1.0)
	for s in [side, -side]:
		for n in [2, 1]:
			var to := Vector2i((Vector2(foe.pos) + s * n).round())
			if to != foe.pos and w.map.inside(to) and w.map.walkable(to) and w.things.car_on(to) < 0 and w.map.between(foe.pos, to).x == 0: return to
	return Vector2i(-1, -1)


## What one point of the car runs into. Walls and windows give way to enough weight, other cars do not.
func _block(f: Dictionary, here: Vector3, last: Vector3, going: Vector3, standing: Dictionary, struck: Dictionary, broke: Array, b) -> Dictionary:
	var t := _tile(here)
	var was := _tile(last)
	if not w.map.inside(t): return {"normal": -Vector3(going.x, 0, going.z).normalized(), "takes": -1.0} if w.map.inside(was) else {}
	if standing.has(t) and here.y < ROOF:
		if standing.has(was) and last.y < ROOF: return {}
		struck[standing[t]] = maxf(struck.get(standing[t], 0.0), going.length())
		return {"normal": Vector3.UP if last.y >= ROOF else _face(t, was, going), "takes": -1.0}
	var place: int = w.map.place_of(t)
	if place < 0:
		if w.map.walkable(t) or here.y > 1.6 or not w.map.walkable(was): return {}
		return {"normal": _face(t, was, going), "takes": -1.0}
	if w.collapse.is_down(place):
		if here.y > w.map.roof_height(place, here.x, here.z) or t == was: return {}
		return {"normal": _face(t, was, going), "takes": -1.0}
	var tall: float = maxf(w.map.roof_height(place, here.x, here.z), 2.8)
	if here.y > tall: return {}
	if last.y > tall: return {"normal": Vector3.UP, "takes": -1.0}
	if t == was: return {}
	var what: String = {w.map.WALL: "wall", w.map.WINDOW: "window", w.map.DOOR: "window"}.get(w.map.tile(t), "")
	if what == "" or w.map.tile(t) == w.map.DOOR: return {}
	var n := _face(t, was, going)
	var takes := Walls.gives(what, absf(going.dot(n)) * Body.KG)
	if takes < 0.0: return {"normal": n, "takes": -1.0}
	var q: Dictionary = w.walls.smash(what, place, t)
	q.step = b.steps
	broke.append(q)
	return {"normal": n, "takes": takes}


## The trees and lamp posts a car over this tile could touch.
func _posts(t: Vector2i) -> Array:
	var out := []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for p in w.posts.near(t + Vector2i(x, y)):
				if p not in out: out.append(p)
	return out


## The side of a tile that somebody coming from another tile meets.
func _face(t: Vector2i, was: Vector2i, going: Vector3) -> Vector3:
	var d := was - t
	if d.x != 0 and (d.y == 0 or absf(going.x) > absf(going.z)): return Vector3(signi(d.x), 0, 0)
	if d.y != 0: return Vector3(0, 0, signi(d.y))
	return -Vector3(going.x, 0, going.z).normalized()


func _add(old: Array, new: Array) -> Array:
	var out := old.duplicate(true)
	for b in new:
		var same := out.filter(func(q): return Vector3(q[0], q[1], q[2]).distance_to(Vector3(b[0], b[1], b[2])) < 0.5)
		if same.is_empty(): out.append(b.duplicate())
		else: same[0][6] = maxf(same[0][6], minf(same[0][6] + b[6] * 0.5, Body.DEEPEST))
	return out


## A car weighs so much more than a person that they leave at nearly its own speed.
func _hurt(f: Dictionary, me, p, how: Array, ev: int, car: int) -> void:
	var v: float = how[0]
	var tough: float = w.habits.known.tough(p.id)
	var dmg := int(minf(v * v * w.rng.randf_range(0.5, 0.9) / tough / w.habits.fight.sturdy(p), 90.0))
	var from: Vector2i = p.pos
	var go := v * 0.8
	for i in int(Push.metres_for(go) / w.TILE_METRES):
		var to := Vector2i((Vector2(from) + how[2] * (i + 1)).round())
		if not w.map.inside(to) or not w.map.walkable(to) or w.map.place_of(to) >= 0 or w.things.car_on(to) >= 0: break
		p.pos = to
	if under(p.pos, w.cars[car]): p.pos = _beside(p.pos, w.cars[car], how[2])
	var mine: bool = p.id in [f.a, f.b]
	var hurt: int = w.event("car_lands", [p.id, me.id], -1, [ev, f.start], {"car": car, "dmg": dmg, "speed": snappedf(v, 0.1), "step": how[1], "from": a_at(from), "to": a_at(p.pos), "beat": f.beat, "over": f.over})
	w.events[hurt].seen = w.events[ev].seen.duplicate()
	var fatal: bool = p.injury + dmg >= 95.0
	p.injury = minf(90.0, p.injury + dmg)
	if dmg > 0: p.hurt_ev = hurt
	f.last = hurt
	if mine:
		f.hurt[p.id] += dmg
		f.heart[p.id] -= dmg / 60.0 + 0.1
		if f.big < 0 or dmg > w.events[f.big].d.dmg: f.big = hurt
		if f.floor < 0 and f.held < 0: w.brawl._floored(f, p, hurt, 3)
		if fatal: f.dead = p.id
	else:
		f.bystanders.append(p.id)
		w.stop(p)
		if not fatal and dmg >= 14:
			p.act = {"k": "down", "dur": 1}
			p.next = w.tick + w.rng.randi_range(60, 180)
	if fatal: f.last = w.death.die(p, me, hurt, f.over, "car")
	elif not mine and dmg > 0: w.brawl._blame(p, me, hurt, 0.35 + 0.6 * p.temper)
