"""Körper und Kleidung in den Maßen der Spielfigur (crew_model.gd), darüber liegen Platten und Ausrüstung (gear.py)."""
from sculpt import *
NECK = box((0,.430,0),(.116,.085,.122),.006)
TORSO = box((0,.230,0),(.440,.390,.255),.012)
HIPS = box((0,-.012,0),(.344,.190,.242),.010)
ARM = box((0,-.080,0),(.142,.222,.150),.010)
FORE = box((0,-.088,0),(.112,.196,.118),.008)
HAND = box((0,-.236,-.005),(.118,.104,.126),.010)
LEG = box((0,-.170,0),(.152,.352,.192),.010)
SHIN = box((0,-.145,0),(.132,.312,.164),.010)
TB = ((-.30,-.09,-.22),(.30,.54,.22)); HB = ((-.24,-.20,-.20),(.24,.14,.20)); AB = ((-.13,-.27,-.13),(.13,.12,.13)); FB = ((-.11,-.33,-.12),(.11,.07,.11)); LB = ((-.14,-.42,-.16),(.14,.12,.16)); SB = ((-.12,-.43,-.21),(.12,.10,.14))
def slab(p, slot, c, size, t=(0,0,0), r=.007, taper=1.0): return p.add(slot, box(c, size, r, t, taper), *TB)
def hand(part, slot): part.add(slot, HAND, *FB); [part.brick('tasche' if slot == 'gummi' else slot,(.0,-.2885,-.045+.030*i),(.108,.006,.004)) for i in range(4)] if slot == 'gummi' else None
def boot(part, slot='gummi', high=.16, sole='tasche', slim=0):
    slab(part, slot, (0,-.358,-.050),(.152,.112,.250),r=.011); slab(part, sole, (0,-.412,-.050),(.158,.024,.258),r=.004)
    if not slim: slab(part, slot, (0,-.412+.10+high/2,.0),(.150,high,.182),r=.009); [part.brick('tasche',(0,-.240-.030*i,-.0925-(.0 if i < 2 else .0)),(.075,.008,.006)) for i in range(3)]; slab(part,slot,(0,-.352,-.170),(.136,.060,.024),r=.006)

def field():
    """Einsatzuniform mit Handschuhen und Stiefeln; Schutzanzug dicker mit Manschetten"""
    slab(Part('torso_feld','torso').add('stoff', TORSO, *TB),'gummi',(0,.437,0),(.150,.070,.156))
    Part('huefte_feld','hips').add('stoff', HIPS, *HB); Part('arm_feld','arm').add('stoff', ARM, *AB)
    hand(Part('hand_feld','hand').add('stoff', FORE, *FB).add('gummi', box((0,-.176,0),(.124,.036,.130),.006), *FB),'gummi')
    slab(Part('bein_feld','leg').add('stoff', LEG, *LB),'stoff',(.080,-.210,.010),(.034,.125,.130)); slab(Part.made['bein_feld'],'tasche',(.084,-.160,.010),(.034,.030,.134),r=.005); boot(Part('schienbein_feld','shin').add('stoff', SHIN, *SB))
    g = .012; Part('torso_schutz','torso').add('stoff', grow(TORSO,g), *TB); Part('huefte_schutz','hips').add('stoff', grow(HIPS,g), *HB); slab(Part('arm_schutz','arm').add('stoff', grow(ARM,g), *AB),'tasche',(0,-.150,0),(.172,.016,.180),r=.005)
    hand(Part('hand_schutz','hand').add('stoff', grow(FORE,g), *FB).add('tasche', box((0,-.168,0),(.146,.050,.152),.008), *FB),'tasche'); slab(Part('bein_schutz','leg').add('stoff', grow(LEG,g-.004), *LB),'tasche',(0,-.240,0),(.174,.014,.214),r=.005); p = Part('schienbein_schutz','shin').add('stoff', grow(SHIN,g-.002), *SB); boot(p,'tasche',.17,'gummi')

def suit():
    def jacket(p, slot='stoff', shirt='weiss', tie='farbe'):
        p.add(slot, TORSO, *TB); slab(p,shirt,(0,.300,-.1275),(.118,.262,.010),r=.003); slab(p,shirt,(0,.446,0),(.156,.060,.160),r=.006); slab(p,'haut',(0,.478,0),(.116,.03,.122),r=.004)
        slab(p,tie,(0,.418,-.1355),(.046,.038,.020),r=.005); slab(p,tie,(0,.300,-.1355),(.042,.205,.010),r=.003); slab(p,tie,(0,.190,-.1355),(.030,.030,.010),(0,0,45),.003)
        for s in (-1,1):
            slab(p,slot,(s*.068,.305,-.134),(.052,.275,.018),(0,0,-s*13),.005); slab(p,slot,(s*.098,.384,-.136),(.064,.040,.020),(0,0,s*24),.005); slab(p,slot,(s*.205,.405,0),(.060,.046,.262),r=.010); p.brick('kante',(s*.130,.098,-.1285),(.094,.014,.008))
        slab(p,'weiss',(.128,.330,-.130),(.050,.016,.008),r=.002); [p.rod('gummi',(.012,y,-.126),(.012,y,-.133),.010,.009,6) for y in (.150,.092)]; return p
    jacket(Part('torso_anzug','torso')).mark((-.098,.384),.034,-1)
    slab(Part('huefte_anzug','hips').add('stoff', box((0,.000,0),(.366,.168,.266),.010), *HB),'gummi',(0,-.098,0),(.336,.030,.236),r=.004)
    Part('arm_anzug','arm').mark((-.045,0),.085,0).add('stoff', ARM, *AB); hand(Part('hand_anzug','hand').add('stoff', grow(FORE,.003), *FB).add('weiss', box((0,-.186,0),(.114,.016,.122),.003), *FB),'haut')
    slab(Part('bein_anzug','leg').add('stoff', LEG, *LB),'stoff',(0,-.18,-.096),(.008,.30,.006),r=.002); boot(Part('schienbein_anzug','shin').add('stoff', box((0,-.158,0),(.140,.330,.174),.008), *SB),'gummi',.07,'gummi',1)
    # Mantel: Stehkragen, Schulterklappen, Gürtel, lange Schöße
    p = jacket(Part('torso_mantel','torso')).mark((-.140,.335),.066,-1).mark((0,.270),.20,1)
    for s in (-1,1): slab(p,'stoff',(s*.162,.215,-.010),(.140,.430,.290),r=.012); slab(p,'kante',(s*.190,.446,0),(.100,.018,.090),(0,0,-s*6),.005); slab(p,'stoff',(s*.088,.470,.0),(.022,.090,.170),(0,0,-s*6),.006)
    slab(p,'stoff',(0,.215,.132),(.452,.430,.022),r=.008); slab(p,'stoff',(0,.478,.086),(.190,.104,.022),(-8,0,0),.006); slab(p,'tasche',(0,.052,0),(.476,.046,.314),r=.006); slab(p,'metall',(0,.052,-.160),(.056,.044,.012),r=.004)
    Part('huefte_mantel','hips').add('stoff', box((0,-.005,0),(.390,.190,.290),.012), *HB)
    Part('bein_mantel','leg').add('stoff', box((.010,-.175,0),(.196,.380,.262),.010,(0,0,0),.92), *LB); b = Part('schienbein_mantel','shin').add('stoff', box((.012,-.095,.0),(.208,.250,.282),.010,(0,0,0),.95), *SB).add('tasche', SHIN, *SB); slab(b,'kante',(.012,-.212,0),(.216,.016,.290),r=.004); boot(b,'gummi',.14)
    # Laborkittel
    p = Part('torso_kittel','torso').mark((-.140,.370),.056,-1).mark((0,.290),.17,1); p.add('farbe', TORSO, *TB); slab(p,'weiss',(0,.446,0),(.156,.060,.160),r=.006); slab(p,'haut',(0,.478,0),(.116,.03,.122),r=.004); slab(p,'tasche',(0,.300,-.131),(.040,.23,.012),r=.003)
    for s in (-1,1): slab(p,'stoff',(s*.146,.215,-.004),(.160,.426,.284),r=.010); slab(p,'stoff',(s*.085,.350,-.150),(.050,.165,.014),(0,0,-s*16),.005); slab(p,'stoff',(s*.150,.110,-.150),(.090,.080,.012),r=.004)
    slab(p,'stoff',(0,.215,.130),(.440,.426,.026),r=.008); p.brick('weiss',(-.145,.262,-.150),(.052,.070,.006)).brick('farbe',(-.145,.286,-.153),(.052,.016,.006)); [p.rod(['farbe','gummi','metall'][i],(.120+.020*i,.290,-.150),(.120+.020*i,.345,-.150),.006,.006,6) for i in range(3)]
    slab(Part('huefte_kittel','hips').add('tasche', HIPS, *HB),'stoff',(0,-.01,.070),(.378,.196,.150),r=.008); [slab(Part.made['huefte_kittel'],'stoff',(s*.128,-.01,-.03),(.122,.196,.246),r=.008) for s in (-1,1)]
    p = Part('bein_kittel','leg').add('tasche', LEG, *LB); slab(p,'stoff',(.028,-.135,.006),(.140,.280,.244),r=.008); boot(Part('schienbein_kittel','shin').add('tasche', box((0,-.158,0),(.140,.330,.174),.008), *SB),'gummi',.07,'gummi',1)

def robe():
    """Robe: nach unten weiter, Falten als Leisten, Schulterkragen, Saum"""
    p = Part('torso_robe','torso').mark((0,.235),.100,-1).mark((0,.245),.21,1).add('stoff', grow(TORSO,.008), *TB); slab(p,'stoff',(0,.392,0),(.520,.100,.320),r=.014); slab(p,'kante',(0,.340,0),(.528,.016,.328),r=.004); slab(p,'stoff',(0,.462,0),(.220,.070,.226),r=.010); slab(p,'kante',(0,.160,-.138),(.100,.340,.012),r=.004); slab(p,'tasche',(0,.040,0),(.470,.044,.286),r=.006); slab(p,'messing',(0,.040,-.146),(.060,.050,.012),r=.005)
    p = Part('huefte_robe','hips').add('stoff', box((0,-.015,0),(.392,.200,.292),.010), *HB); slab(p,'kante',(0,-.02,-.148),(.100,.19,.008),r=.003); Part('arm_robe','arm').add('stoff', grow(ARM,.010), *AB)
    p = Part('hand_robe','hand').add('stoff', box((0,-.088,.006),(.190,.200,.200),.010,(0,0,0),.84), *FB); slab(p,'kante',(0,-.178,.006),(.200,.024,.210),r=.005); hand(p,'haut')
    p = Part('bein_robe','leg').add('stoff', box((.012,-.170,0),(.212,.384,.290),.010,(0,0,0),.90), *LB); [slab(p,'stoff',(-.050+.060*i,-.17,z*.140),(.022,.36,.020),r=.005) for i in range(3) for z in (-1,1)]
    p = Part('schienbein_robe','shin').add('stoff', box((.020,-.155,0),(.246,.350,.330),.010,(0,0,0),.92), *SB); [slab(p,'stoff',(-.050+.070*i,-.16,z*.158),(.024,.33,.022),r=.005) for i in range(3) for z in (-1,1)]; slab(p,'kante',(.020,-.318,0),(.258,.026,.342),r=.005); boot(p,'leder',.10,'gummi',1)

def cyber():
    """Samsara: schwarzes Muskelgeflecht, kantige Platten, Lichtfugen. Android: Schalen mit offener Taille."""
    p = Part('torso_cyber','torso').mark((-.115,.345),.070,-1).mark((0,.300),.18,1); slab(p,'gummi',(0,.120,0),(.330,.20,.215),r=.010); slab(p,'gummi',(0,.300,0),(.420,.22,.240),r=.012); slab(p,'gummi',(0,.437,0),(.130,.075,.135))
    for s in (-1,1):
        slab(p,'panzer',(s*.108,.322,-.118),(.200,.165,.060),(0,0,s*4),.011); slab(p,'kante',(s*.128,.232,-.114),(.150,.036,.050),(0,0,s*10),.007); slab(p,'panzer',(s*.196,.398,0),(.090,.060,.240),(0,0,-s*10),.010); slab(p,'panzer',(s*.108,.300,.118),(.190,.230,.050),(0,0,-s*4),.011)
        p.brick('licht',(s*.115,.262,-.147),(.150,.008,.006),(0,0,s*14)).brick('licht',(s*.170,.365,-.149),(.008,.070,.005),(0,0,s*25)).brick('licht',(s*.085,.300,.1445),(.009,.170,.005),(0,0,-s*12))
        for i in range(3): slab(p,'panzer',(s*.058,.176-.054*i,-.106),(.100,.046,.040),(0,0,s*7),.008); p.brick('licht',(s*.058,.149-.054*i,-.110),(.074,.006,.030),(0,0,s*7))
    p.lens((0,.318,-.156),(0,0,-1),.030,'licht','metall',.03,8); [slab(p,'metall',(0,.045+.052*i,.118),(.056,.038,.050),r=.008) for i in range(8)]; [p.brick('licht',(0,.045+.052*i,.1445),(.026,.012,.004)) for i in range(8)]
    p = Part('huefte_cyber','hips'); slab(p,'gummi',(0,-.015,0),(.300,.170,.205)); slab(p,'panzer',(0,-.02,-.110),(.110,.160,.040),r=.010); p.brick('licht',(0,.01,-.131),(.050,.008,.004)); [(slab(p,'panzer',(s*.160,-.005,0),(.050,.130,.180),(0,0,s*6),.010), p.brick('licht',(s*.187,-.005,0),(.004,.070,.010))) for s in (-1,1)]
    p = Part('arm_cyber','arm'); slab(p,'gummi',(0,-.085,0),(.112,.200,.122)); slab(p,'panzer',(.014,-.018,0),(.166,.110,.178),(0,0,-6),.014); slab(p,'kante',(.030,-.096,0),(.118,.050,.150),r=.008); p.brick('licht',(.0985,-.012,0),(.006,.012,.110),(0,0,-6)).rod('metall',(-.066,-.190,0),(.066,-.190,0),.044,.044,8)
    p = Part('hand_cyber','hand'); slab(p,'gummi',(0,-.09,0),(.092,.19,.098)); slab(p,'panzer',(.014,-.098,0),(.116,.140,.130),r=.012); hand(p,'gummi'); [p.brick('licht',(.0735,-.060-.036*i,0),(.004,.010,.080)) for i in range(3)]; p.brick('licht',(0,-.100,-.0665),(.010,.090,.004))
    p = Part('bein_cyber','leg'); slab(p,'gummi',(0,-.17,0),(.124,.34,.150)); slab(p,'panzer',(.004,-.140,-.066),(.140,.240,.060),r=.012); slab(p,'panzer',(.060,-.120,.01),(.042,.190,.160),r=.010); p.brick('licht',(.030,-.140,-.0975),(.010,.170,.004),(0,0,8)).brick('licht',(.0825,-.12,.01),(.004,.010,.10))
    p = Part('schienbein_cyber','shin'); slab(p,'gummi',(0,-.16,.004),(.100,.32,.120)); p.rod('metall',(-.072,0,0),(.072,0,0),.050,.050,8); slab(p,'panzer',(0,.004,-.070),(.106,.096,.050),r=.012); slab(p,'panzer',(0,-.185,-.055),(.124,.215,.070),r=.012); p.brick('licht',(0,-.185,-.092),(.012,.150,.004)).brick('licht',(0,.004,-.0965),(.040,.010,.004)); slab(p,'panzer',(0,-.368,-.050),(.146,.096,.246),r=.014); p.brick('licht',(0,-.330,-.1745),(.060,.010,.004))
    p = Part('torso_android','torso').mark((-.140,.330),.070,-1).mark((0,.300),.19,1); slab(p,'gummi',(0,.120,0),(.220,.20,.170)); [slab(p,'kante',(0,.070+.040*i,0),(.236,.016,.186),r=.004) for i in range(4)]; slab(p,'stoff',(0,.310,0),(.440,.220,.262),r=.018); slab(p,'kante',(0,.310,-.131),(.170,.120,.012),r=.004); p.brick('licht',(0,.208,0),(.444,.008,.266)); p.add('licht', ring((0,.310,-.139),.036,.006,(0,0,1)), *TB); slab(p,'gummi',(0,.437,0),(.110,.08,.115))
    p = Part('huefte_android','hips'); slab(p,'stoff',(0,-.012,0),(.344,.160,.240),r=.018); p.brick('licht',(0,.032,0),(.348,.008,.244))
    p = Part('arm_android','arm'); slab(p,'gummi',(0,-.10,0),(.080,.18,.086)); slab(p,'stoff',(0,-.030,0),(.160,.130,.168),r=.018); slab(p,'stoff',(0,-.136,0),(.116,.060,.122),r=.010); p.brick('licht',(0,-.101,0),(.120,.008,.126))
    p = Part('hand_android','hand'); slab(p,'gummi',(0,-.1,0),(.070,.2,.076)); slab(p,'stoff',(0,-.094,0),(.122,.140,.128),r=.014); p.brick('licht',(0,-.172,0),(.100,.008,.106)); hand(p,'kante')
    p = Part('bein_android','leg'); slab(p,'gummi',(0,-.17,0),(.090,.34,.100)); slab(p,'stoff',(0,-.142,0),(.156,.250,.190),r=.018); p.brick('licht',(0,-.282,0),(.120,.008,.140))
    p = Part('schienbein_android','shin'); slab(p,'gummi',(0,-.16,0),(.080,.36,.090)); slab(p,'kante',(0,0,-.010),(.112,.080,.130),r=.012); slab(p,'stoff',(0,-.185,0),(.134,.215,.160),r=.016); slab(p,'stoff',(0,-.368,-.048),(.150,.096,.246),r=.018)

def flesh():
    """Sarkisch: aufgequollene Fleischbrocken, Rippen außen, Knochenkrallen"""
    r = np.random.default_rng(3)
    def lumps(p, base, n, lo, hi, size=(.05,.10)):
        p.add('fleisch', base, *TB)
        for _ in range(n): c = r.uniform(lo, hi); slab(p,'fleisch',c,r.uniform(size[0],size[1],3),r.uniform(-35,35,3),.010)
        return p
    lumps(Part('arm_fleisch','arm'), grow(ARM,.006), 7, (-.05,-.18,-.07),(.075,.03,.07)); p = lumps(Part('hand_fleisch','hand'), grow(FORE,.006), 6, (-.05,-.19,-.05),(.05,-.02,.05)); slab(p,'fleisch',(0,-.240,0),(.140,.110,.145),r=.012)
    for i in range(4): z = -.058+.039*i; slab(p,'fleisch',(.02,-.315,z),(.034,.070,.030)); p.rod('knochen',(.012,-.345,z),(-.020,-.440,z-.014),.014,.001,4)
    p = Part('brust_fleisch','torso'); lumps(p, box((0,.215,-.130),(.290,.330,.050),.012), 9, (-.13,.08,-.155),(.13,.37,-.140), (.05,.09))
    for s in (-1,1):
        for i in range(5): y = .345-.056*i; slab(p,'knochen',(s*.120,y+.006,-.170),(.080,.020,.022),(0,s*26,s*12),.005); slab(p,'knochen',(s*.052,y-.012,-.190),(.080,.018,.020),(0,0,s*14),.005)
    slab(p,'licht',(0,.240,-.172),(.050,.062,.022),(0,0,45),.006); slab(p,'knochen',(0,.235,-.190),(.018,.30,.018),r=.004)
    p = Part('ruecken_fleisch','torso')
    for i, (x, y, l) in enumerate(((-.12,.34,.36),(.11,.37,.42),(-.05,.22,.32),(.15,.20,.28))):
        q = [V(x,y,.12)]; [q.append(V(x*(1+1.5*a)+.03*np.sin(a*5+i), y+l*np.sin(a*1.9)*.75, .12+l*a*.62-.10*a*a)) for a in (.2,.4,.6,.8,1)]; p.add('fleisch', U(0, *[cap(q[k],q[k+1],.036-.0055*k,.036-.0055*(k+1)) for k in range(5)]), *TB); p.rod('knochen',q[-1],q[-1]+(q[-1]-q[-2])*1.1,.013,.001,4)
