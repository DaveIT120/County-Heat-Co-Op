"""County Heat Co-Op - Zentralamt interior furniture & fixtures (Blender 5.3).

Every prop is modelled at the exact size of its GDScript builder (central_props.gd,
central_rooms.gd, central_interior.gd, central_vault.gd) so collisions and placement stay
valid. Each prop is one root empty; on export its pieces are merged into <Prop>_Mesh.
Material names map to texture layers in heist_central/blender_models.gd.

Run:  blender -b -P heist_interior.py -- <glb_path> <blend_path>
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB = argv[0] if argv else "/tmp/heist_interior.glb"
BLEND = argv[1] if len(argv) > 1 else "/tmp/heist_interior.blend"
reset()

EICHE = mat("Eiche", "#7a4a2c", 0.0, 0.66)
DUNKEL = mat("Holz dunkel", "#5b2f24", 0.0, 0.62)
MAHAG = mat("Mahagoni", "#6e2f25", 0.0, 0.5)
MESS = mat("Messing", "#c9a24b", 0.8, 0.36)
MESS_ALT = mat("Messing alt", "#b08a3e", 0.75, 0.45)
BRONZE = mat("Bronze", "#8c6a3a", 0.85, 0.4)
EISEN = mat("Eisen", "#36302c", 0.5, 0.55)
LACK = mat("Lack", "#252624", 0.1, 0.35)
STOFF = mat("Stoff rot", "#5a2a22", 0.0, 0.9)
LEDER = mat("Leder gruen", "#3e5a3a", 0.0, 0.6)
PAPIER = mat("Papier", "#ecdfbc", 0.0, 0.9)
PAPIER2 = mat("Papier alt", "#cfba94", 0.0, 0.9)
TINTE = mat("Tinte", "#252624", 0.1, 0.4)
SAEULE = mat("Saeulenrot", "#8a2e24", 0.05, 0.42)
SANDSTEIN = mat("Sandstein", "#d8cbb4", 0.0, 0.85)
GLAS = mat("Glas", "#a9c3c8", 0.1, 0.06, alpha=0.28)
SCHIRM = mat("Lampenschirm gruen", "#31593a", 0.0, 0.25, emit="#6fbf7a", strength=0.6)
MILCH = mat("Milchglas", "#f2e7ca", 0.0, 0.3, emit="#ffd59a", strength=1.2)
AMBER = mat("Lampenglas warm", "#ffd39a", 0.0, 0.25, emit="#ffc276", strength=0.63)
GRUENLICHT = mat("Signallicht gruen", "#31593a", 0.0, 0.3, emit="#6fbf7a", strength=1.5)
HAUT = mat("Gemaelde Haut", "#c99a7a", 0.0, 0.8)
BILD_A = mat("Gemaelde", "#4a3a2c", 0.0, 0.85)
BILD_B = mat("Gemaelde gruen", "#2f4034", 0.0, 0.85)
ORDNER = [mat("Ordner rot", "#7a2f2a"), mat("Ordner blau", "#3d5a6e"), mat("Ordner ocker", "#8a7a3a"),
          mat("Ordner gruen", "#4a5e3a"), mat("Ordner violett", "#5a4a6a")]
PAPERS = [PAPIER, PAPIER2, mat("Papier hell", "#f2e7ca", 0.0, 0.9)]

C = new_coll("Interieur")


def G(x, y, z):
    return gd(x, y, z)


def gbox(name, size, at, m, parent, bevel=0.0, rot=None):
    """box with Godot size (x, y, z) and Godot centre."""
    return box(name, (size[0], size[2], size[1]), G(*at), m, parent, C, rot=rot, bevel=bevel)


def turned_leg(name, x, z, h, parent, m=EICHE, foot=MESS_ALT):
    prof = [(0.020, 0.0), (0.026, 0.012), (0.024, 0.04), (0.034, 0.06), (0.030, h * 0.35), (0.042, h * 0.62),
            (0.034, h * 0.72), (0.045, h * 0.80), (0.045, h * 0.95), (0.040, h)]
    lathe(name, prof, G(x, 0, z), m, parent, C, seg=10)
    cyl(name + "_Schuh", 0.024, 0.014, G(x, 0.007, z), foot, parent, C, seg=10)


# ------------------------------------------------------------------ Schreibtisch (1.5 x 0.75, top 0.78)
p = empty("Schreibtisch", Vector(), None, C)
gbox("Platte", (1.5, 0.044, 0.75), (0, 0.758, 0), EICHE, p, bevel=0.012)
gbox("Platte_Kante", (1.52, 0.018, 0.77), (0, 0.731, 0), DUNKEL, p, bevel=0.006)
gbox("Zarge", (1.445, 0.085, 0.70), (0, 0.69, 0), DUNKEL, p, bevel=0.006)
for x in (-1, 1):
    for z in (-1, 1):
        turned_leg(f"Bein{x}{z}", x * 0.655, z * 0.30, 0.68, p)
dx = 0.47
gbox("Korpus", (0.35, 0.56, 0.64), (dx, 0.36, 0), EICHE, p, bevel=0.01)
gbox("Korpus_Sockel", (0.37, 0.06, 0.66), (dx, 0.03, 0), DUNKEL, p, bevel=0.005)
for i in range(3):
    y = 0.215 + i * 0.158
    gbox(f"Lade{i}", (0.318, 0.135, 0.03), (dx, y, -0.335), EICHE, p, bevel=0.008)
    gbox(f"Lade{i}_Fuellung", (0.26, 0.09, 0.012), (dx, y, -0.352), DUNKEL, p, bevel=0.004)
    cyl(f"Lade{i}_Griff", 0.018, 0.02, G(dx, y + 0.02, -0.362), MESS, p, C, axis='Y', seg=10)
    gbox(f"Lade{i}_Schild", (0.05, 0.022, 0.006), (dx, y - 0.035, -0.36), MESS_ALT, p)
gbox("Lederauflage", (0.90, 0.006, 0.49), (-0.02, 0.782, 0.006), LEDER, p)
for side in (-1, 1):
    gbox(f"Leder_Rand{side}", (0.90, 0.004, 0.012), (-0.02, 0.783, 0.006 + side * 0.245), MESS_ALT, p)
gbox("Rueckwand", (1.40, 0.38, 0.02), (0, 0.46, 0.34), DUNKEL, p)

# ------------------------------------------------------------------ Stuhl
p = empty("Stuhl", Vector(), None, C)
gbox("Sitzrahmen", (0.45, 0.065, 0.45), (0, 0.45, 0), EICHE, p, bevel=0.01)
gbox("Polster", (0.415, 0.085, 0.42), (0, 0.508, 0.004), STOFF, p, bevel=0.025)
for x in (-0.18, 0.18):
    turned_leg(f"Vorderbein{x}", x, 0.175, 0.47, p)
    beam_between(f"Hinterbein{x}", G(x, 0.0, -0.195), G(x, 0.93, -0.17), 0.045, 0.045, EICHE, p, C)
    gbox(f"Strebe{x}", (0.03, 0.04, 0.36), (x, 0.21, 0), DUNKEL, p)
gbox("Strebe_vorn", (0.34, 0.03, 0.03), (0, 0.18, 0.175), DUNKEL, p)
gbox("Kopfstueck", (0.44, 0.075, 0.055), (0, 0.905, -0.172), EICHE, p, bevel=0.012)
gbox("Rueckenpolster", (0.34, 0.20, 0.05), (0, 0.735, -0.16), STOFF, p, bevel=0.02)
for x in (-0.15, -0.075, 0.0, 0.075, 0.15):
    sphere(f"Niete{x}", (0.009,) * 3, G(x, 0.84, -0.134), MESS, p, C, seg=6, rings=4)
    sphere(f"NieteU{x}", (0.009,) * 3, G(x, 0.635, -0.134), MESS, p, C, seg=6, rings=4)

# ------------------------------------------------------------------ Bankerlampe
p = empty("Bankerlampe", Vector(), None, C)
lathe("Fuss", [(0.0, 0.0), (0.062, 0.0), (0.062, 0.01), (0.05, 0.022), (0.03, 0.03), (0.0, 0.03)], G(0, 0, 0.052), MESS, p, C, seg=16)
cyl("Staender", 0.012, 0.24, G(0, 0.15, 0.052), MESS, p, C, seg=8)
sphere("Knoten", (0.02,) * 3, G(0, 0.12, 0.052), MESS, p, C, seg=8, rings=6)
beam_between("Arm", G(0, 0.26, 0.052), G(0, 0.30, -0.02), 0.018, 0.018, MESS, p, C)
shade = cyl("Schirm", 0.075, 0.29, G(0, 0.315, -0.027), SCHIRM, p, C, axis='X', seg=16)
shade.scale = (1.0, 1.0, 0.9)
for side in (-1, 1):
    cyl(f"Schirmkappe{side}", 0.06, 0.012, G(side * 0.146, 0.30, -0.027), MESS, p, C, axis='X', seg=12)
rod_between("Zugkette", G(0.10, 0.28, -0.012), G(0.10, 0.19, -0.012), 0.003, MESS, p, C, seg=4)
sphere("Zugknopf", (0.012,) * 3, G(0.10, 0.185, -0.012), MESS, p, C, seg=6, rings=4)

# ------------------------------------------------------------------ Rechenmaschine
p = empty("Rechenmaschine", Vector(), None, C)
gbox("Gehaeuse", (0.32, 0.11, 0.30), (0, 0.055, 0), LACK, p, bevel=0.012)
gbox("Schlitten", (0.30, 0.075, 0.09), (0, 0.14, 0.094), EISEN, p, bevel=0.01)
for x in range(9):
    gbox(f"Zahlfenster{x}", (0.02, 0.012, 0.02), ((x - 4) * 0.028, 0.18, 0.08), PAPIER, p)
    for z in range(3):
        cyl(f"Taste{x}{z}", 0.009, 0.02, G((x - 4) * 0.028, 0.12, -0.107 + z * 0.044), MESS, p, C, seg=8)
beam_between("Kurbelarm", G(0.16, 0.07, 0.06), G(0.22, 0.15, 0.06), 0.016, 0.016, MESS, p, C)
cyl("Kurbelgriff", 0.014, 0.08, G(0.25, 0.15, 0.06), DUNKEL, p, C, axis='X', seg=8)

# ------------------------------------------------------------------ Buch (offen)
p = empty("Buch", Vector(), None, C)
gbox("Einband", (0.29, 0.012, 0.193), (0, 0.006, 0), DUNKEL, p, bevel=0.003)
for side in (-1, 1):
    pg = gbox(f"Seiten{side}", (0.135, 0.016, 0.185), (side * 0.069, 0.018, 0), PAPIER, p, bevel=0.004)
    pg.rotation_euler = (0, math.radians(side * 4.5), 0)
    for row in range(6):
        gbox(f"Zeile{side}_{row}", (0.095 - (row % 2) * 0.02, 0.001, 0.003), (side * 0.069, 0.0275, -0.065 + row * 0.024), TINTE, p)
cyl("Lesebaendchen", 0.003, 0.12, G(0.0, 0.02, 0.06), STOFF, p, C, axis='Y', seg=4)

# ------------------------------------------------------------------ Papierkorb
p = empty("Papierkorb", Vector(), None, C)
lathe("Korb", [(0.0, 0.0), (0.105, 0.0), (0.112, 0.05), (0.15, 0.30), (0.143, 0.30), (0.10, 0.012), (0.0, 0.012)],
      Vector(), EISEN, p, C, seg=14)
torus("Rand", 0.15, 0.008, G(0, 0.30, 0), MESS, p, C, seg=28, mseg=5)
for i in range(3):
    a = i * 2.1
    sphere(f"Knaeuel{i}", (0.055, 0.05, 0.052), G(math.cos(a) * 0.05, 0.31, math.sin(a) * 0.05), PAPERS[i], p, C, seg=6, rings=4)

# ------------------------------------------------------------------ Archivregal (2.0 x 3.4 x 0.45)
H = 3.4
p = empty("Archivregal", Vector(), None, C)
gbox("Rueckwand", (2.0, H, 0.06), (0, H * 0.5, -0.205), DUNKEL, p)
for side in (-1, 1):
    gbox(f"Seite{side}", (0.09, H, 0.45), (side * 0.966, H * 0.5, 0), EICHE, p, bevel=0.01)
    gbox(f"Lisene{side}", (0.05, H - 0.2, 0.02), (side * 0.966, H * 0.5, 0.232), DUNKEL, p)
gbox("Kranz", (2.10, 0.10, 0.50), (0, H - 0.05, 0.01), DUNKEL, p, bevel=0.015)
gbox("Kranz_Profil", (2.14, 0.04, 0.52), (0, H - 0.115, 0.012), EICHE, p, bevel=0.01)
gbox("Sockel", (2.04, 0.12, 0.47), (0, 0.06, 0.0), DUNKEL, p, bevel=0.008)
for row in range(6):
    y = 0.14 + row * (H - 0.26) / 6
    gbox(f"Boden{row}", (1.86, 0.035, 0.44), (0, y, 0), EICHE, p)
    gbox(f"Messingleiste{row}", (1.86, 0.026, 0.012), (0, y + 0.006, 0.222), MESS, p)
    for i in range(28):
        if (i * 3 + row * 7) % 17 == 0:
            continue
        h = min(0.32 + (i % 4) * 0.027, (H - 0.4) / 6)
        x = (i - 13.5) * 0.066
        lean = 0.0
        gbox(f"Ordner{row}_{i}", (0.058, h, 0.265), (x, y + h * 0.5 + 0.02, 0.033), ORDNER[(i + row * 3) % 5], p)
        gbox(f"Etikett{row}_{i}", (0.040, 0.06, 0.004), (x, y + h * 0.62, 0.167), PAPERS[(i + row) % 3], p)
        if i % 3 == 0:
            gbox(f"Griffloch{row}_{i}", (0.022, 0.022, 0.003), (x, y + h * 0.3, 0.167), TINTE, p)

# ------------------------------------------------------------------ Karteischrank (1.2 x 1.4 x 0.6, Front +Z)
p = empty("Karteischrank", Vector(), None, C)
gbox("Korpus", (1.2, 1.32, 0.60), (0, 0.74, 0), DUNKEL, p, bevel=0.01)
gbox("Sockel", (1.24, 0.08, 0.62), (0, 0.04, 0.004), DUNKEL, p, bevel=0.006)
gbox("Deckplatte", (1.26, 0.05, 0.64), (0, 1.425, 0.004), EICHE, p, bevel=0.012)
for x in range(6):
    for y in range(8):
        f = (-0.4575 + x * 0.183, 0.23 + y * 0.145, 0.316)
        gbox(f"Lade{x}{y}", (0.172, 0.134, 0.03), f, EICHE, p, bevel=0.006)
        gbox(f"Rahmen{x}{y}", (0.07, 0.034, 0.006), (f[0], f[1] + 0.03, f[2] + 0.017), MESS, p)
        gbox(f"Karte{x}{y}", (0.054, 0.022, 0.004), (f[0], f[1] + 0.03, f[2] + 0.019), PAPERS[y % 3], p)
        gbox(f"Griff{x}{y}", (0.05, 0.012, 0.02), (f[0], f[1] - 0.034, f[2] + 0.022), MESS, p)

# ------------------------------------------------------------------ Lochkartensortierer (1.2 x 1.3 x 0.6, Front +Z)
p = empty("Sortierer", Vector(), None, C)
gbox("Gehaeuse", (1.2, 1.26, 0.60), (0, 0.65, 0), EISEN, p, bevel=0.02)
gbox("Deckplatte", (1.25, 0.06, 0.63), (0, 1.31, 0), EICHE, p, bevel=0.012)
gbox("Sockel", (1.22, 0.06, 0.62), (0, 0.03, 0), LACK, p)
for row in range(2):
    for i in range(7 - row):
        c = (-0.48 + i * 0.153, 0.84 + row * 0.23, 0.31)
        gbox(f"Fach{row}{i}", (0.13, 0.076, 0.03), c, TINTE, p)
        gbox(f"Lippe{row}{i}", (0.132, 0.016, 0.095), (c[0], c[1] - 0.03, c[2] + 0.034), MESS, p)
        if (i + row) % 3 == 0:
            gbox(f"Karten{row}{i}", (0.105, 0.03, 0.084), (c[0], c[1] - 0.005, c[2] + 0.05), PAPIER2, p)
gbox("Einzug", (0.30, 0.10, 0.36), (0.38, 1.37, 0), EISEN, p, bevel=0.01)
gbox("Kartenstapel", (0.19, 0.06, 0.085), (0.38, 1.44, 0), PAPIER2, p)
cyl("Handrad", 0.10, 0.04, G(0.62, 0.95, 0), MESS, p, C, axis='X', seg=16)
for k in range(4):
    a = k * math.pi / 2
    rod_between(f"Handrad_Speiche{k}", G(0.635, 0.95, 0), G(0.635, 0.95 + math.sin(a) * 0.09, math.cos(a) * 0.09), 0.008, MESS, p, C, seg=4)
sphere("Signallampe", (0.037,) * 3, G(-0.51, 1.35, 0.10), GRUENLICHT, p, C, seg=10, rings=6)
gbox("Typenschild", (0.24, 0.07, 0.006), (0.25, 0.30, 0.303), MESS_ALT, p)

# ------------------------------------------------------------------ Bank (2.4 x 0.49, Lehne -Z)
p = empty("Bank", Vector(), None, C)
gbox("Sitz", (2.4, 0.06, 0.49), (0, 0.44, 0), EICHE, p, bevel=0.012)
gbox("Lehne", (2.4, 0.22, 0.06), (0, 0.78, -0.205), EICHE, p, bevel=0.015)
for x in (-0.95, 0.0, 0.95):
    for z in (-0.185, 0.185):
        gbox(f"Bein{x}{z}", (0.07, 0.42, 0.07), (x, 0.21, z), DUNKEL, p, bevel=0.008)
    beam_between(f"Lehnenstuetze{x}", G(x, 0.44, -0.205), G(x, 0.68, -0.215), 0.06, 0.05, DUNKEL, p, C)
    gbox(f"Kissen{x}", (0.70, 0.075, 0.40), (x * 0.73, 0.505, 0.02), STOFF, p, bevel=0.03)
for side in (-1, 1):
    gbox(f"Armlehne{side}", (0.06, 0.04, 0.46), (side * 1.18, 0.66, -0.01), DUNKEL, p, bevel=0.01)
    gbox(f"Armstuetze{side}", (0.05, 0.22, 0.05), (side * 1.18, 0.55, 0.18), DUNKEL, p)

# ------------------------------------------------------------------ Vitrine (1.4 x 1.14 x 0.6)
p = empty("Vitrine", Vector(), None, C)
gbox("Unterschrank", (1.4, 0.74, 0.60), (0, 0.39, 0), DUNKEL, p, bevel=0.01)
for x in (-0.35, 0.35):
    gbox(f"Fuellung{x}", (0.58, 0.48, 0.012), (x, 0.40, 0.305), EICHE, p, bevel=0.005)
gbox("Sims", (1.44, 0.04, 0.64), (0, 0.78, 0), EICHE, p, bevel=0.008)
gbox("Glas", (1.36, 0.30, 0.54), (0, 0.95, 0), GLAS, p)
for x in (-0.69, 0.69):
    for z in (-0.28, 0.28):
        gbox(f"Pfosten{x}{z}", (0.04, 0.32, 0.04), (x, 0.94, z), MESS, p)
gbox("Deckel", (1.44, 0.04, 0.64), (0, 1.115, 0), EICHE, p, bevel=0.008)
gbox("Samtboden", (1.34, 0.01, 0.52), (0, 0.805, 0), STOFF, p)
# contents: globe, slide rule, census book
lathe("Globus_Fuss", [(0.0, 0.0), (0.05, 0.0), (0.03, 0.02), (0.01, 0.05), (0.0, 0.05)], G(-0.44, 0.81, 0), MESS, p, C, seg=10)
sphere("Globus", (0.075,) * 3, G(-0.44, 0.94, 0), MESS_ALT, p, C, seg=14, rings=10)
torus("Globus_Meridian", 0.085, 0.006, G(-0.44, 0.94, 0), MESS, p, C, axis='Y', seg=20, mseg=4)
gbox("Rechenschieber", (0.32, 0.012, 0.04), (0.43, 0.82, 0.0), PAPIER2, p)
gbox("Rechenschieber_Laeufer", (0.03, 0.02, 0.05), (0.47, 0.82, 0.0), MESS, p)
gbox("Zensusbuch", (0.22, 0.05, 0.16), (0.0, 0.835, 0.0), STOFF, p, bevel=0.006)
gbox("Zensusbuch_Seiten", (0.21, 0.04, 0.15), (0.0, 0.835, 0.004), PAPIER2, p)

# ------------------------------------------------------------------ Portraet (0.8 x 1.1, Bild +Z)
def portrait(name, bg):
    p = empty(name, Vector(), None, C)
    gbox("Rueckwand", (0.78, 1.08, 0.04), (0, 0, -0.02), DUNKEL, p)
    for (w, h, x, y) in ((0.8, 0.09, 0, 0.505), (0.8, 0.09, 0, -0.505), (0.09, 1.1, 0.355, 0), (0.09, 1.1, -0.355, 0)):
        gbox(f"Rahmen{x}{y}", (w, h, 0.07), (x, y, 0.035), MESS, p, bevel=0.018)
    gbox("Leinwand", (0.64, 0.94, 0.01), (0, 0, 0.03), bg, p)
    sphere("Rock", (0.24, 0.22, 0.03), G(0, -0.24, 0.045), TINTE, p, C, seg=12, rings=6)
    gbox("Kragen", (0.09, 0.05, 0.01), (0, -0.04, 0.072), PAPIER, p)
    sphere("Gesicht", (0.10, 0.13, 0.02), G(-0.01, 0.10, 0.05), HAUT, p, C, seg=12, rings=8)
    sphere("Haar", (0.11, 0.07, 0.022), G(-0.02, 0.19, 0.05), DUNKEL, p, C, seg=12, rings=6)
    gbox("Schild", (0.30, 0.045, 0.012), (0, -0.505, 0.075), MESS_ALT, p)
    return p


portrait("Portraet_A", BILD_A)
portrait("Portraet_B", BILD_B)

# ------------------------------------------------------------------ Rollleiter (h 3.23)
LH = 3.23
p = empty("Leiter", Vector(), None, C)
for x in (-0.24, 0.24):
    beam_between(f"Holm{x}", G(x, 0.0, 0.32), G(x, LH, 0.0), 0.048, 0.07, EICHE, p, C)
    cyl(f"Rolle{x}", 0.05, 0.03, G(x, 0.05, 0.33), EISEN, p, C, axis='X', seg=12)
    beam_between(f"Haken{x}", G(x, LH, 0.0), G(x, LH + 0.06, -0.06), 0.03, 0.02, MESS, p, C)
for i in range(11):
    t = (i + 1) / 12.0
    gbox(f"Sprosse{i}", (0.48, 0.035, 0.07), (0, t * LH, (1 - t) * 0.32), EICHE, p, bevel=0.006)

# ------------------------------------------------------------------ Ventilator (Rotor)
p = empty("Ventilator", Vector(), None, C)
lathe("Nabe", [(0.0, -0.075), (0.10, -0.075), (0.126, -0.03), (0.126, 0.04), (0.06, 0.075), (0.0, 0.075)], Vector(), MESS, p, C, seg=16)
for i in range(4):
    a = i * math.pi / 2
    blade = prism(f"Fluegel{i}", [(0.16, -0.06), (0.80, -0.085), (0.83, 0.0), (0.80, 0.085), (0.16, 0.06)], 0.012,
                  Vector(), EICHE, p, C, axis='Z', bevel=0.004)
    blade.rotation_euler = (math.radians(9), 0, a)
    beam_between(f"Fluegelhalter{i}", Vector((0.08 * math.cos(a), 0.08 * math.sin(a), 0)),
                 Vector((0.24 * math.cos(a), 0.24 * math.sin(a), -0.01)), 0.03, 0.012, MESS, p, C)
lathe("Lampenschale", [(0.0, -0.17), (0.07, -0.16), (0.11, -0.12), (0.113, -0.08), (0.0, -0.08)], Vector(), PAPIER, p, C, seg=16)

# ------------------------------------------------------------------ Kronleuchter
p = empty("Kronleuchter", Vector(), None, C)
lathe("Krone", [(0.0, -0.10), (0.12, -0.08), (0.29, -0.03), (0.29, 0.03), (0.14, 0.06), (0.05, 0.12), (0.0, 0.12)], Vector(), MESS, p, C, seg=24)
lathe("Zapfen", [(0.0, -0.36), (0.03, -0.30), (0.06, -0.20), (0.04, -0.10), (0.0, -0.10)], Vector(), MESS_ALT, p, C, seg=12)
for i in range(6):
    a = i * TAU / 6
    tip = G(math.sin(a) * 0.77, -0.04, math.cos(a) * 0.77)
    mid = G(math.sin(a) * 0.45, -0.20, math.cos(a) * 0.45)
    rod_between(f"Arm{i}a", G(math.sin(a) * 0.22, 0.0, math.cos(a) * 0.22), mid, 0.02, MESS, p, C, seg=6)
    rod_between(f"Arm{i}b", mid, tip - Vector((0, 0, 0.13)), 0.02, MESS, p, C, seg=6)
    lathe(f"Tuelle{i}", [(0.0, -0.20), (0.07, -0.17), (0.063, -0.07), (0.05, -0.06), (0.0, -0.06)], tip + Vector((0, 0, 0.13)), MESS, p, C, seg=10)
    lathe(f"Kerze{i}", [(0.0, 0.0), (0.06, 0.02), (0.08, 0.10), (0.06, 0.22), (0.02, 0.29), (0.0, 0.29)], tip + Vector((0, 0, 0.07)), MILCH, p, C, seg=10)

# ------------------------------------------------------------------ Saeule (Hallensäule, 11.2 m)
SH = 11.2
p = empty("Saeule", Vector(), None, C)
gbox("Plinthe", (0.77, 0.19, 0.77), (0, 0.095, 0), DUNKEL, p, bevel=0.012)
lathe("Basis", [(0.0, 0.19), (0.36, 0.19), (0.36, 0.25), (0.33, 0.29), (0.31, 0.32), (0.29, 0.40), (0.0, 0.40)], Vector(), MESS, p, C, seg=20)
# fluted, slightly tapering shaft with entasis
seg = 32
prof = []
for k in range(9):
    t = k / 8
    r = 0.275 - 0.03 * t + 0.008 * math.sin(t * math.pi)
    prof.append((r, 0.40 + t * (SH - 0.40 - 0.62)))
bm = bmesh.new()
rings = []
for r, z in prof:
    rings.append([bm.verts.new(((r - (0.012 if i % 2 else 0.0)) * math.cos(i / seg * TAU),
                                (r - (0.012 if i % 2 else 0.0)) * math.sin(i / seg * TAU), z)) for i in range(seg)])
for k in range(len(rings) - 1):
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
mesh_obj("Schaft", bm, SAEULE, p, C, smooth=True)
for y in (3.52, SH - 0.34):
    torus(f"Ring{y}", 0.282, 0.04, G(0, y, 0), MESS, p, C, seg=32, mseg=6)
lathe("Kapitell", [(0.0, SH - 0.62), (0.25, SH - 0.62), (0.26, SH - 0.52), (0.33, SH - 0.38), (0.36, SH - 0.28), (0.0, SH - 0.28)],
      Vector(), MESS, p, C, seg=20)
gbox("Abakus", (0.74, 0.16, 0.74), (0, SH - 0.13, 0), MESS_ALT, p, bevel=0.015)
for i in range(4):
    a = i * math.pi / 2 + math.pi / 4
    sphere(f"Volute{i}", (0.07, 0.07, 0.07), G(math.cos(a) * 0.31, SH - 0.33, math.sin(a) * 0.31), MESS, p, C, seg=8, rings=6)

# ------------------------------------------------------------------ Baluster (1.04) + Pfosten
p = empty("Baluster", Vector(), None, C)
gbox("Fuss", (0.042, 0.10, 0.042), (0, 0.05, 0), DUNKEL, p)
lathe("Drechsel", [(0.016, 0.10), (0.022, 0.13), (0.016, 0.17), (0.020, 0.28), (0.030, 0.42), (0.026, 0.52), (0.016, 0.60),
                   (0.014, 0.78), (0.020, 0.86), (0.016, 0.92)], Vector(), DUNKEL, p, C, seg=6, cap=False)
gbox("Kopf", (0.036, 0.12, 0.036), (0, 0.98, 0), DUNKEL, p)
p = empty("Pfosten", Vector(), None, C)
gbox("Schaft", (0.085, 1.0, 0.085), (0, 0.50, 0), DUNKEL, p, bevel=0.008)
for side in (0, 1):
    for s in (-1, 1):
        sz = (0.004, 0.6, 0.05) if side == 0 else (0.05, 0.6, 0.004)
        at = (s * 0.044, 0.52, 0) if side == 0 else (0, 0.52, s * 0.044)
        gbox(f"Fuellung{side}{s}", sz, at, EICHE, p)
gbox("Deckplatte", (0.11, 0.03, 0.11), (0, 1.015, 0), DUNKEL, p, bevel=0.006)
sphere("Knauf", (0.047, 0.047, 0.047), G(0, 1.075, 0), MESS, p, C, seg=12, rings=8)

# ------------------------------------------------------------------ Empfangstheke Segment (Front -Z)
p = empty("Theke_Segment", Vector(), None, C)
gbox("Korpus", (1.16, 0.90, 0.39), (0, 0.49, 0), MAHAG, p, bevel=0.01)
gbox("Sockel", (1.18, 0.08, 0.42), (0, 0.04, -0.01), DUNKEL, p)
for x in (-0.28, 0.28):
    gbox(f"Fuellung{x}", (0.46, 0.56, 0.02), (x, 0.50, -0.2), MAHAG, p, bevel=0.008)
    gbox(f"Fuellung_Rahmen{x}", (0.50, 0.60, 0.012), (x, 0.50, -0.196), DUNKEL, p)
gbox("Platte", (1.24, 0.07, 0.59), (0, 1.03, -0.02), DUNKEL, p, bevel=0.02)
gbox("Platte_Profil", (1.22, 0.035, 0.57), (0, 0.985, -0.02), MAHAG, p, bevel=0.01)
rod_between("Messingstange", G(-0.585, 1.094, -0.296), G(0.585, 1.094, -0.296), 0.014, MESS, p, C)
for x in (-0.5, 0.0, 0.5):
    rod_between(f"Stangenhalter{x}", G(x, 1.065, -0.27), G(x, 1.094, -0.296), 0.008, MESS, p, C, seg=6)
gbox("Ablage", (1.17, 0.05, 0.36), (0, 0.78, 0.25), EICHE, p, bevel=0.006)

# ------------------------------------------------------------------ Bueste auf Säulenpostament
p = empty("Bueste", Vector(), None, C)
gbox("Postament", (0.52, 0.90, 0.52), (0, 0.50, 0), SANDSTEIN, p, bevel=0.015)
gbox("Postament_Fuss", (0.62, 0.10, 0.62), (0, 0.05, 0), SANDSTEIN, p, bevel=0.012)
gbox("Abdeckung", (0.72, 0.10, 0.69), (0, 1.03, 0), DUNKEL, p, bevel=0.015)
lathe("Sockelchen", [(0.0, 1.08), (0.14, 1.08), (0.12, 1.12), (0.09, 1.16), (0.0, 1.16)], Vector(), BRONZE, p, C, seg=14)
sphere("Brust", (0.25, 0.14, 0.17), G(0, 1.27, 0), BRONZE, p, C, seg=16, rings=10)
cyl("Hals", 0.06, 0.12, G(0, 1.42, 0), BRONZE, p, C, seg=10)
sphere("Kopf", (0.10, 0.13, 0.115), G(0, 1.56, 0.01), BRONZE, p, C, seg=16, rings=12)
sphere("Nase", (0.018, 0.03, 0.02), G(0, 1.55, 0.12), BRONZE, p, C, seg=6, rings=4)
sphere("Bart", (0.06, 0.035, 0.03), G(0, 1.50, 0.10), BRONZE, p, C, seg=8, rings=5)

# ------------------------------------------------------------------ Wandlampe (Gewölbe)
p = empty("Wandlampe", Vector(), None, C)
gbox("Platte", (0.20, 0.28, 0.03), (0, 0, -0.04), EISEN, p, bevel=0.008)
beam_between("Arm", G(0, -0.05, -0.03), G(0, -0.05, 0.10), 0.035, 0.035, MESS, p, C)
lathe("Fassung", [(0.0, -0.11), (0.05, -0.11), (0.06, -0.07), (0.0, -0.07)], G(0, 0, 0.127), MESS, p, C, seg=12)
sphere("Kolben", (0.09, 0.09, 0.13), G(0, 0.05, 0.127), AMBER, p, C, seg=14, rings=10)
for k in range(4):
    a = k * math.pi / 2
    rod_between(f"Korb{k}", G(math.cos(a) * 0.1, -0.06, 0.127 + math.sin(a) * 0.1),
                G(math.cos(a) * 0.1, 0.18, 0.127 + math.sin(a) * 0.1), 0.006, EISEN, p, C, seg=4)
torus("Korb_Ring", 0.1, 0.007, G(0, 0.18, 0.127), EISEN, p, C, seg=16, mseg=4)
torus("Korb_Ring_unten", 0.1, 0.007, G(0, -0.06, 0.127), EISEN, p, C, seg=16, mseg=4)

report(C)
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
export_collection(C, GLB)
