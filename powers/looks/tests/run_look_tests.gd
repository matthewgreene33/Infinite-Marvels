extends SceneTree
## godot --headless --path . -s looks/tests/run_look_tests.gd
## Every power has its own look, every use that did something is drawn, one that did nothing is not,
## and every single point from 1 to 100 looks bigger, brighter and fuller than the one before.
## Add -- 1 4 to run the first quarter of the powers, so parts can run side by side.

const MOST_LAYERS := 40

var _checks := 0
var _failed := 0


func _init() -> void:
	var looks := PowerLook.looks()
	var powers := EffectWorld.catalog()
	_same_keys(looks.powers, powers, "powers")
	_same_keys(looks.effects, EffectWorld.effects(), "effects")
	_all_different(looks.powers, "powers")
	_all_different(looks.effects, "effects")
	_check(PowerLook.make("fire", "no such effect", 50.0, Vector3.ZERO) == null, "an unknown effect is drawn")
	_check(PowerLook.from_event({"power": "fire", "use": 0, "strength": 50.0, "did": []}).is_empty(), "a use that did nothing is drawn")
	var drawn := 0
	var idle := 0
	var most := 0
	var part := OS.get_cmdline_user_args()
	var ids: Array = powers.keys()
	if part.size() == 2:
		ids = ids.filter(func(id: String) -> bool: return ids.find(id) % int(part[1]) == int(part[0]) - 1)
	for id: String in ids:
		for i in powers[id].uses.size():
			var u: Dictionary = powers[id].uses[i]
			var stage := LookStage.new()
			var did := stage.open(id, i, u.at, 0.0)
			_check(did == EffectWorld.works(id, i), "%s use %d: drawn is %s, but works is %s" % [id, i, did, not did])
			drawn += int(did)
			idle += int(not did)
			var layers := 0
			for look: PowerLook in stage.shown:
				layers += look.get_child_count()
				_check(look.effect in u.calls, "%s use %d shows %s" % [id, i, look.effect])
			_check(layers <= MOST_LAYERS, "%s use %d needs %d draw calls" % [id, i, layers])
			most = maxi(most, layers)
			stage.free()
		_grows(id, powers[id].uses)
	print("%d uses drawn, %d left out because they do nothing yet. Most draw calls for one use: %d" % [drawn, idle, most])
	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


## Every effect this power calls, at all 100 points.
func _grows(id: String, uses: Array) -> void:
	var seen := {}
	for u: Dictionary in uses:
		for effect: String in u.calls:
			if seen.has(effect) or not EffectWorld.effects().has(effect):
				continue
			seen[effect] = true
			var hits: Array[Vector3] = [Vector3(4, 0, 0)]
			var look := PowerLook.make(id, effect, 1.0, Vector3.ZERO, hits, 0.0)
			var last := look.measure()
			for s in range(2, 101):
				look.set_strength(s)
				var now := look.measure()
				for key: String in ["radius", "piece", "bright"]:
					_check(now[key] > last[key], "%s %s: %s does not grow from %d to %d" % [id, effect, key, s - 1, s])
				last = now
			look.free()


func _same_keys(a: Dictionary, b: Dictionary, what: String) -> void:
	for key: String in b:
		_check(a.has(key), "%s: %s has no look" % [what, key])
	for key: String in a:
		_check(b.has(key), "%s: %s is not in the catalog" % [what, key])


func _all_different(looks: Dictionary, what: String) -> void:
	var seen := {}
	for key: String in looks:
		_check(not seen.has(looks[key]), "%s: %s looks like %s" % [what, key, seen.get(looks[key], "")])
		seen[looks[key]] = key


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		if _failed <= 30:
			print("FAILED: ", what)
