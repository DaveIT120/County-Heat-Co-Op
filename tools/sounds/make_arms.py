"""Armbrust, anlaufende Minigun, Bratpfanne, Viehtreiber und Kettensäge, selbst berechnet (keine fremden Aufnahmen)."""
import numpy as np, wave, os
R=44100; rng=np.random.default_rng(11); OUT=os.path.join(os.path.dirname(__file__),"../../assets/audio/arms/")
def low(x,f):
    a=np.exp(-2*np.pi*f/R); y=np.zeros_like(x); s=0.0
    for i in range(len(x)): s=(1-a)*x[i]+a*s; y[i]=s
    return y
def save(name,x,peak):
    x[:40]*=np.linspace(0,1,40); k=int(0.03*R); x[-k:]*=np.linspace(1,0,k)**2; x=x/np.max(np.abs(x))*peak
    w=wave.open(OUT+name+".wav","wb"); w.setparams((1,2,R,0,"NONE","")); w.writeframes((x*32767).astype("<i2").tobytes()); w.close()
n=int(0.55*R); t=np.arange(n)/R; noise=rng.standard_normal(n)
x=0.9*np.sin(2*np.pi*(150*t-40*t*t)+3*np.exp(-t*30))*np.exp(-t*16)      # Sehne schwingt nach
x+=0.5*np.sin(2*np.pi*318*t)*np.exp(-t*24)+0.22*np.sin(2*np.pi*611*t)*np.exp(-t*34)
x+=low(noise,2600)*np.exp(-t*85)*2.2                                       # Schlag der Wurfarme
x+=(low(noise,3800)-low(noise,900))*np.exp(-((t-0.05)/0.045)**2)*0.5       # Bolzen zischt weg
save("crossbow",x,0.72)
n=int(1.5*R); t=np.arange(n)/R; f=60+330*np.minimum(1,t/0.55)**0.8*np.where(t>0.8,np.exp(-(t-0.8)*1.4),1)
p=2*np.pi*np.cumsum(f)/R; e=np.minimum(1,t/0.10)*np.where(t>0.8,np.exp(-(t-0.8)*3.2),1)
x=(np.sin(p)+0.5*np.sin(2*p)+0.35*np.sin(3.02*p)+0.2*np.sin(6*p))*e*(0.8+0.2*np.sin(p/6))
x+=low(rng.standard_normal(n),1800)*e*0.6
save("minigun_spin",low(x,4200),0.5)
n=int(1.3*R); t=np.arange(n)/R; x=np.zeros(n)
for f,a,d in [(412,1.0,4.2),(823,0.55,5.5),(1187,0.5,7.0),(1734,0.35,9.5),(2560,0.22,14.0),(3390,0.14,20.0)]: x+=a*np.sin(2*np.pi*f*t+rng.uniform(0,6))*np.exp(-t*d)*(1+0.12*np.sin(2*np.pi*5.5*t))
x+=low(rng.standard_normal(n),5200)*np.exp(-t*120)*2.0
save("pan_gong",x,0.7)
n=int(0.42*R); t=np.arange(n)/R; gate=(np.sin(2*np.pi*100*t)>0.35).astype(float)*(0.6+0.4*rng.random(n))
x=(rng.standard_normal(n)*0.8+np.sign(np.sin(2*np.pi*100*t))*0.5)*gate*np.exp(-t*2.2); x=x-low(x,700)
save("prod_zap",x,0.55)
for name,rate,dur,grit in [("saw_idle",62,1.55,0.5),("saw_cut",128,1.55,1.0)]:
    n=int(dur*R); t=np.arange(n)/R; f=rate*(1+0.05*np.sin(2*np.pi*3.1*t)+0.03*rng.random()); p=np.cumsum(f)/R
    x=np.tanh(3.0*(np.mod(p,1)-0.5)*np.exp(-np.mod(p,1)*3))+0.5*np.tanh(2*np.sin(2*np.pi*2.0*p))+0.35*np.sin(2*np.pi*5*p)
    x+=low(rng.standard_normal(n),3000)*grit*(0.5+0.5*np.mod(p,1)); e=np.minimum(1,t/0.05)*np.minimum(1,(dur-t)/0.18)
    save(name,low(x,3600)*e,0.6)
