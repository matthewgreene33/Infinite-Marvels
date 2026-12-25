extends "res://sim/world.gd"
## The real city with a witness standing in it. It changes nothing and rolls no dice. Each time the city
## logs an event or moves money, it compares the claim with the state of the world at that moment.

const FACE_TO_FACE := ["cards", "friend_loan", "friend_refused", "bank_loan", "bank_refused", "pawned", "shark_loan", "threat", "cleaned_out", "joined",
	"refused_job", "bought_tool", "interviewed", "asked_shop", "questioned", "acts_wrong", "bought_gear", "mended_gear", "took_gear", "confessed", "let_go", "hunch", "search_hit", "treated", "gave_up", "says_innocent",
	"rumor", "lie", "owned_up", "fired_rumor", "split", "shortchanged", "mask_visit", "believed", "gave_back", "arrest", "sold_vial", "teamed_up", "alibi", "put_together", "funeral", "found_body"]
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
	"turned", "acts_wrong", "came_to", "power_grew", "bought_gear", "mended_gear", "built_gear", "gear_empty", "gear_broke", "took_gear", "patched_up"]
const WORDED := ["crate", "crate_collected", "treated", "bank_loan", "bank_refused", "loot", "funeral", "buried", "cut_out", "split", "turned", "came_to"]   # rules that depend on the wording
const CUSTOMER := ["dine", "shop", "drink", "treat", "bank_loan", "pawn", "case", "buy_tool", "ask", "home", "stroll"]

var story
var wrong := {}              # claim -> [text]
var said := {}               # event kind -> how often it was shown
var flows := {}              # "from > to (why)" -> [times, dollars]
var far := {}                # the same, for money that moved while the person was somewhere else
var start_cash := {}
var net := {}
var acts := {}
var runners := []            # [who, from whom, tick, event] each time someone is said to get away
var works := []              # [person, place, tick] each time someone set out for work


func note(claim: String, id: int) -> void:
	if not wrong.has(claim): wrong[claim] = []
	wrong[claim].append(id)


# ---- money

func pay(from: Array, to: Array, amount: int) -> int:
	var n := super(from, to, amount)
	if n <= 0: return n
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
	# A person handing money to a place, or a place to a person, has to be there.
	for pair in [[from, to], [to, from]]:
		if pair[0][0] == "p" and pair[1][0] == "l" and map.place_of(people[pair[0][1]].pos) != pair[1][1]:
			if not far.has(key): far[key] = [0, 0]
			far[key][0] += 1
			far[key][1] += n
	return n


## An account that never runs out is nowhere under another name, and so is one with no building.
func hollow(a: Array) -> bool:
	if a[0] not in ["p", "l", "i"]: return true
	return a[0] == "l" and (balance(a) >= 1000000 or places[a[1]].door == Vector2i.ZERO)


func _acct(a: Array) -> String:
	if a[0] == "l" and hollow(a): return "NOWHERE called " + places[a[1]].name
	match a[0]:
		"p": return "person"
		"i": return "bag"
		"l": return places[a[1]].kind
	return "NOWHERE" if a[0] == "o" else "NOWHERE called " + str(a[0])


## Every account must hold what it started with plus what the ledger says came and went.
func books() -> Array:
	var bad := []
	for p in people: _balance(["p", p.id], p.cash, p.name, bad)
	for l in places: _balance(["l", l.id], l.cash, l.name, bad)
	for i in items: _balance(["i", i.id], i.cash, i.kind, bad)
	return bad


func _balance(a: Array, now: int, label: String, bad: Array) -> void:
	var want: int = start_cash.get(str(a), 0) + net.get(str(a), 0)
	if want != now: bad.append("%s holds %d, the ledger says %d" % [label, now, want])


func start(s: int) -> bool:
	if not super(s): return false
	for p in people: start_cash[str(["p", p.id])] = p.cash
	for l in places: start_cash[str(["l", l.id])] = l.cash
	net = {}
	return true


# ---- movements

func go(p: Person, kind: String, to: Vector2i, dur: int, extra := {}, speed := 3) -> void:
	acts[kind] = true
	if kind == "work": works.append([p.id, p.job, tick])
	super(p, kind, to, dur, extra, speed)


func step() -> void:
	super()
	while not runners.is_empty() and tick >= runners[0][2] + 2 * MIN:
		var r: Array = runners.pop_front()
		var x: Person = people[r[0]]
		var y: Person = people[r[1]]
		if x.status == "free" and y.status == "free" and (x.pos - y.pos).length_squared() <= 9 and map.place_of(x.pos) == map.place_of(y.pos): note("fight: 'gets away', and is still beside them two minutes later", r[3])


func sample_acts() -> void:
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
	if kind in FACE_TO_FACE and who.size() > 1:
		var x: int = who[1] if kind != "alibi" else who[2]
		if kind in ["put_together", "gave_up"]: x = who[2]
		if not near(who[0], x): note(kind + ": said face to face, but they are not together", id)
	var text: String = story.line(e) if kind in WORDED else ""
	if kind not in READ: note(kind + ": nobody has checked this new kind of line", id)
	match kind:
		"bill":
			if e.causes.is_empty(): note("bill: nothing in the city broke, fell ill or was owed", id)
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
				if people[x].job == place or people[x].act.get("k", "") not in CUSTOMER:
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
			for x in d.others:
				if n1(x) in text and people[x].status != "free": note("%s: a mourner is in a cell" % kind, id)
			if kind == "funeral" or not d.others.is_empty():
				if d.others.is_empty() or d.others.any(func(x): return people[x].pos != people[who[0]].pos and not near(x, who[0])): note(kind + ": nobody goes to it", id)
		"cut_out":
			for q in plans:
				if q.loot_ev in e.causes and "asking" in text: note("cut_out: 'stops asking', but never asked; the robber went looking and missed them", id)
		"split":
			for q in plans:
				if q.loot_ev in e.causes and "even share" in text and absi(d.cut - q.loot / q.crew.size()) > maxi(2, q.loot / q.crew.size() / 20): note("split: 'an even share' that is not even", id)
		"power":
			for c in d.changes:
				if d.verb == "heal" and c.get("says", "").begins_with("closes") and people[c.person].injury > 0.5: note("power: 'closes wounds' that are still open", id)
		"stays_away", "quit", "weather", "answers_call", "no_show", "jailed": pass   # checked at the end
		"turned":
			if "healed by a stranger" in text:
				for c in e.causes:
					if events[c].kind == "power" and people[who[0]].rel.get(events[c].who[0], 0.0) != 0.0: note("turned: 'healed by a stranger' they already knew", id)
		"came_to":
			if "the robbery" in text and not e.causes.any(func(c): return events[c].kind in ["holdup", "broke_in"]): note("came_to: remembers a robbery that was something else", id)
		"fight":
			if d.how == "fled": runners.append([d.loser, d.winner, tick, id])
		"bought_gear":
			if items.back().holder != who[0]: note("bought_gear: the buyer does not hold it", id)
		"suspects_mask":
			if d.how == "gear":
				for it in items:
					if it.get("seller", -1) == who[0] and it.holder == who[1] and it.owner != ["p", who[1]]: note("suspects_mask: 'bought it at the shop', but took it from the buyer", id)
			if d.how == "home" and asleep(people[who[0]]): note("suspects_mask: 'sees' while asleep", id)
		"recognised":
			if not can_see(people[who[0]], people[who[1]].pos): note("recognised: could not see them", id)
		"tipped", "owned_up":
			if not people.any(func(x): return x.role in ["officer", "detective"] and x.status == "free" and map.place_of(x.pos) == police.desk()): note(kind + ": walks into the station, but no police are in it", id)
		"laid_off":
			if places[place].cash >= people[who[0]].wage: note("laid_off: 'no money', but there was", id)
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
			"jailed":
				if d.hurt and not d.killed:
					var mine := false
					for c in cases:
						if e.causes[0] in c.get("arrest_evs", []):
							for x in events: mine = mine or x.kind == "fight" and x.who[0] == e.who[0] and x.d.winner == e.who[0] and x.d.over in ["robbery", "arrest"] and x.t >= events[plans[c.crime].crime_ev].t
					if not mine: note("jailed: longer for a hurt person from an older crime", e.id)
