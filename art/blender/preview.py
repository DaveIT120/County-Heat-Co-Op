"""Render a quick Cycles turntable still of each hero-prop collection."""
import bpy, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
blend, out = argv[0], argv[1]
bpy.ops.wm.open_mainfile(filepath=blend)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 640, 480
scene.render.film_transparent = False
world = bpy.data.worlds.new("W") if not scene.world else scene.world
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.09, 0.085, 0.08, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
scene.collection.objects.link(sun)
fill = bpy.data.objects.new("Fill", bpy.data.lights.new("Fill", 'AREA'))
fill.data.energy = 300
fill.data.size = 6
scene.collection.objects.link(fill)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
scene.camera = cam

views = {
    # collection: (camera dir from center, distance factor, lens)
    "Uhrwerk": (Vector((1.0, -1.6, 0.25)), 1.0, 40),
    "Tresortuer": (Vector((-1.6, -1.0, 0.35)), 1.05, 45),
    "Maulwurf": (Vector((0.9, -1.4, 0.7)), 1.0, 45),
    "Goldenes Werk": (Vector((0.8, -1.5, 0.6)), 1.0, 55),
}
colls = {c.name: c for c in bpy.data.collections}
# spread the gears + pendulum out so we can see them all
gx = 0.0
for name, x in (("Zahnrad_A", -3.2), ("Zahnrad_B", -0.8), ("Zahnrad_C", 1.3), ("Zahnrad_D", 3.0), ("Pendel", 5.0)):
    o = bpy.data.objects[name]
    o.location = Vector((x, 0, 3.2 if name == "Pendel" else 0))
for cname, (direction, k, lens) in views.items():
    for c in colls.values():
        c.hide_render = c.name != cname
    objs = [o for o in colls[cname].all_objects if o.type == 'MESH']
    dg = bpy.context.evaluated_depsgraph_get()
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    center, size = (lo + hi) / 2, (hi - lo).length
    cam.data.lens = lens
    d = direction.normalized()
    cam.location = center + d * size * k * (50 / lens) * 1.05
    cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
    fill.location = center + Vector((-d.x, d.y, 1.2)) * size
    fill.rotation_euler = (center - fill.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = f"{out}/prev_{cname.replace(' ', '_')}.png"
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)
