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
	if part == 0: _quake()
	if part == 1: _bodies(show)
	if part == 0: _holds(show)
	if part == 2: _guards(show)
	if part == 2: _all_there()
	if part == 2: _places()
	if part == 2: await _deeds()
	if part == 2: await _helpers(show)
	if part == 0: await _touches(show)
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
	for power in PowerShot.ONLY_WITH:
		_check(PowerShot.LOOKS.has(PowerShot.ONLY_WITH[power][0]) and PowerShot.ONLY_WITH[power][1].any(func(x: String) -> bool: return _does(power, x)), power + " really does what its shot shows")
		_check(PowerShot.of(power, 50.0, show, who) == null and PowerShot.of(power, 50.0, show, who, Callable(), PowerShot.ONLY_WITH[power][1]) != null, power + " throws only what the use throws")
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


## A shaken wall starts as a wall, comes down, and its pieces stay on the ground.
func _quake() -> void:
	for strong in [80.0, 100.0]:
		var q := PowerQuake.new()
		root.add_child(q)
		q.setup([[Vector3(4, 0, 4), Vector3.RIGHT, Color.RED, false], [Vector3(4, 0, 6), Vector3.RIGHT, Color.WHITE, true]], strong)
		var high := 0.0
		for at in q._at: high = maxf(high, at.y)
		_check(high > 2.5, "it starts as high as the wall")
		for i in 300: q.tick(1.0 / 30.0)
		_check(q.still, "everything has come to rest")
		for at in q._at: _check(at.y > -0.01 and at.y < 0.4 and absf(at.x - 4.0) < 5.0, "the pieces lie on the ground near the wall")
		q.free()


## Effects that show by what a body then does or how it moves, whoever has them.
const SEEN := ["strength", "speed", "fly", "leap", "climb", "carry", "invisible", "hide", "hide_others", "grow_self", "shrink_self", "disguise", "double", "helper", "wall", "throw", "quake", "teleport", "teleport_other", "regenerate", "phase"]
## Nobody could see these do anything: they only keep something from happening to their owner.
const UNSEEN := ["stamina", "needs_nothing", "fireproof"]

## Every catalog power has a look of its own, or at least one use that somebody watching would notice.
func _all_there() -> void:
	var own: Array = PowerShot.KINDS.keys() + PowerTouch.LOOKS.keys() + PowerHold.KINDS.keys() + PowerBody.KINDS.keys() + PowerBody.MADE.keys() + Beasts.KINDS.keys()
	for power: String in EffectWorld.catalog():
		var shows: bool = power in own
		for use in EffectWorld.catalog()[power].uses: shows = shows or use.calls.any(func(c: String) -> bool: return c in SEEN or PowerDeeds.SIGNS.get(c, "") != "")
		_check(shows or power in UNSEEN, power + " can be seen")
	for power: String in UNSEEN: _check(EffectWorld.catalog().has(power), power + " is in the catalog")


## Every effect the city can use has a sign that a Figure knows, and a use that did nothing shows nothing but that.
func _deeds() -> void:
	for effect in PowerDeeds.SIGNS: _check(PowerDeeds.SIGNS[effect] == "" or PowerDeeds.SIGNS[effect] in Figure.SIGNS, effect + " has a sign people can make")
	var deeds := PowerDeeds.new()
	root.add_child(deeds)
	var people := {}
	for i in 2:
		people[i] = Figure.new()
		root.add_child(people[i])
		people[i].position = Vector3(4 * i, 0, 0)
	for effect in ["heal", "read_mind", "sleep", "calm", "wipe_memory", "control_mind", "disarm", "wound", "teleport", "cut_power", "break_thing"]:
		var how: Array = KnownPowers.DOES[effect]
		for worked in [false, true]:
			var change := {"place": 1} if how[1] in ["electricity"] or effect == "break_thing" else {"item": 1, "from_person": 1} if how[1] == "metal" else {"person": 0 if how[1] == "self" else 1}
			deeds.show_use({"who": [0], "d": {"verb": how[0], "target": how[1], "changes": [change] if worked else [], "look": {"strength": 50.0, "did": [{"effect": effect}]},
				"fx": {"color": "#ffffff", "rank": 1, "from": [0, 0], "to": [[2, 0]]}}}, people)
			var busy: bool = not deeds._streams.is_empty() or not deeds.show._live.is_empty() or not deeds.show._things.is_empty()
			_check(busy == worked, "%s shows something only if it %s" % [effect, "worked"])
			for i in 60: deeds.tick(0.1)
			_check(deeds._streams.is_empty() and deeds.show._live.is_empty(), effect + " ends")
			await process_frame
	for x in [deeds] + people.values(): x.queue_free()


func _does(power: String, effect: String) -> bool:
	return EffectWorld.catalog().has(power) and EffectWorld.catalog()[power].uses.any(func(u): return effect in u.calls)


## Every place and barrier comes up where it is told to, stays inside its circle, and is gone when the simulation ends it.
func _places() -> void:
	for power in PowerZones.WALLS: _check(_does(power, "wall"), power + " really makes a wall")
	for power in PowerZones.SLICK: _check(power == "" or _does(power, "slick"), power + " really makes the street slick")
	var zones := PowerZones.new()
	root.add_child(zones)
	for kind in ["slick", "flood", "dark", "light", "peace"]:
		zones.update([{"ev": 3, "kind": kind, "known": "cold", "strength": 40, "at": [10.0, 20.0], "r": 6.0}])
		for i in 30: zones.tick(0.05)
		var node: Node3D = zones._has[3][0]
		_check(Vector2(node.position.x, node.position.z) == Vector2(10, 20), kind + " is in its place")
		for mi in node.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.position.y == 0.0): _check(mi.get_aabb().size.x <= 13.0 and mi.get_aabb().size.x > 9.0, kind + " is as wide as the simulation says")
		zones.update([])
		for i in 30: zones.tick(0.05)
		_check(zones._has.is_empty(), kind + " ends")
	for kind in ["wall", "plants"]:
		for way in [Vector2(2, 0), Vector2(0, 2), Vector2(2, 2)]:
			var tiles := range(5).map(func(i: int) -> Array: return [30.0 + way.x * i, 40.0 + way.y * i])
			zones.update([{"ev": 4, "kind": kind, "known": "earth", "strength": 40, "tiles": tiles}])
			for i in 30: zones.tick(0.05)
			var box: AABB = zones._has[4][0].find_children("*", "MeshInstance3D", true, false)[0].get_aabb()
			for t in tiles: _check(box.grow(0.1).has_point(Vector3(t[0], 1.0, t[1])), kind + " stands on every tile it closes")
			zones.update([])
			for i in 30: zones.tick(0.05)
	zones.update([{"ev": 5, "kind": "move_car", "known": "magnetism", "strength": 40, "tiles": [[1.0, 1.0]]}])
	_check(zones._has.is_empty(), "a car across the road is no wall")
	zones.queue_free()


## Every helper is something the power can really call up, is bigger with every point, and goes away again. Copies move as they do.
func _helpers(show: PowerShow) -> void:
	var q := {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}
	var who := Fighter.new()
	root.add_child(who)
	who.setup(0, q, Vector3.ZERO, 0.0)
	var things := func() -> int: return show.get_children().filter(func(c: Node) -> bool: return c is not AudioStreamPlayer3D).size()      # a sound ends by itself, in real time
	for i in 40: show.tick(0.25)                            # what the earlier tests left playing ends first
	await process_frame
	var before: int = things.call()
	for power in PowerHelper.MADE_OF:
		_check(_does(power, "helper"), power + " really calls up a helper")
		_check(PowerBody.has_look(PowerHelper.MADE_OF[power].get("body", "phase")), power + " has a body to give it")
		var last := 0.0
		for s in [1.0, 50.0, 51.0, 100.0]:
			var h := PowerHelper.call_up(power, s, show, who, q)
			for i in 40:
				h.tick(0.05)
				show.tick(0.05)
			_check(h._size.now > last, "%s helper is bigger at %d" % [power, s])
			last = h._size.now
			h.off()
			for i in 40: show.tick(0.25)
			await process_frame
			_check(things.call() == before, power + " helper leaves nothing behind")
	for n in 5:
		var c := PowerHelper.copy_of(n, show, who, q)
		for i in 12: c.tick(0.05)
		var off: Vector3 = c.body.pts[0] - who.pts[0]
		_check(off.length() > 1.0, "a copy stands beside them")
		for i in 15: _check(c.body.pts[i].is_equal_approx(who.pts[i] + off), "a copy moves as they do")
		c.off()


## Every power that throws nothing is in the catalog, has a stance, gets thicker with every point, and is over in time, whether it got through or not.
func _touches(show: PowerShow) -> void:
	var q := {"persona": -1, "role": "", "hidden": false, "look": {"coat": "red", "height": "tall", "build": "slim"}}
	var who := Fighter.new()
	var foe := Fighter.new()
	for f in [who, foe]: root.add_child(f)
	who.setup(0, q, Vector3.ZERO, 0.0)
	foe.setup(1, q, Vector3(0, 0, 6), PI)
	for i in 40: show.tick(0.25)
	await process_frame
	var things := func() -> int: return show.get_children().filter(func(c: Node) -> bool: return c is not AudioStreamPlayer3D).size()
	var before: int = things.call()
	for power in PowerTouch.LOOKS:
		_check(EffectWorld.catalog().has(power) and not PowerShot.KINDS.has(power), power + " is in the catalog and throws nothing")
		_check(PowerTouch.STANCES.has(PowerTouch.LOOKS[power].stance), power + " has a stance")
		var look: Dictionary = PowerTouch.LOOKS[power]
		for part in ["fly", "jet", "hit"]:
			if look.has(part): _check(FileAccess.file_exists(PowerShow.FOLDER % look[part]) and PowerShow.SOUNDS.has(look[part]) and look.has("colours"), "%s has a picture, a sound and colours for %s" % [power, look[part]])
		for what in look.get("things", []): _check(what == "cube" or ResourceLoader.exists("res://powers/looks/things/%s.res" % what), "%s has its %s" % [power, what])
		var last := 0.0
		for s in [1.0, 50.0, 51.0, 100.0]:
			for hits in [true, false]:
				var t := PowerTouch.of(power, s, show, who, foe)
				if hits: _check(t.size() > last, "%s is bigger at %d" % [power, s])
				last = t.size()
				t.go(hits, Vector3(2, 1, 6))
				if hits: t.landed([PowerTouch.TAKEN.keys()[int(s) % PowerTouch.TAKEN.size()]])
				for i in 60:
					t.tick(0.05)
					show.tick(0.05)
				_check(t.over, power + " is over")
				await process_frame
				_check(things.call() == before, power + " leaves nothing behind")
