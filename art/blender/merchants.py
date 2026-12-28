"""County Heat Co-Op - die Händler (Blender 5.3).

Jede Figur besteht aus Teilen je Gelenk von crew_model.gd (Godot-Achsen, vorne = -Z), benannt "<id>_<Teil>":
Becken, Rumpf, Kopf, OberarmL/R, UnterarmL/R, OberschenkelL/R, SchienbeinL/R. Zusätzliche Wurzeln (Laterne,
Uhren, Schöße ...) hängt merchant_rig.gd beweglich an, siehe "swing" in merchants.gd.

Materialnamen sind "<stoff>#<farbe>": merchant_rig.gd macht daraus eine einzige Oberfläche pro Teil (Farbe und
Stoff stecken in den Eckpunkten, Texturen aus textures/character_*.png). Augen, Brauen und Mund kommen aus
crew_face.gd, damit jeder blinzelt und beim Reden den Mund bewegt.

Run:  python art/blender/merchants.py models/merchants.glb art/blender/merchants.blend   (pip install bpy)
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
GLB = args[0] if args else "/tmp/merchants.glb"
BLEND = args[1] if len(args) > 1 else "/tmp/merchants.blend"
reset()
C = new_coll("Haendler")
SHINY = {"metal": (0.8, 0.3), "leather": (0.05, 0.45), "nylon": (0.0, 0.6), "gloss": (0.3, 0.15)}


def M(kind, color):
    metal, rough = SHINY.get(kind, (0.0, 0.8))
    glow = kind == "glow"
    return mat(f"{kind}{color}", color, metal, rough, emit=color if glow else None, strength=2.0 if glow else 0.0)


BLACK = M("neutral", "#121214")
WHITE = M("neutral", "#efeae0")
GOLD = M("metal", "#e0ad3c")
STEEL = M("metal", "#9aa3a8")
IRON = M("metal", "#4b5054")
BRASS = M("metal", "#b98a3a")
COPPER = M("metal", "#b8673a")
SOLE = M("rubber", "#17150f")


class Figure:
    def __init__(self, name):
        self.name = name
        self.roots = {}
        self.count = 0

    def root(self, part):
        if part not in self.roots:
            self.roots[part] = empty(f"{self.name}_{part}", Vector(), None, C)
        return self.roots[part]

    def _id(self, part):
        self.count += 1
        return f"{self.name}_{part}_{self.count}"

    def _turn(self, o, rot):
        if rot:
            o.rotation_euler = (rot[0], -rot[2], rot[1])
        return o

    def box(self, part, size, at, m, bevel=0.006, rot=None):
        return self._turn(box(self._id(part), (size[0], size[2], size[1]), gd(*at), m, self.root(part), C, bevel=bevel), rot)

    # Nichts Rundes: Alle Figuren sind eckig wie der Rest des Spiels. ball, cyl, ring, rod und cone bauen Kästen,
    # Rahmen und Pyramiden. Nur Sechsecke (seg=6: Schrauben, Waben) bleiben.
    def cyl(self, part, r, depth, at, m, axis='Y', seg=12, r2=None, rot=None):
        if seg == 6:
            return self._turn(cyl(self._id(part), r, depth, gd(*at), m, self.root(part), C,
                                  axis={'X': 'X', 'Y': 'Z', 'Z': 'Y'}[axis], seg=seg, r2=r2), rot)
        w = (r + r2) if r2 else 2 * r
        w *= 0.90
        size = {'X': (depth, w, w), 'Y': (w, depth, w), 'Z': (w, w, depth)}[axis]
        return self.box(part, size, at, m, min(0.008, min(size) * 0.16), rot)

    def ball(self, part, radii, at, m, seg=12, rings=8, rot=None):
        size = [r * 1.74 for r in radii]
        return self.box(part, size, at, m, min(0.014, min(size) * 0.18), rot)

    def ring(self, part, major, minor, at, m, axis='Z', seg=16, mseg=6, rot=None):
        """Eckiger Rahmen aus vier Leisten."""
        from mathutils import Euler
        w, r = minor * 1.7, major * 0.92
        for along, side in ((0, -1), (0, 1), (1, -1), (1, 1)):
            long = 2 * r + (w if along == 0 else -w)
            u, v = (0, side * r) if along == 0 else (side * r, 0)
            su, sv = (long, w) if along == 0 else (w, long)
            off = {'X': (0, u, v), 'Y': (u, 0, v), 'Z': (u, v, 0)}[axis]
            size = {'X': (w, su, sv), 'Y': (su, w, sv), 'Z': (su, sv, w)}[axis]
            if rot:
                turned = gd(*off)
                turned.rotate(Euler((rot[0], -rot[2], rot[1])))
                off = (turned.x, turned.z, -turned.y)
            o = self.box(part, size, [at[i] + off[i] for i in range(3)], m, 0.0, rot)
        return o

    def plate(self, part, pts, depth, z, m, bevel=0.0):
        """Vieleck in der XY-Ebene von Godot."""
        return prism(self._id(part), pts, depth, gd(0, 0, z), m, self.root(part), C, axis='Y', bevel=bevel)

    def side(self, part, pts, depth, x, m, bevel=0.0):
        """Vieleck (z, y) seitlich, depth entlang X."""
        return prism(self._id(part), [(-z, y) for z, y in pts], depth, gd(x, 0, 0), m, self.root(part), C, axis='X', bevel=bevel)

    def bar(self, part, a, b, w, d, m):
        return beam_between(self._id(part), gd(*a), gd(*b), w, d, m, self.root(part), C)

    def rod(self, part, a, b, r, m, seg=8):
        return beam_between(self._id(part), gd(*a), gd(*b), r * 1.8, r * 1.8, m, self.root(part), C)

    def cone(self, part, pts, at, m, seg=14):
        """Vierkantkörper um Y: [(halbe Breite, Höhe)]."""
        o = lathe(self._id(part), [(r * 1.27, y) for r, y in pts], gd(*at), m, self.root(part), C, seg=4, smooth=False)
        o.rotation_euler = (0, 0, math.pi / 4)
        return o

    # ---------------------------------------------------------------- Grundkörper
    def body(self, skin, top, pants, boots, under=None, sleeve="long", glove=None, belly=0.0, wide=0.0, belt=None, cuff=None, shin=None):
        self.skin = skin
        w = 0.45 + wide
        b, t = "Becken", "Rumpf"
        self.box(b, (0.35 + wide * 0.6, 0.21, 0.25 + belly * 0.5), (0, -0.015, 0), pants, 0.012)
        if belt:
            self.box(b, (0.365 + wide * 0.6, 0.045, 0.265 + belly * 0.8), (0, 0.055, -belly * 0.1), belt)
            self.box(b, (0.06, 0.05, 0.012), (0, 0.055, -0.138 - belly * 0.5), BRASS, 0.004)
        self.box(t, (w, 0.40, 0.265), (0, 0.225, 0), top, 0.018)
        if belly:
            # Bauch: eckig wie der Rest der Figur, unten am dicksten
            self.box(t, (w * 0.90, 0.215, 0.10 + belly * 1.1), (0, 0.120, -0.090 - belly * 0.45), under or top, 0.016)
            self.box(t, (w * 0.80, 0.300, 0.06 + belly * 0.7), (0, 0.150, -0.110 - belly * 0.22), under or top, 0.014)
        if under:
            self.plate(t, [(-0.055, 0.03), (0.055, 0.03), (0.095, 0.425), (-0.095, 0.425)], 0.014, -0.136 - belly * 0.35, under)
        self.box(t, (0.115, 0.08, 0.12), (0, 0.43, 0), skin)
        for s, n in ((-1, "L"), (1, "R")):
            o, u = "Oberarm" + n, "Unterarm" + n
            self.box(o, (0.152 + wide * 0.3, 0.05, 0.162), (0, 0.004, 0), top if sleeve != "bare" else skin, 0.014)
            self.box(o, (0.146 + wide * 0.3, 0.205, 0.152), (0, -0.090, 0), top if sleeve != "bare" else skin, 0.012)
            if sleeve == "long":
                self.box(u, (0.126, 0.178, 0.130), (0, -0.080, 0), top, 0.010)
                self.box(u, (0.134, 0.032, 0.138), (0, -0.158, 0), cuff or top, 0.006)
            else:
                self.box(u, (0.108, 0.178, 0.112), (0, -0.084, 0), skin, 0.010)
                if sleeve == "rolled":
                    self.box(u, (0.140, 0.040, 0.146), (0, -0.008, 0), cuff or top, 0.008)
            g = glove or skin
            self.box(u, (0.108, 0.102, 0.116), (0, -0.226, -0.005), g, 0.012)
            self.box(u, (0.034, 0.055, 0.040), (-s * 0.063, -0.214, -0.040), g, 0.006)
            for i in range(3):
                self.box(u, (0.110, 0.003, 0.004), (0, -0.252, -0.035 + i * 0.03), BLACK, 0)
            q, h = "Oberschenkel" + n, "Schienbein" + n
            self.box(q, (0.160, 0.36, 0.200), (0, -0.172, 0), pants, 0.014)
            self.box(h, (0.136, 0.28, 0.172), (0, -0.135, 0), shin or pants, 0.012)
            self.box(h, (0.150, 0.13, 0.190), (0, -0.300, -0.010), boots, 0.012)
            self.box(h, (0.152, 0.080, 0.270), (0, -0.366, -0.055), boots, 0.016)
            self.box(h, (0.158, 0.026, 0.280), (0, -0.408, -0.055), SOLE, 0.004)

    def head(self, nose="normal", jaw=1.0, ears=True):
        k, s = "Kopf", self.skin
        self.box(k, (0.236, 0.232, 0.219), (0, 0.156, 0), s, 0.012)
        self.box(k, (0.172 * jaw, 0.060, 0.186), (0, 0.052, -0.020), s, 0.012)
        if nose == "normal":
            self.box(k, (0.038, 0.042, 0.038), (0, 0.143, -0.122), s, 0.008)
        elif nose == "big":
            self.box(k, (0.050, 0.060, 0.050), (0, 0.140, -0.126), s, 0.014)
        elif nose == "hook":
            self.box(k, (0.032, 0.045, 0.034), (0, 0.155, -0.122), s, 0.006)
            self.box(k, (0.036, 0.022, 0.046), (0, 0.124, -0.130), s, 0.006)
        elif nose == "small":
            self.box(k, (0.030, 0.028, 0.028), (0, 0.138, -0.118), s, 0.007)
        if ears:
            for x in (-1, 1):
                self.box(k, (0.026, 0.058, 0.046), (x * 0.124, 0.150, 0.012), s, 0.007)

    def hair(self, style, m):
        k = "Kopf"
        if style in ("short", "side", "slick", "pomp"):
            self.box(k, (0.246, 0.060, 0.246), (0, 0.262, 0.006), m, 0.018)
            self.box(k, (0.246, 0.130, 0.040), (0, 0.200, 0.108), m, 0.012)
            for x in (-1, 1):
                self.box(k, (0.018, 0.070, 0.130), (x * 0.122, 0.222, 0.040), m, 0.006)
        if style == "side":
            self.box(k, (0.170, 0.040, 0.060), (0.035, 0.262, -0.100), m, 0.016, (0, 0, -0.18))
        if style == "pomp":
            self.ball(k, (0.112, 0.060, 0.085), (0, 0.300, -0.070), m, 14, 8)
            self.ball(k, (0.100, 0.050, 0.110), (0, 0.292, 0.030), m, 14, 8)
        if style == "bun":
            self.box(k, (0.248, 0.066, 0.246), (0, 0.258, 0.006), m, 0.022)
            self.box(k, (0.248, 0.150, 0.044), (0, 0.190, 0.106), m, 0.014)
            for x in (-1, 1):
                self.box(k, (0.020, 0.110, 0.150), (x * 0.122, 0.205, 0.030), m, 0.008)
        if style == "long":
            self.box(k, (0.250, 0.066, 0.248), (0, 0.260, 0.006), m, 0.022)
            self.box(k, (0.252, 0.340, 0.050), (0, 0.110, 0.118), m, 0.018)
            for x in (-1, 1):
                self.box(k, (0.026, 0.290, 0.140), (x * 0.130, 0.130, 0.040), m, 0.010)
                self.box(k, (0.030, 0.230, 0.040), (x * 0.124, 0.150, -0.075), m, 0.010)

    def beard(self, style, m):
        k = "Kopf"
        if style in ("full", "long", "forked"):
            self.box(k, (0.196, 0.075, 0.110), (0, 0.040, -0.070), m, 0.018)
            for x in (-1, 1):
                self.box(k, (0.034, 0.110, 0.090), (x * 0.106, 0.090, -0.055), m, 0.010)
        if style == "long":
            self.plate(k, [(-0.092, 0.050), (0.092, 0.050), (0.060, -0.080), (0.0, -0.140), (-0.060, -0.080)], 0.060, -0.095, m, 0.012)
        if style == "forked":
            for x in (-1, 1):
                self.bar(k, (x * 0.045, 0.030, -0.100), (x * 0.070, -0.110, -0.110), 0.055, 0.045, m)
                self.ring(k, 0.030, 0.008, (x * 0.061, -0.060, -0.107), GOLD, 'Y', 10, 5)
        if style in ("full", "long", "forked", "moustache", "walrus"):
            for x in (-1, 1):
                self.box(k, (0.052, 0.018, 0.018), (x * 0.026, 0.113, -0.122), m, 0.006, (0, 0, -x * 0.25))
        if style in ("moustache",):
            for x in (-1, 1):
                self.ring(k, 0.014, 0.006, (x * 0.062, 0.114, -0.122), m, 'Z', 12, 5)
        if style == "walrus":
            for x in (-1, 1):
                self.bar(k, (x * 0.040, 0.112, -0.122), (x * 0.062, 0.062, -0.116), 0.026, 0.022, m)

    # ---------------------------------------------------------------- Kleidung
    def coat(self, m, lining=None, collar=True, open_front=True, length=0.40):
        """Mantel: Seitenteile gehen mit den Oberschenkeln mit, hinten hängen Schöße (beweglich)."""
        t = "Rumpf"
        for x in (-1, 1):
            if open_front:
                self.plate(t, [(x * 0.075, 0.03), (x * 0.115, 0.425), (x * 0.236, 0.425), (x * 0.240, 0.02)], 0.016, -0.143, m)
                self.plate(t, [(x * 0.050, 0.10), (x * 0.105, 0.430), (x * 0.170, 0.430), (x * 0.150, 0.330), (x * 0.085, 0.10)], 0.012, -0.154, lining or m)
            q = "OberschenkelL" if x < 0 else "OberschenkelR"
            self.box(q, (0.030, length, 0.235), (x * 0.090, -length * 0.5 + 0.06, 0.010), m, 0.008)
            self.box(q, (0.080, length, 0.026), (x * 0.055, -length * 0.5 + 0.06, -0.108), m, 0.008, (0, 0, x * 0.05))
        if collar:
            self.box(t, (0.250, 0.070, 0.050), (0, 0.440, 0.100), lining or m, 0.012)
            for x in (-1, 1):
                self.box(t, (0.050, 0.070, 0.170), (x * 0.115, 0.440, 0.020), lining or m, 0.012, (0, 0, -x * 0.20))
        for n, x in (("SchossL", -1), ("SchossR", 1)):
            self.plate(n, [(-0.095, 0.02), (0.095, 0.02), (0.108, -length - 0.02), (0.020 * x, -length - 0.05), (-0.104, -length - 0.02)], 0.026, 0.0, m, 0.004)

    def apron(self, m, strap, bib=True, belly=0.0):
        t = "Rumpf"
        if bib:
            self.box(t, (0.270, 0.300, 0.016), (0, 0.190, -0.146 - belly * 0.7), m, 0.008)
            for x in (-1, 1):
                self.bar(t, (x * 0.110, 0.330, -0.146 - belly * 0.6), (x * 0.105, 0.435, -0.060), 0.030, 0.012, strap)
        self.box("Becken", (0.320, 0.170, 0.018), (0, -0.030, -0.140 - belly * 0.3), m, 0.008)
        self.box("Becken", (0.372, 0.030, 0.275), (0, 0.062, 0), strap, 0.004)
        for q in ("OberschenkelL", "OberschenkelR"):
            self.box(q, (0.158, 0.200, 0.014), (0, -0.090, -0.112), m, 0.006)

    def overall(self, m, strap):
        t = "Rumpf"
        self.box(t, (0.300, 0.240, 0.018), (0, 0.150, -0.144), m, 0.008)
        self.box(t, (0.462, 0.090, 0.278), (0, 0.060, 0), m, 0.012)
        self.box(t, (0.110, 0.070, 0.014), (0, 0.190, -0.156), strap, 0.006)
        for x in (-1, 1):
            self.bar(t, (x * 0.115, 0.260, -0.144), (x * 0.130, 0.430, -0.120), 0.042, 0.014, strap)
            self.bar(t, (x * 0.130, 0.428, -0.125), (x * 0.130, 0.428, 0.130), 0.042, 0.014, strap)
            self.bar(t, (x * 0.130, 0.430, 0.135), (x * 0.060, 0.120, 0.142), 0.042, 0.014, strap)
            self.cyl(t, 0.014, 0.012, (x * 0.115, 0.256, -0.158), BRASS, 'Z', 10)

    def suit(self, m, lapel, shirt, tie=None, bow=None):
        t = "Rumpf"
        self.plate(t, [(-0.030, 0.12), (0.030, 0.12), (0.090, 0.425), (-0.090, 0.425)], 0.014, -0.139, shirt)
        for x in (-1, 1):
            self.plate(t, [(x * 0.008, 0.10), (x * 0.090, 0.428), (x * 0.165, 0.428), (x * 0.185, 0.330), (x * 0.140, 0.320), (x * 0.060, 0.09)], 0.012, -0.146, lapel)
            self.plate(t, [(x * 0.010, 0.415), (x * 0.062, 0.400), (x * 0.052, 0.452)], 0.012, -0.075, shirt)
        self.box(t, (0.140, 0.060, 0.140), (0, 0.432, 0.003), shirt, 0.008)
        for y in (0.095, 0.050):
            self.cyl(t, 0.011, 0.010, (0.018, y, -0.142), BRASS, 'Z', 10)
        if tie:
            self.box(t, (0.044, 0.040, 0.030), (0, 0.405, -0.085), tie, 0.008)
            self.plate(t, [(-0.016, 0.395), (0.016, 0.395), (0.032, 0.170), (0, 0.130), (-0.032, 0.170)], 0.012, -0.152, tie)
        if bow:
            for x in (-1, 1):
                self.plate(t, [(0, 0.408), (x * 0.085, 0.445), (x * 0.085, 0.365), (0, 0.396)], 0.030, -0.105, bow, 0.004)
            self.box(t, (0.030, 0.034, 0.040), (0, 0.403, -0.105), bow, 0.008)
        for u in ("UnterarmL", "UnterarmR"):
            self.box(u, (0.122, 0.022, 0.126), (0, -0.180, 0), shirt, 0.004)

    def goggles(self, m, lens, y=0.180, z=-0.122, r=0.036, strap=None):
        k = "Kopf"
        for x in (-1, 1):
            self.cyl(k, r, 0.026, (x * 0.052, y, z), m, 'Z', 14)
            self.cyl(k, r * 0.78, 0.030, (x * 0.052, y, z - 0.001), lens, 'Z', 14)
        self.box(k, (0.030, 0.012, 0.014), (0, y, z), m, 0.003)
        if strap:
            self.box(k, (0.252, 0.026, 0.236), (0, y, 0.004), strap, 0.006)

    def watch(self, part, at, m=None):
        self.cyl(part, 0.021, 0.010, at, m or GOLD, 'Z', 14)
        self.cyl(part, 0.016, 0.012, at, WHITE, 'Z', 14)

    def shells(self, part, a, b, n, m=None, cap=None):
        for i in range(n):
            u = i / max(1, n - 1)
            p = [a[j] + (b[j] - a[j]) * u for j in range(3)]
            self.cyl(part, 0.013, 0.050, p, m or M("nylon", "#a8322a"), 'Y', 8)
            self.cyl(part, 0.014, 0.014, (p[0], p[1] - 0.022, p[2]), cap or BRASS, 'Y', 8)


def skin(c):
    return M("skin", c)


# =================================================================== Schwarzmarkt
def kraehe():
    """Corvus Nachtweyh: Kapuze, Schnabelmaske, Krähenfedern, Trödel und Laterne auf dem Rücken."""
    f = Figure("kraehe")
    cloth, dark, strap = M("wool", "#2b332f"), M("wool", "#1a1f1e"), M("leather", "#6b4524")
    feather, bone = M("hair", "#14161d"), M("neutral", "#cbbf9f")
    f.body(skin("#b98a6b"), cloth, dark, M("leather", "#33251a"), under=dark, glove=M("leather", "#2a2320"), belt=strap, wide=0.02)
    f.head(ears=False)
    f.coat(cloth, dark, collar=False, length=0.52)
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.172, 0.180, 0.165), (0, 0.185, 0.035), cloth, 16, 10)
    f.ball(k, (0.120, 0.090, 0.120), (0, 0.310, 0.075), cloth, 12, 8)
    for x in (-1, 1):
        f.box(k, (0.036, 0.250, 0.090), (x * 0.140, 0.160, -0.075), dark, 0.014, (0, 0, x * 0.10))
    f.box(k, (0.250, 0.040, 0.100), (0, 0.300, -0.080), dark, 0.014, (0.25, 0, 0))
    f.box(t, (0.340, 0.080, 0.300), (0, 0.430, 0.010), dark, 0.030)
    # Schnabelmaske aus Leder, Augen frei
    f.box(k, (0.226, 0.100, 0.050), (0, 0.092, -0.104), strap, 0.016)
    f.side(k, [(-0.110, 0.140), (-0.110, 0.055), (-0.190, 0.060), (-0.255, 0.030), (-0.190, 0.115)], 0.060, 0, strap, 0.010)
    for x in (-1, 1):
        for i in range(3):
            f.cyl(k, 0.007, 0.008, (x * 0.034, 0.110 - i * 0.012, -0.140 - i * 0.024), BRASS, 'X', 8)
    # Federkragen
    for i in range(13):
        a = math.pi * (i / 12.0) - math.pi / 2
        x, z = math.sin(a) * 0.235, math.cos(a) * 0.150
        f.bar(t, (x * 0.80, 0.440, z), (x * 1.18, 0.300 - 0.03 * (i % 2), z * 1.25), 0.070, 0.016, feather)
    # Kiepe mit Kram
    f.box(t, (0.380, 0.360, 0.180), (0, 0.250, 0.250), M("leather", "#4b3320"), 0.024)
    f.box(t, (0.400, 0.030, 0.200), (0, 0.330, 0.250), strap, 0.006)
    f.box(t, (0.400, 0.030, 0.200), (0, 0.170, 0.250), strap, 0.006)
    f.cyl(t, 0.075, 0.460, (0, 0.500, 0.250), M("wool", "#6a3f35"), 'X', 14)
    for x in (-0.14, 0.14):
        f.ring(t, 0.077, 0.010, (x, 0.500, 0.250), strap, 'X', 14, 5)
    f.rod(t, (-0.12, 0.42, 0.33), (-0.20, 0.86, 0.30), 0.014, M("hair", "#7a5a34"))
    f.cyl(t, 0.034, 0.200, (0.09, 0.640, 0.300), M("neutral", "#b8a888"), 'Y', 10, rot=(0.2, 0, -0.3))
    f.cyl(t, 0.060, 0.080, (0.235, 0.250, 0.260), COPPER, 'Y', 12, r2=0.070)
    f.ring(t, 0.040, 0.007, (0.235, 0.310, 0.260), IRON, 'X', 12, 5)
    f.rod(t, (0.15, 0.50, 0.30), (0.33, 0.74, 0.10), 0.012, IRON)
    for x in (-1, 1):
        f.bar(t, (x * 0.140, 0.440, 0.110), (x * 0.150, 0.420, -0.155), 0.050, 0.014, strap)
        f.bar(t, (x * 0.150, 0.420, -0.158), (x * 0.170, 0.080, -0.158), 0.050, 0.014, strap)
        f.box(t, (0.062, 0.050, 0.012), (x * 0.158, 0.270, -0.170), BRASS, 0.004)
    for i in range(3):
        f.ball(t, (0.020, 0.020, 0.018), (-0.06 + i * 0.06, 0.200 - 0.02 * (i % 2), -0.160), bone, 8, 6)
    n = "Laterne"
    f.ring(n, 0.022, 0.005, (0, -0.020, 0), IRON, 'Z', 10, 5)
    f.cone(n, [(0.012, -0.040), (0.055, -0.075), (0.055, -0.085)], (0, 0, 0), IRON, 10)
    f.cyl(n, 0.036, 0.090, (0, -0.130, 0), M("glow", "#ffb84a"), 'Y', 10)
    for i in range(4):
        a = i * math.pi / 2 + 0.78
        f.rod(n, (math.cos(a) * 0.046, -0.085, math.sin(a) * 0.046), (math.cos(a) * 0.046, -0.180, math.sin(a) * 0.046), 0.005, IRON, 6)
    f.cyl(n, 0.056, 0.016, (0, -0.186, 0), IRON, 'Y', 10)


def motte():
    """Mutter Motte: Pelzkragen, Schleier, Linsenbrille, Mottenbrosche."""
    f = Figure("motte")
    dress, fur, lace = M("wool", "#4a3350"), M("hair", "#a08d78"), M("knit", "#d8c9a8")
    f.body(skin("#dcb8a0"), dress, dress, M("leather", "#2d1f2c"), under=lace, cuff=lace, glove=M("knit", "#7d6a86"), wide=0.02, shin=dress)
    f.head("hook")
    f.hair("bun", M("hair", "#c9c4bd"))
    f.coat(dress, lace, collar=False, open_front=False, length=0.60)
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.090, 0.075, 0.085), (0, 0.345, 0.050), M("hair", "#c9c4bd"), 14, 8)
    for x in (-1, 1):
        f.rod(k, (x * 0.02, 0.32, 0.05), (x * 0.16, 0.44, 0.02), 0.006, BRASS, 6)
        f.ball(k, (0.014, 0.014, 0.014), (x * 0.16, 0.44, 0.02), M("glow", "#c7ff7a"), 8, 6)
    for i in range(9):
        a = math.pi * 2 * i / 9
        f.ball(t, (0.075, 0.050, 0.060), (math.sin(a) * 0.185, 0.425 + 0.012 * (i % 2), math.cos(a) * 0.125), fur, 8, 6)
    # Schultertuch
    f.plate(t, [(-0.245, 0.400), (0.245, 0.400), (0.120, 0.180), (0.0, 0.060), (-0.120, 0.180)], 0.016, 0.146, lace)
    for x in (-1, 1):
        f.plate(t, [(x * 0.240, 0.410), (x * 0.090, 0.420), (x * 0.020, 0.240), (x * 0.150, 0.260)], 0.014, -0.148, lace)
    # Brosche: Motte
    for x in (-1, 1):
        f.plate(t, [(0, 0.290), (x * 0.075, 0.330), (x * 0.085, 0.280), (x * 0.030, 0.255)], 0.010, -0.162, M("metal", "#caa45a"))
        f.plate(t, [(0, 0.265), (x * 0.050, 0.262), (x * 0.040, 0.225)], 0.010, -0.162, M("metal", "#8a6f9a"))
        f.ball(t, (0.009, 0.009, 0.006), (x * 0.052, 0.297, -0.168), M("glow", "#c7ff7a"), 8, 6)
    f.ball(t, (0.010, 0.038, 0.010), (0, 0.268, -0.166), BLACK, 8, 6)
    # Brille mit Klapplinsen
    for x in (-1, 1):
        f.ring(k, 0.040, 0.005, (x * 0.051, 0.178, -0.124), BRASS, 'Z', 18, 5)
    f.ring(k, 0.026, 0.004, (0.100, 0.215, -0.120), BRASS, 'Z', 14, 5)
    f.ring(k, 0.022, 0.004, (0.130, 0.170, -0.112), COPPER, 'Z', 14, 5)
    f.cyl(k, 0.022, 0.004, (0.100, 0.215, -0.120), M("gloss", "#9ad8c0"), 'Z', 14)
    f.cyl(k, 0.018, 0.004, (0.130, 0.170, -0.112), M("gloss", "#d88aa8"), 'Z', 14)
    f.rod(k, (-0.012, 0.178, -0.124), (0.012, 0.178, -0.124), 0.004, BRASS, 6)
    # Gürtel mit Döschen
    f.box("Becken", (0.372, 0.040, 0.275), (0, 0.062, 0), M("leather", "#3a2530"), 0.004)
    for i, c in enumerate(("#7fae5a", "#c2577a", "#4f8fb0", "#d9b24a")):
        f.cyl("Becken", 0.024, 0.060, (-0.135 + i * 0.090, 0.030, -0.150), M("gloss", c), 'Y', 10)
        f.cyl("Becken", 0.020, 0.016, (-0.135 + i * 0.090, 0.066, -0.150), BRASS, 'Y', 10)


def qualm():
    """Doktor Qualm: Gasmaske, fleckiger Kittel, leuchtende Kanister auf dem Rücken."""
    f = Figure("qualm")
    white, rubber, glow = M("cotton", "#cfd0bd"), M("rubber", "#1f2a24"), M("glow", "#8dff5a")
    f.body(skin("#c9b48e"), white, M("cotton", "#3f463e"), M("rubber", "#23302a"), under=M("knit", "#54622f"), glove=M("rubber", "#d0a024"))
    f.head(ears=False)
    f.coat(white, white, length=0.46)
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.244, 0.215, 0.070), (0, 0.135, -0.090), rubber, 0.030)
    for x in (-1, 1):
        f.cyl(k, 0.044, 0.030, (x * 0.055, 0.182, -0.130), IRON, 'Z', 16)
        f.cyl(k, 0.036, 0.034, (x * 0.055, 0.182, -0.131), glow, 'Z', 16)
        f.cyl(k, 0.038, 0.060, (x * 0.085, 0.070, -0.125), IRON, 'Z', 14, rot=(0, x * 0.55, 0))
        f.cyl(k, 0.030, 0.066, (x * 0.087, 0.070, -0.127), M("rubber", "#0f1411"), 'Z', 14, rot=(0, x * 0.55, 0))
        f.box(k, (0.250, 0.024, 0.230), (0, 0.120 + (x + 1) * 0.055, 0.010), rubber, 0.006)
    f.cyl(k, 0.032, 0.040, (0, 0.078, -0.140), IRON, 'Z', 14)
    for i in range(9):
        a = i / 9 * math.tau
        f.bar(k, (math.cos(a) * 0.05, 0.250, math.sin(a) * 0.05), (math.cos(a) * 0.17, 0.350 + 0.03 * (i % 3), math.sin(a) * 0.15 + 0.02), 0.045, 0.040, M("hair", "#e8e6dc"))
    # Kanister
    for x in (-1, 1):
        f.cyl(t, 0.075, 0.300, (x * 0.090, 0.230, 0.225), M("gloss", "#3c6a3a"), 'Y', 14)
        f.cyl(t, 0.077, 0.050, (x * 0.090, 0.230, 0.225), glow, 'Y', 14)
        f.cone(t, [(0.075, 0.0), (0.040, 0.050), (0.018, 0.060), (0.018, 0.090)], (x * 0.090, 0.380, 0.225), IRON, 14)
        f.rod(t, (x * 0.090, 0.465, 0.225), (x * 0.130, 0.480, 0.060), 0.013, rubber)
        f.rod(t, (x * 0.130, 0.480, 0.060), (x * 0.150, 0.330, -0.150), 0.013, rubber)
    f.box(t, (0.330, 0.040, 0.150), (0, 0.130, 0.190), IRON, 0.006)
    # Flecken, Stifte, Reagenzgläser
    for i, (x, y, r) in enumerate(((0.16, 0.10, 0.030), (-0.17, 0.16, 0.022), (0.20, 0.24, 0.018))):
        f.cyl(t, r, 0.004, (x, y, -0.153), M("cotton", ("#7c8f3a", "#8a5a34", "#5f7f3f")[i]), 'Z', 12)
    f.box(t, (0.085, 0.070, 0.016), (-0.165, 0.290, -0.156), white, 0.004)
    for i, c in enumerate(("#8dff5a", "#ff6ad0", "#5ad8ff")):
        f.cyl(t, 0.010, 0.080, (-0.190 + i * 0.026, 0.325, -0.160), M("glow", c), 'Y', 8)


def silas():
    """Silas Siebenfinger: breiter Hut, langer Mantel voller Uhren, Goldzahn."""
    f = Figure("silas")
    coat, lining = M("wool", "#4c2f22"), M("cotton", "#7a1f2d")
    f.body(skin("#a8714d"), coat, M("wool", "#26232a"), M("leather", "#4a2c1a"), under=M("cotton", "#d6c49c"), belt=M("leather", "#2a1a12"), glove=None)
    f.head("hook", 0.92)
    f.hair("long", M("hair", "#1d1716"))
    f.beard("moustache", M("hair", "#1d1716"))
    f.box("Kopf", (0.030, 0.050, 0.034), (0, 0.020, -0.105), M("hair", "#1d1716"), 0.008)
    f.coat(coat, lining, length=0.58)
    k, t = "Kopf", "Rumpf"
    felt = M("wool", "#2c1d17")
    f.cone(k, [(0.150, 0.0), (0.270, 0.014), (0.275, 0.022), (0.150, 0.026), (0.140, 0.050), (0.120, 0.150), (0.085, 0.172), (0.0, 0.160)], (0, 0.262, 0.010), felt, 20)
    f.cone(k, [(0.142, 0.026), (0.137, 0.062), (0.130, 0.062), (0.130, 0.026)], (0, 0.262, 0.010), lining, 20)
    f.bar(k, (0.120, 0.300, 0.020), (0.200, 0.480, 0.100), 0.040, 0.008, M("hair", "#2f6f63"))
    f.ball(k, (0.030, 0.012, 0.006), (0.020, 0.086, -0.120), GOLD, 8, 6)
    f.ring(k, 0.014, 0.004, (-0.134, 0.115, 0.012), GOLD, 'X', 10, 5)
    # Uhren und Ketten im Mantelfutter
    for x in (-1, 1):
        for i in range(4):
            f.watch(t, (x * (0.130 + 0.014 * (i % 2)), 0.360 - i * 0.075, -0.166), (GOLD, STEEL, COPPER, GOLD)[i])
    f.ring(t, 0.110, 0.007, (0, 0.360, -0.110), GOLD, 'Z', 20, 5, rot=(-0.35, 0, 0))
    # Sieben Finger: Ringe an der einen, zwei Metallfinger an der anderen Hand
    for i in range(3):
        f.ring("UnterarmR", 0.016, 0.006, (0.058, -0.262, -0.038 + i * 0.034), GOLD, 'X', 10, 5)
    for i in range(2):
        f.box("UnterarmL", (0.022, 0.060, 0.022), (0.0, -0.290, -0.035 + i * 0.045), STEEL, 0.006)
    n = "Uhrkette"
    for i in range(3):
        f.rod(n, ((i - 1) * 0.050, 0, 0), ((i - 1) * 0.056, -0.060 - i * 0.025, -0.004), 0.004, GOLD, 6)
        f.watch(n, ((i - 1) * 0.056, -0.080 - i * 0.025, -0.006), (STEEL, GOLD, COPPER)[i])


# =================================================================== Lieferwagen
def eisenzoll():
    """Olga Eisenzoll: Ledermantel, Schirmmütze, Augenklappe, Stahlkiefer."""
    f = Figure("eisenzoll")
    coat, fur, red = M("leather", "#24282b"), M("hair", "#5a5148"), M("wool", "#8a1f22")
    f.body(skin("#e0b496"), coat, M("wool", "#39404a"), M("leather", "#17181a"), under=red, glove=M("leather", "#141416"), belt=M("leather", "#5a3a22"), wide=0.03)
    f.head("small")
    f.hair("bun", M("hair", "#d8c07a"))
    f.coat(coat, fur, length=0.50)
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.182, 0.066, 0.130), (0, 0.050, -0.052), STEEL, 0.012)
    for x in (-1, 1):
        f.cyl(k, 0.014, 0.012, (x * 0.093, 0.060, -0.060), IRON, 'X', 10)
        f.bar(k, (x * 0.135, 0.180, 0.080), (x * 0.150, -0.080, 0.060), 0.050, 0.046, M("hair", "#d8c07a"))
        f.box(t, (0.120, 0.026, 0.150), (x * 0.205, 0.440, 0), red, 0.006)
        for i in range(3):
            f.cyl(t, 0.010, 0.010, (x * 0.205, 0.456, -0.045 + i * 0.045), GOLD, 'Y', 8)
    f.box(k, (0.066, 0.052, 0.012), (-0.051, 0.178, -0.122), BLACK, 0.012)
    f.bar(k, (-0.120, 0.215, -0.095), (0.120, 0.150, -0.110), 0.012, 0.006, BLACK)
    # Schirmmütze
    f.box(k, (0.262, 0.046, 0.250), (0, 0.268, 0.004), red, 0.012)
    f.cone(k, [(0.138, 0.0), (0.185, 0.050), (0.180, 0.070), (0.0, 0.082)], (0, 0.288, 0.010), coat, 18)
    f.box(k, (0.210, 0.014, 0.090), (0, 0.252, -0.150), M("gloss", "#101113"), 0.006, (0.30, 0, 0))
    f.ball(k, (0.026, 0.026, 0.010), (0, 0.300, -0.150), GOLD, 10, 6)
    # Zollbuch am Gürtel, Kette mit Schlüsseln
    f.box("Becken", (0.050, 0.150, 0.110), (0.205, 0.000, -0.020), M("leather", "#6a2f22"), 0.008)
    f.box("Becken", (0.040, 0.140, 0.100), (0.210, 0.000, -0.020), WHITE, 0.002)
    f.bar(t, (-0.180, 0.420, -0.158), (0.180, 0.060, -0.162), 0.046, 0.014, M("leather", "#5a3a22"))
    n = "Schluessel"
    f.ring(n, 0.030, 0.005, (0, -0.030, 0), IRON, 'Z', 14, 5)
    for i in range(4):
        a = -0.6 + i * 0.4
        f.rod(n, (math.sin(a) * 0.03, -0.055, 0), (math.sin(a) * 0.075, -0.145, 0), 0.006, (BRASS, STEEL, COPPER, BRASS)[i], 6)
        f.box(n, (0.024, 0.016, 0.008), (math.sin(a) * 0.075 + 0.010, -0.140, 0), (BRASS, STEEL, COPPER, BRASS)[i], 0.002)


def vito():
    """Vito Handschlag: Nadelstreifen, Fedora, Zigarre, Ringe."""
    f = Figure("vito")
    suit, dark = M("wool", "#33364a"), M("wool", "#22243a")
    f.body(skin("#c48a62"), suit, suit, M("leather", "#e8e2d4"), belly=0.05, wide=0.05, cuff=dark)
    f.head("big", 1.1)
    f.hair("slick", M("hair", "#1b1716"))
    f.box("Kopf", (0.090, 0.014, 0.014), (0, 0.112, -0.122), M("hair", "#1b1716"), 0.005)
    f.suit(suit, dark, M("cotton", "#7e1d2c"), tie=M("cotton", "#e8c25a"))
    k, t = "Kopf", "Rumpf"
    felt, band = M("wool", "#2a2c3e"), M("cotton", "#e8c25a")
    f.cone(k, [(0.140, 0.0), (0.205, 0.006), (0.210, 0.016), (0.140, 0.020), (0.132, 0.080), (0.122, 0.130), (0.060, 0.120), (0.0, 0.110)], (0, 0.258, 0.006), felt, 18)
    f.cone(k, [(0.142, 0.018), (0.137, 0.050), (0.128, 0.050), (0.128, 0.018)], (0, 0.258, 0.006), band, 18)
    f.rod(k, (0.030, 0.088, -0.118), (0.055, 0.080, -0.210), 0.012, M("leather", "#5a3520"), 10)
    f.rod(k, (0.055, 0.080, -0.210), (0.058, 0.079, -0.222), 0.012, M("glow", "#ff6a2a"), 10)
    for x in (-1, 1):
        for i in range(4):
            f.box(t, (0.004, 0.330, 0.004), (x * (0.175 + i * 0.016), 0.210, -0.137), M("wool", "#a9adc4"), 0)
        for i in range(3):
            f.ring("UnterarmR" if x > 0 else "UnterarmL", 0.017, 0.007, (0, -0.268, -0.040 + i * 0.034), GOLD, 'X', 10, 5)
    f.plate(t, [(0.130, 0.300), (0.200, 0.300), (0.190, 0.335), (0.165, 0.320), (0.145, 0.340)], 0.010, -0.152, band)
    f.ring(t, 0.090, 0.006, (0, 0.350, -0.120), GOLD, 'Z', 20, 5, rot=(-0.3, 0, 0))


# =================================================================== County Guns
def donnerhall():
    """Magnus Donnerhall: roter Gabelbart, Patronengurte, Stahlarm, Schweißerbrille."""
    f = Figure("donnerhall")
    hair = M("hair", "#b5471f")
    f.body(skin("#d99a74"), M("cotton", "#3d4a35"), M("denim", "#33404f"), M("leather", "#3a2618"), sleeve="bare", belly=0.03, wide=0.07, belt=M("leather", "#4a2e1a"))
    f.head("big", 1.1)
    f.beard("forked", hair)
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.248, 0.030, 0.246), (0, 0.262, 0.006), M("leather", "#2d2018"), 0.006)
    f.goggles(IRON, M("gloss", "#e08a2a"), 0.262, -0.128, 0.036)
    for x in (-1, 1):
        f.box(k, (0.022, 0.120, 0.080), (x * 0.122, 0.170, -0.040), hair, 0.008)
    f.cone(k, [(0.060, 0.0), (0.055, 0.03), (0.075, 0.09), (0.030, 0.12)], (0, 0.270, 0.060), hair, 10)
    # Lederweste
    vest = M("leather", "#5b3a22")
    for x in (-1, 1):
        f.plate(t, [(x * 0.085, 0.02), (x * 0.120, 0.428), (x * 0.262, 0.428), (x * 0.268, 0.02)], 0.020, -0.146, vest, 0.004)
        f.box(t, (0.024, 0.400, 0.280), (x * 0.262, 0.222, 0), vest, 0.008)
    f.box(t, (0.530, 0.400, 0.022), (0, 0.222, 0.140), vest, 0.008)
    f.plate(t, [(-0.10, 0.36), (0.10, 0.36), (0.13, 0.24), (0.0, 0.10), (-0.13, 0.24)], 0.010, 0.156, M("leather", "#d8b36a"))
    # Kreuzgurte mit Patronen
    for x in (-1, 1):
        f.bar(t, (x * 0.200, 0.420, -0.168), (-x * 0.200, 0.040, -0.172), 0.060, 0.014, M("leather", "#2f1f14"))
        f.shells(t, (x * 0.165, 0.360, -0.186), (-x * 0.165, 0.080, -0.188), 9)
    # Stahlarm links
    u = "UnterarmL"
    for i in range(3):
        f.box(u, (0.128, 0.050, 0.134), (0, -0.030 - i * 0.056, 0), (STEEL, IRON, STEEL)[i], 0.010)
        f.cyl(u, 0.012, 0.140, (0, -0.030 - i * 0.056, 0), BRASS, 'X', 8)
    f.box(u, (0.124, 0.110, 0.130), (0, -0.226, -0.005), IRON, 0.014)
    for i in range(3):
        f.box(u, (0.130, 0.018, 0.020), (0, -0.272, -0.040 + i * 0.034), STEEL, 0.004)
    f.box("OberarmL", (0.170, 0.070, 0.176), (0, -0.165, 0), IRON, 0.012)
    f.ring("OberarmR", 0.082, 0.010, (0, -0.110, 0), M("neutral", "#1f3f5f"), 'Y', 14, 5)


def ruth():
    """Ruth Kaliber: Silberzopf, Poncho, rotes Stirnband, Schießbrille, Patronen im Gürtel."""
    f = Figure("ruth")
    poncho, stripe = M("wool", "#7a4b2c"), M("wool", "#d9b46a")
    silver = M("hair", "#c3c7c9")
    f.body(skin("#b87f5c"), M("denim", "#3f5a74"), M("leather", "#4b3524"), M("leather", "#6b3f22"), belt=M("leather", "#2f2016"), glove=M("leather", "#7a5638"))
    f.head("small")
    f.hair("side", silver)
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.252, 0.034, 0.250), (0, 0.240, 0.004), M("cotton", "#b3262a"), 0.006)
    f.box(k, (0.040, 0.050, 0.030), (0.080, 0.232, 0.130), M("cotton", "#b3262a"), 0.008)
    f.goggles(M("nylon", "#24282a"), M("gloss", "#e6b52a"), 0.179, -0.122, 0.036)
    f.bar(k, (0.045, 0.225, 0.120), (0.060, 0.080, 0.150), 0.060, 0.050, silver)
    # Poncho
    f.cone(t, [(0.300, 0.120), (0.292, 0.150), (0.240, 0.360), (0.130, 0.445), (0.100, 0.455)], (0, 0, 0), poncho, 18)
    f.cone(t, [(0.300, 0.165), (0.283, 0.205), (0.270, 0.205), (0.280, 0.165)], (0, 0.006, 0), stripe, 18)
    f.cone(t, [(0.272, 0.265), (0.262, 0.285), (0.250, 0.285), (0.250, 0.265)], (0, 0.004, 0), stripe, 18)
    for i in range(18):
        a = i / 18 * math.tau
        f.bar(t, (math.cos(a) * 0.296, 0.125, math.sin(a) * 0.296), (math.cos(a) * 0.302, 0.085, math.sin(a) * 0.302), 0.012, 0.012, stripe)
    f.shells("Becken", (-0.155, 0.055, -0.150), (0.155, 0.055, -0.150), 9, M("nylon", "#2e6b46"))
    for x in (-1, 1):
        f.box("Becken", (0.050, 0.150, 0.110), (x * 0.205, -0.030, 0.010), M("leather", "#5a3a22"), 0.012)
        f.box("Becken", (0.040, 0.075, 0.046), (x * 0.212, 0.065, 0.030), M("hair", "#6a3f24"), 0.010, (0.3, 0, 0))
    f.plate(t, [(-0.030, 0.36), (0.030, 0.36), (0.040, 0.31), (0, 0.27), (-0.040, 0.31)], 0.014, -0.236, STEEL)


# =================================================================== Kleidung
def seidenstich():
    """Madame Seidenstich: Turmfrisur mit Nadeln, Maßband, Schere, Korsett."""
    f = Figure("seidenstich")
    silk, black, ivory = M("cotton", "#5b2a63"), M("cotton", "#1f1a26"), M("cotton", "#e9dcc6")
    f.body(skin("#ecc9b2"), silk, black, M("leather", "#2a1420"), cuff=ivory, glove=ivory, wide=-0.03, shin=black)
    f.head("small", 0.9)
    f.hair("bun", M("hair", "#2a1b2f"))
    k, t = "Kopf", "Rumpf"
    f.cone(k, [(0.110, 0.0), (0.125, 0.06), (0.095, 0.15), (0.110, 0.21), (0.060, 0.28), (0.0, 0.29)], (0, 0.262, 0.030), M("hair", "#2a1b2f"), 14)
    f.box(k, (0.050, 0.150, 0.020), (0.070, 0.380, -0.070), M("hair", "#e6e1e8"), 0.008, (0, 0, 0.2))
    for i in range(5):
        a = -1.1 + i * 0.55
        f.rod(k, (0, 0.420, 0.020), (math.sin(a) * 0.200, 0.420 + math.cos(a) * 0.160, -0.030), 0.004, STEEL, 6)
        f.ball(k, (0.013, 0.013, 0.013), (math.sin(a) * 0.200, 0.420 + math.cos(a) * 0.160, -0.030), M("gloss", ("#e04a5a", "#f0c040", "#4ac0b0", "#f0c040", "#e04a5a")[i]), 8, 6)
    f.box(t, (0.360, 0.220, 0.285), (0, 0.130, 0), black, 0.020)
    for i in range(5):
        f.box(t, (0.060, 0.006, 0.006), (0, 0.050 + i * 0.040, -0.146), GOLD, 0, (0, 0, 0.5 if i % 2 else -0.5))
    for x in (-1, 1):
        f.cone("OberarmL" if x < 0 else "OberarmR", [(0.060, -0.10), (0.115, -0.03), (0.110, 0.04), (0.050, 0.07)], (0, 0, 0), silk, 12)
        f.plate(t, [(x * 0.02, 0.425), (x * 0.14, 0.520), (x * 0.18, 0.430), (x * 0.06, 0.400)], 0.012, 0.070, ivory)
        # Maßband
        f.bar(t, (x * 0.085, 0.440, -0.070), (x * 0.100, 0.120, -0.158), 0.026, 0.005, M("neutral", "#f0cf4a"))
        for i in range(7):
            f.box(t, (0.014, 0.003, 0.004), (x * (0.087 + i * 0.002), 0.390 - i * 0.040, -0.106 - i * 0.008), BLACK, 0)
    f.cone("Becken", [(0.230, -0.12), (0.215, -0.02), (0.170, 0.09)], (0, 0, 0), silk, 16)
    for q in ("OberschenkelL", "OberschenkelR"):
        f.box(q, (0.180, 0.300, 0.235), (0, -0.160, 0), silk, 0.024)
    n = "Schere"
    f.rod(n, (-0.010, -0.060, 0), (0.016, -0.150, 0), 0.007, STEEL, 6)
    f.rod(n, (0.010, -0.060, 0), (-0.016, -0.150, 0), 0.007, STEEL, 6)
    for x in (-1, 1):
        f.ring(n, 0.018, 0.005, (x * 0.018, -0.042, 0), GOLD, 'Z', 12, 5)
    f.rod(n, (0, 0, 0), (0, -0.030, 0), 0.003, M("cotton", "#b3262a"), 6)


def zwirn():
    """Fabrizio Zwirn: Flickenanzug, Riesenfliege, Nadelkissen, Garnrollen im Haar."""
    f = Figure("zwirn")
    a, b, c = M("wool", "#c0572e"), M("wool", "#2f7f7a"), M("wool", "#e0b03a")
    f.body(skin("#8a5a3e"), a, b, M("leather", "#7a2436"), under=M("cotton", "#f2ead8"), cuff=c)
    f.head("normal", 0.95)
    k, t = "Kopf", "Rumpf"
    hair = M("hair", "#17120f")
    for i in range(16):
        g = i * 2.399
        r = 0.115 * math.sqrt((i + 0.5) / 16)
        f.ball(k, (0.050, 0.048, 0.050), (math.cos(g) * r, 0.315 - r * 0.45, math.sin(g) * r + 0.010), hair, 8, 6)
    f.box(k, (0.246, 0.130, 0.050), (0, 0.205, 0.100), hair, 0.018)
    f.beard("moustache", hair)
    f.suit(a, b, M("cotton", "#f2ead8"), bow=M("cotton", "#7a2468"))
    for (x, y, w, h, m) in ((0.170, 0.110, 0.090, 0.100, c), (-0.170, 0.200, 0.080, 0.090, b), (-0.150, 0.070, 0.070, 0.060, c)):
        f.box(t, (w, h, 0.008), (x, y, -0.139), m, 0.002)
        for i in range(4):
            f.box(t, (0.004, 0.014, 0.004), (x - w * 0.4 + i * w * 0.27, y + h * 0.5, -0.145), WHITE, 0)
    f.box(t, (0.200, 0.160, 0.008), (0.05, 0.260, 0.137), c, 0.002)
    f.box("OberarmR", (0.150, 0.090, 0.160), (0, -0.060, 0), b, 0.010)
    f.box("OberschenkelL", (0.166, 0.110, 0.206), (0, -0.200, 0), c, 0.010)
    f.box("OberschenkelR", (0.166, 0.090, 0.206), (0, -0.110, 0), a, 0.010)
    # Nadelkissen am Handgelenk
    f.ball("UnterarmL", (0.050, 0.040, 0.050), (-0.066, -0.120, 0), M("cotton", "#c9303a"), 10, 8)
    for i in range(6):
        g = i / 6 * math.tau
        f.rod("UnterarmL", (-0.090, -0.120, 0), (-0.140, -0.120 + math.sin(g) * 0.030, math.cos(g) * 0.030), 0.003, STEEL, 5)
        f.ball("UnterarmL", (0.007, 0.007, 0.007), (-0.140, -0.120 + math.sin(g) * 0.030, math.cos(g) * 0.030), (GOLD, WHITE)[i % 2], 6, 5)
    for i, m in enumerate((b, c, M("cotton", "#b3262a"))):
        f.cyl(k, 0.018, 0.036, (-0.070 + i * 0.070, 0.352 + 0.012 * (i == 1), -0.050), m, 'X', 10)
        f.cyl(k, 0.024, 0.006, (-0.090 + i * 0.070, 0.352 + 0.012 * (i == 1), -0.050), M("hair", "#c9a26a"), 'X', 10)
        f.cyl(k, 0.024, 0.006, (-0.050 + i * 0.070, 0.352 + 0.012 * (i == 1), -0.050), M("hair", "#c9a26a"), 'X', 10)
    f.ring(k, 0.036, 0.004, (0.051, 0.178, -0.122), GOLD, 'Z', 16, 5)


# =================================================================== Supermarkt
def kohlhammer():
    """Gunda Kohlhammer: Kopftuch, Schürze, Fleischhammer, Oberarme wie Baumstämme."""
    f = Figure("kohlhammer")
    dress, apron = M("cotton", "#5f8a4a"), M("cotton", "#eae3d2")
    f.body(skin("#e0a288"), dress, dress, M("leather", "#5a3a26"), sleeve="rolled", belly=0.05, wide=0.08, cuff=apron, shin=M("knit", "#b9463c"))
    f.head("big", 1.12)
    f.hair("short", M("hair", "#a8562a"))
    f.apron(apron, M("leather", "#4a3322"), belly=0.06)
    k, t = "Kopf", "Rumpf"
    scarf, dot = M("cotton", "#b3262a"), WHITE
    f.ball(k, (0.150, 0.110, 0.150), (0, 0.260, 0.020), scarf, 14, 8)
    for x in (-1, 1):
        f.plate(k, [(x * 0.010, 0.340), (x * 0.100, 0.410), (x * 0.070, 0.330)], 0.030, -0.110, scarf, 0.004)
        f.ball(k, (0.026, 0.020, 0.012), (x * 0.084, 0.118, -0.108), M("skin", "#d9705f"), 8, 6)
    f.ball(k, (0.024, 0.024, 0.020), (0, 0.342, -0.118), scarf, 8, 6)
    for i in range(9):
        g = i * 2.4
        f.ball(k, (0.012, 0.012, 0.012), (math.sin(g) * 0.115, 0.300 + 0.05 * math.cos(i * 1.7), 0.020 - math.cos(g) * 0.115), dot, 6, 5)
    for s in ("OberarmL", "OberarmR"):
        f.ball(s, (0.096, 0.090, 0.096), (0, -0.095, 0), f.skin, 10, 8)
        f.box(s, (0.200, 0.060, 0.200), (0, -0.010, 0), dress, 0.016)
    # Flecken, Lauch in der Tasche, Fleischhammer
    f.box(t, (0.170, 0.080, 0.018), (0, 0.100, -0.206), M("cotton", "#d8cdb4"), 0.006)
    for i in range(3):
        f.rod(t, (-0.040 + i * 0.030, 0.110, -0.212), (-0.055 + i * 0.045, 0.250, -0.222), 0.013, M("neutral", "#e8efd0"), 8)
        f.bar(t, (-0.055 + i * 0.045, 0.250, -0.222), (-0.085 + i * 0.075, 0.340, -0.225), 0.030, 0.008, M("neutral", "#4f9a3a"))
    n = "Hammer"
    f.rod(n, (0, 0.040, 0), (0, -0.160, 0), 0.012, M("hair", "#8a5a30"), 8)
    f.box(n, (0.070, 0.070, 0.110), (0, -0.190, 0), STEEL, 0.008)
    for i in range(9):
        f.box(n, (0.014, 0.014, 0.010), (-0.020 + (i % 3) * 0.020, -0.210 + (i // 3) * 0.020, -0.058), IRON, 0)


def konserven():
    """Konserven-Karl: Fellmütze, Weste aus Dosen, Dosenöffner, Vorratsrucksack."""
    f = Figure("konserven")
    olive, fur = M("nylon", "#5a6040"), M("hair", "#6b5238")
    f.body(skin("#d8a583"), M("cotton", "#8a4a32"), olive, M("leather", "#3a2a1c"), belt=M("nylon", "#2c3020"), cuff=olive, wide=0.02, glove=M("knit", "#4a4a44"))
    f.head("normal", 1.0, ears=False)
    f.beard("full", M("hair", "#8d8478"))
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.262, 0.090, 0.256), (0, 0.285, 0.006), M("leather", "#5a4028"), 0.026)
    f.box(k, (0.270, 0.070, 0.050), (0, 0.275, -0.125), fur, 0.020)
    for x in (-1, 1):
        f.box(k, (0.050, 0.190, 0.130), (x * 0.142, 0.180, 0.010), fur, 0.020, (0, 0, x * 0.14))
    f.box(k, (0.250, 0.180, 0.050), (0, 0.200, 0.125), fur, 0.020)
    f.ball(k, (0.024, 0.024, 0.010), (0, 0.290, -0.152), M("metal", "#b3262a"), 10, 6)
    labels = ("#c9303a", "#e0b03a", "#3f8a4a", "#3a6fae", "#e8e2d4")
    for row in range(3):
        for col in range(4):
            x, y = -0.150 + col * 0.100, 0.100 + row * 0.115
            f.cyl(t, 0.043, 0.092, (x, y, -0.170), STEEL, 'Y', 12)
            f.cyl(t, 0.045, 0.060, (x, y, -0.170), M("neutral", labels[(row * 3 + col) % 5]), 'Y', 12)
    f.box(t, (0.470, 0.030, 0.290), (0, 0.160, 0), M("nylon", "#2c3020"), 0.004)
    f.box(t, (0.470, 0.030, 0.290), (0, 0.275, 0), M("nylon", "#2c3020"), 0.004)
    f.box(t, (0.360, 0.380, 0.170), (0, 0.250, 0.230), olive, 0.026)
    f.cyl(t, 0.060, 0.400, (0, 0.490, 0.220), M("wool", "#7a7a5a"), 'X', 12)
    f.box(t, (0.150, 0.120, 0.060), (0, 0.170, 0.330), M("nylon", "#4a5034"), 0.012)
    n = "Oeffner"
    f.rod(n, (0, 0, 0), (0, -0.050, 0), 0.003, IRON, 6)
    f.box(n, (0.022, 0.120, 0.012), (0, -0.110, 0), M("gloss", "#c9303a"), 0.004)
    f.cyl(n, 0.022, 0.010, (0.010, -0.060, 0), STEEL, 'Z', 10)
    f.ball("Becken", (0.036, 0.050, 0.036), (-0.200, 0.000, -0.020), M("neutral", "#58633a"), 10, 8)


def kassandra():
    """Kassandra Kasse: Grufti-Orakel an der Kasse, Tarotkarten, Halbmond im Haar."""
    f = Figure("kassandra")
    black, violet, lace = M("cotton", "#1d1a24"), M("cotton", "#5c3a80"), M("knit", "#3a3348")
    f.body(skin("#eedbd2"), black, black, M("leather", "#17141a"), under=violet, cuff=lace, glove=lace, wide=-0.03, belt=M("leather", "#3a2a3a"))
    f.head("small", 0.9)
    f.hair("long", M("hair", "#15101c"))
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.200, 0.070, 0.030), (0, 0.240, -0.112), M("hair", "#15101c"), 0.010)
    f.box(k, (0.030, 0.230, 0.042), (0.124, 0.150, -0.078), violet, 0.008)
    # Halbmond
    for i in range(9):
        a = math.pi * 0.15 + i / 8 * math.pi * 0.70
        f.ball(k, (0.018, 0.018, 0.010), (math.cos(a) * 0.110, 0.260 + math.sin(a) * 0.110, -0.020), M("metal", "#d8d8e8"), 8, 6)
    f.ball(k, (0.016, 0.022, 0.010), (0, 0.232, -0.130), M("glow", "#c07aff"), 8, 6)
    for x in (-1, 1):
        f.box(k, (0.050, 0.010, 0.004), (x * 0.051, 0.163, -0.1115), violet, 0)
        f.box(k, (0.006, 0.030, 0.004), (x * 0.058, 0.148, -0.1115), BLACK, 0)
    f.box(k, (0.064, 0.012, 0.003), (0, 0.091, -0.1112), M("neutral", "#4a1f4a"), 0.002)
    f.box(t, (0.135, 0.036, 0.140), (0, 0.446, 0), lace, 0.006)
    f.ball(t, (0.022, 0.028, 0.012), (0, 0.395, -0.120), M("glow", "#c07aff"), 10, 6)
    f.cone(t, [(0.290, 0.250), (0.250, 0.380), (0.110, 0.445)], (0, 0, 0), lace, 16)
    # Tarotkarten am Gürtel
    for i, c in enumerate(("#e9d9a8", "#c9b0e8", "#e9d9a8")):
        f.box("Becken", (0.062, 0.100, 0.006), (-0.060 + i * 0.060, 0.000 - 0.010 * (i % 2), -0.148 - i * 0.004), M("neutral", c), 0.002, (0, 0, 0.25 - i * 0.25))
        f.ball("Becken", (0.014, 0.014, 0.004), (-0.060 + i * 0.060, 0.000 - 0.010 * (i % 2), -0.153 - i * 0.004), (GOLD, M("neutral", "#8a2a3a"), GOLD)[i], 8, 5)
    f.cone("Becken", [(0.245, -0.14), (0.220, -0.02), (0.170, 0.08)], (0, 0, 0), black, 16)
    for q in ("OberschenkelL", "OberschenkelR"):
        f.box(q, (0.182, 0.330, 0.240), (0, -0.170, 0), black, 0.024)
        f.box(q, (0.186, 0.030, 0.246), (0, -0.330, 0), violet, 0.006)


# =================================================================== Café
def enzo():
    """Enzo Schwarzbrand: Baskenmütze, Zwirbelbart, Barista-Weste, Siebträger im Holster."""
    f = Figure("enzo")
    shirt, vest, apron = M("cotton", "#efe8da"), M("wool", "#5a3522"), M("leather", "#33231a")
    f.body(skin("#c9926c"), shirt, M("wool", "#2c2a2e"), M("leather", "#4a2f1e"), sleeve="rolled", cuff=shirt, wide=0.01)
    f.head("big")
    f.hair("short", M("hair", "#231a16"))
    f.beard("moustache", M("hair", "#231a16"))
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.165, 0.046, 0.158), (0.018, 0.296, 0.010), M("wool", "#8a1f2a"), 16, 8, rot=(0, 0, 0.14))
    f.cyl(k, 0.007, 0.036, (0.010, 0.350, 0.010), M("wool", "#8a1f2a"), 'Y', 8)
    for x in (-1, 1):
        f.plate(t, [(x * 0.012, 0.03), (x * 0.100, 0.428), (x * 0.232, 0.428), (x * 0.236, 0.03)], 0.016, -0.143, vest, 0.003)
        for i in range(3):
            f.cyl(t, 0.010, 0.010, (x * 0.030, 0.080 + i * 0.060, -0.154), BRASS, 'Z', 8)
    f.box(t, (0.470, 0.390, 0.020), (0, 0.222, 0.138), vest, 0.008)
    f.box(t, (0.120, 0.056, 0.128), (0, 0.436, 0), shirt, 0.008)
    f.plate(t, [(-0.080, 0.440), (0, 0.405), (0.080, 0.440), (0.080, 0.370), (0, 0.396), (-0.080, 0.370)], 0.026, -0.098, M("cotton", "#8a1f2a"), 0.003)
    f.apron(apron, M("leather", "#7a5232"), bib=False)
    f.box(t, (0.030, 0.360, 0.006), (0.190, 0.220, -0.156), M("cotton", "#e8dcc0"), 0.002)
    # Siebträger und Kännchen
    n = "Siebtraeger"
    f.cyl(n, 0.036, 0.040, (0, -0.020, 0), STEEL, 'Y', 14)
    f.rod(n, (0, -0.020, 0), (0, -0.160, 0.020), 0.014, M("hair", "#5a3520"), 10)
    f.cyl("Becken", 0.040, 0.080, (-0.205, 0.000, -0.010), STEEL, 'Y', 14, r2=0.032)
    f.ring("Becken", 0.026, 0.005, (-0.252, 0.000, -0.010), STEEL, 'Z', 12, 5)
    for i in range(5):
        f.ball(t, (0.010, 0.014, 0.008), (-0.180 + 0.020 * (i % 3), 0.270 + i * 0.022, -0.156), M("neutral", "#3a2114"), 8, 6)


def valentina():
    """Valentina Volldampf: Irokese, Lederjacke, Dampfkessel mit Zapfhahn auf dem Rücken."""
    f = Figure("valentina")
    leather, pink = M("leather", "#2a2230"), M("hair", "#ff3f8e")
    f.body(skin("#b97f5e"), leather, M("denim", "#2f3a52"), M("leather", "#1c1a1e"), under=M("cotton", "#e8e2d4"), belt=M("leather", "#4a2a3a"), cuff=IRON, wide=-0.01)
    f.head("small", 0.94)
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.240, 0.040, 0.230), (0, 0.262, 0.006), M("hair", "#2a1a22"), 0.012)
    f.box(k, (0.242, 0.110, 0.036), (0, 0.205, 0.104), M("hair", "#2a1a22"), 0.012)
    for i in range(8):
        u = i / 7
        z = -0.105 + u * 0.230
        h = 0.120 + math.sin(u * math.pi) * 0.080
        f.bar(k, (0, 0.270, z), (0, 0.270 + h, z + 0.030), 0.030, 0.045, pink)
    for i in range(3):
        f.ring(k, 0.010, 0.003, (0.137, 0.180 - i * 0.022, 0.012), STEEL, 'X', 10, 5)
    f.ring(k, 0.010, 0.003, (0.012, 0.122, -0.140), STEEL, 'Z', 10, 5)
    for x in (-1, 1):
        f.plate(t, [(x * 0.060, 0.03), (x * 0.090, 0.428), (x * 0.150, 0.428), (x * 0.140, 0.300), (x * 0.095, 0.03)], 0.014, -0.148, leather, 0.003)
        for i in range(5):
            f.cone(t, [(0.012, 0.0), (0.0, 0.028)], (x * (0.130 + 0.026 * (i % 4)), 0.426, -0.060 + i * 0.030), STEEL, 6)
        f.box("OberarmL" if x < 0 else "OberarmR", (0.166, 0.030, 0.172), (0, -0.110, 0), IRON, 0.006)
    # Kessel
    f.cyl(t, 0.120, 0.300, (0, 0.250, 0.260), COPPER, 'Y', 18)
    f.ball(t, (0.120, 0.070, 0.120), (0, 0.400, 0.260), COPPER, 16, 8)
    for y in (0.130, 0.250, 0.370):
        f.ring(t, 0.122, 0.008, (0, y, 0.260), BRASS, 'Y', 20, 5)
    f.cyl(t, 0.034, 0.020, (0, 0.270, 0.385), WHITE, 'Z', 14)
    f.ring(t, 0.036, 0.007, (0, 0.270, 0.390), BRASS, 'Z', 14, 5)
    f.box(t, (0.004, 0.028, 0.006), (0.004, 0.280, 0.398), M("neutral", "#c9303a"), 0, (0, 0, -0.6))
    f.rod(t, (0.070, 0.440, 0.260), (0.070, 0.560, 0.260), 0.016, BRASS)
    f.cone(t, [(0.016, 0.0), (0.032, 0.05)], (0.070, 0.555, 0.260), BRASS, 10)
    f.rod(t, (-0.120, 0.180, 0.260), (-0.230, 0.150, 0.080), 0.014, M("rubber", "#1a1a1c"))
    f.rod(t, (-0.230, 0.150, 0.080), (-0.225, 0.060, -0.080), 0.014, M("rubber", "#1a1a1c"))
    f.box("Becken", (0.040, 0.100, 0.060), (-0.205, 0.020, -0.090), BRASS, 0.010)
    f.box(t, (0.350, 0.030, 0.160), (0, 0.330, 0.180), M("leather", "#4a2a3a"), 0.006)


def zimt():
    """Schwester Zimt: strenger Dutt, Rüschen, Nudelholz, Kuchenblech als Schild."""
    f = Figure("zimt")
    dress, white = M("wool", "#8a5136"), M("cotton", "#f3ecdf")
    f.body(skin("#7d4f38"), dress, dress, M("leather", "#2f2018"), under=white, cuff=white, wide=0.02, shin=M("knit", "#e8dcc8"))
    f.head("normal", 1.0)
    f.hair("bun", M("hair", "#d9d4cc"))
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.074, 0.070, 0.074), (0, 0.345, 0.070), M("hair", "#d9d4cc"), 12, 8)
    f.rod(k, (-0.110, 0.360, 0.070), (0.110, 0.335, 0.070), 0.007, M("hair", "#a8562a"), 8)
    for i in range(7):
        a = -0.9 + i * 0.3
        f.ball(k, (0.034, 0.022, 0.020), (math.sin(a) * 0.128, 0.284, -math.cos(a) * 0.112), white, 8, 6)
    f.apron(white, white)
    for x in (-1, 1):
        for i in range(5):
            f.ball(t, (0.030, 0.022, 0.030), (x * (0.128 + i * 0.012), 0.330 + i * 0.026, -0.130 + i * 0.030), white, 8, 6)
        f.ring(k, 0.030, 0.004, (x * 0.051, 0.172, -0.124), GOLD, 'Z', 16, 5)
    f.rod(k, (-0.021, 0.172, -0.124), (0.021, 0.172, -0.124), 0.004, GOLD, 6)
    f.ball(t, (0.026, 0.026, 0.012), (0, 0.410, -0.120), M("gloss", "#c9303a"), 10, 6)
    # Nudelholz auf dem Rücken, Blech, Zimtstangen
    wood = M("hair", "#c08a50")
    f.cyl(t, 0.034, 0.330, (0.02, 0.300, 0.185), wood, 'X', 12, rot=(0, 0, 0.7))
    f.bar(t, (-0.150, 0.150, 0.185), (-0.185, 0.120, 0.185), 0.026, 0.026, wood)
    f.bar(t, (0.150, 0.420, 0.185), (0.200, 0.465, 0.185), 0.026, 0.026, wood)
    f.box(t, (0.300, 0.340, 0.016), (0, 0.250, 0.150), IRON, 0.010)
    for i in range(4):
        f.rod("Becken", (0.110 + i * 0.022, 0.060, -0.155), (0.100 + i * 0.024, -0.060, -0.160), 0.010, M("hair", "#a8562a"), 8)
    f.box("Becken", (0.110, 0.020, 0.020), (0.140, 0.000, -0.165), M("cotton", "#c9303a"), 0.004)


# =================================================================== Juwelier
def karat():
    """Cassius Karat: weißer Anzug, Goldrevers, Lupe im Auge, Ketten."""
    f = Figure("karat")
    white, gold = M("wool", "#ece6da"), M("cotton", "#d6a23a")
    f.body(skin("#6e4530"), white, white, M("leather", "#f4efe4"), cuff=gold, glove=M("leather", "#f4efe4"))
    f.head("normal", 0.96)
    f.box("Kopf", (0.240, 0.040, 0.236), (0, 0.262, 0.006), M("hair", "#120e0d"), 0.014)
    f.box("Kopf", (0.242, 0.120, 0.034), (0, 0.205, 0.104), M("hair", "#120e0d"), 0.012)
    f.box("Kopf", (0.060, 0.040, 0.024), (0, 0.036, -0.104), M("hair", "#120e0d"), 0.008)
    f.suit(white, gold, M("cotton", "#1c1a22"))
    k, t = "Kopf", "Rumpf"
    f.cone(k, [(0.036, 0.0), (0.030, 0.03), (0.034, 0.034), (0.026, 0.075), (0.030, 0.08)], (0.051, 0.178, -0.115), IRON, 14).rotation_euler = (math.pi / 2, 0, 0)
    f.ring(k, 0.036, 0.006, (0.051, 0.178, -0.120), GOLD, 'Z', 16, 5)
    f.bar(k, (0.085, 0.190, -0.100), (0.126, 0.205, 0.040), 0.010, 0.006, GOLD)
    for i, r in enumerate((0.080, 0.105, 0.130)):
        f.ring(t, r, 0.008, (0, 0.400 - i * 0.014, -0.090 - i * 0.012), GOLD, 'Z', 22, 6, rot=(-0.45, 0, 0))
    f.cone(t, [(0.0, -0.030), (0.034, 0.004), (0.022, 0.018), (0.0, 0.018)], (0, 0.262, -0.170), M("glow", "#7fe8ff"), 8)
    for u in ("UnterarmL", "UnterarmR"):
        for i, c in enumerate(("#ff5a6a", "#7fe8ff", "#8dff9a")):
            f.ring(u, 0.016, 0.005, (0, -0.268, -0.040 + i * 0.034), GOLD, 'X', 10, 5)
            f.ball(u, (0.010, 0.010, 0.010), (0, -0.286, -0.040 + i * 0.034), M("glow", c), 6, 5)
    for x in (-1, 1):
        f.ball(k, (0.012, 0.012, 0.012), (x * 0.140, 0.118, 0.012), M("glow", "#7fe8ff"), 8, 6)
    f.plate(t, [(0.130, 0.300), (0.195, 0.300), (0.185, 0.340), (0.163, 0.322), (0.142, 0.344)], 0.010, -0.153, gold)


def opalia():
    """Gräfin Opalia: Diadem, Stehkragen, Smaragde, Fächer am Gürtel."""
    f = Figure("opalia")
    velvet, silver = M("wool", "#0f4d46"), M("metal", "#d9dde4")
    f.body(skin("#f0d4c4"), velvet, velvet, M("leather", "#10302c"), cuff=silver, glove=M("cotton", "#0c3632"), wide=-0.02, shin=velvet)
    f.head("small", 0.9)
    f.hair("bun", M("hair", "#8a2f1f"))
    k, t = "Kopf", "Rumpf"
    red = M("hair", "#8a2f1f")
    f.ball(k, (0.125, 0.090, 0.115), (0, 0.310, 0.040), red, 14, 8)
    for x in (-1, 1):
        for i in range(4):
            f.ball(k, (0.026, 0.030, 0.026), (x * 0.140, 0.170 - i * 0.046, 0.030), red, 8, 6)
    for i in range(7):
        a = -0.9 + i * 0.3
        h = 0.050 + 0.040 * math.cos(a * 1.6)
        p = (math.sin(a) * 0.140, 0.285, -math.cos(a) * 0.118)
        f.rod(k, p, (p[0] * 1.03, p[1] + h, p[2] * 1.03), 0.006, silver, 6)
        f.ball(k, (0.013, 0.016, 0.010), (p[0] * 1.03, p[1] + h + 0.008, p[2] * 1.03), M("glow", ("#58ffb0", "#ffffff")[i % 2]), 8, 6)
    f.box(k, (0.260, 0.018, 0.012), (0, 0.282, -0.120), silver, 0.004)
    # Stehkragen
    for i in range(9):
        a = -1.9 + i * 0.475
        x, z = math.sin(a) * 0.150, math.cos(a) * 0.110
        f.bar(t, (x * 0.80, 0.420, z), (x * 1.45, 0.590, z * 1.55), 0.066, 0.012, velvet if i % 2 else M("cotton", "#1c7a6c"))
    for i in range(7):
        a = -0.9 + i * 0.3
        f.ball(t, (0.020, 0.024, 0.012), (math.sin(a) * 0.125, 0.395 - math.cos(a) * 0.070, -0.146), M("glow", "#58ffb0"), 8, 6)
    f.ball(t, (0.034, 0.042, 0.018), (0, 0.270, -0.150), M("glow", "#58ffb0"), 10, 8)
    f.ring(t, 0.040, 0.007, (0, 0.270, -0.148), silver, 'Z', 16, 5)
    f.box(t, (0.340, 0.150, 0.284), (0, 0.090, 0), M("cotton", "#0c3632"), 0.020)
    f.cone("Becken", [(0.250, -0.14), (0.225, -0.02), (0.170, 0.09)], (0, 0, 0), velvet, 16)
    for q in ("OberschenkelL", "OberschenkelR"):
        f.box(q, (0.186, 0.350, 0.246), (0, -0.175, 0), velvet, 0.026)
        f.box(q, (0.190, 0.020, 0.250), (0, -0.335, 0), silver, 0.004)
    n = "Faecher"
    for i in range(7):
        a = -0.75 + i * 0.25
        f.bar(n, (0, -0.010, 0), (math.sin(a) * 0.130, -math.cos(a) * 0.130, i * 0.002), 0.032, 0.004, M("cotton", ("#1c7a6c", "#e9dcc6")[i % 2]))
    f.ball(n, (0.010, 0.010, 0.010), (0, -0.010, 0), silver, 8, 6)


# =================================================================== Tankstelle
def oktan():
    """Otto Oktan: Truckerkappe, ölige Latzhose, Zapfpistole im Holster."""
    f = Figure("oktan")
    shirt, blue = M("cotton", "#c9422e"), M("denim", "#33506e")
    f.body(skin("#d6956f"), shirt, blue, M("rubber", "#2a2a26"), sleeve="rolled", belly=0.06, wide=0.05, cuff=shirt)
    f.head("big", 1.1)
    f.beard("walrus", M("hair", "#8a8378"))
    f.box("Kopf", (0.246, 0.090, 0.040), (0, 0.190, 0.106), M("hair", "#8a8378"), 0.012)
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.138, 0.098, 0.136), (0, 0.258, 0.010), M("cotton", "#f0c23a"), 16, 8)
    f.box(k, (0.170, 0.090, 0.020), (0, 0.292, -0.112), WHITE, 0.012, (0.25, 0, 0))
    f.plate(k, [(-0.030, 0.262), (0.024, 0.262), (0.006, 0.292), (0.034, 0.292), (-0.014, 0.334), (-0.004, 0.302), (-0.030, 0.302)], 0.008, -0.132, M("neutral", "#c9303a"))
    f.box(k, (0.190, 0.014, 0.120), (0, 0.246, -0.165), M("cotton", "#c9303a"), 0.006, (0.14, 0, 0))
    f.overall(blue, M("denim", "#2a4058"))
    for (x, y, r) in ((0.10, 0.090, 0.024), (-0.12, 0.130, 0.018), (0.02, 0.060, 0.014)):
        f.cyl(t, r, 0.004, (x, y, -0.158), BLACK, 'Z', 10)
    f.box(t, (0.080, 0.026, 0.006), (0, 0.205, -0.168), WHITE, 0.003)
    # Zapfpistole und Schlauch
    n = "Zapfhahn"
    f.box(n, (0.044, 0.120, 0.050), (0, -0.040, 0), M("gloss", "#c9303a"), 0.010)
    f.rod(n, (0, -0.095, 0), (0, -0.190, -0.060), 0.013, STEEL, 10)
    f.ring(n, 0.030, 0.007, (0, -0.040, 0.044), IRON, 'X', 12, 5)
    f.ring(t, 0.110, 0.020, (0, 0.230, 0.175), M("rubber", "#1a1a1c"), 'Z', 20, 8)
    f.ring(t, 0.110, 0.020, (0, 0.215, 0.205), M("rubber", "#1a1a1c"), 'Z', 20, 8)
    f.box("Becken", (0.090, 0.140, 0.012), (-0.120, -0.060, 0.140), M("cotton", "#d8cdb4"), 0.004)


def doerte():
    """Diesel-Dörte: Rockerkutte, Flammen, Ketten, Schädel-Kopftuch."""
    f = Figure("doerte")
    cut, skull = M("leather", "#1b1a1c"), M("neutral", "#e8e2d2")
    f.body(skin("#e2ac8e"), M("cotton", "#6a6a70"), M("leather", "#26242a"), M("leather", "#141315"), sleeve="bare", belt=M("leather", "#3a2a20"), wide=0.04, glove=cut)
    f.head("normal", 1.02)
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.136, 0.098, 0.136), (0, 0.250, 0.012), M("cotton", "#a81f28"), 16, 8)
    f.box(k, (0.254, 0.026, 0.250), (0, 0.246, 0.004), M("cotton", "#a81f28"), 0.006)
    f.ball(k, (0.030, 0.028, 0.012), (0, 0.300, -0.114), skull, 10, 6)
    f.box(k, (0.028, 0.018, 0.012), (0, 0.272, -0.124), skull, 0.004)
    for x in (-1, 1):
        f.ball(k, (0.008, 0.009, 0.006), (x * 0.011, 0.302, -0.124), BLACK, 6, 5)
        f.bar(k, (x * 0.120, 0.215, 0.070), (x * 0.165, -0.060, 0.030), 0.056, 0.050, M("hair", "#e0c04a"))
        f.ring(k, 0.030, 0.006, (x * 0.160, -0.030, 0.034), M("cotton", "#a81f28"), 'Y', 10, 5)
        f.plate(t, [(x * 0.070, 0.03), (x * 0.100, 0.430), (x * 0.258, 0.430), (x * 0.262, 0.03)], 0.020, -0.144, cut, 0.004)
        f.box(t, (0.026, 0.400, 0.282), (x * 0.254, 0.222, 0), cut, 0.008)
        f.box(t, (0.060, 0.034, 0.010), (x * 0.165, 0.330, -0.158), M("cotton", ("#e0b03a", "#c9303a")[x > 0]), 0.004)
        o = "OberarmL" if x < 0 else "OberarmR"
        for i in range(4):
            f.plate(o, [(-0.010 + i * 0.026 - 0.04, -0.175), (0.022 + i * 0.026 - 0.04, -0.175), (0.004 + i * 0.026 - 0.04, -0.100 - 0.02 * (i % 2))], 0.004, -0.078, M("neutral", ("#e0632a", "#f0b030")[i % 2]))
        for i in range(3):
            f.cone("UnterarmL" if x < 0 else "UnterarmR", [(0.012, 0.0), (0.0, 0.026)], (0, 0, 0), STEEL, 6).location = gd(-0.030 + i * 0.030, -0.180, -0.062)
    f.box(t, (0.520, 0.400, 0.022), (0, 0.222, 0.140), cut, 0.008)
    f.ball(t, (0.095, 0.095, 0.014), (0, 0.250, 0.152), skull, 14, 8)
    f.box(t, (0.090, 0.050, 0.020), (0, 0.155, 0.152), skull, 0.008)
    for x in (-1, 1):
        f.ball(t, (0.026, 0.028, 0.012), (x * 0.036, 0.255, 0.164), M("glow", "#ff7a2a"), 10, 6)
        f.bar(t, (x * 0.140, 0.090, 0.150), (-x * 0.140, 0.180, 0.150), 0.026, 0.014, STEEL)
    n = "Kette"
    for i in range(7):
        u = i / 6
        f.ring(n, 0.014, 0.004, (-0.070 + u * 0.140, -math.sin(u * math.pi) * 0.090, 0), STEEL, 'Z' if i % 2 else 'Y', 10, 5)


# =================================================================== Werkstatt
def schorsch():
    """Schrauben-Schorsch: hochgeklappter Schweißhelm, Riesenschlüssel auf dem Rücken."""
    f = Figure("schorsch")
    blue, helmet = M("cotton", "#3a5570"), M("gloss", "#2a3036")
    f.body(skin("#cf9a78"), blue, blue, M("leather", "#3a2a1c"), sleeve="long", glove=M("leather", "#b0793a"), belt=M("leather", "#5a3a20"), wide=0.05, cuff=M("leather", "#b0793a"))
    f.head("big", 1.1)
    f.beard("full", M("hair", "#5b4636"))
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.246, 0.040, 0.246), (0, 0.262, 0.006), M("hair", "#5b4636"), 0.014)
    # Helm oben
    f.box(k, (0.262, 0.046, 0.250), (0, 0.262, 0.000), M("leather", "#2a2018"), 0.008)
    f.box(k, (0.270, 0.080, 0.250), (0, 0.360, -0.085), helmet, 0.030, (0.45, 0, 0))
    f.box(k, (0.180, 0.020, 0.090), (0, 0.410, -0.115), M("gloss", "#5fae6a"), 0.006, (0.45, 0, 0))
    for x in (-1, 1):
        f.cyl(k, 0.026, 0.024, (x * 0.138, 0.270, 0.000), BRASS, 'X', 12)
    f.box(k, (0.050, 0.022, 0.003), (0.065, 0.120, -0.1112), M("neutral", "#3a302a"), 0.002, (0, 0, 0.4))
    # Riesenschlüssel
    f.bar(t, (-0.200, -0.040, 0.190), (0.190, 0.560, 0.190), 0.060, 0.034, STEEL)
    for (cx, cy, s) in ((0.215, 0.600, 1), (-0.225, -0.080, -1)):
        f.ring(t, 0.060, 0.024, (cx, cy, 0.190), STEEL, 'Z', 14, 6)
    f.box(t, (0.060, 0.060, 0.062), (0.245, 0.645, 0.190), M("wool", "#3a5570"), 0.0, (0, 0, -0.58)).hide_render = False
    f.bar(t, (0.190, 0.430, -0.150), (-0.190, 0.040, -0.150), 0.050, 0.014, M("leather", "#5a3a20"))
    # Werkzeuggürtel, Ölflecken
    for i, (x, m) in enumerate(((-0.150, M("gloss", "#c9303a")), (-0.110, M("gloss", "#e0b03a")), (0.110, IRON), (0.150, STEEL))):
        f.box("Becken", (0.034, 0.070, 0.040), (x, 0.020, -0.150), M("leather", "#6a4426"), 0.006)
        f.cyl("Becken", 0.012, 0.080, (x, 0.080, -0.152), m, 'Y', 8)
    for (x, y, r) in ((-0.10, 0.10, 0.026), (0.14, 0.300, 0.018)):
        f.cyl(t, r, 0.004, (x, y, -0.136), BLACK, 'Z', 10)
    f.box(t, (0.080, 0.030, 0.006), (0.130, 0.350, -0.137), WHITE, 0.003)


def fritzi():
    """Fritzi Funkenflug: orange Dutts, Schutzbrille, Werkzeugschärpe, Zündkerzen-Ohrringe."""
    f = Figure("fritzi")
    hair, suit = M("hair", "#ff7a1f"), M("cotton", "#5a6066")
    f.body(skin("#f0c4a4"), M("cotton", "#e8e2d4"), suit, M("leather", "#a8402a"), sleeve="rolled", cuff=M("cotton", "#e8e2d4"), glove=M("leather", "#3a3a3e"), wide=-0.03)
    f.head("small", 0.9)
    f.hair("side", hair)
    k, t = "Kopf", "Rumpf"
    for x in (-1, 1):
        f.ball(k, (0.066, 0.062, 0.062), (x * 0.120, 0.320, 0.030), hair, 12, 8)
        f.ring(k, 0.034, 0.008, (x * 0.092, 0.288, 0.028), M("cotton", "#2fae9a"), 'X', 12, 5)
        f.cyl(k, 0.008, 0.040, (x * 0.140, 0.095, 0.012), WHITE, 'Y', 8)
        f.cyl(k, 0.010, 0.012, (x * 0.140, 0.072, 0.012), STEEL, 'Y', 6)
        f.box(k, (0.040, 0.014, 0.003), (x * 0.070, 0.128, -0.1112), M("neutral", "#4a4038"), 0.002, (0, 0, x * 0.3))
    f.goggles(BRASS, M("gloss", "#46d0c0"), 0.252, -0.126, 0.038, M("leather", "#4a2f1e"))
    f.overall(suit, M("cotton", "#484e54"))
    # Schärpe mit Werkzeug
    f.bar(t, (-0.190, 0.420, -0.160), (0.190, 0.060, -0.164), 0.060, 0.014, M("leather", "#6a4426"))
    for i, m in enumerate((M("gloss", "#c9303a"), STEEL, M("gloss", "#e0b03a"), BRASS, M("gloss", "#2fae9a"))):
        u = (i + 0.7) / 5.6
        x, y = -0.190 + 0.380 * u, 0.420 - 0.360 * u
        f.cyl(t, 0.011, 0.090, (x, y + 0.012, -0.180), m, 'Y', 8)
    f.box("OberarmR", (0.150, 0.060, 0.156), (0, -0.040, 0), M("cotton", "#e8e2d4"), 0.010)
    f.plate("OberarmR", [(-0.024, -0.090), (0.010, -0.090), (-0.002, -0.066), (0.024, -0.066), (-0.014, -0.030), (-0.006, -0.056), (-0.026, -0.056)], 0.006, -0.080, M("neutral", "#f0b030"))
    n = "Lappen"
    f.plate(n, [(-0.045, 0.0), (0.045, 0.0), (0.050, -0.150), (0.010, -0.130), (-0.030, -0.170), (-0.050, -0.140)], 0.010, 0, M("cotton", "#c9422e"))


def achsbruch():
    """Iwan Achsbruch: Glatze, Reifen als Schulterpanzer, Achse als Hantel."""
    f = Figure("achsbruch")
    tank, tyre = M("knit", "#b9b2a2"), M("rubber", "#1c1c1e")
    f.body(skin("#d9a080"), tank, M("denim", "#2f3438"), M("leather", "#2a211a"), sleeve="bare", wide=0.10, belt=M("leather", "#4a3020"), glove=M("leather", "#3a2c20"))
    f.head("big", 1.2)
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.116, 0.050, 0.108), (0, 0.262, 0.004), f.skin, 14, 8)
    f.beard("walrus", M("hair", "#3a2a20"))
    f.box(k, (0.006, 0.090, 0.003), (-0.070, 0.190, -0.1112), M("skin", "#a85f4a"), 0.001, (0, 0, 0.15))
    f.ring(k, 0.014, 0.004, (0.136, 0.118, 0.012), GOLD, 'X', 10, 5)
    for s, x in (("OberarmL", -1), ("OberarmR", 1)):
        f.ball(s, (0.106, 0.110, 0.106), (0, -0.090, 0), f.skin, 12, 8)
    f.ball(t, (0.120, 0.075, 0.040), (-0.120, 0.330, -0.125), tank, 12, 8)
    f.ball(t, (0.120, 0.075, 0.040), (0.120, 0.330, -0.125), tank, 12, 8)
    # Reifen auf der rechten Schulter, Profil
    f.ring("OberarmR", 0.130, 0.048, (0.030, 0.010, 0), tyre, 'X', 20, 8)
    f.cyl("OberarmR", 0.094, 0.040, (0.062, 0.010, 0), STEEL, 'X', 14)
    for i in range(5):
        a = i / 5 * math.tau
        f.cyl("OberarmR", 0.012, 0.050, (0.066, 0.010 + math.sin(a) * 0.050, math.cos(a) * 0.050), IRON, 'X', 6)
    for i in range(14):
        a = i / 14 * math.tau
        f.box("OberarmR", (0.080, 0.018, 0.020), (0.030, 0.010 + math.sin(a) * 0.174, math.cos(a) * 0.174), tyre, 0.002, (a, 0, 0))
    f.bar(t, (0.250, 0.400, -0.120), (-0.220, 0.080, -0.150), 0.060, 0.016, M("leather", "#4a3020"))
    # Kreuz aus Federn auf dem Rücken
    for x in (-1, 1):
        for i in range(7):
            f.ring(t, 0.034, 0.009, (x * 0.090, 0.080 + i * 0.048, 0.180), M("metal", "#b3262a"), 'Y', 12, 5)
        f.cyl(t, 0.012, 0.340, (x * 0.090, 0.225, 0.180), IRON, 'Y', 8)
    f.box("UnterarmL", (0.122, 0.050, 0.126), (0, -0.140, 0), IRON, 0.008)
    f.plate("OberarmL", [(-0.040, -0.060), (0.040, -0.060), (0.0, -0.130)], 0.004, -0.107, M("neutral", "#23405a"))


# =================================================================== Autohaus
def chrom():
    """Rocky Chrom: Tolle, Koteletten, Goldmedaillon, Schlaghose, Autoschlüssel."""
    f = Figure("chrom")
    suit, shirt = M("cotton", "#c9762e"), M("cotton", "#f4d9a0")
    f.body(skin("#c98a62"), suit, suit, M("leather", "#f0e8d8"), cuff=shirt)
    f.head("normal", 1.04)
    hair = M("hair", "#1a1412")
    f.hair("pomp", hair)
    k, t = "Kopf", "Rumpf"
    for x in (-1, 1):
        f.plate(k, [(x * 0.090, 0.200), (x * 0.122, 0.200), (x * 0.122, 0.070), (x * 0.070, 0.080)], 0.060, -0.085, hair, 0.004)
        f.box(k, (0.074, 0.046, 0.012), (x * 0.053, 0.178, -0.124), M("gloss", "#3a2a52"), 0.012)
        f.plate(t, [(x * 0.010, 0.120), (x * 0.070, 0.430), (x * 0.215, 0.430), (x * 0.250, 0.370), (x * 0.150, 0.300)], 0.014, -0.147, shirt, 0.003)
        s = "SchienbeinL" if x < 0 else "SchienbeinR"
        f.cone(s, [(0.150, -0.385), (0.120, -0.260), (0.090, -0.080)], (0, 0, -0.010), suit, 12)
    f.box(k, (0.150, 0.008, 0.012), (0, 0.196, -0.124), GOLD, 0.002)
    f.plate(t, [(-0.012, 0.130), (0.012, 0.130), (0.068, 0.425), (-0.068, 0.425)], 0.010, -0.143, f.skin)
    for i in range(6):
        f.ball(t, (0.012, 0.010, 0.005), (-0.025 + (i % 3) * 0.025, 0.290 + (i // 3) * 0.040, -0.149), hair, 6, 5)
    f.ring(t, 0.085, 0.006, (0, 0.370, -0.110), GOLD, 'Z', 20, 5, rot=(-0.45, 0, 0))
    f.cyl(t, 0.036, 0.012, (0, 0.270, -0.158), GOLD, 'Z', 16)
    f.box(t, (0.034, 0.012, 0.006), (0, 0.268, -0.166), M("neutral", "#8a5a1a"), 0.002)
    f.box("Becken", (0.368, 0.050, 0.268), (0, 0.055, 0), M("leather", "#f0e8d8"), 0.004)
    f.ball("Becken", (0.050, 0.034, 0.012), (0, 0.055, -0.140), GOLD, 12, 6)
    n = "Autoschluessel"
    f.ring(n, 0.020, 0.004, (0, -0.020, 0), STEEL, 'Z', 12, 5)
    f.box(n, (0.034, 0.056, 0.012), (-0.014, -0.066, 0), BLACK, 0.006)
    f.box(n, (0.014, 0.060, 0.005), (0.018, -0.068, 0), STEEL, 0.002)
    f.ball(n, (0.020, 0.030, 0.020), (0.030, -0.120, 0), WHITE, 10, 6)
    f.ball(n, (0.016, 0.018, 0.010), (0.030, -0.120, -0.014), M("neutral", "#c9303a"), 8, 6)


def rabatt():
    """Ricarda Rabatt: Machtanzug, Riesenschultern, Headset, Preisschilder."""
    f = Figure("rabatt")
    red, black = M("wool", "#c4202e"), M("wool", "#1e1c22")
    f.body(skin("#e6b898"), red, black, M("leather", "#141316"), cuff=black, wide=-0.02)
    f.head("small", 0.92)
    blond = M("hair", "#f0dc9a")
    f.hair("slick", blond)
    k, t = "Kopf", "Rumpf"
    f.box(k, (0.264, 0.170, 0.070), (0, 0.140, 0.110), blond, 0.022)
    for x in (-1, 1):
        f.box(k, (0.036, 0.190, 0.150), (x * 0.134, 0.165, 0.020), blond, 0.014)
        f.bar(k, (x * 0.132, 0.080, -0.030), (x * 0.115, 0.055, -0.085), 0.030, 0.034, blond)
        f.box("OberarmL" if x < 0 else "OberarmR", (0.205, 0.070, 0.200), (x * 0.012, 0.024, 0), red, 0.022, (0, 0, -x * 0.12))
    f.box(k, (0.190, 0.044, 0.050), (0.020, 0.268, -0.098), blond, 0.018, (0, 0, -0.15))
    f.suit(red, black, M("cotton", "#f4f0e8"))
    # Headset
    f.ring(k, 0.142, 0.007, (0, 0.175, 0.020), BLACK, 'Z', 22, 5)
    for x in (-1, 1):
        f.cyl(k, 0.032, 0.026, (x * 0.152, 0.158, 0.012), BLACK, 'X', 12)
    f.rod(k, (0.150, 0.150, 0.000), (0.060, 0.082, -0.135), 0.005, BLACK, 6)
    f.ball(k, (0.014, 0.012, 0.012), (0.056, 0.082, -0.137), BLACK, 8, 6)
    f.box(k, (0.066, 0.012, 0.003), (0, 0.091, -0.1112), M("neutral", "#d01f3a"), 0.002)
    for i in range(9):
        a = -0.9 + i * 0.225
        f.ball(t, (0.013, 0.013, 0.013), (math.sin(a) * 0.110, 0.415 - math.cos(a) * 0.055, -0.140), M("neutral", "#f6f1e6"), 8, 6)
    # Preisschilder
    yellow = M("neutral", "#ffd23a")
    n = "Preisschild"
    f.rod(n, (0, 0, 0), (0, -0.040, 0), 0.003, WHITE, 6)
    f.plate(n, [(-0.045, -0.055), (0, -0.035), (0.045, -0.055), (0.045, -0.140), (-0.045, -0.140)], 0.008, 0, yellow, 0.002)
    for y in (0, 1):
        f.box(n, (0.060, 0.010, 0.004), (0, -0.090 - y * 0.026, -0.005), M("neutral", "#c4202e"), 0)
    f.plate(t, [(0.130, 0.250), (0.205, 0.250), (0.205, 0.310), (0.168, 0.330), (0.130, 0.310)], 0.008, -0.156, yellow, 0.002)
    f.box(t, (0.048, 0.010, 0.004), (0.168, 0.280, -0.162), M("neutral", "#c4202e"), 0)
    f.box("UnterarmL", (0.140, 0.030, 0.144), (0, -0.120, 0), GOLD, 0.006)


# =================================================================== Lackierwerkstatt
def neonfuchs():
    """Neonfuchs: Fuchsmaske, Neonhoodie, Sprühdosengürtel, Farbspritzer."""
    f = Figure("neonfuchs")
    hood, orange = M("knit", "#2b2340"), M("hair", "#ff7a2a")
    f.body(skin("#caa07c"), hood, M("cotton", "#3a3a44"), M("rubber", "#f0f0f0"), under=M("knit", "#3a2f58"), cuff=M("knit", "#ff4fb0"), glove=M("rubber", "#25c2c7"), belt=M("nylon", "#1a1a20"))
    f.head(ears=False)
    k, t = "Kopf", "Rumpf"
    f.ball(k, (0.160, 0.165, 0.155), (0, 0.180, 0.035), hood, 16, 10)
    for x in (-1, 1):
        f.box(k, (0.034, 0.230, 0.070), (x * 0.136, 0.165, -0.072), M("knit", "#ff4fb0"), 0.012, (0, 0, x * 0.08))
        # Fuchsohren
        f.plate(k, [(x * 0.050, 0.300), (x * 0.150, 0.300), (x * 0.130, 0.450)], 0.040, -0.010, orange, 0.006)
        f.plate(k, [(x * 0.070, 0.310), (x * 0.135, 0.310), (x * 0.124, 0.405)], 0.010, -0.034, WHITE, 0.002)
        f.plate(k, [(x * 0.000, 0.225), (x * 0.115, 0.250), (x * 0.120, 0.120), (x * 0.040, 0.040), (0, 0.040)], 0.030, -0.120, orange, 0.004)
        f.plate(k, [(x * 0.045, 0.120), (x * 0.118, 0.130), (x * 0.040, 0.042), (x * 0.010, 0.070)], 0.010, -0.138, WHITE, 0.002)
        f.plate(k, [(x * 0.022, 0.172), (x * 0.085, 0.200), (x * 0.080, 0.166), (x * 0.040, 0.152)], 0.010, -0.140, M("glow", "#5affea"))
    f.side(k, [(-0.120, 0.140), (-0.120, 0.050), (-0.215, 0.070), (-0.215, 0.092)], 0.064, 0, orange, 0.010)
    f.ball(k, (0.018, 0.014, 0.012), (0, 0.092, -0.218), BLACK, 8, 6)
    colors = ("#ff4fb0", "#25c2c7", "#ffd23a", "#8ce04a", "#ff6a2a", "#7a5cff")
    for i in range(12):
        x, y = -0.18 + (i * 0.137) % 0.36, 0.06 + (i * 0.091) % 0.33
        f.cyl(t, 0.010 + 0.004 * (i % 4), 0.004, (x, y, -0.146), M("neutral", colors[i % 6]), 'Z', 8)
    for i in range(6):
        x = -0.150 + i * 0.060
        f.cyl("Becken", 0.024, 0.090, (x, 0.045, -0.158), M("gloss", colors[i]), 'Y', 10)
        f.cyl("Becken", 0.012, 0.018, (x, 0.098, -0.158), WHITE, 'Y', 8)
    n = "Schwanz"
    f.cone(n, [(0.0, 0.020), (0.030, 0.0), (0.066, -0.120), (0.070, -0.200), (0.050, -0.270)], (0, 0, 0), orange, 12)
    f.cone(n, [(0.051, -0.268), (0.030, -0.320), (0.0, -0.360)], (0, 0, 0), WHITE, 12)


# =================================================================== Mechaniker (baut in der Werkstatt ein, verkauft nichts)
def bolle():
    """Bolle Bremsbacke: gestreiftes Werkstatthemd mit Namensschild und Logo auf dem Rücken, Latzhose, Kappe, Lappen."""
    f = Figure("bolle")
    shirt, stripe, navy = M("cotton", "#c9d4da"), M("cotton", "#2f5f8f"), M("denim", "#27405c")
    f.body(skin("#cf9272"), shirt, navy, M("leather", "#4a3524"), sleeve="rolled", cuff=stripe, belt=M("leather", "#3a2a1c"), belly=0.03, wide=0.03, shin=navy)
    f.head("big", 1.05)
    f.hair("short", M("hair", "#3b2a1e"))
    f.beard("full", M("hair", "#3b2a1e"))
    k, t = "Kopf", "Rumpf"
    # Kappe mit Schirm nach hinten
    f.ball(k, (0.134, 0.080, 0.134), (0, 0.262, 0.004), M("cotton", "#c8502a"), 16, 8)
    f.box(k, (0.180, 0.016, 0.110), (0, 0.250, 0.160), M("cotton", "#c8502a"), 0.008, (0.18, 0, 0))
    f.box(k, (0.080, 0.034, 0.006), (0, 0.290, -0.110), WHITE, 0.003, (0.35, 0, 0))
    # Hemd: Streifen, Kragen, Knöpfe, Taschen, Namensschild
    for x in (-0.205, -0.150, 0.150, 0.205):
        f.box(t, (0.016, 0.392, 0.272), (x, 0.225, 0), stripe, 0.0)
    for x in (-1, 1):
        f.plate(t, [(x * 0.012, 0.415), (x * 0.090, 0.435), (x * 0.105, 0.350), (x * 0.045, 0.345)], 0.012, -0.142, stripe, 0.002)
        f.box(t, (0.092, 0.084, 0.012), (x * 0.130, 0.262, -0.140), shirt, 0.004)
        f.box(t, (0.094, 0.018, 0.016), (x * 0.130, 0.302, -0.141), stripe, 0.003)
        for y in (0.030, -0.040):
            f.box("Oberarm" + ("L" if x < 0 else "R"), (0.150, 0.016, 0.158), (0, y - 0.060, 0), stripe, 0.0)
    f.box(t, (0.094, 0.040, 0.006), (-0.130, 0.340, -0.140), WHITE, 0.010)
    f.box(t, (0.060, 0.008, 0.004), (-0.130, 0.342, -0.1445), M("neutral", "#b8322a"), 0)
    for i in range(5):
        f.cyl(t, 0.007, 0.006, (0, 0.120 + i * 0.055, -0.150 if i < 2 else -0.137), WHITE, 'Z', 8)
    # Rücken: Zahnrad mit gekreuzten Schlüsseln
    red = M("neutral", "#c8502a")
    f.ring(t, 0.078, 0.012, (0, 0.250, 0.134), red, 'Z', 24, 6)
    for i in range(10):
        a = i * TAU / 10
        f.box(t, (0.024, 0.024, 0.010), (math.sin(a) * 0.096, 0.250 + math.cos(a) * 0.096, 0.136), red, 0.002, (0, 0, -a))
    f.bar(t, (-0.050, 0.200, 0.137), (0.050, 0.300, 0.137), 0.014, 0.008, stripe)
    f.bar(t, (0.050, 0.200, 0.137), (-0.050, 0.300, 0.137), 0.014, 0.008, stripe)
    # Ölflecken, Werkzeug, Lappen
    for (x, y, r) in ((0.070, 0.090, 0.022), (-0.080, 0.150, 0.016), (0.120, 0.190, 0.012)):
        f.cyl(t, r, 0.004, (x, y, -0.137), BLACK, 'Z', 10)
    f.box("Becken", (0.050, 0.120, 0.030), (0.200, -0.020, 0.030), M("leather", "#6a4426"), 0.006)
    f.rod("Becken", (0.200, 0.000, 0.030), (0.200, 0.120, 0.030), 0.011, STEEL)
    f.ring("Becken", 0.020, 0.008, (0.200, 0.135, 0.030), STEEL, 'X', 12, 6)
    f.box(k, (0.052, 0.022, 0.003), (-0.070, 0.110, -0.1112), M("neutral", "#3a302a"), 0.002, (0, 0, 0.3))
    n = "Lappen"
    rag = M("cotton", "#c23b2e")
    f.box(n, (0.075, 0.150, 0.012), (0, -0.070, 0), rag, 0.004)
    f.box(n, (0.050, 0.190, 0.010), (0.018, -0.090, 0.012), rag, 0.004, (0, 0, 0.12))


# =================================================================== Straßenrennen (street_race.gd)
def nele():
    """Nitro-Nele: pinker Irokese, weiß-pinker Rennoverall mit Startnummer, Schutzbrille auf der Stirn."""
    f = Figure("nele")
    white, pink, black = M("nylon", "#eef0f2"), M("nylon", "#ff3f9a"), M("nylon", "#1c1d24")
    f.body(skin("#e2b196"), white, white, M("leather", "#ff3f9a"), glove=black, belt=black, cuff=pink)
    f.head("small", 0.92)
    k, t = "Kopf", "Rumpf"
    hot = M("hair", "#ff2f8f")
    f.box(k, (0.242, 0.040, 0.236), (0, 0.255, 0.004), M("hair", "#2a1c26"), 0.012)
    for i in range(7):
        z = -0.105 + i * 0.040
        h = (0.080, 0.112, 0.132, 0.138, 0.124, 0.100, 0.074)[i]
        f.plate(k, [(-0.024, 0.262), (0.024, 0.262), (0.006, 0.262 + h), (-0.010, 0.262 + h * 0.94)], 0.034, z, hot, 0.002)
    f.goggles(black, M("gloss", "#35d8ff"), y=0.238, z=-0.120, r=0.034, strap=pink)
    for x in (-1, 1):
        f.ring(k, 0.016, 0.004, (x * 0.140, 0.112, 0.010), GOLD, 'X', 12, 5)
        f.box(t, (0.050, 0.402, 0.270), (x * 0.186, 0.225, 0), pink, 0.004)
        f.box(t, (0.012, 0.404, 0.272), (x * 0.152, 0.225, 0), black, 0.0)
        s = "L" if x < 0 else "R"
        f.box("Oberschenkel" + s, (0.040, 0.362, 0.206), (x * 0.064, -0.172, 0), pink, 0.004)
        f.box("Schienbein" + s, (0.034, 0.282, 0.178), (x * 0.054, -0.135, 0), pink, 0.004)
        f.box("Oberarm" + s, (0.050, 0.208, 0.158), (x * 0.052, -0.090, 0), pink, 0.004)
    f.box(t, (0.010, 0.350, 0.006), (0, 0.220, -0.136), STEEL, 0.0)
    f.box(t, (0.150, 0.050, 0.150), (0, 0.436, 0.002), pink, 0.012)
    # Startnummer 7 auf Brust und Rücken
    for z, side in ((-0.138, -1), (0.138, 1)):
        x = -0.078 if z < 0 else 0.0
        r = 0.045 if z < 0 else 0.100
        f.cyl(t, r, 0.008, (x, 0.300 if z < 0 else 0.250, z), black, 'Z', 24)
        y = 0.300 if z < 0 else 0.250
        f.box(t, (r * 0.95, r * 0.24, 0.006), (x, y + r * 0.48, z + side * 0.005), white, 0.0)
        f.bar(t, (x + side * r * 0.36, y + r * 0.42, z + side * 0.005), (x - side * r * 0.12, y - r * 0.62, z + side * 0.005), r * 0.26, 0.006, white)


def kalle():
    """Kolben-Kalle: Vokuhila, Walrossbart, Jeansweste ohne Ärmel, Kolben als Halskette, Trucker-Kappe."""
    f = Figure("kalle")
    vest, shirt, jeans = M("denim", "#35557a"), M("cotton", "#24262a"), M("denim", "#2b3a4c")
    f.body(skin("#d9946e"), vest, jeans, M("leather", "#5a3a22"), under=shirt, sleeve="bare", belt=M("leather", "#2a1a10"), belly=0.05, wide=0.05)
    f.head("big", 1.08)
    hair = M("hair", "#c99a4a")
    f.hair("short", hair)
    f.beard("walrus", hair)
    k, t = "Kopf", "Rumpf"
    f.plate(k, [(-0.128, 0.220), (0.128, 0.220), (0.140, -0.090), (0.070, -0.135), (0.0, -0.110), (-0.070, -0.140), (-0.140, -0.090)], 0.046, 0.128, hair, 0.008)
    # Kappe: weiße Front, rotes Netz, Schirm
    f.ball(k, (0.136, 0.078, 0.136), (0, 0.262, 0.004), M("cotton", "#c22f26"), 16, 8)
    f.box(k, (0.170, 0.088, 0.030), (0, 0.300, -0.108), WHITE, 0.012, (0.25, 0, 0))
    f.box(k, (0.190, 0.016, 0.120), (0, 0.256, -0.170), M("cotton", "#c22f26"), 0.008, (-0.12, 0, 0))
    f.cyl(k, 0.022, 0.008, (0, 0.304, -0.126), M("neutral", "#e0a020"), 'Z', 14, rot=(0.25, 0, 0))
    # Kolben an der Kette
    for x in (-1, 1):
        f.rod(t, (x * 0.070, 0.440, -0.080), (x * 0.016, 0.270, -0.172), 0.006, STEEL, 6)
    f.cyl(t, 0.036, 0.052, (0, 0.226, -0.182), STEEL, 'Y', 16)
    for y in (0.236, 0.246):
        f.ring(t, 0.0365, 0.0025, (0, y, -0.182), IRON, 'Y', 16, 4)
    f.rod(t, (0, 0.205, -0.182), (0, 0.150, -0.186), 0.009, IRON, 8)
    f.ring(t, 0.016, 0.007, (0, 0.136, -0.187), IRON, 'Z', 12, 5)
    # Weste: Flicken, Rückenaufnäher mit Flammen
    f.box(t, (0.060, 0.050, 0.006), (-0.170, 0.320, -0.142), M("cotton", "#e0a020"), 0.004)
    f.box(t, (0.044, 0.044, 0.006), (0.172, 0.300, -0.142), M("cotton", "#c22f26"), 0.004)
    f.cyl(t, 0.110, 0.008, (0, 0.250, 0.136), M("cotton", "#17181b"), 'Z', 24)
    for i, h in enumerate((0.060, 0.105, 0.150, 0.112, 0.066)):
        x = (i - 2) * 0.034
        f.plate(t, [(x - 0.022, 0.180), (x + 0.022, 0.180), (x + 0.004, 0.180 + h)], 0.010, 0.140, M("neutral", "#ff8a1f" if i % 2 else "#ffd23a"), 0.0)
    for s, n in ((-1, "L"), (1, "R")):
        f.box("Oberarm" + n, (0.168, 0.060, 0.176), (0, 0.000, 0), vest, 0.010)
        # Tätowierung: Flammenband
        for i in range(4):
            f.box("Unterarm" + n, (0.112, 0.010, 0.116), (0, -0.040 - i * 0.026, 0), M("neutral", "#2a3f63"), 0.0, (0.12 if i % 2 else -0.12, 0, 0))
        f.box("Unterarm" + n, (0.120, 0.030, 0.124), (0, -0.160, 0), M("leather", "#2a1a10"), 0.004)


def vera():
    """Vera Vollgas: schwarze Lederkombi mit Goldstreifen, Helm mit offenem Visier und Zackenkrone, roter Schal."""
    f = Figure("vera")
    black, red = M("leather", "#16161b"), M("cotton", "#c8152a")
    f.body(skin("#c98f70"), black, black, black, glove=M("leather", "#b01226"), belt=GOLD, cuff=GOLD)
    f.head("small", 0.90)
    k, t = "Kopf", "Rumpf"
    shell = M("gloss", "#1a1a20")
    f.box(k, (0.292, 0.130, 0.300), (0, 0.262, 0.010), shell, 0.044)
    f.box(k, (0.292, 0.230, 0.150), (0, 0.140, 0.082), shell, 0.030)
    for x in (-1, 1):
        f.box(k, (0.030, 0.200, 0.200), (x * 0.133, 0.150, -0.005), shell, 0.012)
        f.cyl(k, 0.026, 0.016, (x * 0.152, 0.226, -0.030), GOLD, 'X', 16)
        f.box(k, (0.044, 0.058, 0.060), (x * 0.108, 0.052, -0.110), shell, 0.012)
    f.box(k, (0.176, 0.050, 0.044), (0, 0.040, -0.134), shell, 0.014)
    f.box(k, (0.270, 0.070, 0.020), (0, 0.316, -0.146), M("gloss", "#c8152a"), 0.008, (0.60, 0, 0))
    for i in range(5):
        x = (i - 2) * 0.052
        h = (0.050, 0.072, 0.096, 0.072, 0.050)[i]
        f.plate(k, [(x - 0.022, 0.318), (x + 0.022, 0.318), (x, 0.330 + h)], 0.014, -0.040 + abs(i - 2) * 0.012, GOLD, 0.002)
    for x in (-1, 1):
        f.box(t, (0.014, 0.404, 0.272), (x * 0.120, 0.225, 0), GOLD, 0.0)
        s = "L" if x < 0 else "R"
        f.box("Oberschenkel" + s, (0.012, 0.362, 0.120), (x * 0.078, -0.172, 0), GOLD, 0.0)
        f.box("Schienbein" + s, (0.146, 0.090, 0.050), (0, -0.030, -0.080), M("gloss", "#26262e"), 0.012)
        f.box("Oberarm" + s, (0.164, 0.056, 0.172), (0, 0.000, 0), M("gloss", "#26262e"), 0.018)
    f.box(t, (0.180, 0.062, 0.170), (0, 0.436, 0.000), red, 0.020)
    f.box(t, (0.060, 0.050, 0.040), (0.080, 0.430, 0.080), red, 0.014)
    # Rücken: goldenes V
    for x in (-1, 1):
        f.bar(t, (x * 0.090, 0.340, 0.137), (0, 0.160, 0.137), 0.034, 0.008, GOLD)
    n = "Schal"
    f.box(n, (0.080, 0.180, 0.014), (0, -0.090, 0), red, 0.004)
    f.box(n, (0.070, 0.170, 0.012), (0.030, -0.120, 0.014), red, 0.004, (0, 0, 0.16))
    for i in range(4):
        f.box(n, (0.010, 0.040, 0.008), (-0.030 + i * 0.020, -0.196, 0), red, 0.0)


def toni():
    """Turbo-Toni: Leopardenhemd bis zum Bauch offen, Goldketten, verspiegelte Brille, weiße Hose, Schmalzlocke."""
    f = Figure("toni")
    leo, white = M("cotton", "#d9a14e"), M("cotton", "#ece6d8")
    f.body(skin("#b97a52"), leo, white, M("leather", "#ece6d8"), under=skin("#b97a52"), sleeve="rolled", cuff=leo, glove=M("leather", "#6a3f22"), belt=M("leather", "#8a2f22"))
    f.head("hook", 1.0)
    hair = M("hair", "#15110f")
    f.hair("pomp", hair)
    k, t = "Kopf", "Rumpf"
    for x in (-1, 1):
        f.box(k, (0.020, 0.110, 0.034), (x * 0.121, 0.112, -0.030), hair, 0.004)
        f.box(k, (0.092, 0.056, 0.016), (x * 0.054, 0.180, -0.124), M("gloss", "#ff8a2a"), 0.014)
        f.box(k, (0.098, 0.010, 0.022), (x * 0.054, 0.211, -0.122), GOLD, 0.002)
        f.box(k, (0.010, 0.012, 0.130), (x * 0.126, 0.190, -0.060), GOLD, 0.0)
        # offener Kragen
        f.plate(t, [(x * 0.060, 0.400), (x * 0.115, 0.452), (x * 0.200, 0.420), (x * 0.130, 0.330)], 0.016, -0.146, leo, 0.003)
    f.box(k, (0.020, 0.012, 0.016), (0, 0.186, -0.126), GOLD, 0.0)
    spot = M("neutral", "#3a2415")
    import random
    rng = random.Random(4)
    for i in range(34):
        x, y = rng.uniform(-0.200, 0.200), rng.uniform(0.050, 0.400)
        back = i % 2 == 0
        if not back and abs(x) < 0.110:
            x = 0.150 * (1 if x > 0 else -1) + rng.uniform(-0.03, 0.03)
        f.ring(t, rng.uniform(0.011, 0.017), 0.005, (x, y, 0.133 if back else -0.133), spot, 'Z', 7, 4)
    for n in ("OberarmL", "OberarmR"):
        for i in range(6):
            f.ring(n, 0.013, 0.005, (rng.uniform(-0.05, 0.05), rng.uniform(-0.17, 0.0), 0.077 * (1 if i % 2 else -1)), spot, 'Z', 7, 4)
    for r, y, d in ((0.070, 0.385, 0.007), (0.085, 0.350, 0.006)):
        for i in range(11):
            a = math.pi * (i / 10.0)
            f.ball(t, (d * 1.5, d * 1.5, d * 1.2), (math.cos(a) * r, y - math.sin(a) * r * 0.9, -0.152), GOLD, 8, 5)
    f.cyl(t, 0.026, 0.010, (0, 0.262, -0.156), GOLD, 'Z', 18)
    for x in (-0.03, 0.0, 0.03):
        f.box(t, (0.010, 0.020, 0.004), (x, 0.330 - abs(x), -0.146), hair, 0.002)
    f.box("UnterarmL", (0.122, 0.024, 0.126), (0, -0.166, 0), GOLD, 0.006)


# =================================================================== Handwerker mit dem weißen Van (county_power.gd)
def egon():
    """Egon Kurzschluss: Warnweste, gelber Helm mit Stirnlampe, abstehende angesengte Haare, Kabelrolle über der Schulter."""
    f = Figure("egon")
    blue, vest, tape = M("denim", "#2d4a6c"), M("nylon", "#ff7a1a"), M("neutral", "#e8f0ea")
    f.body(skin("#dba383"), blue, blue, M("leather", "#4a3a24"), glove=M("rubber", "#d84a1e"), belt=M("leather", "#6a4426"), wide=-0.02)
    f.head("big", 0.92)
    k, t = "Kopf", "Rumpf"
    grey = M("hair", "#6b6560")
    f.beard("moustache", grey)
    for i in range(12):
        a = i * TAU / 12
        if math.cos(a) > 0.55:
            continue
        f.cone(k, [(0.020, 0.0), (0.012, 0.045), (0.0, 0.085)], (math.sin(a) * 0.118, 0.205, -math.cos(a) * 0.112), grey, 5)
        f.bar(k, (math.sin(a) * 0.112, 0.200, -math.cos(a) * 0.106), (math.sin(a) * 0.185, 0.170 + 0.03 * (i % 2), -math.cos(a) * 0.175), 0.026, 0.022, grey)
    yellow = M("gloss", "#f5c21c")
    f.ball(k, (0.146, 0.098, 0.150), (0, 0.262, 0.004), yellow, 18, 9)
    f.cyl(k, 0.166, 0.014, (0, 0.254, -0.004), yellow, 'Y', 22)
    f.box(k, (0.030, 0.020, 0.260), (0, 0.352, 0.004), yellow, 0.008)
    f.cyl(k, 0.030, 0.034, (0, 0.296, -0.142), IRON, 'Z', 16)
    f.cyl(k, 0.023, 0.006, (0, 0.296, -0.161), M("glow", "#fff2b0"), 'Z', 16)
    # Ruß auf Nase und Wangen
    for x, y in ((-0.070, 0.118), (0.066, 0.110), (0.020, 0.215)):
        f.box(k, (0.040, 0.016, 0.003), (x, y, -0.1108), M("neutral", "#2c2622"), 0.002, (0, 0, 0.3 if x < 0 else -0.2))
    # Warnweste
    for x in (-1, 1):
        f.box(t, (0.150, 0.360, 0.276), (x * 0.142, 0.235, 0), vest, 0.012)
        f.box(t, (0.034, 0.366, 0.280), (x * 0.110, 0.235, 0), tape, 0.0)
    f.box(t, (0.436, 0.034, 0.282), (0, 0.140, 0), tape, 0.0)
    f.box(t, (0.200, 0.340, 0.012), (0, 0.235, 0.134), vest, 0.004)
    bolt = [(0.018, 0.330), (-0.052, 0.236), (-0.006, 0.236), (-0.022, 0.160), (0.052, 0.262), (0.008, 0.262)]
    f.plate(t, bolt, 0.010, 0.145, M("neutral", "#f5c21c"), 0.0)
    # Kabelrolle quer über der Schulter
    for i in range(4):
        f.ring(t, 0.150 + i * 0.010, 0.010, (0.050 + i * 0.012, 0.225, -0.010 + i * 0.004), M("rubber", "#1e1f22" if i % 2 else "#c42a20"), 'X', 22, 6, (0, 0, -0.42))
    # Gürtel: Zange, Schraubendreher, Phasenprüfer
    f.box("Becken", (0.060, 0.110, 0.034), (-0.196, -0.010, -0.020), M("leather", "#6a4426"), 0.006)
    for z, c in ((-0.034, "#d84a1e"), (-0.008, "#f5c21c")):
        f.rod("Becken", (-0.198, 0.030, z), (-0.198, 0.110, z), 0.011, M("rubber", c))
    n = "Zange"
    for x in (-1, 1):
        f.bar(n, (x * 0.004, 0.0, 0), (x * 0.020, -0.100, 0), 0.014, 0.012, M("rubber", "#d84a1e"))
    f.cyl(n, 0.014, 0.014, (0, 0.004, 0), STEEL, 'Z', 12)
    f.bar(n, (0, 0.004, 0), (0, 0.040, 0), 0.020, 0.012, STEEL)


for make in (kraehe, motte, qualm, silas, eisenzoll, vito, donnerhall, ruth, seidenstich, zwirn, kohlhammer, konserven, kassandra,
             enzo, valentina, zimt, karat, opalia, oktan, doerte, schorsch, fritzi, achsbruch, chrom, rabatt, neonfuchs, bolle,
             nele, kalle, vera, toni, egon):
    make()

bpy.context.view_layer.update()
if BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
export_collection(C, GLB)
