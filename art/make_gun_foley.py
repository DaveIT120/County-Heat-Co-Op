"""Eigene Waffengeräusche für Nachladen und Ansehen: reine Synthese, keine Fremdaufnahmen."""
import numpy as np, wave, os
R=44100; rng=np.random.default_rng(7)
OUT=os.path.join(os.path.dirname(__file__),'..','assets','audio','gun')
def t(d): return np.arange(int(R*d))/R
def band(x,lo,hi):
    f=np.fft.rfft(x); w=np.fft.rfftfreq(len(x),1/R)
    f*=1/(1+(lo/np.maximum(w,1))**4)*1/(1+(w/hi)**4); return np.fft.irfft(f,len(x))
def click(d=.09,tones=((2100,.5),(3400,.35),(5200,.2)),noise=.8,decay=60,lo=500,hi=9000,thud=0):
    x=t(d); s=band(rng.normal(size=len(x)),lo,hi)*np.exp(-x*decay*2.2)*noise
    for f,a in tones: s+=a*np.sin(2*np.pi*f*x+rng.uniform(0,6))*np.exp(-x*decay*rng.uniform(.7,1.2))
    if thud: s+=thud*np.sin(2*np.pi*(150*x-120*x*x))*np.exp(-x*38)
    return s
def scrape(d,lo=1500,hi=7000,a=.25):
    x=t(d); e=np.sin(np.pi*x/d)**.7
    return band(rng.normal(size=len(x)),lo,hi)*e*a*(1+.5*np.sin(2*np.pi*70*x))
def mix(*parts):
    n=max(int(R*o)+len(s) for o,s in parts); y=np.zeros(n)
    for o,s in parts: i=int(R*o); y[i:i+len(s)]+=s
    return y
S={
 'mag_out':mix((0,click(tones=((2600,.4),(4100,.3)),decay=90)),(.03,scrape(.13,900,5000,.35)),(.15,click(.06,((900,.3),),.4,80))),
 'mag_in':mix((0,scrape(.09,900,5000,.4)),(.085,click(.14,((1300,.5),(2300,.4),(3700,.2)),1.0,50,250,8000,.9))),
 'bolt':mix((0,click(.05,((1800,.4),),.6,90)),(.02,scrape(.12,1400,6500,.45)),(.15,click(.08,((1500,.4),(2900,.3)),.8,60,400,8000,.4)),(.20,scrape(.06,1400,6500,.35)),(.255,click(.16,((1100,.5),(2100,.5),(3900,.25)),1.1,42,300,9000,.8))),
 'slide':mix((0,scrape(.035,1500,7000,.4)),(.03,click(.15,((1500,.5),(2700,.5),(4300,.3)),1.1,48,350,9500,.7))),
 'slap':click(.13,((700,.3),(1600,.3)),1.0,55,180,5000,1.0),
 'shell_in':mix((0,scrape(.07,700,4000,.35)),(.065,click(.10,((1250,.4),(2400,.25)),.8,65,300,6000,.4))),
 'cylinder':mix((0,click(.05,((2400,.4),),.6,95)),(.05,click(.12,((1700,.4),(3100,.3)),.7,55))),
 'ratchet':mix(*[(.0+sum(.022*1.10**k for k in range(i)),click(.04,((3000,.35),(4700,.25)),.5*(.97**i),120)) for i in range(16)]),
 'latch_shut':click(.18,((950,.5),(1900,.5),(3300,.3)),1.1,40,250,9000,1.0),
 'hinge':mix((0,click(.06,((1700,.4),),.7,80)),(.04,scrape(.16,500,2600,.35)),(.19,click(.10,((800,.4),(1500,.3)),.7,50,200,5000,.7))),
 'brass':mix(*[(o,click(.22,((f,.35),(f*1.52,.25),(f*2.3,.12)),.12,28,2000,12000)) for o,f in ((0,3300),(.07,3900),(.12,3050),(.21,4300),(.29,3500))]),
 'screw':mix(*[(i*.085,scrape(.075,1100,4800,.4)) for i in range(4)]),
 'gas':scrape(.45,2500,9000,.35)*np.linspace(1,.2,int(R*.45)),
 'slosh':mix((0,band(rng.normal(size=int(R*.22)),250,1300)*np.sin(np.pi*np.arange(int(R*.22))/(R*.22))*.7),(.12,band(rng.normal(size=int(R*.18)),400,1900)*np.sin(np.pi*np.arange(int(R*.18))/(R*.18))*.5)),
 'whirl':mix(*[(i*.13,band(rng.normal(size=int(R*.12)),500,2600)*np.sin(np.pi*np.arange(int(R*.12))/(R*.12))**2*.6) for i in range(5)]),
 'rocket_in':mix((0,scrape(.30,300,2400,.5)),(.29,click(.20,((500,.5),(1100,.4),(2100,.2)),1.0,32,150,5000,1.2))),
}
os.makedirs(OUT,exist_ok=True)
for n,s in S.items():
    s=s/np.max(np.abs(s))*.62; s[-200:]*=np.linspace(1,0,200)
    with wave.open(os.path.join(OUT,n+'.wav'),'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((s*32767).astype('<i2').tobytes())
