# Powers

Superpowers for the city, built from parts. Godot 4.8, GDScript, no add-ons.

| Folder | What it is |
|---|---|
| `data/parts.json` | Every part, number, limit and word. Tune here, not in code |
| `src/` | The generator (`power_generator.gd`), example people (`origin_maker.gd`) and a small test world (`power_sandbox.gd`) |
| `city/` | The module for the real city. Start with `HOW_TO_CONNECT.md` |
| `view/power_fx.gd` | Draws a power use in 3D from `event.d.fx` |
| `main.tscn` | Power Lab: one card per seed, sized for a phone |
| `tools/show.gd` | Prints powers and people as text |
| `tests/` | The checks |

Run from this folder. Run `--import` once first, so Godot learns the class names.

    godot --headless --path . --import
    godot --headless --path . -s tests/run_tests.gd
    godot --headless --path . -s tests/run_city_tests.gd
    godot --headless --path . -s tools/show.gd -- --seed 7 --count 10

`tests/check_in_city.gd` runs from the city's project instead, because it needs the real city:

    godot --headless --path . -s powers/tests/check_in_city.gd -- 1 25

The full set is 8 verbs and 7 targets. It runs only in the test world, because the city has no
fire, darkness, power supply or item material yet. The city module uses the 12 pairs that work on the
city's fields today. When the city gains a field, move that pair into `city/city_powers.gd` and add it
to `starter.cells` in `data/parts.json`. Once every pair has moved, delete the test world.

## Classic powers, gear, skills and whole heroes

- `data/heroes.json` holds 38 classic powers, 19 pieces of gear, 9 skills, 28 themed sets and 12 kinds of hero. Lists of four numbers are for tiers 1 to 4. Strength is on the 0 to 100 scale shared with `force/`.
- `data/catalog.json`: 392 known powers with uses that unlock from 1 to 100. It is made by `power-catalog/build.py`.
- `EFFECTS.md` and `data/effects.json`: the 116 effects those uses can have.
- `src/effect_world.gd`: a test world where every effect happens. `src/effect_maker.gd` is what each used effect does.
- `src/street_test.gd`: the bank robbery for anyone with catalog powers.
- `tests/run_effect_tests.gd`: tries every use and writes `data/works.json`. `tools/ladders.gd` writes `data/tried.json`, what each use did.
- `src/hero_maker.gd`: `HeroMaker.make(rng, {kind, set, tier, side}, used_names)` returns a whole hero or villain. `problems(h)` says why one is not allowed.
- `src/hero_world.gd` extends the test world with travel, locks, roofs, water, sight, dodging, armor wear, charge, tying up and power theft.
- `src/bank_job.gd` runs the same small robbery for anyone and reports what changed.
- `tests/run_hero_tests.gd` removes each number, act and special in turn and checks that the world comes out different.
- Print some: `godot --headless --path . -s tools/show.gd -- --heroes 12 --seed 7`

Rules: armored inventors, scientists and trained heroes never have powers. They buy gear with their own money, and it loses charge, breaks when hit, costs money to mend and works for whoever steals it. Weaknesses switch off powers but not gear or training.

**Not in the city yet.** All of this runs only in the test world. `city/` still uses the parts-based powers.

## Every point counts

From 1 to 100, each point makes every use of every power stronger. Its size grows (`EffectWorld.value_in(use, effect, strength)`), it takes less out of the user (`EffectWorld.effort`), and effects counted in whole people or streets also grow in time, harm or how far they knock someone off balance. `tests/run_effect_tests.gd` checks every point of every use in the catalog.
