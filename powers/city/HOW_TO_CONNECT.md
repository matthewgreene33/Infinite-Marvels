# Connecting powers to the city

Written against `city-sim` stage 2 (24 December 2026) and run inside a private copy of it.
If a later stage changes a field listed here, change `sim_link.gd` or `power_habits.gd`.

## Steps

1. Copy `data/`, `src/`, `city/` and `view/` side by side into one folder of the project, such as `powers/`.
   Leave `project.godot` behind: Godot skips any folder that has its own.
2. In `sim/world.gd`:

   ```gdscript
   var powers: CityPowers
   var habits: PowerHabits

   # at the end of _init()
   powers = CityPowers.new(SimLink.new(self))
   habits = PowerHabits.new(powers)

   # in close()
   powers.link.world = null
   habits.w = null

   # in step(), after mask.step()
   habits.step()

   # and further down, so a sleeping city wakes for it
   wake = maxi(tick + 1, mini(crime.due, habits.due))

   # in save_state(), before the return
   s.powers = powers.state.duplicate(true)

   # in load_state(), after the PLAIN loop
   powers.state = s.powers
   ```

3. In `sim/story.gd`, first in `match e.kind`:

   ```gdscript
   "power", "awakened": return w.powers.tell(e.id)
   ```

4. Run `--import` once so Godot learns the class names, then run `check.gd`. It needs no new root
   kinds in `FIRST`: every power event names the event that woke the power or the crime it answers.

`powers.state` has int keys, so save it with `var_to_bytes` as the city already does, not as JSON.

## What each file does

- `city_powers.gd`: gives powers, uses them, ends borrowed effects, tells the story line.
- `power_habits.gd`: decides who wakes a power and when they use it. It reads only events, plans, cases and beliefs.
- `sim_link.gd`: the only file that knows how `world.gd` works.
- How often powers wake, what can push someone and who gets which kind: `awaken` in `data/parts.json`.

## What reacts

| Power | City field it changes | Who reacts today |
|---|---|---|
| move self | `pos`, `path`, `trail` | A robber gets home before the chase |
| move metal | item `holder`, plan `tool` | A robber loses the weapon and its threat |
| break people | `injury`, `hurt_ev`, `rel`, `grudges` | Slower escapes, the clinic, payback |
| heal self, heal people | `injury` | Clinic bills, who can work |
| break metal | place `forced`, plan `phase` | A break-in that skips the two minutes on the doorstep |
| break electricity | place `alarm`, for a while | No alarm, so no police |
| copy people | `height`, `build`, `coat`, for a while | Descriptions fit the wrong person |
| break, change memory | `beliefs` | Witnesses have less, or something false, to tell |
| copy, sense memory | `beliefs`, `wants_tip` | They walk into the police station with a name |

`forced` alone changes nothing in the city yet, which is why break metal also moves the plan along.

## How rare powers are

A power that wakes by itself goes to one living person in `awaken.people_per_power` (1,000), and never to
fewer than one per city. So a block of 30 has at most one, and a city of 5,000 has about five. When a
holder dies, another person can wake one. Heroes and villains follow the same rule: what a person wants decides
which kind of power they get.

## Accidents and serums

When the city has an event for one, log the event and then call:

```gdscript
habits.expose(people_ids, "lab_accident", event_id)   # or "serum"
```

Each person has a 50% chance to change (a fourth argument sets it). These powers come on top of the
one in 1,000, so one accident can make a team, or a team and its enemy. Nothing calls this yet.

## Death

A person with `status == "dead"` is skipped as a user and as a target. This module never kills anyone.

## Ready to use, but nothing reads them yet

- `powers.secrets_about(who, about)`: flaws this person has learned, and the event that taught them.
- `event.d.harmed`: people hurt besides the target.

These are for rivals, unmasking and blamed heroes in `tropes/STORY_ENGINES.md`.

## For the 3D view

`event.d.fx` is `{color, effect, shape, verb, rank, from: [x, y], to: [[x, y], ...]}`, in tiles.
`add_child(PowerFx.from_event(event.d.fx))` draws it and removes itself after 1.6 seconds.
