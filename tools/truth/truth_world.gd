extends "res://sim/world.gd"
## The real city with a witness standing in it. It changes nothing and rolls no dice. Each time the city
## logs an event or moves money, it compares the claim with the state of the world at that moment.

const FACE_TO_FACE := ["cards", "friend_loan", "friend_refused", "bank_loan", "bank_refused", "pawned", "shark_loan", "threat", "cleaned_out", "joined",
	"refused_job", "bought_tool", "interviewed", "asked_shop", "questioned", "acts_wrong", "bought_gear", "mended_gear", "took_gear", "confessed", "let_go", "hunch", "search_hit", "treated", "gave_up", "says_innocent",
	"rumor", "lie", "owned_up", "fired_rumor", "split", "shortchanged", "mask_visit", "believed", "gave_back", "arrest", "sold_vial", "teamed_up", "alibi", "put_together", "funeral", "found_body", "told_of_mask"]
## Every kind of line that has been read against the code. A new kind fails until someone does that for it.
const READ := ["alarm", "alibi", "anon_call", "answers_call", "arrest", "arrived", "asked_shop", "awakened", "bank_loan", "bank_refused", "believed", "bill", "blames", "blow",
	"bought_tool", "breakage", "broke_in", "broken_up", "buried", "bystander", "called", "cards", "cased", "chase", "cleaned_out", "cleared", "cold", "confessed", "crate",
	"crate_collected", "cut_out", "death", "debt_dies", "debt_paid", "discovered", "dream", "dropped", "eyed_till", "fight", "fight_start", "fired", "fired_rumor", "found_body",
	"found_tool", "friend_loan", "friend_refused", "funeral", "gave_back", "gave_up", "got_home", "guess", "held_tongue", "hired", "holdup", "hunch", "interrupted", "interviewed",
	"jailed", "joined", "kept_quiet", "knows_mask", "lab_accident", "laid_off", "left_alone", "left_on_step", "left_tool", "let_go", "lets_them", "lie", "loot", "lost_chase",
	"marked", "mask_down", "mask_named", "mask_up", "mask_visit", "moved_in", "named", "no_show", "overdue", "owned_up", "panicked", "pawned", "plan", "postponed", "power",
	"put_together", "questioned", "quit", "recognised", "recovered", "refused_job", "released", "rent_short", "rumor", "says_innocent", "search_hit", "shark_loan", "short_pay",
	"shortchanged", "sold_vial", "solved", "split", "stalled", "stays_away", "suspects_mask", "teamed_up", "threat", "tipped", "took_serum", "took_vial", "treated", "unmasked",
	"weather", "written_off",
	"turned", "acts_wrong", "came_to", "power_grew", "bought_gear", "mended_gear", "built_gear", "gear_empty", "gear_broke", "took_gear", "patched_up",
	"broke_down", "burst", "fixed", "drives_again", "docked", "repossessed", "garnished", "vault_short", "found_casing", "wake",
	"crop_lost", "sold_out", "worn_out", "food_relief", "told_of_mask", "called_hero", "hero_no_more", "stronger", "healed_fast",
	"fight_move", "smashed", "got_supplies", "mended", "gift"]
const WORDED := ["crate", "crate_collected", "treated", "bank_loan", "bank_refused", "loot", "funeral", "buried", "cut_out", "split", "turned", "came_to", "laid_off"]   # rules that depend on the wording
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
var bought := []             # [who, what, tick, event] each time gear is bought
var taken := {}              # who -> [which loose thing they hold, the fight]
var trips := []              # [who, place, tick, event] each time someone is said to drive somewhere
var first_items := 0         # goods that existed on the first day
var city_low := 1 << 40      # the least the city budget ever held
var used_up := {}             # "place tile thing" -> event in which that loose thing was broken
var works := []              # [person, place, tick] each time someone set out for work


func note(claim: String, id: int) -> void:
	if not wrong.has(claim): wrong[claim] = []
	wrong[claim].append(id)


# ---- money

func pay(from: Array, to: Array, amount: int) -> int:
	var n := super(from, to, amount)
	if n <= 0: return n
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
	if a[0] not in ["p", "l", "i", "c"]: return true
	if a[0] == "c": return balance(a) >= 1000000
	return a[0] == "l" and (balance(a) >= 1000000 or places[a[1]].door == Vector2i.ZERO)


func _acct(a: Array) -> String:
	if a[0] == "l" and hollow(a): return "NOWHERE called " + places[a[1]].name
	match a[0]:
		"p": return "person"
		"i": return "bag"
		"c": return "city budget" if not hollow(a) else "NOWHERE called city budget"
		"l": return places[a[1]].kind
	return "NOWHERE" if a[0] == "o" else "NOWHERE called " + str(a[0])


## Every account must hold what it started with plus what the ledger says came and went.
func books() -> Array:
	var bad := []
	for p in people: _balance(["p", p.id], p.cash, p.name, bad)
	for l in places: _balance(["l", l.id], l.cash, l.name, bad)
	for i in items: _balance(["i", i.id], i.cash, i.kind, bad)
	if get("city") != null: _balance(["c", 0], get("city"), "the city budget", bad)
	return bad


func _balance(a: Array, now: int, label: String, bad: Array) -> void:
	var want: int = start_cash.get(str(a), 0) + net.get(str(a), 0)
	if want != now: bad.append("%s holds %d, the ledger says %d" % [label, now, want])


func start(s: int, size := "small") -> bool:
	if not super(s, size): return false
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
	if first_items > 0 and kind not in ["", "bag of cash"]: made[kind] = made.get(kind, 0) + 1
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
	if not plates.is_empty():        # a plate or a drink that was sold has to leave the store and be counted as eaten
		var gone: int = get("food").eaten - plates[0][1]
		if gone < plates.size():
			var kind: String = places[plates[0][0]].kind
			unstocked[kind] = [unstocked.get(kind, [0, 0])[0] + plates.size() - gone, 0]
		plates.clear()
	while not runners.is_empty() and tick >= runners[0][2] + 2 * MIN:
		var r: Array = runners.pop_front()
		var x: Person = people[r[0]]
		var y: Person = people[r[1]]
		if x.status == "free" and y.status == "free" and not events.slice(r[3] + 1).any(func(q): return q.kind == "blow" and r[0] in q.who and r[1] in q.who) and (x.pos - y.pos).length_squared() <= 9 and map.place_of(x.pos) == map.place_of(y.pos): note("%s: says they got away, and they are still side by side two minutes later" % events[r[3]].kind, r[3])


	for r in spells.duplicate():
		if tick < r[1]: continue
		spells.erase(r)
		var x: Person = people[r[0]]
		if x.status == "free" and not asleep(x): note("power: 'puts to sleep' someone who is not asleep", r[2])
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
	if story == null: return id
	var e: Dictionary = events[id]
	said[kind] = said.get(kind, 0) + 1
	if kind in FACE_TO_FACE and who.size() > 1 and not d.get("phone", false):
		var x: int = who[1] if kind != "alibi" else who[2]
		if kind in ["put_together", "gave_up"]: x = who[2]
		if not near(who[0], x): note(kind + ": said face to face, but they are not together", id)
	var text: String = story.line(e) if kind in WORDED else ""
	if kind not in READ: note(kind + ": nobody has checked this new kind of line", id)
	match kind:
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
			if not debts.any(func(x): return x.who == who[0] and x.open and x.to == ["l", d.to]): note("garnished: for a debt that does not exist", id)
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
			if d.how == "fled" and "gets away" in story.line(e): runners.append([d.loser, d.winner, tick, id])
		"blow":
			if d.move in ["smash", "hurl"] and d.get("broke", false) and taken.has(who[0]): used_up[taken[who[0]][0]] = id
			if d.move == "power":
				if people[who[0]].get("id") not in get("powers").state.known: note("blow: uses a power they do not have", id)
				if d.hit and d.dmg <= 0 and d.metres <= 0: note("blow: a power 'hits' and nothing happens", id)
			if d.move == "flee" and d.hit and "runs" in story.line(e): runners.append([who[0], who[1], tick, id])
		"sold_out":
			if places[place].food > 0 or map.place_of(people[who[0]].pos) != place: note("sold_out: there was food, or they were not there", id)
		"food_relief":
			if people[who[0]].cash >= 9: note("food_relief: 'no money for food', but had enough for a meal", id)
		"crop_lost":
			if d.beds <= 0 or places[place].beds.filter(func(b): return b[0] == 0 and day() - b[1] > 3).size() < d.beds: note("crop_lost: those beds were watered", id)
		"worn_out":
			if not items.any(func(x): return x.place == place and x.kind == d.what and x.get("used", 0) >= 50): note("worn_out: nothing there had worn out", id)
		"healed_fast":
			if people[who[0]].injury > 0.0 or d.from < 20: note("healed_fast: still hurt, or was hardly hurt", id)
		"awakened":
			if d.get("known", "") != "" and d.uses.is_empty(): note("awakened: a power that can do nothing here", id)
		"power_grew":
			if d.has("known") and d.uses.is_empty(): note("power_grew: learned nothing", id)
		"called_hero":
			if d.know > d.of or d.deeds < 1: note("called_hero: the numbers do not fit", id)
		"bought_gear":
			if not items.any(func(x): return x.kind == d.what and x.owner == ["p", who[0]] and x.get("seller", -1) < 0) or who[1] not in staff_in(place): note("bought_gear: nothing left the shelf, or nobody there to sell it", id)
			bought.append([who[0], d.what, tick + 1, id])
		"fight_move":
			match d.what:
				"take":
					# Loose things come from a list for each spot. One that was broken there must not be back.
					var key := "%d,%d %s" % [d.to[0], d.to[1], d.thing]
					if used_up.has(key): note("fight_move: snatches up a thing that was already broken in an earlier fight", id)
					taken[who[0]] = [key, causes[0]]
					if people[who[0]].pos != Vector2i(d.to[0], d.to[1]): note("fight_move: takes something that is not where they are", id)
				"door":
					if map.tile(Vector2i(d.to[0], d.to[1])) != map.DOOR: note("fight_move: 'slams the door', and there is no door", id)
				"help":
					if people[d.who].act.get("k", "") != "step_in": note("fight_move: 'runs over', and does not", id)
				"topple": used_up["%d,%d %s" % [d.to[0], d.to[1], d.thing]] = id
				"up", "cornered", "shout": pass
				_: note("fight_move: nobody has checked '%s'" % d.what, id)
		"smashed":
			var b: Dictionary = events[causes[0]].d
			var at := Vector2i(d.at[0], d.at[1])
			if not get("smashed").any(func(x): return x.place == place and x.what == d.what and x.at == d.at): note("smashed: nothing there is broken", id)
			if d.what in ["wall", "window"] and map.tile(at) != map.RUBBLE: note("smashed: the wall still stands", id)
			if not b.hit: note("smashed: says a person went through it, but it was a shot that missed them", id)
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
			if not can_see(people[who[0]], people[who[1]].pos): note("recognised: could not see them", id)
		"tipped", "owned_up":
			if not people.any(func(x): return x.role in ["officer", "detective"] and x.status == "free" and map.place_of(x.pos) >= 0 and places[map.place_of(x.pos)].kind == "police"): note(kind + ": walks into the station, but no police are in it", id)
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
func look_back() -> void:
	for e in events:
		var d: Dictionary = e.d
		match e.kind:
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
