"""County Heat Co-Op - die Bosse der Viertel (Blender 5.3). Gleicher Aufbau wie merchants.py: Teile je Gelenk von
crew_model.gd, benannt "<id>_<Teil>", Materialnamen "<stoff>#<farbe>". Beschreibung und Fähigkeiten: bosses.gd.

Run:  python art/blender/bosses.py models/bosses.glb art/blender/bosses.blend   (pip install bpy)
"""
import sys, os
_here = os.path.dirname(os.path.abspath(__file__))
_source = open(os.path.join(_here, "merchants.py"), encoding="utf-8").read()
# Grundfigur und Werkzeuge der Händler wiederverwenden, ohne deren Figuren zu bauen.
exec(compile(_source.split("# =================================================================== Schwarzmarkt")[0].replace('"/tmp/merchants', '"/tmp/bosses'), "merchants.py", "exec"))

RED = M("neutral", "#a3121a")
BLOOD = M("gloss", "#7c0b10")
BONE = M("neutral", "#ded3b8")
K, T, B = "Kopf", "Rumpf", "Becken"
ARMS = ((-1, "OberarmL", "UnterarmL"), (1, "OberarmR", "UnterarmR"))
LEGS = ((-1, "OberschenkelL", "SchienbeinL"), (1, "OberschenkelR", "SchienbeinR"))


def mark(f):
    return set(f.root(K).children)


def keep(f, before):
    """Alles seit mark() am Kopf ist zugleich die Beute: ein Kopfteil, das der Spieler tragen kann (<id>_Beute)."""
    for o in [o for o in f.root(K).children if o not in before]:
        twin = o.copy()
        twin.data = o.data.copy()
        C.objects.link(twin)
        twin.parent = f.root("Beute")


def zahnarzt():
    """Dr. Karies: blutiger Kittel, Stahlgebiss, Stirnspiegel, Kette aus Riesenzähnen, Bohrerarm auf dem Rücken."""
    f = Figure("zahnarzt")
    white, mint = M("cotton", "#d8e4e0"), M("cotton", "#4fa39a")
    f.body(skin("#d9b7a0"), white, mint, M("rubber", "#e6e9e6"), under=mint, glove=M("rubber", "#3f8fb0"))
    f.head("hook")
    f.hair("slick", M("hair", "#1d1a18"))
    f.coat(white, white, length=0.50)
    for x, y, s in ((-0.10, 0.12, 0.05), (-0.16, 0.20, 0.03), (0.13, 0.08, 0.045), (0.17, 0.26, 0.025), (0.09, 0.33, 0.02), (-0.19, 0.31, 0.022)):
        f.plate(T, [(x - s, y), (x - s * 0.3, y + s), (x + s * 0.8, y + s * 0.7), (x + s, y - s * 0.4), (x + s * 0.1, y - s * 1.6), (x - s * 0.5, y - s * 0.6)], 0.006, -0.156, BLOOD)
    start = mark(f)
    # Stahlgebiss
    f.box(K, (0.180, 0.082, 0.070), (0, 0.074, -0.108), STEEL, 0.014)
    for i in range(6):
        for y in (0.092, 0.060):
            f.plate(K, [(-0.073 + i * 0.029, y + 0.014), (-0.049 + i * 0.029, y + 0.014), (-0.061 + i * 0.029, y - 0.016 if y > 0.07 else y + 0.020)], 0.014, -0.146, WHITE)
    for x in (-1, 1):
        f.cyl(K, 0.024, 0.020, (x * 0.098, 0.090, -0.070), IRON, 'X', 10)
        f.rod(K, (x * 0.098, 0.090, -0.070), (x * 0.122, 0.190, 0.010), 0.010, STEEL)
    # Stirnspiegel
    f.box(K, (0.254, 0.026, 0.236), (0, 0.246, 0.004), BLACK, 0.006)
    f.cyl(K, 0.058, 0.014, (0.030, 0.272, -0.135), STEEL, 'Z', 20, rot=(-0.25, 0, 0))
    f.cyl(K, 0.050, 0.018, (0.030, 0.272, -0.136), M("glow", "#fff6cf"), 'Z', 20, rot=(-0.25, 0, 0))
    keep(f, start)
    # Zahnkette
    for i in range(9):
        a = -1.25 + i * 2.5 / 8
        x, y = math.sin(a) * 0.175, 0.335 - math.cos(a) * 0.115
        f.box(T, (0.034, 0.030, 0.024), (x, y, -0.168), BONE, 0.008, (0, 0, a * 0.7))
        for r in (-1, 1):
            f.bar(T, (x + r * 0.009, y - 0.010, -0.168), (x + r * 0.012, y - 0.042, -0.166), 0.012, 0.014, BONE)
    # Bohrerarm vom Rücken über die Schulter
    f.box(T, (0.260, 0.300, 0.120), (0, 0.240, 0.200), M("gloss", "#c8d8d4"), 0.020)
    f.cyl(T, 0.050, 0.020, (-0.060, 0.280, 0.264), M("glow", "#58e0c8"), 'Z', 16)
    for a, b in (((0.10, 0.36, 0.20), (0.26, 0.66, 0.16)), ((0.26, 0.66, 0.16), (0.30, 0.64, -0.14)), ((0.30, 0.64, -0.14), (0.27, 0.50, -0.30))):
        f.rod(T, a, b, 0.017, STEEL)
        f.ball(T, (0.030, 0.030, 0.030), b, IRON, 10, 8)
    f.cone(T, [(0.026, 0.0), (0.026, -0.050), (0.006, -0.120), (0.0, -0.150)], (0.27, 0.500, -0.300), GOLD, 10)
    for x in (-0.05, 0.0, 0.05):
        f.rod(T, (-0.12 + x * 0.4, 0.215, -0.158), (-0.12 + x * 0.4, 0.300, -0.158), 0.005, STEEL, 6)


def napalm():
    """Tante Napalm: Lockenwickler, Blümchenkittel, Brandschürze, Flammentank, Topflappen."""
    f = Figure("napalm")
    dress, flower = M("cotton", "#7d3f8c"), ("#ffd23e", "#ff7a9a", "#7fe0ff")
    f.body(skin("#e0b8a0"), dress, dress, M("rubber", "#d9463a"), under=None, sleeve="rolled", glove=M("leather", "#c9702a"), belly=0.10, wide=0.06, shin=M("knit", "#c9b49a"), cuff=WHITE)
    f.head("big", 1.05)
    for i in range(14):
        a = i * 2.399
        x, z, y = math.cos(a) * 0.105, math.sin(a) * 0.095, 0.075 + (i % 3) * 0.055
        f.box(T, (0.026, 0.026, 0.006), (((i % 7) - 3) * 0.062, 0.05 + (i % 5) * 0.082, 0.136), M("neutral", flower[i % 3]), 0.004, (0, 0, i))
    start = mark(f)
    # Lockenwickler
    hair, roll = M("hair", "#b9b4ae"), M("nylon", "#ff5fa2")
    f.box(K, (0.248, 0.060, 0.246), (0, 0.262, 0.006), hair, 0.02)
    f.box(K, (0.248, 0.120, 0.044), (0, 0.205, 0.106), hair, 0.012)
    for z in (-0.085, -0.020, 0.045, 0.110):
        for x in (-0.078, 0.0, 0.078):
            f.cyl(K, 0.034, 0.070, (x, 0.306 - abs(x) * 0.20 - max(0, z) * 0.12, z), hair, 'X', 10)
            f.cyl(K, 0.026, 0.080, (x, 0.306 - abs(x) * 0.20 - max(0, z) * 0.12, z), roll, 'X', 10)
    keep(f, start)
    # Brille an der Kette, Zigarette
    for x in (-1, 1):
        f.ring(K, 0.042, 0.007, (x * 0.054, 0.176, -0.126), M("gloss", "#1b1b1f"), 'Z', 14, 5)
        f.bar(K, (x * 0.090, 0.205, -0.126), (x * 0.140, 0.240, -0.118), 0.014, 0.010, M("gloss", "#1b1b1f"))
    f.rod(K, (0.035, 0.092, -0.120), (0.085, 0.084, -0.205), 0.007, WHITE)
    f.ball(K, (0.010, 0.010, 0.010), (0.088, 0.084, -0.210), M("glow", "#ff5a1e"), 8, 6)
    # Brandschürze mit Flamme
    f.apron(M("leather", "#3b3230"), M("leather", "#a86a2a"), belly=0.158)
    flame = [(-0.070, 0.090), (-0.085, 0.160), (-0.045, 0.200), (-0.050, 0.265), (0.0, 0.215), (0.030, 0.310), (0.060, 0.220), (0.085, 0.165), (0.065, 0.090)]
    f.plate(T, flame, 0.010, -0.268, M("glow", "#ff7a1e"))
    f.plate(T, [(x * 0.55, 0.09 + (y - 0.09) * 0.62) for x, y in flame], 0.012, -0.273, M("glow", "#ffe04a"))
    # Tanks
    for x in (-1, 1):
        f.cyl(T, 0.092, 0.360, (x * 0.105, 0.220, 0.250), M("gloss", "#c4281e"), 'Y', 16)
        f.cyl(T, 0.094, 0.040, (x * 0.105, 0.300, 0.250), WHITE, 'Y', 16)
        f.cone(T, [(0.092, 0), (0.050, 0.050), (0.020, 0.060), (0.020, 0.100)], (x * 0.105, 0.400, 0.250), IRON, 14)
        f.ring(T, 0.030, 0.007, (x * 0.105, 0.500, 0.250), BRASS, 'Y', 12, 5)
        f.bar(T, (x * 0.150, 0.435, 0.120), (x * 0.165, 0.400, -0.160), 0.050, 0.014, IRON)
    f.plate(T, [(-0.05, 0.16), (0.05, 0.16), (0.0, 0.25)], 0.010, 0.345, M("neutral", "#f5c21c"))
    f.rod(T, (0.105, 0.500, 0.250), (0.300, 0.330, 0.120), 0.016, BLACK)
    f.rod(T, (0.300, 0.330, 0.120), (0.290, 0.080, -0.060), 0.016, BLACK)


def beton():
    """Lady Beton: Rüstung aus Gehwegplatten, Armierungseisen, Warnkegel als Krone."""
    f = Figure("beton")
    con, dark, warn = M("neutral", "#9b9a94"), M("neutral", "#74736e"), M("neutral", "#f2b81e")
    f.body(skin("#b98465"), M("cotton", "#2d2f33"), M("nylon", "#d9541e"), M("leather", "#2c241c"), sleeve="bare", glove=con, wide=0.10)
    f.head("normal", 1.08)
    f.hair("long", M("hair", "#e8e0c8"))
    f.box(T, (0.500, 0.230, 0.070), (0, 0.310, -0.150), con, 0.018)
    f.box(T, (0.400, 0.110, 0.060), (0, 0.135, -0.150), dark, 0.014)
    f.box(T, (0.340, 0.060, 0.050), (0, 0.050, -0.145), con, 0.012)
    f.box(T, (0.500, 0.380, 0.070), (0, 0.240, 0.165), con, 0.018)
    for pts in ([(-0.20, 0.40), (-0.12, 0.33), (-0.15, 0.27), (-0.05, 0.22)], [(0.18, 0.24), (0.11, 0.30), (0.14, 0.36), (0.07, 0.41)]):
        for a, b in zip(pts, pts[1:]):
            f.bar(T, (a[0], a[1], -0.187), (b[0], b[1], -0.187), 0.008, 0.006, BLACK)
    # Warnstreifen
    for i in range(5):
        f.plate(T, [(-0.21 + i * 0.085, 0.300), (-0.17 + i * 0.085, 0.300), (-0.145 + i * 0.085, 0.340), (-0.185 + i * 0.085, 0.340)], 0.008, -0.187, warn if i % 2 == 0 else BLACK)
    for s, o, u in ARMS:
        f.box(o, (0.260, 0.120, 0.260), (s * 0.040, 0.050, 0), con, 0.030)
        f.box(o, (0.220, 0.080, 0.220), (s * 0.030, -0.040, 0), dark, 0.020)
        for i, (dx, dz) in enumerate(((0.09, 0.07), (0.12, -0.05), (0.03, -0.09), (0.02, 0.10))):
            f.rod(o, (s * dx * 0.7, 0.080, dz), (s * (dx + 0.05), 0.200 + 0.03 * (i % 2), dz * 1.3), 0.010, M("metal", "#8a4a2a"), 6)
        f.box(u, (0.160, 0.130, 0.165), (0, -0.090, 0), con, 0.018)
        f.box(u, (0.170, 0.120, 0.170), (0, -0.225, -0.005), con, 0.022)
        for i in range(3):
            f.box(u, (0.172, 0.006, 0.020), (0, -0.262, -0.055 + i * 0.045), dark, 0)
    for s, q, h in LEGS:
        f.box(q, (0.185, 0.150, 0.080), (0, -0.120, -0.085), con, 0.016)
        f.box(h, (0.165, 0.190, 0.080), (0, -0.130, -0.085), con, 0.016)
        f.box(h, (0.170, 0.030, 0.090), (0, -0.030, -0.080), warn, 0.004)
    start = mark(f)
    # Kegelkrone
    cone = M("rubber", "#ff5a1e")
    f.box(K, (0.270, 0.026, 0.270), (0, 0.292, 0.004), cone, 0.008)
    f.cone(K, [(0.105, 0), (0.078, 0.085), (0.050, 0.175), (0.026, 0.250), (0.0, 0.252)], (0, 0.300, 0.004), cone, 18)
    f.cone(K, [(0.087, 0), (0.067, 0.062), (0.0, 0.063)], (0, 0.360, 0.004), WHITE, 18)
    f.cone(K, [(0.056, 0), (0.042, 0.045), (0.0, 0.046)], (0, 0.465, 0.004), WHITE, 18)
    keep(f, start)
    for x in (-1, 1):
        f.ring(K, 0.024, 0.006, (x * 0.140, 0.095, 0.012), IRON, 'X', 12, 5)
        f.box(K, (0.050, 0.010, 0.004), (x * 0.055, 0.206, -0.112), dark, 0.0, (0, 0, x * 0.3))
    # Presslufthammer auf dem Rücken
    f.bar(T, (-0.22, 0.02, 0.25), (0.20, 0.52, 0.25), 0.075, 0.075, warn)
    f.rod(T, (-0.22, 0.02, 0.25), (-0.36, -0.15, 0.25), 0.016, STEEL)
    f.rod(T, (0.13, 0.56, 0.25), (0.27, 0.46, 0.25), 0.014, BLACK)


def schrott():
    """König Schrott: Rüstung aus Motorhauben, Reifen auf den Schultern, Scheinwerfer im Bauch, Schraubenschlüsselkrone."""
    f = Figure("schrott")
    rust, blue, red = M("metal", "#8a4b26"), M("gloss", "#2f5f8f"), M("gloss", "#a3281e")
    f.body(skin("#c08a68"), M("cotton", "#3b3a36"), M("denim", "#3c4656"), M("leather", "#2a2018"), sleeve="rolled", glove=M("leather", "#4b3a26"), wide=0.07, belt=M("leather", "#3a2a1a"))
    f.head("big", 1.1)
    f.beard("forked", M("hair", "#a8501e"))
    f.hair("short", M("hair", "#8a3f18"))
    f.plate(T, [(-0.255, 0.420), (0.030, 0.420), (0.060, 0.120), (-0.230, 0.080)], 0.030, -0.165, red, 0.006)
    f.plate(T, [(0.030, 0.420), (0.255, 0.420), (0.230, 0.080), (0.060, 0.120)], 0.030, -0.160, blue, 0.006)
    f.box(T, (0.430, 0.060, 0.050), (0, 0.075, -0.160), STEEL, 0.012)
    for i in range(6):
        f.box(T, (0.012, 0.100, 0.018), (-0.075 + i * 0.030, 0.160, -0.186), STEEL, 0.003)
    for x in (-1, 1):
        f.cyl(T, 0.052, 0.040, (x * 0.140, 0.180, -0.185), STEEL, 'Z', 18)
        f.cyl(T, 0.042, 0.046, (x * 0.140, 0.180, -0.186), M("glow", "#fff0b0"), 'Z', 18)
    f.box(T, (0.150, 0.045, 0.010), (0, 0.330, -0.186), WHITE, 0.004)
    f.box(T, (0.120, 0.018, 0.012), (0, 0.330, -0.189), BLACK, 0)
    for s, o, u in ARMS:
        f.ring(o, 0.105, 0.052, (s * 0.035, 0.035, 0), M("rubber", "#1c1c1f"), 'X', 18, 8)
        f.cyl(o, 0.070, 0.050, (s * 0.045, 0.035, 0), STEEL, 'X', 14)
        for i in range(5):
            a = i * math.tau / 5
            f.cyl(o, 0.011, 0.070, (s * 0.050, 0.035 + math.cos(a) * 0.042, math.sin(a) * 0.042), IRON, 'X', 6)
        f.box(u, (0.145, 0.120, 0.150), (0, -0.095, 0), blue if s < 0 else red, 0.014)
        for i in range(3):
            f.cone(u, [(0.016, 0), (0.0, 0.050)], (s * 0.0, -0.060, 0.0), IRON, 6)
            f.cyl(u, 0.012, 0.030, (s * 0.075, -0.055 - i * 0.036, 0.0), IRON, 'X', 6)
    for s, q, h in LEGS:
        f.box(q, (0.180, 0.170, 0.050), (0, -0.140, -0.110), rust, 0.012)
        f.box(h, (0.155, 0.200, 0.050), (0, -0.130, -0.100), STEEL, 0.012)
        f.cyl(h, 0.050, 0.030, (0, 0.005, -0.112), IRON, 'Z', 12)
    start = mark(f)
    # Krone aus Schraubenschlüsseln
    f.cyl(K, 0.142, 0.036, (0, 0.285, 0.004), GOLD, 'Y', 20)
    for i in range(8):
        a = i * math.tau / 8
        x, z = math.sin(a) * 0.135, math.cos(a) * 0.135 + 0.004
        top = 0.430 + 0.030 * (i % 2)
        f.bar(K, (x, 0.290, z), (x * 1.12, top, z * 1.12), 0.024, 0.010, STEEL)
        for q in (-1, 1):
            f.bar(K, (x * 1.12, top, z * 1.12), (x * 1.12 + q * 0.018 * math.cos(a), top + 0.032, z * 1.12 - q * 0.018 * math.sin(a)), 0.012, 0.010, STEEL)
    keep(f, start)
    # Auspuffrohre auf dem Rücken
    for x in (-1, 1):
        f.cyl(T, 0.036, 0.480, (x * 0.130, 0.330, 0.190), STEEL, 'Y', 12, rot=(0, 0, -x * 0.14))
        f.cyl(T, 0.029, 0.020, (x * 0.164, 0.568, 0.190), M("glow", "#ff7a1e"), 'Y', 12)
    f.box(T, (0.360, 0.240, 0.100), (0, 0.200, 0.190), IRON, 0.016)


def disko():
    """DJ Herzstillstand: Riesenafro mit Spiegelkugel, Boxen auf den Schultern, Neonanzug, Plateauschuhe."""
    f = Figure("disko")
    suit, pink, cyan = M("nylon", "#3a1470"), M("glow", "#ff2fb0"), M("glow", "#2fe6ff")
    f.body(skin("#7a4a32"), suit, suit, M("gloss", "#e8e8f0"), under=M("skin", "#7a4a32"), glove=None, belt=GOLD, shin=suit)
    f.head("normal")
    start = mark(f)
    afro = M("hair", "#1b1318")
    f.ball(K, (0.245, 0.150, 0.225), (0, 0.375, 0.040), afro, 20, 14)
    f.ball(K, (0.235, 0.190, 0.110), (0, 0.200, 0.120), afro, 20, 14)
    for i in range(16):
        a, b = i * 2.399, 0.2 + (i % 5) * 0.22
        f.ball(K, (0.075, 0.070, 0.070), (math.cos(a) * 0.205 * math.cos(b), 0.375 + math.sin(b) * 0.140, 0.055 + math.sin(a) * 0.185 * math.cos(b) + (0.05 if math.sin(a) < -0.3 else 0)), afro, 8, 6)
    # Spiegelkugel im Haar
    f.ball(K, (0.080, 0.080, 0.080), (0.120, 0.535, 0.000), STEEL, 12, 8)
    for i in range(22):
        a, y = i * 2.399, 1 - (i + 0.5) / 11
        r = math.sqrt(max(0, 1 - y * y))
        f.box(K, (0.020, 0.020, 0.020), (0.120 + math.cos(a) * r * 0.076, 0.535 + y * 0.076, math.sin(a) * r * 0.076), (WHITE, pink, cyan)[i % 3], 0.002)
    # Sternbrille
    star = [(math.sin(i * math.pi / 5) * (0.060 if i % 2 == 0 else 0.028), math.cos(i * math.pi / 5) * (0.060 if i % 2 == 0 else 0.028)) for i in range(10)]
    for x in (-1, 1):
        f.plate(K, [(p[0] + x * 0.058, p[1] + 0.178) for p in star], 0.016, -0.130, pink)
        f.plate(K, [(p[0] * 0.70 + x * 0.058, p[1] * 0.70 + 0.178) for p in star], 0.020, -0.131, M("gloss", "#180b20"))
    keep(f, start)
    f.beard("moustache", afro)
    # Offener Kragen, Goldketten
    for x in (-1, 1):
        f.plate(T, [(x * 0.050, 0.120), (x * 0.090, 0.425), (x * 0.290, 0.500), (x * 0.215, 0.330)], 0.018, -0.150, pink)
    for i in range(3):
        f.ring(T, 0.085 + i * 0.022, 0.009, (0, 0.360 - i * 0.030, -0.140), GOLD, 'Z', 20, 5)
    f.plate(T, [(p[0] * 1.1, p[1] * 1.1 + 0.215) for p in star], 0.016, -0.160, GOLD)
    # Boxen
    for s, o, u in ARMS:
        f.box(o, (0.200, 0.230, 0.200), (s * 0.060, 0.100, 0), BLACK, 0.012)
        f.cyl(o, 0.076, 0.020, (s * 0.060, 0.075, -0.102), IRON, 'Z', 18)
        f.cyl(o, 0.055, 0.026, (s * 0.060, 0.075, -0.103), cyan, 'Z', 18)
        f.cyl(o, 0.026, 0.032, (s * 0.060, 0.075, -0.104), BLACK, 'Z', 14)
        f.cyl(o, 0.032, 0.020, (s * 0.060, 0.178, -0.102), pink, 'Z', 14)
        for i in range(5):
            f.box(u, (0.012, 0.110, 0.012), (s * 0.068, -0.110, -0.055 + i * 0.028), pink if i % 2 else cyan, 0.0, (0, 0, s * 0.35))
        f.ring(u, 0.068, 0.010, (0, -0.176, 0), GOLD, 'Y', 14, 5)
    for s, q, h in LEGS:
        f.box(h, (0.200, 0.160, 0.240), (0, -0.235, -0.010), suit, 0.020)
        f.box(h, (0.206, 0.020, 0.246), (0, -0.312, -0.010), pink, 0.0)
        f.box(h, (0.160, 0.050, 0.280), (0, -0.400, -0.055), cyan, 0.008)
        f.box(q, (0.012, 0.300, 0.040), (s * 0.082, -0.170, 0), cyan, 0.0)
        f.box(h, (0.012, 0.170, 0.040), (s * 0.072, -0.090, 0), cyan, 0.0)


def metzger():
    """Der Metzger von Block 9: Schweinsmaske, Gummischürze, Wurstkette, Beile auf dem Rücken."""
    f = Figure("metzger")
    pig, dark = M("rubber", "#e39a94"), M("rubber", "#c46f6a")
    f.body(skin("#d99a80"), M("cotton", "#c9c2b4"), M("cotton", "#4a4f5a"), M("rubber", "#e8e4d8"), sleeve="rolled", glove=M("rubber", "#b33a30"), belly=0.16, wide=0.12)
    f.skin = pig
    f.head(ears=False)
    start = mark(f)
    f.box(K, (0.260, 0.250, 0.240), (0, 0.160, 0.004), pig, 0.040)
    f.cyl(K, 0.062, 0.080, (0, 0.120, -0.150), pig, 'Z', 16)
    f.cyl(K, 0.066, 0.018, (0, 0.120, -0.192), dark, 'Z', 16)
    for x in (-1, 1):
        f.ball(K, (0.014, 0.020, 0.008), (x * 0.024, 0.120, -0.202), BLACK, 8, 6)
        f.plate(K, [(x * 0.055, 0.265), (x * 0.150, 0.255), (x * 0.165, 0.370), (x * 0.120, 0.345)], 0.030, -0.030, pig, 0.006)
        f.plate(K, [(x * 0.080, 0.270), (x * 0.135, 0.265), (x * 0.146, 0.335)], 0.012, -0.050, dark)
        f.ball(K, (0.026, 0.022, 0.010), (x * 0.058, 0.186, -0.120), BLACK, 12, 8)
        f.ball(K, (0.009, 0.009, 0.006), (x * 0.058, 0.186, -0.129), M("glow", "#ff3a1e"), 8, 6)
    for i in range(7):
        f.bar(K, (-0.075 + i * 0.025, 0.060, -0.126), (-0.069 + i * 0.025, 0.036, -0.126), 0.007, 0.006, BLACK)
    f.bar(K, (-0.085, 0.048, -0.126), (0.085, 0.048, -0.126), 0.005, 0.006, BLACK)
    f.bar(K, (0.020, 0.300, -0.090), (0.115, 0.215, -0.122), 0.010, 0.010, BLOOD)
    keep(f, start)
    # Schürze
    ap = M("rubber", "#ece6da")
    f.box(T, (0.420, 0.350, 0.018), (0, 0.165, -0.312), ap, 0.010)
    f.box(B, (0.400, 0.200, 0.020), (0, -0.040, -0.260), ap, 0.010)
    for x in (-1, 1):
        f.bar(T, (x * 0.150, 0.335, -0.306), (x * 0.130, 0.440, -0.100), 0.034, 0.014, ap)
    for x, y, s in ((-0.09, 0.16, 0.075), (0.10, 0.09, 0.055), (0.02, 0.27, 0.035), (-0.14, 0.05, 0.030), (0.14, 0.24, 0.028)):
        f.plate(T, [(x - s, y), (x - s * 0.4, y + s), (x + s * 0.7, y + s * 0.8), (x + s, y - s * 0.3), (x + s * 0.3, y - s * 1.3), (x - s * 0.4, y - s * 0.7)], 0.006, -0.323, BLOOD)
    for s, q, h in LEGS:
        f.box(q, (0.185, 0.230, 0.016), (0, -0.110, -0.135), ap, 0.008)
        f.plate(q, [(-0.05, -0.04), (0.03, -0.02), (0.06, -0.12), (-0.01, -0.17)], 0.006, -0.146, BLOOD)
    # Wurstkette quer
    meat = M("gloss", "#9a3a2a")
    for i in range(9):
        u = i / 8
        f.ball(T, (0.044, 0.026, 0.026), (-0.240 + u * 0.470, 0.420 - u * 0.330, -0.225 - math.sin(u * math.pi) * 0.125), meat, 10, 6, rot=(0, 0, -0.62))
    # Beile und Haken hinten
    for x in (-1, 1):
        f.bar(T, (x * 0.180, 0.020, 0.170), (-x * 0.120, 0.420, 0.170), 0.034, 0.024, M("hair", "#6a4426"))
        f.plate(T, [(-x * 0.080, 0.400), (-x * 0.190, 0.520), (-x * 0.290, 0.400), (-x * 0.170, 0.290)], 0.016, 0.176, STEEL)
    n = "Haken"
    f.rod(n, (0, 0, 0), (0, -0.090, 0), 0.007, IRON, 6)
    f.ring(n, 0.036, 0.008, (0, -0.125, 0), STEEL, 'X', 12, 5)
    f.box(n, (0.045, 0.110, 0.060), (0, -0.200, 0), meat, 0.018)


def imkerin():
    """Die Imkerin: Schleierhut, Wabenrüstung, tropfender Honig, Bienenstock auf dem Rücken."""
    f = Figure("imkerin")
    cream, honey, dark = M("cotton", "#e8dcb8"), M("gloss", "#f0a51e"), M("neutral", "#5a3a12")
    f.body(skin("#c99a74"), cream, cream, M("leather", "#6a4a2a"), glove=M("leather", "#c98a3a"), belt=M("leather", "#6a4a2a"), cuff=honey)
    f.head("small")
    f.hair("long", M("hair", "#e0a02a"))
    start = mark(f)
    # Hut und Schleier (Streben, damit das Gesicht sichtbar bleibt)
    f.cyl(K, 0.270, 0.020, (0, 0.270, 0), cream, 'Y', 24)
    f.cone(K, [(0.150, 0), (0.140, 0.080), (0.100, 0.125), (0.0, 0.130)], (0, 0.278, 0), cream, 20)
    f.cyl(K, 0.152, 0.030, (0, 0.296, 0), honey, 'Y', 20)
    net = M("nylon", "#2b2620")
    for i in range(20):
        a = i * math.tau / 20
        f.rod(K, (math.sin(a) * 0.255, 0.262, math.cos(a) * 0.255), (math.sin(a) * 0.205, -0.030, math.cos(a) * 0.190), 0.0025, net, 4)
    for y, r in ((0.190, 0.246), (0.110, 0.232), (0.030, 0.217), (-0.030, 0.208)):
        f.ring(K, r, 0.003, (0, y, 0), net, 'Y', 28, 4)
    keep(f, start)
    def comb(part, x, y, z, r, m, d=0.016, axis='Z'):
        f.cyl(part, r, d, (x, y, z), m, axis, 6)
    # Wabenbrust
    for row in range(5):
        for col in range(5 - row % 2):
            x = (col - (4 - row % 2) / 2) * 0.088
            y = 0.060 + row * 0.078
            comb(T, x, y, -0.142, 0.050, dark, 0.024)
            comb(T, x, y, -0.148, 0.040, honey if (row * 3 + col) % 4 else M("glow", "#ffc83a"), 0.026)
    for x, l in ((-0.13, 0.09), (0.05, 0.13), (0.15, 0.07)):
        f.bar(T, (x, 0.060, -0.160), (x, 0.060 - l, -0.158), 0.022, 0.014, honey)
        f.ball(T, (0.016, 0.022, 0.012), (x, 0.055 - l, -0.158), honey, 8, 6)
    for s, o, u in ARMS:
        for i, (dx, dy) in enumerate(((0.0, 0.05), (0.075, 0.01), (-0.02, -0.03))):
            f.cyl(o, 0.066, 0.040, (s * (0.045 + dx * 0.3), 0.060 - i * 0.045, (i - 1) * 0.055), dark, 'Y', 6)
            f.cyl(o, 0.054, 0.046, (s * (0.045 + dx * 0.3), 0.062 - i * 0.045, (i - 1) * 0.055), honey, 'Y', 6)
    # Bienenkorb
    for i, r in enumerate((0.165, 0.185, 0.190, 0.180, 0.150, 0.105)):
        f.ring(T, r - 0.030, 0.036, (0, 0.080 + i * 0.062, 0.300), M("hair", "#c98f3a"), 'Y', 20, 8)
        f.cyl(T, r - 0.010, 0.062, (0, 0.080 + i * 0.062, 0.300), M("hair", "#b8802e"), 'Y', 20)
    f.cyl(T, 0.040, 0.030, (0, 0.170, 0.490), BLACK, 'Z', 14)
    for i in range(12):
        a, y = i * 2.399, 0.10 + (i % 6) * 0.075
        x, z = math.cos(a) * 0.26, 0.300 + math.sin(a) * 0.24
        f.ball(T, (0.018, 0.013, 0.013), (x, y + 0.10, z), M("neutral", "#f5c21c"), 8, 6)
        f.box(T, (0.008, 0.027, 0.027), (x, y + 0.10, z), BLACK, 0)
        f.box(T, (0.012, 0.004, 0.040), (x, y + 0.118, z), WHITE, 0)
    n = "Rauch"
    f.cyl(n, 0.045, 0.120, (0, -0.090, 0), STEEL, 'Y', 14)
    f.cone(n, [(0.045, 0), (0.018, 0.045), (0.014, 0.060)], (0, -0.030, 0), STEEL, 14)
    f.box(n, (0.030, 0.100, 0.080), (0, -0.090, 0.070), M("leather", "#8a4a22"), 0.008)


def puppe():
    """Der Puppenspieler: gesprungene Porzellanmaske, Harlekinrauten, Fadenkreuze über den Schultern."""
    f = Figure("puppe")
    black, white, red = M("nylon", "#17151c"), M("nylon", "#e8e2d8"), M("nylon", "#a3182c")
    f.body(M("gloss", "#f2ece2"), black, white, M("gloss", "#17151c"), glove=white, belt=red, cuff=red)
    f.head("small", 0.92, ears=False)
    start = mark(f)
    por = M("gloss", "#f4efe6")
    f.box(K, (0.240, 0.250, 0.030), (0, 0.148, -0.108), por, 0.018)
    for x in (-1, 1):
        f.plate(K, [(x * 0.055, 0.250), (x * 0.072, 0.180), (x * 0.055, 0.095), (x * 0.038, 0.180)], 0.006, -0.125, red if x < 0 else BLACK)
        f.ball(K, (0.020, 0.020, 0.006), (x * 0.080, 0.105, -0.125), M("gloss", "#e0566a"), 10, 6)
    for a, b in (((0.02, 0.270), (0.045, 0.235)), ((0.045, 0.235), (0.030, 0.205)), ((0.030, 0.205), (0.070, 0.150)), ((0.045, 0.235), (0.085, 0.225)), ((0.070, 0.150), (0.100, 0.140))):
        f.bar(K, (a[0], a[1], -0.126), (b[0], b[1], -0.126), 0.004, 0.004, BLACK)
    # Narrenkappe mit drei Zipfeln
    for x, z, c in ((-1, 0, black), (1, 0, red), (0, 1, white)):
        f.ball(K, (0.110, 0.080, 0.110), (x * 0.045, 0.285, z * 0.050), c, 14, 8)
        p = [(x * 0.060, 0.310, z * 0.060), (x * 0.180, 0.400, z * 0.170), (x * 0.270, 0.340, z * 0.260), (x * 0.285, 0.240, z * 0.280)]
        for i in range(3):
            f.rod(K, p[i], p[i + 1], 0.044 - i * 0.012, c, 10)
        f.ball(K, (0.026, 0.026, 0.026), p[3], GOLD, 10, 8)
    keep(f, start)
    # Halskrause
    for i in range(18):
        a = i * math.tau / 18
        f.bar(T, (math.sin(a) * 0.080, 0.432, math.cos(a) * 0.075), (math.sin(a) * 0.205, 0.430 + (0.022 if i % 2 else -0.012), math.cos(a) * 0.180), 0.052, 0.012, por if i % 2 else red)
    # Rauten
    for r in range(4):
        for c in range(4):
            if (r + c) % 2 == 0:
                x, y = -0.165 + c * 0.110, 0.055 + r * 0.095
                f.plate(T, [(x, y + 0.062), (x + 0.052, y), (x, y - 0.062), (x - 0.052, y)], 0.010, -0.134, red if c % 2 else white)
                f.plate(T, [(x, y + 0.062), (x + 0.052, y), (x, y - 0.062), (x - 0.052, y)], 0.010, 0.134, red if c % 2 else white)
    for s, q, h in LEGS:
        for i in range(2):
            f.plate(q, [(0, -0.03 - i * 0.16), (0.055, -0.11 - i * 0.16), (0, -0.19 - i * 0.16), (-0.055, -0.11 - i * 0.16)], 0.010, -0.101, red if s < 0 else black)
        f.cone(h, [(0.030, 0), (0.0, 0.110)], (0, -0.350, -0.180), black, 8)
        f.ball(h, (0.022, 0.022, 0.022), (0, -0.330, -0.215), GOLD, 8, 6)
    # Fadenkreuze auf Stangen hinter den Schultern, Fäden zu den Händen
    wood = M("hair", "#7a4a26")
    for x in (-1, 1):
        f.rod(T, (x * 0.090, 0.200, 0.150), (x * 0.340, 0.860, 0.120), 0.012, wood)
        f.bar(T, (x * 0.220, 0.860, -0.060), (x * 0.460, 0.860, 0.300), 0.034, 0.022, wood)
        f.bar(T, (x * 0.460, 0.860, -0.060), (x * 0.220, 0.860, 0.300), 0.034, 0.022, wood)
        for dx, dz in ((0.220, -0.060), (0.460, -0.060)):
            f.rod(T, (x * dx, 0.855, dz), (x * (dx * 0.4 + 0.18), 0.330, dz - 0.080), 0.0022, WHITE, 4)
    n = "Marionette"
    f.rod(n, (0, 0, 0), (0, -0.110, 0), 0.002, WHITE, 4)
    f.ball(n, (0.030, 0.034, 0.030), (0, -0.140, 0), por, 10, 8)
    f.box(n, (0.050, 0.060, 0.034), (0, -0.200, 0), red, 0.008)
    for x in (-1, 1):
        f.bar(n, (x * 0.028, -0.180, 0), (x * 0.052, -0.235, 0), 0.012, 0.012, black)
        f.bar(n, (x * 0.014, -0.225, 0), (x * 0.018, -0.300, 0), 0.014, 0.014, black)


def taucher():
    """Käpt'n Tiefsee: Kupferhelm mit offenem Bullauge, Bleischuhe, Anker und Tintenfisch auf der Schulter."""
    f = Figure("taucher")
    canvas, dark, squid = M("cotton", "#8a7a56"), M("rubber", "#2a2622"), M("gloss", "#8a2f5a")
    f.body(skin("#c9a08a"), canvas, canvas, dark, glove=M("leather", "#5a3a22"), belt=dark, wide=0.10, belly=0.05, cuff=dark)
    f.head("big", 1.0, ears=False)
    f.beard("full", M("hair", "#c8c4bc"))
    start = mark(f)
    # Helm: Kugel hinten, Rahmen vorn
    f.ball(K, (0.205, 0.215, 0.175), (0, 0.165, 0.075), COPPER, 20, 14)
    f.ring(K, 0.150, 0.034, (0, 0.150, -0.098), BRASS, 'Z', 24, 8)
    for i in range(10):
        a = i * math.tau / 10
        f.cyl(K, 0.014, 0.022, (math.sin(a) * 0.156, 0.150 + math.cos(a) * 0.156, -0.130), IRON, 'Z', 6)
    for x in (-1, 1):
        f.cyl(K, 0.075, 0.050, (x * 0.195, 0.180, 0.050), BRASS, 'X', 16)
        f.cyl(K, 0.056, 0.056, (x * 0.197, 0.180, 0.050), M("glow", "#5fe0c8"), 'X', 16)
        f.bar(K, (x * 0.222, 0.115, 0.050), (x * 0.222, 0.245, 0.050), 0.010, 0.010, BRASS)
    f.cyl(K, 0.036, 0.060, (0, 0.390, 0.060), BRASS, 'Y', 12)
    f.rod(K, (0, 0.410, 0.060), (0.060, 0.460, 0.200), 0.024, dark)
    f.rod(K, (0.060, 0.460, 0.200), (0.100, 0.300, 0.330), 0.024, dark)
    keep(f, start)
    f.cone(T, [(0.290, 0.330), (0.255, 0.400), (0.205, 0.450), (0.150, 0.470)], (0, 0, 0), COPPER, 20)
    for i in range(12):
        a = i * math.tau / 12
        f.cyl(T, 0.013, 0.020, (math.sin(a) * 0.268, 0.385, math.cos(a) * 0.268), BRASS, 'Y', 6)
    # Bleigewicht mit Herz
    f.plate(T, [(0, 0.120), (0.085, 0.210), (0.080, 0.275), (0.035, 0.290), (0, 0.262), (-0.035, 0.290), (-0.080, 0.275), (-0.085, 0.210)], 0.040, -0.205, IRON, 0.006)
    f.bar(T, (-0.060, 0.280, -0.200), (-0.100, 0.380, -0.180), 0.020, 0.010, dark)
    f.bar(T, (0.060, 0.280, -0.200), (0.100, 0.380, -0.180), 0.020, 0.010, dark)
    for s, q, h in LEGS:
        f.box(h, (0.200, 0.080, 0.330), (0, -0.380, -0.060), IRON, 0.018)
        f.box(h, (0.206, 0.040, 0.100), (0, -0.330, -0.170), BRASS, 0.010)
    # Tintenfisch auf der linken Schulter
    o = "OberarmL"
    f.ball(o, (0.080, 0.100, 0.080), (-0.050, 0.140, 0.010), squid, 14, 10)
    for x in (-1, 1):
        f.ball(o, (0.018, 0.020, 0.010), (-0.050 + x * 0.034, 0.140, -0.070), WHITE, 10, 6)
        f.ball(o, (0.009, 0.011, 0.008), (-0.050 + x * 0.034, 0.138, -0.078), BLACK, 8, 6)
    for i in range(7):
        a = i * math.tau / 7
        p1 = (-0.050 + math.cos(a) * 0.075, 0.060, 0.010 + math.sin(a) * 0.075)
        p2 = (-0.050 + math.cos(a) * 0.115, -0.030, 0.010 + math.sin(a + 0.4) * 0.110)
        p3 = (-0.050 + math.cos(a) * 0.095, -0.120 - 0.02 * (i % 3), 0.010 + math.sin(a + 0.8) * 0.095)
        f.rod(o, (-0.050, 0.090, 0.010), p1, 0.022, squid, 8)
        f.rod(o, p1, p2, 0.018, squid, 8)
        f.rod(o, p2, p3, 0.011, squid, 8)
    n = "Anker"
    f.ring(n, 0.045, 0.012, (0, -0.010, 0), IRON, 'Z', 14, 6)
    f.bar(n, (0, -0.050, 0), (0, -0.460, 0), 0.040, 0.036, IRON)
    f.bar(n, (-0.120, -0.110, 0), (0.120, -0.110, 0), 0.032, 0.032, IRON)
    for x in (-1, 1):
        f.bar(n, (0, -0.460, 0), (x * 0.130, -0.400, 0), 0.044, 0.036, IRON)
        f.plate(n, [(x * 0.105, -0.420), (x * 0.185, -0.330), (x * 0.190, -0.410), (x * 0.150, -0.440)], 0.034, 0, IRON)


def shogun():
    """Der Shogun von Reihe 3: Samurairüstung aus Verkehrsschildern."""
    f = Figure("shogun")
    red, white, blue, cord = M("gloss", "#c41e24"), M("gloss", "#f0eee6"), M("gloss", "#1f56a8"), M("knit", "#e0b02a")
    f.body(skin("#d8ac88"), M("cotton", "#20232b"), M("cotton", "#2a2d38"), M("leather", "#1a1614"), glove=M("leather", "#1f1a18"), belt=cord)
    f.head("normal", ears=False)
    f.beard("long", M("hair", "#17151a"))
    start = mark(f)
    # Helm: Stoppschild als Schmuck
    f.ball(K, (0.150, 0.120, 0.150), (0, 0.262, 0.010), M("gloss", "#1b1d24"), 18, 9)
    for i in range(3):
        f.cone(K, [(0.150 + i * 0.026, 0.030), (0.182 + i * 0.030, -0.030)], (0, 0.225 - i * 0.052, 0.030), red if i % 2 == 0 else BLACK, 20)
    f.box(K, (0.200, 0.016, 0.080), (0, 0.250, -0.135), GOLD, 0.006, (0.25, 0, 0))
    octo = [(math.sin((i + 0.5) * math.pi / 4) * 0.092, math.cos((i + 0.5) * math.pi / 4) * 0.092 + 0.385) for i in range(8)]
    f.plate(K, octo, 0.014, -0.135, white)
    f.plate(K, [((x) * 0.88, (y - 0.385) * 0.88 + 0.385) for x, y in octo], 0.018, -0.136, red)
    for i, w in enumerate((0.022, 0.022, 0.022, 0.022)):
        f.box(K, (0.016, 0.044, 0.004), (-0.048 + i * 0.032, 0.385, -0.147), white, 0)
    for x in (-1, 1):
        f.plate(K, [(x * 0.060, 0.300), (x * 0.170, 0.360), (x * 0.215, 0.500), (x * 0.150, 0.420), (x * 0.070, 0.350)], 0.014, -0.125, GOLD)
        f.plate(K, [(x * 0.030, 0.060), (x * 0.120, 0.100), (x * 0.125, 0.030), (x * 0.040, 0.010)], 0.012, -0.118, red)
    keep(f, start)
    # Brust: Vorfahrt achten, darunter Warnbaken
    f.plate(T, [(-0.215, 0.420), (0.215, 0.420), (0.0, 0.090)], 0.024, -0.155, red)
    f.plate(T, [(-0.150, 0.385), (0.150, 0.385), (0.0, 0.155)], 0.028, -0.157, white)
    for i in range(4):
        f.box(T, (0.440, 0.030, 0.290), (0, 0.030 + i * 0.036, 0), (red, white)[i % 2], 0.004)
    f.box(T, (0.440, 0.380, 0.026), (0, 0.235, 0.145), blue, 0.008)
    f.plate(T, [(-0.02, 0.10), (0.02, 0.10), (0.02, 0.28), (0.075, 0.28), (0.0, 0.38), (-0.075, 0.28), (-0.02, 0.28)], 0.012, 0.162, white)
    for s, o, u in ARMS:
        for i in range(4):
            f.box(o, (0.040, 0.066, 0.250), (s * (0.090 + i * 0.012), 0.050 - i * 0.062, 0), (red, white, red, white)[i], 0.006, (0, 0, s * 0.16))
        f.cyl(o, 0.080, 0.016, (s * 0.118, 0.020, 0), blue, 'X', 20)
        f.box(o, (0.018, 0.020, 0.110), (s * 0.128, 0.020, 0), white, 0)
        f.box(u, (0.140, 0.130, 0.030), (0, -0.090, 0.060), blue, 0.008)
    for s, q, h in LEGS:
        for i in range(3):
            f.box(q, (0.185, 0.064, 0.030), (0, -0.040 - i * 0.066, -0.110 - i * 0.006), (red, white, red)[i], 0.005)
            f.box(q, (0.030, 0.064, 0.200), (s * (0.090 + i * 0.005), -0.040 - i * 0.066, 0), (red, white, red)[i], 0.005)
        f.box(h, (0.150, 0.220, 0.026), (0, -0.130, -0.098), M("gloss", "#f2b81e"), 0.006)
        for i in range(3):
            f.bar(h, (-0.060, -0.060 - i * 0.070, -0.113), (0.060, -0.110 - i * 0.070, -0.113), 0.024, 0.006, BLACK)
    # Zwei Schwerter und eine Fahne mit der 3
    for z, l in ((0.0, 0.34), (0.05, 0.26)):
        f.bar(B, (-0.190, 0.090, -0.180 + z), (-0.230, -0.060, l + z), 0.026, 0.034, BLACK)
        f.cyl(B, 0.036, 0.010, (-0.192, 0.082, -0.160 + z), GOLD, 'Z', 14)
        f.bar(B, (-0.190, 0.090, -0.180 + z), (-0.180, 0.125, -0.310 + z), 0.024, 0.030, cord)
    f.rod(T, (0.090, 0.150, 0.180), (0.090, 0.980, 0.200), 0.012, BLACK)
    f.box(T, (0.230, 0.400, 0.008), (0.210, 0.760, 0.200), white, 0.0)
    for y in (0.880, 0.765, 0.650):
        f.box(T, (0.110, 0.028, 0.016), (0.210, y, 0.200), red, 0)
    for y in (0.822, 0.708):
        f.box(T, (0.028, 0.130, 0.016), (0.165, y, 0.200), red, 0)


def tornado():
    """El Tornado: Luchador-Maske, nackter Oberkörper mit Tätowierungen, Umhang, riesiger Meistergürtel."""
    f = Figure("tornado")
    body, tight, mask = skin("#a9683f"), M("nylon", "#1550b8"), M("nylon", "#1550b8")
    f.body(body, body, tight, M("gloss", "#f0c21e"), sleeve="bare", wide=0.12, glove=None, shin=M("gloss", "#f0c21e"))
    f.skin = mask
    f.head("normal", 1.05, ears=False)
    start = mark(f)
    f.box(K, (0.246, 0.246, 0.236), (0, 0.160, 0.004), mask, 0.030)
    f.box(K, (0.120, 0.050, 0.012), (0, 0.066, -0.120), body, 0.012)
    for x in (-1, 1):
        f.plate(K, [(x * 0.016, 0.180), (x * 0.060, 0.235), (x * 0.118, 0.222), (x * 0.100, 0.160), (x * 0.040, 0.148)], 0.010, -0.117, GOLD)
        f.plate(K, [(x * 0.030, 0.182), (x * 0.060, 0.214), (x * 0.098, 0.206), (x * 0.086, 0.168), (x * 0.044, 0.162)], 0.012, -0.119, WHITE)
        f.ball(K, (0.013, 0.013, 0.006), (x * 0.064, 0.187, -0.127), BLACK, 8, 6)
        f.plate(K, [(x * 0.060, 0.260), (x * 0.030, 0.290), (x * 0.140, 0.420), (x * 0.120, 0.300)], 0.020, -0.050, RED)
    # Wirbel auf der Stirn
    for i in range(5):
        f.box(K, (0.100 - i * 0.018, 0.010, 0.006), ((i % 2 - 0.5) * 0.016, 0.268 - i * 0.017, -0.121), RED, 0.002)
    keep(f, start)
    # Muskeln
    for x in (-1, 1):
        f.ball(T, (0.110, 0.075, 0.045), (x * 0.110, 0.330, -0.128), body, 14, 8)
        for i in range(3):
            f.box(T, (0.080, 0.050, 0.026), (x * 0.046, 0.215 - i * 0.062, -0.136), body, 0.014)
        f.bar(T, (x * 0.060, 0.390, -0.170), (x * 0.190, 0.300, -0.160), 0.014, 0.006, M("neutral", "#1b2a55"))
        f.bar(T, (x * 0.060, 0.365, -0.174), (x * 0.170, 0.275, -0.158), 0.010, 0.006, M("neutral", "#1b2a55"))
    for s, o, u in ARMS:
        f.ball(o, (0.115, 0.085, 0.105), (s * 0.025, 0.020, 0), body, 14, 10)
        f.ball(o, (0.090, 0.070, 0.090), (0, -0.100, -0.030), body, 12, 8)
        for i in range(4):
            f.ring(o, 0.094, 0.006, (0, -0.050 - i * 0.036, -0.004), M("neutral", "#1b2a55"), 'Y', 16, 4)
        f.box(u, (0.140, 0.110, 0.145), (0, -0.120, 0), WHITE, 0.014)
        for i in range(3):
            f.box(u, (0.144, 0.008, 0.149), (0, -0.090 - i * 0.030, 0), RED, 0)
    # Meistergürtel
    f.box(B, (0.450, 0.090, 0.300), (0, 0.040, 0), M("leather", "#1a1614"), 0.010)
    f.cyl(B, 0.115, 0.034, (0, 0.040, -0.162), GOLD, 'Z', 20)
    f.cyl(B, 0.086, 0.044, (0, 0.040, -0.163), M("gloss", "#c41e24"), 'Z', 20)
    for i in range(4):
        f.box(B, (0.080 - i * 0.018, 0.012, 0.010), ((i % 2 - 0.5) * 0.012, 0.072 - i * 0.022, -0.188), GOLD, 0.002)
    for x in (-1, 1):
        f.box(B, (0.080, 0.080, 0.020), (x * 0.170, 0.040, -0.155), GOLD, 0.010)
    for s, q, h in LEGS:
        f.plate(q, [(s * 0.02, -0.02), (s * 0.07, -0.10), (s * 0.01, -0.13), (s * 0.06, -0.24), (-s * 0.05, -0.12), (0, -0.10), (-s * 0.04, -0.03)], 0.010, -0.102, GOLD)
        for i in range(4):
            f.bar(h, (-0.030, -0.110 - i * 0.050, -0.110), (0.030, -0.135 - i * 0.050, -0.110), 0.010, 0.006, WHITE)
    # Umhang
    cape = M("nylon", "#c41e24")
    f.box(T, (0.480, 0.050, 0.080), (0, 0.430, 0.110), GOLD, 0.012)
    for n, x in (("UmhangL", -1), ("UmhangR", 1)):
        f.plate(n, [(-0.120, 0.0), (0.120, 0.0), (0.165, -0.560), (0.060, -0.620), (-0.040, -0.580), (-0.165, -0.620)], 0.014, 0, cape)
        f.plate(n, [(-0.030, -0.20), (0.050, -0.18), (0.010, -0.28), (0.060, -0.30), (-0.050, -0.46), (-0.010, -0.33), (-0.060, -0.31)], 0.008, 0.012, GOLD)


def ratten():
    """Die Ratten-Kaiserin: Kerzenkrone, Umhang aus Fell, Riesenratte auf der Schulter, Käsezepter."""
    f = Figure("ratten")
    gown, fur, grey = M("wool", "#3a3f2a"), M("hair", "#6a6258"), M("hair", "#7d756c")
    f.body(skin("#cfc4a8"), gown, gown, M("leather", "#2a241c"), under=M("knit", "#8a7a4a"), glove=M("knit", "#4a4436"), shin=gown, belt=M("hair", "#8a6a3a"))
    f.head("hook")
    f.hair("long", M("hair", "#4a4a3e"))
    f.coat(fur, gown, collar=False, length=0.58)
    start = mark(f)
    # Krone aus Gabeln und Kerzen
    f.cyl(K, 0.138, 0.034, (0, 0.290, 0.004), M("metal", "#8a7a3a"), 'Y', 18)
    for i in range(7):
        a = i * math.tau / 7
        x, z = math.sin(a) * 0.128, math.cos(a) * 0.128 + 0.004
        h = 0.070 + 0.022 * (i % 3)
        f.cyl(K, 0.019, h, (x, 0.300 + h / 2, z), M("neutral", "#efe2b8"), 'Y', 10)
        f.ball(K, (0.010, 0.020, 0.010), (x, 0.318 + h, z), M("glow", "#ffb03a"), 8, 6)
        f.ball(K, (0.008, 0.016, 0.006), (x * 1.13, 0.300 + h * 0.6, z * 1.13), M("neutral", "#efe2b8"), 6, 5)
    keep(f, start)
    # Zahnlücken-Ohrringe und Fellkragen mit Rattenschwänzen
    for i in range(14):
        a = i * math.tau / 14
        f.ball(T, (0.078, 0.052, 0.066), (math.sin(a) * 0.205, 0.425 + 0.014 * (i % 2), math.cos(a) * 0.145), fur if i % 2 else grey, 8, 6)
    tail = M("skin", "#c98a80")
    for i in range(6):
        x = -0.17 + i * 0.068
        f.rod(T, (x, 0.400, -0.165), (x + 0.012, 0.270 - 0.03 * (i % 2), -0.168), 0.008, tail, 6)
        f.rod(T, (x + 0.012, 0.270 - 0.03 * (i % 2), -0.168), (x - 0.014, 0.170 - 0.03 * (i % 2), -0.162), 0.005, tail, 6)
    # Riesenratte rechts auf der Schulter
    o = "OberarmR"
    f.ball(o, (0.085, 0.080, 0.130), (0.030, 0.115, 0.030), grey, 14, 9)
    f.ball(o, (0.052, 0.050, 0.075), (0.020, 0.165, -0.115), grey, 12, 8)
    f.ball(o, (0.012, 0.010, 0.012), (0.020, 0.155, -0.190), tail, 8, 6)
    for x in (-1, 1):
        f.cyl(o, 0.030, 0.008, (0.020 + x * 0.042, 0.212, -0.085), tail, 'Z', 12)
        f.ball(o, (0.010, 0.010, 0.008), (0.020 + x * 0.028, 0.180, -0.172), M("glow", "#ff3a2a"), 8, 6)
        f.box(o, (0.006, 0.018, 0.005), (0.020 + x * 0.004, 0.128, -0.182), WHITE, 0)
        for i in range(3):
            f.rod(o, (0.020 + x * 0.014, 0.152, -0.180), (0.020 + x * 0.085, 0.165 - i * 0.018, -0.190), 0.0018, WHITE, 4)
    f.rod(o, (0.030, 0.090, 0.150), (0.080, 0.000, 0.200), 0.014, tail)
    f.rod(o, (0.080, 0.000, 0.200), (0.050, -0.140, 0.170), 0.009, tail)
    # Zepter mit Käse, auf dem Rücken getragen
    f.rod(T, (0.200, -0.050, 0.200), (-0.250, 0.700, 0.200), 0.016, M("hair", "#5a3a1e"))
    f.plate(T, [(-0.390, 0.690), (-0.170, 0.690), (-0.200, 0.830)], 0.090, 0.200, M("gloss", "#f2c23a"), 0.006)
    for x, y in ((-0.300, 0.715), (-0.230, 0.745), (-0.215, 0.790)):
        f.cyl(T, 0.015, 0.096, (x, y, 0.200), M("neutral", "#b8861e"), 'Z', 10)
    n = "Kaefig"
    f.cyl(n, 0.050, 0.010, (0, -0.030, 0), BRASS, 'Y', 12)
    f.cyl(n, 0.050, 0.010, (0, -0.150, 0), BRASS, 'Y', 12)
    for i in range(8):
        a = i * math.tau / 8
        f.rod(n, (math.sin(a) * 0.046, -0.030, math.cos(a) * 0.046), (math.sin(a) * 0.046, -0.150, math.cos(a) * 0.046), 0.003, BRASS, 5)
    f.ball(n, (0.028, 0.024, 0.036), (0, -0.120, 0), grey, 10, 7)


def bulldogge():
    """Hauptmann Bulldogge: Sprengschutzpanzer mit Fletschgebiss, Stachelhalsband, Schilde an den Armen."""
    f = Figure("bulldogge")
    plate, dark, pad = M("nylon", "#2b333d"), M("rubber", "#15181c"), M("nylon", "#3d4854")
    f.body(skin("#c9967a"), dark, dark, dark, glove=dark, wide=0.16, belly=0.06, belt=M("nylon", "#1c2026"))
    f.head("big", 1.15, ears=False)
    start = mark(f)
    # Helm mit Hundeschnauze unten, Gesicht frei
    f.ball(K, (0.178, 0.150, 0.180), (0, 0.268, 0.020), plate, 18, 10)
    f.box(K, (0.050, 0.230, 0.230), (-0.150, 0.150, 0.010), plate, 0.016)
    f.box(K, (0.050, 0.230, 0.230), (0.150, 0.150, 0.010), plate, 0.016)
    f.box(K, (0.290, 0.085, 0.110), (0, 0.030, -0.120), plate, 0.020)
    for i in range(5):
        x = -0.090 + i * 0.045
        big = i in (0, 4)
        f.plate(K, [(x - 0.017, 0.068), (x + 0.017, 0.068), (x, 0.128 if big else 0.096)], 0.018, -0.172, WHITE)
    for x in (-1, 1):
        f.plate(K, [(x * 0.070, 0.350), (x * 0.150, 0.330), (x * 0.185, 0.440), (x * 0.120, 0.400)], 0.030, 0.000, plate, 0.004)
        f.cyl(K, 0.030, 0.050, (x * 0.115, 0.345, -0.115), IRON, 'Z', 12)
        f.cyl(K, 0.024, 0.054, (x * 0.115, 0.345, -0.116), M("glow", "#ff3a2a"), 'Z', 12)
    f.box(K, (0.130, 0.030, 0.006), (0, 0.290, -0.158), WHITE, 0.0)
    keep(f, start)
    # Halsband
    f.ring(T, 0.165, 0.034, (0, 0.445, 0), M("leather", "#8a1a1a"), 'Y', 22, 8)
    for i in range(12):
        a = i * math.tau / 12
        f.bar(T, (math.sin(a) * 0.185, 0.445, math.cos(a) * 0.185), (math.sin(a) * 0.250, 0.452, math.cos(a) * 0.250), 0.020, 0.020, STEEL)
    f.cyl(T, 0.042, 0.012, (0, 0.375, -0.215), GOLD, 'Z', 16)
    # Brustpanzer
    f.box(T, (0.500, 0.250, 0.090), (0, 0.270, -0.165), plate, 0.026)
    f.box(T, (0.420, 0.120, 0.080), (0, 0.085, -0.175), pad, 0.020)
    f.box(T, (0.250, 0.052, 0.010), (0, 0.330, -0.214), WHITE, 0.0)
    f.box(T, (0.190, 0.026, 0.012), (0, 0.330, -0.217), plate, 0.0)
    f.box(T, (0.520, 0.380, 0.110), (0, 0.240, 0.170), plate, 0.026)
    for i in range(4):
        f.box(T, (0.070, 0.090, 0.040), (-0.150 + i * 0.100, 0.085, -0.225), dark, 0.010)
    for s, o, u in ARMS:
        f.box(o, (0.240, 0.150, 0.250), (s * 0.050, 0.030, 0), plate, 0.040)
        f.box(o, (0.200, 0.130, 0.200), (s * 0.010, -0.110, 0), pad, 0.024)
        f.box(u, (0.175, 0.170, 0.180), (0, -0.080, 0), plate, 0.026)
    # Schild am linken Unterarm
    f.box("UnterarmL", (0.026, 0.480, 0.330), (-0.125, -0.110, 0), M("nylon", "#1b1f24"), 0.012)
    f.box("UnterarmL", (0.012, 0.050, 0.200), (-0.142, -0.030, 0), WHITE, 0)
    f.plate("Rumpf", [(-0.05, 0.16), (0.05, 0.16), (0.075, 0.30), (0, 0.34), (-0.075, 0.30)], 0.012, 0.230, GOLD)
    for s, q, h in LEGS:
        f.box(q, (0.205, 0.250, 0.240), (0, -0.150, -0.010), plate, 0.030)
        f.box(h, (0.190, 0.090, 0.110), (0, -0.010, -0.090), pad, 0.026)
        f.box(h, (0.180, 0.220, 0.215), (0, -0.170, -0.010), plate, 0.026)


def splitter():
    """Oberst Splitter: Orden bis zum Bauch, Augenklappe, Stahlarm mit Kolben, Zigarre, Funkgerät mit Antennen."""
    f = Figure("splitter")
    olive, dark = M("wool", "#4b5236"), M("wool", "#343a28")
    f.body(skin("#b98a6c"), olive, dark, M("leather", "#1c1714"), under=M("cotton", "#b8b090"), belt=M("leather", "#3a2a1a"), wide=0.05)
    f.head("big", 1.08)
    f.hair("short", M("hair", "#b8b8b4"))
    f.beard("walrus", M("hair", "#c8c8c2"))
    f.coat(olive, dark, length=0.34)
    start = mark(f)
    # Schirmmütze mit Adler
    f.cyl(K, 0.165, 0.045, (0, 0.330, 0.010), olive, 'Y', 22, rot=(-0.16, 0, 0))
    f.cyl(K, 0.138, 0.050, (0, 0.288, 0.004), RED, 'Y', 20)
    f.box(K, (0.200, 0.014, 0.095), (0, 0.268, -0.150), M("gloss", "#121214"), 0.006, (0.30, 0, 0))
    for x in (-1, 1):
        f.plate(K, [(0, 0.330), (x * 0.070, 0.352), (x * 0.060, 0.318), (x * 0.020, 0.305)], 0.010, -0.160, GOLD)
    f.ball(K, (0.014, 0.022, 0.010), (0, 0.328, -0.162), GOLD, 8, 6)
    keep(f, start)
    # Augenklappe, Narbe, Zigarre
    f.plate(K, [(-0.092, 0.200), (-0.022, 0.200), (-0.030, 0.150), (-0.057, 0.136), (-0.086, 0.152)], 0.012, -0.116, BLACK)
    f.bar(K, (-0.022, 0.196, -0.116), (0.122, 0.250, -0.080), 0.012, 0.006, BLACK)
    f.bar(K, (0.046, 0.232, -0.113), (0.090, 0.110, -0.113), 0.007, 0.004, M("skin", "#8a4a3a"))
    f.rod(K, (-0.030, 0.090, -0.120), (-0.075, 0.082, -0.225), 0.015, M("leather", "#5a3418"))
    f.ball(K, (0.016, 0.016, 0.010), (-0.077, 0.082, -0.230), M("glow", "#ff5a1e"), 8, 6)
    # Orden
    cols = ("#c41e24", "#1f56a8", "#f0c21e", "#2f8a4a", "#8a2f8a", "#e8e4dc")
    for r in range(5):
        for c in range(3):
            x, y = 0.085 + c * 0.044, 0.330 - r * 0.052
            f.box(T, (0.030, 0.022, 0.008), (x, y, -0.158), M("neutral", cols[(r * 3 + c) % 6]), 0)
            f.cyl(T, 0.013, 0.008, (x, y - 0.024, -0.158), GOLD if (r + c) % 2 else STEEL, 'Z', 8)
    for s, o, u in ARMS:
        f.box(o, (0.170, 0.030, 0.180), (s * 0.010, 0.040, 0), GOLD, 0.008)
        for i in range(7):
            f.bar(o, (s * 0.095, 0.034, -0.078 + i * 0.026), (s * 0.100, -0.030, -0.078 + i * 0.026), 0.012, 0.010, GOLD)
    # Stahlarm rechts
    u, o = "UnterarmR", "OberarmR"
    f.cyl(u, 0.075, 0.190, (0, -0.085, 0), STEEL, 'Y', 14)
    f.cyl(u, 0.082, 0.024, (0, -0.020, 0), BRASS, 'Y', 14)
    f.cyl(u, 0.082, 0.024, (0, -0.160, 0), BRASS, 'Y', 14)
    f.box(u, (0.128, 0.120, 0.135), (0, -0.232, -0.005), IRON, 0.016)
    for i in range(4):
        f.box(u, (0.024, 0.060, 0.030), (-0.048 + i * 0.032, -0.300, -0.040), STEEL, 0.004)
    for x in (-1, 1):
        f.cyl(u, 0.016, 0.150, (x * 0.082, -0.090, 0.020), GOLD, 'Y', 8)
    f.cyl(u, 0.030, 0.012, (0, -0.090, -0.078), M("glow", "#ff5a2a"), 'Z', 14)
    # Funkgerät
    f.box(T, (0.300, 0.300, 0.140), (0, 0.230, 0.215), M("metal", "#4a5038"), 0.014)
    for i in range(3):
        f.cyl(T, 0.018, 0.016, (-0.080 + i * 0.080, 0.320, 0.288), BLACK, 'Z', 12)
    f.box(T, (0.180, 0.060, 0.010), (0, 0.220, 0.288), M("glow", "#7dff6a"), 0)
    f.rod(T, (-0.120, 0.380, 0.220), (-0.170, 1.050, 0.240), 0.006, IRON, 6)
    f.rod(T, (0.120, 0.380, 0.220), (0.140, 0.780, 0.240), 0.006, IRON, 6)
    f.ball(T, (0.012, 0.012, 0.012), (-0.170, 1.050, 0.240), M("glow", "#ff3a2a"), 8, 6)


def frost():
    """Kommissarin Frost: langer eisblauer Mantel, Hut, Eiszapfen, große Marke, Handschellen."""
    f = Figure("frost")
    coat, ice, navy = M("wool", "#b8d4e6"), M("gloss", "#9fe4ff"), M("wool", "#1c2638")
    f.body(skin("#e6d6d0"), navy, navy, M("gloss", "#e8f2f8"), under=M("cotton", "#eef4f8"), glove=M("leather", "#e8f2f8"), belt=M("leather", "#101722"))
    f.head("small", 0.92)
    f.hair("long", M("hair", "#dff2ff"))
    f.suit(navy, navy, M("cotton", "#eef4f8"), tie=M("gloss", "#3aa0e0"))
    f.coat(coat, M("hair", "#f2f8fc"), length=0.62)
    for s, o, u in ARMS:
        f.box(o, (0.166, 0.215, 0.172), (0, -0.080, 0), coat, 0.014)
        f.box(u, (0.140, 0.180, 0.146), (0, -0.075, 0), coat, 0.012)
        for i in range(8):
            a = i * math.tau / 8
            f.ball(u, (0.030, 0.024, 0.030), (math.cos(a) * 0.062, -0.166, math.sin(a) * 0.064), M("hair", "#f2f8fc"), 7, 5)
        # Eiszapfen auf den Schultern
        for i in range(5):
            f.bar(o, (s * 0.020, 0.040, -0.075 + i * 0.038), (s * (0.090 + 0.03 * (i % 2)), 0.150 + 0.035 * ((i + 1) % 3), -0.095 + i * 0.048), 0.030, 0.030, ice)
    start = mark(f)
    # Hut
    f.cyl(K, 0.230, 0.014, (0, 0.268, 0), coat, 'Y', 24, rot=(0, 0, 0.07))
    f.cone(K, [(0.140, 0), (0.130, 0.090), (0.105, 0.120), (0.0, 0.112)], (0, 0.272, 0.004), coat, 20)
    f.cyl(K, 0.142, 0.030, (0, 0.292, 0.004), navy, 'Y', 20)
    f.plate(K, [(0.05, 0.285), (0.085, 0.285), (0.100, 0.400), (0.060, 0.340)], 0.010, -0.138, ice)
    keep(f, start)
    for x in (-1, 1):
        f.box(K, (0.044, 0.008, 0.004), (x * 0.054, 0.150, -0.1115), M("gloss", "#6ac8f0"), 0.0)
    # Marke
    star = [(math.sin(i * math.pi / 6) * (0.066 if i % 2 == 0 else 0.042) - 0.120, math.cos(i * math.pi / 6) * (0.066 if i % 2 == 0 else 0.042) + 0.300) for i in range(12)]
    f.plate(T, star, 0.014, -0.166, STEEL)
    f.cyl(T, 0.026, 0.020, (-0.120, 0.300, -0.168), M("glow", "#5ac8ff"), 'Z', 14)
    for x in (-1, 1):
        f.box(B, (0.050, 0.130, 0.090), (x * 0.200, -0.040, 0.0), M("leather", "#101722"), 0.010)
        f.box(B, (0.030, 0.060, 0.050), (x * 0.202, 0.050, 0.020), STEEL, 0.006)
    n = "Schellen"
    for i in range(2):
        f.ring(n, 0.034, 0.007, (0, -0.040 - i * 0.075, 0), STEEL, 'X' if i else 'Z', 14, 5)
    # Schal
    f.box(T, (0.250, 0.070, 0.220), (0, 0.435, 0), M("knit", "#3aa0e0"), 0.024)


def blattgold():
    """Baron Blattgold: komplett vergoldet, Zylinder aus Münzen, Monokel, Ringe, Geldsäcke."""
    f = Figure("blattgold")
    gold, deep, green = M("metal", "#f0c040"), M("metal", "#c98f1e"), M("wool", "#123a2a")
    f.body(M("metal", "#e8b83a"), M("wool", "#f2ead2"), M("wool", "#f2ead2"), gold, under=None, glove=gold, belly=0.14, wide=0.06, belt=gold)
    f.head("big", 1.1)
    f.suit(green, gold, M("cotton", "#fbf6e6"), bow=RED)
    f.coat(green, gold, length=0.56)
    f.beard("moustache", deep)
    f.beard("full", deep)
    start = mark(f)
    # Zylinder aus Münzen
    f.cyl(K, 0.215, 0.018, (0, 0.278, 0.004), deep, 'Y', 26)
    for i in range(11):
        f.cyl(K, 0.140, 0.024, ((i % 3 - 1) * 0.006, 0.300 + i * 0.029, 0.004 + ((i * 2) % 3 - 1) * 0.006), gold if i % 2 else deep, 'Y', 24)
    f.cyl(K, 0.146, 0.034, (0, 0.312, 0.004), RED, 'Y', 24)
    f.ball(K, (0.030, 0.036, 0.018), (0.040, 0.318, -0.142), M("glow", "#4affc0"), 10, 8)
    keep(f, start)
    # Monokel
    f.ring(K, 0.044, 0.007, (0.056, 0.178, -0.124), gold, 'Z', 18, 6)
    f.rod(K, (0.096, 0.160, -0.120), (0.130, 0.020, -0.090), 0.003, gold, 5)
    # Kette mit Dollar
    for i in range(3):
        f.ring(T, 0.105 + i * 0.028, 0.014, (0, 0.330 - i * 0.040, -0.215 - i * 0.012), gold, 'Z', 22, 6)
    f.cyl(T, 0.074, 0.022, (0, 0.140, -0.312), gold, 'Z', 20)
    for y, x in ((0.170, 0.0), (0.140, 0.0), (0.110, 0.0)):
        f.box(T, (0.054, 0.012, 0.010), (x, y, -0.326), green, 0)
    f.box(T, (0.012, 0.024, 0.010), (-0.021, 0.155, -0.326), green, 0)
    f.box(T, (0.012, 0.024, 0.010), (0.021, 0.125, -0.326), green, 0)
    f.box(T, (0.010, 0.095, 0.012), (0, 0.140, -0.325), green, 0)
    for s, o, u in ARMS:
        f.box(o, (0.180, 0.030, 0.190), (s * 0.010, 0.036, 0), gold, 0.008)
        for i in range(4):
            f.box(u, (0.022, 0.022, 0.022), (-0.042 + i * 0.028, -0.270, -0.045), M("glow", ("#ff4a6a", "#4affc0", "#5ac8ff", "#ffe04a")[i]), 0.004)
    # Geldsäcke hinten
    sack = M("cotton", "#c9b07a")
    for x, y in ((-0.120, 0.170), (0.120, 0.170), (0.0, 0.340)):
        f.ball(T, (0.120, 0.125, 0.100), (x, y, 0.240), sack, 14, 9)
        f.cone(T, [(0.040, 0), (0.030, 0.030), (0.060, 0.070)], (x, y + 0.105, 0.240), sack, 10)
        f.cyl(T, 0.034, 0.014, (x, y + 0.125, 0.240), RED, 'Y', 10)
        for i in range(3):
            f.box(T, (0.054, 0.010, 0.008), (x, y + 0.024 - i * 0.024, 0.338), green, 0)
        f.box(T, (0.010, 0.080, 0.010), (x, y, 0.338), green, 0)


def contessa():
    """Contessa Nerz: gigantischer Pelzmantel, Diadem, Riesensonnenbrille, Pudel in der Tasche."""
    f = Figure("contessa")
    fur, fur2, silk = M("hair", "#f2ece4"), M("hair", "#d8cdbf"), M("gloss", "#c2185b")
    f.body(skin("#e8c4b0"), silk, silk, M("gloss", "#17151a"), glove=M("gloss", "#17151a"), shin=skin("#e8c4b0"))
    f.head("small", 0.92)
    red = M("hair", "#c42a1e")
    f.hair("long", red)
    f.ball(K, (0.150, 0.120, 0.140), (0, 0.320, 0.050), red, 16, 10)
    # Pelz in Ringen: riesig
    for r in range(4):
        n = 15
        for i in range(n):
            a = i * math.tau / n + r * 0.2
            if abs(math.atan2(math.sin(a), -math.cos(a))) < 0.32 and r < 3:
                continue
            f.ball(T, (0.092, 0.080, 0.080), (math.sin(a) * (0.265 + 0.012 * r), 0.405 - r * 0.105, math.cos(a) * (0.200 + 0.012 * r)), fur if (i + r) % 3 else fur2, 8, 6)
    for s, o, u in ARMS:
        for y in (0.030, -0.060, -0.140):
            f.ball(o, (0.135, 0.085, 0.130), (s * 0.015, y, 0), fur, 12, 8)
        for y in (-0.020, -0.100):
            f.ball(u, (0.115, 0.075, 0.115), (0, y, 0), fur if y > -0.05 else fur2, 12, 8)
        for i in range(3):
            f.ring(u, 0.066, 0.008, (0, -0.172 - i * 0.016, 0), M("glow", "#e8f8ff") if i == 1 else STEEL, 'Y', 14, 5)
    for s, q, h in LEGS:
        for y in (-0.050, -0.150, -0.250):
            f.ball(q, (0.125, 0.080, 0.150), (s * 0.030, y, 0.020), fur if y != -0.150 else fur2, 12, 8)
        f.box(h, (0.030, 0.090, 0.030), (0, -0.370, 0.080), M("gloss", "#17151a"), 0.004)
    start = mark(f)
    # Diadem
    f.ring(K, 0.125, 0.012, (0, 0.285, 0.004), STEEL, 'Y', 24, 6)
    for i in range(7):
        a = (i - 3) * 0.30
        h = 0.120 - abs(i - 3) * 0.024
        x, z = math.sin(a) * 0.128, -math.cos(a) * 0.128 + 0.004
        f.bar(K, (x, 0.290, z), (x * 1.05, 0.290 + h, z * 1.05), 0.018, 0.010, STEEL)
        f.ball(K, (0.016, 0.022, 0.014), (x * 1.05, 0.298 + h, z * 1.05), M("glow", "#d8f4ff"), 8, 6)
    # Sonnenbrille
    for x in (-1, 1):
        f.cyl(K, 0.062, 0.022, (x * 0.064, 0.172, -0.126), M("gloss", "#17151a"), 'Z', 20)
        f.cyl(K, 0.050, 0.026, (x * 0.064, 0.172, -0.127), M("gloss", "#5a1f3a"), 'Z', 20)
    keep(f, start)
    f.box(K, (0.070, 0.020, 0.012), (0, 0.062, -0.116), M("gloss", "#d0142a"), 0.008)
    for i in range(3):
        f.ring(T, 0.080 + i * 0.020, 0.008, (0, 0.395 - i * 0.024, -0.145), M("neutral", "#f4f0ea"), 'Z', 22, 6)
    # Pudel in der Handtasche
    n = "Tasche"
    pink, poodle = M("gloss", "#ff8ab8"), M("hair", "#fbf8f4")
    f.ring(n, 0.070, 0.008, (0, -0.060, 0), GOLD, 'X', 16, 5)
    f.box(n, (0.120, 0.140, 0.220), (0, -0.200, 0), pink, 0.024)
    f.box(n, (0.126, 0.024, 0.226), (0, -0.140, 0), GOLD, 0.006)
    f.ball(n, (0.056, 0.056, 0.056), (0, -0.075, -0.070), poodle, 12, 8)
    f.ball(n, (0.044, 0.044, 0.044), (0, -0.020, -0.070), poodle, 12, 8)
    f.ball(n, (0.022, 0.018, 0.036), (0, -0.086, -0.125), poodle, 8, 6)
    f.ball(n, (0.009, 0.008, 0.008), (0, -0.080, -0.160), BLACK, 6, 5)
    for x in (-1, 1):
        f.ball(n, (0.020, 0.044, 0.026), (x * 0.056, -0.095, -0.062), poodle, 8, 6)
        f.ball(n, (0.007, 0.008, 0.006), (x * 0.024, -0.064, -0.120), BLACK, 6, 5)
    f.box(n, (0.050, 0.022, 0.014), (0, 0.010, -0.105), silk, 0.006)


def treibjagd():
    """Graf von Treibjagd: Geweihhelm aus einem Hirschschädel, Trophäen, Patronengurte, Jagdhorn."""
    f = Figure("treibjagd")
    green, brown = M("wool", "#33472a"), M("leather", "#5a3a20")
    f.body(skin("#d8a88c"), green, M("wool", "#8a7a58"), M("leather", "#3a2618"), under=M("cotton", "#e0d8c0"), glove=brown, belt=brown)
    f.head("hook")
    f.hair("short", M("hair", "#7a3a1e"))
    f.beard("walrus", M("hair", "#8a4422"))
    f.coat(green, brown, length=0.48)
    start = mark(f)
    # Hirschschädel über der Stirn
    f.box(K, (0.200, 0.110, 0.190), (0, 0.330, 0.000), BONE, 0.036)
    f.side(K, [(-0.080, 0.370), (-0.080, 0.290), (-0.260, 0.268), (-0.270, 0.300)], 0.110, 0, BONE, 0.014)
    for x in (-1, 1):
        f.ball(K, (0.024, 0.028, 0.030), (x * 0.082, 0.335, -0.070), BLACK, 10, 8)
        f.ball(K, (0.010, 0.010, 0.010), (x * 0.094, 0.335, -0.080), M("glow", "#ff4a1e"), 8, 6)
        for i in range(4):
            f.box(K, (0.010, 0.022, 0.012), (x * 0.040, 0.266, -0.150 - i * 0.026), BONE, 0.002)
        # Geweih
        p = [(x * 0.060, 0.370, 0.030), (x * 0.170, 0.520, 0.060), (x * 0.300, 0.640, 0.020), (x * 0.330, 0.800, -0.040)]
        horn = M("neutral", "#8a6a44")
        for i in range(3):
            f.rod(K, p[i], p[i + 1], 0.024 - i * 0.006, horn, 8)
        for a, b in ((1, (x * 0.130, 0.640, -0.060)), (1, (x * 0.250, 0.500, -0.090)), (2, (x * 0.250, 0.780, 0.060)), (2, (x * 0.400, 0.700, -0.060))):
            f.rod(K, p[a], b, 0.012, horn, 7)
            f.ball(K, (0.012, 0.012, 0.012), b, BONE, 6, 5)
    keep(f, start)
    # Patronengurte über Kreuz
    for x in (-1, 1):
        f.bar(T, (x * 0.200, 0.420, -0.160), (-x * 0.190, 0.040, -0.160), 0.060, 0.016, brown)
        f.shells(T, (x * 0.170, 0.390, -0.178), (-x * 0.165, 0.065, -0.178), 9, M("nylon", "#a8322a"))
    # Trophäen: Wildschwein links, Fuchs rechts
    boar, fox = M("hair", "#4a3a2e"), M("hair", "#d0662a")
    o = "OberarmL"
    f.ball(o, (0.095, 0.085, 0.110), (-0.040, 0.080, 0), boar, 14, 9)
    f.cyl(o, 0.040, 0.090, (-0.040, 0.060, -0.130), boar, 'Z', 12)
    f.cyl(o, 0.040, 0.012, (-0.040, 0.060, -0.178), M("skin", "#b87a70"), 'Z', 12)
    for x in (-1, 1):
        f.bar(o, (-0.040 + x * 0.040, 0.040, -0.140), (-0.040 + x * 0.062, 0.100, -0.160), 0.014, 0.014, BONE)
        f.ball(o, (0.009, 0.009, 0.007), (-0.040 + x * 0.042, 0.110, -0.098), BLACK, 6, 5)
        f.plate(o, [(-0.040 + x * 0.040, 0.140), (-0.040 + x * 0.080, 0.150), (-0.040 + x * 0.075, 0.205)], 0.014, -0.030, boar)
    o = "OberarmR"
    f.ball(o, (0.080, 0.070, 0.090), (0.040, 0.080, 0), fox, 14, 9)
    f.cone(o, [(0.040, 0), (0.0, 0.110)], (0.040, 0.075, -0.085), fox, 10)
    f.bar(o, (0.040, 0.080, -0.070), (0.040, 0.064, -0.175), 0.050, 0.040, fox)
    f.ball(o, (0.012, 0.011, 0.012), (0.040, 0.064, -0.182), BLACK, 8, 6)
    for x in (-1, 1):
        f.plate(o, [(0.040 + x * 0.020, 0.135), (0.040 + x * 0.070, 0.130), (0.040 + x * 0.060, 0.210)], 0.012, -0.020, fox)
        f.ball(o, (0.009, 0.009, 0.007), (0.040 + x * 0.034, 0.100, -0.080), BLACK, 6, 5)
    n = "Horn"
    prev = (0, -0.020, 0)
    for i in range(1, 9):
        a = i * 0.62
        cur = (0, -0.110 + math.cos(a) * 0.075, math.sin(a) * 0.075 - 0.010)
        f.rod(n, prev, cur, 0.008 + i * 0.003, BRASS, 8)
        prev = cur
    f.cone(n, [(0.030, 0), (0.060, -0.040)], (prev[0], prev[1], prev[2]), BRASS, 14)


for make in (zahnarzt, napalm, beton, schrott, disko, metzger, imkerin, puppe, taucher, shogun, tornado, ratten,
             bulldogge, splitter, frost, blattgold, contessa, treibjagd):
    make()

bpy.context.view_layer.update()
if BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
export_collection(C, GLB)
