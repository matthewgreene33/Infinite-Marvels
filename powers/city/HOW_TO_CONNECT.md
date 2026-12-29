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

A power that wakes by itself goes to one living person in `awaken.people_per_power` (20, never fewer than `at_least` in a town), and never to
fewer than one per city. So a block of 30 has at most one, and a city of 5,000 has about five. When a
holder dies, another person can wake one. Heroes and villains follow the same rule: what a person wants decides
which kind of power they get.

## Accidents and serums

Nothing in the city causes one, because there is no lab, sender or carrier yet. When something real does, log the
event and call `habits.expose(people_ids, "lab_accident", event_id)`, or `"serum"`. Police never change, and these
powers come on top of that number.

Every new city also starts with some of that room filled (`awaken.start_share`): one person who wants to help, one who
wants money or control, then whoever comes, each logged as `has_power` on day 0. Anyone with a power who wants to help
and has the nerve gets the city's own mask (`_mask`), so they patrol at night. `awaken.start_share = 0` turns this off.
Old saves are left alone. `sim/mask.gd` needs one line (in common_powers.diff, already in branch common-powers), or ordinary vigilantes would never start while a hero with a power is out.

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

## Known powers from the catalog

`city/known_powers.gd`, reached as `world.habits.known`. It needs no calls from you. 7 in 10 people who wake a power get one from `data/catalog.json` at a strength from 5 to 45, and the rest get an invented mix as before (`known_share` and `known_strength` under `awaken` in `data/parts.json`).

Someone has every use they have unlocked that the city can really show. Each time a use works they gain one point of strength, which makes it stronger, easier on them, and now and then unlocks something new. The effects that count are in `DOES`; add one there only when the city really has what it changes. `data/city_powers.json` lists the powers and uses this gives. Strength and toughness count only when `sim/brawl.gd` has a `strength` method.

A `power` event from one of these has `d.known` (the id) and, if it changed anything, `d.look` for the 3D view:

```
{"power": "teleport", "use": 1, "strength": 24.0, "did": [{"effect": "teleport", "from": [x, y], "to": [[x, y]]}]}
```

A blow that toughness softened has `d.shrugged` (the harm it stopped) and `d.guard`, a look with `who` for the person who was hit. New event kind: `healed_fast`. Fog and rain set `world.sky` with the power as the cause, so `world.above.blame()` finds it.

To let robbers be put to sleep, `sim/world.gd` needs two small changes. They fall asleep where they stand, so their act is `down` with `asleep` set:

```gdscript
func asleep(p: Person) -> bool:
	return (p.act.get("k", "") == "sleep" or p.act.get("asleep", false)) and p.path.is_empty()

# in snapshot(), so that the panel does not say they are hurt:
"act": ... else "sleep" if asleep(p) else p.act.get("k", ""),
```

Without the first one the power does nothing to robbers. `city/fight_patch.diff` already has both.


## Powers in fights

`city/fight_powers.gd`, reached as `world.habits.fight`. `habits.gear.fight_move` already asks it, so the fights need no new call. `city/fight_patch.diff` holds the small changes it needs in `sim/brawl.gd`, `sim/story.gd` and `tools/check_sim.gd` (made against branch street-fight at cd4b540, apply with `patch -p1`):

- `_wound` takes a ready-made push in `more.force`, and kills with a power only when the harm adds up to it.
- `slips(foe)` lowers the odds of hitting someone fast, `extra_tiles(me)` adds super speed to a run, and `reach(f)` lets two people with powers fight at a longer distance.
- A `blow` whose move is `power` is told by `world.powers.tell(id)`, and `gift` needs no cause. What a missed shot breaks is a `smashed` event with `d.power` and only the shooter in `who`, and `world.powers.tell(id)` gives its line.

`world.habits.gift(person, id, strength, choice)` gives somebody a power from above and logs it as `gift`. `choice` is protect, revenge, profit or rule.

A shot is a `blow` event with move `power`:

| Field | What it holds |
|---|---|
| `beat` | the second of the fight |
| `hit`, `dmg`, `metres` | whether it landed, the harm, how far it threw them |
| `known`, `power` | the catalog id, and the effects in this shot |
| `look` | what to draw. `from` is where it started, `to` where it ended, also on a miss |
| `struck` | what it really met: `people` (ids) and `broke` (`what`, `at`) |

Blows made with super speed are ordinary `strike` moves with `known`, `look` and `flurry` (0 for the first blow of that second). What toughness stopped is in `shrugged`, and its look in `guard`, with `who`.

`powers/tests/check_fight_powers.gd` runs these fights. Add an id and strength for each side, and `tell`, to read one.

## Speed, pushes and fire (25 December)
- Running, metres a second, from KnownPowers.run_speed(): 5 at strength 1, 12 at 30, 30 at 50, 102 at 72, 537 at 100. An ordinary run is 4.
  Fleeing, chasing and hurrying to help use the same speed outside fights.
- A runner brakes before they hit someone, because their own body takes the same knock: FightPowers.hits_at() is 8 at 30,
  23 at 72 and 57 at 100. Only that speed goes into the push.
- A shot's push is KnownPowers.shot_push(). An ordinary person hit by an energy bolt slides about 4 m at 30, 12 at 40, 32 at 50.
  From about 70 only walls stop them. Bursts push 0.8 of that, flames 0.12.
- A burst also pushes bystanders. Their "bystander" event then has metres, from (tile), stop (metres) and down, as a blow has.
- Fire can set clothes alight: the blow has d.alight. powers.state.burning is {person: {by, ev, since, dmg, hot}}.
  "fire_out" {dmg, ticks, rain} says when it ends. Buildings and cars do not burn yet, so no story line says they do.

## Flight (25 December)
Rules in city/flying.gd. It needs the lines in city/flight_patch.diff (sim/brawl.gd, story.gd, world.gd, made against
street-fight 4ebef60) and the roofs of map/roofs.gd. Take the patch and the new files together. Without roofs in the map, nobody can fly.
- `powers.state.up` is {person: metres above the street}. Nobody on the ground is in it. It is saved with the rest.
- `snapshot()` gives those people `high`.
- Track entries get the height as a third number from the first flight in that fight on.
- Speed is Flying.speed(): 1 m/s at strength 1, 7 at 30, 22 at 50, 80 at 72, 400 at 100. Flying.ceiling() is 1.5 m plus 0.3 m per point.
- "fight_move" notes: take_off, climb, land {roof}, circle, fly_off, lift, swoop (a grab that fails). All have `up`, and `from_up` where they moved up or down.
- Blows: `power` holds "fly". `dive` is a hit from above. "throw" in `power` is a ram, from strength 75. A dive brakes like a runner.
- `drop` is a move of its own: `loose` if the other one broke free. `fall` is the landing speed in m/s, `from_up` where the fall began,
  `up` where it ended if that is a roof.
- Fists reach 2 m up or down. Shots, thrown things and guns reach anyone in plain sight.
- Most people do not drop anybody from above 4.5 m. A bad temper with little conscience drops them from as high as they can fly.
- Not there yet: flying to work or away from the police in a straight line, and a way down for a body left on a roof.
- Tests: powers/tests/check_flying.gd -- FIRST LAST [ID STRENGTH ID STRENGTH] [tell]

gift() now returns -1 and does nothing if the power could do nothing here at that strength.

## Tricks in fights (25 December, batch 1)
`city/fight_tricks.gd` carries out 38 more effects. It needs the lines in `city/tricks_patch.diff` (world.gd, crime.gd, death.gd, story.gd, made
against street-fight ac16d9b). Without them these powers stay switched off.
(Since 25 December 09:35 the patch is made against the shared city in /mnt/project-files/city-sim, with visitors and upper floors.)
- A blow with move `power` gets `did_to`: the effects that took hold. "grip" costs them a second or two, "hold" ends the fight as `held`,
  "kept_out" means something guarded them. `sent` is metres for teleport_other, `taken` a thing knocked away, `lost` the power taken, `broke` what shook loose, `ran` who fled.
- A blow that meets a guard gets `stopped` {effect: harm} and `stopped_by`. `back` is harm that came back at the one who struck.
- "fight_move" notes: guard_up {effect, known, strength, value, look}, slips_out, swings_wild {fooled}.
- Lasting states, saved in `powers.state`, all {person: {until, ev, ...}}: stuck {kind, by, hard}, poison, blind, deaf, unseen, away (powers out of reach).
  They end with got_free {how: time, strength or help}, poison_out, sees_again, hears_again, seen_again, power_back.
- Somebody held has act {"k": "down", "held": kind}, so the police and everybody else treat them as down.
- New ends of a fight: `held` and `sent_away`. A poisoning can kill: over is "poison".
- Reach: KnownPowers.from_afar(id). Everybody else has to be at arm's length.
- Tests: powers/tests/check_tricks.gd -- FIRST LAST [tell] [EFFECT ...]. PROGRESS.md lists what works and what comes next.

## Powers in everyday life (25 December, batch 2)
`city/life_tricks.gd`, reached as `world.habits.life`. The same `city/tricks_patch.diff` holds its lines (made against street-fight ac16d9b).
- One event kind, `uses_power`: who = [user, others...], d {known, effect, strength, look, ...}. It always has a cause. `powers.tell(id)` gives the line.
- Senses only find what is really going on. A name only comes from who really did it, and becomes an ordinary belief, so tips, police and grudges work as usual.
- `look_into` is a new thing somebody does: they walk to where a crime happened. `habits.life.finish()` ends it.
- "called" has two new values for how: `power` and `foresaw`.
- `powers.state`: zones [{kind: dark, light or silent, at, r (tiles), until, ev}], barriers [{kind, tiles [{at, was}], until, ev}], hasted, lent, made, expects.
  A barrier is real: its tiles are SOLID until the "way_clear" event, and everybody has to walk round.
- `death.die()` first asks `habits.life.cheats_death()`. If a power will not have it, they lie "down" and asleep with stuck.kind "death" until they get up.
- Coming down from a height takes time now: "came_down" {how: flies or climbs}, and `climb_down` is what somebody on a roof is doing.
- Burning people in a fight lose three seconds to rolling. "fire_out" has `rolled` and `quenched`.
- Tests: powers/tests/check_moments.gd -- FIRST LAST, and powers/tests/check_life.gd -- FIRST LAST [tell] [EFFECT ...].

## Moving, changing and copying (25 December, batch 3)
- Made and tested against the shared city of 25 December 09:35, on one floor and tall. Visitors never wake a power.
- fight_move notes: `leaps_off` and `climbs_off` {from, to, metres}: gone over the roofs, and the fight ends as `fled`.
- guard_up also has wall, helper, double and read_power. A helper strikes by itself: a blow with power ["helper"].
- New `did_to`: copy_power, anger, age_other, shrink_other, change_thing, move_thing, animals.
- uses_power in the city: leap, climb, flood, storm, machine, tunnel. `climbing` and a flood zone slow people through `habits.life.pace()`.

## The rarest powers (25 December, batch 4). Every use of all 392 powers now has something real behind it
`city/deep_tricks.gd`, reached as `world.habits.deep`. `city/tricks_patch.diff` now also touches brawl.gd (skill), crowd.gd (a driver who
swerves), life.gd (the clinic treats poison and fever) and above.gd (a new sky, `snow`, and dreams that somebody sent).
- New event kinds, all told by `powers.tell(id)`: well_again {clinic, amt, paid}, caught_it, luck_turns, mishap, came_back, set_down {there}.
  poison_out and well_again say `clinic` only after a real "treat" visit, with staff and a bill.
- New `did_to` in fights: sickness, curse, tempt, slick, banish, swap_power, peace. New harm: judge, pay_in_blood {paid}. `held` names what
  took hold. `everyone` lists the others a blow reached.
- `powers.state`: ill, immune, cursed, banished, folded, carried, adapted, taught. New zones: slick, peace. stuck.kind can be empty or carried.
- Somebody banished has status "away", like people out of town, and comes back where they were.
- change_past gives a theft back: the money returns to the till, the case closes with end "undone", and only the user still has a belief about it.
- Burning people stop and roll: `habits.life.pace()` is 0 for them. fire_out says `rolled` only if they did.
- Lines give distances in feet.
- Tests: check_moments.gd (each rare power set up on purpose), check_every.gd -- 0 391 (each power once, in a fight and a day of
  life), check_many.gd -- FIRST LAST DAYS (a third of the city has a strong power).
- `tools/build/finish_catalog.py` holds the effects for the 181 uses that had none. Run it again if the catalog is rebuilt.
- The two patches hold only what is still missing: `tricks_patch.diff` for the shared city of 25 December 15:05, and
  `tricks_patch_fun_fights.diff` for branch `floors` at 13ef4bb (`patch -p1`).
  - police.gd, story.gd: calls made by thought ("mind").
  - crime.gd: a witness keeps `real`, how the person looked at that moment (only `recall` reads it), and somebody in another's shape is
    recognised as the person whose face they wear (`recognised` gets d.right). story.gd has the line for it.
  - world.gd snapshot: `look` gets `as` (whose face) and `role` while somebody is in another's shape. view/figure.gd dresses them as that person.
  - view/panel.gd: words for `warn`, `lift`, `run_to` and `go_to_them`.
- Changed files since 10:45: city_powers.gd, deep_tricks.gd, life_tricks.gd, power_habits.gd, sim_link.gd, tests/check_moments.gd.
- New event kinds: `warned` (somebody phones the police about what they know; d.body says whether it is about a body) and `police_ready`
  (an officer sets off at once because of that call).
- A power's sleep now holds until its minutes are over (state.stuck, kind "sleep"). Noise does not end it.
- A car carried by `move_car` has state "lifted", spot -1 and "from" until the street is clear, then it parks again.
- Copy the folder without `project.godot`.
- 25 December 19:30: only deep_tricks.gd and tests/check_moments.gd changed (`can_catch`: nobody is said to fall ill while immune).
  flying.gd is GitHub's newer version. Branch fun-fights at 06ff817 already has every line of both patches.

## Several powers on one person

`powers.state.known[person]` still reads as before: `id` and `strength` are their main power. Up to three others are in
`more: [{id, strength, ev, source}]`, and `does` covers all of them together. Never pair `known.id` or `known.strength`
with an effect. Ask instead:

- `KnownPowers.each(k)`: all their powers, the main one first, each with id, strength and ev.
- `KnownPowers.by(k, "fly")`: the power that gives that effect, at its own strength.
- `KnownPowers.one(k, id)`: that one power (the main one if they do not have it, so compare the id).

Where they come from: some wake with a set that fits together (`awaken.set_share`, `set_sizes`; the event has `d.more`).
`habits.expose()`, and living through a hard hit from a strong power, can change somebody who already has one: an event
`second_power` (`d.known`, `d.strength`, `d.had`) or `power_surge` (`d.known`, `d.from`, `d.strength`). `d.source` is
"lab_accident", "serum" or "power_shock". `habits.gift_more(who, id, strength)` gives one from above.
The lines needed in sim/ and view/ are in several_powers.diff, made against branch common-powers 69a56ea.
Test: `powers/tests/check_several.gd`.
