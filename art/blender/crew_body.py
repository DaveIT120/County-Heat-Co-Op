"""County Heat Co-Op - Körperbaukasten für alle Figuren (Zivilisten, Polizei, SEK, Wachleute, Bar).

Wie Direktor Kranich (heist_boss.py): blockig im Stil des Spiels, aber mit abgerundeten Kanten,
Nähten, Taschen, Knöpfen, Händen mit Fingern, Schuhen mit Sohle und Schnürsenkeln und Haarsträhnen.
Jede Wurzel gehört zu einem Gelenk von crew_model.gd und liegt genau im Volumen der Box, die sie
ersetzt (Godot-Achsen, vorne = -Z). Die Farben kommen nicht aus Blender: jedes Material heißt
"Slot.N" und wird in Godot (crew_body_rig.gd) auf die Farben der jeweiligen Figur gelegt:

  0 Haut  1 Oberteil  2 Hose  3 Schuh  4 Sohle  5 Naht  6 Metall  7 Haar  8 Gürtel
  9 Weiß (Kragen, Senkel)  10 Haut dunkel (Ohrmuschel, Knöchel)  11 Oberteil dunkel (Bündchen, Nähte)

Wurzeln: RumpfShirt, RumpfHemd, RumpfUniform, Becken, BeckenUniform, OberarmL/R, UnterarmHautL/R,
UnterarmLangL/R, OberschenkelL/R, Schienbein, SchuhSneaker, SchuhStiefel, Kopf, Haar0, Haar1, HaarHinten.

Run:  blender -b -P crew_body.py -- <glb_path> <blend_path>
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB = argv[0] if argv else "/tmp/crew_body.glb"
BLEND = argv[1] if len(argv) > 1 else "/tmp/crew_body.blend"
reset()

PREVIEW = ["#c98e69", "#7a3b30", "#355880", "#272727", "#d2c8a9", "#6984a0", "#b9b2a4", "#392a24",
           "#2a1d17", "#efe9de", "#a86a50", "#5a2a22"]
S = [mat(f"Slot.{i}", PREVIEW[i], 0.6 if i == 6 else 0.0, 0.6) for i in range(12)]
SKIN, TOP, PANTS, SHOE, SOLE, SEAM, METAL, HAIR, BELT, WHITE, SKIN_DARK, TOP_DARK = S
C = new_coll("Crew")
random.seed(7)


def G(x, y, z):
    return gd(x, y, z)


def root(name):
    return empty(name, Vector(), None, C)


def gbox(name, size, at, m, parent, bevel=0.0, rot=None, segs=2):
    """size/at in Godot-Achsen (Breite x, Höhe y, Tiefe z)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((size[0], size[2], size[1])), verts=bm.verts)
    o = mesh_obj(name, bm, m, parent, C, G(*at), bevel=bevel, segs=segs)
    if rot:
        o.rotation_euler = (rot[0], -rot[2], rot[1])
    return o


def tbox(name, bottom, top, y0, y1, m, parent, bevel=0.0, at=(0, 0), segs=2, shift=(0.0, 0.0)):
    """Kegelstumpf-Quader: bottom/top = (Breite, Tiefe) bei Höhe y0/y1, Mitte at=(x, z).
    shift verschiebt die Oberseite (x, z) – für schräge Glieder."""
    bm = bmesh.new()
    vs = []
    for (w, d), y, (sx, sz) in ((bottom, y0, (0, 0)), (top, y1, shift)):
        for cx, cz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(bm.verts.new(G(at[0] + sx + cx * w / 2, y, at[1] + sz + cz * d / 2)))
    for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, m, parent, C, Vector(), bevel=bevel, segs=segs)


def strip(name, a, b, w, d, m, parent):
    """Dünne Leiste von a nach b (Godot-Punkte), w quer, d Tiefe – Nähte, Falten, Senkel."""
    return beam_between(name, G(*a), G(*b), w, d, m, parent, C)


def button(name, at, r, m, parent, axis='Z'):
    return cyl(name, r, 0.006, G(*at), m, parent, C, axis={'X': 'X', 'Y': 'Z', 'Z': 'Y'}[axis], seg=10, bevel=0.0015)


# ------------------------------------------------------------------ Oberkörper (Drehpunkt _torso)
# Ersetzt Box 0.44 x 0.39 x 0.255 bei y 0.23 und den Hals 0.113 x 0.079 x 0.119 bei y 0.425.
FRONT = -0.1275


def torso_base(r, cloth):
    # Brustkorb leicht breiter als die Taille, Schultern gerundet.
    tbox("Taille", (0.40, 0.235), (0.43, 0.25), 0.04, 0.22, cloth, r, 0.03)
    tbox("Brust", (0.43, 0.25), (0.44, 0.245), 0.21, 0.36, cloth, r, 0.035)
    tbox("Schulter", (0.44, 0.245), (0.36, 0.21), 0.355, 0.425, cloth, r, 0.04)
    tbox("Hals", (0.105, 0.11), (0.10, 0.105), 0.39, 0.465, SKIN, r, 0.025)
    tbox("Nacken", (0.11, 0.05), (0.10, 0.04), 0.40, 0.46, SKIN, r, 0.015, at=(0, 0.035))
    for s in (-1, 1):
        # Seitennaht und Schulternaht
        strip(f"Seitennaht{s}", (s * 0.214, 0.06, 0), (s * 0.219, 0.35, 0), 0.006, 0.004, TOP_DARK, r)
        strip(f"Schulternaht{s}", (s * 0.06, 0.427, 0.0), (s * 0.20, 0.39, 0.0), 0.006, 0.004, TOP_DARK, r)
        # Stofffalten unter den Achseln
        for k in range(3):
            y = 0.27 - k * 0.035
            strip(f"Falte{s}{k}", (s * 0.205, y, FRONT + 0.02), (s * (0.15 - k * 0.012), y - 0.035, FRONT - 0.003),
                  0.007, 0.004, TOP_DARK, r)


def rumpf_shirt():
    r = root("RumpfShirt")
    torso_base(r, TOP)
    # Rippbündchen um den Hals und Saum
    torus("Rippkragen", 0.064, 0.009, G(0, 0.428, 0.0), TOP_DARK, r, C, axis='Z', seg=20, mseg=6)
    tbox("Saum", (0.41, 0.245), (0.41, 0.245), 0.038, 0.062, TOP_DARK, r, 0.008)
    # Bauchfalten
    for k in range(2):
        strip(f"Bauchfalte{k}", (-0.12 + k * 0.05, 0.13 + k * 0.03, FRONT - 0.003), (0.10 + k * 0.03, 0.10 + k * 0.035, FRONT - 0.003),
              0.006, 0.004, TOP_DARK, r)


def hemd_front(r, pockets):
    # Knopfleiste, Knöpfe, Stehkragen mit Spitzen
    gbox("Knopfleiste", (0.034, 0.37, 0.006), (0, 0.235, FRONT - 0.002), TOP_DARK, r)
    for i in range(6):
        button(f"Knopf{i}", (0, 0.39 - i * 0.06, FRONT - 0.006), 0.009, WHITE, r)
    torus("Kragensteg", 0.066, 0.011, G(0, 0.432, 0.0), TOP, r, C, axis='Z', seg=20, mseg=4, square=True)
    for s in (-1, 1):
        prism(f"Kragenspitze{s}", [(s * 0.006, 0.44), (s * 0.075, 0.43), (s * 0.05, 0.375), (s * 0.012, 0.40)], 0.012,
              G(0, 0, -0.068), TOP, r, C, axis='Y', bevel=0.002)
    if pockets:
        for s in (-1, 1):
            gbox(f"Tasche{s}", (0.10, 0.10, 0.012), (s * 0.105, 0.285, FRONT - 0.004), TOP, r, 0.004)
            gbox(f"Klappe{s}", (0.106, 0.032, 0.016), (s * 0.105, 0.34, FRONT - 0.008), TOP_DARK, r, 0.004)
            button(f"Taschenknopf{s}", (s * 0.105, 0.333, FRONT - 0.017), 0.008, METAL, r)
            # Schulterklappen
            gbox(f"Schulterklappe{s}", (0.12, 0.012, 0.05), (s * 0.155, 0.415, 0.0), TOP_DARK, r, 0.004,
                 rot=(0, 0, s * -0.32))
            button(f"Klappenknopf{s}", (s * 0.11, 0.432, -0.01), 0.007, METAL, r, 'Y')
    else:
        gbox("Brusttasche", (0.085, 0.09, 0.01), (-0.11, 0.29, FRONT - 0.003), TOP_DARK, r, 0.003)


def rumpf_hemd():
    r = root("RumpfHemd")
    torso_base(r, TOP)
    hemd_front(r, False)


def rumpf_uniform():
    r = root("RumpfUniform")
    torso_base(r, TOP)
    hemd_front(r, True)


# ------------------------------------------------------------------ Becken (Drehpunkt _hips)
# Ersetzt Box 0.34 x 0.19 x 0.24 bei y -0.012.
def becken(name, duty):
    r = root(name)
    tbox("Sitz", (0.31, 0.215), (0.34, 0.235), -0.105, 0.05, PANTS, r, 0.03)
    tbox("Bund", (0.34, 0.235), (0.338, 0.232), 0.045, 0.082, PANTS, r, 0.012)
    gbox("Guertel", (0.346, 0.03, 0.242), (0, 0.062, 0), BELT, r, 0.008)
    gbox("Schnalle", (0.05, 0.038, 0.012), (0, 0.062, -0.124), METAL, r, 0.004)
    gbox("Dorn", (0.03, 0.02, 0.014), (0, 0.062, -0.127), BELT, r, 0.002)
    for i, x in enumerate((-0.15, -0.075, 0.075, 0.15)):
        gbox(f"Schlaufe{i}", (0.014, 0.042, 0.008), (x, 0.062, -0.122), PANTS, r, 0.002)
        gbox(f"SchlaufeH{i}", (0.014, 0.042, 0.008), (x, 0.062, 0.122), PANTS, r, 0.002)
    # Hosenschlitz und Taschen-Nähte vorne, Gesäßtaschen hinten
    strip("Schlitz", (0.012, 0.04, -0.119), (0.02, -0.07, -0.113), 0.005, 0.004, SEAM, r)
    for s in (-1, 1):
        strip(f"TascheVorn{s}", (s * 0.08, 0.042, -0.119), (s * 0.155, -0.02, -0.108), 0.005, 0.004, SEAM, r)
        gbox(f"Gesaesstasche{s}", (0.095, 0.085, 0.008), (s * 0.08, -0.01, 0.119), PANTS, r, 0.003)
        strip(f"GesaessNaht{s}", (s * 0.034, 0.03, 0.124), (s * 0.126, 0.03, 0.124), 0.004, 0.003, SEAM, r)
    if duty:
        # Dienstgürtel: Holster-Laschen, Handschellen-Etui, Funkgerät
        gbox("Dienstguertel", (0.352, 0.045, 0.248), (0, 0.06, 0), BELT, r, 0.008)
        gbox("Holster", (0.05, 0.11, 0.08), (0.185, 0.0, -0.02), BELT, r, 0.01)
        gbox("Etui", (0.06, 0.045, 0.04), (-0.12, 0.06, 0.11), BELT, r, 0.008)
        gbox("Funk", (0.045, 0.075, 0.03), (-0.182, 0.04, 0.03), BELT, r, 0.008)
        for k in range(3):
            button(f"Niete{k}", (-0.06 + k * 0.06, 0.06, -0.127), 0.006, METAL, r)


# ------------------------------------------------------------------ Arme
# Oberarm (Drehpunkt Schulter): Ärmel 0.138 x 0.167 x 0.146 bei y -0.06, Haut 0.117 x 0.092 x 0.119 bei y -0.154.
def oberarm(side):
    r = root("OberarmL" if side < 0 else "OberarmR")
    tbox("Aermel", (0.136, 0.144), (0.128, 0.14), -0.142, 0.012, TOP, r, 0.035)
    gbox("Schulterkappe", (0.13, 0.04, 0.138), (0, 0.008, 0), TOP, r, 0.03)
    tbox("Saum", (0.14, 0.148), (0.14, 0.148), -0.146, -0.12, TOP_DARK, r, 0.008)
    tbox("Bizeps", (0.104, 0.11), (0.114, 0.12), -0.2, -0.11, SKIN, r, 0.03)
    strip("Aermelnaht", (side * 0.066, 0.0, 0.0), (side * 0.068, -0.12, 0.0), 0.005, 0.003, TOP_DARK, r)


def hand(r, side):
    """Hand hängt nach unten, Handfläche nach innen (zur Körpermitte), Daumen vorne (-Z)."""
    inner = -side
    tbox("Handgelenk", (0.084, 0.094), (0.09, 0.1), -0.2, -0.17, SKIN, r, 0.02)
    gbox("Handrücken", (0.07, 0.07, 0.112), (0.006 * side, -0.22, -0.006), SKIN, r, 0.02)
    for i in range(4):
        z = -0.042 + i * 0.027
        length = (0.052, 0.058, 0.055, 0.046)[i]
        gbox(f"Finger{i}", (0.05, length, 0.023), (inner * 0.006, -0.255 - length * 0.5 + 0.008, z), SKIN, r, 0.01)
        gbox(f"Knoechel{i}", (0.054, 0.012, 0.024), (inner * 0.004, -0.255, z), SKIN_DARK, r, 0.005)
    th = gbox("Daumen", (0.034, 0.06, 0.03), (inner * 0.022, -0.232, -0.062), SKIN, r, 0.012, rot=(0.35, 0, inner * 0.25))


def unterarm(side, sleeve):
    r = root(("UnterarmLang" if sleeve else "UnterarmHaut") + ("L" if side < 0 else "R"))
    if sleeve:
        tbox("Aermel", (0.1, 0.106), (0.112, 0.116), -0.19, 0.004, TOP, r, 0.03)
        tbox("Manschette", (0.106, 0.112), (0.106, 0.112), -0.2, -0.165, TOP_DARK, r, 0.01)
        button("Manschettenknopf", (side * 0.054, -0.185, 0.02), 0.007, WHITE, r, 'X')
        for k in range(2):
            strip(f"Falte{k}", (-0.05, -0.03 - k * 0.04, -0.056), (0.05, -0.045 - k * 0.04, -0.056), 0.006, 0.004, TOP_DARK, r)
    else:
        tbox("Unterarm", (0.088, 0.094), (0.106, 0.11), -0.19, 0.004, SKIN, r, 0.03)
    hand(r, side)


# ------------------------------------------------------------------ Beine
# Oberschenkel 0.15 x 0.35 x 0.19 bei y -0.17 (Naht außen bei x ±0.075).
def oberschenkel(side):
    r = root("OberschenkelL" if side < 0 else "OberschenkelR")
    tbox("Bein", (0.136, 0.17), (0.15, 0.19), -0.345, 0.0, PANTS, r, 0.03)
    strip("Aussennaht", (side * 0.075, -0.02, 0.0), (side * 0.068, -0.34, 0.0), 0.006, 0.004, SEAM, r)
    strip("Innennaht", (-side * 0.068, -0.08, 0.0), (-side * 0.066, -0.34, 0.0), 0.005, 0.003, SEAM, r)
    for k in range(3):
        y = -0.30 + k * 0.022
        strip(f"Knie{k}", (-0.05, y, -0.087), (0.05, y - 0.008, -0.088), 0.005, 0.003, SEAM, r)


# Schienbein 0.125 x 0.31 x 0.16 bei y -0.145; Schuh 0.15 x 0.113 x 0.25 bei (0, -0.353, -0.05); Sohle darunter.
def schienbein():
    r = root("Schienbein")
    tbox("Bein", (0.122, 0.155), (0.128, 0.162), -0.3, 0.01, PANTS, r, 0.028)
    tbox("Umschlag", (0.132, 0.166), (0.132, 0.166), -0.305, -0.268, PANTS, r, 0.01)
    strip("Saumnaht", (-0.065, -0.27, -0.084), (0.065, -0.27, -0.084), 0.004, 0.003, SEAM, r)


def schuh_sneaker():
    r = root("SchuhSneaker")
    tbox("Ferse", (0.146, 0.11), (0.138, 0.1), -0.39, -0.3, SHOE, r, 0.03, at=(0, 0.02))
    gbox("Vorfuss", (0.146, 0.075, 0.17), (0, -0.355, -0.085), SHOE, r, 0.035)
    gbox("Zehenkappe", (0.144, 0.05, 0.06), (0, -0.37, -0.15), WHITE, r, 0.025)
    gbox("Zunge", (0.07, 0.07, 0.05), (0, -0.32, -0.06), SHOE, r, 0.015, rot=(-0.35, 0, 0))
    gbox("Mittelsohle", (0.152, 0.03, 0.252), (0, -0.403, -0.05), SOLE, r, 0.012)
    gbox("Laufsohle", (0.148, 0.012, 0.248), (0, -0.418, -0.05), BELT, r, 0.005)
    for i in range(4):
        z = -0.07 - i * 0.026
        strip(f"Senkel{i}", (-0.036, -0.322 - i * 0.008, z), (0.036, -0.322 - i * 0.008, z), 0.008, 0.006, WHITE, r)
    for s in (-1, 1):
        strip(f"Streifen{s}", (s * 0.075, -0.37, 0.01), (s * 0.076, -0.33, -0.12), 0.014, 0.004, WHITE, r)
    gbox("Fersenlasche", (0.05, 0.05, 0.012), (0, -0.315, 0.076), SOLE, r, 0.004)


def schuh_stiefel():
    r = root("SchuhStiefel")
    tbox("Schaft", (0.14, 0.17), (0.138, 0.168), -0.39, -0.23, SHOE, r, 0.025)
    gbox("Vorfuss", (0.148, 0.08, 0.16), (0, -0.36, -0.1), SHOE, r, 0.035)
    gbox("Zehenkappe", (0.146, 0.045, 0.06), (0, -0.375, -0.16), SHOE, r, 0.025)
    gbox("Sohle", (0.156, 0.028, 0.258), (0, -0.405, -0.05), SOLE, r, 0.008)
    for i in range(6):
        gbox(f"Profil{i}", (0.15, 0.008, 0.014), (0, -0.421, 0.06 - i * 0.04), SOLE, r)
    gbox("Absatz", (0.15, 0.03, 0.07), (0, -0.405, 0.045), SOLE, r, 0.006)
    for i in range(5):
        y = -0.25 - i * 0.025
        for s in (-1, 1):
            button(f"Haken{s}{i}", (s * 0.03, y, -0.088 - (0.02 if i > 2 else 0)), 0.006, METAL, r)
        strip(f"Senkel{i}", (-0.03, y, -0.09 - (0.02 if i > 2 else 0)), (0.03, y - 0.012, -0.09 - (0.02 if i > 2 else 0)), 0.006, 0.005, BELT, r)
    gbox("Zugschlaufe", (0.04, 0.04, 0.01), (0, -0.225, 0.085), BELT, r, 0.004)


# ------------------------------------------------------------------ Kopf (Drehpunkt _head)
# Schädel 0.237 x 0.232 x 0.219 bei y 0.156, Kiefer 0.173 x 0.059 x 0.185 bei (0, 0.052, -0.02),
# Ohren 0.027 x 0.058 x 0.047 bei (±0.122, 0.147, 0.011). Die Vorderseite bleibt bei z -0.1095 flach,
# dort sitzen Augen, Brauen und Mund aus crew_face.gd.
def kopf():
    r = root("Kopf")
    gbox("Schaedel", (0.236, 0.226, 0.218), (0, 0.159, 0), SKIN, r, 0.028, segs=3)
    tbox("Kiefer", (0.15, 0.17), (0.2, 0.2), 0.022, 0.1, SKIN, r, 0.025, at=(0, -0.012))
    gbox("Kinn", (0.09, 0.03, 0.03), (0, 0.04, -0.095), SKIN, r, 0.012)
    for s in (-1, 1):
        gbox(f"Wange{s}", (0.05, 0.05, 0.02), (s * 0.07, 0.115, -0.1), SKIN, r, 0.015)
        gbox(f"Ohr{s}", (0.022, 0.062, 0.048), (s * 0.124, 0.147, 0.011), SKIN, r, 0.009)
        gbox(f"Ohrmuschel{s}", (0.008, 0.038, 0.026), (s * 0.134, 0.15, 0.012), SKIN_DARK, r, 0.003)
        gbox(f"Ohrlaeppchen{s}", (0.018, 0.018, 0.022), (s * 0.123, 0.115, 0.016), SKIN, r, 0.008)


def strands(r, base_y, top_y, x0, x1, z0, z1, count, m, lean=0.0):
    """Haarsträhnen als gekippte, abgerundete Lamellen mit leichtem Zufall."""
    for i in range(count):
        u = (i + 0.5) / count
        x = x0 + (x1 - x0) * u
        h = top_y - base_y
        z = z0 + (z1 - z0) * random.random() * 0.15
        gbox(f"Straehne{i}", ((x1 - x0) / count * 1.25, h * random.uniform(0.85, 1.1), z1 - z0),
             (x, base_y + h * 0.5 + random.uniform(-0.004, 0.006), (z0 + z1) * 0.5), m, r, 0.012,
             rot=(random.uniform(-0.05, 0.05), 0, lean + random.uniform(-0.08, 0.08)))


def haar_hinten(r):
    gbox("Hinterkopf", (0.24, 0.09, 0.036), (0, 0.208, 0.103), HAIR, r, 0.012)
    gbox("Nackenhaar", (0.2, 0.04, 0.03), (0, 0.16, 0.106), HAIR, r, 0.01)
    for s in (-1, 1):
        gbox(f"Schlaefe{s}", (0.016, 0.07, 0.15), (s * 0.12, 0.215, 0.02), HAIR, r, 0.006)
        gbox(f"Koteletten{s}", (0.014, 0.05, 0.03), (s * 0.12, 0.175, -0.06), HAIR, r, 0.005)


def haar0():
    r = root("Haar0")
    haar_hinten(r)
    gbox("Kappe", (0.244, 0.05, 0.246), (0, 0.262, 0.004), HAIR, r, 0.02)
    strands(r, 0.265, 0.318, -0.11, 0.115, -0.08, 0.11, 7, HAIR, lean=0.15)
    # Pony fällt schräg in die Stirn
    for i in range(4):
        gbox(f"Pony{i}", (0.05, 0.05, 0.026), (0.02 + i * 0.03, 0.245 - i * 0.004, -0.11), HAIR, r, 0.012,
             rot=(0.1, 0, -0.25 - i * 0.05))


def haar1():
    r = root("Haar1")
    haar_hinten(r)
    gbox("Kurz", (0.242, 0.055, 0.244), (0, 0.258, 0.004), HAIR, r, 0.022)
    for i in range(9):
        x = -0.1 + i * 0.025
        strip(f"Rille{i}", (x, 0.287, -0.1), (x + 0.004, 0.287, 0.1), 0.006, 0.004, SKIN_DARK, r)


def haar_nur_hinten():
    r = root("HaarHinten")
    haar_hinten(r)


# ------------------------------------------------------------------ Bar-Figuren (cast_style.female_body)
# Sanduhr-Oberkörper für frame = 1 (Godot skaliert x), Brust für bust = 1 (Godot skaliert z und schiebt sie
# nach vorn), Hüfte 0.40 x 0.17 x 0.25 mit Gesäß.
def rumpf_frau():
    r = root("RumpfFrau")
    tbox("Bauch", (0.30, 0.205), (0.26, 0.19), 0.055, 0.16, TOP, r, 0.03)
    tbox("Taille", (0.25, 0.18), (0.32, 0.21), 0.155, 0.285, TOP, r, 0.03)
    tbox("Schulter", (0.33, 0.215), (0.34, 0.215), 0.28, 0.395, TOP, r, 0.035)
    tbox("Schulterkuppe", (0.34, 0.215), (0.28, 0.18), 0.39, 0.425, TOP, r, 0.03)
    tbox("Hals", (0.09, 0.095), (0.085, 0.09), 0.39, 0.465, SKIN, r, 0.022)
    torus("Ausschnitt", 0.058, 0.008, G(0, 0.42, 0.0), TOP_DARK, r, C, axis='Z', seg=20, mseg=6)
    tbox("Saum", (0.305, 0.21), (0.305, 0.21), 0.052, 0.072, TOP_DARK, r, 0.008)
    for s_ in (-1, 1):
        strip(f"Naht{s_}", (s_ * 0.15, 0.07, 0), (s_ * 0.125, 0.22, 0), 0.006, 0.004, TOP_DARK, r)
        strip(f"NahtOben{s_}", (s_ * 0.125, 0.22, 0), (s_ * 0.17, 0.39, 0), 0.006, 0.004, TOP_DARK, r)


def brust_frau():
    r = root("BrustFrau")
    for s_ in (-1, 1):
        gbox(f"Brust{s_}", (0.138, 0.118, 0.108), (s_ * 0.07, 0.30, 0.0), TOP, r, 0.04, rot=(0.18, 0, 0), segs=3)
        gbox(f"Unterbrust{s_}", (0.118, 0.058, 0.078), (s_ * 0.07, 0.245, 0.015), TOP, r, 0.025, rot=(-0.35, 0, 0))


def becken_frau():
    r = root("BeckenFrau")
    tbox("Huefte", (0.36, 0.23), (0.40, 0.25), -0.097, 0.04, PANTS, r, 0.035, at=(0, 0.012))
    tbox("Bund", (0.38, 0.24), (0.36, 0.23), 0.035, 0.073, PANTS, r, 0.015, at=(0, 0.012))
    gbox("Gesaess", (0.33, 0.1, 0.08), (0, -0.04, 0.12), PANTS, r, 0.035, segs=3)
    gbox("Guertel", (0.37, 0.022, 0.244), (0, 0.055, 0.012), BELT, r, 0.008)
    gbox("Schnalle", (0.04, 0.03, 0.01), (0, 0.055, -0.112), METAL, r, 0.004)


rumpf_frau()
brust_frau()
becken_frau()
rumpf_shirt()
rumpf_hemd()
rumpf_uniform()
becken("Becken", False)
becken("BeckenUniform", True)
for side in (-1, 1):
    oberarm(side)
    unterarm(side, False)
    unterarm(side, True)
    oberschenkel(side)
schienbein()
schuh_sneaker()
schuh_stiefel()
kopf()
haar0()
haar1()
haar_nur_hinten()

bpy.context.view_layer.update()
report(C)
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
export_collection(C, GLB)
