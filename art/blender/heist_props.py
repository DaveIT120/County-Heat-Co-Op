"""County Heat Co-Op - Zentralamt hero props (Blender 5.3).

Builds the clockwork gears + pendulum, the Kranich vault door, the Maulwurf drill
and the Golden Work, then exports one .glb per asset for Godot and saves a .blend.

Coordinates in this file are written in GODOT space (Y up, -Z forward) and
converted with gd(), so the numbers match the GDScript builders 1:1.

Run:  blender -b -P heist_props.py -- <glb_dir> <blend_path>
"""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

TAU = math.tau
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
GLB_DIR = argv[0] if len(argv) > 0 else "/tmp/glb"
BLEND = argv[1] if len(argv) > 1 else "/tmp/heist_hero_props.blend"


def gd(x, y, z):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return Vector((x, -z, y))


# ---------------------------------------------------------------- scene setup
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'

# ---------------------------------------------------------------- materials
MATS = {}


def mat(name, color, metal=0.0, rough=0.6, emit=None, strength=0.0, alpha=1.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c = tuple(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5))
    # sRGB -> linear for the node socket
    lin = tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        e = tuple(int(emit[i:i + 2], 16) / 255 for i in (1, 3, 5))
        el = tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in e)
        b.inputs["Emission Color"].default_value = (*el, 1)
        b.inputs["Emission Strength"].default_value = strength
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = 'BLENDED'
    MATS[name] = m
    return m


BRASS = mat("Messing", "#c9a24b", 0.85, 0.34)
BRASS_OLD = mat("Messing alt", "#b08a3e", 0.8, 0.42)
BRASS_DARK = mat("Messing dunkel", "#8a6a2e", 0.75, 0.48)
IRON = mat("Eisen", "#36302c", 0.5, 0.55)
STEEL = mat("Tresorstahl", "#5c6166", 0.7, 0.36)
STEEL_DARK = mat("Stahl dunkel", "#3f4448", 0.65, 0.42)
DIAL = mat("Zifferblatt", "#f2efe6", 0.0, 0.55)
INK = mat("Tinte", "#241f1b", 0.1, 0.5)
YELLOW = mat("Industriegelb", "#e0b020", 0.15, 0.45)
BLACK = mat("Warnschwarz", "#1c1c1e", 0.1, 0.55)
RUBBER = mat("Schlauch", "#2a2e30", 0.0, 0.7)
COOLANT = mat("Kuehlmittelblau", "#2f6fb0", 0.2, 0.35)
SCREEN = mat("Display", "#0f1a12", 0.0, 0.3, "#5dff8a", 1.4)
AMBER = mat("Statuslampe", "#ffb040", 0.0, 0.3, "#ffa030", 3.0)
GOLD = mat("Gold", "#d9b45a", 0.95, 0.22)
GOLD_DEEP = mat("Gold dunkel", "#b8903a", 0.9, 0.3)
WALNUT = mat("Nussbaum", "#3f2921", 0.0, 0.5)
CORE = mat("Kernlicht", "#fff2c2", 0.0, 0.2, "#fff2c2", 6.0)
GLASS = mat("Glas", "#cfe3e6", 0.0, 0.05, alpha=0.3)
RED = mat("Signalrot", "#a3261e", 0.1, 0.5)


# ---------------------------------------------------------------- helpers
def link(obj, parent=None, coll=None):
    (coll or bpy.context.scene.collection).objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


def empty(name, at=Vector(), parent=None, coll=None):
    o = bpy.data.objects.new(name, None)
    o.empty_display_size = 0.2
    o.location = at
    return link(o, parent, coll)


def mesh_obj(name, bm, material, parent=None, coll=None, at=Vector(), smooth=False, bevel=0.0, segs=1):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    o.location = at
    link(o, parent, coll)
    if bevel > 0:
        m = o.modifiers.new("Kante", 'BEVEL')
        m.width = bevel
        m.segments = segs
        m.limit_method = 'ANGLE'
        m.angle_limit = math.radians(35)
        m.harden_normals = False
    return o


def box(name, size, at, material, parent=None, coll=None, rot=None, bevel=0.0):
    """size/at in BLENDER axes."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    o = mesh_obj(name, bm, material, parent, coll, at, bevel=bevel)
    if rot:
        o.rotation_euler = rot
    return o


def cyl(name, r, depth, at, material, parent=None, coll=None, axis='Z', seg=24, r2=None, bevel=0.0, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg,
                          radius1=r, radius2=r if r2 is None else r2, depth=depth)
    if axis == 'X':
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
    elif axis == 'Y':
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=Matrix.Rotation(math.pi / 2, 3, 'X'))
    o = mesh_obj(name, bm, material, parent, coll, at, smooth=smooth, bevel=bevel)
    if smooth:
        o.data.set_sharp_from_angle(angle=math.radians(40))
    return o


def sphere(name, radii, at, material, parent=None, coll=None, seg=20, rings=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(radii), verts=bm.verts)
    return mesh_obj(name, bm, material, parent, coll, at, smooth=True)


def torus(name, major, minor, at, material, parent=None, coll=None, axis='Z', seg=40, mseg=8, square=False):
    bm = bmesh.new()
    verts_rings = []
    for i in range(seg):
        a = i / seg * TAU
        ring = []
        for j in range(mseg if not square else 4):
            if square:
                b = (j / 4) * TAU + math.pi / 4
                rr = minor * math.sqrt(2)
            else:
                b = j / mseg * TAU
                rr = minor
            r = major + rr * math.cos(b)
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), rr * math.sin(b))))
        verts_rings.append(ring)
    n = len(verts_rings[0])
    for i in range(seg):
        r0, r1 = verts_rings[i], verts_rings[(i + 1) % seg]
        for j in range(n):
            bm.faces.new((r0[j], r1[j], r1[(j + 1) % n], r0[(j + 1) % n]))
    if axis == 'X':
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
    elif axis == 'Y':
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=Matrix.Rotation(math.pi / 2, 3, 'X'))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = mesh_obj(name, bm, material, parent, coll, at, smooth=not square)
    return o


def ring_profile(name, outer_pts, inner_pts, depth, material, parent=None, coll=None, at=Vector(), bevel=0.0):
    """Annulus between two closed 2D polylines (same vertex count) in the XZ plane,
    extruded along Blender Y (= Godot Z axis, the gear axle)."""
    bm = bmesh.new()
    n = len(outer_pts)
    def layer(y):
        o = [bm.verts.new((p[0], y, p[1])) for p in outer_pts]
        i = [bm.verts.new((p[0], y, p[1])) for p in inner_pts]
        return o, i
    fo, fi = layer(-depth / 2)
    bo, bi = layer(depth / 2)
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((fo[k], fo[k2], fi[k2], fi[k]))          # front
        bm.faces.new((bo[k], bi[k], bi[k2], bo[k2]))          # back
        bm.faces.new((fo[k], bo[k], bo[k2], fo[k2]))          # outer wall
        bm.faces.new((fi[k], fi[k2], bi[k2], bi[k]))          # inner wall
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, material, parent, coll, at, bevel=bevel)


def beam_between(name, a, b, w, d, material, parent=None, coll=None):
    """Box from Blender point a to b (local to parent)."""
    a, b = Vector(a), Vector(b)
    v = b - a
    o = box(name, (w, d, v.length), (a + b) / 2, material, parent, coll)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(v.normalized())
    return o


def rod_between(name, a, b, r, material, parent=None, coll=None, seg=10):
    a, b = Vector(a), Vector(b)
    v = b - a
    o = cyl(name, r, v.length, (a + b) / 2, material, parent, coll, seg=seg)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(v.normalized())
    return o


def new_coll(name):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c


# ================================================================ 1. CLOCKWORK
CLOCK = new_coll("Uhrwerk")


def gear(name, radius, coll, spokes=None):
    """A brass clock wheel in the Godot XY plane (axle = Godot Z = Blender -Y).
    Same footprint as central_tower.gd::_gear (teeth tip ~ radius*1.03)."""
    root = empty(name, Vector(), None, coll)
    teeth = max(13, int(radius * 24))
    tip, root_r = radius * 1.035, radius * 0.90
    rim_in = radius * 0.74
    outer, inner = [], []
    for t in range(teeth):
        a0 = t / teeth * TAU
        step = TAU / teeth
        # trapezoid tooth: root, flank up, tip, flank down
        for f, r in ((0.00, root_r), (0.18, tip), (0.42, tip), (0.60, root_r)):
            a = a0 + step * f
            outer.append((math.sin(a) * r, math.cos(a) * r))
            inner.append((math.sin(a) * rim_in, math.cos(a) * rim_in))
        # extra root point so the gullet is flat
        a = a0 + step * 0.80
        outer.append((math.sin(a) * root_r, math.cos(a) * root_r))
        inner.append((math.sin(a) * rim_in, math.cos(a) * rim_in))
    ring_profile(name + "_Kranz", outer, inner, 0.18, BRASS, root, coll, bevel=0.012)
    # thin raised lip on both faces of the rim
    for side in (-1, 1):
        t = torus(name + f"_Lippe{side}", (rim_in + root_r) / 2, 0.022, Vector((0, side * 0.095, 0)),
                  BRASS_OLD, root, coll, axis='Y', seg=48, mseg=6)
    # spokes (curved-ish: two segments with an elbow, like real clock wheels)
    n = spokes or (5 if radius > 0.8 else 4)
    hub_r = radius * 0.26
    for s in range(n):
        a = s / n * TAU + 0.2
        a_mid = a + 0.18
        p0 = Vector((math.sin(a) * hub_r * 0.9, 0, math.cos(a) * hub_r * 0.9))
        p1 = Vector((math.sin(a_mid) * (hub_r + rim_in) * 0.55, 0, math.cos(a_mid) * (hub_r + rim_in) * 0.55))
        p2 = Vector((math.sin(a + 0.08) * rim_in * 1.02, 0, math.cos(a + 0.08) * rim_in * 1.02))
        w = 0.07 + radius * 0.05
        beam_between(f"{name}_Speiche{s}a", p0, p1, w, 0.11, BRASS_OLD, root, coll)
        beam_between(f"{name}_Speiche{s}b", p1, p2, w * 0.9, 0.11, BRASS_OLD, root, coll)
    # hub, collet, axle, screws
    cyl(name + "_Nabe", hub_r, 0.24, Vector(), BRASS_DARK, root, coll, axis='Y', seg=24, bevel=0.01)
    cyl(name + "_Kragen", hub_r * 0.62, 0.34, Vector(), BRASS, root, coll, axis='Y', seg=20, bevel=0.008)
    cyl(name + "_Welle", 0.075, 0.62, Vector(), IRON, root, coll, axis='Y', seg=12)
    for s in range(3):
        a = s / 3 * TAU
        cyl(f"{name}_Schraube{s}", 0.03, 0.03, Vector((math.sin(a) * hub_r * 0.8, -0.135, math.cos(a) * hub_r * 0.8)),
            IRON, root, coll, axis='Y', seg=8)
    return root


for label, r in (("A", 1.31), ("B", 1.11), ("C", 0.91), ("D", 0.71)):
    gear("Zahnrad_" + label, r, CLOCK)

# Pendulum: pivot at the top, hangs down 6 m along Godot -Y (Blender -Z), swings in Godot XY.
pend = empty("Pendel", Vector(), None, CLOCK)
cyl("Pendel_Aufhaengung", 0.11, 0.26, Vector((0, 0, -0.05)), IRON, pend, CLOCK, axis='Y', seg=16, bevel=0.01)
box("Pendel_Feder", (0.12, 0.04, 0.30), Vector((0, 0, -0.30)), BRASS_DARK, pend, CLOCK)
box("Pendel_Joch", (0.38, 0.10, 0.10), Vector((0, 0, -0.50)), BRASS, pend, CLOCK, bevel=0.015)
# gridiron: alternating brass/iron rods
for i, x in enumerate((-0.14, -0.07, 0.0, 0.07, 0.14)):
    m = BRASS if i % 2 == 0 else IRON
    top, bot = -0.5, -5.45
    rod_between(f"Pendel_Stab{i}", (x, 0, top), (x, 0, bot), 0.018 if i != 2 else 0.024, m, pend, CLOCK)
for k, z in enumerate((-1.6, -2.9, -4.2)):
    box(f"Pendel_Steg{k}", (0.36, 0.07, 0.06), Vector((0, 0, z)), BRASS_DARK, pend, CLOCK, bevel=0.01)
box("Pendel_Joch_unten", (0.38, 0.10, 0.10), Vector((0, 0, -5.45)), BRASS, pend, CLOCK, bevel=0.015)
# lens bob (Godot ellipsoid 0.40/0.40/0.27 at y -5.96)
bob = sphere("Pendel_Linse", (0.40, 0.17, 0.40), Vector((0, 0, -5.96)), BRASS, pend, CLOCK, seg=32, rings=14)
torus("Pendel_Linse_Rand", 0.385, 0.035, Vector((0, 0, -5.96)), BRASS_DARK, pend, CLOCK, axis='Y', seg=48, mseg=8)
for side in (-1, 1):
    # engraved sunburst + crane medallion on both faces
    cyl(f"Pendel_Medaillon{side}", 0.15, 0.02, Vector((0, side * 0.165, -5.96)), BRASS_DARK, pend, CLOCK,
        axis='Y', seg=24)
    for s in range(12):
        a = s / 12 * TAU
        beam_between(f"Pendel_Strahl{side}_{s}",
                     (math.sin(a) * 0.17, side * 0.150, -5.96 + math.cos(a) * 0.17),
                     (math.sin(a) * 0.31, side * 0.118, -5.96 + math.cos(a) * 0.31), 0.025, 0.012, BRASS_OLD, pend,
                     CLOCK)
cyl("Pendel_Mutter", 0.05, 0.12, Vector((0, 0, -6.42)), IRON, pend, CLOCK, seg=6)


# ================================================================ 2. VAULT DOOR
VAULT = new_coll("Tresortuer")
door = empty("Tresortuer", Vector(), None, VAULT)
# Godot: axis = X, front = -X, radius 1.82, depth 0.9 centered.
cyl("Tuer_Koerper", 1.82, 0.90, Vector(), STEEL, door, VAULT, axis='X', seg=64, bevel=0.02)
# front stepped face
cyl("Tuer_Stufe1", 1.70, 0.08, Vector((-0.48, 0, 0)), STEEL_DARK, door, VAULT, axis='X', seg=64, bevel=0.012)
torus("Tuer_Messingring", 1.70, 0.07, Vector((-0.50, 0, 0)), BRASS, door, VAULT, axis='X', seg=72, mseg=10)
cyl("Tuer_Stufe2", 1.40, 0.06, Vector((-0.55, 0, 0)), STEEL, door, VAULT, axis='X', seg=64, bevel=0.01)
for k, r in enumerate((1.30, 1.05)):
    torus(f"Tuer_Rille{k}", r, 0.018, Vector((-0.585, 0, 0)), STEEL_DARK, door, VAULT, axis='X', seg=64, mseg=6)
cyl("Tuer_Mittelplatte", 0.80, 0.05, Vector((-0.60, 0, 0)), STEEL_DARK, door, VAULT, axis='X', seg=48, bevel=0.01)
# 24 rivets on the brass ring, 12 locking lugs on the face
for i in range(24):
    a = i / 24 * TAU
    sphere(f"Tuer_Niete{i}", (0.035, 0.035, 0.035), Vector((-0.57, math.sin(a) * 1.56, math.cos(a) * 1.56)),
           BRASS_OLD, door, VAULT, seg=8, rings=5)
for i in range(12):
    a = i / 12 * TAU + TAU / 24
    lug = box(f"Tuer_Riegelklaue{i}", (0.10, 0.17, 0.22), Vector((-0.54, math.sin(a) * 1.62, math.cos(a) * 1.62)),
              BRASS, door, VAULT, bevel=0.012)
    lug.rotation_euler = (a * -1, 0, 0)
    # rear bolts (visible when the door is open)
    cyl(f"Tuer_Bolzen{i}", 0.087, 0.30, Vector((0.36, math.sin(a) * 1.74, math.cos(a) * 1.74)), BRASS_OLD, door,
        VAULT, axis='X', seg=12)
# time-lock dial (connected to the tower)
cyl("Zeitschloss_Lünette", 0.43, 0.09, Vector((-0.64, 0, 0)), BRASS, door, VAULT, axis='X', seg=48, bevel=0.01)
cyl("Zeitschloss_Blatt", 0.36, 0.03, Vector((-0.69, 0, 0)), DIAL, door, VAULT, axis='X', seg=48)
for i in range(12):
    a = i / 12 * TAU
    l = 0.07 if i % 3 == 0 else 0.04
    beam_between(f"Zeitschloss_Strich{i}", (-0.71, math.sin(a) * (0.33 - l), math.cos(a) * (0.33 - l)),
                 (-0.71, math.sin(a) * 0.33, math.cos(a) * 0.33), 0.012, 0.022, INK, door, VAULT)
beam_between("Zeitschloss_Zeiger_h", (-0.72, 0, 0), (-0.72, 0.12, 0.14), 0.01, 0.03, INK, door, VAULT)
beam_between("Zeitschloss_Zeiger_m", (-0.725, 0, 0), (-0.725, -0.02, 0.27), 0.01, 0.02, INK, door, VAULT)
cyl("Zeitschloss_Achse", 0.03, 0.05, Vector((-0.73, 0, 0)), BRASS, door, VAULT, axis='X', seg=12)
# handwheel in front of the dial (6 spokes with knobs, like the code version)
torus("Handrad_Ring", 0.48, 0.055, Vector((-0.78, 0, 0)), IRON, door, VAULT, axis='X', seg=48, mseg=10)
for i in range(6):
    a = i / 6 * TAU
    rod_between(f"Handrad_Speiche{i}", (-0.70, math.sin(a) * 0.40, math.cos(a) * 0.40),
                (-0.78, math.sin(a) * 0.48, math.cos(a) * 0.48), 0.036, IRON, door, VAULT)
    rod_between(f"Handrad_Arm{i}", (-0.62, math.sin(a) * 0.36, math.cos(a) * 0.36),
                (-0.70, math.sin(a) * 0.40, math.cos(a) * 0.40), 0.028, IRON, door, VAULT)
    sphere(f"Handrad_Knauf{i}", (0.055, 0.055, 0.055), Vector((-0.80, math.sin(a) * 0.55, math.cos(a) * 0.55)),
           BRASS, door, VAULT, seg=12, rings=8)
    rod_between(f"Handrad_Griff{i}", (-0.78, math.sin(a) * 0.48, math.cos(a) * 0.48),
                (-0.80, math.sin(a) * 0.55, math.cos(a) * 0.55), 0.022, IRON, door, VAULT)
# Hourglass emblem above the dial (the Zentralamt's sand-clock motif)
glass_pts = [(-0.16, 0.86), (0.16, 0.86), (0.16, 0.90), (0.03, 1.04), (0.16, 1.18), (0.16, 1.22), (-0.16, 1.22),
             (-0.16, 1.18), (-0.03, 1.04), (-0.16, 0.90)]
bm = bmesh.new()
f = [bm.verts.new((-0.585, -p[0], p[1])) for p in glass_pts]
face = bm.faces.new(f)
ext = bmesh.ops.extrude_face_region(bm, geom=[face])
bmesh.ops.translate(bm, vec=(-0.07, 0, 0), verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
mesh_obj("Tuer_Sanduhr", bm, BRASS, door, VAULT, bevel=0.006)
for z in (0.84, 1.24):
    box(f"Tuer_Sanduhr_Platte{z}", (0.06, 0.42, 0.04), Vector((-0.635, 0, z)), BRASS_OLD, door, VAULT, bevel=0.008)
# Nameplate under the dial
box("Tuer_Schild", (0.03, 0.70, 0.16), Vector((-0.60, 0, -1.05)), BRASS_OLD, door, VAULT, bevel=0.01)
for s in (-1, 1):
    sphere(f"Tuer_Schild_Niete{s}", (0.02, 0.02, 0.02), Vector((-0.62, s * 0.31, -1.05)), IRON, door, VAULT, seg=6,
           rings=4)


# ================================================================ 3. MAULWURF (drill)
DRILL = new_coll("Maulwurf")
drill = empty("Maulwurf", Vector(), None, DRILL)
# --- Frame (pivot at origin)
frame = empty("Frame", Vector(), drill, DRILL)
for z in (-0.46, 0.46):
    # skids
    box(f"Kufe{z}", (1.42, 0.12, 0.10), gd(-0.45, 0.10, z), STEEL_DARK, frame, DRILL, bevel=0.015)
    for x in (-1.08, 0.18):
        box(f"Fuss{z}{x}", (0.18, 0.18, 0.04), gd(x, 0.02, z), RUBBER, frame, DRILL, bevel=0.01)
    # A-frame: rear diagonal + upright
    beam_between(f"Strebe{z}", gd(-1.07, 0.16, z), gd(-0.33, 1.42, z), 0.085, 0.085, YELLOW, frame, DRILL)
    beam_between(f"Pfosten{z}", gd(-0.33, 0.16, z), gd(-0.33, 1.55, z), 0.10, 0.10, YELLOW, frame, DRILL)
    beam_between(f"Stuetze{z}", gd(0.20, 0.16, z), gd(-0.33, 0.95, z), 0.07, 0.07, YELLOW, frame, DRILL)
    # hazard stripes on the uprights
    for k in range(4):
        y = 0.35 + k * 0.26
        box(f"Streifen{z}_{k}", (0.104, 0.104, 0.07), gd(-0.33, y, z), BLACK, frame, DRILL)
for y in (0.19, 1.29, 1.54):
    box(f"Quertraeger{y}", (0.12, 1.02, 0.09), gd(-0.34, y, 0), STEEL, frame, DRILL, bevel=0.01)
# chain tensioners hooking toward the door (+X)
for z in (-0.38, 0.38):
    for k in range(6):
        torus(f"Kette{z}_{k}", 0.035, 0.011, gd(0.25 + k * 0.085, 0.24, z), IRON, frame, DRILL,
              axis='Y' if k % 2 else 'Z', seg=10, mseg=5)
    box(f"Spanner{z}", (0.16, 0.06, 0.06), gd(0.80, 0.24, z), STEEL, frame, DRILL)
# --- Motor (pivot at Godot (-0.37, 1.11, 0)); body 0.62 x 0.41 x 0.63
motor = empty("Motor", gd(-0.37, 1.11, 0), drill, DRILL)
box("Motor_Gehaeuse", (0.64, 0.64, 0.42), Vector((0, 0, 0)), YELLOW, motor, DRILL, bevel=0.035)
box("Motor_Deckel", (0.56, 0.56, 0.06), Vector((0, 0, 0.23)), STEEL_DARK, motor, DRILL, bevel=0.015)
# warning chevrons on both sides
for side in (-1, 1):
    for k in range(5):
        st = box(f"Motor_Warnstreifen{side}_{k}", (0.05, 0.012, 0.30), Vector((-0.24 + k * 0.12, side * 0.322, -0.02)),
                 BLACK, motor, DRILL)
        st.rotation_euler = (0, math.radians(45), 0)
    # cooling fins
    for k in range(7):
        box(f"Motor_Rippe{side}_{k}", (0.035, 0.04, 0.30), Vector((-0.27 + k * 0.09, side * 0.34, 0.01)), STEEL,
            motor, DRILL)
# rivets along the top edge
for k in range(8):
    for side in (-1, 1):
        sphere(f"Motor_Niete{side}_{k}", (0.014,) * 3, Vector((-0.28 + k * 0.08, side * 0.31, 0.20)), STEEL_DARK,
               motor, DRILL, seg=6, rings=4)
# rear fan in a grille (spins in Godot)
fan = empty("Fan", Vector((-0.34, 0, 0)), motor, DRILL)
for k in range(5):
    a = k / 5 * TAU
    bl = box(f"Luefter_Blatt{k}", (0.02, 0.07, 0.15), Vector((0, math.cos(a) * 0.08, math.sin(a) * 0.08)), STEEL_DARK,
             fan, DRILL)
    bl.rotation_euler = (a, math.radians(25), 0)
cyl("Luefter_Nabe", 0.035, 0.05, Vector(), IRON, fan, DRILL, axis='X', seg=10)
torus("Luefter_Gitter_aussen", 0.18, 0.012, Vector((-0.355, 0, 0)), IRON, motor, DRILL, axis='X', seg=28, mseg=5)
torus("Luefter_Gitter_innen", 0.10, 0.01, Vector((-0.355, 0, 0)), IRON, motor, DRILL, axis='X', seg=20, mseg=5)
for k in range(4):
    a = k / 4 * TAU
    rod_between(f"Luefter_Steg{k}", (-0.355, 0, 0), (-0.355, math.cos(a) * 0.18, math.sin(a) * 0.18), 0.008, IRON,
                motor, DRILL, seg=6)
# display + gauge on top-left side (Godot +Z = Blender -Y faces the player)
box("Display_Rahmen", (0.20, 0.03, 0.13), Vector((-0.10, -0.33, 0.10)), STEEL_DARK, motor, DRILL, bevel=0.008)
box("Display", (0.16, 0.012, 0.09), Vector((-0.10, -0.347, 0.10)), SCREEN, motor, DRILL)
cyl("Manometer", 0.06, 0.035, Vector((0.12, -0.335, 0.10)), BRASS, motor, DRILL, axis='Y', seg=20)
cyl("Manometer_Blatt", 0.05, 0.01, Vector((0.12, -0.355, 0.10)), DIAL, motor, DRILL, axis='Y', seg=20)
beam_between("Manometer_Nadel", (0.12, -0.362, 0.10), (0.15, -0.362, 0.135), 0.006, 0.004, RED, motor, DRILL)
# status lamp (code toggles node "Lamp")
lamp = sphere("Lamp", (0.055, 0.055, 0.045), Vector((-0.24, -0.17, 0.28)), AMBER, motor, DRILL, seg=12, rings=8)
cyl("Lampenfassung", 0.06, 0.04, Vector((-0.24, -0.17, 0.245)), STEEL_DARK, motor, DRILL, seg=12)
# mole mascot plate
box("Plakette", (0.12, 0.012, 0.10), Vector((0.12, -0.33, -0.08)), BRASS_OLD, motor, DRILL, bevel=0.004)
sphere("Plakette_Maulwurf", (0.03, 0.01, 0.025), Vector((0.12, -0.338, -0.09)), BLACK, motor, DRILL, seg=10, rings=6)
sphere("Plakette_Helm", (0.022, 0.008, 0.014), Vector((0.12, -0.338, -0.065)), YELLOW, motor, DRILL, seg=10, rings=6)
# gearbox nose toward the bit
cyl("Getriebe", 0.17, 0.16, Vector((0.36, 0, -0.02)), STEEL, motor, DRILL, axis='X', seg=20, bevel=0.01)
cyl("Getriebe_Flansch", 0.20, 0.04, Vector((0.43, 0, -0.02)), STEEL_DARK, motor, DRILL, axis='X', seg=20)
# --- Bit (pivot Godot (0.45,-0.02,0) relative to motor; rotates about X)
bit = empty("Bit", Vector((0.45, 0, -0.02)), motor, DRILL)
cyl("Bit_Schaft", 0.10, 0.40, Vector((0.20, 0, 0)), STEEL, bit, DRILL, axis='X', seg=16)
cyl("Bit_Krone", 0.125, 0.16, Vector((0.46, 0, 0)), STEEL_DARK, bit, DRILL, axis='X', seg=20, bevel=0.008)
for k in range(8):
    a = k / 8 * TAU
    seg_ = box(f"Bit_Diamant{k}", (0.07, 0.05, 0.04), Vector((0.55, math.cos(a) * 0.11, math.sin(a) * 0.11)), DIAL,
               bit, DRILL)
    seg_.rotation_euler = (a, 0, 0)
# spiral flute on the shaft so the rotation reads
for k in range(10):
    a = k * 0.9
    fl = box(f"Bit_Wendel{k}", (0.035, 0.03, 0.05), Vector((0.04 + k * 0.035, math.cos(a) * 0.10, math.sin(a) * 0.10)),
             YELLOW, bit, DRILL)
    fl.rotation_euler = (a, 0, 0)
# --- Cooling tank (pivot Godot (-0.89,0.39,0.36))
cool = empty("Cooling", gd(-0.89, 0.39, 0.36), drill, DRILL)
cyl("Tank", 0.21, 0.48, Vector(), COOLANT, cool, DRILL, seg=24, bevel=0.02)
for z in (-0.17, 0.17):
    torus(f"Tank_Band{z}", 0.212, 0.012, Vector((0, 0, z)), STEEL, cool, DRILL, seg=28, mseg=5)
cyl("Tank_Deckel", 0.12, 0.06, Vector((0, 0, 0.27)), STEEL_DARK, cool, DRILL, seg=16)
cyl("Tank_Stutzen", 0.04, 0.08, Vector((0.10, 0, 0.30)), BRASS, cool, DRILL, seg=10)
box("Tank_Etikett", (0.18, 0.01, 0.12), Vector((0, -0.21, 0.02)), DIAL, cool, DRILL)
# hose: a few segments arcing to the motor
pts = [Vector((0.10, 0, 0.32)), Vector((0.22, 0.05, 0.52)), Vector((0.36, 0.14, 0.66)), Vector((0.46, 0.22, 0.72))]
for k in range(len(pts) - 1):
    rod_between(f"Schlauch{k}", pts[k], pts[k + 1], 0.032, RUBBER, cool, DRILL, seg=10)


# ================================================================ 4. GOLDEN WORK
WORK = new_coll("Goldenes Werk")
work = empty("GoldenesWerk", Vector(), None, WORK)
# plinth 0.46 x 0.31 like the code version
box("Sockel", (0.46, 0.31, 0.05), gd(0, 0.025, 0), WALNUT, work, WORK, bevel=0.008)
box("Sockel_Leiste", (0.43, 0.28, 0.03), gd(0, 0.064, 0), GOLD_DEEP, work, WORK, bevel=0.006)
for x in (-0.19, 0.19):
    for z in (-0.12, 0.12):
        sphere(f"Sockel_Fuss{x}{z}", (0.025, 0.025, 0.02), gd(x, 0.008, z), GOLD_DEEP, work, WORK, seg=10, rings=6)
# stand: three curved legs to a cup
for k in range(3):
    a = k / 3 * TAU
    p0 = gd(math.sin(a) * 0.11, 0.08, math.cos(a) * 0.11)
    p1 = gd(math.sin(a) * 0.05, 0.14, math.cos(a) * 0.05)
    rod_between(f"Bein{k}a", p0, p1, 0.014, GOLD, work, WORK)
    rod_between(f"Bein{k}b", p1, gd(0, 0.17, 0), 0.012, GOLD, work, WORK)
cyl("Kelch", 0.03, 0.04, gd(0, 0.18, 0), GOLD_DEEP, work, WORK, seg=16, r2=0.05)
CENTER = gd(0, 0.33, 0)
# fixed meridian ring (stand) + horizon ring
torus("Meridian", 0.17, 0.009, CENTER, GOLD_DEEP, work, WORK, axis='Y', seg=40, mseg=6, square=True)
# the three rotating rings (Godot spins them on X / Y / Z)
r1 = empty("Ring_Aussen", CENTER, work, WORK)
torus("Ring_Aussen_Mesh", 0.150, 0.010, Vector(), GOLD, r1, WORK, axis='Z', seg=44, mseg=6, square=True)
for k in range(12):
    a = k / 12 * TAU
    box(f"Ring_Aussen_Zahn{k}", (0.012, 0.012, 0.012), Vector((math.cos(a) * 0.162, math.sin(a) * 0.162, 0)),
        GOLD_DEEP, r1, WORK)
r2 = empty("Ring_Mitte", CENTER, work, WORK)
torus("Ring_Mitte_Mesh", 0.122, 0.009, Vector(), GOLD, r2, WORK, axis='X', seg=40, mseg=6, square=True)
r3 = empty("Ring_Innen", CENTER, work, WORK)
torus("Ring_Innen_Mesh", 0.095, 0.008, Vector(), GOLD, r3, WORK, axis='Y', seg=36, mseg=6, square=True)
# ecliptic band with tiny glyph studs on the inner ring
for k in range(8):
    a = k / 8 * TAU
    sphere(f"Ring_Innen_Stern{k}", (0.008,) * 3, Vector((math.cos(a) * 0.095, 0, math.sin(a) * 0.095)), CORE, r3, WORK,
           seg=6, rings=4)
# core: glowing sphere inside a tiny glass shell, with a micro dial
sphere("Kern", (0.045, 0.045, 0.045), CENTER, CORE, work, WORK, seg=20, rings=12)
sphere("Kern_Glas", (0.06, 0.06, 0.06), CENTER, GLASS, work, WORK, seg=20, rings=12)
cyl("Kern_Achse", 0.004, 0.36, CENTER, GOLD_DEEP, work, WORK, seg=8)
sphere("Krone", (0.018, 0.018, 0.018), CENTER + Vector((0, 0, 0.19)), GOLD, work, WORK, seg=10, rings=6)


# ================================================================ export
def export(collection, filename):
    bpy.ops.object.select_all(action='DESELECT')
    for o in collection.all_objects:
        o.select_set(True)
    path = f"{GLB_DIR}/{filename}.glb"
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format='GLB', export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_extras=False,
                              export_animations=False)
    tris = 0
    dg = bpy.context.evaluated_depsgraph_get()
    for o in collection.all_objects:
        if o.type == 'MESH':
            me = o.evaluated_get(dg).to_mesh()
            me.calc_loop_triangles()
            tris += len(me.loop_triangles)
            o.evaluated_get(dg).to_mesh_clear()
    print(f"EXPORT {path} objects={len(collection.all_objects)} tris={tris}")


import os
os.makedirs(GLB_DIR, exist_ok=True)
# keep an editable source (every piece separate) ...
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
print("SAVED", BLEND)

# ... then merge the static pieces under each pivot so Godot gets few draw calls.
KEEP_SEPARATE = {"Lamp"}


def merge_children(root):
    meshes = [c for c in root.children if c.type == 'MESH' and c.name not in KEEP_SEPARATE]
    for c in root.children:
        if c.type == 'EMPTY' or c.name in KEEP_SEPARATE:
            merge_children(c)
    if not meshes:
        return
    # apply modifiers, then join into one multi-material mesh named <pivot>_Mesh
    for m in meshes:
        with bpy.context.temp_override(active_object=m, object=m, selected_objects=[m], selected_editable_objects=[m]):
            for mod in list(m.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
    target = meshes[0]
    with bpy.context.temp_override(active_object=target, object=target, selected_objects=meshes,
                                   selected_editable_objects=meshes):
        bpy.ops.object.join()
    target.name = root.name + "_Mesh"
    target.data.name = root.name + "_Mesh"


for coll in (CLOCK, VAULT, DRILL, WORK):
    roots = [o for o in coll.all_objects if o.parent is None]
    for o in roots:
        merge_children(o)

export(CLOCK, "heist_clockwork")
export(VAULT, "heist_vault_door")
export(DRILL, "heist_drill")
export(WORK, "heist_golden_work")
