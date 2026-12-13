# blender -b -P regionfix.py -- <in.glb> <outdir> <Name> "x0,x1,z0,z1[,iters]" ["..."]
# Smooths front-facing geometry inside soft boxes (removes generation creases such as an eye slit) and
# flattens the baked normal map there, so the low mesh's smoothed shape is what shades. Re-exports GLB.
import bpy, sys, os, math
import numpy as np

argv = sys.argv[sys.argv.index('--') + 1:]
src, out, NAME = argv[:3]
boxes = [tuple(float(v) for v in b.split(',')) for b in argv[3:]]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
obj.parent = None
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = obj.data
P = np.array([v.co[:] for v in me.vertices], dtype=np.float64)
nrm = np.array([v.normal[:] for v in me.vertices], dtype=np.float64)
edges = np.array([e.vertices[:] for e in me.edges])
for _ in range(10):
    acc = nrm.copy(); cnt = np.ones(len(nrm))
    np.add.at(acc, edges[:, 0], nrm[edges[:, 1]]); np.add.at(cnt, edges[:, 0], 1)
    np.add.at(acc, edges[:, 1], nrm[edges[:, 0]]); np.add.at(cnt, edges[:, 1], 1)
    nrm = acc / cnt[:, None]; nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
ycen = (P[:, 1].min() + P[:, 1].max()) / 2

def soft(x, a, b, f):
    # 1 inside [a+f, b-f], ramps to 0 at a and b
    return np.clip(np.minimum((x - a) / f, (b - x) / f), 0, 1) ** 2

W = np.zeros(len(P))
iters_for = np.zeros(len(P))
for b in boxes:
    x0, x1, z0, z1 = b[:4]; it = b[4] if len(b) > 4 else 20
    fx = 0.25 * (x1 - x0); fz = 0.35 * (z1 - z0)
    w = soft(P[:, 0], x0, x1, fx) * soft(P[:, 2], z0, z1, fz) * np.clip((-nrm[:, 1] - 0.1) / 0.3, 0, 1) * (P[:, 1] < ycen)
    W = np.maximum(W, w); iters_for = np.maximum(iters_for, (w > 0) * it)
print('region verts', int((W > 0.01).sum()), 'boxes', boxes)
Q = P.copy()
MODE = os.environ.get('MODE', 'flat')
if MODE == 'lift':
    # Lift only vertices that sit deeper than a globally smoothed copy of the surface (slit interiors)
    # up to just under that surface; everything else is untouched, so nothing folds.
    S = P.copy()
    for k in range(int(iters_for.max())):
        acc = np.zeros_like(S); cnt = np.zeros(len(S))
        np.add.at(acc, edges[:, 0], S[edges[:, 1]]); np.add.at(cnt, edges[:, 0], 1)
        np.add.at(acc, edges[:, 1], S[edges[:, 0]]); np.add.at(cnt, edges[:, 1], 1)
        S = S + 0.5 * (acc / np.maximum(cnt, 1)[:, None] - S)
    d = ((P - S) * nrm).sum(axis=1)
    deep = (W > 0.01) & (d < -0.004)
    Q[deep] = P[deep] + (W[deep] * (-d[deep] - 0.004))[:, None] * nrm[deep]
    print('lifted verts', int(deep.sum()), 'max depth %.4f' % (-d[deep].min() if deep.any() else 0))
print('max move %.4f' % np.linalg.norm(Q - P, axis=1).max())
for i, v in enumerate(me.vertices):
    v.co = Q[i]
me.update()

# Normal map: flatten (tangent (0.5,0.5,1)) by the region weight, baked to texel space via a vertex colour.
mat = obj.active_material
nm_node = [n for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and n.image.colorspace_settings.name == 'Non-Color'][0]
nimg = nm_node.image; NW, NH = nimg.size
npx = np.array(nimg.pixels[:], dtype=np.float32).reshape(NH, NW, 4)
ca = me.color_attributes.new('rw', 'FLOAT_COLOR', 'POINT')
for i in range(len(P)):
    ca.data[i].color = (float(W[i]),) * 3 + (1.0,)
bm = bpy.data.materials.new('bake'); bm.use_nodes = True
N = bm.node_tree.nodes; L = bm.node_tree.links
for n in list(N): N.remove(n)
o = N.new('ShaderNodeOutputMaterial'); em = N.new('ShaderNodeEmission'); L.new(em.outputs[0], o.inputs[0])
vc = N.new('ShaderNodeVertexColor'); vc.layer_name = 'rw'; L.new(vc.outputs['Color'], em.inputs['Color'])
k = bpy.data.images.new('k', NW, NH, alpha=False, float_buffer=True); k.colorspace_settings.name = 'Non-Color'
tn = N.new('ShaderNodeTexImage'); tn.image = k
for n in N: n.select = False
tn.select = True; N.active = tn
mats = list(me.materials); me.materials.clear(); me.materials.append(bm)
scn = bpy.context.scene; scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 1
scn.view_settings.view_transform = 'Standard'
scn.render.bake.use_selected_to_active = False; scn.render.bake.margin = 8
bpy.ops.object.bake(type='EMIT')
kw = np.clip(np.array(k.pixels[:], dtype=np.float32).reshape(NH, NW, 4)[:, :, :1], 0, 1)
flat = np.array([0.5, 0.5, 1.0], dtype=np.float32)
npx[:, :, :3] = npx[:, :, :3] * (1 - kw) + flat * kw
newn = bpy.data.images.new('normal_fixed', NW, NH, alpha=False, float_buffer=False); newn.colorspace_settings.name = 'Non-Color'
newn.pixels[:] = npx.ravel()
newn.filepath_raw = os.path.join(out, 'normal_1024.png'); newn.file_format = 'PNG'; newn.save()
print('normal texels flattened', int((kw > 0.01).sum()))
me.materials.clear()
for m in mats: me.materials.append(m)
me.color_attributes.remove(me.color_attributes['rw'])
nm_node.image = bpy.data.images.load(os.path.join(out, 'normal_1024.png')); nm_node.image.colorspace_settings.name = 'Non-Color'
obj.name = NAME
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.gltf(filepath=os.path.join(out, NAME.lower() + '.glb'), use_selection=True, export_format='GLB',
                          export_image_format='AUTO', export_yup=True, export_apply=True)
# Previews: lit front / 3-4 / face / face 3-4, plus a clay face.
H = P[:, 2].max() - P[:, 2].min()
scn.view_settings.view_transform = 'AgX'
for n in mat.node_tree.nodes:
    if n.type == 'BSDF_PRINCIPLED':
        n.inputs['Roughness'].default_value = 0.85; n.inputs['Metallic'].default_value = 0.0
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); scn.collection.objects.link(sun); sun.data.energy = 3
sun.rotation_euler = (math.radians(50), 0, math.radians(30))
world = bpy.data.worlds.new('w'); scn.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[1].default_value = 0.6
scn.cycles.samples = 24
def shot(name, ang, zc, scale, rx, ry):
    a = math.radians(ang)
    cam.data.ortho_scale = scale
    cam.location = (math.sin(a) * 10, -math.cos(a) * 10, zc); cam.rotation_euler = (math.radians(90), 0, a)
    scn.render.resolution_x = rx; scn.render.resolution_y = ry
    scn.render.filepath = os.path.join(out, f'prev_{name}.png'); bpy.ops.render.render(write_still=True)
for name, ang in (('front', 0), ('side', 90), ('q', 35), ('back', 180)):
    shot(name, ang, H / 2, H * 1.1, 512, 640)
shot('face', 0, H * 0.9, H * 0.22, 512, 512)
shot('face_q', 35, H * 0.9, H * 0.22, 512, 512)
bsdf = [n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]
for l in list(bsdf.inputs['Base Color'].links): mat.node_tree.links.remove(l)
bsdf.inputs['Base Color'].default_value = (0.7, 0.7, 0.7, 1)
shot('face_clay', 0, H * 0.9, H * 0.22, 512, 512)
print('REGIONFIX_DONE', out)
