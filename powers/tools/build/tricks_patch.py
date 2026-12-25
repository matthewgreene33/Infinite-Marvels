# the lines the simulation needs for city/fight_tricks.gd
import sys
B=sys.argv[1]
def ed(p,rs):
    s=open(B+p).read()
    for a,b in rs:
        if p.endswith('world.gd') and s.count(a)==0 and b not in s:   # the city with visitors says it like this
            a,b=[x.replace('p.status == "dead"','p.status in ["dead", "away"]') for x in (a,b)]
        if b in s: continue               # an earlier batch already put it there
        if s.count(a)!=1: print('BY HAND', p, s.count(a), a[:160].strip()); continue
        s=s.replace(a,b)
    open(B+p,'w').write(s)
ed('/sim/world.gd',[
('	if p.act.has("car"):\n		things.roll(p, tiles)','	tiles = habits.life.pace(p, tiles) if not p.act.has("car") else tiles\n	if p.act.has("car"):\n		things.roll(p, tiles)'),
('func can_see(p: Person, at: Vector2i) -> bool:\n	if asleep(p) or p.status == "dead":\n','''## True if powers keep this from their eyes: they are blind, or the only one there is invisible.
func hidden_from(p: Person, at: Vector2i) -> bool:
	return habits.fight.tricks.hides(p, at)


func can_see(p: Person, at: Vector2i) -> bool:
	if asleep(p) or p.status == "dead" or hidden_from(p, at) or habits.life.dark(p, at):
'''),
('		far = mini(far, 9)\n','		far = mini(far, habits.life.night_eyes(p, at))\n'),
('	loud = int(loud * Above.HUSH[sky.kind])\n','	loud = 2 if habits.life.silent(at) else int(loud * Above.HUSH[sky.kind])\n'),
('mask.finish(p, a)):','mask.finish(p, a) or habits.life.finish(p, a)):'),
('		if p.status == "dead":\n			continue\n		var reach := loud','		if p.status == "dead" or habits.fight.tricks.deaf(p):\n			continue\n		var reach := loud'),
])
ed('/sim/crime.gd',[('d.how in ["down", "pinned"]','d.how in ["down", "pinned", "held"]')])
ed('/sim/death.gd',[('	w.settle(p)\n	var ev: int = w.event("death"','	if w.habits.life.cheats_death(p, why):\n		return why\n	w.settle(p)\n	var ev: int = w.event("death"'),
('	plan = w.crime.open_killing(by, p, ev)\n','	plan = w.crime.open_killing(by, p, ev)\n	if over == "poison":                  # whoever did it is long gone\n		return\n')])
ed('/sim/story.gd',[
('		"made_point": return','		"held": return "%s cannot move, %s. %s has won." % [y, bad, x]\n		"sent_away": return "%s is gone, %s. %s has won." % [y, bad, x]\n		"made_point": return'),
('	if d.over == "accident": return','	if d.over == "poison": return "%s dies of the poison %s gave them." % [a, b]\n	if d.over == "accident": return'),
])
ed('/sim/police.gd',[('how in ["saw", "victim", "witness"]','how in ["saw", "victim", "witness", "power"]')])
ed('/sim/story.gd',[('or "fly" in d.get("power", [])','or "fly" in d.get("power", []) or "leap" in d.get("power", []) or d.has("known") and not d.hit'),('if d.what in Flying.MOVES','if d.what in Flying.MOVES + FightTricks.MOVES'),('"alarm bell": " about the bell"}','"alarm bell": " about the bell", "power": ". They know, because of their power", "foresaw": " at once. They knew it was coming"}')])

ed('/sim/brawl.gd',[('	var s: float = 0.3 + 0.2 * p.sharp + 0.03 * mini(p.scraps, 6)\n','	var s: float = 0.3 + 0.2 * p.sharp + 0.03 * mini(p.scraps, 6) + w.habits.deep.skill(p)\n')])
ed('/sim/crowd.gd',[('			_hit(p, c, who, lane[who.pos])\n','			if w.habits.deep.swerves(p, who):\n				c.around.append(who.id)\n				return free\n			_hit(p, c, who, lane[who.pos])\n')])
ed('/sim/above.gd',[('"storm": 11, "fog": 7}','"storm": 11, "fog": 7, "snow": 12}'),('"storm": 0.55, "fog": 0.9}','"storm": 0.55, "fog": 0.9, "snow": 0.5}'),
('+ 0.4 * w.rng.randf()\n	var ev: int = w.event("dream", [p.id] + ([a.who] if a.has("who") else []), p.home, [],','+ 0.4 * w.rng.randf() + a.get("force", 0.0)\n	var ev: int = w.event("dream", [p.id] + ([a.who] if a.has("who") else []), p.home, [a.ev] if a.has("ev") else [],')])
ed('/sim/life.gd',[('func _treated(p, clinic: int) -> void:\n','func _treated(p, clinic: int) -> void:\n	w.habits.deep.treats(p, clinic)\n')])
