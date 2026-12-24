extends SceneTree
## godot --headless --path . -s tests/run_tests.gd

const ForceSim = preload("../sim/force_sim.gd")
const Street = preload("../sim/street.gd")

const FEET := 3.28084
const FLAT := Vector3(1, 0.02, 0)
const HIGH := Vector3(1, 0.7, 0)
var bad := 0


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var far: Array = []
	var through: Array = []
	for s in 40:
		far.append(one(s, 1, HIGH, "throw", 80.0, false).distance * FEET)
		through.append(one(s, 4, FLAT, "throw", 80.0, true, 60.0))
	print("super strength throws, feet: %.1f to %.1f" % [far.min(), far.max()])
	check("super strength throws about 20 feet", far.min() > 17.0 and far.max() < 23.0)
	check("rank 4 goes through all 3 buildings on every seed", through.all(func(r): return r.buildings == 3))
	print("rank 4 distance m: ", through.map(func(r): return int(r.distance)), " walls: ", through.map(func(r): return r.walls))
	print("rank 4 injury, tough 60: ", through.map(func(r): return int(r.injury)))
	for kind in ["throw", "punch"]:
		for rank in 5:
			print(kind, " rank ", rank, " at buildings: ", one(7, rank, FLAT, kind, 80.0, true))
	check("the same seed gives the same result", print_of(7) == print_of(7))
	check("another seed gives another result", print_of(7) != print_of(8))
	var light: Dictionary = one(7, 1, HIGH, "throw", 55.0, false)
	var heavy: Dictionary = one(7, 1, HIGH, "throw", 130.0, false)
	check("a lighter person flies further", light.distance > heavy.distance * 2.0)
	check("a tougher person is hurt less", one(7, 4, FLAT, "punch", 80.0, true, 60.0).injury < one(7, 4, FLAT, "punch", 80.0, true).injury / 20.0)
	check("an ordinary shove breaks nothing", one(7, 0, FLAT, "punch", 80.0, true).walls == 0)

	var sim := ForceSim.new(3)
	var near := sim.add_body(Vector3(3, 0, 0))
	var distant := sim.add_body(Vector3(9, 0, 0.5))
	var behind := sim.add_body(Vector3(-3, 0, 0))
	sim.blast(Vector3(0, 1.3, 0), Vector3.RIGHT, ForceSim.PUSH[2])
	sim.resolve()
	check("a blast hits near people harder", sim.result(near).injury > sim.result(distant).injury and sim.result(distant).injury > 0.0)
	check("a blast misses people behind it", sim.result(behind).injury == 0.0)

	sim = ForceSim.new(3)
	var a := sim.add_body(Vector3.ZERO)
	var stander := sim.add_body(Vector3(4, 0, 0))
	sim.punch(a, ForceSim.PUSH[2], FLAT)
	sim.resolve()
	check("a flying body knocks over a bystander", sim.result(stander).injury > 0.0)

	sim = ForceSim.new(5)
	Street.build(sim)
	sim._shaken = {0: true, 1: true, 2: true}
	sim._drop_loose()
	check("an untouched building stands", sim.events.is_empty())
	for id: int in sim.building_chunks[0]:
		if sim.c_pos[id].y < 1.0:
			sim._break(id)
	sim._drop_loose()
	check("a building with no ground floor walls falls", sim.building_chunks[0].all(func(id): return sim.c_broken[id] == 1))
	check("an ordinary person dies from a rank 4 throw", one(7, 4, FLAT, "throw", 80.0, true).dead)
	check("super strength does not kill", not one(7, 1, HIGH, "throw", 80.0, false).dead)
	sim = ForceSim.new(7)
	var t1 := Time.get_ticks_usec()
	Street.build(sim)
	var t2 := Time.get_ticks_usec()
	sim.add_body(Vector3.ZERO)
	sim.throw(0, ForceSim.PUSH[4], FLAT)
	sim.resolve()
	print("ms to build the street: %.1f, ms to resolve a throw through it: %.1f" % [(t2 - t1) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0])
	print("chunks in the street: ", sim.c_pos.size(), ", time ms: ", Time.get_ticks_msec() - t0)
	print("ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(bad)


func one(s: int, rank: int, aim: Vector3, kind: String, weight: float, buildings: bool, tough := 1.0) -> Dictionary:
	return run(s, rank, aim, kind, weight, buildings, tough).result(0)


func run(s: int, rank: int, aim: Vector3, kind: String, weight: float, buildings: bool, tough := 1.0) -> ForceSim:
	var sim := ForceSim.new(s)
	if buildings:
		Street.build(sim)
	sim.add_body(Vector3.ZERO, weight, tough)
	if kind == "throw":
		sim.bodies[0].pos.y = 2.0   # held overhead
	sim.call(kind, 0, ForceSim.PUSH[rank], aim)
	sim.resolve()
	return sim


func print_of(s: int) -> int:
	return run(s, 4, FLAT, "throw", 80.0, true).fingerprint()


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "FAIL  ", what)
	bad += int(not ok)
