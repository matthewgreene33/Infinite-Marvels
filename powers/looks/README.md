# Power looks

Visuals and sounds for every catalog power, in low poly, for the real city and the test world. Godot 4.8, no add-ons, no made models.

A look is two things combined, both listed in `looks.json`:

- **The power** gives a material (fire, ice, mind, one of 71) and an icon. No two powers share the same pair.
- **The effect** gives the gestures: what goes to the target, what happens there, what stays on the user. No two of the 116 effects share the same set.

## Draw a use

```gdscript
for look in PowerLook.from_event(event.d.look):
    add_child(look)
```

`event.d.look` is, in tiles:

```
{"power": "fire", "use": 2, "strength": 41.0,
 "did": [{"effect": "wound", "from": [x, y], "to": [[x, y], ...]}]}
```

- `did` holds only effects that really changed something, and `to` only who or what really changed. An empty `did` draws nothing.
- Leave `to` empty when only the user changed.
- Streaks, sight and echoes point toward the first target. With no target, add `"facing": [x, y]` to the entry.
- For an always-on effect, add an entry at the moment it mattered. To keep one showing, call `PowerLook.make(...)` with `lasts` at 0 and free it yourself.
- A look removes itself after 2.2 seconds. Farther than 90 meters from the camera it also shows a thin column in its color.

## Strength

Everything is measured from the strength, in `set_strength()`. Each point reaches 2.7% farther than the last (0.28 meters at 1, 3.9 at 100), and is brighter, fuller and louder. Each unlocked use adds one more band at the user's feet.

## Cost

Each layer is one draw call, moved on the graphics card. A use needs at most 22, and pieces are shared between looks.

## Files

| File | What it is |
|---|---|
| `looks.json` | Every material, icon, gesture list and power. Change looks here |
| `power_look.gd`, `look.gdshader` | Builds a look and moves it |
| `look_pieces.gd`, `look_sounds.gd` | The shapes, and one short sound per material |
| `use_report.gd` | Uses a power in the test world and reports what really changed |
| `look_stage.gd` | A small street showing the test world and one use |
| `tests/run_look_tests.gd` | The checks |
| `tools/look_film.gd`, `tools/look_sheet.gd` | Films and still pictures |

    godot --headless --path . --import
    godot --headless --path . -s looks/tests/run_look_tests.gd

A new catalog power or effect needs one line in `looks.json`. The tests say which one is missing.
