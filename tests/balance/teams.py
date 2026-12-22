"""python3 tests/balance/teams.py hero|pair LEVEL ACT FLOOR FIGHTS [rule=value,...]"""
import subprocess,os,sys,re,collections,json,glob
R=os.path.abspath(os.path.dirname(__file__)+"/../..")+"/"
def run(mode,lv,act,fl,n,set_=''):
    ps=[subprocess.Popen(["godot","--headless","--path",R,"-s","tests/balance/teams.gd"],env={**os.environ,'MODE':mode,'LV':str(lv),'ACT':str(act),'FLOOR':str(fl),'N':str(n//4),'SEED':str(s),'SET':set_},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True) for s in range(4)]
    rows=[]
    for p in ps:
        t=p.communicate()[0]
        if 'SCRIPT' in t: print(t[t.index('SCRIPT'):][:600]); sys.exit()
        rows+=[l.split() for l in t.splitlines() if l.startswith('R ')]
    return [(float(a),float(b),c.split(',')) for _,a,b,c in rows]
info={}
for f in glob.glob(R+'data/units/heroes/*.tres'):
    t=open(f).read(); info[re.search(r'^id = &"(.*)"',t,re.M)[1]]=(re.search(r'hero_classes/(\w+)',t)[1],['','Wat','Nat','Fir','Sha','Lig'][int(re.search(r'^element = (\d)',t,re.M)[1])],'NM'[int(re.search(r'hero_type = (\d)',t)[1])-1])
def rep(rows,mode):
    N=len(rows);mean=sum(r[0] for r in rows)/N;ts=sorted(r[1] for r in rows)
    print('win %d%% margin %.2f median %.0fs p90 %.0fs'%(100*sum(r[0]>0 for r in rows)/N,mean,ts[N//2],ts[int(N*.9)]))
    g=collections.defaultdict(list)
    for m,_,names in rows:
        for x in names:
            hs=x.split('+')
            for h in hs: 
                if mode=='hero': g['h '+h].append(m)
                g['c '+info[h][0]].append(m); g['e '+info[h][1]].append(m)
            if mode=='pair':
                a,b=hs; g['p '+'+'.join(sorted((info[a][0],info[b][0])))].append(m); g['s same' if info[a][1]==info[b][1] else 's diff'].append(m); g['q '+x].append(m)
    for k in 'cesh' if mode=='hero' else 'cesp':
        l=sorted(((sum(v)/len(v)-mean,n[2:],len(v)) for n,v in g.items() if n[0]==k),reverse=True)
        if l: print(k,' '.join('%s %+.2f'%(n,d) for d,n,_ in l))
if __name__=='__main__':
    mode,lv,act,fl,n=sys.argv[1],*map(int,sys.argv[2:6]); rep(run(mode,lv,act,fl,n,sys.argv[6] if len(sys.argv)>6 else ''),mode)
