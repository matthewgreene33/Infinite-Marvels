class_name StreetTest
extends RefCounted
## The bank robbery for people whose powers come from the catalog. Each turn they try everything they can
## do on a copy of the scene, and then really do whatever left them best off. Nobody wrote who wins.

const BANK := 1
const ROOF := 2
const ALLEY := 3
const TURNS := 12
## Uses whose result depends on where they point.
const AIMED := ["teleport", "teleport_other", "portal", "throw", "wind", "double", "tunnel", "carry"]


## Returns {lines, won, health}. Every line describes something that changed in the scene.
static func run(h: Dictionary) -> Dictionary:
	var w := EffectWorld.new()
	w.add_spot("street", [1, 2, 3])
	w.add_spot("bank", [0], "locked", true)
	w.add_spot("roof", [0, 1], "high")
	w.add_spot("alley", [0, 4])
	w.add_spot("hideout", [3])
	w.places[BANK].grid.level = 1.0
	var me := HeroMaker.place(w, h, 0)
	var villain: bool = h.side == "villain"
	var foe := w.add_person("the guard" if villain else "the robber", BANK, {"nerve": 0.35, "sharp": 0.3})
	w.add_person("the clerk", BANK, {"nerve": 0.3, "sharp": 0.4})
	w.add_item("pistol", "iron", -1, foe, ["p", foe])
	var theft := w.add_event("robbery", [foe], BANK)
	w.add_belief(2, theft, foe, 0.9)
	w.plans.append({"leader": foe, "target": me, "at": 0})
	var lines: Array = []
	var fast := 1 + mini(3, int(w.stat(w.people[me], "speed") / 5.0))
	for turn in TURNS * fast:
		if is_out(w, foe) or not w.can_act(w.people[me]):
			break
		var best := _best(w, me, foe, villain)
		if not best.is_empty():
			var said: String = _do(w, me, foe, best)
			if said.begins_with("Hits") and not lines.is_empty() and str(lines[-1]).begins_with("Hits"):
				lines[-1] = said
			elif said != "" and said not in lines:
				lines.append(said)
		_friends_turn(w, me, foe, lines)
		if turn % fast == fast - 1:
			_foe_turn(w, me, foe, turn / fast, villain, lines)
	var p: Dictionary = w.people[me]
	var won: bool = is_out(w, foe) and w.can_act(p)
	if won and villain:
		var keys: bool = p.at != BANK and w.places[BANK].kind == "locked" and w.people[foe].at == p.at
		if keys:
			w.places[BANK].kind = ""
		if p.at != BANK and w.places[BANK].kind == "locked":
			for option: Dictionary in _options(w, me, foe):  # a power may still get them in
				var copy := w.copy()
				_do(copy, me, foe, option)
				if copy.people[me].at == BANK:
					lines.append(_do(w, me, foe, option))
					break
		if p.at != BANK and not w.go(me, BANK):
			won = false
			lines.append("Beats the guard but never gets to the money.")
		else:
			p.cash += 24000
			lines.append("%s with $24,000." % ("Takes the guard's keys and leaves" if keys else "Leaves"))
	elif won:
		lines.append("The money goes back in the vault.")
	else:
		lines.append("Cannot get into the bank, and gives up." if villain and p.at != BANK and w.can_act(p) else "Goes down." if not w.can_act(p) else "Backs off. This one is lost.")
	return {"lines": lines, "won": won, "health": p.level, "repairs": 0}


static func is_out(w: EffectWorld, foe: int) -> bool:
	return not w.can_act(w.people[foe])


## Everything this person could do now: {kind, ...}.
static func _options(w: EffectWorld, me: int, foe: int) -> Array:
	var p: Dictionary = w.people[me]
	var f: Dictionary = w.people[foe]
	var out: Array = [{"kind": "strike"}, {"kind": "strike", "soft": true}]
	for to: int in w.within_reach(p):
		if to != p.at:
			out.append({"kind": "go", "to": to})
	if w.places[BANK].kind == "locked":
		if p.at == ROOF:
			out.append({"kind": "hatch"})
		out.append({"kind": "force"})
	if p.blocked or p.drained:
		return out
	for power: Dictionary in p.ladder:
		for u: Dictionary in EffectWorld.unlocked(power):
			for effect: String in u.calls:
				if EffectWorld.effects()[effect].always_on:
					continue
				# Nobody has to use all of it.
				for strength: float in [power.strength, maxf(u.at, power.strength * 0.5), u.at]:
					for to: int in ([f.at, ALLEY] if effect in AIMED else [ALLEY]):
						out.append({"kind": "use", "use": u, "effect": effect, "strength": strength, "to": to})
	return out


static func _best(w: EffectWorld, me: int, foe: int, villain: bool) -> Dictionary:
	var best := {}
	var top := score(w, me, foe, villain) + 0.05
	for option: Dictionary in _options(w, me, foe):
		var copy := w.copy()
		_do(copy, me, foe, option)
		var s := score(copy, me, foe, villain)
		if s > top:
			top = s
			best = option
	return best


## How well things stand for this person. Heroes care about everyone in the bank, the robber included.
static func score(w: EffectWorld, me: int, foe: int, villain: bool) -> float:
	var p: Dictionary = w.people[me]
	var f: Dictionary = w.people[foe]
	var care := 0.3 if villain else 1.0
	var s: float = p.level * 8.0 - w._lands(p, 0.3, "blow") * (1.0 - p.reflect) * 6.0 + minf(p.shield, 1.0) * 1.5
	s += 10.0 if is_out(w, foe) else 0.0
	s += (1.0 - f.level) * 3.0
	if f.dead:
		s -= 14.0 * care
	if not w.can_act(p):
		s -= 20.0
	if w.items[0].holder == foe and w.item_works(w.items[0]):
		s -= 3.0
	if p.at == f.at and me not in w.can_see(f):
		s += 1.5
	if f.rel.get(me, 0.0) > 50.0:
		s += 4.0
	s += minf(f.lost_turns, 3) * 1.0
	if p.at != f.at:
		s -= 2.0 if f.at in w.within_reach(p) else 3.0 if p.at == ROOF else 5.0
	for o: Dictionary in w.people.slice(3):
		s += minf(1.0, 0.5 * int(o.double_of == me or o.rel.get(me, 0.0) >= 100.0))
	var clerk: Dictionary = w.people[2]
	s += (clerk.level * 6.0 - (6.0 if clerk.dead else 0.0)) * care
	for pl: Dictionary in w.places:
		s += (pl.integrity * 5.0 - pl.fire.level * 3.0) * care
	return s


## Does one thing, and says what changed.
static func _do(w: EffectWorld, me: int, foe: int, option: Dictionary) -> String:
	var p: Dictionary = w.people[me]
	var f: Dictionary = w.people[foe]
	match option.kind:
		"strike":
			var soft: bool = option.get("soft", false) and w.hits_for(p) > f.level
			var harm := 0.0
			if soft and p.at == f.at:
				harm = w.take_harm(f, f.level - w.DOWN * 0.5, "blow", me)  # pulls the punch
			elif not soft:
				harm = w.strike(me, foe)
			if harm < 0.01:
				return ""
			return "Hits %s and %s." % [f.name, "it kills them" if f.dead else "knocks them out" if is_out(w, foe) else "leaves them at %d%% health" % roundi(f.level * 100.0)]
		"go":
			var from: int = p.at
			var way := _way(w, p, option.to)
			return "%s the %s." % [way, w.places[option.to].name] if w.go(me, option.to) and p.at != from else ""
		"hatch":
			w.places[BANK].kind = ""  # a roof hatch is held by a small bolt, not a bank lock
			return "Works the roof hatch open."
		"force":
			return "Rips the locked door open at strength %d." % roundi(w.stat(p, "strength")) if w.force_open(me, BANK) else ""
	var u: Dictionary = option.use
	var says := EffectMaker.new(w).make(me, option.effect, u.get("values", {}).get(option.effect, EffectWorld.value_at(option.effect, option.strength)),
			option.strength, {"person": foe, "to": option.to})
	return "" if says == "" else "%s: %s." % [u.name, says]


## Copies and helpers fight for whoever made them. No more than five can get at one person.
static func _friends_turn(w: EffectWorld, me: int, foe: int, lines: Array) -> void:
	var f: Dictionary = w.people[foe]
	var hits := 0
	for o: Dictionary in w.people:
		if hits == 5 or is_out(w, foe):
			break
		if (o.double_of == me or o.rel.get(me, 0.0) >= 100.0) and o.at == f.at and o.id != foe and w.can_act(o):
			w.take_harm(f, minf(w.hits_for(o), maxf(0.0, f.level - w.DOWN * 0.5)), "blow", o.id)
			hits += 1
	if hits > 0:
		lines.append("%s %s %s at once%s." % [hits, "attack" if hits > 1 else "attacks", f.name, " and knock them out" if is_out(w, foe) else ""] if hits > 1 \
				else "The helper hits %s%s." % [f.name, " and knocks them out" if is_out(w, foe) else ""])


static func _way(w: EffectWorld, p: Dictionary, to: int) -> String:
	if w.places[to].kind == "locked":
		if w.stat(p, "phase") > 0.0:
			return "Passes straight through the locked door of"
		if w.stat(p, "luck") >= 0.4 and w.places[to].integrity >= 0.5 and w.places[to].get("opens_for", -1) != p.id:
			return "Finds that someone forgot to lock"
		return "Gets through the broken door of" if w.places[to].integrity < 0.5 else "Walks into"
	if w.places[to].kind == "high":
		return "Flies up to" if w.stat(p, "fly") > 0.0 else "Climbs up to"
	return "Goes into" if to == BANK else "Goes to"


static func _foe_turn(w: EffectWorld, me: int, foe: int, turn: int, villain: bool, lines: Array) -> void:
	var f: Dictionary = w.people[foe]
	var p: Dictionary = w.people[me]
	if not w.can_act(f):
		return
	if f.lost_turns > 0:
		f.lost_turns -= 1
		return
	if p.at != f.at:
		if turn == 2 and w.places[BANK].kind == "locked":
			w.places[BANK].kind = ""
			if villain:
				lines.append("Waits until the bank opens.")
		if not villain and turn == 2 and f.at == BANK:
			w.go(foe, 0)
			if f.at == 0:
				lines.append("The robber comes out with the money.")
		return
	if me not in w.can_see(f):
		var blind := "%s cannot see who is there." % (f.name[0].to_upper() + f.name.substr(1))
		if blind not in lines:
			lines.append(blind)
		return
	var armed: bool = w.items[0].holder == foe and w.item_works(w.items[0])
	f.surge = 0.35 if armed else 0.0
	var harm := w.strike(foe, me)
	var what := "shot" if armed else "punch"
	if harm >= 0.08:
		lines.append("Takes a %s and is down to %d%% health." % [what, roundi(p.level * 100.0)])
	elif harm > 0.0 and not lines.any(func(l: String) -> bool: return l.ends_with("leaves a mark.")):
		lines.append("The %s hardly leaves a mark." % what)
