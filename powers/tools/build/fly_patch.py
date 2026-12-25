# the lines sim/brawl.gd and sim/story.gd need for flight
import sys
def ed(p,rs):
    s=open(p).read()
    for a,b in rs:
        assert s.count(a)==1,(p,s.count(a),a[:110]); s=s.replace(a,b)
    open(p,'w').write(s)
B=sys.argv[1]
ed(B+'/sim/brawl.gd',[
('				f.track.append([a_at(f.a), a_at(f.b), a_at(f.help) if f.help >= 0 else []])','				f.track.append([a_at(f.a), a_at(f.b), a_at(f.help) if f.help >= 0 else []])\n				if f.get("flew", false):      # from the first flight on, height in metres is the third number\n					for who in 2: f.track[-1][who].append(w.powers.state.up.get([f.a, f.b][who], 0.0))'),
('		if f.held < 0 and f.run < 0 and f.floor < 0 and _near(a, b):','		if f.held < 0 and f.run < 0 and f.floor < 0 and _near(a, b) and not w.powers.state.up.has(a.id) and not w.powers.state.up.has(b.id):'),
('	return (p.pos - q.pos).length_squared() <= 2 and w.map.between(p.pos, q.pos).x == 0','	return (p.pos - q.pos).length_squared() <= 2 and w.map.between(p.pos, q.pos).x == 0 and w.habits.fight.flying.level(p, q)'),
('	if got >= 0 and far <= 5 and w.can_see(me, foe.pos)','	if got >= 0 and far <= 5 and w.habits.fight.flying.sees(me, foe)'),
('	if _far(me, foe) > 6 or not w.can_see(me, foe.pos):','	if _far(me, foe) > 6 or not w.habits.fight.flying.sees(me, foe):'),
('		var gone := _push(f, me, foe, force)','		var gone: Dictionary = w.habits.fight.flying.fling(f, me, foe, force) if w.powers.state.up.has(foe.id) else _push(f, me, foe, force)'),
('	w.events[ev].d.down = true','	w.events[ev].d.down = true\n	w.habits.fight.flying.knocked(f, p, ev)'),
])
ed(B+'/sim/story.gd',[
('if d.move in ["gadget", "power"] else _blow','if d.move in ["gadget", "power"] or "fly" in d.get("power", []) else _blow'),
('"fight_move": return _fight_move(e, d)','"fight_move": return w.powers.tell(e.id) if d.what in Flying.MOVES else _fight_move(e, d)'),
])

p=B+'/sim/world.gd'
ed(p,[('"build": p.build, "coat": coat_of(p)}})\n','"build": p.build, "coat": coat_of(p)}})\n		if powers.state.up.has(p.id): ps[-1].high = powers.state.up[p.id]\n')])
