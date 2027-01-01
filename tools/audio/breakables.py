"""Mixes the breakables' sounds from the ElevenLabs takes: breakables.py <takes folder> <out folder>

Each smash is a recorded break over a falling thump, then its pieces coming down: a few
short ticks cut from the takes, timed to when the pieces land in the game (0.3 to 0.7 s)."""
import sys,os,numpy as np,soundfile as sf
from scipy.signal import resample_poly,butter,sosfilt
R=44100; raw,out=sys.argv[1:3]; os.makedirs(out,exist_ok=True); rng=np.random.default_rng(7)
def take(n,length,lead=.002):
    x,r=sf.read(f'{raw}/{n}.mp3'); x=x if x.ndim==1 else x.mean(1)
    if r!=R: x=resample_poly(x,R,r)
    m=np.abs(x); i=max(0,np.argmax(m>m.max()*.08)-int(lead*R)); x=x[i:i+int(length*R)].copy()
    x/=np.abs(x).max(); f=int(min(.12,length*.35)*R); x[-f:]*=np.linspace(1,0,f)**2; return x
def thump(hz,drop,sec):   # the weight under a hit: a falling sine
    t=np.arange(int(sec*R))/R; return np.sin(2*np.pi*np.cumsum(hz*(drop+(1-drop)*np.exp(-t*28)))/R)*np.exp(-t/(sec*.22))*np.minimum(1,t/.0015)
def lay(sec,*parts):
    y=np.zeros(int(sec*R))
    for x,g,at in parts:
        i=int(at*R); n=min(len(x),len(y)-i); y[i:i+n]+=x[:n]*g
    return y
def hp(x,f): return sosfilt(butter(2,f,'hp',fs=R,output='sos'),x)
def save(n,y,pk):
    y=hp(y,45); y=np.tanh(y*1.25); y*=pk/np.abs(y).max(); f=int(.03*R); y[-f:]*=np.linspace(1,0,f)
    sf.write(f'{out}/{n}.wav',y,R,subtype='PCM_16'); print(n,f'{len(y)/R:.2f}s rms {np.sqrt((y**2).mean()):.3f}')
def tick(n,sec,at=0):   # one piece landing: a short cut of a take, brightened and faded
    x=take(n,at+sec)[int(at*R):]; x=hp(x,250); m=np.abs(x); x=x[max(0,np.argmax(m>m.max()*.3)-60):]
    x=x[:int(sec*R)]/np.abs(x).max(); return x*np.exp(-np.arange(len(x))/R/(sec*.4))
def landing(names,sec,when,loud):   # each a little different, falling away
    return [(resample_poly(tick(names[k%len(names)],sec),100,int(100*rng.uniform(.9,1.25))),g*loud,at+rng.uniform(-.015,.015)) for k,(at,g) in enumerate(when)]
CLAY_LANDS=[(.30,1),(.36,.55),(.42,.8),(.50,.5),(.56,.6),(.63,.3),(.70,.35)]
WOOD_LANDS=[(.09,.9),(.17,.6),(.27,1),(.34,.7),(.42,.75),(.52,.45),(.62,.35)]
for i,(p,s) in enumerate([(1,2),(3,4),(4,2),(2,4)],1):
    save(f'pot_smash_{i}',lay(1.15,(take(f'pot_smash_{p}',.6),.9,0),(thump(165+12*i,.45,.2),.24,0),(take(f'shards_{s}',.75),.3,.1+.015*i),*landing([f'shards_{(s+k)%4+1}' for k in range(3)],.12,CLAY_LANDS,.36)),.82)
for i,p in enumerate([1,2,4],1):
    save(f'wood_smash_{i}',lay(1.0,(take(f'wood_smash_{p}',.85),.95,0),(thump(120+10*i,.45,.24),.5,0),*landing([f'wood_smash_{k}' for k in (4,1,2)],.13,WOOD_LANDS,.3)),.84)
save('loot_pop',lay(.6,(take('loot_pop_4',.5),1,0)),.5)
c=hp(take('glass_pickup_3',.5),500); save('glass_pickup',lay(.55,(c,1,0)),.5)
