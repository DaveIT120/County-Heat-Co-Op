"""County Heat Co-Op - Direktor Aurel Kranich, der Endgegner des Uhrwerk-Heists (Blender 5.3).

Blockig wie alle Figuren, aber mit echten Texturen (Nadelstreifen-Gehrock, Brokatweste, graviertes
Messing, Leder, Seide). Jede Wurzel gehört zu genau einem Gelenk von crew_model.gd und ist um dessen
Drehpunkt modelliert (Godot-Achsen, vorne = -Z). Bewegliche Kleinteile sind eigene Wurzeln:

  Becken, Rumpf, Kopf, OberarmL/R, UnterarmL (Uhrwerk-Prothese), UnterarmR, OberschenkelL/R,
  SchienbeinL/R, SchossL/R (Rockschöße, Drehpunkt an der Taille), Monokelkette (Pendel am Monokel),
  ZahnradA/B (drehen sich in der Prothese), Rueckenuhr, Stundenzeiger, Minutenzeiger, Pendel,
  Revolver (Lauf nach -Z, Griff am Ursprung).

L = linke Körperseite (Godot -X), R = rechte (+X). Das Gesicht (Augen, Brauen, Mund, Schnurrbart)
baut heist_central/kranich_face.gd in Godot, damit es sprechen und Grimassen ziehen kann.

Run:  blender -b -P heist_boss.py -- <glb_path> <blend_path> <texture_dir>
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB = argv[0] if argv else "/tmp/heist_boss.glb"
BLEND = argv[1] if len(argv) > 1 else "/tmp/heist_boss.blend"
TEX = argv[2] if len(argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex_boss")
reset()

TILE = {}


def tmat(name, image, tile, metal=0.0, rough=0.6, tint=None):
    """Material mit kachelnder Bildtextur. tile = Meter pro Textur-Kachel (Box-Projektion)."""
    m = mat(name, tint or "#ffffff", metal, rough)
    nt = m.node_tree
    img = bpy.data.images.load(os.path.join(TEX, image + ".png"), check_existing=True)
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    node.interpolation = 'Linear'
    nt.links.new(node.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    TILE[name] = tile
    return m


GEHROCK = tmat("Kranich Gehrock", "gehrock", 0.30, 0.0, 0.72)
BROKAT = tmat("Kranich Brokat", "brokat", 0.14, 0.15, 0.5)
NADEL = tmat("Kranich Nadelstreifen", "nadelstreifen", 0.26, 0.0, 0.75)
MESSING = tmat("Kranich Messing", "messing", 0.22, 0.9, 0.3)
STAHL = tmat("Kranich Stahl", "stahl", 0.18, 0.85, 0.35)
LEDER = tmat("Kranich Leder", "leder", 0.12, 0.1, 0.28)
SEIDE = tmat("Kranich Seide", "seide", 0.35, 0.05, 0.35)
HAAR = tmat("Kranich Haar", "haar", 0.12, 0.0, 0.8)
LEINEN = tmat("Kranich Leinen", "leinen", 0.20, 0.0, 0.7)
DIAL = tmat("Kranich Zifferblatt", "zifferblatt", 1.0, 0.0, 0.4)
HAUT = mat("Kranich Haut", "#cf9575", 0.0, 0.62)
NASE = mat("Kranich Nase", "#c98466", 0.0, 0.6)
KRAWATTE = mat("Kranich Krawatte", "#4e0c14", 0.2, 0.4)
GAMASCHE = mat("Kranich Gamasche", "#bdb6a6", 0.0, 0.8)
SOHLE = mat("Kranich Sohle", "#141113", 0.0, 0.9)
GRIFF = mat("Kranich Elfenbein", "#e6dcc4", 0.0, 0.35)
GLAS = mat("Kranich Monokelglas", "#d8eef2", 0.6, 0.02, alpha=0.28)
GLIMM = mat("Kranich Glimmlicht", "#ffb347", 0.0, 0.3, emit="#ff9a2a", strength=2.5)
ZEIGER = mat("Kranich Zeiger", "#1d1514", 0.6, 0.3)

C = new_coll("Kranich")


def G(x, y, z):
    return gd(x, y, z)


def root(name):
    return empty(name, Vector(), None, C)


def gbox(name, size, at, m, parent, bevel=0.0, rot=None):
    o = box(name, (size[0], size[2], size[1]), G(*at), m, parent, C, bevel=bevel)
    if rot:
        o.rotation_euler = rot
    return o


def gcyl(name, r, depth, at, m, parent, axis='Y', seg=16, r2=None, bevel=0.0):
    return cyl(name, r, depth, G(*at), m, parent, C, axis={'X': 'X', 'Y': 'Z', 'Z': 'Y'}[axis], seg=seg, r2=r2, bevel=bevel)


def plate(name, pts, depth, z, m, parent):
    """Polygon in der Godot-XY-Ebene, depth entlang Godot-Z, Mitte bei z."""
    return prism(name, pts, depth, G(0, 0, z), m, parent, C, axis='Y')


def gear(name, r, teeth, thick, m, parent, axis='Z', at=(0, 0, 0)):
    """Zahnrad (Godot-Achse axis) mit Zähnen, Speichen und Nabe."""
    holder = empty(name, G(*at), parent, C)
    gcyl(name + "Kranz", r * 0.86, thick, (0, 0, 0), m, holder, axis, seg=max(12, teeth))
    for i in range(teeth):
        a = i / teeth * TAU
        o = math.cos(a) * r * 0.93, math.sin(a) * r * 0.93
        if axis == 'Z':
            t = gbox(f"{name}Zahn{i}", (r * 0.22, r * 0.2, thick), (o[0], o[1], 0), m, holder)
            t.rotation_euler = (0, a, 0)
        elif axis == 'X':
            t = gbox(f"{name}Zahn{i}", (thick, r * 0.2, r * 0.22), (0, o[1], o[0]), m, holder)
            t.rotation_euler = (a, 0, 0)
        else:
            t = gbox(f"{name}Zahn{i}", (r * 0.22, thick, r * 0.2), (o[0], 0, o[1]), m, holder)
            t.rotation_euler = (0, 0, a)
    gcyl(name + "Nabe", r * 0.28, thick * 1.5, (0, 0, 0), STAHL, holder, axis, seg=10)
    return holder


# ------------------------------------------------------------------ Becken (Hüfte, Drehpunkt crew_model._hips)
b = root("Becken")
gbox("Sitz", (0.35, 0.21, 0.25), (0, -0.015, 0), NADEL, b, 0.008)
gbox("RockHinten", (0.39, 0.23, 0.03), (0, -0.02, 0.137), GEHROCK, b, 0.006)
for s in (-1, 1):
    gbox(f"RockSeite{s}", (0.03, 0.23, 0.27), (s * 0.195, -0.02, 0.0), GEHROCK, b, 0.006)
    gbox(f"RockVorn{s}", (0.10, 0.20, 0.03), (s * 0.155, -0.01, -0.137), GEHROCK, b, 0.006)
# Westenspitzen ragen unter dem Rock hervor
for s in (-1, 1):
    plate(f"Westenspitze{s}", [(0, 0.09), (s * 0.11, 0.09), (s * 0.10, 0.03), (s * 0.02, -0.02)], 0.02, -0.133, BROKAT, b)
# Uhrkette mit Anhänger an der Hüfte
for i in range(6):
    t = i / 5
    gbox(f"Kette{i}", (0.012, 0.012, 0.008), (0.06 + t * 0.06, 0.06 - math.sin(t * math.pi) * 0.04, -0.15), MESSING, b)
gcyl("Anhaenger", 0.018, 0.008, (0.125, 0.045, -0.152), MESSING, b, 'Z', seg=10)

# ------------------------------------------------------------------ Rumpf (Drehpunkt _torso, Hals bei y 0.43)
t = root("Rumpf")
gbox("Rock", (0.46, 0.40, 0.27), (0, 0.225, 0), GEHROCK, t, 0.01)
gbox("Weste", (0.40, 0.36, 0.02), (0, 0.215, -0.136), BROKAT, t)
for s in (-1, 1):
    # Rockfront außerhalb des V-Ausschnitts, darüber die Seidenrevers mit Kerbe.
    plate(f"Front{s}", [(s * 0.03, 0.10), (s * 0.12, 0.425), (s * 0.232, 0.425), (s * 0.232, 0.03), (s * 0.03, 0.03)], 0.01, -0.142, GEHROCK, t)
    plate(f"Revers{s}", [(s * 0.03, 0.10), (s * 0.12, 0.425), (s * 0.175, 0.425), (s * 0.20, 0.345),
                         (s * 0.165, 0.335), (s * 0.07, 0.10)], 0.008, -0.150, SEIDE, t)
    # Schulterstücke mit Fransen
    gbox(f"Epaulette{s}", (0.13, 0.03, 0.16), (s * 0.205, 0.437, 0), MESSING, t, 0.004)
    gbox(f"EpauletteRand{s}", (0.14, 0.012, 0.17), (s * 0.205, 0.452, 0), BROKAT, t)
    for k in range(5):
        gcyl(f"Franse{s}{k}", 0.008, 0.06, (s * 0.268, 0.40, -0.06 + k * 0.03), MESSING, t, 'Y', seg=6)
    gbox(f"Rueckenknopf{s}", (0.025, 0.025, 0.012), (s * 0.05, 0.06, 0.141), MESSING, t)
# Westenknöpfe, Uhrkette, Krawatte, Kragen
for i, y in enumerate((0.30, 0.245, 0.19, 0.135)):
    gcyl(f"Knopf{i}", 0.011, 0.01, (0, y, -0.15), MESSING, t, 'Z', seg=10)
gcyl("Taschenuhr", 0.024, 0.012, (-0.11, 0.18, -0.145), MESSING, t, 'Z', seg=14)
gbox("Hals", (0.11, 0.08, 0.12), (0, 0.43, 0), HAUT, t)
gbox("Kragen", (0.135, 0.06, 0.135), (0, 0.432, 0.003), LEINEN, t, 0.004)
for s in (-1, 1):
    plate(f"Kragenspitze{s}", [(s * 0.008, 0.415), (s * 0.06, 0.40), (s * 0.05, 0.445)], 0.01, -0.07, LEINEN, t)
gbox("Krawattenknoten", (0.05, 0.04, 0.03), (0, 0.405, -0.075), KRAWATTE, t, 0.004)
gbox("Krawattenbausch", (0.075, 0.085, 0.03), (0, 0.345, -0.15), KRAWATTE, t, 0.006)
gear("Krawattennadel", 0.017, 8, 0.008, MESSING, t, 'Z', (0, 0.35, -0.168))
# Amtskette mit Sanduhr-Medaillon: durchgehende Glieder vom Kragen bis zum Medaillon.
for s_ in (-1, 1):
    pts = []
    for i in range(10):
        u = i / 9
        pts.append(G(s_ * (0.085 + 0.05 * math.sin(u * math.pi) - 0.08 * u), 0.425 - u * 0.25, -0.152 - u * 0.004))
    for i in range(len(pts) - 1):
        beam_between(f"Amtskette{s_}{i}", pts[i], pts[i + 1], 0.017 if i % 2 == 0 else 0.011, 0.007, MESSING, t, C)
gcyl("Medaillon", 0.04, 0.014, (0, 0.135, -0.16), MESSING, t, 'Z', seg=18, bevel=0.003)
plate("Sanduhr", [(-0.022, 0.165), (0.022, 0.165), (0.004, 0.135), (0.022, 0.105), (-0.022, 0.105), (-0.004, 0.135)], 0.006, -0.169, KRAWATTE, t)
plate("Einstecktuch", [(0.15, 0.33), (0.20, 0.33), (0.19, 0.36), (0.17, 0.35), (0.16, 0.365)], 0.008, -0.149, KRAWATTE, t)

# ------------------------------------------------------------------ Kopf (Drehpunkt _head, Gesicht vorne bei z -0.1095)
k = root("Kopf")
gbox("Schaedel", (0.236, 0.232, 0.219), (0, 0.156, 0), HAUT, k, 0.006)
gbox("Nasenwurzel", (0.03, 0.03, 0.02), (0, 0.168, -0.118), NASE, k)
gbox("Nase", (0.04, 0.05, 0.035), (0, 0.137, -0.124), NASE, k, 0.004)
gbox("Nasenhaken", (0.034, 0.016, 0.026), (0, 0.112, -0.135), NASE, k)
for s in (-1, 1):
    gbox(f"Ohr{s}", (0.026, 0.06, 0.045), (s * 0.125, 0.15, 0.012), HAUT, k, 0.004)
    gbox(f"Schlaefe{s}", (0.02, 0.10, 0.17), (s * 0.122, 0.21, 0.025), HAAR, k)
    gbox(f"Koteletten{s}", (0.028, 0.11, 0.06), (s * 0.118, 0.10, -0.065), HAAR, k, 0.004)
gbox("Hinterkopf", (0.244, 0.18, 0.04), (0, 0.19, 0.103), HAAR, k, 0.004)
# Zylinder: Krempe mit hochgebogenen Seiten, Seidenkrone, Brokatband, kleine Uhr vorn
gbox("Krempe", (0.33, 0.022, 0.30), (0, 0.283, 0.008), SEIDE, k, 0.006)
for s in (-1, 1):
    gbox(f"KrempeRand{s}", (0.03, 0.03, 0.30), (s * 0.158, 0.297, 0.008), SEIDE, k, 0.006)
gbox("Krone", (0.22, 0.27, 0.21), (0, 0.43, 0.008), SEIDE, k, 0.006)
gbox("Deckel", (0.235, 0.02, 0.225), (0, 0.565, 0.008), SEIDE, k, 0.004)
gbox("Hutband", (0.226, 0.045, 0.216), (0, 0.318, 0.008), KRAWATTE, k)
gcyl("Hutuhrring", 0.042, 0.016, (0, 0.375, -0.104), MESSING, k, 'Z', seg=20, bevel=0.002)
hut_dial = gcyl("Hutuhr", 0.034, 0.01, (0, 0.375, -0.111), DIAL, k, 'Z', seg=20)
hut_dial["uvdisc"] = 0.034
for s in (-1, 1):
    gear(f"Hutzahnrad{s}", 0.03 if s > 0 else 0.022, 10, 0.012, MESSING, k, 'X', (s * 0.113, 0.38 + (0.03 if s < 0 else -0.01), 0.03 * s))
# Monokel vor dem linken Auge
torus("Monokel", 0.032, 0.0045, G(-0.05, 0.178, -0.121), MESSING, k, C, axis='Y', seg=24, mseg=6)
gcyl("Monokelglas", 0.03, 0.002, (-0.05, 0.178, -0.12), GLAS, k, 'Z', seg=20)

# Kette hängt am Monokel (Drehpunkt unten am Ring) bis zum Revers.
mk = root("Monokelkette")
for i in range(12):
    gbox(f"Glied{i}", (0.008, 0.016, 0.006), (0.004 * math.sin(i), -0.008 - i * 0.02, -0.002 - i * 0.0025), MESSING, mk)
gbox("Klammer", (0.016, 0.016, 0.01), (0, -0.25, -0.03), MESSING, mk)


# ------------------------------------------------------------------ Arme
def upper_arm(name):
    a = root(name)
    gbox("Aermel", (0.152, 0.215, 0.158), (0, -0.087, 0), GEHROCK, a, 0.008)
    gbox("Schulter", (0.165, 0.045, 0.165), (0, 0.006, 0), GEHROCK, a, 0.008)
    gbox("Naht", (0.154, 0.006, 0.16), (0, -0.14, 0), SEIDE, a)
    return a


upper_arm("OberarmL")
upper_arm("OberarmR")

r = root("UnterarmR")
gbox("Aermel", (0.128, 0.175, 0.134), (0, -0.078, 0), GEHROCK, r, 0.006)
gbox("Aufschlag", (0.136, 0.03, 0.142), (0, -0.15, 0), SEIDE, r)
gbox("Manschette", (0.122, 0.03, 0.128), (0, -0.177, 0), LEINEN, r)
gcyl("Manschettenknopf", 0.01, 0.008, (0.064, -0.177, 0), MESSING, r, 'X', seg=8)
gbox("Handschuh", (0.112, 0.10, 0.12), (0, -0.228, -0.005), LEDER, r, 0.008)
gbox("Daumen", (0.034, 0.055, 0.04), (-0.065, -0.215, -0.04), LEDER, r, 0.004)
for i in range(3):
    gbox(f"Fingerrille{i}", (0.114, 0.003, 0.004), (0, -0.255, -0.035 + i * 0.03), SOHLE, r)

# Linke Hand: Uhrwerk-Prothese ab dem Ellbogen. Zahnräder sind eigene Wurzeln (drehen sich).
l = root("UnterarmL")
gbox("Aermel", (0.128, 0.075, 0.134), (0, -0.03, 0), GEHROCK, l, 0.006)
gbox("Aufschlag", (0.136, 0.03, 0.142), (0, -0.07, 0), SEIDE, l)
gbox("Ring", (0.126, 0.025, 0.13), (0, -0.095, 0), MESSING, l, 0.004)
for sx in (-1, 1):
    for sz in (-1, 1):
        gbox(f"Strebe{sx}{sz}", (0.014, 0.10, 0.014), (sx * 0.048, -0.145, sz * 0.05), STAHL, l)
gcyl("Kolben", 0.022, 0.10, (0.0, -0.145, 0.0), STAHL, l, 'Y', seg=10)
gcyl("Kolbenstange", 0.009, 0.05, (0.0, -0.205, 0.0), MESSING, l, 'Y', seg=8)
gbox("Glimmfenster", (0.03, 0.02, 0.006), (0.0, -0.12, 0.066), GLIMM, l)
gbox("Handgelenk", (0.10, 0.02, 0.11), (0, -0.195, -0.005), MESSING, l, 0.003)
gbox("Handflaeche", (0.105, 0.065, 0.115), (0, -0.225, -0.008), STAHL, l, 0.006)
for i in range(4):
    z = -0.05 + i * 0.032
    gbox(f"Fingerglied{i}", (0.024, 0.042, 0.022), (0.01, -0.275, z), STAHL, l, 0.002)
    gbox(f"Fingergelenk{i}", (0.026, 0.012, 0.024), (0.01, -0.255, z), MESSING, l)
    gbox(f"Fingerspitze{i}", (0.02, 0.025, 0.02), (0.01, -0.305, z - 0.004), MESSING, l)
gbox("Daumen", (0.032, 0.05, 0.03), (0.062, -0.22, -0.045), STAHL, l, 0.003)
gbox("Daumengelenk", (0.034, 0.012, 0.032), (0.062, -0.2, -0.045), MESSING, l)

za = root("ZahnradA")
gear("A", 0.042, 12, 0.012, MESSING, za, 'X')
zb = root("ZahnradB")
gear("B", 0.028, 9, 0.01, MESSING, zb, 'Z')


# ------------------------------------------------------------------ Beine
def thigh(name):
    o = root(name)
    gbox("Oberschenkel", (0.158, 0.36, 0.198), (0, -0.172, 0), NADEL, o, 0.008)
    return o


def shin(name, side):
    o = root(name)
    gbox("Schienbein", (0.132, 0.27, 0.168), (0, -0.13, 0), NADEL, o, 0.006)
    gbox("Gamasche", (0.148, 0.09, 0.2), (0, -0.305, -0.02), GAMASCHE, o, 0.006)
    for i in range(3):
        gcyl(f"Knopf{i}", 0.007, 0.006, (side * 0.076, -0.285 - i * 0.022, -0.02), STAHL, o, 'X', seg=6)
    gbox("Schuh", (0.15, 0.072, 0.27), (0, -0.372, -0.058), LEDER, o, 0.012)
    gbox("Kappe", (0.14, 0.05, 0.05), (0, -0.38, -0.175), LEDER, o, 0.01)
    gbox("Sohle", (0.156, 0.022, 0.278), (0, -0.410, -0.058), SOHLE, o)
    gbox("Absatz", (0.13, 0.03, 0.06), (0, -0.405, 0.05), SOHLE, o)
    return o


thigh("OberschenkelL"); thigh("OberschenkelR")
shin("SchienbeinL", -1); shin("SchienbeinR", 1)

# Rockschöße: Drehpunkt an der Taille hinten, hängen bis zum Knie.
for name, s in (("SchossL", -1), ("SchossR", 1)):
    o = root(name)
    plate("Schoss", [(-0.08, 0.0), (0.08, 0.0), (0.085, -0.44), (0.02 * s, -0.47), (-0.075, -0.44)], 0.024, 0.0, GEHROCK, o)
    gbox("Futter", (0.15, 0.40, 0.004), (0, -0.21, -0.013), SEIDE, o)
    gbox("Knopf", (0.024, 0.024, 0.012), (-s * 0.055, -0.02, 0.016), MESSING, o)

# ------------------------------------------------------------------ Rückenuhr (Zifferblatt nach +Z = hinten)
u = root("Rueckenuhr")
gcyl("Gehaeuse", 0.17, 0.07, (0, 0, 0), MESSING, u, 'Z', seg=32, bevel=0.006)
torus("Luenette", 0.162, 0.012, G(0, 0, 0.037), MESSING, u, C, axis='Y', seg=40, mseg=6)
dial = gcyl("Ziffernblatt", 0.152, 0.006, (0, 0, 0.036), DIAL, u, 'Z', seg=40)
dial["uvdisc"] = 0.152
for i in range(24):
    a = i / 24 * TAU
    gz = gbox(f"Zahn{i}", (0.03, 0.026, 0.05), (math.sin(a) * 0.178, math.cos(a) * 0.178, -0.004), MESSING, u)
    gz.rotation_euler = (0, a, 0)
for s in (-1, 1):
    rod_between(f"Dampfrohr{s}", G(s * 0.09, 0.13, -0.01), G(s * 0.12, 0.33, 0.0), 0.016, MESSING, u, C, seg=10)
    gcyl(f"Rohrtrichter{s}", 0.026, 0.04, (s * 0.12, 0.345, 0.0), MESSING, u, 'Y', seg=12, r2=0.018)
    gcyl(f"Ventil{s}", 0.02, 0.012, (s * 0.105, 0.24, -0.005), KRAWATTE, u, 'X', seg=10)
    beam_between(f"Gurt{s}", G(s * 0.14, 0.08, -0.03), G(s * 0.19, 0.24, -0.03), 0.04, 0.012, LEDER, u, C)
gcyl("Achse", 0.014, 0.02, (0, 0, 0.045), MESSING, u, 'Z', seg=10)

h = root("Stundenzeiger")
gbox("Zeiger", (0.016, 0.085, 0.004), (0, 0.038, 0), ZEIGER, h)
gbox("Spitze", (0.026, 0.02, 0.004), (0, 0.075, 0), ZEIGER, h, rot=(0, math.pi / 4, 0))
m = root("Minutenzeiger")
gbox("Zeiger", (0.010, 0.13, 0.004), (0, 0.058, 0), ZEIGER, m)
gbox("Gegengewicht", (0.022, 0.03, 0.004), (0, -0.025, 0), ZEIGER, m)
p = root("Pendel")
gbox("Stange", (0.008, 0.16, 0.006), (0, -0.08, 0), MESSING, p)
gcyl("Gewicht", 0.035, 0.012, (0, -0.17, 0), MESSING, p, 'Z', seg=18, bevel=0.002)

# ------------------------------------------------------------------ Revolver (Griff am Ursprung, Lauf nach -Z)
v = root("Revolver")
gbox("Rahmen", (0.07, 0.09, 0.30), (0, 0.045, -0.15), MESSING, v, 0.008)
gcyl("Trommel", 0.062, 0.13, (0, 0.045, -0.12), MESSING, v, 'Z', seg=6, bevel=0.006)
for i in range(6):
    a = i / 6 * TAU + TAU / 12
    gbox(f"Rille{i}", (0.012, 0.012, 0.11), (math.cos(a) * 0.056, 0.045 + math.sin(a) * 0.056, -0.12), STAHL, v)
gcyl("Lauf", 0.026, 0.25, (0, 0.074, -0.38), MESSING, v, 'Z', seg=8, bevel=0.003)
gbox("Laufschiene", (0.02, 0.016, 0.25), (0, 0.10, -0.38), STAHL, v)
gcyl("Muendung", 0.03, 0.02, (0, 0.074, -0.505), STAHL, v, 'Z', seg=8)
gbox("Korn", (0.008, 0.022, 0.02), (0, 0.114, -0.49), MESSING, v)
gbox("Hahn", (0.018, 0.05, 0.03), (0, 0.10, 0.0), STAHL, v)
gbox("Abzug", (0.01, 0.04, 0.01), (0, -0.02, -0.07), STAHL, v)
torus("Buegel", 0.035, 0.006, G(0, -0.02, -0.065), MESSING, v, C, axis='X', seg=16, mseg=4)
gbox("Griff", (0.064, 0.15, 0.085), (0, -0.065, 0.015), GRIFF, v, 0.012, rot=(-0.25, 0, 0))
gbox("Griffkappe", (0.068, 0.02, 0.09), (0, -0.14, 0.035), MESSING, v, rot=(-0.25, 0, 0))


# ------------------------------------------------------------------ UVs: Box-Projektion in Weltmaßen, Scheiben planar
def apply_uvs():
    import bmesh as bm_
    for o in C.all_objects:
        if o.type != 'MESH':
            continue
        me = o.data
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        bm = bm_.new()
        bm.from_mesh(me)
        uv = bm.loops.layers.uv.active
        mw = o.matrix_world
        disc = o.get("uvdisc")
        mname = me.materials[0].name if me.materials else ""
        tile = TILE.get(mname, 0.25)
        for f in bm.faces:
            n = (mw.to_3x3() @ f.normal)
            ax = max(range(3), key=lambda i: abs(n[i]))
            for loop in f.loops:
                if disc:
                    lc = loop.vert.co
                    if abs(f.normal[1]) < 0.5:
                        loop[uv].uv = (0.01, 0.5)
                    else:
                        # Deckfläche zeigt nach Blender ±Y (= Godot ∓Z): Ziffern für den Betrachter richtig herum.
                        loop[uv].uv = (0.5 + lc[0] / disc * 0.5 * (1 if f.normal[1] < 0 else -1), 0.5 + lc[2] / disc * 0.5)
                    continue
                w = mw @ loop.vert.co
                if ax == 0:
                    loop[uv].uv = (w[1] / tile, w[2] / tile)
                elif ax == 1:
                    loop[uv].uv = (w[0] / tile, w[2] / tile)
                else:
                    loop[uv].uv = (w[0] / tile, w[1] / tile)
        bm.to_mesh(me)
        bm.free()


bpy.context.view_layer.update()
apply_uvs()
report(C)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
export_collection(C, GLB)
