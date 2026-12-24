# Truth check

Runs many cities, compares every story line with the world at the moment it is logged, follows every dollar, and
checks that the side panel has words for what people are doing. It never changes the city: same seed, same result.

It fails today, because the game still says things that did not happen. Until those are fixed, a failure here is a report and does not hold back a change.

Run from the top folder:

    godot --headless --path . --import
    godot --headless --path . -s tools/truth/check_truth.gd -- --from 1 --to 25 --days 30 --out truth.json

It exits 1 if anything is wrong. About 3 seconds a city. For 100 cities, run four ranges side by side.

## What it fails on
- A line the world contradicts, or that names something with nothing behind it.
- A kind of event nobody has read against the code. Read it, add a rule if it can be false, then add it to `READ`.
- Any `pay()` with `["o", 0]` on one side. Money needs a real account at both ends.
- An account that does not hold what it started with plus everything the ledger moved.
- An action missing from `DOING` in `view/panel.gd`.

## What counts as fixed
- `bill`: `causes` names the event that made it, such as the car breaking down. The check only sees that a cause is named, so the breakdown, the repair and the later use need rules of their own in `truth_world.gd` once those events exist.
- `breakage`: `d.item` is the id of a real item.
- Other lines: make it happen, or change the words. Rules for wording read the finished sentence, so an honest rewrite passes.

## Printed in truth.json but not failed
- `away`: money that moved between a person and a place while the person was somewhere else.
- `kinds_that_lead_nowhere`: how often a later event names each kind as a cause. A low number is a hint, not proof: some events act without being named.
- `loose`: events whose first cause shares no person or place with them.
