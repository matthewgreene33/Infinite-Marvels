# Effects a power use can have

Put one of these words in `effect`. Leave it empty if nothing fits, and say in `does` what should happen.
`value` may be left out: it then grows with the level, from the first number to the second.

**On** means always working. **Use** means it happens when they use it.

## Getting around

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `fly` | On | Flies over walls, roofs, water and blocked streets | streets per minute | 2 to 600 |
| `speed` | On | Moves faster than anyone on foot, and acts first in a fight | streets per minute | 2 to 800 |
| `climb` | On | Gets up walls and onto roofs | streets per minute | 1 to 4 |
| `leap` | On | Jumps onto roofs and over blocked streets | streets per jump | 1 to 20 |
| `swim` | On | Crosses deep water | streets per minute | 1 to 20 |
| `phase` | On | Goes through locked doors and walls | part of each blow that passes through, 0 to 1 | 0.1 to 0.95 |
| `teleport` | Use | Is somewhere else at once | streets | 1 to 80 |
| `teleport_other` | Use | Sends someone else away | streets | 1 to 80 |
| `carry` | Use | Takes someone along to where they are going | streets | 1 to 20 |
| `tunnel` | Use | Digs a way into a building that anyone can use | minutes it stays open | 10 to 100000 |
| `soft_landing` | On | Being thrown or falling does less harm | share stopped, 0 to 1 | 0.3 to 1 |
| `portal` | Use | Opens a way between two places that anyone can use | minutes it stays open | 1 to 600 |

## Body

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `strength` | On | Lifts, hits and breaks. Shared scale: 2 throws someone 20 feet, 100 through three buildings | 0 to 100 | 1 to 100 |
| `tough` | On | Harder to hurt | times tougher than most people | 1.2 to 60 |
| `regenerate` | On | Heals without help | share of full health per hour | 0.02 to 6 |
| `dodge` | On | Gets out of the way | share of each blow avoided, 0 to 1 | 0.1 to 0.9 |
| `fireproof` | On | Fire does not hurt | share stopped, 0 to 1 | 0.2 to 1 |
| `coldproof` | On | Cold and being frozen do not work | share stopped, 0 to 1 | 0.2 to 1 |
| `shockproof` | On | Electricity does not hurt | share stopped, 0 to 1 | 0.2 to 1 |
| `no_food` | On | Does not need to eat | days without food | 4 to 100000 |
| `escape` | On | Gets out of ropes, handcuffs and nets | strength of the hold it beats, 0 to 100 | 5 to 100 |
| `no_air` | On | Does not need air | minutes without air | 5 to 100000 |
| `no_sleep` | On | Does not get tired | hours without rest | 24 to 100000 |
| `poisonproof` | On | Poison and gas do not work | share stopped, 0 to 1 | 0.2 to 1 |
| `strong_mind` | On | Minds cannot be read or controlled | strength it stops, 0 to 1 | 0.2 to 1.1 |
| `stretch` | On | Reaches people streets away | streets | 1 to 6 |
| `spikes` | On | Hurts whoever hits them | share of health per blow | 0.02 to 0.6 |
| `grow_self` | Use | Grows huge: stronger and tougher, but cannot hide or get inside | strength while huge | 10 to 100 |
| `shrink_self` | Use | Shrinks: hard to see or hit, and gets under doors | share of blows that miss, 0 to 1 | 0.4 to 0.95 |
| `heavy_self` | Use | Becomes too heavy or hard to move | times tougher | 2 to 60 |
| `undying` | On | Comes back after dying | hours until they get up | 72 to 0.1 |

## Senses

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `sight` | On | Sees people streets away, walls or not | streets | 1 to 40 |
| `night_sight` | On | Sees in the dark | streets in the dark | 1 to 40 |
| `true_sight` | On | Sees through masks, disguises, illusions and invisibility | strength, 0 to 1 | 0.3 to 1.1 |
| `hearing` | On | Hears what is said streets away | streets | 1 to 40 |
| `track` | Use | Finds one person by scent or trace | streets | 1 to 80 |
| `danger_sense` | On | Knows who plans to harm them | hours of warning | 1 to 720 |
| `see_past` | Use | Sees who did something in the place where it happened | hours back | 1 to 100000 |
| `see_future` | Use | Learns of a crime before it happens | hours ahead | 1 to 720 |
| `find_metal` | Use | Knows where metal is | streets | 1 to 40 |
| `read_power` | Use | Learns what powers someone has and what stops them | streets | 0 to 40 |
| `ask_dead` | Use | A dead person tells who killed them | hours since they died | 1 to 100000 |
| `read_object` | Use | Touches a thing and knows who held it | people back in its history | 1 to 50 |

## Minds

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `read_mind` | Use | Learns what someone remembers | memories at a time | 1 to 50 |
| `talk_mind` | Use | Speaks into minds at a distance | streets | 1 to 80 |
| `control_mind` | Use | Someone obeys one order | minutes | 1 to 1440 |
| `charm` | Use | Someone trusts and likes the user | how much, 0 to 100 | 10 to 100 |
| `calm` | Use | Ends anger and panic | people | 1 to 60 |
| `panic` | Use | People run away in fear | people | 1 to 60 |
| `anger` | Use | People turn on each other | people | 1 to 60 |
| `sleep` | Use | People fall asleep until hurt or time runs out | minutes | 1 to 720 |
| `wipe_memory` | Use | Someone forgets | share of a memory, 0 to 1 | 0.2 to 1 |
| `false_memory` | Use | Someone remembers the wrong person | how sure they are, 0 to 1 | 0.3 to 1 |
| `illusion` | Use | People see something that is not there and act on it | people fooled | 1 to 100 |
| `paralyze` | Use | Someone cannot move | minutes | 0.5 to 240 |

## Fighting

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `wound` | Use | Hurts one person from a distance | share of health | 0.05 to 3 |
| `blast` | Use | Hurts everyone in a place and cracks walls | share of health | 0.05 to 2 |
| `throw` | Use | Sends someone flying, on the shared strength scale | 0 to 100 | 1 to 100 |
| `choke` | Use | Takes someone's breath away, unless they need no air | share of health | 0.05 to 1 |
| `bind` | Use | Ties, glues or holds someone | minutes | 1 to 240 |
| `disarm` | Use | Takes a weapon out of a hand | streets | 0 to 6 |
| `blind` | Use | People cannot see | minutes | 0.5 to 240 |
| `deafen` | Use | People cannot hear | minutes | 0.5 to 240 |
| `poison` | Use | Hurts someone slowly | share of health per hour | 0.05 to 2 |
| `drain_life` | Use | Takes health from someone and keeps it | share of health | 0.05 to 1 |
| `age_other` | Use | Makes someone old and weak | years | 1 to 80 |
| `petrify` | Use | Turns someone to stone for a while | minutes | 1 to 1440 |
| `shrink_other` | Use | Makes someone tiny and weak | minutes | 1 to 720 |

## Protecting and healing

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `shield_self` | Use | A barrier that takes the blows | blows it stops, as shares of health | 0.1 to 10 |
| `shield_others` | Use | A barrier around everyone nearby | blows it stops, as shares of health | 0.1 to 5 |
| `reflect` | Use | Sends an attack back | share sent back, 0 to 1 | 0.1 to 1 |
| `wall` | Use | Blocks a street or doorway | strength needed to break it, 0 to 100 | 5 to 100 |
| `heal` | Use | Closes someone's wounds | share of health | 0.05 to 1 |
| `cure` | Use | Ends poison, sleep, blindness and the like | people | 1 to 60 |
| `revive` | Use | Brings back the newly dead | minutes since they died | 1 to 1440 |

## Fire, cold, power, light and sound

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `ignite` | Use | Starts or feeds a fire | size, 0 to 1 | 0.05 to 1 |
| `quench` | Use | Puts fires out | size, 0 to 1 | 0.05 to 1 |
| `freeze` | Use | Freezes someone in place and ices the ground | minutes | 1 to 240 |
| `shock` | Use | Stuns someone and burns out machines | share of health | 0.05 to 1 |
| `cut_power` | Use | Kills lights and alarms | streets around | 0 to 20 |
| `give_power` | Use | Runs a dead building | hours | 0.2 to 720 |
| `light` | Use | Lights up the dark and shows who hides there | streets around | 0 to 20 |
| `darkness` | Use | Fills a place with darkness | streets around | 0 to 20 |
| `silence` | Use | No sound leaves a place | minutes | 1 to 720 |
| `scream` | Use | Hurts and deafens everyone near, and cracks glass and metal | share of health | 0.03 to 0.9 |

## Weather, water, earth and life

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `fog` | Use | Fog that nobody can see through, not even in the dark | streets around | 0 to 20 |
| `rain` | Use | Rain puts out fires in the open | streets around | 0 to 40 |
| `wind` | Use | Pushes people out of a street | streets pushed | 1 to 10 |
| `storm` | Use | Lightning and blackout over many streets | streets around | 0 to 40 |
| `flood` | Use | Fills a place with water | hours | 0.2 to 72 |
| `quake` | Use | Damages buildings | share of a building, 0 to 1 | 0.02 to 1 |
| `plants` | Use | Vines hold people and close a street | minutes | 2 to 720 |
| `animals` | Use | Animals search or attack | animals | 1 to 200 |

## Things and machines

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `pull_metal` | Use | Pulls metal through the air | streets | 0 to 20 |
| `break_thing` | Use | Breaks an object or a lock | share broken, 0 to 1 | 0.1 to 1 |
| `mend_thing` | Use | Repairs an object or a building | share mended, 0 to 1 | 0.05 to 1 |
| `make_thing` | Use | Makes an object out of nothing | hours it lasts | 0.1 to 1000 |
| `change_thing` | Use | Turns one material into another | hours it lasts | 0.1 to 1000 |
| `machine` | Use | Commands machines, locks, cameras and alarms | streets around | 0 to 40 |
| `move_car` | Use | Picks up a car and blocks a street with it | streets | 1 to 20 |
| `move_thing` | Use | Moves objects without touching them | streets | 0 to 20 |

## Shapes and copies

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `disguise` | Use | Looks like someone else | minutes | 1 to 1440 |
| `invisible` | Use | Cannot be seen | minutes | 0.5 to 1440 |
| `double` | Use | Makes copies of the user | copies | 1 to 100 |
| `helper` | Use | Calls something that fights for the user | its strength, 0 to 100 | 1 to 90 |

## Powers, luck and time

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `take_power` | Use | Takes someone's powers for a while | minutes | 1 to 1440 |
| `copy_power` | Use | Uses someone else's power without taking it | share of its level, 0 to 1 | 0.1 to 1 |
| `block_power` | Use | Someone's powers stop working | minutes | 1 to 1440 |
| `lend_power` | Use | Gives someone else one of the user's powers | minutes | 1 to 100000 |
| `boost_power` | Use | Makes someone's powers stronger | levels added | 1 to 50 |
| `luck` | On | Attacks miss and locks turn out to be open | share of bad luck avoided, 0 to 1 | 0.05 to 0.8 |
| `slow_time` | Use | Everyone else in a place loses turns | turns | 1 to 20 |
| `stop_time` | Use | Acts while nobody else can | minutes | 0.1 to 60 |
| `rewind` | Use | Puts one person back as they were | minutes back | 1 to 1440 |
| `haste` | Use | Makes someone else faster | streets per minute added | 2 to 40 |
| `heavy_other` | Use | Pins people down with their own weight | minutes | 0.5 to 240 |

## Skills, sickness, dreams and fate

| Effect | When | What it does | Value | Level 1 to 100 |
|---|---|---|---|---|
| `skill` | On | Fights, picks locks and works like someone with years of practice | share of a master's skill, 0 to 1 | 0.05 to 1 |
| `recall` | On | Remembers every detail they saw | share of the details that stay, 0 to 1 | 0.3 to 1 |
| `shortcut` | On | Always knows the quickest way there | share faster on foot, 0 to 1 | 0.05 to 0.5 |
| `adapt` | On | What hurt them before hurts less every time | most it can stop, 0 to 1 | 0.3 to 0.95 |
| `rage` | On | Stronger with every blow they take | strength added when badly hurt, 0 to 100 | 5 to 100 |
| `sun_fed` | On | Stronger by day | strength added at noon, 0 to 100 | 3 to 60 |
| `fans` | On | Stronger the more people believe in them | strength added by a crowd, 0 to 100 | 3 to 80 |
| `join` | On | Stronger beside a friend | strength added by each friend, 0 to 100 | 3 to 50 |
| `catch_fall` | On | Slows other people who fall nearby | share of the fall stopped, 0 to 1 | 0.3 to 1 |
| `link` | On | Everyone on the team knows what one of them knows | streets | 1 to 60 |
| `come_back` | On | Comes back from death stronger than before | points gained each time | 1 to 15 |
| `good_driver` | On | Cars stop or swerve in time | share of the crash avoided, 0 to 1 | 0.3 to 1 |
| `pay_in_blood` | Use | Gives up their own health for a harder hit | share of a person's health | 0.03 to 0.6 |
| `slick` | Use | Nobody can stand on the ground there | minutes | 1 to 600 |
| `confess` | Use | Someone has to say what they did | streets it reaches | 0.1 to 4 |
| `tempt` | Use | Makes someone a little less honest for good | honesty lost, 0 to 1 | 0.02 to 0.5 |
| `judge` | Use | Hurts people by what they did to others | share of a person's health for the worst | 0.05 to 1.2 |
| `curse` | Use | Bad luck follows someone around | days | 0.5 to 30 |
| `sickness` | Use | Someone falls ill, and others can catch it | days | 0.5 to 14 |
| `dream` | Use | Enters someone's sleep and changes what they do next | streets away | 1 to 40 |
| `possess` | Use | Moves into someone else's body while their own lies empty | minutes | 5 to 1440 |
| `banish` | Use | Shuts someone out of the world for a while | minutes | 1 to 1440 |
| `hide` | Use | Folds away somewhere nobody looks | minutes | 2 to 600 |
| `hide_others` | Use | People nearby cannot be seen either | people | 1 to 30 |
| `everyone` | Use | The power reaches everyone around, not one person | people | 2 to 60 |
| `rumor` | Use | Starts a story that people pass on | people who hear it | 1 to 40 |
| `awaken` | Use | Gives someone a power of their own for good | its strength, 1 to 100 | 1 to 60 |
| `swap_power` | Use | Two people's powers change places | minutes | 5 to 100000 |
| `random_power` | Use | Has a different power every time | its share of their level, 0 to 1 | 0.3 to 1 |
| `snow` | Use | Snow fills the streets | hours | 0.5 to 48 |
| `peace` | Use | Nobody can hurt anybody in one place | minutes | 1 to 600 |
| `change_past` | Use | A theft from a while ago never happened | hours back | 0.5 to 72 |
| `sense_hurt` | Use | Knows where somebody is dying or dead | streets | 1 to 60 |
| `take_wounds` | Use | Takes someone's wounds onto themselves | share of them, 0 to 1 | 0.05 to 0.9 |
| `teach` | Use | Shows someone else how to fight | share of a master's skill, 0 to 1 | 0.05 to 0.9 |
