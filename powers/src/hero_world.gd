class_name HeroWorld
extends PowerSandbox
## The test world, plus the things that classic powers, gear and training change.
## An ability is {id, tier}. It is a classic power, a skill, or a piece of gear that someone holds.
## Every number an ability has in data/heroes.json is read by a rule in this file.

const STREET := 0
const BANK := 1
const BREAKS_LOCKS := 25.0  # on the shared 0 to 100 strength scale
const STARTS_CHARGE := 1.0
const USE_COSTS := 0.15

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var file := PowerParts._folder().path_join("data/heroes.json")
		_data = JSON.parse_string(FileAccess.get_file_as_string(file))
	return _data


static func ability(id: String) -> Dictionary:
	for table: String in ["classics", "gear", "skills"]:
		if data()[table].has(id):
			return data()[table][id]
	return {}


# --- building the world ---

## traits may hold powers and skills, each a list of {id, tier}, and flaws.
func add_person(name: String, at: int, traits: Dictionary = {}) -> int:
	var id := super(name, at, {"powers": [], "skills": [], "flaws": [], "borrowed": [], "drained": false})
	people[id].merge(traits, true)
	return id


## kind is "", "locked", "high" or "water".
func add_spot(name: String, links: Array, kind := "") -> int:
	var id := add_place(name, links)
	places[id].kind = kind
	return id


static func price_of(id: String, tier: int) -> int:
	return int(ability(id).price) * [1, 2, 4, 8][tier - 1]


## Returns the new item, or -1 when they cannot afford it.
func buy(person: int, id: String, tier: int, free := false) -> int:
	var price := 0 if free else price_of(id, tier)
	if people[person].cash < price:
		return -1
	people[person].cash -= price
	var item := add_item(str(ability(id).name).to_lower(), "steel", -1, person, ["p", person])
	items[item].merge({"gear": id, "tier": tier, "charge": STARTS_CHARGE})
	return item


## Mending costs the same share of the price as the share that is broken.
func repair(person: int, item: int) -> bool:
	var it: Dictionary = items[item]
	var bill := ceili(price_of(it.gear, it.tier) * (1.0 - it.level))
	if it.holder != person or people[person].cash < bill:
		return false
	people[person].cash -= bill
	it.level = 1.0
	it.charge = STARTS_CHARGE
	return true


func item_works(it: Dictionary) -> bool:
	return super(it) and it.get("charge", 1.0) > 0.001


# --- what someone can do right now ---

## Everything that works for this person at this moment: [{id, tier, item}].
func working(p: Dictionary) -> Array:
	var out: Array = []
	if p.dead or p.level <= DOWN:
		return out
	if not p.drained and _active_flaw({"flaws": p.flaws}, p).is_empty():
		for a: Dictionary in p.powers:
			out.append({"id": a.id, "tier": a.tier, "item": -1})
	for a: Dictionary in p.borrowed + p.skills:
		out.append({"id": a.id, "tier": a.tier, "item": -1})
	for it: Dictionary in items:
		if it.holder == p.id and it.has("gear") and item_works(it):
			out.append({"id": it.gear, "tier": it.tier, "item": it.id})
	return out


func stat(p: Dictionary, key: String) -> float:
	var best := 0.0
	for a: Dictionary in working(p):
		var stats: Dictionary = ability(a.id).stats
		if stats.has(key):
			var row: Array = stats[key]
			best = maxf(best, float(row[mini(a.tier, row.size()) - 1]))
	return best


## The first working ability with this special, or {}.
func with_special(p: Dictionary, special: String) -> Dictionary:
	for a: Dictionary in working(p):
		if special in ability(a.id).special:
			return a
	return {}


func with_act(p: Dictionary, acts: Array) -> Dictionary:
	for want: String in acts:
		for a: Dictionary in working(p):
			for act: Array in ability(a.id).acts:
				if act[0] == want:
					return {"ability": a, "act": act}
	return {}


## Uses one of an ability's acts through the ordinary power rules.
func use(user: int, a: Dictionary, act: Array, aim: Dictionary = {}) -> Dictionary:
	var parts: PackedStringArray = str(act[0]).split(".")
	var power := {"source": "training", "verb": parts[0], "target": parts[1], "shape": act[1], "cost": "tires",
			"flaws": people[user].flaws if a.item == -1 and data().classics.has(a.id) else [], "rank": a.tier, "practice": 0,
			"look": {"effect": "sparks"}, "item": a.item, "parent": -1}
	var ev := cast(power, user, aim)
	if ev.d.stopped == "" and a.item != -1:
		_drain_battery(a.item)
	return ev


func _drain_battery(item: int) -> void:
	items[item].charge = maxf(0.0, items[item].charge - USE_COSTS)


# --- moving ---

func can_enter(p: Dictionary, to: int) -> bool:
	var place: Dictionary = places[to]
	var over := stat(p, "fly") > 0.0 or stat(p, "climb") > 0.0
	var through := stat(p, "phase") > 0.0
	if place.dark.form == "solid" and not through:
		return false
	if place.blocked and not (over or through):
		return false
	match place.get("kind", ""):
		"locked":
			return through or stat(p, "locks") > 0.0
		"high":
			return over
		"water":
			return stat(p, "fly") > 0.0 or stat(p, "swim") > 0.0
	return true


## Everywhere this person can get to in one minute.
func within_reach(p: Dictionary) -> Array:
	var steps := maxi(1, int(stat(p, "speed")))
	var seen := {p.at: 0}
	var queue := [p.at]
	while not queue.is_empty():
		var here: int = queue.pop_front()
		if seen[here] >= steps:
			continue
		for next: int in places[here].links:
			if not seen.has(next) and can_enter(p, next):
				seen[next] = seen[here] + 1
				queue.append(next)
	var out := seen.keys()
	out.sort()
	return out


func go(user: int, to: int) -> bool:
	if to not in within_reach(people[user]):
		return false
	people[user].at = to
	return true


## Kicks in or tears open a locked place. Loud, and it stays open.
func force_open(user: int, to: int) -> bool:
	if places[to].get("kind", "") != "locked" or to not in places[people[user].at].links or stat(people[user], "strength") < BREAKS_LOCKS:
		return false
	places[to].kind = ""
	return true


# --- seeing and being seen ---

func seen_as(p: Dictionary, at: int) -> int:
	return -1 if stat(p, "hide") + darkness(places[at]) >= HIDES else super(p, at)


## Everyone this person can see from where they stand.
func can_see(p: Dictionary) -> Array:
	var out: Array = []
	var far := int(stat(p, "sight"))
	for o: Dictionary in people:
		if o.id == p.id or o.dead:
			continue
		var steps := distance(p.at, o.at, true)
		if steps == -1 or steps > far:
			continue
		if darkness(places[o.at]) >= HIDES and stat(p, "night") == 0.0:
			continue
		if stat(o, "hide") + (0.0 if stat(p, "night") > 0.0 else darkness(places[o.at])) < HIDES:
			out.append(o.id)
	return out


## Names whoever did it from what was left behind. A clean job needs a better detective.
func deduce(user: int, ev: int) -> int:
	var a := with_special(people[user], "deduce")
	if a.is_empty() or events[ev].place != people[user].at or a.tier < int(events[ev].d.get("clean", 1)):
		return -1
	var who: int = events[ev].who[0]
	var b := add_belief(user, ev, who, 0.9)
	b.source = "sensed"
	b.fact = {"ev": ev, "who": who, "text": "%s did it" % people[who].name}
	return who


# --- fighting ---

func hits_for(p: Dictionary) -> float:
	return 0.2 + p.surge + stat(p, "strength") * 0.1


## Overrides the plain test world, so every kind of harm respects toughness.
func _soften(person: Dictionary, amount: float) -> float:
	return super(person, amount) / maxf(1.0, stat(person, "tough"))


func goes_first(a: Dictionary, b: Dictionary) -> bool:
	return stat(a, "speed") > stat(b, "speed")


## One blow. Dodging takes that share off, so results do not hang on a lucky roll.
func strike(user: int, target: int) -> float:
	var u: Dictionary = people[user]
	var t: Dictionary = people[target]
	if u.bound or u.level <= DOWN or distance(u.at, t.at) not in range(0, 1 + int(stat(u, "stretch"))):
		return 0.0
	var harm := _blow(t, hits_for(u)) * (1.0 - stat(t, "dodge"))
	# Armor takes wear from the blow it stopped.
	for it: Dictionary in items:
		if it.holder == target and it.has("gear") and item_works(it) and ability(it.gear).stats.has("tough"):
			it.level = maxf(0.0, it.level - minf(0.4, hits_for(u) * 0.2))
			_drain_battery(it.id)
	_hurt(t, harm)
	return harm


## Ties someone up. Strong people pull free of weak bonds.
func bind(user: int, target: int) -> bool:
	var a := with_special(people[user], "bind")
	var t: Dictionary = people[target]
	if a.is_empty() or t.at != people[user].at or stat(t, "strength") > a.tier * 20.0 or stat(t, "phase") > 0.0:
		return false
	_for_a_while(t, "bound", true, a.tier * 20)
	if a.item != -1:
		_drain_battery(a.item)
	return true


## Takes someone's powers for a while. Gear and training are not powers, so they stay.
func steal_powers(user: int, target: int) -> bool:
	var a := with_special(people[user], "drain")
	var t: Dictionary = people[target]
	if a.is_empty() or t.at != people[user].at or t.powers.is_empty() or t.drained:
		return false
	_for_a_while(people[user], "borrowed", t.powers.duplicate(true), a.tier * 15, [])
	_for_a_while(t, "drained", true, a.tier * 15)
	return true


func advance(minutes: int) -> void:
	for p: Dictionary in people:
		if not p.dead:
			p.level = minf(1.0, p.level + stat(p, "heal") * minutes / 60.0)
	super(minutes)


## Adds what these abilities change to what the plain test world already compares.
func consequences() -> Dictionary:
	var out := super()
	for p: Dictionary in people:
		var k := "person %d " % p.id
		out[k + "can get to"] = within_reach(p)
		out[k + "can force"] = stat(p, "strength") >= BREAKS_LOCKS
		out[k + "hits for"] = snappedf(hits_for(p), 0.01)
		out[k + "after a punch"] = snappedf(p.level - _blow(p, 0.3) * (1.0 - stat(p, "dodge")), 0.01)
		out[k + "reaches"] = int(stat(p, "stretch"))
		out[k + "sees"] = can_see(p)
		out[k + "is tied up"] = p.bound
		out[k + "heals"] = stat(p, "heal")
		out[k + "powers"] = [p.drained, p.borrowed.size()]
	return out
