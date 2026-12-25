class_name SideTurns
extends RefCounted
## How a hero ends up a villain, or a villain a hero. There are two ways, and neither is a dice roll.
##
## A change of heart: things that really happened to someone add up. It takes at least two different kinds of
## blow within a season, and enough of them for that person's honesty. "Why" leads back to every one.
##
## Mind control: someone with that power touches them. Their honesty is borrowed, so the city's own robbery
## planning finds a willing partner. It ends when time runs out, when the controller is dead or locked up,
## when they take a hard knock, or when people who love them keep noticing. Then they know what they did.

const DARK := ["profit", "rule"]
const KINDS := ["turned", "acts_wrong", "came_to"]

var habits: PowerHabits
var w: Object


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	w = habits.w


func _rules() -> Dictionary:
	return PowerParts.data().turns


func _state() -> Dictionary:
	return habits.powers.state.turns


# --- what happened to people ---

## Called once for every new city event.
func notice(e: Dictionary) -> void:
	if e.kind == "power":
		for change: Dictionary in e.d.changes:
			if change.has("held"):
				_state().holds[change.person].ev = e.id
				habits.deep.leaves_body(w.people[e.who[0]], w.people[change.person], e.id)
			elif e.d.verb == "heal" and e.who[0] != change.person:
				_feel(change.person, "healed", e.id)
		if not e.d.harmed.is_empty():
			_feel(e.who[0], "hurt_bystander", e.id)
		return
	match e.kind:
		"death":
			var dead: Object = w.people[e.who[0]]
			for p: Object in w.people:
				if w.death.close(p, dead):
					_feel(p.id, "grief", e.id)
			if e.who.size() > 1:
				_feel(e.who[1], "killed", e.id)
		"let_go":
			if not e.d.guilty:
				_feel(e.who[1], "wrongly_accused", e.id)
		"cut_out", "shortchanged":
			_feel(e.who[1], "betrayed", e.id)
		"fight":
			if e.d.loser >= 0 and e.d.over in ["stop", "visit", "robbery"]:
				_feel(e.d.loser, "beaten", e.id)
		_:
			if _rules().events.has(e.kind):
				_feel(e.who[0], _rules().events[e.kind], e.id)


## Only people who already stand somewhere can change sides: a power and a purpose, or a mask.
func _feel(who: int, what: String, ev: int) -> void:
	if side_of(who) == "" or _state().holds.has(who):
		return
	var weight: float = _rules()["to_dark" if side_of(who) == "good" else "to_good"].get(what, 0.0)
	if weight <= 0.0:
		return
	var list: Array = _state().strain.get(who, []).filter(func(s: Dictionary) -> bool:
		return w.tick - s.t < int(_rules().season_days) * w.DAY and (s.what != what or what == "grief"))
	list.append({"ev": ev, "what": what, "weight": weight, "t": w.tick})
	_state().strain[who] = list


## "good", "dark" or "" for everyone who never picked a side.
func side_of(who: int) -> String:
	var role: Dictionary = habits.powers.state.roles.get(who, {})
	if not role.is_empty():
		return "good" if role.choice == "protect" else ("dark" if role.choice in DARK else "")
	var p: Object = w.people[who]
	return "good" if p.persona >= 0 and w.personas[p.persona].active else ""


# --- a change of heart ---

func _maybe_turn(who: int, list: Array) -> void:
	var p: Object = w.people[who]
	if p.status != "free" or p.plan >= 0:
		return
	var kinds := {}
	var total := 0.0
	for s: Dictionary in list:
		kinds[s.what] = true
		total += s.weight
	var good := side_of(who) == "good"
	# An honest hero bends less, and so does a crook who never cared.
	var firm: float = p.honesty if good else 1.0 - p.honesty
	if kinds.size() < 2 or total < float(_rules().needs) + float(_rules().firmness) * firm:
		return
	_turn(p, good, list)


func _turn(p: Object, was_good: bool, list: Array) -> void:
	var roles: Dictionary = habits.powers.state.roles
	var choice := "protect"
	if was_good:
		choice = "rule" if p.sharp + p.nerve > p.greed + 0.5 else "profit"
	var ev: int = w.event("turned", [p.id], w.map.place_of(p.pos), list.map(func(s: Dictionary) -> int: return s.ev),
			{"to": "dark" if was_good else "good", "choice": choice, "reasons": list.map(func(s: Dictionary) -> String: return s.what)})
	# The city reads these two traits for every choice about money and crime.
	var shift := float(_rules().trait_shift) * (-1.0 if was_good else 1.0)
	p.honesty = clampf(p.honesty + shift, 0.02, 0.98)
	p.greed = clampf(p.greed - shift, 0.02, 0.98)
	_state().strain.erase(p.id)
	if roles.has(p.id):
		roles[p.id].merge({"choice": choice, "schemed": false, "ev": ev}, true)
	if p.persona >= 0 and was_good:
		w.personas[p.persona].active = false
		if not roles.has(p.id):
			w.crime._make_plan(p, "greed" if w.life.shortfall(p) <= 0 else "debt", [ev], maxi(400, w.life.shortfall(p)), -1)
	_leave_team(p.id)


func _leave_team(who: int) -> void:
	var teams: Array = habits.powers.state.teams
	for team: Dictionary in teams.duplicate():
		if who not in team.members:
			continue
		team.members.erase(who)
		for other: int in team.members:
			w.people[other].rel[who] = minf(w.people[other].rel.get(who, 0.0), -25.0)
		if team.members.size() < 2:
			teams.erase(team)


# --- mind control ---

func step() -> void:
	for who: int in _state().strain.keys():
		_maybe_turn(who, _state().strain[who])  # someone in a cell or in the middle of a plan turns later
	for who: int in _state().holds.keys():
		_check_hold(who, _state().holds[who])


## Someone a controller with a robbery in mind could use: the best is a hero, whose powers come too.
func pick_victim(p: Object, plan: Dictionary) -> int:
	var best := -1
	var top := -1.0
	for q: Object in w.people:
		if q.id == p.id or q.status != "free" or q.plan >= 0 or q.role in ["officer", "detective", "pawnbroker"] or q.job == plan.target \
				or q.injury >= 25.0 or _state().holds.has(q.id) or (q.pos - p.pos).length_squared() > 324 or q.id in plan.asked:
			continue
		var worth: float = (2.0 if side_of(q.id) == "good" else 0.0) + q.nerve
		if worth > top:
			top = worth
			best = q.id
	return best


func _check_hold(who: int, hold: Dictionary) -> void:
	var p: Object = w.people[who]
	var by: Object = w.people[hold.by]
	if p.status == "dead":
		_state().holds.erase(who)
		return
	if hold.ev < 0 or habits.busy(p):
		return
	var plan: Dictionary = w.plans[p.plan] if p.plan >= 0 else {}
	if not plan.is_empty() and plan.step in ["act", "flee"]:
		return
	if by.status != "free":
		_come_to(p, hold, "controller", [by.arrest_ev if by.status != "dead" else by.died_ev])
	elif p.injury - hold.injury >= float(_rules().knock):
		_come_to(p, hold, "knock", [p.hurt_ev])
	elif hold.signs.size() >= int(_rules().signs_needed):
		_come_to(p, hold, "loved", hold.signs.duplicate())
	elif w.tick >= hold.until:
		_come_to(p, hold, "time", [])
	else:
		_be_noticed(p, hold)


## Someone who knows them well, and is awake beside them, can tell that something is off. Once a day each.
func _be_noticed(p: Object, hold: Dictionary) -> void:
	for q: Object in w.people:
		if q.id == p.id or q.id == hold.by or q.status != "free" or habits.busy(q) or q.rel.get(p.id, 0.0) < 40.0 or not w.reached(p, q):
			continue
		if hold.asked.get(q.id, -1) == w.day():
			continue
		hold.asked[q.id] = w.day()
		if w.rng.randf() < 0.15 + 0.5 * q.sharp:
			hold.signs.append(w.event("acts_wrong", [q.id, p.id], w.map.place_of(p.pos), [hold.ev], {}))
			return


func _come_to(p: Object, hold: Dictionary, how: String, because: Array) -> void:
	_state().holds.erase(p.id)
	for key: String in hold.was:
		p.set(key, hold.was[key])
	var roles: Dictionary = habits.powers.state.roles
	if hold.choice != "" and roles.has(p.id):
		roles[p.id].choice = hold.choice
	var did: Array = w.plans.filter(func(plan: Dictionary) -> bool: return p.id in plan.crew and plan.crime_ev > hold.ev)
	var ev: int = w.event("came_to", [p.id, hold.by], w.map.place_of(p.pos), [hold.ev] + because + did.map(func(plan: Dictionary) -> int: return plan.crime_ev),
			{"how": how, "did": did.size()})
	p.rel[hold.by] = -80.0
	p.grudges.append({"who": hold.by, "place": -1, "ev": ev, "heat": 0.9, "day": w.day(), "done": false})
	# A robbery that has not happened yet loses a member.
	if p.plan >= 0 and w.plans[p.plan].leader != p.id and w.plans[p.plan].step not in ["act", "flee", "done"]:
		w.plans[p.plan].crew.erase(p.id)
		p.plan = -1
		w.stop(p)
	# For one that has, they know exactly who was behind it. The city decides whether they tell the police.
	for plan: Dictionary in did:
		if hold.by in plan.crew:
			p.beliefs.append({"ev": plan.crime_ev, "crime": plan.id, "of": hold.by, "who": hold.by, "sure": 1.0, "source": "saw", "near": 0,
					"looks": {}, "rec_ev": ev, "wants_tip": p.honesty > 0.45})
	if not did.is_empty():
		_feel(p.id, "used", ev)


# --- telling it ---

const REASONS := {"grief": "a death", "killed": "a killing", "wrongly_accused": "being accused of something they did not do", "betrayed": "being cheated",
		"beaten": "a beating", "used": "being used", "healed": "being healed", "hurt_bystander": "hurting someone who was only standing there",
		"lost_job": "losing a job", "refused_money": "being turned away for money", "jailed": "a cell", "helped": "a friend's help"}


static func tell(e: Dictionary, name: String, other: String) -> String:
	match e.kind:
		"turned":
			var why: Array = []
			for reason: String in e.d.reasons:
				if REASONS[reason] not in why:
					why.append(REASONS[reason])
			var list: String = ", ".join(why.slice(0, -1)) + " and " + why[-1]
			return "After %s, %s %s." % [list, name, "stops protecting people" if e.d.to == "dark" else "wants to put things right"]
		"acts_wrong":
			return "%s can tell that something is wrong with %s." % [name, other]
	var how: String = {"time": "%s's hold on %s wears off." % [other, name], "knock": "The knock breaks %s's hold on %s." % [other, name],
			"controller": "With %s gone, the hold on %s breaks." % [other, name], "loved": "People who love %s get through, and %s's hold breaks." % [name, other]}[e.d.how]
	return how + (" %s remembers what %s made them do." % [name, other] if e.d.did > 0 else "")
