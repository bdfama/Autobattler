"""python3 tests/balance/spells.py [FIGHTS] [spell,spell] [level]  (SET=rule=value,... works too)"""
import subprocess,os,sys
R=os.path.abspath(os.path.dirname(__file__)+"/../..")
GROUP=['old cards','damage','healing','buff','debuff']
RAR=['Common','Uncommon','Rare','Legendary','Epic']
def measure(n=150,only='',level=1):
    ps=[subprocess.Popen(["godot","--headless","--path",R,"-s","tests/balance/spells.gd"],env={**os.environ,'N':str(n),'ONLY':only,'LVL':str(level),'SHARD':str(s)},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True) for s in range(4)]
    rows={}
    for p in ps:
        t=p.communicate()[0]
        if 'SCRIPT' in t: print(t[t.index('SCRIPT'):][:600])
        for l in t.splitlines():
            if l.startswith('S '):
                i,g,r,c,m,e,cast=l.split()[1:]
                rows[i]=dict(group=int(g),rarity=int(r),cost=int(c),m=float(m),err=float(e),cast=int(cast))
    return rows
def report(rows):
    print('margin change per energy | +/- error | cast%')
    for g in range(5):
        for k in (0,1,2,4,3):
            l=sorted((x for x in rows.items() if x[1]['group']==g and x[1]['rarity']==k),key=lambda x:-x[1]['m'])
            if not l: continue
            print('== %s %s, mean %+.3f'%(GROUP[g],RAR[k],sum(v['m'] for i,v in l)/len(l)))
            for i,v in l: print('%-24s %+.3f +/-%.3f cast %d%%'%(i,v['m'],v['err'],v['cast']))
if __name__=='__main__':
    a=(sys.argv[1:]+['150','','1'][len(sys.argv)-1:])[:3]
    report(measure(int(a[0]),a[1],int(a[2])))
