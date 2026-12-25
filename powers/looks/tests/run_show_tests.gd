extends SceneTree
## Every new effect loads, plays to its end and is gone after that, and is bigger at every point from 1 to 100.
## godot --headless --path . -s powers/looks/tests/run_show_tests.gd
## Add "-- 0 4" to run only the first quarter of the effects, so four can run at the same time.

var _checks := 0
var _failed := 0

func _init() -> void: _go.call_deferred()

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAILED: ", what)

func _go() -> void:
	var show := PowerShow.new()
	root.add_child(show)
	for s in range(2, 101): _check(PowerShow.size(s) > PowerShow.size(s - 1) * 1.01, "size at %d" % s)
	var names := Array(DirAccess.get_files_at("res://powers/looks/vfx")).filter(func(f): return f.ends_with(".vfx.json")).map(func(f): return f.trim_suffix(".vfx.json"))
	_check(names.size() >= 20, "effects found")
	names.sort()
	var args := OS.get_cmdline_user_args()
	var part := int(args[0]) if args.size() > 1 else 0
	var parts := int(args[1]) if args.size() > 1 else 1
	for i in range(part, names.size(), parts):
		var name: String = names[i]
		_check(PowerShow.SOUNDS.has(name) or name == "scorch" or name.ends_with("lick"), name + " has a sound")      # small flames belong to a big one that is heard
		var last := 0.0
		for s in [1, 2, 50, 51, 90, 91, 100]:
			var p := show.play(name, Vector3(3, 1, 3), s, Vector3(1, 0, 1))
			_check(p != null, name + " loads")
			if p == null: break
			var grown: float = p.basis.get_scale().x
			_check(grown > last, "%s at %d is bigger" % [name, s])
			last = grown
			_check(p.basis.x.normalized().dot(Vector3(1, 0, 1).normalized()) > 0.999, name + " flies the right way")
			var t := 0.0
			while t < p.duration() + 0.2:
				show.tick(0.1)
				t += 0.1
			_check(show._live.is_empty(), name + " ends")
			await process_frame
			_check(not is_instance_valid(p), name + " is gone")
	var bolt := show.between("force_bolt", Vector3(1, 1, 1), Vector3(6, 1, 1), 30)
	_check(bolt.core._point_sources["to"].at == Vector3(6, 1, 1), "a bolt ends where it is told to")
	if part == 0: _shots(show)
	if part == 1: _bodies(show)
	if part == 0: _holds(show)
	if part == 2: _guards(show)
	print("%d checks, %d failed" % [_checks, _failed])
	quit(mini(_failed, 1))


## Every power with a shot is in the catalog, its shot plays at any strength, on a person and on a wall, and leaves nothing behind.
func _shots(show: PowerShow) -> void:
	var seen := {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}
	var who := Fighter.new()
	root.add_child(who)
	who.setup(0, seen, Vector3.ZERO, 0.0)
	var foe := Fighter.new()
	root.add_child(foe)
	foe.setup(1, seen, Vector3(0, 0, 5), PI)
	for power in PowerShot.KINDS:
		_check(EffectWorld.catalog().has(power), power + " is in the catalog")
		var look: Dictionary = PowerShot.LOOKS[PowerShot.KINDS[power]]
		for key in ["charge", "beam", "jet", "hit", "muzzle"]:
			if look.has(key): _check(FileAccess.file_exists(PowerShow.FOLDER % look[key]), "%s has %s" % [power, look[key]])
		for s in [1.0, 100.0]:
			for hit in [foe, null]:
				var shot := PowerShot.of(power, s, show, who)
				shot.charge()
				show.tick(0.3)
				shot.fire(foe.middle())
				show.tick(shot.seconds())
				shot.land(foe.middle(), Vector3.BACK, hit)
				for i in 40: show.tick(0.25)
				_check(show._live.is_empty() and show._things.is_empty() and show._trails.is_empty() and show._held.is_empty(), "%s at %d leaves nothing behind" % [power, s])
	_check(PowerShot.of("sleep", 50.0, show, who) == null, "a power with no shot has none")


## Every hold closes around them, is thicker with every point and leaves nothing behind.
func _holds(show: PowerShow) -> void:
	var seen := {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}
	var who := Fighter.new()
	var foe := Fighter.new()
	for f in [who, foe]: root.add_child(f)
	who.setup(0, seen, Vector3.ZERO, 0.0)
	foe.setup(1, seen, Vector3(0, 0, 3), PI)
	var before := [foe._parts.size(), foe.get_child_count()]
	for power in PowerHold.KINDS:
		_check(EffectWorld.catalog().has(power), power + " is in the catalog")
		_check(EffectWorld.catalog()[power].uses.any(func(u): return u.calls.any(func(c): return c in ["bind", "petrify", "paralyze", "heavy_other"])), power + " really holds people")
		var last := 0.0
		for s in [1.0, 50.0, 51.0, 100.0]:
			var hold := PowerHold.on(power, s, show, who, foe)
			_check(hold.size() > last, "%s is bigger at %d" % [power, s])
			last = hold.size()
			for i in 20:
				foe.draw()
				hold.tick(0.05)
			_check(hold.grown == 1.0, power + " has closed")
			for m in hold._strand: _check(m.global_position.is_finite() and m.global_position.length() < 6.0, power + " reaches from one to the other")
			hold.off()
			for c in foe.get_children():
				if c.is_queued_for_deletion(): c.free()
			_check(foe._parts.size() == before[0] and foe.get_child_count() == before[1], power + " lets go")
	for s in range(1, 100): _check(PowerSize.huge(s + 1) > PowerSize.huge(s) and PowerSize.tiny(s + 1) < PowerSize.tiny(s), "size changes with every point, at %d" % s)


## Every shield grows with every point, comes up, takes a blow and is gone again.
func _guards(show: PowerShow) -> void:
	var who := Fighter.new()
	root.add_child(who)
	who.setup(0, {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}, Vector3.ZERO, 0.0)
	for power in PowerGuard.KINDS:
		_check(EffectWorld.catalog().has(power), power + " is in the catalog")
		_check(EffectWorld.catalog()[power].uses.any(func(u): return u.calls.any(func(c): return c in ["shield_self", "shield_others", "reflect"])), power + " really shields somebody")
		var last := 0.0
		for s in [1.0, 50.0, 51.0, 100.0]:
			var g := PowerGuard.on(power, s, show, who)
			_check(g.size() > last, "%s is bigger at %d" % [power, s])
			last = g.size()
			for i in 12: g.tick(0.05)
			_check(g.grown == 1.0, power + " is up")
			g.hit(Vector3(0, 1, 2))
			g.tick(0.05)
			g.close()
			for i in 12: g.tick(0.05)
			_check(g.gone(), power + " goes down")
			g.off()


## Every changed body grows out, gets bigger with every point, moves with the limbs and comes off again.
func _bodies(show: PowerShow) -> void:
	var who := Fighter.new()
	root.add_child(who)
	who.setup(0, {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}, Vector3.ZERO, 0.0)
	var before := who._parts.size()
	for power in PowerBody.KINDS.keys() + Beasts.KINDS.keys() + PowerBody.MADE.keys():
		_check(EffectWorld.catalog().has(power), power + " is in the catalog")
		var last := 0.0
		for s in [1.0, 50.0, 51.0, 100.0]:
			var body := PowerBody.on(power, s, show, who)
			_check(body.size() > last, "%s is bigger at %d" % [power, s])
			last = body.size()
			for i in 40:
				who.draw()
				body.tick(0.05)
				show.tick(0.05)
			for p in body._pieces: _check(absf(p[1].scale.x - 1.0) < 0.01 and p[0].global_position.distance_to(who.middle()) < 2.0, "%s has grown out, on the body" % power)
			body.off()
			_check(who._parts.size() == before, "%s comes off" % power)
			for i in 40: show.tick(0.25)
			_check(show._live.is_empty(), "%s leaves nothing behind" % power)
