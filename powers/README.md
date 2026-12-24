# Powers

Superpowers for the city, built from parts. Godot 4.8, GDScript, no add-ons.

| Folder | What it is |
|---|---|
| `data/parts.json` | Every part, number, limit and word. Tune here, not in code |
| `src/` | The generator (`power_generator.gd`), example people (`origin_maker.gd`) and a small test world (`power_sandbox.gd`) |
| `city/` | The module for the real city. Start with `HOW_TO_CONNECT.md` |
| `view/power_fx.gd` | Draws a power use in 3D from `event.d.fx` |
| `main.tscn` | Power Lab (open it and press F6): one card per seed, sized for a phone |
| `tools/show.gd` | Prints powers and people as text |
| `tests/` | The checks |

Run from the top folder of the repository. Run `--import` once first, so Godot learns the class names.

    godot --headless --path . --import
    godot --headless --path . -s powers/tests/run_tests.gd
    godot --headless --path . -s powers/tests/run_city_tests.gd
    godot --headless --path . -s powers/tools/show.gd -- --seed 7 --count 10

`tests/check_in_city.gd` runs from the city's project instead, because it needs the real city:

    godot --headless --path . -s powers/tests/check_in_city.gd -- 1 25

The full set is 8 verbs and 7 targets. It runs only in the test world, because the city has no
fire, darkness, power supply or item material yet. The city module uses the 12 pairs that work on the
city's fields today. When the city gains a field, move that pair into `city/city_powers.gd` and add it
to `starter.cells` in `data/parts.json`. Once every pair has moved, delete the test world.
