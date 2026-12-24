# Story engines (for the simulation and powers threads)

Written 24 December 2026 against `city-sim/DATA_SHAPES.md` version 1. A proposal: the thread that owns the code decides what goes in and when.
Nothing here has been run. Every number is a first guess to tune.

## The rule behind all of it

No code may ask "is this a trope?" while the city runs. Rules give people beliefs, motives and plans. A separate read-only **spotter** walks the finished event log through `causes`, matches a pattern and names it for the newspaper. If the spotter is deleted, the city must play out identically for the same seed.

Planners read the actor's own `beliefs`, `rel` and `grudges`. They never read the truth, such as who is really under a mask.

## Shared pieces

These few additions carry most of the engines.

| Piece | Shape | Why |
|---|---|---|
| Persona | `{id, name, look, person, retired}`; events done in costume carry `d.persona` | A mask is something people can know, fear and impersonate apart from its wearer. `person` is truth, for "why" and god view only |
| Identity belief | `{kind:"identity", persona, who, sure, source, clues:[event ids]}` | "I think the Lantern is Ana." May name the wrong person. Several can be held at once |
| Tie belief | `{kind:"tie", a, b, sure, source, clues}` | Who matters to whom, learned by seeing two people together. Needed before anyone can pick a hostage |
| Blame | A grudge gains `why` (`did_it`, `caused_it`, `failed_me`) and may target a persona | Lets a bystander resent a rescuer, or a family resent a hero who never came |
| Captive | `status:"captive"` plus `held_by`, `held_at`, `deadline` | Kidnapping. The captive keeps ticking, sees, hears and can try to escape |
| Flaw belief | `{kind:"flaw", persona, flaw, sure, clues}` | Weaknesses can be seen, told, sold |

Reputation should be computed from what residents believe, not stored as a second number.

### Clues to an identity

Each clue is a real event the holder saw or was told about.

| Clue | First guess at added sureness |
|---|---|
| Saw them put on or take off the mask | 0.9 |
| Recognized the voice, and already knows the person well | 0.35 |
| Same injury seen on persona and person within 3 days | 0.25 |
| Power used while unmasked, or the power's cost visible afterward | 0.3 |
| Bought or carried a distinctive piece of the costume | 0.2 |
| Same `height`, `build` and `coat` | 0.1 |
| Missing each time the persona appears (3 or more times) | 0.1 each, up to 0.3 |
| Seen in the same place at the same time as the persona | -0.6 |

Combine as `1 - product(1 - clue)` for positives, then subtract negatives. Act at `sure >= 0.6`, lower for high `temper`, higher for high `sharp`. Because matches are common in a small block, wrong guesses should happen. Log them.

## Build first

### 1. The wrong man
- **Starts:** a belief's `who` or `looks` is wrong and police act on it.
- **Choices:** suspect waits, hunts the real culprit, or flees. The real culprit confesses (honesty, `rel` to suspect), stays silent, or frames them harder.
- **Leaves:** lost job and wages, grudge against witness and police, jail contacts, possible turn to crime.
- **Needs:** almost nothing new. Wrong `looks` already exists. Needs arrest on belief, release when evidence changes, and employers who react.
- **Spotter:** `arrest(X)` caused by a belief about event E, where E's true actor is not X.
- **Passes when:** across 100 seeds some arrests are wrong, some are later corrected, and "why" on the arrest reaches the mistaken sighting.

### 2. You made me
- **Starts:** a hero's action causes harm to a third party: injury, damaged place, lost money, dead relative.
- **Choices:** forgive, sue or complain to police, spread bad word, sabotage, hire someone, study the hero, turn villain. Weigh `temper`, `loyalty`, money left, and whether the hero came back to help.
- **Leaves:** a grudge with `why:"caused_it"`. An apology or repair by the hero cools `heat`.
- **Needs:** side effects recorded as events that name the action as cause, blame on a persona, a `revenge` plan with deadline and fallback.
- **Spotter:** hostile plan by X against persona P, whose cause chain reaches harm to X caused by P during a rescue.
- **Passes when:** most victims do not become villains, a few do, and making amends measurably lowers the rate.

### 3. The mask slips
- **Starts:** an identity belief passes the holder's threshold.
- **Choices by holder:** keep quiet or lie for them (`loyalty`, warm `rel`); blackmail (`greed`); sell to someone with a grudge (needs money); tell police or news (`honesty`, dislikes masks); abduct someone tied to them (hot grudge, `nerve`, and a tie belief).
- **Choices by hero:** pay, refuse, rescue, tell the loved one first, go to police, move away, retire, spread false clues.
- **Leaves:** new identity beliefs for captive, crew and rescuers. Whoever kept the secret becomes a target.
- **Needs:** persona, identity and tie beliefs, captive status, plans `blackmail`, `sell_secret`, `abduct`, `rescue`.
- **Every abduction needs:** holding place, someone guarding and feeding, a demand that really reaches the hero, a deadline, and what the kidnapper does if it is ignored. A captive may escape, bargain, or be found by police.
- **Spotter:** `abduct(V)` whose cause chain includes an identity belief about persona P and a tie belief (P's believed wearer, V). Tag `wrong_family` when that belief is false.
- **Passes when:** no captive is held past the deadline plus one day, wrong families happen, and every step answers "why" with a real sighting or conversation.

### 4. Two alarms, one hero
- **Starts:** two dangers overlap and travel time rules out both.
- **Needs:** heroes who respond only to what they learn, honest travel time, and `failed_me` blame from people who knew the hero went elsewhere.
- **Spotter:** hero attends A while B is open, B ends in harm, and someone harmed at B later learns about A.
- **Later:** a villain can stage alarm A on purpose.

### 5. The good reason
- **Starts:** a loved one's untreated illness or debt, no money, and `rel` high enough to outweigh `honesty`.
- **Needs:** illness that worsens on a clock, a clinic that charges, and other ways out (loan, borrow from friends, sell belongings, charity) tried before crime.
- **Leaves:** if the crime is stopped, the illness carries on. The patient may blame the hero, the thief, or themself.
- **Spotter:** crime motive points to another person's need, not the actor's.

## Later engines

| Engine | Wait for | Key need | Spotter looks for |
|---|---|---|---|
| The line | jail terms and release | hero choice to spare or kill, relatives who learn of it | harm by X after persona P spared X |
| Friend on the other side | villains with personas | hostile persona events between people with high `rel` who lack the identity belief | same pair warm unmasked, hostile masked |
| Mole | factions | a cover membership, reports passed on, loyalty drifting with time spent | faction plan caused by a secret told by a member |
| Partner left behind | hero teams | `failed_me` grudge in someone holding identity, tie and flaw beliefs | ex-ally's hostile plan |
| Mantle | persona | costume as an item someone can inherit, find or steal; grudges aimed at the persona move with it | persona's wearer changes |
| Borrowed mask | persona | crime in a copied look; witnesses believe the persona did it | persona blamed for an event its wearer did not do |
| Rescue business | news, factions | a crime plan whose sponsor is the rescuer; crew can talk | rescuer paid the robber |
| Villain in city hall | elections, laws | office whose powers change police orders | office holder has unproven crimes |
| Vote against masks | news, laws | public fear built from residents' beliefs; law changes who police pursue | law caused by a mass harm event |
| Kings of the rubble | place damage, factions | claims on ruined places, scarce food and shelter | faction claims caused by destruction |

## For the powers system

- **Flaws are secrets.** The flaw is true data. Others get it only as a flaw belief from an event where it showed.
- **Costs are clues.** Give each cost a visible trace for a day or so: a limp, burnt hands, exhaustion, a big appetite, scorched clothes. This feeds The mask slips.
- **Mess is a cause.** A power use should return who and what it hurt or broke besides its target. This feeds You made me.
- **Origins stay linked.** Store the event that gave the power, so a lab accident can answer "why" for everything after it.
- **Powers can leave.** Loss, theft and inheritance feed Mantle and Partner left behind.

## Guard rails

- Cooldown on repeats: a person who fails the same plan against the same target twice must change plan or target.
- Cap active schemes per person at one. No cap on grudges, but low `heat` ones fade.
- Do not spare anyone because they matter to a story, and do not hurt anyone for that reason either.
- Report per 100 seeds: how often each pattern appears, how often it ends each way, and which one is taking over.
