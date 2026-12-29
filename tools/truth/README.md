# Truth check

Runs many cities, compares every story line with the world at the moment it is logged, follows every dollar, and
checks that the side panel has words for what people are doing. It never changes the city: same seed, same result.

This is a required check: nothing goes in while it fails. A new kind of event also makes it fail until somebody has read it.

Run from the top folder:

    godot --headless --path . --import
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 1 --to 25 --days 30 --out truth.json

It exits 1 if anything is wrong. About 3 seconds a city. For 100 cities, run four ranges side by side. Add `--days 90` now and then: some lines, such as a car being taken, need two months. `--above 1` sends dreams and weather.

## What it fails on
- A line the world contradicts, or that names something with nothing behind it.
- A kind of event nobody has read against the code. Read it, add a rule if it can be false, then add it to `READ`.
- Any `pay()` with `["o", 0]` on one side. Money needs a real account at both ends.
- An account that never runs out (a million dollars or more), or that has no building. That is nowhere under another name. The city budget `["c", 0]` is accepted because it really runs dry; its lowest point is printed.
- A plate or drink sold without a meal leaving the store. Meals are counted once a day: grown, stored, carried, eaten or spoiled.
- Goods that appear after the first day, other than the old part that came out of a car or a home.
- An account that does not hold what it started with plus everything the ledger moved.
- An action missing from `DOING` in `view/panel.gd`.

## What counts as fixed
- `bill`: it must follow a car or home that is really broken, use a working part that came off a shelf, and be sold by staff who are there. `fixed` needs that part, and `drives_again` needs the car to reach the place it names.
- `breakage`: `d.item` is the id of a real item.
- Other lines: make it happen, or change the words. Rules for wording read the finished sentence, so an honest rewrite passes.

## Printed in truth.json but not failed
- `away`: money that moved between a person and a place while the person was somewhere else.
- `kinds_that_lead_nowhere`: how often a later event names each kind as a cause. A low number is a hint, not proof: some events act without being named.
- `loose`: events whose first cause shares no person or place with them.

## Newer options

- `--size medium` or `--size large`: bigger cities. They are slow, so use fewer and `--days 7`.
- `--gifts 1`: hands out powers from above and starts fights six times a day. This is how rare lines get read: smashed walls, repairs, claims for damage, police and passers-by.
- It needs a city whose `start()` takes a size. It fails if any city could not be started, so a check that cannot load is never a pass.
- `--gifts 2`: any power there is, with fights out in the street beside parked cars. This is how thrown cars, flying and every power trick get read.
- `--gifts 3`: powers for people who help and for crooks, with nobody made to fight. This is how powers used in ordinary days and robberies get read.
- `--only carry,awaken`: with `--gifts 2` or `3`, hands out only powers that can do these things, so the rare ones get read.
- `--gifts 4`: brings a home down every eight days, by turns at 3 at night and at noon, so that collapses, digging out and rebuilding get read. With `--tall 1` an apartment building falls first.
- `--tall 1`: apartment buildings with upper floors, for medium and large cities.

`--gifts 5` brings down a police station whenever somebody is in its cells, at most every five days, to read the lines about prisoners.
Each version that passed has its file sums in `PASSED_<commit>.sha256`.
