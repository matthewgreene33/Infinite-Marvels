extends SceneTree
## Every effect that city/fight_tricks.gd carries out is used in real fights in the real city, and has to leave its mark there.
## godot --headless --path . -s powers/tests/check_tricks.gd -- FIRST LAST [tell] [EFFECT ...]

const TRIES := 6
const LEFT := {"poison": "poison", "blind": "blind", "deafen": "deaf", "block_power": "away", "take_power": "away"}

var _failed := 0
var _seen := {}


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	var only: Array = Array(a.slice(2)).filter(func(x: String) -> bool: return x != "tell")
	var fights := 0
	for number in range(int(a[0]) if a.size() > 0 else 1, (int(a[1]) if a.size() > 1 else 1) + 1):
		for effect: String in KnownPowers.IN_FIGHTS + ["break_thing", "calm", "sleep"]:
			if not only.is_empty() and effect not in only:
				continue
			_seen.get_or_add(effect, 0)
			for i in TRIES * (3 if effect in ["break_thing", "stop_time", "no_air", "choke"] else 1):
				_one(number * 100 + i, effect, i, "tell" in a)
				fights += 1
	print("%d fights %s" % [fights, _seen])
	if a.size() == 2 and int(a[1]) - int(a[0]) >= 2:  # some need luck to come up in one city
		for effect: String in _seen:
			_check(_seen[effect] > 0, "%s never did anything" % effect)
	print("%d problems" % _failed)
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  - ", what)


## The powers with this effect in a use that works in the city, and the strength that unlocks it.
func _powers_with(w: RefCounted, effect: String) -> Array:
	var out: Array = []
	for id: String in EffectWorld.catalog():
		for use: Dictionary in EffectWorld.catalog()[id].uses:
			if effect in use.calls and w.habits.known._shows(use):
				out.append([id, int(use.at)])
				break
	return out


func _one(number: int, effect: String, turn: int, tell: bool) -> void:
	var w: RefCounted = load("res://sim/world.gd").new()
	var story: RefCounted = load("res://sim/story.gd").new(w)
	w.start(number)
	while w.hour() < 17.0:
		w.step()
	var able: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and p.injury < 5.0 and p.persona < 0)
	var me: Object = able[0]
	var foe: Object = able[1]
	var choices := _powers_with(w, effect)
	if choices.is_empty():
		_check(false, "no power has " + effect)
		return
	var pick: Array = choices[(turn * 7 + number) % choices.size()]
	var strength := mini(100, int(pick[1]) + turn * 8)
	var against := {"fireproof": "fire", "shockproof": "lightning", "coldproof": "cold", "poisonproof": "poison_touch", "strong_mind": "mind_control",
			"no_air": "crushing", "block_power": "force_blast", "take_power": "force_blast"}
	var gift: int = w.habits.gift(me.id, pick[0], strength)
	_check(w.events[gift].kind == "gift", "%s at %d cannot be given" % [pick[0], strength])
	if against.has(effect) or turn % 2 == 1:
		w.habits.gift(foe.id, against.get(effect, "force_blast"), 40)
	for p: Object in [me, foe]:
		w.stop(p)
		p.energy = 95.0
	me.pos = w.places[w.first_of("grocery")].front
	foe.pos = me.pos
	for d in range(4, 0, -1):
		if w.map.walkable(me.pos + Vector2i(d, 0)):
			foe.pos = me.pos + Vector2i(d, 0)
			break
	if effect == "anger":
		for p: Object in able.slice(2, 6):
			w.stop(p)
			p.pos = foe.pos + Vector2i(0, 0)
			p.act = {"k": "home", "dur": 1}
			p.next = w.tick + w.HOUR
	if effect == "judge":  # there has to be something to answer for
		w.crime._make_plan(foe, "greed", [gift], 300, -1)
		w.plans[-1].merge({"crime_ev": w.event("robbery", [foe.id], w.plans[-1].target, [gift], {"mode": w.plans[-1].mode}), "step": "done"}, true)
		foe.plan = -1
	var before: float = w.habits.deep.skill(me) + w.habits.deep.added_strength(me)
	w.brawl.start(me, foe, [gift], "grudge")
	var f: Dictionary = w.fights[-1]
	var who := "%s in %s at %d" % [effect, pick[0], strength]
	if tell:
		print("%s, seed %d" % [who, number])
	var left := {}
	var told: int = f.start
	while f.on:
		w.step()
		for key: String in w.powers.state:
			if key in ["poison", "blind", "deaf", "away", "stuck", "unseen"] and w.powers.state[key].has(foe.id):
				left[key] = true
		if w.powers.state.unseen.has(me.id) and not left.has("tested"):
			left.tested = true
			_check(not w.can_see(foe, me.pos) or w.people.any(func(o: Object) -> bool: return o != me and o.pos == me.pos), who + ": seen while invisible")
	var ended := ""
	for e: Dictionary in w.events.slice(told):
		if e.kind == "fight" and me.id in e.who and foe.id in e.who:
			ended = e.d.how
	for e: Dictionary in w.events.slice(told):
		if e.kind in ["blow", "fight_move", "smashed", "fight", "got_free", "bystander"]:
			var line: String = story.line(e)
			_check(line != "" and not line.contains("%"), "%s: a line that says nothing: %s" % [who, line])
			if tell:
				print("   %3d  %s" % [e.d.get("beat", -1), line])
		if e.kind == "blow":
			var did: Array = e.d.get("did_to", [])
			if e.who[0] == me.id and e.d.move == "power" and e.d.hit and (effect in did or effect in FightTricks.HOLDS and ("hold" in did or "grip" in did) and effect in e.d.power \
					or effect in FightTricks.HARMS + FightTricks.PUSHES and effect in e.d.power and e.d.dmg > 0):
				_seen[effect] += 1
				if LEFT.has(effect):
					_check(left.has(LEFT[effect]) or foe.status == "dead", who + ": nothing is left of it")
			if effect == "leap" and "leap" in e.d.get("power", []) and e.who[0] == me.id:
				_seen[effect] += 1
			if "hold" in did:
				_check(ended == "held", "%s: held, and the fight ended as %s" % [who, ended])
				_check(left.has("stuck") or w.powers.state.stuck.has(foe.id) or w.powers.state.stuck.has(me.id) or w.events.slice(e.id).any(func(x: Dictionary) -> bool: return x.kind == "got_free"), who + ": held by nothing")
			if e.d.get("stopped", {}).has(effect) or effect in ["spikes", "reflect"] and e.d.has("back"):
				_seen[effect] += 1
			if effect == "luck" and e.who[1] == me.id and not e.d.hit:
				_seen[effect] += 1
			if effect.ends_with("proof") or effect in ["strong_mind", "no_air"]:
				if e.who[1] == me.id and ("kept_out" in did or e.d.move == "power" and w.habits.fight.tricks.guard(me, effect) > 0.0):
					_seen[effect] += 1
		if e.kind == "fight_move" and e.who[0] == me.id:
			if e.d.get("effect", "") == effect or e.d.what == {"escape": "slips_out", "leap": "leaps_off", "climb": "climbs_off"}.get(effect, ""):
				_seen[effect] += 1
	if effect in ["skill", "sun_fed", "fans", "join", "rage"]:
		_seen[effect] += int(before > 0.0 or w.habits.deep.skill(me) + w.habits.deep.added_strength(me) > 0.0)
	if effect == "escape" and turn == 0:
		_seen.escape += int(w.habits.fight.tricks.guard(me, "escape") > 0.0)
	var held: bool = w.powers.state.stuck.has(foe.id)
	if held:
		var at: Vector2i = foe.pos
		for i in 24:
			w.step()
		_check(not w.powers.state.stuck.has(foe.id) or foe.pos == at or foe.status != "free" or w.events.slice(told).any(func(e: Dictionary) -> bool: return e.kind == "car_hit"), who + ": walks about while held")
	for i in 12 * 60 * 5:
		w.step()
	for key: String in ["poison", "blind", "deaf", "away", "stuck", "unseen"]:
		for id: int in w.powers.state[key]:
			_check(w.powers.state[key][id].until >= w.tick, "%s: %s should be over" % [who, key])
	for p: Object in w.people:
		_check(p.status != "free" or p.act.get("held", "") == "" or w.powers.state.stuck.has(p.id), who + ": still held by nothing")
	if not w.powers.state.away.has(me.id) and w.powers.state.known.has(me.id):
		_check(w.powers.state.known[me.id].id == pick[0], who + ": kept somebody else's power")
	w.close()
