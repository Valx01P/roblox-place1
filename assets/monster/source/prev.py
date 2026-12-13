import bpy, sys, os, math
from mathutils import Vector
argv = sys.argv[sys.argv.index('--') + 1:]
src, out = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
if src.endswith('.glb'): bpy.ops.import_scene.gltf(filepath=src)
else: bpy.ops.wm.obj_import(filepath=src)
objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
c = (mn + mx) / 2; h = max(mx - mn)
print('bounds', tuple(round(v, 3) for v in mn), tuple(round(v, 3) for v in mx))
scn = bpy.context.scene; scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 16
scn.render.resolution_x = 480; scn.render.resolution_y = 640
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = h * 1.08
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); scn.collection.objects.link(sun); sun.data.energy = 3
sun.rotation_euler = (math.radians(55), 0, math.radians(25))
w = bpy.data.worlds.new('w'); scn.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[1].default_value = 0.5
for name, ang in (('front', 0), ('side', 90), ('back', 180)):
    a = math.radians(ang)
    cam.location = (c.x + math.sin(a) * 10, c.y - math.cos(a) * 10, c.z)
    cam.rotation_euler = (math.radians(90), 0, a)
    scn.render.filepath = os.path.join(out, f'{name}.png'); bpy.ops.render.render(write_still=True)
