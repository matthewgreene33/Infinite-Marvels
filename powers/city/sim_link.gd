class_name SimLink
extends CityLink
## Connects powers to city-sim/sim/world.gd, stage 2.


func now() -> int:
	return world.tick


func log_event(kind: String, who: Array, place: int, causes: Array, facts: Dictionary, visible: float, loud: float) -> int:
	var id: int = world.event(kind, who, place, causes, facts)
	var user: Object = world.people[who[0]]
	var seen: Array = world.who_sees(user.pos) if visible >= 0.5 else []
	for other: Object in world.people:
		# A glowing power can be seen at night from as far as anything else by day.
		var glow_seen: bool = visible > 0.9 and not world.asleep(other) and (other.pos - user.pos).length_squared() <= 400 \
				and world.map.between(other.pos, user.pos).x == 0
		if glow_seen and other.id not in seen:
			seen.append(other.id)
	for other: int in world.who_hears(user.pos, int(loud * 25.0)):
		if other not in seen:
			seen.append(other)
	seen.erase(user.id)
	world.events[id].seen = seen
	world.wake = 0
	return id


func place_at(tile: Vector2i) -> int:
	return world.map.place_of(tile)


func can_see(from: Vector2i, to: Vector2i) -> bool:
	return world.map.between(from, to).x == 0


func arrival_tile(place: int) -> Vector2i:
	return world.places[place].safe


func settle(person: Object) -> void:
	world.settle(person)


func coat_of(person: Object) -> String:
	return world.coat_of(person)


func put_at(person: Object, place: int) -> void:
	person.pos = arrival_tile(place)
	person.path = []
	person.next = world.tick + 1
	person.trail.append([world.tick, place])


func struck(person: Object, by: Object, event_id: int) -> void:
	person.hurt_ev = event_id
	if not by.hidden and can_see(person.pos, by.pos):
		person.rel[by.id] = person.rel.get(by.id, 0.0) - 45.0
		person.grudges.append({"who": by.id, "place": -1, "ev": event_id, "heat": 0.3 + 0.6 * person.temper, "done": false})
	for plan: Dictionary in world.plans:
		if plan.step == "act" and person.id in plan.crew and person.injury >= 60.0 and person.id not in plan.down:
			plan.down.append(person.id)
			if person.id == plan.leader:
				plan.end_ev = event_id
				world.crime._run(plan)


## Someone who could nod off where they are. Not in the middle of a fight, a chase or a journey, and never the police.
func can_fall_asleep(person: Object) -> bool:
	if person.status != "free" or not person.path.is_empty() or person.role in ["officer", "detective"]:
		return false
	return person.act.get("k", "") in ["work", "home", "drink", "dine", "shop", "browse", "eat", "rest"] or _robbing(person) >= 0 and _knows_out_cold()


func fell_asleep(person: Object, ticks: int, event_id: int) -> void:
	var id := _robbing(person)
	if id < 0:
		person.act = {"k": "sleep", "dur": ticks, "speed": 3}
	else:
		var plan: Dictionary = world.plans[id]
		plan.down.append(person.id)
		plan.end_ev = event_id
		world.crime._run(plan)
		# Asleep on the floor: the robbery is over like for anyone who goes down, but they see and hear nothing.
		person.act = {"k": "down", "dur": 1, "asleep": true}
	person.next = world.tick + ticks
	# A power's sleep goes on for as long as it was said to. Noise does not end it.
	world.powers.state.stuck[person.id] = {"kind": "sleep", "until": world.tick + ticks, "by": world.events[event_id].who[0], "ev": event_id, "hard": 1000.0}


## Whether this city treats someone lying asleep where they fell as asleep. Without that, robbers cannot be put to
## sleep, because they would go on seeing and hearing. See city/HOW_TO_CONNECT.md.
func _knows_out_cold() -> bool:
	var nobody: Object = load("res://sim/person.gd").new()
	nobody.act = {"k": "down", "asleep": true}
	return world.asleep(nobody)


## The robbery this person leads and is in the middle of, or -1. Without its leader it is over.
func _robbing(person: Object) -> int:
	for plan: Dictionary in world.plans:
		if plan.step == "act" and plan.leader == person.id and person.act.get("k", "") == "rob" and person.id not in plan.down:
			return plan.id
	return -1


func lost_item(_from: int, item: int) -> void:
	for plan: Dictionary in world.plans:
		if plan.step not in ["done", "dropped"] and plan.get("tool", -1) == item:
			plan.tool = -1
