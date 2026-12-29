class_name CityView
extends Node3D
## Draws a map and the latest snapshots. It reads both and changes neither.

var map: Dictionary
var pal: Dictionary            # sky and sea for the whole city
var _themes := {}              # district id -> its own palette
var falling: Array = []      # buildings coming down right now
var _sites := {}             # place id -> how far the work on a fallen building has got, as Building wants it
var _shaking: Array = []     # and those about to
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
var _goods := {}            # place id -> what is really inside: stock, food, beds
var _wrecks := {}           # place id -> its smashed furniture, [room kind, number]
var _shell := {}            # flat -> the building it is in
var _flats := {}            # building -> its flats
var _panes := {}            # flat or stairwell -> its window glass
var levels := {}            # building -> the floor to look into while it is open
var _shown := {}            # building -> the floor it was drawn open at
var _paint := {}            # building -> the colour of its walls, once somebody asked
var _holes := {}            # place id -> its broken wall tiles
var _open := {}             # place ids shown with their walls down
var _pool_mat := ShaderMaterial.new()
var _people_scale := 1.0
var weather := Weather.new()
var zones := PowerZones.new()
var deeds := PowerDeeds.new()
var flames := Flames.new()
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
	if flames.get_parent() == null: add_child(flames)
	flames.clear()
	_riding.clear()
	_alerts.clear()
	_tape.clear()
	_lamps.clear()
	_smoke.clear()
	damage.clear()
	_open.clear()
	_goods.clear()
	_holes.clear()
	_paint.clear()
	_wrecks.clear()
	_draw_beyond()
	_draw_ground()
	_draw_props()
	for q in [_shell, _flats, _panes, levels, _shown]: q.clear()
	for p in m.places:
		if not p.has("tower"): continue
		_shell[int(p.id)] = int(p.tower)
		if not _flats.has(int(p.tower)): _flats[int(p.tower)] = []
		_flats[int(p.tower)].append(int(p.id))
	for p in m.places: _draw_place(p, 0)
	weather.turn("clear", true)
	zones.update([])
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
	var hoses := []
	for q in s.get("people", []):
		if q.has("spray"): hoses.append([int(q.id), Vector3(q.spray[0], 0.2, q.spray[1])])
	flames.show_scene(s.get("fires", []), s.get("marks", []), hoses, func(id, x, z):
		for p in map.places:
			if int(p.id) != id: continue
			if _open.has(_shell.get(id, id)): return 0.0
			return Roofs.height(p.roof, p.rect, x, z) if p.has("roof") else float(p.floors * Geo.FLOOR_H)
		return 0.0, s.get("charred", []))
	var before := _goods
	_goods = s.get("goods", {})
	var seen := _open.duplicate()
	for id in _holes:
		if not _holes[id].is_empty(): seen[id] = true
	for id in seen:   # somebody bought something while we were looking in
		if _flats.get(id, []).any(func(n): return before.get(n, {}) != _goods.get(n, {})): set_damage(id, damage.get(id, 0))
		if _houses.has(id) and before.get(id, {}) != _goods.get(id, {}): set_damage(id, damage.get(id, 0))
	var now := {}
	var broken := {}   # damage is either a whole building's state or the wall tiles that are gone
	for id in s.get("damage", {}):
		if s.damage[id] is Array: broken[int(id)] = s.damage[id].map(func(t): return [int(t[0]), int(t[1]), int(t[2]) if t.size() > 2 else 0] if t is Array else [t.x, t.y, 0])
		else: now[int(id)] = int(s.damage[id])
	var held: Array = s.get("held", [])      # fell in this very tick, and the viewer has not got there yet
	for id in _houses.keys():                # with every hole it had
		if now.get(id, 0) == 2 and damage.get(id, 0) != 2 and smooth: _bring_down(id)
	for id in _houses.keys() + _shell.keys():
		if _shell.get(id, id) in held: continue
		var smashed: Array = s.get("wrecks", {}).get(id, [])
		if broken.get(id, []) == _holes.get(id, []) and smashed == _wrecks.get(id, []): continue
		_holes[id] = broken.get(id, [])
		_wrecks[id] = smashed
		var shell: int = _shell.get(id, id)
		set_damage(shell, damage.get(shell, 0))
	for id in _houses.keys():
		var want: int = now.get(id, 0)
		var site: Array = s.get("sites", {}).get(id, [0.0, 0, 0])
		if (want != damage.get(id, 0) or site != _sites.get(id, [0.0, 0, 0])) and id not in held:
			_sites[id] = site
			set_damage(id, want)
	for id in _shaking: if id not in s.get("groaning", []) and _houses.has(id): _houses[id].position = Vector3.ZERO
	_shaking = s.get("groaning", [])
	zones.update(s.get("zones", []))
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
		var high: float = q.get("high", 0.0)    # metres above the ground: on a roof, or in the air
		q.aloft = high > 0.0 and high - _ground_at(q.pos[0], q.pos[1]) > 0.3
		for w in q.get("way", [q.pos]): way.append(Vector3(w[0], 0.17 + (w[2] if w.size() > 2 else high + int(q.get("level", 0)) * Geo.FLOOR_H), w[1]))
		_people[id].update(q, way, smooth and not q.get("jumped", false))
		var foe: int = q.get("facing", -1)
		_people[id].foe = _people.get(foe) if here.has(foe) else null


## Height of whatever is under a point: a roof, or the street. Only asked for people who are off the ground.
func _ground_at(x: float, y: float) -> float:
	for p in map.places:
		if p.has("roof") and Geo.rect(p.rect).has_point(Vector2(x, y)): return Roofs.height(p.roof, p.rect, x, y)
	return 0.0


func _show_cars(list: Array, smooth: bool) -> void:
	_riding.clear()
	var here := {}
	for q in list:
		var id := int(q.id)
		here[id] = true
		if int(q.get("driver", -1)) >= 0: _riding[int(q.driver)] = true
		for rider in q.get("riders", []): _riding[int(rider)] = true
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
func show_power(e: Dictionary) -> void: deeds.show_use(e, _people)


## Somebody's power wakes.
func show_waking(who: int, colour: Color) -> void:
	if _people.has(who): deeds.wakes(_people[who], colour)


## Draws what somebody just did with a cataloged power, on the people it happened to.
func show_deed(e: Dictionary) -> void:
	deeds.show_one(e, _people)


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
	if d.move == "shoot": flash(from, to if d.hit else to + (to - from).normalized() * 6.0 + Vector3.UP * 0.4)
	if d.hit and d.move in ["strike", "shove", "throw", "shoot"]: _burst(to, 0.35 + float(d.dmg) * 0.02)


## A car hits somebody.
func show_crash(e: Dictionary) -> void:
	if not _people.has(e.who[1]): return
	var who: Figure = _people[e.who[1]]
	who.play("hurt")
	_burst(who.position + Vector3.UP * who.scale.y, 0.35 + float(e.d.harm) * 0.02)


## A word at the spot where a shot went.
func mark(at: Vector3, text: String, colour: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = colour
	l.outline_size = 14
	l.font_size = 64
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_scene.add_child(l)
	l.position = at + Vector3.UP * 0.3
	create_tween().tween_callback(l.queue_free).set_delay(0.7)


func flash(a: Vector3, b: Vector3, seconds := 0.15, thick := 0.05) -> void:
	var g := Mesher.new()
	g.box(Vector3(0, 0, 0), Vector3(thick, thick, a.distance_to(b)), Color("#ffe9a0"), Mesher.GLOW)
	var mi := g.instance(_scene, "Shot")
	mi.look_at_from_position((a + b) / 2, b)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	create_tween().tween_callback(mi.queue_free).set_delay(seconds)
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


## Out in the street, or in a building whose walls are down.
func shows(f: Figure) -> bool:
	if f.room < 0 or f.seen.get("high", 0.0) > 0.0: return true
	var shell: int = _shell.get(f.room / 2, f.room / 2)
	if _open.has(shell) and _shown.get(shell, 0) == int(f.seen.get("level", 0)): return true
	var on := int(f.seen.get("level", 0))      # through the hole in the wall
	return ([shell] + _flats.get(shell, [])).any(func(n): return _holes.get(n, []).any(func(t): return t[2] == on))


func car_of(id: int) -> Car: return _cars.get(id)


## A fight is on screen, or no longer. While one is, thrown cars wait for it to show them.
func watch_cars(on: bool) -> void:
	Car.watched = on
	if not on: for c in _cars.values(): c.let_go()


func figure_of(id: int) -> Figure: return _people.get(id)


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


## What the outside of this place is painted.
func wall_colour(id: int) -> Color:
	id = _shell.get(id, id)
	for p in map.places:
		if int(p.id) != id: continue
		if not _paint.has(id): _paint[id] = Building.tower(p, _look(p), int(map.seed), 0).wall
		return _paint[id]
	return Color("#b5654a")


## Shows one thing breaking at once, at the moment a body goes through it.
func smash(id: int, tile: Array, room: String, n: int) -> void:
	var list: Dictionary = _holes if n < 0 else _wrecks
	var one: Array = [int(tile[0]), int(tile[1]), int(tile[2])] if n < 0 else [room, n]
	if one in list.get(id, []): return
	list[id] = list.get(id, []) + [one]
	id = _shell.get(id, id)
	set_damage(id, damage.get(id, 0))


func set_damage(id: int, state: int) -> void:
	damage[id] = state
	for p in map.places:
		if int(p.id) == id: _draw_place(p, state)


## It falls before the viewer's eyes.
func _bring_down(id: int) -> void:
	var p: Dictionary = map.places.filter(func(q): return int(q.id) == id)[0]
	if _open.erase(id): set_damage(id, damage.get(id, 0))     # seen from outside
	var old: Node3D = _houses[id]
	old.position = Vector3.ZERO
	_houses.erase(id)
	_lamps.erase(id)
	_scene.remove_child(old)
	for n in [id] + _flats.get(id, []):
		_holes.erase(n)
		_wrecks.erase(n)
	set_damage(id, 2)
	var it := FallingBuilding.new()
	it.name = "Falling%d" % id
	var walls: Array = _look(p).walls
	it.setup(old, _houses[id], Geo.rect(p.rect), Geo.FLOOR_H * int(p.floors) + 1.5, Color(walls[id % walls.size()]), id)
	_scene.add_child(it)
	falling.append(it)


## Lowers the walls of these places and raises all others.
func open_places(ids: Array) -> void:
	var want := {}
	for id in ids: want[_shell.get(int(id), int(id))] = true
	var change := []
	for id in _houses:
		if want.has(id) != _open.has(id) or want.has(id) and _flats.has(id) and _shown.get(id, 0) != levels.get(id, 0): change.append(id)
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
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.1
	_env.adjustment_saturation = 1.22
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
	add_child(zones)
	add_child(deeds)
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
	_env.ambient_light_color = Color("#7d8cc8").lerp(Color("#b4c8ea"), day).lerp(Color("#a3a2d0"), low * 0.7)
	_env.ambient_light_energy = lerpf(0.46, 0.5, day)
	_sun.light_color = Color("#8fa6f0").lerp(Color("#fff0d2"), day).lerp(Color("#ffc08a"), low * 0.9)
	_sun.light_energy = lerpf(0.4, 1.2, day) + low * 0.25
	_sun.light_energy *= 1.0 - air.gloom * 0.62 - air.haze * 0.15
	_sun.light_color = _sun.light_color.lerp(Color("#ffd48a"), air.warm * day * 0.6).lerp(Color("#c3d0e6"), air.gloom * 0.7)
	_sun.shadow_opacity = 1.0 - air.gloom * 0.45 - air.haze * 0.3
	_env.ambient_light_energy += weather.flash * 0.9 + air.haze * 0.12
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_sun.light_energy *= lerpf(1.0, 0.52, day)   # this renderer adds light up differently
		_env.ambient_light_energy *= lerpf(1.0, 0.84, day)
	var swing := clampf((hour - 12.0) / 6.0, -1, 1) if up > -0.1 else 0.4
	_sun.rotation = Vector3(-lerpf(0.45, 0.95, clampf(up, 0, 1) if up > -0.1 else 0.8), 0.6 + swing * 0.9, 0)
	night = maxf(1.0 - smoothstep(0.0, 0.45, up), air.gloom * 0.7)   # lights come on under a dark sky
	for mat in [Mesher.material(), _pool_mat]: mat.set_shader_parameter("night", night)
	Mesher.material().set_shader_parameter("wet", air.wet)
	Mesher.material().set_shader_parameter("white", air.white)


## Keeps the scenery out of the way of the camera, and people easy to spot from high up.
func follow_camera(cam: GodCamera) -> void:
	_sun.directional_shadow_max_distance = clampf(cam.reach * 2.2 + 30.0, 90.0, 400.0)   # sharp shadows up close
	_env.fog_depth_begin = lerpf(cam.reach + 110, cam.reach * 0.75, weather.now.haze)
	_env.fog_depth_end = lerpf(cam.reach + 620, cam.reach * 1.35 + 75, weather.now.haze)
	weather.follow(cam.focus, cam.reach, _roofs_over(cam.focus) if weather.now.rain > 0.02 else [])
	_people_scale = clampf(cam.reach / 45.0, 1.0, 3.2)


# --- the land around the city. Nobody lives out here, so there are no buildings. ---

func _draw_beyond() -> void:
	var w: float = map.size[0]
	var land: float = map.water[1] if not map.water.is_empty() else float(map.size[1])
	var g := Mesher.new()
	var grass := Color(pal.ground).lerp(Color(pal.sky), 0.08).darkened(0.2)
	var south := land if not map.water.is_empty() else land + 900
	g.box(Vector3(w / 2, -0.2, (south - 900) / 2), Vector3(3600, 0.1, south + 900), grass, Mesher.GRAIN)
	if not map.water.is_empty(): g.box(Vector3(w / 2, -1.5, land + 700), Vector3(3600, 0.1, 1400), Color("#3f8fa8"))
	var edge := maxf(w, land) / 2
	var gate: float = map.get("gate", -1.0)   # the road out of the city, for whoever comes from outside
	if gate >= 0.0:
		g.box(Vector3(gate, -0.11, -300), Vector3(8, 0.1, 600), Palettes.ROAD, Mesher.GRAIN)
		for i in 70: g.box(Vector3(gate, -0.05, -5 - i * 6.0), Vector3(0.18, 0.02, 2.2), Color("#e9e0c0"))
	for i in 46:   # hills and trees
		var luck := float(hash([map.seed, i]) % 1000) / 1000.0
		var turn := TAU * i / 46.0
		var at := Vector3(w / 2 + cos(turn) * (edge + 190 + luck * 170), -4, land / 2 + sin(turn) * (edge + 190 + luck * 170))
		if not map.water.is_empty() and at.z > land - 75: continue
		if gate >= 0.0 and at.z < 0 and absf(at.x - gate) < 85: continue
		g.blob(at, Vector3(60 + luck * 50, 18 + luck * 34, 60 + luck * 40), grass.darkened(0.06 + luck * 0.1), i)
	for i in 260:
		var a := float(hash([map.seed, i, "x"]) % 10000) / 10000.0
		var b := float(hash([map.seed, i, "z"]) % 10000) / 10000.0
		var at := Vector3(w / 2 + (a - 0.5) * (w + 330), -0.15, land / 2 + (b - 0.5) * (land + 330))
		if Rect2(-9, -9, w + 18, land + 18).has_point(Vector2(at.x, at.z)): continue
		if not map.water.is_empty() and at.z > land - 6: continue
		if gate >= 0.0 and at.z < 0 and absf(at.x - gate) < 9: continue
		var leaf := Color(pal.leaf[i % 3])
		g.drum(at, 0.3, 0.2, 2.4, 5, Color("#7a5a44"))
		g.blob(at + Vector3(0, 3.8, 0), Vector3(1.9, 2.2, 1.9) * (0.8 + a * 0.5), leaf, i)
	g.instance(_scene, "Beyond")


# --- ground ---

func _draw_ground() -> void:
	var g := Mesher.new()
	var w: float = map.size[0]
	var depth: float = map.size[1]
	var land: float = map.water[1] if not map.water.is_empty() else depth
	g.box(Vector3(w / 2, -0.03, land / 2), Vector3(w, 0.06, land), Palettes.ROAD, Mesher.GRAIN)
	if land < depth:
		g.box(Vector3(w / 2, -0.8, land - 0.4), Vector3(w, 1.5, 1.0), Palettes.CONCRETE)
		for i in 40:  # little waves
			var r := float(hash([map.seed, i]) % 1000) / 1000.0
			g.box(Vector3(fmod(i * 7.3 + r * 9, w), -1.43, land + 9 + r * (depth - land - 11)), Vector3(1.5 + r * 2, 0.04, 0.22), Color("#8fd0d8"))
		g.box(Vector3(w / 2, 0.05, land + 4), Vector3(w, 0.1, 8), Palettes.CONCRETE)
	for b in map.blocks:
		var r := Geo.rect(b.rect)
		var c := r.get_center()
		g.box(Vector3(c.x, 0.07, c.y), Vector3(r.size.x, 0.16, r.size.y), Palettes.WALKWAY, Mesher.PAVING)
		var inner := r.grow(-Geo.WALK)
		g.box(Vector3(c.x, 0.1, c.y), Vector3(inner.size.x, 0.12, inner.size.y), Color(_look_at(c).ground) if b.kind == "park" else Palettes.ALLEY, Mesher.GRAIN)
	for y in map.get("yards", []):
		var r := Geo.rect(y.rect)
		var c := r.get_center()
		g.box(Vector3(c.x, 0.13, c.y), Vector3(r.size.x, 0.12, r.size.y), Color(_look_at(c).ground), Mesher.GRAIN)
	for p in map.places:
		if p.style == "house":
			var r := Geo.rect(p.rect)
			g.box(Vector3(r.get_center().x, 0.12, r.get_center().y), Vector3(r.size.x + 1.8, 0.12, r.size.y), Color(_look(p).ground), Mesher.GRAIN)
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
					g.box(Vector3(from + x, 0.13, y * 2 + 1), Vector3((x - from) * 2, 0.13, 2.02), Color("#ddd2b8"), Mesher.PAVING)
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
			"fountain":
				g.drum(Vector3.ZERO, 2.6, 2.5, 0.6, 12, Palettes.CONCRETE)
				g.drum(Vector3(0, 0.55, 0), 2.2, 2.2, 0.08, 12, Color("#5fb8d0"))
				g.drum(Vector3(0, 0.5, 0), 0.35, 0.25, 1.5, 8, Palettes.CONCRETE)
				g.drum(Vector3(0, 1.9, 0), 0.5, 1.1, 0.3, 10, Palettes.CONCRETE)
				g.drum(Vector3(0, 2.18, 0), 0.95, 0.95, 0.06, 10, Color("#8fd8e6"))
	for k in parts: parts[k].instance(_scene, "Props%d_%d" % [k.x, k.y]).set_instance_shader_parameter("thins", 1.0)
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
	if _flats.has(id): return _draw_tower(p, state, node)
	if _open.has(id) and state < 2:
		_inside(p, node)
		var lamp := OmniLight3D.new()   # the lights are on, so you can see in at night
		var r := Geo.rect(p.rect)
		lamp.position = Vector3(r.get_center().x, 5.5, r.get_center().y)
		lamp.omni_range = 15.0
		lamp.omni_attenuation = 0.7
		lamp.light_color = Color("#ffd9a0")
		node.add_child(lamp)
		_lamps[id] = lamp
		return
	Building.make(p, _look(p), int(map.seed), state, _holes.get(id, []), _sites.get(id, [0.0, 0, 0])).instance(node, "Mesh").set_instance_shader_parameter("thins", 1.0)
	if state < 2 and not _holes.get(id, []).is_empty():
		_inside(p, node)      # what a broken wall lets you see
		var lamp := OmniLight3D.new()
		var r := Geo.rect(p.rect)
		lamp.position = Vector3(r.get_center().x, 2.7, r.get_center().y)
		lamp.omni_range = 9.0
		lamp.omni_attenuation = 0.7
		lamp.light_color = Color("#ffd9a0")
		node.add_child(lamp)
		_lamps[id] = lamp
	if _lit != null: _light(id, _lit.has(id))
	if state < 2: _sign(p, node)
	if state == 1: _add_smoke(p, node)


func _inside(p: Dictionary, node: Node3D) -> void:
	var id := int(p.id)
	var walls: Array = _look(p).walls
	Interior.make(map, p, Color(walls[id % walls.size()]).lightened(0.25), _goods.get(id, {}), _holes.get(id, []), _wrecks.get(id, [])).instance(node, "Inside").set_instance_shader_parameter("thins", 1.0)
	node.get_node("Inside").set_instance_shader_parameter("indoors", 1.0)


## The places we can look into, nearest first, as x, z, x, z, and how high their roof is. No rain falls there.
func _roofs_over(at: Vector3) -> Array:
	var out := []
	for p in map.places:
		var id := int(p.id)
		if not _houses.has(id) or not (_open.has(id) or not _holes.get(id, []).is_empty()) or damage.get(id, 0) >= 2: continue
		var r := Geo.rect(p.rect)
		out.append([r.get_center().distance_to(Vector2(at.x, at.z)), Vector4(r.position.x, r.position.y, r.end.x, r.end.y), 500.0 if _open.has(id) else p.floors * Geo.FLOOR_H])      # with its roof off, rain above it would look like rain inside
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out


func _flat_inside(q: Dictionary, shell: int, level: int, node: Node3D) -> void:
	var walls: Array = _look(q).walls
	var n := int(q.id)
	var mi := Interior.make(map, q, Color(walls[shell % walls.size()]).lightened(0.25), _goods.get(n, {}), _holes.get(n, []).filter(func(t): return t[2] == level), _wrecks.get(n, []), level).instance(node, "Inside%d_%d" % [n, level])
	mi.set_instance_shader_parameter("thins", 1.0)
	mi.set_instance_shader_parameter("indoors", 1.0)


## A building with real floors. Every flat has its own light, and when it is open the floors above the chosen one are off.
func _draw_tower(p: Dictionary, state: int, node: Node3D) -> void:
	var id := int(p.id)
	var open: bool = _open.has(id) and state < 2
	var level: int = clampi(levels.get(id, 0), 0, int(p.floors) - 1)
	_shown[id] = level
	var broken: Array = _holes.get(id, []).duplicate()
	for n in _flats[id]: broken.append_array(_holes.get(n, []))
	var b := Building.tower(p, _look(p), int(map.seed), state, level if open else -1, broken, _sites.get(id, [0.0, 0, 0]))
	if not b.g.v.is_empty(): b.g.instance(node, "Mesh").set_instance_shader_parameter("thins", 1.0)
	for room in b.panes:
		if b.panes[room].v.is_empty(): continue
		var mi: MeshInstance3D = b.panes[room].instance(node, "Panes%d" % room)
		mi.set_instance_shader_parameter("thins", 1.0)
		mi.set_instance_shader_parameter("awake", 1.0 if _lit == null or _lit.has(room / 2) else 0.0)
		_panes[room / 2] = mi
	if not open:
		for q in map.places:       # what a broken wall lets you see, on every floor that has one
			if int(q.id) != id and q.get("tower", -1) != id or state >= 2: continue
			var n := int(q.get("level", 0))
			if int(q.id) != id and broken.any(func(t): return t[2] == n): _flat_inside(q, id, n, node)
			elif int(q.id) == id:
				var all := {}
				for t in broken: all[t[2]] = true
				for each in all: _flat_inside(q, id, each, node)
		return
	for q in map.places:
		if int(q.id) != id and not (q.get("tower", -1) == id and int(q.level) == level): continue
		_flat_inside(q, id, level, node)
	var lamp := OmniLight3D.new()
	var r := Geo.rect(p.rect)
	lamp.position = Vector3(r.get_center().x, 5.5 + level * Geo.FLOOR_H, r.get_center().y)
	lamp.omni_range = 19.0
	lamp.omni_attenuation = 0.7
	lamp.light_color = Color("#ffd9a0")
	node.add_child(lamp)
	_lamps[id] = lamp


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
	if _panes.has(id) and is_instance_valid(_panes[id]): _panes[id].set_instance_shader_parameter("awake", 1.0 if on else 0.0)
	if not _houses.has(id) or _flats.has(id): return
	var mesh := _houses[id].get_node_or_null("Mesh") as MeshInstance3D
	if mesh: mesh.set_instance_shader_parameter("awake", 1.0 if on else 0.0)
	if _lamps.has(id) and not _open.has(id): _lamps[id].visible = on


func _sign(p: Dictionary, node: Node3D) -> void:
	if p.group == "home": return
	var words: String = {police = "POLICE", clinic = "CLINIC", hospital = "HOSPITAL", firehouse = "FIRE STATION", school = "SCHOOL", cityhall = "CITY HALL"}.get(p.style if not p.name.begins_with("the empty ") else "", p.name.trim_prefix("the ").to_upper())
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
	elif p.floors == 1: at.y = Geo.FLOOR_H + 1.0   # stands on the edge of the roof, clear of the awning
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
		var p: Dictionary = map.places[_shell.get(id, id)]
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
			var top: float = map.places[_shell.get(id, id)].floors * Geo.FLOOR_H + 6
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
	zones.tick(dt)
	flames.tick(dt, _people)
	deeds.tick(dt)
	set_time(_minute)
	animate(_clock)
	for c in _cars.values(): c.advance(dt / maxf(tick_seconds, 0.001), _clock, dt)
	for f in _people.values():
		var seen: bool = shows(f) and not _riding.has(f.id)
		var drawn: bool = seen and not f.doubled   # a fighter has a jointed double, but still has to keep up
		if f.visible != drawn: f.visible = drawn
		var share := dt / maxf(tick_seconds, 0.001)
		if not seen:   # out of sight, so only remember how far they have come
			f.owed += share
			continue
		f.advance(share + f.owed, _clock, _people_scale if f.room < 0 else minf(_people_scale, 1.25), dt)
		f.owed = 0.0
	for f in _people.values():
		var by: Figure = _people.get(int(f.seen.get("borne", -1)))
		if by and f.visible: f.lie_in_arms(by)


func animate(t: float) -> void:
	falling = falling.filter(func(f): return is_instance_valid(f) and not f.is_queued_for_deletion())
	for id in _shaking:          # it groans
		if _houses.has(id): _houses[id].position = Vector3(sin(t * 61.0 + id), 0, cos(t * 53.0 + id)) * 0.035
	for l in _lamps.values(): l.light_energy = night * 2.4
	for s in _smoke:
		var k := fposmod(t * 0.12 + s.phase, 1.0)
		s.node.position = s.from + Vector3(sin(k * 5 + s.phase * 9) * 0.6 + k * 4, k * 11, 0)
		s.node.scale = Vector3.ONE * (0.5 + sin(k * PI) * 1.5)
	for a in _alerts.values(): a.rotation.y = t * 1.5
