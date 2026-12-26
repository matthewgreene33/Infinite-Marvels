# Force Lab

Throws, punches and power blasts that send people flying and break buildings. Godot 4.8, no add-ons.
A test scene for now. Owned by the thread "Prototype hits that smash through buildings".

| Folder | What it is |
|---|---|
| `sim/force_sim.gd` | Decides everything: flight, what breaks, who is hurt. No nodes, no physics engine |
| `sim/buildings.gd`, `sim/street.gd` | Buildings made of chunks, and the three-building test street |
| `view/` | Draws it: ragdolls, rubble, dust and sound. Never changes the result |
| `main.tscn` | Buttons for the attack, the strength and the seed. Open it in Godot and press F6 |
| `reel.gd` | The filmed version: `-- --reel`, or `-- --reel --shot 2` for one shot |
| `tests/run_tests.gd` | The checks: `godot --headless --path . -s force/tests/run_tests.gd` |

## The rule

Launch speed = push / body weight. Everything the body goes through costs energy; it stops where the energy runs out.

Strength runs from 0 to 100, and `ForceSim.push_for(strength)` turns it into a push. The powers folder decides how strong a power is.

| Strength | What a throw does to an ordinary 80 kg person | Checked on |
|---|---|---|
| 0 | an ordinary shove, about 5 feet | 1 seed |
| 2 | 20 feet | 40 seeds |
| 10 | slams them into a wall 9 metres away: it cracks and holds, they go down | 40 seeds |
| 30 to 40 | through the wall, stops in building 1 | 20 seeds |
| 60 to 70 | stops in building 2 | 20 seeds |
| 90 | reaches building 3 | 20 seeds |
| 100 | through all 3 buildings | 40 seeds |

In between, the seed decides. Punches add injury at once. Blasts weaken with distance and also hit walls. A flying body knocks over people it hits.

## Using it from the simulation

```gdscript
var f = ForceSim.new(world.rng.randi())
f.building_chunks.append([])                  # building 0; then f.add_chunk(0, middle, size, "brick", wall_id)
var id = f.add_body(feet_in_metres, 80.0, 1.0)  # weight kg, tough: 1 ordinary, 60 for a brute
f.throw(id, ForceSim.push_for(100), Vector3(1, ForceSim.lift_for(100), 0))   # or punch(...), or blast(origin, aim, push)
f.resolve()                                   # the whole flight, inside one city tick
f.result(id)     # {feet, distance, injury, down, dead, walls, buildings}
f.events         # what happened, in order, with chunk ids; the view plays these back
f.c_broken       # 1 for each broken chunk: the only building state that needs saving, with c_hp for cracks
```

Injury uses the city's scale: 90 is down. Past 250 `dead` is true; that number is a guess to tune.

## Project settings

`view/` was built with Jolt physics, 120 physics ticks and physics interpolation on. Rubble is on collision layer 2 and hits layer 1.
`sim/` needs none of it. The project turns Jolt on. `main.gd` sets the other two, so they apply only to this scene.

## Known limits

- A chunk falls only when nothing joins it to the ground. Weight is not worked out, so a building on one brick stands.
- A blast goes through walls: it does not check what is in the way.
- Walls must line up with x, y or z.
- A fall is worked out for one attack at a time. Resolving a strength 100 throw took about 55 ms on the test machine.
- Cars, trees and the background cannot break. Speed on the target laptop has not been measured.
