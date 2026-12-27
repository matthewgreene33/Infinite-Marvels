class_name PowerShow
extends Node3D
## Shows what powers do to bodies and to the street. It draws, and decides nothing: say what really happened and where.
## Give it time with tick(), so that it slows down and freezes together with a fight.
## Every size grows a little with every point of strength.

const Vfx := preload("res://addons/maneki_vfx/maneki_vfx.gd")
const Spec := preload("res://addons/maneki_vfx/runtime/spec.gd")
const Style := preload("res://addons/maneki_vfx/runtime/style.gd")
const Kept := preload("res://addons/maneki_vfx/runtime/effect_cache.gd")
const SKIN := preload("body_skin.gdshader")
const GHOST := preload("ghost.gdshader")
const FOLDER := "res://powers/looks/vfx/%s.vfx.json"

## Wave, start Hz, end Hz, share of noise, seconds, wobble Hz: see LookSounds.
const SOUNDS := {
	"force_charge": ["saw", 90, 420, 0.25, 0.55, 14], "force_bolt": ["saw", 760, 70, 0.35, 0.5, 0], "force_hit": ["sine", 130, 36, 0.6, 0.6, 0],
	"metal_hit": ["square", 1500, 1380, 0.2, 0.45, 0], "blow": ["sine", 150, 50, 0.6, 0.22, 0], "step_dust": ["sine", 80, 45, 0.7, 0.12, 0],
	"takeoff": ["sine", 70, 240, 0.8, 0.8, 0], "thump": ["sine", 90, 28, 0.65, 0.9, 0], "slam": ["sine", 100, 24, 0.7, 1.2, 0],
	"fire_jet": ["sine", 160, 90, 0.95, 1.4, 9], "fire_stream": ["sine", 120, 190, 0.95, 9.0, 40], "burning": ["sine", 200, 150, 0.95, 2.5, 7],
	"ice_jet": ["sine", 2400, 1700, 0.9, 1.1, 0], "ice_rise": ["square", 2100, 900, 0.5, 0.6, 22], "arc": ["saw", 170, 110, 0.55, 0.35, 45], "crackle": ["saw", 240, 160, 0.6, 0.3, 50],
	"water_jet": ["sine", 300, 180, 0.95, 1.2, 12], "water_hit": ["sine", 500, 160, 0.95, 0.7, 0], "eye_beam": ["saw", 520, 430, 0.15, 0.9, 30],
	"light_beam": ["sine", 900, 1300, 0.05, 0.7, 6], "life_charge": ["sine", 110, 520, 0.2, 0.55, 14], "life_bolt": ["saw", 420, 60, 0.4, 1.0, 0], "life_hit": ["sine", 120, 34, 0.6, 0.7, 0],
	"boom": ["sine", 80, 24, 0.8, 1.5, 0], "glass_hit": ["square", 3100, 2300, 0.55, 0.5, 37], "cut_hit": ["sine", 2600, 600, 0.6, 0.2, 0], "card_hit": ["sine", 170, 45, 0.6, 0.45, 0],
	"card_glow": ["saw", 700, 1100, 0.2, 0.35, 25], "scream": ["saw", 880, 640, 0.35, 1.1, 34],
	"odd_fire_jet": ["sine", 220, 90, 0.9, 1.4, 6], "odd_burning": ["sine", 260, 150, 0.9, 2.5, 5], "plasma_beam": ["saw", 340, 150, 0.35, 0.6, 29], "ray_beam": ["square", 900, 900, 0.75, 0.9, 17],
	"steam_jet": ["sine", 2200, 1500, 1.0, 1.1, 0], "mud_jet": ["sine", 130, 80, 0.8, 1.0, 9], "oil_jet": ["sine", 120, 70, 0.8, 1.0, 8], "oil_hit": ["sine", 140, 55, 0.7, 0.4, 0], "mud_hit": ["sine", 150, 60, 0.7, 0.4, 0], "lava_jet": ["sine", 70, 45, 0.8, 1.2, 6],
	"wind_jet": ["sine", 500, 1000, 1.0, 0.9, 3], "gold_hit": ["sine", 2300, 2100, 0.1, 0.6, 14], "paper_hit": ["sine", 2600, 1800, 1.0, 0.25, 19], "steel_hit": ["square", 1700, 1500, 0.25, 0.3, 0],
	"muzzle": ["sine", 200, 50, 0.8, 0.25, 0], "sparkle_hit": ["sine", 700, 200, 0.85, 1.4, 26],
	"acid_jet": ["sine", 900, 600, 0.95, 1.2, 21], "acid_hit": ["sine", 3000, 1400, 1.0, 1.0, 0], "aura": ["saw", 95, 130, 0.35, 2.2, 11],
	"portal": ["saw", 70, 210, 0.45, 1.5, 8], "comets": ["sine", 520, 1100, 0.35, 0.8, 11], "dark_comets": ["saw", 130, 60, 0.6, 0.9, 7], "cloud_roll": ["sine", 260, 120, 1.0, 1.0, 2], "cloud_stay": ["sine", 160, 90, 1.0, 1.0, 3],
	"coil": ["sine", 380, 760, 0.15, 0.9, 9], "dark_coil": ["saw", 90, 50, 0.5, 1.0, 6], "shine": ["sine", 660, 1320, 0.08, 1.2, 4], "crumble": ["sine", 700, 200, 1.0, 0.9, 27], "grains": ["sine", 2200, 1500, 1.0, 0.8, 6],
	"hearts": ["sine", 520, 880, 0.05, 0.8, 5], "notes": ["sine", 660, 990, 0.02, 1.0, 6], "stars": ["sine", 1050, 1760, 0.1, 0.8, 13], "bubbles": ["sine", 400, 1300, 0.15, 0.7, 19],
	"lift_motes": ["sine", 95, 210, 0.05, 1.9, 6], "vanish": ["sine", 300, 1300, 0.3, 0.25, 0], "appear": ["sine", 1200, 170, 0.35, 0.35, 0]}

var _live: Array = []        # [player, seconds shown, follows this or null]
var _ghosts: Array = []
var _later: Array = []       # [seconds left, what to do then]
var _skins := {}             # Fighter -> ShaderMaterial


## 0.45 times the usual size at strength 1, 1.0 at 50, 2.3 at 100: 1.7 percent more for each point.
static func size(strength: float) -> float:
	return 0.45 * pow(2.3 / 0.45, clampf((strength - 1.0) / 99.0, 0.0, 1.0))


## Loads and draws everything once, unseen, so that the first use in a fight does not stutter.
func warm_up() -> void:
	for f in DirAccess.get_files_at(FOLDER.get_base_dir()):
		if f.ends_with(".json"): Vfx.warm_up(FOLDER.get_base_dir().path_join(f), self)


## The same effect in the colours of one power: the first is its body, the second its shade, the third its light.
## Each is worked out once and kept under a name of its own.
static func dyed(effect: String, colours: Array) -> String:
	var path := FOLDER % effect
	if colours.is_empty(): return path
	var name := path + "#" + "".join(colours)
	if Kept.lookup(name, {}) == null:
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var body := Color(colours[0])
		var shade := Color(colours[1]) if colours.size() > 1 else body.darkened(0.4)
		var light := Color(colours[2]) if colours.size() > 2 else body.lightened(0.5)
		var palette := {"primary": body, "secondary": shade, "accent": light, "core": light.lightened(0.6), "dark": shade.darkened(0.7)}
		for part in palette: raw.palette[part] = "#" + palette[part].to_html(false)
		var found := Spec.check(raw, path)
		if not found.ok:
			push_error("%s: %s" % [effect, found.errors])
			return path
		Kept.store(name, {}, found, Style.load_style("", path.get_base_dir()).style)
	return name


## Plays one effect. Things that fly go toward `along`. `follow` is a Callable that says where it is now.
func play(effect: String, at: Vector3, strength: float, along := Vector3.ZERO, follow := Callable(), colours := []) -> Node3D:
	var p: Node3D = Vfx.create(dyed(effect, colours))
	if p == null: return null
	p.set_meta("mvfx_seed", randi() % 1000)
	p.set_process(false)
	add_child(p)
	p.global_position = at
	if along.length() > 0.01:
		var x := along.normalized()
		var z := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.BACK
		p.basis = Basis(x, z.cross(x), z)
	p.scale_object_local(Vector3.ONE * PowerShow.size(strength))
	p.play()
	_sound(effect, at, strength)
	_live.append([p, 0.0, follow])
	return p


func _sound(effect: String, at: Vector3, strength: float) -> void:
	if not SOUNDS.has(effect): return
	var a := AudioStreamPlayer3D.new()
	a.stream = LookSounds.of(effect, SOUNDS[effect])
	a.unit_size = 14.0
	a.volume_db = lerpf(-12.0, 0.0, strength / 100.0) - (10.0 if effect == "step_dust" else 0.0)
	a.pitch_scale = lerpf(1.15, 0.85, strength / 100.0) * randf_range(0.96, 1.04)
	add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)


## Magic that leaves a hand, bows out and finds its way to one place, however far that is.
func home(effect: String, from: Vector3, to: Vector3, strength: float, colours := []) -> Node3D:
	var p := play(effect, from, strength, to - from, Callable(), colours)
	if p: _aim(p, to)
	return p


## Something that belongs to somebody runs from one to the other, and closes around the one who gets it, if `around` says where they are.
func pass_over(from: Vector3, to: Vector3, strength: float, colours: Array, around := Callable()) -> void:
	var dye := in_order(colours)
	resize_to(home("comets", from, to, strength, dye), 0.55 + 0.45 * PowerShow.size(strength), to)
	if around.is_valid(): _later.append([0.5, func() -> void: if around.is_valid(): resize_to(play("coil", around.call(), strength, Vector3.ZERO, around, dye), 0.55 + 0.45 * PowerShow.size(strength))])


## Any few colours as dyed() wants them: the strongest first, then the darkest, then the lightest.
static func in_order(colours: Array) -> Array:
	var by: Array = colours.map(func(c: Variant) -> Color: return Color(c))
	var body: Color = by.reduce(func(a: Color, b: Color) -> Color: return b if b.s * b.v > a.s * a.v else a)
	var dark: Color = by.reduce(func(a: Color, b: Color) -> Color: return b if b.get_luminance() < a.get_luminance() else a)
	var light: Color = by.reduce(func(a: Color, b: Color) -> Color: return b if b.get_luminance() > a.get_luminance() else a)
	if dark == body: dark = body.darkened(0.35)
	if light == body: light = body.lightened(0.5)
	return ["#" + body.to_html(false), "#" + dark.to_html(false), "#" + light.to_html(false)]


func _aim(p: Node3D, to: Vector3) -> void:
	var there := p.global_transform.affine_inverse() * to
	for l in p.core.layers:
		if l.def.get("attract", 0) > 0: l.material.set_shader_parameter("u_attract_to", there)


## A jet is made to cross about four metres, so a longer way needs a longer jet.
func jet(effect: String, from: Vector3, to: Vector3, strength: float, start: Callable, colours := []) -> void:
	var p := play(effect, from, strength, to - from, start, colours)
	if p: p.basis = p.basis * Basis.from_scale(Vector3(maxf(1.0, from.distance_to(to) / (4.0 * PowerShow.size(strength))), 1, 1))


## A bolt, a beam or an arc that goes from one place to another.
func between(effect: String, from: Vector3, to: Vector3, strength: float) -> Node3D:
	var p := play(effect, from, strength)
	if p:
		p.set_point("from", from)
		p.set_point("to", to)
	return p


func tick(dt: float) -> void:
	_roll(dt)
	_fade_ghosts(dt)
	_move_things(dt)
	for w in _later: w[0] -= dt
	for w in _later.filter(func(x): return x[0] <= 0.0): w[1].call()
	_later = _later.filter(func(x): return x[0] > 0.0)
	for l in _live:
		l[1] += dt
		if l[2].is_valid(): l[0].global_position = l[2].call()
		l[0].seek(minf(l[1], l[0].duration()))
		if l[1] > l[0].duration(): l[0].queue_free()
	_live = _live.filter(func(l): return l[1] <= l[0].duration())


## Changes how strong something that is already playing looks.
func resize(p: Node3D, strength: float) -> void: p.basis = p.basis.orthonormalized() * PowerShow.size(strength)


## For what has to fit a body: a size of its own. What homes still has to end up at `goal`.
func resize_to(p: Node3D, k: float, goal := Vector3.INF) -> void:
	if p == null: return
	p.basis = p.basis.orthonormalized() * k
	if goal != Vector3.INF: _aim(p, goal)


## Ends an effect early, such as flames on someone who is put out.
func stop(p: Node3D) -> void:
	_live = _live.filter(func(l): return l[0] != p)
	p.queue_free()


# --- things that fly ---

var _banks: Array = []       # [puffs, from, where its heart is, seconds gone, done]

## A bank of fog: it rolls from the hand to somebody, or to a spot, closes over it, turns round it and thins away.
## Stronger makes it wider, taller and thicker. Soft wisps that always face the viewer read as fog and not as balls.
func bank(from: Vector3, heart: Callable, strength: float) -> Signal:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.45, Color(1, 1, 1, 0.7))
	var soft := GradientTexture2D.new()
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.6, 1.2)
	var wide := 0.75 + 0.009 * strength
	var count := roundi(44.0 + 0.8 * strength)
	var puffs := []
	for i in count:
		var low: bool = i >= count * 4 / 7      # thicker round the feet, so the rest of them still shows
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = soft
		paint.albedo_color = Color(Color("#e8edf0") if i % 2 == 0 else Color("#c3ced6"), 0.6 if low else 0.34)
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.billboard_keep_scale = true
		var puff := MeshInstance3D.new()
		puff.mesh = sheet
		puff.material_override = paint
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		puff.position = from
		puffs.append([puff, randf() * TAU, randf_range(0.3, 3.0) * wide, randf_range(0.1, 0.6) if low else randf_range(0.5, 2.3) * wide, randf_range(0.9, 1.8) * wide])
	var b := [puffs, from, heart, 0.0, _Done.new()]
	_banks.append(b)
	return b[4].done


class _Done extends RefCounted:
	signal done


func _roll(dt: float) -> void:
	for b: Array in _banks.duplicate():
		b[3] += dt
		var t: float = b[3]
		var there := smoothstep(0.0, 0.7, t)
		var gone := smoothstep(2.8, 3.6, t)
		for p in b[0]:
			var turn: float = p[1] + t * 0.7 / p[2]
			var goal: Vector3 = b[2].call() + Vector3(sin(turn) * p[2], p[3], cos(turn) * p[2])
			p[0].position = b[1].lerp(goal, there)
			p[0].scale = Vector3.ONE * p[4] * lerpf(0.3, 1.0, there) * maxf(1.0 - gone, 0.01)
		if t >= 3.6:
			for p in b[0]: p[0].queue_free()
			_banks.erase(b)
			b[4].done.emit()


var _things: Array = []      # [node, from, to, seconds, gone, spin, size before, size after]

## Sends a solid thing across, such as a card or a piece of glass. It is gone when it arrives.
func fling(what: Node3D, from: Vector3, to: Vector3, seconds: float, spin := Vector3.ZERO, before := 1.0, after := 1.0, wait := 0.0) -> void:
	add_child(what)
	what.visible = wait <= 0.0
	what.global_position = from
	if from.distance_to(to) > 0.01: what.basis = Basis.looking_at(to - from, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT)
	_things.append([what, from, to, seconds, -wait, spin, before, after, what.basis, randf() if spin.length() > 4.0 else 0.0])      # no two turn in step
	what.scale = Vector3.ONE * maxf(before, 0.001)


## The light a flying thing leaves behind it: a ribbon from where it left to where it is now, gone soon after it lands.
func trail(from: Vector3, to: Vector3, seconds: float, wide: float, colour: Color, clear := 0.7, wait := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	_trails.append([mi, from, to, seconds, -wait, wide, Color(colour, clear)])


func _draw_trails(dt: float) -> void:
	for t in _trails:
		t[4] += dt
		var mesh: ImmediateMesh = t[0].mesh
		mesh.clear_surfaces()
		var head := clampf(t[4] / t[3], 0.0, 1.0)
		var tail := clampf((t[4] - t[3] * 0.55) / t[3], 0.0, 1.0)
		if tail >= head: continue
		var eye := get_viewport().get_camera_3d()
		var side: Vector3 = (t[2] - t[1]).cross((eye.global_position if eye else t[1] + Vector3.UP) - t[1]).normalized() * t[5] * 0.5
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in 9:
			var u := k / 8.0
			mesh.surface_set_color(Color(t[6], t[6].a * u * u))
			mesh.surface_add_vertex(t[1].lerp(t[2], lerpf(tail, head, u)) + side * u)
			mesh.surface_set_color(Color(t[6], t[6].a * u * u))
			mesh.surface_add_vertex(t[1].lerp(t[2], lerpf(tail, head, u)) - side * u)
		mesh.surface_end()
	for t in _trails:
		if t[4] >= t[3] * 1.55: t[0].queue_free()
	_trails = _trails.filter(func(t): return t[4] < t[3] * 1.55)


var _trails: Array = []      # [node, from, to, seconds, gone, width, colour]
var _held: Array = []        # [node, hand, who, pitch, pitch wanted, seconds the swing takes, gone]

## Keeps a thing in somebody's hand, raised over the shoulder. It grows out of the hand.
func hold(what: Node3D, hand: Callable, who: Fighter) -> void: _held.append([what, hand, who, -0.7, -0.7, 0.2, 0.0, what.scale.x])


## Brings a held thing down in front of its owner, then lets it fade.
func swing(what: Node3D, seconds: float, _to: Vector3) -> void:
	for h in _held:
		if h[0] == what:
			h[4] = 1.75
			h[5] = seconds
			h[6] = 10.0


func _carry_held(dt: float) -> void:
	for h in _held:
		h[6] += dt
		h[3] = move_toward(h[3], h[4], 2.45 / h[5] * dt)
		var left := clampf((10.75 - h[6]) / 0.2, 0.0, 1.0) if h[6] >= 10.0 else 1.0
		var grown := smoothstep(0.0, 0.3, h[6])
		h[0].global_transform = Transform3D(Basis(Vector3.UP, h[2].heading) * Basis(Vector3.RIGHT, h[3]) * Basis.from_scale(Vector3.ONE * maxf(h[7] * grown * left, 0.001)), h[1].call())
		if left <= 0.0: h[0].queue_free()
	_held = _held.filter(func(h): return h[6] < 10.75)


func _move_things(dt: float) -> void:
	_carry_held(dt)
	_draw_trails(dt)
	for t in _things:
		t[4] += dt
		var u := clampf(t[4] / t[3], 0.0, 1.0)
		t[0].visible = u > 0.0
		t[0].global_position = t[1].lerp(t[2], u)
		t[0].basis = t[8] * Basis.from_euler(t[5] * (t[4] + t[9])) * Basis.from_scale(Vector3.ONE * maxf(lerpf(t[6], t[7], u), 0.001))
		if u >= 1.0: t[0].queue_free()
	_things = _things.filter(func(t): return t[4] < t[3])


## One mesh in one colour. Light that is solid glows and lets the street show through.
static func solid(mesh: Mesh, colour: Color, glow := 0.0, clear := 1.0) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(colour, clear)
	if clear < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.25
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = glow
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if clear < 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


## A ready-made model, `big` metres long, that points the way it flies. See things/CREDITS.md.
static func thing(name: String, big: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.append_from(load("res://powers/looks/things/%s.res" % name), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * big), Vector3.ZERO))
	var mi := solid(st.commit(), Color.WHITE)
	mi.material_override.vertex_color_use_as_albedo = true
	mi.material_override.vertex_color_is_srgb = true
	return mi


## A blade of air: a crescent that is thick in the middle and sharp at both ends, facing the way it flies.
static func crescent(wide: float, tilt: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var q: Array = []
		for k in [i, i + 1]:
			var a := lerpf(-1.25, 1.25, k / 14.0)
			var out := Vector3(sin(a), 0, -cos(a) + 0.3).rotated(Vector3.BACK, tilt) * wide
			var into := Vector3(sin(a) * 0.96, 0, -cos(a) * (1.0 - 0.45 * cos(a * 1.25)) + 0.3).rotated(Vector3.BACK, tilt) * wide
			q.append_array([out, into])
		for k in [0, 1, 2, 2, 1, 3]: st.add_vertex(Vector3(q[k].x, q[k].y - q[k].z * 0.9, q[k].z))      # leans back, so its face shows from behind too
	return solid(st.commit(), Color("#e8ffff"), 1.6, 0.85)


# --- bodies ---

## The changed surface of somebody's whole body. Set metal, ice, soot, held or gone on it. See body_skin.gdshader.
func skin(body: Node3D) -> ShaderMaterial:
	if not _skins.has(body):
		var m := ShaderMaterial.new()
		m.shader = SKIN
		_skins[body] = m
		for c in body.find_children("*", "MeshInstance3D", true, false): c.material_override = m
	return _skins[body]


func plain(body: Node3D) -> void:
	_skins.erase(body)
	for c in body.find_children("*", "MeshInstance3D", true, false): c.material_override = null


## A fading print of the body where it was a moment ago, in one mesh.
func ghost(body: Node3D, colour: Color, seconds: float, thick := 0.5, off := Vector3.ZERO) -> void:
	var st := SurfaceTool.new()
	for c: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if c.mesh and c.mesh.get_surface_count() > 0: st.append_from(c.mesh, 0, c.global_transform)
	var m := ShaderMaterial.new()
	m.shader = GHOST
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("left", thick)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.position = off
	mi.visible = false
	add_child(mi)
	_ghosts.append([mi, m, 0.0, seconds, thick])


func _fade_ghosts(dt: float) -> void:
	for g in _ghosts:
		g[2] += dt
		g[0].visible = g[2] > 0.05      # not while the body is still inside it
		g[1].set_shader_parameter("left", g[4] * (1.0 - g[2] / g[3]))
		if g[2] >= g[3]: g[0].queue_free()
	_ghosts = _ghosts.filter(func(g): return g[2] < g[3])
