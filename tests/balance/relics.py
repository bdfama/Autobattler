"""python3 tests/balance/relics.py [FIGHTS] [relic,relic] [solo]  (SET=rule=value,... works too)"""
import subprocess,os,sys
R=os.path.abspath(os.path.dirname(__file__)+"/../..")
n,only,solo=(sys.argv[1:]+['120','',''][len(sys.argv)-1:])[:3]
ps=[subprocess.Popen(["godot","--headless","--path",R,"-s","tests/balance/relics.gd"],env={**os.environ,'N':n,'ONLY':only,'SOLO':'1' if solo else '','SHARD':str(s)},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True) for s in range(4)]
rows=[]
for p in ps:
    t=p.communicate()[0]
    if 'SCRIPT' in t: print(t[t.index('SCRIPT'):][:600])
    rows+=[l.split()[1:] for l in t.splitlines() if l.startswith('R ')]
rar=['Common','Uncommon','Rare','Legendary','Epic']
print('margin change | +/- error | base win% | fights turned into a win% / loss%')
for k in (0,1,2,4,3):
    l=sorted((r for r in rows if int(r[1])==k),key=lambda r:-float(r[2]))
    if l: print('== %s, mean %+.3f'%(rar[k],sum(float(r[2]) for r in l)/len(l)))
    for r in l: print('%-28s %+.3f +/-%.3f  base %s  +%s/-%s'%(r[0],float(r[2]),float(r[3]),r[4],r[5],r[6]))
