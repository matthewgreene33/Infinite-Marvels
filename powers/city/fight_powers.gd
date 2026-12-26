class_name FightPowers
extends RefCounted
## Known powers in the city's fights. sim/brawl.gd asks fight_move() once a second for each fighter, before it
## picks an ordinary move. Shots go through the same wounds, pushes and walls as every other blow, so what a
## power does here is worked out by the city and not decided in advance.

const REST := 8.0  # energy below which nobody can force out another shot

var habits: PowerHabits
var w: Object
var flying: Flying
var clashes: Clashes
var tricks: FightTricks
var Push: GDScript = load("res://sim/push.gd")  # loaded here, because only cities with the new fights have them
var Walls: GDScript = load("res://sim/walls.gd")


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	w = habits.w
	flying = Flying.new(self)
	tricks = FightTricks.new(self)
	clashes = Clashes.new(self)


func _known(p: Object) -> Dictionary:
	return habits.powers.state.known.get(p.id, {})


func _value(p: Object, effect: String) -> float:
	var k := _known(p)
	return EffectWorld.value_at(effect, KnownPowers.by(k, effect).strength) if not k.is_empty() and k.does.has(effect) else 0.0


# --- what the fights ask ---

## Metres a second at a full run. Super speed comes on top of what anybody can do.
func top_speed(p: Object) -> float:
	var k := _known(p)
	return KnownPowers.run_speed(KnownPowers.by(k, "speed").strength) if not k.is_empty() and k.does.has("speed") else KnownPowers.RUN


## The speed they dare to hit someone at, from 5 to 57 metres a second. Their own body takes the same knock, so they
## brake at the last moment.
func hits_at(p: Object) -> float:
	return braked(KnownPowers.by(_known(p), "speed").strength) if _value(p, "speed") > 0.0 else KnownPowers.RUN + 4.0


static func braked(strength: float) -> float:
	return KnownPowers.RUN + 1.33 * pow(40.0, (strength - 1.0) / 99.0)


## Tiles this person covers in a second beyond an ordinary run. Part of a tile is a chance of one more.
func extra_tiles(p: Object) -> int:
	var more: float = (top_speed(p) - KnownPowers.RUN) / w.TILE_METRES
	more = maxf(more, w.brawl.strength(p) / 30.0)  # legs that strong push off harder too
	return int(more) + int(more > 0.0 and w.rng.randf() < fposmod(more, 1.0))


## The share of blows that miss someone because they are too fast, or know how to not be there.
func slips(p: Object) -> float:
	var open: float = 1.0 - _value(p, "dodge")
	for f: Dictionary in w.fights:
		if f.on and p.id in [f.a, f.b]:
			open *= 1.0 - tricks.slips(f, p, w.people[f.b if p.id == f.a else f.a])
	return 1.0 - open


## A power carries the body that holds it, so the strong can take what would finish anybody else.
## 1 for an ordinary person, 2.5 at strength 50 and 4 at 100.
func sturdy(p: Object) -> float:
	var k := _known(p)
	return 1.0 if k.is_empty() else 1.0 + 0.03 * k.strength


## How far apart two fighters can get, in tiles, before the fight is over.
func reach(f: Dictionary) -> int:
	return 60 if not _known(w.people[f.a]).is_empty() or not _known(w.people[f.b]).is_empty() else 22


## Asked before an ordinary move. {} if no power is used.
func fight_move(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	f.speed = minf(f.speed, hits_at(me))
	if tricks.swings_at_nothing(f, me) or tricks.wriggle(f, me, foe):
		return {"effect": "", "hit": false, "ev": -1}
	if not _known(me).is_empty() and f.held < 0 and w.rng.randf() < 0.6:
		var guard := tricks.raise(f, me, foe)
		if not guard.is_empty():
			return guard
	if not _known(me).is_empty():
		tricks.helper_strikes(f, me, foe)
		if not f.on:
			return {"effect": "helper", "hit": true, "ev": f.last}
		var jump := tricks.leap(f, me, foe) if not flying.can(me) else {}
		if not jump.is_empty():
			return jump
	var air := flying.move(f, me, foe)
	if not air.is_empty():
		return air
	if flying.up(me) > 0.0:  # not the place for anything but a shot
		var from_here := {} if _known(me).is_empty() or not f.get("lift", {}).is_empty() else _shoot(f, me, foe)
		return from_here if not from_here.is_empty() else {"effect": "", "hit": false, "ev": -1}
	if _known(me).is_empty() or f.heart[me.id] <= 0.18 or f.run == me.id:
		return {}
	var shot := _shoot(f, me, foe)
	return shot if not shot.is_empty() else _rush(f, me, foe)


# --- shots ---

## The effects this person can send at somebody.
func _active(k: Dictionary) -> Array:
	var active := FightTricks.active()
	if ["strength", "speed", "fly"].any(func(e: String) -> bool: return k.does.has(e)):
		active.erase("throw")  # their own body does the throwing, and the ordinary blows and dives work that out
	return active


## The uses they have unlocked that do something to somebody else, the hardest last.
func _shots(me: Object) -> Array:
	var k := _known(me)
	if k.is_empty():
		return []
	var active := _active(k)
	var out: Array = []
	for part: Dictionary in KnownPowers.each(k):
		out.append_array(_shots_of(part, active))
	return out


func _shots_of(part: Dictionary, active: Array) -> Array:
	return habits.known.uses_of(part.id, part.strength).filter(func(u: Dictionary) -> bool: return u.calls.any(func(e: String) -> bool: return e in active))


## What this one power of theirs could do to somebody that far off.
func _can_shoot(f: Dictionary, me: Object, foe: Object, k: Dictionary, active: Array, far: float) -> Array:
	var uses := _shots_of(k, active).filter(func(u: Dictionary) -> bool: return u.calls.any(func(e: String) -> bool: return e in active and tricks.useful(f, me, foe, e)))
	if far > (8.0 + k.strength * 0.25 if KnownPowers.from_afar(k.id) else 1.5):  # stopping time needs no aim and no reach
		uses = uses.filter(func(u: Dictionary) -> bool: return far <= 60.0 and "stop_time" in u.calls or "stretch" in u.calls and far <= _value(me, "stretch") * KnownPowers.TILES_PER_STREET)
	# A stomp only reaches as far as the ground shakes.
	uses = uses.filter(func(u: Dictionary) -> bool: return not stomp(u) or far <= area_reach(k.strength) and flying.up(foe) < 1.0)
	return uses.filter(func(u: Dictionary) -> bool: return Pools.can_pay(f, me.id, k.id, u.at))      # enough left to do it


## Whether it goes through the ground, and whether it fills a space, so there is nothing to aim.
static func stomp(u: Dictionary) -> bool: return "quake" in u.calls and u.calls.all(func(e: String) -> bool: return e in ["strength", "quake", "leap", "grow_self", "speed", "tough", "rage", "panic"])


static func fills(u: Dictionary) -> bool:
	if stomp(u): return true
	var does: String = u.does.to_lower()
	return (does.contains("everyone") or does.contains("street") and not does.contains("across")) and u.calls.any(func(e: String) -> bool: return e in ["blast", "ignite", "storm", "throw", "wind", "quake", "flood"])


static func area_reach(strength: float) -> float: return 1.5 + 0.045 * strength      # tiles


func _shoot(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	var k := _known(me)
	if k.is_empty():
		return {}
	var active := _active(k)
	var far: float = habits.life._far(me.pos, foe.pos)
	var able: Array = KnownPowers.each(k).map(func(part: Dictionary) -> Array: return [part, _can_shoot(f, me, foe, part, active, far)])
	if able.size() > 1:  # any of their powers that is of use from here
		able = able.filter(func(x: Array) -> bool: return not x[1].is_empty())
		if able.is_empty():
			return {}
	var with: Array = able[0] if able.size() == 1 else able[w.rng.randi_range(0, able.size() - 1)]
	k = with[0]
	var uses: Array = with[1]
	var ready: Dictionary = f.get_or_add("ready", {})
	if uses.is_empty() or f.beat < ready.get(me.id, 0) or me.energy < REST:
		return {}
	if not flying.sees(me, foe):
		return {}
	# Within arm's reach, somebody strong would rather hit them.
	if w.rng.randf() > (0.75 if far > 1.5 else 0.12 if w.brawl.strength(me) >= 20.0 else 0.35):
		return {}
	# Somebody with a use that hurts does not spend the fight on one that only lights things.
	var hurting := uses.filter(func(u: Dictionary) -> bool: return u.calls != ["ignite"])
	if not hurting.is_empty(): uses = hurting
	var use: Dictionary = uses[-1] if uses.size() == 1 or w.rng.randf() < 0.5 else uses[w.rng.randi_range(0, uses.size() - 2)]
	var harm := 0.0
	var push := 0.0
	var did: Array = use.calls.filter(func(e: String) -> bool: return e in active)
	for effect: String in did:
		var value := EffectWorld.value_in(use, effect, k.strength)
		harm += tricks.harm_of(effect, value, foe, k.strength)
		push = maxf(push, KnownPowers.shot_push(effect, k.strength))
	me.energy = maxf(0.0, me.energy - EffectWorld.effort(k.strength) * 20.0)
	Pools.pay(f, me.id, k.id, use.at)
	ready[me.id] = f.beat + w.rng.randi_range(3, 6)
	f.n += 1
	var met := clashes.meet(f, me, foe, k, use, did)
	if met.has("done"):
		return met.done
	if met.has("share"):  # theirs got through what was sent back at it, with this much left
		harm *= met.share
		push *= met.share
	if f.held >= 0:  # nobody keeps their grip through this
		f.held = -1
		f.pin = 0
	# It goes where it was aimed. A shaky aim strays further the further it has to go, a runner is harder to lead, and it
	# hits if what was sent and the body it was sent at overlap. Super speed or a power like phasing gets out of its way.
	var size: float = 0.12 + 0.35 * k.strength / 100.0          # how big what they send is
	var hit: bool = w.brawl.on_target(f, me, foe, 0.035 - 0.02 * (me.sharp - 0.5) + me.injury / 4000.0, size, 30.0) != "" or met.has("share")
	# What fills the space between them is not dodged by luck. It takes being above it, a jump, real speed or passing through it.
	var escape := ""
	if fills(use) and not met.has("share"):
		var fit: bool = foe.id != f.floor and foe.id != f.held and Pools.stamina(f, foe.id) >= 10.0
		if stomp(use) and flying.up(foe) >= 1.0: escape = "above"
		elif _value(foe, "dodge") > 0.0 and w.brawl.slipped(f, foe): escape = "phased"
		elif fit and w.brawl.quick(foe) >= 0.5: escape = "dashed"          # fast enough to be out of it before it fills
		elif fit and stomp(use) and w.brawl.skill(foe) >= 0.6: escape = "jumped"          # they read the wind-up
		elif far > area_reach(k.strength): escape = "short"
		hit = escape == ""
		if escape == "jumped": Pools.use(f, foe.id, 6.0)
		if escape == "dashed": Pools.use(f, foe.id, 10.0)
		if hit and stomp(use): harm = maxf(harm, 4.0 + 0.08 * k.strength)
	var from: Vector2i = me.pos
	var at: Vector2i = foe.pos
	var broke: Array = []
	if not hit:
		var past := {"at": at, "broke": []} if flying.up(me) + flying.up(foe) > 0.0 else _past(f, from, at, int(8.0 + k.strength * 0.25), maxf(push, harm * 12.0))
		at = past.at
		broke = past.broke
	var more := {"known": k.id, "power": did, "look": _look(k, use, did, from, at)}
	if escape != "": more.escape = escape
	if not met.has("share"): more.pass = w.brawl.passed.duplicate()          # where it went past them or into them, for whoever draws it
	if not hit and escape == "" and not met.has("share"): more.size = snappedf(size, 0.01)     # how thick it was, for a clean miss
	if met.has("share"):
		more.clash = met.ev
	if hit and "ignite" in did and tricks.keeps_out(foe, "ignite") < 1.0:
		harm = maxf(harm, 2.0 + 0.04 * k.strength)  # it singes, even when nothing catches fire
	var ev := -1
	if hit and harm + push <= 0.0:
		ev = w.brawl._blow(f, me, foe, "power", true, "", 0, false, "", "", more)
	elif hit:
		more.force = _force(push, foe)
		if stomp(use):          # the ground goes out from under them
			var v: float = maxf(more.force.v, Push.OFF_FEET + 0.03 * k.strength)
			more.force.merge({"v": snappedf(v, 0.01), "metres": snappedf(Push.metres_for(v), 0.01), "down": true}, true)
		ev = w.brawl._wound(f, me, foe, "power", _held_back(me, foe, harm * w.rng.randf_range(0.8, 1.2)), "", "", more)
	else:
		ev = w.brawl._blow(f, me, foe, "power", false, "", 0, false, "", "", more)
	if hit and "ignite" in did and w.rng.randf() >= tricks.keeps_out(foe, "ignite") and foe.status != "dead" and (foe.injury < 60.0 or _no_mercy(me)) and w.rng.randf() < 0.3 + 0.6 * EffectWorld.value_at("ignite", k.strength):
		habits.known.set_alight(foe.id, me.id, ev, k.strength)
		w.events[ev].d.alight = true
	w.events[ev].causes.append(k.ev)
	for b: Dictionary in broke:
		w.walls.told(b, [me.id], ev, f.beat)  # the one it missed had no part in this
		w.events[b.ev].d.power = k.id
	if f.over != "robbery":  # fire, frost, water, current and acid stay where they land
		w.fire.shot(did, k.id, at, k.strength, me.id, ev)
	# Everything this shot really met, for whoever draws it. People standing by are added below.
	w.events[ev].d.struck = {"people": [foe.id] if hit else [], "broke": broke.map(func(b: Dictionary) -> Dictionary: return {"what": b.what, "at": b.at})}
	_heard(ev, me.pos, 24 + int(k.strength / 3.0))
	for effect: String in did:
		if f.on and (effect == "blast" or not hit):
			_others_near(f, me, foe, at, harm * 0.5, ev, 2 if effect == "blast" else 1, push if effect == "blast" else 0.0)
			break
	if hit:
		tricks.land(f, me, foe, use, ev)
		if not f.on:
			return {"effect": did[0], "hit": hit, "ev": ev}
	f.heart[foe.id] -= 0.05
	w.brawl._enough(f, me, foe)
	return {"effect": did[0], "hit": hit, "ev": ev}


## A push that is ready made, in the shape sim/push.gd gives. Strong legs hold a person where they are for longer.
func _force(push: float, foe: Object) -> Dictionary:
	var kg: float = Push.KG[foe.build]
	var stands: float = Push.BRACED + 0.1 * (Push.of_strength(w.brawl.strength(foe)) - Push.of_strength(0.0))
	var v: float = maxf(0.0, push * w.rng.randf_range(0.85, 1.15) - stands) / kg
	return {"push": int(push), "v": snappedf(v, 0.01), "metres": snappedf(Push.metres_for(v), 0.01), "down": v >= Push.OFF_FEET}


## Most people stop short of killing. It takes a bad temper and little conscience to go all the way.
func _no_mercy(me: Object) -> bool:
	return me.temper > 0.7 and me.honesty < 0.4


func _held_back(me: Object, foe: Object, harm: float) -> int:
	if _no_mercy(me):
		return int(harm)
	return int(minf(harm, maxf(3.0, (80.0 - foe.injury) * habits.known.tough(foe.id))))


## Where a shot that missed ends up. What does not hold is smashed, by the same rule as for a thrown body.
func _past(f: Dictionary, from: Vector2i, aim: Vector2i, far: int, push: float) -> Dictionary:
	var way := Vector2(aim - from)
	way = way.rotated(w.rng.randf_range(-0.12, 0.12)).normalized() if way != Vector2.ZERO else Vector2.RIGHT
	var at := from
	var broke: Array = []
	for i in range(1, far + 1):
		var next := Vector2i((Vector2(from) + Vector2(0.5, 0.5) + way * i).floor())
		if not w.map.inside(next):
			break
		if not w.map.walkable(next):
			var what: String = {w.map.WALL: "wall", w.map.WINDOW: "window"}.get(w.map.tile(next), "")
			var takes: float = Walls.gives(what, push)
			var place: int = w.map.place_of(next)
			# A robbery is settled inside the building, so its walls hold.
			if takes >= 0.0 and place >= 0 and f.over != "robbery":
				var b: Dictionary = w.walls.smash(what, place, next)
				b.far = 0.0
				broke.append(b)
				at = next
			break
		at = next
	return {"at": at, "broke": broke}


## Whoever stands where it lands.
func _others_near(f: Dictionary, me: Object, foe: Object, at: Vector2i, harm: float, ev: int, tiles: int, push: float) -> void:
	for p: Object in w.people:
		if p.id in [me.id, foe.id] or flying.up(foe) > 2.0 or p.status != "free" or w.brawl._far_from(p, at) > tiles or w.map.between(p.pos, at).x > 0 or _value(p, "dodge") >= 0.5:          # one who can pass through things is not caught by it
			continue
		if p.act.has("car") and w.cars[p.car].driver == p.id:
			w.cars[p.car].dents += 1      # the car takes it, not the one inside
			continue
		var dmg := int(tricks._covered(f, p, me, minf(harm * w.rng.randf_range(0.5, 1.0) / habits.known.tough(p.id), 60.0)))
		if dmg < 1:
			continue
		var fatal: bool = p.injury + dmg >= 95.0
		var from: Vector2i = p.pos
		var force := _force(push * 0.6, p)  # less than the one it was meant for gets
		var gone := {}
		if force.v > 0.0:
			if not w.brawl.busy(p): w.stop(p)          # somebody in a fight of their own stays in it
			gone = w.brawl._push(f, me, p, force)
			if gone.has("out"):
				dmg = int(minf(dmg + flying.fall_harm(gone.fell) / habits.known.tough(p.id), 90.0))
				fatal = p.injury + dmg >= 95.0
		var hurt: int = w.event("bystander", [p.id, me.id], w.map.place_of(p.pos), [f.start, ev], {"dmg": dmg, "tool": "", "power": w.events[ev].d.get("known", _known(me).id), "over": f.over, "beat": f.beat})
		w.events[hurt].seen = w.events[ev].seen.duplicate()
		if not gone.is_empty():
			w.events[hurt].d.merge({"metres": gone.metres, "from": [from.x, from.y], "stop": gone.stop, "down": force.down})
			if gone.has("out"): w.events[hurt].d.merge({"out": gone.out, "fall": gone.fell, "from_up": gone.high})
			for b: Dictionary in gone.through:
				w.walls.told(b, [me.id, p.id], hurt, f.beat)
		p.injury = minf(90.0, p.injury + dmg)
		p.hurt_ev = hurt
		f.bystanders.append(p.id)
		w.events[ev].d.struck.people.append(p.id)
		f.last = hurt
		if fatal:
			f.last = w.death.die(p, me, hurt, f.over, "")
			f.heart[me.id] -= 0.5
		else:
			w.brawl._blame(p, me, hurt, 0.35 + 0.6 * p.temper)


func _heard(ev: int, at: Vector2i, loud: int) -> void:
	for id: int in w.who_hears(at, loud) + w.who_sees(at):
		if id not in w.events[ev].seen:
			w.events[ev].seen.append(id)


# --- speed ---

## Crosses the ground in a moment, and lands as many blows in a second as their speed allows.
func _rush(f: Dictionary, me: Object, foe: Object) -> Dictionary:
	var k := _known(me)
	if not k.does.has("speed") or f.held >= 0 or f.floor == me.id or f.over == "arrest" and me.id == f.a:
		return {}
	k = KnownPowers.by(k, "speed")
	var from: Vector2i = me.pos
	if not w.brawl._near(me, foe):
		var way: Array = w.map.path(me.pos, foe.pos)
		var tiles: int = 2 + extra_tiles(me)
		if way.is_empty():
			return {}
		w.brawl._walk(f, me, foe.pos, tiles, true)
		f.speed = minf(hits_at(me), w.TILE_METRES * float(way.size()))
		if not w.brawl._near(me, foe):
			return {"effect": "speed", "hit": false, "ev": -1} if k.strength >= 15 else {}
	elif w.rng.randf() > 0.35 + 0.6 * w.brawl.quick(me):
		return {}
	var blows: float = 1.0 + 3.0 * w.brawl.quick(me)
	var landed := -1
	for i in int(blows) + int(w.rng.randf() < fposmod(blows, 1.0)):
		if not f.on or not w.brawl._near(me, foe):
			break
		f.n += 1
		var more := {"known": k.id, "power": ["speed"], "flurry": i, "look": KnownPowers.look(k.id, k.strength, "speed", from, [[me.pos.x, me.pos.y]])}
		if not w.brawl.gets_clear(f, me, foe, 0.24 - 0.16 * w.brawl.quick(me)):
			landed = w.brawl._wound(f, me, foe, "strike", w.brawl._punch(me, ""), "", "", more)
		else:
			w.brawl._blow(f, me, foe, "strike", false, "", 0, true, "", "", more)
		w.events[f.last].causes.append(k.ev)
		f.speed = 0.0  # the run went into the first one
		from = me.pos
		w.brawl._enough(f, me, foe)
	if f.on and w.rng.randf() < 0.4:
		w.brawl._break_off(f, me, foe)
	return {"effect": "speed", "hit": landed >= 0, "ev": f.last}


func _look(k: Dictionary, use: Dictionary, did: Array, from: Vector2i, at: Vector2i) -> Dictionary:
	var out := KnownPowers.look(k.id, k.strength, did[0], from, [[at.x, at.y]])
	out.use = EffectWorld.catalog()[k.id].uses.find(use)
	out.did = did.map(func(e: String) -> Dictionary: return {"effect": e, "from": [from.x, from.y], "to": [[at.x, at.y]]})
	return out


static func name_of_power(id: String) -> String:
	var n: String = KnownPowers.name_of(id).to_lower()
	return n if n.ends_with("power") or n.ends_with("powers") else n + " power"


static func _plain(does: String) -> String:
	return (does.left(1).to_lower() + does.substr(1)).trim_suffix(".")


## For the city's story: a blow whose move is "power", and what a shot that missed broke.
static func tell(e: Dictionary, name: String, other: String, place: String) -> String:
	if e.kind == "smashed" and e.d.get("shaken", false):
		return "%s shakes %s, and %s." % [name, place, "a window breaks" if e.d.what == "window" else "a piece of the wall comes down"]
	if e.kind == "smashed":
		var power := KnownPowers.name_of(e.d.power).to_lower()
		return "%s misses with %s and %s %s." % [name, power, "breaks a window of" if e.d.what == "window" else "blows a hole in the wall of", place]
	if e.d.move == "strike":
		if "leap" in e.d.power:
			return "%s leaps at %s and %s." % [name, other, "misses" if not e.d.hit else ("sends them back %s" % CityPowers.feet(e.d.metres) if e.d.get("metres", 0.0) >= 2.0 else "hits them")]
		return "%s swings at %s in a blur, and misses." % [name, other]
	# Which power it is, what the use is called and what it does: the name alone says too little.
	var use: Dictionary = EffectWorld.catalog()[e.d.known].uses[e.d.look.use]
	var what := "%s, \"%s\" (%s)" % [name_of_power(e.d.known), use.name, _plain(use.does)]
	var lost: bool = e.d.power.any(func(x: String) -> bool: return x in ["fog", "illusion"])
	if e.d.has("escape"):
		return "%s uses %s. %s" % [name, what, {"above": "%s is above it.", "jumped": "%s jumps over it.", "dashed": "%s is too fast and gets clear.", "phased": "It passes right through %s.", "short": "It stops short of %s."}[e.d.escape] % other]
	if not e.d.hit:
		return "%s uses %s, on %s and misses.%s" % [name, what, other, " %s is not fooled." % other if lost else ""]
	var burns := " %s's clothes catch fire." % other if e.d.get("alight", false) else ""
	if e.d.dmg == 0 and e.d.get("metres", 0.0) < 2.0:
		var did := burns + FightTricks.also(e, name, other)
		if lost: did = " %s loses all sense of direction.%s" % [other, did.replace(" It makes %s see things." % other, "")]
		return "%s uses %s, on %s.%s" % [name, what, other, did]
	if e.d.get("metres", 0.0) >= 2.0:
		return "%s hits %s with %s and throws them %s.%s" % [name, other, what, CityPowers.feet(e.d.metres), burns + FightTricks.also(e, name, other)]
	return "%s hits %s with %s.%s" % [name, other, what, burns + FightTricks.also(e, name, other)]
