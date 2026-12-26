class_name Clashes
extends RefCounted
## Power against power. When one fires and the other is ready, the other can answer in the same moment, and the two
## shots meet between them. The stronger one pushes through with whatever it has left. Two that are about even
## burst where they meet and throw both of them back.

const SHOTS := ["blast", "throw", "shock", "ignite"]  # effects that cross the street and can be met on the way
const REST := 7  # seconds before two powers can meet again, so that it stays something special
const EVEN := 0.16  # closer than this and neither gets through

var fight: FightPowers
var w: Object


func _init(fight_powers: FightPowers) -> void:
	fight = fight_powers
	w = fight.w


## {} when nobody answers. "share" is what is left of the shot that got through. "done" when it is over already.
func meet(f: Dictionary, me: Object, foe: Object, k: Dictionary, use: Dictionary, did: Array) -> Dictionary:
	var other := fight._known(foe)
	if other.is_empty() or not _crosses(k, did) or w.brawl._far(me, foe) < 3 or f.beat < f.get("met", -REST) + REST:
		return {}
	var ready: Dictionary = f.ready
	if foe.energy < FightPowers.REST or f.beat + 1 < ready.get(foe.id, 0) or f.floor == foe.id or f.wait[foe.id] > 0 or f.held >= 0 or f.run == foe.id:
		return {}
	var active := fight._active(other)
	var uses: Array = []
	for part: Dictionary in KnownPowers.each(other):  # the last of theirs that can answer it is the one they use
		var some := fight._shots_of(part, active).filter(func(u: Dictionary) -> bool: return _crosses(part, u.calls) and Pools.can_pay(f, foe.id, part.id, u.at))
		if not some.is_empty():
			uses = some
			other = part
	if uses.is_empty() or w.rng.randf() > 0.3 + 0.35 * foe.sharp + 0.15 * foe.nerve:
		return {}
	var answer: Dictionary = uses[-1]
	var theirs: Array = answer.calls.filter(func(e: String) -> bool: return e in active)
	foe.energy = maxf(0.0, foe.energy - EffectWorld.effort(other.strength) * 20.0)
	Pools.pay(f, foe.id, other.id, answer.at)
	ready[foe.id] = f.beat + w.rng.randi_range(2, 4)
	f.n += 1
	var mine: float = (k.strength + 5.0) * w.rng.randf_range(0.8, 1.2) * (1.0 - me.injury / 300.0)
	var back: float = (other.strength + 5.0) * w.rng.randf_range(0.8, 1.2) * (1.0 - foe.injury / 300.0)
	var lead := (mine - back) / maxf(mine, back)
	var winner: int = -1 if absf(lead) < EVEN else (me.id if lead > 0.0 else foe.id)
	f.met = f.beat
	var ev: int = w.brawl._blow(f, me, foe, "clash", false, "", 0, false, "", "", {"with": "powers", "both": true, "winner": winner, "known": k.id, "power": did,
		"look": fight._look(k, use, did, me.pos, foe.pos), "answer": fight._look(other, answer, theirs, foe.pos, me.pos), "strengths": [k.strength, other.strength]})
	w.events[ev].causes.append(k.ev)
	w.events[ev].causes.append(other.ev)
	fight._heard(ev, me.pos, 30 + int(maxf(k.strength, other.strength) / 3.0))
	if winner == me.id:
		return {"share": _left(lead), "ev": ev}
	if winner == foe.id:
		return {"done": _through(f, foe, me, other, answer, theirs, _left(lead), ev)}
	_burst(f, me, foe, minf(k.strength, other.strength), ev)
	return {"done": {"effect": "clash", "hit": false, "ev": ev}}


func _left(lead: float) -> float:
	return clampf(0.35 + absf(lead), 0.35, 1.0)


func _crosses(k: Dictionary, did: Array) -> bool:
	return KnownPowers.from_afar(k.id) and did.any(func(e: String) -> bool: return e in SHOTS)


## The answer won. It lands with what is left of it.
func _through(f: Dictionary, me: Object, foe: Object, k: Dictionary, use: Dictionary, did: Array, share: float, ev: int) -> Dictionary:
	var harm := 0.0
	var push := 0.0
	for effect: String in did:
		harm += fight.tricks.harm_of(effect, EffectWorld.value_in(use, effect, k.strength), foe, k.strength) * share
		push = maxf(push, KnownPowers.shot_push(effect, k.strength) * share)
	var more := {"known": k.id, "power": did, "look": fight._look(k, use, did, me.pos, foe.pos), "clash": ev, "struck": {"people": [foe.id], "broke": []}}
	more.force = fight._force(push, foe)
	var hit: int = w.brawl._wound(f, me, foe, "power", fight._held_back(me, foe, harm), "", "", more)
	w.events[hit].causes.append(k.ev)
	if f.on:
		fight.tricks.land(f, me, foe, use, hit)
	if f.on:
		w.brawl._enough(f, me, foe)
	return {"effect": did[0], "hit": true, "ev": hit}


## Neither gives way. It goes off between them: both are thrown back, and the windows around them break.
func _burst(f: Dictionary, me: Object, foe: Object, strength: float, ev: int) -> void:
	var push := KnownPowers.shot_push("blast", strength) * 0.6 + 150.0
	w.brawl._thrown_apart(f, me, foe, ev, push, push)
	w.events[ev].d.broke = windows(f, me, foe, ev, 1 + int(strength / 12.0), 2 + int(strength / 14.0))
	for p: Object in [me, foe]:
		f.heart[p.id] -= 0.05


## The windows nearest to where they met give way, up to `most` of them. Returns [{what, at}].
func windows(f: Dictionary, me: Object, foe: Object, ev: int, most: int, far: int) -> Array:
	var broke: Array = []
	if f.over == "robbery":  # a robbery is settled inside the building, so nothing of it breaks
		return broke
	for at: Vector2i in fight.tricks._walls_near((me.pos + foe.pos) / 2, far):
		if broke.size() >= most:
			break
		if w.map.tile(at) != w.map.WINDOW:
			continue
		var b: Dictionary = w.walls.smash("window", w.map.place_of(at), at)
		b.far = 0.0
		w.walls.told(b, [me.id, foe.id], ev, f.beat)
		w.events[b.ev].d.clash = true
		broke.append({"what": "window", "at": [at.x, at.y]})
	return broke
