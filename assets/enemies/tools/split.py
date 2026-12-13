# blender -b -P split.py -- <in.glb> <out.glb> <bat|rat>
# Cuts a generated creature into rigid pieces the game can swing about a hinge:
#   bat: Body + WingL + WingR (the wings start where the thick body thins into membrane)
#   rat: Body + Tail1 + Tail2 (the tail starts where the body's height drops away); the rat is
#        also turned to face -Y like every other model (Hunyuan lays a side view along X).
# Object names become the MeshPart names in Roblox. Previews: <out dir>/split_front.png, _top.png.
import bpy, bmesh, sys, os, math
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:]
src, dst, mode = argv[0], argv[1], argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
for o in list(bpy.context.scene.objects):
    if o is not obj and o.type != 'MESH':
        bpy.data.objects.remove(o)
obj.parent = None
bpy.ops.object.select_all(action='DESELECT')
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

if mode == 'rat':
    # Head at +X (the image's right) -> head at -Y (front).
    # (RAT_TURN: degrees about Z when a generation comes out turned some other way)
    obj.rotation_mode = 'XYZ'  # (the glTF importer leaves quaternion mode, which ignores rotation_euler)
    obj.rotation_euler = (0, 0, math.radians(float(os.environ.get('RAT_TURN', '-90'))))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Re-centre: x/y centred, feet on z = 0.
vs = [obj.matrix_world @ v.co for v in obj.data.vertices]
mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
obj.location = (-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
vs = [v.co.copy() for v in obj.data.vertices]
mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
print('bounds', tuple(round(c, 3) for c in mn), tuple(round(c, 3) for c in mx))

def slices(axis, other, n=60):
    """Extent along `other` of the vertices in each of n slices along `axis`."""
    lo, hi = mn[axis], mx[axis]
    w = (hi - lo) / n
    ext = []
    for i in range(n):
        a, b = lo + i * w, lo + (i + 1) * w
        sel = [v[other] for v in vs if a <= v[axis] < b]
        ext.append((a + w / 2, (max(sel) - min(sel)) if len(sel) > 3 else 0.0))
    return ext

parts = {}  # name -> predicate on a face centre
if mode == 'bat':
    # Depth (Y) per X slice: thick through the body, thin across the membranes.
    ext = slices(0, 1)
    centre = max(e for c, e in ext if abs(c) < (mx.x - mn.x) * 0.06) or 1e-6
    def root(sign):
        best = None
        for c, e in sorted(ext, key=lambda ce: abs(ce[0])):
            if c * sign > 0 and e < centre * 0.42:
                best = abs(c)
                break
        span = (mx.x - mn.x) / 2
        if best is None or best > span * 0.32:
            best = span * 0.13
        return max(best, span * 0.08)
    rl, rr = root(1), root(-1)
    print('wing roots', round(rl, 3), round(rr, 3), 'half span', round((mx.x - mn.x) / 2, 3))
    parts = {'WingL': lambda p: p.x > rl, 'WingR': lambda p: p.x < -rr}
elif mode == 'rat':
    # Height (Z) per Y slice from the tail tip (+Y) forward: the tail is thin, the body isn't.
    ext = slices(1, 2)
    H = mx.z - mn.z
    root_y = None
    for c, e in sorted(ext, key=lambda ce: -ce[0]):
        if e > H * 0.38:
            root_y = c
            break
    L = mx.y - mn.y
    if root_y is None or root_y < mn.y + L * 0.35:
        root_y = mx.y - L * 0.36
    root_y += L * 0.02  # (a hair behind the rump so the cut stays in the tail)
    mid_y = root_y + (mx.y - root_y) * 0.45
    print('tail root', round(root_y, 3), 'mid', round(mid_y, 3), 'length', round(L, 3))
    parts = {'Tail1': lambda p: root_y < p.y <= mid_y, 'Tail2': lambda p: p.y > mid_y}
else:
    raise SystemExit('mode must be bat or rat')

# Separate each part's faces into its own object; what's left is the Body.
base_name = obj.name
obj.name = 'Body'
obj.data.name = 'Body'
made = ['Body']
for name, pred in parts.items():
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    bm = bmesh.from_edit_mesh(obj.data)
    for f in bm.faces:
        f.select = pred(f.calc_center_median())
    n = sum(1 for f in bm.faces if f.select)
    bmesh.update_edit_mesh(obj.data)
    if n == 0:
        bpy.ops.object.mode_set(mode='OBJECT')
        print('no faces for', name)
        continue
    bpy.ops.mesh.separate(type='SELECTED')
    bpy.ops.object.mode_set(mode='OBJECT')
    new = [o for o in bpy.context.selected_objects if o is not obj][0]
    new.name = name
    new.data.name = name
    made.append(name)
    print(name, n, 'faces')
print('body faces', len(obj.data.polygons))

bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        o.select_set(True)
bpy.ops.export_scene.gltf(filepath=dst, use_selection=True, export_format='GLB', export_image_format='AUTO',
                          export_yup=True, export_apply=True)
print('exported', dst, made)

# Previews: each piece tinted so the cuts are visible.
scn = bpy.context.scene
scn.render.engine = 'BLENDER_EEVEE_NEXT' if hasattr(bpy.types, 'EEVEE_NEXT') or bpy.app.version >= (4, 2, 0) else 'BLENDER_EEVEE'
try:
    scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 16
except Exception:
    pass
tints = {'Body': (0.8, 0.8, 0.8, 1), 'WingL': (0.9, 0.3, 0.3, 1), 'WingR': (0.3, 0.4, 0.9, 1),
         'Tail1': (0.9, 0.3, 0.3, 1), 'Tail2': (0.3, 0.4, 0.9, 1)}
for o in scn.objects:
    if o.type == 'MESH':
        m = bpy.data.materials.new('tint_' + o.name); m.diffuse_color = tints.get(o.name, (1, 1, 1, 1))
        m.use_nodes = True
        m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = tints.get(o.name, (1, 1, 1, 1))
        o.data.materials.clear(); o.data.materials.append(m)
size = max(mx - mn)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = size * 1.15
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); scn.collection.objects.link(sun); sun.data.energy = 3
sun.rotation_euler = (math.radians(40), 0, math.radians(20))
world = bpy.data.worlds.new('w'); scn.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[1].default_value = 0.7
scn.render.resolution_x = 640; scn.render.resolution_y = 480
outdir = os.path.dirname(dst)
cz = (mx.z + mn.z) / 2
for name, loc, rot in (('front', (0, -size * 3, cz), (math.radians(90), 0, 0)),
                       ('top', (0, 0, size * 3), (0, 0, 0)),
                       ('side', (size * 3, 0, cz), (math.radians(90), 0, math.radians(90)))):
    cam.location = loc; cam.rotation_euler = rot
    scn.render.filepath = os.path.join(outdir, f'split_{name}.png')
    bpy.ops.render.render(write_still=True)
print('SPLIT_DONE')
