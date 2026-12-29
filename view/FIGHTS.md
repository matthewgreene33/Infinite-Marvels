# Fights

`sim/brawl.gd` decides, `view/fight_scene.gd` shows.

- A tick is five seconds. While a fight is on, `brawl.step()` plays five one second beats inside it, always from `world.rng`.
- On each beat both people choose: close in, circle, break off, run, grab a loose thing (`sim/loose_things.gd`), hit, clinch, throw, pin, shout for help.
- Every hit goes through `sim/push.gd`. The event holds `push`, `v` (m/s), `metres`, `speed` (how fast the attacker was running), `down` and `into`.
- `f.track` holds where everybody was on each beat of the last tick. Each event's `d.beat` says when it happened.
- `fight_move` events are running, doors, shouting and picking things up. The story log skips them.
- Gear: `brawl.gd` calls `w.habits.gear` if it is there: `fight_move`, `soften`, `mark`, `after_fight`, and `strength(person)` from 0 to 100 if it exists.
- Guns: an item's `charge` is the shots left. Without one, a pistol never runs out.

Checks: `tools/check_sim.gd`, and `tools/check_fights.gd -- 1 30 16`, which plays fights in the view and compares them with the events.
