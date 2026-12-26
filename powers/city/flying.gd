class_name Flying
extends RefCounted
## Flight in the city's fights. Height is real: fists cannot reach someone in the air, shots can, and whoever is
## knocked out of the sky falls at the speed gravity gives them. Roofs are places to stand.
## MOVES are the "fight_move" notes this file writes.
## powers.state.up is {person: metres above the street}, and has nobody in it who stands on the ground.

const MOVES := ["take_off", "climb", "land", "circle", "fly_off", "lift", "swoop"]
const GRAVITY := 9.81
const REST := 10.0           # energy below which nobody stays up
const MERCY := 4.5           # metres. Most people will not drop someone from higher than this.

var habits: PowerHabits
var fight: FightPowers
var w: Object


func _init(fight_powers: FightPowers) -> void:
	fight = fight_powers
	habits = fight.habits
	w = habits.w


func can(p: Object) -> bool:
	return habits.powers.state.known.get(p.id, {}).get("does", {}).has("fly")


func up(p: Object) -> float:
	return habits.powers.state.up.get(p.id, 0.0)


## Metres a second flat out in the air.
static func speed(strength: float) -> float:
	return EffectWorld.value_at("fly", strength) * KnownPowers.TILES_PER_STREET * 2.0 / 60.0


## How high this strength can climb. A person who has just learned to float cannot reach a roof.
static func ceiling(strength: float) -> float:
	return 1.5 + strength * 0.3


## How high the roof over this spot is, in metres. 0 in the open.
func top(at: Vector2i) -> float:
	var place: int = w.map.place_of(at) if w.map.inside(at) else -1
	return maxf(0.0, w.map.roof_height(place, (at.x + 0.5) * w.TILE_METRES, (at.y + 0.5) * w.TILE_METRES)) if place >= 0 else 0.0


## What is under someone: the street, or the roof if they are above one.
func ground(at: Vector2i, height: float) -> float:
	var roof := top(at)
	return roof if height >= roof - 0.02 else 0.0


## Can somebody stand here? Pitched roofs, vents and chimneys are no place to land.
func _holds(at: Vector2i) -> bool:
	return top(at) <= 0.0 or w.map.roof_free(w.map.place_of(at), (at.x + 0.5) * w.TILE_METRES, (at.y + 0.5) * w.TILE_METRES)


## Is somebody at this height stopped by what stands here?
func _blocked(at: Vector2i, height: float) -> bool:
	return height < top(at) - 0.02 or height < 3.0 and not w.map.walkable(at) and w.map.place_of(at) < 0


func _set_up(f: Dictionary, p: Object, height: float) -> void:
	f.flew = true  # from now on the track of this fight carries heights
	if height > 0.0:
		habits.powers.state.up[p.id] = snappedf(height, 0.01)
	else:
		habits.powers.state.up.erase(p.id)
		if w.map.place_of(p.pos) < 0 and not w.map.walkable(p.pos):
			p.pos = _street_by(p.pos)


## Close enough in height to touch.
func level(p: Object, q: Object) -> bool:
	return absf(up(p) - up(q)) <= 2.0


## A plain line of sight between two people, over the roofs if one of them is above them.
func sees(p: Object, q: Object) -> bool:
	if up(p) <= 0.0 and up(q) <= 0.0:
		return w.can_see(p, q.pos)
	var far: float = Vector2(p.pos - q.pos).length()
	if w.asleep(p) or p.status == "dead" or far > w.Above.SIGHT[w.sky.kind] or w.night() and far > 9.0:
		return false
	for one: Object in [p, q]:  # a roof hides whoever is under it
		if up(one) < top(one.pos) - 0.02:
			return false
	for i in range(1, int(far)):
		var share := i / float(int(far))
		if lerpf(up(p) + 1.6, up(q) + 1.0, share) < top(Vector2i(Vector2(p.pos).lerp(Vector2(q.pos), share).round())):
			return false
	return true


# --- what a flier does with a second ---

func move(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	var lifted: Dictionary = f.get("lift", {})
	if lifted.get("by", -1) == me.id:
		return _carry_on(f, me, foe, lifted)
	if not lifted.is_empty() or not can(me) or f.held >= 0 or f.over == "robbery":
		return {}
	var high := up(me)
	var tired: bool = me.energy < REST
	if high <= 0.0 and (tired or f.floor == me.id or w.map.place_of(me.pos) >= 0):
		return {}
	var k: Dictionary = KnownPowers.by(habits.powers.state.known[me.id], "fly")
	me.energy = maxf(0.0, me.energy - EffectWorld.effort(k.strength) * 8.0)
	if f.run != foe.id and (f.run == me.id or f.heart[me.id] <= 0.3 or high > 0.0 and f.hurt[me.id] >= 30.0 + 25.0 * me.nerve):
		return _escape(f, me, foe, k)
	var enough: bool = f.run == foe.id and not w.brawl._wants_more(f, me, foe)
	var indoors: bool = w.map.place_of(foe.pos) >= 0 and up(foe) <= 0.0
	if high <= 0.0:
		return _rise(f, me, k, "take_off") if not enough and not indoors and w.rng.randf() < 0.5 else {}
	if tired or enough or indoors:
		return _settle(f, me)
	# Nobody keeps doing the same thing from up there. After two goes at them they come down and have it out on foot.
	if _goes(f, me) >= 2 and foe.id != f.floor:
		_memory(f).goes[me.id] = 0
		return _settle(f, me)
	if w.brawl._near(me, foe):
		return _hit(f, me, foe, k, me.pos, 0.0)
	var r: float = w.rng.randf()
	if r < 0.2 and not fight._shots(me).is_empty():
		return {}  # the shot comes next, from up here
	if r < 0.75 and sees(me, foe):
		return _dive(f, me, foe, k, k.does.has("carry") and up(foe) <= 0.0 and r > 0.55 and not _carried(f, me, foe))
	if r < 0.85 and high < ceiling(k.strength) - 1.0:
		return _rise(f, me, k, "climb")
	return _circle(f, me, foe, k)


func _did(hit := false, ev := -1) -> Dictionary:
	return {"effect": "fly", "hit": hit, "ev": ev}


func _rise(f: Dictionary, me: Object, k: Dictionary, what: String) -> Dictionary:
	var was := up(me)
	_set_up(f, me, minf(ceiling(k.strength), was + minf(maxf(1.0, speed(k.strength) * 0.5), w.rng.randf_range(2.5, 6.0))))
	w.brawl._note(f, me, what, {"up": up(me), "from_up": was, "known": k.id, "strength": k.strength})
	return _did()


## Comes down where they are, on the roof or in the street. From a roof, down to the street in front.
func _settle(f: Dictionary, me: Object) -> Dictionary:
	var was := up(me)
	var to := ground(me.pos, was)
	if was - to < 0.1 or not _holds(me.pos):
		to = 0.0
	_set_up(f, me, to)
	if to <= 0.0:
		me.pos = _street_by(me.pos)
	w.brawl._note(f, me, "land", {"up": up(me), "from_up": was, "roof": up(me) > 0.0})
	if was - up(me) > 2.0: w.brawl.shockwave(f, me, f.last, sqrt(2.0 * GRAVITY * (was - up(me))) * 0.6)          # a flier brakes, but not all the way
	return _did()


## The nearest spot in the open where somebody can stand.
func _street_by(at: Vector2i) -> Vector2i:
	for far in range(0, 40):
		for x in range(-far, far + 1):
			for y: int in ([-far, far] if absi(x) != far else range(-far, far + 1)):
				var c := at + Vector2i(x, y)
				if w.map.inside(c) and w.map.walkable(c) and w.map.place_of(c) < 0:
					return c
	return at


## Moves through the air in a straight line. Low down, buildings are still in the way.
func _glide(me: Object, to: Vector2i, tiles: int) -> int:
	var from: Vector2i = me.pos
	var far := maxi(1, int(ceilf(Vector2(to - from).length())))
	var gone := 0
	for i in range(1, mini(tiles, far) + 1):
		var next := Vector2i(Vector2(from).lerp(Vector2(to), minf(1.0, i / float(far))).round())
		if not w.map.inside(next) or _blocked(next, up(me)):
			break
		me.pos = next
		gone = i
	return gone


## Keeps moving, so they are hard to follow. Sometimes a roof is a good place to look down from.
func _circle(f: Dictionary, me: Object, foe: Object, k: Dictionary) -> Dictionary:
	var to: Vector2i = foe.pos + Vector2i(Vector2.from_angle(w.rng.randf() * TAU) * w.rng.randf_range(3.0, 6.0))
	if up(me) >= 3.0 and w.rng.randf() < 0.4:
		var place: int = w.map.place_of(to) if w.map.inside(to) else -1
		for turn in 8:
			var at: Vector2i = foe.pos + Vector2i((Vector2.from_angle(turn * TAU / 8.0) * 5.0).round())
			if place < 0 and top(at) > 0.0 and top(at) < up(me) and _holds(at):
				to = at
				break
	f.ran[me.id] = w.TILE_METRES * _glide(me, to, maxi(1, int(speed(k.strength) / w.TILE_METRES)))
	if ground(me.pos, up(me)) > 0.0 and _holds(me.pos) and w.rng.randf() < 0.5:
		return _settle(f, me)
	w.brawl._note(f, me, "circle", {"up": up(me)})
	return _did()


## Up and away. Nobody without wings or a gun can do much about it.
func _escape(f: Dictionary, me: Object, foe: Object, k: Dictionary) -> Dictionary:
	if f.run != me.id:
		if f.run == foe.id:
			return {}
		f.run = me.id
		w.brawl._note(f, me, "fly_off", {"known": k.id, "up": up(me)})
	if up(me) < minf(ceiling(k.strength), 6.0):
		_rise(f, me, k, "climb")
	var away := Vector2(me.pos - foe.pos)
	away = away.normalized() if away != Vector2.ZERO else Vector2.from_angle(w.rng.randf() * TAU)
	# Over the edge of the city there is nothing, so they turn along it.
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4]:
		var tiles := maxi(1, int(speed(k.strength) / w.TILE_METRES))
		var to := Vector2i((Vector2(me.pos) + away.rotated(turn) * minf(tiles, 14.0)).round())
		if w.map.inside(to) and _glide(me, to, tiles) > 0:
			break
	if Vector2(me.pos - foe.pos).length() >= 9.0 and not (can(foe) and foe.energy > REST and speed(KnownPowers.by(habits.powers.state.known[foe.id], "fly").strength) > speed(k.strength)):
		w.brawl._end(f, foe.id, "fled")
	return _did()


## Down onto the other one. They brake at the last moment, as a runner does. From strength 75, those who can ram do not.
func _dive(f: Dictionary, me: Object, foe: Object, k: Dictionary, to_grab := false) -> Dictionary:
	var from: Vector2i = me.pos
	var was := up(me)
	var beside: Vector2i = foe.pos
	for d: Vector2i in [Vector2i(signi(from.x - foe.pos.x), signi(from.y - foe.pos.y)), Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var at: Vector2i = foe.pos + d
		if d != Vector2i.ZERO and w.map.inside(at) and not _blocked(at, up(foe)) and (up(foe) > 0.0 or w.map.between(at, foe.pos).x == 0):
			beside = at
			break
	var far: float = Vector2(Vector2(beside - from).length() * w.TILE_METRES, was - up(foe)).length()
	if beside == foe.pos or far > speed(k.strength) * 1.5 + 2.0:  # too far for one second
		_glide(me, foe.pos, maxi(1, int(speed(k.strength) / w.TILE_METRES)))
		w.brawl._note(f, me, "circle", {"up": up(me)})
		return _did()
	me.pos = beside
	_set_up(f, me, up(foe))
	if to_grab and foe.status == "free":
		var gets: bool = not w.brawl.gets_clear(f, me, foe, 0.28)
		f.n += 1
		if gets:
			_lift(f, me, foe, k)
		else:
			w.brawl._note(f, me, "swoop", {"up": 0.0, "from_up": was, "known": k.id})
			_rise(f, me, k, "climb")
		return _did(gets)
	return _hit(f, me, foe, k, from, minf(minf(speed(k.strength), sqrt(2.0 * GRAVITY * maxf(0.0, was - up(foe))) + speed(k.strength) * 0.5), far * 2.0), was)


func _hit(f: Dictionary, me: Object, foe: Object, k: Dictionary, from: Vector2i, coming: float, was := -1.0) -> Dictionary:
	var ram: bool = k.does.has("throw") and w.rng.randf() < 0.5
	_memory(f).goes[me.id] = _goes(f, me) + 1
	f.n += 1
	f.speed = minf(coming, FightPowers.braked(k.strength))
	f.ran[me.id] = 0.0
	var hit: bool = not w.brawl.gets_clear(f, me, foe, maxf(0.34 - 0.006 * f.speed, 0.14))          # the faster they come, the less time
	var more := {"known": k.id, "power": ["fly", "throw"] if ram else ["fly"], "dive": was > up(foe) + 1.0,
			"look": KnownPowers.look(k.id, k.strength, "fly", from, [[me.pos.x, me.pos.y]])}
	if was > 0.0:
		more.from_up = was
	if up(foe) > 0.0:
		more.up = up(foe)
	var ev := -1
	if hit:
		if ram:
			more.force = fight._force(KnownPowers.shot_push("throw", k.strength), foe)
		ev = w.brawl._wound(f, me, foe, "strike", w.brawl._punch(me, ""), "", "", more)
	else:
		ev = w.brawl._blow(f, me, foe, "strike", false, "", 0, true, "", "", more)
	w.events[ev].causes.append(k.ev)
	if was - up(me) > 2.0: w.brawl.shockwave(f, me, ev, coming * 0.6)
	f.speed = 0.0
	w.brawl._enough(f, me, foe)
	if not f.on:
		return _did(hit, ev)
	if hit and k.does.has("carry") and not _carried(f, me, foe) and w.brawl._near(me, foe) and foe.status == "free" and me.energy > 25.0 and w.map.place_of(foe.pos) < 0 and w.rng.randf() < 0.45:
		_lift(f, me, foe, k)
	elif w.rng.randf() < 0.6:
		_rise(f, me, k, "climb")  # and up again, before the other one can answer
	return _did(hit, ev)


# --- what has been done already ---

## Kept for the whole fight, however many are in it: who has carried whom, and how many goes running each has had.
func _memory(f: Dictionary) -> Dictionary:
	var first: Dictionary = w.fights[f.group] if f.has("group") else f
	return first.get_or_add("aloft", {"carried": [], "goes": {}})


func _goes(f: Dictionary, p: Object) -> int: return _memory(f).goes.get(p.id, 0)


## Once is a shock. They do not get the same grip on the same person twice.
func _carried(f: Dictionary, me: Object, foe: Object) -> bool: return [me.id, foe.id] in _memory(f).carried


# --- picking somebody up ---

## What they can get off the ground with them, in kg. Flight does most of it and muscle helps.
func can_carry(me: Object, k: Dictionary) -> float:
	return 60.0 + 2.2 * k.strength + 3.0 * w.brawl.strength(me)


func _lift(f: Dictionary, me: Object, foe: Object, k: Dictionary) -> void:
	_memory(f).carried.append([me.id, foe.id])
	var load: float = w.brawl.mass(foe) / can_carry(me, k)
	if load > 1.0:  # they heave and nothing comes off the ground
		me.energy = maxf(0.0, me.energy - 10.0)
		w.brawl._note(f, me, "too_heavy", {"with": foe.id, "known": k.id, "kg": int(w.brawl.mass(foe))})
		return
	var slow := clampf(1.3 - load, 0.3, 1.0)          # the nearer the limit, the slower and the lower
	var top := (ceiling(k.strength) if fight._no_mercy(me) else minf(ceiling(k.strength), MERCY)) * slow
	f.lift = {"by": me.id, "who": foe.id, "top": top, "beat": f.beat, "slow": slow, "load": load}
	me.pos = foe.pos
	f.floor = -1
	_together(f, me, foe, minf(top, maxf(up(me), up(foe)) + maxf(1.5, speed(k.strength) * 0.4) * slow))
	w.brawl._note(f, me, "lift", {"up": up(foe), "known": k.id, "strength": k.strength})
	f.wait[foe.id] = 2


func _together(f: Dictionary, me: Object, foe: Object, height: float) -> void:
	_set_up(f, me, height)
	_set_up(f, foe, height)


## Higher until it is enough, then lets go. The other one may get loose first, which is no better for them.
func _carry_on(f: Dictionary, me: Object, foe: Object, lifted: Dictionary) -> Dictionary:
	var k: Dictionary = KnownPowers.by(habits.powers.state.known[me.id], "fly")
	me.energy = maxf(0.0, me.energy - EffectWorld.effort(k.strength) * 12.0 * (0.7 + lifted.load))
	f.wait[foe.id] = 2  # hanging on is all they can do
	var loose: bool = w.rng.randf() < clampf(0.12 + 0.03 * (w.brawl.strength(foe) - w.brawl.strength(me)), 0.05, 0.6)
	if up(foe) < lifted.top - 0.2 and not loose and me.energy > REST:
		_together(f, me, foe, minf(lifted.top, up(foe) + maxf(1.5, speed(k.strength) * 0.4) * lifted.slow))
		w.brawl._note(f, me, "climb", {"up": up(me), "with": foe.id})
		return _did()
	f.lift = {}
	f.wait[foe.id] = 0
	f.n += 1
	var more := {"known": k.id, "power": ["fly", "carry"], "up": up(foe), "loose": loose, "look": KnownPowers.look(k.id, k.strength, "carry", me.pos, [[foe.pos.x, foe.pos.y]])}
	var ev: int = w.brawl._blow(f, me, foe, "drop", true, "body", 0, false, "", "", more)
	w.events[ev].causes.append(k.ev)
	_fall(f, me, foe, ev)
	w.brawl._enough(f, me, foe)
	return _did(true, ev)


# --- falling ---

## Harm from landing at this speed. From a roof it is a bad knock, from 10 metres most of a life, from 20 all of it.
static func fall_harm(v: float) -> float:
	return v * v * 0.24


## Someone who has just been hit out of the air, or dropped, goes down. `ev` is the blow that did it.
func _fall(f: Dictionary, by: Object, p: Object, ev: int) -> void:
	var from := up(p)
	var to := ground(p.pos, from)
	if from - to < 0.05:  # already standing on it
		return
	_set_up(f, p, to)
	var v := sqrt(2.0 * GRAVITY * (from - to))
	if f.wait.has(p.id) and f.floor < 0:
		w.brawl._floored(f, p, ev, 2)
	w.events[ev].d.merge({"from_up": from, "up": to, "fall": snappedf(v, 0.1)}, true)
	if to <= 0.0:
		w.events[ev].d.erase("up")
	_harm(f, by, p, ev, v)


func _harm(f: Dictionary, by: Object, p: Object, ev: int, v: float) -> void:
	var dmg := int(fall_harm(v) * (1.0 - fight._value(p, "soft_landing")) * habits.deep.catches(p) / habits.known.tough(p.id) * w.rng.randf_range(0.8, 1.2))
	var fatal: bool = p.injury + dmg >= 95.0
	w.events[ev].d.dmg += dmg
	w.events[ev].d.small = w.events[ev].d.dmg < 11
	p.injury = minf(90.0, p.injury + dmg)
	p.hurt_ev = ev
	f.hurt[p.id] = f.hurt.get(p.id, 0.0) + dmg
	f.heart[p.id] = f.heart.get(p.id, 0.5) - dmg / 60.0
	w.brawl.shockwave(f, p, ev, v)
	if fatal and p.status != "dead":
		f.dead = p.id
		f.last = w.death.die(p, by, ev, f.over, "")


## sim/brawl.gd calls this when a blow takes somebody off their feet.
func knocked(f: Dictionary, p: Object, ev: int) -> void:
	var by: Object = w.people[w.events[ev].who[0]]
	if w.events[ev].d.get("fall", 0.0) > 0.0:  # fling() has already brought them down
		_harm(f, by, p, ev, w.events[ev].d.fall)
	elif up(p) > 0.0 and f.get("lift", {}).is_empty():
		_fall(f, by, p, ev)


## In place of the push along the ground, for somebody who is in the air or on a roof. They fly in an arc until a
## wall, the ground or a roof stops them. Same answer as brawl._push gives.
func fling(f: Dictionary, me: Object, foe: Object, force: Dictionary) -> Dictionary:
	var m: float = w.TILE_METRES
	var from: Vector2 = (Vector2(foe.pos) + Vector2(0.5, 0.5)) * m
	var way := Vector2(foe.pos - me.pos)
	way = way.normalized() if way != Vector2.ZERO else Vector2.from_angle(w.rng.randf() * TAU)
	var out := {"what": "", "v": 0.0, "lost": 0.0, "through": [], "metres": 0.0, "stop": [snappedf(from.x, 0.01), snappedf(from.y, 0.01)]}
	if not force.down:  # a flier rides out a light one
		return out
	var height := up(foe)
	var v: float = force.v
	if v >= 6.0:
		height += 0.6  # a hard hit lifts them over the low wall round a flat roof
	var gone := 0.0
	var falling := 0.0
	var slide := -1.0
	while gone < 600.0:
		var next := Vector2i(((from + way * (gone + 0.5)) / m).floor())
		if not w.map.inside(next) or f.over == "robbery" and w.map.place_of(next) != w.map.place_of(foe.pos):
			break
		var post: Dictionary = w.posts.stop_from(foe.pos, from + way * gone, way, 0.5) if w.get("posts") and height < 2.5 and w.map.place_of(foe.pos) < 0 else {}
		if not post.is_empty():
			gone += post.metres
			out.what = post.what
			out.v = v
			height = 0.0
			break
		if _blocked(next, height):  # a wall they are not above. They drop to whatever is under them
			out.what = "fountain" if w.map.place_of(next) < 0 else "heap of rubble" if w.collapse.is_down(w.map.place_of(next)) else "wall"
			out.v = v
			var floor_here := ground(foe.pos, height)
			falling = sqrt(falling * falling + 2.0 * GRAVITY * (height - floor_here))
			height = floor_here
			break
		var under := ground(next, height)
		if height > under + 0.05:  # in the air
			var dt := 0.5 / maxf(v, 0.5)
			falling += GRAVITY * dt
			height = maxf(under, height - falling * dt)
			slide = -1.0
		else:
			if falling > 0.0:
				out.fell = maxf(out.get("fell", 0.0), falling)
				falling = 0.0
			if slide < 0.0:
				slide = fight.Push.metres_for(v)
			slide -= 0.5
			if slide <= 0.0 and _holds(next):  # nobody stays on a pitched roof
				break
		gone += 0.5
		foe.pos = next
	if falling > 0.0:
		out.fell = maxf(out.get("fell", 0.0), falling)
	out.metres = snappedf(gone, 0.01)
	out.stop = [snappedf(from.x + way.x * gone, 0.01), snappedf(from.y + way.y * gone, 0.01)]
	force.from_up = up(foe)
	_set_up(f, foe, ground(foe.pos, height))
	force.up = up(foe)  # where they end, also when that is the street, or the height they were hit at would stand for it
	if out.has("fell"):
		force.fall = snappedf(out.fell, 0.1)
	return out


# --- after the fight ---

## Everybody who is still up comes down when their fight is over, and it takes time. Fliers sink as fast as they fly.
## The rest are on a roof and have to climb down: a minute for every 2 metres, longer when hurt.
func come_down() -> void:
	for id: int in habits.powers.state.up.keys():
		var p: Object = w.people[id]
		if w.brawl.busy(p) or p.act.get("k", "") == "down" or p.status == "dead":
			continue
		if can(p):
			habits.powers.state.up[id] -= speed(KnownPowers.by(habits.powers.state.known[id], "fly").strength) * 5.0
			p.path = []
			if habits.powers.state.up[id] <= 0.0:
				_reach_street(p, "flies")
		elif p.act.get("k", "") != "climb_down":
			w.stop(p)
			var minutes: float = up(p) / 2.0 * (1.0 + p.injury / 50.0)
			p.act = {"k": "climb_down", "dur": 1}
			p.next = w.tick + maxi(1, int(minutes * w.MIN))


func _reach_street(p: Object, how: String) -> void:
	var was: int = habits.powers.state.known.get(p.id, {}).get("ev", -1)
	for i in range(w.fights.size() - 1, -1, -1):
		if p.id in [w.fights[i].a, w.fights[i].b]:
			was = w.fights[i].last
			break
	habits.powers.state.up.erase(p.id)
	p.pos = _street_by(p.pos)
	w.event("came_down", [p.id], w.map.place_of(p.pos), [was], {"how": how})


func finish(p: Object, a: Dictionary) -> bool:
	if a.k != "climb_down":
		return false
	if up(p) > 0.0:
		_reach_street(p, "climbs")
	return true


## For the city's story.
static func tell(e: Dictionary, name: String, other: String) -> String:
	if e.kind == "came_down":
		return "%s %s down to the street." % [name, "flies" if e.d.how == "flies" else "climbs"]
	if e.kind == "fight_move":
		var high := roundi(e.d.up * 3.281)
		match e.d.what:
			"take_off": return "%s leaves the ground and flies up to %d feet." % [name, high]
			"climb": return "%s goes up to %d feet%s." % [name, high, " with %s" % other if e.d.has("with") else ""]
			"land": return "%s comes down %s." % [name, "on the roof" if e.d.roof else "to the street"]
			"fly_off": return "%s has had enough, and flies off." % name
			"swoop": return "%s swoops down to grab %s, and cannot get hold." % [name, other]
			"lift": return "%s picks up %s and flies up." % [name, other]
		return "%s circles %d feet up." % [name, high]
	if e.d.move == "drop":
		if e.d.loose:
			return "%s breaks free of %s %d feet up, and falls." % [other, name, roundi(e.d.get("from_up", 0.0) * 3.281)]
		return "%s drops %s from %d feet up." % [name, other, roundi(e.d.get("from_up", 0.0) * 3.281)]
	var ram: bool = "throw" in e.d.power
	if not e.d.hit:
		return "%s %s %s from the air and misses." % [name, "dives at" if e.d.dive else "swings at", other]
	var how: String = ("dives into" if ram else "dives and hits") if e.d.dive else ("rams" if ram else "hits")
	var goes := ""
	if e.d.get("fall", 0.0) > 0.0 and e.d.get("from_up", 0.0) - e.d.get("up", 0.0) >= 1.0:
		goes = " and %s falls %d feet" % [other, roundi((e.d.get("from_up", 0.0) - e.d.get("up", 0.0)) * 3.281)]
	elif e.d.get("metres", 0.0) >= 2.0:
		goes = " and throws them %d feet" % roundi(e.d.metres * 3.281)
	return "%s %s %s from the air%s." % [name, how, other, goes]
