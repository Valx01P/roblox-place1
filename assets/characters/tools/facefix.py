# blender -b -P facefix.py -- <in.glb> <photo_rgba.png> <outdir> <Name>
# Re-projects the front photo onto the front of the head/neck (seam-free face), colour-matched to the
# painted albedo, blended by facing + visibility, and baked back into the 1024 UV albedo. Re-exports GLB.
import bpy, sys, os, math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index('--') + 1:]
src, photo, out, NAME = argv[:4]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
obj.parent = None
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = obj.data
vs = np.array([v.co[:] for v in me.vertices])
xmin, xmax = vs[:, 0].min(), vs[:, 0].max(); ymin = vs[:, 1].min(); zmin, zmax = vs[:, 2].min(), vs[:, 2].max()

img = bpy.data.images.load(photo)
W, H = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)  # row 0 = bottom
alpha = px[:, :, 3] > 0.5
rows = np.where(alpha.any(axis=1))[0]; cols = np.where(alpha.any(axis=0))[0]
r0, r1, c0, c1 = rows.min(), rows.max(), cols.min(), cols.max()
s = (r1 - r0) / (zmax - zmin)  # px per unit (height-based)
cx_px = (c0 + c1) / 2; cx_w = (xmin + xmax) / 2
print('photo bbox', c0, c1, r0, r1, 'aspect img %.3f mesh %.3f' % ((c1 - c0) / (r1 - r0), (xmax - xmin) / (zmax - zmin)))

def to_px(x, z):
    return cx_px + (x - cx_w) * s, r0 + (z - zmin) * s

# Neck: narrowest silhouette row between the widest head row and the shoulders (top 30% of the body).
top = r1; span = int(0.3 * (r1 - r0))
widths = []
for r in range(top, top - span, -1):
    c = np.where(alpha[r])[0]
    widths.append((r, (c.max() - c.min()) if len(c) else 0))
head_r, head_w = max(widths[: int(span * 0.5)], key=lambda t: t[1])
below = [t for t in widths if t[0] < head_r]
neck_r = min(below[: int(span * 0.6)], key=lambda t: t[1])[0]
neck_z = zmin + (neck_r - r0) / s
print('head row', head_r, 'neck row', neck_r, 'neck_z %.3f' % neck_z)

def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)

dg = bpy.context.evaluated_depsgraph_get()
bvh = BVHTree.FromObject(obj, dg)
mask = np.zeros(len(me.vertices), dtype=np.float32)
# Facing from neighbour-smoothed normals, so concave bits (eye sockets, nostrils, mouth corners)
# follow the overall face direction instead of dropping out of the mask.
edges = np.array([e.vertices[:] for e in me.edges])
nrm = np.array([v.normal[:] for v in me.vertices], dtype=np.float32)
for _ in range(int(os.environ.get('NSMOOTH', '10'))):
    acc = nrm.copy(); cnt = np.ones(len(nrm), dtype=np.float32)
    np.add.at(acc, edges[:, 0], nrm[edges[:, 1]]); np.add.at(cnt, edges[:, 0], 1)
    np.add.at(acc, edges[:, 1], nrm[edges[:, 0]]); np.add.at(cnt, edges[:, 1], 1)
    nrm = acc / cnt[:, None]
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-6)
for v in me.vertices:
    co = v.co
    m = smooth(0.25, 0.6, -float(nrm[v.index, 1])) * smooth(neck_z - 0.16, neck_z - 0.02, co.z)
    if m <= 0:
        continue
    hit = bvh.ray_cast(Vector((co.x, ymin - 1.0, co.z)), Vector((0, 1, 0)))
    if hit[0] is None or (hit[0] - co).length > 0.03:
        continue
    u, r = to_px(co.x, co.z)
    ui, ri = int(round(u)), int(round(r))
    if not (0 <= ui < W and 0 <= ri < H) or px[ri, ui, 3] < 0.6:
        continue
    mask[v.index] = m
# Soften the boundary: a few neighbour-averaging passes, then erode the outer ring a little.
for _ in range(3):
    acc = np.zeros_like(mask); cnt = np.zeros_like(mask)
    np.add.at(acc, edges[:, 0], mask[edges[:, 1]]); np.add.at(cnt, edges[:, 0], 1)
    np.add.at(acc, edges[:, 1], mask[edges[:, 0]]); np.add.at(cnt, edges[:, 1], 1)
    mask = np.minimum(mask, 0.5 * mask + 0.5 * acc / np.maximum(cnt, 1)) if _ == 0 else 0.5 * mask + 0.5 * acc / np.maximum(cnt, 1)
print('masked verts', int((mask > 0.05).sum()), 'of', len(mask))
ca = me.color_attributes.new('facemask', 'FLOAT_COLOR', 'POINT')
for i, m in enumerate(mask):
    ca.data[i].color = (float(m), float(m), float(m), 1.0)

# Albedo image from the imported material.
mat = obj.active_material
alb_node = [n for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and n.image.colorspace_settings.name != 'Non-Color'][0]
alb = alb_node.image
AW, AH = alb.size
apx = np.array(alb.pixels[:], dtype=np.float32).reshape(AH, AW, 4)

# Colour match (in sRGB space, per channel gain) over well-masked vertices: albedo at loop UVs vs photo.
uvl = me.uv_layers.active.data
sa, sp = [], []
for poly in me.polygons:
    for li in poly.loop_indices:
        vi = me.loops[li].vertex_index
        if mask[vi] < 0.7:
            continue
        cv = me.vertices[vi].co
        if abs(cv.x - cx_w) > 0.22 or not (neck_z + 0.12 < cv.z < neck_z + 0.5):
            continue
        uv = uvl[li].uv
        a = apx[min(AH - 1, int(uv.y * AH)), min(AW - 1, int(uv.x * AW)), :3]
        co = me.vertices[vi].co
        u, r = to_px(co.x, co.z)
        p = px[int(round(r)), int(round(u)), :3]
        sa.append(a); sp.append(p)
sa, sp = np.array(sa), np.array(sp)
gain = np.clip(np.median(sa, axis=0) / np.maximum(np.median(sp, axis=0), 1e-3), 0.6, 1.6)
print('samples', len(sa), 'albedo med', np.median(sa, axis=0).round(3), 'photo med', np.median(sp, axis=0).round(3), 'gain', gain.round(3))

# Bake material: emission = mix(albedo(UV), photo(front projection) * gain, mask).
bm = bpy.data.materials.new('bake'); bm.use_nodes = True
nt = bm.node_tree; N = nt.nodes; L = nt.links
for n in list(N): N.remove(n)
outn = N.new('ShaderNodeOutputMaterial'); em = N.new('ShaderNodeEmission'); L.new(em.outputs[0], outn.inputs[0])
uvm = N.new('ShaderNodeUVMap'); ta = N.new('ShaderNodeTexImage'); ta.image = alb; L.new(uvm.outputs[0], ta.inputs[0])
tc = N.new('ShaderNodeTexCoord'); sep = N.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Object'], sep.inputs[0])
def lin(inp, k, c):  # inp*k + c
    m = N.new('ShaderNodeMath'); m.operation = 'MULTIPLY_ADD'; L.new(inp, m.inputs[0]); m.inputs[1].default_value = k; m.inputs[2].default_value = c
    return m.outputs[0]
# u = (cx_px + (x - cx_w) * s + 0.5) / W ; v = (r0 + (z - zmin) * s + 0.5) / H
uo = lin(sep.outputs['X'], s / W, (cx_px - cx_w * s + 0.5) / W)
vo = lin(sep.outputs['Z'], s / H, (r0 - zmin * s + 0.5) / H)
comb = N.new('ShaderNodeCombineXYZ'); L.new(uo, comb.inputs[0]); L.new(vo, comb.inputs[1])
tp = N.new('ShaderNodeTexImage'); tp.image = img; tp.extension = 'CLIP'; tp.interpolation = 'Cubic'; L.new(comb.outputs[0], tp.inputs[0])
# gain is in display (sRGB) space; approximate in linear with gain^2.2
gn = N.new('ShaderNodeMix'); gn.data_type = 'RGBA'; gn.blend_type = 'MULTIPLY'; gn.inputs['Factor'].default_value = 1.0
L.new(tp.outputs['Color'], gn.inputs['A']); gn.inputs['B'].default_value = (*(gain ** 2.2), 1.0)
at = N.new('ShaderNodeVertexColor'); at.layer_name = 'facemask'
mx = N.new('ShaderNodeMix'); mx.data_type = 'RGBA'
L.new(at.outputs['Color'], mx.inputs['Factor']); L.new(ta.outputs['Color'], mx.inputs['A']); L.new(gn.outputs['Result'], mx.inputs['B'])
L.new(mx.outputs['Result'], em.inputs['Color'])
tgt = bpy.data.images.new('albedo_fixed', AW, AH, alpha=False, float_buffer=False)
tn = N.new('ShaderNodeTexImage'); tn.image = tgt
for n in N: n.select = False
tn.select = True; N.active = tn
obj.data.materials.clear(); obj.data.materials.append(bm)
scn = bpy.context.scene
scn.view_settings.view_transform = 'Standard'; scn.view_settings.look = 'None'; scn.view_settings.exposure = 0; scn.view_settings.gamma = 1
scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 1
scn.render.bake.use_selected_to_active = False; scn.render.bake.margin = 8; scn.render.bake.use_clear = True
bpy.ops.object.bake(type='EMIT')
fx = np.array(tgt.pixels[:], dtype=np.float32).reshape(AH, AW, 4)
# Second bake: the mask itself (texel space), so only masked texels change; everything else
# (including atlas space the low mesh doesn't use) stays exactly the original albedo.
L.new(at.outputs['Color'], em.inputs['Color'])
kimg = bpy.data.images.new('kmask', AW, AH, alpha=False, float_buffer=True); kimg.colorspace_settings.name = 'Non-Color'
tn.image = kimg
bpy.ops.object.bake(type='EMIT')
k = np.array(kimg.pixels[:], dtype=np.float32).reshape(AH, AW, 4)[:, :, :1]
sel = (k > 0.002).astype(np.float32)
res = apx.copy()
res[:, :, :3] = apx[:, :, :3] * (1 - sel) + fx[:, :, :3] * sel
res[:, :, 3] = 1.0
fin = bpy.data.images.new('albedo_final', AW, AH, alpha=False, float_buffer=False)
fin.pixels[:] = res.ravel()
fin.filepath_raw = os.path.join(out, 'albedo_1024.png'); fin.file_format = 'PNG'; fin.save()
d = np.abs(res[:, :, :3] - apx[:, :, :3]).mean(axis=2)
print('texels in mask: %d; texels changed >0.05: %d; max change outside mask %.4f' % (int(sel.sum()), int((d > 0.05).sum()), float(d[sel[:, :, 0] == 0].max())))

# Restore the export material with the fixed albedo, export.
alb_node.image = bpy.data.images.load(os.path.join(out, 'albedo_1024.png'))
obj.data.materials.clear(); obj.data.materials.append(mat)
me.color_attributes.remove(me.color_attributes['facemask'])
obj.name = NAME
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.gltf(filepath=os.path.join(out, NAME.lower() + '.glb'), use_selection=True, export_format='GLB',
                          export_image_format='AUTO', export_yup=True, export_apply=True)
# Previews (same rig as proc.py).
HEIGHT = zmax - zmin
for n in mat.node_tree.nodes:
    if n.type == 'BSDF_PRINCIPLED':
        n.inputs['Roughness'].default_value = 0.85; n.inputs['Metallic'].default_value = 0.0
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = HEIGHT * 1.1
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); scn.collection.objects.link(sun); sun.data.energy = 3
sun.rotation_euler = (math.radians(50), 0, math.radians(30))
world = bpy.data.worlds.new('w'); scn.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[1].default_value = 0.6
scn.cycles.samples = 24; scn.render.resolution_x = 512; scn.render.resolution_y = 640
for name, ang in (('front', 0), ('side', 90), ('q', 35), ('back', 180)):
    a = math.radians(ang)
    cam.location = (math.sin(a) * 10, -math.cos(a) * 10, HEIGHT / 2)
    cam.rotation_euler = (math.radians(90), 0, a)
    scn.render.filepath = os.path.join(out, f'prev_{name}.png'); bpy.ops.render.render(write_still=True)
cam.data.ortho_scale = HEIGHT * 0.22
for name, ang in (('face', 0), ('face_q', 35)):
    a = math.radians(ang)
    cam.location = (math.sin(a) * 10, -math.cos(a) * 10, HEIGHT * 0.9); cam.rotation_euler = (math.radians(90), 0, a)
    scn.render.resolution_x = 512; scn.render.resolution_y = 512
    scn.render.filepath = os.path.join(out, f'prev_{name}.png'); bpy.ops.render.render(write_still=True)
print('FACEFIX_DONE', out)
