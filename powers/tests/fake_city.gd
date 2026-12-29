class_name FakeCity
extends CityLink
## Four people and three places with the city's own field names, for testing the module alone.


class Person:
	var id := 0
	var name := ""
	var pro := 2
	var honesty := 0.5
	var nerve := 0.5
	var greed := 0.5
	var temper := 0.5
	var loyalty := 0.5
	var sharp := 0.5
	var height := "average"
	var build := "slim"
	var coat := "grey"
	var cash := 40
	var energy := 100.0
	var injury := 0.0
	var grudges: Array = []
	var rel := {}
	var beliefs: Array = []
	var status := "free"
	var pos := Vector2i.ZERO
	var path: Array = []


class Place:
	var id := 0
	var name := ""
	var alarm := true
	var forced := false
	var front := Vector2i.ZERO


class World:
	var people: Array = []
	var places: Array = []
	var items: Array = []
	var events: Array = []
	var tick := 0
	var rng := RandomNumberGenerator.new()


func _init() -> void:
	super(World.new())
	world.rng.seed = 1
	for spec: Array in [["bank", Vector2i(0, 0)], ["bar", Vector2i(12, 0)], ["clinic", Vector2i(60, 0)]]:
		var pl := Place.new()
		pl.id = world.places.size()
		pl.name = "the " + spec[0]
		pl.front = spec[1]
		world.places.append(pl)
	for spec: Array in [["Ada", Vector2i(0, 0)], ["Ben", Vector2i(1, 0)], ["Cy", Vector2i(2, 0)], ["Dot", Vector2i(12, 0)]]:
		var p := Person.new()
		p.id = world.people.size()
		p.name = spec[0]
		p.pos = spec[1]
		world.people.append(p)
	world.people[1].injury = 50.0
	world.people[1].coat = "red"
	world.items.append({"id": 0, "kind": "gun", "holder": 1, "place": -1, "owner": ["p", 1], "cash": 0, "history": []})
	var robbery := log_event("robbery", [3], 0, [], {}, 1.0, 1.0)
	for id: int in [1, 2]:
		world.people[id].beliefs.append({"ev": robbery, "crime": "robbery", "who": 3, "looks": {}, "sure": 0.9, "source": "saw", "near": true})


func now() -> int:
	return world.tick


func log_event(kind: String, who: Array, place: int, causes: Array, facts: Dictionary, _visible: float, _loud: float) -> int:
	var seen: Array = world.people.filter(func(o: Person) -> bool: return o.id not in who and absi(o.pos.x) <= 8).map(func(o: Person) -> int: return o.id)
	world.events.append({"id": world.events.size(), "t": world.tick, "kind": kind, "who": who, "place": place, "causes": causes, "seen": seen, "d": facts})
	return world.events.size() - 1


func place_at(tile: Vector2i) -> int:
	for pl: Place in world.places:
		if absi(pl.front.x - tile.x) <= 3:
			return pl.id
	return -1


func can_see(_from: Vector2i, _to: Vector2i) -> bool:
	return true


func arrival_tile(place: int) -> Vector2i:
	return world.places[place].front


## What a detective or a thief would find, read only from city fields.
func facts() -> Dictionary:
	return {
		"mind": world.people.map(func(p: Person) -> float: return p.honesty),
		"where": world.people.map(func(p: Person) -> Vector2i: return p.pos),
		"hurt": world.people.map(func(p: Person) -> float: return p.injury),
		"look": world.people.map(func(p: Person) -> String: return p.height + p.build + p.coat),
		"blame": world.people.map(func(p: Person) -> Array: return p.beliefs.map(
				func(b: Dictionary) -> Array: return [b.ev, b.who, snappedf(b.sure, 0.1)])),
		"holders": world.items.map(func(i: Dictionary) -> int: return i.holder),
		"open": world.places.map(func(p: Place) -> bool: return p.forced),
		"alarm": world.places.map(func(p: Place) -> bool: return p.alarm),
	}
