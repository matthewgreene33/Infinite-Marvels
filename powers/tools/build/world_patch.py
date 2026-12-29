import sys
p=sys.argv[1]+'/sim/world.gd';s=open(p).read()
a='return p.act.get("k", "") == "sleep" and p.path.is_empty()'
assert s.count(a)==1
s=s.replace(a,'return (p.act.get("k", "") == "sleep" or p.act.get("asleep", false)) and p.path.is_empty()')
b='else p.act.get("k", ""), "status"'
assert s.count(b)==1
s=s.replace(b,'else "sleep" if asleep(p) else p.act.get("k", ""), "status"')
open(p,'w').write(s)
