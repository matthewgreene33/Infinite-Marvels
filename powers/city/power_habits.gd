class_name PowerHabits
extends RefCounted
## Decides who wakes a power and when they use it. Everything it reacts to is something the city did.
## Call step() on every tick the city does not skip, after the rest of it. `due` is the next tick it
## needs, like crime.due. It looks more often while a crime is under way.

const NEVER := 1 << 60
const FIRST_DAY := 17280
const LIVE := 6  # ticks between looks during a crime
const QUIET := 60  # and the rest of the time
const MAX_PER_CAUSE := 3  # uses one person makes over one event
const REST := 17280 * 3  # a helper leaves the same kind of errand alone for three days

var powers: CityPowers
var w: Object
var teams: PowerTeams
var gear: HeroGear
var turns: SideTurns
var names: HeroNames
var known: KnownPowers
var life: LifeTricks
var deep: DeepTricks
var fight: RefCounted
var due := 0  # never saved: it follows from the rest


func _init(city_powers: CityPowers) -> void:
	powers = city_powers
	w = city_powers.link.world
	teams = PowerTeams.new(self)
	gear = HeroGear.new(self)
	turns = SideTurns.new(self)
	names = HeroNames.new(self)
	known = KnownPowers.new(city_powers)
	life = LifeTricks.new(self)
	deep = DeepTricks.new(self)
	if w.brawl.has_method("strength"):
		fight = load("res://powers/city/fight_powers.gd").new(self)


## The city calls this when it is finished with everything.
func close() -> void:
	teams.habits = null
	teams.w = null
	gear.habits = null
	gear.w = null
	turns.habits = null
	turns.w = null
	names.habits = null
	names.w = null
	if fight:
		fight.habits = null
		fight.w = null
	deep.habits = null
	deep.life = null
	deep.w = null
	life.habits = null
	life.known = null
	life.w = null
	known.powers = null
	known.w = null
	w = null


func step() -> void:
	if w.tick <= FIRST_DAY and not powers.state.get("begun", false):
		_begin()
	known.run()
	known.burn()
	if fight.tricks.busy():
		fight.tricks.step()
	if deep.busy():
		deep.tick()
	if not powers.state.up.is_empty():
		fight.flying.come_down()
	var every := LIVE if w.crime.live or w.police.chasing else QUIET
	if w.tick % every == 0:
		powers.tick()
		known.step()
		if w.events.size() > powers.state.read_to:
			_look_for_pushes()
		for id: int in powers.state.held:
			_consider(w.people[id])
		life.step()
		teams.step()
		if w.brawl.has_method("strength"):
			gear.step()  # nobody buys gear that the city's fights cannot use
		turns.step()
		names.step()
	var waiting: bool = not powers.state.held.is_empty() or w.personas.any(func(x: Dictionary) -> bool: return x.active) or w.events.size() > powers.state.read_to
	due = (w.tick / every + 1) * every if waiting else NEVER
	if fight.tricks.busy() or life.busy() or deep.busy():
		due = mini(due, (w.tick / w.MIN + 1) * w.MIN)
	if not powers.state.burning.is_empty() or not powers.state.up.is_empty():
		due = w.tick + 1


# --- who gets a power ---

## Some people have had a power for years when the city starts: one who helps, one who takes, one who just lives with
## it, and in a bigger city more of whoever comes. The rest of the room is for powers that wake later.
func _begin() -> void:
	powers.state.begun = true
	var rules: Dictionary = PowerParts.data().awaken
	var free: Array = w.people.filter(func(p: Object) -> bool:
		return p.status == "free" and not p.get("visitor") and p.age >= 18 and p.role not in ["officer", "detective"] and not powers.state.roles.has(p.id))
	if float(rules.start_share) <= 0.0:
		return
	var cast := cast_size(rules)
	for i in mini(free.size(), maxi(int(rules.at_least), roundi(cast * float(rules.active_powered)))):
		var best: Object = null
		var decision := {}
		var most := -INF
		var wanted: Array = [["protect"], ["profit", "rule"]][i % 2]      # as many to stop it as to do it
		for n in mini(free.size(), 12):  # of a dozen people, the one it fits best
			var p: Object = free[w.rng.randi_range(0, free.size() - 1)]
			var made := OriginMaker.choose(p, "always")
			var score: float = wanted.map(func(c: String) -> float: return made.scores[c]).max()
			if score > most:
				most = score
				best = p
				decision = {"choice": wanted.reduce(func(a: String, b: String) -> String: return a if made.scores[a] >= made.scores[b] else b), "scores": made.scores}
		free.erase(best)
		var strength: int = w.rng.randi_range(int(rules.start_strength[0]), int(rules.start_strength[1]))
		var id := known.pick(decision.choice if decision.choice != "carry_on" else "protect", strength)
		if id == "":
			continue
		var ev: int = w.event("has_power", [best.id], w.map.place_of(best.pos), [], {"choice": decision.choice, "scores": decision.scores, "known": id, "strength": strength,
				"uses": known.uses_of(id, strength).map(func(u: Dictionary) -> String: return u.name)})
		known.give(best.id, id, strength, "mutation", ev)
		_and_more(best.id, strength, "mutation", ev)
		_take_role(best.id, decision.choice, ev)
		_mask(best, decision.choice, ev)


## Whoever wants to help with a power, and has the nerve, goes out at night with a covered face. It is the same mask, the
## same patrols and the same mistakes as anybody else's. A coat nobody else wears keeps two masks from being mixed up.
func _mask(p: Object, choice: String, ev: int) -> void:
	if choice != "protect" or p.persona >= 0 or p.nerve < 0.2 or p.age > 70 or p.role in ["officer", "detective", "pawnbroker"] or p.record > 0 or p.plan >= 0:
		return
	var coats: Array = w.mask.NAMES.keys().filter(func(c: String) -> bool:
		return c != p.coat and not w.personas.any(func(x: Dictionary) -> bool: return x.coat == c))
	if coats.is_empty():
		return
	var coat: String = coats[w.rng.randi_range(0, coats.size() - 1)]
	w.events[ev].d.coat = coat
	p.persona = w.personas.size()
	w.personas.append({"id": p.persona, "wearer": p.id, "name": "", "coat": coat, "active": true, "since": w.day(), "nights": 0, "last_night": w.day() - 1,
			"deeds": [], "wrongs": [], "visited": [], "carry": -1, "ev": ev})


func _look_for_pushes() -> void:
	var rules: Dictionary = PowerParts.data().awaken
	var from: int = powers.state.read_to
	powers.state.read_to = w.events.size()
	for i in range(from, powers.state.read_to):
		var e: Dictionary = w.events[i]
		turns.notice(e)
		if e.t / w.DAY < int(rules.first_day):
			continue
		if rules.events.has(e.kind):
			for who: int in _pushed_by(e):
				_maybe_wake(who, rules.events[e.kind], e.id)
		elif e.kind in ["blow", "bystander"]:
			_struck(e)
		elif e.kind == "power" and e.d.verb == "heal" and e.d.target == "people":
			for change: Dictionary in e.d.changes:
				_maybe_wake(change.person, "rescue", e.id)
	powers.state.read_to = w.events.size()


## Surviving a hard hit from a strong power can leave something behind. It takes far less to change somebody who has a power.
func _struck(e: Dictionary) -> void:
	var by: Object = w.people[e.who[0 if e.kind == "blow" else 1]]
	var who: int = e.who[1 if e.kind == "blow" else 0]
	var power: String = e.d.get("known", "") if e.kind == "blow" else e.d.get("power", "") if e.d.get("power", "") is String else ""
	var rules: Dictionary = PowerParts.data().awaken
	if power == "" or e.kind == "blow" and (e.d.move != "power" or not e.d.hit) or e.d.get("dmg", 0) < int(rules.shock_harm) or w.people[who].status == "dead" or w.people[who].get("visitor"):
		return
	var strong: int = KnownPowers.one(known._of(by.id), power).get("strength", 0)
	if strong < int(rules.shock_strength) or powers.state.away.has(who) or w.tick < powers.state.shocked.get(who, 0):
		return
	powers.state.shocked[who] = w.tick + w.DAY  # one fight is one chance
	expose([who], "power_shock", e.id, float(rules.shock_again if powers.state.roles.has(who) else rules.shock_first) * strong / 100.0)


func _pushed_by(e: Dictionary) -> Array:
	match e.kind:
		"holdup":
			return e.d.staff + e.d.others
		"fight":
			return [e.d.loser] if e.d.loser >= 0 else []
		"let_go":
			return [] if e.d.guilty else [e.who[1]]
		"shortchanged", "cut_out":
			return [e.who[1]]
	return [e.who[0]]


func _maybe_wake(who: int, push: String, cause: int) -> void:
	var rules: Dictionary = PowerParts.data().awaken
	var p: Object = w.people[who]
	if p.get("visitor") or powers.state.roles.has(who) or p.role in ["officer", "detective"] or p.status == "dead":
		return
	if _living_holders() >= _room_for(rules) or w.rng.randf() >= float(rules.chance):
		return
	# Holding a power makes it harder to go back to normal life. The power itself takes the shape
	# of what they wanted at that moment.
	var decision := OriginMaker.choose(p, push, float(rules.holding_power_pulls))
	_wake(who, push, decision, "mutation", cause)


## Call this when an accident or a serum reaches people, with the event that did it. Each of them may
## change, so one accident can make several people with powers: a team, or a team and its enemy.
## Somebody who already has a power gets a second one beside it, or theirs becomes much stronger.
## It ignores the limit in people_per_power, because that limit is for powers that wake by themselves.
## Returns the ids of those who changed. source is "lab_accident", "serum" or "power_shock".
func expose(who: Array, source: String, cause: int, chance := 0.5) -> Array:
	var changed: Array = []
	for id: int in who:
		var p: Object = w.people[id]
		if p.status == "dead" or p.role in ["officer", "detective"] or w.rng.randf() >= chance:
			continue
		if powers.state.roles.has(id):
			if not powers.state.away.has(id) and _changed_again(id, source, cause):
				changed.append(id)
			continue
		_wake(id, "accident", OriginMaker.choose(p, "accident", float(PowerParts.data().awaken.holding_power_pulls)), source, cause)
		changed.append(id)
	due = 0
	w.wake = 0
	return changed


## A second power beside the first, or a leap in strength.
func _changed_again(who: int, source: String, cause: int) -> bool:
	var rules: Dictionary = PowerParts.data().awaken
	var k := known._of(who)
	var place: int = w.map.place_of(w.people[who].pos)
	if k.is_empty() or w.rng.randf() < float(rules.again_new) and k.get("more", []).size() < KnownPowers.MOST - 1:
		var strength: int = w.rng.randi_range(int(rules.known_strength[0]), int(rules.known_strength[1]))
		var id: String = known.pick(powers.state.roles[who].choice, strength) if k.is_empty() else known.fits(who, strength)
		if id != "":
			var ev: int = w.event("second_power", [who], place, [cause, powers.state.roles[who].ev], {"source": source, "had": KnownPowers.each(k).map(func(p: Dictionary) -> String: return p.id),
					"known": id, "strength": strength, "uses": _uses(id, strength)})
			known.add(who, id, strength, source, ev)
			return true
	if k.is_empty() or k.strength >= 100:
		return false
	var before: int = k.strength
	var more: int = w.rng.randi_range(int(rules.again_stronger[0]), int(rules.again_stronger[1]))
	var ev: int = w.event("power_surge", [who], place, [cause, k.ev], {"source": source, "known": k.id, "from": before, "strength": mini(100, before + more), "uses": []})
	w.events[ev].d.uses = known.stronger(who, k.id, more)
	return true


func _uses(id: String, strength: int) -> Array:
	return known.uses_of(id, strength).map(func(u: Dictionary) -> String: return u.name)


## Asleep or in the middle of a fight.
func busy(p: Object) -> bool:
	return w.asleep(p) or p.act.get("k", "") == "fight"


## Living people whose power woke by itself. Accidents and serums are not counted.
func _living_holders() -> int:
	return powers.state.held.keys().filter(func(id: int) -> bool:
		return w.people[id].status != "dead" and (powers.state.known.get(id, {}).get("source", "") == "mutation" or powers.powers_of(id).any(func(i: int) -> bool: return powers.state.powers[i].source == "mutation"))).size()


## How many people in this city are out doing crime or stopping it: active_share of everyone in it (shoppers count),
## and never so few that a small town cannot have two sides with teams on them. All three numbers are in parts.json.
func cast_size(rules: Dictionary) -> int:
	var here: int = w.people.filter(func(p: Object) -> bool: return p.status != "dead").size()
	return maxi(int(rules.get("active_floor", 0)), roundi(here * float(rules.get("active_share", 0.0))))


## Room for the cast, and a few more for powers that wake later.
func _room_for(rules: Dictionary) -> int:
	var living: int = w.people.filter(func(p: Object) -> bool: return p.status != "dead").size()
	return maxi(int(rules.at_least), roundi(cast_size(rules) * float(rules.get("active_powered", 1.0))) + roundi(living / 40.0))


func _wake(who: int, push: String, decision: Dictionary, source: String, cause: int) -> void:
	var rules: Dictionary = PowerParts.data().awaken
	var p: Object = w.people[who]
	if w.rng.randf() < float(rules.known_share) and _wake_known(who, push, decision, source, cause):
		return
	var fixed := {"source": source if PowerParts.data().sources.has(source) else "lab_accident"}  # a hard hit is not a kind of origin
	if rules.suits.has(decision.choice):
		var cell: String = PowerParts.pick(w.rng, rules.suits[decision.choice])
		fixed.merge({"verb": cell.get_slice(".", 0), "target": cell.get_slice(".", 1)})
	var power := CityPowers.make_starter(w.rng, fixed)
	var ev: int = w.event("awakened", [who], w.map.place_of(p.pos), [cause], {"push": push, "choice": decision.choice,
			"scores": decision.scores, "verb": power.verb, "target": power.target})
	powers.give(who, power, ev)
	# Only a city whose fights can throw people has a use for super strength.
	if w.brawl.has_method("strength") and w.rng.randf() < float(rules.strong_share):
		var range_of: Array = rules.starting_strength
		powers.state.strong[who] = w.rng.randi_range(int(range_of[0]), int(range_of[1]))
		w.event("stronger", [who], w.map.place_of(p.pos), [ev], {"strength": powers.state.strong[who]})
	_take_role(who, decision.choice, ev)
	_mask(w.people[who], decision.choice, ev)


## Gives someone a power from above, at any strength. The city logs it as exactly that. Returns the event,
## or -1 if this power could do nothing here at this strength. known.uses_of() says what would work.
func gift(who: int, id: String, strength: int, choice := "protect") -> int:
	if known.uses_of(id, strength).is_empty():
		return -1
	var ev: int = w.event("gift", [who], w.map.place_of(w.people[who].pos), [], {"known": id, "strength": strength,
			"uses": known.uses_of(id, strength).map(func(u: Dictionary) -> String: return u.name)})
	known.give(who, id, strength, "gift", ev)
	_take_role(who, choice, ev)
	return ev


## A power from the catalog, if one of them suits what they want.
func _wake_known(who: int, push: String, decision: Dictionary, source: String, cause: int) -> bool:
	var range_of: Array = PowerParts.data().awaken.known_strength
	var strength: int = w.rng.randi_range(int(range_of[0]), int(range_of[1]))
	var id := known.pick(decision.choice, strength)
	if id == "":
		return false
	var ev: int = w.event("awakened", [who], w.map.place_of(w.people[who].pos), [cause], {"push": push, "choice": decision.choice, "scores": decision.scores,
			"known": id, "strength": strength, "uses": known.uses_of(id, strength).map(func(u: Dictionary) -> String: return u.name)})
	known.give(who, id, strength, source, ev)
	_and_more(who, strength, source, ev)
	_take_role(who, decision.choice, ev)
	_mask(w.people[who], decision.choice, ev)
	return true


## A rare few wake with two to four powers that belong together. Writes them into the awakening.
func _and_more(who: int, strength: int, source: String, ev: int) -> void:
	var rules: Dictionary = PowerParts.data().awaken
	if w.rng.randf() >= float(rules.set_share):
		return
	var more: Array = []
	for i in int(PowerParts.pick_weighted(w.rng, rules.set_sizes)) - 1:
		var strong := maxi(1, roundi(strength * w.rng.randf_range(0.5, 1.0)))
		var id := known.fits(who, strong)
		if id != "" and known.add(who, id, strong, source, ev):
			more.append({"known": id, "strength": strong, "uses": _uses(id, strong)})
	if not more.is_empty():
		w.events[ev].d.more = more


## Gives one more power from above to somebody who may already have some. The event, or -1 if it can do nothing here
## or they have four.
func gift_more(who: int, id: String, strength: int) -> int:
	var k := known._of(who)
	if k.is_empty():
		return gift(who, id, strength)
	if known.uses_of(id, strength).is_empty() or KnownPowers.each(k).any(func(p: Dictionary) -> bool: return p.id == id) or k.get("more", []).size() >= KnownPowers.MOST - 1:
		return -1
	var ev: int = w.event("gift", [who], w.map.place_of(w.people[who].pos), [], {"known": id, "strength": strength, "uses": _uses(id, strength), "beside": KnownPowers.each(k).map(func(p: Dictionary) -> String: return p.id)})
	known.add(who, id, strength, "gift", ev)
	return ev


func _take_role(who: int, choice: String, ev: int) -> void:
	powers.state.roles[who] = {"choice": choice, "ev": ev, "last": -REST, "schemed": false, "last_ev": -1, "uses": {}, "worked_on": {}, "shown": []}


# --- when they use it ---

func _consider(p: Object) -> void:
	var role: Dictionary = powers.state.roles.get(p.id, {})
	if role.is_empty() or role.choice == "carry_on" or p.status != "free" or w.asleep(p):
		return
	var rested: bool = not role.schemed or w.day() - int(role.get("schemed_day", 0)) >= 5      # the last job is spent
	if powers.powers_of(p.id).is_empty() and role.choice in ["profit", "rule"] and rested and p.plan < 0:
		_scheme(p, role)  # strength alone is enough to give them ideas
	for id: int in powers.powers_of(p.id):
		var pw: Dictionary = powers.state.powers[id]
		var cell: String = pw.verb + "." + pw.target
		var plan: Dictionary = w.plans[p.plan] if p.plan >= 0 else {}
		if cell == "heal.self":
			if p.injury > 25.0:
				_try(id, p, {}, [p.hurt_ev], role)
		elif not plan.is_empty():
			_help_own_crime(id, cell, p, plan, role)
		elif cell in ["break.memory", "change.memory"]:
			_cover_up(id, cell, p, role)
		elif role.choice == "protect":
			_help_others(id, cell, p, role)
		elif role.choice == "revenge" and cell == "break.people":
			_settle_scores(id, p, role)
		elif role.choice in ["profit", "rule"] and rested:
			_scheme(p, role)


## Greed or ambition with a power behind it starts an ordinary robbery plan. The city runs the rest.
func _scheme(p: Object, role: Dictionary) -> void:
	if role.schemed and w.day() - int(role.get("schemed_day", 0)) < 5:
		return
	if w.day() <= w.events[role.ev].t / w.DAY or w.day() < p.quiet_until or p.injury > 25.0 or p.role == "pawnbroker":
		return
	if p.plan >= 0:
		return
	role.schemed = true
	role.schemed_day = w.day()
	w.crime._make_plan(p, "greed" if w.life.shortfall(p) <= 0 else "debt", [role.ev], maxi(400, w.life.shortfall(p)), -1)


func _help_own_crime(id: int, cell: String, p: Object, plan: Dictionary, role: Dictionary) -> void:
	var why := [plan.crime_ev if plan.crime_ev >= 0 else plan.ev]
	var aim := {"place": plan.target}
	match cell:
		"control.people":
			if plan.step in ["case", "crew"] and plan.leader == p.id:
				var victim := turns.pick_victim(p, plan)
				if victim != -1:
					_try(id, p, {"person": victim}, why, role, true)
		"break.electricity":
			if plan.step == "act" and w.places[plan.target].alarm and not plan.alarm:
				_try(id, p, aim, why, role, true)
		"break.metal":
			# The lock simply gives way: no two minutes on the doorstep, and no crowbar noise if it opens before they start.
			if plan.step == "act" and plan.mode == "break-in" and plan.phase in ["enter", "force"] and _try(id, p, aim, why, role, true):
				plan.phase = "force"
				plan.next = w.tick + 1
		"copy.people":
			if plan.step == "act" and p.act.get("k", "") == "rob" and not role.get("masked", -1) == plan.id:
				var face := _nearest(p, func(o: Object) -> bool: return o.id not in plan.crew)
				if face != -1 and _try(id, p, {"person": face}, why, role, true):
					role.masked = plan.id
		"lull.people":
			# Somebody other than the staff is watching. Staff have to be awake to open the till.
			if plan.step == "act" and p.act.get("k", "") == "rob":
				var watching := _nearest(p, func(o: Object) -> bool: return o.id not in plan.crew and o.job != plan.target and w.can_see(o, p.pos) and powers.link.can_fall_asleep(o))
				if watching != -1:
					_try(id, p, {"person": watching}, why, role, true)
		"cloud.sky":
			if plan.step == "flee" and p.act.get("k", "") == "flee" and w.sky.kind in ["clear", "heat"]:
				_try(id, p, {}, why, role, true)
		"move.self":
			if plan.step == "flee" and p.act.get("k", "") == "flee" and w.map.place_of(p.pos) != p.home:
				_try(id, p, {"place": p.home}, why, role, true)
		"break.memory", "change.memory":
			_cover_up(id, cell, p, role)


## Look for someone who saw one of their crimes and has not told the police yet.
func _cover_up(id: int, cell: String, p: Object, role: Dictionary) -> void:
	for plan: Dictionary in w.plans:
		if plan.crime_ev < 0 or p.id not in plan.crew:
			continue
		var witness := _nearest(p, func(o: Object) -> bool:
			return o.id not in plan.crew and role.worked_on.get(o.id, -1) != w.day() and o.beliefs.any(func(b: Dictionary) -> bool:
				return b.crime == plan.id and b.get("of", -1) == p.id and b.who == p.id and not b.get("given", false)))
		if witness == -1:
			continue
		# An aura reaches everyone near the witness, so people already done today are left out of it.
		var done: Array = role.worked_on.keys().filter(func(o: int) -> bool: return role.worked_on[o] == w.day())
		var aim := {"person": witness, "ev": plan.crime_ev, "spare": done}
		if cell == "change.memory":
			aim.blame = _most_disliked(p, plan.crew + [witness])
		if _try(id, p, aim, [plan.crime_ev], role, true):
			for change: Dictionary in w.events[role.last_ev].d.changes:
				role.worked_on[change.person] = w.day()  # each witness at most once a day
		return


func _help_others(id: int, cell: String, p: Object, role: Dictionary) -> void:
	match cell:
		"heal.people":
			var hurt := _nearest(p, func(o: Object) -> bool: return o.injury > 30.0)
			if hurt != -1:
				_try(id, p, {"person": hurt}, [w.people[hurt].hurt_ev], role)
		"calm.people":
			var angry := _nearest(p, func(o: Object) -> bool: return o.grudges.any(func(g: Dictionary) -> bool: return not g.done and g.heat >= 0.6))
			if angry != -1:
				_try(id, p, {"person": angry}, [w.people[angry].grudges.filter(func(g: Dictionary) -> bool: return not g.done and g.heat >= 0.6)[0].ev], role)
		"break.people", "move.metal", "lull.people":
			for plan: Dictionary in w.plans:
				if plan.step != "act" or plan.crime_ev < 0 or not w.can_see(p, w.people[plan.leader].pos):
					continue
				if cell in ["break.people", "lull.people"]:
					_try(id, p, {"person": plan.leader}, [plan.crime_ev], role, true)
				elif plan.tool >= 0:
					_try(id, p, {"item": plan.tool}, [plan.crime_ev], role, true)
		"sense.memory", "copy.memory":
			for c: Dictionary in w.cases:
				if not c.open:
					continue
				var crime: int = w.plans[c.crime].crime_ev
				var mind := _nearest(p, func(o: Object) -> bool: return o.beliefs.any(func(b: Dictionary) -> bool:
					return b.crime == c.crime and b.who >= 0 and b.who != p.id))
				if mind != -1 and not p.beliefs.any(func(b: Dictionary) -> bool: return b.crime == c.crime and b.who >= 0):
					_try(id, p, {"person": mind, "ev": crime}, [crime], role, true)
					return


func _settle_scores(id: int, p: Object, role: Dictionary) -> void:
	for g: Dictionary in p.grudges:
		if g.done or g.who < 0 or g.heat < 0.5 or w.people[g.who].status != "free":
			continue
		if _try(id, p, {"person": g.who}, [g.ev], role):
			g.done = true
			return


## Uses the power if it can. Errands with no crime under way wait three days between tries.
func _try(id: int, p: Object, aim: Dictionary, causes: Array, role: Dictionary, urgent := false) -> bool:
	if not urgent and w.tick - role.last < REST:
		return false
	if urgent and w.tick - role.last < w.MIN:
		return false
	var why := causes.filter(func(c: int) -> bool: return c >= 0)
	var about: int = why[0] if not why.is_empty() else role.ev
	if role.uses.get(about, 0) >= MAX_PER_CAUSE:
		return false
	var ev := powers.use(id, p.id, aim, why)
	if ev == -1:
		return false
	role.uses[about] = role.uses.get(about, 0) + 1
	role.last = w.tick
	role.last_ev = ev
	role.shown.append(ev)
	return not w.events[ev].d.changes.is_empty()


func _nearest(p: Object, fits: Callable) -> int:
	var best := -1
	var gap := 1 << 30
	for o: Object in w.people:
		var d: int = (o.pos - p.pos).length_squared()
		if o.id != p.id and o.status != "dead" and d < gap and d < 400 and fits.call(o) and w.map.between(p.pos, o.pos).x == 0:
			gap = d
			best = o.id
	return best


func _most_disliked(p: Object, not_these: Array) -> int:
	var best := -1
	var low := 1e9
	for o: Object in w.people:
		var warmth: float = p.rel.get(o.id, 0.0)
		if o.id != p.id and o.status != "dead" and o.id not in not_these and warmth < low:
			low = warmth
			best = o.id
	return best
