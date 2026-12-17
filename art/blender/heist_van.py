"""County Heat Co-Op - Vesper's black van (Blender 5.3).

Matches heist_central/vesper_van.gd: front is Godot -Z, origin on the ground at the centre.
Parts: Karosserie (static body + interior), Rad (one wheel, axle = X, outer face +X),
Schiebetuer (in the slider pivot), Hecktuer_L / Hecktuer_R (in the rear-door pivots).

Run:  blender -b -P heist_van.py -- <glb_path> <blend_path>
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB = argv[0] if argv else "/tmp/heist_van.glb"
BLEND = argv[1] if len(argv) > 1 else "/tmp/heist_van.blend"
reset()

LENGTH, WIDTH, FLOOR, BELT, ROOF = 5.3, 2.04, 0.64, 1.38, 2.26
FRONT, BACK, CAB = -2.65, 2.65, -0.85
SLIDE_FROM, SLIDE_TO = -0.62, 1.18
WHEEL_Z, WHEEL_R = (-1.72, 1.72), 0.38
STEER_Z = -1.62

LACK = mat("Autolack", "#0d0d10", 0.6, 0.16)
TRIM = mat("Kunststoff", "#16161a", 0.2, 0.6)
STREIFEN = mat("Zierlinie", "#7a1c18", 0.45, 0.3)
CHROM = mat("Chrom", "#c4c4c0", 0.95, 0.12)
GLAS = mat("Glas getoent", "#1a1d22", 0.3, 0.04, alpha=0.55)
GUMMI = mat("Gummi", "#1b1a1b", 0.0, 0.92)
FELGE = mat("Felge", "#5a1a16", 0.6, 0.3)
GOLD = mat("Gold", "#c8a45a", 0.9, 0.24)
LEDER = mat("Leder", "#3a2722", 0.05, 0.6)
BODEN = mat("Gummi Boden", "#2a2624", 0.0, 0.85)
SCHEIN = mat("Scheinwerfer", "#f3ead0", 0.1, 0.2, emit="#fff2d6", strength=1.2)
RUECK = mat("Ruecklicht", "#8c1712", 0.2, 0.3, emit="#ff2a1a", strength=0.6)
BLINK = mat("Blinker", "#d98a2a", 0.2, 0.3, emit="#ffa030", strength=0.3)
SCHILD = mat("Kennzeichen", "#e9e4d4", 0.0, 0.5)
BLAU = mat("Blaupause", "#3e5b74", 0.0, 0.8)
KREIDE = mat("Kreide", "#d5e1e6", 0.0, 0.9)
LAMPE = mat("Lampe rot", "#ffcf9a", 0.0, 0.3, emit="#ff9a6a", strength=1.2)
DACHLAMPE = mat("Dachlampe", "#8a1c16", 0.3, 0.4)
EISEN = mat("Eisen", "#36302c", 0.5, 0.5)

C = new_coll("Van")


def G(x, y, z):
    return gd(x, y, z)


def gbox(name, size, at, m, parent, bevel=0.0):
    return box(name, (size[0], size[2], size[1]), G(*at), m, parent, C, bevel=bevel)


def cutter(name, size, at, rot=None):
    o = box(name, (size[0], size[2], size[1]), G(*at), TRIM, None, C)
    if rot:
        o.rotation_euler = rot
    o.hide_render = True
    return o


def subtract(target, cutters):
    for c in cutters:
        m = target.modifiers.new("Schnitt_" + c.name, 'BOOLEAN')
        m.operation = 'DIFFERENCE'
        m.object = c
        m.solver = 'EXACT'
    with bpy.context.temp_override(active_object=target, object=target, selected_objects=[target], selected_editable_objects=[target]):
        for m in list(target.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    for c in cutters:
        bpy.data.objects.remove(c, do_unlink=True)


# ------------------------------------------------------------------ Karosserie
body = empty("Karosserie", Vector(), None, C)
# side profile (Godot z, y), extruded across the width
profile = [(FRONT + 0.02, 0.38), (FRONT - 0.02, 0.62), (FRONT, 1.18), (FRONT + 0.10, 1.30), (FRONT + 0.86, 1.36),
           (FRONT + 1.20, ROOF - 0.04), (FRONT + 1.34, ROOF), (BACK - 0.12, ROOF), (BACK, ROOF - 0.08),
           (BACK + 0.02, 0.62), (BACK, 0.38)]
pts = [(-z, y) for z, y in profile]          # Blender: u = Blender Y = -Godot z, v = Blender Z
shell = prism("Huelle", [(u, v) for u, v in pts], WIDTH, Vector(), LACK, body, C, axis='X')
bev = shell.modifiers.new("Rundung", 'BEVEL')
bev.width = 0.07
bev.segments = 3
bev.limit_method = 'ANGLE'
bev.angle_limit = math.radians(30)
with bpy.context.temp_override(active_object=shell, object=shell, selected_objects=[shell], selected_editable_objects=[shell]):
    bpy.ops.object.modifier_apply(modifier="Rundung")
cuts = [
    cutter("Laderaum", (WIDTH - 0.10, ROOF - FLOOR - 0.10, BACK - CAB + 0.4), (0, (FLOOR + ROOF - 0.10) / 2, (CAB + BACK + 0.4) / 2)),
    cutter("Fahrerhaus", (WIDTH - 0.10, ROOF - 1.0 - 0.10, CAB - (FRONT + 1.0) + 0.1), (0, (1.0 + ROOF - 0.10) / 2, (FRONT + 1.0 + CAB) / 2)),
    cutter("Fussraum", (WIDTH - 0.10, 0.5, 0.9), (0, 0.85, FRONT + 1.35)),
    cutter("Schiebetuer_Oeffnung", (0.3, ROOF - 0.14 - 0.62, SLIDE_TO - SLIDE_FROM), (WIDTH / 2, (0.62 + ROOF - 0.14) / 2, (SLIDE_FROM + SLIDE_TO) / 2)),
    cutter("Seitenfenster_L", (0.3, ROOF - BELT - 0.18, 0.75), (-WIDTH / 2, (BELT + ROOF - 0.12) / 2, CAB - 0.48)),
    cutter("Seitenfenster_R", (0.3, ROOF - BELT - 0.18, 0.75), (WIDTH / 2, (BELT + ROOF - 0.12) / 2, CAB - 0.48)),
]
ws = cutter("Frontscheibe", (WIDTH - 0.22, 0.3, 0.95), (0, (BELT + ROOF) / 2 + 0.02, FRONT + 1.03), rot=(math.radians(-52), 0, 0))
cuts.append(ws)
for z in WHEEL_Z:
    w = cyl("Radkasten" + str(z), 0.46, WIDTH + 0.4, G(0, WHEEL_R, z), TRIM, None, C, axis='X', seg=24)
    w.hide_render = True
    cuts.append(w)
subtract(shell, cuts)
# glass
glass_ws = gbox("Frontscheibe", (WIDTH - 0.20, 0.02, 0.98), (0, (BELT + ROOF) / 2 + 0.03, FRONT + 1.05), GLAS, body)
glass_ws.rotation_euler = (math.radians(-52), 0, 0)
for s in (-1, 1):
    gbox(f"Seitenscheibe{s}", (0.02, ROOF - BELT - 0.2, 0.74), (s * (WIDTH / 2 - 0.03), (BELT + ROOF - 0.12) / 2, CAB - 0.48), GLAS, body)
# floors
gbox("Ladeboden", (WIDTH - 0.12, 0.04, BACK - CAB), (0, FLOOR, (CAB + BACK) / 2), BODEN, body)
gbox("Unterboden", (WIDTH - 0.2, 0.18, LENGTH - 0.4), (0, 0.42, 0), TRIM, body)
# bumpers, grille, lights
gbox("Stossstange_vorn", (WIDTH + 0.08, 0.16, 0.2), (0, 0.55, FRONT - 0.03), CHROM, body, bevel=0.04)
gbox("Stossstange_hinten", (WIDTH + 0.06, 0.16, 0.2), (0, 0.55, BACK + 0.03), CHROM, body, bevel=0.04)
gbox("Trittstufe", (0.5, 0.05, 0.3), (0, 0.47, BACK + 0.14), CHROM, body)
gbox("Grill_Rahmen", (1.16, 0.42, 0.04), (0, 0.98, FRONT - 0.02), CHROM, body, bevel=0.015)
gbox("Grill", (1.06, 0.34, 0.03), (0, 0.98, FRONT - 0.03), TRIM, body)
for r in range(5):
    gbox(f"Lamelle{r}", (1.02, 0.02, 0.03), (0, 0.84 + r * 0.07, FRONT - 0.045), CHROM, body)
for s in (-1, 1):
    cyl(f"Scheinwerfer{s}", 0.13, 0.05, G(s * 0.77, 1.02, FRONT - 0.03), SCHEIN, body, C, axis='Y', seg=20)
    torus(f"Scheinwerferring{s}", 0.14, 0.018, G(s * 0.77, 1.02, FRONT - 0.05), CHROM, body, C, axis='Y', seg=24, mseg=6)
    gbox(f"Blinker{s}", (0.18, 0.06, 0.03), (s * 0.77, 0.80, FRONT - 0.03), BLINK, body)
    gbox(f"Ruecklicht{s}", (0.10, 0.34, 0.05), (s * (WIDTH / 2 - 0.06), 1.02, BACK + 0.02), RUECK, body)
    gbox(f"Blinker_hinten{s}", (0.10, 0.10, 0.05), (s * (WIDTH / 2 - 0.06), 0.78, BACK + 0.02), BLINK, body)
    # mirrors
    gbox(f"Spiegelarm{s}", (0.18, 0.04, 0.04), (s * (WIDTH / 2 + 0.08), BELT + 0.12, FRONT + 1.15), CHROM, body)
    gbox(f"Spiegel{s}", (0.07, 0.24, 0.16), (s * (WIDTH / 2 + 0.2), BELT + 0.2, FRONT + 1.15), LACK, body, bevel=0.02)
    gbox(f"Tuergriff{s}", (0.03, 0.04, 0.18), (s * (WIDTH / 2 + 0.01), BELT - 0.12, CAB - 0.35), CHROM, body)
    # red pinstripes
    # Rechts (Schiebetür) bleiben die Streifen vor und hinter der Türöffnung; auf der Tür selbst
    # fährt eigener Streifen mit (siehe Schiebetuer), sonst schweben sie bei offener Tür in der Luft.
    spans = [(FRONT + 0.25, BACK - 0.21)] if s < 0 else [(FRONT + 0.25, SLIDE_FROM - 0.01), (SLIDE_TO + 0.01, BACK - 0.21)]
    for k, (z0, z1) in enumerate(spans):
        gbox(f"Zierlinie{s}_{k}", (0.012, 0.045, z1 - z0), (s * (WIDTH / 2 + 0.006), BELT - 0.05, (z0 + z1) / 2), STREIFEN, body)
        gbox(f"Zierlinie2_{s}_{k}", (0.012, 0.016, z1 - z0 - 0.04), (s * (WIDTH / 2 + 0.006), BELT - 0.11, (z0 + z1) / 2), STREIFEN, body)
    # pocket-watch emblem
    z = (SLIDE_TO + BACK) / 2 if s > 0 else 0.9
    cyl(f"Emblem{s}", 0.19, 0.015, G(s * (WIDTH / 2 + 0.01), 1.78, z), GOLD, body, C, axis='X', seg=24)
    cyl(f"Emblem_Blatt{s}", 0.16, 0.02, G(s * (WIDTH / 2 + 0.012), 1.78, z), TRIM, body, C, axis='X', seg=24)
    gbox(f"Emblem_Zeiger{s}", (0.03, 0.11, 0.012), (s * (WIDTH / 2 + 0.025), 1.82, z), GOLD, body)
    gbox(f"Emblem_Zeiger2{s}", (0.03, 0.012, 0.08), (s * (WIDTH / 2 + 0.025), 1.78, z + 0.03), GOLD, body)
    cyl(f"Emblem_Krone{s}", 0.03, 0.05, G(s * (WIDTH / 2 + 0.01), 2.0, z), GOLD, body, C, seg=10)
    gbox(f"Regenrinne{s}", (0.035, 0.035, BACK - FRONT - 1.3), (s * (WIDTH / 2 + 0.02), ROOF - 0.07, 0.25), TRIM, body)
gbox("Kennzeichen_vorn", (0.52, 0.12, 0.02), (0, 0.70, FRONT - 0.14), SCHILD, body)
gbox("Kennzeichen_hinten", (0.52, 0.12, 0.02), (0, 0.70, BACK + 0.14), SCHILD, body)
gbox("Dachlampe", (0.36, 0.05, 0.12), (0, ROOF + 0.025, CAB + 0.4), DACHLAMPE, body, bevel=0.01)
gbox("Schiene_Schiebetuer", (0.012, 0.03, BACK - SLIDE_FROM), (WIDTH / 2 + 0.03, ROOF - 0.18, (SLIDE_FROM + BACK) / 2), CHROM, body)
# --- interior: dashboard, seats, steering wheel, partition, benches, planning table, lamp
gbox("Armaturenbrett", (WIDTH - 0.1, 0.35, 0.3), (0, 1.15, FRONT + 0.98), TRIM, body, bevel=0.03)
for x in (-0.5, 0.5):
    gbox(f"Sitz{x}", (0.5, 0.12, 0.5), (x, 0.98, CAB - 0.42), LEDER, body, bevel=0.04)
    gbox(f"Lehne{x}", (0.5, 0.62, 0.1), (x, 1.32, CAB - 0.15), LEDER, body, bevel=0.04)
    gbox(f"Kopfstuetze{x}", (0.28, 0.16, 0.08), (x, 1.72, CAB - 0.15), LEDER, body, bevel=0.03)
steer = torus("Lenkrad", 0.18, 0.02, G(-0.5, 1.30, STEER_Z), TRIM, body, C, axis='Y', seg=24, mseg=6)
steer.rotation_euler = (math.radians(-33), 0, 0)
rod_between("Lenksaeule", G(-0.5, 1.30, STEER_Z), G(-0.5, 1.10, STEER_Z - 0.25), 0.03, TRIM, body, C)
gbox("Trennwand_unten", (WIDTH - 0.1, 0.55, 0.04), (0, 0.92, CAB + 0.02), TRIM, body)
for x in (-0.72, 0.72):
    gbox(f"Trennwand{x}", (0.45, ROOF - 1.2, 0.04), (x, (ROOF + 1.2) / 2, CAB + 0.02), TRIM, body)
for s in (-1, 1):
    x = s * 0.74
    # Rechts liegt die Schiebetür (z SLIDE_FROM..SLIDE_TO): dort nur Bank hinter der Öffnung, kein Netz.
    z0, z1 = (-0.15, 2.45) if s < 0 else (SLIDE_TO + 0.06, 2.45)
    zl, zm = z1 - z0, (z0 + z1) / 2
    gbox(f"Bank{s}", (0.40, 0.30, zl), (x, 0.80, zm), TRIM, body)
    gbox(f"Bankpolster{s}", (0.44, 0.09, zl), (x, 0.98, zm), LEDER, body, bevel=0.03)
    gbox(f"Rueckenpolster{s}", (0.08, 0.55, zl), (s * 0.95, 1.35, zm), LEDER, body, bevel=0.03)
    for z in ((0.25, 1.0, 1.75) if s < 0 else (1.75,)):
        gbox(f"Haltegriff{s}{z}", (0.05, 0.05, 0.34), (s * 0.9, 1.75, z), CHROM, body)
    if s < 0:
        for k in range(4):
            rod_between(f"Netz{s}{k}", G(s * 0.97, 1.95, -0.6 + k * 0.4), G(s * 0.97, 1.45, -0.5 + k * 0.4), 0.006, TRIM, body, C, seg=4)
gbox("Tisch", (0.55, 0.05, 1.1), (0, 1.0, 1.0), LEDER, body, bevel=0.015)
gbox("Blaupause", (0.48, 0.006, 1.0), (0, 1.03, 1.0), BLAU, body)
for i in range(7):
    gbox(f"Kreidelinie{i}", (0.40, 0.008, 0.012), (0, 1.036, 1.0 + (i - 3) * 0.13), KREIDE, body)
torus("Kreidekreis", 0.07, 0.006, G(0.1, 1.037, 0.62), KREIDE, body, C, seg=20, mseg=4)
for k in range(4):
    sphere(f"Nadel{k}", (0.012,) * 3, G(-0.15 + k * 0.1, 1.05, 0.7 + k * 0.15), mat("Signalrot", "#a3261e", 0.1, 0.5), body, C, seg=6, rings=4)
gbox("Taschenuhr", (0.10, 0.02, 0.10), (0.12, 1.04, 0.68), GOLD, body)
cyl("Tischbein", 0.03, 0.42, G(0, 0.79, 1.0), CHROM, body, C, seg=10)
gbox("Lampe", (0.3, 0.03, 0.12), (0, ROOF - 0.1, 1.0), LAMPE, body)
gbox("Funkgeraet", (0.26, 0.14, 0.18), (-0.6, 1.25, CAB + 0.2), TRIM, body, bevel=0.01)
gbox("Funk_Skala", (0.16, 0.05, 0.01), (-0.6, 1.28, CAB + 0.295), SCHEIN, body)

# ------------------------------------------------------------------ Rad (Achse X, Außenseite +X)
wheel = empty("Rad", Vector(), None, C)
lathe("Reifen", [(0.24, -0.13), (0.33, -0.13), (0.37, -0.11), (0.38, -0.06), (0.38, 0.06), (0.37, 0.11), (0.33, 0.13), (0.24, 0.13)],
      Vector(), GUMMI, wheel, C, seg=28, cap=False).rotation_euler = (0, math.radians(90), 0)
lathe("Felgenbett", [(0.24, -0.12), (0.24, 0.12)], Vector(), FELGE, wheel, C, seg=24, cap=False).rotation_euler = (0, math.radians(90), 0)
cyl("Felgenstern", 0.22, 0.04, Vector((0.08, 0, 0)), FELGE, wheel, C, axis='X', seg=24)
for i in range(5):
    a = i / 5 * TAU
    beam_between(f"Speiche{i}", Vector((0.11, math.cos(a) * 0.08, math.sin(a) * 0.08)),
                 Vector((0.11, math.cos(a) * 0.21, math.sin(a) * 0.21)), 0.035, 0.03, CHROM, wheel, C)
    cyl(f"Radmutter{i}", 0.015, 0.03, Vector((0.12, math.cos(a + 0.6) * 0.06, math.sin(a + 0.6) * 0.06)), CHROM, wheel, C, axis='X', seg=6)
cyl("Nabenkappe", 0.06, 0.05, Vector((0.12, 0, 0)), CHROM, wheel, C, axis='X', seg=16)
for k in range(28):
    a = k / 28 * TAU
    beam_between(f"Profil{k}", Vector((-0.11, math.cos(a) * 0.381, math.sin(a) * 0.381)),
                 Vector((0.11, math.cos(a + 0.05) * 0.381, math.sin(a + 0.05) * 0.381)), 0.025, 0.012, GUMMI, wheel, C)

# ------------------------------------------------------------------ Schiebetür (Pivot bei x = WIDTH/2+0.035)
door = empty("Schiebetuer", Vector(), None, C)
span = SLIDE_TO - SLIDE_FROM
mid = (SLIDE_FROM + SLIDE_TO) / 2
gbox("Blatt", (0.05, ROOF - 0.78, span), (0, (ROOF + 0.62) / 2 - 0.08, mid), LACK, door, bevel=0.02)
gbox("Streifen", (0.012, 0.045, span), (0.03, BELT - 0.05, mid), STREIFEN, door)
gbox("Streifen2", (0.012, 0.016, span), (0.03, BELT - 0.11, mid), STREIFEN, door)
gbox("Griff", (0.03, 0.05, 0.22), (0.04, BELT - 0.2, SLIDE_FROM + 0.18), CHROM, door)
gbox("Fenster", (0.02, 0.42, 0.9), (0.02, ROOF - 0.42, mid - 0.2), GLAS, door)
gbox("Rolle", (0.06, 0.04, 0.08), (-0.02, ROOF - 0.18, SLIDE_FROM + 0.05), CHROM, door)


# ------------------------------------------------------------------ Hecktüren (Pivot am Scharnier, Blatt Richtung Mitte)
def rear(name, side):
    p = empty(name, Vector(), None, C)
    h = ROOF - 0.74
    c = (ROOF + 0.62) / 2 - 0.03
    gbox("Blatt", (0.92, h, 0.06), (-side * 0.46, c, 0), LACK, p, bevel=0.02)
    gbox("Fenster", (0.62, 0.42, 0.02), (-side * 0.48, ROOF - 0.42, 0.03), GLAS, p)
    gbox("Streifen", (0.92, 0.045, 0.012), (-side * 0.46, BELT - 0.05, 0.035), STREIFEN, p)
    gbox("Griff", (0.04, 0.18, 0.06), (-side * 0.85, 1.25, 0.05), CHROM, p)
    for y in (0.85, 1.85):
        gbox(f"Scharnier{y}", (0.06, 0.12, 0.08), (0, y, 0.02), CHROM, p)
    return p


rear("Hecktuer_R", 1)
rear("Hecktuer_L", -1)

report(C)
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
export_collection(C, GLB)
