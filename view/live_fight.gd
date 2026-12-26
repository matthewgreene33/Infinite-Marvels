class_name LiveFight
extends Node3D
## Draws a LiveArena as it happens. Every body, fist, foot and bolt is put where the arena has it at that instant,
## so nothing here decides anything or acts anything out ahead of time.

const FLOOR := 0.17
const GUARD := {"lean": 0.1, "drop": 0.1, "stance": 0.3, "wide": 0.22, "l": Vector3(0.16, 0.14, 0.42), "r": Vector3(-0.15, 0.1, 0.28)}
const TEAM := [Color("#7fc4ff"), Color("#ff8f7a")]

var main: Node3D
var arena                      # LiveArena
var cast: Array = []           # one Fighter for each fighter of the arena
var _noise := Noises.new()
var _show: Array = []          # short lived things: [node, seconds left, seconds it had, kind]
var _shot_nodes := {}          # the arena's thing in the air -> its node
var _seen := 0                 # how many of its events have been shown
var _was: Array = []
var _tags: Array = []
var _bars: Array = []
var _caption: Label
var _caption_for := 0.0
var _caption_rank := 0
var _focus := Vector3.INF
var _reach := 16.0
var _turn := 0.0
var _tilt := 0.34
var _shake := 0.0


func begin(view: Node3D, fight) -> void:
	main = view
	arena = fight
	add_child(_noise)
	var hud := CanvasLayer.new()
	add_child(hud)
	for f: Dictionary in arena.fighters:
		var g := Fighter.new()
		add_child(g)
		var q := {"name": f.name, "persona": 1, "hidden": true, "look": {"coat": f.coat, "height": "tall" if f.build == "heavy" else "medium", "build": f.build, "role": ""}}
		g.setup(f.id, q, f.pos + Vector3.UP * FLOOR, f.face)
		if f.metal:
			for part in g._parts: part[0].material_override = _paint(Color("#c99a96") if f.team == 1 else Color("#96a8c9"), false, 0.85)
		cast.append(g)
		_was.append(f.state)
		var tag := Label3D.new()
		tag.text = f.name
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.font_size = 44
		tag.outline_size = 14
		tag.pixel_size = 0.005
		tag.modulate = TEAM[f.team]
		add_child(tag)
		_tags.append(tag)
		var row: int = arena.fighters.filter(func(o): return o.team == f.team and o.id < f.id).size()
		var x := 18.0 if f.team == 0 else 1280.0 - 238.0
		var name := Label.new()
		name.text = f.name
		name.position = Vector2(x, 14 + row * 34)
		name.add_theme_color_override("font_color", TEAM[f.team])
		name.add_theme_color_override("font_outline_color", Color.BLACK)
		name.add_theme_constant_override("outline_size", 5)
		hud.add_child(name)
		var bars := []
		for i in 3:
			var back := ColorRect.new()
			back.color = Color(0, 0, 0, 0.55)
			back.position = Vector2(x + 80, 17 + row * 34 + i * 7)
			back.size = Vector2(140, 5)
			hud.add_child(back)
			var bar := ColorRect.new()
			bar.color = [Color("#e8473c"), Color("#f2c440"), Color("#57b8ff")][i]
			bar.position = back.position
			bar.size = back.size
			hud.add_child(bar)
			bars.append(bar)
		_bars.append(bars)
	_caption = Label.new()
	_caption.position = Vector2(0, 650)
	_caption.size = Vector2(1280, 40)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 8)
	hud.add_child(_caption)
	var middle := Vector3.ZERO
	for f in arena.fighters: middle += f.pos / arena.fighters.size()
	_focus = middle


func _paint(colour: Color, glow := false, metal := 0.0) -> StandardMaterial3D:
	var p := StandardMaterial3D.new()
	p.albedo_color = colour
	p.metallic = metal
	p.roughness = 0.35 if metal > 0.0 else 0.9
	if glow:
		p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return p


## One frame: the arena moves on by exactly this much, then everything is put where it says.
func tick() -> void:
	arena.tick()
	var dt: float = LiveArena.DT
	for f: Dictionary in arena.fighters: _body(f, cast[f.id], dt)
	_contact()
	_things(dt)
	_tell()
	for one in _show.duplicate():
		one[1] -= dt
		var u: float = 1.0 - one[1] / one[2]
		var node: Node3D = one[0]
		if one[3] == "ring": node.scale = Vector3(1, 0.4, 1) * lerpf(0.3, one[4], 1.0 - pow(1.0 - u, 3.0))
		elif one[3] == "puff":
			node.scale = Vector3.ONE * (0.4 + u)
			node.position += one[4] * dt
		if node is MeshInstance3D: node.material_override.albedo_color.a = 0.8 * (1.0 - u)
		if node is Label3D: node.position.y += dt
		if one[1] <= 0.0:
			node.queue_free()
			_show.erase(one)
	for f: Dictionary in arena.fighters:
		_tags[f.id].position = cast[f.id].pts[Fighter.HEAD] + Vector3.UP * 0.55
		_tags[f.id].modulate.a = 0.4 if f.state == "out" else 1.0
		for i in 3: _bars[f.id][i].size.x = 140.0 * clampf([f.hp, f.stam, f.power][i] / 100.0, 0.0, 1.0)
	_caption_for -= dt
	if _caption_for <= 0.0:
		_caption.text = ""
		_caption_rank = 0
	_camera(dt)


func _body(f: Dictionary, g: Fighter, dt: float) -> void:
	var up: float = FLOOR if f.pos.y < 0.3 else 0.0
	var at: Vector3 = f.pos + Vector3.UP * up
	var loose: bool = f.state in ["launched", "down", "out", "held"]
	if loose:
		var ground: float = arena.floor_under(f.pos) + FLOOR
		if not g.ragdoll:
			var spin: Vector3 = Vector3.UP.cross(f.vel.normalized()) * -(1.0 + f.vel.length() * 0.35)
			g.root = Vector3(at.x, ground, at.z)
			g.let_go(f.vel, spin)
		g.root = Vector3(at.x, ground, at.z)
		var high: float = 0.28 if f.state in ["down", "out"] else 0.9 if f.state == "held" else 0.95
		g.follow(at + Vector3.UP * high, dt)
		g.draw()
		_was[f.id] = f.state
		return
	if g.ragdoll:
		g.root = at
		g.rise()
	g.root = at
	g.heading = f.face
	g.airborne = f.airy or f.pos.y > 0.6
	g.arms_free = f.state == "free"
	var strike := ""
	match f.state:
		"free":
			if g.airborne: g.rest({"lean": 0.55 if f.vel.length() > 6.0 else 0.15, "l": Vector3(0.3, -0.2, 0.1), "r": Vector3(-0.3, -0.2, 0.1)}, 8.0)
			else: g.rest(GUARD, 12.0)
		"guard":
			match f.guard:
				"block": g.rest(GUARD.merged({"l": Vector3(0.1, 0.34, 0.36), "r": Vector3(-0.1, 0.34, 0.36), "lean": 0.16, "drop": 0.14}, true), 30.0)
				"duck": g.rest(GUARD.merged({"drop": 0.52, "lean": 0.34, "nod": 0.12, "wide": 0.3}, true), 30.0)
				"back": g.rest(GUARD.merged({"lean": -0.36, "nod": -0.1, "stance": 0.42}, true), 26.0)
				"side": g.rest(GUARD.merged({"side": 0.34, "drop": 0.2, "wide": 0.34}, true), 26.0)
		"stun": g.rest({"lean": -0.34, "nod": -0.2, "drop": 0.12, "stance": 0.34, "l": Vector3(0.45, -0.1, 0.0), "r": Vector3(-0.45, -0.2, -0.1)}, 30.0)
		"shoot": g.rest({"lean": 0.18, "twist": 0.3, "stance": 0.4, "l": Vector3(0.12, 0.05, 0.62), "r": Vector3(-0.12, 0.05, 0.62)}, 16.0)
		"throw": g.rest({"lean": -0.18, "twist": -0.6, "stance": 0.4, "l": Vector3(0.22, 0.6, -0.1), "r": Vector3(-0.22, 0.6, -0.1)} if arena.t - f.since < 0.45 else {"lean": 0.5, "stance": 0.4, "l": Vector3(0.15, 0.1, 0.7), "r": Vector3(-0.15, 0.1, 0.7)}, 22.0)
		"carry": g.rest({"lean": 0.2, "l": Vector3(0.24, -0.1, 0.55), "r": Vector3(-0.24, -0.1, 0.55)}, 14.0)
		"attack":
			strike = f.move
			var turn: float = {"jab": 0.35, "cross": -0.6, "hook": 0.9, "kick": 0.3, "launcher": -0.7, "dive": -0.3}[f.move]
			g.rest(GUARD.merged({"lean": -0.15 if f.move == "kick" else 0.32, "twist": -turn, "drop": 0.3 if f.move == "launcher" and arena.t - f.since < 0.3 else 0.12, "stance": 0.4}, true), 24.0)
	g.advance(dt)
	if strike != "": _limb(f, g)
	_was[f.id] = f.state


## The fist or foot goes exactly where the arena has it.
func _limb(f: Dictionary, g: Fighter) -> void:
	var tp: Dictionary = arena.tip(f, arena.t) if f.move != "dive" else {}
	var want: Vector3 = f.tip if f.move == "dive" else tp.at
	var m: Dictionary = LiveArena.MOVES[f.move]
	# Drawn back afterwards.
	var after: float = arena.t - f.since - (m.start + m.active) / arena.quick(f)
	var back := clampf(after / maxf(m.rest / arena.quick(f), 0.05), 0.0, 1.0)
	want.y += FLOOR if f.pos.y < 0.3 else 0.0
	var foot: bool = m.limb == "foot"
	var end := Fighter.FT_R if foot else Fighter.HA_L if m.limb == "l" else Fighter.HA_R
	_reach_to(g, end, want.lerp(g.pts[end], back))


## Puts a fist or foot at a point, and takes the body along as far as the limb is too short.
func _reach_to(g: Fighter, end: int, want: Vector3) -> void:
	var foot: bool = end >= Fighter.FT_L
	var i := end - (Fighter.FT_L if foot else Fighter.HA_L)
	var mid := (Fighter.KN_L if foot else Fighter.EL_L) + i
	var root_ := (Fighter.HIP_L if foot else Fighter.SH_L) + i
	var half := 0.38 if foot else 0.31
	var over: float = g.pts[root_].distance_to(want) - half * 1.96
	if over > 0.0:          # the whole body goes into it
		var by: Vector3 = (want - g.pts[root_]).normalized() * over
		for p in 15:
			if foot or p not in [Fighter.HIP_L, Fighter.HIP_R, Fighter.KN_L, Fighter.KN_R, Fighter.FT_L, Fighter.FT_R]: g.pts[p] += by * (1.0 if p != Fighter.PELVIS else 0.6)
	g.pts[end] = want
	g.pts[mid] = Fighter._bend(g.pts[root_], want, half, g.to_world(Vector3(0.2, 0.1, 1) if foot else Vector3(0.7 if i == 0 else -0.7, -0.8, -0.35)))
	g.draw()


## Whatever was counted this instant is drawn touching.
func _contact() -> void:
	for e: Dictionary in arena.events.slice(_seen):
		if e.kind != "hit": continue
		var me: Fighter = cast[e.a]
		if me.ragdoll: continue
		var move: Dictionary = LiveArena.MOVES[e.move]
		var end := Fighter.FT_R if move.limb == "foot" else Fighter.HA_L if move.limb == "l" else Fighter.HA_R
		var touch: Array = cast[e.b].gap_to([e.at + Vector3.UP * FLOOR, e.at + Vector3.UP * FLOOR])
		_reach_to(me, end, touch[1])


func _ball(r: float, colour: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 5
	m.mesh = s
	m.material_override = _paint(colour, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _puffs(at: Vector3, count: int, colour: Color, size: float, speed: float) -> void:
	for i in count:
		var p := _ball(size * (0.6 + 0.8 * randf()), colour)
		p.position = at
		var way := Vector3(randf() - 0.5, randf() * 0.6, randf() - 0.5).normalized() * speed * (0.4 + randf())
		_show.append([p, 0.45, 0.45, "puff", way])


func _ring(at: Vector3, wide: float, colour: Color, lasts := 0.45) -> void:
	var m := MeshInstance3D.new()
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.9
	hoop.outer_radius = 1.0
	hoop.ring_segments = 4
	m.mesh = hoop
	m.material_override = _paint(colour, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = at
	_show.append([m, lasts, lasts, "ring", wide])


func _things(_dt: float) -> void:
	var here := {}
	for s: Dictionary in arena.shots:
		var key := "%d %s %.3f" % [s.by, s.kind, s.pos.y - s.vel.y * s.life]
		key = str(s.get_or_add("tag", "%d/%f" % [s.by, arena.t]))
		here[key] = true
		if not _shot_nodes.has(key):
			var node: Node3D
			if s.kind == "slab":
				node = Loose.shape("slab of paving").instance(self, "Slab")
				node.scale = Vector3.ONE * 1.5
			elif s.kind == "fire":
				node = _ball(0.26, Color("#ffb02e"))
			else:
				node = _ball(0.16, Color("#8fe8ff"))
			_shot_nodes[key] = node
		var n: Node3D = _shot_nodes[key]
		n.position = s.pos + Vector3.UP * FLOOR
		if s.kind == "slab": n.rotation += Vector3(0.3, 0.1, 0.2)
		elif s.kind == "fire": _puffs(n.position, 2, Color("#ff6a1e"), 0.14, 0.8)
		else:
			n.look_at_from_position(n.position, n.position + s.vel, Vector3.UP)
			n.scale = Vector3(1, 1, 6)
	for key in _shot_nodes.keys():
		if not here.has(key):
			_shot_nodes[key].queue_free()
			_shot_nodes.erase(key)
	for f: Dictionary in arena.fighters:
		if f.burn > 0.0 and randf() < 0.5: _puffs(cast[f.id].middle(), 1, Color("#ff7a22"), 0.13, 0.7)


func _say(text: String, rank: int) -> void:
	if _caption_for > 0.6 and rank <= _caption_rank: return
	_caption.text = text
	_caption_for = 1.8
	_caption_rank = rank


func _mark(at: Vector3, text: String, colour: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = colour
	l.outline_size = 14
	l.font_size = 56
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.position = at
	_show.append([l, 0.9, 0.9, "word"])


## Sound, sparks and words for what has just happened.
func _tell() -> void:
	while _seen < arena.events.size():
		var e: Dictionary = arena.events[_seen]
		_seen += 1
		var a: String = arena.fighters[e.a].name
		var b: String = arena.fighters[e.b].name if e.b >= 0 else ""
		var at: Vector3 = e.at + Vector3.UP * FLOOR
		match e.kind:
			"hit":
				var big: bool = e.move in ["launcher", "dive", "kick", "hook"]
				_noise.play("heavy" if e.move in ["launcher", "dive"] else "thud", -1.0 if big else -5.0, randf_range(0.9, 1.15))
				_puffs(at, 5 if big else 3, Color("#fff3d0"), 0.07, 3.0)
				if e.move in ["launcher", "dive"]:
					_ring(at, 1.8, Color("#fff8e0"))
					_shake = maxf(_shake, 0.14)
			"block":
				_noise.play("block", -3.0)
				_puffs(at, 3, Color("#dfe8ff"), 0.05, 2.5)
			"clash":
				_noise.play("clang", -6.0, 0.7)
				_noise.play("heavy", -4.0, 1.2)
				_ring(at, 1.2, Color("#ffffff"), 0.3)
				_mark(at + Vector3.UP * 0.5, "CLASH", Color("#ffffff"))
			"launches": _noise.play("swish", 0.0, 0.7)
			"hits a wall":
				_noise.play("slam")
				_noise.play("crash", -4.0)
				_puffs(at + Vector3.UP, 16, Color("#cdbfae"), 0.2, 3.5)
				_shake = maxf(_shake, 0.2)
				_say("%s hits the wall" % a, 2)
			"slams down":
				_noise.play("thud", 0.0, 0.7)
				_puffs(at, 9, Color("#b9ab98"), 0.18, 2.5)
			"shockwave":
				_noise.play("deep", 2.0)
				_ring(at + Vector3.UP * 0.05, e.far, Color("#e9dcc4"), 0.6)
				_puffs(at, 26, Color("#b9ab98"), 0.24, e.far)
				_shake = maxf(_shake, 0.35)
				_say("%s hits the street like a truck" % a, 4)
			"fires": _noise.play("swish", 2.0, 0.6)
			"blasts": _noise.play("shot", -4.0, 1.7)
			"throws":
				_noise.play("swish", 2.0, 0.5)
				_say("%s tears up the street and throws it at %s" % [a, b], 3)
			"struck":
				_noise.play("heavy", 0.0)
				_puffs(at, 12, {"fire": Color("#ff7a22"), "bolt": Color("#8fe8ff"), "slab": Color("#8d8f94")}[e.by_what], 0.14, 3.5)
				_ring(at, 1.4, Color("#ffffff"), 0.3)
			"smashes":
				_noise.play("crash", -6.0)
				_puffs(at, 8, {"fire": Color("#ff7a22"), "bolt": Color("#8fe8ff"), "slab": Color("#8d8f94")}[e.by_what], 0.12, 2.5)
			"cuts in":
				_mark(at + Vector3.UP * 2.6, "COMBO BROKEN", Color("#ffd75a"))
				_say("%s blasts %s right out of %s's combo" % [a, arena.fighters[e.off].name, b], 5)
			"breaks up": _say("%s breaks %s's combo on %s" % [a, b, arena.fighters[e.off].name], 4)
			"saves": _say("%s goes to help %s" % [a, b], 1)
			"switches": _say("%s turns on %s" % [a, b], 0)
			"too heavy": _mark(at + Vector3.UP * 2.4, "TOO HEAVY", Color("#ffd75a"))
			"lifts": _say("%s grabs %s and takes off" % [a, b], 3)
			"drops": _say("%s lets %s go" % [a, b], 3)
			"goes down":
				_say("%s is down" % a, 6)
				_shake = maxf(_shake, 0.12)


## Close enough to see it. It stays with where most of it is happening; somebody who has been knocked a long way
## off comes back into the picture when they rejoin.
func _camera(dt: float) -> void:
	var live: Array = arena.fighters.filter(func(f): return f.state != "out")
	if live.is_empty(): return
	var best: Dictionary = live[0]
	var most := -INF
	for f in live:
		var score := 0.0
		for o in live: score += maxf(0.0, 12.0 - f.pos.distance_to(o.pos)) * (1.6 if o.state in ["attack", "launched", "carry", "held", "shoot"] else 1.0)
		score -= f.pos.distance_to(_focus) * 0.4
		if score > most:
			most = score
			best = f
	var near: Array = live.filter(func(o): return o.pos.distance_to(best.pos) < 11.0)
	var centre := Vector3.ZERO
	for f in near: centre += f.pos / near.size()
	var spread := 1.5
	for f in near: spread = maxf(spread, f.pos.distance_to(centre))
	_focus = _focus.lerp(centre, 1.0 - exp(-3.0 * dt))
	_reach = lerpf(_reach, clampf(spread * 1.6 + 6.5, 9.0, 21.0), 1.0 - exp(-1.6 * dt))
	_turn += 0.07 * dt
	# Round to where nothing built is in the way, and higher if there is no such side.
	var turn := _turn
	var tilt := 0.5
	var found := false
	for high: float in [0.5, 0.65, 0.85, 1.1]:
		for off: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.7, -1.7, 2.5, -2.5, PI]:
			if _sees(_turn + off, high):
				turn = _turn + off
				tilt = high
				found = true
				break
		if found: break
	_turn = lerp_angle(_turn, turn, 1.0 - exp(-2.0 * dt))
	_tilt = lerpf(_tilt, tilt, 1.0 - exp(-3.0 * dt))
	_shake = maxf(0.0, _shake - dt * 0.9)
	main.cam.look(_focus + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake, _reach, _turn, _tilt)


func _sees(turn: float, tilt: float) -> bool:
	var at := _focus + Vector3.UP * 1.2
	var from := at + Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt)) * _reach
	for i in range(1, 17):
		var p := at.lerp(from, i / 16.0)
		if arena.wall(p.x, p.z) > p.y - 0.4: return false
	return true
