"""Wassergeräusche selbst berechnet (keine fremden Aufnahmen): Platscher, Blasen, dumpfes Rauschen unter Wasser."""
import numpy as np, wave, os
R=44100; rng=np.random.default_rng(7); OUT=os.path.join(os.path.dirname(__file__),"../../assets/audio/water/")
def low(x,f):
    a=np.exp(-2*np.pi*np.broadcast_to(f,x.shape)/R); y=np.zeros_like(x); s=0.0
    for i in range(len(x)): s=(1-a[i])*x[i]+a[i]*s; y[i]=s
    return y
def bubble(t0,f,d,amp,n):
    t=np.arange(int(d*R))/R; b=np.sin(2*np.pi*(f*t+f*0.9*t*t/d*0.5))*np.exp(-t*5.5/d)*np.minimum(1,t/0.002)*amp
    y=np.zeros(n); i=int(t0*R); m=min(len(b),n-i); y[i:i+m]=b[:m]; return y
def save(name,x,peak=0.8,fade=0.03):
    k=int(fade*R)
    if fade: x[:32]*=np.linspace(0,1,32); x[-k:]*=np.linspace(1,0,k)**2
    x=x/np.max(np.abs(x))*peak
    w=wave.open(OUT+name+".wav","wb"); w.setparams((1,2,R,0,"NONE","")); w.writeframes((x*32767).astype("<i2").tobytes()); w.close()
for k,(d,heavy) in enumerate([(1.3,1.0),(1.1,0.8)]):
    n=int(d*R); t=np.arange(n)/R; noise=rng.standard_normal(n)
    body=low(low(noise,350+5200*np.exp(-t*7)),500+6500*np.exp(-t*5))*(np.minimum(1,t/0.006)*np.exp(-t*4.6))
    spray=noise-low(noise,np.full(n,3500.0)); spray*=np.exp(-((t-0.16)/0.13)**2)*0.10
    thump=np.sin(2*np.pi*(95*t-60*t*t))*np.exp(-t*13)*0.45*heavy
    x=body*2.2+spray+thump
    for _ in range(26): x+=bubble(rng.uniform(0.08,d*0.7),rng.uniform(320,1300),rng.uniform(0.03,0.09),rng.uniform(0.03,0.13),n)
    save("splash_%d"%(k+1),x)
n=int(0.5*R); t=np.arange(n)/R; noise=rng.standard_normal(n)
x=low(low(noise,np.full(n,1500.0)),np.full(n,2300.0))*np.sin(np.pi*np.minimum(1,t/0.5))**2*0.8
for _ in range(9): x+=bubble(rng.uniform(0.02,0.36),rng.uniform(350,900),0.06,rng.uniform(0.04,0.1),n)
save("stroke",x,0.5)
for k in range(2):
    n=int(1.0*R); x=np.zeros(n)
    for i in range(24): x+=bubble(rng.uniform(0,0.75)**1.3,rng.uniform(260,980)*(1+0.4*i/24),rng.uniform(0.04,0.11),rng.uniform(0.2,1.0),n)
    save("bubbles_%d"%(k+1),low(x,np.full(n,1800.0)),0.6)
# Schleife: ganze Perioden, daher nahtlos
n=int(6*R); spec=np.zeros(n//2+1,complex); f=np.fft.rfftfreq(n,1/R); m=(f>25)&(f<420)
spec[m]=(rng.standard_normal(m.sum())+1j*rng.standard_normal(m.sum()))/np.sqrt(f[m])*np.exp(-f[m]/140)
x=np.fft.irfft(spec,n); t=np.arange(n)/n; x*=1+0.35*np.sin(2*np.pi*2*t)+0.2*np.sin(2*np.pi*5*t+1); save("under",x,0.5,0)
