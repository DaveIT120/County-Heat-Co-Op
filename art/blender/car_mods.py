"""County Heat Co-Op - Anbauteile fürs Auto (Blender 5.3).

Jedes Teil ist eine Wurzel mit der Kennung aus car_mods.gd. Godot-Achsen, vorne = -Z, Maße für einen Wagen mit
0,88 m halber Breite. Nullpunkt je Platz: Heck = Oberkante Heckdeckel, Haube/Dach = Oberfläche, Front = vorderste
Kante auf Bodenhöhe, Auspuff = hinterste Kante auf Bodenhöhe, Seiten = Wagenmitte auf Bodenhöhe.

Materialnamen sind "<art>#<farbe>": paint (nimmt die Farbe der Anbauteile an), metal, gloss, plain, glow.
car_mod_rig.gd macht daraus höchstens vier Oberflächen.

Run:  python art/blender/car_mods.py models/car_mods.glb art/blender/car_mods.blend   (pip install bpy)
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
GLB = args[0] if args else "/tmp/car_mods.glb"
BLEND = args[1] if len(args) > 1 else ""
reset()
C = new_coll("Anbauteile")
AX = {'X': 'X', 'Y': 'Z', 'Z': 'Y'}


def M(kind, color):
    look = {"paint": (0.4, 0.3), "metal": (0.9, 0.25), "gloss": (0.2, 0.2), "plain": (0.0, 0.8), "glow": (0.0, 0.5)}[kind]
    return mat(f"{kind}{color}", color, *look, emit=color if kind == "glow" else None, strength=2.0 if kind == "glow" else 0.0)


PAINT = M("paint", "#ffffff")
BLACK, DARK, RUBBER = M("gloss", "#17191c"), M("plain", "#262a2d"), M("plain", "#1b1c1e")
CHROME, STEEL, GOLD, COPPER = M("metal", "#d3dade"), M("metal", "#8a9398"), M("metal", "#e8b440"), M("metal", "#b8683a")


class Part:
    def __init__(self, name):
        self.root, self.name, self.n = empty(name, Vector(), None, C), name, 0

    def id(self):
        self.n += 1
        return f"{self.name}_{self.n}"

    def turn(self, o, rot):
        if rot:
            o.rotation_euler = (rot[0], -rot[2], rot[1])
        return o

    def box(self, size, at, m, bevel=0.006, rot=None):
        return self.turn(box(self.id(), (size[0], size[2], size[1]), gd(*at), m, self.root, C, bevel=bevel), rot)

    def cyl(self, r, depth, at, m, axis='Y', seg=16, r2=None, rot=None):
        return self.turn(cyl(self.id(), r, depth, gd(*at), m, self.root, C, axis=AX[axis], seg=seg, r2=r2), rot)

    def ball(self, radii, at, m, seg=16, rings=10, rot=None):
        return self.turn(sphere(self.id(), (radii[0], radii[2], radii[1]), gd(*at), m, self.root, C, seg=seg, rings=rings), rot)

    def ring(self, major, minor, at, m, axis='Z', seg=20, mseg=8, rot=None):
        return self.turn(torus(self.id(), major, minor, gd(*at), m, self.root, C, axis=AX[axis], seg=seg, mseg=mseg), rot)

    def side(self, pts, depth, x, m, bevel=0.0):
        """Vieleck (z, y), depth entlang X."""
        return prism(self.id(), [(-z, y) for z, y in pts], depth, gd(x, 0, 0), m, self.root, C, axis='X', bevel=bevel)

    def plate(self, pts, depth, z, m, bevel=0.0):
        """Vieleck (x, y), depth entlang Z."""
        return prism(self.id(), pts, depth, gd(0, 0, z), m, self.root, C, axis='Y', bevel=bevel)

    def rod(self, a, b, r, m, seg=10):
        return rod_between(self.id(), gd(*a), gd(*b), r, m, self.root, C, seg=seg)

    def path(self, pts, r, m, seg=10):
        for a, b in zip(pts, pts[1:]):
            self.rod(a, b, r, m, seg)
        for p in pts[1:-1]:
            self.ball((r, r, r), p, m, 10, 6)

    def wing(self, width, chord, y, z, m, thick=0.045, tilt=0.12):
        """Flügelprofil: vorne rund, hinten spitz, leicht nach hinten angestellt."""
        pts = []
        for t, h in ((0.0, 0.35), (0.06, 0.75), (0.25, 1.0), (0.55, 0.75), (1.0, 0.18)):
            pts.append((z - chord * 0.5 + t * chord, y + h * thick * 0.5 + (t - 0.5) * chord * tilt * 2))
        for t, h in ((1.0, 0.0), (0.5, -0.55), (0.12, -0.45)):
            pts.append((z - chord * 0.5 + t * chord, y + h * thick * 0.5 + (t - 0.5) * chord * tilt * 2))
        return self.side(pts, width, 0, m)


# =================================================================== Heck
def ducktail():
    p = Part("mod_ducktail")
    p.side([(-0.20, 0.000), (0.02, 0.035), (0.17, 0.125), (0.185, 0.118), (0.17, 0.02), (0.13, -0.03), (-0.20, -0.02)], 1.46, 0, PAINT, 0.004)
    p.box((1.30, 0.012, 0.020), (0, 0.078, 0.176), BLACK, 0.002)
    p.box((0.36, 0.022, 0.012), (0, 0.045, 0.176), M("glow", "#ff3b30"), 0.002)


def gt_wing():
    p = Part("mod_gt_wing")
    p.wing(1.62, 0.30, 0.330, 0.02, BLACK, 0.050, 0.13)
    p.wing(1.62, 0.09, 0.392, 0.185, M("gloss", "#c81e28"), 0.022, 0.35)
    for x in (-1, 1):
        p.side([(-0.16, 0.230), (0.24, 0.250), (0.26, 0.470), (0.02, 0.470), (-0.16, 0.390)], 0.016, x * 0.815, PAINT, 0.003)
        p.side([(-0.09, -0.02), (0.07, -0.02), (0.075, 0.30), (-0.015, 0.31)], 0.022, x * 0.42, STEEL, 0.003)
        p.box((0.075, 0.016, 0.21), (x * 0.42, 0.0, -0.01), STEEL, 0.003)
        for z in (-0.08, 0.07):
            p.cyl(0.010, 0.012, (x * 0.42 + 0.024, 0.012, z), CHROME, 'Y', 6)


def biplane():
    p = Part("mod_biplane")
    p.wing(1.44, 0.24, 0.230, -0.02, PAINT, 0.045, 0.08)
    p.wing(1.76, 0.28, 0.520, 0.05, PAINT, 0.050, 0.12)
    cream, blue, amber = M("gloss", "#efe6cf"), M("gloss", "#2a5f8f"), M("gloss", "#f0b52e")
    for x in (-1, 1):
        p.side([(-0.13, 0.17), (0.12, 0.19), (0.26, 0.62), (-0.06, 0.60)], 0.020, x * 0.72, cream, 0.003)
        p.cyl(0.075, 0.006, (x * 0.733, 0.400, 0.055), blue, 'X', 20)
        p.cyl(0.042, 0.010, (x * 0.734, 0.400, 0.055), amber, 'X', 20)
        p.rod((x * 0.34, 0.0, -0.05), (x * 0.30, 0.225, -0.02), 0.016, CHROME)
        p.rod((x * 0.22, 0.0, 0.07), (x * 0.30, 0.225, -0.02), 0.012, CHROME)
        p.rod((x * 0.30, 0.245, -0.02), (x * 0.30, 0.505, 0.04), 0.014, CHROME)
        p.rod((x * 0.70, 0.245, -0.05), (x * 0.30, 0.505, 0.02), 0.004, STEEL, 6)
        p.rod((x * 0.30, 0.245, -0.05), (x * 0.70, 0.505, 0.02), 0.004, STEEL, 6)


def crane_wings():
    p = Part("mod_crane_wings")
    p.box((0.52, 0.030, 0.16), (0, 0.006, 0.0), BLACK, 0.008)
    p.ball((0.075, 0.062, 0.090), (0, 0.070, 0.0), GOLD)
    p.path([(0, 0.10, -0.03), (0, 0.24, -0.09), (0, 0.33, -0.05), (0, 0.38, -0.10)], 0.022, GOLD, 12)
    p.ball((0.034, 0.032, 0.042), (0, 0.388, -0.112), GOLD)
    p.ball((0.018, 0.016, 0.024), (0, 0.414, -0.100), M("gloss", "#c4202e"), 10, 6)
    p.cyl(0.013, 0.110, (0, 0.382, -0.196), BLACK, 'Z', 8, 0.002)
    for s in (-1, 1):
        for i in range(9):
            a = 0.10 + i * 0.135
            length = 0.80 - abs(i - 2.6) * 0.055
            base = (s * (0.07 + i * 0.012), 0.080 + i * 0.012, 0.02)
            tip = (s * (0.07 + math.cos(a) * length), 0.080 + math.sin(a) * length * 0.80, 0.14 - i * 0.012)
            mid = tuple((base[k] + tip[k]) * 0.5 for k in range(3))
            m = GOLD if i % 2 == 0 else M("metal", "#f7d67a")
            dx, dy = tip[0] - base[0], tip[1] - base[1]
            n = math.hypot(dx, dy)
            ux, uy = -dy / n, dx / n
            w = 0.050 - i * 0.002
            z = 0.045 + i * 0.011
            p.plate([(base[0] - ux * w * 0.4, base[1] - uy * w * 0.4), (mid[0] - ux * w, mid[1] - uy * w), (tip[0], tip[1]), (mid[0] + ux * w, mid[1] + uy * w), (base[0] + ux * w * 0.4, base[1] + uy * w * 0.4)][::s], 0.010, z, m, 0.002)
        p.path([(s * 0.03, 0.09, 0.03), (s * 0.20, 0.22, 0.04), (s * 0.30, 0.42, 0.045), (s * 0.24, 0.60, 0.05)], 0.020, GOLD, 10)


# =================================================================== Motorhaube
def scoop():
    p = Part("mod_scoop")
    p.side([(-0.22, 0.0), (-0.24, 0.095), (-0.10, 0.125), (0.24, 0.030), (0.30, 0.0), (0.30, -0.03), (-0.22, -0.03)], 0.44, 0, PAINT, 0.012)
    p.box((0.36, 0.066, 0.020), (0, 0.050, -0.232), BLACK, 0.004)
    for i in range(3):
        p.box((0.35, 0.007, 0.012), (0, 0.030 + i * 0.020, -0.244), STEEL, 0.002)
    for x in (-0.17, 0.17):
        for z in (0.0, 0.18):
            p.cyl(0.009, 0.010, (x, 0.098 - z * 0.27, z), CHROME, 'Y', 8)


def blower():
    p = Part("mod_blower")
    p.box((0.46, 0.05, 0.56), (0, 0.010, 0), BLACK, 0.010)
    p.box((0.30, 0.17, 0.46), (0, 0.115, 0), CHROME, 0.022)
    for i in range(9):
        p.box((0.315, 0.150, 0.014), (0, 0.115, -0.20 + i * 0.05), STEEL, 0.004)
    p.box((0.34, 0.034, 0.42), (0, 0.215, 0), STEEL, 0.008)
    red = M("gloss", "#c81e28")
    p.side([(-0.20, 0.230), (-0.235, 0.375), (-0.05, 0.390), (0.20, 0.300), (0.21, 0.230)], 0.37, 0, red, 0.016)
    for i in range(3):
        x = -0.115 + i * 0.115
        p.cyl(0.046, 0.030, (x, 0.302, -0.222), CHROME, 'Z', 18)
        p.cyl(0.037, 0.034, (x, 0.302, -0.224), BLACK, 'Z', 18)
        p.box((0.070, 0.006, 0.050), (x, 0.308, -0.238), GOLD, 0.001, (0.6, 0, 0))
    # Riemen vorne
    for (x, y, r) in ((0, 0.125, 0.070), (0.0, -0.005, 0.046)):
        p.cyl(r, 0.050, (x, y, -0.270), CHROME, 'Z', 22)
        p.cyl(r * 0.35, 0.056, (x, y, -0.272), DARK, 'Z', 10)
    for x in (-1, 1):
        p.rod((x * 0.071, 0.125, -0.270), (x * 0.047, 0.0, -0.270), 0.010, RUBBER, 6)
        p.rod((x * 0.150, 0.06, 0.12), (x * 0.215, 0.01, 0.18), 0.012, COPPER)


def ornament():
    p = Part("mod_ornament")
    p.cyl(0.055, 0.018, (0, 0.006, -0.30), CHROME, 'Y', 20)
    p.cyl(0.036, 0.026, (0, 0.026, -0.30), GOLD, 'Y', 20, 0.026)
    p.ball((0.026, 0.030, 0.062), (0, 0.082, -0.29), GOLD)
    p.path([(0, 0.095, -0.335), (0, 0.125, -0.385), (0, 0.148, -0.435)], 0.010, GOLD)
    p.ball((0.014, 0.013, 0.018), (0, 0.152, -0.445), GOLD, 10, 6)
    p.cyl(0.006, 0.055, (0, 0.152, -0.485), BLACK, 'Z', 8, 0.001)
    p.ball((0.007, 0.006, 0.010), (0, 0.166, -0.442), M("gloss", "#c4202e"), 8, 6)
    for s in (-1, 1):
        for i in range(5):
            p.side([(-0.32 + i * 0.012, 0.090), (-0.27 + i * 0.014, 0.100), (-0.13 + i * 0.026, 0.235 - i * 0.026), (-0.17 + i * 0.020, 0.200 - i * 0.022)], 0.005, s * (0.022 + i * 0.008), GOLD if i % 2 else M("metal", "#f7d67a"))
        p.rod((s * 0.010, 0.065, -0.25), (s * 0.012, 0.055, -0.16), 0.004, GOLD, 6)


# =================================================================== Front
def splitter():
    p = Part("mod_splitter")
    p.box((1.76, 0.022, 0.30), (0, 0.205, 0.04), BLACK, 0.006)
    p.box((1.78, 0.012, 0.020), (0, 0.205, -0.112), M("gloss", "#c81e28"), 0.003)
    for x in (-1, 1):
        p.side([(-0.09, 0.21), (0.17, 0.21), (0.17, 0.35), (0.05, 0.33)], 0.014, x * 0.875, PAINT, 0.003)
        p.rod((x * 0.45, 0.212, -0.06), (x * 0.45, 0.40, 0.02), 0.007, CHROME, 8)


def bullbar():
    p = Part("mod_bullbar")
    r = 0.034
    for x in (-1, 1):
        p.path([(x * 0.34, 0.30, 0.06), (x * 0.34, 0.34, -0.13), (x * 0.32, 0.92, -0.10)], r, CHROME, 12)
        p.path([(x * 0.34, 0.44, -0.13), (x * 0.74, 0.50, -0.09), (x * 0.80, 0.80, -0.02), (x * 0.34, 0.80, -0.11)], r * 0.8, CHROME, 12)
        p.box((0.10, 0.10, 0.05), (x * 0.34, 0.36, 0.02), DARK, 0.008)
        p.cyl(0.085, 0.060, (x * 0.18, 0.720, -0.165), BLACK, 'Z', 20)
        p.cyl(0.074, 0.012, (x * 0.18, 0.720, -0.200), M("glow", "#ffe9b0"), 'Z', 20)
    for y in (0.46, 0.92):
        p.rod((-0.34, y, -0.12), (0.34, y, -0.12), r, CHROME, 12)
    p.box((0.62, 0.17, 0.010), (0, 0.535, -0.120), STEEL, 0.004)
    p.box((0.36, 0.09, 0.012), (0, 0.535, -0.128), M("gloss", "#e8b440"), 0.004)


def horns():
    p = Part("mod_horns")
    bone, tip = M("gloss", "#efe4c9"), M("gloss", "#3a2a1c")
    p.box((0.30, 0.14, 0.09), (0, 0.74, 0.01), M("plain", "#5a3a22"), 0.030)
    p.cyl(0.040, 0.012, (0, 0.74, -0.045), GOLD, 'Z', 5)
    for s in (-1, 1):
        pts = [(0.13, 0.74, 0.0, 0.052), (0.34, 0.735, -0.03, 0.050), (0.56, 0.77, -0.08, 0.042), (0.73, 0.86, -0.13, 0.032), (0.82, 0.99, -0.17, 0.020), (0.83, 1.10, -0.20, 0.004)]
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            m = bone if i < 3 else tip
            for k in range(4):
                t0, t1 = k / 4, (k + 1) / 4
                q = [(s * (a[0] + (b[0] - a[0]) * t), a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t) for t in (t0, t1)]
                p.rod(q[0], q[1], a[3] + (b[3] - a[3]) * (t0 + t1) / 2, m, 12)
        p.ring(0.052, 0.010, (s * 0.15, 0.74, 0.0), GOLD, 'X', 18, 6)


# =================================================================== Dach
def rack():
    p = Part("mod_rack")
    for x in (-1, 1):
        p.rod((x * 0.54, 0.075, -0.48), (x * 0.54, 0.075, 0.48), 0.016, BLACK)
        p.rod((x * 0.54, 0.175, -0.48), (x * 0.54, 0.175, 0.48), 0.012, BLACK)
        for z in (-0.48, 0.0, 0.48):
            p.rod((x * 0.54, -0.03, z), (x * 0.54, 0.175, z), 0.012, BLACK)
    for i in range(6):
        p.rod((-0.54, 0.075, -0.48 + i * 0.192), (0.54, 0.075, -0.48 + i * 0.192), 0.011, BLACK)
    for z in (-0.48, 0.48):
        p.rod((-0.54, 0.175, z), (0.54, 0.175, z), 0.012, BLACK)
    p.ring(0.215, 0.085, (-0.20, 0.165, 0.10), RUBBER, 'Y', 26, 10)
    p.cyl(0.150, 0.100, (-0.20, 0.160, 0.10), STEEL, 'Y', 20)
    p.cyl(0.050, 0.120, (-0.20, 0.165, 0.10), DARK, 'Y', 12)
    p.box((0.24, 0.26, 0.10), (0.32, 0.225, -0.22), M("gloss", "#b5402f"), 0.018)
    p.box((0.26, 0.17, 0.40), (0.32, 0.180, 0.20), M("plain", "#6d7148"), 0.014)
    for z in (0.10, 0.30):
        p.box((0.27, 0.176, 0.026), (0.32, 0.180, z), M("plain", "#3a2a1c"), 0.004)


def lightbar():
    p = Part("mod_lightbar")
    p.box((1.12, 0.105, 0.10), (0, 0.120, -0.42), BLACK, 0.016)
    for i in range(8):
        x = -0.476 + i * 0.136
        p.box((0.112, 0.072, 0.010), (x, 0.122, -0.473), M("glow", "#fff3cf"), 0.004)
        p.box((0.006, 0.090, 0.020), (x + 0.068, 0.122, -0.472), STEEL, 0.001)
    for x in (-1, 1):
        p.side([(-0.46, 0.09), (-0.38, 0.09), (-0.34, -0.03), (-0.48, -0.03)], 0.014, x * 0.50, STEEL, 0.002)


def duck():
    p = Part("mod_duck")
    yellow, beak = M("gloss", "#ffd21f"), M("gloss", "#ff7a1a")
    p.ball((0.300, 0.215, 0.375), (0, 0.185, 0.05), yellow, 24, 14)
    p.ball((0.200, 0.195, 0.200), (0, 0.500, -0.170), yellow, 22, 14)
    p.ball((0.125, 0.115, 0.180), (0, 0.330, 0.400), yellow, 16, 10, (-0.75, 0, 0))
    p.ball((0.095, 0.026, 0.110), (0, 0.480, -0.385), beak, 16, 8, (0.15, 0, 0))
    p.ball((0.085, 0.022, 0.085), (0, 0.440, -0.365), beak, 16, 8, (-0.12, 0, 0))
    for s in (-1, 1):
        p.ball((0.055, 0.135, 0.215), (s * 0.285, 0.225, 0.100), yellow, 16, 10, (0.25, 0, s * 0.18))
        p.ball((0.036, 0.042, 0.020), (s * 0.082, 0.560, -0.335), M("plain", "#f6f3ea"), 12, 8)
        p.ball((0.020, 0.026, 0.012), (s * 0.084, 0.560, -0.352), BLACK, 10, 6)
        # Coole Sonnenbrille auf der Stirn
        p.box((0.125, 0.062, 0.020), (s * 0.078, 0.640, -0.300), BLACK, 0.012, (0.75, 0, 0))
    p.box((0.05, 0.014, 0.014), (0, 0.650, -0.300), BLACK, 0.002)


def fin():
    p = Part("mod_fin")
    p.side([(-0.30, -0.02), (0.02, 0.24), (0.22, 0.435), (0.285, 0.440), (0.235, 0.27), (0.250, 0.08), (0.30, -0.02)], 0.050, 0, PAINT, 0.018)
    p.side([(-0.42, -0.02), (-0.18, 0.045), (0.34, 0.045), (0.42, -0.02)], 0.20, 0, PAINT, 0.018)
    for i in range(3):
        for s in (-1, 1):
            p.box((0.004, 0.110, 0.014), (s * 0.027, 0.135 + i * 0.008, 0.060 + i * 0.045), BLACK, 0.001, (-0.25, 0, 0))


# =================================================================== Seiten
def skirts():
    p = Part("mod_skirts")
    for s in (-1, 1):
        p.side([(-0.80, 0.13), (-0.88, 0.26), (0.86, 0.26), (0.80, 0.13)], 0.075, s * 0.90, PAINT, 0.012)
        p.box((0.080, 0.016, 1.58), (s * 0.905, 0.125, 0.0), BLACK, 0.003)
        p.side([(0.52, 0.15), (0.80, 0.15), (0.80, 0.42), (0.70, 0.42)], 0.024, s * 0.935, BLACK, 0.004)


def sidepipes():
    p = Part("mod_sidepipes")
    for s in (-1, 1):
        for i in range(4):
            z = -0.92 + i * 0.13
            p.path([(s * 0.84, 0.62, z), (s * 0.955, 0.57, z + 0.05), (s * 0.985, 0.36 + i * 0.012, z + 0.21), (s * 0.985, 0.255 + i * 0.010, z + 0.42)], 0.030, CHROME, 12)
        p.rod((s * 0.985, 0.265, -0.52), (s * 0.985, 0.250, 0.62), 0.062, CHROME, 18)
        p.cyl(0.072, 0.46, (s * 0.985, 0.256, 0.12), STEEL, 'Z', 18)
        for k in range(10):
            p.box((0.006, 0.040, 0.020), (s * 1.056, 0.256, -0.08 + k * 0.045), BLACK, 0.001)
        p.cyl(0.050, 0.030, (s * 0.985, 0.250, 0.612), BLACK, 'Z', 16)


# =================================================================== Auspuff
def twin():
    p = Part("mod_twin")
    for s in (-1, 1):
        for k in (-1, 1):
            x = s * 0.52 + k * 0.062
            p.cyl(0.052, 0.24, (x, 0.275, 0.02), CHROME, 'Z', 20)
            p.ring(0.050, 0.009, (x, 0.275, 0.140), CHROME, 'Z', 20, 8)
            p.cyl(0.043, 0.010, (x, 0.275, 0.138), BLACK, 'Z', 18)
    p.side([(-0.05, 0.20), (0.07, 0.24), (0.05, 0.36), (-0.05, 0.38)], 0.56, 0, BLACK, 0.006)
    for i in range(4):
        p.box((0.010, 0.13, 0.13), (-0.18 + i * 0.12, 0.27, 0.035), DARK, 0.002)


def stacks():
    p = Part("mod_stacks")
    for s in (-1, 1):
        x = s * 0.95
        p.cyl(0.062, 1.10, (x, 0.98, 0.0), CHROME, 'Y', 20)
        p.cyl(0.078, 0.46, (x, 0.86, 0.0), STEEL, 'Y', 20)
        for k in range(8):
            for side in (-1, 1):
                p.box((0.012, 0.020, 0.050), (x + s * 0.076, 0.70 + k * 0.045, side * 0.016), BLACK, 0.001)
        p.path([(x, 1.50, 0.0), (x, 1.64, 0.015), (x, 1.735, 0.085)], 0.062, CHROME, 18)
        p.cyl(0.050, 0.012, (x, 1.742, 0.091), BLACK, 'Y', 16, rot=(0.65, 0, 0))
        p.path([(x, 0.45, 0.0), (x * 0.96, 0.33, -0.02), (s * 0.70, 0.30, -0.04)], 0.055, STEEL, 14)
        p.box((0.10, 0.030, 0.16), (x * 0.965, 1.04, 0), DARK, 0.004)


def jet():
    p = Part("mod_jet")
    lathe(p.id(), [(0.150, 0.0), (0.185, 0.06), (0.190, 0.30), (0.165, 0.46), (0.125, 0.60)], gd(0, 0.60, -0.36), STEEL, p.root, C, seg=26, cap=False).rotation_euler = (math.pi / 2, 0, 0)
    p.ring(0.170, 0.024, (0, 0.60, -0.34), CHROME, 'Z', 26, 8)
    p.ring(0.187, 0.012, (0, 0.60, -0.14), COPPER, 'Z', 26, 6)
    p.ring(0.187, 0.012, (0, 0.60, -0.02), COPPER, 'Z', 26, 6)
    p.cyl(0.160, 0.020, (0, 0.60, -0.30), BLACK, 'Z', 24)
    for i in range(14):
        a = i * TAU / 14
        p.box((0.030, 0.120, 0.008), (math.sin(a) * 0.090, 0.60 + math.cos(a) * 0.090, -0.318), CHROME, 0.001, (0, 0.5, -a))
    p.ball((0.045, 0.045, 0.060), (0, 0.60, -0.325), M("gloss", "#c81e28"), 14, 8)
    p.ring(0.126, 0.012, (0, 0.60, 0.24), COPPER, 'Z', 24, 8)
    p.cyl(0.112, 0.012, (0, 0.60, 0.20), M("glow", "#ff7a1f"), 'Z', 22)
    p.cyl(0.060, 0.050, (0, 0.60, 0.205), STEEL, 'Z', 16, 0.020)
    for s in (-1, 1):
        p.side([(-0.24, 0.30), (0.02, 0.30), (0.08, 0.50), (-0.18, 0.50)], 0.020, s * 0.13, DARK, 0.004)
        p.path([(s * 0.185, 0.55, -0.20), (s * 0.24, 0.45, -0.12), (s * 0.20, 0.36, -0.02)], 0.012, COPPER, 8)
    p.box((0.56, 0.036, 0.36), (0, 0.300, -0.12), BLACK, 0.008)


# =================================================================== Unterboden
def glow(name, color):
    p = Part(name)
    lamp = M("glow", color)
    for s in (-1, 1):
        p.box((0.030, 0.026, 1.66), (s * 0.80, 0.135, 0), lamp, 0.008)
        p.box((0.044, 0.016, 1.68), (s * 0.80, 0.152, 0), DARK, 0.003)
    for z in (-1, 1):
        p.box((1.28, 0.026, 0.030), (0, 0.150, z * 1.72), lamp, 0.008)
        p.box((1.30, 0.016, 0.044), (0, 0.168, z * 1.72), DARK, 0.003)


for make in (ducktail, gt_wing, biplane, crane_wings, scoop, blower, ornament, splitter, bullbar, horns, rack, lightbar, duck, fin,
             skirts, sidepipes, twin, stacks, jet):
    make()
for (name, color) in (("mod_glow_cyan", "#25e0ff"), ("mod_glow_pink", "#ff3fc0"), ("mod_glow_gold", "#ffb52e")):
    glow(name, color)

bpy.context.view_layer.update()
for root in [o for o in C.objects if o.parent is None]:
    merge_children(root)
report(C)
if BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
export_collection(C, GLB)
