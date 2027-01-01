"""Zehn weitere Kreaturen, jede mit einer Einheit, die für sie gedacht ist (facility/breeds.gd). Eigene Entwürfe.
python3 more.py [Nummer …]  ->  facility/models/<Nummer>.glb"""
import sys
from shape import *
from make import S, C, P, ease, OUT

mix = lambda a, b: {k: tuple(np.add(a.get(k, (0,0,0)), b.get(k, (0,0,0)))) for k in {**a, **b}}
def person(c, sk, da, h=1.0, thin=1.0, legs=True, arms=True, hands=True):
    """Menschliches Gerüst, Schulterhöhe 1,45 m mal h. thin: wie viel Fleisch noch dran ist."""
    y = lambda v: v*h; r = lambda v: v*thin
    c.bone('wurzel',None,0,y(.92),0); c.bone('bauch','wurzel',0,y(1.05),0); c.bone('brust','bauch',0,y(1.24),0); c.bone('hals','brust',0,y(1.47),.01); c.bone('kopf','hals',0,y(1.58),.02)
    c.ball('wurzel',(0,y(.93),0),(r(.145),.10,r(.105)),da,.05); c.ball('bauch',(0,y(1.06),0),(r(.12),.13,r(.09)),sk,.05); c.ball('brust',(0,y(1.29),0),(r(.165),.18,r(.115)),sk,.06)
    c.limb('brust',(-.17,y(1.43),0),(.17,y(1.43),0),r(.055),r(.055),sk,.04); c.limb('hals',(0,y(1.42),0),(0,y(1.60),.02),r(.050),r(.046),sk,.03)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        if arms:
            c.bone('arm_'+n,'brust',s*.205,y(1.41),0); c.bone('unter_'+n,'arm_'+n,s*.255,y(1.13),-.01); c.bone('hand_'+n,'unter_'+n,s*.270,y(.87),.03)
            c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),r(.050),r(.038),sk); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n),r(.041),r(.026),da)
            if hands: hand(c,n,s,sk,da)
        if legs:
            c.bone('bein_'+n,'wurzel',s*.092,y(.89),0); c.bone('knie_'+n,'bein_'+n,s*.108,y(.49),.025); c.bone('fuss_'+n,'knie_'+n,s*.112,y(.085),-.015)
            c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),r(.080),r(.052),da,.04); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n),r(.053),r(.033),sk); c.limb('fuss_'+n,(s*.112,.050,-.045),(s*.125,.035,.15),.040,.026,da,.02)
def hand(c, n, s, sk, da, long=1.0, claw=None):
    p = c.at('hand_'+n); c.ball('hand_'+n,p+V(0,-.045,0),(.022,.046,.036),sk,.02)
    for i in range(4):
        a = p+V(0,-.075,-.028+i*.019); b = a+V(-s*.008,-.050*long,.006); e = b+V(-s*.016,-.045*long,.004); c.limb('hand_'+n,a,b,.0115,.010,sk,.008); c.limb('hand_'+n,b,e,.010,.006,da,.008)
        if claw: c.cone('hand_'+n,e,e+V(-s*.012,-.035*long,.006),.0065,0,claw)
    c.limb('hand_'+n,p+V(0,-.03,.022),p+V(-s*.016,-.085*long,.062),.011,.007,sk,.01)
def stride(t, A, B, lean, bob, arm):
    return ({'wurzel':(lean*.5,4*S(t),3*S(t)),'bauch':(lean*.3,-4*S(t),0),'brust':(lean*.4,-5*S(t),0),'kopf':(-lean*.8,0,-3*S(t)),'bein_l':(-lean*.5-A*S(t),0,0),'bein_r':(-lean*.5+A*S(t),0,0),'knie_l':(6+B*P(C(t)),0,0),'knie_r':(6+B*P(-C(t)),0,0),
        'fuss_l':(-4+A*.4*S(t),0,0),'fuss_r':(-4-A*.4*S(t),0,0),'arm_l':(arm*S(t),0,3),'arm_r':(-arm*S(t),0,-3),'unter_l':(-14,0,0),'unter_r':(-14,0,0)},(0,bob*abs(S(t))-bob*.5,0))
def fall(t, base, back=False, drop=.80):
    q = -1 if back else 1
    return (mix(base,{'wurzel':(q*82*ease(t,.25,1),0,10*ease(t,.2,.9)),'bein_l':(-60*ease(t,0,.5)+58*ease(t,.55,1),0,4*ease(t,.5,1)),'bein_r':(-50*ease(t,0,.5)+44*ease(t,.55,1),0,0),'knie_l':(100*ease(t,0,.5)-90*ease(t,.55,1),0,0),'knie_r':(92*ease(t,0,.5)-70*ease(t,.55,1),0,0),'arm_l':(-70*ease(t,.2,.9),0,34*ease(t,.4,1)),'arm_r':(-120*ease(t,.2,.9),0,-20*ease(t,.4,1)),'kopf':(0,40*ease(t,.5,1),0)}),(0,-drop*ease(t,.05,.95),.1*ease(t,.2,1)))
def gear(c, b, at, axis, r, teeth, col, thick=.018, mat='messing'):
    """Zahnrad mit Nabe. axis 'x' oder 'z' ist die Achse."""
    d = V(1,0,0) if axis=='x' else V(0,0,1); at = V(*at); u = V(0,1,0); w = np.cross(d,u)
    c.cone(b,at-d*thick/2,at+d*thick/2,r*.84,r*.84,col,mat,n=teeth); c.cone(b,at-d*thick*.9,at+d*thick*.9,r*.26,r*.20,'#2a1d10',mat,n=6)
    for i in range(teeth):
        a = TAU*i/teeth; k = at+(u*np.cos(a)+w*np.sin(a))*r*.92; deg = np.degrees(a); c.box(b,k,(r*.30,r*.30,thick) if axis=='z' else (thick,r*.30,r*.30),col,mat,(0,0,-deg) if axis=='z' else (deg,0,0),.7)
    for i in range(4):
        a = TAU*(i+.5)/4; k = at+(u*np.cos(a)+w*np.sin(a))*r*.52; c.cone(b,k-d*thick*.56,k+d*thick*.56,r*.15,r*.15,'#140d06',mat,n=6)

def der_brennende():
    """Ein verkohlter Körper, der nicht aufhört zu brennen. Die Kruste ist gerissen, darunter ist er flüssig. Der Mund ist zugeschmolzen und wieder aufgerissen."""
    c = Creature('457', 101); c.uv = 2.2; c.tris = 13500; c.grid = .0115; c.rough_bump = .0045; c.bump_f = 42; ko, as_, gl, he = '#120d0b', '#2b211c', '#ff6a12', '#ffd070'
    c.mats = {'haut':dict(rough=.9, grain=grain('stein', seed=5)), 'knochen':dict(rough=.9), 'auge':dict(rough=.3, glow='#ffb040', power=5.0)}
    person(c,ko,as_,1.08,.80); Y = 1.08
    c.ball('kopf',(0,1.79,.03),(.080,.115,.098),ko,.03); c.ball('kopf',(0,1.715,.075),(.052,.045,.050),as_,.025)
    # offener Brustkorb, darin Glut
    c.carve('brust',(0,1.33,.115),(.085,.145,.075),gl,.02); c.ball('brust',(0,1.33,.030),(.070,.110,.045),he,.01)
    for s in (-1,1):
        for i in range(6): y = 1.455-i*.045; c.limb('brust',(s*.135,y+.012,.055),(s*.070,y,.128-.004*i),.0105,.010,ko,.008); c.limb('brust',(s*.070,y,.128-.004*i),(s*.012,y-.018,.132-.006*i),.009,.0045,as_,.006)
        c.carve('kopf',(s*.032,1.815,.120),(.022,.020,.034),gl,.008); c.orb('kopf',(s*.031,1.814,.092),.0115,'#fff0b0')
        # Haut, die in Fäden heruntergelaufen und fest geworden ist
        for i in range(4): a = c.at('arm_'+('l' if s>0 else 'r'))*(1-(i+.5)/4)+c.at('unter_'+('l' if s>0 else 'r'))*((i+.5)/4); c.limb('arm_'+('l' if s>0 else 'r'),a,a+V(s*.012,-.10-.05*(i%3),-.012),.018,.003,ko,.02)
        for i in range(5): c.limb('unter_'+('l' if s>0 else 'r'),c.at('unter_'+('l' if s>0 else 'r'))*(1-i/5)+c.at('hand_'+('l' if s>0 else 'r'))*(i/5),c.at('unter_'+('l' if s>0 else 'r'))*(1-i/5)+c.at('hand_'+('l' if s>0 else 'r'))*(i/5)+V(0,-.07-.05*(i%2),0),.014,.002,as_,.015)
    c.carve('kopf',(0,1.690,.118),(.036,.058,.050),gl,.008); c.limb('kopf',(0,1.80,.118),(0,1.765,.130),.007,.010,ko,.008)
    for i in range(5): x = -.026+i*.013; c.limb('kopf',(x,1.745,.120),(x*1.2,1.64,.112),.0042,.0030,ko,.005) # Hautfäden über dem Mund
    for i in range(7): x = -.027+i*.009; c.cone('kopf',(x,1.738,.104),(x,1.718-.006*(i%2),.112),.0045,.001,'#c9a070',n=4); c.cone('kopf',(x,1.640,.098),(x,1.662,.108),.0045,.001,'#c9a070',n=4)
    def cracks(v, n, col):
        k = np.abs(c.n(v,10))+.55*np.abs(c.n(v+5,23)); q = np.clip(1-k/.40,0,1)[:,None]; w = np.clip((v[:,1:2]-.1)/.9,.45,1); hot = rgb(gl)*q+rgb(he)*q**4*.6
        return np.where(col.max(1,keepdims=True)>.30,col*1.5,col*(1-q)+hot*w*1.3)
    c.paint = cracks
    base = {'bauch':(8,0,4),'brust':(16,0,-5),'hals':(10,0,0),'kopf':(-22,0,8)}
    c.clip('idle',2.6,lambda t:(mix(base,{'brust':(3*S(t),3*S(t,2),0),'kopf':(8*S(t,1,.2),0,10*S(t,2)),'arm_l':(-14+5*S(t,3),0,14),'arm_r':(-10-5*S(t,2),0,-14),'unter_l':(-30,0,0),'unter_r':(-24,0,0)}),(0,.008*S(t,2),0)))
    c.clip('walk',1.25,lambda t:(lambda q:(mix(mix(q[0],base),{'arm_l':(-30,0,16),'arm_r':(-22,0,-16),'unter_l':(-26+10*S(t,2),0,0)}),q[1]))(stride(t,24,36,10,.03,10))); c.clip('run',.62,lambda t:(lambda q:(mix(q[0],{'arm_l':(-80,0,20),'arm_r':(-84,0,-20),'kopf':(-14,0,8*S(t,2))}),q[1]))(stride(t,42,66,22,.07,14)))
    c.clip('attack',.8,lambda t:(lambda a,b:(mix(base,{'bauch':(-10*a+18*b,0,0),'brust':(-12*a+20*b,0,0),'arm_l':(-140*a-84*b,0,34*a),'arm_r':(-140*a-84*b,0,-34*a),'unter_l':(-20*a,0,0),'unter_r':(-20*a,0,0),'kopf':(-20*b,0,0)}),(0,0,.14*b)))(ease(t,0,.35)-ease(t,.4,.55),ease(t,.4,.55)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:(base,(0,-.4,0))); c.clip('death',1.5,lambda t:fall(t,base,False,.84),False)
    return c

def das_rote_eis():
    """Der erste, der es angefasst hat. Das Wasser in ihm ist gewachsen und hinausgewollt. Es ist immer noch Winter in ihm."""
    c = Creature('009', 113); c.uv = 1.8; c.tris = 9500; c.grid = .0125; c.rough_bump = .0025; sk, da, bl = '#5d4a52', '#2f1c24', '#7c0a12'
    c.mats = {'haut':dict(rough=.28, grain=grain('haut', seed=11)), 'knochen':dict(rough=.4), 'eis':dict(rough=.06, glow='#c00a14', power=.35, alpha=.90), 'auge':dict(rough=.05, glow='#ff3030', power=1.4)}
    c.rows = None; person(c,sk,da,1.0,.86)
    c.ball('kopf',(0,1.66,.02),(.078,.108,.094),sk,.03); c.ball('kopf',(0,1.585,.050),(.050,.050,.048),sk,.025); c.carve('kopf',(0,1.585,.098),(.032,.050,.042),'#1a0206',.008)
    for s in (-1,1): c.carve('kopf',(s*.031,1.685,.100),(.021,.017,.026),'#1a0206',.008)
    r = np.random.default_rng(9); reds = ['#c81420','#8a0c16','#f0303a','#5c0610']
    def shard(b, p, d, L, w):
        d = V(*d)/np.linalg.norm(d); e = V(*p)+d*L*.72; i = int(r.integers(4)); c.cone(b,V(*p)-d*.03,e,w*.8,w,reds[i],'eis',n=5); c.cone(b,e,e+d*L*.28+V(*r.normal(size=3))*.01,w,0,reds[(i+1)%4],'eis',n=5)
    # aus Brust, Bauch, Mund, Augen und Rücken
    for i in range(20): a = r.uniform(-1.25,1.25); shard('brust',(np.sin(a)*.09,r.uniform(1.16,1.44),np.cos(a)*.06),(np.sin(a)*1.1,r.uniform(-.35,.75),np.cos(a)),r.uniform(.14,.46),r.uniform(.012,.034))
    for i in range(18): a = r.uniform(-1.3,1.3); shard('brust',(np.sin(a)*.10,r.uniform(1.10,1.46),-.05),(np.sin(a),r.uniform(0,1.3),-np.cos(a)),r.uniform(.20,.62),r.uniform(.014,.040))
    for i in range(7): shard('kopf',(r.uniform(-.018,.018),1.585+r.uniform(-.03,.03),.07),(r.uniform(-.5,.5),r.uniform(-.5,.6),1),r.uniform(.09,.22),r.uniform(.006,.014))
    for s in (-1,1):
        n = 'l' if s>0 else 'r'
        for i in range(3): shard('kopf',(s*.031,1.685,.075),(s*r.uniform(0,.7),r.uniform(-.1,.7),1),r.uniform(.07,.17),r.uniform(.005,.010))
        for i in range(6): h = r.uniform(.1,.95); p = c.at('arm_'+n)*(1-h)+c.at('unter_'+n)*h; shard('arm_'+n,p,(s*r.uniform(.3,1),r.uniform(-.2,.9),r.uniform(-.8,.8)),r.uniform(.08,.24),r.uniform(.008,.020))
        for i in range(5): h = r.uniform(.1,.95); p = c.at('unter_'+n)*(1-h)+c.at('hand_'+n)*h; shard('unter_'+n,p,(s*r.uniform(.2,1),r.uniform(-.4,.5),r.uniform(-.8,.8)),r.uniform(.07,.20),r.uniform(.007,.016))
        for i in range(9): h = r.uniform(0,1); p = c.at('bein_'+n)*(1-h)+c.at('fuss_'+n)*h; shard('bein_'+n if h<.5 else 'knie_'+n,p,(s*r.uniform(-.2,1),r.uniform(-.2,.7),r.uniform(-1,1)),r.uniform(.08,.26),r.uniform(.010,.024))
    c.bone('sockel',None,0,.02,0)
    for i in range(34): a = TAU*i/34+r.uniform(-.1,.1); q = r.uniform(.10,.62); shard('sockel',(np.cos(a)*q,.0,np.sin(a)*q),(np.cos(a)*.8,r.uniform(.5,1.6),np.sin(a)*.8),r.uniform(.12,.55)*(1.15-q),r.uniform(.020,.055))
    c.paint = lambda v,n,col: (lambda q: col*(1-q)+rgb(bl)*q)(np.clip(1.4-np.abs(c.n(v,14))*3.2,0,1)[:,None]*.85)
    # Mitten im Schrei eingefroren: nach hinten gebogen, Hände abwehrend
    pose = {'bauch':(-10,4,0),'brust':(-16,8,4),'hals':(-10,0,0),'kopf':(-22,-8,10),'arm_l':(-78,0,34),'arm_r':(-112,0,-22),'unter_l':(-58,-20,0),'unter_r':(-36,24,0),'hand_l':(-44,0,0),'hand_r':(-50,0,0),'bein_l':(-20,0,6),'bein_r':(14,0,-6),'knie_l':(26,0,0),'knie_r':(18,0,0)}
    still = lambda t: (mix(pose,{'kopf':(.8*S(t,7),0,.8*S(t,5))}),(0,-.03,0))
    for k in ('idle','walk','run','sit'): c.clip(k,2.0,still)
    c.clip('attack',.7,lambda t:(mix(pose,{'brust':(10*S(t,3),0,0),'kopf':(0,14*S(t,4),0)}),(0,-.03,0)),False)
    c.clip('death',.7,lambda t:(mix(pose,{'wurzel':(0,0,70*ease(t,0,1)),'kopf':(40*t,50*t,0),'arm_l':(60*t,0,40*t),'brust':(0,40*t,0)}),(0,-.86*ease(t,0,.9)**2,0)),False)
    return c

def die_aufgezogenen():
    """Mal ein Mensch gewesen. Jetzt läuft er, solange der Schlüssel im Rücken sich dreht. Die Rippen stehen offen wie Türen."""
    c = Creature('217', 127); c.uv = 2.0; c.tris = 11500; c.grid = .0115; c.rough_bump = .0026; sk, da, br, du, ir = '#a08c78', '#4e3c34', '#b98232', '#7a5220', '#3b342e'
    c.mats = {'haut':dict(rough=.55, grain=grain('haut', seed=17)), 'knochen':dict(rough=.45), 'messing':dict(rough=.32, metal=.55), 'auge':dict(rough=.1, glow='#ffb84a', power=2.2)}
    person(c,sk,da,1.03,.84,hands=False)
    c.ball('kopf',(0,1.72,.02),(.078,.110,.094),sk,.03); c.ball('kopf',(0,1.640,.052),(.050,.040,.048),sk,.025); c.limb('kopf',(0,1.735,.105),(0,1.690,.122),.010,.014,sk,.012)
    # rechte Gesichtshälfte fehlt, dahinter läuft das Werk
    c.carve('kopf',(-.060,1.735,.085),(.052,.072,.062),'#1a0c08',.008); c.carve('kopf',(.034,1.740,.108),(.020,.014,.024),'#120806',.008); c.orb('kopf',(.033,1.740,.092),.0125,'#d8d0c0','knochen'); c.orb('kopf',(.034,1.740,.103),.0055,'#0a0606','knochen')
    c.bone('rad_kopf','kopf',-.046,1.745,.085); gear(c,'rad_kopf',(-.046,1.745,.088),'z',.036,9,br,.010); c.orb('rad_kopf',(-.046,1.745,.100),.011,'#ffdc90'); c.bone('rad_kopf2','kopf',-.070,1.690,.070); gear(c,'rad_kopf2',(-.070,1.692,.072),'z',.024,7,du,.010)
    c.bone('kiefer','kopf',0,1.665,.03); c.limb('kiefer',(-.046,1.655,.045),(0,1.612,.108),.011,.012,br,.01); c.limb('kiefer',(.046,1.655,.045),(0,1.612,.108),.011,.012,sk,.01)
    for i in range(8): x = -.028+i*.008; c.cone('kopf',(x,1.655,.100-30*x*x),(x,1.640,.103-30*x*x),.0042,.003,'#cdbb92',n=4); c.cone('kiefer',(x,1.618,.100-30*x*x),(x,1.634,.103-30*x*x),.0042,.003,br if i%3==0 else '#cdbb92','messing' if i%3==0 else 'knochen',n=4)
    # offener Brustkorb
    c.carve('brust',(0,1.30,.110),(.105,.150,.095),'#2a0c08',.015); c.carve('bauch',(0,1.12,.105),(.060,.080,.060),'#2a0c08',.02)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; c.bone('tor_'+n,'brust',s*.118,1.30,.060)
        for i in range(6): y = 1.415-i*.044; c.limb('tor_'+n,(s*.118,y,.060),(s*.160,y-.006,.128),.010,.009,'#b9a684',.006); c.limb('tor_'+n,(s*.160,y-.006,.128),(s*.128,y-.014,.190-.005*i),.009,.005,'#b9a684',.006)
        c.limb('tor_'+n,(s*.125,1.43,.060),(s*.128,1.18,.055),.014,.012,da,.012)
    for i,(x,y,z,r,t_) in enumerate([(-.036,1.370,.075,.078,14),(.064,1.305,.098,.058,11),(-.046,1.235,.108,.052,10),(.034,1.190,.090,.042,9),(.006,1.110,.105,.052,11)]): c.bone('rad%d'%i,'brust',x,y,z); gear(c,'rad%d'%i,(x,y,z),'z',r,t_,br if i%2==0 else du)
    c.cone('brust',(0,1.45,.02),(0,1.08,.03),.010,.010,ir,'messing'); c.bone('pendel','brust',.0,1.20,.11); c.cone('pendel',(0,1.20,.112),(0,1.04,.112),.004,.004,br,'messing'); c.cone('pendel',(0,1.03,.104),(0,1.03,.120),.026,.026,br,'messing',n=10)
    # Schlüssel im Rücken
    c.bone('schluessel','brust',0,1.33,-.10); c.cone('schluessel',(0,1.33,-.07),(0,1.33,-.23),.014,.014,du,'messing',n=8)
    for s in (-1,1):
        for i in range(8): a = TAU*i/8; b = TAU*(i+1)/8; c.cone('schluessel',(s*.070+np.cos(a)*.052,1.33+np.sin(a)*.045,-.235),(s*.070+np.cos(b)*.052,1.33+np.sin(b)*.045,-.235),.013,.013,br,'messing',n=5)
    # linke Hand Fleisch, rechter Unterarm nur noch Gestänge mit Scherenfingern
    hand(c,'l',1,sk,da,1.1)
    c.carve('unter_r',(-.262,1.04,.01),(.058,.10,.055),'#2a0c08',.015)
    for dx,dz in ((-.014,.014),(.014,-.012)): c.cone('unter_r',(-.262+dx,1.13,dz),(-.276+dx,.90,.03+dz),.008,.007,ir,'messing')
    c.bone('rad_arm','unter_r',-.262,1.05,.030); gear(c,'rad_arm',(-.262,1.05,.030),'z',.036,9,br,.012); c.ball('hand_r',c.at('hand_r'),(.024,.026,.028),da,.01)
    for i in range(4): a = c.at('hand_r')+V(0,-.02,-.026+i*.018); b = a+V(-.006,-.075,.004); c.cone('hand_r',a,b,.006,.005,du,'messing'); c.cone('hand_r',b,b+V(.012,-.13-.02*(i%2),.008),.008,0,'#8a8478','messing',n=4)
    for i in range(16): a = np.random.default_rng(i).uniform(0,TAU); y = .55+.055*i; w = .10 if y<.9 else .13; c.cone('brust' if y>1.18 else 'bauch' if y>.98 else 'wurzel' if y>.85 else 'bein_l' if np.cos(a)>0 else 'bein_r',(np.cos(a)*w*.8,y,np.sin(a)*w*.7),(np.cos(a)*w*1.25,y+.01,np.sin(a)*w*1.1),.011,.013,br if i%2 else du,'messing',n=6)
    def rust(v, n, col): q = np.clip(c.n(v*np.array([1,.35,1]),11)*1.1-.45,0,1)[:,None]*.75; return col*(1-q)+rgb('#5a2210')*q
    for i in range(11): # Haut, die in Streifen herunterhängt
        q = np.random.default_rng(40+i); a = q.uniform(0,TAU); p = V(np.cos(a)*.115,q.uniform(1.0,1.36),np.sin(a)*.085); c.limb('brust' if p[1]>1.18 else 'bauch',p,p+V(np.cos(a)*.03,-.12-.07*(i%3),np.sin(a)*.02),.017,.003,sk if i%2 else '#5a1410',.02)
    wound = lambda v: np.clip(1.15-np.linalg.norm((v-V(0,1.27,.10))/V(.19,.25,.15),axis=1),0,1)[:,None]**.7+np.clip(1.1-np.linalg.norm((v-V(-.06,1.73,.07))/V(.075,.10,.09),axis=1),0,1)[:,None]**.7
    c.paint = lambda v,n,col: (lambda w: rust(v,n,col)*(1-w)+rgb('#4a0c08')*w)(np.clip(wound(v)*1.3,0,.9))
    def works(t, k): return {'rad0':(0,0,360*t*k),'rad1':(0,0,-360*t*k),'rad2':(0,0,360*t*k),'rad3':(0,0,-720*t*k),'rad4':(0,0,360*t*k),'rad_kopf':(0,0,360*t*k),'rad_kopf2':(0,0,-720*t*k),'rad_arm':(0,0,-360*t*k),'schluessel':(0,0,360*t*k),'pendel':(0,0,26*S(t,2*k))}
    step = lambda t, n: (np.floor(t*n)+ease(t*n%1,.0,.38))/n  # ruckt wie ein Uhrwerk
    base = {'bauch':(14,0,4),'brust':(20,0,-9),'hals':(12,0,0),'kopf':(-26,0,24),'kiefer':(16,0,0),'tor_l':(0,48,0),'tor_r':(0,-48,0),'arm_l':(-26,0,4),'arm_r':(-30,0,-6)}
    c.clip('idle',2,lambda t:(mix(mix(base,works(t,1)),{'kopf':(6*S(step(t,8)),0,12*S(step(t,4))),'arm_r':(-20,0,-6),'unter_r':(-26+14*S(step(t,8),2),0,0),'kiefer':(8+8*abs(S(step(t,8),2)),0,0)}),(0,0,0)))
    c.clip('walk',1.2,lambda t:(lambda q:(mix(mix(mix(base,works(t,1)),q[0]),{'arm_r':(-46,0,0),'unter_r':(-20,0,0),'kiefer':(10,0,0)}),q[1]))(stride(step(t,8),22,34,8,.03,12))); c.clip('run',.66,lambda t:(lambda q:(mix(mix(mix(base,works(t,1)),q[0]),{'arm_r':(-80,0,0),'arm_l':(-60,0,0),'kiefer':(24,0,0),'tor_l':(0,26,0),'tor_r':(0,-26,0)}),q[1]))(stride(step(t,8),38,58,18,.06,10)))
    c.clip('attack',.7,lambda t:(lambda a,b:(mix(mix(base,works(t,1)),{'arm_r':(-150*a-70*b,0,-10*a),'unter_r':(-30*a,0,0),'arm_l':(-70*(a+b),0,10),'brust':(-10*a+22*b,-20*a+26*b,0),'kiefer':(34*(a+b),0,0),'tor_l':(0,50*(a+b),0),'tor_r':(0,-50*(a+b),0)}),(0,0,.12*b)))(ease(t,0,.3)-ease(t,.38,.5),ease(t,.38,.5)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:(mix(base,works(t,1)),(0,-.4,0))); c.clip('death',1.6,lambda t:fall(t,mix(base,{'tor_l':(0,60*t,0),'tor_r':(0,-60*t,0)}),False,.82),False)
    return c

def das_knaeuel():
    """Garn, Haare und Bänder, fest um etwas gewickelt. Zwischen den Strängen ist ein Mund, und irgendwo schauen Finger heraus."""
    c = Creature('066', 139); c.uv = 3.2; c.tris = 15000; c.grid = .0125; c.rough_bump = .0016; c.soft = .03; rd, dr, bk, be, gr = '#9a1c22', '#5a0e14', '#191214', '#a8946e', '#3e4a3a'; Y = .46
    c.mats = {'haut':dict(rough=.95, grain=grain('holz', seed=21), bump=1.3), 'knochen':dict(rough=.35), 'auge':dict(rough=.05), 'faden':dict(rough=.95)}
    c.bone('wurzel',None,0,Y,0); c.bone('maul','wurzel',0,Y-.04,.10); c.ball('wurzel',(0,Y,0),(.335,.325,.335),dr,.02)
    r = np.random.default_rng(4); cols = [rd,rd,dr,bk,be,rd,gr,dr]
    for k in range(40): # Windungen
        n = r.normal(size=3); n /= np.linalg.norm(n); u = np.cross(n,V(0,1,0) if abs(n[1])<.9 else V(1,0,0)); u /= np.linalg.norm(u); w = np.cross(n,u); q = r.uniform(.335,.375); o = n*r.uniform(-.10,.10); th = r.uniform(.013,.025); a0 = r.uniform(0,TAU); span = r.uniform(.5,1)*TAU; N = 15
        pts = [V(0,Y,0)+o+(u*np.cos(a0+span*i/N)+w*np.sin(a0+span*i/N))*np.sqrt(max(.01,q*q-(o@o)))*(1+.02*np.sin(i*2.1+k)) for i in range(N+1)]
        for i in range(N):
            m = (pts[i]+pts[i+1])/2-V(0,Y,0)
            if m[2]>.20 and abs(m[0])<.19 and -.16<m[1]<.06: continue  # Mund bleibt frei
            c.limb('wurzel',pts[i],pts[i+1],th,th,cols[k%8],.006)
    # Der Mund: zu viele Zähne, rundherum
    c.carve('wurzel',(0,Y-.05,.30),(.165,.105,.17),'#2a0408',.02)
    for ring,(rx,ry,z,L) in enumerate([(.150,.092,.315,.050),(.120,.070,.265,.042),(.088,.050,.215,.034)]):
        for i in range(20-4*ring): a = TAU*i/(20-4*ring); p = V(np.cos(a)*rx,Y-.05+np.sin(a)*ry,z); e = V(np.cos(a)*(rx-L),Y-.05+np.sin(a)*(ry-L*.8),z+.014); c.cone('maul' if np.sin(a)<0 else 'wurzel',p,e,.0105,.0035,['#d8c8a0','#c0a878','#e4dac0'][i%3],n=5)
    for p,q in [((.10,.19,.285),.046),((-.16,.14,.265),.030),((.235,.03,.245),.022)]: # Augen, tief zwischen den Fäden
        p = V(*p)+V(0,Y,0); c.carve('wurzel',p,(q*1.25,q*1.0,q*1.1),'#12060a',.01); k = (p-V(0,Y,0)); k /= np.linalg.norm(k); c.orb('wurzel',p-k*q*.45,q*.92,'#e6ddc8',n=12); c.orb('wurzel',p+k*q*.20,q*.46,'#5a0c0c',n=10); c.orb('wurzel',p+k*q*.42,q*.28,'#050202',n=8)
    for s,(x,y,z) in enumerate([(.30,-.02,.10),(-.28,.10,.14),(-.12,-.24,.22),(.16,.30,-.02)]): # Finger
        p = V(x,y,z); d = p/np.linalg.norm(p); u = np.cross(d,V(0,1,0) if abs(d[1])<.8 else V(1,0,0)); u /= np.linalg.norm(u); n = 'griff%d'%s; c.bone(n,'wurzel',*(p+V(0,Y,0)))
        for i in range(4): a = p+V(0,Y,0)+u*(i-1.5)*.028; b = a+d*(.085+.012*(i in (1,2))); e = b+d*.030+np.cross(u,d)*.050; c.limb(n,a,b,.0135,.012,'#a88a78',.008); c.limb(n,b,e,.0115,.008,'#8a6a5c',.008); c.orb(n,e+d*.002,(.006,.006,.006),'#3a2020','knochen',n=6)
    for i in range(9): # lose Enden
        d = r.normal(size=3); d /= np.linalg.norm(d); p = V(0,Y,0)+d*.35; par = 'wurzel'
        for k in range(3): n = 'faden%d_%d'%(i,k); c.bone(n,par,*p); e = p+d*.05+V(*r.normal(size=3))*.03+V(0,-.04,0); c.cone(n,p,e,.010-.002*k,.008-.002*k,cols[i%8],'faden',n=5); par, p = n, e
    hold = lambda t: {**{'griff%d'%i:(18*S(t,2,.2*i),12*S(t,1,.3*i),0) for i in range(4)},**{'faden%d_%d'%(i,k):(18*S(t,1,.1*i-.15*k),0,14*S(t,2,.2*i)) for i in range(9) for k in range(3)}}
    c.clip('idle',3,lambda t:({**hold(t),'wurzel':(5*S(t),10*S(t,1,.1),6*S(t,1,.3)),'maul':(8+9*S(t,2),0,0)},(0,.012*S(t,2),0))); c.clip('walk',1.5,lambda t:({**hold(t),'wurzel':(360*t,8*S(t),0),'maul':(10,0,0)},(0,.02*abs(S(t)),0))); c.clip('run',.55,lambda t:({**hold(t),'wurzel':(360*t,0,8*S(t))},(0,.05*abs(S(t)),0)))
    c.clip('attack',1.6,lambda t:({**hold(t*3%1),'wurzel':(-16+5*S(t,14),3*S(t,11),5*S(t,9)),'maul':(44*ease(t,0,.1)*(1-ease(t,.9,1))+6*S(t,16),0,0)},(0,.05*abs(S(t,7)),0)),False)
    c.clip('sit',3,lambda t:(hold(t),(0,0,0))); c.clip('death',1.2,lambda t:({**hold(t),'wurzel':(120*t,0,40*t),'maul':(50*t,0,0)},(0,-.10*t,0)),False)
    return c

def das_skelett():
    """Museumsstück: ein Raubsaurier aus Knochen, Gips und rostigem Gestänge. An den Zähnen hängt, was vom Nachtwächter übrig ist."""
    c = Creature('250', 151); c.uv = 1.5; c.tris = 15500; c.grid = .0185; c.soft = .05; c.rough_bump = .003; bo, ol, gi, ru, fl = '#b9a67c', '#7c6a48', '#d6d0c2', '#5a3018', '#6a120e'
    c.mats = {'haut':dict(rough=.7, grain=grain('stein', seed=23)), 'knochen':dict(rough=.5), 'eisen':dict(rough=.6, metal=.5), 'auge':dict(rough=.1, glow='#ff4a20', power=2.6)}
    H = 1.30; c.bone('wurzel',None,0,H,0); c.bone('brust','wurzel',0,H+.03,.40); c.bone('hals','brust',0,H+.16,.78); c.bone('hals2','hals',0,H+.36,1.00); c.bone('kopf','hals2',0,H+.48,1.16); c.bone('kiefer','kopf',0,H+.42,1.20)
    for i in range(5): c.bone('schwanz%d'%i,'wurzel' if i==0 else 'schwanz%d'%(i-1),0,H+.02-.05*i,-.34-.36*i)
    spine = [(-2.05,H-.24),(-1.6,H-.16),(-1.1,H-.06),(-.6,H+.0),(-.2,H+.04),(.2,H+.05),(.5,H+.06),(.78,H+.16),(1.0,H+.36),(1.14,H+.47)]; zz = np.array([p[0] for p in spine]); yy = np.array([p[1] for p in spine])
    own = lambda z: 'hals2' if z>1.0 else 'hals' if z>.76 else 'brust' if z>.38 else 'wurzel' if z>-.32 else 'schwanz%d'%min(4,int((-z-.32)/.36))
    z = -2.05; i = 0
    while z<1.12: # Wirbel
        y = np.interp(z,zz,yy); w = np.interp(z,[-2.05,-1.2,-.2,.6,1.1],[.018,.042,.066,.060,.046]); b = own(z); c.ball(b,(0,y,z),(w,w*1.05,w*.62),gi if i%7==3 else bo,.014); h = np.interp(z,[-2.05,-1,-.1,.5,1.1],[.02,.09,.20,.15,.07]); c.limb(b,(0,y+w*.5,z),(0,y+h,z-.05),w*.28,w*.20,bo,.012)
        for s in (-1,1): c.limb(b,(0,y,z),(s*w*2.1,y+.01,z-.03),w*.26,w*.14,ol,.010)
        z += w*1.5+.012; i += 1
    for i in range(10): # Rippen
        z = .62-i*.085; L = [.30,.40,.47,.50,.50,.47,.42,.35,.27,.20][i]; y = np.interp(z,zz,yy); b = 'brust' if z>.25 else 'wurzel'
        for s in (-1,1):
            if (s,i) in ((1,3),(-1,6)): continue
            a = (s*.05,y,z); m = (s*(.13+.14*L),y-L*.42,z-.02); e = (s*(.06+.08*L),y-L,z+.03); c.limb(b,a,m,.018,.015,bo,.012); c.limb(b,m,e,.015,.008,ol,.010)
    # Schädel
    c.limb('kopf',(0,H+.50,1.16),(0,H+.44,1.62),.085,.050,bo,.03); c.ball('kopf',(0,H+.52,1.20),(.115,.095,.12),bo,.03); c.ball('kopf',(0,H+.43,1.66),(.052,.052,.065),bo,.02); c.limb('kiefer',(0,H+.36,1.18),(0,H+.29,1.60),.050,.032,ol,.03)
    for s in (-1,1):
        c.carve('kopf',(s*.105,H+.535,1.235),(.055,.045,.050),'#100a06',.01); c.orb('kopf',(s*.070,H+.535,1.235),.016,'#ffb070'); c.carve('kopf',(s*.090,H+.48,1.385),(.050,.040,.062),'#100a06',.012); c.carve('kopf',(s*.045,H+.46,1.665),(.020,.018,.026),'#100a06',.006); c.carve('kiefer',(s*.060,H+.345,1.30),(.030,.026,.070),'#100a06',.01)
        c.limb('kopf',(s*.085,H+.60,1.24),(s*.075,H+.63,1.30),.022,.010,bo,.015)
        for i in range(11): z = 1.27+i*.038; w = .082-.0036*i; L = .050+.035*((i*5)%4==0)+.012*(i%2); c.cone('kopf',(s*w,H+.425-.003*i,z),(s*w*.96,H+.425-L,z-.018),.0125,0,'#e8d9ae' if i%3 else '#b09058',n=5); c.cone('kiefer',(s*(w-.022),H+.345-.005*i,z-.01),(s*(w-.018),H+.345+L*.7,z-.022),.0105,0,'#dccb9c',n=5)
        n = 'l' if s>0 else 'r'; c.bone('bein_'+n,'wurzel',s*.17,H-.02,.0); c.bone('knie_'+n,'bein_'+n,s*.20,.86,.26); c.bone('fuss_'+n,'knie_'+n,s*.20,.42,-.06); c.bone('zeh_'+n,'fuss_'+n,s*.20,.075,.10)
        c.limb('wurzel',(s*.05,H+.12,-.22),(s*.11,H+.10,.20),.045,.040,bo,.03); c.limb('wurzel',(s*.09,H-.05,.05),(s*.07,H-.34,.22),.030,.026,ol,.02); c.limb('wurzel',(s*.09,H-.05,-.05),(s*.06,H-.30,-.32),.026,.020,ol,.02)
        c.ball('bein_'+n,c.at('bein_'+n),.062,bo,.02); c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.046,.040,bo); c.ball('knie_'+n,c.at('knie_'+n),.056,gi if s>0 else bo,.02); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n),.034,.028,bo); c.limb('knie_'+n,c.at('knie_'+n)+V(s*.03,0,-.02),c.at('fuss_'+n)+V(s*.025,0,0),.013,.011,ol,.008); c.ball('fuss_'+n,c.at('fuss_'+n),.040,bo,.02); c.limb('fuss_'+n,c.at('fuss_'+n),c.at('zeh_'+n),.032,.030,ol)
        for i in (-1,0,1): a = c.at('zeh_'+n); m = a+V(i*.065,-.030,.11); e = m+V(i*.045,-.015,.10); c.limb('zeh_'+n,a,m,.024,.018,bo,.012); c.limb('zeh_'+n,m,e,.018,.014,ol,.010); c.cone('zeh_'+n,e,e+V(i*.02,-.022,.085),.016,0,'#3a2c1a',n=5)
        c.bone('arm_'+n,'brust',s*.15,H-.10,.62); c.bone('unter_'+n,'arm_'+n,s*.20,H-.30,.58); c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.024,.019,bo); c.limb('unter_'+n,c.at('unter_'+n),(s*.19,H-.38,.74),.018,.014,ol)
        for i in range(3): c.limb('unter_'+n,(s*.19,H-.38,.74),(s*(.17+.02*i),H-.45,.79+.015*i),.010,.008,bo,.008); c.cone('unter_'+n,(s*(.17+.02*i),H-.45,.79+.015*i),(s*(.17+.02*i),H-.53,.79),.010,0,'#3a2c1a',n=4)
    c.parts = [(q[0],q[1],q[2],q[3],q[4]*1.32,q[5]*1.32,*q[6:]) if q[0]=='limb' and q[1] not in ('kopf','kiefer') else q for q in c.parts]
    # Gestänge und Draht aus dem Museum, Fleischfetzen
    for a,e,b in [((0,H-.03,-.30),(0,H-.01,.38),'wurzel'),((0,H-.02,.38),(0,H+.10,.74),'brust'),((.05,H+.02,.1),(.20,.98,.2),'bein_l'),((-.05,H+.02,.1),(-.20,.98,.2),'bein_r'),((.08,H+.30,.9),(-.08,H+.10,.7),'hals')]: c.cone(b,a,e,.011,.011,ru,'eisen',n=5)
    for a,b in [((.0,H-.06,.15),'wurzel'),((0,H-.05,.5),'brust')]: c.cone(b,a,(a[0]+.02,a[1]-.34,a[2]-.05),.012,.009,ru,'eisen',n=5); c.cone(b,(a[0]+.02,a[1]-.34,a[2]-.05),(a[0]+.07,a[1]-.38,a[2]-.05),.013,.004,ru,'eisen',n=5)
    for i,(p,b) in enumerate([((.065,H+.40,1.36),'kopf'),((-.060,H+.39,1.48),'kopf'),((.03,H+.27,1.45),'kiefer'),((.20,H-.30,.35),'brust'),((-.19,H-.28,.20),'wurzel'),((-.10,H-.45,.40),'brust')]): c.limb(b,p,V(*p)+V(.01,-.10-.05*(i%3),-.01),.016,.004,fl,.015); c.limb(b,V(*p)+V(.01,0,.02),V(*p)+V(.02,-.07,.03),.009,.003,'#8c2a20',.01)
    def old(v, n, col): q = np.clip(c.n(v,8)*.9-.25,0,1)[:,None]*.6; k = np.clip(1-np.abs(v[:,2:3]-1.45)/.35,0,1)*np.clip(1-np.abs(v[:,1:2]-(H+.36))/.10,0,1); return (col*(1-q)+rgb('#3a2a16')*q)*(1-.75*k)+rgb(fl)*.75*k
    c.paint = old
    def tail(t, a): return {'schwanz%d'%i:(-2,a*S(t,1,-.10*i),0) for i in range(5)}
    def gait(t, A, B, lean): return ({**tail(t,9),'wurzel':(lean,4*S(t),3*S(t)),'brust':(2*S(t,2),-6*S(t),0),'hals':(-4+4*S(t,2),-3*S(t),0),'kopf':(4-4*S(t,2,.1),4*S(t),0),'kiefer':(10+8*abs(S(t)),0,0),'bein_l':(-A*S(t)-lean,0,0),'bein_r':(A*S(t)-lean,0,0),'knie_l':(B*P(C(t)),0,0),'knie_r':(B*P(-C(t)),0,0),'fuss_l':(-B*.9*P(C(t))+A*.5*S(t),0,0),'fuss_r':(-B*.9*P(-C(t))-A*.5*S(t),0,0),'zeh_l':(A*.5*S(t)+14*P(C(t)),0,0),'zeh_r':(-A*.5*S(t)+14*P(-C(t)),0,0),'arm_l':(10*S(t,2),0,0),'arm_r':(-10*S(t,2),0,0)},(0,.05*abs(S(t))-.03,0))
    c.clip('walk',1.5,lambda t:gait(t,22,34,0)); c.clip('run',.72,lambda t:gait(t,36,54,4))
    c.clip('idle',3.4,lambda t:({**tail(t,12),'hals':(4*S(t),12*S(t),0),'hals2':(0,10*S(t,1,.06),0),'kopf':(5*S(t,2),10*S(t,1,.1),9*S(t,1,.3)),'kiefer':(6+12*P(S(t,2)),0,0),'arm_l':(8*S(t,3),0,0),'arm_r':(8*S(t,3,.3),0,0)},(0,.012*S(t),0)))
    c.clip('attack',.85,lambda t:(lambda a,b:({**tail(t,10),'wurzel':(-8*a+14*b,0,0),'hals':(-30*a+24*b,0,0),'kopf':(-26*a+20*b,0,16*b),'kiefer':(56*a+4*b,0,0),'bein_l':(8*a-14*b,0,0),'bein_r':(8*a-14*b,0,0)},(0,.03*a-.08*b,-.10*a+.28*b)))(ease(t,0,.38)-ease(t,.42,.55),ease(t,.42,.55)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:(tail(t,4),(0,-.3,0))); c.clip('death',1.5,lambda t:({**tail(t,20*(1-t)),'wurzel':(0,0,78*ease(t,.15,.85)),'brust':(0,20*t,10*t),'hals':(30*ease(t,.3,1),30*t,0),'kopf':(20*t,-30*t,0),'kiefer':(40*ease(t,.5,1),0,0),'bein_l':(-34*t,0,20*t),'bein_r':(-16*t,0,0),'knie_l':(40*t,0,0)},(0,-(H-.24)*ease(t,.1,.9),0)),False)
    return c

def spines(c, b, at, r, n, L, seed, mat='knochen', low=-.2):
    q = np.random.default_rng(seed); k = 0
    while k<n:
        d = q.normal(size=3); d /= np.linalg.norm(d)
        if d[1]<low: continue
        p = V(*at)+d*V(*r)*.97; l = L*q.uniform(.5,1.3); c.cone(b,p,p+(d+V(0,.15,0))*l,.0042,0,'#e6d49a' if k%4 else '#8c1a14',mat,n=3); k += 1
def der_minenkaktus():
    """Wächst aus dem letzten Gärtner. Der Oberkörper steckt noch fest, aus Mund und Augen kommen die Triebe. Jeder davon ist geladen."""
    c = Creature('822', 163); c.uv = 2.0; c.tris = 14000; c.grid = .0140; c.rough_bump = .0020; gr, dg, pa, sk, rd = '#4f6a34', '#26381e', '#8a9a58', '#8a7360', '#b01c20'
    c.mats = {'haut':dict(rough=.6, grain=grain('haut', seed=29)), 'knochen':dict(rough=.45), 'bluete':dict(rough=.4, glow='#ff2818', power=.9)}
    c.bone('wurzel',None,0,.20,0); c.bone('rumpf','wurzel',0,.55,0); c.bone('kopf','rumpf',.02,1.02,.06)
    bulbs = [('wurzel',(0,.22,-.02),(.34,.26,.32)),('wurzel',(.34,.17,.14),(.19,.18,.19)),('wurzel',(-.33,.20,.10),(.21,.21,.20)),('wurzel',(-.14,.14,.36),(.15,.14,.15)),('wurzel',(.14,.13,-.36),(.17,.14,.16)),('rumpf',(-.24,.62,-.16),(.13,.20,.13)),('rumpf',(.27,.66,-.10),(.12,.24,.12)),('rumpf',(.36,.98,-.12),(.085,.13,.085)),('rumpf',(-.30,.93,-.20),(.09,.14,.09))]
    for b,p,r in bulbs: c.ball(b,p,r,gr if p[0]>=0 else dg,.03)
    # der Gärtner: Rumpf, Rippen, Arme verdreht
    c.ball('rumpf',(0,.66,.05),(.145,.20,.105),sk,.05); c.limb('rumpf',(-.16,.84,.03),(.17,.86,.03),.050,.050,sk,.04); c.limb('kopf',(0,.84,.03),(.02,1.02,.06),.045,.042,sk,.03); c.ball('kopf',(.025,1.11,.08),(.078,.108,.094),sk,.03); c.ball('kopf',(.025,1.035,.11),(.050,.045,.048),sk,.025); c.carve('rumpf',(.02,.64,.155),(.085,.13,.065),'#3a0c0a',.015)
    for s in (-1,1):
        for i in range(5): y = .76-i*.045; c.limb('rumpf',(s*.125,y,.07),(s*.02,y-.02,.158),.010,.006,'#c8b488',.006)
    for a,m,e,b in [((.20,.85,.03),(.40,.72,.20),(.46,.92,.36),'rumpf'),((-.20,.84,.03),(-.42,.70,.14),(-.36,.52,.38),'rumpf')]:
        c.limb(b,a,m,.044,.034,sk); c.limb(b,m,e,.034,.024,sk)
        for i in range(5): d = V(.05*(i-2)*.5,.06-.02*abs(i-2),.07); c.limb(b,e,V(*e)+d,.012,.006,sk,.008)
    c.carve('kopf',(.025,1.045,.150),(.040,.055,.048),'#200406',.008)
    for s in (-1,1): c.carve('kopf',(.025+s*.031,1.135,.155),(.022,.020,.028),'#200406',.008)
    for p,r in [((.025,1.055,.185),(.036,.050,.046)),((-.010,1.142,.178),(.021,.028,.026)),((.060,1.150,.182),(.024,.034,.028)),((.02,1.24,.05),(.055,.085,.055)),((.085,1.20,.02),(.035,.050,.035))]: c.ball('kopf',p,r,gr,.008); spines(c,'kopf',p,r,12,.030,int(p[1]*1000)%97,low=-.9)
    for i,(b,p,r) in enumerate(bulbs): spines(c,b,p,r,46 if i<1 else 26,.070,i+3)
    for b,p in [('rumpf',(.36,1.11,-.12)),('rumpf',(-.30,1.07,-.20)),('kopf',(.02,1.325,.05)),('wurzel',(-.34,.41,.10)),('wurzel',(.36,.35,.16))]:
        for i in range(7): a = TAU*i/7; c.cone(b,p,V(*p)+V(np.cos(a)*.055,.040,np.sin(a)*.055),.013,.004,rd,'bluete',n=4)
        c.orb(b,V(*p)+V(0,.014,0),.014,'#ffd040','bluete',n=6)
    def ribs(p, d):
        for b,q,r in bulbs:
            near = np.linalg.norm((p-V(*q))/V(*r),axis=1); a = np.arctan2(p[:,0]-q[0],p[:,2]-q[2]); d = d-np.where(near<1.35,.010*np.cos(a*11),0)
        return d
    c.shape = ribs; c.paint = lambda v,n,col: (lambda q: col*(1-q)+rgb('#5a1612')*q)(np.clip(c.n(v,9)-.5,0,1)[:,None]*.5)
    for k,L in (('idle',3.5),('walk',3.5),('run',2),('sit',3)): c.clip(k,L,lambda t:({'rumpf':(3*S(t),0,2*S(t,1,.2)),'kopf':(6*S(t,1,.3),8*S(t),14+5*S(t,2))},(0,.006*S(t),0)))
    c.clip('attack',.6,lambda t:({'rumpf':(22*S(t,.5),0,0),'kopf':(-20*S(t,.5),0,14)},(0,0,0)),False); c.clip('death',1.0,lambda t:({'rumpf':(50*ease(t,0,1),0,20*t),'kopf':(30*t,0,30*t)},(0,-.16*ease(t,0,1),0)),False)
    return c
def setzling():
    """Ableger der 822: kniehoch, kugelrund, tickt, wenn man zu schnell ist."""
    c = Creature('822k', 167); c.uv = 2.4; c.tris = 2600; c.grid = .0125; c.rough_bump = .0015; c.mats = {'haut':dict(rough=.6, grain=grain('haut', seed=29)), 'knochen':dict(rough=.45), 'bluete':dict(rough=.4, glow='#ff2818', power=1.6)}
    c.bone('wurzel',None,0,.02,0); B = [((0,.17,0),(.155,.175,.155)),((.15,.09,.06),(.085,.09,.085)),((-.12,.08,.10),(.075,.08,.075))]
    for i,(p,r) in enumerate(B): c.ball('wurzel',p,r,'#4f6a34' if i!=1 else '#26381e',.02); spines(c,'wurzel',p,r,34 if i==0 else 14,.055,i+31)
    def ribs(p, d): a = np.arctan2(p[:,0],p[:,2]); return d-.007*np.cos(a*11)*(np.linalg.norm(p[:,[0,2]],axis=1)<.20)
    c.shape = ribs
    for i in range(7): a = TAU*i/7; c.cone('wurzel',(0,.345,0),(np.cos(a)*.055,.385,np.sin(a)*.055),.013,.004,'#c01c20','bluete',n=4)
    for i in range(6): c.cone('wurzel',(.02+.012*i,.10-.002*i,.155-.006*i),(.02+.012*i,.085,.168-.006*i),.005,.002,'#e0d0a8',n=4) # Kieferstück
    for k in ('idle','walk','run','sit'): c.clip(k,1.6,lambda t:({'wurzel':(2*S(t),0,2*S(t,1,.25))},(0,0,0)))
    c.clip('attack',.4,lambda t:({'wurzel':(0,0,14*S(t,3))},(0,.03*t,0)),False); c.clip('death',.3,lambda t:({},(0,-.3*t,0)),False)
    return c

def die_erwachten():
    """Ein Häftling, drei Tage nach dem Tod. Der Kiefer hängt an einer Seite, die Augen sind Milch, der Bauch ist aufgegangen."""
    c = Creature('008', 173); c.uv = 2.0; c.tris = 13000; c.grid = .0110; c.rough_bump = .0014; sk, da, rw, bo, og, od = '#8d9176', '#565442', '#6e1814', '#cdbb92', '#b4581c', '#6a3212'
    c.mats = {'haut':dict(rough=.5, grain=grain('haut', seed=37), bump=.55), 'knochen':dict(rough=.45), 'auge':dict(rough=.08, glow='#dfe8c8', power=.55), 'haar':dict(rough=.9)}
    person(c,sk,da,1.0,.92)
    c.ball('kopf',(.0,1.67,.02),(.080,.112,.096),sk,.03); c.ball('kopf',(0,1.625,.055),(.052,.030,.046),sk,.02); c.limb('kopf',(0,1.69,.108),(0,1.665,.118),.008,.006,da,.008); c.carve('kopf',(0,1.658,.124),(.010,.012,.014),'#1a0606',.005)
    c.carve('kopf',(0,1.590,.090),(.044,.040,.055),'#2a0606',.008); c.carve('kopf',(-.066,1.615,.060),(.028,.038,.040),rw,.01)
    c.bone('kiefer','kopf',.045,1.605,.02); c.limb('kiefer',(.050,1.600,.03),(.022,1.535,.112),.012,.011,sk,.01); c.limb('kiefer',(-.030,1.545,.055),(.022,1.535,.112),.009,.011,bo,.008); c.limb('kiefer',(.0,1.555,.07),(-.012,1.470,.165),.014,.007,rw,.01)
    for i in range(9):
        x = -.034+i*.0085; zz = .100-22*x*x; c.cone('kopf',(x,1.608,zz),(x,1.590-.004*(i%3),zz+.003),.0046,.0025,'#c2b07a' if i%4 else '#5a4020',n=4)
        if i%3!=1: c.cone('kiefer',(x+.014,1.548-.003*i*.3,zz+.006),(x+.014,1.566,zz+.008),.0044,.0022,'#b8a470',n=4)
    for s in (-1,1): c.carve('kopf',(s*.032,1.693,.102),(.023,.019,.028),'#140808',.008); c.orb('kopf',(s*.031,1.692,.082),.0165,'#e8ecd8',n=10)
    # Wange, Brustkorb und Bauch offen
    c.carve('brust',(-.105,1.27,.085),(.075,.115,.060),rw,.015); c.carve('bauch',(.02,1.05,.085),(.085,.085,.060),'#3a0a08',.02)
    for i in range(5): y = 1.35-i*.040; c.limb('brust',(-.150,y,.030),(-.060,y-.012,.108),.0095,.008,bo,.006)
    r = np.random.default_rng(6); p = V(.02,1.04,.075)
    for k in range(9): e = p+V(r.uniform(-.05,.05),-.045 if k>2 else r.uniform(-.02,.02),r.uniform(-.004,.022)); c.limb('bauch' if k<5 else 'wurzel',p,e,.017,.016,'#8c3a34' if k%2 else '#a05a4c',.006); p = e
    # linker Unterarm bis auf den Knochen, rechte Schulter zerbissen
    c.carve('unter_l',(.262,1.00,.030),(.040,.085,.035),rw,.012); c.limb('unter_l',(.258,1.11,.0),(.268,.88,.030),.011,.010,bo,.006); c.limb('unter_l',(.274,1.10,-.006),(.280,.88,.018),.008,.008,bo,.006); c.carve('arm_r',(-.235,1.36,.035),(.040,.050,.040),rw,.012); c.carve('kopf',(.055,1.755,-.01),(.035,.032,.045),rw,.012)
    for s in (-1,1): # Reste der Häftlingshose
        n = 'l' if s>0 else 'r'; c.limb('bein_'+n,c.at('bein_'+n)+V(0,.02,0),c.at('knie_'+n),.094,.066,og,.02); c.limb('knie_'+n,c.at('knie_'+n),c.at('knie_'+n)*.45+c.at('fuss_'+n)*.55 if s>0 else c.at('fuss_'+n)+V(0,.06,0),.066,.058,od,.02)
    c.limb('wurzel',(-.10,.99,0),(.10,.99,0),.066,.066,og,.04); c.limb('brust',(.10,1.43,.0),(.155,1.16,.02),.060,.072,og,.02); c.limb('brust',(.13,1.44,-.03),(.05,1.10,-.075),.062,.070,od,.02)
    for i in range(7): x = -.09+i*.03; c.limb('bauch',(x,1.10,-.085),(x+.01,.96-.05*(i%3),-.100),.020,.006,od,.01)
    for i in range(15): a = r.uniform(2.0,4.3); q = V(np.sin(a)*.074,1.74+r.uniform(-.04,.03),np.cos(a)*.085+.01); c.cone('kopf',q,q+V(np.sin(a)*.03,-.11*r.uniform(.5,1.2),np.cos(a)*.03),.006,0,'#1a1410','haar',n=4)
    def rot_(v, n, col): q = np.clip(c.n(v,8)-.35,0,1)[:,None]*.65; k = np.clip(1.3-np.abs(c.n(v+9,19))*5,0,1)[:,None]*.35; d = np.clip((v[:,1:2]<1.60)*(v[:,2:3]>.03)*(np.abs(v[:,0:1])<.13)*(.9+.6*c.n(v*np.array([1,.2,1]),22)[:,None]),0,1)*np.clip((v[:,1:2]-1.15)/.4,0,1); col = col*(1-q)+rgb('#3c1a22')*q; col = col*(1-k)+rgb('#20302c')*k; return col*(1-d*.8)+rgb('#3e0806')*d*.8
    c.paint = rot_
    base = {'bauch':(16,0,9),'brust':(20,0,-12),'hals':(10,0,0),'kopf':(-24,0,28),'arm_l':(-34,0,6),'arm_r':(-16,0,-8),'hand_l':(-20,0,0)}
    c.clip('idle',3,lambda t:(mix(base,{'brust':(3*S(t),4*S(t),0),'kopf':(6*S(t,2),0,7*S(t,1,.2)),'kiefer':(8*S(t,2),0,6*S(t)),'arm_r':(6*S(t),0,0)}),(0,.005*S(t,2),0)))
    c.clip('walk',1.9,lambda t:(lambda q:(mix(mix(base,q[0]),{'bein_r':(10*S(t),0,-5),'knie_r':(-20*P(-C(t)),0,0),'arm_l':(-44,0,0),'arm_r':(-30,0,0),'unter_l':(-10,0,0),'wurzel':(0,0,6*S(t)),'kiefer':(10*S(t,2),0,0)}),q[1]))(stride(t,20,30,8,.03,8)))
    c.clip('run',.62,lambda t:(lambda q:(mix(mix(base,q[0]),{'arm_l':(-76,0,6),'arm_r':(-88,0,-6),'hand_l':(-20,0,0),'kopf':(-16,0,10*S(t,2)),'kiefer':(22+10*S(t,2),0,0)}),q[1]))(stride(t,40,64,26,.06,8)))
    c.clip('attack',.75,lambda t:(lambda a:(mix(base,{'arm_l':(-92*a,0,0),'arm_r':(-88*a,0,0),'unter_l':(-20*a,-18*a,0),'unter_r':(-20*a,18*a,0),'brust':(22*a,0,0),'hals':(16*a,0,0),'kopf':(-26*a+20*S(t,3)*a,0,0),'kiefer':(40*a*abs(S(t,2)),0,0)}),(0,0,.15*a)))(ease(t,0,.35)-ease(t,.7,1)),False)
    c.clip('sit',2,lambda t:(mix(base,{'bein_l':(-96,0,0),'bein_r':(-12,0,0),'knie_l':(96,0,0),'knie_r':(100,0,0),'bauch':(28,0,0),'brust':(24,0,0),'kopf':(20+10*S(t,3),0,0)}),(0,-.46,0))); c.clip('death',1.3,lambda t:fall(t,base),False)
    return c

def der_androide():
    """Ein Verkaufsmodell, dem jemand das Gesicht abgenommen hat. Darunter sieben Linsen. Die weiße Schale ist blutig, und nicht von innen."""
    c = Creature('1360', 181); c.uv = 2.0; c.tris = 12500; c.grid = .0110; c.rough_bump = .0004; wh, sh, bk, cy, bl = '#d9d8d2', '#a9a8a2', '#17181b', '#70e0ff', '#5c0c0a'
    c.mats = {'haut':dict(rough=.24, grain=grain('glatt', seed=41), bump=.5), 'knochen':dict(rough=.4), 'auge':dict(rough=.05, glow='#ff2a18', power=4.0), 'licht':dict(rough=.2, glow='#58d8ff', power=2.2), 'kabel':dict(rough=.45)}
    person(c,bk,bk,1.07,.74,hands=False); Y = 1.07
    # Schalen mit Fugen
    c.parts = [q for q in c.parts if q[1]!='bauch']; c.ball('brust',(0,1.455,.030),(.176,.130,.112),wh,.012); c.limb('brust',(-.13,1.52,.03),(.13,1.52,.03),.066,.066,wh,.02); c.carve('brust',(0,1.43,.155),(.004,.17,.06),bk,.003); c.carve('brust',(0,1.300,.06),(.20,.045,.16),bk,.008); c.ball('brust',(0,1.46,-.050),(.140,.125,.075),sh,.008)
    for s in (-1,1): c.carve('brust',(s*.105,1.375,.125),(.075,.0035,.06),bk,.003,(0,0,s*-24)); c.carve('brust',(s*.120,1.345,.115),(.070,.0035,.06),bk,.003,(0,0,s*-24))
    # Taille: nur Wirbelsäule und Schläuche
    for i in range(7): c.ball('bauch',(0,1.07+i*.040,-.02),(.040,.015,.036),sh if i%2 else bk,.004)
    c.limb('bauch',(0,1.03,-.02),(0,1.34,-.02),.022,.022,bk,.01)
    for i in range(7): a = TAU*i/7+.3; c.cone('bauch',(np.cos(a)*.060,1.05,np.sin(a)*.045),(np.cos(a+.5)*.070,1.33,np.sin(a+.5)*.050),.0085,.0085,['#8a1a14','#22262c','#3a3d42'][i%3],'kabel',n=5,bend=(0,0,0))
    c.limb('bauch',(.03,1.20,.05),(.045,1.02,.085),.010,.004,'#8a1a14',.006); c.ball('wurzel',(0,1.000,.0),(.142,.060,.098),wh,.008); c.carve('wurzel',(0,.99,.10),(.004,.08,.04),bk,.003)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; A, U, H = c.at('arm_'+n), c.at('unter_'+n), c.at('hand_'+n); c.ball('arm_'+n,A+V(s*.015,.01,0),(.058,.054,.058),wh,.010); c.limb('arm_'+n,A*.80+U*.20,A*.14+U*.86,.046,.036,wh,.006); c.ball('unter_'+n,U,.040,bk,.005); c.limb('unter_'+n,U*.80+H*.20,U*.10+H*.90,.041,.029,wh if s>0 else sh,.006)
        B, K, F = c.at('bein_'+n), c.at('knie_'+n), c.at('fuss_'+n); c.limb('bein_'+n,B*.82+K*.18,B*.12+K*.88,.070,.046,wh,.010); c.ball('knie_'+n,K+V(0,0,.022),(.044,.050,.040),sh,.005); c.limb('knie_'+n,K*.80+F*.20,K*.12+F*.88,.047,.030,wh,.008); c.limb('fuss_'+n,(s*.112,.048,-.04),(s*.120,.036,.15),.046,.034,sh,.006)
        # Hand, aus den Fingern fahren Klingen
        c.ball('hand_'+n,H+V(0,-.04,0),(.022,.046,.038),sh,.006)
        for i in range(4): a = H+V(0,-.078,-.029+i*.0195); b = a+V(-s*.006,-.055,.005); c.limb('hand_'+n,a,b,.0105,.0095,wh if i%2 else bk,.004); c.cone('hand_'+n,b,b+V(-s*.016,-.14-.02*(i in (1,2)),.010),.0085,0,'#c8ccd0','kabel',n=4)
        c.limb('hand_'+n,H+V(0,-.03,.025),H+V(-s*.012,-.09,.064),.011,.008,wh,.006)
        for i in range(3): c.cone('hals',(s*(.018+.012*i),1.52,-.01+.02*i),(s*(.016+.010*i),1.72,.0+.018*i),.0065,.0065,['#8a1a14','#22262c','#caa23a'][i],'kabel',n=5)
    # Kopf: glatte Haube, das Gesicht ist weg
    c.ball('kopf',(0,1.80,.01),(.086,.118,.104),wh,.01); c.carve('kopf',(0,1.785,.105),(.066,.100,.050),bk,.006); c.ball('kopf',(0,1.785,.050),(.056,.088,.040),bk,.006); c.limb('kopf',(-.045,1.695,.045),(.045,1.695,.045),.026,.026,bk,.01)
    for i,(x,y,r) in enumerate([(0,1.800,.021),(.030,1.826,.012),(-.030,1.826,.012),(.030,1.772,.010),(-.030,1.772,.010),(0,1.845,.008),(0,1.755,.008)]): c.cone('kopf',(x,y,.078),(x,y,.098),r*1.35,r*1.25,'#3a3d42','kabel',n=10); c.orb('kopf',(x,y,.096),(r,r,r*.55),'#ff5038',n=8)
    c.bone('kiefer','kopf',0,1.715,.03)
    for s in (-1,1): c.cone('kiefer',(s*.046,1.715,.04),(s*.012,1.678,.108),.007,.006,'#8a8d92','kabel',n=5); c.cone('kopf',(s*.05,1.72,.05),(s*.030,1.745,.095),.005,.005,'#8a8d92','kabel',n=5)
    for i in range(10): x = -.030+i*.0067; z = .100-20*x*x; c.cone('kopf',(x,1.728,z),(x,1.710,z+.002),.0036,.003,'#e8e4d4',n=4); c.cone('kiefer',(x,1.684,z),(x,1.702,z+.002),.0036,.003,'#e8e4d4',n=4)
    # das abgenommene Gesicht hängt noch an einem Kabel
    c.bone('maske','kopf',.088,1.72,.05); c.cone('maske',(.080,1.73,.05),(.120,1.58,.085),.005,.005,'#8a1a14','kabel',n=5); c.ball('maske',(.125,1.510,.092),(.052,.078,.014),wh,.006,(6,-20,8))
    for s in (-1,1): c.carve('maske',(.125+s*.020,1.528,.104),(.012,.007,.020),bk,.004)
    c.carve('maske',(.125,1.478,.104),(.022,.006,.020),bk,.004)
    c.orb('brust',(0,1.455,.146),(.020,.020,.008),'#c0f4ff','licht',n=10)
    def grime(v, n, col):
        q = np.clip(c.n(v*np.array([1,.25,1]),16)*.9-.35,0,1)[:,None]*np.clip(1.3-np.abs(v[:,1:2]-1.05)/.55,0,1); arm = (np.abs(v[:,0:1])>.20)*np.clip((1.25-v[:,1:2])/.3,0,1)*np.clip(.55+.8*c.n(v,18)[:,None],0,1); q = np.clip(q*.8+arm,0,.92); line = (np.abs(c.n(v+4,5))<.018)[:,None]; return (col*(1-q)+rgb(bl)*q)*np.where(line,.35,1)
    c.paint = grime
    snap = lambda t, n: (np.floor(t*n)+ease(t*n%1,0,.22))/n
    c.clip('idle',4,lambda t:({'kopf':(10,26*S(snap(t,6)),14*S(snap(t,4))),'brust':(0,-8*S(snap(t,6)),0),'arm_l':(-4,0,6),'arm_r':(-4,0,-6),'unter_l':(-10,0,0),'unter_r':(-10,0,0),'maske':(8*S(t,2),0,6*S(t)),'kiefer':(4*P(S(t,5)),0,0)},(0,0,0)))
    c.clip('walk',1.1,lambda t:(lambda q:(mix(q[0],{'maske':(12*S(t,2),0,8*S(t))}),q[1]))(stride(t,26,36,3,.02,22))); c.clip('run',.52,lambda t:(lambda q:(mix(q[0],{'arm_l':(26,0,16),'arm_r':(26,0,-16),'unter_l':(-8,0,0),'unter_r':(-8,0,0),'kopf':(-6,0,0),'kiefer':(20,0,0),'maske':(50,0,10*S(t))}),q[1]))(stride(t,48,78,30,.04,6)))
    c.clip('attack',.6,lambda t:(lambda a,b:({'arm_r':(-60*a-96*b,0,-30*a),'unter_r':(-90*a,0,0),'hand_r':(0,0,0),'arm_l':(-100*a,0,20*a),'unter_l':(-70*a,0,0),'brust':(6*b,-34*a+38*b,0),'kopf':(0,20*a-24*b,0),'kiefer':(26*b,0,0),'bein_l':(-18*b,0,0),'bein_r':(18*b,0,0)},(0,-.03*b,.20*b)))(ease(t,0,.3)-ease(t,.36,.46),ease(t,.36,.46)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:({},(0,-.4,0))); c.clip('death',1.4,lambda t:fall(t,{'kiefer':(30*t,0,0),'kopf':(0,0,18*S(t,9)*(1-t))},True,.86),False)
    return c

def die_brut():
    """Gerupft, blass und zu lang am Hals. Halb Mensch, halb Geflügel. Was es auswürgt, schlüpft."""
    c = Creature('3199', 191); c.uv = 1.9; c.tris = 13500; c.grid = .0135; c.rough_bump = .0035; c.bump_f = 75; sk, pi, da, be, rw = '#b08c7c', '#98503f', '#6e443c', '#8a6a3c', '#7a1a18'
    c.mats = {'haut':dict(rough=.42, grain=grain('haut', seed=43), bump=1.2), 'knochen':dict(rough=.4), 'auge':dict(rough=.05, glow='#ffd860', power=.9), 'feder':dict(rough=.95)}
    c.bone('wurzel',None,0,1.02,-.05); c.bone('brust','wurzel',0,1.26,.07); c.bone('hals','brust',0,1.46,.16); c.bone('hals2','hals',0,1.68,.14); c.bone('hals3','hals2',0,1.88,.20); c.bone('kopf','hals3',0,2.03,.30); c.bone('kiefer','kopf',0,2.00,.32)
    c.ball('wurzel',(0,1.00,.03),(.185,.190,.190),sk,.07); c.ball('wurzel',(0,.94,.10),(.150,.140,.130),pi,.06); c.ball('brust',(0,1.28,.06),(.165,.185,.130),sk,.07); c.limb('brust',(0,1.40,.14),(0,1.10,.235),.026,.036,sk,.03); c.cone('wurzel',(0,1.04,-.16),(0,.97,-.29),.040,.006,'#8c4a3e','feder',n=6)
    for a,e,r1,r2 in [('hals','hals2',.066,.052),('hals2','hals3',.052,.046),('hals3','kopf',.046,.044)]: c.limb(a,c.at(a),c.at(e),r1,r2,pi,.03)
    for i in range(12): h = i/11; p = V(0,1.46+.56*h,np.interp(h,[0,.4,.75,1],[.16,.14,.20,.30])); c.ball('hals' if h<.38 else 'hals2' if h<.75 else 'hals3',p+V(0,0,.030),(.040,.014,.030),sk,.012) # Knorpelringe
    c.ball('kopf',(0,2.065,.315),(.072,.088,.090),sk,.03); c.ball('kopf',(0,2.100,.27),(.060,.060,.075),sk,.03)
    # menschlicher Mund, hinten aufgerissen und nach vorn zu einem Schnabel verwachsen
    c.limb('kopf',(0,2.045,.37),(0,2.000,.50),.046,.014,be,.02); c.limb('kiefer',(0,1.985,.34),(0,1.965,.465),.034,.011,be,.015); c.carve('kopf',(0,2.000,.370),(.052,.020,.075),rw,.008)
    for s in (-1,1):
        for i in range(7): z = .330+i*.019; w = .043-.0040*i; c.cone('kopf',(s*w,2.018-.003*i,z),(s*w,1.998-.003*i,z+.003),.0052,.003,'#e4d6b0',n=4); c.cone('kiefer',(s*(w-.006),1.990-.003*i,z),(s*(w-.006),2.006-.003*i,z+.003),.0050,.003,'#d8c89c',n=4)
        c.carve('kopf',(s*.066,2.085,.345),(.022,.024,.026),'#160606',.008); c.orb('kopf',(s*.056,2.085,.345),.0215,'#f0e0a0',n=10); c.orb('kopf',(s*.074,2.086,.352),.0075,'#050202','knochen',n=6)
        n = 'l' if s>0 else 'r'
        # Arme wie Flügel angelegt, Menschenhände
        c.bone('arm_'+n,'brust',s*.165,1.38,.03); c.bone('unter_'+n,'arm_'+n,s*.265,1.12,-.15); c.bone('hand_'+n,'unter_'+n,s*.285,1.16,.13); c.limb('arm_'+n,c.at('arm_'+n),c.at('unter_'+n),.056,.036,sk,.03); c.limb('unter_'+n,c.at('unter_'+n),c.at('hand_'+n),.036,.022,pi,.02); c.ball('hand_'+n,c.at('hand_'+n)+V(0,-.01,.03),(.022,.030,.040),sk,.015)
        for i in range(4): a = c.at('hand_'+n)+V(s*(-.010+.006*i),-.032+.020*i,.060); b = a+V(0,-.024,.050); e = b+V(0,-.046,.018); c.limb('hand_'+n,a,b,.0105,.009,sk,.006); c.limb('hand_'+n,b,e,.009,.006,da,.006); c.cone('hand_'+n,e,e+V(0,-.034,-.002),.0065,0,'#3a2c20',n=4)
        c.limb('arm_'+n,(s*.18,1.34,.0),(s*.262,1.02,-.18),.016,.012,pi,.03)
        r = np.random.default_rng(12 if s>0 else 13)
        for i in range(13): h = i/12; a = c.at('unter_'+n)*(1-h)+c.at('hand_'+n)*h; L = r.uniform(.07,.19); q = a+V(s*.02,-.015,0); c.box('unter_'+n,q+V(s*.006,-L/2,-.03),(.004,L,.022),'#d8ccb4' if i%3 else '#6a5a48','feder',(18,0,s*-6),.25) if i%4 else c.cone('unter_'+n,q,q+V(0,-.03,-.01),.004,.002,'#8a7a60','feder',n=4)
        # Beine: Vogel, aber mit Haut
        c.bone('bein_'+n,'wurzel',s*.115,.95,.0); c.bone('knie_'+n,'bein_'+n,s*.150,.66,.17); c.bone('fuss_'+n,'knie_'+n,s*.150,.36,-.09); c.bone('zeh_'+n,'fuss_'+n,s*.150,.05,.03); c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.098,.050,sk,.05); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n),.052,.026,pi); c.limb('fuss_'+n,c.at('fuss_'+n),c.at('zeh_'+n),.024,.020,be)
        for i in (-1,0,1): a = c.at('zeh_'+n); e = a+V(i*.075,-.022,.135); c.limb('zeh_'+n,a,e,.018,.012,be,.012); c.cone('zeh_'+n,e,e+V(i*.02,-.014,.055),.012,0,'#2c2016',n=5)
        c.limb('zeh_'+n,c.at('zeh_'+n),c.at('zeh_'+n)+V(0,-.025,-.085),.014,.009,be,.01)
    r = np.random.default_rng(15)
    for i in range(40): # Federkiele, wo mal Federn waren
        a = r.uniform(1.6,4.7); y = r.uniform(.90,1.42); w = .185 if y<1.15 else .155; q = V(np.sin(a)*w*.95,y,np.cos(a)*w*.9+.03); d = V(np.sin(a),.3,np.cos(a)); c.cone('wurzel' if y<1.14 else 'brust',q,q+d*r.uniform(.015,.07),.0045,.0015,'#d8ccb4' if i%3 else '#6a5a48','feder',n=4)
    for i in range(6): c.cone('kopf',(0,2.135+.004*i,.33-.030*i),(.006*(-1)**i,2.185+.012*(i%3),.315-.034*i),.012,.003,'#a82420','knochen',n=5) # Kamm
    for i in range(4): c.ball('wurzel',((i%2-.5)*.13,.93+.07*(i//2),.185+.01*(i%2)),(.052,.062,.040),'#d8c4b0',.02) # Eier unter der Haut
    c.paint = lambda v,n,col: (lambda q,k: (col*(1-q)+rgb('#8c3a34')*q)*(1-k)+rgb('#3c3a58')*k)(np.clip(c.n(v,26)-.9,0,1)[:,None]*.8,np.clip(1-np.abs(c.n(v+7,7))*9,0,1)[:,None]*.45*(v[:,1:2]>.7))
    def neck(t,a,o=0): return {'hals':(a*S(t,1,o),0,0),'hals2':(-a*1.3*S(t,1,o+.08),0,0),'hals3':(a*S(t,1,o+.16),0,0)}
    def gait(t, A, B, lean): return (mix(neck(t*2%1,9),{'wurzel':(lean,5*S(t),5*S(t)),'brust':(0,-6*S(t),0),'hals':(-lean*.3,0,0),'kopf':(-lean*.6,8*S(t),0),'kiefer':(6,0,0),'bein_l':(-A*S(t)-lean,0,0),'bein_r':(A*S(t)-lean,0,0),'knie_l':(B*P(C(t)),0,0),'knie_r':(B*P(-C(t)),0,0),'fuss_l':(-B*P(C(t))+A*.5*S(t),0,0),'fuss_r':(-B*P(-C(t))-A*.5*S(t),0,0),'zeh_l':(A*.5*S(t),0,0),'zeh_r':(-A*.5*S(t),0,0)}),(0,.04*abs(S(t))-.02,0))
    jerk = lambda t, n: (np.floor(t*n)+ease(t*n%1,0,.25))/n
    c.clip('idle',3,lambda t:(mix(neck(jerk(t,6),8),{'kopf':(6*S(jerk(t,6)),34*S(jerk(t,6),2),16*S(jerk(t,6),1,.2)),'kiefer':(5+10*P(S(t,4)),0,0),'arm_l':(0,0,3*S(t,2)),'arm_r':(0,0,-3*S(t,2))}),(0,.006*S(t),0))); c.clip('walk',1.3,lambda t:gait(t,24,40,0))
    c.clip('run',.50,lambda t:(lambda q:(mix(q[0],{'arm_l':(40,0,46+12*S(t,2)),'arm_r':(40,0,-46-12*S(t,2)),'hals':(34,0,0),'hals2':(20,0,0),'kopf':(-52,0,0),'kiefer':(24,0,0)}),q[1]))(gait(t,40,64,8)))
    c.clip('attack',.6,lambda t:(lambda a,b:({'hals':(-30*a+44*b,0,0),'hals2':(-20*a+34*b,0,0),'hals3':(-10*a+10*b,0,0),'kopf':(20*a-70*b,0,0),'kiefer':(36*a+10*b,0,0),'arm_l':(0,0,60*(a+b)),'arm_r':(0,0,-60*(a+b)),'brust':(10*b,0,0)},(0,0,.10*b)))(ease(t,0,.35)-ease(t,.4,.5),ease(t,.4,.5)-ease(t,.75,1)),False)
    # Würgen
    c.clip('sit',1.2,lambda t:(mix(neck(t,16),{'bein_l':(-50,0,0),'bein_r':(-50,0,0),'knie_l':(76,0,0),'knie_r':(76,0,0),'fuss_l':(-40,0,0),'fuss_r':(-40,0,0),'brust':(26+10*S(t,2),0,0),'hals':(30,0,0),'kopf':(20,0,8*S(t,3)),'kiefer':(54,0,0)}),(0,-.24,0)))
    c.clip('death',1.2,lambda t:(mix(neck(t,20*(1-t)),{'wurzel':(0,0,84*ease(t,.1,.8)),'hals':(50*ease(t,.3,1),30*t,0),'kopf':(0,40*t,0),'kiefer':(40*t,0,0),'bein_l':(-40*t,0,10*t),'bein_r':(20*t,0,0)}),(0,-.84*ease(t,.1,.8),0)),False)
    return c
def das_ei():
    """Weich, milchig und warm. Drinnen dreht sich etwas um."""
    c = Creature('3199e', 193); c.uv = 2.6; c.tris = 3200; c.grid = .0115; c.rough_bump = .0016; c.mats = {'haut':dict(rough=.16, grain=grain('haut', seed=43), bump=.5), 'knochen':dict(rough=.3), 'auge':dict(rough=.05, glow='#ff7040', power=.9)}
    c.bone('wurzel',None,0,.02,0); c.bone('ei','wurzel',0,.24,0); c.ball('ei',(0,.235,0),(.165,.225,.165),'#d6c6b0',.02); c.ball('wurzel',(0,.018,.03),(.30,.020,.26),'#7a1418',.02)
    for i in range(6): a = TAU*i/6+.3; c.limb('wurzel',(np.cos(a)*.11,.06,np.sin(a)*.11),(np.cos(a)*.26,.014,np.sin(a)*.25),.020,.010,'#8c1c1c',.03)
    c.ball('ei',(.045,.26,.145),(.050,.064,.026),'#5a2c2a',.02); c.orb('ei',(.050,.285,.160),(.013,.011,.010),'#ffb070'); c.limb('ei',(-.03,.33,.135),(.02,.22,.166),.009,.006,'#5a2c2a',.008)
    for i in range(3): c.limb('ei',(.02,.22,.166),(-.02+.022*i,.175,.158),.006,.004,'#5a2c2a',.006)
    def veins(v, n, col): k = np.clip(1-np.abs(c.n(v,10))*6,0,1)[:,None]*.75*(v[:,1:2]>.05); return col*(1-k)+rgb('#7a1c1c')*k
    c.paint = veins
    for k in ('idle','walk','run','sit'): c.clip(k,2.2,lambda t:({'ei':(4*S(t,3)*P(S(t)),0,5*S(t,2)*P(S(t)))},(0,0,0)))
    c.clip('attack',.5,lambda t:({'ei':(0,0,18*S(t,3))},(0,0,0)),False); c.clip('death',.5,lambda t:({'ei':(70*t,0,20*t)},(0,-.10*t,0)),False)
    return c

def der_traummann():
    """Grauer Anzug, Krawatte, Hut. Berührt den Boden nicht. Vorn schläft er, und er lächelt dabei. Hinten ist er wach."""
    c = Creature('990', 199); c.uv = 2.2; c.tris = 13500; c.grid = .0115; c.rough_bump = .0009; su, sd, ti, sk, sh, bk = '#3c404a', '#15171c', '#7a1218', '#b8a898', '#c8c2b4', '#0a0908'; h = 1.16
    c.mats = {'haut':dict(rough=.8, grain=grain('tuch', seed=47), bump=.5), 'knochen':dict(rough=.3), 'auge':dict(rough=.04, glow='#f4f0e0', power=.7), 'stoff':dict(rough=.9)}
    person(c,su,sd,h,.92,hands=False)
    c.ball('brust',(0,1.50,0),(.178,.165,.118),su,.05); c.limb('wurzel',(0,1.30,0),(0,.98,0),.130,.165,su,.05); c.limb('brust',(-.205,1.655,0),(.205,1.655,0),.058,.058,su,.04)
    # Hemd, Revers, Krawatte, die nach oben schwebt
    c.ball('brust',(0,1.58,.070),(.050,.110,.058),sh,.01)
    for s in (-1,1): c.limb('brust',(s*.072,1.690,.072),(s*.022,1.42,.140),.034,.015,sd,.006,.45); c.limb('wurzel',(s*.016,1.42,.138),(s*.034,1.00,.170),.010,.012,sd,.006); c.limb('brust',(s*.09,1.50,.112),(s*.135,1.505,.098),.008,.008,sd,.004); c.limb('hals',(s*.020,1.715,.050),(s*.045,1.690,.062),.016,.011,sh,.008)
    p = V(0,1.655,.112); par = 'brust'
    for i in range(6): n = 'krawatte%d'%i; c.bone(n,par,*p); e = p+V(.012*np.sin(i*1.3),.050+.014*i,.052-.008*i); c.limb(n,p,e,.013+.0030*i,.016+.0030*i,ti,.008,.35); par, p = n, e
    for i in range(3): c.orb('wurzel',(0,1.36-.085*i,.126+.004*i),(.008,.008,.005),bk,'knochen',n=6)
    # Kopf: lang, Haut ohne Poren, Augen zu, Lächeln zu breit
    c.limb('hals',(0,1.66,0),(0,1.82,.015),.042,.040,sk,.02); c.ball('kopf',(0,1.93,.02),(.078,.128,.094),sk,.03); c.ball('kopf',(0,1.845,.045),(.052,.050,.052),sk,.03); c.limb('kopf',(0,1.945,.108),(0,1.895,.126),.008,.012,sk,.012)
    for s in (-1,1):
        c.carve('kopf',(s*.033,1.950,.120),(.024,.016,.020),'#8a7468',.012); c.limb('kopf',(s*.050,1.946,.098),(s*.016,1.940,.112),.0042,.0042,'#3a2420',.004)
        for i in range(5): x = s*(.018+.008*i); c.limb('kopf',(x,1.941,.110-.0022*i),(x*1.02,1.931,.114-.0022*i),.0020,.0014,bk,.003)
        c.limb('kopf',(s*.02,1.853,.104),(s*.066,1.890,.072),.0055,.0045,'#5a1c1a',.006); c.ball('kopf',(s*.080,1.925,.01),(.014,.030,.020),sk,.01)
    for i in range(18): x = -.060+i*.00706; y = 1.851+10.5*x*x; z = .109-7.4*x*x; c.cone('kopf',(x,y+.007,z),(x,y-.008,z+.001),.0040,.0032,'#ece4cc',n=4)
    # das zweite Gesicht, hinten: offen, wach, schreit
    c.carve('kopf',(0,1.875,-.078),(.034,.058,.040),'#160404',.008)
    for s in (-1,1): c.carve('kopf',(s*.034,1.965,-.070),(.024,.026,.026),'#160404',.008); c.orb('kopf',(s*.033,1.965,-.056),.0200,'#f4f0e4',n=10); c.orb('kopf',(s*.033,1.965,-.072),.0062,'#050303','knochen',n=6)
    for i in range(7): x = -.022+i*.0073; c.cone('kopf',(x,1.925,-.082),(x,1.908,-.090),.0040,.0025,'#d8ccaa',n=4); c.cone('kopf',(x,1.826,-.078),(x,1.843,-.086),.0040,.0025,'#d8ccaa',n=4)
    # Hut
    c.ball('kopf',(0,2.020,.01),(.140,.012,.165),sd,.008,(-4,0,0)); c.limb('kopf',(0,2.025,.005),(0,2.105,-.005),.086,.078,sd,.01); c.carve('kopf',(0,2.185,.0),(.020,.022,.075),sd,.03); c.limb('kopf',(0,2.040,.005),(0,2.046,.005),.090,.090,ti,.004)
    for s in (-1,1):
        n = 'l' if s>0 else 'r'; H = c.at('hand_'+n); c.limb('unter_'+n,H+V(0,.05,0),H+V(0,.015,0),.038,.040,su,.01); c.limb('unter_'+n,H+V(0,.02,0),H+V(0,-.004,0),.030,.030,sh,.006); hand(c,n,s,sk,'#9c8878',2.3)
        c.limb('bein_'+n,c.at('bein_'+n),c.at('knie_'+n),.088,.070,su,.03); c.limb('knie_'+n,c.at('knie_'+n),c.at('fuss_'+n)+V(0,.02,0),.070,.062,su,.02); c.limb('fuss_'+n,(s*.112,.070,-.04),(s*.122,.045,.17),.046,.036,bk,.01)
    c.paint = lambda v,n,col: col*np.where((np.abs(v[:,0:1]*38%1-.5)<.06)&(v[:,1:2]<1.66)&(col.max(1,keepdims=True)<.09),1.9,1)
    drift = lambda t: {'krawatte%d'%i:(8*S(t,1,-.1*i),0,12*S(t,1,-.13*i)) for i in range(6)}
    hang = {'fuss_l':(46,0,0),'fuss_r':(52,0,0),'knie_l':(12,0,0),'knie_r':(20,0,0),'bein_l':(-4,0,2),'bein_r':(2,0,-2),'arm_l':(0,0,5),'arm_r':(0,0,-5),'kopf':(6,0,9)}; U = .20
    c.clip('idle',5,lambda t:(mix(mix(hang,drift(t)),{'kopf':(2*S(t),0,5*S(t,1,.2)),'arm_l':(3*S(t),0,2*S(t)),'arm_r':(-3*S(t),0,-2*S(t))}),(0,U+.035*S(t),0)))
    for k,L,a in (('walk',3,8),('run',1.6,20)): c.clip(k,L,lambda t,a=a:(mix(mix(hang,drift(t)),{'wurzel':(a,0,2*S(t)),'kopf':(-a,0,3*S(t)),'bein_l':(a*.6,0,0),'bein_r':(a*.9,0,0)}),(0,U+.03*S(t),0)))
    # dreht den Kopf ganz herum, bis das wache Gesicht vorn ist
    c.clip('attack',1.1,lambda t:(lambda a:(mix(mix(hang,drift(t)),{'kopf':(0,179*a,-9*a),'hals':(8*a,0,0),'arm_l':(-88*a,0,14*a),'arm_r':(-88*a,0,-14*a),'hand_l':(-30*a,0,0),'hand_r':(-30*a,0,0)}),(0,U,.18*a)))(ease(t,0,.35)-ease(t,.8,1)),False)
    c.clip('sit',3,lambda t:(mix(hang,drift(t)),(0,U,0))); c.clip('death',2.0,lambda t:(mix(mix(hang,drift(t)),{'wurzel':(-60*ease(t,0,1),0,0),'kopf':(0,179*ease(t,0,.5),0)}),(0,U+1.6*ease(t,0,1)**2,0)),False)
    return c

ALL = {'457':der_brennende,'009':das_rote_eis,'217':die_aufgezogenen,'066':das_knaeuel,'250':das_skelett,'822':der_minenkaktus,'822k':setzling,'008':die_erwachten,'1360':der_androide,'3199':die_brut,'3199e':das_ei,'990':der_traummann}
if __name__ == '__main__':
    for k in (sys.argv[1:] or ALL): ALL[k]().save(OUT+k+'.glb')
