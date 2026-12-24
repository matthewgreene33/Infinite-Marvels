class_name CityView
extends Node3D
## Draws a map and the latest snapshots. It reads both and changes neither.

var map: Dictionary
var pal: Dictionary            # sky and sea for the whole city
var _themes := {}              # district id -> its own palette
var damage := {}            # place id -> state on screen
var tick_seconds := 5.0      # how long one tick lasts on screen at the current speed
var _houses := {}           # place id -> node
var _people := {}           # person id -> {node, from, to}
var _cars := {}             # car id -> Car
var _lit = null             # places with somebody awake inside, or null when nobody has said
var _riding := {}           # people inside a moving car
var _alerts := {}
var _tape := {}
var _lamps := {}
var _smoke := []
var _clock := 0.0
var _sun := DirectionalLight3D.new()
var _env := Environment.new()
var night := 0.0
var _scene := Node3D.new()  # everything that belongs to the current map
var _open := {}             # place ids shown with their walls down
var _far_mat := ShaderMaterial.new()
var _pool_mat := ShaderMaterial.new()
var _far_at := PackedVector2Array()
var _people_scale := 1.0
var weather := Weather.new()
var _minute := 840.0


func show_map(m: Dictionary) -> void:
	map = m
	_themes = {}
	for i in m.get("districts", []).size(): _themes[i] = Palettes.THEME[m.districts[i].theme]
	pal = Palettes.THEME.get(m.get("theme", ""), Palettes.THEME.port)
	for c in _scene.get_children():
		_scene.remove_child(c)
		c.queue_free()
	_houses.clear()
	_people.clear()
	_cars.clear()
	_lit = null
	_riding.clear()
	_alerts.clear()
	_tape.clear()
	_lamps.clear()
	_smoke.clear()
	damage.clear()
	_open.clear()
	_draw_beyond()
	_draw_ground()
	_draw_props()
	for p in m.places: _draw_place(p, 0)
	weather.turn("clear", true)
	set_time(14 * 60)


## Takes a snapshot of the simulation: {tick, minute_of_day, people, damage, alerts, tape}.
## Each person may carry `way`, the points they really walked during the last tick.
func apply_snapshot(s: Dictionary, smooth := true) -> void:
	weather.turn(s.get("sky", "clear"), not smooth)
	set_time(s.minute_of_day)
	if s.has("lit"):
		for id in _houses:
			if _lit == null or s.lit.has(id) != _lit.has(id): _light(id, s.lit.has(id))
		_lit = s.lit
	var now := {}
	for id in s.get("damage", {}): now[int(id)] = int(s.damage[id])
	for id in _houses:
		var want: int = now.get(id, 0)
		if want != damage.get(id, 0): set_damage(id, want)
	_show_alerts(s.get("alerts", []))
	_show_tape(s.get("tape", []))
	_show_cars(s.get("cars", []), smooth)
	var here := {}
	for q in s.get("people", []): here[int(q.id)] = q
	for id in _people.keys():
		if here.has(id): continue
		_people[id].queue_free()   # buried, or gone from the district
		_people.erase(id)
	for q in s.get("people", []):
		var id := int(q.id)
		if not _people.has(id):
			_people[id] = Figure.new()
			_people[id].setup(id, q)
			_scene.add_child(_people[id])
		var way := PackedVector3Array()
		for w in q.get("way", [q.pos]): way.append(Vector3(w[0], 0.17, w[1]))
		_people[id].update(q, way, smooth and not q.get("jumped", false))
		var foe: int = q.get("facing", -1)
		_people[id].foe = _people.get(foe) if here.has(foe) else null


func _show_cars(list: Array, smooth: bool) -> void:
	_riding.clear()
	var here := {}
	for q in list:
		var id := int(q.id)
		here[id] = true
		if int(q.get("driver", -1)) >= 0: _riding[int(q.driver)] = true
		var fresh := not _cars.has(id)
		if fresh:
			_cars[id] = Car.new()
			_cars[id].name = "Car%d" % id
			_scene.add_child(_cars[id])
		_cars[id].update(q, smooth and not fresh)
	for id in _cars.keys():
		if here.has(id): continue
		_cars[id].queue_free()
		_cars.erase(id)


## Draws a power the simulation says was used, with the effects from the powers thread.
func show_power(fx: Dictionary, seconds := 1.6) -> void:
	_scene.add_child(PowerFx.from_event(fx, seconds))


## One exchange of a fight: both people move, and a hit leaves a burst where it lands.
func show_blow(e: Dictionary) -> void:
	var d: Dictionary = e.d
	if not _people.has(e.who[0]) or not _people.has(e.who[1]): return
	var one: Figure = _people[e.who[0]]
	var two: Figure = _people[e.who[1]]
	one.play(d.move)
	if d.move in ["strike", "shove", "throw", "shoot", "disarm"]: two.play("hurt" if d.hit else "missed")
	var from := one.position + Vector3.UP * 1.45 * one.scale.y
	var to := two.position + Vector3.UP * ({"head": 1.7, "leg": 0.5}.get(d.part, 1.2) as float) * two.scale.y
	if d.move == "shoot": _flash(from, to if d.hit else to + (to - from).normalized() * 6.0 + Vector3.UP * 0.4)
	if d.hit and d.move in ["strike", "shove", "throw", "shoot"]: _burst(to, 0.35 + float(d.dmg) * 0.02)


func _flash(a: Vector3, b: Vector3) -> void:
	var g := Mesher.new()
	g.box(Vector3(0, 0, 0), Vector3(0.05, 0.05, a.distance_to(b)), Color("#ffe9a0"), Mesher.GLOW)
	var mi := g.instance(_scene, "Shot")
	mi.look_at_from_position((a + b) / 2, b)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	create_tween().tween_callback(mi.queue_free).set_delay(0.15)
	_burst(a, 0.4)


## A comic book star. No blood.
func _burst(at: Vector3, big: float) -> void:
	var g := Mesher.new()
	for i in 6:
		g.xf = Transform3D(Basis(Vector3(1, 0.4, 0.7).normalized(), i * PI / 3.0), Vector3.ZERO)
		g.box(Vector3.ZERO, Vector3(0.12, 1.5, 0.12), Color("#ffd75a") if i % 2 == 0 else Color("#fff6d8"), Mesher.GLOW)
	var mi := g.instance(_scene, "Burst")
	mi.position = at
	mi.scale = Vector3.ONE * 0.1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := create_tween()
	t.tween_property(mi, "scale", Vector3.ONE * big, 0.1)
	t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(mi.queue_free)


func person_at(at: Vector3, near: float) -> int:
	var best := -1
	for id in _people:
		var f: Figure = _people[id]
		if not f.visible: continue
		var far := Vector2(f.position.x - at.x, f.position.z - at.z).length()
		if far < near:
			near = far
			best = id
	return best


func person_pos(id: int) -> Vector3: return _people[id].position if _people.has(id) else Vector3.ZERO


## Names float over these people. {id: colour}
func name_people(who: Dictionary) -> void:
	var named := who.keys().filter(func(id): return _people.has(id))
	var eye := get_viewport().get_camera_3d()
	if eye: named.sort_custom(func(a, b): return eye.global_position.distance_squared_to(_people[a].position) < eye.global_position.distance_squared_to(_people[b].position))
	for id in _people:
		var above := 0   # nearer people with a name whose tag this one would cover
		for other in named:
			if other == id: break
			if _people[other].position.distance_to(_people[id].position) < 5.0: above += 1
		_people[id].tag(who.get(id, Color.TRANSPARENT), above)


func set_damage(id: int, state: int) -> void:
	damage[id] = state
	for p in map.places:
		if int(p.id) == id: _draw_place(p, state)


## Lowers the walls of these places and raises all others.
func open_places(ids: Array) -> void:
	var want := {}
	for id in ids: want[int(id)] = true
	var change := []
	for id in _houses:
		if want.has(id) != _open.has(id): change.append(id)
	_open = want
	for id in change: set_damage(id, damage.get(id, 0))


func place_at(at: Vector3) -> Dictionary:
	for p in map.places:
		if Geo.rect(p.rect).grow(1.9).has_point(Vector2(at.x, at.z)): return p
	return {}


# --- time of day ---

func _init() -> void:
	_sun.shadow_enabled = true
	_sun.shadow_normal_bias = 1.5
	_sun.shadow_blur = 0.7
	_sun.directional_shadow_max_distance = 340
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(_sun)
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_hdr_threshold = 1.0
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_density = 1.0
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	add_child(_scene)
	add_child(weather)
	_far_mat.shader = load("res://view/skyline.gdshader")
	_pool_mat.shader = load("res://view/pool.gdshader")


func lighter() -> void: _sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS


func set_time(minute: float) -> void:
	_minute = minute
	var air: Dictionary = weather.now
	var hour := fposmod(minute / 60.0, 24.0)
	var up := sin((hour - 6.0) / 12.0 * PI)      # 1 at noon, below 0 at night
	var day := smoothstep(-0.16, 0.25, up)
	var low := day * (1.0 - smoothstep(0.1, 0.6, up))
	var sky := Color("#17203f").lerp(Color(pal.sky), day).lerp(Color("#eeb79c"), low * 0.7)
	sky = sky.lerp(Color("#28303f").lerp(Color("#8d99a6"), day), maxf(air.gloom, air.haze) * 0.85).lerp(Color("#f0d9a8"), air.warm * day * 0.45)
	sky = sky.lightened(weather.flash * 0.35)
	_env.background_color = sky
	_env.fog_light_color = sky
	_env.ambient_light_color = Color("#7d8cc8").lerp(Color("#b4c8ea"), day).lerp(Color("#c79ab8"), low * 0.7)
	_env.ambient_light_energy = lerpf(0.46, 0.58, day)
	_sun.light_color = Color("#8fa6f0").lerp(Color("#fff0d2"), day).lerp(Color("#ffa35c"), low)
	_sun.light_energy = lerpf(0.4, 1.2, day) + low * 0.35
	_sun.light_energy *= 1.0 - air.gloom * 0.62 - air.haze * 0.15
	_sun.light_color = _sun.light_color.lerp(Color("#ffd48a"), air.warm * day * 0.6).lerp(Color("#c3d0e6"), air.gloom * 0.7)
	_sun.shadow_opacity = 1.0 - air.gloom * 0.45 - air.haze * 0.3
	_env.ambient_light_energy += weather.flash * 0.9 + air.haze * 0.12
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_sun.light_energy *= lerpf(1.0, 0.56, day)   # this renderer adds light up differently
	var swing := clampf((hour - 12.0) / 6.0, -1, 1) if up > -0.1 else 0.4
	_sun.rotation = Vector3(-lerpf(0.45, 0.95, clampf(up, 0, 1) if up > -0.1 else 0.8), 0.6 + swing * 0.9, 0)
	night = maxf(1.0 - smoothstep(0.0, 0.45, up), air.gloom * 0.7)   # lights come on under a dark sky
	for mat in [Mesher.material(), _far_mat, _pool_mat]: mat.set_shader_parameter("night", night)
	_far_mat.set_shader_parameter("sky", sky)
	Mesher.material().set_shader_parameter("wet", air.wet)


## Keeps the scenery out of the way of the camera, and people easy to spot from high up.
func follow_camera(cam: GodCamera) -> void:
	_far_mat.set_shader_parameter("focus", Vector2(cam.focus.x, cam.focus.z))
	_far_mat.set_shader_parameter("toward_camera", Vector2(sin(cam.turn), cos(cam.turn)))
	_sun.directional_shadow_max_distance = clampf(cam.reach * 2.2 + 30.0, 90.0, 400.0)   # sharp shadows up close
	_env.fog_depth_begin = lerpf(cam.reach + 110, cam.reach * 0.75, weather.now.haze)
	_env.fog_depth_end = lerpf(cam.reach + 620, cam.reach * 1.35 + 75, weather.now.haze)
	weather.follow(cam.focus, cam.reach)
	_people_scale = clampf(cam.reach / 45.0, 1.0, 3.2)


# --- the city beyond, scenery only ---

func _draw_beyond() -> void:
	var w: float = map.size[0]
	var land: float = map.water[1] if not map.water.is_empty() else float(map.size[1])
	var g := Mesher.new()
	var tint := Color(pal.sky).lerp(Color("#5b6478"), 0.42)
	var across := 9 + int(w / 108.0)
	var deep := 9 + int(land / 96.0)
	var edge := maxf(w, land) / 2 - 90.0   # the far towers keep their distance from a wider city
	for i in range(-across, across + 1):
		for j in range(-deep, deep + 1):
			for k in 4:
				var luck := float(hash([map.seed, i, j, k]) % 1000) / 1000.0
				var x := w / 2 + i * 54.0 + (13 if k % 2 else -13)
				var z := land / 2 + j * 48.0 + (11 if k > 1 else -11)
				if Rect2(-15, -15, w + 30, land + 30).has_point(Vector2(x, z)): continue
				if not map.water.is_empty() and z > land - 8: continue
				var away := Vector2(x - w / 2, z - land / 2).length()
				var tall := 6.0 + luck * 12.0 + maxf(0, 1.0 - absf(away - 260 - edge) / 170.0) * luck * luck * 85.0
				g.box(Vector3(x, tall / 2, z), Vector3(17 + luck * 6, tall, 15 + luck * 4), tint.lightened(luck * 0.25), 1.0, luck)
				for q in g.v.size() - _far_at.size(): _far_at.append(Vector2(x, z))
	var mesh := g.build(_far_at)
	_far_at = PackedVector2Array()
	mesh.surface_set_material(0, _far_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scene.add_child(mi)
	var plain := Mesher.new()
	var south := land if not map.water.is_empty() else land + 900
	plain.box(Vector3(w / 2, -0.2, (south - 900) / 2), Vector3(3600, 0.1, south + 900), Color(pal.sky).lerp(Color("#6b7280"), 0.55))
	if not map.water.is_empty(): plain.box(Vector3(w / 2, -1.5, land + 700), Vector3(3600, 0.1, 1400), Color("#3f8fa8"))
	plain.instance(_scene, "Beyond")


# --- ground ---

func _draw_ground() -> void:
	var g := Mesher.new()
	var w: float = map.size[0]
	var depth: float = map.size[1]
	var land: float = map.water[1] if not map.water.is_empty() else depth
	g.box(Vector3(w / 2, -0.03, land / 2), Vector3(w, 0.06, land), Palettes.ROAD)
	if land < depth:
		g.box(Vector3(w / 2, -0.8, land - 0.4), Vector3(w, 1.5, 1.0), Palettes.CONCRETE)
		for i in 40:  # little waves
			var r := float(hash([map.seed, i]) % 1000) / 1000.0
			g.box(Vector3(fmod(i * 7.3 + r * 9, w), -1.43, land + 9 + r * (depth - land - 11)), Vector3(1.5 + r * 2, 0.04, 0.22), Color("#8fd0d8"))
		for i in 3:
			var x := w * (0.2 + i * 0.3)
			g.box(Vector3(x, -0.05, land + 9), Vector3(4, 0.3, 17), Color("#a9825a"), Mesher.PLAIN, 0.0, true)
			for k in 8: g.drum(Vector3(x + (1.8 if k % 2 else -1.8), -2, land + 2 + (k / 2) * 4.6), 0.22, 0.22, 2.6, 6, Color("#6e5238"))
			_boat(g, Vector3(x + 5.2, -1.4, land + 10.5), i)
		g.box(Vector3(w / 2, 0.05, land + 4), Vector3(w, 0.1, 8), Palettes.CONCRETE)
	for b in map.blocks:
		var r := Geo.rect(b.rect)
		var c := r.get_center()
		g.box(Vector3(c.x, 0.07, c.y), Vector3(r.size.x, 0.16, r.size.y), Palettes.WALKWAY)
		var inner := r.grow(-Geo.WALK)
		g.box(Vector3(c.x, 0.1, c.y), Vector3(inner.size.x, 0.12, inner.size.y), Color(_look_at(c).ground) if b.kind == "park" else Palettes.ALLEY)
	for y in map.get("yards", []):
		var r := Geo.rect(y.rect)
		var c := r.get_center()
		g.box(Vector3(c.x, 0.13, c.y), Vector3(r.size.x, 0.12, r.size.y), Color(_look_at(c).ground))
	for p in map.places:
		if p.style == "house":
			var r := Geo.rect(p.rect)
			g.box(Vector3(r.get_center().x, 0.12, r.get_center().y), Vector3(r.size.x + 1.8, 0.12, r.size.y), Color(_look(p).ground))
	# Crossings and park paths are drawn from the tiles people really walk on.
	var t: Dictionary = map.tiles
	for y in int(t.h):
		for x in int(t.w):
			var k: int = t.data[x + y * int(t.w)]
			if k == 6:
				var across: bool = 6 in [t.data[x + 1 + y * int(t.w)], t.data[x - 1 + y * int(t.w)]]
				for s in [-0.5, 0.5]:
					g.box(Vector3(x * 2 + 1 + (s if across else 0.0), 0.02, y * 2 + 1 + (0.0 if across else s)), Vector3(0.55, 0.05, 1.8) if across else Vector3(1.8, 0.05, 0.55), Palettes.PAINT)
	for b in map.blocks:
		if b.kind != "park": continue
		var r := Geo.rect(b.rect)
		for y in range(int(r.position.y / 2) + 1, int(r.end.y / 2) - 1):
			var from := -1
			for x in range(int(r.position.x / 2) + 1, int(r.end.x / 2)):
				var path: bool = t.data[x + y * int(t.w)] in [0, 8] and x < int(r.end.x / 2) - 1
				if path and from < 0: from = x
				if not path and from >= 0:
					g.box(Vector3(from + x, 0.13, y * 2 + 1), Vector3((x - from) * 2, 0.13, 2.02), Color("#ddd2b8"))
					from = -1
	for road in map.roads:  # lane dashes, left out where roads meet
		var r := Geo.rect(road.rect)
		var tall := r.size.y > r.size.x
		var at := 3.0
		while at < maxf(r.size.x, r.size.y):
			var q := r.position + (Vector2(4, at) if tall else Vector2(at, 4))
			var clear := true
			for o in map.roads:
				if o != road and Geo.rect(o.rect).grow(3.4).has_point(q): clear = false
			if clear: g.box(Vector3(q.x, 0.01, q.y), Vector3(0.18, 0.04, 1.8) if tall else Vector3(1.8, 0.04, 0.18), Palettes.PAINT)
			at += 4.0
	g.instance(_scene, "Ground")


func _boat(g: Mesher, at: Vector3, i: int) -> void:
	var col := Color(Palettes.AWNINGS[(int(map.seed) + i) % 5])
	g.box(at + Vector3(0, 0.5, 0), Vector3(2.6, 1.2, 6.5), col)
	g.tri(at + Vector3(-1.3, 1.1, -3.25), at + Vector3(1.3, 1.1, -3.25), at + Vector3(0, 1.1, -5.4), col, 1.0, 0.0, Vector3.UP)
	g.tri(at + Vector3(-1.3, 1.1, -3.25), at + Vector3(0, 1.1, -5.4), at + Vector3(0, -0.1, -4.4), col, 1.0, 0.0, Vector3(-1, 0, -1))
	g.tri(at + Vector3(1.3, 1.1, -3.25), at + Vector3(0, 1.1, -5.4), at + Vector3(0, -0.1, -4.4), col, 1.0, 0.0, Vector3(1, 0, -1))
	g.box(at + Vector3(0, 1.9, 0.8), Vector3(1.8, 1.7, 2.2), Palettes.PAINT)
	g.box(at + Vector3(0, 2.1, -0.32), Vector3(1.5, 0.7, 0.08), Palettes.GLASS, Mesher.WINDOW, 0.2)


# --- street furniture ---

func _draw_props() -> void:
	var parts := {}   # one mesh for each patch of the city, so what is out of view costs nothing
	for q in map.props:
		var patch := Vector2i(int(q.pos[0] / 90.0), int(q.pos[1] / 90.0))
		if not parts.has(patch): parts[patch] = Mesher.new()
		var g: Mesher = parts[patch]
		var at := Vector3(q.pos[0], 0.15, q.pos[1])
		var k: int = q.variant
		g.xf = Transform3D(Basis(Vector3.UP, [PI, PI / 2, 0.0, -PI / 2][int(q.facing)]), at)
		match q.kind:
			"tree":
				var s := 0.85 + (k % 50) / 100.0
				var leaf := Color(_look_at(Vector2(q.pos[0], q.pos[1])).leaf[k % 3])
				g.drum(Vector3.ZERO, 0.2, 0.13, 1.9 * s, 5, Color("#7a5a44"))
				if k % 4 == 0:
					for i in 3: g.drum(Vector3(0, (1.0 + i * 1.1) * s, 0), (1.5 - i * 0.35) * s, 0.0, 1.9 * s, 6, leaf.darkened(0.1 - i * 0.05), 1.0, k)
				else:
					g.blob(Vector3(0, 2.9 * s, 0), Vector3(1.35, 1.5, 1.35) * s, leaf, k)
					g.blob(Vector3(0.6, 2.3 * s, 0.3), Vector3(0.8, 0.8, 0.8) * s, leaf.darkened(0.08), k + 1)
			"lamp":
				g.box(Vector3(0, 2.1, 0), Vector3(0.12, 4.2, 0.12), Color("#3b4252"))
				g.box(Vector3(0, 4.2, 0.45), Vector3(0.12, 0.12, 1.0), Color("#3b4252"))
				g.box(Vector3(0, 4.08, 0.85), Vector3(0.36, 0.16, 0.5), Color("#ffe2a0"), Mesher.GLOW, 0.0, true)
			"hydrant":
				g.drum(Vector3.ZERO, 0.2, 0.16, 0.7, 6, Color("#d64545"))
				g.box(Vector3(0, 0.45, 0), Vector3(0.6, 0.16, 0.16), Color("#d64545"))
			"bin": g.drum(Vector3.ZERO, 0.28, 0.34, 0.95, 6, Color("#3f6f5f"))
			"bench":
				g.box(Vector3(0, 0.45, 0), Vector3(1.7, 0.1, 0.5), Color("#a8744a"))
				g.box(Vector3(0, 0.8, 0.24), Vector3(1.7, 0.5, 0.08), Color("#a8744a"))
				for s in [-0.7, 0.7]: g.box(Vector3(s, 0.2, 0), Vector3(0.1, 0.45, 0.45), Palettes.DARK)
			"car": Car.shape(g, k)
			"dumpster":
				g.box(Vector3(0, 0.65, 0), Vector3(1.8, 1.2, 1.0), Color("#3f7a5a"))
				g.box(Vector3(0, 1.3, 0), Vector3(1.9, 0.12, 1.1), Palettes.DARK)
			"crate": g.box(Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color("#b98a55"), 1.0, 0.0, false, Basis(Vector3.UP, k))
			"container":
				for i in 1 + k % 2:
					var col := Color(Palettes.AWNINGS[(k + i) % 5])
					g.box(Vector3(0, 1.25 + i * 2.5, 0), Vector3(6, 2.45, 2.4), col)
					for x in 8: g.box(Vector3(-2.6 + x * 0.75, 1.25 + i * 2.5, 0), Vector3(0.2, 2.2, 2.5), col.darkened(0.12))
			"fountain":
				g.drum(Vector3.ZERO, 2.6, 2.5, 0.6, 12, Palettes.CONCRETE)
				g.drum(Vector3(0, 0.55, 0), 2.2, 2.2, 0.08, 12, Color("#5fb8d0"))
				g.drum(Vector3(0, 0.5, 0), 0.35, 0.25, 1.5, 8, Palettes.CONCRETE)
				g.drum(Vector3(0, 1.9, 0), 0.5, 1.1, 0.3, 10, Palettes.CONCRETE)
				g.drum(Vector3(0, 2.18, 0), 0.95, 0.95, 0.06, 10, Color("#8fd8e6"))
	for k in parts: parts[k].instance(_scene, "Props%d_%d" % [k.x, k.y])
	var pools := SurfaceTool.new()
	pools.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in map.props:
		if q.kind != "lamp": continue
		var out := Geo.DIRS[int(q.facing)] as Vector2 * 0.85
		var c := Vector3(q.pos[0] + out.x, 0.24, q.pos[1] + out.y)
		for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			pools.set_uv(Vector2(k[0], k[1]))
			pools.add_vertex(c + Vector3(k[0] - 0.5, 0, k[1] - 0.5) * 11.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pools.commit()
	mi.material_override = _pool_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scene.add_child(mi)


# --- buildings ---

func _draw_place(p: Dictionary, state: int) -> void:
	if p.floors == 0: return
	var id := int(p.id)
	if _houses.has(id):
		_lamps.erase(id)
		_scene.remove_child(_houses[id])
		_houses[id].queue_free()
	_smoke = _smoke.filter(func(s): return s.place != id)
	var node := Node3D.new()
	node.name = "Place%d" % id
	_scene.add_child(node)
	_houses[id] = node
	if _open.has(id) and state != 2:
		var walls: Array = _look(p).walls
		Interior.make(map, p, Color(walls[id % walls.size()]).lightened(0.25)).instance(node, "Inside")
		var lamp := OmniLight3D.new()   # the lights are on, so you can see in at night
		var r := Geo.rect(p.rect)
		lamp.position = Vector3(r.get_center().x, 5.5, r.get_center().y)
		lamp.omni_range = 15.0
		lamp.omni_attenuation = 0.7
		lamp.light_color = Color("#ffd9a0")
		node.add_child(lamp)
		_lamps[id] = lamp
		return
	Building.make(p, _look(p), int(map.seed), state).instance(node, "Mesh")
	if _lit != null: _light(id, _lit.has(id))
	if state < 2: _sign(p, node)
	if state == 1: _add_smoke(p, node)


func _look(p: Dictionary) -> Dictionary: return _themes.get(int(p.get("district", 0)), pal)


## The palette of the district a point lies in, or the nearest one.
func _look_at(at: Vector2) -> Dictionary:
	var best: Dictionary = pal
	var near := INF
	for i in _themes:
		var r := Geo.rect(map.districts[i].rect)
		var far := at.distance_to(at.clamp(r.position, r.end))
		if far < near:
			near = far
			best = _themes[i]
	return best


func _light(id: int, on: bool) -> void:
	var mesh := _houses[id].get_node_or_null("Mesh") as MeshInstance3D
	if mesh: mesh.set_instance_shader_parameter("awake", 1.0 if on else 0.0)


func _sign(p: Dictionary, node: Node3D) -> void:
	if p.group == "home": return
	var words: String = {police = "POLICE", clinic = "CLINIC", hospital = "HOSPITAL", firehouse = "FIRE STATION", school = "SCHOOL", cityhall = "CITY HALL"}.get(p.style, p.name.trim_prefix("the ").to_upper())
	var text := TextMesh.new()
	text.text = words
	text.font_size = 64
	text.depth = 0.12
	var side_on := int(p.facing) % 2 == 1
	var w: float = p.rect[3] if side_on else p.rect[2]
	var d: float = p.rect[2] if side_on else p.rect[3]
	text.pixel_size = 0.016
	var long := text.get_aabb().size.x
	if long > w - 1.6: text.pixel_size *= (w - 1.6) / long
	var mat := StandardMaterial3D.new()
	var tint: Color = {bank = Color("#7a5a1c"), police = Color("#ffffff"), bar = Color("#ff7fae"), clinic = Color("#c43a3a"), hospital = Color("#c43a3a"), cityhall = Color("#7a5a1c"), lab = Color("#bff5ef")}.get(p.style, Color("#fff3d0"))
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 0.9 if p.style == "bar" else 0.25
	text.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = text
	var at := Vector3(0, 3.65, d / 2 + 0.22)
	if p.style in ["bank", "cityhall"]: at = Vector3(0, p.floors * Geo.FLOOR_H + 0.36, d / 2 + 1.12)
	elif p.style == "police": at.y = 4.2
	elif p.floors == 1: at.y = 2.85
	if not p.style in ["bank", "cityhall"]:
		var board := Mesher.new()
		var back: Color = {police = Palettes.POLICE, bar = Color("#2c1c2a"), clinic = Color("#ffffff"), hospital = Color("#ffffff"), firehouse = Color("#7f221c"), garage = Palettes.DARK, lab = Color("#1f5f6a")}.get(p.style, Color("#3a4250"))
		board.xf = Building.frame(p)
		board.box(at - Vector3(0, 0, 0.1), Vector3(minf(long, w - 1.6) + 0.7, 1.05, 0.12), back, 1.0, 0.0, true)
		board.instance(node, "Board")
	mi.transform = Building.frame(p) * Transform3D(Basis.IDENTITY, at)
	node.add_child(mi)


func _add_smoke(p: Dictionary, node: Node3D) -> void:
	var b := Building.new()
	b.p = p
	b.pal = _look(p)
	b.state = Building.DAMAGED
	b.rng.seed = hash([int(map.seed), int(p.id), "look"])
	b._run()
	var from := Building.frame(p) * (b.hit * Vector3(0.7, 1, 0.7))
	for i in 7:
		var g := Mesher.new()
		g.blob(Vector3.ZERO, Vector3.ONE, Color("#4a4750").lightened(i * 0.05), i)
		var mi := g.instance(node, "Smoke%d" % i)
		_smoke.append({place = int(p.id), node = mi, from = from, phase = i / 7.0})


# --- what a crime leaves on the street ---

func _show_tape(list: Array) -> void:
	for id in _tape.keys():
		if not id in list:
			_tape[id].queue_free()
			_tape.erase(id)
	for id in list:
		if _tape.has(id): continue
		var p: Dictionary = map.places[id]
		var g := Mesher.new()
		g.xf = Building.frame(p)
		var w: float = p.rect[2]
		var z: float = p.rect[3] / 2 + 1.75
		for i in 5: g.box(Vector3((i / 4.0 - 0.5) * w, 0.55, z), Vector3(0.09, 1.1, 0.09), Palettes.DARK)
		for i in 16:
			g.box(Vector3((i / 15.0 - 0.5) * w * 0.94, 0.95, z), Vector3(w / 16.5, 0.18, 0.04), Palettes.GOLD if i % 2 == 0 else Palettes.DARK, Mesher.GLOW if i % 2 == 0 else Mesher.PLAIN)
		_tape[id] = g.instance(_scene, "Tape%d" % id)


# --- alerts ---

func _show_alerts(list: Array) -> void:
	var want := list.map(func(a): return int(a.place))
	for id in _alerts.keys():
		if not id in want:
			_alerts[id].queue_free()
			_alerts.erase(id)
	for a in list:
		var id := int(a.place)
		if _alerts.has(id) or id < 0: continue
		for p in map.places:
			if int(p.id) != id: continue
			var g := Mesher.new()
			var c := Geo.rect(p.rect).get_center()
			var col := Color("#ff3b30") if a.get("kind", "") != "power" else Color("#a35bff")
			var top: float = p.floors * Geo.FLOOR_H + 6
			g.drum(Vector3(0, 0, 0), 0.0, 1.8, 2.8, 4, col, Mesher.GLOW)
			g.drum(Vector3(0, 2.8, 0), 1.8, 0.0, 1.2, 4, col, Mesher.GLOW)
			g.drum(Vector3(0, 4.0, 0), 0.22, 0.22, 60, 4, col, Mesher.GLOW)
			var mi := g.instance(_scene, "Alert%d" % id)
			mi.position = Vector3(c.x, top, c.y)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_alerts[id] = mi


func _process(dt: float) -> void:
	_clock += dt
	weather.tick(dt)
	set_time(_minute)
	animate(_clock)
	for c in _cars.values(): c.advance(dt / maxf(tick_seconds, 0.001), _clock, dt)
	for f in _people.values():
		var seen: bool = (f.room < 0 or _open.has(f.room / 2)) and not _riding.has(f.id)
		if f.visible != seen: f.visible = seen
		var share := dt / maxf(tick_seconds, 0.001)
		if not seen:   # out of sight, so only remember how far they have come
			f.owed += share
			continue
		f.advance(share + f.owed, _clock, _people_scale if f.room < 0 else minf(_people_scale, 1.25), dt)
		f.owed = 0.0


func animate(t: float) -> void:
	for l in _lamps.values(): l.light_energy = night * 2.4
	for s in _smoke:
		var k := fposmod(t * 0.12 + s.phase, 1.0)
		s.node.position = s.from + Vector3(sin(k * 5 + s.phase * 9) * 0.6 + k * 4, k * 11, 0)
		s.node.scale = Vector3.ONE * (0.5 + sin(k * PI) * 1.5)
	for a in _alerts.values(): a.rotation.y = t * 1.5
