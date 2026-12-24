class_name LabCrates
extends RefCounted
## Where freak accidents and serums come from. A lab crate from out of town sits in a shop for a few days.
## A robbery or a fight there can break it open over everyone present, or a thief can take a vial from it.
## So every power gained this way leads back to a delivery and to whatever people did around it.

var habits: PowerHabits
var w: Object
var state: Dictionary  # {next, crates: [{item, place, ev, until, open}], vials: [{item, ev}]}


func _init(power_habits: PowerHabits) -> void:
	habits = power_habits
	w = habits.w
	state = habits.powers.state.lab


## Numbers and lists to tune, from data/parts.json.
func _rules() -> Dictionary:
	return PowerParts.data().lab


func step() -> void:
	state = habits.powers.state.lab
	if state.next < 0:
		_plan_next(0.0)
	if w.tick >= state.next:
		_deliver()
	for crate: Dictionary in state.crates:
		if not crate.open and w.tick >= crate.until:
			crate.open = true
			w.items[crate.item].kind = "expired crate"
			w.event("crate_collected", [_someone_at(crate.place)], crate.place, [crate.ev], {})
	for vial: Dictionary in state.vials.duplicate():
		_use_vial(vial)


## The next tick this needs, for PowerHabits.due.
func due() -> int:
	var soonest: int = state.next if state.next >= 0 else w.tick + 1
	for crate: Dictionary in state.crates:
		if not crate.open:
			soonest = mini(soonest, crate.until)
	return soonest


func has_vials() -> bool:
	return not state.vials.is_empty()


## Looks at one thing that just happened in the city.
func notice(e: Dictionary) -> void:
	if e.kind == "fight" and e.causes.any(func(c: int) -> bool: return w.events[c].kind == "fight_start"):
		return  # the start of this fight already had its chance
	for crate: Dictionary in state.crates:
		if crate.open or crate.place != e.place or not w.events[crate.ev].t < e.t:
			continue
		if w.rng.randf() < float(_rules().breaks.get(e.kind, 0.0)):
			_burst(crate, e)
		elif e.kind == "loot" and w.people[e.who[0]].greed > 0.35:
			_steal(crate, e)


func _plan_next(least_days: float) -> void:
	var days: Array = _rules().days_between
	var at: int = w.tick + int(maxf(least_days, w.rng.randf_range(days[0], days[1])) * w.DAY)
	var day_start: int = at - at % w.DAY
	state.next = day_start + w.rng.randi_range(9 * 60, 15 * 60) * w.MIN


func _deliver() -> void:
	_plan_next(1.0)
	var taken: Array = state.crates.filter(func(c: Dictionary) -> bool: return not c.open).map(func(c: Dictionary) -> int: return c.place)
	var shops: Array = w.places.filter(func(l: Object) -> bool:
		return l.kind in _rules().places and l.id not in taken and w.is_open(l.id) and not w.staff_in(l.id).is_empty())
	if shops.is_empty():
		return
	var shop: Object = PowerParts.pick(w.rng, shops)
	var item: Dictionary = w.new_item("lab crate", ["o", 0], -1, shop.id)
	var ev: int = w.event("crate", [w.staff_in(shop.id)[0]], shop.id, [], {})
	item.history.append(ev)
	var stay: Array = _rules().days_kept
	state.crates.append({"item": item.id, "place": shop.id, "ev": ev, "open": false,
			"until": w.tick + w.rng.randi_range(stay[0], stay[1]) * w.DAY})


func _someone_at(place: int) -> int:
	var staff: Array = w.staff_in(place)
	if not staff.is_empty():
		return staff[0]
	for p: Object in w.people:
		if p.job == place:
			return p.id
	return 0


## The crate breaks. Everyone who was in the building breathes it in: some change, the rest get sick.
func _burst(crate: Dictionary, e: Dictionary) -> void:
	var near: Array = []
	for p: Object in w.people:
		if p.status != "dead" and w.was_at(p, e.t) == crate.place:
			near.append(p.id)
	if near.is_empty():
		return
	crate.open = true
	w.items[crate.item].kind = "broken crate"
	var ev: int = w.event("lab_accident", near, crate.place, [e.id, crate.ev], {"by": e.kind})
	w.events[ev].seen = near.duplicate()
	w.items[crate.item].history.append(ev)
	var changed: Array = habits.expose(near, "lab_accident", ev, float(_rules().accident_chance))
	for id: int in near:
		if id not in changed:
			_sicken(id, ev)


## Never enough on its own to put someone down.
func _sicken(id: int, ev: int) -> void:
	var p: Object = w.people[id]
	w.settle(p)
	if p.injury < 55.0:
		p.injury = minf(55.0, p.injury + w.rng.randf_range(12.0, 30.0))
		p.hurt_ev = ev


func _steal(crate: Dictionary, e: Dictionary) -> void:
	crate.open = true
	w.items[crate.item].kind = "opened crate"
	var thief: int = e.who[0]
	var vial: Dictionary = w.new_item("vial", ["o", 0], thief, -1)
	var ev: int = w.event("took_vial", [thief], crate.place, [e.id, crate.ev], {})
	vial.history.append(ev)
	state.vials.append({"item": vial.id, "ev": ev, "bought": false})


## Whoever holds a vial swallows it if they dare. If not, they sell it to someone with a reason.
func _use_vial(vial: Dictionary) -> void:
	var item: Dictionary = w.items[vial.item]
	if item.holder < 0:
		state.vials.erase(vial)  # it was left somewhere, and nobody knows what it is
		return
	var p: Object = w.people[item.holder]
	if p.status == "dead":
		state.vials.erase(vial)
		return
	if p.status != "free" or p.plan >= 0 or habits.busy(p) or w.tick - w.events[vial.ev].t < w.HOUR:
		return
	if vial.bought or p.nerve > float(_rules().nerve_to_swallow):
		_swallow(p, vial)
		return
	for q: Object in w.people:
		if q.id == p.id or q.status != "free" or habits.busy(q) or q.role in ["officer", "detective"] or q.cash < 60 \
				or p.rel.get(q.id, 0.0) < 0.0 or not w.reached(p, q):
			continue
		var reason := _reason(q)
		if reason >= 0:
			var paid: int = w.pay(["p", q.id], ["p", p.id], mini(200, q.cash / 2))
			vial.ev = w.event("sold_vial", [p.id, q.id], w.map.place_of(p.pos), [vial.ev, reason], {"amt": paid})
			vial.bought = true
			w.give(item, q.id, -1, vial.ev)
			return


## Someone with a score to settle, or money trouble, listens to an offer like this.
func _reason(q: Object) -> int:
	for g: Dictionary in q.grudges:
		if not g.done and g.heat > 0.5:
			return g.ev
	for d: Dictionary in w.life.open_debts(q):
		if d.kind != "rent" and d.ev >= 0:
			return d.ev
	return -1


func _swallow(p: Object, vial: Dictionary) -> void:
	state.vials.erase(vial)
	w.items[vial.item].kind = "empty vial"
	var ev: int = w.event("took_serum", [p.id], w.map.place_of(p.pos), [vial.ev], {})
	w.items[vial.item].history.append(ev)
	if habits.expose([p.id], "serum", ev, float(_rules().serum_chance)).is_empty():
		_sicken(p.id, ev)
