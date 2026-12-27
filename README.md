# Infinite Marvels

A living low poly city. People have jobs, debts, secrets and grudges, some of them get superpowers,
and every event remembers what caused it. You watch from above.

![The district by day](screenshots/skyline.jpg)

## Play it on Windows
1. Get Godot 4.8 (the standard version, not .NET) from https://godotengine.org/download/windows/ and unzip it.
2. Clone this repository, for example with GitHub Desktop.
3. In Godot, choose **Import**, pick `project.godot` in the cloned folder, then press **F5**.

The first import takes a moment. To get new work later, pull in GitHub Desktop and press F5 again.

## Controls
- Mouse: left drag moves, right drag turns and tilts, the wheel zooms. Keys: WASD, Q, E.
- Touch: drag to move, pinch to zoom, twist to turn, two fingers up or down to tilt.
- Click a person, a building or a caption. Every event opens the chain of causes behind it.
- **Director** plays by itself. **Next crime** jumps to the next crime. **New city** starts another city.
- A chosen city: add `-- --seed 21` to the command line.

## Folders
| Folder | What it is |
|---|---|
| `sim/` | The simulation, and the only copy of it. `DATA_SHAPES.md` describes every field |
| `powers/` | Superpowers and who gets them. Tune them in `powers/data/parts.json` |
| `force/` | Test scene for throws, punches and blasts that break buildings. Open `force/main.tscn` and press F6 |
| `map/` | Builds the district from a seed |
| `view/` | The 3D view. It reads the simulation and never changes it |
| `tools/` | Checks and camera scripts |
| `web/` | Loading page of the browser version |
| `docs/` | Ideas and plans |

`sim/block_map.gd` is one line that points the simulation at `map/district_map.gd`.
Only the top folder may have a `project.godot`: Godot skips any folder that has its own.

## Checks
Run from the top folder. Run the import once first, so Godot learns the class names.

    godot --headless --path . --import
    godot --headless --path . -s tools/check_map.gd -- 1000
    godot --headless --path . -s tools/check_sim.gd -- --from 1 --to 100 --days 30
    godot --headless --path . -s tools/check_sim.gd -- --from 1 --to 100 --days 30 --above 1
    godot --headless --path . -s powers/tests/run_tests.gd
    godot --headless --path . -s powers/tests/run_city_tests.gd
    godot --headless --path . -s powers/tests/run_hero_tests.gd
    godot --headless --path . -s powers/tests/check_several.gd -- 1    # people with several powers
    godot --headless --path . -s powers/tests/run_effect_tests.gd
    godot --headless --path . -s powers/looks/tests/run_show_tests.gd
    godot --headless --path . -s force/tests/run_tests.gd
    godot --headless --path . -s tools/check_fights.gd -- 1 5 10
    godot --headless --path . -s tools/check_midfight.gd -- --from 1 --to 5
    godot --headless --path . -s tools/check_above.gd -- 1 4
    godot --headless --path . -s tools/check_cars.gd -- 1 3 10
    godot --headless --path . -s tools/check_thrown_cars.gd -- 1 3 strength 80 strength 80
    godot --headless --path . -s tools/check_wrecks.gd -- 3 6 12
    godot --headless --path . -s tools/check_ruins.gd -- 1 home 40 --tall    # a building falls, is cleared and stands again
    godot --headless --path . -s tools/check_ruins.gd -- 6 bar 14 --tall --scarce
    godot --headless --path . -s tools/check_collapse.gd -- 1 2 3
    godot --headless --path . -s tools/check_press.gd -- 1 4    # the newspaper: desks, press, bundles and copies
    godot --headless --path . -s tools/check_holes.gd -- 1 medium
    godot --headless --path . -s tools/check_guests.gd -- 3

What people say out loud (`sim/voices.gd`, words in `sim/lines.gd`): does everybody only say what is so and what they know?

    godot --headless --path . -s tools/check_voices.gd -- 4 4 14 small --gifts --fights
    godot --headless --path . -s tools/check_voices.gd -- 23 23 14 small --fights

How many people and cars are really out in the streets, hour by hour:

    godot --headless --path . -s tools/check_streets.gd -- 1 medium 3

Is every story line true, and does every dollar have an account? This one must pass before anything goes in, see `tools/truth/README.md`:

    godot --headless --path . -s tools/truth/check_truth.gd -- --from 1 --to 25 --days 30
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 701 --to 703 --days 12 --gifts 1
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 711 --to 712 --days 8 --gifts 2
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 721 --to 722 --days 12 --gifts 3
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 731 --to 732 --days 17 --gifts 4
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 751 --to 752 --days 17 --gifts 5
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 741 --to 741 --days 7 --size medium --tall 1

`--above 1` sends dreams every night and changes the weather at random.

Write one city's story to a file: `godot --headless --path . -s tools/run_sim.gd -- --seed 7 --days 30 --out log.txt`

Take pictures: `godot --path . -s tools/shots.gd -- <folder> 12 skyline crime why`

## Changing things
Keep each change inside the folder it belongs to, on its own branch, and run the checks before it goes in.
Commit the `.uid` files. `.godot/` and `build/` stay out.
