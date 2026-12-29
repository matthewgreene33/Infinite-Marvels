extends "res://sim/world.gd"
## The real city with a witness standing in it. It changes nothing and rolls no dice. Each time the city
## logs an event or moves money, it compares the claim with the state of the world at that moment.

const FACE_TO_FACE := ["cards", "friend_loan", "friend_refused", "bank_loan", "bank_refused", "pawned", "shark_loan", "threat", "cleaned_out", "joined",
	"refused_job", "bought_tool", "interviewed", "asked_shop", "questioned", "acts_wrong", "bought_gear", "mended_gear", "took_gear", "confessed", "let_go", "hunch", "search_hit", "treated", "gave_up", "says_innocent",
	"rumor", "lie", "owned_up", "fired_rumor", "split", "shortchanged", "mask_visit", "believed", "gave_back", "arrest", "sold_vial", "teamed_up", "alibi", "put_together", "funeral", "found_body", "told_of_mask", "asks_damage", "demand", "judgment", "city_covers"]
## Every kind of line that has been read against the code. A new kind fails until someone does that for it.
const READ := ["lent_gun", "no_loan_gun", "stole_gun", "street_gun", "spotted_fake", "note_refused", "calls_partner", "backs_up", "confides", "blackmail_note", "not_me", "pays_hush", "asks_again", "refuses_hush", "exposes", "hangs_up", "looks_away", "slips_out", "relents", "copies_mask", "impostor_robs", "hears_blame", "catches_impostor", "fake_unmasked", "fake_wins", "name_ruined", "turns_bad", "racket_demand", "racket_paid", "racket_refused", "racket_beats", "vows_mask", "takes_case", "hero_confronts", "boss_beaten", "hero_beaten", "swears_payback", "follows_home", "names_mask", "seizes", "locks_up", "ransom_note", "ransom_asked", "ransom_paid", "storms_in", "freed", "mask_broken", "let_go_captive", "busted", "tells_police", "ran_off", "comes_back", "sets_on_racket", "sets_on_ransom", "alarm", "alibi", "anon_call", "answers_call", "arrest", "arrived", "asked_shop", "awakened", "bank_loan", "bank_refused", "believed", "bill", "blames", "blow",
	"bought_tool", "breakage", "broke_in", "broken_up", "buried", "bystander", "called", "cards", "cased", "chase", "cleaned_out", "cleared", "cold", "confessed", "crate",
	"crate_collected", "cut_out", "death", "debt_dies", "debt_paid", "discovered", "dream", "dropped", "eyed_till", "fight", "fight_start", "fired", "fired_rumor", "found_body",
	"found_tool", "friend_loan", "friend_refused", "funeral", "gave_back", "gave_up", "got_home", "guess", "held_tongue", "hired", "holdup", "hunch", "interrupted", "interviewed",
	"jailed", "joined", "kept_quiet", "knows_mask", "lab_accident", "laid_off", "left_alone", "left_on_step", "left_tool", "let_go", "lets_them", "lie", "loot", "lost_chase",
	"marked", "mask_down", "mask_named", "mask_up", "mask_visit", "moved_in", "named", "no_show", "overdue", "owned_up", "panicked", "pawned", "plan", "postponed", "power",
	"put_together", "questioned", "quit", "recognised", "recovered", "refused_job", "released", "rent_short", "rumor", "says_innocent", "search_hit", "shark_loan", "short_pay",
	"shortchanged", "sold_vial", "solved", "split", "stalled", "stays_away", "suspects_mask", "teamed_up", "threat", "tipped", "took_serum", "took_vial", "treated", "unmasked",
	"weather", "written_off", "thought", "dropped_in",
	"turned", "acts_wrong", "came_to", "power_grew", "bought_gear", "mended_gear", "built_gear", "gear_empty", "gear_broke", "took_gear", "patched_up",
	"broke_down", "burst", "fixed", "drives_again", "docked", "repossessed", "garnished", "vault_short", "found_casing", "wake",
	"crop_lost", "sold_out", "worn_out", "food_relief", "told_of_mask", "called_hero", "hero_no_more", "stronger", "healed_fast",
	"fight_move", "smashed", "burnt", "eaten", "wiring_blown", "fire_starts", "fire_out_in", "stock_burned", "scorched", "flees_fire", "iced", "soaked", "acid_bites", "zapped", "fire_call", "fire_turnout", "fire_arrives", "rescued", "got_supplies", "mended", "gift", "has_power", "second_power", "power_surge",
	"react", "filmed", "pulls_away", "helped_up", "sells_film", "fight_call", "fight_law", "brake", "car_hit",
	"asks_damage", "demand", "judgment", "city_covers", "claim_dropped",
	"visit", "visit_over", "day_out", "taken_home", "asked_outside", "outside_came", "outside_left", "fire_out",
	"car_thrown", "car_lands", "car_wrecked", "got_free", "power_back", "sees_again", "hears_again", "poison_out", "seen_again",
	"uses_power", "way_clear", "lent_over", "faded", "came_down", "strong_again", "well_again", "caught_it", "mishap", "luck_turns", "came_back", "set_down",
	"finds_car", "car_job", "car_mended", "car_scrapped", "bought_car", "warned", "police_ready",
	"groans", "collapse", "moves_in", "dug_out", "moves_back", "signs_for", "buys_bricks", "brings_bricks", "site_cleared", "rebuilt",
	"press_hears", "tells_press", "writes_up", "prints", "papers_come", "takes_ad", "named_in_paper", "police_notice", "answers_notice",
	"job_gone", "back_to_work", "bank_wont_build", "loan_paid", "fetches_things", "suspect_says", "brings_paper", "bank_borrows", "escapes", "new_cell", "slips_away", "taken_back", "city_borrows"]
const WORDED := ["crate", "crate_collected", "treated", "bank_loan", "bank_refused", "loot", "funeral", "buried", "cut_out", "split", "turned", "came_to", "laid_off", "buys_bricks", "brings_bricks"]   # rules that depend on the wording
const CUSTOMER := ["dine", "shop", "drink", "treat", "bank_loan", "pawn", "case", "buy_tool", "ask", "home", "stroll", "savings", "browse", "buy_part", "buy_gear"]
const EATEN := ["grocery", "diner", "bar"]     # places that sell food and drink

var story
var wrong := {}              # claim -> [text]
var said := {}               # event kind -> how often it was shown
var flows := {}              # "from > to (why)" -> [times, dollars]
var far := {}                # the same, for money that moved while the person was somewhere else
var start_cash := {}
var net := {}
var acts := {}
var runners := []            # [who, from whom, tick, event] each time someone is said to get away
var unstocked := {}          # shop kind -> [sales, dollars] of food and drink that was never on a shelf
var plates := []             # [place, meals eaten so far] for each plate or drink sold this tick
var spells := []             # [who, from tick, to tick, event] each time someone is put to sleep
var made := {}               # kind -> how many goods appeared after the first day out of nothing
var smash_seen := {}         # smashed event -> who could see it, worked out here and not taken from the claim
var owed := []               # [tick, event, claim] each time money for damage is promised or paid
var paid := []               # [tick, from, to, amount]: the last payments
var town_low := 1 << 40      # the least the next town ever had left to spend
var handed := {}             # person -> all they ever paid anybody
var came_with := {}          # visitor -> what they had paid before this visit
var knocks := []             # [tick, event] each time a thrown car hits somebody
var healed := []             # [tick, event] each time the clinic is said to cure somebody of poison or fever
var woke_at := {}            # person -> when they last got up
var was_asleep := {}
var effects := {}            # power effect -> how often it was used
var peace_seen := {}
var was_trapped := {}        # who lay under rubble a tick ago
var fell_on := {}            # collapse -> who this check counted inside
var homes_lost := {}         # building -> person -> where they lived in it
var dug := {}                # collapse -> ticks somebody really dug there
var site_work := {}          # collapse -> ticks somebody really worked on the site
var site_paid := 0           # all that banks paid for clearing, building and bricks
var rebuilt_cost := 0
var brick_pay := 0           # loads of bricks really paid for in the next town
var brick_came := 0
var fells := []              # [tick, event] each time a building groans or comes down
var first_sheets := -1       # paper in the city on the first day
var answers := []            # [tick, event] each time somebody decides to answer a notice
var worked_on := {}           # car -> ticks a mender really stood at it with the work in hand
var moved_car := []          # [event, metres] how far a mended car jumps to its parking space
var buyers := []             # [tick, event] each time a car is said to be bought and driven home
var fetched := {}            # dead visitor -> the event in which somebody took them home
var gone_from := {}          # person -> where they were when they were shut out of the world
var used := []               # [tick, event, what was so before] each time a power is used outside a fight
var landed := []             # [tick, event] each time a car is thrown
var tricks := []             # [tick, event] each time a power is said to do more than hurt or push
var aloft := {}              # person -> how high up they were a tick ago
var movers := []             # [who, from, tick, event] each time someone runs or takes cover from a fight
var calls := []              # [tick, event] each time an officer is sent to a fight
var duds := []               # [tick, event] each time a power hits without hurting or moving anybody
var smashes := []            # [tick, event] each time a wall or a piece of furniture breaks
var gifts := []              # [who, power, tick, event] each time a power is given
var bought := []             # [who, what, tick, event] each time gear is bought
var taken := {}              # who -> [which loose thing they hold, the fight]
var trips := []              # [who, place, tick, event] each time someone is said to drive somewhere
var first_items := 0         # goods that existed on the first day
var city_low := 1 << 40      # the least the city budget ever held
var used_up := {}             # "place tile thing" -> event in which that loose thing was broken
var fetched_sheets := 0
var paper_paid := []         # [tick, newspaper, amount] paid to the next town
var cell_was := {}           # prisoner -> [status, days left, in which station]
var loose := {}              # who got away from a fallen station -> days they still had
var led := []                # [tick, event, person] each time somebody is taken to a cell, or runs
var filming := {}            # [person, fight] -> ticks they really held a phone up with the fight in view
var steppers := []           # [tick, event] each time somebody goes to break a fight up
var clashed := []
var moved := {}              # reactions after which somebody really went somewhere
var coats := []              # [tick, event] each time a power comes with a mask
var had_job := {}            # person -> [place, role] a tick ago
var lay_at := {}             # thing -> where it lay a tick ago
var lent := {}               # shop -> what the bank paid to build it up again
var given_back := {}         # shop -> how much of that the bank got back
var works := []              # [person, place, tick] each time someone set out for work


func note(claim: String, id: int) -> void:
	if not wrong.has(claim): wrong[claim] = []
	wrong[claim].append(id)


# ---- money

## What a power is said to have done to somebody, a tick after it hit them.
func _trick(id: int) -> void:
	var e: Dictionary = events[id]
	var st: Dictionary = get("powers").state
	var x: Person = people[e.who[1]]
	if x.status == "dead": return
	for did in e.d.get("did_to", []):
		var ok := true
		match did:
			"hold": ok = st.stuck.has(x.id) and _word(st.stuck[x.id].kind) in story.line(e) or events.slice(id).any(func(q): return q.kind == "got_free" and q.who[0] == x.id)
			"poison": ok = st.poison.has(x.id)
			"blind": ok = st.blind.has(x.id)
			"deafen": ok = st.deaf.has(x.id)
			"block_power": ok = st.away.has(x.id)
			"take_power": ok = st.away.has(x.id) and _one(st.known.get(e.who[0], {}), e.d.lost).get("id", "") == e.d.lost
			"quake": ok = events.slice(id).any(func(q): return q.kind == "smashed" and q.causes[0] == id)
			"teleport_other": ok = e.d.sent > 0
			"sickness": ok = st.ill.has(x.id)
			"curse": ok = st.cursed.has(x.id)
			"age_other", "shrink_other": ok = st.weak.has(x.id)
			"banish":
				ok = st.banished.has(x.id) and x.status == "away"
				gone_from[x.id] = x.pos
			"copy_power", "swap_power": ok = st.away.has(e.who[0])
			"peace": ok = st.zones.any(func(z): return z.kind == "peace" and z.ev == id)
			"slick": ok = st.zones.any(func(z): return z.kind == "slick" and z.ev == id)
			"anger": ok = e.d.set_on.size() == 2 and events.slice(id).any(func(q): return q.kind == "fight_start" and e.d.set_on[0] in q.who and e.d.set_on[1] in q.who)
		if not ok: note("blow: '%s', and it is not so" % did, id)
	if "scream" in e.d.power and not e.d.has("broke") and e.d.dmg <= 0 and e.d.get("did_to", []).is_empty(): note("blow: a scream that does nothing", id)


## Everything a power is said to have done outside a fight, a tick later. `was` is how things stood just before.
func _used_power(id: int, was: Dictionary) -> void:
	var e: Dictionary = events[id]
	var d: Dictionary = e.d
	var st: Dictionary = get("powers").state
	var x: Person = people[e.who[0]]
	var o: Person = people[e.who[1]] if e.who.size() > 1 else x
	var plan: Dictionary = {}
	for q in plans: if q.crime_ev >= 0 and q.crime_ev in e.causes: plan = q
	var bad := ""
	match d.effect:
		"sight", "hearing": if plan.is_empty() or plan.target != d.target or crime.belief(x, plan.id).is_empty(): bad = "there was no robbery there, or they did not learn of it"
		"talk_mind": if plan.is_empty(): bad = "about nothing"
		"true_sight", "track", "see_past", "read_object", "find_metal", "animals", "ask_dead":
			if plan.is_empty() or o.id not in plan.crew: bad = "names somebody who did not do it"
			elif d.effect == "true_sight" and not o.persona >= 0 and crime.belief(x, plan.id).is_empty(): bad = "nobody in a mask"
			elif d.effect == "ask_dead" and (_scene(plan) != d.target or not people.any(func(q): return q.status == "dead" and events[q.died_ev].place == d.target and (plan.mode != "killing" or q.died_ev >= plan.crime_ev))): bad = "nobody died there"
			elif d.effect == "find_metal" and items[plan.tool].holder != o.id and items[plan.tool].place != o.home: bad = "they do not have it"
			elif d.effect in ["see_past", "read_object"] and (_scene(plan) != d.target or x.pos.distance_squared_to(places[d.target].front if d.target >= 0 else plan.at) > 64 and (plan.get("mode", "") != "killing" or not plan.has("at") or x.pos.distance_squared_to(plan.at) > 64) and (d.target < 0 or map.place_of(x.pos) != d.target)): bad = "they are not there"
		"see_future", "danger_sense":
			if not st.expects.values().any(func(q): return q.ev == id): bad = "nothing is coming"
			elif "tells the police" in story.line(e) and not events.slice(id).any(func(q): return q.kind == "called" and x.id in q.who): bad = "'tells the police to be ready', and tells nobody"
		"invisible": if not st.unseen.has(x.id): bad = "can still be seen"
		"darkness", "light", "silence", "flood", "slick", "peace":
			var kind: String = {"darkness": "dark", "silence": "silent"}.get(d.effect, d.effect)
			if not st.zones.any(func(z): return z.kind == kind and z.ev == id): bad = "nothing changed there"
		"haste": if e.who.slice(1).any(func(q): return not st.hasted.has(q)): bad = "not everybody runs faster"
		"portal": if not x.pos == places[x.home].safe and map.place_of(x.pos) != x.home: bad = "did not get home"
		"wall", "plants", "move_car":
			if d.tiles.any(func(t): return map.tile(Vector2i(t[0], t[1])) != map.SOLID): bad = "the street is open"
			elif d.effect == "move_car" and cars[d.car].spot >= 0 and map.spots[cars[d.car].spot].tile not in d.tiles.map(func(t): return Vector2i(t[0], t[1])): bad = "the car never moved"
		"leap", "climb": if d.metres <= 0: bad = "went nowhere"
		"rewind": if o.injury >= was.injury: bad = "just as hurt as before"
		"cure":
			for q in e.who.slice(1): if ["poison", "blind", "deaf", "ill"].any(func(key): return st[key].has(q)): bad = "still suffers from it"
		"boost_power", "lend_power", "give_power": if not st.lent.has(o.id) or not st.known.has(o.id): bad = "has no more than before"
		"mend_thing":
			if d.done and get("smashed").any(func(b): return b.at == d.at and b.ev in e.causes): bad = "still broken"
			if d.done and d.what in ["wall", "window"] and map.tile(Vector2i(d.at[0], d.at[1])) == map.RUBBLE: bad = "still a hole"
		"make_thing": if not items.any(func(q): return q.kind == d.what and id in q.history): bad = "no such thing"
		"undying", "revive":
			if o.status == "dead" or st.stuck.get(o.id, {}).get("kind", "") != "death": bad = "died anyway"
			elif d.effect == "revive" and (x.pos - o.pos).length_squared() > 8: bad = "'reaches' them, and is somewhere else"
		"recall":
			for b in x.beliefs:
				if b.crime >= 0 and b.has("recalled") and b.get("of", -1) >= 0 and b.source == "saw" and _scene(plans[b.crime]) == d.target and b.ev in e.causes:
					var y: Person = people[b.of]
					if b.has("real") and (d.get("of", b.of) == b.of and d.details.any(func(key): return b.looks.get(key, "") != b.real[key]) or "every detail" in story.line(e) and b.looks != b.real): bad = "a detail is not what they saw"
					elif b.has("real"): pass
					elif d.details.any(func(key): return b.looks.get(key, "") != {"height": y.height, "build": y.build, "coat": b.looks.get("coat", "")}[key]): bad = "a detail is wrong"
					elif "every detail" in story.line(e) and (b.looks.get("height", "") != y.height or b.looks.get("build", "") != y.build): bad = "'every detail right', and one is still wrong or missing"
		"random_power":
			if _one(st.known.get(x.id, {}), d.got).get("id", "") != d.got: bad = "does not have it"
			elif "wakes up" in story.line(e) and events[id].t - woke_at.get(x.id, -NEVER) > 2 * HOUR: bad = "'wakes up' with it, hours after getting up"
		"link": if d.who < 0 or not [x, o].all(func(q): return q.beliefs.any(func(b): return b.who == d.who)): bad = "they do not both know a name"
		"rumor":
			if d.heard != e.who.size() - 2 or e.who.slice(2).any(func(q): return not people[q].beliefs.any(func(b): return b.crime >= 0 and b.who == e.who[1] and _scene(plans[b.crime]) == d.target)): bad = "nobody heard it"
			elif not plan.is_empty() and d.right != (e.who[1] in plan.crew): bad = "wrong about whether it is a lie"
		"dream": if not was.asleep or not get("dreams").has(o.id) and not events.slice(id).any(func(q): return q.kind == "dream" and q.who[0] == o.id): bad = "they were not asleep, or dreamed nothing"
		"thought": if was.asleep or x.status in ["dead", "away"] or not d.sent: bad = "asleep or gone, and cannot have had it"
		"dropped_in": if events[e.causes[0]].kind != "thought" or events[e.causes[0]].who != e.who or x.status != "free" or o.status != "free" or x.pos.distance_to(o.pos) > 4.0: bad = "nobody sent them, or they are not together"
		"confess": if plan.is_empty() or o.id not in plan.crew: bad = "nothing on their conscience"
		"change_past":
			if places[d.target].cash != was.till + d.get("amt", 0) or d.get("amt", 0) != plan.get("loot", 0): bad = "the money did not all go back"
			elif people.any(func(q): return q.id != x.id and q.beliefs.any(func(b): return b.crime == plan.id)): bad = "somebody else remembers"
			else:
				var after := {plan.crime_ev: true}
				for q in events.slice(plan.crime_ev, id): if q.causes.any(func(c): return after.has(c)): after[q.id] = true
				for q in people:
					if q.id != x.id and q.grudges.any(func(g): return not g.get("done", false) and after.has(g.get("ev", -1))): bad = "somebody else still bears a grudge over it"
					if q.id != x.id and not q.conscience.is_empty() and cases[q.conscience.case].crime == plan.id: bad = "somebody still has it on their conscience"
					if q.injury > 0.0 and after.has(q.hurt_ev): bad = "'nobody ever robs' it, and somebody is still hurt from it"
				if get("smashed").any(func(b): return after.has(b.ev)): bad = "'nobody ever robs' it, and something is still broken from it"
		"sense_hurt": if o.status != "dead": bad = "nobody died"
		"take_wounds": if o.injury >= was.injury or x.injury <= was.mine: bad = "no wounds went over"
		"teach": if st.taught.get(o.id, 0.0) <= 0.0: bad = "learned nothing"
		"awaken": if _one(st.known.get(o.id, {}), d.got).get("id", "") != d.got: bad = "has no such power"
		"tempt": if o.honesty >= was.honesty: bad = "is as honest as before"
		"carry": if not st.carried.has(o.id): bad = "carries nobody"
		"curse", "sickness":
			var key := "cursed" if d.effect == "curse" else "ill"
			if not st[key].has(o.id): bad = "nothing happened to them"
			elif "they love" in story.line(e) and d.get("everyone", []).any(func(q): return o.rel.get(q, 0.0) < 40.0): bad = "'people they love', and they do not"
		"snow": if sky.kind != "snow": bad = "no snow"
		"hide_others": if e.who.any(func(q): return not st.unseen.has(q)): bad = "can still be seen"
		"hide": if not st.unseen.has(x.id): bad = "can still be seen"
		"possess": if st.stuck.get(x.id, {}).get("kind", "") != "empty": bad = "their own body did not drop"
		"good_driver": if not x.act.has("car") and x.car < 0: bad = "drives no car"
		_: bad = "nobody has checked this one"
	if bad != "": note("uses_power: %s: %s" % [d.effect, bad], id)


## The building it happened in, or -1 for out on the street.
func _scene(plan: Dictionary) -> int:
	return map.place_of(plan.at) if plan.get("mode", "") == "killing" and plan.has("at") else plan.target


func _word(kind: String) -> String: return load("res://powers/city/fight_tricks.gd").HOLDS[kind]


func pay(from: Array, to: Array, amount: int) -> int:
	var n := super(from, to, amount)
	if n <= 0: return n
	paid.append([tick, from, to, n])
	if (from[0] == "c" and not (to[0] == "l" and places[to[1]].kind == "bank") or from[0] == "l" and places[from[1]].kind == "bank" and to[0] != "c" and not (to[0] == "l" and places[to[1]].kind == "bank")) and get_stack().any(func(f): return f.source.ends_with("ruins.gd")):
		site_paid += n
		if to[0] == "t": brick_pay += n
	if from[0] == "l" and to[0] == "t" and places[from[1]].kind == "newspaper": paper_paid.append([tick, from[1], n])
	var by_ruins: bool = get_stack().any(func(f): return f.source.ends_with("ruins.gd"))
	if by_ruins and to[0] == "l" and places[to[1]].kind == "bank":
		for l in places:
			if not l.get("loan").is_empty() and (from == ["l", l.id] or from == ["p", l.owner]) and (from[0] == "l" or places.filter(func(q): return q.owner == l.owner and not q.get("loan").is_empty()).size() == 1): given_back[l.id] = given_back.get(l.id, 0) + n
	if not by_ruins and get("fallen") != null and not get("fallen").is_empty():
		for side in [from, to]:
			if side[0] == "l" and get("collapse").is_down(side[1]): note("money: goes %s %s, which is a heap of rubble (%s)" % ["out of" if side == from else "into", places[side[1]].kind, get_stack()[1].function], events.size() - 1)
	if from[0] == "t": town_low = mini(town_low, balance(from))
	if from[0] == "p": handed[from[1]] = handed.get(from[1], 0) + n
	if from[0] == "c": city_low = mini(city_low, balance(from))
	for side in [[from, -n], [to, n]]:
		var key := str(side[0])
		net[key] = net.get(key, 0) + side[1]
	var who := ""
	for f in get_stack().slice(1):
		if not f.source.ends_with("truth_world.gd"):
			who = f.function
			break
	var key := "%s > %s | %s" % [_acct(from), _acct(to), who]
	if not flows.has(key): flows[key] = [0, 0]
	flows[key][0] += 1
	flows[key][1] += n
	if to[0] == "l" and who == "finish" and places[to[1]].kind in EATEN and places[to[1]].get("food") != null:
		if places[to[1]].kind != "grocery": plates.append([to[1], get("food").eaten])      # groceries are caught by meals_missing()
	elif from[0] == "p" and to[0] == "l" and who == "finish" and places[to[1]].kind in EATEN:
		var sold: String = places[to[1]].kind
		if not unstocked.has(sold): unstocked[sold] = [0, 0]
		unstocked[sold][0] += 1
		unstocked[sold][1] += n
	# A person handing money to a place, or a place to a person, has to be there.
	for pair in [[from, to], [to, from]]:
		if pair[0][0] == "p" and pair[1][0] == "l" and map.place_of(people[pair[0][1]].pos) != pair[1][1]:
			if not far.has(key): far[key] = [0, 0]
			far[key][0] += 1
			far[key][1] += n
	return n


## An account that never runs out is nowhere under another name, and so is one with no building.
func hollow(a: Array) -> bool:
	if a[0] not in ["p", "l", "i", "c", "t"]: return true
	if a[0] == "t": return balance(a) >= 1000000
	if a[0] == "c": return balance(a) >= 1000000
	return a[0] == "l" and (balance(a) >= 1000000 or places[a[1]].door == Vector2i.ZERO)


func _acct(a: Array) -> String:
	if a[0] == "l" and hollow(a): return "NOWHERE called " + places[a[1]].name
	match a[0]:
		"p": return "person"
		"i": return "bag"
		"t": return "the next town's purse"
		"c": return "city budget" if not hollow(a) else "NOWHERE called city budget"
		"l": return places[a[1]].kind
	return "NOWHERE" if a[0] == "o" else "NOWHERE called " + str(a[0])


## Every account must hold what it started with plus what the ledger says came and went.
func books() -> Array:
	var bad := []
	for p in people: _balance(["p", p.id], p.cash, p.name, bad)
	for l in places: _balance(["l", l.id], l.cash, l.name, bad)
	for i in items: _balance(["i", i.id], i.cash, i.kind, bad)
	_balance(["t", 0], get("visitors").cash, "the next town's purse", bad)
	if get("city") != null: _balance(["c", 0], get("city"), "the city budget", bad)
	return bad


func _balance(a: Array, now: int, label: String, bad: Array) -> void:
	var want: int = start_cash.get(str(a), 0) + net.get(str(a), 0)
	if want != now: bad.append("%s holds %d, the ledger says %d" % [label, now, want])


func start(s: int, size := "small", tall := false) -> bool:
	if not super(s, size, tall): return false
	start_cash[str(["t", 0])] = get("visitors").cash
	town_low = get("visitors").cash
	for p in people: start_cash[str(["p", p.id])] = p.cash
	for l in places: start_cash[str(["l", l.id])] = l.cash
	if get("city") != null: start_cash[str(["c", 0])] = get("city")
	first_items = items.size()
	net = {}
	return true


# ---- movements

func go(p: Person, kind: String, to: Vector2i, dur: int, extra := {}, speed := 3) -> void:
	acts[kind] = true
	if kind == "work": works.append([p.id, p.job, tick])
	super(p, kind, to, dur, extra, speed)


## Goods may only exist from the first day, or be the old part that came out of a car or a home.
func new_item(kind: String, owner: Array, holder: int, place: int) -> Dictionary:
	if first_items > 0 and kind not in ["", "bag of cash", "note"] and not get_stack().any(func(f): return f.source.ends_with("life_tricks.gd") or f.function == "_street_gun"): made[kind] = made.get(kind, 0) + 1          # a robber writes a note, and a street gun comes in from out of town
	return super(kind, owner, holder, place)


## Every meal grown is stored, carried, eaten or spoiled. Counted here, not taken on trust.
func meals_missing() -> int:
	if get("food") == null: return 0
	var f: Dictionary = get("food")
	var t: int = f.start + f.grown - f.eaten - f.spoiled
	for l in places: t -= l.food + l.pantry
	for p in people: t -= p.load.get("food", 0)
	return t


func step() -> void:
	super()
	_cars_after()
	_ruins_after()
	_press_after()
	if not plates.is_empty():        # a plate or a drink that was sold has to leave the store and be counted as eaten
		var gone: int = get("food").eaten - plates[0][1]
		if gone < plates.size():
			var kind: String = places[plates[0][0]].kind
			unstocked[kind] = [unstocked.get(kind, [0, 0])[0] + plates.size() - gone, 0]
		plates.clear()
	for r in runners.duplicate():     # whoever is said to run has to get clear of the other one, or be caught again
		var x: Person = people[r[0]]
		var y: Person = people[r[1]]
		if x.status != "free" or y.status != "free" or (x.pos - y.pos).length_squared() > 9 or map.place_of(x.pos) != map.place_of(y.pos) \
				or events.slice(r[3] + 1).any(func(q): return q.kind == "blow" and r[0] in q.who and r[1] in q.who and (q.d.move == "tackle" or q.d.has("from") and (q.d.from if q.who[0] == r[0] else q.d.to) != r[4])): runners.erase(r)
		elif tick >= r[2] + 2 * MIN:
			runners.erase(r)
			note("%s: says they got away, and they never left each other's side" % events[r[3]].kind, r[3])
	for r in spells.duplicate():
		if tick < r[1]: continue
		spells.erase(r)
		var x: Person = people[r[0]]
		if x.status == "free" and not asleep(x): note("power: 'puts to sleep' someone who is not asleep", r[2])
	for r in knocks:
		if tick >= r[0] and events[r[1]].d.dmg > 0 and people[events[r[1]].who[0]].injury <= 0.0: note("car_lands: hit by a car, and not hurt", r[1])
	knocks = knocks.filter(func(r): return tick < r[0])
	for r in healed:
		if tick < r[0]: continue
		var c: Dictionary = events[r[1]]
		if c.d.clinic and not paid.any(func(x): return x[0] == c.t and x[1] == ["p", c.who[0]] and x[2] == ["l", c.place]) and not debts.any(func(x): return x.who == c.who[0] and x.kind == "clinic" and x.ev >= 0 and events[x.ev].t == c.t): note(c.kind + ": 'the clinic', and nobody treated or charged them", r[1])
	healed = healed.filter(func(r): return tick < r[0])
	for r in used:
		if tick >= r[0]: _used_power(r[1], r[2])
	used = used.filter(func(r): return tick < r[0])
	for r in landed:
		if tick < r[0]: continue
		var on: Dictionary = events[r[1]]
		var mind: Dictionary = get("powers").state.known.get(on.who[0], {})
		if not on.d.has("mind") and r[2] < 30.0 and not events.slice(maxi(0, on.id - 60), on.id).any(func(q): return q.kind == "fight_move" and q.who[0] == on.who[0] and q.d.get("effect", "") == "grow_self") or on.d.has("mind") and (mind.get("id", "") != on.d.mind.power and not get("powers").state.away.has(on.who[0]) or on.d.mind.strength < 30): note("car_thrown: not strong enough to lift it", r[1])
		var hit := events.slice(r[1]).any(func(q): return q.kind == "car_lands" and q.causes[0] == r[1] and q.who[0] == on.who[1])
		if hit != on.d.hit: note("car_thrown: says it %s them, and it did not" % ("hit" if on.d.hit else "missed"), r[1])
	landed = landed.filter(func(r): return tick < r[0])
	for r in tricks:
		if tick >= r[0]: _trick(r[1])
	tricks = tricks.filter(func(r): return tick < r[0])
	if tick % 12 == 0 and not get("powers").state.known.is_empty():
		for x in get("powers").state.known:
			if was_asleep.get(x, false) and not asleep(people[x]): woke_at[x] = tick
			was_asleep[x] = asleep(people[x])
	for r in get("powers").state.get("zones", []):
		if r.kind != "peace": continue
		for q in events.slice(maxi(0, events.size() - 12)):
			if q.t == tick and q.t > events[r.ev].t and q.kind == "blow" and q.d.dmg > 0 and map.apart(people[q.who[1]].pos, Vector2i(r.at[0], r.at[1])) <= r.r - 2.0 and not peace_seen.has(q.id):
				peace_seen[q.id] = true
				note("uses_power: peace: 'nobody can hurt anybody', and somebody is hurt there", q.id)
	var up: Dictionary = get("powers").state.get("up", {})
	for x in aloft:
		if up.has(x) or aloft[x] < 0.5: continue
		var said: Array = events.slice(maxi(0, events.size() - 200)).filter(func(q): return tick - q.t <= 1 and x in q.who and (q.kind == "blow" and q.who[0] == x and q.d.has("from_up") or q.kind == "blow" and q.who[1] == x and (q.d.has("fall") or q.d.move == "drop") or q.kind == "death" or q.kind == "came_down" or q.kind == "fight_move" and q.d.what in ["land", "lift", "swoop"]))
		if said.is_empty(): note("come_down: gets from the air or a roof to the street in no time, and nothing says so", events.size() - 1)
	aloft = up.duplicate()
	for r in owed:
		if tick < r[0]: continue
		var e: Dictionary = events[r[1]]
		var v: Person = people[e.who[2 if e.kind == "judgment" else 1]]
		if e.kind == "city_covers" or e.d.get("how", "") == "pays":
			var from := ["c", 0] if e.kind == "city_covers" else ["p", v.id]
			if not _shares(r[2], e.d.amt).all(func(q): return q[0] == from or paid.any(func(x): return x[0] == e.t and x[1] == from and x[2] == q[0] and x[3] == q[1])): note(e.kind + ": 'pays', but that money never moved", r[1])
		elif not _shares(r[2], e.d.amt).all(func(q): return debts.any(func(x): return x.who == v.id and x.to == q[0] and r[1] in x.why)): note(e.kind + ": owes it, but there is no such debt", r[1])
	owed = owed.filter(func(r): return tick < r[0])
	paid = paid.filter(func(r): return tick - r[0] < 5)
	for r in clashed:
		if tick < r[0]: continue
		var c: Dictionary = events[r[1]]
		if not events.slice(r[1] + 1).any(func(q): return q.kind == "blow" and q.d.get("clash", -1) == r[1] and q.who[0] == c.d.winner): note("clash: 'is stronger', and nothing got through", r[1])
	clashed = clashed.filter(func(r): return tick < r[0])
	for r in movers: if people[r[0]].pos != Vector2i(r[1][0], r[1][1]): moved[r[3]] = true       # somebody may run off and be back on their way home soon after
	for r in movers:
		if tick >= r[2] and people[r[0]].status == "free" and not moved.has(r[3]) and people[r[0]].act.get("k", "") not in ["down", "fight", "call"] and not events.slice(r[3]).any(func(x): return x.kind in ["bystander", "fight", "blow", "car_hit", "car_lands", "broken_up"] and r[0] in x.who): note("react: 'runs' or 'takes cover', and is still where they were", r[3])
	movers = movers.filter(func(r): return tick < r[2])
	for r in calls:
		if tick >= r[0] and fights.any(func(f): return f.start in events[r[1]].causes and f.on) and not people.any(func(x): return x.act.get("k", "") == "to_fight" or x.act.get("k", "") == "respond" or x.act.get("k", "") == "watch" and x.role in ["officer", "detective"]) and not events.slice(r[1]).any(func(x): return x.kind == "fight_law"): note("fight_call: says an officer comes, and none does", r[1])
	calls = calls.filter(func(r): return tick < r[0])
	for r in duds:
		var d: Dictionary = events[r[1]].d
		if tick >= r[0] and d.get("shrugged", 0) <= 0 and not d.get("alight", false) and d.get("did_to", []).is_empty() and " hits " in story.line(events[r[1]]) and get("habits").known.tough(events[r[1]].who[1]) <= 1.0: note("blow: a power 'hits' and nothing happens", r[1])
	duds = duds.filter(func(r): return tick < r[0])
	for r in smashes:
		if tick < r[0]: continue
		var e: Dictionary = events[r[1]]
		var b: Dictionary = events[e.causes[0]]
		if b.kind == "bystander":
			if b.who[0] != b.who[1] and b.d.get("metres", 0.0) <= 0.0: note("smashed: went through it without being thrown", r[1])
		elif e.d.has("power") and not e.d.has("shaken"):
			if b.d.hit or b.d.move != "power" or b.d.get("known", "") != e.d.power or e.who != [b.who[0]] or "goes through" in story.line(e): note("smashed: the wrong story for a shot that missed", r[1])
		elif e.d.has("car"):
			if b.kind != "car_thrown" or b.d.car != e.d.car or not b.d.broke.any(func(q): return q.at == e.d.at and q.what == e.d.what): note("smashed: 'the car breaks it', and that car never touched it", r[1])
		elif e.d.has("shaken"):
			if b.d.get("known", "") != e.d.power or not ["quake", "scream"].any(func(q): return q in b.d.get("power", [])) or map.apart(Vector2i(b.d.to[0], b.d.to[1]), Vector2i(e.d.at[0], e.d.at[1])) > 60.0: note("smashed: 'shakes', by nothing", r[1])
		elif e.d.has("clash"):
			if b.d.get("move", "") != "clash" or "goes through" in story.line(e): note("smashed: 'breaks from the force of it', and nothing met there", r[1])
		elif not b.d.hit and b.d.move not in ["block", "clash"]: note("smashed: says a person went through it, but it was a shot that missed them", r[1])
	smashes = smashes.filter(func(r): return tick < r[0])
	for r in gifts: if tick >= r[2] and _one(get("powers").state.known.get(r[0], {}), r[1]).get("id", "") != r[1] and not get("powers").state.away.has(r[0]): note("gift: they do not have the power", r[3])
	for r in gifts: if tick >= r[2] and r.size() > 4 and not get("powers").state.away.has(r[0]) and _one(get("powers").state.known.get(r[0], {}), r[1]).get("strength", 0) < r[4]: note(events[r[3]].kind + ": not as strong as it says", r[3])
	if tick % HOUR == 0: for x in get("powers").state.known: if get("powers").state.known[x].get("more", []).size() > 3: note("powers: more than four at once", events.size() - 1)
	gifts = gifts.filter(func(r): return tick < r[2])
	for x in people:
		if x.act.get("k", "") == "film" and x.act.get("fight", -1) >= 0 and fights[x.act.fight].on:
			var f: Dictionary = fights[x.act.fight]
			if can_see(x, people[f.a].pos) or can_see(x, people[f.b].pos): filming[str([x.id, f.start])] = filming.get(str([x.id, f.start]), 0) + 1
	for r in steppers:
		if tick < r[0]: continue
		var e: Dictionary = events[r[1]]
		if not fights.any(func(f): return f.start == e.causes[-1] and (not f.on or f.help == e.who[0])) and people[e.who[0]].status == "free": note("react: 'goes to break it up', and does not go", r[1])
	steppers = steppers.filter(func(r): return tick < r[0])
	for r in coats: if tick >= r[0] and not personas.any(func(q): return q.wearer == events[r[1]].who[0] and q.coat == events[r[1]].d.coat): note(events[r[1]].kind + ": 'has a mask', and there is none", r[1])
	coats = coats.filter(func(r): return tick < r[0])
	for r in bought: if tick >= r[2] and not items.any(func(x): return x.kind == r[1] and r[3] in x.history): note("bought_gear: never got it", r[3])
	bought = bought.filter(func(r): return tick < r[2])
	for r in trips.duplicate():
		var x: Person = people[r[0]]
		if map.place_of(x.pos) == r[1]: trips.erase(r)
		elif tick > r[2] + HOUR:
			trips.erase(r)
			if x.status == "free": note("drives_again: 'drives to' a place they never reach", r[3])


func sample_acts() -> void:
	for l in places:
		if l.get("broken") != null and l.broken.get("what", "") == "pipes" and l.pantry > 0 and "no kitchen" in story.line(events[l.broken.ev]): note("burst: 'no kitchen until it is fixed', but there is food in it again", l.broken.ev)
	for p in people: acts[p.act.get("k", "")] = true


# ---- claims

func n1(id: int) -> String:
	return people[id].name.split(" ")[0]

func near(a: int, b: int) -> bool:
	return reached(people[a], people[b]) or reached(people[b], people[a]) or people[a].status == "dead" or people[b].status == "dead"


func event(kind: String, who: Array, place: int, causes: Array, d := {}) -> int:
	var id := super(kind, who, place, causes, d)
	if d.has("coat") and kind in ["has_power", "awakened"]: coats.append([tick + 1, id])
	if story == null: return id
	var e: Dictionary = events[id]
	said[kind] = said.get(kind, 0) + 1
	if kind in FACE_TO_FACE and who.size() > 1 and not d.get("phone", false):
		var x: int = who[1] if kind != "alibi" else who[2]
		if kind in ["put_together", "gave_up"]: x = who[2]
		if not near(who[0], x): note(kind + ": said face to face, but they are not together", id)
	var text: String = story.line(e) if kind in WORDED else ""
	if kind == "called" and d.how == "power" and not people[who[0]].act.get("k", "") == "call" and events.slice(maxi(0, id - 6)).any(func(q): return q.kind == "uses_power" and q.t == tick and q.who[0] == who[0] and q.d.effect == "talk_mind"): note("called: 'calls the police', but only spoke into their minds", id)
	if kind == "called" and d.how == "foresaw" and (people[who[0]].status != "free" or asleep(people[who[0]])): note("called: 'calls the police at once', while asleep or not free", id)
	if kind == "blow" and d.has("out") and (map.place_of(people[who[1]].pos) >= 0 and people[who[1]].status != "dead" or d.get("from_up", 0.0) <= 0.0 ): note("blow: 'falls to the street', and did not", id)
	if kind == "blow" and not d.get("power", []).is_empty() and d.hit and d.move == "power": tricks.append([tick + 1, id])
	if kind == "death":
		var c: Dictionary = events[causes[0]]
		var says: String = story.line(e)
		if "threw a car at" in says and (c.kind != "car_lands" or events[c.causes[0]].who[1] != who[0]): note("death: 'threw a car at them', but it was meant for somebody else", id)
		if c.kind == "car_lands" and "car" not in says: note("death: a thrown car did it, and the line does not say so", id)
		if d.get("over", "") == "poison" and "poison" not in c.d.get("power", []): note("death: 'poison', and there was none", id)
	if kind not in READ: note(kind + ": nobody has checked this new kind of line", id)
	match kind:
		"racket_demand", "racket_paid", "seizes", "racket_refused", "hero_confronts":
			if not near(who[0], who[1]): note(kind + ": said face to face, but they are not together", id)
			if kind == "racket_paid" and d.amt <= 0: note("racket_paid: hands over nothing", id)
			if kind == "hero_confronts" and not people[who[0]].hidden: note("hero_confronts: 'masked', and is not", id)
		"blackmail_note":
			if (people[who[0]].pos - places[place].front).length_squared() > 4: note("blackmail_note: not at the door to leave it", id)
		"pays_hush":
			if d.amt <= 0 or (people[who[0]].pos - places[people[who[1]].home].front).length_squared() > 4: note("pays_hush: paid nothing, or did not take it there", id)
		"exposes":
			if map.place_of(people[who[0]].pos) != place or d.n < 1: note("exposes: nobody there to tell", id)
		"hangs_up", "looks_away":
			if map.place_of(people[who[0] if kind == "hangs_up" else who[1]].pos) != place: note(kind + ": not at home to hear it", id)
		"impostor_robs":
			if not near(who[0], who[1]) or not people[who[0]].hidden or d.amt < 0: note("impostor_robs: not there in a mask", id)
		"hears_blame":
			if not reached(people[who[0]], people[who[1]]): note("hears_blame: nobody there to tell them", id)
		"calls_partner":
			if people[who[0]].status != "free" or people[who[1]].status != "free": note("calls_partner: not free to call or to come", id)
		"confides":
			if people[who[0]].status != "free" or people[who[1]].status != "free": note("confides: not free to talk", id)
		"backs_up":
			if not near(who[0], who[1]) or not people[who[0]].hidden: note("backs_up: not there in a mask", id)
		"catches_impostor":
			if not near(who[0], who[1]): note("catches_impostor: they are not together", id)
		"slips_out":
			if people[who[0]].status != "free": note("slips_out: still not free", id)
		"relents":
			if people[who[1]].status != "captive": note("relents: was not holding them", id)
		"not_me", "asks_again", "refuses_hush", "copies_mask", "fake_unmasked", "fake_wins", "name_ruined", "turns_bad":
			if people[who[0]].status == "dead": note(kind + ": the dead do nothing", id)
		"follows_home":
			var door: Vector2i = places[place].front
			if map.place_of(people[who[1]].pos) != place or (people[who[0]].pos - door).length_squared() > 196 or map.between(people[who[0]].pos, door).x > 0: note("follows_home: could not have seen them go in", id)
		"names_mask":
			var wearer: int = people[events[causes[0]].who[1]].id
			if d.right != (who[1] == wearer): note("names_mask: 'right' is wrong", id)
			if d.sure and not d.right: note("names_mask: certain, and wrong", id)
		"locks_up":
			if map.place_of(people[who[0]].pos) != place or map.place_of(people[who[1]].pos) != place or people[who[1]].status != "captive": note("locks_up: they are not both there", id)
		"ransom_note", "ransom_asked":
			if people[d.victim].status != "captive": note(kind + ": nobody is being held", id)
			if (people[who[0]].pos - places[place].front).length_squared() > 4: note(kind + ": not at the door to leave it", id)
		"ransom_paid":
			if map.place_of(people[who[0]].pos) != place or d.amt <= 0: note("ransom_paid: not there, or paid nothing", id)
		"storms_in":
			if map.place_of(people[who[0]].pos) != place or people[d.victim].status != "captive": note("storms_in: not there, or nobody is held", id)
		"freed", "mask_broken", "let_go_captive":
			if kind == "freed" and people[who[0]].status != "free": note("freed: still not free", id)
			if kind == "let_go_captive" and people[who[1]].status != "captive": note("let_go_captive: was not holding them", id)
		"busted":
			if not near(who[0], who[1]): note("busted: the officer is not there", id)
		"boss_beaten", "hero_beaten", "swears_payback", "racket_beats", "vows_mask", "takes_case", "tells_police", "ran_off", "comes_back", "sets_on_racket", "sets_on_ransom":
			if people[who[0]].status == "dead": note(kind + ": the dead do nothing", id)
		"bill":
			if not e.causes.any(func(c): return events[c].kind in ["broke_down", "burst"]): note("bill: nothing in the city broke, fell ill or was owed", id)
			else:
				var t: Dictionary = cars[people[who[0]].car] if events[e.causes[0]].kind == "broke_down" else places[people[who[0]].home].broken
				if t.get("ev", -1) != e.causes[0]: note("bill: for something that is not broken", id)
				if t.get("item", -1) < 0 or t.item >= items.size() or items[t.item].kind.begins_with("broken"): note("bill: no working part came off a shelf", id)
				if map.place_of(people[who[0]].pos) != place or who[1] not in staff_in(place): note("bill: not at the shop, or nobody there to sell it", id)
				if d.paid and people[who[0]].cash < d.amt: note("bill: 'pays cash' without having it", id)
		"broke_down":
			var c: Dictionary = cars[people[who[0]].car] if people[who[0]].car >= 0 else {}
			if c.is_empty() or c.state != "broken" or c.wear < Things.CAR_LIFE: note("broke_down: no car, or one that had not worn out", id)
		"burst":
			var l: Place = places[place]
			if not l.broken.is_empty() or l.wear.get(d.what, 0) < Things.HOME_LIFE[d.what]: note("burst: already broken, or not worn out", id)
			if who.any(func(x): return people[x].home != place): note("burst: names someone who does not live there", id)
		"fixed":
			var x: Person = people[who[0]]
			var t: Dictionary = cars[x.car] if d.what == "car" else places[x.home].broken
			if not t.get("part", false) or not e.causes.any(func(c): return events[c].kind == "bill"): note("fixed: without a part", id)
			if d.what != "car" and map.place_of(x.pos) != x.home or d.what == "car" and (x.pos - t.pos).length_squared() > 9: note("fixed: from somewhere else", id)
		"drives_again":
			var c: Dictionary = cars[people[who[0]].car]
			if c.state != "fine" or c.driver != who[0]: note("drives_again: is not driving it", id)
			trips.append([who[0], place, tick, id])
		"docked":
			if d.amt >= d.wage: note("docked: got the full wage", id)
			if tick - events[e.causes[0]].t > DAY + 9 * HOUR: note("docked: for being late on another day", id)
		"garnished":
			if not debts.any(func(x): return x.who == who[0] and x.open and x.to == (["l", d.to] if d.to >= 0 else ["c", 0])): note("garnished: for a debt that does not exist", id)
		"vault_short":
			if places[place].cash > 0 or d.amt >= d.want: note("vault_short: there was money in the vault", id)
		"found_casing":
			if not events.any(func(x): return x.kind == "blow" and x.d.move == "shoot" and x.place == place and tick - x.t < DAY): note("found_casing: nobody fired there", id)
			if map.place_of(people[who[0]].pos) != place: note("found_casing: the officer is not there", id)
		"wake":
			for x in who:
				if map.place_of(people[x].pos) != place or people[x].status != "free" or asleep(people[x]): note("wake: a mourner is not there", id)
		"breakage":
			if not d.has("item"): note("breakage: the thing that breaks never existed", id)
		"crate":
			if "courier" in text: note("crate: no courier ever walks in", id)
			elif "out of town" in text: note("crate: appears in the shop; nobody sent, ordered or carried it", id)
		"crate_collected":
			if "driver" in text: note("crate_collected: no driver ever comes", id)
		"treated":
			if "cannot cover" in text and people[who[0]].cash + d.paid >= d.amt: note("treated: 'cannot cover it', but had enough", id)
		"bank_loan", "bank_refused":
			if people[who[1]].role == "bank guard" and n1(who[1]) in text: note(kind + ": the person deciding the loan is the security guard", id)
		"plan":
			if d.motive == "greed" and life.shortfall(people[who[0]]) > 0: note("plan: 'does not need the money', but cannot pay a debt due now", id)
		"loot":
			for q in plans:
				if q.loot_ev < 0 and q.step == "act" and q.crime_ev in e.causes and q.motive == "greed" and "not enough" in text: note("loot: 'not enough' for someone who needed nothing", id)
		"lent_gun", "no_loan_gun":
			if map.place_of(people[who[0]].pos) != place or people[who[1]].home != place: note(kind + ": not at the lender's home", id)
		"stole_gun":
			if map.place_of(people[who[0]].pos) != place or people[who[1]].home != place: note("stole_gun: not in the owner's home", id)
			elif inside(place).any(func(x): return x != who[0]): note("stole_gun: 'the empty home', and somebody is in", id)
		"street_gun":
			if not reached(people[who[0]], people[who[1]]): note("street_gun: they are nowhere near each other", id)
		"spotted_fake", "note_refused":
			if map.place_of(people[who[0]].pos) != place: note(kind + ": not at the counter", id)
		"holdup":
			for x in d.others:
				if "inside too" in story.line(e):
					if map.place_of(people[x].pos) != place: note("holdup: 'inside too', but was not", id)
				elif people[x].act.get("k", "") not in CUSTOMER:
					note("holdup: 'there as a customer', but was not (%s)" % ("works there" if people[x].job == place else people[x].act.get("k", "nothing")), id)
			for q in plans:
				if q.ev in e.causes and q.tool >= 0 and items[q.tool].holder not in q.crew: note("holdup: armed with a weapon nobody holds", id)
		"got_home":
			for q in plans:
				if q.loot_ev in e.causes and (items[q.bag].place != people[who[0]].home or items[q.bag].cash != d.amt or d.amt == 0): note("got_home: hides a bag that is not there or is empty", id)
		"found_body":
			var f: Person = people[who[0]]
			var body: Person = people[who[1]]
			if asleep(f): note("found_body: the finder is asleep", id)
			if not can_see(f, body.pos) and map.place_of(f.pos) != map.place_of(body.pos): note("found_body: the finder is nowhere near the body", id)
		"funeral", "buried":
			for x in d.get("others", []):
				if n1(x) in text and people[x].status != "free": note("%s: a mourner is in a cell" % kind, id)
			if d.has("others") and (kind == "funeral" or not d.others.is_empty()):
				if d.others.is_empty() or d.others.any(func(x): return people[x].pos != people[who[0]].pos and not near(x, who[0])): note(kind + ": nobody goes to it", id)
		"cut_out":
			for q in plans:
				if q.loot_ev in e.causes and "asking" in text: note("cut_out: 'stops asking', but never asked; the robber went looking and missed them", id)
		"split":
			for q in plans:
				if q.loot_ev in e.causes and "even share" in text and absi(d.cut - q.loot / q.crew.size()) > maxi(2, q.loot / q.crew.size() / 20): note("split: 'an even share' that is not even", id)
		"power":
			for c in d.changes:
				if c.get("asleep", false):
					spells.append([c.person, tick + 1, id])
					if c.minutes >= 1.0: spells.append([c.person, tick + int(c.minutes * MIN * 0.8), id])
				if c.has("sky") and sky.kind != c.sky: note("power: the weather did not change", id)
				if c.has("item") and items[c.item].holder != who[0]: note("power: the item is not in their hand", id)
				if "vanishes" in c.get("says", "") and map.place_of(people[who[0]].pos) != c.to: note("power: did not arrive", id)
				if d.verb == "heal" and c.get("says", "").begins_with("closes") and people[c.person].injury > 0.5: note("power: 'closes wounds' that are still open", id)
		"stays_away", "quit", "weather", "answers_call", "no_show", "jailed": pass   # checked at the end
		"turned":
			if "healed by a stranger" in text:
				for c in e.causes:
					if events[c].kind == "power" and people[who[0]].rel.get(events[c].who[0], 0.0) != 0.0: note("turned: 'healed by a stranger' they already knew", id)
		"came_to":
			if "the robbery" in text and not e.causes.any(func(c): return events[c].kind in ["holdup", "broke_in"]): note("came_to: remembers a robbery that was something else", id)
		"fight":
			if d.how == "fled" and "gets away" in story.line(e): runners.append([d.loser, d.winner, tick, id, [people[d.loser].pos.x, people[d.loser].pos.y]])
		"blow":
			if d.move in ["block", "catch"]:
				if d.get("hit", true) or d.get("tool", "") != "": note("blow: a punch is 'stopped', but it landed or was no punch", id)
				if "slides back" in story.line(e) and d.get("from") == d.get("to"): note("blow: 'slides back', and did not move", id)
			if d.move == "clash":
				var shown: String = story.line(e)
				if "thrown back" in shown and (d.get("from") == d.get("to") or d.get("back", {}).get("metres", 0.0) <= 0.0): note("clash: 'both are thrown back', and one did not move", id)
				if d.get("with") == "powers":
					for k in 2:
						if not get("powers").state.known.has(who[k]) and get("powers").powers_of(who[k]).is_empty(): note("clash: 'fire at each other', and one has no power", id)
					if d.winner >= 0:
						var w_at: int = who.find(d.winner)
						if w_at < 0: note("clash: the winner is neither of them", id)
						elif d.strengths[w_at] < d.strengths[1 - w_at]: note("clash: says the winner's power is stronger, and it is the weaker one", id)
						clashed.append([tick + 1, id])
			if d.move in ["smash", "hurl"] and d.get("broke", false) and taken.has(who[0]): used_up[taken[who[0]][0]] = id
			if d.move == "power":
				if _one(get("powers").state.known.get(who[0], {}), d.get("known", "")).get("id", "") != d.get("known", ""): note("blow: uses a power they do not have", id)
				if d.hit and d.dmg <= 0 and d.get("metres", 0.0) <= 0.0 and not get("powers").state.burning.has(who[1]): duds.append([tick + 1, id])
			if d.move == "flee" and d.hit and "runs" in story.line(e): runners.append([who[0], who[1], tick, id, [people[who[0]].pos.x, people[who[0]].pos.y]])
		"sold_out":
			if places[place].food > 0 or map.place_of(people[who[0]].pos) != place: note("sold_out: there was food, or they were not there", id)
		"food_relief":
			if people[who[0]].cash >= (22 if places[place].kind == "diner" else 9): note("food_relief: 'no money for food', but had enough for a meal", id)
		"crop_lost":
			if d.beds <= 0 or places[place].beds.filter(func(b): return b[0] == 0 and day() - b[1] > 3).size() < d.beds: note("crop_lost: those beds were watered", id)
		"worn_out":
			if not items.any(func(x): return x.place == place and x.kind == d.what and x.get("used", 0) >= 50): note("worn_out: nothing there had worn out", id)
		"healed_fast":
			if people[who[0]].injury > 0.0 or d.from < 20: note("healed_fast: still hurt, or was hardly hurt", id)
		"awakened":
			if d.get("known", "") != "" and d.uses.is_empty(): note("awakened: a power that can do nothing here", id)
			for m in d.get("more", []):
				if m.uses.is_empty(): note("awakened: one more power that can do nothing here", id)
				gifts.append([who[0], m.known, tick + 1, id])
		"power_grew":
			if d.has("known") and d.uses.is_empty(): note("power_grew: learned nothing", id)
		"called_hero":
			if d.know > d.of or d.deeds < 1: note("called_hero: the numbers do not fit", id)
		"bought_gear":
			if not items.any(func(x): return x.kind == d.what and x.owner == ["p", who[0]] and x.get("seller", -1) < 0) or who[1] not in staff_in(place): note("bought_gear: nothing left the shelf, or nobody there to sell it", id)
			bought.append([who[0], d.what, tick + 1, id])
		"asks_damage", "demand", "judgment", "city_covers", "claim_dropped":
			var c: Dictionary = {}
			for x in get("claims"): if causes[1] == x.evs[0] and x.has("fell") == d.get("fell", false): c = x
			if c.is_empty(): note(kind + ": there is no such claim", id)
			else:
				var cost := 0
				var asked := id               # what was paid after they had asked for the money is not in it
				for x in events: if x.kind == "demand" and x.causes[1] == c.evs[0] and x.d.get("fell", false) == c.has("fell"): asked = mini(asked, x.id)
				var purses := {}
				for x in events: if x.kind == "got_supplies" and x.id < asked and c.evs.has(x.causes[0]):
					cost += x.d.amt
					purses[x.d.payer] = true
				if purses.size() > 1 and c.get("shares", []).size() != purses.size() and kind in ["demand", "judgment", "city_covers"] and not c.has("car") and not c.has("fell"): note(kind + ": two purses paid for the repair, and one gets it all back", id)
				if c.has("car"):        # what the owner is really out of pocket: the repair, or the car less its scrap
					cost = 0
					for x in events: if x.id < id and x.kind in ["car_mended", "car_scrapped"] and x.d.car == c.car and x.t >= events[c.evs[0]].t and cost == 0: cost = x.d.amt if x.kind == "car_mended" else 900 - x.d.got
				if c.has("fell"):
					cost = 0
					for x in events: if x.id < id and x.kind == "rebuilt" and x.causes.has(c.fell): cost = x.d.cost
				if d.has("amt") and d.amt != cost: note(kind + ": not what the repair really cost", id)
				var asker: Person = people[who[1] if kind == "judgment" else who[0]]
				if c.has("car") and asker.id != cars[c.car].owner: note(kind + ": it was not their car", id)
				if kind != "claim_dropped" and not c.has("car") and not (c.has("bank") and asker.job == c.bank) and not (c.has("boss") and asker.id == c.boss and places[c.place].owner == c.boss) and asker.home != c.place and asker.job != c.place: note(kind + ": has nothing to do with the place", id)
				match kind:
					"asks_damage":
						if d.how != "silent" and not (c.evs if not c.has("fell") else events.filter(func(y): return y.kind in ["smashed", "burnt", "eaten", "wiring_blown"] and y.place == c.place and y.id < c.fell).map(func(y): return y.id)).any(func(x): return who[1] in (events[x].seen if c.has("car") else smash_seen.get(x, []) + (events[x].seen if c.has("fell") else []))): note("asks_damage: names or describes somebody they did not see", id)
						if d.how in ["names", "face"] and c.hidden: note("asks_damage: names somebody who wore a mask", id)
					"demand":
						if d.right != (who[1] == c.did): note("demand: 'right' is wrong", id)
						if c.hidden and not people.any(func(x): return x.beliefs.any(func(b): return b.get("mask", -2) == c.mask and b.who == who[1])) and not cases.any(func(x): return x.crime == c.plan and x.end == "solved"): note("demand: billed through a mask", id)
						if d.how != "refuses": owed.append([tick + 1, id, c])
					"judgment": if d.won: owed.append([tick + 1, id, c])
					"city_covers":
						if events[c.fight].d.over not in ["arrest", "stop", "robbery"] and not life.shift_at(people[who[1]], events[c.fight].t): note("city_covers: 'on duty', but was off duty", id)
						owed.append([tick + 1, id, c])
					"claim_dropped":
						if d.why == "dead" and people[who[1]].status != "dead": note("claim_dropped: 'is dead', and is not", id)
						if d.why == "unknown" and events.any(func(x): return x.kind == "asks_damage" and x.causes[1] == c.evs[0] and x.d.how == "silent"): note("claim_dropped: 'nobody can say who did it', but somebody could and would not", id)
						if d.why == "never_in":
							if events.any(func(x): return x.kind == "demand" and x.causes[1] == c.evs[0]): note("claim_dropped: 'is never there', but they already met and it was refused", id)
							elif c.tries < 3: note("claim_dropped: 'is never there', after hardly looking", id)
		"warned":
			var x: Person = people[who[0]]
			if x.status != "free" or asleep(x) or brawl.busy(x) or x.act.get("k", "") == "down": note("warned: phones while asleep, hurt or in a fight", id)
			if d.body and (people[who[1]].status != "dead" or not people[who[1]].found): note("warned: 'tells them where to find' somebody, and nobody looks", id)
			if not d.body and not plans.any(func(q): return q.ev in events[causes[0]].causes and q.target == place and q.crime_ev < 0): note("warned: about something that is not coming", id)
		"police_ready":
			var told: Dictionary = events[causes[1]]
			if told.kind != "warned" or told.who[0] != who[0] or told.place != place or told.t > tick - MIN / 2: note("police_ready: nobody had warned them", id)
		"suspect_says":
			var did: bool = who[0] in _press_did(events[causes[1]])
			if not near(who[0], who[1]) and (map.place_of(people[who[0]].pos) != map.place_of(people[who[1]].pos) or map.place_of(people[who[0]].pos) < 0): note("suspect_says: they are not together", id)
			if d.did_it != did or d.how == "admits" and not did: note("suspect_says: wrong about whether they did it", id)
			if d.named != (causes.size() > 2 and events[causes[-1]].kind in ["tells_press", "suspect_says"] and events[causes[-1]].who[-1] == who[0]): note("suspect_says: nobody had named them", id)
		"brings_paper":
			fetched_sheets += d.n
			if map.place_of(people[who[0]].pos) != place: note("brings_paper: is not at the newspaper", id)
			if not paper_paid.any(func(q): return q[0] == events[causes[0]].t and q[1] == place and q[2] == d.amt): note("brings_paper: nobody paid for it", id)
		"bank_borrows":
			if people[who[0]].job != place or map.place_of(people[who[0]].pos) != place or people[who[1]].job != d.from: note("bank_borrows: not at work in the banks", id)
			if not paid.any(func(q): return q[0] == tick and q[1] == ["l", d.from] and q[2] == ["l", place] and q[3] == d.amt): note("bank_borrows: 'they lend', and did not", id)
			if people[who[1]].status != "free" or asleep(people[who[1]]) or map.place_of(people[who[1]].pos) != d.from: note("bank_borrows: nobody at the other bank to ask", id)
			if places[place].cash - d.amt >= 3000: note("bank_borrows: is not running out", id)
		"job_gone":
			if not collapse.is_down(place) or events[causes[0]].kind != "collapse": note("job_gone: the place stands", id)
			if had_job.get(who[0], [-1, ""])[0] != place or had_job[who[0]][1] != d.role: note("job_gone: did not work there", id)
		"back_to_work":
			if collapse.is_down(place) or people[who[0]].job != place or people[who[0]].role != d.role: note("back_to_work: does not work there now", id)
			if events[causes[1]].kind != "job_gone" or events[causes[1]].who[0] != who[0] or events[causes[1]].place != place: note("back_to_work: did not work there before", id)
			if events.slice(causes[1], id).any(func(x): return x.kind == "hired" and x.who[0] == who[0]): note("back_to_work: had another job since", id)
		"fetches_things":
			if map.apart(people[who[0]].pos, places[place].front) > 14.0: note("fetches_things: is not there", id)
			var got: Array = items.filter(func(x): return x.holder == who[0] and x.has("dug"))
			if got.size() != d.n or got.any(func(x): return x.owner != ["p", who[0]] or not lay_at.get(x.id, -1) in get("collapse").parts(place)): note("fetches_things: not theirs, or it did not lie there", id)
			if got.filter(func(x): return x.kind.begins_with("broken ")).size() != d.broken: note("fetches_things: not that many broken", id)
			if events[causes[0]].kind != "site_cleared": note("fetches_things: nobody has cleared the place", id)
		"city_borrows":
			if people[who[0]].job != place or map.place_of(people[who[0]].pos) != place or places[place].kind != "bank" or asleep(people[who[0]]): note("city_borrows: not at work in the bank", id)
			if not paid.any(func(q): return q[0] == tick and q[1] == ["l", place] and q[2] == ["c", 0] and q[3] == d.amt): note("city_borrows: 'lends', and did not", id)
			if get("city") - d.amt >= 1500: note("city_borrows: 'spent nearly all it has', and had more", id)
			if events[causes[0]].kind != "signs_for" or not events[causes[0]].d.city: note("city_borrows: was not building anything", id)
		"escapes":
			var was: Array = cell_was.get(who[0], ["", -1, -1])
			if not collapse.is_down(place) or map.lots[place].kind != "police" or people[who[0]].status != "free" or map.apart(people[who[0]].pos, places[place].front) > 20.0: note("escapes: was not in the cells that fell", id)
			if was[0] not in ["held", "jailed"] or was[2] != place: note("escapes: was not locked up there", id)
			if d.left != maxi(1, was[1]): note("escapes: 'days still to come', and it was %d" % was[1], id)
			loose[who[0]] = d.left
		"new_cell":
			if people[who[0]].status not in ["held", "jailed"] or place != police.desk(people[who[0]].pos) or collapse.is_down(place): note("new_cell: nobody is locked up there", id)
			if not collapse.is_down(d.from) or cell_was.get(who[0], ["", -1, -1])[2] != d.from: note("new_cell: was not locked up in what fell", id)
			led.append([tick + HOUR, id, who[0]])
		"slips_away", "taken_back":
			var q: Person = people[who[0 if kind == "slips_away" else 1]]
			var o: Person = people[who[1 if kind == "slips_away" else 0]]
			if events[causes[0]].kind != "escapes" or events[causes[0]].who[0] != q.id or not loose.has(q.id): note(kind + ": had not escaped", id)
			if not near(who[0], who[1]): note(kind + ": they are not together", id)
			if o.role not in ["officer", "detective"] or o.status != "free" or asleep(o) or q.status != "free": note(kind + ": no officer who could do that", id)
			if kind == "slips_away": led.append([tick + HOUR / 4, id, q.id, q.pos])
			else:
				if d.days != loose.get(q.id, -1): note("taken_back: 'days that are left', and it was %d" % loose.get(q.id, -1), id)
				loose.erase(q.id)
				led.append([tick + HOUR, id, q.id])
		"bank_wont_build":
			if places[place].kind != "bank" or map.place_of(people[who[0]].pos) != place or map.place_of(people[who[1]].pos) != place or people[who[1]].job != place or asleep(people[who[1]]): note("bank_wont_build: not in the bank", id)
			if places[place].cash >= 4500: note("bank_wont_build: the bank has the money", id)
			if places[d.place].owner != who[0] or not collapse.is_down(d.place): note("bank_wont_build: not their ruin", id)
		"loan_paid":
			if places[place].owner != who[0]: note("loan_paid: not the owner", id)
			if lent.get(place, -1) != given_back.get(place, 0): note("loan_paid: 'has paid back what it cost', and paid %d of %d" % [given_back.get(place, 0), lent.get(place, -1)], id)
			lent.erase(place)
			given_back.erase(place)
		"press_hears", "police_notice", "tells_press", "takes_ad", "papers_come":
			var x: Person = people[who[0]]
			var y: Person = people[who[1]]
			if not near(who[0], who[1]) and (map.place_of(x.pos) != map.place_of(y.pos) or map.place_of(x.pos) < 0): note(kind + ": they are not together", id)
			if [x, y].any(func(q): return q.status != "free" or asleep(q)): note(kind + ": one of them cannot talk", id)
			match kind:
				"press_hears":
					if x.role != "reporter" and x.role != "editor": note("press_hears: not a reporter", id)
					if causes.size() != d.n: note("press_hears: the wrong number of things", id)
					for q in causes:
						var it: Dictionary = events[q]
						if tick - it.t > 3 * DAY: note("press_hears: old news", id)
						if y.role not in ["officer", "detective"] and y.id not in it.seen and it.place != place: note("press_hears: told by somebody who cannot know", id)
				"tells_press":
					var about: Dictionary = events[causes[1] if events[causes[0]].kind == "press_hears" else causes[0]]
					var plan := _press_plan(about)
					var known: Array = x.beliefs.filter(func(b): return b.crime == plan and plan >= 0 and b.who >= 0).map(func(b): return b.who)
					if d.how == "saw" and x.id not in about.seen: note("tells_press: 'saw it', and did not", id)
					if d.how == "was there" and x.id not in about.who and place != about.place: note("tells_press: 'was there', and was not", id)
					if d.how == "names" and who[-1] not in known and not (plan < 0 and x.id in about.seen and who[-1] in _press_did(about)): note("tells_press: a name out of nothing", id)
					if d.how == "silent" and known.is_empty() and x.id not in about.seen: note("tells_press: 'will not say what they know', and knows nothing", id)
				"police_notice":
					if x.role not in ["officer", "detective"] or y.role != "reporter" or place != police.desk(x.pos): note("police_notice: not an officer and a reporter at the station", id)
					if not paid.any(func(q): return q[0] == tick and q[1] == ["c", 0] and q[2] == ["l", y.job] and q[3] == d.amt): note("police_notice: 'the city pays', and did not", id)
					if not cases.any(func(c): return c.open and plans[c.crime].crime_ev == causes[0]): note("police_notice: there is no open case", id)
				"takes_ad", "papers_come":
					var paper: int = events[causes[0]].place
					if x.job != place and y.job != place: note(kind + ": nobody from the shop", id)
					if not paid.any(func(q): return q[0] == tick and q[1] == ["l", place] and q[2] == ["l", paper] and q[3] == d.amt): note(kind + ": says money was paid, and none was", id)
					if kind == "papers_come" and places[place].get("papers").n != d.n: note("papers_come: they are not on the counter", id)
		"writes_up":
			if people[who[0]].job != place or map.place_of(people[who[0]].pos) != place: note("writes_up: not at the paper", id)
			if who.size() > 1 and d.of != "arrest" and not events.any(func(x): return x.kind in ["tells_press", "suspect_says"] and x.causes.has(causes[-1]) and x.d.how in ["names", "blames", "admits"] and (x.who[-1] == who[1] or x.d.how == "admits" and x.who[0] == who[1]) and x.who[1] == who[0]) and not events.any(func(x): return x.kind == "tells_press" and x.causes.has(causes[-1]) and x.d.how == "names" and x.who[-1] == who[1] and x.who[1] == who[0]): note("writes_up: a name nobody gave them", id)
			if d.right != (who.size() < 2 or who[1] in _press_did(events[causes[-1]])): note("writes_up: wrong about whether it is true", id)
		"prints":
			if map.place_of(people[who[0]].pos) != place or people[who[0]].job != place: note("prints: not at the press", id)
			if causes.filter(func(x): return events[x].kind == "writes_up").size() != d.stories: note("prints: stories nobody wrote", id)
			if _sheets() < 0 or d.n <= 0: note("prints: on paper that is not there", id)
		"answers_notice", "named_in_paper":
			var x: Person = people[who[0]]
			var ed: Dictionary = {}
			for q in get("press").editions: if q.printed in causes: ed = q
			if map.place_of(x.pos) != place or ed.is_empty() or places[place].get("papers").get("ed", -1) != get("press").editions.find(ed): note(kind + ": that newspaper is not here", id)
			elif not paid.any(func(q): return q[0] == tick and q[1] == ["p", x.id] and q[2] == ["l", place] and q[3] == 4): note(kind + ": reads a newspaper they did not buy", id)
			elif kind == "answers_notice":
				if not ed.notices.any(func(q): return plans[q].target == d.at and x.beliefs.any(func(b): return b.crime == q and b.source == "saw")): note("answers_notice: there is no such notice, or they saw nothing", id)
				answers.append([tick + 4 * DAY, id])
			else:
				if not ed.stories.any(func(q): return get("press").stories[q].names == x.id and get("press").stories[q].wrote == causes[1]): note("named_in_paper: their name is not in it", id)
				if d.right != (x.id in _press_did(events[get("press").stories.filter(func(q): return q.wrote == causes[1])[0].ev])): note("named_in_paper: wrong about whether it is true", id)
		"groans":
			var broken := 0
			var stood := 0
			var by_them := false
			for r: Rect2i in get("collapse").floors(place):
				for x in range(r.position.x, r.end.x):
					for y in range(r.position.y, r.end.y):
						if x > r.position.x and x < r.end.x - 1 and y > r.position.y and y < r.end.y - 1: continue
						if map.tile(Vector2i(x, y)) == map.RUBBLE: broken += 1
						elif map.tile(Vector2i(x, y)) in [map.WALL, map.WINDOW]: stood += 1
			for b in events: if b.kind in ["smashed", "burnt", "eaten", "wiring_blown"] and b.id == causes[0] and events[b.causes[0]].who.has(who[0]): by_them = true
			var high: int = get("collapse").floors(place).size()      # the taller it is, the less it can lose
			if broken * high < stood * (0.4 - 0.02 * (high - 1)) / 2.0: note("groans: 'broken too much', and most of it is whole", id)
			if not by_them: note("groans: blames somebody who broke nothing there", id)
			fells.append([tick + 10 * MIN, id])
		"collapse":
			var all: Array = get("collapse").parts(place)
			fell_on[id] = people.filter(func(q): return q.status not in ["dead", "away", "trapped"] and map.place_of(q.pos) in all).map(func(q): return q.id)
			if d.inside != fell_on[id].size(): note("collapse: counts %s" % "the wrong number of people inside", id)
			if events[causes[0]].kind != "groans" or events[causes[0]].place != place: note("collapse: without a warning", id)
			homes_lost[place] = {}
			for q in people: if q.home in all: homes_lost[place][q.id] = q.home
			fells.append([tick + 1, id])
		"moves_in":
			var x: Person = people[who[0]]
			if x.home != place or get("collapse").is_down(place): note("moves_in: does not live there, or it is a heap", id)
			if not homes_lost.values().any(func(h): return h.has(x.id)): note("moves_in: 'has nowhere to live', and lost no home", id)
			if who.size() > 1 and people[who[1]].home != place: note("moves_in: the other one lives elsewhere", id)
			if who.size() == 1 and people.any(func(q): return q.id != x.id and q.home == place and q.status == "free"): note("moves_in: 'moves to', and somebody already lives there", id)
		"moves_back":
			if people[who[0]].home != place or get("collapse").is_down(place): note("moves_back: does not live there, or it is a heap", id)
			if not homes_lost.values().any(func(h): return h.get(who[0], -1) == place): note("moves_back: never lived there", id)
		"dug_out":
			if not was_trapped.has(who[0]) or people[who[0]].status != "free": note("dug_out: was not under the rubble", id)
			if map.apart(people[who[0]].pos, people[who[1]].pos) > 5.0: note("dug_out: whoever digs is somewhere else", id)
			if dug.get(causes[0], 0) < 14 * MIN: note("dug_out: hardly anybody dug", id)
			if d.minutes != (tick - events[causes[0]].t) / MIN: note("dug_out: not that long", id)
		"signs_for":
			if d.get("city", false):
				if people[who[0]].role not in ["officer", "detective"] or map.apart(people[who[0]].pos, places[d.place].front) > 14.0 or places[d.place].kind not in ["clinic", "bank", "police"]: note("signs_for: no officer there, or not for the city to build", id)
			else:
				if people[who[-1]].job != place or places[place].kind != "bank" or map.place_of(people[who[0]].pos) != place or asleep(people[who[0]]) or d.loan and places[d.place].owner != who[0]: note("signs_for: not at work in the bank", id)
				if d.loan != (map.lots[d.place].kind not in ["home", "flats"]): note("signs_for: a loan for the wrong kind of building", id)
				if places[place].cash < (4500 if d.loan else 3000): note("signs_for: the bank does not have it", id)
			if not get("collapse").is_down(d.place): note("signs_for: nothing has fallen there", id)
			if get("fallen").any(func(f): return f.place == d.place and not f.trapped.is_empty()): note("signs_for: signs while people still lie under it", id)
		"buys_bricks":
			if places[place].kind != "hardware" or map.place_of(people[who[0]].pos) != place or map.place_of(people[who[1]].pos) != place or people[who[1]].job != place: note("buys_bricks: not in the store, or nobody there to sell them", id)
			if not paid.any(func(x): return x[0] == tick and _pays_for(x[1], d.place, text) and x[2] == ["l", place] and x[3] == d.amt): note("buys_bricks: 'pays', and no money moved", id)
		"brings_bricks":
			brick_came += d.amt
			if d.get("wage", 0) > 0 and (people[who[0]].job >= 0 or not paid.any(func(x): return x[0] == tick and _pays_for(x[1], d.place, text) and x[2] == ["p", who[0]] and x[3] == d.wage)): note("brings_bricks: paid 'for the trip', and was not", id)
			if people[who[0]].car < 0 or cars[people[who[0]].car].state not in ["away", "fine"]: note("brings_bricks: without a car", id)
			if brick_came > brick_pay: note("brings_bricks: 'the bank paid', and it did not", id)
		"site_cleared", "rebuilt":
			if map.apart(people[who[0]].pos, places[place].front) > 8.0: note(kind + ": is not there", id)
			if get("collapse").is_down(place) != (kind == "site_cleared"): note(kind + ": the building says otherwise", id)
			var fell: int = causes[1]
			var it: Dictionary = {}
			for f in get("fallen"): if f.ev == fell: it = f
			if not it.is_empty(): homes_lost[place]["tiles"] = it.was
			var tiles: Array = homes_lost[place].get("tiles", [])
			var walls := tiles.filter(func(t): return t[2] == map.WALL).size()
			var open := tiles.filter(func(t): return t[2] not in [map.WALL, map.WINDOW]).size()
			var hours: float = open * 1.4 if kind == "site_cleared" else walls * 5.0
			if site_work.get(fell, 0) < hours * HOUR * 0.9: note(kind + ": hardly any work was done", id)
			site_work.erase(fell)
			if kind == "rebuilt":
				if tiles.any(func(t): return map.tile(Vector2i(t[0], t[1])) != t[2]): note("rebuilt: not as it was", id)
				rebuilt_cost += d.cost
				if map.lots[place].kind not in ["home", "flats"]: lent[place] = d.cost
				var still := 0
				for f in get("fallen"): still += f.get("cost", 0)
				if rebuilt_cost + still != site_paid: note("rebuilt: 'it cost the bank', and that is not what the bank paid", id)
		"car_wrecked":
			if not cars[d.car].has("rest") or cars[d.car].state != d.state: note("car_wrecked: it is not lying there like that", id)
			if not events[e.causes[-1]].kind == "fight_start": note("car_wrecked: by no fight", id)
		"finds_car":
			var c: Dictionary = cars[d.car]
			if c.owner != who[0] or people[who[0]].car != d.car: note("finds_car: not their car", id)
			if map.apart(people[who[0]].pos, c.pos) > 10.0: note("finds_car: not near it", id)
			if not c.has("rest") or c.state != d.state: note("finds_car: it is not lying there like that", id)
			if not events.slice(0, id).any(func(x): return x.kind == "car_thrown" and x.d.car == d.car or x.kind == "car_thrown" and d.car in x.d.get("cars", []) or x.kind == "car_wrecked" and x.d.car == d.car): note("finds_car: nobody ever threw it", id)
		"car_job":
			if not cars[d.car].has("rest"): note("car_job: that car is not lying anywhere", id)
			if map.apart(people[who[0]].pos, places[place].front) > 2.0 if d.note else map.place_of(people[who[0]].pos) != place or map.place_of(people[who[1]].pos) != place: note("car_job: not at the workshop", id)
			if not d.note and (people[who[1]].status != "free" or asleep(people[who[1]])): note("car_job: asks somebody who cannot answer", id)
			if d.city and people[who[0]].role not in ["officer", "detective"]: note("car_job: speaks for the city, and does not work for it", id)
			if d.city and cars[d.car].owner >= 0 and people[cars[d.car].owner].status == "free" and not people[cars[d.car].owner].visitor and tick - events[cars[d.car].ev].t < 7 * DAY: note("car_job: 'nobody has come for', after hardly waiting", id)
		"car_mended", "car_scrapped":
			var c: Dictionary = cars[d.car]
			if people[who[0]].role != "mender" or map.apart(people[who[0]].pos, c.pos) > 10.0: note(kind + ": no mender beside it", id)
			if worked_on.get(d.car, 0) < (720 if kind == "car_mended" else 2160) * 9 / 10: note(kind + ": hardly any work was done on it", id)
			worked_on.erase(d.car)
			if kind == "car_mended":
				if who[1] != c.owner: note("car_mended: not the owner", id)
				if d.amt != events[causes[0]].d.amt: note("car_mended: costs something else than was agreed", id)
				moved_car.append([id, Vector2i(c.pos), d.car, who[1], tick + 1, d.amt, d.paid])
			else: moved_car.append([id, Vector2i(c.pos), d.car, who[1] if who.size() > 1 else -1, tick + 1, d.got, true])
		"bought_car":
			if people[who[0]].status != "away": note("bought_car: was not out of town", id)
			if cars[d.car].owner != who[0] or people[who[0]].car != d.car: note("bought_car: does not have it", id)
			if not paid.any(func(x): return x[0] == tick and x[1] == ["p", who[0]] and x[2] == ["t", 0] and x[3] == d.amt): note("bought_car: did not pay that", id)
			buyers.append([tick + 3 * DAY, id])
		"react":
			var x: Person = people[who[0]]
			if d.saw and not (can_see(x, people[who[1]].pos) or can_see(x, people[who[2]].pos)): note("react: 'watches' or runs from a fight they cannot see", id)
			if not d.saw and who[0] not in events[causes[0]].seen: note("react: reacts to something they did not hear", id)
			if d.how != "watch" and d.at != d.from: movers.append([who[0], d.from, tick + MIN, id])
			if d.how == "run" and d.at == d.from: note("react: 'runs' without moving", id)
			if d.how == "help" and (people[who[-1]].status != "free" or people[who[-1]].act.get("k", "") != "down"): note("react: goes to help somebody who is not lying there", id)
			if d.how == "duck" and d.at != d.from and not cars.any(func(c): return c.spot >= 0 and c.driver < 0 and [map.spots[c.spot].tile, map.spots[c.spot].tile2].any(func(t): return (t - Vector2i(d.at[0], d.at[1])).length_squared() <= 1)): note("react: 'behind a parked car' that is not there", id)
			if d.how == "step_in" and not fights.any(func(f): return f.start == causes[1]): note("react: 'goes to break up' nothing", id)
			if d.how == "step_in": steppers.append([tick + 2 * MIN, id])
			if d.how == "film" and not (can_see(people[who[0]], people[who[1]].pos) or can_see(people[who[0]], people[who[2]].pos)): note("react: films what they cannot see", id)
			if d.how == "help" and map.apart(people[who[0]].pos, people[who[-1]].pos) > 24.0: note("react: goes to help somebody far away", id)
			if d.get("loud", false) and (asleep(people[who[0]]) or people[who[0]].status != "free"): note("react: screams while asleep or hurt", id)
		"filmed":
			if d.secs > 5 * filming.get(str([who[0], causes[0]]), 0) + 10: note("filmed: %d seconds, and held the phone at it for %d" % [d.secs, 5 * filming.get(str([who[0], causes[0]]), 0)], id)
			var film: Dictionary = {}
			for y in fights: if y.start == causes[0]: film = y
			if film.is_empty() or d.secs > (tick - events[causes[0]].t + 1) * 5: note("filmed: longer than the fight lasted", id)
			if who[0] not in events[causes[0]].seen: note("filmed: a fight they never saw", id)
		"pulls_away", "helped_up":
			if people[who[1]].status != "free" or people[who[1]].act.get("k", "") != "down" or map.apart(people[who[0]].pos, people[who[1]].pos) > 2.0: note(kind + ": not with somebody lying hurt", id)
		"sells_film":
			if events[causes[0]].kind != "filmed" or events[causes[0]].who[0] != who[0]: note("sells_film: it is not their film", id)
			var of: Dictionary = events[events[causes[1]].causes[-1]] if causes.size() > 1 and causes[1] >= 0 and not events[causes[1]].causes.is_empty() else {}
			if of.is_empty() or of.kind != d.of: for y in events: if y.kind == d.of and y.place == d.at and y.id < id: of = y
			if of.is_empty() or of.t > events[causes[0]].t or of.t < events[events[causes[0]].causes[0]].t: note("sells_film: a picture of something that was not in front of the phone", id)
			if not near(who[0], who[1]): note("sells_film: they are not together", id)
			if not paid.any(func(x): return x[0] == tick and x[1] == ["l", people[who[1]].job] and x[2] == ["p", who[0]] and x[3] == d.amt): note("sells_film: not paid", id)
		"fight_call":
			if d.sent: calls.append([tick + 1, id])
			elif d.get("burning", false):
				var at: int = -1       # where the one they are fighting is by now
				for y in fights: if y.start == causes[1]: at = map.place_of(people[y.b].pos)
				if fires.values().all(func(x): return x.place != at): note("fight_call: 'no officer will go into the fire', and nothing is burning there", id)
			elif police.on_duty().any(func(o): return o.act.get("k", "") in ["patrol", "work"]): note("fight_call: 'no officer is free', but one was", id)
		"fight_law":
			var o: Person = people[who[0]]
			var f: Dictionary = {}
			for y in fights: if y.start == causes[1]: f = y
			var by := mini((o.pos - people[f.a].pos).length_squared(), (o.pos - people[f.b].pos).length_squared())
			if d.how != "over" and by > 400: note("fight_law: 'gets there' from far away", id)
			if d.how == "keeps_back" and not (can_see(o, people[f.a].pos) or can_see(o, people[f.b].pos)): note("fight_law: 'sees what they can do' without seeing them", id)
			if d.how == "over" and f.on: note("fight_law: 'the fight is over', and it is not", id)
		"brake":
			var x: Person = people[who[0]]
			if x.act.get("car", -1) != d.car or cars[d.car].driver != who[0]: note("brake: is not driving", id)
			var y: Person = people[who[1]]
			var by: Array = [y]
			for f in fights: if f.start == causes[0]: by = [people[f.a], people[f.b]]
			if by.all(func(q): return (x.pos - q.pos).length_squared() > 24 * 24): note("brake: for something far away", id)
			if d.lying and y.status != "dead" and y.act.get("k", "") != "down": note("brake: 'lying in the road', but is not", id)
		"car_hit":
			if cars[d.car].driver != who[0]: note("car_hit: nobody is driving that car", id)
			if (people[who[0]].pos - Vector2i(d.at[0], d.at[1])).length_squared() > 16 * 16: note("car_hit: the car was not near them", id)
			if d.speed <= 0.0: note("car_hit: by a car that stands still", id)
		"death":
			var c: Dictionary = events[causes[0]]
			if "bare hands" in story.line(e) and (c.kind != "blow" or c.d.has("power") or c.d.has("thing") or c.d.move in ["gadget", "drop", "shoot"] or c.d.get("tool", "") != "" or c.d.has("fall")): note("death: 'with bare hands', but it was a power, a thing or a fall", id)
			if c.kind in ["blow", "bystander", "car_hit"] and (c.who[0 if c.kind != "bystander" else 1] != who[1] or c.who[1 if c.kind != "bystander" else 0] != who[0]): note("death: names the wrong person", id)
		"visit":
			var x: Person = people[who[0]]
			came_with[who[0]] = handed.get(who[0], 0)
			if x.car < 0 or cars[x.car].owner != x.id or x.status != "free" or d["for"].is_empty(): note("visit: 'drives in', but has no car, or came for nothing", id)
		"visit_over":
			var x: Person = people[who[0]]
			var spent: int = handed.get(who[0], 0) - came_with.get(who[0], 0)
			if d.spent > 0 and d.spent != spent: note("visit_over: 'spent' is not what they paid here", id)
			if x.status != "away": note("visit_over: 'goes home', but is still here", id)
			if d.scared and not fights.any(func(f): return f.start > causes[0] and (who[0] in [f.a, f.b] or who[0] in f.bystanders or f.get("crowd", {}).has(who[0]))): note("visit_over: 'shaken', by nothing", id)
		"day_out":
			if people[who[0]].status != "away": note("day_out: 'drives over', but is still here", id)
			if not d.get("coach", false) and not d.get("on_foot", false) and people[who[0]].car < 0: note("day_out: 'drives over', and has no car", id)
			if d.get("coach", false): note("day_out: 'takes the coach', and there is no coach", id)
			if d.get("on_foot", false) and people[who[0]].pos != map.gate().leave: note("day_out: 'walks out of the city', and is not where the road leaves it", id)
			if d.get("errand", false):
				var x: Person = people[who[0]]
				if d.spent != 0 or d.on_foot or x.car < 0 or cars[x.car].state != "away": note("day_out: on an errand, without a car", id)
				if get("visitors").out.get(x.id, {}).get("for", "bricks") == "paper":
					if x.job < 0 or places[x.job].kind != "newspaper" or places[x.job].get("sheets") >= 500: note("day_out: for paper nobody needs", id)
				elif not get("fallen").any(func(f): return f.state == "building" and f.got < f.need and (f.boss == x.id or x.job < 0 or f.lived.any(func(q): return q[0] == x.id))): note("day_out: for bricks nobody needs", id)
			if not d.get("errand", false) and (d.spent <= 0 or not paid.any(func(x): return x[0] == tick and x[1] == ["p", who[0]] and x[2] == ["t", 0] and x[3] == d.spent)): note("day_out: did not spend that", id)
		"taken_home":
			var x: Person = people[who[0]]
			if x.status != "free" or not x.visitor or place < 0 or places[place].kind != "clinic": note("taken_home: nobody from over there is really at the clinic", id)
			for q in who.slice(1):
				if people[q].status != "dead" or fetched.has(q): note("taken_home: takes home somebody who is not dead, or was already taken", id)
				fetched[q] = id
			if who.size() < 2: note("taken_home: takes nobody", id)
		"asked_outside":
			var there := events.filter(func(x): return x.kind in ["smashed", "burnt", "eaten", "wiring_blown"] and tick - x.t < 8 * DAY).size()
			if d.found > there: note("asked_outside: counted more than there was", id)
			if people[who[0]].role not in ["officer", "detective"] or place < 0 or place != police.desk(people[who[0]].pos): note("asked_outside: not an officer at a phone", id)
			if d.why == "money" and get("city") >= 1500 + 360: note("asked_outside: 'the city cannot pay', but it could", id)
		"outside_came":
			if who.any(func(x): return people[x].status != "free" or (people[x].pos - people[who[0]].pos).length_squared() > 36): note("outside_came: 'arrives', but is not here", id)
			if d.hero and not get("powers").state.known.has(who[0]): note("outside_came: 'has a power', and has none", id)
		"outside_left":
			if d.why == "done" and get("smashed").any(func(b): return b.ev >= 0 and b.place >= 0): note("outside_left: 'the worst is mended', and something is still broken", id)
			if d.why == "quiet" and get("smashed").any(func(b): return b.ev >= 0 and b.place >= 0 and tick - b.t < 6 * DAY): note("outside_left: 'nothing newly broken is waiting', and something is", id)
			if d.why == "money" and get("city") >= 1500: note("outside_left: 'the city cannot pay', but it could", id)
			if d.why == "time" and "needed at home" in story.line(e): note("outside_left: 'they are needed at home', and nothing needs them there", id)
			if d.lost.any(func(x): return people[x].status != "dead"): note("outside_left: 'not going back', but alive", id)
		"car_thrown":
			var c: Dictionary = cars[d.car]
			if c.owner != who[2]: note("car_thrown: names the wrong owner", id)
			if c.driver >= 0 or c.spot >= 0 or c.rest != d.path[-1]: note("car_thrown: the car is not where it landed", id)
			if absf(d.path[0][0] - d.stood[0]) + absf(d.path[0][2] - d.stood[1]) > 9.0: note("car_thrown: picked up from far away", id)
			landed.append([tick + 1, id, get("brawl").strength(people[who[0]])])
		"car_lands":
			var t: Dictionary = events[causes[0]]
			var m := Vector2((d.from[0] + 0.5) * TILE_METRES, (d.from[1] + 0.5) * TILE_METRES)
			if t.kind != "car_thrown" or t.d.car != d.car or t.who[0] != who[1] and t.who[0] != who[0]: note("car_lands: nobody threw that car", id)       # a throw can come back on the thrower
			elif not t.d.path.any(func(q): return Vector2(q[0], q[2]).distance_to(m) < 5.0): note("car_lands: the car never came near them", id)
			knocks.append([tick + 1, id])
		"got_free":
			if get("powers").state.stuck.has(who[0]): note("got_free: still held", id)
			if d.how == "help" and (people[who[1]].status != "free" or (people[who[1]].pos - people[who[0]].pos).length_squared() > 8): note("got_free: helped by someone who is not there", id)
			if d.kind not in ["death", "empty", "carried"] and "hold" not in events[causes[0]].d.get("did_to", []) and not (d.kind == "sleep" and events[causes[0]].d.get("changes", []).any(func(q): return q.get("asleep", false) and q.person == who[0])): note("got_free: was never held", id)
		"power_back":
			if get("powers").state.away.has(who[0]): note("power_back: still gone", id)
			if d.borrowed == "" and d.known != "" and not get("powers").state.known.has(who[0]): note("power_back: has no power", id)
		"sees_again", "hears_again", "seen_again":
			if get("powers").state[{"sees_again": "blind", "hears_again": "deaf", "seen_again": "unseen"}[kind]].has(who[0]): note(kind + ": not true yet", id)
		"poison_out":
			if get("powers").state.poison.has(who[0]): note("poison_out: still poisoned", id)
			if d.clinic and (place < 0 or places[place].kind != "clinic" or staff_in(place).is_empty()): note("poison_out: not at a clinic", id)
			elif d.clinic: healed.append([tick + 1, id])
		"uses_power":
			var x: Person = people[who[0]]
			var o: Person = people[who[1]] if who.size() > 1 else x
			if not get("powers").state.known.get(x.id, {}).get("does", {}).has(d.effect): note("uses_power: %s, which they cannot do" % d.effect, id)
			if x.status != "free" or asleep(x) and d.effect not in ["undying", "possess"]: note("uses_power: %s, by somebody who is asleep or not free" % d.effect, id)
			effects[d.effect] = effects.get(d.effect, 0) + 1
			used.append([tick + 1, id, {"injury": o.injury, "mine": x.injury, "honesty": o.honesty, "from": [x.pos, o.pos], "beliefs": people.map(func(q): return q.beliefs.size()), "asleep": asleep(o), "till": places[d.target].cash if d.has("target") else 0}])
		"way_clear":
			for b in events[causes[0]].d.tiles:
				if map.tile(Vector2i(b[0], b[1])) == map.SOLID: note("way_clear: the street is still closed", id)
		"lent_over":
			if get("powers").state.lent.has(who[0]) or not d.own and get("powers").state.known.has(who[0]): note("lent_over: still has it", id)
		"faded": pass
		"came_down":
			if get("powers").state.up.get(who[0], 0.0) > 0.0 or map.place_of(people[who[0]].pos) >= 0: note("came_down: not in the street", id)
			if d.how == "flies" and not get("powers").state.known.get(who[0], {}).get("does", {}).has("fly"): note("came_down: 'flies', and cannot", id)
		"strong_again":
			if get("powers").state.weak.has(who[0]): note("strong_again: still weak", id)
		"well_again":
			if get("powers").state.ill.has(who[0]): note("well_again: still ill", id)
			if d.clinic and (place < 0 or places[place].kind != "clinic" or who[1] not in staff_in(place)): note("well_again: the clinic, without anybody of the clinic", id)
			healed.append([tick + 1, id])
		"caught_it":
			if not get("powers").state.ill.has(who[1]) or (people[who[0]].pos - people[who[1]].pos).length_squared() > 8: note("caught_it: from someone who is not ill, or not there", id)
		"mishap":
			if not get("powers").state.cursed.has(who[0]) or people[who[0]].path.is_empty() or people[who[0]].injury <= 0.0: note("mishap: not cursed, not walking or not hurt", id)
		"luck_turns":
			if get("powers").state.cursed.has(who[0]): note("luck_turns: still cursed", id)
		"came_back":
			if people[who[0]].status != "free" or people[who[0]].pos != gone_from.get(who[0], people[who[0]].pos): note("came_back: not back where they vanished", id)
		"set_down":
			if (people[who[0]].pos - people[who[1]].pos).length_squared() > 2: note("set_down: the two are not together", id)
			if d.there and (place < 0 or places[place].kind != "clinic"): note("set_down: 'at the clinic', and is not", id)
		"fire_out":
			if get("powers").state.burning.has(who[0]): note("fire_out: still burning", id)
			if d.get("quenched", false) and not people.any(func(x): return x.status == "free" and get("powers").state.known.get(x.id, {}).get("does", {}).has("quench") and can_see(x, people[who[0]].pos)): note("fire_out: put out by nobody", id)
			if "rolls" in story.line(e) and not d.has("rolled") and people[who[0]].act.get("k", "") != "down" and not fights.any(func(f): return f.on and f.floor == who[0]): note("fire_out: 'rolls', but never went down", id)
			if d.rain and (sky.kind not in ["rain", "storm"] or map.place_of(people[who[0]].pos) >= 0): note("fire_out: 'the rain helps', but they are dry", id)
		"has_power":
			if d.uses.is_empty(): note("has_power: a power that can do nothing here", id)
			if people[who[0]].visitor: note("has_power: somebody who is not from here", id)
			if tick > 720: note("has_power: 'for years', and the city is already running", id)
			gifts.append([who[0], d.known, tick + 1, id])
			for m in d.get("more", []):
				if m.uses.is_empty(): note("has_power: one more power that can do nothing here", id)
				gifts.append([who[0], m.known, tick + 1, id])
		"second_power":
			if d.uses.is_empty(): note("second_power: can do nothing here", id)
			for h in d.had: if _one(get("powers").state.known.get(who[0], {}), h).get("id", "") != h: note("second_power: 'beside' one they do not have", id)
			if d.source == "power_shock" and (events[causes[0]].kind not in ["blow", "bystander"] or events[causes[0]].d.get("dmg", 0) <= 0 or who[0] not in events[causes[0]].who): note("second_power: 'that hit' never hurt them", id)
			if people[who[0]].status == "dead": note("second_power: they are dead", id)
			gifts.append([who[0], d.known, tick + 1, id, d.strength])
		"power_surge":
			if d.strength <= d.from: note("power_surge: no stronger than before", id)
			if d.source == "power_shock" and (events[causes[0]].kind not in ["blow", "bystander"] or events[causes[0]].d.get("dmg", 0) <= 0 or who[0] not in events[causes[0]].who): note("power_surge: 'that hit' never hurt them", id)
			if people[who[0]].status == "dead": note("power_surge: they are dead", id)
			gifts.append([who[0], d.known, tick + 1, id, d.strength])
		"gift":
			if d.uses.is_empty(): note("gift: a power that can do nothing here", id)
			gifts.append([who[0], d.known, tick + 1, id])
		"fight_move":
			match d.what:
				"take":
					# Loose things come from a list for each spot. One that was broken there must not be back.
					var key := ""       # where that very thing stood on the first day: two plates can lie on one tile
					for f in fights: if f.start == causes[0] and f.arms.get(who[0], -1) >= 0: key = f.things[f.arms[who[0]]].home
					if used_up.has(key): note("fight_move: snatches up a thing that was already broken in an earlier fight", id)
					taken[who[0]] = [key, causes[0]]
					if people[who[0]].pos != Vector2i(d.to[0], d.to[1]): note("fight_move: takes something that is not where they are", id)
				"door":
					if map.tile(Vector2i(d.to[0], d.to[1])) != map.DOOR: note("fight_move: 'slams the door', and there is no door", id)
				"help":
					if people[d.who].act.get("k", "") != "step_in": note("fight_move: 'runs over', and does not", id)
				"topple": pass
				"cover":
					if map.place_of(Vector2i(d.to[0], d.to[1])) < 0: note("fight_move: makes for cover, and there is no roof there", id)
				"up", "cornered", "shout": pass
				"take_off", "climb", "circle", "fly_off", "lift", "land", "swoop":
					var high: float = get("powers").state.up.get(who[0], 0.0)
					if not get("powers").state.known.get(who[0], {}).get("does", {}).has("fly"): note("fight_move: flies, and cannot", id)
					if absf(high - d.up) > 0.05 and d.what != "swoop": note("fight_move: '%s', at another height than it says" % d.what, id)
					if d.what in ["take_off", "climb"] and high <= d.get("from_up", 0.0) and not d.has("with"): note("fight_move: '%s', and is no higher" % d.what, id)
					if d.what == "circle" and high <= 0.0: note("fight_move: '%s', on the ground" % d.what, id)
					if d.what == "land" and d.roof != (high > 0.0): note("fight_move: 'land', in the wrong place", id)
					if (d.what == "lift" or d.has("with")) and get("powers").state.up.get(who[1], 0.0) != high: note("fight_move: carries someone who is not up there", id)
				"guard_up":
					var f: Dictionary = {}
					for y in fights: if y.start == causes[0]: f = y
					if not get("powers").state.known.get(who[0], {}).get("does", {}).has(d.effect) or f.raised[who[0]].get(d.effect, 0.0) <= 0.0: note("fight_move: puts up a guard they do not have", id)
					if d.effect == "invisible" and not get("powers").state.unseen.has(who[0]): note("fight_move: 'fades from sight', and does not", id)
				"leaps_off", "climbs_off":
					if people[who[0]].pos != Vector2i(d.to[0], d.to[1]) or d.from == d.to: note("fight_move: '%s', and is not there" % d.what, id)
				"slips_out":
					for y in fights: if y.start == causes[0] and y.held == who[0]: note("fight_move: 'slips out', and is still held", id)
				"pant":
					for y in fights: if y.start == causes[0] and y.floor != who[0]: note("fight_move: 'stays down, panting', and is not down", id)
				"swings_wild":
					if not d.fooled and not get("powers").state.blind.has(who[0]): note("fight_move: 'cannot see', and can", id)
				_: note("fight_move: nobody has checked '%s'" % d.what, id)
		"smashed":
			var at := Vector2i(d.at[0], d.at[1])
			if not get("smashed").any(func(x): return x.place == place and x.what == d.what and x.at == d.at): note("smashed: nothing there is broken", id)
			if d.what in ["wall", "window"] and map.tile(at) != map.RUBBLE: note("smashed: the wall still stands", id)
			smashes.append([tick + 1, id])
			smash_seen[id] = who_sees(at) + who_sees(people[who[0]].pos)
		"burnt", "eaten":
			var at := Vector2i(d.at[0], d.at[1])
			if map.tile(at) != map.RUBBLE: note(kind + ": the wall still stands", id)
			smash_seen[id] = who_sees(at) + who_sees(people[who[0]].pos)
		"wiring_blown":
			smash_seen[id] = who_sees(Vector2i(d.at[0], d.at[1])) + who_sees(people[who[0]].pos)
			if not get("smashed").any(func(x): return x.what == "wiring" and x.place == place) or places[place].alarm: note("wiring_blown: the alarm still works", id)
		"fire_starts":
			if map.place_of(Vector2i(d.at[0], d.at[1])) != place or events[causes[0]].kind != "blow": note("fire_starts: nothing lit it", id)
		"fire_out_in":
			if get("fires").values().any(func(x): return x.place == place): note("fire_out_in: it is still burning", id)
			if d.how == "rain" and get("sky").kind not in ["rain", "storm"]: note("fire_out_in: there is no rain", id)
		"stock_burned":
			if places[place].food != 0 or places[place].pantry != 0: note("stock_burned: the food is still there", id)
		"scorched", "flees_fire":
			if map.place_of(people[who[0]].pos) != place or not get("fires").values().any(func(x): return x.place == place): note(kind + ": not in a burning building", id)
		"fire_call":
			if asleep(people[who[0]]) or not get("fires").values().any(func(x): return x.place == place): note("fire_call: asleep, or nothing is burning", id)
		"fire_turnout":
			if people[who[0]].role not in ["firefighter", "fire captain"] and not people[who[0]].volunteer: note("fire_turnout: not with the fire service", id)
		"fire_arrives":
			if (people[who[0]].pos - places[place].front).length_squared() > 4: note("fire_arrives: not there", id)
		"rescued":
			if people[who[1]].pos != places[place].front: note("rescued: still inside", id)
		"zapped":
			if d.dmg < 0: note("zapped: no harm", id)
		"iced", "soaked", "acid_bites":
			if not get("marks").is_empty() and not get("marks").any(func(x): return x.ev == id): pass
		"got_supplies":
			if map.place_of(people[who[0]].pos) != place or who[1] not in staff_in(place): note("got_supplies: not at the shop, or nobody there to sell it", id)
			if not items.any(func(x): return x.kind == "paid-for " + d.label and x.owner == ["l", d.place]): note("got_supplies: nothing left the shelf", id)
			if not get("smashed").any(func(x): return x.place == d.place): note("got_supplies: for something that is not broken", id)
		"mended":
			if map.place_of(people[who[0]].pos) != place: note("mended: from somewhere else", id)
			if d.what in ["wall", "window"] and map.tile(Vector2i(d.at[0], d.at[1])) == map.RUBBLE: note("mended: the hole is still there", id)
			if not items.any(func(x): return x.kind.begins_with("fitted") and x.owner == ["l", place]): note("mended: with nothing bought", id)
		"suspects_mask":
			if d.how == "gear":
				for it in items:
					if it.get("seller", -1) == who[0] and it.holder == who[1] and it.owner != ["p", who[1]]: note("suspects_mask: 'bought it at the shop', but took it from the buyer", id)
			if d.how == "home" and asleep(people[who[0]]): note("suspects_mask: 'sees' while asleep", id)
		"recognised":
			if d.get("right", true) and not can_see(people[who[0]], people[who[1]].pos): note("recognised: could not see them", id)
		"tipped", "owned_up":
			if not people.any(func(x): return x.role in ["officer", "detective"] and x.status == "free" and map.place_of(x.pos) == place): note(kind + ": walks into the station, but no police are in it", id)
		"laid_off":
			if "The city" in text:
				if get("city") >= people[who[0]].wage: note("laid_off: 'the city cannot pay', but it could", id)
				return id
			var owed: int = people.reduce(func(n, x): return n + (x.wage if x.job == place else 0), people[who[0]].wage if people[who[0]].job != place else 0)
			if places[place].cash >= (owed if "everyone" in text else people[who[0]].wage): note("laid_off: 'no money', but there was", id)
		"left_alone":
			if people.any(func(x): return x.home == place and x.id not in who and x.status == "free"): note("left_alone: someone else lives there", id)
	return id


## Claims about what happens next, checked once the run is over.
func _press_plan(e: Dictionary) -> int:
	for x in plans: if e.kind in ["holdup", "loot"] and (x.crime_ev == e.id or x.loot_ev == e.id): return x.id
	return -1


func _press_did(e: Dictionary) -> Array:
	var plan := _press_plan(e)
	if plan >= 0: return plans[plan].crew
	return [e.who[0]] if e.kind in ["collapse", "car_thrown"] else [e.who[1]] if e.kind == "arrest" else []


## Every copy has to come from a sheet, and nobody can buy a copy that was not printed.
func _press_after() -> void:
	if get("press") == null: return
	var press: Dictionary = get("press")
	if first_sheets < 0: first_sheets = _sheets()
	if tick % HOUR == 0 and not press.editions.is_empty():
		var last: int = press.editions[-1].printed
		if first_sheets + fetched_sheets - _sheets() != press.editions.reduce(func(t, q): return t + q.n, 0): note("prints: more or fewer copies than sheets used", last)
		for i in press.editions.size():
			var left := 0
			for l in places: if l.get("papers").get("ed", -1) == i: left += l.get("papers").n
			for p in people: if p.get("bundle").get("ed", -1) == i: left += p.get("bundle").n
			if left + press.editions[i].sold > press.editions[i].n: note("prints: more copies about than were printed", press.editions[i].printed)
	for r in answers.duplicate():
		if tick < r[0]: continue
		answers.erase(r)
		var e: Dictionary = events[r[1]]
		if people[e.who[0]].status == "free" and not events.slice(r[1]).any(func(q): return e.who[0] in q.who and q.kind in ["tipped", "interviewed", "held_tongue", "threat"]) and people[e.who[0]].beliefs.any(func(b): return b.get("wants_tip", false) and b.get("rec_ev", -1) == r[1]): note("answers_notice: 'decides to tell them', and never goes", r[1])


func _ruins_after() -> void:
	for r in led.duplicate():
		if tick < r[0]: continue
		led.erase(r)
		var q: Person = people[r[2]]
		var e: Dictionary = events[r[1]]
		if e.kind == "slips_away":
			if q.status == "free" and q.pos == r[3] and not brawl.busy(q): note("slips_away: 'gets away', and stands where they stood", e.id)
		elif q.status in ["held", "jailed"] and map.place_of(q.pos) != police.desk(q.pos): note(e.kind + ": was never brought to a cell", e.id)
		elif q.status not in ["held", "jailed"] and not events.slice(e.id).any(func(x): return x.kind in ["released", "escapes", "collapse", "death"] and (x.kind == "collapse" or q.id in x.who)): note(e.kind + ": is not locked up", e.id)
	for p in people:
		if p.status in ["held", "jailed"]: cell_was[p.id] = [p.status, p.release_day - day(), map.place_of(p.pos)]
		elif p.status != "trapped" and not (p.id in loose): cell_was.erase(p.id)
	for p in people:
		had_job[p.id] = [p.job, p.role]
		if p.job >= 0 and p.status != "dead" and collapse_down(p.job) and p.role not in ["officer", "detective"]: note("work: has a job in a heap of rubble", events.size() - 1)
	if get("fallen") != null and not get("fallen").is_empty():
		for x in items: lay_at[x.id] = x.place
	if get("fallen") == null: return
	was_trapped.clear()
	for p in people:
		if p.status == "trapped": was_trapped[p.id] = true
		if p.status != "free" or not p.path.is_empty(): continue
		if p.act.get("k", "") == "dig": dug[p.act.at] = dug.get(p.act.at, 0) + 1
		elif p.act.get("k", "") in ["clear", "build"]: site_work[p.act.at] = site_work.get(p.act.at, 0) + 1
	for r in fells.duplicate():
		if tick < r[0]: continue
		fells.erase(r)
		var e: Dictionary = events[r[1]]
		if e.kind == "groans":
			if not events.slice(r[1]).any(func(q): return q.kind == "collapse" and q.causes[0] == r[1]) and not get("collapse").inside(e.place).any(get("collapse")._in_a_robbery): note("groans: and nothing came of it", r[1])
			continue
		if get("collapse").floors(e.place).any(func(q): return range(q.position.x, q.end.x).any(func(x): return map.walkable(Vector2i(x, q.position.y + 1)))): note("collapse: 'comes down', and still stands", r[1])
		for q in fell_on[r[1]]:
			var x: Person = people[q]
			if (x.status == "dead" and x.died_ev >= r[1]) != (q in e.d.died): note("collapse: wrong about who died", r[1])
			if (x.status == "trapped") != (q in e.d.trapped) and x.status != "jailed": note("collapse: wrong about who is under the rubble", r[1])
			if q not in e.d.died + e.d.hurt and x.hurt_ev == r[1]: note("collapse: leaves out somebody it hurt", r[1])


## What the car lines of this story came to a moment later.
func _cars_after() -> void:
	for p in people:
		if p.act.get("k", "") == "mend_car" and p.status == "free" and p.path.is_empty() and cars[p.act.of].has("rest") and map.apart(p.pos, cars[p.act.of].pos) <= 10.0:
			worked_on[p.act.of] = worked_on.get(p.act.of, 0) + 1
	for m in moved_car.duplicate():
		if tick < m[4]: continue
		moved_car.erase(m)
		var c: Dictionary = cars[m[2]]
		var e: Dictionary = events[m[0]]
		if e.kind == "car_mended":
			if c.has("rest") or c.state != "fine" or c.spot < 0 and c.driver < 0: note("car_mended: not running afterwards", m[0])
			elif c.driver < 0 and map.apart(c.pos, m[1]) > 5.0 and people[e.who[0]].act.get("k", "") != "park_car": note("car_mended: the car jumps more than 10 metres to a parking space, and nobody drives it", m[0])
			var got: bool = paid.any(func(x): return x[0] == e.t and x[1] == ["p", m[3]] and x[2][0] == "l" and x[3] == m[5])
			if m[6] and not got: note("car_mended: 'pays', and no money moved", m[0])
			if not m[6] and not life.open_debts(people[m[3]]).any(func(x): return x.amt == m[5]) and not got: note("car_mended: 'owes', and owes nothing", m[0])
		else:
			if c.state != "scrapped": note("car_scrapped: still there", m[0])
			if m[5] > 0 and not paid.any(func(x): return x[0] == e.t and x[2] == ["p", m[3]] and x[3] == m[5]): note("car_scrapped: 'gets money for the scrap', and no money moved", m[0])
	for b in buyers.duplicate():
		if tick < b[0]: continue
		buyers.erase(b)
		var e: Dictionary = events[b[1]]
		var x: Person = people[e.who[0]]
		if x.status == "free" and x.car == e.d.car and cars[x.car].state == "away": note("bought_car: 'drives it home', and the car never came", b[1])


func look_back() -> void:
	for e in events:
		var d: Dictionary = e.d
		match e.kind:
			"death":
				if people[e.who[0]].get("visitor") and tick - e.t > 4 * DAY and people[e.who[0]].status == "dead" and not fetched.has(e.who[0]): note("death: a visitor died, and days later nobody has come for them", e.id)
			"day_out":
				if tick - e.t > 12 * HOUR and people[e.who[0]].status == "away" and not events.any(func(x): return x.kind == "day_out" and x.id > e.id and x.who[0] == e.who[0]): note("day_out: 'for the day', and never came back", e.id)
			"asked_outside":
				if d.n > 0 and tick - e.t > (d.hours + 6) * HOUR and not events.any(func(x): return x.kind == "outside_came" and x.causes[0] == e.id): note("asked_outside: said help would come, and it did not", e.id)
			"outside_left":
				if tick - e.t > DAY and e.who.any(func(x): return people[x].status == "free" and people[x].injury < 60.0 and not events.slice(e.id).any(func(y): return y.kind == "outside_came")): note("outside_left: 'go home', and are still here a day later", e.id)
			"quit":
				for x in events.slice(e.id):
					if "again" in story.line(e) and x.kind == "hired" and x.who[0] == e.who[0] and x.place == e.place: note("quit: 'will not stand behind that counter again', then did", e.id)
			"no_show":
				for x in events.slice(e.id, e.id + 4):
					if x.kind == "dropped" and x.who[0] == e.who[0]: note("no_show: 'goes ahead', then did not", e.id)
			"weather":
				if "stays" in story.line(e) and events.any(func(x): return x.kind == "weather" and x.id > e.id and x.t - e.t <= DAY): note("weather: heat 'stays', and is gone by next midnight", e.id)
			"stays_away":
				for x in works:
					if x[0] == e.who[0] and x[1] == e.place and x[2] > e.t and x[2] / DAY == e.t / DAY: note("stays_away: went to work anyway", e.id)
			"answers_call":
				if not events.slice(e.id).any(func(x): return x.kind == "power" and x.who[0] == e.who[0] and x.t - e.t < HOUR): note("answers_call: runs to help, arrives, and does nothing", e.id)
			"funeral":
				if "pays for" in story.line(e):
					for x in debts:
						if x.why.has(e.id) and x.kind == "bill" and (tick - e.t) / DAY > 5:
							if x.open: note("funeral: 'pays for it', but still has not", e.id)
							elif not events.any(func(y): return y.kind == "debt_paid" and y.who[0] == e.who[0] and e.id in y.causes): note("funeral: 'pays for it', but never did", e.id)
			"repossessed":
				if cars.any(func(c): return c.owner == -1 and c.driver == -1 and c.ev in _back(e.id)): note("repossessed: 'takes the car', but it stays where it was parked and belongs to nobody", e.id)
			"jailed":
				if d.hurt and not d.killed:
					var mine := false
					for c in cases:
						if e.causes[0] in c.get("arrest_evs", []):
							for x in events: mine = mine or x.kind == "fight" and x.who[0] == e.who[0] and x.d.winner == e.who[0] and x.d.over in ["robbery", "arrest"] and x.t >= events[plans[c.crime].crime_ev].t
					if not mine: note("jailed: longer for a hurt person from an older crime", e.id)


## Everything that led to an event.
func _back(id: int) -> Array:
	var out := []
	var stack := [id]
	while not stack.is_empty():
		var x: int = stack.pop_back()
		if x in out: continue
		out.append(x)
		stack.append_array(events[x].causes)
	return out


func _sheets() -> int: return get("press").sheets if get("press").has("sheets") else places.reduce(func(t, l): return t + l.get("sheets"), 0)


func collapse_down(place: int) -> bool: return get("collapse") != null and not get("fallen").is_empty() and get("collapse").is_down(place)


## Does this purse belong to whoever the line says is paying for that building?
func _pays_for(from: Array, building: int, text: String) -> bool:
	return from[0] == "c" if "The city pa" in text else from[0] == "l" and places[from[1]].kind == "bank" and (map.lots[building].kind != "bank" or from[1] == building)


## One of somebody's powers by its id, or their main one. Written out here, so that the check also reads versions in which everybody has just one.
func _one(k: Dictionary, id: String) -> Dictionary:
	for other in k.get("more", []): if other.id == id: return other
	return k


## Everybody who paid for the damage gets their own part back: [[purse, dollars]].
func _shares(c: Dictionary, amt: int) -> Array:
	return c.shares if c.get("shares", []).size() > 1 else [[c.payer, amt]]
