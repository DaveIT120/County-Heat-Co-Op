"""Shared Blender helpers for the County Heat Co-Op asset scripts (coordinates: gd() = Godot -> Blender)."""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

TAU = math.tau


def gd(x, y, z):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return Vector((x, -z, y))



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
    bpy.context.scene.collection.children.link(c)
    return c




def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    MATS.clear()


def lathe(name, profile, at, material, parent=None, coll=None, seg=12, smooth=True, cap=True):
    """Revolve [(radius, height), ...] (bottom to top) around Blender Z. Radius 0 = point on the axis."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append(bm.verts.new((0, 0, z)))
        else:
            rings.append([bm.verts.new((r * math.cos(i / seg * TAU), r * math.sin(i / seg * TAU), z)) for i in range(seg)])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(seg):
            j = (i + 1) % seg
            if isinstance(a, list) and isinstance(b, list):
                bm.faces.new((a[i], a[j], b[j], b[i]))
            elif isinstance(a, list):
                bm.faces.new((a[i], a[j], b))
            elif isinstance(b, list):
                bm.faces.new((a, b[j], b[i]))
    if cap:
        for ring in (rings[0], rings[-1]):
            if isinstance(ring, list):
                bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = mesh_obj(name, bm, material, parent, coll, at, smooth=smooth)
    if smooth:
        o.data.set_sharp_from_angle(angle=math.radians(50))
    return o


def prism(name, pts, depth, at, material, parent=None, coll=None, axis='Y', bevel=0.0):
    """Extrude a closed 2D polygon (u, v) by depth. axis='Y': polygon in XZ plane, depth along Y."""
    bm = bmesh.new()
    if axis == 'Y':
        f = [bm.verts.new((u, -depth / 2, v)) for u, v in pts]
        vec = (0, depth, 0)
    elif axis == 'X':
        f = [bm.verts.new((-depth / 2, u, v)) for u, v in pts]
        vec = (depth, 0, 0)
    else:
        f = [bm.verts.new((u, v, -depth / 2)) for u, v in pts]
        vec = (0, 0, depth)
    face = bm.faces.new(f)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    bmesh.ops.translate(bm, vec=vec, verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, material, parent, coll, at, bevel=bevel)


KEEP_SEPARATE = set()


def merge_children(root):
    meshes = [c for c in root.children if c.type == 'MESH' and c.name not in KEEP_SEPARATE]
    for c in list(root.children):
        if c.type == 'EMPTY' or c.name in KEEP_SEPARATE:
            merge_children(c)
    if not meshes:
        return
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


def export_collection(collection, path):
    roots = [o for o in collection.all_objects if o.parent is None]
    for o in roots:
        merge_children(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in collection.all_objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format='GLB', export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_extras=False,
                              export_animations=False)
    dg = bpy.context.evaluated_depsgraph_get()
    tris = 0
    for o in collection.all_objects:
        if o.type == 'MESH':
            me = o.evaluated_get(dg).to_mesh()
            me.calc_loop_triangles()
            tris += len(me.loop_triangles)
            o.evaluated_get(dg).to_mesh_clear()
    print(f"EXPORT {path} roots={len(roots)} tris={tris}")


def report(collection):
    """Per-root triangle counts (before merge)."""
    dg = bpy.context.evaluated_depsgraph_get()
    for root in [o for o in collection.all_objects if o.parent is None]:
        tris = 0
        for o in [root] + list(root.children_recursive):
            if o.type == 'MESH':
                me = o.evaluated_get(dg).to_mesh()
                me.calc_loop_triangles()
                tris += len(me.loop_triangles)
                o.evaluated_get(dg).to_mesh_clear()
        print(f"  {root.name}: {tris} tris")
