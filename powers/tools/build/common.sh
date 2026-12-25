python3 -c "
import json;p='/tmp/w/$1/powers/data/parts.json';d=json.load(open(p));d['awaken'].update(people_per_power=6,chance=1.0,known_strength=[20,95]);json.dump(d,open(p,'w'))"
