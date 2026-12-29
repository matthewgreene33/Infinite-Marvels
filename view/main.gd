extends Node3D
## The living district. Watch it, fly around it, tap anyone or anything to ask why.
## On its own it plays director: calm days pass quickly from above, and it drops to the street for a robbery.

const SPEEDS := [["Pause", 0.0], ["Live", 0.2], ["x10", 2.0], ["x300", 60.0], ["Days", 900.0], ["Years", 1000000.0]]

var live := Live.new()
var city := CityView.new()
var cam := GodCamera.new()
var panel := InfoPanel.new()
var talk := TalkView.new()    # what people say, over their heads
var daily: Daily              # what the director shows when nothing is on fire
const SPOKEN := true           # the spoken lines are checked by tools/check_voices.gd
var clock := Label.new()
var caption := Label.new()
var bar := HFlowContainer.new()
var watch := Button.new()
var buttons: Array = []
var auto := true
var chosen := 2
var story_time := 0          # events already shown
var opened: Array = []       # places the viewer opened
var follow := -1
var scene_until := 0         # keep the camera on a crime until this tick
var scene_place := -1
var scene_turn := 0.0
var marvel := {}             # the power, awakening or death the camera is showing: {ev, left, drawn}
var next_marvels: Array = [] # the ones that happened at the same time and wait their turn
var caption_left := 0.0
var waiting: Array = []      # event ids still to be captioned
var ring: FightScene         # the fight being shown up close, if there is one
var bout: LiveFight          # or the one on the live clock, with the city's side of it
var clash: CityFight
var _owed := 0.0
var fallen := {}             # stand-ins for people still on the ground after a fight: id -> Fighter


func _ready() -> void:
	add_child(city)
	add_child(cam)
	cam.current = true
	cam.tapped.connect(_on_tap)
	cam.touched.connect(func(): if auto: _set_auto(false))
	panel.live = live
	panel.closed.connect(_close_panel)
	panel.go_to.connect(_go_to)
	_suit_screen()
	get_window().size_changed.connect(_suit_screen)
	_build_ui()
	daily = Daily.new(self)
	clock.get_parent().add_child(daily.card())
	open(int(_arg("--seed", "12")))


## Bigger buttons and lighter drawing on a phone, in an app or a browser.
func _suit_screen() -> void:
	var win := get_window()
	var dots := Vector2(win.size) / maxf(DisplayServer.screen_get_scale(), 1.0)
	var small := minf(dots.x, dots.y) < 600.0
	win.content_scale_size = Vector2i(dots * 1.45) if small else Vector2i(1280, 720)
	cam.keep_aspect = Camera3D.KEEP_WIDTH if dots.y > dots.x else Camera3D.KEEP_HEIGHT
	if OS.has_feature("web") or OS.has_feature("mobile"):
		win.scaling_3d_scale = 0.75 if small else 1.0
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		city.lighter()


func _arg(key: String, otherwise: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(key)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else otherwise


func open(s: int, size := "") -> void:
	if size == "": size = live.w.map.size if live.w else _arg("--size", "small")
	live.start(s, size, true)      # apartment buildings with real floors, in every size but small
	live.run_to(live.w.HOUR * 7)
	if SPOKEN: talk.start(self)
	city.show_map(live.w.to_im_map())
	cam.frame_map(city.map)
	cam.look(cam.focus, maxf(190.0, city.map.size[0] * 0.85), 0.6, 0.66)
	story_time = live.w.events.size()
	opened = []
	follow = -1
	scene_place = -1
	waiting.clear()
	_stop_fight()
	for id in fallen: fallen[id].queue_free()
	fallen.clear()
	panel.hide()
	_set_auto(true)
	daily.stop()
	_introduce()
	city.apply_snapshot(live.snapshot(), false)


## A new city opens on two people who already have a power: one who helps, and one who is after something.
func _introduce() -> void:
	for sort in [["protect"], ["profit", "rule"]]:
		var some: Array = live.w.events.filter(func(e): return e.kind == "has_power" and e.d.choice in sort and live.w.people[e.who[0]].status == "free")
		if some.is_empty(): continue
		next_marvels.append(some.reduce(func(a, b): return b if b.d.strength > a.d.strength else a).id)


# --- time ---

func _process(dt: float) -> void: tick_view(minf(dt, 0.1))


func tick_view(dt: float) -> void:
	Mesher.material().set_shader_parameter("clear_at", Vector3.ZERO)      # only a close shot asks for it
	if ring == null and bout == null and city.falling.is_empty(): _look_for_fight()
	live.waits = ring != null or bout != null
	if bout:
		_show_bout(dt)
		return
	if ring:
		_show_fight(dt)
		return
	if auto: _direct(dt)
	city.tick_seconds = 1.0 / maxf(live.speed, 0.0001)
	live.halt_on = ["fire_starts", "power", "awakened", "second_power", "power_surge", "fight_start", "death", "groans", "collapse"] if auto and live.speed <= 3000.0 else []
	var steps := live.advance(dt)
	if steps > 0:
		var s := live.snapshot()
		if live.speed > 3000.0: s.minute_of_day = 12 * 60   # no strobe light when years fly by
		city.apply_snapshot(s, live.speed <= 12.0)
		_tell()
	_lift_fallen()
	if follow >= 0:
		if cine: _shot([follow] + company, dt)
		else:
			cam.focus = cam.focus.lerp(city.person_pos(follow), 1.0 - exp(-4.0 * dt))
			_open_places()
	cam.h_offset = lerpf(cam.h_offset, cam.reach * 0.13 if panel.visible and get_viewport().get_visible_rect().size.x > 900 else 0.0, 1.0 - exp(-4.0 * dt))
	_finish_view(dt)


func _finish_view(dt: float) -> void:
	city.follow_camera(cam)
	if SPOKEN: talk.tick(dt)
	clock.text = "Day %d   %s" % [live.w.day() + 1, live.story.clock(live.w.tick)]
	caption_left -= dt
	_show_caption()
	caption.get_parent().modulate.a = clampf(caption_left, 0.0, 1.0)
	if panel.visible and get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y: caption.get_parent().modulate.a = 0.0   # the panel covers it on a phone


## New events wait their turn as captions. When time runs fast, only the weightiest one is shown.
func _tell() -> void:
	var fresh := []
	for i in range(story_time, live.w.events.size()):
		var e: Dictionary = live.w.events[i]
		if SPOKEN: _let_talk(e)
		if ring and e.kind in ["death", "came_down"] and ring.cast.has(e.who[0]): continue      # the scene is not that far yet
		if e.kind in ["power", "awakened", "second_power", "power_surge", "death"] and auto and live.speed <= 3000.0:
			next_marvels.append(i)
			if e.kind == "death": next_marvels.push_front(next_marvels.pop_back())
			continue
		if e.kind in PowerDeeds.KINDS and live.speed <= 12.0: city.show_deed(e)
		if e.d.has("fx") and live.speed <= 12.0: city.show_power(e)
		if e.kind == "car_hit" and live.speed <= 12.0 and not (ring and ring.cast.has(e.who[1])): city.show_crash(e)
		if e.kind == "collapse" and live.speed <= 12.0: waiting = []       # nothing else matters now
		if e.kind == "moves_in" and e.t == live.w.tick and live.speed <= 12.0 and live.w.events[e.causes[0]].kind == "collapse": continue      # all of them at once: the panel lists them
		if e.kind == "fight_move" or ring and ring.group.any(func(g): return g.start == i): continue
		if e.kind == "blow":
			if ring and ring.mine(e): continue   # the scene shows it and says it when it lands
			if live.speed <= 12.0: city.show_blow(e)
			if e.d.small: continue
		if ring and _in_ring(e): continue
		if bout and e.kind == "blow": continue          # seen as it lands, and said there
		if ring and ring.mine(e) and e.kind in ["react", "brake", "fight_call", "fight_law"] and not _on_screen(e.who[0]): continue
		var tint := InfoPanel.tint_of(e.kind)
		fresh.append([i, 4 if e.kind == "death" else 3 if tint in [InfoPanel.TINT.crime, InfoPanel.TINT.police, InfoPanel.TINT.mask, InfoPanel.TINT.power, InfoPanel.TINT.above] else (2 if tint == InfoPanel.TINT.hurt else 1)])
	story_time = live.w.events.size()
	if fresh.any(func(q): return live.w.events[q[0]].kind == "collapse"): caption_left = 0.0
	if fresh.is_empty() or live.speed > 3000.0: return
	if live.speed > 12.0:
		fresh.sort_custom(func(a, b): return a[1] > b[1])
		waiting = [fresh[0][0]] if fresh[0][1] > 1 or caption_left < 1.5 else waiting
		if fresh[0][1] > 1: caption_left = minf(caption_left, 0.0)
	else:
		for f in fresh: waiting.append(f[0])
		while waiting.size() > 5: waiting.pop_front()


## People are heard while time runs slowly enough to listen. The fight scene passes on what happens in the fight itself.
func _let_talk(e: Dictionary) -> void:
	if live.speed > 12.0 or e.t < live.w.tick - 1: return
	if bout and e.kind in ["blow", "fight"]:
		talk.heard(e)
	elif ring == null:
		if e.kind not in ["fight_start", "blow", "fight_move", "fight", "bystander", "broken_up", "car_thrown"]: talk.around(e, [])
	elif not (e.kind == "fight" and ring.group.any(func(g): return e.who == [g.a, g.b]) or ring.mine(e) and e.kind in ["blow", "fight_move", "bystander", "broken_up", "car_thrown"]): talk.around(e, ring.log)


## How much of the bottom of the screen the caption and the buttons take.
func low_edge() -> float:
	var low: Control = caption.get_parent().get_parent()
	return low.get_viewport_rect().size.y - (low.global_position.y if caption_left > 0.0 else bar.global_position.y if bar.visible else low.get_viewport_rect().size.y - 20.0)


## Whether the viewer can see this person well enough to be told what they do.
func _on_screen(id: int) -> bool:
	var at: Vector3 = city.person_pos(id) + Vector3.UP
	return cam.is_position_in_frustum(at) and cam.global_position.distance_to(at) < 45.0


func _show_caption() -> void:
	if waiting.is_empty() or caption_left > 3.0: return
	var id: int = waiting.pop_front()
	caption.text = live.story.line(live.w.events[id])
	caption.set_meta("event", id)
	(caption.get_parent().get_theme_stylebox("panel") as StyleBoxFlat).border_color = InfoPanel.tint_of(live.w.events[id].kind)
	caption_left = 3.0 + clampf(caption.text.length() * 0.035, 1.6, 4.0)   # the last 3 seconds may be cut short
	if ring: caption_left = minf(caption_left, 4.0)      # a fight moves on, and so do its lines


# --- the director ---

## Slows time for a few seconds beside someone who uses or finds a power, or who has died.
func _show_marvel(dt: float) -> void:
	var e: Dictionary = live.w.events[marvel.ev]
	var who: int = e.who[0]
	marvel.left -= dt
	_speed(1)
	live.speed = 0.12   # nearly still, so they stay where the power left them
	city.name_people({who: InfoPanel.tint_of(e.kind)})
	var inside: int = live.w.map.place_of(live.w.people[who].pos)   # a power can put them somewhere else
	opened = [inside] if inside >= 0 else []
	_glide(city.person_pos(who), 26, dt * 1.6, 0.75, PI if inside >= 0 and int(city.map.places[inside].facing) == 0 else 0.0)
	if marvel.left < 4.2 and not marvel.drawn:
		marvel.drawn = true
		if SPOKEN: talk.heard(e)
		if e.d.has("fx"): city.show_power(e)
		elif e.kind not in ["death", "has_power"]: city.show_waking(who, Color(live.first_glow(e).color))
	if marvel.left <= 0.0:
		marvel = {}
		if not next_marvels.is_empty(): return
		city.name_people({})
		opened = []
	_open_places()


# --- fights ---

## A fight is shown up close when time runs slowly enough to watch it.
func _look_for_fight() -> void:
	if not (auto and live.speed <= 3000.0 or not auto and live.speed > 0.0 and live.speed <= 0.2) or not marvel.is_empty(): return
	var f := live.fight_now()
	if f.is_empty() or city.figure_of(f.a) == null or city.figure_of(f.b) == null: return
	var group: int = f.get("group", f.id)
	if not f.has("old") and not live.w.brawl.live.has(group): return          # it starts with the next tick
	for id in [f.a, f.b]: _forget_fallen(id)
	daily.stop()
	_speed(1)
	city.name_people({})
	var inside: int = live.w.map.place_of(live.w.people[f.b].pos)
	opened = [inside] if inside >= 0 else []
	_open_places()
	if not f.has("old"):
		_start_bout(group)
		say(f.start)
		if SPOKEN: talk.bout_opening(f)
		return
	ring = FightScene.new()
	add_child(ring)
	ring.over.connect(_fight_over)
	ring.begin(f, self)
	for e in range(f.start, live.w.events.size()):
		if e in waiting: waiting.erase(e)
	say(f.start)


func _show_fight(dt: float) -> void:
	ring.drives = auto
	if live.speed > 2.0 and not auto:      # the viewer wants to move on
		_stop_fight()
		return
	city.tick_seconds = 6.0      # about as long as the fight takes to show one tick, so everybody else keeps walking
	if live.speed > 0.0: ring.tick(dt)
	_finish_view(dt)


# --- fights on the live clock ---

func _start_bout(group: int) -> void:
	clash = live.w.brawl.live[group]
	bout = LiveFight.new()
	add_child(bout)
	bout.drives = auto
	bout.stepper = _bout_step
	bout.begin(self, clash.arena)
	clash.watcher = bout.welcome
	_owed = 0.0


## One step of the live clock. When it has caught up with the city, the city takes its own tick.
func _bout_step() -> bool:
	if clash.one(): return true
	if not live.w.brawl.live.has(clash.group): return false
	fight_tick()
	return live.w.brawl.live.has(clash.group) and clash.one()


func _show_bout(dt: float) -> void:
	bout.drives = auto
	if live.speed > 2.0 and not auto:      # the viewer wants to move on
		_end_bout()
		return
	city.tick_seconds = 5.0          # everybody else keeps walking, a tick in the time it takes
	if live.speed > 0.0: _owed += dt
	while _owed >= LiveArena.DT and bout:
		_owed -= LiveArena.DT
		var before := clash.ran
		bout.tick()
		if clash.ran == before and not bout.held: _end_bout()
	_finish_view(dt)


func _end_bout() -> void:
	clash.watcher = Callable()
	scene_until = maxi(scene_until, live.w.tick)
	bout.done()
	bout.queue_free()
	bout = null
	_reset_lens()
	_open_places()


## Runs one tick of the simulation for the fight scene and returns what happened in it.
func fight_tick() -> Array:
	var known: int = live.w.events.size()
	live.step_watched()
	city.apply_snapshot(live.snapshot(), true)
	_tell()
	return live.w.events.slice(known)


func _in_ring(e: Dictionary) -> bool:
	return e.kind == "fight" and ring.group.any(func(g): return e.who == [g.a, g.b]) or ring.mine(e) and e.kind in ["bystander", "broken_up", "car_thrown", "car_lands"] or e.kind == "smashed" and (e.d.has("car") or e.causes.any(func(c): return ring.f.start in live.w.events[c].causes))   # the blow says it, when it lands


## Puts an event in the caption now, because the viewer is looking at it.
func say(id: int) -> void:
	waiting.push_front(id)
	caption_left = 0.0
	_show_caption()


func _fight_over() -> void:
	for id in ring.fallen:
		fallen[id] = ring.fallen[id]
		ring.fallen[id].reparent(self)
		if live.w.people[id].status == "dead":
			for e in range(ring.f.start, live.w.events.size()):
				if live.w.events[e].kind == "death" and live.w.events[e].who[0] == id: waiting.push_front(e)
	scene_place = maxi(scene_place, maxi(live.w.map.place_of(live.w.people[ring.f.b].pos), 0))
	scene_until = maxi(scene_until, live.w.tick)
	ring.queue_free()
	_reset_lens()


## Drops the scene part way, for example when the viewer speeds time up. The fight itself goes on.
func _stop_fight() -> void:
	if bout: _end_bout()
	if ring == null: return
	for id in ring.cast:
		var figure := city.figure_of(id)
		if figure:
			figure.stand_at(ring.cast[id].middle(), ring.cast[id].heading)
			figure.doubled = false
	ring.queue_free()
	_reset_lens()


func _reset_lens() -> void:
	city.watch_cars(false)
	ring = null
	Mesher.material().set_shader_parameter("clear_to", 0.0)
	Mesher.material().set_shader_parameter("clear_at", Vector3.ZERO)
	cam.fov = 40
	cam.h_offset = 0.0
	cam.v_offset = 0.0


## People who went down stay as they fell until the simulation has them get up or carried away.
func _lift_fallen() -> void:
	for id in fallen.keys():
		var figure := city.figure_of(id)
		if figure and figure.seen.act in ["down", "dead"] and city.shows(figure) and cam.reach < 60.0:
			fallen[id].visible = true
			figure.doubled = true
		elif figure and figure.seen.act in ["down", "dead"]:
			fallen[id].visible = false
			figure.doubled = false
		else: _forget_fallen(id)


func _forget_fallen(id: int) -> void:
	if not fallen.has(id): return
	fallen[id].queue_free()
	fallen.erase(id)
	if city.figure_of(id): city.figure_of(id).doubled = false


var dig_at := -1             # who the diggers are after, and where they will come out
var dig_spot := Vector2i(-1, -1)

## A building groans, falls, or has people under it: that is what there is to see.
func _watch_building(dt: float) -> bool:
	if not live.w.fires.is_empty() and city.falling.is_empty() and live.w.groaning.is_empty(): return _watch_fire(dt)
	var id := -1
	var far := 0.0
	var it := live.w.fallen.filter(func(q): return live.w.tick - q.t < 60 or not q.trapped.is_empty() and live.w.tick - q.t < live.w.HOUR or live.w.tick - q.get("out", -99) < 12)
	if not city.falling.is_empty():
		id = live.w.fallen[-1].place
		_speed(1)
	elif not live.w.groaning.is_empty():
		id = live.w.groaning[0].place
		_speed(1 if caption_left > 1.0 else 2)
	elif not it.is_empty():
		id = it[-1].place
		far = 15.0
		if not it[-1].trapped.is_empty(): dig_at = it[-1].trapped[0].id
		_speed(2 if caption_left < 2.0 and waiting.is_empty() else 1)
		if live.speed > 1.0: live.speed = 6.0       # digging takes a while
	if id < 0: return false
	var p: Dictionary = city.map.places[id]
	var high: float = Geo.FLOOR_H * int(p.floors)
	var wide := maxf(p.rect[2], p.rect[3])
	opened = []
	scene_place = id
	scene_until = live.w.tick + 1
	var look := Vector3(p.rect[0] + p.rect[2] / 2.0, high * 0.35 if far == 0.0 else 1.0, p.rect[1] + p.rect[3] / 2.0)
	if far > 0.0 and dig_at >= 0:         # beside those who dig
		var c: Vector2i = live.w.people[dig_at].pos if live.w.people[dig_at].status == "trapped" or dig_spot.x < 0 else dig_spot
		dig_spot = c
		look = Vector3(c.x * 2 + 1, 0.8, c.y * 2 + 1)
	_glide(look, far if far > 0.0 else 16.0 + high * 1.1 + wide, dt, 0.8 if far > 0.0 else 0.42, [PI, PI / 2, 0.0, -PI / 2][int(p.facing)])
	_open_places()
	return true


## Beside the flames while they burn, and those who come to put them out.
func _watch_fire(dt: float) -> bool:
	var at := Vector2.ZERO
	var places := {}
	for f in live.w.fires.values():
		at += Vector2(f.at[0], f.at[1])
		places[f.place] = places.get(f.place, 0) + 1
	at /= live.w.fires.size()
	var id: int = places.keys()[0]
	var p: Dictionary = city.map.places[id]
	_speed(2 if caption_left < 2.0 and waiting.is_empty() else 1)
	if live.speed > 1.0: live.speed = 4.0
	opened = [id]
	scene_place = id
	scene_until = live.w.tick + 1
	_glide(Vector3(at.x * 2 + 1, 1.5, at.y * 2 + 1), 30.0 + minf(live.w.fires.size(), 40) * 0.5, dt, 0.62, [PI, PI / 2, 0.0, -PI / 2][int(p.facing)])
	_open_places()
	return true


func _direct(dt: float) -> void:
	if marvel.is_empty() and not next_marvels.is_empty():
		marvel = {ev = next_marvels.pop_front(), left = 6.0, drawn = false}
		if live.w.events[marvel.ev].kind == "has_power": marvel.left = 8.0      # more to read
		waiting.erase(marvel.ev)
		waiting.push_front(marvel.ev)
		caption_left = minf(caption_left, 0.0)
	if not marvel.is_empty():
		daily.stop()
		_show_marvel(dt)
		return
	if _watch_building(dt):
		daily.stop()
		return
	var told := _saga_now()
	if not told.is_empty():
		daily.stop()
		_speed(2)
		city.name_people({told[0]: InfoPanel.TINT.crime if told[2] else InfoPanel.TINT.mask, told[1]: InfoPanel.TINT.mask if told[2] else InfoPanel.TINT.crime})
		_shot(told.slice(0, 2), dt)
		return
	var crime := daily.crime()
	if not crime.is_empty():
		scene_place = crime.target
		scene_until = live.w.tick + 16      # long enough to see how it lands, not long enough to stare
	var runner := -1
	for p in live.w.people:
		# Once they are indoors somewhere else there is nothing to follow: the camera would be left looking at a wall.
		if p.act.get("k", "") == "flee" and not p.path.is_empty() and live.w.map.place_of(p.pos) in [-1, scene_place] and (runner < 0 or (not crime.is_empty() and p.id == crime.leader)): runner = p.id
	var hero := live.hero_now()
	if hero >= 0 and crime.is_empty():
		_speed(2)
		city.name_people({hero: InfoPanel.TINT.mask})
		var near := city.place_at(city.person_pos(hero))
		opened = [int(near.id)] if live.w.map.place_of(live.w.people[hero].pos) >= 0 and not near.is_empty() else []
		if not near.is_empty(): scene_turn = PI if int(near.facing) == 0 else 0.0
		_glide(city.person_pos(hero), 30, dt, 0.7, scene_turn)
		scene_place = maxi(scene_place, 0)
		scene_until = 0
	elif scene_place >= 0 and live.w.tick >= scene_until and (not waiting.is_empty() or caption_left > 2.5):
		_speed(1)   # let the viewer finish reading before time runs on
	elif live.w.tick < scene_until and scene_place >= 0 and (runner >= 0 or not crime.is_empty() and crime.step in ["act", "flee"]):
		_speed(2)
		if runner < 0 and crime.step == "act" and crime.mode == "break-in": live.speed = 5.0      # working away in the dark: a little of that goes a long way
		var lead: int = runner if runner >= 0 else crime.leader
		var them: Array = [lead]
		var tint := {lead: InfoPanel.TINT.crime}
		if not crime.is_empty():
			for id in crime.crew:
				them.append(id)
				tint[id] = InfoPanel.TINT.crime
		for p in live.w.people:
			if p.act.get("k", "") in ["respond", "take_in", "chase", "escort"] or live.w.map.place_of(p.pos) == scene_place:
				them.append(p.id)
				if p.act.get("k", "") in ["respond", "take_in", "chase", "escort"]: tint[p.id] = InfoPanel.TINT.police
		if runner >= 0: scene_until = maxi(scene_until, live.w.tick + 30)
		city.name_people(tint)
		daily.stop()
		_shot(them, dt)
		return
	elif live.w.tick < scene_until and scene_place >= 0:
		_speed(2)
		var who := {}
		var at: Dictionary = city.map.places[scene_place]
		var look := Vector3(at.rect[0] + at.rect[2] / 2, 0, at.rect[1] + at.rect[3] / 2)
		if not crime.is_empty():
			for id in crime.crew: who[id] = InfoPanel.TINT.crime
			if crime.step in ["wait", "gather"]:      # up close with the gang, not the roof of what they are after
				city.name_people(who)
				daily.stop()
				_shot(crime.crew, dt)
				return
		if runner >= 0:
			look = city.person_pos(runner)
			who[runner] = InfoPanel.TINT.crime
			scene_until = maxi(scene_until, live.w.tick + 30)
		for p in live.w.people:
			if p.act.get("k", "") in ["respond", "take_in", "chase", "escort"]: who[p.id] = InfoPanel.TINT.police
		city.name_people(who)
		_glide(look, 40, dt, 0.92, PI if int(at.facing) == 0 else 0.0)
		opened = [scene_place]
	else:
		if scene_place >= 0:
			scene_place = -1
			opened = []
			city.name_people({})
		daily.tick(dt)
		return
	daily.stop()
	_open_places()


## The moment of a long story worth staying with: [who to follow, who else, whether the first is the villain].
func _saga_now() -> Array:
	for s in live.w.sagas:
		if s.step == "over": continue
		var boss = live.w.people[s.boss]
		if s.step == "march": return [s.boss, s.victim, true]
		if s.hero >= 0:
			if live.w.people[s.hero].act.get("k", "") in ["showdown", "storm_in"]: return [s.hero, s.boss, false]
			if boss.act.get("k", "") == "tail" and not boss.path.is_empty(): return [s.boss, s.hero, true]
		if boss.act.get("k", "") in ["snatch", "leave_note"] and not boss.path.is_empty(): return [s.boss, s.victim if s.victim >= 0 else s.boss, true]
	return []


# --- a camera that stays with people ---

var cine := false            # filming: close on the people in the story, never losing them behind a roof
var company: Array = []      # others who belong in the picture when they are near
var _shot_at := Vector3.INF
var _shot_reach := 16.0
var _shot_turn := 0.5
var _cut := {}               # place -> seconds it stays cut away
var _cut_now: Array = []


## The first of `ids` is who it is about. The others are in the picture while they are close by.
func _shot(ids: Array, dt: float, closer := 1.0) -> void:
	var first := city.person_pos(ids[0])
	if first == Vector3.ZERO: return
	var near: Array = [first]
	for id in ids.slice(1):
		var p := city.person_pos(id)
		if p != Vector3.ZERO and p.distance_to(first) < 13.0: near.append(p)
	var centre := first
	for p: Vector3 in near: centre += p
	centre /= near.size() + 1.0
	var spread := 0.0
	for p: Vector3 in near: spread = maxf(spread, p.distance_to(centre))
	if not _shot_at.is_finite() or _shot_at.distance_to(centre) > 24.0:          # too far to swing there: cut to it
		_shot_at = centre
		_shot_reach = 16.0
	_shot_at = _shot_at.lerp(centre, 1.0 - exp(-3.5 * maxf(1.0, live.speed) * dt))          # keeping up when the run is hurried along
	_shot_reach = lerpf(_shot_reach, clampf(spread * 1.7 + 12.0, 13.0, 26.0) * closer, 1.0 - exp(-1.5 * dt))
	# Low and close while it can be. Something in the way: first look from higher up, then from another side.
	var best := [_in_the_way(_shot_turn, 0.68, near).size(), 0.0, 0.68]
	if best[0] > 0:
		for way: Array in [[0.0, 0.95], [0.6, 0.68], [-0.6, 0.68], [0.6, 0.95], [-0.6, 0.95], [1.5, 0.68], [-1.5, 0.68], [0.0, 1.2], [1.5, 0.95], [-1.5, 0.95], [3.14, 0.95], [3.14, 1.2]]:
			var blocked := _in_the_way(_shot_turn + way[0], way[1], near).size()
			if blocked < best[0]: best = [blocked, way[0], way[1]]
			if blocked == 0: break
	_shot_turn += best[1]
	var tilt: float = best[2]
	cam.turn = lerp_angle(cam.turn, _shot_turn, 1.0 - exp(-2.0 * dt))
	cam.look(_shot_at, _shot_reach, cam.turn, lerpf(cam.tilt, tilt, 1.0 - exp(-3.0 * dt)))
	# Whatever is still in the way comes off, and stays off a moment so that nothing blinks.
	for id in _cut.keys():
		_cut[id] -= dt
		if _cut[id] <= 0.0: _cut.erase(id)
	for id in _in_the_way(cam.turn, cam.tilt, near): _cut[id] = 2.5
	var here := _cut.keys()
	here.sort()
	if here != _cut_now:
		_cut_now = here
		city.open_places(here)
	var close := INF
	for p: Vector3 in near: close = minf(close, cam.global_position.distance_to(p + Vector3.UP))
	Mesher.material().set_shader_parameter("clear_to", maxf(close * 0.7, 0.0))
	Mesher.material().set_shader_parameter("clear_at", first + Vector3.UP)


## The buildings that stand between the eye and these spots, or over their heads.
func _in_the_way(turn: float, tilt: float, spots: Array) -> Array:
	var out := []
	var back := Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt)) * _shot_reach
	for p: Vector3 in spots:
		var at := p + Vector3.UP
		var to := _shot_at + Vector3.UP + back
		for k in 24:
			var q := at.lerp(to, k / 24.0)
			for off: Vector2 in [Vector2.ZERO, Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:      # roofs hang out over their walls
				var tile := Vector2i(floori((q.x + off.x) / 2.0), floori((q.z + off.y) / 2.0))
				if not live.w.map.inside(tile): continue
				var place: int = live.w.map.place_of(tile)
				if place >= 0 and place not in out and maxf(live.w.map.roof_height(place, q.x + off.x, q.z + off.y), 3.5) + 0.5 > q.y: out.append(place)
	return out


func _glide(at: Vector3, far: float, dt: float, tilt: float, turn: float) -> void:
	var k := 1.0 - exp(-1.6 * dt)
	cam.focus = cam.focus.lerp(at, k)
	cam.zoom_to(lerpf(cam.reach, far, k))
	cam.tilt = lerpf(cam.tilt, tilt, k)
	if is_nan(turn): cam.turn += dt * 0.035
	else: cam.turn = lerp_angle(cam.turn, turn + 0.35, k)


func _open_places() -> void:
	var want := opened.duplicate()
	if follow >= 0:
		var at := live.w.map.place_of(live.w.people[follow].pos)
		if at >= 0 and not at in want: want.append(at)
	for id in want: _choose_floor(id)
	city.open_places(want)


## An open apartment building shows the floor of the flat that was asked for, or of whoever is being followed.
func _choose_floor(id: int) -> void:
	var l: Dictionary = live.w.map.lots[id]
	if l.has("tower"): city.levels[l.tower] = l.level
	if follow < 0: return
	var pos: Vector2i = live.w.people[follow].pos
	if live.w.map.place_of(pos) == id and l.has("floors"): city.levels[id] = live.w.map.level(pos)


# --- what the viewer can do ---

func _on_tap(at: Vector3) -> void:
	var who := city.person_at(at, clampf(cam.reach * 0.03, 1.5, 5.0))
	if who >= 0:
		panel.show_person(who)
		return
	var p := city.place_at(at)
	if not p.is_empty(): panel.show_place(int(p.id))


func _go_to(place: int, person: int) -> void:
	_set_auto(false)
	follow = person
	opened = [place] if place >= 0 else []
	city.name_people({person: InfoPanel.TINT.money} if person >= 0 else {})
	if place >= 0:
		var r: Array = city.map.places[place].rect
		cam.fly(Vector3(r[0] + r[2] / 2, 0, r[1] + r[3] / 2), 48)
	elif person >= 0: cam.fly(city.person_pos(person), 34)
	_open_places()


func _close_panel() -> void:
	panel.hide()
	follow = -1
	opened = []
	city.name_people({})
	_open_places()


func _next_crime() -> void:
	_close_panel()
	caption.text = "Looking ahead for the next robbery..."
	caption_left = 3.0
	caption.get_parent().modulate.a = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	var at := live.next_crime()
	if at < 0:
		caption.text = "No robbery in the next 25 days."
		caption_left = 4.0
		return
	live.run_to(maxi(live.w.tick, at - 24))
	story_time = live.w.events.size()
	caption_left = 0.0
	waiting.clear()
	city.apply_snapshot(live.snapshot(), false)
	_set_auto(true)


func _set_auto(on: bool) -> void:
	if daily: daily.stop()
	auto = on
	marvel = {}
	next_marvels.clear()
	if on: follow = -1
	InfoPanel.style_button(watch, on)
	if not on and chosen > 2: _speed(2)


func _speed(i: int) -> void:
	if chosen == i and live.speed == SPEEDS[i][1]: return
	chosen = i
	live.speed = SPEEDS[i][1]
	for k in buttons.size(): InfoPanel.style_button(buttons[k], k == i)


# --- layout, for wide and tall screens ---

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	clock.position = Vector2(26, 16)
	clock.add_theme_font_size_override("font_size", 34)
	clock.add_theme_constant_override("outline_size", 10)
	clock.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.13, 0.75))
	talk.set_anchors_preset(Control.PRESET_FULL_RECT)
	talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if SPOKEN: root.add_child(talk)
	root.add_child(clock)
	var low := VBoxContainer.new()
	low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 20)
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.add_theme_constant_override("separation", 12)
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(low)
	var box := PanelContainer.new()
	var look := InfoPanel.flat(InfoPanel.BACK, 12, 14)
	look.border_width_left = 8
	look.content_margin_left = 22
	box.add_theme_stylebox_override("panel", look)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.modulate.a = 0.0
	box.gui_input.connect(func(e):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and caption_left > 0 and caption.has_meta("event"): panel.show_event(caption.get_meta("event")))
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 25)
	caption.add_theme_color_override("font_color", InfoPanel.INK)
	box.add_child(caption)
	low.add_child(box)
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	low.add_child(bar)
	for i in SPEEDS.size():
		var b := _button(SPEEDS[i][0], func():
			_set_auto(false)
			_speed(i))
		buttons.append(b)
	watch = _button("Director", func(): _set_auto(not auto))
	_button("Next crime", _next_crime, Color("#a8323a"))
	_button("Powers", func():
		_set_auto(false)
		panel.show_powers(), Color("#24756e"))
	_button("Stories", func():
		_set_auto(false)
		panel.show_stories())
	_button("From above", func():
		_set_auto(false)
		panel.show_above(), Color("#3f6f9c"))
	_button("New city", func():
		_set_auto(false)
		panel.show_cities())
	panel.open_city = func(size: String):
		set_process(false)      # a big city takes a while to build, so say so before the screen stands still
		panel.hide()
		caption.get_parent().modulate.a = 0.0
		clock.text = "Building the new city…"
		for i in 2: await get_tree().process_frame
		open(live.w.seed_used + 1, size)
		set_process(true)
	root.add_child(panel)
	panel.hide()
	var fit := func() -> void:
		var size := root.size
		var tall := size.y > size.x
		panel.position = Vector2(16, size.y * 0.42) if tall else Vector2(size.x - 456, 16)
		panel.size = Vector2(size.x - 32, size.y * 0.58 - 235) if tall else Vector2(440, size.y - 116)
		caption.custom_minimum_size.x = size.x - 90 if tall else minf(720, size.x - 520)
	root.resized.connect(fit)
	fit.call()


func _button(text: String, on_tap: Callable, col := Color("#2c3550")) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(74, 54)
	b.focus_mode = Control.FOCUS_NONE
	InfoPanel.style_button(b, false, col)
	b.pressed.connect(on_tap)
	bar.add_child(b)
	return b
