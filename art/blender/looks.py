"""County Heat Co-Op - Aussehen zum Zusammenstellen (Blender 5.3): Frisuren, Bärte, Nasen, Narben, Tattoos, Schminke, Schmuck.

Jedes Stück heißt "<name>_<Gelenk>" und sitzt auf dem nackten Kopf aus crew_body.py. looks.gd setzt sie auf Spieler und
angeheuerte Leute. Vier Platzhalterfarben wie in gangs.py: Haut, Haare, zweite Haarfarbe (GANG) und deren dunkle Variante.

Run:  python art/blender/looks.py models/looks.glb art/blender/looks.blend   (pip install bpy)
"""
import sys, os, random
_here = os.path.dirname(os.path.abspath(__file__))
_source = open(os.path.join(_here, "merchants.py"), encoding="utf-8").read()
exec(compile(_source.split("# =================================================================== Schwarzmarkt")[0].replace('"/tmp/merchants', '"/tmp/looks'), "merchants.py", "exec"))

SKIN, HAIRC, TWO, DARK = "#010203", "#020304", "#030405", "#040506"
S, H, H2, HD = M("skin", SKIN), M("hair", HAIRC), M("hair", TWO), M("hair", DARK)
SCAR, INK, RED, PINK = M("skin", "#9c4a3f"), M("neutral", "#1d2733"), M("neutral", "#9c1f25"), M("neutral", "#c2557a")
SILVER, PEARL = M("metal", "#d3d8db"), M("gloss", "#f3efe6")
K, T = "Kopf", "Rumpf"
rnd = random.Random(7)
ALL = []


def piece(make):
    ALL.append(make)
    return make


def F(name):
    f = Figure(name)
    f.skin = S
    return f


def back(f, m=H, low=0.155, sides=True, side_low=0.175):
    f.box(K, (0.244, 0.272 - low, 0.040), (0, (0.272 + low) / 2, 0.106), m, 0.014)
    if sides:
        for x in (-1, 1):
            f.box(K, (0.018, 0.272 - side_low, 0.170), (x * 0.122, (0.272 + side_low) / 2, 0.025), m, 0.007)


def cap(f, m=H, high=0.052, y=0.262, w=0.246, d=0.246):
    f.box(K, (w, high, d), (0, y, 0.004), m, 0.020)


def locks(f, n, y, z, size, m, spread=0.110, tilt=0.0, jitter=0.12, lean=0.0):
    for i in range(n):
        u = (i + 0.5) / n
        x = -spread + 2 * spread * u
        f.box(K, (2 * spread / n * 1.22, size[1] * rnd.uniform(0.86, 1.12), size[2]), (x, y + rnd.uniform(-0.004, 0.006), z), m, 0.010,
              (tilt + rnd.uniform(-0.04, 0.04), 0, lean + rnd.uniform(-jitter, jitter)))


def tail(f, start, drop, steps, w, m, back_out=0.02, sway=0.0):
    x, y, z = start
    for i in range(steps):
        u = i / max(1, steps - 1)
        f.box(K, (w * (1.0 - 0.45 * u), drop / steps * 1.25, w * 0.75 * (1.0 - 0.35 * u)),
              (x + sway * math.sin(u * 3), y - drop * u, z + back_out * math.sin(u * math.pi)), m, 0.010, (0.12 * math.cos(u * 3), 0, sway * 2 * math.cos(u * 3)))


# ==================================================================== Frisuren
@piece
def haar_stoppel():
    f = F("haar_stoppel"); back(f, HD, 0.165); cap(f, HD, 0.024, 0.272, 0.240, 0.240)
    f.box(K, (0.238, 0.014, 0.010), (0, 0.262, -0.112), HD, 0.003)


@piece
def haar_undercut():
    f = F("haar_undercut"); back(f, HD, 0.170); cap(f, H, 0.034, 0.274, 0.224, 0.236)
    for i in range(6):
        f.box(K, (0.036, 0.050, 0.215), (-0.080 + i * 0.034, 0.304 + 0.006 * math.sin(i * 1.3), 0.010), H, 0.014, (0.06, 0, -0.30))
    f.box(K, (0.150, 0.042, 0.050), (0.045, 0.292, -0.108), H, 0.016, (0.2, 0, -0.22))


@piece
def haar_gelackt():
    f = F("haar_gelackt"); back(f, H, 0.150); cap(f)
    for i in range(8):
        f.box(K, (0.026, 0.022, 0.232), (-0.094 + i * 0.027, 0.290 - 0.0016 * (i - 3.5) ** 2, 0.006), H, 0.008, (-0.05, 0, 0))
        f.box(K, (0.026, 0.110, 0.018), (-0.094 + i * 0.027, 0.215, 0.130), H, 0.007, (-0.10, 0, 0))


@piece
def haar_tolle():
    f = F("haar_tolle"); back(f, H, 0.145); cap(f)
    for x in (-1, 1):
        f.box(K, (0.026, 0.052, 0.190), (x * 0.122, 0.246, 0.006), H, 0.010)
        f.box(K, (0.022, 0.060, 0.030), (x * 0.121, 0.180, -0.060), H, 0.006)
    f.box(K, (0.176, 0.070, 0.120), (0, 0.306, -0.090), H, 0.028, (0.20, 0, 0))
    f.box(K, (0.156, 0.052, 0.060), (0, 0.300, -0.150), H, 0.022, (0.45, 0, 0))
    f.box(K, (0.190, 0.040, 0.150), (0, 0.300, 0.036), H, 0.018, (-0.16, 0, 0))


@piece
def haar_iro():
    f = F("haar_iro"); back(f, HD, 0.185, True, 0.200)
    for i in range(9):
        z = -0.105 + i * 0.028
        h = 0.105 + 0.040 * math.sin(math.pi * i / 8)
        f.box(K, (0.030, h, 0.034), (0, 0.264 + h / 2, z), H if i % 2 else H2, 0.007, (-0.22 + i * 0.075, 0, 0))
    f.box(K, (0.028, 0.100, 0.030), (0, 0.215, 0.130), H, 0.007, (0.20, 0, 0))


@piece
def haar_stachel():
    f = F("haar_stachel"); back(f, H, 0.160); cap(f, H, 0.044)
    for i in range(5):
        for j in range(5):
            x, z = -0.092 + i * 0.046, -0.092 + j * 0.046
            f.cone(K, [(0.024, 0), (0.017, 0.040), (0.002, 0.078 + 0.02 * ((i + j) % 2))], (x, 0.272, z), H2 if (i * 2 + j) % 4 == 0 else H, 4)


@piece
def haar_afro():
    f = F("haar_afro"); back(f, H, 0.120)
    f.box(K, (0.340, 0.190, 0.330), (0, 0.312, 0.020), H, 0.070)
    f.box(K, (0.352, 0.120, 0.250), (0, 0.262, 0.050), H, 0.050)
    for i in range(34):
        a, b = rnd.uniform(0, math.tau), rnd.uniform(0.05, 1.2)
        d = (math.sin(a) * math.sin(b), math.cos(b), math.cos(a) * math.sin(b))
        if d[2] < -0.55 and d[1] < 0.55:
            continue
        f.box(K, (0.070, 0.060, 0.070), (d[0] * 0.150, 0.300 + d[1] * 0.095, 0.030 + d[2] * 0.140), H, 0.022, (a, 0, b))


@piece
def haar_dreads():
    f = F("haar_dreads"); back(f, H, 0.150); cap(f)
    for i in range(15):
        a = math.pi * (i / 14.0) - math.pi / 2
        x, z = math.sin(a) * 0.140, 0.030 + math.cos(a) * 0.100
        n = 5
        for j in range(n):
            f.box(K, (0.026, 0.058, 0.026), (x * (1 + 0.05 * j) + rnd.uniform(-0.003, 0.003), 0.240 - j * 0.052, z + 0.006 * j), H2 if j == n - 1 else H, 0.008, (rnd.uniform(-0.1, 0.1), 0, rnd.uniform(-0.1, 0.1)))
    for i in range(6):
        f.box(K, (0.034, 0.026, 0.230), (-0.090 + i * 0.036, 0.292, 0.010), H, 0.010, (0, 0, rnd.uniform(-0.1, 0.1)))


@piece
def haar_cornrows():
    f = F("haar_cornrows"); back(f, HD, 0.165)
    cap(f, HD, 0.018, 0.272, 0.238, 0.238)
    for i in range(7):
        x = -0.098 + i * 0.0327
        for j in range(8):
            f.box(K, (0.020, 0.018, 0.030), (x + 0.003 * (-1) ** j, 0.284, -0.096 + j * 0.029), H, 0.006, (0, 0.35 * (-1) ** j, 0))
        tail(f, (x, 0.250, 0.132), 0.150, 5, 0.022, H, 0.010)


@piece
def haar_knoten():
    f = F("haar_knoten"); back(f, HD, 0.175); cap(f, H, 0.040, 0.268)
    for i in range(7):
        f.box(K, (0.032, 0.022, 0.220), (-0.090 + i * 0.030, 0.288, 0.008), H, 0.008, (0.10, 0, 0))
    f.box(K, (0.086, 0.062, 0.076), (0, 0.312, 0.098), H, 0.024)
    f.box(K, (0.060, 0.018, 0.060), (0, 0.284, 0.094), INK, 0.004)


@piece
def haar_samurai():
    f = F("haar_samurai"); back(f, H, 0.150); cap(f, HD, 0.012, 0.274, 0.150, 0.180)
    for x in (-1, 1):
        f.box(K, (0.052, 0.040, 0.230), (x * 0.098, 0.272, 0.006), H, 0.014)
        f.box(K, (0.022, 0.090, 0.040), (x * 0.121, 0.195, -0.060), H, 0.006)
    f.box(K, (0.052, 0.046, 0.060), (0, 0.300, 0.110), H, 0.012)
    f.box(K, (0.034, 0.030, 0.150), (0, 0.322, 0.040), H, 0.010, (0.10, 0, 0))
    f.box(K, (0.044, 0.036, 0.016), (0, 0.318, 0.090), WHITE, 0.003)


@piece
def haar_scheitel():
    f = F("haar_scheitel"); back(f, H, 0.130, True, 0.140); cap(f)
    for x in (-1, 1):
        for i in range(3):
            f.box(K, (0.050, 0.105 - i * 0.010, 0.030), (x * (0.040 + i * 0.036), 0.238 - i * 0.012, -0.112 + i * 0.012), H, 0.012, (0.05, 0, x * (0.55 - i * 0.15)))
        f.box(K, (0.110, 0.030, 0.226), (x * 0.060, 0.290, 0.004), H, 0.012, (0, 0, -x * 0.10))


@piece
def haar_lang():
    f = F("haar_lang"); cap(f, H, 0.060)
    for i in range(9):
        f.box(K, (0.034, 0.400, 0.036), (-0.116 + i * 0.029, 0.072 + 0.006 * (i % 2), 0.118 + 0.006 * math.cos(i)), H2 if i in (2, 6) else H, 0.010)
    for x in (-1, 1):
        for i in range(3):
            f.box(K, (0.026, 0.330 - i * 0.02, 0.052), (x * 0.130, 0.110, 0.070 - i * 0.048), H, 0.010)
        f.box(K, (0.060, 0.070, 0.026), (x * 0.078, 0.242, -0.112), H, 0.010, (0, 0, x * 0.7))


@piece
def haar_wellen():
    f = F("haar_wellen"); cap(f, H, 0.064)
    for i in range(8):
        x = -0.118 + i * 0.0337
        for j in range(6):
            f.box(K, (0.046, 0.072, 0.050), (x * (1 + 0.04 * j) + 0.009 * math.sin(j * 1.7 + i), 0.232 - j * 0.058, 0.116 + 0.010 * math.sin(j * 1.9 + i)), H2 if j == 5 else H, 0.016, (0, 0, 0.35 * math.sin(j * 1.7 + i)))
    for x in (-1, 1):
        for j in range(5):
            f.box(K, (0.036, 0.070, 0.130), (x * (0.134 + 0.007 * math.sin(j * 1.8)), 0.228 - j * 0.058, 0.030), H2 if j == 4 else H, 0.015, (0, 0, x * 0.25 * math.sin(j * 1.8)))
        f.box(K, (0.078, 0.070, 0.030), (x * 0.070, 0.250, -0.110), H, 0.014, (0, 0, x * 0.6))


@piece
def haar_pferd():
    f = F("haar_pferd"); back(f, H, 0.150); cap(f)
    for i in range(7):
        f.box(K, (0.034, 0.020, 0.230), (-0.096 + i * 0.032, 0.288, 0.004), H, 0.008, (0.04, 0, 0))
    f.box(K, (0.056, 0.050, 0.040), (0, 0.268, 0.134), H2, 0.008)
    tail(f, (0, 0.240, 0.162), 0.330, 7, 0.078, H, 0.030, 0.010)


@piece
def haar_zoepfe():
    f = F("haar_zoepfe"); back(f, H, 0.150); cap(f, H, 0.058)
    f.box(K, (0.200, 0.046, 0.030), (0, 0.246, -0.110), H, 0.012)
    for x in (-1, 1):
        for j in range(7):
            f.box(K, (0.052 - j * 0.003, 0.050, 0.050), (x * (0.142 + 0.008 * (j % 2)), 0.150 - j * 0.044, 0.050 - 0.006 * j), H, 0.016, (0, 0, x * 0.5 * (-1) ** j))
        f.box(K, (0.040, 0.020, 0.040), (x * 0.146, -0.140, 0.010), H2, 0.004)
        f.box(K, (0.034, 0.046, 0.030), (x * 0.146, -0.172, 0.008), H, 0.010)


@piece
def haar_dutt():
    f = F("haar_dutt"); back(f, H, 0.150); cap(f)
    f.box(K, (0.120, 0.100, 0.096), (0, 0.330, 0.060), H, 0.036)
    for i in range(6):
        a = i * math.tau / 6
        f.box(K, (0.050, 0.030, 0.030), (math.sin(a) * 0.052, 0.334 + 0.036 * math.cos(a), 0.060 + 0.044 * (-1) ** i), H, 0.010, (0, 0, a))
    f.bar(K, (-0.105, 0.300, 0.050), (0.110, 0.366, 0.070), 0.010, 0.010, H2)
    for x in (-1, 1):
        f.box(K, (0.018, 0.140, 0.026), (x * 0.121, 0.190, -0.080), H, 0.006, (0, 0, x * 0.08))


@piece
def haar_bob():
    f = F("haar_bob"); cap(f, H, 0.064)
    f.box(K, (0.262, 0.190, 0.060), (0, 0.170, 0.104), H, 0.024)
    for x in (-1, 1):
        f.box(K, (0.034, 0.205, 0.190), (x * 0.130, 0.160, 0.010), H, 0.014)
        f.box(K, (0.034, 0.030, 0.196), (x * 0.130, 0.068, 0.008), H2, 0.010)
    locks(f, 7, 0.236, -0.114, (0, 0.056, 0.026), H, 0.108, 0, 0.03)


@piece
def haar_hime():
    f = F("haar_hime"); cap(f, H, 0.064)
    f.box(K, (0.262, 0.450, 0.050), (0, 0.055, 0.112), H, 0.016)
    for x in (-1, 1):
        f.box(K, (0.030, 0.440, 0.110), (x * 0.132, 0.060, 0.050), H, 0.010)
        f.box(K, (0.034, 0.170, 0.056), (x * 0.128, 0.170, -0.078), H, 0.006)
    f.box(K, (0.220, 0.060, 0.026), (0, 0.240, -0.115), H, 0.006)


@piece
def haar_vokuhila():
    f = F("haar_vokuhila"); back(f, H, 0.150); cap(f, H, 0.056)
    locks(f, 6, 0.288, 0.010, (0, 0.034, 0.220), H, 0.105, 0.05, 0.10)
    locks(f, 7, 0.246, -0.112, (0, 0.042, 0.028), H, 0.100, 0, 0.20)
    locks(f, 8, 0.065, 0.128, (0, 0.230, 0.034), H, 0.112, -0.10, 0.08)


@piece
def haar_wuschel():
    f = F("haar_wuschel"); back(f, H, 0.135); cap(f, H, 0.060)
    for i in range(40):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 1) ** 0.5
        x, z = math.sin(a) * r * 0.125, math.cos(a) * r * 0.125
        f.box(K, (0.050, 0.062, 0.030), (x, 0.296 - 0.040 * r * r, z), H2 if i % 9 == 0 else H, 0.010, (rnd.uniform(-0.8, 0.8), a, rnd.uniform(-0.9, 0.9)))
    locks(f, 6, 0.242, -0.112, (0, 0.056, 0.028), H, 0.100, 0, 0.40)


@piece
def haar_dauerwelle():
    # Punch Perm: kleine harte Locken, eckige Stirn
    f = F("haar_dauerwelle"); back(f, H, 0.150); cap(f, H, 0.056, 0.264, 0.250, 0.250)
    for i in range(8):
        for j in range(8):
            f.box(K, (0.026, 0.024, 0.026), (-0.108 + i * 0.031, 0.294, -0.106 + j * 0.031), H, 0.008, (0, 0.6 * ((i + j) % 2), 0))
    for i in range(8):
        for j in range(4):
            f.box(K, (0.026, 0.026, 0.018), (-0.108 + i * 0.031, 0.276 - j * 0.030, 0.130), H, 0.007)
        if i:
            f.box(K, (0.026, 0.026, 0.018), (-0.124 + i * 0.031, 0.262, -0.122), H, 0.007)


@piece
def haar_rasur():
    f = F("haar_rasur"); back(f, HD, 0.165); cap(f, H, 0.050)
    for i in range(6):
        f.box(K, (0.052, 0.200 - i * 0.014, 0.046), (0.126, 0.180 + i * 0.004, -0.088 + i * 0.036), H2 if i == 1 else H, 0.012, (0, 0, 0.06))
    for i in range(5):
        f.box(K, (0.050, 0.030, 0.224), (-0.050 + i * 0.040, 0.296 - i * 0.003, 0.004), H, 0.012, (0, 0, -0.22))
    f.box(K, (0.150, 0.050, 0.030), (0.044, 0.250, -0.112), H, 0.014, (0, 0, -0.35))
    for i in range(3):
        f.box(K, (0.004, 0.006, 0.120), (-0.132, 0.200 + i * 0.018, 0.020), S, 0)


@piece
def haar_kranz():
    f = F("haar_kranz"); f.box(K, (0.244, 0.076, 0.044), (0, 0.190, 0.106), H, 0.014)
    for x in (-1, 1):
        f.box(K, (0.022, 0.072, 0.150), (x * 0.123, 0.200, 0.030), H, 0.008)
    for i in range(4):
        f.bar(K, (-0.090 + i * 0.020, 0.276, 0.060 - i * 0.030), (0.095, 0.280, 0.040 - i * 0.030), 0.007, 0.004, H)


@piece
def haar_locken():
    f = F("haar_locken"); back(f, H, 0.120); cap(f, H, 0.060)
    for i in range(60):
        a, b = rnd.uniform(0, math.tau), rnd.uniform(0.05, 1.75)
        d = (math.sin(a) * math.sin(b), math.cos(b), math.cos(a) * math.sin(b))
        if d[2] < -0.45 and d[1] < 0.72:
            continue
        s = rnd.uniform(0.036, 0.054)
        f.box(K, (s, s, s), (d[0] * 0.140, 0.236 + d[1] * 0.086, 0.016 + d[2] * 0.130), H2 if i % 11 == 0 else H, s * 0.32, (a, b, a))


@piece
def haar_doppeldutt():
    f = F("haar_doppeldutt"); back(f, H, 0.150); cap(f, H, 0.058)
    f.box(K, (0.006, 0.010, 0.220), (0, 0.290, 0.0), S, 0)
    for x in (-1, 1):
        f.box(K, (0.090, 0.086, 0.086), (x * 0.094, 0.324, 0.036), H, 0.030)
        f.box(K, (0.070, 0.016, 0.070), (x * 0.090, 0.286, 0.034), H2, 0.004)
        tail(f, (x * 0.118, 0.215, -0.092), 0.160, 5, 0.026, H, 0.004)
    locks(f, 6, 0.244, -0.112, (0, 0.044, 0.026), H, 0.090, 0, 0.06)


@piece
def haar_emo():
    f = F("haar_emo"); back(f, H, 0.120, True, 0.120); cap(f, H, 0.060)
    for i in range(6):
        f.box(K, (0.050, 0.130 - i * 0.004, 0.024), (0.080 - i * 0.032, 0.222 + i * 0.010, -0.118 - 0.002 * i), H2 if i == 1 else H, 0.010, (0, 0, 0.55 - i * 0.04))
    locks(f, 7, 0.292, 0.030, (0, 0.036, 0.170), H, 0.110, -0.1, 0.18)
    locks(f, 7, 0.150, 0.126, (0, 0.110, 0.028), H, 0.110, 0.14, 0.16)


# ==================================================================== Bärte
def stache(f, m=H, w=0.052, drop=0.25):
    for x in (-1, 1):
        f.box(K, (w, 0.017, 0.016), (x * w * 0.5, 0.112, -0.120), m, 0.006, (0, 0, -x * drop))


@piece
def bart_stoppel():
    f = F("bart_stoppel")
    f.box(K, (0.186, 0.062, 0.006), (0, 0.055, -0.112), HD, 0.002)
    f.box(K, (0.074, 0.016, 0.006), (0, 0.108, -0.112), HD, 0.002)
    for x in (-1, 1):
        f.box(K, (0.006, 0.100, 0.150), (x * 0.1185, 0.085, -0.030), HD, 0.002)


@piece
def bart_schnurr():
    f = F("bart_schnurr"); stache(f)


@piece
def bart_zwirbel():
    f = F("bart_zwirbel"); stache(f)
    for x in (-1, 1):
        f.bar(K, (x * 0.050, 0.106, -0.120), (x * 0.082, 0.128, -0.118), 0.010, 0.010, H)
        f.box(K, (0.014, 0.014, 0.012), (x * 0.084, 0.134, -0.117), H, 0.003)


@piece
def bart_hufeisen():
    f = F("bart_hufeisen"); stache(f, H, 0.050, 0.1)
    for x in (-1, 1):
        f.box(K, (0.018, 0.084, 0.018), (x * 0.052, 0.070, -0.118), H, 0.006)


@piece
def bart_ziege():
    f = F("bart_ziege")
    f.box(K, (0.050, 0.046, 0.024), (0, 0.046, -0.114), H, 0.010)
    f.box(K, (0.034, 0.040, 0.022), (0, 0.010, -0.110), H, 0.010)
    f.box(K, (0.012, 0.014, 0.010), (0, 0.078, -0.117), H, 0.003)


@piece
def bart_kinn():
    f = F("bart_kinn"); stache(f)
    f.box(K, (0.076, 0.046, 0.024), (0, 0.048, -0.112), H, 0.010)
    for x in (-1, 1):
        f.box(K, (0.016, 0.060, 0.016), (x * 0.042, 0.082, -0.117), H, 0.005)


@piece
def bart_voll():
    f = F("bart_voll"); f.beard("full", H)


@piece
def bart_lang():
    f = F("bart_lang"); f.beard("long", H)


@piece
def bart_gabel():
    f = F("bart_gabel"); f.beard("forked", H)


@piece
def bart_wal():
    f = F("bart_wal"); f.beard("walrus", H)


@piece
def bart_kotelett():
    f = F("bart_kotelett")
    for x in (-1, 1):
        f.box(K, (0.026, 0.110, 0.066), (x * 0.121, 0.120, -0.050), H, 0.010)
        f.box(K, (0.044, 0.050, 0.030), (x * 0.092, 0.076, -0.104), H, 0.012)


@piece
def bart_zopf():
    f = F("bart_zopf"); f.beard("full", H)
    for j in range(5):
        f.box(K, (0.044 - j * 0.004, 0.038, 0.036), (0, 0.000 - j * 0.032, -0.104), H, 0.012, (0, 0, 0.35 * (-1) ** j))
    f.box(K, (0.034, 0.016, 0.034), (0, -0.158, -0.104), GOLD, 0.003)


# ==================================================================== Nasen (liegen über der eingebauten)
@piece
def nase_gross():
    f = F("nase_gross"); f.box(K, (0.050, 0.060, 0.052), (0, 0.140, -0.126), S, 0.014)


@piece
def nase_haken():
    f = F("nase_haken"); f.box(K, (0.036, 0.048, 0.040), (0, 0.156, -0.126), S, 0.007); f.box(K, (0.040, 0.026, 0.052), (0, 0.124, -0.132), S, 0.007)


@piece
def nase_boxer():
    f = F("nase_boxer"); f.box(K, (0.044, 0.030, 0.044), (0.004, 0.160, -0.122), S, 0.007, (0, 0, 0.25)); f.box(K, (0.060, 0.030, 0.044), (-0.003, 0.132, -0.124), S, 0.010)


@piece
def nase_spitz():
    f = F("nase_spitz"); f.side(K, [(-0.100, 0.176), (-0.100, 0.122), (-0.158, 0.126)], 0.034, 0, S, 0.004)


# ==================================================================== Narben und Haut
def cut(f, a, b, w=0.008, stitches=0, z=-0.1125, m=None):
    f.bar(K, (a[0], a[1], z), (b[0], b[1], z), w, 0.005, m or SCAR)
    for i in range(stitches):
        u = (i + 0.5) / stitches
        x, y = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = max(1e-4, math.hypot(dx, dy))
        f.bar(K, (x - dy / n * 0.013, y + dx / n * 0.013, z - 0.002), (x + dy / n * 0.013, y - dx / n * 0.013, z - 0.002), 0.004, 0.005, BLACK)


@piece
def narbe_auge():
    f = F("narbe_auge"); cut(f, (0.066, 0.232), (0.046, 0.206)); cut(f, (0.040, 0.160), (0.026, 0.112))


@piece
def narbe_wange():
    f = F("narbe_wange"); cut(f, (-0.100, 0.150), (-0.044, 0.098), 0.009, 4)


@piece
def narbe_kreuz():
    f = F("narbe_kreuz"); cut(f, (-0.096, 0.150), (-0.056, 0.104)); cut(f, (-0.056, 0.150), (-0.096, 0.104))


@piece
def narbe_stirn():
    f = F("narbe_stirn"); cut(f, (-0.070, 0.244), (0.030, 0.224), 0.009, 5)


@piece
def narbe_mund():
    f = F("narbe_mund")
    for x in (-1, 1):
        cut(f, (x * 0.034, 0.094), (x * 0.092, 0.126), 0.008, 3)


@piece
def narbe_brand():
    f = F("narbe_brand")
    for i in range(16):
        x, y = rnd.uniform(0.030, 0.104), rnd.uniform(0.060, 0.240)
        if abs(y - 0.180) < 0.022 and x < 0.080:
            continue
        f.box(K, (0.030, 0.026, 0.005), (x, y, -0.1115), SCAR if i % 3 else M("skin", "#7a3a33"), 0.002, (0, 0, i))
    for i in range(8):
        f.box(K, (0.005, 0.034, 0.034), (0.119, 0.080 + i * 0.022, rnd.uniform(-0.09, 0.02)), SCAR, 0.002)


@piece
def narbe_krallen():
    f = F("narbe_krallen")
    for i in range(3):
        cut(f, (0.104 - i * 0.026, 0.158 - i * 0.004), (0.080 - i * 0.026, 0.070), 0.007)


@piece
def pflaster():
    f = F("pflaster"); m = M("cotton", "#e2c49a")
    f.box(K, (0.058, 0.018, 0.006), (0, 0.156, -0.143), m, 0.004)
    f.box(K, (0.050, 0.017, 0.006), (-0.074, 0.120, -0.113), m, 0.004, (0, 0, 0.5))


# ==================================================================== Tattoos im Gesicht und am Hals
@piece
def tat_traenen():
    f = F("tat_traenen")
    for i in range(3):
        y = 0.156 - i * 0.022
        f.plate(K, [(0.066, y + 0.010), (0.071, y - 0.003), (0.066, y - 0.009), (0.061, y - 0.003)], 0.005, -0.112, INK)


@piece
def tat_stamm():
    f = F("tat_stamm")
    f.plate(K, [(-0.112, 0.246), (-0.060, 0.226), (-0.086, 0.210), (-0.050, 0.150), (-0.092, 0.170), (-0.080, 0.110), (-0.108, 0.140)], 0.005, -0.112, INK)
    f.plate(K, [(-0.106, 0.100), (-0.060, 0.072), (-0.090, 0.050)], 0.005, -0.112, INK)


@piece
def tat_streifen():
    f = F("tat_streifen")
    for x in (-1, 1):
        for i in range(2):
            f.box(K, (0.044, 0.011, 0.005), (x * 0.082, 0.146 - i * 0.020, -0.112), INK, 0.001)


@piece
def tat_maori():
    f = F("tat_maori")
    for x in (-1, 1):
        for i in range(4):
            f.bar(K, (x * (0.020 + i * 0.022), 0.244, -0.112), (x * (0.030 + i * 0.022), 0.212, -0.112), 0.006, 0.005, INK)
        for i in range(3):
            f.bar(K, (x * 0.104, 0.150 - i * 0.024, -0.112), (x * (0.060 - i * 0.006), 0.128 - i * 0.026, -0.112), 0.007, 0.005, INK)
        f.bar(K, (x * 0.018, 0.070, -0.112), (x * 0.030, 0.036, -0.112), 0.006, 0.005, INK)


@piece
def tat_drache():
    # Drache vom Hals über die Wange bis zur Schläfe
    f = F("tat_drache"); green = M("neutral", "#23584a")
    pts = [(0.060, 0.030), (0.098, 0.060), (0.074, 0.096), (0.104, 0.128), (0.086, 0.160)]
    for a, b in zip(pts, pts[1:]):
        f.bar(K, (a[0], a[1], -0.112), (b[0], b[1], -0.112), 0.017, 0.005, green)
        f.bar(K, (a[0], a[1], -0.1135), (b[0], b[1], -0.1135), 0.006, 0.005, INK)
    f.plate(K, [(0.070, 0.156), (0.106, 0.166), (0.098, 0.190), (0.080, 0.186), (0.064, 0.172)], 0.006, -0.113, green)
    f.box(K, (0.006, 0.006, 0.004), (0.088, 0.174, -0.117), RED, 0)
    for i in range(6):
        f.box(K, (0.005, 0.016, 0.024), (0.1195, 0.070 + i * 0.026, -0.070 + 0.018 * (i % 2)), green, 0.001, (0.5, 0, 0))


@piece
def tat_spinne():
    f = F("tat_spinne")
    for i in range(6):
        a = -0.2 + i * 0.36
        f.bar(K, (-0.112, 0.246, -0.112), (-0.112 + math.cos(-a) * 0.074, 0.246 + math.sin(-a) * 0.074, -0.112), 0.003, 0.004, INK)
    for r in (0.028, 0.050, 0.070):
        for i in range(5):
            a, b = -0.2 + i * 0.36, -0.2 + (i + 1) * 0.36
            f.bar(K, (-0.112 + math.cos(-a) * r, 0.246 + math.sin(-a) * r, -0.112), (-0.112 + math.cos(-b) * r, 0.246 + math.sin(-b) * r, -0.112), 0.003, 0.004, INK)


# ==================================================================== Schminke
@piece
def schminke_lidstrich():
    f = F("schminke_lidstrich")
    for x in (-1, 1):
        f.box(K, (0.052, 0.006, 0.004), (x * 0.052, 0.190, -0.117), BLACK, 0.001)
        f.bar(K, (x * 0.074, 0.188, -0.116), (x * 0.092, 0.202, -0.114), 0.006, 0.004, BLACK)
        for i in range(3):
            f.bar(K, (x * (0.060 + i * 0.007), 0.191, -0.117), (x * (0.066 + i * 0.009), 0.200, -0.119), 0.003, 0.003, BLACK)


def lips(name, color):
    def make():
        f = F(name); m = M("gloss", color)
        f.box(K, (0.062, 0.009, 0.006), (0, 0.097, -0.1155), m, 0.002)
        f.box(K, (0.050, 0.009, 0.006), (0, 0.084, -0.1155), m, 0.003)
    make.__name__ = name
    return piece(make)


lips("schminke_rot", "#b01828")
lips("schminke_schwarz", "#17151a")


@piece
def schminke_glamour():
    f = F("schminke_glamour"); m = M("gloss", "#b01e4a"); lid = M("neutral", TWO)
    f.box(K, (0.060, 0.009, 0.006), (0, 0.097, -0.1155), m, 0.002); f.box(K, (0.048, 0.009, 0.006), (0, 0.084, -0.1155), m, 0.003)
    for x in (-1, 1):
        f.box(K, (0.056, 0.016, 0.004), (x * 0.053, 0.196, -0.1125), lid, 0.004)
        f.bar(K, (x * 0.030, 0.190, -0.117), (x * 0.092, 0.200, -0.115), 0.005, 0.004, BLACK)
        f.box(K, (0.034, 0.016, 0.004), (x * 0.080, 0.132, -0.1118), PINK, 0.004)


@piece
def schminke_kriegsbemalung():
    f = F("schminke_kriegsbemalung")
    f.box(K, (0.236, 0.042, 0.004), (0, 0.178, -0.1112), M("neutral", TWO), 0.001)
    f.box(K, (0.016, 0.110, 0.004), (0, 0.070, -0.1165), M("neutral", TWO), 0.001)


@piece
def schminke_oni():
    f = F("schminke_oni"); red = M("neutral", "#b3202a")
    f.box(K, (0.228, 0.226, 0.004), (0, 0.156, -0.1108), M("neutral", "#efeae0"), 0.002)
    for x in (-1, 1):
        f.plate(K, [(x * 0.020, 0.214), (x * 0.100, 0.246), (x * 0.108, 0.206), (x * 0.070, 0.196)], 0.004, -0.1125, red)
        f.plate(K, [(x * 0.108, 0.150), (x * 0.054, 0.120), (x * 0.108, 0.100)], 0.004, -0.1125, red)
    f.box(K, (0.046, 0.016, 0.005), (0, 0.090, -0.1155), red, 0.003)


@piece
def schminke_totenkopf():
    f = F("schminke_totenkopf"); bone = M("neutral", "#e9e2cf")
    f.box(K, (0.228, 0.226, 0.004), (0, 0.156, -0.1108), bone, 0.002)
    for x in (-1, 1):
        f.box(K, (0.066, 0.056, 0.003), (x * 0.052, 0.180, -0.1122), BLACK, 0.010)
        f.plate(K, [(x * 0.110, 0.140), (x * 0.070, 0.120), (x * 0.110, 0.080)], 0.003, -0.1122, BLACK)
    for i in range(7):
        f.box(K, (0.004, 0.034, 0.004), (-0.054 + i * 0.018, 0.090, -0.116), BLACK, 0)
    f.box(K, (0.120, 0.005, 0.004), (0, 0.091, -0.1165), BLACK, 0)


# ==================================================================== Schmuck und Kleinkram
@piece
def schmuck_ringe():
    f = F("schmuck_ringe")
    for x in (-1, 1):
        f.ring(K, 0.017, 0.004, (x * 0.140, 0.112, 0.012), GOLD, 'X')


@piece
def schmuck_perlen():
    f = F("schmuck_perlen")
    for x in (-1, 1):
        f.box(K, (0.014, 0.016, 0.014), (x * 0.140, 0.116, 0.012), PEARL, 0.005)
    for i in range(15):
        a = i * math.tau / 15
        f.box("Rumpf", (0.022, 0.022, 0.022), (math.sin(a) * 0.088, 0.430 - 0.016 * math.cos(a) * -1, -math.cos(a) * 0.092), PEARL, 0.007)


@piece
def schmuck_septum():
    f = F("schmuck_septum"); f.ring(K, 0.011, 0.003, (0, 0.120, -0.140), SILVER, 'Z')


@piece
def schmuck_piercing():
    f = F("schmuck_piercing")
    for at in [(-0.066, 0.204, -0.120), (-0.076, 0.200, -0.119), (0.024, 0.078, -0.118), (0.020, 0.146, -0.140)]:
        f.box(K, (0.007, 0.007, 0.006), at, SILVER, 0.002)
    for i in range(3):
        f.ring(K, 0.008, 0.003, (0.137, 0.176 - i * 0.018, 0.018), SILVER, 'X')


@piece
def schmuck_klappe():
    f = F("schmuck_klappe"); m = M("leather", "#171416")
    f.plate(K, [(-0.084, 0.200), (-0.020, 0.200), (-0.026, 0.162), (-0.052, 0.150), (-0.078, 0.162)], 0.012, -0.120, m, 0.002)
    f.bar(K, (-0.082, 0.198, -0.116), (-0.122, 0.206, -0.090), 0.010, 0.005, m)
    f.bar(K, (-0.022, 0.200, -0.116), (0.122, 0.262, -0.096), 0.010, 0.005, m)
    for x, y in ((-1, 0.206), (1, 0.260)):
        f.box(K, (0.005, 0.010, 0.200), (x * 0.1225, y, 0.004), m, 0)


@piece
def schmuck_monokel():
    f = F("schmuck_monokel")
    f.ring(K, 0.033, 0.005, (0.051, 0.178, -0.126), GOLD, 'Z')
    f.bar(K, (0.082, 0.170, -0.124), (0.112, 0.040, -0.110), 0.004, 0.004, GOLD)


@piece
def schmuck_zigarre():
    f = F("schmuck_zigarre")
    f.bar(K, (0.022, 0.088, -0.112), (0.050, 0.080, -0.206), 0.017, 0.017, M("cotton", "#5a3a22"))
    f.bar(K, (0.050, 0.080, -0.206), (0.053, 0.079, -0.216), 0.016, 0.016, M("glow", "#ff6a1f"))
    f.bar(K, (0.032, 0.086, -0.142), (0.036, 0.084, -0.156), 0.019, 0.019, GOLD)


@piece
def schmuck_zahnstocher():
    f = F("schmuck_zahnstocher"); f.bar(K, (-0.020, 0.090, -0.112), (-0.052, 0.082, -0.170), 0.004, 0.004, M("neutral", "#d9b98a"))


@piece
def schmuck_goldzahn():
    f = F("schmuck_goldzahn")
    f.box(K, (0.052, 0.010, 0.006), (0, 0.091, -0.1165), WHITE, 0.001)
    for x in (-0.018, 0.006, 0.018):
        f.box(K, (0.010, 0.010, 0.007), (x, 0.091, -0.1170), GOLD, 0.001)


@piece
def schmuck_kette():
    f = F("schmuck_kette")
    for i in range(20):
        a = i * math.tau / 20
        d = max(0.0, -math.cos(a))
        f.box("Rumpf", (0.026, 0.018, 0.020), (math.sin(a) * 0.112, 0.432 - 0.125 * (0.5 + 0.5 * math.cos(a)) ** 2, -math.cos(a) * 0.115 - 0.040 * (0.5 + 0.5 * math.cos(a))), GOLD, 0.005, (0, 0, a))
    f.box("Rumpf", (0.056, 0.056, 0.014), (0, 0.268, -0.158), GOLD, 0.006, (0, 0, math.pi / 4))


@piece
def schmuck_stirnband():
    f = F("schmuck_stirnband"); m = M("cotton", TWO)
    f.box(K, (0.256, 0.034, 0.250), (0, 0.232, 0.002), m, 0.004)
    f.box(K, (0.030, 0.030, 0.030), (0, 0.232, 0.134), m, 0.006)
    for x in (-1, 1):
        f.bar(K, (x * 0.006, 0.226, 0.140), (x * 0.036, 0.110, 0.160), 0.026, 0.006, m)


@piece
def schmuck_hachimaki():
    f = F("schmuck_hachimaki")
    f.box(K, (0.256, 0.032, 0.250), (0, 0.232, 0.002), WHITE, 0.004)
    f.box(K, (0.026, 0.026, 0.006), (0, 0.232, -0.125), RED, 0.010)
    for x in (-1, 1):
        f.bar(K, (x * 0.006, 0.226, 0.136), (x * 0.040, 0.120, 0.156), 0.024, 0.006, WHITE)


@piece
def schmuck_funk():
    # Ohrhörer mit Spiralkabel, für Leibwächter
    f = F("schmuck_funk"); m = M("neutral", "#e8e4da")
    f.box(K, (0.012, 0.020, 0.018), (0.140, 0.146, 0.008), m, 0.004)
    for i in range(6):
        f.box(K, (0.007, 0.018, 0.007), (0.138 + 0.004 * (i % 2), 0.128 - i * 0.018, 0.026 + i * 0.008), m, 0.002)


@piece
def schmuck_kopfhoerer():
    f = F("schmuck_kopfhoerer"); m = M("nylon", TWO)
    f.box(K, (0.272, 0.022, 0.036), (0, 0.318, 0.010), BLACK, 0.008)
    for x in (-1, 1):
        f.box(K, (0.018, 0.160, 0.030), (x * 0.140, 0.246, 0.010), BLACK, 0.006)
        f.box(K, (0.040, 0.084, 0.076), (x * 0.148, 0.156, 0.010), m, 0.014)


@piece
def schmuck_brille():
    f = F("schmuck_brille")
    for x in (-1, 1):
        f.ring(K, 0.030, 0.005, (x * 0.052, 0.178, -0.128), BLACK, 'Z')
        f.box(K, (0.006, 0.010, 0.120), (x * 0.124, 0.184, -0.066), BLACK, 0.001)
        f.bar(K, (x * 0.080, 0.184, -0.128), (x * 0.124, 0.184, -0.122), 0.007, 0.006, BLACK)
    f.box(K, (0.030, 0.006, 0.006), (0, 0.184, -0.130), BLACK, 0.001)


@piece
def schmuck_blume():
    f = F("schmuck_blume"); m = M("neutral", TWO)
    for i in range(5):
        a = i * math.tau / 5
        f.box(K, (0.026, 0.034, 0.030), (0.132, 0.240 + math.cos(a) * 0.026, -0.040 + math.sin(a) * 0.026), m, 0.010, (a, 0, 0))
    f.box(K, (0.030, 0.018, 0.018), (0.140, 0.240, -0.040), GOLD, 0.005)


# ==================================================================== Tattoos auf dem Körper (unter offener Kleidung)
def slab(f, part, size, at, m):
    f.box(part, size, at, m, 0.002)


def irezumi(name, main, accent, motif):
    def make():
        f = F(name); m, a = M("neutral", main), M("neutral", accent)
        cloud = M("neutral", "#3a4656")
        # Rücken und Schultern, vorn bleibt der Streifen in der Mitte frei
        for x in (-1, 1):
            for i in range(6):
                slab(f, T, (0.060, 0.050, 0.005), (x * (0.150 + 0.012 * (i % 2)), 0.390 - i * 0.052, -0.1335), cloud if i % 2 else m)
                slab(f, T, (0.030, 0.026, 0.005), (x * (0.138 + 0.020 * (i % 3) / 2), 0.380 - i * 0.052, -0.1350), a)
        for i in range(7):
            for j in range(4):
                slab(f, T, (0.096, 0.048, 0.005), (-0.150 + j * 0.100, 0.395 - i * 0.054, 0.1345), cloud if (i + j) % 2 else m)
        motif(f, m, a)
        for n, x in (("L", -1), ("R", 1)):
            o, u = "Oberarm" + n, "Unterarm" + n
            for i in range(4):
                slab(f, o, (0.146, 0.032, 0.154), (0, 0.000 - i * 0.050, 0), m if i % 2 else cloud)
                slab(f, o, (0.150, 0.012, 0.158), (0, -0.020 - i * 0.050, 0), a)
            for i in range(3):
                slab(f, u, (0.112, 0.030, 0.116), (0, -0.030 - i * 0.046, 0), cloud if i % 2 else m)
    make.__name__ = name
    return piece(make)


def dragon(f, m, a):
    pts = [(-0.10, 0.08), (0.10, 0.14), (-0.09, 0.21), (0.08, 0.28), (-0.04, 0.35)]
    for p, q in zip(pts, pts[1:]):
        f.bar(T, (p[0], p[1], 0.1385), (q[0], q[1], 0.1385), 0.044, 0.006, a)
        f.bar(T, (p[0], p[1], 0.1405), (q[0], q[1], 0.1405), 0.014, 0.006, m)
    f.plate(T, [(-0.09, 0.33), (0.01, 0.35), (0.03, 0.40), (-0.05, 0.41), (-0.10, 0.37)], 0.007, 0.140, a)
    f.box(T, (0.012, 0.012, 0.006), (-0.03, 0.375, 0.146), RED, 0.001)


def tiger(f, m, a):
    f.box(T, (0.180, 0.170, 0.008), (0, 0.250, 0.1390), M("neutral", "#d98a2b"), 0.020)
    for i in range(4):
        for x in (-1, 1):
            f.bar(T, (x * 0.088, 0.320 - i * 0.040, 0.144), (x * 0.040, 0.306 - i * 0.038, 0.144), 0.012, 0.006, BLACK)
    for x in (-1, 1):
        f.box(T, (0.026, 0.014, 0.006), (x * 0.036, 0.276, 0.145), M("gloss", "#ffd23e"), 0.002)
        f.box(T, (0.012, 0.030, 0.006), (x * 0.026, 0.196, 0.146), WHITE, 0.002)


def koi(f, m, a):
    for x, y, c in ((-0.06, 0.16, RED), (0.06, 0.28, WHITE)):
        f.plate(T, [(x, y + 0.090), (x + 0.034, y + 0.040), (x + 0.018, y - 0.040), (x + 0.040, y - 0.084), (x, y - 0.058), (x - 0.040, y - 0.084), (x - 0.018, y - 0.040), (x - 0.034, y + 0.040)], 0.007, 0.140, c)
        f.box(T, (0.030, 0.030, 0.006), (x, y + 0.030, 0.146), GOLD, 0.008)


def hannya(f, m, a):
    f.box(T, (0.140, 0.150, 0.010), (0, 0.240, 0.1390), WHITE, 0.024)
    for x in (-1, 1):
        f.bar(T, (x * 0.050, 0.310, 0.141), (x * 0.084, 0.400, 0.141), 0.024, 0.010, GOLD)
        f.bar(T, (x * 0.014, 0.262, 0.146), (x * 0.058, 0.286, 0.146), 0.016, 0.006, RED)
    f.box(T, (0.090, 0.028, 0.006), (0, 0.196, 0.147), RED, 0.004)
    for i in range(5):
        f.box(T, (0.010, 0.016, 0.006), (-0.030 + i * 0.015, 0.200, 0.151), WHITE, 0.001)


irezumi("iro_drache", "#1f5a4c", "#c9a03a", dragon)
irezumi("iro_tiger", "#8a2f1e", "#e0902f", tiger)
irezumi("iro_koi", "#1f4a7a", "#e8e2d2", koi)
irezumi("iro_hannya", "#3a1f45", "#b3202a", hannya)


# ==================================================================== Roboter (ganze Figuren für merchant_rig.gd)
def robot(name, hull, dark, joint, eye, head):
    """Beine und Arme aus Platten über sichtbaren Gelenken, die Bandenfarbe ist die Lackierung."""
    f = Figure(name)
    f.box("Becken", (0.300, 0.150, 0.210), (0, 0.000, 0), dark, 0.016)
    f.box("Becken", (0.340, 0.070, 0.240), (0, 0.040, 0), hull, 0.014)
    f.box(T, (0.250, 0.120, 0.180), (0, 0.090, 0), joint, 0.010)
    for i in range(3):
        f.box(T, (0.262, 0.016, 0.192), (0, 0.055 + i * 0.034, 0), dark, 0.003)
    f.box(T, (0.450, 0.240, 0.270), (0, 0.295, 0), hull, 0.034)
    f.box(T, (0.250, 0.150, 0.020), (0, 0.300, -0.140), dark, 0.012)
    f.box(T, (0.070, 0.070, 0.016), (0, 0.300, -0.152), eye, 0.010)
    f.box(T, (0.300, 0.200, 0.080), (0, 0.290, 0.160), dark, 0.016)
    for x in (-1, 1):
        f.box(T, (0.050, 0.150, 0.050), (x * 0.090, 0.300, 0.210), joint, 0.010)
        f.cyl(T, 0.014, 0.010, (x * 0.190, 0.380, -0.137), STEEL, 'Z', 6)
        f.cyl(T, 0.014, 0.010, (x * 0.190, 0.215, -0.137), STEEL, 'Z', 6)
    f.box(T, (0.090, 0.130, 0.090), (0, 0.470, 0), joint, 0.008)
    for s, n in ((-1, "L"), (1, "R")):
        o, u, q, h = "Oberarm" + n, "Unterarm" + n, "Oberschenkel" + n, "Schienbein" + n
        f.box(o, (0.180, 0.110, 0.190), (s * 0.012, 0.000, 0), hull, 0.026)
        f.box(o, (0.080, 0.190, 0.080), (0, -0.090, 0), joint, 0.008)
        f.box(o, (0.120, 0.100, 0.130), (0, -0.110, 0), dark, 0.012)
        f.box(u, (0.096, 0.050, 0.096), (0, -0.010, 0), joint, 0.010)
        f.box(u, (0.132, 0.165, 0.138), (0, -0.105, 0), hull, 0.018)
        f.box(u, (0.112, 0.080, 0.110), (0, -0.226, -0.005), dark, 0.012)
        for i in range(3):
            f.box(u, (0.028, 0.040, 0.040), (-0.036 + i * 0.036, -0.276, -0.016), joint, 0.005)
        f.box(q, (0.100, 0.330, 0.120), (0, -0.165, 0), joint, 0.010)
        f.box(q, (0.156, 0.220, 0.190), (0, -0.150, -0.004), hull, 0.020)
        f.box(h, (0.090, 0.300, 0.100), (0, -0.140, 0), joint, 0.010)
        f.box(h, (0.140, 0.200, 0.170), (0, -0.180, -0.006), hull, 0.020)
        f.box(h, (0.100, 0.060, 0.050), (0, -0.030, -0.080), dark, 0.012)
        f.box(h, (0.160, 0.076, 0.290), (0, -0.370, -0.050), dark, 0.016)
        f.box(h, (0.164, 0.026, 0.296), (0, -0.406, -0.050), SOLE, 0.004)
    head(f, hull, dark, joint, eye)
    return f


def r_wache():
    """Wachroboter: ein Sehschlitz, Schulterlicht, Antenne."""
    def head(f, hull, dark, joint, eye):
        f.box(K, (0.240, 0.200, 0.230), (0, 0.160, 0), hull, 0.030)
        f.box(K, (0.250, 0.060, 0.060), (0, 0.180, -0.092), dark, 0.010)
        f.box(K, (0.190, 0.020, 0.010), (0, 0.180, -0.124), eye, 0.003)
        f.box(K, (0.150, 0.050, 0.030), (0, 0.090, -0.108), dark, 0.008)
        for i in range(4):
            f.box(K, (0.012, 0.036, 0.008), (-0.045 + i * 0.030, 0.090, -0.124), joint, 0.001)
        f.bar(K, (0.100, 0.250, 0.050), (0.116, 0.400, 0.070), 0.010, 0.010, joint)
        f.box(K, (0.018, 0.018, 0.018), (0.117, 0.405, 0.071), eye, 0.004)
        for x in (-1, 1):
            f.box(K, (0.030, 0.090, 0.090), (x * 0.130, 0.160, 0.010), dark, 0.012)
    f = robot("r_wache", M("metal", TWO), M("metal", "#30363b"), M("metal", "#8a9398"), M("glow", "#46d8ff"), head)
    f.box(T, (0.060, 0.040, 0.070), (-0.190, 0.440, -0.060), M("metal", "#30363b"), 0.008)
    f.box(T, (0.044, 0.028, 0.010), (-0.190, 0.440, -0.098), M("glow", "#fff3c4"), 0.003)


def r_panzer():
    """Kampfroboter: dicke Schultern, zwei rote Augen, Munitionsgurt."""
    def head(f, hull, dark, joint, eye):
        f.box(K, (0.260, 0.150, 0.240), (0, 0.140, 0.010), hull, 0.024)
        f.box(K, (0.230, 0.070, 0.200), (0, 0.226, 0.020), dark, 0.018)
        for x in (-1, 1):
            f.box(K, (0.058, 0.026, 0.016), (x * 0.060, 0.160, -0.114), eye, 0.004, (0, 0, -x * 0.28))
            f.box(K, (0.030, 0.070, 0.180), (x * 0.146, 0.150, 0.0), dark, 0.010)
        f.box(K, (0.180, 0.052, 0.060), (0, 0.082, -0.100), dark, 0.012)
        for i in range(5):
            f.box(K, (0.018, 0.026, 0.008), (-0.060 + i * 0.030, 0.082, -0.132), STEEL, 0.002)
    f = robot("r_panzer", M("metal", TWO), M("metal", "#23282b"), M("metal", "#6d767b"), M("glow", "#ff3b2a"), head)
    for s, n in ((-1, "L"), (1, "R")):
        f.box("Oberarm" + n, (0.220, 0.090, 0.250), (s * 0.030, 0.060, 0), M("metal", TWO), 0.030)
        f.box("Oberarm" + n, (0.060, 0.014, 0.252), (s * 0.030, 0.104, 0), M("neutral", "#e8c33a"), 0.002)
    f.shells(T, (0.170, 0.390, -0.150), (-0.165, 0.180, -0.156), 9, BRASS, STEEL)


def r_diener():
    """Butlerroboter: Bildschirmgesicht, Fliege, Schürze."""
    def head(f, hull, dark, joint, eye):
        f.box(K, (0.260, 0.210, 0.200), (0, 0.166, 0), hull, 0.036)
        f.box(K, (0.220, 0.160, 0.020), (0, 0.166, -0.098), M("gloss", "#0d1417"), 0.014)
        for x in (-1, 1):
            f.box(K, (0.034, 0.044, 0.006), (x * 0.048, 0.184, -0.110), eye, 0.006)
            f.bar(K, (x * 0.018, 0.122, -0.110), (x * 0.044, 0.134, -0.110), 0.010, 0.006, eye)
            f.box(K, (0.026, 0.070, 0.070), (x * 0.138, 0.166, 0.0), dark, 0.012)
        f.box(K, (0.040, 0.010, 0.006), (0, 0.118, -0.110), eye, 0.002)
        f.box(K, (0.060, 0.024, 0.060), (0, 0.284, 0), dark, 0.008)
    f = robot("r_diener", M("gloss", "#eef0ec"), M("nylon", "#1d2226"), M("metal", "#a9b1b5"), M("glow", "#7dffc0"), head)
    red = M("gloss", TWO)
    for x in (-1, 1):
        f.plate(T, [(0, 0.418), (x * 0.075, 0.448), (x * 0.075, 0.382), (0, 0.404)], 0.026, -0.150, red, 0.003)
    f.box(T, (0.028, 0.032, 0.034), (0, 0.411, -0.150), red, 0.006)
    f.box("Becken", (0.300, 0.150, 0.016), (0, -0.040, -0.130), WHITE, 0.008)


ROBOTS = [r_wache, r_panzer, r_diener]
for make in ALL + ROBOTS:
    make()
bpy.context.view_layer.update()
if BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
export_collection(C, GLB)
print("STUECKE", len(ALL), [m.__name__ for m in ALL])
