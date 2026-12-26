class_name CityLink
extends RefCounted
## Everything the powers module needs from the city, in one place.
## The simulation's owner extends this class and fills in the functions marked TODO in errors.
## The module reads and writes only the fields listed in city-sim/DATA_SHAPES.md.

var world: Object


func _init(the_world: Object = null) -> void:
	world = the_world


## Current tick. One tick is 5 seconds.
func now() -> int:
	return _missing("now")


## Records an event and returns its id. The city works out who saw it, using visible and loud
## (both 0 to 1) with its own walls, windows and distance.
func log_event(_kind: String, _who: Array, _place: int, _causes: Array, _facts: Dictionary, _visible: float, _loud: float) -> int:
	return _missing("log_event")


## Ids of people who saw or heard an event.
func seen_by(event_id: int) -> Array:
	return world.events[event_id].seen


## Place id for a tile, or -1 outdoors.
func place_at(_tile: Vector2i) -> int:
	return _missing("place_at")


## True if nothing but windows and open doors stands between two tiles.
func can_see(_from: Vector2i, _to: Vector2i) -> bool:
	return _missing("can_see")


## A free tile a person may stand on inside a place.
func arrival_tile(_place: int) -> Vector2i:
	_missing("arrival_tile")
	return Vector2i.ZERO


## Bring hunger, energy and healing up to now before they are read. Optional.
func settle(_person: Object) -> void:
	pass


## What someone is wearing now.
func coat_of(person: Object) -> String:
	return person.coat


## Someone was hurt by a power. Remember who did it, if they could tell.
func struck(person: Object, _by: Object, event_id: int) -> void:
	if "hurt_ev" in person:
		person.hurt_ev = event_id


## Stand a person inside a place at once.
func put_at(person: Object, place: int) -> void:
	person.pos = arrival_tile(place)
	person.path = []


## An item was pulled out of someone's hands. Drop it from any plan that counted on it.
func lost_item(_from: int, _item: int) -> void:
	pass


func _missing(what: String) -> int:
	push_error("CityLink.%s is not connected to the city yet" % what)
	return -1


## Whether this person could nod off where they are now.
func can_fall_asleep(_person: Object) -> bool:
	return false


## Put them to sleep for this many ticks. Only called when can_fall_asleep() said yes.
func fell_asleep(_person: Object, _ticks: int, _event_id: int) -> void:
	_missing("fell_asleep")
