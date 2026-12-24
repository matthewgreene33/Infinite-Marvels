class_name InfoPanel
extends PanelContainer
## The side panel: why something happened, who a person is, what a place holds, and every robbery so far.
## It only reads the simulation. Sentences come from the simulation's own story writer.

signal go_to(place: int, person: int)
signal closed

const INK := Color("#f3efe4")
const SOFT := Color("#a9b2c8")
const BACK := Color(0.07, 0.09, 0.16, 0.93)
const TINT := {crime = Color("#ff5a4d"), police = Color("#5aa2ff"), money = Color("#f0bf3f"), hurt = Color("#ff9a4a"), talk = Color("#b48cff"), mask = Color("#ff7fc0"), power = Color("#4fe0d0"), other = Color("#a9b2c8")}
const KIND := {
	crime = ["plan", "cased", "joined", "bought_tool", "holdup", "broke_in", "alarm", "loot", "got_home", "split", "shortchanged", "left_tool", "panicked", "interrupted", "stalled", "cut_out", "no_show", "refused_job", "postponed", "dropped"],
	police = ["called", "arrived", "chase", "lost_chase", "found_tool", "interviewed", "named", "tipped", "asked_shop", "questioned", "alibi", "search_hit", "recovered", "confessed", "let_go", "arrest", "gave_up", "held_tongue", "jailed", "solved", "cold", "released", "kept_quiet", "recognised", "put_together", "discovered"],
	money = ["bill", "cards", "friend_loan", "friend_refused", "bank_loan", "bank_refused", "pawned", "shark_loan", "overdue", "debt_paid", "written_off", "short_pay", "eyed_till", "cleaned_out", "laid_off", "fired", "quit", "hired"],
	talk = ["rumor", "lie", "believed", "guess", "hunch", "says_innocent", "knows_mask", "suspects_mask", "fired_rumor", "cleared", "lets_them"],
	mask = ["mask_up", "mask_down", "mask_named", "mask_visit", "gave_back", "left_on_step", "anon_call", "owned_up"],
	power = ["power", "awakened", "marked"],
	hurt = ["fight", "fight_start", "blow", "bystander", "breakage", "broken_up", "threat", "treated", "death", "found_body", "unmasked", "blames", "funeral", "buried"]}
const DOING := {sleep = "asleep", work = "at work", eat = "eating at home", dine = "eating out", drink = "having a drink", shop = "buying groceries", stroll = "out for a walk", home = "at home", rest = "resting",
	treat = "getting patched up", patrol = "on patrol", respond = "answering a call", rob = "robbing the place", flee = "running", case = "looking the place over", wait = "waiting", escort = "taking someone in",
	recruit = "looking for a partner", buy_tool = "buying a tool", tip = "talking to the police", collect = "collecting a debt", confront = "looking for a fight", ask = "asking for a loan", pawn = "at the pawnshop",
	repay = "paying a debt back", bank_loan = "asking the bank for money",
	fight = "in a fight", down = "on the ground, hurt",
	prowl = "out in the mask, watching", swoop = "going after someone", call_on = "calling on someone in the mask", deliver = "giving something back", unmask = "taking off the mask", own_up = "owning up"}

var live: Live
var title := Label.new()
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()


static func tint_of(kind: String) -> Color:
	for k in KIND:
		if kind in KIND[k]: return TINT[k]
	return TINT.other


static func flat(col: Color, round_by := 14, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(round_by)
	s.set_content_margin_all(pad)
	return s


func _init() -> void:
	add_theme_stylebox_override("panel", flat(BACK, 18, 18))
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	add_child(all)
	var top := HBoxContainer.new()
	all.add_child(top)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", INK)
	top.add_child(title)
	var x := Button.new()
	x.text = "Close"
	x.custom_minimum_size = Vector2(84, 52)
	x.size_flags_vertical = SIZE_SHRINK_BEGIN
	style_button(x)
	x.pressed.connect(func(): closed.emit())
	top.add_child(x)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(scroll)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7)
	scroll.add_child(body)


static func style_button(b: Button, on := false, accent := Color("#2c3550")) -> void:
	var c := Color("#f0bf3f") if on else accent
	b.add_theme_stylebox_override("normal", flat(c, 12, 10))
	b.add_theme_stylebox_override("hover", flat(c.lightened(0.1), 12, 10))
	b.add_theme_stylebox_override("pressed", flat(c.darkened(0.2), 12, 10))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 20)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, Color("#1a1a22") if on else INK)


func _start(text: String) -> void:
	title.text = text
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	scroll.scroll_vertical = 0
	show()


func _note(text: String, col := SOFT, size := 19) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	body.add_child(l)


func _row(text: String, tint: Color, on_tap: Callable, strong := false) -> void:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	style_button(b, false, Color("#33405f") if strong else Color("#1d2438"))
	for k in ["normal", "hover", "pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(k).duplicate()
		s.border_width_left = 7
		s.border_color = tint
		s.content_margin_left = 18
		b.add_theme_stylebox_override(k, s)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(on_tap)
	body.add_child(b)


func _event_row(id: int, strong := false) -> void:
	var e: Dictionary = live.w.events[id]
	_row("Day %d, %s\n%s" % [e.t / live.w.DAY + 1, live.story.clock(e.t), live.story.line(e)], tint_of(e.kind), show_event.bind(id), strong)


func _place_name(id: int) -> String: return live.story.cap(live.w.places[id].name)


## The chain back to the first cause.
func show_event(id: int) -> void:
	var e: Dictionary = live.w.events[id]
	var chain := live.why(id)
	_start("Why did this happen?")
	if chain.size() == 1: _note("This one starts its own story. Nothing earlier caused it.")
	else: _note("%d events led here, starting on day %d." % [chain.size() - 1, live.w.events[chain[0]].t / live.w.DAY + 1])
	for c in chain: _event_row(c, c == id)
	var after := live.led_to(id)
	if not after.is_empty():
		_note("What it led to", INK, 22)
		for c in after.slice(0, 8): _event_row(c)
	if not e.who.is_empty():
		_note("People in it", INK, 22)
		for p in e.who: _row(live.w.people[p].name, TINT.other, show_person.bind(p))
	if not e.seen.is_empty(): _note("Seen or heard by " + live.story.names(e.seen) + ".")
	go_to.emit(e.place, -1 if e.place >= 0 or e.who.is_empty() else e.who[0])


func show_person(id: int) -> void:
	var w := live.w
	var p = w.people[id]
	_start(p.name)
	_note(live.story.about(id).split(". ", true, 1)[1], INK)
	var now: String = DOING.get(p.act.get("k", ""), "between things")
	if p.status == "dead": now = "dead"
	elif p.status != "free": now = "in the cells"
	elif not p.path.is_empty() and p.act.get("k", "") not in ["flee", "patrol", "stroll"]: now = "on the way (%s)" % now
	_note("Right now: %s.%s" % [now, " Wearing a mask." if p.hidden else ""])
	if p.persona >= 0:
		var x: Dictionary = w.personas[p.persona]
		_row("Secretly %s%s" % [x.name if x.name != "" else "a masked vigilante, still without a name", "" if x.active else ", retired"], TINT.mask, show_event.bind(x.ev))
	for k in w.powers.powers_of(id):
		var power: Dictionary = w.powers.state.powers[k]
		_row("Can %s" % live.can(id, power), TINT.power, show_event.bind(power.from_event))
	_note("Lives at %s. Has %s." % [w.places[p.home].address, live.story.money(p.cash)] + (" Hurt." if p.injury > 25 else "") + (" Arrested %s." % ("once" if p.record == 1 else "%d times" % p.record) if p.record > 0 else ""))
	var close: Array = p.rel.keys()
	close.sort_custom(func(a, b): return p.rel[a] > p.rel[b])
	if not close.is_empty():
		_note("People", INK, 22)
		for q in close.slice(0, 2):
			if p.rel[q] > 15: _row("Close to " + w.people[q].name, Color("#6fc08f"), show_person.bind(q))
		if p.rel[close[-1]] < -15: _row("Cannot stand " + w.people[close[-1]].name, TINT.crime, show_person.bind(close[-1]))
	var known := []
	for b in p.beliefs:
		if b.who >= 0 and b.who != id and b.get("mask", -1) < 0 and b.crime >= 0 and b.crime < w.plans.size(): known.append(b)
	if not known.is_empty():
		_note("What %s thinks happened" % live.story.he(id), INK, 22)
		for b in known.slice(-4):
			var how: String = {saw = "saw it", heard = "heard it", told = "was told"}.get(b.source, b.source)
			_row("%s robbed %s. %s, %d%% sure." % [w.people[b.who].name, w.places[w.plans[b.crime].target].name, live.story.cap(how), roundi(b.sure * 100)], TINT.police, show_event.bind(b.ev))
	var mine := []
	for e in w.events:
		if id in e.who: mine.append(e.id)
	if not mine.is_empty():
		_note("Life so far", INK, 22)
		mine.reverse()
		for e in mine.slice(0, 25): _event_row(e)
	go_to.emit(-1, id)


func show_place(id: int) -> void:
	var w := live.w
	var l = w.places[id]
	_start(_place_name(id))
	if l.kind != "home":
		_note("%s. %s now. %s in the till." % [l.address, "Open" if w.is_open(id) else "Closed", live.story.money(l.cash)], INK)
	if l.owner >= 0: _row("Run by " + w.people[l.owner].name, TINT.money, show_person.bind(l.owner))
	var lives: Array = w.people.filter(func(p): return p.status != "dead" and (p.home == id if l.kind == "home" else p.job == id))
	if not lives.is_empty():
		_note("Lives here" if l.kind == "home" else "Works here", INK, 22)
		for p in lives: _row(p.name + ("" if l.kind == "home" else ", " + p.role), TINT.other, show_person.bind(p.id))
	var inside: Array = w.inside(id)
	_note("Inside: " + (live.story.names(inside) if not inside.is_empty() else "nobody") + ".")
	var here := []
	for e in w.events:
		if e.place == id: here.append(e.id)
	if not here.is_empty():
		_note("What happened here", INK, 22)
		here.reverse()
		for e in here.slice(0, 25): _event_row(e)
	go_to.emit(id, -1)


func show_stories() -> void:
	var w := live.w
	_start("Stories so far")
	var plans: Array = w.plans.duplicate()
	plans.reverse()
	if plans.is_empty(): _note("Nobody has planned a robbery yet. Give it a few days, or tap Next crime.")
	for x in w.personas:
		_row("%s\nIn the mask since day %d" % [live.story.cap(x.name) if x.name != "" else "A masked vigilante with no name yet", x.since + 1], TINT.mask, show_event.bind(x.ev))
	for e in w.events:
		if e.kind == "awakened": _row("%s can %s\nSince day %d" % [live.story.n(e.who[0]), live.can(e.who[0], e.d), e.t / w.DAY + 1], TINT.power, show_event.bind(e.id))
	for q in plans:
		var done: bool = q.step in ["done", "dropped"]
		_row("%s\nDay %d%s" % [live.story.title(q) if done else live.story.n(q.leader) + " is planning something", w.events[q.ev].t / w.DAY + 1, "" if done else ", still going"], TINT.crime if q.step != "dropped" else TINT.other, show_story.bind(q))


func show_story(plan: Dictionary) -> void:
	_start(live.story.title(plan) if plan.step in ["done", "dropped"] else "Still going")
	for id in live.story.chain(plan).ids: _event_row(id)
