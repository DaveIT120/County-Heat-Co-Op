"""Die Kreaturen der Anlage. Eigene Entwürfe.  python3 make.py [Nummer …]  ->  facility/models/<Nummer>.glb"""
import sys, os
import numpy as np
from shape import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../facility/models/')
S = lambda t, k=1, o=0: np.sin(TAU*(t*k+o)); C = lambda t, k=1, o=0: np.cos(TAU*(t*k+o)); P = lambda x: max(0.0, x)
def ease(t, a, b): x = np.clip((t-a)/(b-a), 0, 1); return x*x*(3-2*x)
R = np.random.default_rng(7)

def der_lange():
    """Dürr und zu groß, Arme mit drei Gliedern bis zum Boden. Statt eines Gesichts zwei Hände, die davor verwachsen sind; sie klappen auf."""
    c = Creature('096', 4); c.uv = 2.4; c.tris = 14000; c.grid = .0105; c.rough_bump = .0014; c.soft = .03; dark, hide, bone, raw = '#3a2f2b', '#5e4c43', '#a08c76', '#6a2420'
    c.mats = {'haut':dict(rough=0.62, grain=grain('haut')), 'knochen':dict(rough=0.5), 'auge':dict(rough=0.1, glow='#ffd9a0', power=1.6), 'horn':dict(rough=0.4)}
    c.bone('wurzel',None,0,1.16,0); c.bone('bauch','wurzel',0,1.30,0); c.bone('brust','bauch',0,1.55,-.02); c.bone('hals','brust',0,1.92,.02); c.bone('kopf','hals',0,2.10,.08)
    for i in range(9): # Wirbel
        y = 1.12+i*.095; c.limb('bauch' if y<1.5 else 'brust',(0,y,-.10-.03*np.sin(i*.4)),(0,y+.02,-.155-.03*np.sin(i*.4)),.020,.008,bone,.015)
    c.limb('wurzel',(-.09,1.14,0),(.09,1.14,0),.060,.060,dark); c.limb('bauch',(0,1.14,-.02),(0,1.50,-.03),.058,.062,dark,.05)
    c.ball('brust',(0,1.68,-.01),(.150,.215,.105),dark,.05); c.limb('brust',(-.20,1.86,-.01),(.20,1.86,-.01),.045,.045,hide,.04)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        for i in range(7):
            y = 1.82-i*.052; w = .150-.004*abs(i-2)**1.6
            c.limb('brust',(s*.02,y+.03,-.12),(s*w,y,-.02),.013,.015,hide,.018); c.limb('brust',(s*w,y,-.02),(s*.035,y-.055,.108-.006*i),.015,.010,bone,.018)
        c.ball('wurzel',(s*.09,1.17,.02),(.035,.075,.055),hide,.03,(0,0,s*20))
        c.bone('arm_'+n,'brust',s*.225,1.86,-.01); c.bone('unter_'+n,'arm_'+n,s*.285,1.40,-.05); c.bone('dritt_'+n,'unter_'+n,s*.265,.93,.03); c.bone('hand_'+n,'dritt_'+n,s*.285,.46,.02)
        c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.036,.024,hide); c.limb('unter_'+n,c.at('unter_'+n),c.at('dritt_'+n),.030,.021,dark); c.limb('dritt_'+n,c.at('dritt_'+n),c.at('hand_'+n),.027,.017,hide)
        for b in ('arm_','unter_','dritt_'): c.ball(b+n,c.at(b+n),.040 if b=='arm_' else .036,bone,.02)
        c.ball('hand_'+n,c.at('hand_'+n)+V(0,-.05,0),(.022,.058,.036),dark,.02)
        for i in range(4):
            a = c.at('hand_'+n)+V(0,-.09,-.032+i*.022); b = a+V(s*.012,-.13-.02*(i%3),-.012+.012*i); e = b+V(-s*.004,-.12,.012)
            c.limb('hand_'+n,a,b,.0115,.010,hide,.008); c.limb('hand_'+n,b,e,.0115,.007,dark,.008); c.cone('hand_'+n,e,e+V(-s*.004,-.055,.014),.0075,0,'#15100e','horn')
        c.limb('hand_'+n,c.at('hand_'+n)+V(0,-.04,.02),c.at('hand_'+n)+V(-s*.03,-.13,.075),.012,.008,hide,.01)
        c.bone('bein_'+n,'wurzel',s*.095,1.12,0); c.bone('knie_'+n,'bein_'+n,s*.125,.60,.03); c.bone('fuss_'+n,'knie_'+n,s*.125,.075,-.02)
        c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.052,.028,dark); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n),.033,.019,hide); c.ball('knie_'+n,c.at('knie_'+n)+V(0,0,.008),.041,bone,.02)
        c.limb('fuss_'+n,c.at('fuss_'+n)+V(0,-.02,-.03),(s*.135,.030,.11),.026,.020,dark,.02)
        for i in range(3): c.limb('fuss_'+n,(s*.135,.030,.10),(s*.135+(i-1)*.035,.016,.20),.013,.008,hide,.01)
        # Die verwachsenen Hände vor dem Gesicht
        c.bone('klappe_'+n,'kopf',s*.075,2.19,.05)
        c.ball('klappe_'+n,(s*.082,2.20,.075),(.020,.070,.052),hide,.012)
        for i in range(5):
            y = 2.275-i*.036; a = V(s*.080,y,.095); b = V(s*.066,y+.008,.158); e = V(-s*.030,y-.006+s*.008,.180-.004*abs(i-2))
            c.limb('klappe_'+n,a,b,.0165,.0165,hide,.008); c.limb('klappe_'+n,b,e,.0165,.0115,bone if i%2 else hide,.008)
    c.limb('hals',(0,1.86,0),(0,2.12,.05),.036,.030,dark,.04)
    for s in (-1,0,1): c.limb('hals',(s*.03,1.88,.04),(s*.022,2.10,.075),.010,.009,hide,.012)
    c.ball('kopf',(0,2.215,.035),(.088,.135,.105),dark,.04); c.ball('kopf',(0,2.30,-.03),(.070,.075,.085),hide,.04)
    c.carve('kopf',(0,2.195,.135),(.060,.105,.075),raw,.015)
    for i in range(13):
        a = i*2.4; r = .016+.0125*np.sqrt(i); c.orb('kopf',(np.cos(a)*r*1.0,2.225+np.sin(a)*r*1.25,.088-.10*r),.0085+.003*(i%3),'#f0d8a8')
    for i in range(12):
        a = TAU*i/12; p = V(np.cos(a)*.040,2.125+np.sin(a)*.028,.098); c.cone('kopf',p,V(np.cos(a)*.012,2.125+np.sin(a)*.008,.112),.0055,0)
    walk = lambda t, A, B, arm, lean, bob: ({'wurzel':(lean*.4,4*S(t),2*S(t)),'bauch':(lean*.5,-6*S(t),0),'brust':(lean*.6,-6*S(t),0),'hals':(-lean*.6,0,3*S(t)),'kopf':(-lean*.6+3*S(t,2),0,-5*S(t)),
        'bein_l':(-lean*.4-A*S(t),0,0),'bein_r':(-lean*.4+A*S(t),0,0),'knie_l':(8+B*P(C(t)),0,0),'knie_r':(8+B*P(-C(t)),0,0),'fuss_l':(-6+A*.4*S(t),0,0),'fuss_r':(-6-A*.4*S(t),0,0),
        'arm_l':(arm*S(t)-lean,0,4),'arm_r':(-arm*S(t)-lean,0,-4),'unter_l':(-14-10*S(t,1,.1),0,0),'unter_r':(-14+10*S(t,1,.1),0,0),'dritt_l':(-10-14*S(t,1,.2),0,0),'dritt_r':(-10+14*S(t,1,.2),0,0)},(0,bob*abs(S(t))-.03,0))
    c.clip('idle',4,lambda t:({'bauch':(10+2*S(t),0,0),'brust':(14+2*S(t,1,.1),3*S(t),0),'hals':(8,0,0),'kopf':(10+3*S(t,1,.2),0,9*S(t)),'arm_l':(-14,0,3+S(t)),'arm_r':(-14,0,-3-S(t)),'unter_l':(-10,0,0),'unter_r':(-8+3*S(t),0,0),'dritt_l':(4*S(t,2),0,0),'bein_l':(-6,0,0),'knie_l':(9,0,0)},(0,.01*S(t),0)))
    c.clip('walk',1.5,lambda t:walk(t,24,38,12,16,.03))
    def run(t):
        p, m = walk(t,48,78,40,46,.10); k = 3*np.sin(t*TAU*9)
        p.update({'klappe_l':(0,105+k,0),'klappe_r':(0,-105-k,0),'kopf':(-34+k,0,8*S(t,3)),'hand_l':(-20,0,0),'hand_r':(-20,0,0)}); return p, m
    c.clip('run',.62,run)
    def attack(t):
        a = ease(t,0,.35)-ease(t,.35,.55); b = ease(t,.35,.55)-ease(t,.75,1)
        return ({'bauch':(-12*a+26*b,0,0),'brust':(-16*a+30*b,0,0),'kopf':(10*a-40*b,0,0),'klappe_l':(0,115*max(a,b),0),'klappe_r':(0,-115*max(a,b),0),'arm_l':(-150*a-75*b,0,20*a),'arm_r':(-150*a-75*b,0,-20*a),'unter_l':(-50*a-6*b,0,0),'unter_r':(-50*a-6*b,0,0),'dritt_l':(-40*a,0,0),'dritt_r':(-40*a,0,0)},(0,0,.12*b))
    c.clip('attack',.7,attack,False)
    # Kauern: Knie am Kinn, die langen Arme doppelt um die Beine gelegt
    c.clip('sit',3,lambda t:({'wurzel':(14,0,0),'bauch':(26+3*S(t,2),0,0),'brust':(30+3*S(t,2,.1),0,2*S(t,5)),'hals':(22,0,0),'kopf':(20+4*S(t,2,.2),0,6*S(t)),'bein_l':(-134,6,0),'bein_r':(-134,-6,0),'knie_l':(142,0,0),'knie_r':(142,0,0),'fuss_l':(-20,0,0),'fuss_r':(-20,0,0),
        'arm_l':(-122,0,12),'arm_r':(-128,0,-12),'unter_l':(0,0,-98),'unter_r':(0,0,100),'dritt_l':(-8,0,-70),'dritt_r':(-8,0,72),'hand_l':(-20,0,0),'hand_r':(-20,0,0)},(0,-.90,-.05)))
    c.clip('death',1.4,lambda t:({'wurzel':(82*ease(t,.3,1),0,14*ease(t,.2,.8)),'bauch':(18*ease(t,0,.5),0,0),'brust':(24*ease(t,0,.6),0,0),'kopf':(30*ease(t,0,.4),0,30*ease(t,.5,1)),'bein_l':(-70*ease(t,0,.45)+60*ease(t,.5,1),0,0),'bein_r':(-60*ease(t,0,.45)+40*ease(t,.5,1),0,0),'knie_l':(110*ease(t,0,.45)-60*ease(t,.6,1),0,0),'knie_r':(100*ease(t,0,.45)-70*ease(t,.6,1),0,0),'arm_l':(-60*ease(t,.2,.8),0,30*ease(t,.4,1)),'arm_r':(-110*ease(t,.2,.8),0,-20*ease(t,.4,1))},(0,-1.03*ease(t,.1,.9),.25*ease(t,.3,1))),False)
    return c

def die_statue():
    """Verwitterte Grabfigur unter einem Steinschleier. Vier Haltungen; welche sie hat, wechselt nur, wenn keiner hinsieht."""
    c = Creature('173', 9); c.uv = 1.6; c.tris = 13500; c.grid = .0125; c.soft = .016; c.rough_bump = .0016; st, li, mo, bl = '#a39d8f', '#c2bcac', '#565c3c', '#1a1614'
    c.mats = {'haut':dict(rough=.95, grain=grain('stein')), 'knochen':dict(rough=.9)}
    c.bone('wurzel',None,0,.05,0); c.bone('huefte','wurzel',0,.95,0); c.bone('brust','huefte',0,1.25,0); c.bone('kopf','brust',0,1.62,.02)
    c.limb('wurzel',(0,.06,0),(0,.95,0),.30,.17,st,.05); c.limb('huefte',(0,.85,0),(0,1.25,0),.17,.15,st,.06); c.ball('brust',(0,1.38,0),(.205,.17,.135),st,.06)
    c.limb('brust',(-.18,1.47,0),(.18,1.47,0),.075,.075,st,.05); c.limb('kopf',(0,1.5,0),(0,1.66,.02),.065,.06,st)
    c.ball('kopf',(0,1.78,.03),(.105,.145,.12),li,.03)
    # Schleier: Tuch über Kopf und Schultern
    c.limb('kopf',(0,1.90,-.03),(0,1.50,-.09),.115,.165,st,.05); c.limb('kopf',(-.10,1.86,.00),(-.21,1.42,-.01),.035,.055,st,.05); c.limb('kopf',(.10,1.86,.00),(.19,1.60,-.01),.035,.030,st,.05)
    # Gesicht: glatt, die Augen leer, der Mund zu weit
    for s in (-1,1): c.carve('kopf',(s*.043,1.815,.150),(.026,.034,.040),bl,.012); c.limb('kopf',(s*.04,1.78,.146),(s*.055,1.66,.120),.008,.004,bl,.006)
    c.limb('kopf',(0,1.80,.145),(0,1.75,.163),.012,.016,li,.02); c.carve('kopf',(0,1.692,.135),(.066,.040,.045),bl,.012)
    for i in range(9):
        x = -.052+i*.013; c.cone('kopf',(x,1.722-.25*x*x*40*.1,.138-x*x*6),(x,1.698,.142-x*x*6),.0062,.0045,'#b8b09c',n=4); c.cone('kopf',(x,1.662+.25*x*x*4,.132-x*x*6),(x,1.688,.138-x*x*6),.0062,.0045,'#aaa28e',n=4)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; c.bone('arm_'+n,'brust',s*.215,1.46,0); c.bone('unter_'+n,'arm_'+n,s*.315,1.19,0); c.bone('hand_'+n,'unter_'+n,s*.40,.92,.02)
        c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.062,.050,st,.02); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n)+V(0,.06,0),.058,.082,st,.02); c.limb('unter_'+n,c.at('unter_'+n)+V(0,-.1,0),c.at('hand_'+n),.034,.026,li,.01)
        c.ball('hand_'+n,c.at('hand_'+n)+V(0,-.045,0),(.024,.050,.038),li,.02)
        for i in range(4 if s>0 else 3): a = c.at('hand_'+n)+V(0,-.08,-.03+i*.021); c.limb('hand_'+n,a,a+V(0,-.10+.008*abs(i-1),.006),.011,.007,li,.008)
        c.limb('hand_'+n,c.at('hand_'+n)+V(0,-.03,.03),c.at('hand_'+n)+V(0,-.09,.07),.011,.008,li,.01)
    c.carve('brust',(.16,1.33,.12),(.05,.10,.04),bl,.01,(0,0,25)); c.carve('wurzel',(-.24,.25,.17),(.09,.13,.07),bl,.015)
    def folds(p, d):
        a = np.arctan2(p[:,0], p[:,2]); y = p[:,1]; low = np.clip((1.15-y)/.8,0,1); veil = np.clip((y-1.45)/.2,0,1)*(p[:,2]<.06)
        return d+low*.020*np.sin(a*13+1.5*np.sin(y*5))+low*.010*np.sin(a*29+y*3)+veil*.010*np.sin(p[:,0]*75+y*9)
    c.shape = folds
    def paint(v, n, col):
        run = np.clip(c.n(v*np.array([1,.12,1]),40),0,2)[:,None]; col = col*(1-.28*run*(n[:,1:2]<.5)); m = np.clip(c.n(v,7)+.9*(n[:,1:2].T[0]-.2)+.5*(v[:,1]<.4)-.6,0,1)[:,None]*.75
        return col*(1-m)+rgb(mo)*m*.8
    c.paint = paint
    A = {'a':({'kopf':(16,0,0),'arm_l':(-34,0,-10),'arm_r':(-34,0,10),'unter_l':(-78,-46,0),'unter_r':(-84,46,0)},(0,0,0)),
         'b':({'brust':(4,14,0),'kopf':(4,-10,-26),'arm_l':(-82,0,8),'unter_l':(-14,0,0),'hand_l':(-24,0,0),'arm_r':(6,0,-6),'unter_r':(-16,0,0)},(0,0,0)),
         'c':({'wurzel':(7,0,0),'huefte':(8,0,0),'brust':(12,0,0),'kopf':(-26,0,8),'arm_l':(-96,0,22),'arm_r':(-104,0,-22),'unter_l':(-16,0,0),'unter_r':(-10,0,0),'hand_l':(-34,0,0),'hand_r':(-34,0,0)},(0,0,0)),
         'd':({'huefte':(0,-20,6),'brust':(10,-24,8),'kopf':(0,52,30),'arm_l':(-20,0,40),'unter_l':(-110,0,0),'arm_r':(-60,0,-30),'unter_r':(-120,0,0),'hand_r':(40,0,0)},(0,0,0))}
    for k, name in (('a','idle'),('b','walk'),('c','run'),('d','sit')): c.clip(name,.5,lambda t,k=k:A[k])
    c.clip('attack',.5,lambda t:({**A['c'][0],'brust':(24,0,0),'kopf':(-34,0,0)},(0,0,.10)),False)
    c.clip('death',1.2,lambda t:({'wurzel':(88*ease(t,0,1)**2,0,0)},(0,.10*ease(t,0,1),0)),False)
    return c

def das_reptil():
    """Halb verwestes Krokodil auf zu hohen Beinen: Rippen offen, Haut in Fetzen, zwei Kiefer hängen noch."""
    c = Creature('682', 12); c.uv = 1.5; c.tris = 14500; c.grid = .021; c.soft = .07; sk, be, ra, bo = '#4c5638', '#8a8660', '#7a221a', '#cdbd96'
    c.mats = {'haut':dict(rough=.55, grain=grain('schuppen'), bump=.8), 'knochen':dict(rough=.55), 'auge':dict(rough=.05, glow='#d8ff70', power=1.8)}
    c.bone('wurzel',None,0,.86,-.20); c.bone('brust','wurzel',0,.92,.25); c.bone('hals','brust',0,1.00,.62); c.bone('kopf','hals',0,1.06,.92); c.bone('kiefer','kopf',0,1.00,.95)
    for i,(y,z) in enumerate([(.84,-.55),(.74,-.90),(.60,-1.25),(.46,-1.60)]): c.bone('schwanz%d'%i,'wurzel' if i==0 else 'schwanz%d'%(i-1),0,y,z)
    c.ball('wurzel',(0,.86,-.25),(.25,.20,.36),sk,.10); c.ball('brust',(0,.93,.30),(.29,.25,.38),sk,.10); c.limb('hals',(0,.98,.55),(0,1.05,.90),.20,.155,sk,.08)
    T = [(0,.86,-.45)]+[tuple(c.at('schwanz%d'%i)) for i in range(4)]+[(.06,.36,-2.0)]
    for i in range(5): c.limb('schwanz%d'%max(0,i-1),T[i],T[i+1],[.19,.15,.11,.075,.045][i],[.15,.11,.075,.045,.012][i],sk,.06)
    # Kopf: breiter Schädel, lange Schnauze
    c.ball('kopf',(0,1.09,.98),(.165,.115,.17),sk,.05); c.limb('kopf',(0,1.075,1.08),(0,1.045,1.62),.105,.066,sk,.05); c.ball('kopf',(0,1.075,1.64),(.075,.045,.055),be,.03)
    c.limb('kiefer',(0,.985,.98),(0,.945,1.58),.085,.045,be,.04)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        c.ball('kopf',(s*.095,1.175,1.02),(.045,.045,.06),sk,.03); c.carve('kopf',(s*.135,1.165,1.04),(.028,.026,.032),'#0a0806',.01); c.orb('kopf',(s*.122,1.166,1.042),.018,'#d8e890')
        c.carve('kopf',(s*.045,1.12,1.66),.012,'#0a0806',.006)
        if s>0: c.carve('kopf',(.13,1.03,1.12),(.05,.05,.13),ra,.015)
        for i in range(12):
            z = 1.10+i*.043; w = .098-.0030*i; L = .055+.03*((i*7)%3==0)
            c.cone('kopf',(s*w,1.030-.002*i,z),(s*w*1.02,1.030-L,z+.006),.013,0,bo); c.cone('kiefer',(s*(w-.022),.965-.002*i,z+.02),(s*w*.86,1.010,z+.026),.011,0,bo)
        # offene Seite: Rippen stehen heraus
        c.carve('brust',(s*.30,.88,.20 if s>0 else .32),(.13,.17,.27 if s>0 else .16),ra,.03)
        for i in range(7):
            z = -.02+i*.085; f = 1 if s>0 else .6+.4*(i>3)
            if f<1: continue
            c.cone('brust',(s*.05,1.13,z),(s*.285,.98,z+.01),.018,.017,bo,bend=(0,.02,0)); c.cone('brust',(s*.283,.985,z+.01),(s*.17,.70,z+.04),.017,.007,bo,bend=(s*.045,0,0))
        for front in (1,0):
            b = ('vor_' if front else 'hin_')+n; z = .42 if front else -.36; x = .27 if front else .23; k = (s*(x+.17),.60,z-.10 if front else z+.12); f = (s*(x+.15),.12,z+.02 if front else z-.05)
            c.bone(b,'brust' if front else 'wurzel',s*x,.88,z); c.bone(b+'k',b,*k); c.bone(b+'f',b+'k',*f)
            c.limb(b,c.at(b),k,.115 if front else .125,.070,sk,.05); c.limb(b+'k',k,f,.068,.045,sk if front else be,.04); c.limb(b+'f',f,(f[0],.045,f[2]+.11),.052,.045,sk,.03)
            for i in range(4): a = (f[0]+(i-1.5)*.045,.045,f[2]+.12); e = (f[0]+(i-1.5)*.075,.035,f[2]+.21); c.limb(b+'f',a,e,.022,.015,be,.015); c.cone(b+'f',e,(e[0]*1.01,.004,e[2]+.075),.014,0,'#2a241a')
    for i in range(16):
        z = .85-i*.155; y = np.interp(z,[-2,-1.6,-1.25,-.9,-.55,-.2,.3,.62,.9],[.38,.50,.67,.85,1.0,1.05,1.17,1.17,1.18]); h = .11*np.exp(-((z+.1)/1.1)**2)+.03; b = 'hals' if z>.6 else 'brust' if z>.05 else 'wurzel' if z>-.5 else 'schwanz%d'%min(3,int((-z-.5)/.35))
        for s in ((-1,1) if z>-1.0 else (0,)): c.cone(b,(s*.07,y-.03,z+.03),(s*.09,y+h,z-.05),.035,0,'#241f16' if i%3 else bo,n=5)
    def rags(p, d): return d+.010*np.clip(c.n(p,5)-1.0,0,2)*4
    c.shape = rags
    c.paint = lambda v,n,col: (lambda m: col*(1-m)+rgb(ra)*m)(np.clip(c.n(v,5.0)*1.6-1.6,0,1)[:,None]*.9)*np.where(n[:,1:2]<-.4,1.25,1)
    c.paint = (lambda old: lambda v,n,col: old(v,n,col))(c.paint)
    def gait(t, A, L, speed):
        p = {'wurzel':(0,5*S(t),3*S(t)),'brust':(2*S(t,2),-7*S(t),-3*S(t)),'hals':(3*S(t,2),-4*S(t),0),'kopf':(-4*S(t,2),6*S(t),0),'kiefer':(10+7*S(t,2),0,0)}
        for i in range(4): p['schwanz%d'%i] = (-3,14*S(t,1,-.12*i),0)
        for b,o in (('vor_l',0),('hin_r',.08),('vor_r',.5),('hin_l',.58)): p[b] = (-A*S(t,1,o),0,0); p[b+'k'] = (L*P(C(t,1,o)),0,0); p[b+'f'] = (A*.5*S(t,1,o),0,0)
        return p, (0,.03*abs(S(t)),0)
    c.clip('walk',1.5,lambda t:gait(t,20,30,1)); c.clip('run',.7,lambda t:gait(t,36,55,2))
    c.clip('idle',4,lambda t:({'brust':(2*S(t),0,0),'hals':(4+3*S(t),8*S(t),0),'kopf':(-4,10*S(t,1,.1),4*S(t)),'kiefer':(8+7*P(S(t,2)),0,0),**{'schwanz%d'%i:(0,10*S(t,1,-.1*i),0) for i in range(4)}},(0,.012*S(t),0)))
    c.clip('sit',3,lambda t:({'kiefer':(4,0,0)},(0,-.4,0)))
    def att(t): a = ease(t,0,.35)-ease(t,.4,.55); b = ease(t,.4,.55)-ease(t,.8,1); return {'hals':(-24*a+18*b,0,0),'kopf':(-22*a+8*b,0,14*b),'kiefer':(46*a+4*b,0,0),'brust':(-10*a+8*b,0,0)},(0,.05*a,-.12*a+.30*b)
    c.clip('attack',.8,att,False)
    c.clip('death',1.5,lambda t:({'wurzel':(0,0,78*ease(t,.15,.9)),'hals':(18*ease(t,.3,1),20*ease(t,.4,1),0),'kiefer':(30*ease(t,.5,1),0,0),**{b:((-30 if 'l' in b[-1] else 30)*ease(t,.3,1),0,0) for b in ('vor_l','vor_r','hin_l','hin_r')},**{b+'k':(50*ease(t,.3,1),0,0) for b in ('vor_l','vor_r','hin_l','hin_r')}},(0,-.52*ease(t,.15,.9),0)),False)
    return c

def der_teer_opa():
    """Gebückter alter Mann, bis über die Ohren im Teer. Der Bart ist Teer, der Stock auch."""
    c = Creature('106', 21); c.uv = 1.8; c.tris = 13500; c.grid = .0115; ta, br, sk = '#0e0b09', '#20160f', '#8c7660'
    c.mats = {'haut':dict(rough=.16, grain=grain('teer'), bump=.7), 'auge':dict(rough=.05, glow='#e8dcc0', power=.9), 'knochen':dict(rough=.4)}; c.rough_bump = .0018
    c.bone('wurzel',None,0,.86,-.04); c.bone('bauch','wurzel',0,1.02,-.05); c.bone('brust','bauch',0,1.22,.00); c.bone('hals','brust',0,1.42,.17); c.bone('kopf','hals',0,1.48,.27); c.bone('bart','kopf',0,1.40,.36); c.bone('bart2','bart',0,1.18,.38)
    c.ball('wurzel',(0,.88,-.04),(.155,.12,.12),ta,.06); c.ball('bauch',(0,1.03,-.01),(.15,.15,.14),br,.06); c.ball('brust',(0,1.26,.02),(.175,.17,.13),ta,.07); c.ball('brust',(0,1.36,-.05),(.14,.11,.12),br,.06)
    c.limb('brust',(-.17,1.35,.05),(.17,1.35,.05),.062,.062,ta,.05); c.limb('hals',(0,1.36,.08),(0,1.48,.24),.055,.050,br,.04)
    c.ball('kopf',(0,1.56,.27),(.092,.115,.115),sk,.03); c.ball('kopf',(0,1.485,.34),(.062,.055,.055),sk,.03); c.limb('kopf',(0,1.575,.375),(0,1.505,.435),.016,.026,sk,.018); c.limb('kopf',(-.055,1.605,.355),(.055,1.605,.355),.018,.018,sk,.02)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        c.carve('kopf',(s*.040,1.575,.385),(.027,.024,.030),ta,.012); c.orb('kopf',(s*.040,1.573,.362),.0155,'#cfc4a4'); c.ball('kopf',(s*.097,1.54,.27),(.018,.045,.028),sk,.015); c.limb('kopf',(s*.035,1.54,.40),(s*.060,1.47,.37),.007,.006,ta,.008)
        c.limb('kopf',(s*.07,1.62,.33),(s*.075,1.35,.30),.022,.010,ta,.02)
        c.bone('arm_'+n,'brust',s*.20,1.34,.05); c.bone('unter_'+n,'arm_'+n,s*.25,1.07,.02); c.bone('hand_'+n,'unter_'+n,s*.25,.80,.12)
        c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.056,.042,ta); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n),.044,.028,br); c.ball('hand_'+n,c.at('hand_'+n)+V(0,-.04,.01),(.026,.048,.038),sk,.02)
        for i in range(4): a = c.at('hand_'+n)+V(0,-.075,-.02+i*.021); b = a+V(-s*.01,-.055,.012); c.limb('hand_'+n,a,b,.0125,.0115,sk,.008); c.limb('hand_'+n,b,b+V(-s*.012,-.05,-.004),.0115,.006,ta,.008)
        for i in range(5): # Fäden
            h = (i+.5)/5; a = c.at('arm_'+n)*(1-h)+c.at('unter_'+n)*h; L = .10+.16*((i*37)%10)/10; c.limb('arm_'+n,a+V(0,-.02,0),a+V(s*.01,-.04-L,0),.016,.003,ta,.02)
            a = c.at('unter_'+n)*(1-h)+c.at('hand_'+n)*h; c.limb('unter_'+n,a,a+V(0,-.05-L*1.2,0),.014,.003,ta,.02)
        c.bone('bein_'+n,'wurzel',s*.09,.84,-.03); c.bone('knie_'+n,'bein_'+n,s*.11,.47,.05); c.bone('fuss_'+n,'knie_'+n,s*.12,.09,-.02)
        c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.080,.056,ta,.04); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n),.055,.060,br); c.limb('fuss_'+n,(s*.12,.06,-.05),(s*.13,.05,.13),.062,.045,ta); c.ball('fuss_'+n,(s*.145,.016,.04),(.10,.018,.19),ta,.015)
    c.limb('bart',(-.03,1.46,.37),(-.035,1.16,.37),.030,.022,ta,.03); c.limb('bart',(.03,1.46,.37),(.03,1.18,.38),.030,.020,br,.03); c.limb('bart2',(0,1.22,.38),(.01,.92,.36),.030,.004,ta,.03); c.limb('bart2',(-.03,1.20,.37),(-.045,1.0,.35),.018,.003,ta,.02)
    c.carve('kopf',(0,1.462,.392),(.034,.016,.03),'#200604',.008)
    for i in range(5): c.cone('kopf',(-.022+i*.011,1.474,.382),(-.022+i*.011,1.456-.006*(i%2),.386),.004,.002,'#8a7440',n=4)
    c.limb('hand_r',(-.235,.90,.14),(-.25,.02,.20),.017,.022,br,.01); c.limb('hand_r',(-.235,.90,.14),(-.22,.93,.24),.017,.013,br,.01); c.ball('hand_r',(-.25,.015,.20),(.07,.016,.07),ta,.02)
    for i in range(7): c.limb('bauch',(-.12+i*.04,.98,.10-.02*abs(i-3)),(-.13+i*.043,.72-.05*(i%3),.10-.02*abs(i-3)),.022,.004,ta,.03)
    c.paint = lambda v,n,col: (lambda q: col*(1-q)+rgb(ta)*q)(np.clip(c.n(v*np.array([1,.25,1]),34)*1.3-.35+(v[:,1]>1.60)*1.2,0,1)[:,None])
    hunch = {'bauch':(14,0,0),'brust':(12,0,0),'hals':(8,0,0),'kopf':(-22,0,0),'arm_l':(-14,0,0),'arm_r':(-26,0,0),'unter_l':(-14,0,0)}
    mix = lambda a,b: {k:tuple(np.add(a.get(k,(0,0,0)),b.get(k,(0,0,0)))) for k in {**a,**b}}
    c.clip('idle',4,lambda t:(mix(hunch,{'brust':(3*S(t),0,0),'kopf':(4*S(t,1,.2),0,7*S(t)),'bart':(5*S(t,1,.4),0,3*S(t)),'bart2':(7*S(t,1,.5),0,0),'unter_l':(4*S(t,3),0,0)}),(0,.008*S(t),0)))
    def w(t, A=17, B=24, L=0): return mix(hunch,{'wurzel':(L,4*S(t),4*S(t)),'brust':(L*.5,-5*S(t),0),'kopf':(-L,0,-6*S(t)),'bein_l':(-A*S(t)-L,0,0),'bein_r':(A*S(t)-L,0,0),'knie_l':(6+B*P(C(t)),0,0),'knie_r':(6+B*P(-C(t)),0,0),'arm_l':(12*S(t)-L*3,0,0),'arm_r':(-10*S(t),0,0),'bart':(6*S(t,2),0,4*S(t)),'bart2':(9*S(t,2,-.1),0,0)}),(0,.015*abs(S(t))-.01,0)
    c.clip('walk',2.0,w); c.clip('run',1.0,lambda t:w(t,30,45,14))
    c.clip('attack',.9,lambda t:(lambda a:(mix(hunch,{'arm_l':(-85*a,0,0),'arm_r':(-60*a,0,0),'unter_l':(20*a,0,0),'brust':(16*a,0,0),'kopf':(-10*a,0,16*a),'bart':(-30*a,0,0)}),(0,0,.1*a)))(ease(t,0,.4)-ease(t,.65,1)),False)
    c.clip('sit',3,lambda t:(hunch,(0,-.5,0))); c.clip('death',1.8,lambda t:(mix(hunch,{'bauch':(30*ease(t,0,1),0,0),'brust':(30*ease(t,.2,1),0,0),'bein_l':(-80*ease(t,0,.7),30*ease(t,.2,1),0),'bein_r':(-70*ease(t,0,.7),-30*ease(t,.2,1),0),'knie_l':(130*ease(t,0,.7),0,0),'knie_r':(120*ease(t,0,.7),0,0)}),(0,-1.45*ease(t,0,1)**1.5,0)),False)
    return c

def fleischmensch():
    """Mal ein Mensch gewesen. Ein Arm ist zu viel gewachsen, der Kopf ist in die Schulter gerutscht, im Bauch noch einer."""
    c = Creature('610', 33); c.uv = 1.8; c.tris = 11500; c.grid = .0125; c.rough_bump = .0035; re, da, pa, ye = '#8e1f1a', '#4c0c0c', '#b9584a', '#c08a58'
    c.mats = {'haut':dict(rough=.30, grain=grain('fleisch')), 'knochen':dict(rough=.45), 'auge':dict(rough=.05, glow='#fff0d0', power=.35)}
    c.bone('wurzel',None,0,.90,0); c.bone('bauch','wurzel',0,1.05,0); c.bone('brust','bauch',.02,1.26,.02); c.bone('kopf','brust',.10,1.50,.08)
    c.ball('wurzel',(0,.90,0),(.17,.12,.13),da,.06); c.ball('bauch',(0,1.06,.02),(.165,.16,.145),re,.07); c.ball('brust',(-.02,1.30,.01),(.215,.18,.15),re,.07); c.ball('brust',(-.17,1.40,-.03),(.16,.15,.15),pa,.06); c.ball('brust',(-.08,1.50,-.10),(.11,.10,.10),da,.05); c.ball('bauch',(.13,1.04,.07),(.08,.09,.07),pa,.04)
    c.ball('kopf',(.11,1.60,.10),(.090,.115,.105),pa,.05); c.limb('kopf',(.05,1.45,.04),(.10,1.56,.08),.075,.065,re,.05); c.ball('kopf',(.03,1.66,.05),(.06,.07,.07),re,.04)
    c.carve('kopf',(.125,1.575,.195),(.030,.085,.045),'#120204',.012,(0,0,-16)); c.carve('kopf',(.160,1.655,.175),(.022,.020,.03),'#120204',.01); c.orb('kopf',(.158,1.654,.166),.016,'#e8e0d0'); c.orb('kopf',(.075,1.668,.166),.022,'#e8e0d0'); c.orb('kopf',(.155,1.654,.180),.006,'#100000','horn'); c.orb('kopf',(.078,1.670,.185),.008,'#100000','horn')
    for i in range(8):
        for s in (-1,1): y = 1.645-i*.020; x = .128+(1.575-y)*-.28; c.cone('kopf',(x+s*.027,y,.178),(x+s*.004,y-.004,.186),.0055,0,'#d8c498',n=4)
    # zweites Gesicht im Bauch
    c.carve('bauch',(-.03,1.03,.165),(.062,.035,.05),'#120204',.012,(0,0,10))
    for i in range(8): x = -.080+i*.0145; c.cone('bauch',(x,1.055-.02*abs(i-3.5)/3.5,.150),(x,1.028,.160),.0058,0,'#d8c498',n=4); c.cone('bauch',(x+.004,1.003+.01*abs(i-3.5)/3.5,.148),(x+.004,1.026,.158),.0055,0,'#d8c498',n=4)
    for s in (-1,1): c.carve('bauch',(-.03+s*.045,1.115,.160),(.017,.012,.02),'#120204',.008)
    # gesunder Arm links, Wucherarm rechts, kleiner Arm aus dem Rücken
    c.bone('arm_l','brust',.21,1.39,.02); c.bone('unter_l','arm_l',.27,1.12,.0); c.bone('hand_l','unter_l',.28,.86,.04)
    c.limb('arm_l',c.at('arm_l'),c.at('unter_l'),.058,.043,re); c.limb('unter_l',c.at('unter_l'),c.at('hand_l'),.046,.030,da); c.ball('hand_l',(.28,.82,.045),(.028,.05,.04),pa,.02)
    for i in range(4): c.limb('hand_l',(.28,.785,.015+i*.02),(.275,.69-.01*(i%2),.02+i*.024),.0125,.008,re,.008)
    c.bone('arm_r','brust',-.29,1.40,0); c.bone('unter_r','arm_r',-.40,1.05,.02); c.bone('hand_r','unter_r',-.41,.60,.08)
    c.limb('arm_r',c.at('arm_r'),c.at('unter_r'),.105,.092,pa,.05); c.limb('unter_r',c.at('unter_r'),c.at('hand_r'),.098,.115,re,.05); c.ball('hand_r',(-.41,.52,.09),(.12,.12,.11),da,.05)
    for i in range(5): a = V(-.41+.085*np.cos(i*1.25),.45,.09+.085*np.sin(i*1.25)); e = a+V(.05*np.cos(i*1.25),-.20-.04*(i%2),.05*np.sin(i*1.25)); c.limb('hand_r',a,e,.034,.016,re,.02); c.cone('hand_r',e,e+V(0,-.07,.015),.013,0)
    c.bone('klein','brust',.05,1.42,-.13); c.bone('klein2','klein',.12,1.60,-.27); c.limb('klein',c.at('klein'),c.at('klein2'),.034,.026,da); c.limb('klein2',c.at('klein2'),(.20,1.76,-.16),.026,.017,re)
    for i in range(3): c.limb('klein2',(.20,1.76,-.16),(.205+.03*i,1.85,-.11+.02*i),.010,.005,pa,.008)
    for i in range(22): # Geschwüre
        a = R.uniform(0,TAU); y = R.uniform(.55,1.48); w = .155 if y>.85 else .10; x = -.02+np.cos(a)*w*R.uniform(.9,1.5 if np.cos(a)<0 else 1); c.ball('brust' if y>1.2 else 'bauch' if y>.95 else 'wurzel' if y>.8 else ('knie_r' if x<0 else 'knie_l') if y<.5 else ('bein_r' if x<0 else 'bein_l'),(x,y,np.sin(a)*.12),R.uniform(.022,.052),[ye,pa,da][i%3],.02)
    for p,e,b in [((-.24,1.50,-.05),(-.34,1.70,-.12),'brust'),((-.16,1.55,-.08),(-.19,1.74,-.18),'brust'),((-.46,1.02,-.04),(-.60,1.10,-.14),'unter_r'),((-.48,.85,.0),(-.62,.86,-.10),'unter_r'),((.12,1.0,-.12),(.17,1.06,-.27),'bauch'),((.31,1.10,-.02),(.38,1.18,-.12),'unter_l')]: c.cone(b,p,e,.022,0)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; f = 1.35 if s<0 else 1; c.bone('bein_'+n,'wurzel',s*.095,.86,0); c.bone('knie_'+n,'bein_'+n,s*.12,.48,.03); c.bone('fuss_'+n,'knie_'+n,s*.125,.09,-.02)
        c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.082*f**.5,.058*f,re,.04); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n),.056*f,.040*f,da); c.limb('fuss_'+n,(s*.125,.055,-.05),(s*.14,.045,.15),.050*f,.036*f,re)
    base = {'bauch':(6,0,-5),'brust':(10,6,-8),'kopf':(4,0,14),'arm_r':(4,0,-4)}
    mix = lambda a,b: {k:tuple(np.add(a.get(k,(0,0,0)),b.get(k,(0,0,0)))) for k in {**a,**b}}
    c.clip('idle',3.2,lambda t:(mix(base,{'brust':(4*S(t),0,0),'kopf':(5*S(t,1,.2),0,9*S(t,2)),'klein':(9*S(t,3),0,8*S(t,2)),'klein2':(14*S(t,4),0,0),'unter_l':(-8+5*S(t,5),0,0)}),(0,0,0)))
    c.clip('walk',2.4,lambda t:(mix(base,{'wurzel':(4,5*S(t),7*S(t)),'brust':(6,-8*S(t),0),'kopf':(0,0,-9*S(t)),'bein_l':(-22*S(t)-4,0,0),'bein_r':(11*S(t)-4,0,0),'knie_l':(6+30*P(C(t)),0,0),'knie_r':(4+6*P(-C(t)),0,0),'arm_l':(-55+8*S(t,2),0,0),'unter_l':(-20,0,0),'hand_l':(25,0,0),'arm_r':(-14*S(t),0,0),'klein':(14*S(t,3),0,0),'klein2':(16*S(t,4),0,0)}),(0,.02*abs(S(t))-.01,0)))
    c.clip('attack',.9,lambda t:(lambda a:(mix(base,{'arm_l':(-95*a,0,0),'arm_r':(-90*a,0,0),'unter_r':(-20*a,0,0),'brust':(20*a,0,0),'kopf':(-24*a,0,0)}),(0,0,.14*a)))(ease(t,0,.4)-ease(t,.6,1)),False)
    c.clip('sit',3,lambda t:(base,(0,-.45,0))); c.clip('death',1.6,lambda t:(mix(base,{'wurzel':(80*ease(t,.2,1),0,0),'bein_l':(-50*ease(t,0,.5)+40*ease(t,.5,1),0,0),'knie_l':(90*ease(t,0,.5)-50*ease(t,.5,1),0,0),'knie_r':(80*ease(t,0,.5)-50*ease(t,.5,1),0,0),'bein_r':(-40*ease(t,0,.5)+30*ease(t,.5,1),0,0),'arm_l':(-120*ease(t,.2,.9),0,0)}),(0,-.74*ease(t,.1,.95),.2*ease(t,.2,1))),False)
    return c

def die_maske():
    """Theatermaske aus dunklem Holz, rot und gold gefasst, mit echten Zähnen. Was dahinter hängt, waren Haltebänder."""
    c = Creature('035', 41); c.uv = 3.2; c.tris = 9000; c.grid = .0075; c.rough_bump = .0010; c.bump_f = 90; c.soft = .03; wo, rd, go, bk = '#8a5a30', '#b02418', '#dcae40', '#050303'; Y = 1.45
    c.mats = {'haut':dict(rough=.38, grain=grain('holz')), 'knochen':dict(rough=.3), 'auge':dict(rough=.1, glow='#ff7a20', power=3.0), 'haar':dict(rough=.5), 'gold':dict(rough=.3,metal=.6)}
    c.bone('wurzel',None,0,Y,0); c.bone('kiefer','wurzel',0,Y-.04,.02)
    c.ball('wurzel',(0,Y,0),(.150,.200,.105),wo,.02); c.carve('wurzel',(0,Y,-.075),(.150,.200,.115),bk,.01)
    c.limb('wurzel',(-.12,Y+.13,.045),(0,Y+.085,.110),.016,.010,go,.015); c.limb('wurzel',(.12,Y+.15,.045),(0,Y+.085,.110),.016,.010,go,.015)
    c.limb('wurzel',(0,Y+.08,.100),(0,Y+.005,.150),.013,.026,wo,.02)
    for s in (-1,1):
        c.ball('wurzel',(s*.085,Y-.005,.070),(.048,.040,.040),rd,.03); c.carve('wurzel',(s*.060,Y+.052,.095),(.036,.019,.05),bk,.008,(0,0,s*16)); c.orb('wurzel',(s*.060,Y+.050,.050),(.016,.011,.012),'#ffb060')
        for i in range(3): c.limb('wurzel',(s*(.105+.012*i),Y+.03-.012*i,.052-.010*i),(s*(.118+.010*i),Y+.09,.030-.008*i),.004,.002,go,.005)
    for i in range(9): a = np.pi*(.14+.72*i/8); L = .235+.035*(i%2); c.cone('wurzel',(np.cos(a)*.135,Y+np.sin(a)*.175,.005),(np.cos(a)*L*.86,Y+np.sin(a)*L*1.05,-.015),.016,.002 if i!=3 else .012,go,'gold',n=4)
    # Lachen von Ohr zu Ohr: oben fest, unten am Kiefer
    c.carve('wurzel',(0,Y-.075,.100),(.100,.050,.075),bk,.008)
    c.limb('kiefer',(-.100,Y-.075,.045),(0,Y-.150,.090),.018,.022,rd,.02); c.limb('kiefer',(.100,Y-.075,.045),(0,Y-.150,.090),.018,.022,rd,.02); c.ball('kiefer',(0,Y-.175,.070),(.055,.035,.040),wo,.03)
    for i in range(13):
        x = -.084+i*.014; q = abs(x)/.09; z = .098-.045*q*q; c.cone('wurzel',(x,Y-.036-.006*(1-q),z),(x*1.0,Y-.066-.004*(i%3),z+.004),.0068,.0036,'#d9cba0',n=5)
        if 0<i<12: c.cone('kiefer',(x,Y-.128+.048*q*q,z-.002),(x,Y-.100+.040*q*q+.003*(i%2),z+.003),.0064,.0034,'#cbbb8c',n=5)
    for i in range(9): # Bänder
        a = np.pi*(.08+.84*i/8); x, y = np.cos(a)*.14, Y+np.sin(a)*.13-.06; par = 'wurzel'; p = V(x,y,-.02)
        for k in range(4):
            b = 'band%d_%d'%(i,k); c.bone(b,par,*p); e = p+V(x*.16,-.13,-.05+.012*k); c.cone(b,p,e,.0085-.0018*k,.0067-.0018*k if k<3 else 0,'#120a08' if i%3 else rd,'haar',n=5); par, p = b, e
    def paint(v, n, col):
        chip = np.clip(c.n(v,26)*1.5-1.2,0,1)[:,None]; line = np.exp(-(np.abs(v[:,0]-.035-.03*np.sin((v[:,1]-Y)*30)-.012*c.n(v,40))/.0022)**2)[:,None]*(v[:,1:2]>Y-.02)
        base = col*(1-.0); red = np.clip(1-np.abs(v[:,1:2]-(Y+.15))/.05,0,1)*(np.abs(v[:,:1])<.10); base = base*(1-red*.8)+rgb(rd)*red*.8; return (base*(1-chip)+rgb('#2c1a0e')*chip)*(1-line)+rgb('#050202')*line
    c.paint = paint
    def wave(t, a): return {'band%d_%d'%(i,k):(a*S(t,1,.13*i-.1*k)+6,0,a*.8*S(t,1,.21*i-.12*k+.3)) for i in range(9) for k in range(4)}
    c.clip('idle',4,lambda t:({**wave(t,9),'wurzel':(3*S(t),8*S(t),12*S(t,1,.2)),'kiefer':(4+2*S(t),0,0)},(0,.05*S(t),0)))
    c.clip('walk',1.4,lambda t:({**wave(t,16),'wurzel':(12,6*S(t),10*S(t))},(0,.06*S(t),0))); c.clip('run',.7,lambda t:({**wave(t,22),'wurzel':(24,0,14*S(t)),'kiefer':(16+10*S(t,2),0,0)},(0,.06*S(t),0)))
    c.clip('attack',1.6,lambda t:({**wave(t,34),'wurzel':(-14+9*S(t,6),0,16*S(t,2)),'kiefer':(16+15*abs(S(t,3)),0,0)},(0,.04*abs(S(t,6)),.05)),False)
    c.clip('sit',3,lambda t:(wave(t,4),(0,-1.2,0))); c.clip('death',1,lambda t:({**wave(t,10),'wurzel':(80*ease(t,.2,1),0,40*t)},(0,-(Y-.08)*ease(t,0,.8)**2,0)),False)
    return c

def der_unsichtbare():
    """Lang, dünn, fast durchsichtig. Der Kopf ist längs gespalten, die Arme trägt er angelegt wie eine Gottesanbeterin."""
    c = Creature('966', 52); c.uv = 2.2; c.tris = 13500; c.grid = .0085; c.rough_bump = .0012; c.soft = .03; gr, vi, wh = '#7a8794', '#525a72', '#b4c2ca'
    c.mats = {'haut':dict(rough=.28, alpha=.72, grain=grain('haut', seed=8), bump=.7), 'knochen':dict(rough=.3), 'auge':dict(rough=.05, glow='#c8f0ff', power=1.2), 'horn':dict(rough=.25)}
    c.bone('wurzel',None,0,1.10,0); c.bone('bauch','wurzel',0,1.24,0); c.bone('brust','bauch',0,1.48,0); c.bone('hals','brust',0,1.76,.0); c.bone('hals2','hals',0,1.93,.05); c.bone('kopf','hals2',0,2.08,.10); c.bone('halb_l','kopf',.02,2.10,.08); c.bone('halb_r','kopf',-.02,2.10,.08)
    c.ball('wurzel',(0,1.11,0),(.095,.07,.07),vi,.05); c.limb('bauch',(0,1.12,0),(0,1.42,-.01),.050,.060,gr,.05); c.ball('brust',(0,1.58,0),(.120,.17,.090),vi,.05); c.limb('brust',(-.16,1.71,0),(.16,1.71,0),.038,.038,gr,.04)
    c.limb('hals',(0,1.70,0),(0,1.93,.05),.036,.030,gr,.04); c.limb('hals2',(0,1.93,.05),(0,2.10,.09),.030,.034,vi,.03)
    for i in range(8): c.limb('bauch' if i<3 else 'brust',(0,1.18+i*.075,-.05-.02*(i>3)),(0,1.21+i*.075,-.10-.02*(i>3)),.012,.004,wh,.012)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        # Kopfhälfte: schmal, innen Zähne
        c.ball('halb_'+n,(s*.034,2.175,.10),(.032,.120,.085),gr,.006); c.limb('halb_'+n,(s*.036,2.26,.06),(s*.050,2.36,-.05),.026,.008,vi,.02)
        for i in range(10): y = 2.265-i*.0195; z = .10+.082*np.sqrt(max(0,1-((y-2.175)/.12)**2)); c.cone('halb_'+n,(s*.018,y,z-.012),(-s*.006,y-.004,z+.004),.0052,0,'#dfe8e8',n=4)
        for i in range(3): c.orb('halb_'+n,(s*(.058-.004*i),2.235-i*.030,.128-.004*i),.0085-.001*i,'#d8f4ff')
        for i in range(6): y = 1.70-i*.045; c.limb('brust',(s*.10,y,-.03),(s*(.165+.012*(3-abs(i-2))),y-.02,-.10),.011,.006,wh,.014)
        c.bone('arm_'+n,'brust',s*.18,1.70,0); c.bone('unter_'+n,'arm_'+n,s*.22,1.32,-.04); c.bone('hand_'+n,'unter_'+n,s*.21,.90,.02)
        c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.030,.021,gr); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n),.026,.015,vi); c.ball('unter_'+n,c.at('unter_'+n),.030,wh,.02); c.ball('hand_'+n,c.at('hand_'+n)+V(0,-.03,0),(.017,.042,.028),gr,.015)
        for i in range(3): a = c.at('hand_'+n)+V(0,-.06,-.02+i*.022); e = a+V(0,-.10,.008*i); c.limb('hand_'+n,a,e,.009,.007,gr,.006); c.cone('hand_'+n,e,e+V(0,-.19,.02),.0080,0,'#c8d4d8','horn',bend=(0,0,.05))
        c.bone('bein_'+n,'wurzel',s*.07,1.08,0); c.bone('knie_'+n,'bein_'+n,s*.095,.66,.07); c.bone('fers_'+n,'knie_'+n,s*.095,.28,-.10); c.bone('fuss_'+n,'fers_'+n,s*.095,.05,.02)
        c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.046,.026,gr); c.limb('knie_'+n,c.at('knie_'+n),c.at('fers_'+n),.029,.017,vi); c.limb('fers_'+n,c.at('fers_'+n),c.at('fuss_'+n),.019,.017,gr)
        for i in range(3): c.limb('fuss_'+n,(s*.095,.035,.02),(s*.095+(i-1)*.05,.014,.15),.013,.006,gr,.01)
    fold = {'arm_l':(-52,0,6),'arm_r':(-52,0,-6),'unter_l':(-118,0,0),'unter_r':(-118,0,0),'hand_l':(62,0,0),'hand_r':(62,0,0),'bauch':(8,0,0),'brust':(12,0,0),'hals':(20,0,0),'hals2':(-16,0,0),'kopf':(-10,0,0)}
    mix = lambda a,b: {k:tuple(np.add(a.get(k,(0,0,0)),b.get(k,(0,0,0)))) for k in {**a,**b}}
    c.clip('idle',3.6,lambda t:(mix(fold,{'hals':(4*S(t),10*S(t),0),'kopf':(0,0,14*S(t,1,.2)),'halb_l':(0,3+3*S(t,2),0),'halb_r':(0,-3-3*S(t,2),0),'hand_l':(8*S(t,3),0,0)}),(0,.015*S(t),0)))
    def w(t,A,B,L): return mix(fold,{'wurzel':(L,0,2*S(t)),'bein_l':(-A*S(t)-L,0,0),'bein_r':(A*S(t)-L,0,0),'knie_l':(B*P(C(t)),0,0),'knie_r':(B*P(-C(t)),0,0),'fers_l':(-B*.5*P(C(t)),0,0),'fers_r':(-B*.5*P(-C(t)),0,0),'hals':(5*S(t,2)-L*.5,0,0),'kopf':(-5*S(t,2)-L*.4,0,0)}),(0,.03*abs(S(t))-.02,0)
    c.clip('walk',1.3,lambda t:w(t,24,40,6)); c.clip('run',.7,lambda t:w(t,40,70,18))
    c.clip('attack',.6,lambda t:(lambda a,b:(mix(fold,{'arm_l':(-60*a-44*b,0,0),'arm_r':(-60*a-44*b,0,0),'unter_l':(30*a+100*b,0,0),'unter_r':(30*a+100*b,0,0),'hand_l':(-40*b,0,0),'hand_r':(-40*b,0,0),'halb_l':(0,44*max(a,b),0),'halb_r':(0,-44*max(a,b),0),'brust':(16*b,0,0)}),(0,0,.12*b)))(ease(t,0,.3)-ease(t,.35,.5),ease(t,.35,.5)-ease(t,.75,1)),False)
    c.clip('sit',3,lambda t:(fold,(0,-.4,0))); c.clip('death',1.3,lambda t:(mix(fold,{'wurzel':(-84*ease(t,.2,1),0,20*ease(t,.2,1)),'knie_l':(60*ease(t,0,.6),0,0),'knie_r':(80*ease(t,0,.6),0,0),'halb_l':(0,40*t,0),'halb_r':(0,-40*t,0)}),(0,-1.02*ease(t,.1,.9),-.1)),False)
    return c

def der_fehler():
    """Eine Gestalt, die fehlt. Schwarze Scherben mit weißen Bruchkanten, dazwischen Stücke des Raums, die sie mitgenommen hat."""
    c = Creature('3812', 61); c.uv = 1.5; r = np.random.default_rng(5)
    c.mats = {'nichts':dict(rough=1.0), 'kante':dict(rough=1, glow='#ffffff', power=2.4), 'stein':dict(rough=.9, grain=grain('stein')), 'rot':dict(rough=1, glow='#ff2030', power=2.0)}
    c.bone('wurzel',None,0,1.25,0)
    body = [('kopf',(0,2.02,.03),(.20,.27,.18)),('brust',(0,1.60,0),(.40,.40,.18)),('bauch',(.03,1.24,0),(.24,.26,.14)),('huefte',(-.02,.98,0),(.28,.18,.15)),('arm_l',(.32,1.55,.02),(.11,.40,.10)),('arm_r',(-.33,1.52,0),(.11,.44,.10)),('unter_l',(.38,1.08,.08),(.09,.42,.08)),('unter_r',(-.40,1.02,.05),(.09,.46,.08)),('bein_l',(.12,.66,0),(.13,.40,.12)),('bein_r',(-.12,.62,.02),(.13,.42,.12))]
    c.names = []
    for name, at, size in body:
        for i in range(5 if name in ('brust','kopf') else 3):
            b = '%s_%d'%(name,i); p = V(*at)+r.uniform(-.5,.5,3)*V(*size)*(.55 if i else 0); z = V(*size)*(.80 if i==0 else r.uniform(.35,.62)); t = r.uniform(-24,24,3)
            c.bone(b,'wurzel',*p); c.names.append(b); c.box(b,p,z,'#000000','nichts',t,r.uniform(.5,1.0)); M = rot(*t)
            for k in range(2): # Bruchkanten
                sx, sz = r.choice([-1,1],2); q = p+M@(V(sx*z[0]/2,0,sz*z[2]/2)*.9); c.box(b,q,(.007,z[1]*r.uniform(.5,1),.007),'#ffffff','kante',t)
    # Gesicht: ein roter Ladebalken, der nicht weitergeht
    c.box('kopf_0',(0,2.05,.13),(.17,.026,.02),'#ffffff','kante'); c.box('kopf_0',(-.030,2.05,.142),(.10,.014,.01),'#ff3040','rot')
    c.orbit = []
    def bit(i, make):
        b = 'stueck_%d'%i; a = TAU*i/9; p = V(np.cos(a)*(.52+.06*(i%2)),.75+.17*((i*4)%9),np.sin(a)*(.42+.05*(i%3))); c.bone(b,'wurzel',*p); c.orbit.append(b); make(b,p)
    tile = lambda b,p: (c.box(b,p,(.24,.24,.03),'#8a8a86','stein',(20,30,12)),c.box(b,p+V(.02,.01,.015),(.20,.012,.03),'#b03a20','stein',(20,30,12)))
    def lamp(b,p): c.box(b,p,(.34,.05,.09),'#3a3c3e','stein',(10,40,25)); c.box(b,p+V(0,-.03,0),(.30,.015,.06),'#ffffff','kante',(10,40,25))
    def door(b,p): c.box(b,p,(.22,.42,.035),'#4a5a4a','stein',(5,-30,-14)); c.box(b,p+V(.06,0,.03),(.03,.05,.03),'#c8a040','stein',(5,-30,-14))
    def chair(b,p): c.box(b,p,(.20,.025,.20),'#6a4a2c','stein',(30,10,20)); [c.box(b,p+rot(30,10,20)@V(x,-.10,z),(.022,.20,.022),'#6a4a2c','stein',(30,10,20)) for x in (-.085,.085) for z in (-.085,.085)]
    for i,m in enumerate([tile,lamp,door,tile,chair,tile,door,lamp,tile]): bit(i,m)
    def pose(t, amp, spin, jump):
        p = {b:(amp*S(t,1+i%3,i*.17),amp*S(t,1+(i+1)%2,i*.31),(38 if int(t*jump+i*7)%11==0 else 0)+amp*.5*S(t,2,i*.11)) for i,b in enumerate(c.names)}
        p.update({b:(360*t*((i%3)-1) if spin else 20*S(t,1,i*.2),360*t,0) for i,b in enumerate(c.orbit)}); return p, (.03*(int(t*jump)%5==0),.06*S(t),0)
    c.clip('idle',5,lambda t:pose(t,5,0,14)); c.clip('walk',2,lambda t:pose(t,10,1,12)); c.clip('run',1,lambda t:pose(t,16,1,10)); c.clip('attack',.8,lambda t:pose(t,46*S(t,.5),1,12),False); c.clip('sit',3,lambda t:pose(t,3,0,9)); c.clip('death',1.4,lambda t:(pose(t,120*t,1,20)[0],(0,-1.1*ease(t,.2,1),0)),False)
    return c

def das_rudel():
    """Blinde Jäger. Statt Augen Trichter und Falten zum Hören, am Hals Säcke, in denen die gestohlenen Stimmen sitzen."""
    c = Creature('939', 71); c.uv = 2.0; c.tris = 13500; c.grid = .0145; c.soft = .05; c.rough_bump = .002; pa, ro, da, wh = '#b89a90', '#9a4a48', '#4a2426', '#dcccb0'
    c.mats = {'haut':dict(rough=.34, grain=grain('haut', seed=11)), 'knochen':dict(rough=.4), 'horn':dict(rough=.35), 'sack':dict(rough=.12, alpha=.80)}
    c.bone('wurzel',None,0,.80,-.40); c.bone('brust','wurzel',0,.92,.16); c.bone('hals','brust',0,1.02,.46); c.bone('kopf','hals',0,1.10,.72); c.bone('kiefer','kopf',0,1.02,.74); c.bone('sack','hals',0,.90,.56)
    c.ball('wurzel',(0,.80,-.38),(.150,.150,.25),pa,.08); c.ball('brust',(0,.90,.12),(.205,.225,.30),pa,.09); c.limb('wurzel',(0,.88,-.35),(0,.98,.12),.12,.14,ro,.08); c.limb('hals',(0,.99,.34),(0,1.10,.72),.125,.092,ro,.06)
    for i in range(9): z = -.52+i*.115; y = .93+.10*np.sin((i+1)*.36); b = 'wurzel' if z<-.1 else 'brust' if z<.3 else 'hals'; c.limb(b,(0,y,z),(0,y+.075,z-.03),.030,.010,da,.02)
    for s in (-1,1):
        for i in range(6): z = -.06+i*.066; c.limb('brust',(s*.06,1.06,z),(s*.205,.90,z+.01),.013,.014,wh,.02); c.limb('brust',(s*.205,.90,z+.01),(s*.10,.72,z+.03),.014,.009,pa,.02)
    # Kopf: langer Keil ohne Augen, der Mund läuft bis zum Hals
    c.limb('kopf',(0,1.115,.72),(0,1.085,1.06),.090,.050,pa,.04); c.limb('kopf',(0,1.17,.70),(0,1.135,.98),.050,.022,ro,.03); c.limb('kiefer',(0,1.02,.74),(0,1.012,1.03),.056,.034,pa,.03)
    c.carve('kopf',(0,1.052,.93),(.060,.016,.17),da,.012)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        for i in range(10): z = .80+i*.027; w = .072-.0038*i; L = .042+.022*((i*5)%4==0); c.cone('kopf',(s*w,1.066,z),(s*w*.98,1.066-L,z+.012),.0075,0,wh); c.cone('kiefer',(s*w*.88,1.030,z+.01),(s*w*.86,1.030+L*.8,z+.016),.0068,0,wh)
        c.bone('ohr_'+n,'kopf',s*.075,1.17,.70)
        for i in range(4): a = -.5+i*.42; c.limb('ohr_'+n,(s*.070,1.165,.71),(s*(.17+.035*i),1.20+.15*np.cos(a),.64-.10*np.sin(a)),.026,.011,ro if i%2 else pa,.025)
        c.carve('ohr_'+n,(s*.125,1.20,.715),(.040,.045,.035),da,.02); c.carve('kopf',(s*.085,1.12,.80),(.016,.010,.055),da,.008); c.carve('kopf',(s*.078,1.10,.90),(.014,.008,.045),da,.008)
        for i,(y,z,r) in enumerate([(1.00,.40,.040),(1.045,.50,.050),(.985,.545,.036),(1.075,.60,.040),(1.01,.645,.028)]): c.orb('sack',(s*(.098-.006*i),y,z),(r*.7,r,r),'#a08058' if i%2 else '#8a6a50','sack',10)
        for front in (1,0):
            b = ('vor_' if front else 'hin_')+n; z = .26 if front else -.44; x = .165 if front else .125; k = (s*(x+.07),.52,z-.12 if front else z+.13); f = (s*(x+.06),.20 if not front else .14,z+.05 if front else z-.10)
            c.bone(b,'brust' if front else 'wurzel',s*x,.84,z); c.bone(b+'k',b,*k); c.bone(b+'f',b+'k',*f)
            c.limb(b,c.at(b),k,.088,.046,pa,.05); c.limb(b+'k',k,f,.044,.026,ro if front else pa,.03); c.limb(b+'f',f,(f[0],.040,f[2]+(.05 if front else .10)),.027,.026,pa,.02)
            for i in range(3): a = V(f[0]+(i-1)*.036,.035,f[2]+(.07 if front else .12)); e = a+V((i-1)*.02,-.008,.075); c.limb(b+'f',a,e,.017,.012,pa,.012); c.cone(b+'f',e,e+V(0,-.022,.075),.011,0,'#241a16','horn',bend=(0,.012,0))
    def gait(t,A,L,o): return {'wurzel':(3*S(t,2),3*S(t),0),'brust':(-3*S(t,2),-4*S(t),0),'hals':(4*S(t,2)-4,0,0),'kopf':(-4*S(t,2)+4,3*S(t),0),**{b:(-A*S(t,1,q)-(4 if 'hin' in b else 0),0,0) for b,q in zip(('vor_l','hin_r','vor_r','hin_l'),o)},**{b+'k':(L*P(C(t,1,q))*(-1 if 'vor' in b else 1),0,0) for b,q in zip(('vor_l','hin_r','vor_r','hin_l'),o)}}
    c.clip('idle',3.4,lambda t:({'hals':(-6+4*S(t),16*S(t),0),'kopf':(4*S(t,2),20*S(t,1,.1),12*S(t,1,.25)),'ohr_l':(0,20*P(S(t,3)),14*S(t,2)),'ohr_r':(0,-20*P(S(t,3,.4)),-14*S(t,2,.3)),'sack':(8*S(t,3),0,0),'kiefer':(5+4*P(S(t,4)),0,0),'brust':(1.5*S(t,2),0,0)},(0,.01*S(t),0)))
    c.clip('walk',1.2,lambda t:(gait(t,22,34,(0,.05,.5,.55)),(0,.02*abs(S(t))-.03,0))); c.clip('run',.5,lambda t:({**gait(t,48,60,(0,.45,.1,.55)),'brust':(9*S(t),0,0),'wurzel':(-11*S(t),0,0),'kiefer':(16,0,0),'ohr_l':(0,-30,0),'ohr_r':(0,30,0)},(0,.09*P(S(t)),0)))
    c.clip('attack',.6,lambda t:(lambda a,b:({'hals':(-22*a+20*b,0,0),'kopf':(-16*a+4*b,0,20*b),'kiefer':(44*a+4*b,0,0),'vor_l':(-60*b,0,0),'vor_r':(-44*b,0,0),'brust':(-12*a+6*b,0,0)},(0,.04*a,.30*b-.08*a)))(ease(t,0,.35)-ease(t,.4,.55),ease(t,.4,.55)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:({'ohr_l':(0,16*S(t,2),0)},(0,-.3,0))); c.clip('death',1.1,lambda t:({'wurzel':(0,0,82*ease(t,.1,.8)),'hals':(20*t,0,0),'kiefer':(26*t,0,0),**{b:(-20*t,0,0) for b in ('vor_l','hin_l')}},(0,-.62*ease(t,.1,.8),0)),False)
    return c

def der_lauscher():
    """Hängt in der Luft wie ein nasses Tuch und besteht aus Ohren. Kommt, wenn jemand redet."""
    c = Creature('2521', 83); c.uv = 2.2; c.tris = 14500; c.grid = .0125; c.rough_bump = .0016; c.soft = .04; sk, li, da = '#8a7078', '#b8989a', '#1c1218'
    c.mats = {'haut':dict(rough=.26, grain=grain('haut', seed=5), bump=.6), 'faden':dict(rough=.3), 'knochen':dict(rough=.4)}
    c.bone('wurzel',None,0,1.55,0); c.bone('oben','wurzel',0,1.85,0); c.bone('kopf','oben',0,2.10,.02); c.bone('unten','wurzel',0,1.25,0)
    c.limb('wurzel',(0,1.40,0),(0,1.80,0),.13,.12,sk,.06); c.limb('oben',(0,1.75,0),(0,2.05,.01),.12,.085,sk,.05); c.ball('kopf',(0,2.17,.02),(.085,.13,.085),da,.04); c.limb('unten',(0,1.45,0),(0,1.05,0),.12,.05,da,.06)
    c.carve('kopf',(0,2.17,.09),(.022,.10,.05),'#050204',.015)
    def ear(b, at, out, size):
        out = out/np.linalg.norm(out); up = V(0,1,0)-out*out[1]; up /= np.linalg.norm(up); side = np.cross(up,out); q = [(-.30,-.95),(.20,-.80),(.62,-.10),(.66,.45),(.25,.92),(-.35,.85),(-.62,.35)]
        P3 = [at+out*size*.42+side*x*size*.62+up*y*size*.92 for x,y in q]
        for i in range(len(P3)-1): c.limb(b,P3[i],P3[i+1],size*.13,size*.13,li,.010)
        c.ball(b,at+out*size*.12,size*.34,sk,.02); c.carve(b,at+out*size*.45,size*.16,da,.01)
    k = 0
    for i in range(34):
        y = 1.12+i*.0290; a = i*2.39996; r = np.interp(y,[1.05,1.35,1.75,2.05,2.3],[.07,.125,.120,.085,.075]); b = 'unten' if y<1.35 else 'wurzel' if y<1.75 else 'oben' if y<2.03 else 'kopf'
        if b=='kopf' and np.cos(a)>.55: continue
        ear(b,V(np.sin(a)*r,y,np.cos(a)*r),V(np.sin(a),.12,np.cos(a)),.085+.045*abs(np.sin(i*1.7)))
    for i in range(12): # Fäden, mit denen er greift
        a = TAU*i/12; par = 'unten' if i%3 else 'oben'; p = V(np.cos(a)*.08,1.20 if i%3 else 1.86,np.sin(a)*.08)
        for j in range(5):
            b = 'f%d_%d'%(i,j); c.bone(b,par,*p); e = p+V(np.cos(a)*(.13-.02*j),-.17 if i%3 else (.05-.09*j),np.sin(a)*(.13-.02*j)); c.cone(b,p,e,.017-.0032*j,.0138-.0032*j if j<4 else 0,'#24161c' if j%2 else '#3a2630','faden',n=6); par, p = b, e
    def wave(t,a,g=0): return {'f%d_%d'%(i,j):(a*S(t,1,.11*i-.12*j)-g*(26 if np.sin(TAU*i/12)<0 else -26)*(j<3),g*0,a*S(t,1,.17*i-.10*j)) for i in range(12) for j in range(5)}
    c.clip('idle',4,lambda t:({**wave(t,9),'wurzel':(3*S(t),12*S(t,1,.2),3*S(t,1,.3)),'kopf':(6*S(t),0,16*S(t,1,.1))},(0,.05*S(t),0)))
    c.clip('walk',1.8,lambda t:({**wave(t,16),'wurzel':(12+3*S(t),0,5*S(t)),'kopf':(-10,0,14*S(t))},(0,.06*S(t),0))); c.clip('run',.8,lambda t:({**wave(t,24),'wurzel':(26,0,7*S(t)),'kopf':(-24,0,20*S(t,2))},(0,.05*S(t),0)))
    c.clip('attack',.9,lambda t:(lambda a:({**wave(t,14,a),'wurzel':(24*a,0,0),'kopf':(-18*a,0,0)},(0,0,.2*a)))(ease(t,0,.35)-ease(t,.7,1)),False)
    c.clip('sit',3,lambda t:(wave(t,5),(0,-.2,0))); c.clip('death',1.2,lambda t:({**wave(t,30*(1-t)),'wurzel':(30*t,0,20*t)},(0,-1.2*ease(t,.1,.9)**2,0)),False)
    return c

def der_arzt():
    """Ein Pestarzt wie auf den Stichen des 17. Jahrhunderts: gewachster Mantel bis zum Boden, Schnabelmaske aus Leder, breiter Hut, dazu Knochensäge und Nadeln."""
    c = Creature('049', 91); c.uv = 1.7; c.tris = 15500; c.grid = .0135; c.rough_bump = .0014; c.soft = .06; co, cd, le, br = '#33291f', '#1c1713', '#8a7050', '#9a7434'
    c.mats = {'haut':dict(rough=.62, grain=grain('stein', seed=6), bump=.4), 'messing':dict(rough=.3, metal=.7), 'stahl':dict(rough=.25, metal=.8), 'auge':dict(rough=.05, glow='#d8f0a0', power=1.5), 'glas':dict(rough=.05, alpha=.45), 'filz':dict(rough=.95), 'riemen':dict(rough=.6)}
    c.bone('wurzel',None,0,1.0,0); c.bone('bauch','wurzel',0,1.15,0); c.bone('brust','bauch',0,1.38,0); c.bone('hals','brust',0,1.62,.02); c.bone('kopf','hals',0,1.74,.05); c.bone('linse','kopf',.052,1.93,.115)
    # Mantel: oben anliegend, unten weit
    c.limb('wurzel',(0,.90,0),(0,1.15,0),.185,.150,co,.07); c.ball('brust',(0,1.36,0),(.200,.21,.135),co,.06); c.limb('brust',(-.17,1.535,0),(.17,1.535,0),.066,.066,co,.05); c.limb('hals',(0,1.56,0),(0,1.74,.04),.060,.052,cd,.03)
    # Kurzer Schulterkragen
    c.ball('brust',(0,1.515,.0),(.262,.105,.158),cd,.025); c.limb('brust',(-.03,1.63,.03),(.03,1.63,.03),.075,.075,cd,.03)
    def foot(p): return np.minimum(*[c.dist(('limb','',V(s*.10,.052,-.03),V(s*.11,.045,.21),.050,.040,None,0,1.0),p) for s in (-1,1)])
    def folds(p, d): return np.minimum(foot(p),np.maximum(d,.085-p[:,1]))+np.clip((1.10-p[:,1])/.9,0,1)*.019*(p[:,1]>.1)*np.sin(np.arctan2(p[:,0],p[:,2])*11+p[:,1]*2.5)
    c.shape = folds
    def dirt(v, n, col):
        m = np.clip(c.n(v*np.array([1,.45,1]),11)*1.5-1.05,0,1)*(v[:,2]>.05)*(v[:,1]<1.30)*(v[:,1]>.25); h = np.clip((.34-v[:,1])/.34,0,1)*.55*(v[:,1]<.4)
        col = col*(1-m[:,None]*.9)+rgb('#5a0a08')*m[:,None]*.9; return col*(1-h[:,None])+rgb('#4a4238')*h[:,None]
    c.paint = dirt
    # Maske: Lederhaube mit langem Schnabel, Nähte, Atemlöcher, Riemen
    c.ball('kopf',(0,1.86,.02),(.098,.125,.112),le,.03); c.limb('kopf',(0,1.855,.085),(0,1.835,.205),.066,.044,le,.035); c.limb('kopf',(0,1.835,.205),(0,1.785,.320),.044,.026,le,.02); c.limb('kopf',(0,1.785,.320),(0,1.705,.405),.026,.007,le,.015)
    for i in range(13):
        q = i/12; y = 1.905-.055*q-.115*q*q; z = .150+.235*q
        c.cone('kopf',(-.010,y-.002,z),(.010,y-.002,z),.0026,.0026,'#1a120a','riemen',n=4)
    for s in (-1,1):
        for i in range(5): c.orb('kopf',(s*(.041-.0045*i),1.815-.012*i,.225+.020*i),(.004,.004,.004),'#080604','riemen',6)
        c.cone('kopf',(s*.050,1.895,.105),(s*.058,1.899,.142),.039,.036,br,'messing',n=14); c.orb('kopf',(s*.0575,1.8985,.139),(.030,.030,.008),'#e8ffc0','auge',12)
    for i in range(18): a, e = TAU*i/18, TAU*(i+1)/18; g = lambda u: (np.sin(u)*.104,1.850+.012*np.cos(u)*-1,.02+np.cos(u)*.112); c.cone('kopf',g(a),g(e),.011,.011,'#3a2616','riemen',n=5)
    # Lupe an einem Bügel, klappt vor das linke Auge
    c.cone('linse',(.105,1.93,.115),(.088,1.915,.165),.004,.004,br,'messing',n=5); c.cone('linse',(.060,1.900,.166),(.061,1.901,.174),.029,.029,br,'messing',n=14); c.orb('linse',(.061,1.901,.175),(.026,.026,.004),'#c0e0d8','glas',10)
    # Hut
    c.cone('kopf',(0,1.948,.012),(0,1.962,.008),.225,.218,cd,'filz',n=24); c.cone('kopf',(0,1.958,.006),(0,2.075,-.008),.112,.098,cd,'filz',n=20); c.cone('kopf',(0,1.961,.006),(0,1.988,.003),.1155,.113,'#5a1210','riemen',n=20)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; c.bone('arm_'+n,'brust',s*.225,1.52,0); c.bone('unter_'+n,'arm_'+n,s*.335,1.25,-.02); c.bone('hand_'+n,'unter_'+n,s*.395,.97,.05)
        c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.062,.054,co,.012); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n)+V(0,.07,-.015),.054,.072,co,.012); c.limb('hand_'+n,c.at('hand_'+n)+V(0,.06,-.012),c.at('hand_'+n),.044,.036,cd,.008); c.ball('hand_'+n,c.at('hand_'+n)+V(0,-.035,.005),(.027,.045,.037),cd,.015)
        c.bone('bein_'+n,'wurzel',s*.09,.95,0); c.bone('knie_'+n,'bein_'+n,s*.10,.52,.02); c.bone('fuss_'+n,'knie_'+n,s*.10,.09,-.02)
        c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.125,.150,co,.10); c.limb('knie_'+n,c.at('knie_'+n),(s*.115,.10,-.01),.150,.205,co,.10); c.limb('fuss_'+n,(s*.10,.055,-.03),(s*.11,.045,.21),.050,.040,'#120f0d',.01)
    for i in range(4): a = c.at('hand_l')+V(0,-.07,-.024+i*.017); e = a+V(0,-.07,.004); c.limb('hand_l',a,e,.0115,.010,cd,.006); c.cone('hand_l',e,e+V(0,-.10,.012),.0055,0,'#c0c8cc','stahl',n=5)
    h = c.at('hand_r'); c.limb('hand_r',h+V(0,-.05,-.02),h+V(0,-.07,.05),.022,.020,cd,.01); c.cone('hand_r',h+V(0,-.05,.0),h+V(0,-.05,.12),.014,.014,'#3a2a1c','messing',n=6); c.box('hand_r',h+V(0,-.075,.30),(.004,.075,.36),'#b8c0c4','stahl')
    for i in range(18): c.cone('hand_r',h+V(0,-.112,.13+i*.0195),h+V(0,-.128,.135+i*.0195),.005,0,'#b8c0c4','stahl',n=4)
    # Gürtel mit Schnalle und Besteck, Knopfleiste
    for i in range(20): a, e = TAU*i/20, TAU*(i+1)/20; c.cone('bauch',(np.sin(a)*.172,1.165,np.cos(a)*.170),(np.sin(e)*.172,1.165,np.cos(e)*.170),.019,.019,'#4a3018','riemen',n=5)
    c.box('bauch',(0,1.165,.186),(.052,.050,.012),br,'messing')
    for i in range(4): c.box('bauch',(.062+.026*i,1.115,.176-.014*i),(.008,.085+.02*(i%2),.008),'#b8c0c4','stahl',(0,0,5*(i%3-1)))
    for i in range(5): c.orb('brust' if i<3 else 'bauch',(0,1.47-.055*i,.128+.006*i),(.010,.010,.006),br,'messing',8)
    base = {'bauch':(4,0,0),'brust':(6,0,0),'hals':(8,0,0),'kopf':(-10,0,0)}
    mix = lambda a,b: {k:tuple(np.add(a.get(k,(0,0,0)),b.get(k,(0,0,0)))) for k in {**a,**b}}
    c.clip('idle',4,lambda t:(mix(base,{'kopf':(3*S(t),14*S(t),16*S(t,1,.2)),'linse':(0,0,20*S(t,2)),'arm_l':(-20,0,0),'unter_l':(-60+6*S(t,3),0,0),'hand_l':(12*S(t,4),0,0),'arm_r':(-6,0,0),'unter_r':(-12,0,0)}),(0,.006*S(t),0)))
    def w(t,A,B,L): return mix(base,{'wurzel':(L,3*S(t),0),'brust':(0,-6*S(t),0),'bein_l':(-A*S(t)-L,0,0),'bein_r':(A*S(t)-L,0,0),'knie_l':(5+B*P(C(t)),0,0),'knie_r':(5+B*P(-C(t)),0,0),'arm_l':(-52+6*S(t),0,-6),'unter_l':(-24,0,0),'arm_r':(-10*S(t),0,0),'unter_r':(-10,0,0),'kopf':(-L,0,8*S(t))}),(0,.018*abs(S(t))-.01,0)
    c.clip('walk',1.5,lambda t:w(t,22,30,3)); c.clip('run',.8,lambda t:w(t,38,60,12))
    c.clip('attack',.8,lambda t:(lambda a,b:(mix(base,{'arm_l':(-92*b,0,0),'arm_r':(-140*a-60*b,0,0),'unter_r':(-40*a,0,0),'brust':(-8*a+22*b,0,0),'linse':(0,0,60*a)}),(0,0,.14*b)))(ease(t,0,.35)-ease(t,.4,.55),ease(t,.4,.55)-ease(t,.8,1)),False)
    # Operieren: kniet über einem Toten
    c.clip('sit',1.6,lambda t:(mix(base,{'bein_l':(-96,0,0),'bein_r':(-12,0,0),'knie_l':(96,0,0),'knie_r':(100,0,0),'fuss_r':(30,0,0),'bauch':(20,0,0),'brust':(18,0,0),'kopf':(4,0,8*S(t)),'arm_l':(-50,0,0),'unter_l':(-20+14*S(t,2),0,0),'arm_r':(-46+16*S(t,3),0,0),'unter_r':(-20-10*S(t,3),0,0),'linse':(0,0,30*S(t))}),(0,-.46,0)))
    c.clip('death',1.5,lambda t:(mix(base,{'wurzel':(84*ease(t,.3,1),0,0),'bein_l':(-50*ease(t,0,.5)+46*ease(t,.6,1),0,0),'bein_r':(-44*ease(t,0,.5)+40*ease(t,.6,1),0,0),'knie_l':(90*ease(t,0,.5)-80*ease(t,.6,1),0,0),'knie_r':(86*ease(t,0,.5)-80*ease(t,.6,1),0,0)}),(0,-.86*ease(t,.1,1),.1)),False)
    return c

def der_begleiter():
    """Das auf dem Foto. Ein Mantel ohne jemanden darin; wo das Gesicht wäre, ist das Bild überbelichtet."""
    c = Creature('1471', 97); c.uv = 1.8; c.tris = 11000; c.grid = .0145; c.rough_bump = .0018; co, da = '#23262b', '#0e0f12'
    c.mats = {'haut':dict(rough=.9, grain=grain('holz', seed=9), bump=.5), 'blitz':dict(rough=1, glow='#f4f8ff', power=3.2), 'hand':dict(rough=.4)}
    c.bone('wurzel',None,0,1.05,0); c.bone('brust','wurzel',0,1.50,0); c.bone('kopf','brust',0,1.92,.02)
    c.limb('wurzel',(0,1.45,0),(0,.10,0),.150,.240,co,.06); c.ball('brust',(0,1.60,0),(.235,.20,.135),co,.06); c.limb('brust',(-.21,1.74,0),(.21,1.74,0),.055,.055,co,.05)
    for s in (-1,1): c.limb('brust',(s*.12,1.76,.05),(s*.055,1.95,.02),.040,.030,co,.03); c.limb('brust',(s*.06,1.74,.13),(s*.03,.70,.21),.016,.012,da,.02)
    c.ball('kopf',(0,2.09,.00),(.092,.140,.095),da,.03); c.carve('kopf',(0,2.09,.085),(.074,.112,.055),da,.012); c.orb('kopf',(0,2.09,.052),(.070,.106,.016),'#ffffff','blitz',14)
    r = np.random.default_rng(2)
    for i in range(16): a = r.uniform(0,TAU); q = r.uniform(.09,.16); c.box('kopf',(np.cos(a)*q,2.09+np.sin(a)*q*1.3,.06),(r.uniform(.006,.030),.005,.003),'#ffffff','blitz')
    c.shape = lambda p,d: d+np.clip((1.45-p[:,1])/1.2,0,1)*.022*np.sin(np.arctan2(p[:,0],p[:,2])*9+p[:,1]*3)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; c.bone('arm_'+n,'brust',s*.245,1.72,0); c.bone('unter_'+n,'arm_'+n,s*.285,1.28,0); c.bone('hand_'+n,'unter_'+n,s*.285,.80,.03)
        c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.060,.052,co,.03); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n),.052,.062,co,.03)
        for i in range(5): a = c.at('hand_'+n)+V(0,-.01,-.034+i*.017); e = a+V(s*.004*(i-2),-.17-.03*(i%2),.004*i); c.cone('hand_'+n,a,e,.0105,.0085,'#c8ccd4','hand',n=6); c.cone('hand_'+n,e,e+V(0,-.12,.012),.0085,0,'#c8ccd4','hand',n=6)
    c.clip('idle',5,lambda t:({'brust':(3*S(t),0,2*S(t,1,.2)),'kopf':(4,0,10+8*S(t)),'arm_l':(0,0,2*S(t)),'arm_r':(0,0,-2*S(t))},(0,0,0)))
    c.clip('walk',2.4,lambda t:({'wurzel':(5,0,3*S(t)),'kopf':(-5,0,10*S(t)),'arm_l':(5*S(t),0,0),'arm_r':(-5*S(t),0,0)},(0,.02*S(t,2),0))); c.clip('run',1,lambda t:({'wurzel':(16,0,4*S(t)),'arm_l':(-70,0,6),'arm_r':(-74,0,-6),'kopf':(-14,0,20*S(t,3))},(0,.02*S(t,2),0)))
    c.clip('attack',.8,lambda t:(lambda a:({'arm_l':(-105*a,0,-10*a),'arm_r':(-105*a,0,10*a),'brust':(20*a,0,0),'kopf':(-8*a,0,30*a)},(0,0,.15*a)))(ease(t,0,.3)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:({},(0,-.4,0))); c.clip('death',1,lambda t:({},(0,-2.2*ease(t,0,1),0)),False)
    return c

def das_unten():
    """Was unten im Treppenhaus wartet: ein Gesicht, so breit wie der Gang, das sich auf Händen die Stufen hochzieht."""
    c = Creature('087', 103); c.uv = 1.6; c.tris = 14500; c.grid = .017; c.rough_bump = .003; c.soft = .06; pa, gr, da = '#b8b0a4', '#7a746c', '#0c0808'
    c.mats = {'haut':dict(rough=.5, grain=grain('haut', seed=13)), 'knochen':dict(rough=.4), 'auge':dict(rough=.05, glow='#ffffff', power=1.1)}
    c.bone('wurzel',None,0,.72,0); c.bone('kopf','wurzel',0,.80,.12); c.bone('kiefer','kopf',0,.55,.16)
    c.ball('kopf',(0,.86,.10),(.46,.46,.30),pa,.08); c.ball('kiefer',(0,.40,.16),(.32,.16,.20),pa,.06); c.ball('wurzel',(0,.72,-.24),(.36,.36,.34),gr,.12); c.limb('kopf',(-.30,1.02,.30),(.30,1.02,.30),.060,.060,pa,.06); c.limb('kopf',(0,1.0,.36),(0,.76,.44),.045,.075,pa,.05)
    for s in (-1,1):
        c.carve('kopf',(s*.19,.90,.40),(.095,.075,.12),da,.04); c.orb('kopf',(s*.19,.90,.315),.016,'#ffffff'); c.ball('kopf',(s*.27,.70,.30),(.12,.10,.10),pa,.05); c.carve('kopf',(s*.035,.735,.50),(.016,.014,.03),da,.01)
        for i in range(5): c.limb('kopf',(s*(.10+.05*i),1.18-.01*i,.24-.03*i),(s*(.12+.055*i),1.34-.03*i,.05-.05*i),.014,.004,da,.02)
    c.carve('kopf',(0,.555,.34),(.27,.085,.18),da,.03)
    for i in range(17): x = -.235+i*.0294; q = abs(x)/.25; z = .375-.16*q*q; c.cone('kopf',(x,.625-.02*q,z),(x,.555-.012*(i%3),z+.012),.0165,.008,'#c8bc98',n=6); c.cone('kiefer',(x*.94,.470+.03*q,z-.01),(x*.94,.535+.010*(i%2),z+.004),.0155,.008,'#b8ac88',n=6)
    for s in (-1,1):
        for f in (1,0):
            n = ('v' if f else 'h')+('l' if s>0 else 'r'); c.bone(n,'wurzel',s*.34,.80 if f else .70,.02 if f else -.36); k = (s*(.62 if f else .55),1.02 if f else .88,.22 if f else -.50); h = (s*(.60 if f else .60),.10,.52 if f else -.30); c.bone(n+'k',n,*k); c.bone(n+'f',n+'k',*h)
            c.limb(n,c.at(n),k,.085,.058,gr,.05); c.limb(n+'k',k,h,.055,.040,pa,.04); c.ball(n+'f',(h[0],.075,h[2]+.03),(.062,.032,.075),pa,.03)
            for i in range(5): a = V(h[0]+(i-2)*.030,.060,h[2]+.09); e = a+V((i-2)*.022,.012,.12); c.limb(n+'f',a,e,.018,.014,pa,.012); c.limb(n+'f',e,e+V((i-2)*.006,-.045,.07),.014,.008,gr,.01)
    def cr(t,A,J): return ({'wurzel':(3*S(t,2),4*S(t),6*S(t)),'kopf':(-4*S(t,2),-5*S(t),-9*S(t)),'kiefer':(J+6*S(t,2),0,0),**{b:(-A*S(t,1,q),0,0) for b,q in (('vl',0),('hr',0),('vr',.5),('hl',.5))},**{b+'k':(-A*.8*P(C(t,1,q)),0,0) for b,q in (('vl',0),('hr',0),('vr',.5),('hl',.5))}},(0,.03*abs(S(t)),0))
    c.clip('idle',5,lambda t:({'kopf':(4*S(t),0,16*S(t)),'kiefer':(3+3*S(t,2),0,0)},(0,.02*S(t),0))); c.clip('walk',1.3,lambda t:cr(t,20,6)); c.clip('run',.6,lambda t:cr(t,34,26))
    c.clip('attack',.7,lambda t:(lambda a:({'kopf':(-26*a,0,0),'kiefer':(52*a,0,0)},(0,.06*a,.25*a)))(ease(t,0,.4)-ease(t,.7,1)),False); c.clip('sit',3,lambda t:({},(0,-.1,0))); c.clip('death',1.4,lambda t:({'kopf':(30*t,0,30*t),'kiefer':(40*t,0,0)},(0,-.35*t,0)),False)
    return c

def die_aeuglein():
    """Klein, harmlos, neugierig: eine Schneckenhaus-Laterne auf sechs Beinchen, oben ein großes Auge, das nie blinzelt."""
    c = Creature('131', 107); c.uv = 5; c.tris = 6500; c.grid = .0055; c.rough_bump = .0006; c.soft = .02; sh, sp, sk = '#3f7a78', '#d8b45a', '#d8a890'
    c.mats = {'haut':dict(rough=.4, grain=grain('haut', seed=17), bump=.4), 'weiss':dict(rough=.05), 'auge':dict(rough=.05, glow='#ffd060', power=.9), 'pupille':dict(rough=.05)}
    c.bone('wurzel',None,0,.10,0); c.bone('stiel','wurzel',0,.16,.05); c.bone('kopf','stiel',0,.29,.08)
    c.ball('wurzel',(0,.085,.03),(.060,.038,.090),sk,.02)
    for i in range(16): a = i*.52; r = .062*(1-i/19); c.ball('wurzel',(.012-.002*i,.150+np.sin(a)*r,-.025+np.cos(a)*r),.036*(1-i/22),sh if i%2 else sp,.006)
    c.limb('stiel',(0,.10,.075),(0,.26,.08),.016,.012,sk,.02); c.ball('kopf',(0,.292,.070),.034,sk,.012); c.orb('kopf',(0,.297,.084),.036,'#f4efe4','weiss',16); c.orb('kopf',(0,.297,.112),(.017,.017,.010),'#ffc040','auge',12); c.orb('kopf',(0,.297,.120),(.0075,.0095,.004),'#000000','pupille',10)
    for s in (-1,1):
        c.limb('kopf',(s*.02,.315,.065),(s*.045,.352,.050),.006,.003,sk,.008)
        for i in range(3): n = 'b%d%s'%(i,'l' if s>0 else 'r'); z = .085-i*.055; c.bone(n,'wurzel',s*.045,.075,z); c.limb(n,(s*.045,.075,z),(s*.085,.080,z+.006),.011,.008,sk,.01); c.limb(n,(s*.085,.080,z+.006),(s*.105,.006,z+.012),.008,.005,sk,.006)
    def legs(t,A): return {'b%d%s'%(i,q):(0,A*S(t,1,.33*i+(.5 if q=='r' else 0)),(14 if q=='l' else -14)*P(C(t,1,.33*i+(.5 if q=='r' else 0)))*A/24) for i in range(3) for q in 'lr'}
    c.clip('idle',3,lambda t:({'stiel':(6*S(t),24*S(t,1,.1),0),'kopf':(4*S(t,2),14*S(t,1,.2),16*S(t,1,.4))},(0,.003*S(t,2),0))); c.clip('walk',.5,lambda t:({**legs(t,24),'stiel':(10+4*S(t,2),0,6*S(t))},(0,.006*abs(S(t)),0))); c.clip('run',.26,lambda t:({**legs(t,34),'stiel':(20,0,10*S(t)),'wurzel':(0,0,5*S(t))},(0,.014*abs(S(t)),0)))
    c.clip('sit',1,lambda t:({'stiel':(-4,0,0)},(0,0,0))); c.clip('attack',.6,lambda t:({'stiel':(20*S(t),0,0)},(0,0,0)),False); c.clip('death',.8,lambda t:({'wurzel':(0,0,170*ease(t,0,1))},(0,.06*S(t,.5),0)),False)
    return c

ALL = {'096':der_lange,'173':die_statue,'682':das_reptil,'106':der_teer_opa,'610':fleischmensch,'035':die_maske,'966':der_unsichtbare,'3812':der_fehler,
       '939':das_rudel,'2521':der_lauscher,'049':der_arzt,'1471':der_begleiter,'087':das_unten,'131':die_aeuglein}
if __name__ == '__main__':
    for k in (sys.argv[1:] or ALL): ALL[k]().save(OUT+k+'.glb')
