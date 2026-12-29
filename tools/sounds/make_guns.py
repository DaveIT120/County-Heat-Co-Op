"""Schussgeräusche je Waffe aus echten Aufnahmen: The Free Firearm Sound Library (Ben Jaszczak u. a., CC0),
Kopie https://github.com/buddingmonkey/FreeFirearmsSFXLibrary. Aufruf: python make_guns.py <Ordner der Bibliothek> <Zielordner>,
danach pack_guns.gd mit dem Zielordner.
Jeder Schuss wird einzeln am Knall geschnitten, je Waffe gestimmt, gemischt und bis auf echte Stille ausgeblendet."""
import numpy as np, subprocess, sys, os, wave
from scipy.signal import butter, sosfilt, resample_poly
from fractions import Fraction
R=44100; LIB=sys.argv[1]; OUT=os.path.join(sys.argv[2],""); os.makedirs(OUT,exist_ok=True)
P="Prepared SFX/"
# Name: Datei, Beginn der einzelnen Schüsse
SRC={"1911":("1911/A_42P",[.94,5.0]),"3006":("1917/B_24P",[1.308,6.73]),"ak":("AK-47/C_28P",[.61,3.256,6.02,9.156]),"ar":("AR-15/D_32P",[.702,5.646]),"arisaka":("Arisaka/E_25P",[.522,4.03]),
"bersa":("Bersa/F_47P",[.334,4.408]),"cd":("CD/H_21P",[.464,3.074]),"kg":("Carl Gustav M45/G_31P",[.31,3.5,6.726]),"marlin":("Marlin 336/I_22P",[.74,7.002]),"m12":("Model 12/K_22P",[.842,7.444]),
"1894":("Model 1894/L_23P",[.572,4.122]),"mosin":("Mosin Nagant/M_21P",[1.032,5.018,9.154,14.136]),"mossberg":("Mossberg/N_30P",[1.696,4.96]),"nova":("Nova/O_21P",[.43,3.464]),"ppsh":("PPSh/P_30P",[.968,4.386,8.242,11.42,15.09]),
"mk3":("Ruger Mark III/R_35P",[.48,4.482]),"six":("Ruger Single Six/S_14P",[.666,5.454]),"sks":("SKS/U_14P",[3.576,6.754,10.21,13.29,16.776]),"blackout":("Savage 10 .300 Blackout/T_27P",[.95,4.968]),
"sw":("Smith & Wesson 642/V_27P",[.804,6.218]),"tikka":("Tikka/W_29P",[.576,5.664]),"ppq":("Walther PPQ/X_39P",[1.406,6.444,10.66]),
"far_pistol":("1911/A_34P",[1.542,6.654]),"far_smg":("Carl Gustav M45/G_20P",[2.258,5.266]),"far_rifle":("AR-15/D_24P",[.548,3.91]),"far_big":("Tikka/W_24P",[.754,5.376]),"far_shotgun":("Nova/O_17P",[.692,3.708]),
"quiet":("../Master Tracks/Marvel Suppressed .22 Handgun/J_0",[3.52,5.944,8.094,10.226,12.604,14.766])}
_c={}
def raw(name):
    if name not in _c:
        d=subprocess.run(["ffmpeg","-v","error","-i",os.path.join(LIB,P,SRC[name][0]+".wav"),"-ar",str(R),"-f","f32le","-ac","2","-"],capture_output=True,check=True).stdout
        x=np.frombuffer(d,"<f4").reshape(-1,2); _c[name]=x[:,int(np.abs(x[:,1]).max()>np.abs(x[:,0]).max())].astype(float)   # eine Seite: Mischen löscht Höhen aus
    return _c[name]
def filt(x,kind,f,order=2): return sosfilt(butter(order,f,kind,fs=R,output="sos"),x)
def cut(name,k,pitch,length):
    """Ein Schuss, genau vom Knall an."""
    x=raw(name); marks=SRC[name][1]; at=int(marks[k%len(marks)]*R); win=x[at-int(.03*R):at+int(.05*R)]; first=np.argmax(np.abs(win)>.12*np.abs(win).max())
    a=at-int(.03*R)+first-int(.0015*R); n=int((length*pitch+.05)*R); y=x[max(0,a):a+n].copy()
    f=Fraction(1/pitch).limit_denominator(200); y=resample_poly(y,f.numerator,f.denominator) if f!=1 else y
    m=int(length*R); y=np.pad(y,(0,max(0,m-len(y))))[:m]; y=filt(y,"highpass",38); return y/np.abs(y).max()
def sub(n,f0,f1,decay): t=np.arange(n)/R; f=f1+(f0-f1)*np.exp(-t*22); return np.sin(2*np.pi*np.cumsum(f)/R)*np.exp(-t*decay)*np.minimum(1,t/.0015)
def hiss(n,lo,hi,env,seed): x=np.random.default_rng(seed).standard_normal(n); return filt(filt(x,"highpass",lo),"lowpass",hi)*env
def finish(x,loud,fade):
    n=len(x); k=int(.0008*R); x[:k]*=np.linspace(0,1,k); f=int(fade*n); x[-f:]*=np.cos(np.linspace(0,np.pi/2,f))**2; x[-32:]=0
    head=lambda v: np.sqrt(np.mean(v[:int(.09*R)]**2))
    for _ in range(6): x=np.tanh(x*np.clip(loud/head(x),.2,6)); 
    x=x/max(1,np.abs(x).max()/.97); x[-32:]=0; return x
def save(name,x):
    w=wave.open(OUT+name+".wav","wb"); w.setparams((1,2,R,0,"NONE","")); w.writeframes((np.clip(x,-1,1)*32767).round().astype("<i2").tobytes()); w.close()
# Waffe: Quelle, Tonhöhe, Länge, Lautheit; dazu mix=[(Quelle, Tonhöhe, Anteil)], sub=Tiefschlag, bright/dull=Klang
G={
"pistol":("ppq",1.0,1.15,.30,{}),"compact_pistol":("bersa",1.06,1.0,.27,{}),"heavy_pistol":("1911",.96,1.3,.32,{"sub":.25}),
"double_revolver":("sw",.90,1.4,.34,{"sub":.35,"mix":[("1894",1.1,.25)]}),"single_revolver":("six",.72,1.5,.33,{"sub":.3,"mix":[("marlin",1.05,.5)]}),"gold_revolvers":("sw",1.02,1.4,.34,{"sub":.3,"ping":.10}),
"glock_auto":("ppq",1.12,.62,.29,{}),"deagle":("1911",.78,1.7,.40,{"sub":.7,"mix":[("mosin",.95,.55)]}),"flare_pistol":("cd",1.3,1.5,.27,{"dull":2600,"whoosh":.35}),
"police_smg":("kg",1.10,.70,.28,{}),"machine_pistol":("1911",1.14,.62,.29,{}),"quiet_smg":("kg",.98,.72,.28,{}),"bullpup_smg":("ppsh",1.0,.68,.28,{}),"pdw":("ppsh",1.2,.62,.28,{"mix":[("mk3",1.0,.45)]}),
"vector_smg":("1911",1.26,.48,.29,{"mix":[("kg",1.25,.6)],"sub":.15}),
"pump_shotgun":("nova",1.0,1.7,.38,{"sub":.35}),"auto_shotgun":("m12",1.06,1.3,.37,{"sub":.25}),"double_shotgun":("cd",.88,1.8,.40,{"sub":.5}),"sawed_shotgun":("mossberg",.84,1.9,.42,{"sub":.65,"mix":[("nova",.9,.4)]}),
"drum_shotgun":("m12",.94,.95,.38,{"sub":.4,"mix":[("mossberg",1.1,.4)]}),
"light_carbine":("ar",1.0,.85,.31,{}),"full_rifle":("ak",.96,.90,.33,{"sub":.2}),"bullpup_rifle":("ar",1.12,.80,.31,{"mix":[("sks",1.1,.45)]}),"burst_carbine":("sks",1.16,.75,.31,{}),
"battle_rifle":("3006",1.06,1.5,.36,{"sub":.3}),"marksman_rifle":("mosin",1.04,1.9,.37,{"sub":.35}),"lever_rifle":("marlin",.98,1.7,.35,{"sub":.25}),"bolt_rifle":("tikka",.97,2.3,.38,{"sub":.4}),
"silent_rifle":("blackout",.90,1.9,.36,{"sub":.35}),"anti_rifle":("arisaka",.66,2.8,.44,{"sub":1.0,"mix":[("tikka",.8,.6)]}),
"light_mg":("ar",.88,.85,.33,{"sub":.3,"mix":[("ak",.95,.5)]}),"heavy_mg":("3006",.76,1.05,.40,{"sub":.7,"mix":[("mosin",.85,.6)]}),"minigun":("ak",1.18,.42,.33,{"sub":.35,"mix":[("ar",1.1,.4)]}),
"quiet_pistol":("quiet",.88,.55,.20,{"dull":5600}),"quiet_rifle":("quiet",.70,.80,.22,{"mix":[("blackout",.8,.22)],"dull":3800}),"quiet_shotgun":("quiet",.52,.80,.24,{"mix":[("nova",.8,.3)],"dull":2600}),
"far_pistol":("far_pistol",1.0,1.6,.20,{"dull":3400}),"far_smg":("far_smg",1.05,.9,.19,{"dull":3200}),"far_rifle":("far_rifle",.96,1.6,.22,{"dull":3000}),"far_big":("far_big",.84,2.6,.25,{"dull":2300,"sub":.3}),"far_shotgun":("far_shotgun",.9,1.9,.23,{"dull":2500,"sub":.25}),
}
for i,(name,(src,pitch,length,loud,o)) in enumerate(G.items()):
    for k in range(3):
        p=pitch*(1,.985,1.02)[k]; x=cut(src,k,p,length); n=len(x); t=np.arange(n)/R
        for s,q,share in o.get("mix",[]): x=x+cut(s,k+1,q,length)*share
        x=x*np.exp(-t*(2.4 if name.startswith("far_") else 3.0 if length<.7 else 1.0))   # Echo vom Schießstand zurücknehmen
        if "dull" in o: x=filt(x,"lowpass",o["dull"])
        if "sub" in o: x=x+sub(n,130,46,11 if length>1 else 17)*o["sub"]
        if "ping" in o:
            for f,a in ((3120,1),(4710,.6),(6240,.35)): x=x+np.sin(2*np.pi*f*t)*np.exp(-t*7)*np.minimum(1,t/.004)*o["ping"]*a
        if "whoosh" in o: x=x+hiss(n,500,5200,np.minimum(1,t/.09)*np.exp(-t*2.6),k+3)*o["whoosh"]
        save("%s_%d"%(name,k+1),finish(x,loud,.45))
# Raketenwerfer: Ausstoß plus Triebwerk. Panzerkanone. Flammenstoß ohne Aufnahme.
for k in range(2):
    n=int(2.2*R); t=np.arange(n)/R; x=cut("mossberg",k,.60,2.2)*.8+sub(n,95,38,7)*.8+hiss(n,180,4200,np.minimum(1,t/.05)*np.exp(-np.maximum(0,t-.25)*2.4),k+20)*.55; save("rocket_%d"%(k+1),finish(x,.36,.5))
    n=int(3.4*R); x=cut("arisaka",k,.42,3.4)+cut("cd",k,.40,3.4)*.7+sub(n,80,28,4.5)*1.3; save("tank_%d"%(k+1),finish(x,.46,.5))
    n=int(.9*R); t=np.arange(n)/R; g=np.random.default_rng(k+40).standard_normal(n); flutter=1+.5*filt(g,"lowpass",22)/np.std(filt(g,"lowpass",22))*.6
    save("flame_%d"%(k+1),finish(hiss(n,90,1500,np.sin(np.pi*np.minimum(1,t/.9))**.7*flutter,k+50),.16,.4))
