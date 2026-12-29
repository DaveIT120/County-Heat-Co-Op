"""Töne der Laseruhr und der aufgeschossenen Schlösser: selbst gerechnet, keine Fremdaufnahmen.
python3 art/make_laser.py"""
import numpy as np, wave, os
R=44100; OUT=os.path.join(os.path.dirname(__file__),'..','assets','audio','gun')
rng=np.random.default_rng(7)
def save(name,x,peak=0.8):
    x=x/np.max(np.abs(x))*peak
    with wave.open(os.path.join(OUT,name+'.wav'),'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((x*32767).astype('<i2').tobytes())
def band(n,lo,hi):
    s=np.fft.rfft(rng.standard_normal(n)); f=np.fft.rfftfreq(n,1/R)
    s*=np.clip((f-lo)/(lo*0.3+1),0,1)*np.clip((hi-f)/(hi*0.3),0,1); return np.fft.irfft(s,n)
# Brennen: nahtlose Schleife, ganze Perioden in einer Sekunde
n=R; t=np.arange(n)/R
hum=sum(np.sin(2*np.pi*f*t+p)*a for f,a,p in [(110,.5,0),(220,.35,1),(441,.22,2),(887,.16,.5),(1764,.10,1.3)])*(1+0.18*np.sin(2*np.pi*23*t))
fizz=band(n,2600,9500); fizz/=np.max(np.abs(fizz)); fizz*=0.35+0.65*(np.sin(2*np.pi*7*t)*np.sin(2*np.pi*13*t))**2
save('laser_burn',hum*0.55+fizz*0.6,0.7)
n=int(R*0.32); t=np.arange(n)/R
save('laser_on',np.sin(2*np.pi*(700*t+1500*t**2))*np.exp(-t*9)*np.minimum(1,t/0.004)+0.25*band(n,3000,9000)*np.exp(-t*20),0.6)
# Schloss springt auf: harter Metallschlag, Bügel klirrt, fällt zu Boden
n=int(R*1.0); t=np.arange(n)/R; x=band(n,300,9000)*np.exp(-t*55)*3
for f,a,d in [(1830,1,16),(2710,.8,20),(4120,.6,26),(5630,.4,30)]: x+=a*np.sin(2*np.pi*f*t)*np.exp(-t*d)*0.25*np.std(x)*6
for at,v in [(0.42,.5),(0.55,.3),(0.64,.16)]:
    k=int(at*R); m=n-k; s=np.arange(m)/R
    x[k:]+=v*np.std(x)*4*sum(np.sin(2*np.pi*f*s)*np.exp(-s*d) for f,d in [(2350,24),(3980,30),(6100,40)])*0.4
fade=int(R*0.08); x[-fade:]*=np.linspace(1,0,fade)**2
save('lock_break',x,0.85)
