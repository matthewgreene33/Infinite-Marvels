class_name TalkView
extends Control
## Speech bubbles. The words come from sim/voices.gd; this only decides which of them there is room and time for.
## Bubbles stand over the head of whoever speaks and stay inside the screen. Nothing is said that nobody could see.

const FAR := 62.0            # metres from the camera beyond which nobody is heard
const MOST := 3              # bubbles at once
const Voices := preload("res://sim/voices.gd")

var main: Node
var voices: Voices
var log: Array = []          # every line shown, for the checks
var _up: Array = []          # {line, box, left, age}: on screen now
var _next: Array = []        # [line, seconds to wait after the one before it]
var _wait := 0.0
var _scene := false          # a scene waits for these to be said
var _held := {}              # event id -> lines that wait until the fight scene has shown that event
var _quiet := {}             # person -> seconds until they speak again


func start(from: Node) -> void:
	main = from
	voices = Voices.new(main.live.w, main.live.story)
	hush()


func hush() -> void:
	for b in _up: b.box.queue_free()
	_up.clear()
	_next.clear()
	_held.clear()
	_quiet.clear()
	_scene = false


## True while a scene should hold still for what is being said.
func busy() -> bool: return _scene


## Who is speaking right now, for a camera that wants to look at them. -1 when nobody is.
func speaker() -> int: return _up[-1].line.who if not _up.is_empty() else -1


## The words before the first blow. Returns when they have been said.
func opening(scene: FightScene) -> void:
	hush()
	_play(voices.opening(scene.f), true)
	await closing(scene)


## The same for a fight on the live clock, which does not wait for them.
func bout_opening(f: Dictionary) -> void:
	hush()
	if voices: _play(voices.opening(f), true)


## Lets whoever is still talking finish. It waits on the clock of the scene, so a scene that is dropped waits for nothing.
func closing(scene: FightScene) -> void:
	while _scene: await scene._ticked


## Something has just been shown. The viewer hears what people say about it.
func heard(e: Dictionary) -> void:
	if voices == null: return
	var held: Array = _held.get(e.id, [])
	_held.erase(e.id)
	if not held.is_empty() and e.kind != "fight": _play(held, false)
	if e.kind == "fight":
		for b in _up: b.left = minf(b.left, 0.3)
		_next.clear()
		_play(voices.said(e) + held.slice(0, 2), true)
	else: _play(voices.said(e), false)


## The same for the city around a fight. What people shout about a blow waits until the scene gets to that blow.
func around(e: Dictionary, shown: Array) -> void:
	if voices == null: return
	var why: int = e.causes[0] if not e.causes.is_empty() else -1
	if why >= 0 and main.live.w.events[why].t == e.t and main.live.w.events[why].kind in ["blow", "fight"] and main.ring and why not in shown:
		_held[why] = _held.get(why, []) + voices.said(e)
	else: _play(voices.said(e), false)


func _play(lines: Array, scene: bool) -> void:
	lines = lines.filter(func(l): return _visible_to_us(l.who))
	if lines.is_empty(): return
	if not scene:
		var weight: int = lines.map(func(l): return l.weight).max()
		# In the middle of things there is time for one exchange, and it is dropped if something as big is being said.
		var now := _up.filter(func(b): return b.age < 1.3).map(func(b): return b.line.weight) + _next.map(func(n): return n[0].weight)
		if _scene or not now.is_empty() and now.max() >= weight: return
		_next.clear()
		lines = lines.filter(func(l): return l.weight >= 3 or _quiet.get(l.who, 0.0) <= 0.0)
	else: _scene = true
	for l in lines: _next.append([l, 0.0 if _next.is_empty() else (0.75 if not scene else 0.0)])
	if not _next.is_empty(): _wait = _next[0][1]


func seconds(l: Dictionary) -> float: return clampf(0.75 + l.words.length() * 0.035, 1.2, 2.6)


## Real seconds, also while the fight is in slow motion, because reading takes as long as it takes.
func tick(dt: float) -> void:
	for id in _quiet: _quiet[id] -= dt
	_wait -= dt
	if not _next.is_empty() and _wait <= 0.0:
		var l: Dictionary = _next.pop_front()[0]
		_show(l)
		# In a scene each waits for the other to finish. Otherwise they talk over each other a little.
		_wait = seconds(l) - 0.15 if _scene else _next[0][1] if not _next.is_empty() else 0.0
	elif _next.is_empty() and _scene and _wait <= 0.0: _scene = false
	for b in _up.duplicate():
		b.age += dt
		b.left -= dt
		if b.left <= 0.0 or not _visible_to_us(b.line.who):
			b.box.queue_free()
			_up.erase(b)
	_place(dt)


func _show(l: Dictionary) -> void:
	if not _visible_to_us(l.who): return
	for b in _up.duplicate():
		if b.line.who == l.who or _up.size() >= MOST:
			b.box.queue_free()
			_up.erase(b)
	var box := Bubble.new()
	box.setup(l, _name_of(l.who), _tint(l.who), size.x)
	add_child(box)
	_up.append({"line": l, "box": box, "left": seconds(l) + 0.35, "age": 0.0})
	_quiet[l.who] = seconds(l) + 2.5
	log.append(l)


func _name_of(id: int) -> String:
	var f: Figure = main.city.figure_of(id)
	return voices._title(str(f.seen.get("name", ""))) if f else ""


## The colour the rest of the screen gives them: masks, the police, robbers, everybody else.
func _tint(id: int) -> Color:
	var p = main.live.w.people[id]
	if p.persona >= 0 and p.hidden: return InfoPanel.TINT.mask
	if p.role in ["officer", "detective"]: return InfoPanel.TINT.police
	if p.plan >= 0 and p.hidden: return InfoPanel.TINT.crime
	return InfoPanel.TINT.money


## Where their head is, or Vector3.INF.
func _head(id: int) -> Vector3:
	if main.ring and main.ring.cast.has(id): return main.ring.cast[id].pts[Fighter.HEAD] + Vector3.UP * 0.85
	if main.bout and main.bout.head(id) != Vector3.INF: return main.bout.head(id) + Vector3.UP * 0.85
	var f: Figure = main.city.figure_of(id)
	return f.position + Vector3.UP * 2.25 if f else Vector3.INF


func _visible_to_us(id: int) -> bool:
	if main.ring and main.ring.cast.has(id): return true
	if main.bout and main.bout.head(id) != Vector3.INF: return true
	var f: Figure = main.city.figure_of(id)
	if f == null or not main.city.shows(f): return false
	var at := _head(id)
	return main.cam.global_position.distance_to(at) < FAR and main.cam.is_position_in_frustum(at)


## Over the head if that covers nobody, and otherwise wherever it covers least: never on the fighters or whoever
## they are aiming at, if there is any other room on the screen.
func _place(dt: float) -> void:
	var taken: Array[Rect2] = []
	var people := _bodies()
	var bottom: float = maxf(size.y - main.low_edge() - 8.0, 130.0)
	for i in range(_up.size() - 1, -1, -1):         # the newest gets the best place
		var b: Dictionary = _up[i]
		var at := _head(b.line.who)
		var box: Bubble = b.box
		var big := box.get_combined_minimum_size()
		box.size = big
		var behind: bool = main.cam.is_position_behind(at)
		var tip: Vector2 = main.cam.unproject_position(at) if not behind else Vector2(size.x * 0.5, size.y)
		var low := Vector2(10.0, 66.0)
		var high := Vector2(maxf(size.x - big.x - 10.0, 10.0), maxf(bottom - big.y, 66.0))
		var above := (tip + Vector2(-big.x * 0.5, -big.y - 26.0)).clamp(low, high)
		var tries: Array[Vector2] = []
		if b.has("off"): tries.append((tip + b.off).clamp(low, high))     # where it was, so it does not hop about
		tries.append(above)
		for up in [90.0, 180.0]: tries.append((above - Vector2(0, up)).clamp(low, high))
		for side in [-1.0, 1.0]:
			for far in [40.0, 150.0, 300.0]:
				for up in [0.0, 120.0]: tries.append((tip + Vector2(far if side > 0 else -far - big.x, -big.y * 0.5 - up)).clamp(low, high))
		for x in [0.0, 0.25, 0.5, 0.75, 1.0]: tries.append(Vector2(lerpf(low.x, high.x, x), low.y))
		for x in [0.0, 1.0]: tries.append(Vector2(lerpf(low.x, high.x, x), high.y))
		var want := above
		var best := INF
		for n in tries.size():
			var here := Rect2(tries[n], big)
			var cost := here.get_center().distance_to(tip) * 6.0
			for r in people: cost += here.intersection(r).get_area()
			for r in taken: cost += here.grow(6.0).intersection(r).get_area() * 4.0
			if b.has("off") and n == 0: cost -= 1500.0
			if cost < best:
				best = cost
				want = tries[n]
		b.off = want - tip
		box.position = want if b.age <= dt * 1.5 else box.position.lerp(want, 1.0 - exp(-14.0 * dt))
		taken.append(Rect2(box.position, big))
		box.tip = tip - box.position if not behind and Rect2(Vector2.ZERO, size).grow(60.0).has_point(tip) else Vector2.INF
		var pop := clampf(b.age / 0.12, 0.0, 1.0)
		box.pivot_offset = Vector2(big.x * 0.5, big.y)
		box.scale = Vector2.ONE * (lerpf(0.6, 1.0, pop) + (0.08 * sin(pop * PI)))
		box.modulate.a = minf(clampf(b.left / 0.2, 0.0, 1.0), pop)
		box.queue_redraw()


## The part of the screen each body in the fight takes, and each speaker elsewhere, name tag included.
func _bodies() -> Array[Rect2]:
	var groups: Array = []
	if main.ring:
		for id in main.ring.cast:
			var pts: Array = Array(main.ring.cast[id].pts)
			pts.append(pts[Fighter.HEAD] + Vector3.UP * 0.55)
			groups.append(pts)
	for b in _up:
		if main.ring and main.ring.cast.has(b.line.who): continue
		var head := _head(b.line.who)
		groups.append([head, head + Vector3.DOWN * 2.2])
	var out: Array[Rect2] = []
	for pts in groups:
		var r := Rect2()
		var any := false
		for p: Vector3 in pts:
			if main.cam.is_position_behind(p): continue
			var on: Vector2 = main.cam.unproject_position(p)
			r = r.expand(on) if any else Rect2(on, Vector2.ZERO)
			any = true
		if any: out.append(r.grow(14.0))
	return out


## One bubble. Shouts have a jagged edge, thoughts a soft dark one.
class Bubble:
	extends MarginContainer
	var tip := Vector2.INF
	var line: Dictionary
	var tint := Color.WHITE

	func setup(l: Dictionary, who: String, colour: Color, wide: float) -> void:
		line = l
		tint = colour
		mouse_filter = MOUSE_FILTER_IGNORE
		for side in ["left", "right"]: add_theme_constant_override("margin_" + side, 18)
		add_theme_constant_override("margin_top", 9)
		add_theme_constant_override("margin_bottom", 11)
		var both := VBoxContainer.new()
		both.add_theme_constant_override("separation", -3)
		both.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(both)
		var name_tag := Label.new()
		name_tag.text = who
		name_tag.add_theme_font_size_override("font_size", 16)
		name_tag.add_theme_color_override("font_color", colour if l.thought else colour.darkened(0.42))
		both.add_child(name_tag)
		var words := Label.new()
		words.text = l.words
		words.add_theme_font_size_override("font_size", 27 if l.loud and l.weight >= 3 else 24)
		words.add_theme_color_override("font_color", Color("#e9edf8") if l.thought else Color("#14182a"))
		if l.loud and l.weight >= 3:
			words.add_theme_constant_override("outline_size", 2)
			words.add_theme_color_override("font_outline_color", Color("#14182a"))
		var font := words.get_theme_default_font()
		var most := minf(400.0, wide - 80.0)
		var needs := font.get_string_size(l.words, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size("font_size")).x + 6.0
		if needs > most:
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.custom_minimum_size.x = clampf(needs * 0.56, 150.0, most) if needs < most * 1.8 else most
		both.add_child(words)

	func _draw() -> void:
		var back := Color(0.08, 0.1, 0.18, 0.86) if line.thought else Color("#fffdf6")
		var rim := tint if line.thought else Color("#14182a")
		var pts := _edge()
		if tip.is_finite() and line.thought:
			for i in 2:
				var at := tip.clamp(Vector2(24.0, 0.0), size - Vector2(24.0, 0.0)).lerp(tip, 0.3 + 0.4 * i)
				draw_circle(at, 7.0 - 2.5 * i, rim)
				draw_circle(at, 5.0 - 2.5 * i, back)
		elif tip.is_finite() and not Rect2(Vector2.ZERO, size).has_point(tip):
			# The tail leaves whichever edge is nearest the speaker, and stays short so it does not cross the action.
			var from := tip.clamp(Vector2(30.0, 3.0), size - Vector2(30.0, 3.0))
			var out := (tip - from).normalized()
			var across := out.orthogonal()
			var end := from + (tip - from).limit_length(30.0)
			draw_colored_polygon(PackedVector2Array([from - across * 13.0, from + across * 13.0, end]), rim)
			_fill(pts, rim, back)
			draw_colored_polygon(PackedVector2Array([from - across * 8.5 - out, from + across * 8.5 - out, end.lerp(from, 0.26)]), back)
			return
		_fill(pts, rim, back)

	func _fill(pts: PackedVector2Array, rim: Color, back: Color) -> void:
		draw_colored_polygon(pts, back)
		pts.append(pts[0])
		draw_polyline(pts, rim, 2.0 if line.thought else 3.0, true)

	func _edge() -> PackedVector2Array:
		var out := PackedVector2Array()
		if line.loud and line.weight >= 3 and not line.thought:
			var n := int((size.x + size.y) / 26.0) * 2
			for i in n:          # spikes all the way round
				var u := float(i) / n * 4.0
				var side := int(u)
				var t := u - side
				var p: Vector2 = [Vector2(t * size.x, 0), Vector2(size.x, t * size.y), Vector2((1.0 - t) * size.x, size.y), Vector2(0, (1.0 - t) * size.y)][side]
				var from_mid := (p - size * 0.5) / size
				out.append(p + (from_mid.normalized() * (9.0 if i % 2 == 0 else 1.0)))
			return out
		var r := minf(24.0 if line.thought else 16.0, size.y * 0.5)
		for c in 4:
			var mid: Vector2 = [Vector2(size.x - r, r), Vector2(size.x - r, size.y - r), Vector2(r, size.y - r), Vector2(r, r)][c]
			for k in 7: out.append(mid + Vector2.from_angle(-PI / 2 + c * PI / 2 + k * PI / 12) * r)
		return out
