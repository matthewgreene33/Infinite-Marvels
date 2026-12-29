class_name LiveFight
extends Node3D
## Draws a LiveArena as it happens. Every body, fist, foot and bolt is put where the arena has it at that instant,
## so nothing here decides anything or acts anything out ahead of time.

const FLOOR := 0.17
const GUARD := {"lean": 0.1, "drop": 0.1, "stance": 0.3, "wide": 0.22, "l": Vector3(0.16, 0.14, 0.42), "r": Vector3(-0.15, 0.1, 0.28)}
const PUNCHES := {"jab": ["Punch_Jab", 0.23], "cross": ["Punch_Cross", 0.3]}       # recorded move, and when in it the fist is out
# Where a fist or foot draws back to before it goes, from where it starts: out to its own side, up, forward.
const WIND := {"jab": Vector3(0.05, 0.0, -0.2), "cross": Vector3(0.22, 0.12, -0.45), "hook": Vector3(0.6, 0.08, -0.3), "launcher": Vector3(0.18, -0.8, -0.3),
	"claw": Vector3(0.4, 0.6, -0.35), "kick": Vector3(0.0, 0.25, -0.35), "stomp": Vector3(0.0, 1.15, 0.2)}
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
var _tilt := 0.8
var _shake := 0.0
var _pivot: Array = []         # what each body is scaled about, when its owner is bigger than life
var _extra := {}               # id -> the dragon's horns, wings and tail
var _lying := {}               # quill id -> the spike standing in the street
var _coils: Array = []        # the loops of a rubber arm round whoever it has hold of
var _quills := {}              # id -> [[node, point, offset direction]]
var _cars := {}                # the arena's car -> [its node in the city, how many bends it has been drawn with]
var _people := {}              # resident -> the jointed body standing in for them
var _trail: Array = []
var _inside: Array = []
var _open_for := {}          # place -> until when it stays cut away
var _ghost_at := {}
var _left_at := {}           # id -> where the last afterimage was left
var _rings: Array = []       # a ring in the team's colour under each fighter's feet
var _thin := {}              # id -> how far a big body is thinned out so as not to hide the others
var _told := {}              # a kind of caption and who it was about -> when it was last shown


var stepper: Callable        # in the city, whoever keeps the clock. It says whether there was another step to take.
var drives := true           # whether this moves the camera
var held := false            # this frame the picture is held still, so the clock has not moved
var _freeze := 0             # frames to hold after a heavy blow lands
var _slow := 0               # frames of half speed, when somebody is put down
var _punch := 0.0            # the camera lunging in at a heavy blow
var _doing := {}             # id -> [state, since] already given its recorded move
var _hud: CanvasLayer
var _top := 0
var _doubled: Array = []     # the city's own figures of these people, hidden while this is on


func _stand_in(person: int) -> void:
	var figure: Figure = main.city.figure_of(person)
	if figure:
		figure.doubled = true
		_doubled.append(person)


## A figure, a name over it and bars in the corner for one of the fighters.
func _cast(f: Dictionary) -> void:
	var g := Fighter.new()
	add_child(g)
	var q := {"name": f.name, "persona": 1, "hidden": true, "look": {"coat": f.coat, "height": "tall" if f.build == "heavy" else "medium", "build": f.build, "role": ""}}
	var figure: Figure = main.city.figure_of(f.person) if f.has("person") else null
	if figure:          # they look like themselves
		q = figure.seen
		_stand_in(f.person)
	g.setup(f.id, q, f.pos + Vector3.UP * FLOOR, f.face)
	if f.metal:
		for part in g._parts: part[0].material_override = _paint(Color("#c99a96") if f.team == 1 else Color("#96a8c9"), false, 0.85)
	g.hold(f.tool)
	cast.append(g)
	_was.append(f.state)
	_pivot.append(g.root)
	_trail.append(Vector3.INF)
	if f.dragon: _make_dragon(f, g)
	if f.spikes > 0.0: _make_quills(f.id)
	var tag := Label3D.new()
	tag.text = f.name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 48
	tag.outline_size = 16
	tag.fixed_size = true          # the same size on screen however far off
	tag.pixel_size = 0.00065
	tag.modulate = TEAM[f.team]
	add_child(tag)
	_tags.append(tag)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5 * f.size
	torus.outer_radius = 0.64 * f.size
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	ring.scale.y = 0.15
	ring.material_override = _paint(Color(TEAM[f.team], 0.75), true)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_rings.append(ring)
	var row: int = arena.fighters.filter(func(o): return o.team == f.team and o.id < f.id).size()
	var x := 18.0 if f.team == 0 else get_viewport().get_visible_rect().size.x - 338.0
	var plate := ColorRect.new()
	plate.color = Color(0.04, 0.05, 0.08, 0.6)
	plate.position = Vector2(x - 8, _top + 10 + row * 48)
	plate.size = Vector2(336, 40)
	_hud.add_child(plate)
	var name := Label.new()
	name.text = f.name
	name.position = Vector2(x, _top + 12 + row * 48)
	name.add_theme_font_size_override("font_size", 21)
	name.add_theme_color_override("font_color", TEAM[f.team])
	name.add_theme_color_override("font_outline_color", Color.BLACK)
	name.add_theme_constant_override("outline_size", 5)
	_hud.add_child(name)
	var bars := []
	for i in 3:
		var back := ColorRect.new()
		back.color = Color(0, 0, 0, 0.55)
		back.position = Vector2(x + 110, _top + 15 + row * 48 + [0, 14, 24][i])
		back.size = Vector2(210, [11, 7, 7][i])
		_hud.add_child(back)
		var bar := ColorRect.new()
		bar.color = [Color("#e8473c"), Color("#f2c440"), Color("#57b8ff")][i]
		bar.position = back.position
		bar.size = back.size
		_hud.add_child(bar)
		bars.append(bar)
	_bars.append(bars)


func begin(view: Node3D, fight) -> void:
	main = view
	arena = fight
	add_child(_noise)
	if AudioServer.get_bus_effect_count(0) == 0:
		var limit := AudioEffectHardLimiter.new()          # however much happens at once, it never distorts
		limit.ceiling_db = -3.0
		AudioServer.add_bus_effect(0, limit)
	var hud := CanvasLayer.new()
	add_child(hud)
	var top := 40 if stepper.is_valid() else 0          # the city's clock sits in the corner
	_hud = hud
	_top = top
	for f: Dictionary in arena.fighters: _cast(f)
	_caption = Label.new()
	_caption.position = Vector2(0, 92)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 32)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 8)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.04, 0.05, 0.08, 0.72)
	plate.set_corner_radius_all(8)
	plate.content_margin_left = 18
	plate.content_margin_right = 18
	_caption.add_theme_stylebox_override("normal", plate)
	hud.add_child(_caption)
	var middle := Vector3.ZERO
	for f in arena.fighters: middle += f.pos / arena.fighters.size()
	_focus = middle
	for c: Dictionary in arena.cars:
		var node: Car = main.city.car_of(c.car)
		if node == null: continue
		node.held = true
		_cars[c.id] = [node, node.bends.size()]
	var seen := {}
	for q in main.live.snapshot().get("people", []): seen[int(q.id)] = q
	welcome(arena.folk.map(func(p): return p.id))
	_others()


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
	held = _freeze > 0 or _slow > 0 and _slow % 2 == 0
	_slow = maxi(_slow - 1, 0)
	if held:          # a beat on the blow that lands: nothing moves but the sparks and the camera
		_freeze = maxi(_freeze - 1, 0)
		_age(LiveArena.DT * 0.3)
		if drives: _camera(LiveArena.DT)
		return
	if not stepper.is_valid(): arena.tick()
	elif not stepper.call(): return
	var dt: float = LiveArena.DT
	while cast.size() < arena.fighters.size(): _cast(arena.fighters[cast.size()])          # somebody has joined in
	for f: Dictionary in arena.fighters:
		if f.gun: cast[f.id].hold("pistol" if f.state == "shoot" else f.tool)
		_body(f, cast[f.id], dt)
	_contact()
	for f: Dictionary in arena.fighters: _grow(f, cast[f.id])
	_thin_out(dt)
	for f: Dictionary in arena.fighters:
		_rings[f.id].visible = f.state != "out"
		_rings[f.id].position = Vector3(f.pos.x, FLOOR + 0.04, f.pos.z)
	_look_in()
	_others()
	_things(dt)
	_tell()
	_age(dt)
	for f: Dictionary in arena.fighters:          # somebody sent flying draws a line through the air
		var at: Vector3 = f.pos + Vector3.UP * (FLOOR + 0.9 * f.size)
		if f.state == "launched" and f.vel.length() > 8.0:
			for i in 2: _streak(at + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.9, at - f.vel * 0.07 + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.9, Color("#ffffff"))
			if f.pos.y < 0.25: _puffs(f.pos + Vector3.UP * FLOOR, 1, Color("#cfc4b0"), 0.2, 0.8)
	for f: Dictionary in arena.fighters:
		_tags[f.id].position = drawn(f.id, cast[f.id].pts[Fighter.HEAD]) + Vector3.UP * 0.55 * sqrt(f.size)
		_tags[f.id].modulate.a = 0.4 if f.state == "out" else 1.0
		for i in 3: _bars[f.id][i].size.x = 210.0 * clampf([f.hp, f.stam, f.power][i] / 100.0, 0.0, 1.0)
	_caption_for -= dt
	_caption.visible = _caption.text != "" and _caption_for > 0.0
	if _caption_for <= 0.0:
		_caption.text = ""
		_caption_rank = 0
	if drives: _camera(dt)
	_unstack()


func _age(dt: float) -> void:
	for one in _show.duplicate():
		one[1] -= dt
		var u: float = 1.0 - one[1] / one[2]
		var node: Node3D = one[0]
		if one[3] == "flash": node.scale = Vector3.ONE * lerpf(0.4, one[4], 1.0 - pow(1.0 - u, 3.0))
		elif one[3] == "wall": node.scale = Vector3.ONE * lerpf(0.3, one[4], 1.0 - pow(1.0 - u, 2.0))
		elif one[3] == "chunk":
			one[4].y -= 14.0 * dt
			node.position += one[4] * dt
			node.position.y = maxf(node.position.y, 0.15)
			if node.position.y > 0.16: node.rotation += Vector3(7, 5, 3) * dt
		elif one[3] == "ring": node.scale = Vector3(1, 0.4, 1) * lerpf(0.3, one[4], 1.0 - pow(1.0 - u, 3.0))
		elif one[3] == "puff":
			node.scale = Vector3.ONE * (0.4 + u)
			node.position += one[4] * dt
		if node is MeshInstance3D and one[3] != "chunk": node.material_override.albedo_color.a = (0.22 if one[3] == "ghost" else 0.5 if one[3] in ["flash", "fade"] else 0.8) * (1.0 - u)
		if node is Label3D: node.position.y += dt
		if one[1] <= 0.0:
			node.queue_free()
			_show.erase(one)


## A blow that is felt: the picture stops on it for a moment, the camera lunges and a star of light marks the spot.
func _impact(at: Vector3, weight: float, colour := Color("#fff6d8")) -> void:
	_freeze = maxi(_freeze, int(1.0 + weight * 3.0))
	_punch = maxf(_punch, minf(weight, 1.0))
	_shake = maxf(_shake, 0.1 + 0.22 * weight)
	_star(at + Vector3.UP * 0.2, 0.7 + weight * 1.1, colour)


func _star(at: Vector3, size: float, colour: Color) -> void:
	var star := Node3D.new()
	add_child(star)
	var eye: Camera3D = main.get_viewport().get_camera_3d()
	star.global_transform = Transform3D(Basis.looking_at((at - eye.global_position).normalized(), Vector3.UP), at)
	for i in 9:
		var turn := TAU * i / 9.0 + randf() * 0.5
		var long := randf_range(0.5, 1.0)
		var ray := _box(Vector3(long, 0.07, 0.02), colour, true, star)
		ray.position = Vector3(cos(turn), sin(turn), 0) * (0.35 + long * 0.5)
		ray.rotation.z = turn
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.scale = Vector3.ONE * 0.4
	_show.append([star, 0.16, 0.16, "flash", size])
	var core := _ball(0.22 * size, Color("#ffffff"))
	core.position = at
	_show.append([core, 0.09, 0.09, "flash", 1.5])


func _body(f: Dictionary, g: Fighter, dt: float) -> void:
	var up: float = FLOOR if f.pos.y < 0.3 else 0.0
	var at: Vector3 = f.pos + Vector3.UP * up
	var loose: bool = f.state in ["launched", "down", "out", "held", "pinned"]
	if loose:
		var ground: float = arena.floor_under(f.pos) + FLOOR
		if not g.ragdoll:
			var spin: Vector3 = Vector3.UP.cross(f.vel.normalized()) * -(1.0 + f.vel.length() * 0.35)
			g.root = Vector3(at.x, ground, at.z)
			g.let_go(f.vel / f.size, spin)
		g.root = Vector3(at.x, ground, at.z)
		var high: float = 0.28 if f.state in ["down", "out", "pinned"] else 0.9 if f.state == "held" else 0.95
		g.follow(at + Vector3.UP * high, dt)
		g.draw()
		if f.stretch > 0.0 and f.state == "launched": _warp(g, f.vel, 1.0 + minf(f.vel.length() * 0.065, 1.2))          # hit hard, they draw out like dough
		_pivot[f.id] = at + Vector3.UP * (0.0 if f.state in ["down", "out", "pinned"] else high)
		_was[f.id] = f.state
		return
	if g.ragdoll:
		g.root = at
		g.rise()
	g.root = at
	_pivot[f.id] = at
	g.heading = f.face
	g.airborne = f.airy or f.pos.y > 0.6
	g.arms_free = f.state == "free"
	var strike := ""
	match f.state:
		"free":
			_on_their_toes(f, g)
			if g.airborne: g.rest({"lean": 0.55 if f.vel.length() > 6.0 else 0.15, "l": Vector3(0.3, -0.2, 0.1), "r": Vector3(-0.3, -0.2, 0.1)}, 8.0)
			else: g.rest(GUARD.merged({"drop": 0.1 + 0.035 * sin(arena.t * 5.0 / f.size + f.id * 2.1), "side": 0.05 * sin(arena.t * 2.6 / f.size + f.id)}, true), 12.0)
		"guard":
			match f.guard:
				"block": g.rest(GUARD.merged({"l": Vector3(0.1, 0.34, 0.36), "r": Vector3(-0.1, 0.34, 0.36), "lean": 0.16, "drop": 0.14}, true), 30.0)
				"duck": g.rest(GUARD.merged({"drop": 0.52, "lean": 0.34, "nod": 0.12, "wide": 0.3}, true), 30.0)
				"back": g.rest(GUARD.merged({"lean": -0.36, "nod": -0.1, "stance": 0.42}, true), 26.0)
				"side": g.rest(GUARD.merged({"side": 0.34, "drop": 0.2, "wide": 0.34}, true), 26.0)
		"wrap": g.rest({"lean": -0.25 if arena.t - f.since > 0.45 else 0.3, "drop": 0.2, "stance": 0.5, "wide": 0.3}, 14.0)
		"skid": g.rest({"drop": 0.5, "lean": 0.8, "nod": 0.1, "wide": 0.4, "l": Vector3(0.2, -0.3, 0.55), "r": Vector3(-0.2, -0.3, 0.55)}, 14.0)
		"pin":          # knees down, one fist after the other
			var left: bool = f.blows % 2 == 0
			g.rest({"drop": 0.5, "lean": 0.75, "nod": 0.2, "wide": 0.36, "l": Vector3(0.14, -0.35, 0.55) if left else Vector3(0.3, 0.45, 0.0), "r": Vector3(-0.3, 0.45, 0.0) if left else Vector3(-0.14, -0.35, 0.55)}, 40.0)
		"stun": g.rest({"lean": -0.34, "nod": -0.2, "drop": 0.12, "stance": 0.34, "l": Vector3(0.45, -0.1, 0.0), "r": Vector3(-0.45, -0.2, -0.1)}, 30.0)
		"shoot": g.rest({"lean": 0.18, "twist": 0.3, "stance": 0.4, "l": Vector3(0.12, 0.05, 0.62), "r": Vector3(-0.12, 0.05, 0.62)}, 16.0)
		"throw": g.rest({"lean": -0.18, "twist": -0.6, "stance": 0.4, "l": Vector3(0.22, 0.6, -0.1), "r": Vector3(-0.22, 0.6, -0.1)} if arena.t - f.since < 0.45 else {"lean": 0.5, "stance": 0.4, "l": Vector3(0.15, 0.1, 0.7), "r": Vector3(-0.15, 0.1, 0.7)}, 22.0)
		"hoist": g.rest({"lean": -0.1 if arena.t - f.since > 0.4 else 0.55, "drop": 0.1 if arena.t - f.since > 0.4 else 0.45, "stance": 0.4, "l": Vector3(0.3, 0.62, 0.15), "r": Vector3(-0.3, 0.62, 0.15)}, 16.0)
		"carry": g.rest({"lean": 0.2, "l": Vector3(0.24, -0.1, 0.55), "r": Vector3(-0.24, -0.1, 0.55)}, 14.0)
		"attack":
			strike = f.move
			var turn: float = {"jab": 0.35, "cross": -0.6, "hook": 0.9, "kick": 0.3, "launcher": -0.7, "dive": -0.3, "lash": 0.3, "yank": 0.4, "lashkick": 0.2, "sling": 0.0, "haymaker": -1.0, "claw": -0.8, "tail": 1.6, "stomp": 0.1, "clap": 0.0}[f.move]
			var winding: bool = arena.t - f.since < LiveArena.MOVES[f.move].start / arena.quick(f)
			var want := {"lean": -0.15 if f.move == "kick" else 0.32, "twist": -turn, "drop": 0.12, "stance": 0.4}
			if winding: want.twist = turn * 0.6          # the shoulders go back before they come through
			match f.move:
				"launcher": want.merge({"drop": 0.5, "lean": 0.5} if winding else {"drop": 0.0, "lean": -0.22, "nod": -0.15}, true)          # down, and up through them
				"stomp": want.merge({"lean": -0.22, "drop": 0.0, "l": Vector3(0.55, 0.5, 0.05), "r": Vector3(-0.55, 0.5, 0.05)} if winding else {"lean": 0.55, "drop": 0.42, "wide": 0.42, "l": Vector3(0.45, -0.15, 0.25), "r": Vector3(-0.45, -0.15, 0.25)}, true)
			g.rest(GUARD.merged(want, true), 24.0)
	_act_out(f, g)
	g.advance(dt)
	if f.state == "shoot" and not f.gun and not f.dragon: _charge(f, g)
	if strike == "clap":          # arms wide, then together
		var apart: float = 0.8 if arena.t - f.since < LiveArena.MOVES.clap.start / arena.quick(f) else 0.05
		g.rest({"lean": -0.1 if apart > 0.5 else 0.35, "stance": 0.45, "wide": 0.28, "l": Vector3(apart, 0.12, 0.25 if apart > 0.5 else 0.6), "r": Vector3(-apart, 0.12, 0.25 if apart > 0.5 else 0.6)}, 30.0)
	if strike != "" and strike not in ["tail", "clap", "sling"]: _limb(f, g)
	_was[f.id] = f.state


## Recorded moves over the poses: the wind-up of a blast, a head snapping back, a real kick, getting up again.
func _act_out(f: Dictionary, g: Fighter) -> void:
	g.tired = clampf(1.0 - f.stam / 40.0, 0.0, 1.0)
	var now := [f.state, f.since]
	var was: Array = _doing.get(f.id, ["", 0.0])
	if now == was: return
	_doing[f.id] = now
	match f.state:
		"attack":
			if f.move in ["kick", "lashkick"] and f.stretch <= 0.0:          # the leg is half way round when it lands
				g.play("Kick_Roundhouse", 0.2, 0.45 * arena.quick(f) / float(LiveArena.MOVES[f.move].start), true)
			elif PUNCHES.has(f.move) and f.stretch <= 0.0 and f.tool == "":          # the whole arm and shoulders behind it
				var clip: Array = PUNCHES[f.move]
				var takes: float = LiveArena.MOVES[f.move].start / arena.quick(f)
				g.play(clip[0], clip[1] * 0.3, clip[1] * 0.7 / takes)
			else: g.let_pose()
		"guard":
			if f.guard == "back": g.play("Dodge_Back", 0.15, 1.8)
			elif f.guard == "side": g.play("Dodge_Left" if f.id % 2 else "Dodge_Right", 0.1, 1.8)
			else: g.let_pose()
		"shoot":
			if f.gun: g.play("Pistol_Shoot", 0.0, 1.0)
			elif f.blast > 0.0: g.play("Two_Hand_Blast", 0.0, 0.8)
			else: g.play("Spell_Simple_Shoot", 0.0, 1.0)
		"throw": g.play("Overhand_Throw", 0.25, 2.0)
		"stun": g.play("Hit_Head" if int(f.since * 30.0) % 2 else "Hit_Chest", 0.0, 1.0)
		"free":
			if was[0] == "down": g.play("Get_Up", 0.5, 2.2, true)
			else: g.let_pose()
		_: g.let_pose()


## Nobody waits like a post: whoever is free and not going anywhere keeps their fists moving.
func _on_their_toes(f: Dictionary, g: Fighter) -> void:
	var still: bool = not g.airborne and f.vel.length() < 1.6 and f.tool == "" and not f.dragon
	if still and arena.over >= 0.0:          # it is over, and this side is the one left standing
		if g.clip != "Victory": g.play("Victory", 0.3, 1.0, true)
		return
	if still and (g.clip != "Get_Up" or g._clip_goal == 0.0):
		if g.clip != "Fight_Idle_Loop" or g._clip_goal == 0.0: g.play("Fight_Idle_Loop", fposmod(f.id * 0.47, 1.6), 1.2 / f.size)
	elif not still and g.clip == "Fight_Idle_Loop": g.let_pose()


## Power gathering in their hands before it goes, so that it can be seen coming.
func _charge(f: Dictionary, g: Fighter) -> void:
	var at: Vector3 = drawn(f.id, (g.pts[Fighter.HA_L] + g.pts[Fighter.HA_R]) * 0.5)
	var colour := Color("#8fe8ff") if f.blast > 0.0 else Color("#ff9a2a") if f.fire > 0.0 else Color("#f2ead0")
	var grown: float = clampf((arena.t - f.since) / 0.45, 0.1, 1.0)
	var orb := _ball(0.08 + 0.2 * grown, Color(colour, 0.9))
	orb.position = at
	_show.append([orb, 0.05, 0.05, "flash", 1.1])
	for i in 3:
		var from := at + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized() * randf_range(0.6, 1.3)
		_streak(from, from.lerp(at, 0.45), colour)


## The fist or foot goes exactly where the arena has it.
func _limb(f: Dictionary, g: Fighter) -> void:
	var tp: Dictionary = arena.tip(f, arena.t) if f.move != "dive" else {}
	var want: Vector3 = f.tip if f.move == "dive" else tp.at
	var m: Dictionary = LiveArena.MOVES[f.move]
	# Drawn back afterwards.
	var after: float = arena.t - f.since - (m.start + m.active) / arena.quick(f)
	var back := clampf(after / maxf(m.rest / arena.quick(f), 0.05), 0.0, 1.0)
	want.y += FLOOR if f.pos.y < 0.3 else 0.0
	# Nothing can be hit before the blow starts, so it is free to be drawn well back first. It is true again by the time it arrives.
	if WIND.has(f.move):
		var coil: float = (arena.t - f.since) / (m.start / arena.quick(f))
		var held_back: float = sin(minf(coil * 1.3, 1.0) * PI * 0.5) if coil < 1.0 else pow(1.0 - tp.u, 3.0)
		var w: Vector3 = WIND[f.move]
		if m.limb == "r": w.x = -w.x
		want += Basis(Vector3.UP, f.face) * w * f.size * held_back
	var foot: bool = m.limb == "foot"
	var end := Fighter.FT_R if foot else Fighter.HA_L if m.limb == "l" else Fighter.HA_R
	if f.move == "haymaker" and arena.t - f.since < m.start / arena.quick(f):          # the arm goes back, and back
		var u: float = (arena.t - f.since) / (m.start / arena.quick(f))
		var far: float = 0.4 + 3.2 * sin(u * PI * 0.5)
		_stretch_to(g, end, g.pts[Fighter.SH_R] - g.to_world(Vector3(0.2, -0.12, 1.0)) * far)
		_draw_long(g)
		_big_fist(g, 1.0 + u * 1.4)
		return
	if f.stretch > 0.0:
		_stretch_to(g, end, unscaled(f.id, want).lerp(g.pts[end], back))
		_draw_long(g)
		if f.move == "haymaker": _big_fist(g, 2.4 - back * 1.4)
		return
	_reach_to(g, end, unscaled(f.id, want).lerp(g.pts[end], back))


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


## A point of a body as it is posed -> where it is on screen, for those bigger than life, and back again.
func drawn(id: int, p: Vector3) -> Vector3: return _pivot[id] + (p - _pivot[id]) * arena.fighters[id].size
func unscaled(id: int, p: Vector3) -> Vector3: return _pivot[id] + (p - _pivot[id]) / arena.fighters[id].size


func _end(move: String) -> int:
	var limb: String = LiveArena.MOVES[move].limb
	return Fighter.FT_R if limb == "foot" else Fighter.HA_L if limb == "l" else Fighter.HA_R


## Where on the one who was hit the blow is drawn landing.
func _surface(e: Dictionary) -> Vector3:
	var q: Vector3 = unscaled(e.b, e.at + Vector3.UP * FLOOR)
	return drawn(e.b, cast[e.b].gap_to([q, q])[1])


## How far the drawn fist is from the drawn body, for the check.
func gap(e: Dictionary) -> float:
	if e.move == "tail" or cast[e.a].ragdoll: return 0.0
	return drawn(e.a, cast[e.a].pts[_end(e.move)]).distance_to(_surface(e))


## Whatever was counted this instant is drawn touching.
func _contact() -> void:
	for e: Dictionary in arena.events.slice(_seen):
		if e.kind != "hit" or e.move == "tail" or cast[e.a].ragdoll: continue
		if arena.fighters[e.a].stretch > 0.0:
			if e.move != "sling":
				_stretch_to(cast[e.a], _end(e.move), unscaled(e.a, _surface(e)))
				_draw_long(cast[e.a])
		else: _reach_to(cast[e.a], _end(e.move), unscaled(e.a, _surface(e)))


func _grow(f: Dictionary, g: Fighter) -> void:
	if f.size != 1.0:
		g.draw()
		var k: float = f.size
		var by := Transform3D(Basis.from_scale(Vector3.ONE * k), _pivot[f.id] * (1.0 - k))
		for part in g._parts: part[0].global_transform = by * part[0].global_transform
	if f.dragon: _pose_dragon(f, g)
	if _quills.has(f.id): _pose_quills(f, g)
	if f.stretch > 0.0: _rubber(f, g)
	if f.speed >= 60.0:
		var now: Vector3 = drawn(f.id, g.pts[Fighter.CHEST])
		var was: Vector3 = _trail[f.id]
		if was != Vector3.INF and was.distance_to(now) > 0.16 and was.distance_to(now) < 3.0:
			for h in [0.25, -0.35]: _streak(was + Vector3.UP * h, now + Vector3.UP * h, Color("#7fd8ff"))
		_trail[f.id] = now
		# Where they just were, well behind them, so that the body itself stays clear to see.
		var last: Vector3 = _left_at.get(f.id, Vector3.INF)
		if f.vel.length() > 9.0 and arena.t - _ghost_at.get(f.id, -1.0) > 0.12 and (last == Vector3.INF or last.distance_to(now) > 1.3):
			_ghost_at[f.id] = arena.t
			_left_at[f.id] = now
			g.draw()
			for part in g._parts:
				var copy := MeshInstance3D.new()
				copy.mesh = part[0].mesh
				copy.material_override = _paint(Color("#3fb8ff"), true)
				copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(copy)
				copy.global_transform = part[0].global_transform
				_show.append([copy, 0.18, 0.18, "ghost"])


func _streak(a: Vector3, b: Vector3, colour: Color) -> void:
	var m := _box(Vector3(0.09, 0.22, a.distance_to(b)), colour, true)
	m.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
	_show.append([m, 0.22, 0.22, "fade"])


func _box(size: Vector3, colour: Color, glow := false, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = _paint(colour, glow)
	if glow: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(m)
	return m


## Green scales, a long head with horns, wings folded on the back and a tail that does half the fighting.
func _make_dragon(f: Dictionary, g: Fighter) -> void:
	var hide := Color("#3f7d4a")
	for part in g._parts: part[0].material_override = _paint(hide.darkened(0.25) if part[3] in ["hand", "foot"] else hide)
	var head := Node3D.new()
	add_child(head)
	_box(Vector3(0.3, 0.2, 0.36), hide, false, head).position = Vector3(0, -0.04, 0.34)
	_box(Vector3(0.24, 0.06, 0.3), Color("#e8b04a"), false, head).position = Vector3(0, -0.17, 0.32)
	for side in [-1.0, 1.0]:
		var horn := _box(Vector3(0.08, 0.34, 0.08), Color("#e9e0c8"), false, head)
		horn.position = Vector3(side * 0.17, 0.34, -0.12)
		horn.rotation = Vector3(-0.6, 0, -side * 0.3)
		_box(Vector3(0.08, 0.06, 0.04), Color("#ffd23c"), true, head).position = Vector3(side * 0.11, 0.08, 0.23)
	var back := Node3D.new()
	add_child(back)
	for side in [-1.0, 1.0]:
		var wing := _box(Vector3(0.62, 0.78, 0.05), Color("#a8532f"), false, back)
		wing.position = Vector3(side * 0.42, 0.18, -0.34)
		wing.rotation = Vector3(0.15, side * 0.7, -side * 0.45)
		var bone := _box(Vector3(0.07, 1.05, 0.07), hide.darkened(0.3), false, back)
		bone.position = Vector3(side * 0.68, 0.4, -0.45)
		bone.rotation = Vector3(0, 0, -side * 0.55)
	var tail := []
	for i in 9:
		var seg := _box(Vector3(0.26 - i * 0.022, 0.24 - i * 0.02, 1.0), hide.darkened(0.04 * (i % 2)))
		tail.append(seg)
	_extra[f.id] = {"head": head, "back": back, "tail": tail, "tip": Vector3.INF}


func _pose_dragon(f: Dictionary, g: Fighter) -> void:
	var x: Dictionary = _extra[f.id]
	for part in g._parts:
		if part[3] == "head": x.head.global_transform = part[0].global_transform
		if part[3] == "torso": x.back.global_transform = part[0].global_transform
	var from: Vector3 = drawn(f.id, g.pts[Fighter.PELVIS])
	var rest: Vector3 = from - arena.ahead(f) * 2.2 + Vector3(sin(arena.t * 2.4) * 0.6, 0, 0)
	rest.y = FLOOR + 0.2 + f.pos.y
	var swinging: bool = f.state == "attack" and f.move == "tail" and arena.t - f.since > 0.12
	var want: Vector3 = f.tip + Vector3.UP * FLOOR if swinging else rest
	if x.tip == Vector3.INF or swinging: x.tip = want
	else: x.tip = x.tip.lerp(want, 0.3)
	var bend: Vector3 = (from + x.tip) * 0.5 + Vector3.DOWN * 0.5
	var was := from
	for i in x.tail.size():
		var u: float = (i + 1.0) / x.tail.size()
		var p: Vector3 = from.lerp(bend, u).lerp(bend.lerp(x.tip, u), u)
		p.y = maxf(p.y, 0.3)
		var seg: MeshInstance3D = x.tail[i]
		if was.distance_to(p) > 0.02:
			seg.look_at_from_position((was + p) * 0.5, p, Vector3.UP)
			seg.scale = Vector3(f.size, f.size, was.distance_to(p) * 1.15)
		was = p
	if swinging: _streak(x.tail[-2].position, x.tip, Color("#d8ffd0"))


## Cars go where the arena has them and residents do what it says they are doing.
func _others() -> void:
	for c: Dictionary in arena.cars:
		if not _cars.has(c.id): continue
		var node: Car = _cars[c.id][0]
		node.held = true
		node.place(c.pos, Quaternion(Vector3.UP, c.yaw) * Quaternion(Vector3.RIGHT, c.roll))
		if c.bends.size() != _cars[c.id][1]:
			_cars[c.id][1] = c.bends.size()
			node._dents = c.dents
			node.bend_to(c.bends.duplicate())
	for c: Dictionary in arena.cars:
		if c.get("blown", false) and randf() < 0.12: _puffs(c.pos + Vector3.UP * 0.7, 1, Color("#44444c") if randf() < 0.7 else Color("#ff7a1e"), 0.22, 0.5)
	for p: Dictionary in arena.folk:
		if not _people.has(p.id): continue
		var g: Fighter = _people[p.id]
		var shown: Figure = main.city.figure_of(p.id)
		if shown:
			shown.doubled = true          # the city stops drawing their old self where they were standing
			if p.id not in _doubled: _doubled.append(p.id)
			shown.visible = false
		var at: Vector3 = p.pos + Vector3.UP * FLOOR
		if p.state == "hurt":
			if not g.ragdoll:
				g.root = Vector3(at.x, FLOOR, at.z)
				g.let_go(p.vel, Vector3(randf() - 0.5, 0, randf() - 0.5) * 8.0)
			g.root = Vector3(at.x, FLOOR, at.z)
			g.follow(at + Vector3.UP * (0.28 if arena.t - p.since > 0.8 else 0.8), LiveArena.DT)
			g.draw()
			continue
		g.root = at
		if p.state != "watch": g.heading = p.face
		else: g.heading = lerp_angle(g.heading, p.face, 0.2)
		if p.state == "cower": g.rest({"drop": 0.45, "lean": 0.35, "nod": 0.15, "l": Vector3(0.16, 0.35, 0.3), "r": Vector3(-0.16, 0.35, 0.3)}, 10.0)
		elif p.state == "run": g.rest({"lean": 0.3, "nod": -0.05}, 10.0)
		else: g.rest({"lean": -0.05, "l": Vector3(0.3, -0.35, 0.1), "r": Vector3(-0.3, -0.35, 0.1)}, 6.0)
		g.advance(LiveArena.DT)
		g.draw()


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
			elif s.kind == "spike":
				node = _cone(0.07, 0.75, Color("#f2ead0"))
			elif s.kind == "breath":
				node = _ball(0.22, Color("#ffc23a") if randf() < 0.5 else Color("#ff7a1e"))
			elif s.kind == "bullet":
				node = _ball(0.07, Color("#fff2b0"))
			else:
				node = _ball(0.3, Color("#e8fdff"))
				var halo := _ball(0.52, Color(0.35, 0.85, 1.0, 0.45))
				halo.reparent(node, false)
				_noise.play("deep", -6.0, 1.9)
			_shot_nodes[key] = node
		var n: Node3D = _shot_nodes[key]
		n.position = s.pos + Vector3.UP * FLOOR
		if s.kind == "slab": n.rotation += Vector3(0.3, 0.1, 0.2)
		elif s.kind == "spike": _point(n, n.position, s.vel.normalized())
		elif s.kind == "fire": _puffs(n.position, 2, Color("#ff6a1e"), 0.14, 0.8)
		elif s.kind == "breath":
			n.scale = Vector3.ONE * (0.8 + (0.7 - s.life) * 2.6)
			if randf() < 0.4: _puffs(n.position, 1, Color("#ff5a14"), 0.2, 0.6)
		elif s.kind == "bullet":
			n.look_at_from_position(n.position, n.position + s.vel, Vector3.UP)
			n.scale = Vector3(1, 1, 6)
		else:          # a blast: a bright head, rings of shoved air behind it and a long tail
			n.look_at_from_position(n.position, n.position + s.vel, Vector3.UP)
			n.scale = Vector3(1, 1, 2.2)
			_wall_of_air(n.position, s.vel.normalized(), 0.75, 0.18)
			for i in 3: _streak(n.position + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.6, n.position - s.vel.normalized() * randf_range(1.0, 2.6), Color("#aef2ff"))
	for key in _shot_nodes.keys():
		if not here.has(key):
			_shot_nodes[key].queue_free()
			_shot_nodes.erase(key)
	if not arena.fighters.any(func(f): return f.state == "wrap"):
		for m: MeshInstance3D in _coils: m.visible = false
	for f: Dictionary in arena.fighters:
		if f.burn > 0.0 and randf() < 0.5: _puffs(cast[f.id].middle(), 1, Color("#ff7a22"), 0.13, 0.7)


## A body bigger than life that stands between the eye and somebody else is thinned until it is out of the way.
func _thin_out(dt: float) -> void:
	var eye: Vector3 = main.cam.global_position
	for f: Dictionary in arena.fighters:
		if f.size <= 1.3: continue
		var foot: Vector3 = f.pos + Vector3.UP * FLOOR
		var hides := false
		for o: Dictionary in arena.fighters:
			if o == f or o.state == "out" or o.size >= f.size: continue
			var at: Vector3 = o.pos + Vector3.UP * (FLOOR + 1.0 * o.size)
			var near := Geometry3D.get_closest_points_between_segments(eye, at, foot, foot + Vector3.UP * 1.9 * f.size)
			if near[0].distance_to(near[1]) < 0.5 * f.size and eye.distance_to(near[0]) < eye.distance_to(at) - 0.6: hides = true
		var was: float = _thin.get(f.id, 0.0)
		var now := move_toward(was, 0.6 if hides else 0.0, dt * 3.0)
		if now == was: continue
		_thin[f.id] = now
		for part in cast[f.id]._parts: part[0].set_instance_shader_parameter("ghost", now)


## Names and numbers over a knot of fighters take places one above another, names first and then the biggest hurts.
func _unstack() -> void:
	var cam: Camera3D = main.cam
	var screen: float = get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	var labels: Array = _tags.filter(func(t): return t.visible)
	var numbers: Array = _show.filter(func(one): return one[3] == "word").map(func(one): return one[0])
	numbers.sort_custom(func(a, b): return a.font_size > b.font_size)
	var taken: Array[Rect2] = []
	if _caption.visible: taken.append(Rect2(_caption.position, _caption.size))       # nor behind the words at the top
	for l: Label3D in labels + numbers:
		if cam.is_position_behind(l.global_position): continue
		var k: float = l.pixel_size * screen          # screen pixels for each pixel of the lettering
		var size := Vector2(l.text.length() * l.font_size * 0.56, l.font_size * 1.05) * k
		var box := Rect2(cam.unproject_position(l.global_position) - size * 0.5, size)
		var from := box.position.y
		var moved := true
		while moved:
			moved = false
			for other in taken:
				if box.intersects(other):
					box.position.y = other.position.y - size.y - 1.0
					moved = true
		taken.append(box)
		l.offset.y = (from - box.position.y) / k


## The same sort of thing about the same two is not told again straight away.
func _say(text: String, rank: int) -> void:
	if _caption_for > 0.6 and rank <= _caption_rank: return
	if rank < 5 and arena.t - _told.get(text, -99.0) < 7.0: return
	_told[text] = arena.t
	_caption.text = text
	_caption.reset_size()
	_caption.position.x = (get_viewport().get_visible_rect().size.x - _caption.size.x) * 0.5
	_caption_for = 1.8
	_caption_rank = rank


## What it cost, over their head. Blows in quick succession add up in the one number, so a flurry can be read.
func _number(who: int, at: Vector3, n: int) -> void:
	for one in _show:
		if one[3] == "word" and one[1] > 0.55 and one[0].has_meta("who") and one[0].get_meta("who") == who:
			var sum: int = one[0].get_meta("n") + n
			one[0].set_meta("n", sum)
			one[0].text = "-%d" % sum
			one[0].font_size = mini(110, 52 + sum * 4)
			one[0].position = at
			one[1] = 0.9
			return
	var l := Label3D.new()
	l.text = "-%d" % n
	l.modulate = Color("#ffd23f")
	l.outline_size = 16
	l.font_size = mini(110, 52 + n * 4)
	l.fixed_size = true
	l.pixel_size = 0.00068
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.set_meta("who", who)
	l.set_meta("n", n)
	add_child(l)
	l.position = at
	_show.append([l, 0.9, 0.9, "word"])


func _mark(at: Vector3, text: String, colour: Color) -> void:
	for one in _show:          # one word at a time in one place
		if one[3] == "word" and one[1] > 0.3 and one[0].position.distance_to(at) < 3.0: return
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


## Where this resident's head is in the fight, INF when they are not in it.
func head(person: int) -> Vector3:
	for i in cast.size():
		if arena.fighters[i].get("person", -1) == person: return cast[i].pts[Fighter.HEAD]
	return _people[person].pts[Fighter.HEAD] if _people.has(person) else Vector3.INF


## Stand a body in for each of these residents.
func welcome(ids: Array) -> void:
	if ids.is_empty(): return
	var seen := {}
	for q in main.live.snapshot().get("people", []): seen[int(q.id)] = q
	for p: Dictionary in arena.folk:
		if p.id not in ids or not seen.has(p.id): continue
		var g := Fighter.new()
		add_child(g)
		g.setup(p.id, seen[p.id], p.pos + Vector3.UP * FLOOR, 0.0)
		_people[p.id] = g


## Sound, sparks and words for what has just happened.
func _tell() -> void:
	while _seen < arena.events.size():
		var e: Dictionary = arena.events[_seen]
		_seen += 1
		var a: String = arena.fighters[e.a].name if e.a >= 0 else ""
		var b: String = arena.fighters[e.b].name if e.b >= 0 else ""
		var at: Vector3 = e.at + Vector3.UP * FLOOR
		match e.kind:
			"wall breaks":
				_noise.play("crash", 1.0, randf_range(0.8, 1.1))
				main.city.smash(e.place, [e.tile[0], e.tile[1], 0], "", -1)
				_puffs(at, 14, Color("#cdbfae"), 0.24, 4.0)
				_chunks(at, 12, Color("#b0705a"), arena.fighters[e.a].vel)
				_shake = maxf(_shake, 0.25)
				var how: String = e.get("how", "body")
				_impact(at, 0.8, Color("#ffe2c0"))
				_say("%s goes through the wall" % a if how == "body" else "The car goes through the wall" if how == "car" else "%s brings down the wall" % a, 2)
			"picks up a car":
				_noise.play("crash", -8.0, 0.6)
				_say("%s picks up a car" % a, 4)
			"throws a car":
				_noise.play("swish", 3.0, 0.4)
				_say("%s throws a car at %s" % [a, b], 4)
			"slams down":
				_impact(at, clampf(e.v / 18.0, 0.3, 1.0), Color("#ffe2c0"))
				_puffs(at, 10, Color("#b9ab98"), 0.18, 3.0)
				_ring(Vector3(at.x, 0.25, at.z), 2.0, Color("#e8dcc8"), 0.3)
			"car hits":
				_impact(at, 1.0)
				_noise.play("slam", 1.0)
				_noise.play("crash", 0.0, 0.9)
				_puffs(at, 14, Color("#d9e8f0"), 0.09, 4.5)
				_ring(at, 2.2, Color("#ffffff"), 0.35)
				_shake = maxf(_shake, 0.3)
			"car lands":
				_noise.play("crash", -2.0, 0.8)
				_puffs(at, 12, Color("#b9ab98"), 0.2, 3.0)
				_chunks(at, 5, Color("#30343c"), Vector3.ZERO)
				_shake = maxf(_shake, 0.18)
			"into a car":
				_noise.play("slam", -2.0, 1.1)
				_noise.play("crash", -3.0, 1.2)
				_puffs(at, 10, Color("#d9e8f0"), 0.08, 3.5)
			"punches the car back":
				_noise.play("clang", 0.0, 0.5)
				_mark(at + Vector3.UP, "SENT BACK", Color("#ffd75a"))
				_say("%s punches the car back" % a, 5)
			"pulse":
				_ring(Vector3(at.x, 0.3, at.z), e.far, Color("#e8f4ff"), 0.45)
				_puffs(Vector3(at.x, 0.3, at.z), int(e.far * 2.0), Color("#b9ab98"), 0.16, e.far)
			"ducks inside": _say("%s ducks inside" % a, 3)
			"breathes fire":
				_noise.play("deep", -4.0, 2.2)
				_say("%s breathes fire" % a, 2)
			"streaks in": _noise.play("swish", -2.0, 1.6)
			"car explodes":
				_noise.play("deep", 0.0, 0.8)
				_noise.play("slam", 0.0, 0.7)
				_fireball(at)
				for c: Dictionary in arena.cars:
					if c.get("blown", false) and _cars.has(c.id) and _cars[c.id][0]._paint != "black":
						_cars[c.id][0]._paint = "black"
						_cars[c.id][0].bend_to(c.bends.duplicate())
				_say("The car goes up", 5)
			"clap lands":
				_noise.play("deep", 0.0, 1.6)
				_noise.play("thud", 0.0, 0.6)
				for i in 4:
					var far: float = 1.0 + i * 2.0
					_wall_of_air(at + e.way * far, e.way, 0.8 + i * 0.7, 0.2 + i * 0.09)
				_shake = maxf(_shake, 0.2)
			"claps": _say("%s claps the air at %s" % [a, b], 4)
			"stamps": _say("%s stamps the street" % a, 3)
			"knocked off their feet": _say("The shock takes %s off their feet" % a, 3)
			"treads on a quill", "quill gone":
				if _lying.has(e.quill):
					_lying[e.quill].queue_free()
					_lying.erase(e.quill)
				if e.kind == "treads on a quill":
					_puffs(at + Vector3.UP * 0.2, 6, Color("#ff5a4a"), 0.06, 2.0)
					_say("%s treads on a quill" % a, 2)
			"tackles":
				_noise.play("heavy", 0.0)
				_puffs(at, 12, Color("#b9ab98"), 0.16, 3.0)
				_say("%s slams into %s and they skid" % [a, b], 3)
			"reaches up": _say("%s reaches up for %s" % [a, b], 3)
			"slingshots up":
				_noise.play("swish", 0.0, 0.4)
				_say("%s slingshots up at %s" % [a, b], 4)
			"tackles in the air":
				_noise.play("heavy", 0.0)
				_noise.play("deep", 0.0, 0.5)
				_ring(at, 3.0, Color("#ffd9a0"), 0.35)
				_shake = maxf(_shake, 0.3)
				_say("%s catches %s in mid air and drives them down" % [a, b], 4)
			"slams over": _say("%s swings %s over and down" % [a, b], 3)
			"winds up":
				_noise.play("swish", 0.0, 0.3)
				_say("%s draws one arm way back" % a, 3)
			"haymaker lands":
				_noise.play("deep", 0.0, 0.7)
				_noise.play("thud", 0.0, 0.5)
				_ring(at, 4.0, Color("#ffd9a0"), 0.45)
				_shake = maxf(_shake, 0.35)
				_say("STRETCH HAYMAKER", 4)
			"pins": _say("%s gets on top of %s" % [a, b], 3)
			"ground punch":
				_noise.play("thud", -2.0, randf_range(0.8, 1.2))
				_puffs(at, 5, Color("#fff3d0"), 0.07, 2.5)
				_shake = maxf(_shake, 0.08)
			"throws them off": _say("%s throws %s off" % [a, b], 3)
			"wriggles free": _say("%s wriggles free" % a, 3)
			"ground cracks":
				_ring(Vector3(at.x, 0.25, at.z), LiveArena.QUAKE, Color("#ffe2b0"), 0.46)
				_ring(Vector3(at.x, 0.5, at.z), LiveArena.QUAKE * 0.85, Color("#c9a070"), 0.5)
				for i in 28:          # the street jumping all the way out
					var turn: float = i * TAU / 28.0
					for far: float in [3.0, 6.0, 9.0]: _puffs(Vector3(at.x + sin(turn) * far, 0.2, at.z + cos(turn) * far), 1, Color("#a89a86"), 0.2, 1.2)
				_noise.play("deep", 0.0, 0.5)
				_noise.play("crash", -6.0, 0.7)
				_cracks(Vector3(at.x, 0.0, at.z))
				_puffs(Vector3(at.x, 0.2, at.z), 14, Color("#8d8274"), 0.22, 2.5)
			"flurry": _say("%s unloads a flurry" % a, 2)
			"takes a run up": _say("%s takes a run up" % a, 3)
			"hits at full speed":
				_noise.play("deep", 0.0, 0.8)
				_noise.play("thud", 0.0, 0.5)
				_ring(at, 5.0, Color("#bfe9ff"), 0.5)
				_say("SONIC PUNCH", 3)
			"runs rings round": _say("%s runs rings round %s" % [a, b], 3)
			"whirlwind":
				_noise.play("swish", 0.0, 0.5)
				for i in 6: _ring(Vector3(at.x, 0.3 + i * 0.6, at.z), 1.4 + i * 0.35, Color("#cfefff"), 0.5 + i * 0.08)
				_puffs(Vector3(at.x, 0.4, at.z), 20, Color("#b9ab98"), 0.18, 2.0)
				_say("WHIRLWIND", 3)
			"kicks the car":
				_noise.play("clang", 0.0, 0.6)
				_say("%s boots the car at %s" % [a, b], 3)
			"rushes past":
				_noise.play("swish", 0.0, 1.8)
				_say("%s runs straight through, fist out" % a, 3)
			"sees an opening": _say({"behind": "%s goes in behind %s" % [a, b], "spent": "%s goes in while %s's arm is still out" % [a, b], "busy": "%s goes in while %s's hands are full" % [a, b]}[e.why], 1)
			"feints": _say("%s feints to draw the swing" % a, 2)
			"slips": _say("%s is gone before it lands" % a, 2)
			"gets out of the way": _say("%s sees it coming and clears out" % a, 2)
			"bystander hit":
				_noise.play("thud", -4.0, 1.2)
				_puffs(at, 5, Color("#fff3d0"), 0.07, 2.5)
			"bystander hurt": _mark(at + Vector3.UP * 2.0, "!", Color("#ff5a4a"))
			"hit":
				var big: bool = e.move in ["launcher", "dive", "kick", "hook"]
				_noise.play("heavy" if e.move in ["launcher", "dive"] else "thud", -1.0 if big else -5.0, randf_range(0.9, 1.15))
				_puffs(at, 5 if big else 3, Color("#fff3d0"), 0.07, 3.0)
				if e.move in ["launcher", "dive", "haymaker", "sling"]:
					_ring(at, 2.4, Color("#fff8e0"))
					_impact(at, 1.0)
				elif big: _impact(at, 0.45)
				else: _star(at + Vector3.UP * 0.2, 0.45, Color("#fff6d8"))
			"block":
				_noise.play("block", -3.0)
				_puffs(at, 3, Color("#dfe8ff"), 0.05, 2.5)
			"clash":
				_noise.play("clang", -6.0, 0.7)
				_noise.play("heavy", -4.0, 1.2)
				_noise.play("deep", -2.0 + e.force, 1.4)
				_burst(at, e.force)
				_impact(at, clampf(e.force, 0.4, 1.0), Color("#dff0ff"))
				_mark(at + Vector3.UP * (0.7 + e.force * 0.2), "CLASH", Color("#ffffff"))
			"launches": _noise.play("swish", 0.0, 0.7)
			"hits a wall":
				_noise.play("slam")
				_noise.play("crash", -4.0)
				_puffs(at + Vector3.UP, 16, Color("#cdbfae"), 0.2, 3.5)
				_shake = maxf(_shake, 0.2)
				_say("%s hits the wall" % a, 2)
			"harm": _number(e.a, at + Vector3.UP * 2.3, e.n)
			"staggers": _say("%s is rocked by the flurry" % a, 3)
			"bristles": _say("%s bristles all over" % a, 3)
			"spike burst":
				_noise.play("swish", 0.0, 1.6)
				_noise.play("block", -4.0, 1.5)
				_ring(at, 5.0, Color("#f2ead0"), 0.4)
				_say("SPIKE BURST", 3)
			"throws spikes": _noise.play("swish", -6.0, 2.0)
			"pricked":
				_puffs(at, 4, Color("#ff5a4a"), 0.05, 2.0)
				_say("%s gets a fistful of quills" % a, 2)
			"wraps up":
				_noise.play("swish", 0.0, 0.5)
				_say("%s wraps %s up" % [a, b], 3)
			"slingshots":
				_noise.play("swish", 0.0, 0.4)
				_say("%s slingshots across" % a, 3)
			"slams down":
				_noise.play("thud", 0.0, 0.7)
				_puffs(at, 9, Color("#b9ab98"), 0.18, 2.5)
			"shockwave":
				_noise.play("deep", 2.0)
				_ring(at + Vector3.UP * 0.05, e.far, Color("#e9dcc4"), 0.6)
				_puffs(at, 26, Color("#b9ab98"), 0.24, e.far)
				_shake = maxf(_shake, 0.35)
				_say("%s hits the street like a truck" % a, 4)
			"fires":
				var gunman: Dictionary = arena.fighters[e.a]
				if LiveArena.has_gun(gunman) and gunman.blast <= 0.0 and gunman.fire <= 0.0: _noise.play("shot", 0.0)
				else: _noise.play("swish", 2.0, 0.6)
			"blasts": _noise.play("shot", -4.0, 1.7)
			"throws":
				_noise.play("swish", 2.0, 0.5)
				_say("%s tears up the street and throws it at %s" % [a, b], 3)
			"struck":
				_noise.play("heavy", 0.0)
				_puffs(at, 4 if e.by_what == "spike" else 12, {"spike": Color("#ff5a4a"), "fire": Color("#ff7a22"), "bolt": Color("#8fe8ff"), "slab": Color("#8d8f94"), "breath": Color("#ff7a22"), "bullet": Color("#b3322a")}[e.by_what], 0.06 if e.by_what == "spike" else 0.14, 3.5)
				if e.by_what == "bolt":          # a blast lands like a door slammed on them
					_noise.play("deep", 0.0, 1.3)
					_burst(at, 0.8)
					_impact(at, 1.0, Color("#aef2ff"))
					_chunks(Vector3(at.x, 0.3, at.z), 8, Color("#8d8f94"), e.get("way", Vector3.ZERO) * 14.0)
					_ring(Vector3(at.x, 0.3, at.z), 3.5, Color("#aef2ff"), 0.4)
				elif e.by_what != "spike":
					_ring(at, 1.4, Color("#ffffff"), 0.3)
					_impact(at, 0.6 if e.by_what != "bullet" else 0.35)
			"smashes":
				if e.by_what == "spike":
					_noise.play("thud", -14.0, 2.2)
					_stick(at, e.way, e.get("quill", -1))
					continue
				_noise.play("crash", -6.0)
				_puffs(at, 8, {"fire": Color("#ff7a22"), "bolt": Color("#8fe8ff"), "slab": Color("#8d8f94"), "breath": Color("#ff7a22"), "bullet": Color("#c9b9a0")}[e.by_what], 0.12, 2.5)
			"cuts in":
				_mark(at + Vector3.UP * 2.6, "COMBO BROKEN", Color("#ffd75a"))
				_say("%s blasts %s right out of %s's combo" % [a, arena.fighters[e.off].name, b], 5)
			"breaks up": _say("%s breaks %s's combo on %s" % [a, b, arena.fighters[e.off].name], 1)
			"saves": _say("%s goes to help %s" % [a, b], 1)
			"switches": _say("%s turns on %s" % [a, b], 0)
			"too heavy": _mark(at + Vector3.UP * 2.4, "TOO HEAVY", Color("#ffd75a"))
			"lifts": _say("%s grabs %s and takes off" % [a, b], 3)
			"drops": _say("%s lets %s go" % [a, b], 3)
			"goes down":
				_say("%s is down" % a, 6)
				_shake = maxf(_shake, 0.12)
				_slow = 30
				_punch = 1.0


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
	var big := 0.0
	for f in near: big = maxf(big, (f.size - 1.0) * 3.0)
	var want_reach: float = clampf(spread * 1.4 + 5.0 + big, 9.0, 19.0)
	if arena.fighters.size() == 2 and live.size() == 2:          # a duel: hold both, leaning to the slower one
		var a: Dictionary = live[0] if live[0].speed < live[1].speed else live[1]
		var b: Dictionary = live[1] if a == live[0] else live[0]
		near = live
		centre = a.pos.lerp(b.pos, 0.4)
		want_reach = clampf(a.pos.distance_to(b.pos) * 0.75 + 4.0, 6.5, 16.0)
	var chase := 2.2
	for f in live:          # somebody sent flying is what there is to see
		if f.state == "launched" and Vector2(f.vel.x, f.vel.z).length() > 14.0:
			centre = f.pos
			chase = 6.0
	_focus = _focus.lerp(centre, 1.0 - exp(-chase * dt))
	_reach = lerpf(_reach, want_reach, 1.0 - exp(-1.0 * dt))
	var points: Array = [_focus + Vector3.UP]
	for f in near: points.append(f.pos + Vector3.UP * 1.0 * f.size)
	# It holds its side of the street. Buildings in the way are cut down rather than swinging round them.
	_turn += 0.025 * dt
	_tilt = move_toward(_tilt, 0.7, 0.3 * dt)
	_shake = maxf(0.0, _shake - dt * 0.9)
	_punch = maxf(0.0, _punch - dt * 1.6)
	main.cam.look(_focus + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake, _reach * (1.0 - 0.24 * ease(_punch, 0.5)), _turn, _tilt)
	# Nothing leafy between the eye and the fight.
	var close := INF
	for f in live: close = minf(close, main.cam.global_position.distance_to(f.pos + Vector3.UP * f.size))
	Mesher.material().set_shader_parameter("clear_to", maxf(close - 1.0, 0.0))


func _sees(turn: float, tilt: float, at: Vector3) -> bool:
	var from := at + Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt)) * _reach
	for i in range(1, 17):
		var p := at.lerp(from, i / 16.0)
		if _roof(p.x, p.z) > p.y - 0.4: return false
	return true


## How high whatever is built here stands to the eye: inside a building there is a roof overhead too.
func _roof(x: float, z: float) -> float:
	if arena.map == null: return 0.0
	var tile := Vector2i(floori(x / 2.0), floori(z / 2.0))
	if not arena.map.inside(tile): return 0.0
	var place: int = arena.map.place_of(tile)
	return maxf(arena.map.roof_height(place, x, z), 3.5) if place >= 0 else 0.0


## Whatever stands between us and one of them, or over their head, comes away: the roof off and the walls cut down.
## It stays off for a moment after, so that buildings do not blink.
func _look_in() -> void:
	var from := _focus + Vector3(sin(_turn) * cos(_tilt), sin(_tilt), cos(_turn) * cos(_tilt)) * _reach
	for f: Dictionary in arena.fighters:
		if f.state == "out": continue
		var at: Vector3 = f.pos + Vector3.UP * f.size
		for k in 24:
			var p := at.lerp(from, k / 24.0)
			if _roof(p.x, p.z) > 0.0 and _roof(p.x, p.z) + 2.5 > p.y: _open_for[arena.map.place_of(Vector2i(floori(p.x / 2.0), floori(p.z / 2.0)))] = arena.t + 2.5
	var here := _open_for.keys().filter(func(id): return _open_for[id] > arena.t)
	here.sort()
	if here != _inside:
		_inside = here
		main.city.open_places(here)


func _fireball(at: Vector3) -> void:
	for i in 3:
		var ball := _ball(1.0, [Color("#fff0a0"), Color("#ff8a1e"), Color("#d8300c")][i])
		ball.position = at + Vector3(randf() - 0.5, randf() * 0.8, randf() - 0.5)
		_show.append([ball, 0.3 + i * 0.18, 0.3 + i * 0.18, "flash", 1.8 + i * 0.9])
	_puffs(at, 22, Color("#ff7a1e"), 0.3, 5.0)
	_puffs(at + Vector3.UP, 14, Color("#3a3a40"), 0.4, 2.0)
	_ring(Vector3(at.x, 0.3, at.z), 6.0, Color("#ffd28a"), 0.5)
	_chunks(at, 9, Color("#2c2f36"), Vector3.ZERO)
	_shake = maxf(_shake, 0.4)


## Where a foot that strong came down, the street stays broken.
func _cracks(at: Vector3) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#141218")
	for i in 9:
		var turn: float = i * TAU / 9.0 + randf() * 0.4
		var from := at + Vector3.UP * (FLOOR + 0.02)
		for part in 3:
			turn += randf_range(-0.5, 0.5)
			var long: float = randf_range(0.5, 1.0) * (1.0 - part * 0.22)
			var way := Vector3(sin(turn), 0, cos(turn))
			var m := MeshInstance3D.new()
			var slab := BoxMesh.new()
			slab.size = Vector3(0.13 - part * 0.035, 0.02, long)
			m.mesh = slab
			m.material_override = dark
			add_child(m)
			m.position = from + way * long * 0.5
			m.rotation.y = turn
			from += way * long


func _cone(r: float, long: float, colour: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.0
	shape.bottom_radius = r
	shape.height = long
	shape.radial_segments = 6
	shape.rings = 1
	m.mesh = shape
	m.material_override = _paint(colour, false)
	add_child(m)
	return m


## A cone stood so that its point goes `way`.
func _point(n: Node3D, at: Vector3, way: Vector3) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	n.global_transform = Transform3D(Basis(side, way, side.cross(way)), at)


## A spike that missed stays where it went in: the wall it met, or else the ground under where it gave out.
func _stick(at: Vector3, way: Vector3, quill := -1) -> void:
	var n := _cone(0.09, 0.75, Color("#f2ead0"))
	if quill >= 0: _lying[quill] = n
	if arena.wall(at.x, at.z) > at.y:
		_point(n, at + Vector3.UP * FLOOR - way * 0.25, way)
	else:
		_point(n, Vector3(at.x, FLOOR + 0.3, at.z), (Vector3.UP + way * 0.35).normalized())          # point up


func _make_quills(id: int) -> void:
	var list: Array = []
	for i in 34:
		var high: bool = i % 5 == 0
		var turn: float = i * 2.4
		var way := Vector3(sin(turn) * 0.8, 1.0 if high else randf_range(-0.1, 0.7), -absf(cos(turn)) - 0.1 if i % 3 else cos(turn)).normalized()
		list.append([_cone(0.055, randf_range(0.34, 0.55), Color("#f2ead0")), Fighter.HEAD if high else Fighter.CHEST if i % 2 else Fighter.PELVIS, way])
	_quills[id] = list


func _pose_quills(f: Dictionary, g: Fighter) -> void:
	var out: float = 1.9 if f.state == "shoot" and f.get("burst", false) else 1.0          # standing on end
	# Rooted in the body, so they lean, fall and tumble with it.
	var body := Fighter._basis(g.pts[Fighter.CHEST] - g.pts[Fighter.PELVIS], g.pts[Fighter.SH_L] - g.pts[Fighter.SH_R])
	for q: Array in _quills[f.id]:
		var way: Vector3 = (body * q[2]).normalized()
		var long: float = q[0].mesh.height * out
		var root_: float = 0.15 if q[1] == Fighter.HEAD else 0.1
		_point(q[0], drawn(f.id, g.pts[q[1]]) + way * (root_ + long * 0.5), way)
		q[0].scale = Vector3(1, out, 1)


## A rubber limb: the hand or foot goes where it is sent and the arm or leg itself gets longer to reach.
func _stretch_to(g: Fighter, end: int, want: Vector3) -> void:
	var foot: bool = end >= Fighter.FT_L
	var i := end - (Fighter.FT_L if foot else Fighter.HA_L)
	var from := (Fighter.HIP_L if foot else Fighter.SH_L) + i
	var mid := (Fighter.KN_L if foot else Fighter.EL_L) + i
	var half := 0.38 if foot else 0.31
	g.pts[end] = want
	if g.pts[from].distance_to(want) <= half * 1.96: g.pts[mid] = Fighter._bend(g.pts[from], want, half, g.to_world(Vector3(0.2, 0.1, 1) if foot else Vector3(0.7 if i == 0 else -0.7, -0.8, -0.35)))
	else: g.pts[mid] = g.pts[from].lerp(want, 0.5) + Vector3.UP * 0.12


func _big_fist(g: Fighter, k: float) -> void:
	for part: Array in g._parts:
		if part[3] == "hand" and part[2] == Fighter.HA_R:
			var at: Transform3D = part[0].global_transform
			at.basis = at.basis.scaled(Vector3.ONE * k)
			part[0].global_transform = at


## Draws each part of a limb as long as it now is.
func _draw_long(g: Fighter) -> void:
	g.draw()
	for part: Array in g._parts:
		if part[3] != "": continue
		var rest: float = Fighter.LEG if part[1] in [Fighter.HIP_L, Fighter.HIP_R, Fighter.KN_L, Fighter.KN_R] else Fighter.ARM
		var long: float = g.pts[part[1]].distance_to(g.pts[part[2]]) / rest
		if long < 1.1: continue
		var at: Transform3D = part[0].global_transform
		var thin: float = clampf(1.0 / sqrt(long) * 1.5, 0.7, 1.0)
		at.basis.x *= thin
		at.basis.z *= thin
		at.basis.y *= long
		part[0].global_transform = at


## Loop after loop of arm round their body, turning as it winds on.
func _coil(at: Vector3, on: Fighter, wound: float, colour: Color) -> void:
	while _coils.size() < 4:
		var m := MeshInstance3D.new()
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.27
		hoop.outer_radius = 0.39
		hoop.rings = 20
		hoop.ring_segments = 6
		m.mesh = hoop
		m.material_override = _paint(colour, false)
		add_child(m)
		_coils.append(m)
	var up: Vector3 = (on.pts[Fighter.CHEST] - on.pts[Fighter.PELVIS]).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	for i in _coils.size():
		var m: MeshInstance3D = _coils[i]
		m.visible = wound * _coils.size() > i
		var tilted := up.rotated(side, 0.18 * (1.0 if i % 2 == 0 else -1.0))
		var across := tilted.cross(side).normalized()
		m.global_transform = Transform3D(Basis(across.cross(tilted), tilted, across), at + up * (i - 1.5) * 0.19)


## The whole body drawn out along `way`, `k` times as long, about its own middle.
func _warp(g: Fighter, way: Vector3, k: float) -> void:
	if way.length() < 0.1 or k < 1.05: return
	var n := way.normalized()
	var mid: Vector3 = g.pts[Fighter.CHEST].lerp(g.pts[Fighter.PELVIS], 0.5)
	for part: Array in g._parts:
		var at: Transform3D = part[0].global_transform
		var off := at.origin - mid
		at.origin = mid + off + n * off.dot(n) * (k - 1.0)
		for c in 3: at.basis[c] += n * at.basis[c].dot(n) * (k - 1.0)
		part[0].global_transform = at


## Whatever a rubber body is doing with its arms that is not a blow: hauling somebody over, or pulling itself across.
func _rubber(f: Dictionary, g: Fighter) -> void:
	var shoulder := [Fighter.SH_L, Fighter.SH_R]
	var haul: Array = f.get("haul", [])
	if not haul.is_empty() and arena.t - haul[1] < 0.55:
		var o: Dictionary = arena.fighters[haul[0]]
		_stretch_to(g, Fighter.HA_L, unscaled(f.id, cast[o.id].middle()))
		_draw_long(g)
		return
	if f.state == "wrap":
		var held: Fighter = cast[f.target]
		var there: Vector3 = held.middle()
		var out: float = clampf((arena.t - f.since) / 0.2, 0.0, 1.0)
		for i in 2: _stretch_to(g, Fighter.HA_L + i, g.pts[shoulder[i]].lerp(unscaled(f.id, there), out))
		_draw_long(g)
		_coil(there, held, clampf((arena.t - f.since) / 0.28, 0.0, 1.0), g.colours.get("coat", Color("#c0392b")))
		return
	if f.state == "skid" and f.vel.length() > 2.0: _puffs(f.pos + Vector3.UP * 0.2, 2, Color("#a89a86"), 0.14, 1.0)
	if f.state != "attack" or f.move != "sling": return
	var m: Dictionary = LiveArena.MOVES.sling
	var on: float = arena.t - f.since
	var out: float = clampf(on / (m.start * 0.45 / arena.quick(f)), 0.0, 1.0)
	var anchor: Vector3 = f.anchor + Vector3.UP * FLOOR
	for i in 2:
		var from: Vector3 = g.pts[shoulder[i]]
		var to := from.lerp(anchor + g.to_world(Vector3(1.6 - 3.2 * i, -0.9, 0)), out)          # wide of whoever is in the way
		if on > (m.start + m.active) / arena.quick(f): to = from.lerp(to, 0.0)
		_stretch_to(g, Fighter.HA_L + i, to)
	_draw_long(g)
	if on > m.start / arena.quick(f) and f.vel.length() > 8.0: _warp(g, f.aim, 1.55)          # flung


func _wall_of_air(at: Vector3, way: Vector3, wide: float, lasts: float) -> void:
	var m := MeshInstance3D.new()
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.9
	hoop.outer_radius = 1.0
	hoop.ring_segments = 4
	m.mesh = hoop
	m.material_override = _paint(Color("#ffffff"), true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), at)
	_show.append([m, lasts, lasts, "wall", wide])


## Two blows meet: a flash, a wall of air facing us and rings running out across the street.
func _burst(at: Vector3, force: float) -> void:
	var flash := _ball(0.5, Color("#ffffff"))
	flash.position = at
	_show.append([flash, 0.16, 0.16, "flash", 1.0 + force * 0.6])
	var shell := _ball(1.0, Color("#bfe4ff"))
	shell.position = at
	_show.append([shell, 0.34, 0.34, "flash", 1.4 + force * 0.8])
	var cam := main.get_viewport().get_camera_3d()
	for i in 3:
		var m := MeshInstance3D.new()
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.92
		hoop.outer_radius = 1.0
		hoop.ring_segments = 4
		m.mesh = hoop
		m.material_override = _paint(Color("#ffffff"), true)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var to: Vector3 = (cam.global_position - at).normalized()
		m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, to)), at)
		_show.append([m, 0.3 + i * 0.12, 0.3 + i * 0.12, "wall", (1.0 + force * 0.6) * (1.0 + i * 0.55)])
	_ring(Vector3(at.x, 0.25, at.z), 2.5 + force * 1.4, Color("#ffffff"), 0.5)
	_puffs(at, 14, Color("#fff6d8"), 0.08, 3.0 + force)
	_shake = maxf(_shake, 0.1 + force * 0.08)


func _chunks(at: Vector3, count: int, colour: Color, way: Vector3) -> void:
	for i in count:
		var m := _box(Vector3.ONE * randf_range(0.14, 0.42), colour.darkened(randf() * 0.3))
		m.position = at + Vector3(randf() - 0.5, randf() * 1.4, randf() - 0.5)
		var v := Vector3(randf() - 0.5, randf() * 0.8 + 0.2, randf() - 0.5) * 7.0 + Vector3(way.x, 0, way.z) * 0.3
		_show.append([m, 40.0, 40.0, "chunk", v])          # it lies there


## The fight is over. The cars belong to the city again.
func done() -> void:
	for id in _doubled:
		var figure: Figure = main.city.figure_of(id)
		if figure: figure.doubled = false
	for id in _cars:
		_cars[id][0].held = false
		_cars[id][0]._rest = []
	_caption.visible = false


## A slow look round at what it left.
func after(u: float) -> void:
	var middle := Vector3.ZERO
	var n := 0
	for e: Dictionary in arena.events:
		if e.kind in ["wall breaks", "car lands", "car hits"]:
			middle += e.at
			n += 1
	if n: middle /= n
	if u == 0.0:          # the roofs come off all round it, to show the holes and what is lying about
		var here := []
		for dx in range(-24, 25, 2):
			for dz in range(-24, 25, 2):
				var tile := Vector2i(floori((middle.x + dx) / 2.0), floori((middle.z + dz) / 2.0))
				if arena.map.inside(tile) and arena.map.place_of(tile) >= 0 and arena.map.place_of(tile) not in here: here.append(arena.map.place_of(tile))
		main.city.open_places(here)
		if OS.get_environment("DEBUG") != "": print("OPEN %.1f %s %s" % [arena.t, str(here.map(func(id): return [id, arena.map.places[id].type if "places" in arena.map else "", main.city._houses.has(id), main.city._shell.get(id, id)])), str(arena.fighters.map(func(f): return [f.name, snappedf(f.pos.x, 1), snappedf(f.pos.z, 1), arena.map.place_of(Vector2i(floori(f.pos.x / 2.0), floori(f.pos.z / 2.0)))]))])
		var cars: int = arena.cars.filter(func(c): return c.dents > 0).size()
		var hurt: int = arena.folk.filter(func(p): return p.hurt > 0.0).size()
		_caption.text = "Afterwards: %d walls broken, %d cars damaged, %d residents hurt" % [arena.broken.size(), cars, hurt]
		_caption.visible = true
		_caption.reset_size()
		_caption.position.x = (get_viewport().get_visible_rect().size.x - _caption.size.x) * 0.5
		for f: Dictionary in arena.fighters:
			_tags[f.id].visible = false
			_rings[f.id].visible = false
	_focus = _focus.lerp(Vector3(middle.x, 0, middle.z), 0.04)
	_reach = lerpf(_reach, 30.0, 0.03)
	_tilt = lerpf(_tilt, 1.15, 0.04)
	_turn += 0.006
	main.cam.look(_focus, _reach, _turn, _tilt)
	for one in _show.duplicate():
		if one[3] == "chunk": continue
		one[0].queue_free()
		_show.erase(one)
