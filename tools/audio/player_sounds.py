"""Writes the sounds of David and Gwyn (run from the repo root): low health and death."""
import wave,array,math
R=44100
def save(p,x,peak):
    m=max(map(abs,x));w=wave.open(p,'w');w.setnchannels(1);w.setsampwidth(2);w.setframerate(R)
    w.writeframes(array.array('h',[int(v/m*peak) for v in x]).tobytes());w.close()
def tone(f0,f1,d,dec,harm=(1,.4,.15)):
    n=int(R*d);ph=0;o=[]
    for i in range(n):
        t=i/R;ph+=2*math.pi*(f0+(f1-f0)*t/d)/R
        o.append(sum(h*math.sin(ph*(k+1)) for k,h in enumerate(harm))*math.exp(-t*dec)*min(1,t/.004)*min(1,(d-t)/.02))
    return o
def mix(parts,d):
    o=[0]*int(R*d)
    for at,g,x in parts:
        s=int(at*R)
        for i,v in enumerate(x):
            if s+i<len(o): o[s+i]+=g*v
    return o
thump=tone(120,55,.22,14,(1,.5,.25,.1))
# Low health: two heartbeats and a small warning note.
save('audio/sfx/low_health.wav',mix([(0,1,thump),(.2,.8,thump),(.42,.35,tone(440,415,.4,7))],.85),18000)
# Your death: a falling line over a deep thud.
save('audio/sfx/you_die.wav',mix([(0,1,tone(110,38,.6,5,(1,.5,.25))),(.05,.5,tone(392,385,.4,6)),(.28,.5,tone(311,305,.4,6)),(.51,.55,tone(207,190,.75,4))],1.3),20000)
