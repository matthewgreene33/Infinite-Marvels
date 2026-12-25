"""Writes data/effects.json and EFFECTS.md: every effect that a power use can have."""
import json

TEXT = """
#Getting around
fly|on|Flies over walls, roofs, water and blocked streets|streets per minute|2|600
speed|on|Moves faster than anyone on foot, and acts first in a fight|streets per minute|2|800
climb|on|Gets up walls and onto roofs|streets per minute|1|4
leap|on|Jumps onto roofs and over blocked streets|streets per jump|1|20
swim|on|Crosses deep water|streets per minute|1|20
phase|on|Goes through locked doors and walls|part of each blow that passes through, 0 to 1|0.1|0.95
teleport|use|Is somewhere else at once|streets|1|80
teleport_other|use|Sends someone else away|streets|1|80
carry|use|Takes someone along to where they are going|streets|1|20
tunnel|use|Digs a way into a building that anyone can use|minutes it stays open|10|100000
soft_landing|on|Being thrown or falling does less harm|share stopped, 0 to 1|0.3|1
portal|use|Opens a way between two places that anyone can use|minutes it stays open|1|600
#Body
strength|on|Lifts, hits and breaks. Shared scale: 2 throws someone 20 feet, 100 through three buildings|0 to 100|1|100
tough|on|Harder to hurt|times tougher than most people|1.2|60
regenerate|on|Heals without help|share of full health per hour|0.02|6
dodge|on|Gets out of the way|share of each blow avoided, 0 to 1|0.1|0.9
fireproof|on|Fire does not hurt|share stopped, 0 to 1|0.2|1
coldproof|on|Cold and being frozen do not work|share stopped, 0 to 1|0.2|1
shockproof|on|Electricity does not hurt|share stopped, 0 to 1|0.2|1
no_food|on|Does not need to eat|days without food|4|100000
escape|on|Gets out of ropes, handcuffs and nets|strength of the hold it beats, 0 to 100|5|100
no_air|on|Does not need air|minutes without air|5|100000
no_sleep|on|Does not get tired|hours without rest|24|100000
poisonproof|on|Poison and gas do not work|share stopped, 0 to 1|0.2|1
strong_mind|on|Minds cannot be read or controlled|strength it stops, 0 to 1|0.2|1.1
stretch|on|Reaches people streets away|streets|1|6
spikes|on|Hurts whoever hits them|share of health per blow|0.02|0.6
grow_self|use|Grows huge: stronger and tougher, but cannot hide or get inside|strength while huge|10|100
shrink_self|use|Shrinks: hard to see or hit, and gets under doors|share of blows that miss, 0 to 1|0.4|0.95
heavy_self|use|Becomes too heavy or hard to move|times tougher|2|60
undying|on|Comes back after dying|hours until they get up|72|0.1
#Senses
sight|on|Sees people streets away, walls or not|streets|1|40
night_sight|on|Sees in the dark|streets in the dark|1|40
true_sight|on|Sees through masks, disguises, illusions and invisibility|strength, 0 to 1|0.3|1.1
hearing|on|Hears what is said streets away|streets|1|40
track|use|Finds one person by scent or trace|streets|1|80
danger_sense|on|Knows who plans to harm them|hours of warning|1|720
see_past|use|Sees who did something in the place where it happened|hours back|1|100000
see_future|use|Learns of a crime before it happens|hours ahead|1|720
find_metal|use|Knows where metal is|streets|1|40
read_power|use|Learns what powers someone has and what stops them|streets|0|40
ask_dead|use|A dead person tells who killed them|hours since they died|1|100000
read_object|use|Touches a thing and knows who held it|people back in its history|1|50
#Minds
read_mind|use|Learns what someone remembers|memories at a time|1|50
talk_mind|use|Speaks into minds at a distance|streets|1|80
control_mind|use|Someone obeys one order|minutes|1|1440
charm|use|Someone trusts and likes the user|how much, 0 to 100|10|100
calm|use|Ends anger and panic|people|1|60
panic|use|People run away in fear|people|1|60
anger|use|People turn on each other|people|1|60
sleep|use|People fall asleep until hurt or time runs out|minutes|1|720
wipe_memory|use|Someone forgets|share of a memory, 0 to 1|0.2|1
false_memory|use|Someone remembers the wrong person|how sure they are, 0 to 1|0.3|1
illusion|use|People see something that is not there and act on it|people fooled|1|100
paralyze|use|Someone cannot move|minutes|0.5|240
#Fighting
wound|use|Hurts one person from a distance|share of health|0.05|3
blast|use|Hurts everyone in a place and cracks walls|share of health|0.05|2
throw|use|Sends someone flying, on the shared strength scale|0 to 100|1|100
choke|use|Takes someone's breath away, unless they need no air|share of health|0.05|1
bind|use|Ties, glues or holds someone|minutes|1|240
disarm|use|Takes a weapon out of a hand|streets|0|6
blind|use|People cannot see|minutes|0.5|240
deafen|use|People cannot hear|minutes|0.5|240
poison|use|Hurts someone slowly|share of health per hour|0.05|2
drain_life|use|Takes health from someone and keeps it|share of health|0.05|1
age_other|use|Makes someone old and weak|years|1|80
petrify|use|Turns someone to stone for a while|minutes|1|1440
shrink_other|use|Makes someone tiny and weak|minutes|1|720
#Protecting and healing
shield_self|use|A barrier that takes the blows|blows it stops, as shares of health|0.1|10
shield_others|use|A barrier around everyone nearby|blows it stops, as shares of health|0.1|5
reflect|use|Sends an attack back|share sent back, 0 to 1|0.1|1
wall|use|Blocks a street or doorway|strength needed to break it, 0 to 100|5|100
heal|use|Closes someone's wounds|share of health|0.05|1
cure|use|Ends poison, sleep, blindness and the like|people|1|60
revive|use|Brings back the newly dead|minutes since they died|1|1440
#Fire, cold, power, light and sound
ignite|use|Starts or feeds a fire|size, 0 to 1|0.05|1
quench|use|Puts fires out|size, 0 to 1|0.05|1
freeze|use|Freezes someone in place and ices the ground|minutes|1|240
shock|use|Stuns someone and burns out machines|share of health|0.05|1
cut_power|use|Kills lights and alarms|streets around|0|20
give_power|use|Runs a dead building|hours|0.2|720
light|use|Lights up the dark and shows who hides there|streets around|0|20
darkness|use|Fills a place with darkness|streets around|0|20
silence|use|No sound leaves a place|minutes|1|720
scream|use|Hurts and deafens everyone near, and cracks glass and metal|share of health|0.03|0.9
#Weather, water, earth and life
fog|use|Fog that nobody can see through, not even in the dark|streets around|0|20
rain|use|Rain puts out fires in the open|streets around|0|40
wind|use|Pushes people out of a street|streets pushed|1|10
storm|use|Lightning and blackout over many streets|streets around|0|40
flood|use|Fills a place with water|hours|0.2|72
quake|use|Damages buildings|share of a building, 0 to 1|0.02|1
plants|use|Vines hold people and close a street|minutes|2|720
animals|use|Animals search or attack|animals|1|200
#Things and machines
pull_metal|use|Pulls metal through the air|streets|0|20
break_thing|use|Breaks an object or a lock|share broken, 0 to 1|0.1|1
mend_thing|use|Repairs an object or a building|share mended, 0 to 1|0.05|1
make_thing|use|Makes an object out of nothing|hours it lasts|0.1|1000
change_thing|use|Turns one material into another|hours it lasts|0.1|1000
machine|use|Commands machines, locks, cameras and alarms|streets around|0|40
move_car|use|Picks up a car and blocks a street with it|streets|1|20
move_thing|use|Moves objects without touching them|streets|0|20
#Shapes and copies
disguise|use|Looks like someone else|minutes|1|1440
invisible|use|Cannot be seen|minutes|0.5|1440
double|use|Makes copies of the user|copies|1|100
helper|use|Calls something that fights for the user|its strength, 0 to 100|1|90
#Powers, luck and time
take_power|use|Takes someone's powers for a while|minutes|1|1440
copy_power|use|Uses someone else's power without taking it|share of its level, 0 to 1|0.1|1
block_power|use|Someone's powers stop working|minutes|1|1440
lend_power|use|Gives someone else one of the user's powers|minutes|1|100000
boost_power|use|Makes someone's powers stronger|levels added|1|50
luck|on|Attacks miss and locks turn out to be open|share of bad luck avoided, 0 to 1|0.05|0.8
slow_time|use|Everyone else in a place loses turns|turns|1|20
stop_time|use|Acts while nobody else can|minutes|0.1|60
rewind|use|Puts one person back as they were|minutes back|1|1440
haste|use|Makes someone else faster|streets per minute added|2|40
heavy_other|use|Pins people down with their own weight|minutes|0.5|240
#Skills, sickness, dreams and fate
skill|on|Fights, picks locks and works like someone with years of practice|share of a master's skill, 0 to 1|0.05|1
recall|on|Remembers every detail they saw|share of the details that stay, 0 to 1|0.3|1
shortcut|on|Always knows the quickest way there|share faster on foot, 0 to 1|0.05|0.5
adapt|on|What hurt them before hurts less every time|most it can stop, 0 to 1|0.3|0.95
rage|on|Stronger with every blow they take|strength added when badly hurt, 0 to 100|5|100
sun_fed|on|Stronger by day|strength added at noon, 0 to 100|3|60
fans|on|Stronger the more people believe in them|strength added by a crowd, 0 to 100|3|80
join|on|Stronger beside a friend|strength added by each friend, 0 to 100|3|50
catch_fall|on|Slows other people who fall nearby|share of the fall stopped, 0 to 1|0.3|1
link|on|Everyone on the team knows what one of them knows|streets|1|60
come_back|on|Comes back from death stronger than before|points gained each time|1|15
good_driver|on|Cars stop or swerve in time|share of the crash avoided, 0 to 1|0.3|1
pay_in_blood|use|Gives up their own health for a harder hit|share of a person's health|0.03|0.6
slick|use|Nobody can stand on the ground there|minutes|1|600
confess|use|Someone has to say what they did|streets it reaches|0.1|4
tempt|use|Makes someone a little less honest for good|honesty lost, 0 to 1|0.02|0.5
judge|use|Hurts people by what they did to others|share of a person's health for the worst|0.05|1.2
curse|use|Bad luck follows someone around|days|0.5|30
sickness|use|Someone falls ill, and others can catch it|days|0.5|14
dream|use|Enters someone's sleep and changes what they do next|streets away|1|40
possess|use|Moves into someone else's body while their own lies empty|minutes|5|1440
banish|use|Shuts someone out of the world for a while|minutes|1|1440
hide|use|Folds away somewhere nobody looks|minutes|2|600
hide_others|use|People nearby cannot be seen either|people|1|30
everyone|use|The power reaches everyone around, not one person|people|2|60
rumor|use|Starts a story that people pass on|people who hear it|1|40
awaken|use|Gives someone a power of their own for good|its strength, 1 to 100|1|60
swap_power|use|Two people's powers change places|minutes|5|100000
random_power|use|Has a different power every time|its share of their level, 0 to 1|0.3|1
snow|use|Snow fills the streets|hours|0.5|48
peace|use|Nobody can hurt anybody in one place|minutes|1|600
change_past|use|A theft from a while ago never happened|hours back|0.5|72
sense_hurt|use|Knows where somebody is dying or dead|streets|1|60
take_wounds|use|Takes someone's wounds onto themselves|share of them, 0 to 1|0.05|0.9
teach|use|Shows someone else how to fight|share of a master's skill, 0 to 1|0.05|0.9
"""


def main():
    groups, effects, group = [], {}, ""
    for line in TEXT.strip().split("\n"):
        if line.startswith("#"):
            group = line[1:]
            groups.append(group)
            continue
        key, when, does, unit, low, high = line.split("|")
        assert key not in effects, key
        effects[key] = {"group": group, "always_on": when == "on", "does": does, "unit": unit, "at_1": float(low), "at_100": float(high)}
    json.dump({"note": "Every effect a power use can have. src/effect_world.gd makes them happen.", "effects": effects},
              open("/tmp/w/powers/data/effects.json", "w"), indent=1)
    md = ["# Effects a power use can have", "",
          "Put one of these words in `effect`. Leave it empty if nothing fits, and say in `does` what should happen.",
          "`value` may be left out: it then grows with the level, from the first number to the second.", "",
          "**On** means always working. **Use** means it happens when they use it.", ""]
    for group in groups:
        md += ["## " + group, "", "| Effect | When | What it does | Value | Level 1 to 100 |", "|---|---|---|---|---|"]
        md += ["| `%s` | %s | %s | %s | %g to %g |" % (k, "On" if e["always_on"] else "Use", e["does"], e["unit"], e["at_1"], e["at_100"])
               for k, e in effects.items() if e["group"] == group]
        md.append("")
    open("/tmp/w/powers/EFFECTS.md", "w").write("\n".join(md))
    print(len(effects), "effects")


main()
