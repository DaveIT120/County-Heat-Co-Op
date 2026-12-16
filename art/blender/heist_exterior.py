"""County Heat Co-Op - Zentralamt exterior (Blender 5.3).

Windows (3 heights), portal column + oak double door, tower clock dial with 3D Roman
numerals, watchtower, gatehouse, lantern, hourglass fountain, flagpole. Sizes match
central_shell.gd / central_tower.gd / central_fence.gd.

Run:  blender -b -P heist_exterior.py -- <glb_path> <blend_path>
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB = argv[0] if argv else "/tmp/heist_exterior.glb"
BLEND = argv[1] if len(argv) > 1 else "/tmp/heist_exterior.blend"
reset()

DUNKEL = mat("Holz dunkel", "#5b2f24", 0.0, 0.6)
EICHE = mat("Eiche", "#6b3b28", 0.0, 0.62)
SAND = mat("Sandstein", "#d8cbb4", 0.0, 0.85)
STEIN = mat("Stein", "#b9a88d", 0.0, 0.88)
BETON = mat("Beton", "#8b8a84", 0.0, 0.9)
MESS = mat("Messing", "#c9a24b", 0.8, 0.36)
EISEN = mat("Eisen", "#36302c", 0.5, 0.55)
GUSS = mat("Gusseisen", "#2f3336", 0.55, 0.5)
BLECH = mat("Stahl", "#596167", 0.5, 0.5)
ZINK = mat("Zink", "#6f7470", 0.55, 0.5)
SAEULE = mat("Saeulenrot", "#7d2620", 0.05, 0.42)
DIAL = mat("Zifferblatt", "#f2efe6", 0.0, 0.5)
TINTE = mat("Tinte", "#241f1b", 0.1, 0.45)
GLAS = mat("Glas", "#a9c3c8", 0.14, 0.06, alpha=0.3)
GLAS_B = mat("Glas Pfoertner", "#9ab5bd", 0.2, 0.1, alpha=0.32)
LATERNE = mat("Laternenglas", "#ffd9a0", 0.0, 0.3, emit="#ffd9a0", strength=0.4)
SCHEINWERFER = mat("Scheinwerferglas", "#fff4d8", 0.0, 0.2, emit="#ffe4b1", strength=1.0)
WASSER = mat("Wasser", "#668c92", 0.3, 0.12)
FAHNE = mat("Fahne", "#7a2a22", 0.0, 0.85)
LEDER = mat("Leder", "#3a2722", 0.0, 0.7)

C = new_coll("Aussen")


def G(x, y, z):
    return gd(x, y, z)


def gbox(name, size, at, m, parent, bevel=0.0):
    return box(name, (size[0], size[2], size[1]), G(*at), m, parent, C, bevel=bevel)


# ------------------------------------------------------------------ Fenster (1.4 m breit, außen = +Z)
def window(name, h, w=1.4):
    p = empty(name, Vector(), None, C)
    gbox("Glas", (w, h, 0.02), (0, 0, 0.0), GLAS, p)
    # casement frame
    for s in (-1, 1):
        gbox(f"Rahmen_v{s}", (0.07, h, 0.12), (s * (w / 2 - 0.035), 0, 0.02), DUNKEL, p, bevel=0.008)
        gbox(f"Rahmen_h{s}", (w, 0.07, 0.12), (0, s * (h / 2 - 0.035), 0.02), DUNKEL, p, bevel=0.008)
    for x in (-0.165, 0.165):
        gbox(f"Sprosse_v{x}", (0.045, h - 0.1, 0.08), (x * w, 0, 0.02), DUNKEL, p)
    for y in (-0.24, 0.0):
        gbox(f"Sprosse_h{y}", (w - 0.1, 0.04, 0.08), (0, y * h, 0.02), DUNKEL, p)
    gbox("Kaempfer", (w - 0.1, 0.08, 0.11), (0, 0.24 * h, 0.02), DUNKEL, p, bevel=0.008)
    gbox("Griff", (0.02, 0.12, 0.03), (0.05, -0.05 * h, -0.07), MESS, p)
    # stone surround outside (wall face at z +0.19)
    for s in (-1, 1):
        gbox(f"Gewaende{s}", (0.17, h + 0.06, 0.13), (s * (w / 2 + 0.085), 0, 0.215), SAND, p, bevel=0.01)
    gbox("Sturz", (w + 0.50, 0.22, 0.14), (0, h / 2 + 0.11, 0.22), SAND, p, bevel=0.012)
    prism("Schlussstein", [(-0.10, 0.0), (0.10, 0.0), (0.13, 0.30), (-0.13, 0.30)], 0.20,
          G(0, h / 2 - 0.04, 0.235), STEIN, p, C, axis='Y', bevel=0.01)
    gbox("Verdachung", (w + 0.64, 0.08, 0.26), (0, h / 2 + 0.26, 0.25), SAND, p, bevel=0.015)
    gbox("Verdachung_Platte", (w + 0.70, 0.04, 0.30), (0, h / 2 + 0.31, 0.26), STEIN, p, bevel=0.01)
    gbox("Sohlbank", (w + 0.34, 0.10, 0.34), (0, -h / 2 - 0.05, 0.19), SAND, p, bevel=0.015)
    for s in (-1, 1):
        prism(f"Konsole{s}", [(-0.07, 0.0), (0.07, 0.0), (0.05, -0.16), (-0.05, -0.16)], 0.14,
              G(s * (w / 2 + 0.05), -h / 2 - 0.10, 0.27), STEIN, p, C, axis='Y', bevel=0.008)
    gbox("Innen_Bank", (w + 0.18, 0.062, 0.265), (0, -h / 2 - 0.03, -0.138), EICHE, p, bevel=0.01)
    for s in (-1, 1):
        gbox(f"Innen_Laibung{s}", (0.08, h, 0.08), (s * (w / 2 - 0.0), 0, -0.168), EICHE, p)
    return p


window("Fenster_240", 2.4)
window("Fenster_270", 2.7)
window("Fenster_220", 2.2)

# ------------------------------------------------------------------ Portalsäule (h 4.3, Ursprung Boden)
p = empty("Portalsaeule", Vector(), None, C)
gbox("Plinthe", (0.62, 0.17, 0.62), (0, 0.085, 0), MESS, p, bevel=0.01)
lathe("Basis", [(0.0, 0.17), (0.28, 0.17), (0.28, 0.21), (0.25, 0.25), (0.23, 0.30), (0.0, 0.30)], Vector(), MESS, p, C, seg=20)
prof = [(0.248 - 0.044 * t + 0.01 * math.sin(t * math.pi), 0.30 + t * 3.75) for t in [k / 8 for k in range(9)]]
lathe("Schaft", prof, Vector(), SAEULE, p, C, seg=20, cap=False)
lathe("Kapitell", [(0.0, 4.05), (0.21, 4.05), (0.24, 4.12), (0.30, 4.20), (0.0, 4.20)], Vector(), MESS, p, C, seg=20)
gbox("Abakus", (0.62, 0.10, 0.62), (0, 4.25, 0), MESS, p, bevel=0.012)
for i in range(4):
    a = i * math.pi / 2 + math.pi / 4
    torus(f"Volute{i}", 0.05, 0.02, G(math.cos(a) * 0.25, 4.14, math.sin(a) * 0.25), MESS, p, C, axis='Y', seg=12, mseg=5)

# ------------------------------------------------------------------ Portaltür (2.78 x 4.0 x 0.22, Mitte; außen +Z)
p = empty("Portaltuer", Vector(), None, C)
for s in (-1, 1):
    x0 = s * 0.695
    gbox(f"Fluegel{s}", (1.37, 3.98, 0.20), (x0, 0, 0), EICHE, p, bevel=0.012)
    for i in range(3):
        y = (i - 1) * 1.13
        gbox(f"Fuellung{s}{i}", (1.0, 0.88, 0.03), (x0, y, 0.11), DUNKEL, p, bevel=0.02)
        gbox(f"Fuellung_Spiegel{s}{i}", (0.80, 0.68, 0.03), (x0, y, 0.13), EICHE, p, bevel=0.02)
    for k in range(4):
        for j in range(2):
            sphere(f"Nagel{s}{k}{j}", (0.018,) * 3, G(x0 + (j - 0.5) * 1.12, -1.7 + k * 1.13, 0.115), MESS, p, C, seg=6, rings=4)
    gbox(f"Griffplatte{s}", (0.08, 0.32, 0.02), (s * 0.16, -0.15, 0.115), MESS, p, bevel=0.006)
    torus(f"Klopfring{s}", 0.09, 0.012, G(s * 0.38, 0.35, 0.135), MESS, p, C, axis='Y', seg=20, mseg=5)
    sphere(f"Klopfer{s}", (0.04, 0.04, 0.02), G(s * 0.38, 0.45, 0.125), MESS, p, C, seg=10, rings=6)
gbox("Schlagleiste", (0.06, 3.98, 0.24), (0, 0, 0.0), DUNKEL, p)

# ------------------------------------------------------------------ Zifferblatt (r 2.39, außen +Z, Mitte)
p = empty("Zifferblatt", Vector(), None, C)
ring_pts_o = [(math.sin(i / 64 * TAU) * 2.39, math.cos(i / 64 * TAU) * 2.39) for i in range(64)]
ring_pts_i = [(math.sin(i / 64 * TAU) * 2.14, math.cos(i / 64 * TAU) * 2.14) for i in range(64)]
ring_profile("Kranz", ring_pts_o, ring_pts_i, 0.29, EISEN, p, C, bevel=0.01)
torus("Luenette", 2.27, 0.06, G(0, 0, 0.16), MESS, p, C, axis='Y', seg=64, mseg=8)
cyl("Blatt_aussen", 2.16, 0.03, G(0, 0, 0.11), DIAL, p, C, axis='Y', seg=64)
cyl("Blatt_innen", 2.16, 0.03, G(0, 0, -0.13), DIAL, p, C, axis='Y', seg=64)
for r in (2.02, 1.50):
    torus(f"Kapitelring{r}", r, 0.016, G(0, 0, 0.13), TINTE, p, C, axis='Y', seg=64, mseg=4, square=True)
for i in range(60):
    a = i / 60 * TAU
    big = i % 5 == 0
    l = 0.16 if big else 0.08
    beam_between(f"Strich{i}", G(math.sin(a) * (2.02 - l), math.cos(a) * (2.02 - l), 0.135),
                 G(math.sin(a) * 2.0, math.cos(a) * 2.0, 0.135), 0.045 if big else 0.02, 0.015, TINTE, p, C)
NUM = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
for i, label in enumerate(NUM):
    a = i / 12 * TAU
    cu = bpy.data.curves.new(f"Ziffer{i}", 'FONT')
    cu.body = label
    cu.size = 0.40
    cu.extrude = 0.012
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    o = bpy.data.objects.new(f"Ziffer{i}", cu)
    C.objects.link(o)
    o.parent = p
    o.location = G(math.sin(a) * 1.76, math.cos(a) * 1.76, 0.14)
    o.rotation_euler = (math.radians(90), a, 0)
    o.data.materials.append(TINTE)
    with bpy.context.temp_override(active_object=o, object=o, selected_objects=[o], selected_editable_objects=[o]):
        bpy.ops.object.convert(target='MESH')
hub = lathe("Nabe", [(0.0, 0.0), (0.16, 0.0), (0.12, 0.08), (0.0, 0.10)], Vector(), MESS, p, C, seg=16)
hub.rotation_euler = (math.radians(90), 0, 0)
hub.location = G(0, 0, 0.14)
for i in range(4):
    a = i / 4 * TAU + TAU / 8
    sphere(f"Ornament{i}", (0.06, 0.03, 0.06), G(math.sin(a) * 1.3, math.cos(a) * 1.3, 0.13), MESS, p, C, seg=10, rings=6)

# ------------------------------------------------------------------ Wachturm (Ursprung Boden)
p = empty("Wachturm", Vector(), None, C)
for x in (-1.25, 1.25):
    for z in (-1.25, 1.25):
        gbox(f"Bein{x}{z}", (0.22, 9.0, 0.22), (x, 4.5, z), GUSS, p)
        gbox(f"Fussplatte{x}{z}", (0.5, 0.08, 0.5), (x, 0.04, z), BETON, p)
for y0 in (0.25, 2.6, 5.0):
    for side in (0, 1):
        for s in (-1.25, 1.25):
            if side == 0:
                beam_between(f"Kreuz{y0}{side}{s}a", G(-1.25, y0, s), G(1.25, y0 + 2.35, s), 0.06, 0.06, GUSS, p, C)
                beam_between(f"Kreuz{y0}{side}{s}b", G(1.25, y0, s), G(-1.25, y0 + 2.35, s), 0.06, 0.06, GUSS, p, C)
            else:
                beam_between(f"Kreuz{y0}{side}{s}a", G(s, y0, -1.25), G(s, y0 + 2.35, 1.25), 0.06, 0.06, GUSS, p, C)
                beam_between(f"Kreuz{y0}{side}{s}b", G(s, y0, 1.25), G(s, y0 + 2.35, -1.25), 0.06, 0.06, GUSS, p, C)
    for s in (-1.25, 1.25):
        gbox(f"Riegel_x{y0}{s}", (2.5, 0.08, 0.08), (0, y0, s), GUSS, p)
        gbox(f"Riegel_z{y0}{s}", (0.08, 0.08, 2.5), (s, y0, 0), GUSS, p)
gbox("Boden", (3.2, 0.14, 3.2), (0, 7.6, 0), BLECH, p, bevel=0.01)
for k in range(8):
    gbox(f"Bohle{k}", (3.1, 0.02, 0.36), (0, 7.68, -1.4 + k * 0.4), EICHE, p)
for s in (-1, 1):
    for k in range(13):
        gbox(f"Wellblech_x{s}{k}", (0.24, 0.98, 0.05 if k % 2 else 0.08), (-1.44 + k * 0.24, 8.15, s * 1.45), BLECH, p)
        gbox(f"Wellblech_z{s}{k}", (0.05 if k % 2 else 0.08, 0.98, 0.24), (s * 1.45, 8.15, -1.44 + k * 0.24), BLECH, p)
    gbox(f"Handlauf_x{s}", (3.1, 0.06, 0.1), (0, 8.67, s * 1.45), GUSS, p)
    gbox(f"Handlauf_z{s}", (0.1, 0.06, 3.1), (s * 1.45, 8.67, 0), GUSS, p)
for x in (-1.45, 1.45):
    for z in (-1.45, 1.45):
        gbox(f"Eckpfosten{x}{z}", (0.09, 2.5, 0.09), (x, 8.85, z), GUSS, p)
prism("Dach", [(-2.0, 0.0), (2.0, 0.0), (0.0, 0.7)], 3.6, G(0, 10.1, 0), ZINK, p, C, axis='Y')
gbox("Dachkante", (4.0, 0.08, 3.7), (0, 10.08, 0), BLECH, p)
for x in (-0.29, 0.29):
    beam_between(f"Leiterholm{x}", G(x, 0.2, 1.39), G(x, 7.77, 1.39), 0.045, 0.045, GUSS, p, C)
for i in range(23):
    gbox(f"Sprosse{i}", (0.58, 0.035, 0.035), (0, 0.26 + i * 0.325, 1.39), GUSS, p)
for i in range(6):
    torus(f"Rueckenbuegel{i}", 0.4, 0.015, G(0, 3.0 + i * 0.9, 1.75), GUSS, p, C, axis='Z', seg=16, mseg=4)
# searchlight on a yoke
gbox("Joch", (0.5, 0.06, 0.06), (0, 9.12, 0.98), GUSS, p)
cyl("Scheinwerfer", 0.24, 0.48, G(0, 9.43, 0.98), BLECH, p, C, axis='Y', seg=16, bevel=0.01)
cyl("Scheinwerfer_Glas", 0.21, 0.02, G(0, 9.43, 1.23), SCHEINWERFER, p, C, axis='Y', seg=16)
torus("Scheinwerfer_Ring", 0.23, 0.02, G(0, 9.43, 1.22), GUSS, p, C, axis='Y', seg=20, mseg=5)

# ------------------------------------------------------------------ Pförtnerhaus (3.2 x 3.2, Ursprung Boden)
p = empty("Pfoertnerhaus", Vector(), None, C)
gbox("Sockel", (3.3, 0.20, 3.3), (0, 0.10, 0), BETON, p, bevel=0.01)
for side in (-1, 1):
    for x in (-1.53, 1.53):
        gbox(f"Stuetze{side}{x}", (0.16, 2.71, 0.16), (x, 1.43, side * 1.53), BETON, p, bevel=0.008)
    gbox(f"Bruestung_x{side}", (3.2, 0.86, 0.19), (0, 0.63, side * 1.53), STEIN, p, bevel=0.01)
    gbox(f"Bruestung_z{side}", (0.19, 0.86, 3.2), (side * 1.53, 0.63, 0), STEIN, p, bevel=0.01)
    gbox(f"Sturz_x{side}", (3.2, 0.5, 0.19), (0, 2.27, side * 1.53), STEIN, p, bevel=0.01)
    gbox(f"Sturz_z{side}", (0.19, 0.5, 3.2), (side * 1.53, 2.27, 0), STEIN, p, bevel=0.01)
    gbox(f"Glas_x{side}", (3.0, 0.96, 0.04), (0, 1.54, side * 1.53), GLAS_B, p)
    gbox(f"Glas_z{side}", (0.04, 0.96, 3.0), (side * 1.53, 1.54, 0), GLAS_B, p)
    for k in (-0.75, 0.0, 0.75):
        gbox(f"Sprosse_x{side}{k}", (0.05, 0.96, 0.07), (k, 1.54, side * 1.53), DUNKEL, p)
        gbox(f"Sprosse_z{side}{k}", (0.07, 0.96, 0.05), (side * 1.53, 1.54, k), DUNKEL, p)
gbox("Dach", (4.0, 0.20, 4.0), (0, 2.78, 0), BLECH, p, bevel=0.02)
gbox("Dach_Blende", (4.06, 0.08, 4.06), (0, 2.66, 0), GUSS, p)
gbox("Pult", (1.40, 0.04, 0.81), (0, 0.91, 0.49), EICHE, p, bevel=0.008)
gbox("Konsole", (0.36, 0.31, 0.30), (-0.49, 1.12, 0.51), GUSS, p, bevel=0.01)
gbox("Bildschirm", (0.27, 0.19, 0.03), (-0.49, 1.15, 0.345), mat("Bildschirm", "#65879a", 0.0, 0.2, emit="#7fa6b8", strength=0.4), p)
gbox("Telefon", (0.18, 0.08, 0.14), (0.3, 0.97, 0.45), TINTE, p, bevel=0.01)
cyl("Hoerer", 0.025, 0.2, G(0.3, 1.03, 0.45), TINTE, p, C, axis='X', seg=8)
gbox("Schranke_Pfosten", (0.25, 1.0, 0.25), (2.0, 0.5, 1.2), mat("Signalrot", "#a3261e", 0.1, 0.5), p, bevel=0.01)

# ------------------------------------------------------------------ Laterne (Ursprung Boden)
p = empty("Laterne", Vector(), None, C)
lathe("Fuss", [(0.0, 0.0), (0.20, 0.0), (0.18, 0.12), (0.12, 0.2), (0.09, 0.45), (0.11, 0.5), (0.0, 0.5)], Vector(), GUSS, p, C, seg=12)
lathe("Mast", [(0.075, 0.5), (0.065, 2.4), (0.055, 3.4), (0.07, 3.55), (0.05, 3.62)], Vector(), GUSS, p, C, seg=10, cap=False)
for i in range(4):
    a = i * math.pi / 2
    beam_between(f"Halter{i}", G(math.cos(a) * 0.05, 3.55, math.sin(a) * 0.05), G(math.cos(a) * 0.16, 3.66, math.sin(a) * 0.16), 0.02, 0.02, GUSS, p, C)
lathe("Leuchte", [(0.0, 3.66), (0.09, 3.66), (0.15, 3.98), (0.0, 3.98)], Vector(), LATERNE, p, C, seg=4)
lathe("Haube", [(0.0, 3.98), (0.24, 3.98), (0.20, 4.04), (0.06, 4.22), (0.0, 4.30)], Vector(), GUSS, p, C, seg=8)
for i in range(4):
    a = i * math.pi / 2 + math.pi / 4
    beam_between(f"Rippe{i}", G(math.cos(a) * 0.09, 3.66, math.sin(a) * 0.09), G(math.cos(a) * 0.15, 3.98, math.sin(a) * 0.15), 0.018, 0.018, GUSS, p, C)
sphere("Spitze", (0.035,) * 3, G(0, 4.32, 0), MESS, p, C, seg=8, rings=5)

# ------------------------------------------------------------------ Brunnen mit Sanduhr (Ursprung Boden)
p = empty("Brunnen", Vector(), None, C)
lathe("Becken", [(0.0, 0.0), (3.50, 0.0), (3.55, 0.08), (3.50, 0.62), (3.62, 0.66), (3.62, 0.74), (3.30, 0.74),
                 (3.28, 0.30), (0.0, 0.30)], Vector(), STEIN, p, C, seg=48)
cyl("Wasser", 3.29, 0.02, G(0, 0.64, 0), WASSER, p, C, seg=48)
lathe("Postament", [(0.0, 0.30), (0.95, 0.30), (0.95, 0.5), (0.80, 0.6), (0.70, 0.95), (0.85, 1.0), (0.0, 1.0)], Vector(), STEIN, p, C, seg=24)
lathe("Sanduhr", [(0.0, 1.0), (0.66, 1.05), (0.62, 1.20), (0.18, 1.85), (0.16, 2.0), (0.18, 2.15), (0.62, 2.80),
                  (0.66, 2.95), (0.0, 3.0)], Vector(), SAND, p, C, seg=24)
for i in range(3):
    a = i / 3 * TAU
    beam_between(f"Saeulchen{i}", G(math.cos(a) * 0.70, 1.05, math.sin(a) * 0.70), G(math.cos(a) * 0.70, 2.95, math.sin(a) * 0.70), 0.08, 0.08, STEIN, p, C)
cyl("Deckplatte", 0.80, 0.12, G(0, 3.05, 0), STEIN, p, C, seg=24, bevel=0.01)
for i in range(4):
    a = i * math.pi / 2
    lathe(f"Speier{i}", [(0.0, 0.0), (0.06, 0.0), (0.04, 0.2), (0.0, 0.2)], Vector(), MESS, p, C, seg=8).location = G(math.cos(a) * 0.95, 0.8, math.sin(a) * 0.95)

# ------------------------------------------------------------------ Fahnenmast (Ursprung Boden, Fahne nach +X)
p = empty("Fahnenmast", Vector(), None, C)
lathe("Fuss", [(0.0, 0.0), (0.22, 0.0), (0.18, 0.2), (0.08, 0.3), (0.0, 0.3)], Vector(), STEIN, p, C, seg=12)
lathe("Mast", [(0.06, 0.3), (0.045, 7.0)], Vector(), BLECH, p, C, seg=10, cap=False)
sphere("Knauf", (0.08,) * 3, G(0, 7.06, 0), MESS, p, C, seg=10, rings=6)
bm = bmesh.new()
cols, rows = 10, 6
vs = [[bm.verts.new(G(0.05 + i / cols * 1.7, 5.55 + j / rows * 1.1, math.sin(i / cols * math.pi * 1.6) * 0.09 * (i / cols)))
       for j in range(rows + 1)] for i in range(cols + 1)]
for i in range(cols):
    for j in range(rows):
        bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
fl = mesh_obj("Fahne", bm, FAHNE, p, C, smooth=True)
sol = fl.modifiers.new("Dicke", 'SOLIDIFY')
sol.thickness = 0.02

report(C)
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
export_collection(C, GLB)
