"""Gives every use in data/catalog.json that was still waiting for an effect the effects that carry it out.
Where the old wording promised something the city has no way to show, `does` says what really happens instead."""
import json
P = "/tmp/w/powers/data/catalog.json"
M = """
climb 40|climb,hide|
stretch 95|stretch,wall,catch_fall|
immortal 1|disguise|Looks years younger than they are, so descriptions do not fit.
immortal 25|poisonproof|
mind_read 80|talk_mind,link|
possession 25|control_mind,possess|
possession 50|control_mind,possess,read_mind|
possession 75|control_mind,possess,disguise|
possession 97|control_mind,possess|
super_smart 1|recall|Never forgets a detail they saw.
super_smart 50|make_thing|
super_smart 96|helper,machine|
cold 97|freeze,storm,snow|
invisible 50|invisible,hide|Leaves no trace: what they carry vanishes, too.
invisible 95|invisible,hide_others|
shapeshift 75|speed,climb,wound|
shapeshift 96|disguise,grow_self,shrink_self|
animals 1|calm|A quiet word settles animals, and people too.
contort 70|shrink_self,hide|
adapt 60|fireproof,coldproof,shockproof,adapt|
adapt 95|tough,regenerate,dodge,adapt|
many_arms 1|skill|Two hands hold while the others work.
angry_strength 97|strength,tough,quake,rage|
no_pain 90|calm,take_wounds|
float_fall 90|shield_others,catch_fall|
slime 65|bind,slick|
stench 1|panic|People back away from the smell.
stench 40|panic|
stench 65|track|
stench 90|sleep|
ink 92|helper|
like_mole 70|bind,slick|
like_mole 92|quake|
ghost 1|panic|
genie 92|make_thing,change_thing|
reaper 1|sense_hurt|
godlike 100|storm,strength,undying,charm,fans|
tiny_sight 1|recall|Sees every small detail, and keeps it.
lie_sense 90|true_sight,read_mind,confess|
direction 1|shortcut|Never lost, and always takes the quickest way.
taste_touch 1|recall|Knows a thing again by its smallest detail.
sense_power 1|see_past|
perfect_memory 1|recall|
dreams 1|dream|
dreams 60|dream,talk_mind|
dreams 80|dream,panic|
dreams 96|helper,illusion|
languages 1|charm|Strangers like someone who speaks their language.
languages 50|read_mind|
languages 90|animals,machine|
fast_learner 1|skill|
fast_learner 35|dodge,strength,skill|
fast_learner 70|break_thing,skill|
fast_learner 95|dodge,skill|
quick_thinking 1|charm|
many_minds 1|recall|
command_voice 95|control_mind,sleep,everyone|
body_swap 45|control_mind,possess|Uses another body for a while. Their own lies empty.
body_swap 70|control_mind,possess,copy_power|
body_swap 92|control_mind,possess|Stays there for hours.
hive 92|link,control_mind,everyone|
trap_spirit 50|paralyze,sleep|
trap_spirit 92|paralyze,sleep,everyone|
mud 68|quench,catch_fall|
fog 70|illusion|
oil 45|bind,slick|
bubbles 90|shield_others|
sun 35|sun_fed,regenerate|
seasons 90|freeze,storm,snow|
star_power 97|blast,quake|
friction 45|bind,slick|
other_worlds 1|danger_sense|Feels where the world is thin, and what is about to come through.
other_worlds 40|invisible,phase|
other_worlds 70|make_thing|
other_worlds 96|portal,helper|
time_travel 40|rewind|
time_travel 70|see_past|
time_travel 97|rewind,change_past|A theft never happened, and only they remember it.
banish 92|banish|
hidden_pocket 1|move_thing|
hidden_pocket 45|make_thing|
hidden_pocket 70|shield_self|
hidden_pocket 92|hide_others,shield_others|
wake_dead 1|panic|
talk_dead 1|see_past|
talk_dead 68|ask_dead,read_mind|
talk_dead 92|helper,sight|
sickness 1|sickness|
sickness 40|sickness,sleep|
sickness 70|cure|
sickness 95|sickness,everyone|
age 1|disguise|
age 95|rewind,heal|
flesh 95|petrify,shrink_other|
evolve 68|tough,adapt|
merge 45|strength,tough,join|
merge 68|copy_power,join|
merge 92|grow_self,tough,join|
soul 92|control_mind,drain_life|
grow_things 45|boost_power|Makes a friend's power grow.
shrink_things 92|shrink_other,quake|Shrinks people, and buildings crack and sag.
time_loop 92|see_future,dodge,rewind|
fate 92|see_future,luck|
cause 94|shield_others,rewind|
alive_things 92|helper,bind,machine|
gear_sense 35|make_thing|
gear_sense 70|helper|
gear_sense 95|make_thing,boost_power,shield_others|
drawings 1|illusion|
drawings 45|portal|
drawings 92|helper|
food 1|no_food|
food 45|heal|
toys 90|control_mind,helper|
vehicles 1|good_driver|
vehicles 68|leap,speed|
vehicles 90|machine,throw|
curses 1|curse|
curses 40|curse,break_thing|
curses 95|curse,everyone|
beast_partner 45|speed,leap|
give_power 95|awaken|
swap_powers 50|swap_power|
swap_powers 72|block_power|Someone's power goes dead in their hands.
swap_powers 92|swap_power,everyone|
random_power 50|random_power|
random_power 72|random_power|
random_power 92|random_power,copy_power|
reality 70|block_power,calm,peace|
reality 100|change_thing,make_thing,mend_thing,false_memory,change_past|
wishes 45|change_thing,luck|
wishes 70|mend_thing,heal|
wishes 95|revive,make_thing|
make_life 95|helper,double|
erase 97|banish,wipe_memory|
bargains 1|control_mind|
bargains 45|boost_power,drain_life|
bargains 70|take_power,drain_life|
bargains 92|control_mind|
physics 45|quench|
physics 70|throw,bind|
physics 94|throw,quake|
numbers 1|recall|
stories 1|recall|
stories 50|helper|
stories 72|make_thing|
stories 92|control_mind,illusion,false_memory|
game_world 50|illusion,paralyze|
game_world 72|teleport|
game_world 94|control_mind,illusion|
belief 1|fans|
belief 50|tough,fans|
belief 72|calm,charm|
belief 92|undying,fans|
all_knowing 1|recall|
voice_copy 35|charm|
voice_copy 92|control_mind|
infect 68|control_mind,boost_power|
infect 94|panic,anger|
sacrifice 35|pay_in_blood|
sacrifice 68|pay_in_blood,boost_power|
sacrifice 94|shield_others,revive|
truth 68|read_mind,confess|
truth 92|read_mind,true_sight,confess|
corrupt 1|tempt|
corrupt 94|tempt,false_memory|
laughter 92|paralyze,calm,everyone|
despair 92|sleep,block_power,everyone|
dance 92|bind,calm,everyone|
take_knowledge 68|take_power,skill|
teach 68|teach|
teach 92|rumor|
rumors 1|rumor|
rumors 94|rumor,false_memory|
puppets 92|control_mind,helper,everyone|
garbage 68|panic|
reborn 1|recall|
reborn 35|dodge,skill|
reborn 94|undying,come_back|
karma 68|judge,read_mind|
karma 92|heal,judge|
"""
cat = json.load(open(P)); left = []
want = {}
for line in M.strip().split("\n"):
    key, calls, does = line.split("|")
    i, at = key.rsplit(" ", 1); want[i, int(at)] = (calls.split(","), does)
for i, p in cat["powers"].items():
    for u in p["uses"]:
        k = (i, int(u["at"]))
        if u.get("missing") or not u["calls"]:
            if k not in want: left.append(k)
        if k in want:
            calls, does = want.pop(k)
            u["calls"], u["missing"] = calls, []
            if does: u["does"] = does
            if "values" in u: u["values"] = {e: v for e, v in u["values"].items() if e in calls}
print("still open:", left, "never used:", list(want))
json.dump(cat, open(P, "w"), indent=1, ensure_ascii=False)
