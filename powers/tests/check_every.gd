extends SceneTree
## Every power in the catalog, one after another: somebody gets it at full strength, fights with it, and lives on for a
## day. Every use has to be one the city can carry out, and nothing may break.
## godot --headless --path . -s powers/tests/check_every.gd -- FIRST LAST   (0 to 391)

class Ears extends Logger:
	var errors: Array = []
	func _log_error(_f: String, _file: String, _line: int, code: String, rationale: String, _e: bool, _t: int, _b: Array) -> void:
		errors.append("%s:%d %s %s" % [_file, _line, code, rationale])


func _init() -> void:
	PowerParts.data().awaken.merge({"start_share": 0.0, "at_least": 0, "people_per_power": 1000000}, true)  # only the powers this test hands out
	var a := OS.get_cmdline_user_args()
	var ears := Ears.new()
	OS.add_logger(ears)
	var ids: Array = EffectWorld.catalog().keys()
	var bad := 0
	var showed := 0
	var quiet: Array = []
	for n in range(int(a[0]), mini(ids.size(), int(a[1]) + 1)):
		var w: RefCounted = load("res://sim/world.gd").new()
		var story: RefCounted = load("res://sim/story.gd").new(w)
		w.start(n + 1)
		while w.hour() < 17.0:
			w.step()
		var able: Array = w.people.filter(func(p: Object) -> bool: return p.role not in ["officer", "detective"] and p.status == "free" and p.plan < 0 and not p.get("visitor"))
		var me: Object = able[0]
		var foe: Object = able[1]
		var gift: int = w.habits.gift(me.id, ids[n], 100, ["protect", "profit"][n % 2])
		var uses: Array = EffectWorld.catalog()[ids[n]].uses
		var works: int = w.habits.known.uses_of(ids[n], 100).size()
		if gift < 0 or works < uses.size():
			bad += 1
			print("  - %s: %d of %d uses work" % [ids[n], works, uses.size()])
		for p: Object in [me, foe]:
			w.stop(p)
			p.pos = w.places[w.first_of("grocery")].front
			p.energy = 95.0
		w.brawl.start(me, foe, [maxi(0, gift)], "grudge")
		w.run_days(1)
		var used := false
		for e: Dictionary in w.events.slice(maxi(0, gift) + 1):
			var line: String = story.line(e)
			if line == "" or line.contains("%") or line.contains("<null>"):
				bad += 1
				print("  - %s: %s says: %s" % [ids[n], e.kind, line])
			used = used or e.kind in ["uses_power", "power"] or e.d.get("known", "") == ids[n] or e.d.get("stopped", {}).size() > 0
		showed += int(used)
		if not used:
			quiet.append(ids[n])
		for x: Dictionary in w.faults:
			bad += 1
			print("  - %s: %s" % [ids[n], x])
		w.close()
	for e: String in ears.errors.slice(0, 5):
		bad += 1
		print("  - ", e)
	print("showed %d; quiet in this one fight: %s" % [showed, ", ".join(quiet)])
	print("%d problems" % bad)
	quit(1 if bad else 0)
