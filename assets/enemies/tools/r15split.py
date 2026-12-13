# blender -b -P r15split.py -- <in.glb> <out.glb>
# Cuts a T-posed humanoid (faces -Y, any proportions) into the 15 R15 body parts, for when Roblox's
# avatar auto-setup can't rig it. Landmarks come from the mesh itself:
#   crotch  = lowest point of the centre column (the legs are apart below it)
#   shoulder_x = the torso's edge: columns (above the crotch) whose height collapses to an arm's
#   neck    = the narrowest slice between the arms and the top of the head
#   waist   = a third of the way from the crotch to the neck
#   elbow / wrist = 0.42 / 0.76 of the way from the shoulder to the fingertips
#   knee    = 0.57 of the crotch height; ankle = where the foot's toe-to-heel depth stops
# Character's left = +X here (it faces -Y). Object names become the MeshPart names in Roblox.
# Writes <out>.joints.json (joint points + part centres, in glTF axes: x, z, -y) and previews
# r15_front.png / r15_side.png with each part tinted.
import bpy, bmesh, sys, os, math, json
from mathutils import Vector
import numpy as np

argv = sys.argv[sys.argv.index('--') + 1:]
src, dst = argv[0], argv[1]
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
V = np.array([obj.matrix_world @ v.co for v in obj.data.vertices])
obj.location = (-(V[:, 0].min() + V[:, 0].max()) / 2, -(V[:, 1].min() + V[:, 1].max()) / 2, -V[:, 2].min())
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
V = np.array([v.co[:] for v in obj.data.vertices])
X, Y, Z = V[:, 0], V[:, 1], V[:, 2]
H = Z.max(); W = X.max() - X.min()
print('bounds x %.3f..%.3f y %.3f..%.3f z 0..%.3f' % (X.min(), X.max(), Y.min(), Y.max(), H))

# Crotch: the centre column's lowest point (ignoring the feet's own level).
cen = (np.abs(X) < 0.012 * H) & (Z > 0.06 * H)
crotch = float(Z[cen].min()) if cen.any() else 0.45 * H
if crotch < 0.12 * H or crotch > 0.65 * H:
    print('crotch %.3f out of range, using 0.45H' % crotch)
    crotch = 0.45 * H

# Shoulder: going out from the centre, the first column (above the crotch) whose height is under
# 40% of the centre column's.
up = Z > crotch
def colext(x0, x1):
    s = up & (np.abs(X) >= x0) & (np.abs(X) < x1)
    return float(Z[s].max() - Z[s].min()) if s.sum() > 5 else 0.0
step = 0.005 * H
c0 = colext(0, 0.03 * H)
shoulder_x = None
x = 0.03 * H
while x < X.max():
    if colext(x, x + step) < 0.4 * c0:
        shoulder_x = x
        break
    x += step
if shoulder_x is None or shoulder_x > 0.4 * W:
    shoulder_x = 0.12 * W
tipL, tipR = float(X.max()), float(-X.min())
arm = up & (np.abs(X) > shoulder_x * 1.15)
arm_top = float(Z[arm].max()) if arm.any() else 0.8 * H

# Neck: narrowest slice (within the torso's width) between the arms' top and 70% of the way up.
best = None
for z in np.linspace(arm_top, arm_top + 0.7 * (H - arm_top), 40):
    s = (np.abs(Z - z) < 0.01 * H) & (np.abs(X) < shoulder_x)
    if s.sum() > 5:
        w = X[s].max() - X[s].min()
        if best is None or w < best[0]:
            best = (w, z)
neck = float(best[1]) if best else 0.85 * H
if os.environ.get('NECK'):  # (long hair can hide the neck: set the chin height by hand)
    neck = float(os.environ['NECK'])
waist = crotch + 0.33 * (neck - crotch)

knee = 0.57 * crotch
def ankle_of(sign):
    leg = (np.sign(X) == sign) & (Z < knee)
    zs = np.linspace(0, knee, 30)
    dep = []
    for z in zs:
        s = leg & (np.abs(Z - z) < knee / 30)
        dep.append(Y[s].max() - Y[s].min() if s.sum() > 3 else 0.0)
    foot = max(dep[:3]) if dep else 0
    for z, d in zip(zs, dep):
        if z > 0.02 * H and d < 0.7 * foot:
            return float(min(max(z, 0.03 * H), 0.5 * knee))
    return float(0.1 * crotch)
ankleL, ankleR = ankle_of(1), ankle_of(-1)
print('crotch %.3f waist %.3f neck %.3f shoulder_x %.3f arm_top %.3f tips %.3f %.3f knee %.3f ankles %.3f %.3f'
      % (crotch, waist, neck, shoulder_x, arm_top, tipL, tipR, knee, ankleL, ankleR))

def elbow_x(tip): return shoulder_x + 0.42 * (tip - shoulder_x)
def wrist_x(tip): return shoulder_x + 0.76 * (tip - shoulder_x)

def part_of(p):
    x, y, z = p
    ax = abs(x)
    side = 'Left' if x > 0 else 'Right'
    tip = tipL if x > 0 else tipR
    if z < crotch and ax > 0.004 * H:
        ank = ankleL if x > 0 else ankleR
        if z < ank:
            return side + 'Foot'
        return side + ('LowerLeg' if z < knee else 'UpperLeg')
    if ax > shoulder_x and z > waist:
        if ax > wrist_x(tip):
            return side + 'Hand'
        return side + ('LowerArm' if ax > elbow_x(tip) else 'UpperArm')
    if z >= neck:
        return 'Head'
    if z >= waist:
        return 'UpperTorso'
    return 'LowerTorso'

NAMES = ['Head', 'UpperTorso', 'LowerTorso'] + [s + p for s in ('Left', 'Right') for p in
         ('UpperArm', 'LowerArm', 'Hand', 'UpperLeg', 'LowerLeg', 'Foot')]
bpy.ops.object.mode_set(mode='EDIT')
bm = bmesh.from_edit_mesh(obj.data)
assign = {}
for f in bm.faces:
    assign[f.index] = part_of(tuple(f.calc_center_median()))
bpy.ops.object.mode_set(mode='OBJECT')
counts = {n: 0 for n in NAMES}
for v in assign.values():
    counts[v] += 1
print('faces per part', counts)
missing = [n for n, c in counts.items() if c == 0]
if missing:
    raise SystemExit('R15SPLIT_FAIL no faces for ' + ', '.join(missing))

made = []
for name in NAMES:
    if name == 'UpperTorso':
        continue  # (what's left at the end)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    bm = bmesh.from_edit_mesh(obj.data)
    for f in bm.faces:
        f.select = part_of(tuple(f.calc_center_median())) == name
    bmesh.update_edit_mesh(obj.data)
    bpy.ops.mesh.separate(type='SELECTED')
    bpy.ops.object.mode_set(mode='OBJECT')
    new = [o for o in bpy.context.selected_objects if o is not obj][0]
    new.name = name
    new.data.name = name
    made.append(name)
obj.name = 'UpperTorso'
obj.data.name = 'UpperTorso'
made.append('UpperTorso')

# Joint points from the vertices around each cut.
def around(sel):
    P = V[sel]
    return P.mean(axis=0) if len(P) else None
def jt(sel, fallback):
    m = around(sel)
    return [float(c) for c in (m if m is not None else fallback)]
band = 0.015 * H
joints = {}
for sign, side, tip, ank in ((1, 'Left', tipL, ankleL), (-1, 'Right', tipR, ankleR)):
    sx = X * sign
    for jn, xx in (('Shoulder', shoulder_x), ('Elbow', elbow_x(tip)), ('Wrist', wrist_x(tip))):
        p = jt((np.abs(sx - xx) < band) & (Z > waist), (sign * xx, 0, arm_top - 0.04 * H))
        p[0] = sign * xx
        joints[side + jn] = p
    for jn, zz in (('Hip', crotch), ('Knee', knee), ('Ankle', ank)):
        p = jt((sx > 0.004 * H) & (np.abs(Z - zz) < band) & (sx < shoulder_x * 1.5), (sign * 0.08 * H, 0, zz))
        p[2] = zz
        joints[side + jn] = p
for jn, zz in (('Waist', waist), ('Neck', neck), ('Root', (crotch + waist) / 2)):
    p = jt((np.abs(X) < shoulder_x) & (np.abs(Z - zz) < band), (0, 0, zz))
    p[0] = 0.0
    p[2] = zz
    joints[jn] = p
centres = {}
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        P = np.array([v.co[:] for v in o.data.vertices])
        centres[o.name] = [float(c) for c in (P.min(axis=0) + P.max(axis=0)) / 2]
def gl(p):  # Blender (x, y, z) -> glTF (x, z, -y)
    return [p[0], p[2], -p[1]]
with open(os.path.splitext(dst)[0] + '.joints.json', 'w') as fh:
    json.dump({'joints': {k: gl(v) for k, v in joints.items()}, 'centres': {k: gl(v) for k, v in centres.items()},
               'height': float(H)}, fh, indent=1)

bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        o.select_set(True)
bpy.ops.export_scene.gltf(filepath=dst, use_selection=True, export_format='GLB', export_image_format='AUTO',
                          export_yup=True, export_apply=True)
print('exported', dst, made)

# Previews: each part tinted so the cuts are visible.
scn = bpy.context.scene
try:
    scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 16
except Exception:
    pass
pal = [(0.9, 0.3, 0.3), (0.3, 0.8, 0.3), (0.3, 0.4, 0.9), (0.9, 0.8, 0.2), (0.8, 0.3, 0.9), (0.2, 0.8, 0.8)]
for i, o in enumerate(o for o in scn.objects if o.type == 'MESH'):
    m = bpy.data.materials.new('tint_' + o.name)
    m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*pal[i % len(pal)], 1)
    o.data.materials.clear(); o.data.materials.append(m)
size = max(W, H)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = size * 1.08
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); scn.collection.objects.link(sun); sun.data.energy = 3
sun.rotation_euler = (math.radians(40), 0, math.radians(20))
world = bpy.data.worlds.new('w'); scn.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[1].default_value = 0.7
scn.render.resolution_x = 720; scn.render.resolution_y = 720
outdir = os.path.dirname(dst)
for name, loc, rot in (('front', (0, -size * 3, H / 2), (math.radians(90), 0, 0)),
                       ('side', (size * 3, 0, H / 2), (math.radians(90), 0, math.radians(90)))):
    cam.location = loc; cam.rotation_euler = rot
    scn.render.filepath = os.path.join(outdir, f'r15_{name}.png')
    bpy.ops.render.render(write_still=True)
print('R15SPLIT_DONE')
