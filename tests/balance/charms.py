"""python3 tests/balance/charms.py [FIGHTS] [charm,charm] [long]  (SET=rule=value,... works too)
Default 8 fights per act takes about 1.5 minutes; tune with 48 (some charms at a time).
long = fights as long as planned (about 30 s for the first one): 2.6x enemy HP, lower enemy attack."""
import subprocess,os,sys
R=os.path.abspath(os.path.dirname(__file__)+"/../..")
n,only,mode=(sys.argv[1:]+['8','',''][len(sys.argv)-1:])[:3]
sets=os.environ.get('SET','')
if mode=='long': sets=','.join(filter(None,['enemy_hp_factor=13,elite_hp_factor=12,boss_hp_factor=10.4,enemy_attack_factor=0.15,elite_attack_factor=0.155,boss_attack_factor=0.135',sets]))
P=os.cpu_count() or 4
ps=[subprocess.Popen(["godot","--headless","--path",R,"-s","tests/balance/charms.gd"],env={**os.environ,'N':n,'ONLY':only,'SET':sets,'PART':str(s),'PARTS':str(P)},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True) for s in range(P)]
rows={}
for p in ps:
    try: t=p.communicate(timeout=float(os.environ.get('LIMIT',900)))[0]
    except subprocess.TimeoutExpired: p.kill(); t=p.communicate()[0]; print('TIMEOUT: lower FIGHTS')
    if 'SCRIPT' in t: print(t[t.index('SCRIPT'):][:600])
    for l in t.splitlines():
        if l.startswith('C '):
            f=l.split()[1:]; rows.setdefault((int(f[1]),f[0]),{})[int(f[2])]=[float(f[3]),float(f[4]),int(f[5]),float(f[6])]
names={0:'Common',1:'Uncommon',2:'Rare',4:'Epic',3:'Legendary'}
rows={k:r for k,r in rows.items() if len(r)==3}
print('margin change per act 1/2/3 and mean (+/- error of the mean)')
for k in (0,1,2,4,3):
    l=sorted(((sum(v[0] for v in r.values())/3,i,r) for (q,i),r in rows.items() if q==k),reverse=True)
    if l: print('== %s, mean %+.3f'%(names[k],sum(x[0] for x in l)/len(l)))
    for m,i,r in l: print('%-12s %+.3f %+.3f %+.3f | %+.3f +/-%.3f'%(i,r[1][0],r[2][0],r[3][0],m,sum(r[a][1]**2 for a in r)**.5/3))
rows={k:r for k,r in rows.items() if len(r)==3}
if rows:
    for a in (1,2,3): print('act %d: base win %.0f%%, base fight %.0f s'%(a,sum(r[a][2] for r in rows.values())/len(rows),sum(r[a][3] for r in rows.values())/len(rows)))
