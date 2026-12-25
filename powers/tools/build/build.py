import json
d=json.load(open('/tmp/w/page.json'));P=json.load(open('/tmp/w/powers/data/parts.json'))
for c in d['cells'].values():
    for p in c['powers']: [p.pop(k) for k in('item','parent','practice')]
by={}
for e in d['people']:
    e.pop('scores'); by.setdefault(e['choice'],[]).append(e)
d['people']=[x for row in zip(*by.values()) for x in row]
strip=lambda t,ks:{k:{a:v[a] for a in ks} for k,v in t.items()}
d['names']={'shapes':strip(P['shapes'],['name','does']),'sources':strip(P['sources'],['name','gained','lost']),'costs':strip(P['costs'],['name','does']),'flaws':strip(P['flaws'],['name','does','counter']),'pushes':{k:v['does'] for k,v in P['pushes'].items()},'ranks':{k:v['tier'] for k,v in P['ranks'].items()}}
H=json.load(open('/tmp/w/powers/data/heroes.json'))
ab=lambda l:[[a['id'],int(a['tier'])] for a in l]
d['heroes']=[{'k':h['kind'],'s':h['side'],'n':h['alias'],'p':[h['person'][x] for x in('name','age','job')],'u':h['push'],'w':h['why'],'t':int(h['tier']),'lv':h['level'],'dd':int(h['deeds']),'kn':int(h['known']),'pw':[[p['id'],int(p['strength'])] for p in h['ladder']],'g':[[g['id'],int(g['tier']),int(g['price'])] for g in h['gear']],'sk':ab(h['skills']),'f':h['flaws'],'l':h['look'],'j':h['job']['lines']} for h in d['heroes']]
d['ab']={k:[v['name'],v['does'],v['icon']] for t in('classics','gear','skills') for k,v in H[t].items()}
d['groups']={t:list(H[t]) for t in('gear','skills')}
C=json.load(open('/tmp/w/powers/data/catalog.json'))['powers'];W=json.load(open('/tmp/w/powers/data/works.json'))['works']
d['cat']={k:[C[k]['name'],C[k]['does'],[[u['at'],u['name'],u['does'],w] for u,w in zip(C[k]['uses'],W[k])]] for k in sorted({p[0] for h in d['heroes'] for p in h['pw']})}
print(len(d['cat']),'powers used')
d['kinds']={k:[v['name'],v['about']] for k,v in H['kinds'].items()};d['cal']=d.pop('caliber');d['need']=H['level_needs']
import os;os.makedirs('/tmp/w/out',exist_ok=True)
open('/tmp/w/out/index.html','w').write(open('/tmp/w/page.html').read().replace('/*DATA*/',json.dumps(d,separators=(',',':'))))
