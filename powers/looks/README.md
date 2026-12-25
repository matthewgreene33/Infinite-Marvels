# Power looks

Visuals and sounds for the catalog powers, in low poly. Godot 4.8, no made models.

The rule: show only what the simulation says a power did. The body acts, the power has its own shape, and whoever it reaches reacts. No icons, no rings. A power that nobody could see shows through what its owner does, or not at all.

| File | What it draws |
|---|---|
| `power_shot.gd` | Shots: fire, beams, blades. `KINDS`, and `ONLY_WITH` for powers that throw something in some uses only |
| `power_touch.gd` | Powers that throw nothing: how their owner stands, what passes over, how it takes hold |
| `power_hold.gd` | What holds somebody: ice, vines, webs, chains |
| `power_body.gd`, `beasts.gd` | What a power makes of a body |
| `power_guard.gd` | Shields and walls in a fight |
| `power_helper.gd`, `power_size.gd`, `power_air.gd` | Helpers and doubles, growing and shrinking, flying |
| `power_zones.gd` | What stays on the ground: ice, floods, darkness, light, walls |
| `power_quake.gd` | Shaking the buildings: the two-fisted slam, and the walls it brings down in pieces that stay there while the fight is watched |
| `power_deeds.gd` | Everything outside fights, on the people in the street. `SIGNS` says what somebody does with their body |
| `power_show.gd` | Plays effects from `vfx/` on the caller's clock. Each point of strength makes one 1.7% bigger |
| `power_stream.gd` | Many small pieces in one draw call |
| `power_poses.gd`, `power_wounds.gd`, `look_sounds.gd` | Poses, marks on a body, sounds |

`view/fight_scene.gd` uses most of these in fights, and `view/city_view.gd` uses the zones and the deeds.

- The effects need `addons/maneki_vfx` (MIT, keep its LICENSE). Change them in `tools/make_vfx.py`.
- `slam` cracks the road, so play it only when something really broke.
- `tools/touch_sheet.gd` makes one picture of every power in `power_touch.gd`. `tools/act_film.gd` films a staged scene, not the simulation.

    godot --headless --path . -s powers/looks/tests/run_show_tests.gd

A new catalog power needs a look in one of these files. The test says which one is missing.
