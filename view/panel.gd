class_name InfoPanel
extends PanelContainer
## The side panel: why something happened, who a person is, what a place holds, and every robbery so far.
## It only reads the simulation. Sentences come from the simulation's own story writer.

signal go_to(place: int, person: int)
signal closed

const INK := Color("#f3efe4")
const SOFT := Color("#a9b2c8")
const BACK := Color(0.07, 0.09, 0.16, 0.93)
const TINT := {crime = Color("#ff5a4d"), police = Color("#5aa2ff"), money = Color("#f0bf3f"), hurt = Color("#ff9a4a"), talk = Color("#b48cff"), mask = Color("#ff7fc0"), power = Color("#4fe0d0"), above = Color("#cfe6ff"), other = Color("#a9b2c8")}
const KIND := {
	crime = ["copies_mask", "impostor_robs", "fake_wins", "blackmail_note", "asks_again", "exposes", "turns_bad", "slips_out", "relents", "sets_on_racket", "sets_on_ransom", "racket_demand", "racket_paid", "seizes", "locks_up", "ransom_note", "ransom_asked", "ransom_paid", "comes_back", "plan", "cased", "joined", "bought_tool", "lent_gun", "no_loan_gun", "stole_gun", "street_gun", "spotted_fake", "note_refused", "holdup", "broke_in", "alarm", "loot", "got_home", "split", "shortchanged", "left_tool", "panicked", "interrupted", "stalled", "cut_out", "no_show", "refused_job", "postponed", "dropped"],
	police = ["called", "warned", "police_ready", "arrived", "asked_outside", "outside_came", "outside_left", "taken_home", "fight_call", "fight_law", "chase", "lost_chase", "found_tool", "interviewed", "named", "tipped", "asked_shop", "questioned", "alibi", "search_hit", "recovered", "confessed", "let_go", "arrest", "escapes", "new_cell", "slips_away", "taken_back", "gave_up", "held_tongue", "jailed", "solved", "cold", "released", "kept_quiet", "recognised", "put_together", "discovered", "found_casing", "tells_police", "busted"],
	money = ["asks_damage", "demand", "judgment", "signs_for", "buys_bricks", "brings_bricks", "brings_paper", "bank_borrows", "city_borrows", "bank_wont_build", "loan_paid", "job_gone", "back_to_work", "fetches_things", "city_covers", "claim_dropped", "bill", "visit", "visit_over", "day_out", "cards", "friend_loan", "friend_refused", "bank_loan", "bank_refused", "pawned", "shark_loan", "overdue", "debt_paid", "written_off", "short_pay", "eyed_till", "cleaned_out", "laid_off", "fired", "quit", "hired", "rent_short", "got_supplies", "docked", "garnished", "repossessed", "vault_short", "debt_dies", "broke_down", "burst", "finds_car", "car_job", "car_mended", "car_scrapped", "bought_car", "fixed", "drives_again", "worn_out", "sold_out", "crop_lost", "food_relief"],
	talk = ["press_hears", "tells_press", "suspect_says", "writes_up", "prints", "papers_come", "takes_ad", "police_notice", "answers_notice", "named_in_paper", "rumor", "lie", "believed", "guess", "hunch", "says_innocent", "knows_mask", "suspects_mask", "fired_rumor", "cleared", "lets_them", "told_of_mask", "called_hero", "hero_no_more"],
	mask = ["hears_blame", "catches_impostor", "fake_unmasked", "name_ruined", "not_me", "pays_hush", "refuses_hush", "hangs_up", "looks_away", "vows_mask", "takes_case", "hero_confronts", "boss_beaten", "hero_beaten", "follows_home", "names_mask", "storms_in", "mask_broken", "freed", "mask_up", "mask_down", "mask_named", "mask_visit", "gave_back", "left_on_step", "anon_call", "owned_up"],
	power = ["power", "has_power", "second_power", "power_surge", "awakened", "gift", "marked", "teamed_up", "confides", "answers_call", "acts_wrong", "bought_gear", "built_gear", "gear_broke", "gear_empty", "mended_gear", "took_gear", "power_grew", "turned", "stronger", "uses_power", "power_back", "lent_over", "faded", "way_clear", "came_back", "came_down", "caught_it", "got_free", "luck_turns", "mishap", "set_down", "well_again", "fire_out", "poison_out"],
	above = ["weather", "dream", "thought", "stays_away"],
	hurt = ["fight", "fight_start", "react", "brake", "car_hit", "car_thrown", "car_lands", "healed_fast", "blow", "bystander", "fire_starts", "burnt", "eaten", "fire_out_in", "stock_burned", "scorched", "flees_fire", "iced", "soaked", "acid_bites", "wiring_blown", "zapped", "fire_call", "fire_turnout", "fire_arrives", "rescued", "smashed", "groans", "collapse", "moves_in", "dug_out", "site_cleared", "rebuilt", "moves_back", "mended", "broken_up", "threat", "treated", "death", "found_body", "unmasked", "blames", "funeral", "buried", "wake", "left_alone", "came_to", "patched_up"]}
const Tricks := preload("res://powers/city/fight_tricks.gd")
const DOING := {"sell_name": "going to tell what they know", "copycat": "out in somebody else's coat", "stake_out": "lying in wait", "pay_hush": "going to pay for silence", "warn_mask": "calling on somebody about a mask", "lean_on": "going to make a shop pay up", "showdown": "out to settle it", "snatch": "going after somebody", "march": "taking somebody away", "leave_note": "leaving a note on a door", "guard": "keeping watch over somebody", "storm_in": "breaking in to get somebody out", "raid": "going to make an arrest", "pay_up": "taking a ransom over", "tail": "following somebody", "led": "being taken away", "tied": "held prisoner", "park_car": "parking the car", "find_them": "going to find somebody", "head_to": "on the way somewhere they felt like going", "flee_fire": "getting out of a fire", "keep_back": "kept back by a fire", "to_fire": "running to a fire", "fight_fire": "putting out a fire", "duck": "getting down out of the way", "film": "filming a fight", "go_to_hurt": "going to help somebody who is hurt", "pull_away": "dragging somebody out of the way", "see_to": "staying with somebody who is hurt", "fetch_dead": "going to the clinic for the dead", "ask_rebuild": "asking the bank for a loan to build their shop up again", "bring_bricks": "bringing bricks to a building site", "fetch_things": "fetching their things from under what was a building", "put_away": "taking home what was dug out", "ask_station": "asking the police for news", "ask_shop_news": "asking in a shop for news", "ask_news": "asking somebody what they saw, for the newspaper", "ask_suspect": "asking somebody who was named whether it is true", "stack_paper": "bringing paper for the press", "write_up": "writing a story", "print": "printing the newspaper", "take_papers": "taking newspapers round the shops", "dig": "digging in the rubble", "get_out": "getting out of a building that is about to fall", "trapped": "under the rubble", "clear": "clearing rubble", "build": "building a house up again", "buy_bricks": "buying bricks", "demand": "asking for the damage to be paid", "ask_damage": "finding out who broke it", "hearing": "at a hearing about the damage", "run_off": "getting away from a fight", "take_cover": "taking cover from a fight", "watch": "watching a fight", "to_fight": "on the way to a fight", "step_in": "stepping in to stop a fight", "escorted": "on the way to a cell", "sign_off": "looking at a ruin, to sign for the work", "take_back": "looking for somebody who got out of a cell", "get_supplies": "buying what it takes to mend the damage", "mend": "mending the damage", "sleep": "asleep", "work": "at work", "eat": "eating at home", "dine": "eating out", "drink": "having a drink", "shop": "buying groceries", "stroll": "out for a walk", "home": "at home", "rest": "resting",
	"treat": "getting patched up", "patrol": "on patrol", "respond": "answering a call", "rob": "robbing the place", "flee": "running", "case": "looking the place over", "wait": "waiting", "escort": "taking someone in", "take_in": "going to arrest someone",
	"survey": "counting what has been smashed", "phone": "phoning the next town for help", "ration": "eating at the city's expense", "come_in": "on the way in from out of town", "go_home": "on the way home", "drive_out": "driving home", "away": "out of town", "day_out": "leaving town for the day", "see_car": "looking at what became of their car", "order_car": "arranging for a smashed car", "mend_car": "working on a smashed car", "sell_own": "selling something of their own",
	"recruit": "looking for a partner", "buy_tool": "buying a tool", "tip": "talking to the police", "collect": "collecting a debt", "confront": "looking for a fight", "ask": "asking for a loan", "pawn": "at the pawnshop",
	"repay": "paying a debt back", "bank_loan": "asking the bank for money",
	"call": "calling the police", "take_knife": "picking up a knife", "take_bat": "picking up a bat", "borrow_gun": "borrowing a gun", "steal_gun": "after somebody's gun", "street_gun": "buying a gun on the quiet", "interview": "asking a witness what they saw", "question": "questioning a suspect", "ask_shop": "asking around at the shop", "chase": "chasing someone",
	"share": "taking a partner their cut", "lurk": "keeping out of sight", "gather": "meeting the others before a robbery", "backup": "on the way to help",
	"load": "loading up", "haul": "carrying a delivery", "hand_in": "handing in something worn out",
	"sit_out": "sitting outside", "break": "on a break outside", "drop_in": "calling on someone they like", "fetch_battery": "buying a battery for the police car", "fit_battery": "fitting a battery to the police car", "carry_to": "carrying someone to the clinic", "lift": "going to pick up someone who is hurt", "go_to_them": "going to someone who needs their power", "warn": "phoning the police about something they know", "run_to": "running to someone who is dying", "climb_down": "climbing down", "look_into": "looking into a crime",
	"drive": "driving", "browse": "looking around the shop", "savings": "seeing to their savings at the bank", "buy_part": "buying a spare part", "fix": "repairing something", "stuck": "stuck with a broken car",
	"mourn": "at a wake", "look_in": "checking on someone nobody has seen", "buy_gear": "buying gear", "tinker": "working on their gear", "holdup": "robbing the place",
	"fight": "in a fight", "down": "on the ground, hurt",
	"prowl": "out in the mask, watching", "swoop": "going after someone", "call_on": "calling on someone in the mask", "deliver": "giving something back", "unmask": "taking off the mask", "own_up": "owning up"}

var open_city: Callable     # set by the main screen: opens a new city of this size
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
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # so a finger can drag the list by its rows
	body.add_child(b)


func _event_row(id: int, strong := false) -> void:
	var e: Dictionary = live.w.events[id]
	_row("Day %d, %s\n%s" % [e.t / live.w.DAY + 1, live.story.clock(e.t), live.story.line(e)], tint_of(e.kind), show_event.bind(id), strong)


func _place_name(id: int) -> String: return live.story.cap(live.w.places[id].name)


## What this person is said to have done. Not every crime is a robbery.
func _deed(who: int, plan: Dictionary) -> String:
	var name_of: String = live.w.people[who].name
	if plan.mode == "killing": return "%s killed %s" % [name_of, live.w.people[plan.killed[0]].name]
	return "%s %s %s" % [name_of, "broke into" if plan.mode == "break-in" else "robbed", live.w.places[plan.target].name]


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


func show_person(id: int, said := "") -> void:
	var w := live.w
	var p = w.people[id]
	_start(p.name)
	if said != "": _note(said, TINT.above, 21)
	_note(live.story.about(id).split(". ", true, 1)[1], INK)
	var now: String = DOING.get(p.act.get("k", ""), "between things")
	if p.act.get("k", "") == "gather" and w.crime.plan_of(p).get("crew", []).size() < 2: now = "waiting near the place they mean to rob"
	if p.act.get("k", "") == "savings" and p.act.has("amt"): now = "putting money in the bank" if p.act.amt > 0 else "taking money out of the bank"
	if p.status == "dead": now = "dead"
	elif p.status == "away": now = "out of town"
	elif p.status == "trapped": now = "under the rubble"
	elif p.status != "free": now = "in the cells"
	elif p.act.get("k", "") == "down" and p.act.has("held"): now = "lying as if dead" if p.act.held == Tricks.DEATH else Tricks.HOLDS.get(p.act.held, "unable to move")
	elif p.act.get("k", "") == "collect" and p.visitor: now = "here for someone who died"
	elif not p.path.is_empty() and p.act.get("k", "") not in ["flee", "patrol", "stroll", "stuck", "drive"]: now = "on the way (%s)" % now
	_note("Right now: %s.%s" % [now, " Wearing a mask." if p.hidden else ""])
	if p.persona >= 0:
		var x: Dictionary = w.personas[p.persona]
		_row("Secretly %s%s" % [x.name if x.name != "" else "a masked vigilante, still without a name", "" if x.active else ", retired"], TINT.mask, show_event.bind(x.ev))
	for g in live.gifts(id): _row(g[0], TINT.power, show_event.bind(g[1]))
	if p.status not in ["dead", "away"]:
		_row("Give a power", TINT.power, show_give.bind(id), true)
		_row("Plant a thought", TINT.above, show_mind.bind(id, "thought"), true)
		_row("A dream is on its way" if w.dreams.has(id) else "Send a dream", TINT.above, show_mind.bind(id, "dream"), true)
	if not p.load.is_empty():
		var what: String = "%d meals" % p.load.food if p.load.food > 0 else ", ".join(p.load.things.map(func(i): return w.items[i].kind))
		_row("Carrying %s to %s" % [what, w.places[p.load.to].name], TINT.money, show_place.bind(p.load.to))
	var own: int = p.car
	if own >= 0 and w.cars[own].has("station"):       # their own waits until the police car is back
		_note("Has the police car out." if w.cars[own].driver == p.id else "Has the police car for this round.")
		own = w.cars[own].own
	if own >= 0:
		var c: Dictionary = w.cars[own]
		var how: String = {fine = "It runs.", broken = "It has broken down.", in_repair = "Being repaired right now." if p.act.get("k", "") == "fix" and not p.act.get("home", false) and p.path.is_empty() else "The part is bought, not fitted yet.",
			scrapped = "It has been taken apart.", lifted = "Somebody's power has put it across the street.",
			bent = "The workshop has been asked to repair it." if c.has("job") else "Somebody threw it, and it is badly bent." if c.has("rest") else "It is badly bent.", wrecked = "It is a wreck, and the workshop has been asked to clear it." if c.has("job") else "It is a wreck.", away = "It is out of town."}.get(c.state, "")
		var car_line := "Owns a %s car. %s" % [c.color, "Out driving it now." if c.driver == id else how]
		if c.ev >= 0 and c.state != "fine": _row(car_line, TINT.money, show_event.bind(c.ev))
		else: _note(car_line)
	var home_trouble: Dictionary = {} if p.get("visitor") else w.places[p.home].broken
	if not home_trouble.is_empty(): _row({boiler = "No heating at home: the boiler is broken", pipes = "A pipe has burst at home"}[home_trouble.what], TINT.money, show_event.bind(home_trouble.ev))
	_note("Lives %s. Has %s." % ["in the next town" if p.get("visitor") else "at " + w.places[p.home].address, live.story.money(p.cash)] + (" Hurt." if p.injury > 25 else "") + (" Arrested %s." % ("once" if p.record == 1 else "%d times" % p.record) if p.record > 0 else ""))
	_belongings(id)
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
			_row("%s. %s, %d%% sure." % [_deed(b.who, w.plans[b.crime]), live.story.cap(how), roundi(b.sure * 100)], TINT.police, show_event.bind(b.ev))
	var mine := []
	for e in w.events:
		if id in e.who: mine.append(e.id)
	if not mine.is_empty():
		_note("Life so far", INK, 22)
		mine.reverse()
		for e in mine.slice(0, 25): _event_row(e)
	go_to.emit(-1, id)


## The things that are really theirs, wherever those are now, and anything of somebody else's they are holding.
## The car has its own line above. Tapping a thing shows the last that happened to it.
func _belongings(id: int) -> void:
	var w := live.w
	var p = w.people[id]
	_note("Belongings", INK, 22)
	var any := false
	for it in w.items:
		var mine: bool = it.owner.size() == 2 and it.owner[0] == "p" and it.owner[1] == id
		if it.kind == "" or it.kind.begins_with("fitted ") or not mine and it.holder != id: continue      # fitted parts are inside a car or a boiler
		any = true
		var where := ""
		if it.holder >= 0 and it.holder != id: where = "%s has it" % w.people[it.holder].name
		elif it.holder < 0 and it.place >= 0: where = "at home" if it.place == p.home else "at " + w.places[it.place].name
		elif not mine: where = "not %s own" % live.story.his(id)
		var text: String = live.story.cap(it.kind) + (" holding %s" % live.story.money(it.cash) if it.cash > 0 else "") + (", " + where if where != "" else "")
		if it.history.is_empty(): _note(text, INK)
		else: _row(text, TINT.money, show_event.bind(it.history[-1]))
	if not any: _note("Nothing of note.")


## An apartment building: every flat, from the top down, and who lives there. Choosing one opens its floor.
func _show_flats(id: int) -> void:
	var w := live.w
	_start("Apartments at " + w.places[id].address)
	var flats: Array = w.map.lots.filter(func(l): return l.get("tower", -1) == id)
	flats.sort_custom(func(a, b): return [-a.level, a.id] < [-b.level, b.id])
	for l in flats:
		var home: Array = w.people.filter(func(p): return p.status != "dead" and p.home == l.id)
		_row("%s: %s" % [live.story.cap(l.address.get_slice(", ", 1)), live.story.names(home.map(func(p): return p.id)) if not home.is_empty() else "empty"], TINT.other, show_place.bind(l.id))
	go_to.emit(id, -1)


func show_place(id: int) -> void:
	var w := live.w
	var l = w.places[id]
	if l.kind == "flats": return _show_flats(id)
	_start(_place_name(id))
	if l.kind != "home":
		_note("%s. %s now. %s in the till." % [l.address, "Open" if w.is_open(id) else "Closed", live.story.money(l.cash)], INK)
	var things: Array = live.snapshot().goods.get(id, {}).get("stock", [])
	var shelf := things.filter(func(k): return not k.begins_with("broken ") and not k.begins_with("paid-for "))
	var worn := things.filter(func(k): return k.begins_with("broken ")).size()
	if worn > 0: _note("%d broken %s here to be mended." % [worn, "thing" if worn == 1 else "things"])
	if l.kind != "home" and not shelf.is_empty():
		var count := {}
		for k in shelf: count[k] = count.get(k, 0) + 1
		_note("On the shelves: %s." % ", ".join(count.keys().map(func(k): return "%s x%d" % [k, count[k]])))
	if l.kind != "home" and (l.food > 0 or w.goods.WANT.has(l.kind)): _note("Food in store: %s." % ("%d meals" % l.food if l.food > 0 else "none"))
	if not l.beds.is_empty():
		var ripe: int = l.beds.filter(func(b): return b[0] >= w.goods.RIPE).size()
		_note("%d beds: %d ripe to pick, %d growing." % [l.beds.size(), ripe, l.beds.filter(func(b): return b[0] > 0).size() - ripe])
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


# --- influence from above. Nobody is told what to do; they decide what to make of it. ---

const SKIES := [["clear", "Clear sky", "Everyone sees and hears as far as they can."], ["rain", "Rain", "Harder to see far, and to hear."],
	["storm", "Storm", "Thunder covers a lot of noise. A good night for a break-in."], ["fog", "Fog", "Nobody can see across the street."], ["heat", "Heat wave", "Tempers run short."]]

func show_above(said := "") -> void:
	_start("From above")
	if said != "": _note(said, TINT.above, 21)
	_row("Choose anyone in the city\nGive them a power, a thought or a dream", TINT.above, show_people, true)
	_note("Change the sky for 12 hours. People react to it in their own way.")
	for s in SKIES:
		var on: bool = live.w.sky.kind == s[0]
		_row("%s%s\n%s" % [s[1], ", now" if on else "", s[2]], TINT.above, func():
			live.w.above.weather(s[0], 12)
			show_above(), on)
	_note("Somebody to start with", INK, 22)
	_note("Pick a person here, or tap anyone in the city.")
	for p in _worth_a_dream(): _row(p[1], TINT.above, show_person.bind(p[0]))


## Everybody who is in the city, by name, so nobody has to be caught with a fingertip.
func show_people() -> void:
	var w := live.w
	_start("Everybody")
	_row("Back", TINT.other, show_above)
	var all: Array = w.people.filter(func(p): return p.status not in ["dead", "away"])
	all.sort_custom(func(a, b): return a.name < b.name)
	for p in all: _row(p.name, TINT.other, show_person.bind(p.id))


## The people a dream could matter to most right now.
func _worth_a_dream() -> Array:
	var w := live.w
	var out := []
	var seen := {}
	for q in w.plans:
		if q.step in ["done", "dropped"] or seen.has(q.leader) or w.people[q.leader].status != "free": continue
		seen[q.leader] = true
		out.append([q.leader, "%s, who is planning something" % w.people[q.leader].name])
	for p in w.people:
		if p.role != "detective" or p.status != "free": continue
		out.append([p.id, "%s, detective" % p.name])
		break
	var worst := []
	for p in w.people:
		if p.status != "free" or seen.has(p.id): continue
		for q in p.rel:
			if w.people[q].status != "dead" and (worst.is_empty() or p.rel[q] < worst[2]): worst = [p.id, q, p.rel[q]]
	if not worst.is_empty() and worst[2] < -10: out.append([worst[0], "%s, who cannot stand %s" % [w.people[worst[0]].name, w.people[worst[1]].name]])
	return out.slice(0, 5)


## A thought lands at once, on somebody awake. A dream waits for them to wake. Either way they make up their own mind.
func show_mind(id: int, how: String) -> void:
	var w := live.w
	var p = w.people[id]
	var he: String = live.story.he(id)
	_start("A %s for %s" % [how, p.name])
	_row("Back to %s" % p.name, TINT.other, show_person.bind(id))
	if how == "dream" and w.dreams.has(id):
		_note("One is already on its way. It comes the next time %s wakes." % he, INK)
		return
	if how == "thought" and not w.above.can_think(id):
		_note("Not now: %s. A dream can still be sent." % ("%s is asleep" % p.name if w.asleep(p) else "one thought was planted lately" if w.tick < p.thought_at + 2 * w.above.HOUR else "%s is in no state to stop and think" % p.name), INK)
		return
	_note(("It comes at once." if how == "thought" else "It comes when %s next wakes." % he) + " What %s makes of it depends on who %s is." % [he, he])
	var alive: Array = p.rel.keys().filter(func(q): return w.people[q].status not in ["dead", "away"] and q != id)
	alive.sort_custom(func(a, b): return p.rel[a] < p.rel[b])
	if how == "thought":
		var friends: Array = alive.filter(func(q): return p.rel[q] >= -10.0)
		friends.reverse()
		for q in friends.slice(0, 2): _mind_row(id, how, "Go and find %s" % w.people[q].name, "see", {"who": q})
		var been := {}
		for l in w.places:
			if l.kind in ["bar", "diner", "clinic", "police", "bank"] and not been.has(l.kind) and l.id != w.map.place_of(p.pos) and w.is_open(l.id):
				been[l.kind] = true
				_mind_row(id, how, "Go to %s" % l.name, "go", {"place": l.id})
	if not alive.is_empty():
		if p.rel[alive[0]] < 0: _mind_row(id, how, "Let it go with %s" % w.people[alive[0]].name, "peace", {"who": alive[0]})
		_mind_row(id, how, "%s is against you" % w.people[alive[-1]].name, "anger", {"who": alive[-1]})
	if p.job >= 0: _mind_row(id, how, "Something terrible will happen at %s" % w.places[p.job].name, "danger", {"place": p.job})
	for q in w.plans:
		if q.leader == id and not q.step in ["done", "dropped"] and q.target >= 0 and q.target != p.job: _mind_row(id, how, "Something terrible will happen at %s" % w.places[q.target].name, "danger", {"place": q.target})
	_mind_row(id, how, "What you did", "guilt", {})
	for i in range(w.plans.size() - 1, -1, -1):   # the latest crime they had no part in
		var q: Dictionary = w.plans[i]
		if q.crime_ev < 0 or id in q.crew: continue
		_mind_row(id, how, "%s. This is true." % _deed(q.leader, q), "who", {"crime": q.id, "who": q.leader})
		for other in alive:
			if other in q.crew: continue
			_mind_row(id, how, "%s. This is a lie." % _deed(other, q), "who", {"crime": q.id, "who": other})
			break
		break


func _mind_row(id: int, how: String, text: String, tells: String, about: Dictionary) -> void:
	_row(text, TINT.above, func():
		if how == "dream":
			if live.w.above.dream(id, tells, about): show_person(id, "%s will dream it when %s next wakes." % [live.w.people[id].name, live.story.he(id)])
			else: show_person(id, "That dream could not be sent.")
		else:
			var ev: int = live.w.above.thought(id, tells, about)
			show_person(id, live.story.line(live.w.events[ev]) if ev >= 0 else "That thought could not be planted."))


const STRENGTHS := [[15, "Weak"], [35, "Fair"], [60, "Strong"], [85, "Huge"], [100, "Utmost"]]
const WELL_KNOWN := "well known"
var strength := 35


## Any power in the catalog, at any strength, straight from above. What they do with it is up to them.
func show_give(id: int) -> void:
	var w := live.w
	var p = w.people[id]
	_start("A power for %s" % p.name)
	var held: Array = _held(id)
	if not held.is_empty():
		_note("Has " + ", ".join(held.map(func(h): return "%s, %d out of 100" % [KnownPowers.name_of(h.id), h.strength])) + ".", INK)
	if held.size() >= KnownPowers.MOST:
		_note("That is as many as one person can hold.")
		_row("Back to %s" % p.name, TINT.other, show_person.bind(id))
		return
	_note("How strong?")
	var line := HBoxContainer.new()
	for s in STRENGTHS:
		var b := Button.new()
		b.text = "%s\n%d" % [s[1], s[0]]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 54)
		b.focus_mode = Control.FOCUS_NONE
		style_button(b, s[0] == strength)
		if s[0] == strength:
			for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, BACK)
		b.pressed.connect(func():
			strength = s[0]
			show_give(id))
		line.add_child(b)
	body.add_child(line)
	_note("Which kind?")
	var groups := {WELL_KNOWN: 0}
	for power in EffectWorld.catalog().values():
		groups[power.group] = 0
	for g in groups: _row(live.story.cap(g), TINT.power, show_kind.bind(id, g))


func _held(id: int) -> Array:
	return KnownPowers.each(live.w.powers.state.known.get(id, {}))


func show_kind(id: int, group: String) -> void:
	var w := live.w
	var all: Dictionary = EffectWorld.catalog()
	_start("%s, %d out of 100" % [live.story.cap(group), strength])
	_row("Back", TINT.other, show_give.bind(id))
	_note("Tap one to give it to %s." % w.people[id].name)
	var held: Array = _held(id).map(func(h): return h.id)
	var fits: Array = all.keys().filter(func(k): return (all[k].fame == 1 if group == WELL_KNOWN else all[k].group == group) and k not in held)
	fits.sort_custom(func(a, b): return [all[a].fame, all[a].name] < [all[b].fame, all[b].name])
	var none := true
	for k in fits:
		var uses: Array = w.habits.known.uses_of(k, strength)
		if uses.is_empty(): continue          # nothing it could do in this city at this strength
		none = false
		_row("%s\n%s" % [all[k].name, ", ".join(uses.map(func(u): return u.name))], TINT.power, give.bind(id, k))
	if none: _note("None of these can do anything yet at this strength.")


## What they want to do with it comes from who they are, as it does when a power wakes by itself.
func give(id: int, power: String) -> void:
	var w := live.w
	var p = w.people[id]
	if p.status in ["dead", "away"]:
		show_person(id, "That cannot reach %s now." % p.name)
		return
	var ev: int
	if _held(id).is_empty():
		var role: Dictionary = w.powers.state.roles.get(id, {})
		ev = w.habits.gift(id, power, strength, role.choice if not role.is_empty() else OriginMaker.choose(p, "always").choice)
	else:
		ev = w.habits.gift_more(id, power, strength)
	if ev < 0:
		show_person(id, "That power could not be given.")
		return
	var want: String = WANTS.get(w.powers.state.roles.get(id, {}).get("choice", ""), "")
	show_person(id, "%s now has %s.%s" % [p.name, KnownPowers.name_of(power), " %s." % want if want != "" else ""])


const SIZES := [["small", "Small", "One district, about 30 people. The best choice for a phone."],
	["medium", "Medium", "Several districts, about 100 people."],
	["downtown", "Downtown", "Towers of seven to eleven floors, every one lived in."],
	["metro", "Metro", "Four districts under towers of up to eighteen floors, about 300 people. Best on a computer."],
	["large", "Large", "Nine low districts, about 260 people. It needs a computer."]]

## Asks how big the next city should be.
func show_cities() -> void:
	_start("New city")
	_note("Every city has its own streets, people and troubles.")
	for s in SIZES: _row("%s\n%s" % [s[1], s[2]], TINT.other, open_city.bind(s[0]), live.w.map.size == s[0])


const WANTS := {protect = "Wants to help people", revenge = "Knows who deserves it", profit = "After money", rule = "Wants to run this town", carry_on = "Just lives with it"}

## Everybody who has a power, the strongest first, with what they want and what they are doing.
func show_powers() -> void:
	var w := live.w
	var all: Array = w.people.filter(func(p): return not live.gifts(p.id).is_empty())
	var now: Array = all.filter(func(p): return p.status != "dead")
	_start("%d %s with a power" % [now.size(), "person" if now.size() == 1 else "people"])
	_note("Out of %d in this city. Tap one to see who they are." % w.people.filter(func(p): return p.status != "dead" and not p.visitor).size())
	var strong := func(p) -> int: return KnownPowers.each(w.powers.state.known.get(p.id, {})).reduce(func(best: int, one: Dictionary) -> int: return maxi(best, one.strength), 0)
	all.sort_custom(func(a, b): return [a.status == "dead", -strong.call(a), a.id] < [b.status == "dead", -strong.call(b), b.id])
	for p in all:
		var k: Dictionary = w.powers.state.known.get(p.id, {})
		var what: String = "\n".join(KnownPowers.each(k).map(func(one): return "%s, %d out of 100" % [KnownPowers.name_of(one.id), one.strength])) if not k.is_empty() else live.gifts(p.id)[0][0]
		var masked: bool = p.persona >= 0 and w.personas[p.persona].active
		var line: String = "Dead" if p.status == "dead" else WANTS.get(w.powers.state.roles.get(p.id, {}).get("choice", ""), "") + (". Has a mask for the night" if masked else "")
		_row("%s\n%s%s" % [p.name, what, "\n" + line if line != "" else ""], TINT.mask if masked else TINT.power if p.status != "dead" else TINT.other, show_person.bind(p.id))
	if all.is_empty(): _note("Nobody yet. Powers wake when something shakes somebody up.")


func show_stories() -> void:
	var w := live.w
	_start("Stories so far")
	for i in range(w.sagas.size() - 1, -1, -1):
		var s: Dictionary = w.sagas[i]
		if s.evs.is_empty(): continue
		_row("%s\nDay %d%s" % [w.drama.title(s, live.story), s.since + 1, ", still going" if s.step != "over" else ""], TINT.mask if s.step != "over" else TINT.crime, show_saga.bind(i))
	var plans: Array = w.plans.duplicate()
	plans.reverse()
	if plans.is_empty(): _note("Nobody has planned a robbery yet. Give it a few days, or tap Next crime.")
	for x in w.personas:
		_row("%s\nIn the mask since day %d" % [live.story.cap(x.name) if x.name != "" else "A masked vigilante with no name yet", x.since + 1], TINT.mask, show_event.bind(x.ev))
	for e in w.events:
		if e.kind in ["awakened", "gift", "second_power"]:
			var what: String = "has " + KnownPowers.words(e.d) if e.d.has("known") else "can " + live.can(e.who[0], e.d)
			_row("%s %s\nSince day %d" % [live.story.n(e.who[0]), what, e.t / w.DAY + 1], TINT.power, show_event.bind(e.id))
	for q in plans:
		var done: bool = q.step in ["done", "dropped"]
		_row("%s\nDay %d%s" % [live.story.title(q) if done else live.story.n(q.leader) + " is planning something", w.events[q.ev].t / w.DAY + 1, "" if done else ", still going"], TINT.crime if q.step != "dropped" else TINT.other, show_story.bind(q))


func show_saga(i: int) -> void:
	var s: Dictionary = live.w.sagas[i]
	_start(live.w.drama.title(s, live.story))
	for id in s.evs: _event_row(id)


func show_story(plan: Dictionary) -> void:
	_start(live.story.title(plan) if plan.step in ["done", "dropped"] else "Still going")
	for id in live.story.chain(plan).ids: _event_row(id)
