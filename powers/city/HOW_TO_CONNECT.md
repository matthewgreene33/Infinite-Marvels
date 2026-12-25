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
   habits.close()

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
   _ when e.kind in CityPowers.KINDS: return w.powers.tell(e.id)
   ```

4. Run `--import` once so Godot learns the class names, then run `check.gd`. Every power
   event names what caused it, so `FIRST` there needs nothing from here.

`powers.state` has int keys, so save it with `var_to_bytes` as the city already does, not as JSON.

## What each file does

- `city_powers.gd`: gives powers, uses them, ends borrowed effects, tells the story line.
- `power_teams.gd`: teams.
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

Nothing in the city causes one, because there is no lab, sender or carrier yet. When something real does, log the
event and call `habits.expose(people_ids, "lab_accident", event_id)`, or `"serum"`. Police never change, and these
powers come on top of the one in 1,000.

## Teams

`power_teams.gd` joins two people with powers when they meet, want the same thing, and know about each other. They
know if they were in the same accident, or if one saw the other use a power.

- Heroes tell each other every name they have for a robbery.
- Crooks trust each other enough that the city's own planning picks them as partners.

`powers.state.teams` is `[{side, members, ev}]`.

## Death

A person with `status == "dead"` is skipped as a user and as a target. This module never kills anyone.

## Ready to use, but nothing reads them yet

- `event.d.harmed`: people hurt besides the target.

These are for rivals, unmasking and blamed heroes in `tropes/STORY_ENGINES.md`.

## For the 3D view

`event.d.fx` is `{color, effect, shape, verb, rank, from: [x, y], to: [[x, y], ...]}`, in tiles.
`add_child(PowerFx.from_event(event.d.fx))` draws it and removes itself after 1.6 seconds.

## Gear for people without powers

`city/hero_gear.gd`, reached as `world.habits.gear`. A masked vigilante, or a robber who got away, buys one piece at a time from a staffed shop. Every piece comes off a real shelf through `world.off_shelf(shop, [kind])`, and an empty shelf means no sale. Nothing restocks and nothing is mended.

Add these to `SHELF` in `sim/setup.gd`: hardware `"smoke pellets": 3`, pawnshop `"shock baton": 2, "armored vest": 2`, and a clinic shelf `{"field kit": 4}`. The foam gun is built at home from a paint set and the magnet glove from a radio, so those two use shelves you already have.

People only buy gear when `sim/brawl.gd` has a `strength` method, which the new fights have. On the old fights this part stays off.

`sim/brawl.gd` needs four calls (branch fun-fights already has them):

```gdscript
if not w.habits.gear.fight_move(f, me, foe).is_empty(): return   # before an ordinary move; may end the fight
dmg = w.habits.gear.soften(foe, dmg, tool, f)                    # before a wound is added
w.habits.gear.mark(f, foe, ev)                                   # when that blow has its event
w.habits.gear.after_fight(f, ev)                                 # after the "fight" event
```

It uses `_blow`, `_end`, `f.held`, `f.heart`, `f.hurt`, `f.tool`, `f.last` and `f.n` from the fight.

`sim/story.gd`: a `blow` whose move is `gadget` is told by `w.powers.tell(e.id)`, and `suspects_mask` gains the reason `gear` (the seller recognizes what they sold).

Prices and odds are in `data/parts.json` under `gear`.

## Changing sides

`city/side_turns.gd`, reached as `world.habits.turns`. It needs no new calls: it reads the event log.

- **A change of heart.** Grief, jail, a false accusation, betrayal, a lost job and beatings add up on a hero. Healing, a friend's help, a killing they regret and grief add up on a villain. It takes two different kinds within 40 days. The `turned` event is caused by every one of them.
- **Mind control.** The power `control.people` borrows the victim's honesty and greed, so the city's own recruiting finds a willing partner. Time, a hard knock, the controller's arrest or death, or three signs noticed by people who love them (`acts_wrong`) end it with `came_to`. The victim gets themselves back, holds a grudge, and can name the controller to the police.

Numbers are in `data/parts.json` under `turns`. New event kinds: `turned`, `acts_wrong`, `came_to`, `power_grew`, and the gear kinds in `HeroGear.KINDS`.

## Super strength

The first catalog power in the city. `habits.gear.strength(person)` gives 0 to 100, and `sim/brawl.gd` turns it into how far a
hit sends people. When a power wakes, 40% of people also get a strength of 8 to 25, logged as `stronger` and caused by
`awakened`. This only happens in a city whose `brawl.gd` has `strength()`. Numbers: `strong_share` and `starting_strength` under `awaken` in
`data/parts.json`.

## When a vigilante becomes a hero

`city/hero_names.gd`, reached as `world.habits.names`. It needs no calls from you. A masked person with 3 good deeds is called a hero once 40% of the living people in the city saw a deed or heard of one. Word spreads only when somebody who knows talks to somebody who doesn't.

`world.habits.names.is_hero(persona_id)` says whether the title holds now. It ends when they stop wearing the mask. People take it back out loud (`hero_no_more`) only if they killed someone, hurt the wrong person or changed sides.

New event kinds: `told_of_mask`, `called_hero`, `hero_no_more`. `world.powers.tell(id)` gives their lines. The numbers are in `data/parts.json` under `hero_name`.
