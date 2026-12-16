"""Lay out every root object of a .blend in a grid and render one Cycles overview."""
import bpy, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
blend, out = argv[0], argv[1]
skip = set(argv[2].split(",")) if len(argv) > 2 and argv[2] else set()
bpy.ops.wm.open_mainfile(filepath=blend)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 20
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 1400, 900
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.11, 0.10, 0.095, 1)


def bounds(o):
    pts = [c.matrix_world @ Vector(b) for c in [o] + list(o.children_recursive) if c.type == 'MESH' for b in c.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


for o in list(scene.objects):
    if o.parent is None and o.name in skip:
        for c in [o] + list(o.children_recursive):
            c.hide_render = True
            c.location.z -= 1000 if c is o else 0
roots = [o for o in scene.objects if o.parent is None and o.type in ('EMPTY', 'MESH') and o.name not in skip]
roots.sort(key=lambda o: -(bounds(o)[1] - bounds(o)[0]).z)
# shelf-like packing in rows along X
x, row_y, row_depth, maxw = 0.0, 0.0, 0.0, 14.0
for o in roots:
    lo, hi = bounds(o)
    w, d = hi.x - lo.x, hi.y - lo.y
    if x + w > maxw:
        x, row_y, row_depth = 0.0, row_y + row_depth + 0.6, 0.0
    o.location += Vector((x - lo.x, row_y - lo.y, -lo.z))
    x += w + 0.5
    row_depth = max(row_depth, d)
bpy.context.view_layer.update()
pts = []
for o in roots:
    lo, hi = bounds(o)
    pts += [lo, hi]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), 0))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
center = (lo + hi) / 2
size = (hi - lo).length
bpy.ops.mesh.primitive_plane_add(size=60, location=(center.x, center.y, 0))
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
sun.data.energy = 3.2
sun.rotation_euler = (math.radians(48), math.radians(8), math.radians(-30))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = 'ORTHO'
cam.data.ortho_scale = max(hi.x - lo.x, (hi.y - lo.y) * 1.6) * 1.08
cam.location = center + Vector((0.0, -30.0, 22.0))
cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
cam.data.clip_end = 200
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("RENDERED", out)
