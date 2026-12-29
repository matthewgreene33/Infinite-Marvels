"""Counts which catalog powers and uses really work in the city, from DOES in city/known_powers.gd. Prints what to build next."""
import json, re, os, sys, collections
B = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(B + '/city/known_powers.gd').read()
does = set(re.findall(r'"(\w+)":', src.split('const DOES := {')[1].split('\n}')[0]))
does |= set(re.findall(r'"(\w+)"', src.split('const IN_FIGHTS := [')[1].split(']')[0])) if 'const IN_FIGHTS' in src else set()
for more in re.findall(r'const (?:IN_LIFE|PARTS\w*) := \{(.*?)\n\}', src, re.S): does |= set(re.findall(r'"(\w+)":', more))
cat = json.load(open(B + '/data/catalog.json'))['powers']
eff = json.load(open(B + '/data/effects.json'))['effects']
works = lambda u: bool(u['calls']) and not u['missing'] and all(e in does for e in u['calls'])
done = {i: [u['name'] for u in p['uses'] if works(u)] for i, p in cat.items()}
LEFT = lambda u: 'needs a new effect' if u['missing'] or not u['calls'] else 'waits for ' + ', '.join(e for e in u['calls'] if e not in does)


def write(order):
    out = ['# Getting every power to work in the city', '',
        'Made by `python3 tools/count_powers.py . --write`. A use counts when everything it calls really changes the city, and never before.', '',
        '- **Powers with at least one working use:** %d of %d' % (sum(bool(d) for d in done.values()), len(cat)),
        '- **Uses that work:** %d of %d' % (sum(map(len, done.values())), sum(len(p['uses']) for p in cat.values())),
        '- **Powers with every use working:** %d' % sum(len(done[i]) == len(cat[i]['uses']) for i in cat), '',
        '## To carry on from here', '',
        '1. Every use has its effects. A new one goes in `city/`. `DOES` and `IN_FIGHTS` in `city/known_powers.gd` say what is built.',
        '2. Lines that the simulation itself needs go in a patch beside them. `city/HOW_TO_CONNECT.md` says which.',
        '3. Run `tests/run_city_tests.gd`, `tests/check_tricks.gd` and 30-day cities with `tools/check_sim.gd`, both as shipped and with powers made common.',
        '4. Run this again, then `tools/make_city_list.gd` for `data/city_powers.json`.', '',
        '## What to build next, in order', '', '| Effect | What it does | Powers with something working after it | Uses |', '|---|---|---|---|']
    out += ['| %s | %s | %d | %d |' % (e, eff[e]['does'], n, m) for e, n, m in order]
    out += ['', '## Every power', '']
    for i, p in sorted(cat.items(), key=lambda x: (len(done[x[0]]) > 0, x[1]['name'])):
        out.append('- **%s** (%s): %d of %d%s' % (p['name'], i, len(done[i]), len(p['uses']), '' if len(done[i]) == len(p['uses']) else '. ' + '; '.join('%s %s' % (u['name'], LEFT(u)) for u in p['uses'] if u['name'] not in done[i])))
    open(B + '/PROGRESS.md', 'w').write('\n'.join(out) + '\n')


if __name__ == '__main__':
    some = [i for i in cat if done[i]]
    print(len(some), 'of', len(cat), 'powers do something;', sum(len(v) for v in done.values()), 'of', sum(len(p['uses']) for p in cat.values()), 'uses;', sum(len(done[i]) == len(cat[i]['uses']) for i in cat), 'complete')
    have, order = set(does), []
    while True:
        gain = collections.Counter()
        for i, p in cat.items():
            for u in p['uses']:
                need = set(u['calls']) - have
                if u['missing'] or not u['calls']: continue
                for e in need: gain[e] += (1.0 / len(need) ** 2) * (3 if not done[i] else 1) * {1: 2, 2: 1.3}.get(p['fame'], 1)
        if not gain: break
        e = gain.most_common(1)[0][0]; have.add(e)
        n = sum(any(u['calls'] and not u['missing'] and set(u['calls']) <= have for u in p['uses']) for p in cat.values())
        m = sum(bool(u['calls']) and not u['missing'] and set(u['calls']) <= have for p in cat.values() for u in p['uses'])
        order.append((e, n, m))
    for e, n, m in order: print('%-16s %3d powers %4d uses  %s (%s, %g-%g)' % (e, n, m, eff[e]['does'], eff[e]['unit'], eff[e]['at_1'], eff[e]['at_100']))
    if '--write' in sys.argv: write(order)
    print('uses with nothing to call:', [(i, u['name']) for i, p in cat.items() for u in p['uses'] if u['missing'] or not u['calls']])
