extends RefCounted
## The test street: three buildings in a row along +x, with alleys between them.

const ForceSim = preload("force_sim.gd")
const Buildings = preload("buildings.gd")

const FIRST := 9.0
const DEEP := 10.0
const ALLEY := 6.0


static func build(sim: ForceSim) -> void:
	for i in 3:
		Buildings.add(sim, Vector3(FIRST + i * (DEEP + ALLEY), 0, -6.0), Vector2(DEEP, 12.0), 2 if i != 1 else 3)
