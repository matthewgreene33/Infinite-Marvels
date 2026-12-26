# Simulation data shapes (stage 1)

Owned by the thread "Build the first living city block". Version 1, 24 December 2026.
Godot 4.8 stable, plain GDScript, no nodes. If code and this file disagree, the code in this folder wins.

## Ground rules

- All ids are ints and index into the world's arrays: `world.people[id]`, `world.places[id]`, and so on. `-1` means none.
- Entities point at each other by id, never by object. That is what lets the world be saved as it is.
- One tick is **5 seconds**. A day is 17,280 ticks. Day 0 starts at tick 0, midnight. All time is stored in ticks unless named `day`.
- One tile is **2 metres**. Tile (x, y) covers metres x*2..x*2+2 east and y*2..y*2+2 south.
- One seeded random generator, `world.rng`. Nobody else may call `randf()`.
- Money is a whole number of dollars. It only moves through `world.pay(from, to, amount)`.

## Person (`sim/person.gd`)

| Field | Meaning |
|---|---|
| `id, name, pro, age` | `pro` picks pronouns: 0 she, 1 he, 2 they |
| `honesty, nerve, greed, temper, loyalty, sharp` | traits, floats 0 to 1 |
| `height, build, coat` | strings; what a witness can describe |
| `cash` | money in pocket |
| `home, job, role, shift, days_off, wage` | place ids; `shift` is start and end hour |
| `hunger, energy, fun` | 0 to 100. High hunger is bad, low energy is bad |
| `injury` | 0 (well) to 90 (down) |
| `rel` | `{person_id: warmth}`, -100 to 100 |
| `grudges` | `[{who, ev, heat, done}]` |
| `beliefs` | see below |
| `status` | `free`, `held`, `jailed` or `dead` (permanent) |
| `pos, path, act` | tile, remaining tiles, current action |
| `plan` | plan id or -1 |
| `hidden` | face covered |

There is no separate memory list: `beliefs` is what a person remembers.

## Place (`sim/place.gd`)

`id, kind, name, address, owner, cash, open, close, alarm, door, front, counter, safe`

Kinds: `home bank bar police grocery diner clinic pawnshop hardware`. There is no damage state yet, only `forced` (lock broken). Damage 0 intact, 1 damaged, 2 rubble, 3 rebuilding is agreed for later.
Rooms: `place_id * 2` is the front room, `place_id * 2 + 1` the back room (businesses only). -1 is outdoors.

## Item (Dictionary)

`{id, kind, holder, place, owner, cash, history}`. Exactly one of `holder` (person) and `place` is not -1. `owner` is the legal owner, `["p", person]` or `["l", place]`. `history` is a list of event ids. No material field yet.

## Event (Dictionary)

`{id, t, kind, who, place, causes, seen, d}`. `who` is person ids, main actor first. `causes` is ids of earlier events. `seen` is the ids of people who really saw or heard it. `d` holds facts for the text. Text is made from the event afterwards and never the other way round.

## Belief (Dictionary, inside the person holding it)

`{ev, crime, who, looks, sure, source, near}`. `ev` is the event it is about, `who` the person they think did it (-1 unknown), `looks` the description they noticed (may be wrong), `sure` 0 to 1, `source` is `saw`, `heard` or `told`.

## Plan (Dictionary)

`{id, kind, leader, crew, motive, target, mode, step, deadline, tries, ...}`. Every plan has a deadline and a fallback.

## Sight and hearing

Computed by tracing tiles: walls and closed doors block sight, windows do not. Each wall a sound crosses costs range.

## For the 3D view

The simulation moves people on tiles, not on a node graph, and will hand over:

- `world.map.to_im_map()`: this block in the `im-map` version 1 shape, plus `tiles` (`w, h, metres, data`) for exact walls and windows.
- `world.snapshot()`: `{tick, minute_of_day, people:[{id, pos:[x, z], room, act, status, hidden, look}], damage:{}, alerts:[{place, kind}]}`. Positions are metres. `pos` replaces `node/next_node/t`; interpolate between two snapshots.

Stage 1 keeps its own generator. To replace it with another map later, that map must answer: path between two points, how many walls and windows stand between two points, room and place of a point, and each place's front, counter and safe.

# Changes in stage 2 (24 December 2026)

- **Persona** (`world.personas`, Dictionary): `{id, wearer, name, coat, active, since, deeds, wrongs, visited, ev}`. The mask is separate from the person. `person.persona` is an index or -1. Someone is out in costume when `person.persona >= 0 and person.hidden`.
- **Beliefs** gained `by` (who told them), `rec_ev` (the event that gave them the belief) and `mask` (persona id, when the belief is about who is under a mask; `crime` is then -1). `source` is `saw` or `told`.
- **Person** gained `dirty` (how much of their cash is stolen). **Case** gained `arrested`, `count` (how many robbers were reported) and `end` (`solved` or `cold`; solved can be wrong).
- **Snapshot** people gained `persona` (-1 unless masked as one). `look.coat` is what they are wearing now.
- New action names in `act`: `prowl`, `swoop`, `call_on`, `deliver`, `unmask`, `own_up`.
- **Why**: `Story.new(w).why(event_id)` gives the straight line of event ids back to a first cause, newest first. `roots(event_id)` gives every first cause.
- New modules: `sim/talk.gd` (rumors) and `sim/mask.gd` (the vigilante). The world has `wake`, a speed shortcut that skips idle ticks. If you change a person from outside `step()`, set `world.wake = 0`.
- Nothing listed above version 1 was renamed or dropped.

## Added with fights and death

- **People list grows.** Someone new can move in days after a death. Ids never change and are never reused.
- **Snapshot.** Each person also has `facing`: the id of the person they are fighting, or -1. A dead person stays in the snapshot with `status` "dead" and `act` "dead" where they fell, until midnight, and then leaves it. `act` "fight" is someone in a fight, "down" is someone on the ground.
- **A fight is several events.** The fighters walk up to each other first, then trade one exchange per tick.
  - `fight_start`: who [a, b], place (-1 in the street), d {over: debt/grudge/robbery/arrest/stop/visit, tool}
  - `blow`: who [the one acting, the other], causes [fight_start id, previous event], d {move, hit, part, dmg, tool, from:[x,y], to:[x,y], small, over}. Moves: strike, dodge, shove, throw, grab, disarm, draw, shoot, flee, surrender. from and to are tiles. `small` ones are left out of printed stories.
  - `bystander`: who [the one hurt, who did it]. `breakage`: d {what, cost}. `broken_up`: who [officer, a, b].
  - `fight`: the result. d {winner, loser, how, hurt, state, blows, big, shot, bystanders}. **winner and loser are -1 when it ended with nothing settled.** `how`: gave_up, fled, pinned, down, made_point, worn_out, dead, broken_off, broken_up.
- **Death.** `death`: who [dead, killer], causes [the blow]. Then as they apply: `unmasked`, `found_body`, `blames` (who [mourner, blamed, dead]), `funeral`, `buried`, `debt_dies`, `moved_in`.
- **Plans.** A killing outside a robbery is a plan with `mode` "killing", already at `step` "done", with `killed` [ids] and `at` (tile). A robbery that killed someone has `killed` too.
- **People** also have `marks` [{part, ev, until}] (a hurt leg slows them, and witnesses may notice the limp), `died_ev`, `buried`.
- `world.fights`: one record per fight, `on` while it runs.

## Added with influence from above

Call these at any time; they take effect through the same rules as everything else.

- `world.above.weather(kind, hours)`: kind is clear, rain, storm, fog or heat. The sky also changes by itself at midnight. Snapshot has `sky`.
- `world.above.dream(person, tells, about)`: waits until that person next wakes. One dream a night each; returns false if it cannot be sent.
  - `"who", {crime: plan id, who: person id}` a face for a crime, true or not
  - `"danger", {place: place id}` something terrible will happen there
  - `"peace", {who}` and `"anger", {who}` about someone
  - `"guilt", {}` for someone who has done something
- Events: `weather` (who [], d {kind, was, sent}), `dream` (who [dreamer, person if any], d {tells, place, crime, heeded}), `stays_away`. `heeded` says whether they believed it.
- Lab crates, serums and teams come from powers/; see its own notes.

## No fake simulation (25 December 2026)

Rule: if nothing real is behind it, it is not in the city. Wherever this section differs from the text above, this section wins.

- **Money is a closed loop.** Accounts are `["p", person]`, `["l", place]`, `["i", item]` and `["c", 0]`, the city budget. `["o", 0]` is gone, and an unknown account is an error. `money_in_world()` never changes after `start()`.
  Residents pay shops and rent. The bank owns the homes and pays 75% of rent to the city as property tax. The city pays the police, the clinic staff, benefits. Shops pay 10% payroll tax. A shop pays wages out of its own till, and what it earns above its float is its owner's.
- **Removed:** customers from outside, bank top-ups, lab crates and serums, illness, newcomers (`moved_in`), `breakage`, random bills.
- **Stock.** Goods are items owned by the shop (`Setup.SHELF`). Sell with `world.off_shelf(shop, [kinds])`; {} means sold out. Nothing restocks.
- **Cars** (`world.cars`): `{id, owner, driver, spot, pos, heading, way, state: fine/broken/in_repair, color, wear, trips, ev, bill, part, item, back}`. Snapshot has `cars` in metres. `wear` counts tiles driven; the battery dies at `Things.CAR_LIFE`.
- **Homes:** `place.wear` {boiler, pipes} in hours, `place.broken` {what, ev, bill, part, item}.
- **Events:** `broke_down` (d {going, late}), `burst` (d {what, food}), `bill` (causes = the break; d {label, amt, cash, paid}), `fixed` (d {what, days}), `drives_again`, `docked`, `repossessed`, `garnished` (d {amt, to}), `vault_short`, `found_casing`, `wake`. `alibi` has d.phone: true means the witness said it on the phone.
- **Guns:** item.charge is the shots left.
- **Hours:** `life.wakes_at(p)` and `life.bed_left(p)` come from their job.

## Food and goods (sim/goods.gd)

- **Two new kinds of place** on the small map: `greenhouse` and `workshop`. The bigger maps do not have them yet and need them, or nobody there eats.
- **Food** is counted in meals. `place.food` is the store of the greenhouse, grocery, diner, bar and police station; `place.pantry` is a home's; `person.load` `{food, things, from, to, home}` is what somebody is carrying. `place.beds` is `[days watered, last day]` for each greenhouse bed; 5 days of water make it ripe. `world.goods.missing()` must be 0: every meal grown is stored, carried, eaten or spoiled. The first day starts with some food in store.
- **Goods** wear out with use (`item.used`) and become `"broken <kind>"`. They are handed in, carried to the workshop, mended (`item.mend` minutes) and carried back to a shelf. A dead battery, valve or pipe is mended the same way. So a part on a shelf need not have been there on the first day, but it was always handed in and mended.
- **Actions:** `load`, `haul`, `hand_in`. **Events:** `crop_lost`, `sold_out`, `worn_out`, `food_relief` (the city pays for food for someone who is broke). `repossessed` is gone.
- **Money:** owners cover wages from their own pocket when the till is short; savings above $400 are taxed weekly; what the city holds above $200 a head goes back to everyone alike.

## Added with bigger cities and the street around a fight

- `World.start(seed, size := "small")`: small (30 people), medium (about 108 people, 43 cars), large (about 258 people, 97 cars). check.gd and run.gd take `--size`.
- `react`: who [person, fighter a, fighter b], d {how: run | hide | watch, from [x, y], at [x, y] (where they go), call (they will phone), saw (false if they only heard it)}. Act names: run_off, take_cover, watch.
- `fight_call`: who [caller], d {sent}. `fight_law`: who [officer], d {how: steps_in | keeps_back | over}. Act name on the way: to_fight.
- `brake`: who [driver, fighter or the person lying there], d {car, at, how: "wait" | "turn back", lying}.
- `car_hit`: who [driver, person hit], d {car, at, to (where they land), harm, speed in m/s when it hit}. `down` is true if it knocked them off their feet in a fight.
- Each car in the snapshot also has `stopped` (true while it waits in the road) and `dents`. A car drives up to 12 tiles a tick.
- Fights carry `scare` (0 to 1: how bad it looks) and `crowd` (person id -> [choice, scare at that moment]).
- `world.touched`: loose things moved or broken in earlier fights. Things.near() already applies it.
- The greenhouse "driver" is now called "carrier": deliveries are made on foot.
- map: `drive_from(tile, heading, to_spot)` and `other_lane(tile, heading)`, used by cars that turn back.

## Added with claims for damage (sim/claims.gd, `world.court`, saved in `world.claims`)

- The bill is what the repair really cost. Whoever paid for it acts on it in free time, act names ask_damage, demand, hearing.
- `asks_damage`: who [asker, witness, who did it], d {how: names | face | stranger | silent, place}. For silent and stranger the asker does not learn the third name.
- `demand`: who [asker, the one who broke it], d {how: pays | agrees | refuses, amt, place, right}. `right` is false if they have the wrong person under a mask.
- `judgment`: who [judge, asker, the one accused], d {won, saw (witnesses who spoke), amt, place}. The judge is a neighbor over forty, the most honest one with no part in it.
- `city_covers`: an officer broke it on duty and the city pays. `claim_dropped`: d.why unknown | never_in | dead.
- New debt kinds: damage, judgment.

## Added with help from outside, visitors and real floors
- `World.start(seed, size, tall := false)`. `tall` adds apartment buildings to medium and large. Distances between people go through `map.apart(a, b)`, never plain subtraction. A sound loses 7 tiles for each floor.
- Person `status` can be `away`: out of town. They see, hear and do nothing, are left out of `snapshot()`, and cannot be sent a dream. Everyone who will ever visit exists from the first day, so ids do not grow because of them. `p.visitor` is true for guards and visitors.
- Car `state` can be `away` too; skip those. `snapshot()` cars have `kind` ("car", "army truck") and `riders`. People have `role` "guard", "hero" or "visitor".
- `sim/outside.gd` (`world.aid`, `world.outside`): after enough smashed walls an officer counts them and phones the next town. Up to six named guards come by truck, paid $120 a day each from the city budget. Acts: survey, phone, come_in, go_home, drive_out, ration, patrol. Events: asked_outside, outside_came, outside_left, taken_home.
- `sim/visitors.gd` (`world.guests`, `world.visitors`): people from the next town spend their own money here. Acts they use: come_in, dine, drink, browse, sell_own, treat, go_home. Events: visit and visit_over (minor unless they left scared), day_out (minor).
- New account `["t", 0]`: the purse of the next town, `world.visitors.cash`. It starts at $650 for each person in the city, is filled only by people from here who spend a day there (`day_out`), and does reach zero. `money_in_world()` includes it and still never changes.
- Shops keep back what filling their shelves costs before they pay wages (`goods.to_restock`).
- `claim_dropped` has a new `why`: `refused`. Deaths are worded from the event that caused them.

## Added with busier streets (25 December, second version)
- `sim/outings.gd`: `p.air` runs down indoors. New acts: `sit_out` (in the park or on a pavement), `break` (lunch outside, from work), `drop_in` (calling on somebody they like). A walk is `stroll` with several legs.
- `sim/beat.gd`: one car per police station, `kind` "police car", `owner` -1, `station` its place. During a round the officer's act is still `patrol`; their own car waits in `c.own`. New acts: `fetch_battery`, `fit_battery`.
- In medium and large cities nearly half the jobs go to people from another district, and most of them own a car.
- `day_out` has `d.coach`: without a car they walk to where the road leaves the city and take the coach. They come back on foot from the same place.
- `taken_home`: `who` is [the person who came, the dead]. They arrive on foot, ask at the clinic, and drive the dead person's car home if it runs. Act: `collect`. The dead who still wait are in `world.visitors.dead`.
- `visit_over` `spent` is the sum of what they really paid.

## Added with the aftermath of thrown cars (sim/wrecks.gd, `world.wrecks`; based on floors 94d40ef)

- On a car that lies there: `found` (event), `job` {by (workshop), ev, done (hours worked), city}. After the repair `rest`, `lies`, `bends`, `found` and `job` are gone and the state is "fine", in the nearest free space. A car taken apart keeps its place in the list with the state "scrapped" and spot -1: do not draw it.
- `person.lost_car`: the event that took their car, until they have another. `world.visitors.lot`: cars the next town still has for sale.
- Events: finds_car [owner] {car, state}; car_job [who asks, mender] {car, state, amt, city, note} (a note has no mender in `who`); car_mended [mender, owner] {car, amt, paid}; car_scrapped [mender, owner?] {car, got, city}; bought_car [buyer] {town, amt, car}.
- Acts: see_car, order_car, mend_car (with `of`, the car id). The mender stands beside the car, on the pavement if there is room.
- Claims can be for a car: claim.car, and `d.car` on asks_damage, demand, judgment, city_covers and claim_dropped (-1 when it is about a building).
- A mended car is driven to its space by the mender if that is more than 10 m away (act park_car).
- Drivers wait 3 ticks for a car lying in their lane, turn round if they can, and otherwise go slowly past after a minute. `car.around` then holds -1 - car id.
- day_out: `coach` is now `on_foot`. There is no coach; those without a car walk out along the road.

## Added with what follows a collapse (sim/ruins.gd, `world.ruins`; based on floors d50eef8 and fun-fights 9fa1b92)

- An entry of `world.fallen` also has: lived [[person, home]], bank, signed (event or -1), left (hours of work still to do), need / got (loads of bricks), cost, cleared (event). `state` is "heap" until the rubble is gone, then "building". When it stands again the entry is taken out and `map.raise_again` puts the tiles back.
- `ruins.rehome(p, ev)` sets p.home and returns it, or -1 if there is no bed anywhere. The stub in collapse.gd is gone. When the building stands again, those who lived there move back.
- Work: menders on their shift (the bank pays the workshop $24 an hour) and people without a job ($14 an hour), at most six at once, 7 to 17 h, not in a storm. Acts: clear, build (two hours each, in the street by the building), buy_bricks. The bank stops paying below $1,500.
- Bricks: nine tenths come out of the rubble. The rest is bought at the hardware store, and when that is sold out, somebody with a car brings loads from the next town (`world.visitors.bricks`, a finite number).
- Events: signs_for [bank clerk] {place, hours}; buys_bricks [buyer, seller] {place, amt, got, need}; brings_bricks [driver] {place, n, town, amt}; site_cleared [worker] {found, broken, cash, days}; rebuilt [worker] {cost, days}; moves_back [person].
- Claims: `claim.fell` is the collapse event and `claim.bank` the bank whose staff ask for the money. `d.fell` is true on their events.
- `is_open` is false for a fallen place. `nearest` does not look at it yet, so only homes and apartment buildings may fall for now.

## Added with the newspaper (sim/paper.gd, `world.paper`, saved in `world.press`; based on collapse 8651733)

- Medium and large cities only. Roles: editor (owner), reporter (two), printer, newspaper seller. The editor prints or does the round when nobody else can.
- `world.press`: leads, stories, editions, sheets (paper left by the press; it is never restocked). An edition: {paper, stories, ads, notices, n, sold, printed (event), day}. On a shop: `papers` {ed, n, got}. On the newspaper: `ads`, `notices` for the next edition.
- Acts: ask_station, ask_shop_news, ask_news {lead, who}, write_up, print, take_papers {to}.
- Events: press_hears [reporter, teller] {n}; tells_press [witness, reporter, named?] {how: names / silent / saw / was there, of, at}; writes_up [writer, named?] {of, at, n, right}; prints [printer] {n, stories, ads, notices}; papers_come [seller, shop] {n, amt}; takes_ad [shop, seller] {amt}; police_notice [officer, reporter] {at, amt}; answers_notice [reader] {at}; named_in_paper [reader, writer] {right, of, at}. `of` is the kind of event the story is about, `at` its place or -1.
- A reader believes the name in a story as they would a rumor (belief source "read"). An advertisement draws them to that shop for four days if it is not much further away.
- People whose nearest grocery or diner has sold out now go to the next one that has food.

## Added with shops that can collapse (sim/ruins.gd; based on newspaper c966e99)

- `collapse.FALLS` now has home, flats, bar, grocery, diner, pawnshop, hardware and newspaper. Bank, police, clinic, greenhouse and workshop still cannot fall.
- `nearest` skips fallen places, and returns one only if nothing of that kind stands. `is_open` is false for them.
- An entry of `world.fallen` also has worked [[person, slot]], boss (the owner's id, or -1 for homes), trip and tried (days), and fetched (who has come for their things). `it.coming` is gone.
- The owner borrows from the bank: `place.loan` {to, left, rate, ev}, paid back every week. Labour, cleaning up and bricks are paid with that loan.
- `person.bricks` {at (collapse), n, cost}: loads in somebody's car on the way to the site (act bring_bricks). Things dug out lie beside the site until their owner comes (act fetch_things) and takes them home (act put_away).
- Events: job_gone [worker]; bank_wont_build [owner, clerk]; signs_for [owner, clerk] with d.loan; loan_paid [owner], when the last of it is paid; back_to_work [worker]; fetches_things [owner] {n, broken}; day_out has d.errand when somebody drives over for bricks (spent 0).
- Paper is now kept per newspaper: `place.sheets`. `world.press.sheets` is gone.

## Added with suspects, old copies and bought paper (sim/paper.gd; sim/ based on shops-fall 230e7af)

- Reporters now ask whoever has been named, and people who did it with their face showing. Event suspect_says [suspect, reporter, blamed?] {how: admits / denies / blames, did_it, named, of, at}. A name that is denied needs two voices to be printed. Act: ask_suspect.
- A lead also has put [] (suspects asked) and denied []; said entries are [who, named or -1, event].
- Unsold copies go back to the newspaper: `place.old_papers` is the pile.
- `place.sheets` starts at 1200. Below 500, somebody from the paper with a car drives to the next town: day_out with d.errand and d.for ("paper" or "bricks"), `person.reams` {to, n, amt, ev} on the way back, act stack_paper, event brings_paper [who] {town, n, amt}. `world.visitors.sheets` is what that town still has.
- Greenhouses with food also supply shops whose nearest greenhouse has let them run low (below 40%).
- Visitors go home shaken only by a fight during this visit.

## Added with banks that lend to each other (sim/ruins.gd)

- A bank below $3,000 while it pays for a building borrows from another bank that has at least $7,500. The debt is in `place.loan` of the bank that borrowed, and is paid back every week. Event bank_borrows [clerk, clerk of the other bank] {from (place), amt, place (the building)}.
- Bricks are bought at the nearest hardware store that still has some, not only at the nearest store.
- People without a job but with a car can fetch bricks from the next town for $70, paid when they bring them: brings_bricks has d.wage.

## Added with clinics, banks and police stations that can fall (based on suspects 5f3276d)

- `collapse.FALLS` now has clinic, bank and police too. Only the greenhouse and the workshop cannot fall.
- An entry of `world.fallen` has city (true for these three). An officer goes to look (act sign_off) and signs: signs_for has d.city and then one person in `who`. The city pays; a bank pays for its own walls once the rubble is gone and the vault is open (site_cleared has d.vault), and pays the city back for the clearing.
- While the only bank is a heap, nobody can pay rent or loans to it. The same goes for bills of a clinic.
- `police.desk(at)` is where the police work: the nearest station that stands, or else a clinic, a bank, a workshop or a greenhouse. Use it instead of `nearest("police", at)`. Officers keep their job at the fallen station.
- Prisoners in a station that falls: escapes [prisoner] {left (days)} or new_cell [prisoner] (place is where they are taken). `person.cell` is filled while they are at large: {status, left, ev, tries, wait}. Officers look for them (act take_back): slips_away [prisoner, officer], taken_back [officer, prisoner] {days}. When a station stands again, prisoners walk over (act escorted).
- People short of money also work at a building site on their day off, for the same pay as somebody without a job.

## Added with a city that can borrow (based on law-falls 469de68)

- When building has brought the city's budget below $1,500, a bank with at least $6,000 lends it money. `world.city_owes` is {to (bank), left, rate, ev}, or empty. It is paid back every week the city can afford it. Event city_borrows [clerk] {amt}, place is the bank.

## Added with fire and powers that change buildings (sim/fire.gd, sim/brigade.gd)

- **Snapshot:** `fires` [{pos [x, z] metres, place, left}] is one entry for every burning tile (`left` is half minutes of fuel). `marks` [{kind "ice" | "wet" | "acid", pos, r (metres), place}] lie on the ground or a wall. `no_power` [place id] are buildings with burnt-out wiring: draw them dark. Walls a fire or acid has eaten are ordinary holes in `damage`.
- **What lights it:** a shot whose power has `ignite`. `freeze` leaves ice (nobody runs on it) and puts fire out, `flood` or `rain` leave water, `quench` puts fire out, `shock` burns out wiring and runs through water to whoever stands in it, `acid` eats a wall after two minutes. No robbery fight changes a building.
- **Fire:** every half minute a burning tile may take its neighbours and, rarely, jump two or three tiles to the next building. Rain and storms slow it, heat speeds it. A burned-out wall or window is smashed: billed to whoever lit it, mended like any other, and able to bring the house down. Stock and food burn once 12 tiles are alight.
- **Fire service:** a station (`firehouse`) with a captain; small towns add volunteers (`person.volunteer`), bigger ones paid firefighters. Acts `to_fire` (running), `fight_fire` (spraying, up to 9 tiles), `flee_fire`, `keep_back`.
- **Events:** `fire_starts` {at}, `burnt` {what, at}, `eaten` {what, at}, `fire_out_in` {how "doused" | "rain" | "burned out" | "frozen", tiles}, `stock_burned`, `scorched` {dmg}, `flees_fire`, `iced`, `soaked`, `acid_bites` {at, r}, `wiring_blown`, `zapped` {dmg}, `fire_call`, `fire_turnout` {to, called_in}, `fire_arrives`, `rescued`. A death in a fire has d.over "blaze".

## Added with thoughts (sim/above.gd)

`world.above.thought(person, tells, about)` returns the event id or -1. `world.above.can_think(person)` says whether to offer it: awake, not fighting, hurt down or at a fire, and no thought in the last two hours. `tells`: "who" {crime, who}, "danger" {place}, "peace" {who}, "anger" {who}, "guilt" {}, "see" {who}, "go" {place}. Event `thought` has d.heeded and d.sent; `dropped_in` follows a "see" thought when they find each other. New acts: `find_them`, `head_to`.
