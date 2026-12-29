class_name Daily
extends RefCounted
## What the director shows when nothing is on fire: one person at a time, up close, with what they are doing and why,
## then a jump ahead to the next part of the day. It reads the world and only steps it, never changes it.

const SHOT := 6.0            # seconds beside somebody there is something to say about
const BRIEF := 4.0           # and beside somebody there is not
const DULL := 6.0            # below this much interest they are not worth a second look
const Gossip := preload("res://view/gossip.gd")
const PACE := 0.4            # ticks a second while watching: a brisk walk
const HOUSEKEEPING := ["moves_in", "rent", "paid_rent", "weather", "visit", "goes_home", "day_trip", "worn_out"]
const STOPS := ["fire_starts", "power", "awakened", "second_power", "power_surge", "fight_start", "death", "groans", "collapse", "holdup", "broke_in", "arrest", "chase", "swoop", "unmask", "mask_named"]

var main: Node
var subject := -1
var left := 0.0              # of the shot
var goal := -1               # the first tick a jump may end at, -1 while watching
var _set_out := 0            # the tick it started
var shots := 0
var _shown := {}             # person -> the number of the last shot of them
var _news := -1              # the weightiest thing that happened during the last jump
var _from := 0               # events before this have been looked at
var _last_act := ""
var _jump_left := 0.0        # a jump takes at least this long, so the eye can follow the clock
var _told := {}              # event id -> passed on already
var _chat := []              # what is about to be said
var _chat_in := 0.0
var _empty := 0              # jumps in a row after which there was nobody worth a look
var _card: Label


func _init(of: Node) -> void:
	main = of
	_card = Label.new()
	_card.add_theme_font_size_override("font_size", 44)
	_card.add_theme_constant_override("outline_size", 14)
	_card.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.13, 0.85))
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = 90
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false


func card() -> Label: return _card


## Something bigger has the screen, or the viewer has taken over.
func stop() -> void:
	if subject < 0 and goal < 0: return
	subject = -1
	left = 0.0
	goal = -1
	_card.visible = false
	main._reset_lens()


func tick(dt: float) -> void:
	if goal >= 0: return _jump(dt)
	left -= dt
	if subject >= 0 and not _can_show(subject): left = minf(left, 0.0)
	if left <= 0.0:
		if subject >= 0 and not _chat.is_empty(): _chat = []
		# One look at whoever it is about, then on. A second only for somebody with something going on.
		if subject >= 0 and (shots % 2 == 0 or _best() < DULL): return _set_off()
		if not _next_shot(): return _set_off()
	if not _chat.is_empty():
		_chat_in -= dt
		if _chat_in <= 0.0:
			if main.talk.voices: main.talk._play(_chat, false)
			_chat = []
	main._speed(1)
	main.live.speed = PACE
	var with: Array = [subject]
	var at: Vector3 = main.city.person_pos(subject)
	for p in main.live.w.people:
		if with.size() >= 3: break
		if p.id != subject and p.status == "free" and main.city.person_pos(p.id).distance_to(at) < 6.0: with.append(p.id)
	main.city.name_people({subject: InfoPanel.TINT.money})
	main._shot(with, dt, 0.78)      # near enough to see what their hands are doing


## The robbery worth being there for. The gang may wait at their corner for most of an hour first, and watching
## them do that at this pace takes minutes, so until it is about to start there is none.
func crime() -> Dictionary:
	var q: Dictionary = main.live.crime_now()
	if not q.is_empty() and q.step in ["wait", "gather"] and q.go_at - main.live.w.tick > main.live.w.MIN * 2: return {}
	return q


# --- jumping ahead ---

func _set_off() -> void:
	var w = main.live.w
	var hour: float = w.hour()
	_set_out = w.tick
	goal = w.tick + w.HOUR / 2 + randi() % w.HOUR
	if hour >= 21.0 or hour < 6.0: goal = w.tick + int(fposmod(7.0 - hour, 24.0) * w.HOUR)      # nobody wants to watch a city sleep
	subject = -1
	_news = -1
	_from = w.events.size()
	_jump_left = 1.6
	main._reset_lens()
	main.opened = []
	main._open_places()
	main.city.name_people({})
	main.waiting.clear()
	main.talk.hush()
	_card.text = "Later"
	_card.visible = true
	main.caption_left = 0.0      # what was said about somebody does not stay true under it


func _jump(dt: float) -> void:
	var w = main.live.w
	main.live.speed = 0.0
	_jump_left -= dt
	var t0 := Time.get_ticks_msec()
	while not _arrived() and Time.get_ticks_msec() - t0 < 24:      # a glide can lose a frame or two, a long wait cannot be won back
		for i in 8:
			w.step()
			if _something(): break
		_look_through()
	main.live._way.clear()
	var s: Dictionary = main.live.snapshot()
	main.city.apply_snapshot(s, false)
	var size: Array = main.city.map.size
	main._glide(Vector3(size[0] / 2.0, 0, size[1] * 0.47), maxf(120.0, size[0] * 0.55), dt, 0.62, NAN)
	var days: int = w.day() - _set_out / w.DAY
	_card.text = "Later" if days == 0 else "The next day" if days == 1 else "%d days later" % days
	if _arrived() and _jump_left <= 0.0:
		goal = -1
		_card.visible = false
		main.story_time = w.events.size()


## A jump goes on until there is something to tell: a crime being planned, a mask, a power. If two days bring nothing,
## it ends anyway, sooner in a bigger city, where a day takes longer to work out. It never ends in the small hours.
func _arrived() -> bool:
	var w = main.live.w
	if _something(): return true
	if w.tick < goal or w.hour() < 7.0 or w.hour() >= 21.0: return false
	return _news >= 0 and _weight(w.events[_news]) >= 4 or w.tick - _set_out >= w.DAY * (3.0 if w.map.size == "small" else 1.5)


## Something that has to be watched as it happens.
func _something() -> bool:
	return not crime().is_empty() or not main.live.fight_now().is_empty() or not main.live.w.fires.is_empty() or main.live.hero_now() >= 0 or not main.next_marvels.is_empty()


## Keeps the biggest news of the jump, and hands the director whatever it shows up close.
func _look_through() -> void:
	var w = main.live.w
	for i in range(_from, w.events.size()):
		var e: Dictionary = w.events[i]
		if e.kind in ["power", "awakened", "second_power", "power_surge", "death"]: main.next_marvels.append(i)
		if e.who.is_empty() or e.kind in HOUSEKEEPING: continue
		if _weight(e) > (_weight(w.events[_news]) if _news >= 0 else 1): _news = i
	_from = w.events.size()
	main.story_time = w.events.size()


func _weight(e: Dictionary) -> int:
	var tint := InfoPanel.tint_of(e.kind)
	if e.kind in STOPS: return 5
	if tint in [InfoPanel.TINT.crime, InfoPanel.TINT.mask, InfoPanel.TINT.power]: return 4
	if tint in [InfoPanel.TINT.police, InfoPanel.TINT.hurt, InfoPanel.TINT.above]: return 3
	return 2 if not e.causes.is_empty() else 1


# --- who to watch ---

func _can_show(id: int) -> bool:
	var p = main.live.w.people[id]
	var f: Figure = main.city.figure_of(id)
	return p.status == "free" and p.act.get("k", "") not in ["sleep", "away", "day_out", "drive_out"] and p.act.get("car", -1) < 0 and f != null and f.visible


## How much there is to say about somebody right now.
func _interest(p) -> float:
	var w = main.live.w
	var score := 0.0
	if p.plan >= 0: score += 10.0
	if p.hidden: score += 9.0
	if p.persona >= 0: score += 5.0
	if w.powers.state.known.has(p.id): score += 5.0
	if p.act.get("k", "") in ["demand", "confront", "recruit", "tip", "own_up", "case", "buy_tool", "collect", "call_on", "swoop", "deliver", "ask", "pawn", "mourn", "interview", "question", "rob", "dig", "see_to", "hearing"]: score += 6.0
	score += 1.0 if not p.path.is_empty() else 0.0
	if p.act.get("k", "") in ["stroll", "patrol", "home"]: score -= 4.0      # nothing much to see
	var here: int = w.map.place_of(p.pos)
	if p.path.is_empty() and w.people.any(func(q): return q.id != p.id and q.status == "free" and q.path.is_empty() and q.act.get("k", "") != "sleep" and (q.pos - p.pos).length_squared() <= 16 and w.map.place_of(q.pos) == here): score += 5.0      # two are better to watch than one
	if p.act.get("k", "") in ["work", "dine", "drink", "shop", "browse", "treat", "eat", "print", "write_up", "fix", "mend_car", "build", "clear"] and p.path.is_empty(): score += 5.0
	if p.act.get("k", "") == _last_act: score -= 8.0      # something else for a change
	if p.injury > 25.0: score += 2.0
	for g in p.grudges:
		if not g.done: score += minf(2.0, g.heat / 30.0)
	score -= 14.0 / (shots - _shown[p.id]) if _shown.has(p.id) else 0.0
	return score + randf() * 5.0


## How much there is to say about the best of those not on screen.
func _best() -> float:
	var top := -INF
	for p in main.live.w.people:
		if p.id != subject and _can_show(p.id): top = maxf(top, _interest(p))
	return top


func _next_shot() -> bool:
	var w = main.live.w
	var best := -1
	var top := -INF
	if _news >= 0:
		for id in w.events[_news].who:
			if _can_show(id):
				best = id
				break
	if best < 0:
		_news = -1
		for p in w.people:
			if not _can_show(p.id): continue
			var score := _interest(p)
			if score > top:
				top = score
				best = p.id
	if best < 0: return false
	subject = best
	shots += 1
	_shown[best] = shots
	_last_act = w.people[best].act.get("k", "")
	left = SHOT if _news >= 0 or top >= DULL or top == -INF else BRIEF
	_meet(best)
	if not _chat.is_empty(): left = SHOT + 1.0
	var text := about(best)
	var ev := -1
	if _news >= 0:
		ev = _news
		text = "Earlier: " + main.live.story.line(w.events[_news]) + "\n" + text
		_news = -1
	else:
		for i in range(w.events.size() - 1, -1, -1):
			if best in w.events[i].who:
				ev = i
				break
	main.waiting.clear()
	main.caption.text = text
	if ev >= 0: main.caption.set_meta("event", ev)
	else: main.caption.remove_meta("event")
	(main.caption.get_parent().get_theme_stylebox("panel") as StyleBoxFlat).border_color = InfoPanel.TINT.money
	main.caption_left = SHOT + 2.0
	main._shot_at = Vector3.INF      # cut, do not swing
	main._shot_turn = main.cam.turn + randf_range(-1.2, 1.2)
	return true


## A neighbour within arm's length, and something to tell them.
func _meet(id: int) -> void:
	var w = main.live.w
	var p = w.people[id]
	_chat = []
	if not p.path.is_empty() or w.map.place_of(p.pos) < 0: return
	for q in w.people:
		if q.id == id or not _can_show(q.id) or not q.path.is_empty() or (q.pos - p.pos).length_squared() > 16 or w.map.place_of(q.pos) != w.map.place_of(p.pos): continue
		_chat = Gossip.between(w, main.live.story, main.talk.voices, p, q, _told)
		if not _chat.is_empty():
			_chat_in = 1.2
			return


## Who they are, what they are doing, and what is on their mind. All of it is true of the world as it stands.
func about(id: int) -> String:
	var w = main.live.w
	var story = main.live.story
	var p = w.people[id]
	var out: String = "%s, %d." % [p.name, p.age]
	var k: String = p.act.get("k", "")
	var doing: String = InfoPanel.DOING.get(k, "")
	var to: int = w.map.place_of(p.path[-1]) if not p.path.is_empty() else -1
	var at: int = w.map.place_of(p.pos)
	if k == "stroll" and p.path.is_empty(): doing = "stopping for a moment on a walk"
	if doing != "":
		if to >= 0 and to != at and k not in ["flee", "patrol", "stroll"]: doing = "on the way home" if to == p.home else "on the way to %s" % w.places[to].name
		out += " %s." % story.cap(doing)
	var more := _on_their_mind(p)
	if more != "": out += " " + more
	return out


func _on_their_mind(p) -> String:
	var w = main.live.w
	var story = main.live.story
	if p.plan >= 0:
		var plan: Dictionary = w.plans[p.plan]
		if plan.get("kind", "") == "killing": return "%s is planning a killing." % story.cap(story.he(p.id))
		if plan.target >= 0: return "%s is planning to %s %s." % [story.cap(story.he(p.id)), "break into" if plan.get("mode", "") == "break-in" else "rob", w.places[plan.target].name]
	if p.persona >= 0:
		var x: Dictionary = w.personas[p.persona]
		if x.active: return "Secretly goes out in a mask%s." % (" as " + x.name if x.name != "" else "")
	var gifts: Array = main.live.gifts(p.id)
	if not gifts.is_empty(): return gifts[0][0].get_slice(" (", 0) + "."
	var worst := {}
	for g in p.grudges:
		if not g.done and (worst.is_empty() or g.heat > worst.heat): worst = g
	if not worst.is_empty() and w.people[worst.who].status != "dead": return "Still angry with %s." % w.people[worst.who].name
	if p.injury > 25.0 and p.act.get("k", "") != "down": return "Still hurt."
	var short: int = w.life.shortfall(p)
	if short > 0: return "Needs %s more than %s has." % [story.money(short), story.he(p.id)]
	if p.cash < 40: return "Has %s left." % story.money(p.cash)
	var nature: Array = story.about(p.id).split(". ")
	if nature[-1].contains("; "): return story.cap(story.he(p.id)) + (" are " if p.pro == 2 else " is ") + nature[-1].get_slice("; ", 1).trim_suffix(".") + "."
	var friend := -1
	for q in p.rel:
		if p.rel[q] > 30 and w.people[q].status == "free" and (friend < 0 or p.rel[q] > p.rel[friend]): friend = q
	if friend >= 0: return "Close to %s." % w.people[friend].name
	return story.about(p.id).split(". ", true, 1)[1]
