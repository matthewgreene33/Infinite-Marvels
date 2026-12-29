class_name BankJob
extends RefCounted
## The same small bank robbery for everyone. Heroes stop it, villains do it.
## Nothing here asks what kind of hero this is. Each step uses whatever works for them at that moment.

const ROOF := 2
const ALLEY := 3
const HOME := 4


## Returns {lines, won, health, spent}. Lines come only from what changed in the world.
static func run(h: Dictionary) -> Dictionary:
	var w := HeroWorld.new()
	w.add_spot("street", [1, 2, 3])
	w.add_spot("bank", [0], "locked")
	w.add_spot("roof", [0, 1], "high")
	w.add_spot("alley", [0, 4])
	w.add_spot("hideout", [3])
	var me := HeroMaker.place(w, h, w.STREET)
	var villain: bool = h.side == "villain"
	var foe := w.add_person("the guard" if villain else "the robber", w.BANK, {"nerve": 0.35, "sharp": 0.3})
	var gun := w.add_item("pistol", "iron", -1, foe, ["p", foe])
	var lines: Array[String] = []
	_get_in(w, me, lines)
	if w.people[me].at != w.BANK:
		lines.append("Cannot get into the bank, and waits outside.")
		if villain:
			return _end(w, me, lines, false)
		w.places[w.BANK].kind = ""
		w.people[foe].at = w.STREET
		lines.append("The robber comes out with the money.")
	_deal_with(w, me, foe, gun, lines)
	var won: bool = _is_beaten(w, foe) and w.people[me].level > w.DOWN
	if won and villain:
		w.people[me].cash += 24000
		lines.append("Leaves with $24,000.")
	elif won:
		lines.append("The money goes back in the vault.")
	else:
		lines.append("Goes down." if w.people[me].level <= w.DOWN else "Backs off. This one is lost.")
	return _end(w, me, lines, won)


static func _get_in(w: HeroWorld, me: int, lines: Array[String]) -> void:
	var p: Dictionary = w.people[me]
	if w.go(me, w.BANK):
		if w.stat(p, "phase") > 0.0:
			lines.append("Slips into the locked bank without opening the door.")
		elif w.stat(p, "locks") > 0.0:
			lines.append("Picks the lock on the bank door.")
		else:
			lines.append("Goes in through the roof hatch.")
		return
	if w.go(me, ROOF):
		lines.append("%s up to the roof." % ("Flies" if w.stat(p, "fly") > 0.0 else "Climbs"))
		if w.stat(p, "strength") >= w.BREAKS_LOCKS and w.force_open(me, w.BANK):
			lines.append("Tears the roof hatch off its hinges.")
		else:
			# A roof hatch is held by a small bolt, not a bank lock.
			w.places[w.BANK].kind = ""
			lines.append("Works the roof hatch open.")
		w.go(me, w.BANK)
		return
	if w.force_open(me, w.BANK):
		w.go(me, w.BANK)
		lines.append("Rips the locked door open at strength %d." % roundi(w.stat(p, "strength")))
		return
	var jump := w.with_act(p, ["move.self"])
	if not jump.is_empty() and not w.use(me, jump.ability, jump.act, {"to": w.BANK}).d.changes.is_empty():
		lines.append("Vanishes from the street and is standing in the bank.")
		return
	var cut := w.with_act(p, ["break.metal"])
	if not cut.is_empty():
		w.places[w.BANK].kind = ""
		w.go(me, w.BANK)
		lines.append("Breaks the lock with %s." % _name(cut.ability))


static func _deal_with(w: HeroWorld, me: int, foe: int, gun: int, lines: Array[String]) -> void:
	var p: Dictionary = w.people[me]
	var f: Dictionary = w.people[foe]
	var tried: Array = []
	for turn in 8:
		if _is_beaten(w, foe) or p.level <= w.DOWN:
			return
		_my_turn(w, me, foe, gun, tried, lines)
		if _is_beaten(w, foe):
			return
		var armed: bool = w.items[gun].holder == foe and w.item_works(w.items[gun])
		if w.seen_as(p, p.at) == -1:
			if "unseen" not in tried:
				tried.append("unseen")
				lines.append("%s cannot see who is there." % _cap(f.name))
			continue
		# Someone fast gets several turns for each one of theirs.
		if turn % (1 + mini(3, int(w.stat(p, "speed") / 5.0))) != 0:
			continue
		f.surge = 0.35 if armed else 0.0
		var harm := w.strike(foe, me)
		if "hit" not in tried:
			tried.append("hit")
			var what := "shot" if armed else "punch"
			if harm < 0.08:
				lines.append("The %s hardly leaves a mark." % what)
			else:
				lines.append("Takes a %s and is down to %d%% health." % [what, roundi(p.level * 100)])


static func _my_turn(w: HeroWorld, me: int, foe: int, gun: int, tried: Array, lines: Array[String]) -> void:
	var p: Dictionary = w.people[me]
	var f: Dictionary = w.people[foe]
	if "guard" not in tried:
		tried.append("guard")
		var guard := w.with_act(p, ["shield.self", "shield.people"])
		if not guard.is_empty() and guard.act[0] == "shield.self" and not w.use(me, guard.ability, guard.act).d.changes.is_empty():
			lines.append("%s: a barrier goes up." % _cap(_name(guard.ability)))
	if "bind" not in tried:
		tried.append("bind")
		var binder := w.with_special(p, "bind")
		if w.bind(me, foe):
			lines.append("%s: %s cannot move for %d minutes." % [_cap(_name(binder)), f.name, binder.tier * 20])
			return
	for act_name: String in ["control.people", "change.people", "move.metal", "copy.people", "heal.shadows", "break.people"]:
		if act_name in tried:
			continue
		var found := w.with_act(p, [act_name])
		if found.is_empty():
			continue
		if act_name != "break.people":
			tried.append(act_name)
		var ev := w.use(me, found.ability, found.act, {"to": ALLEY})
		if ev.d.changes.is_empty():
			continue
		var says: String = "the room goes dim" if act_name == "heal.shadows" else str(ev.d.changes[0].says)
		lines.append("%s: %s." % [_cap(_name(found.ability)), says])
		return
	var harm := w.strike(me, foe)
	if "strike" not in tried or _is_beaten(w, foe):
		tried.append("strike")
		if harm >= 0.01:
			lines.append("%s %s." % ["Knocks out" if _is_beaten(w, foe) else "Hits", f.name])


static func _is_beaten(w: HeroWorld, foe: int) -> bool:
	var f: Dictionary = w.people[foe]
	return f.level <= w.DOWN or f.bound or f.form == "afraid" or f.controller not in [-1, f.id]


static func _end(w: HeroWorld, me: int, lines: Array[String], won: bool) -> Dictionary:
	var broken: Array = []
	var bill := 0
	for it: Dictionary in w.items:
		if it.holder == me and it.has("gear") and it.level < 1.0:
			bill += ceili(HeroWorld.price_of(it.gear, it.tier) * (1.0 - it.level))
			broken.append(it.kind)
	if bill > 0:
		lines.append("Repairs to the %s will cost $%s." % [" and ".join(broken), String.num_int64(bill)])
	return {"lines": lines, "won": won, "health": w.people[me].level, "repairs": bill}


static func _name(a: Dictionary) -> String:
	return str(HeroWorld.ability(a.id).name).to_lower()


static func _cap(text: String) -> String:
	return text[0].to_upper() + text.substr(1)
