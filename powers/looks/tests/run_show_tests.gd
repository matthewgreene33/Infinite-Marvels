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
		_check(PowerShow.SOUNDS.has(name) or name == "scorch", name + " has a sound")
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
	print("%d checks, %d failed" % [_checks, _failed])
	quit(mini(_failed, 1))
