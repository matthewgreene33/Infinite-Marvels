class_name PowerTeams
extends RefCounted
## Two people with powers who want the same thing, and who know what the other can do, team up when they
## meet. They know if they were in the same accident, or if one saw the other use a power.
## Heroes share what they know and come when a teammate faces a robbery. Crooks end up
## trusting each other enough that the city's own robbery planning picks them as partners.

const SIDE := {"protect": "heroes", "profit": "crooks", "rule": "crooks"}

var habits: PowerHabits
var w: Object


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	w = habits.w


func step() -> void:
	var roles: Dictionary = habits.powers.state.roles
	var ready: Array = roles.keys().filter(func(id: int) -> bool:
		return SIDE.has(roles[id].choice) and w.people[id].status == "free" and not habits.busy(w.people[id]))
	if w.crime.live:
		_answer_calls()
		return  # nobody talks about joining up in the middle of a robbery
	for i in ready.size():
		for j in range(i + 1, ready.size()):
			_meet(ready[i], ready[j])


## The team someone is in, or an empty dictionary.
func team_of(id: int) -> Dictionary:
	for team: Dictionary in habits.powers.state.teams:
		if id in team.members:
			return team
	return {}


func _meet(a: int, b: int) -> void:
	var roles: Dictionary = habits.powers.state.roles
	var side: String = SIDE[roles[a].choice]
	var mine := team_of(a)
	var theirs := team_of(b)
	if side != SIDE[roles[b].choice] or (not mine.is_empty() and not theirs.is_empty()):
		return
	var p: Object = w.people[a]
	var q: Object = w.people[b]
	if p.plan >= 0 or q.plan >= 0 or p.hidden or q.hidden or not w.reached(p, q):
		return
	if p.rel.get(b, 0.0) < -20.0 or q.rel.get(a, 0.0) < -20.0:
		return
	var known := _how_they_know(a, b)
	if known.is_empty() or w.tick - maxi(w.events[roles[a].ev].t, w.events[roles[b].ev].t) < w.HOUR:
		return
	var team := mine if not mine.is_empty() else theirs
	var joining: int = b if not mine.is_empty() else a
	var others: Array = [a, b] if team.is_empty() else team.members.duplicate()
	var why: Array = known + [roles[a].ev, roles[b].ev]
	if team.is_empty():
		team = {"side": side, "members": [a, b], "ev": -1}
		habits.powers.state.teams.append(team)
	else:
		team.members.append(joining)
		why.append(team.ev)
	team.ev = w.event("teamed_up", [a, b], w.map.place_of(p.pos), why, {"side": side, "size": team.members.size(), "shared": w.events[known[0]].kind != "power"})
	for x: int in team.members:
		for y: int in team.members:
			if x != y and (others.size() == 2 or x == joining or y == joining):
				w.people[x].rel[y] = maxf(w.people[x].rel.get(y, 0.0), 65.0)
	if side == "heroes":
		_compare_notes(p, q)
		_compare_notes(q, p)


## The event that lets them know about each other, or nothing.
func _how_they_know(a: int, b: int) -> Array:
	var roles: Dictionary = habits.powers.state.roles
	for pair: Array in [[a, b], [b, a]]:
		for cause: int in w.events[roles[pair[0]].ev].causes:
			if w.events[cause].kind == "lab_accident" and pair[1] in w.events[cause].who:
				return [cause]
		for ev: int in roles[pair[0]].shown:
			if pair[1] in w.events[ev].seen:
				return [ev]
	return []


## Passes on every name they have for a robbery, through the city's own talk.
func _compare_notes(p: Object, q: Object) -> void:
	for b: Dictionary in p.beliefs.duplicate():
		if b.crime >= 0 and b.who >= 0 and b.who != q.id and b.sure >= 0.35:
			w.talk._tell(p, q, b, w.map.place_of(p.pos))


## A hero who can see a robbery calls the rest of the team. They drop what they are doing and run there.
func _answer_calls() -> void:
	for team: Dictionary in habits.powers.state.teams:
		if team.side != "heroes":
			continue
		for plan: Dictionary in w.plans:
			if plan.step != "act" or plan.crime_ev < 0 or plan.crime_ev == team.get("last_call", -1):
				continue
			for id: int in team.members:
				var p: Object = w.people[id]
				if p.status == "free" and id not in plan.crew and w.can_see(p, w.people[plan.leader].pos):
					_call_team(team, p, plan)
					break


func _call_team(team: Dictionary, caller: Object, plan: Dictionary) -> void:
	team.last_call = plan.crime_ev
	for id: int in team.members:
		var p: Object = w.people[id]
		if id == caller.id or id in plan.crew or p.status != "free" or habits.busy(p) or p.plan >= 0 or p.injury > 40.0 or w.map.place_of(p.pos) == plan.target:
			continue
		w.event("answers_call", [id, caller.id], w.map.place_of(p.pos), [plan.crime_ev, team.ev], {"target": plan.target})
		w.stop(p)
		w.go(p, "backup", w.places[plan.target].front, 3 * w.MIN, {}, 5)
