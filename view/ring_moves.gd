class_name RingMoves
extends RefCounted
## Blows at arm's length, drawn with ready-made moves: how they land, how they are blocked or caught, two that
## land at the same moment, and power meeting power. The simulation has decided all of it. This only shows it.

## [recorded move, seconds until it lands, what arrives, how far apart they stand, how high it reaches in metres]
const SWINGS := {
	"jab": ["Punch_Jab", 0.23, Fighter.HA_L, 1.12], "cross": ["Punch_Cross", 0.3, Fighter.HA_R, 1.0], "hook": ["Melee_Hook", 0.27, Fighter.HA_R, 1.5],
	"front": ["Kick_Front", 0.43, Fighter.FT_L, 1.2], "round": ["Kick_Roundhouse", 0.43, Fighter.FT_L, 1.4], "side": ["Kick_Side", 0.43, Fighter.FT_R, 1.12],
	"spin": ["Kick_Spin", 0.64, Fighter.FT_L, 1.45], "over": ["Overhead_Slam", 0.78, Fighter.HA_R, 0.95]}
## Which of them suit the part that is hit. The first list is for a light blow, the second for a hard one.
const FOR := {"head": [["jab", "cross", "cross", "round"], ["cross", "spin", "round", "over"]], "body": [["cross", "front", "side"], ["side", "front", "hook"]],
	"arm": [["jab", "round", "side"], ["round", "over", "side"]]}
const FISTS := ["jab", "cross", "hook", "over"]

var s: FightScene


func _init(scene: FightScene) -> void:
	s = scene


## A name from SWINGS, or "" when no recorded move goes to that part or fits what they hold.
func pick(e: Dictionary, me: Fighter, hard: bool, fists_only := false) -> String:
	if me.tool != "" or not FOR.has(e.d.part): return ""
	var able: Array = FOR[e.d.part][1 if hard else 0]
	# The simulation says which blow was thrown.
	if e.d.has("swung"):
		var sent: String = e.d.swung
		if sent.ends_with("kick"): return "spin" if e.d.has("finisher") else "front" if sent == "kick" else "round"
		if e.d.has("finisher"): return "over"
		return sent if sent in ["jab", "cross", "hook"] else "cross"
	# A chain says which it is: a quick kick is a kick, and everything else in it is a hand.
	if e.d.has("effort") or e.d.has("finisher"):
		if e.d.get("limb", "") == "kick": return ["front", "round", "side"][(hash(e.id) & 0xffff) % 3] if not e.d.has("finisher") else "spin"
		return "over" if e.d.has("finisher") else ["jab", "cross", "hook"][(hash(e.id) & 0xffff) % 3]
	# People who never learned to fight do not kick anybody in the head.
	if fists_only or s.styles.get(me.id, "plain") in ["plain", "scared"]: able = able.filter(func(k): return k in FISTS)
	if e.d.get("speed", 0.0) >= 4.0 or able.is_empty(): return "cross"
	return able[(hash(e.id) & 0xffff) % able.size()]


## Draws back and steps in. Returns when it is about to land.
func swing(me: Fighter, foe: Fighter, kind: String, seconds: float, gap := 0.0) -> void:
	var m: Array = SWINGS[kind]
	s._busy[me.id] = true
	me.rest({}, 12.0)
	me.play(m[0], maxf(m[1] - seconds, 0.0), 1.0, true)
	me.heading = s._toward(me, foe)
	var way := ((foe.root - me.root) * Vector3(1, 0, 1)).normalized()
	s._run_to(me.id, foe.root - way * (m[3] + 0.12 + gap), seconds)
	await s._wait(maxf(seconds - 0.09, 0.02))
	s._trail_of = [me, m[2]]
	s._trail_pts.clear()
	s._noise.play("swish", 0.0, s._luck.randf_range(0.75, 1.05))
	await s._wait(minf(seconds, 0.09))


## The last bit of the way: the move stops at full stretch while the body carries it in, until the two really touch.
## Returns where.
func drive_in(what: String, me: Fighter, foe: Fighter, point: int, part: String) -> Vector3:
	var met := foe.gap_to(me.striker(point), part)
	var spent := 0.0
	me._clip_rate = 0.0
	while met[0] > 0.0 and spent < 0.45:
		var dt: float = await s._ticked
		spent += dt
		var way := (foe.middle() - me.root) * Vector3(1, 0, 1)
		s._moves.erase(me.id)
		if way.length() > 0.3: me.shift(way.normalized() * minf(5.5 * dt, way.length() - 0.3))
		met = foe.gap_to(me.striker(point), part if spent < 0.16 else "")
	for i in 8:
		if met[0] <= 0.0: break
		var line := me.striker(point)
		foe.shift((line[1] - met[1]).normalized() * minf(met[0] + 0.01, 0.12))
		met = foe.gap_to(line)
	me._clip_rate = 1.0
	# Still short: the one striking covers the rest. Nothing counts from across a gap.
	for i in 6:
		if met[0] <= 0.0: break
		var reach := me.striker(point)
		me.shift((met[1] - reach[1]).normalized() * (met[0] + 0.02))
		met = foe.gap_to(me.striker(point))
	s.touches.append([what, met[0], true])
	return met[1]


## One blow that lands.
func strike(e: Dictionary, me: Fighter, foe: Fighter, hard: bool, kind: String) -> void:
	var chained: bool = e.d.has("after")
	# Quick ones come quickly. The one that ends a chain is wound up where everybody can see it.
	await swing(me, foe, kind, 0.46 if e.d.has("finisher") else 0.13 if e.d.has("effort") else 0.2 if chained else 0.32 if hard else 0.26)
	var at := await drive_in("strike", me, foe, SWINGS[kind][2], e.d.part)
	if hard: heavy(e, me, foe, at)
	s._hit(e, me, foe, at, hard)
	await s._after(e, me, foe, hard)


## What a really big one does to the air and the ground around it.
func heavy(e: Dictionary, me: Fighter, foe: Fighter, at: Vector3) -> void:
	var v: float = e.d.get("v", 0.0)
	if v < 4.0: return
	s._shock(at, foe.root - me.root, clampf(v / 16.0, 0.25, 1.3))
	s._shudder = maxf(s._shudder, clampf(v * 0.006, 0.03, 0.13))
	s._dust(me.root, 6)
	startle(at, clampf(v / 16.0, 0.25, 1.3))


## Everybody who is watching from close by feels it too.
func startle(at: Vector3, big: float) -> void:
	for p in s.main.live.w.people:
		if p.act.get("k", "") not in ["watch", "film"] or s.cast.has(p.id): continue
		var g: Figure = s.main.city.figure_of(p.id)
		if g and g.position.distance_to(at) < 6.0 + big * 8.0: g.play("startle" if big > 0.7 and p.id % 3 else "flinch")


## Arms up in front of the face, and the blow ends there.
func block(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var kind: String = ["cross", "jab", "cross", "round"][(hash(e.id) & 0xffff) % 4]
	if s.styles.get(me.id, "plain") in ["plain", "scared"] and kind == "round": kind = "cross"
	s._busy[foe.id] = true
	foe.let_pose()
	foe.pose({"l": Vector3(0.1, 0.36, 0.34), "r": Vector3(-0.1, 0.34, 0.36), "lean": 0.16, "drop": 0.2, "stance": 0.36, "wide": 0.24, "nod": 0.2}, 20.0)
	await swing(me, foe, kind, 0.2 if e.d.has("after") else 0.3)
	var at := await drive_in("block", me, foe, SWINGS[kind][2], "arm")
	var far: float = e.d.get("metres", 0.0)
	s._freeze = 0.03 + minf(far * 0.004, 0.03)
	s._noise.play("block", 1.0, 0.8)
	s._star(at, 0.16 + minf(far * 0.05, 0.4), Color("#dfe9ff"))
	if far >= 0.9: heavy(e, me, foe, at)
	if e.d.has("out") or e.d.get("down", false):
		await s._send(e, me, foe, true, 0.5)
		return
	if far < 0.6:
		foe.pose({"lean": -0.06, "drop": 0.24}, 30.0)
		await s._wait(0.12 if not s._next.is_empty() else 0.3)
		return
	s.main.say(e.id)
	await _skid(foe, me, s._stop(e), e.d.get("into", ""))


## Pushed back across the ground without going down: low, one leg behind, feet dragging.
func _skid(g: Fighter, from: Fighter, to: Vector3, into: String) -> void:
	var far := g.root.distance_to(to)
	var seconds := clampf(0.22 + far * 0.07, 0.25, 0.9)
	s._going.erase(g.id)
	g.let_pose()
	g.pose({"lean": 0.42, "drop": 0.34, "stance": 0.5, "wide": 0.26}, 22.0)
	s._run_to(g.id, Vector3(to.x, g.root.y, to.z), seconds, true)
	s._noise.play("step", 2.0, 0.6)
	var left := seconds
	while left > 0.0:
		await s._wait(0.09)
		left -= 0.09
		if s._moves.has(g.id) and left > 0.1: s._dust(g.root, 2)
		g.heading = s._toward(g, from)
	if into != "":
		s._noise.play("slam" if into == "wall" else "heavy", -2.0)
		s._dust(g.root + Vector3.UP, 7)
		g.pose({"lean": -0.2, "nod": -0.3}, 30.0)
		await s._wait(0.2)


## The fist stops in the other one's hand, and for a moment neither moves.
func catch_fist(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	s._busy[foe.id] = true
	foe.let_pose()
	foe.pose({"r": Vector3(-0.2, 0.0, 0.2), "l": Vector3(0.05, 0.3, 0.6), "drop": 0.12, "stance": 0.36, "lean": 0.06}, 18.0)
	await swing(me, foe, "cross", 0.2 if e.d.has("after") else 0.3, 0.2)
	me._clip_rate = 0.0
	var spent := 0.0
	var gap := INF
	while gap > 0.17 and spent < 0.5:
		foe.pose({"l": _aim(foe, me.pts[Fighter.HA_R])}, 40.0)
		var dt: float = await s._ticked
		spent += dt
		var way := (foe.middle() - me.root) * Vector3(1, 0, 1)
		s._moves.erase(me.id)
		if way.length() > 0.45: me.shift(way.normalized() * minf(3.0 * dt, way.length() - 0.45))
		gap = me.pts[Fighter.HA_R].distance_to(foe.pts[Fighter.HA_L])
	s.touches.append(["catch", gap - 0.17, true])
	s._noise.play("block", 3.0, 0.65)
	s._star(me.pts[Fighter.HA_R], 0.22, Color("#dfe9ff"))
	s._freeze = 0.06
	s._close = 1.0
	s._slow = 0.5
	s.main.say(e.id)
	var left := 0.3
	while left > 0.0:          # held there
		foe.pose({"l": _aim(foe, me.pts[Fighter.HA_R]), "lean": 0.16}, 40.0)
		left -= await s._ticked
	s._slow = 1.0
	s._close = 0.0
	me._clip_rate = 1.0
	me.let_pose()


## Where a hand has to go, in the body's own terms, to reach a point in the world.
func _aim(g: Fighter, to: Vector3) -> Vector3: return Basis(Vector3.UP, -g.heading) * (to - g.pts[Fighter.CHEST]) / g.tall


## Both swing at the same moment. `two` is the other one's blow, or {} when only one of them lands.
func together(e: Dictionary, two: Dictionary, me: Fighter, foe: Fighter, hard: bool) -> void:
	var one := pick(e, me, hard, true)
	var other := pick(two, foe, false, true) if not two.is_empty() else "cross" if foe.tool == "" else ""
	s._busy[foe.id] = true
	for q: Array in [[me, one, foe], [foe, other, me]]:
		if q[1] == "":
			q[0].let_pose()
			q[0].pose(FightScene.BLOWS.hammer[0], 15.0)
		else: q[0].play(SWINGS[q[1]][0], maxf(SWINGS[q[1]][1] - 0.32, 0.0), 1.0, true)
	var way := ((foe.root - me.root) * Vector3(1, 0, 1)).normalized()
	var mid := (me.root + foe.root) * 0.5
	s._run_to(me.id, mid - way * 0.5, 0.32)
	s._run_to(foe.id, mid + way * 0.5, 0.32)
	s._noise.play("swish", 0.0, 0.8)
	await s._wait(0.3)
	if one == "":
		me.pose(FightScene.BLOWS.hammer[1], 34.0)
		await s._wait(0.08)
	if other == "": foe.pose(FightScene.BLOWS.hammer[1], 34.0)
	foe._clip_rate = 0.0
	var at := await drive_in("strike", me, foe, SWINGS[one][2] if one != "" else Fighter.HA_R, e.d.part)
	if two.is_empty():
		foe._clip_rate = 1.0
		foe.let_pose()
	else:
		var there := await drive_in("strike", foe, me, SWINGS[other][2] if other != "" else Fighter.HA_R, two.d.part)
		var both: bool = two.d.dmg >= 11 or two.d.get("down", false)
		s.log.append(two.id)
		s._shown[two.id] = true
		s._hit(two, foe, me, there, both)
		heavy(two, foe, me, there)
		s._after(two, foe, me, both)
	heavy(e, me, foe, at)
	s._hit(e, me, foe, at, hard)
	await s._after(e, me, foe, hard)
	if not two.is_empty(): await s._wait(0.25)


## Fist against fist, or power against power.
func clash(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	if e.d.with == "powers": await _powers_meet(e, me, foe)
	else: await _fists_meet(e, me, foe)


func _fists_meet(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var strong: float = minf(e.d.strengths[0], e.d.strengths[1])
	s._busy[me.id] = true
	s._busy[foe.id] = true
	var back: Array = FightScene.BLOWS.cross
	var way := ((foe.root - me.root) * Vector3(1, 0, 1)).normalized()
	var mid := (me.root + foe.root) * 0.5
	for g: Fighter in [me, foe]:
		g.let_pose()
		g.pose(back[0], 14.0)
	s._run_to(me.id, mid - way * 0.74, 0.34)
	s._run_to(foe.id, mid + way * 0.74, 0.34)
	await s._wait(0.36 if strong < 20.0 else 0.5)
	s._noise.play("swish", 0.0, 0.7)
	for g: Fighter in [me, foe]: g.pose({"twist": 0.6, "lean": 0.34, "stance": 0.42, "drop": 0.1}, 30.0)
	var gap := INF
	var spent := 0.0
	while gap > 0.17 and spent < 0.6:
		var spot := (me.pts[Fighter.CHEST] + foe.pts[Fighter.CHEST]) * 0.5 + Vector3.UP * 0.08
		me.pose({"r": _aim(me, spot - way * 0.07)}, 34.0)
		foe.pose({"r": _aim(foe, spot + way * 0.07)}, 34.0)
		spent += await s._ticked
		gap = me.pts[Fighter.HA_R].distance_to(foe.pts[Fighter.HA_R])
		if spent > 0.15 and gap > 0.17:
			s._moves.clear()
			me.shift(way * 0.03)
			foe.shift(-way * 0.03)
	s.touches.append(["clash", gap - 0.17, true])
	var at := (me.pts[Fighter.HA_R] + foe.pts[Fighter.HA_R]) * 0.5
	s.main.say(e.id)
	s._star(at, 0.3 + strong * 0.012, Color("#fff1b8"))
	if strong < 20.0:
		s._noise.play("thud", 0.0, 1.2)
		s._freeze = 0.05
		await s._wait(0.12)
		for g: Fighter in [me, foe]: g.pose({"r": Vector3(-0.1, -0.3, 0.2), "lean": -0.1, "drop": 0.14}, 20.0)      # that hurt
		s._back_off(me, 0.35)
		s._back_off(foe, 0.35)
		await s._wait(0.35)
		return
	s._freeze = 0.12
	s._close = 1.0
	s._slow = 0.35
	s._noise.play("slam", 2.0, 0.7)
	s._noise.play("deep", 2.0, 0.8)
	var big := 0.5 + strong * 0.02
	s._shock(at, way, big)
	s._shock(at, Vector3.UP, big * 1.3)
	s._shudder = maxf(s._shudder, 0.05 + strong * 0.0012)
	s._dust(mid, 14)
	startle(at, big)
	await s._wait(0.12)
	s._slow = 1.0
	s._close = 0.0
	await _apart(e, me, foe)


## Both go back to where the simulation says they were thrown.
func _apart(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	for b in e.d.get("broke", []): s._break(b)
	var back: Dictionary = e.d.get("back", {})
	var goes := [[foe, me, e.d], [me, foe, back]]
	var longest := 0.3
	for q: Array in goes:
		var d: Dictionary = q[2]
		if d.get("metres", 0.0) < 0.6: continue
		longest = maxf(longest, clampf(0.3 + d.metres * 0.08, 0.3, 1.1))
		var g: Fighter = q[0]
		if d.has("out"): s._out_of_the_wall({"d": d, "id": e.id, "who": e.who, "kind": "blow"}, q[1], g)
		else: _skid(g, q[1], s._on_plan(d.stop[0], d.stop[1]) + Vector3.UP * (g.root.y - s._on_plan(d.stop[0], d.stop[1]).y), d.get("into", ""))
	await s._wait(longest + 0.25)


## Two powers meet between them. The point where they meet is pushed towards the one who is losing.
func _powers_meet(e: Dictionary, me: Fighter, foe: Fighter) -> void:
	var d: Dictionary = e.d
	s._busy = {me.id: true, foe.id: true}
	for g: Fighter in [me, foe]: if g.ragdoll: g.rise()
	s._lead = -1
	s._beside_dash(me, foe)
	s._clash_view = true
	if s._touch: s._touch.off()
	s._touch = null
	var shots := []
	for q: Array in [[me, foe, d.look], [foe, me, d.answer]]:
		var g: Fighter = q[0]
		g.heading = s._toward(g, q[1])
		g.pose({"l": Vector3(0.22, -0.1, 0.1), "r": Vector3(-0.22, -0.1, 0.1), "lean": -0.12, "drop": 0.2, "stance": 0.4}, 12.0)
		s._wear(q[2], g)
		var shot := PowerShot.of(q[2].power, q[2].strength, s._show, g, Callable(), q[2].did.map(func(x): return x.effect))
		if shot: shot.charge()
		shots.append(shot)
	s._noise.play("swish", -4.0, 0.5)
	await s._wait(0.45)
	for g: Fighter in [me, foe]:
		g.play("Two_Hand_Blast", 0.0, 0.05, true)
		g.pose({"l": Vector3(0.1, 0.16, 0.86), "r": Vector3(-0.1, 0.16, 0.86), "lean": 0.24, "drop": 0.16, "stance": 0.44}, 30.0)
	await s._wait(0.12)
	s.main.say(e.id)
	var share := 0.5
	var goal: float = {me.id: 0.8, foe.id: 0.2}.get(d.winner, 0.5)
	var strong: float = maxf(d.strengths[0], d.strengths[1])
	var spent := 0.0
	var again := 0.0
	while spent < 1.5:
		var from := me.pts[Fighter.HA_L]
		var to := foe.pts[Fighter.HA_L]
		# They hold each other for a moment before one of them gives.
		share = lerpf(0.5, goal, smoothstep(0.6, 1.5, spent)) + sin(spent * 23.0) * 0.015
		var at := from.lerp(to, share)
		if spent >= again:
			again += 0.16
			for shot in shots: if shot: shot.fire(at)
			s._show.play("force_hit", at, 20.0 + strong * 0.4 * (0.6 + spent * 0.5), Vector3.UP)
			s._bits(at, 3, Color("#fff1b8"))
			s._noise.play("deep", -8.0 + spent * 4.0, 1.0 + spent * 0.3)
			if goal != 0.5 and spent > 0.8: (foe if d.winner == me.id else me).pose({"lean": -0.1, "drop": 0.34}, 6.0)
		s._shudder = maxf(s._shudder, 0.015 + spent * 0.02)
		spent += await s._ticked
	s._clash_view = false
	if d.winner >= 0: return          # what gets through is the next blow
	var at := me.pts[Fighter.HA_L].lerp(foe.pts[Fighter.HA_L], 0.5)
	s._freeze = 0.1
	s._star(at, 1.2, Color("#ffffff"))
	s._show.play("boom", Vector3(at.x, me.root.y, at.z), strong)
	s._shock(at, Vector3.UP, 1.2 + strong * 0.025)
	s._shock(at, foe.root - me.root, 1.0 + strong * 0.02)
	s._shudder = 0.1 + strong * 0.001
	startle(at, 2.0)
	s._noise.play("slam", 3.0, 0.6)
	s._noise.play("deep", 3.0, 0.7)
	for g: Fighter in [me, foe]: g.let_pose()
	await _apart(e, me, foe)
