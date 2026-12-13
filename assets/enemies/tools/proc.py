# blender -b -P proc.py -- <textured.obj> <outdir> [target_tris] [height] [detail.glb]
import bpy, sys, os, math, bmesh
from mathutils import Vector
argv = sys.argv[sys.argv.index('--') + 1:]
src, out = argv[0], argv[1]
TARGET = int(argv[2]) if len(argv) > 2 else 19000
HEIGHT = float(argv[3]) if len(argv) > 3 else 5.6
DETAIL = argv[4] if len(argv) > 4 else None
NAME = os.environ.get('NAME', 'Teacher')
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.obj_import(filepath=src)
objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.context.view_layer.objects.active = objs[0]
for o in objs: o.select_set(True)
if len(objs) > 1: bpy.ops.object.join()
hi = bpy.context.view_layer.objects.active
hi.name = 'High'
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# Normalize: Blender's OBJ importer turns the file's Y-up into Z-up. Feet on z=0, centred, HEIGHT tall.
bb = [hi.matrix_world @ Vector(c) for c in hi.bound_box]
mn = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
mx = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
s = HEIGHT / (mx.z - mn.z)
LOC = Vector((-(mn.x + mx.x) / 2 * s, -(mn.y + mx.y) / 2 * s, -mn.z * s))
hi.location = LOC; hi.scale = (s, s, s)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
det = None
if DETAIL:
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=DETAIL)
    new = [o for o in bpy.context.scene.objects if o not in before and o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in new: o.select_set(True)
    bpy.context.view_layer.objects.active = new[0]
    if len(new) > 1: bpy.ops.object.join()
    det = bpy.context.view_layer.objects.active; det.name = 'Detail'
    det.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    det.location = LOC; det.scale = (s, s, s)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    print('DETAIL tris', sum(len(p.vertices) - 2 for p in det.data.polygons), 'dims', tuple(round(d, 3) for d in det.dimensions))
# Ground slab: some inputs (a soft shadow under the feet) come out with a thin plate at the feet.
# Find low, thin geometry spreading well past the legs' footprint, delete it (in the detail mesh
# too), then normalise again so the figure alone is HEIGHT tall, centred, feet on z = 0.
def slab_top(o):
    vs = [v.co for v in o.data.vertices]
    H = HEIGHT
    legs = [v for v in vs if 0.1 * H < v.z < 0.25 * H]
    if len(legs) < 20:
        return None
    lx0, lx1 = min(v.x for v in legs), max(v.x for v in legs)
    ly0, ly1 = min(v.y for v in legs), max(v.y for v in legs)
    px, py = (lx1 - lx0) * 0.3 + 0.06 * H, (ly1 - ly0) * 0.3 + 0.06 * H
    out = [v for v in vs if v.z < 0.08 * H and (v.x < lx0 - px or v.x > lx1 + px or v.y < ly0 - py or v.y > ly1 + py)]
    if len(out) < 30:
        return None
    ox = max(v.x for v in out) - min(v.x for v in out); oy = max(v.y for v in out) - min(v.y for v in out)
    if max(ox, oy) < 1.5 * max(lx1 - lx0, ly1 - ly0):
        return None
    return max(v.z for v in out)
def cut_below(o, top):
    bm = bmesh.new(); bm.from_mesh(o.data)
    kill = [f for f in bm.faces if all(v.co.z <= top + 0.004 * HEIGHT for v in f.verts)]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    bm.to_mesh(o.data); bm.free(); o.data.update()
    return len(kill)
top = None if os.environ.get('NOSLAB') else slab_top(hi)  # (props lying on their side: no feet, no slab)
if top is not None:
    print('SLAB at z <= %.3f: removed %d faces' % (top, cut_below(hi, top)))
    if det:
        print('SLAB (detail): removed %d faces' % cut_below(det, top))
    bb = [hi.matrix_world @ Vector(c) for c in hi.bound_box]
    mn = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
    mx = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
    s2 = HEIGHT / (mx.z - mn.z)
    for o in [x for x in (hi, det) if x]:
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
        o.location = Vector((-(mn.x + mx.x) / 2 * s2, -(mn.y + mx.y) / 2 * s2, -mn.z * s2)); o.scale = (s2, s2, s2)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); bpy.context.view_layer.objects.active = hi
else:
    print('SLAB none')
print('HIGH tris', sum(len(p.vertices) - 2 for p in hi.data.polygons), 'dims', tuple(round(d, 3) for d in hi.dimensions))
# Low: a decimated copy (UVs preserved), smooth shaded.
lo = hi.copy(); lo.data = hi.data.copy(); lo.name = NAME
bpy.context.collection.objects.link(lo)
tris = sum(len(p.vertices) - 2 for p in hi.data.polygons)
m = lo.modifiers.new('dec', 'DECIMATE'); m.ratio = min(1.0, TARGET / tris); m.use_collapse_triangulate = True
bpy.context.view_layer.objects.active = lo
bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True)
bpy.ops.object.modifier_apply(modifier='dec')
bpy.ops.object.shade_smooth()
lt = sum(len(p.vertices) - 2 for p in lo.data.polygons)
print('LOW tris', lt)
# Textures: the albedo the painter made, resampled to 1024 for Roblox.
mat = hi.active_material
albedo = None
for n in mat.node_tree.nodes:
    if n.type == 'TEX_IMAGE' and n.image:
        print('tex node', n.image.name, n.image.size[:], n.image.filepath)
        if albedo is None or 'metal' not in n.image.name.lower() and 'rough' not in n.image.name.lower():
            albedo = n.image if 'metal' not in n.image.name.lower() and 'rough' not in n.image.name.lower() else albedo
def save_scaled(img, path, size):
    c = img.copy(); c.scale(size, size); c.filepath_raw = path; c.file_format = 'PNG'; c.save()
if albedo:
    save_scaled(albedo, os.path.join(out, 'albedo_1024.png'), 1024)
# Normal map: bake the high-poly detail onto the low mesh (tangent space, OpenGL), 1024.
scn = bpy.context.scene
scn.render.engine = 'CYCLES'; scn.cycles.device = 'CPU'; scn.cycles.samples = 1
nimg = bpy.data.images.new('normal', 1024, 1024, alpha=False, float_buffer=False); nimg.colorspace_settings.name = 'Non-Color'
lomat = mat.copy(); lo.data.materials.clear(); lo.data.materials.append(lomat)
tn = lomat.node_tree.nodes.new('ShaderNodeTexImage'); tn.image = nimg
for n in lomat.node_tree.nodes: n.select = False
tn.select = True; lomat.node_tree.nodes.active = tn
src_obj = det or hi
bpy.ops.object.select_all(action='DESELECT'); src_obj.select_set(True); lo.select_set(True)
bpy.context.view_layer.objects.active = lo
scn.render.bake.use_selected_to_active = True; scn.render.bake.cage_extrusion = 0.03; scn.render.bake.max_ray_distance = 0.08
scn.render.bake.margin = 8
bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
nimg.filepath_raw = os.path.join(out, 'normal_1024.png'); nimg.file_format = 'PNG'; nimg.save()
lomat.node_tree.nodes.remove(tn)
# A clean material for export: albedo (1024) + baked normal map, matte, not metallic.
clean = bpy.data.materials.new(NAME + 'Skin'); clean.use_nodes = True
cn = clean.node_tree.nodes; cl = clean.node_tree.links
cb = [n for n in cn if n.type == 'BSDF_PRINCIPLED'][0]
alb = bpy.data.images.load(os.path.join(out, 'albedo_1024.png'))
ta = cn.new('ShaderNodeTexImage'); ta.image = alb; cl.new(ta.outputs['Color'], cb.inputs['Base Color'])
nimg2 = bpy.data.images.load(os.path.join(out, 'normal_1024.png')); nimg2.colorspace_settings.name = 'Non-Color'
tnn = cn.new('ShaderNodeTexImage'); tnn.image = nimg2
nmm = cn.new('ShaderNodeNormalMap'); cl.new(tnn.outputs['Color'], nmm.inputs['Color']); cl.new(nmm.outputs['Normal'], cb.inputs['Normal'])
cb.inputs['Roughness'].default_value = 0.85; cb.inputs['Metallic'].default_value = 0.0
lo.data.materials.clear(); lo.data.materials.append(clean)
# Export the low mesh alone, textures embedded.
bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True); bpy.context.view_layer.objects.active = lo
bpy.ops.export_scene.gltf(filepath=os.path.join(out, NAME.lower() + '.glb'), use_selection=True, export_format='GLB',
                          export_image_format='AUTO', export_yup=True, export_apply=True)
# Previews (Cycles CPU, low samples): front, side, back.
hi.hide_render = True
if det: det.hide_render = True
# Matte, normal-mapped preview of what Roblox will get.
lomat = clean
bsdf = [n for n in lomat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]
for l in list(bsdf.inputs['Roughness'].links): lomat.node_tree.links.remove(l)
bsdf.inputs['Roughness'].default_value = 0.85
for l in list(bsdf.inputs['Metallic'].links): lomat.node_tree.links.remove(l)
bsdf.inputs['Metallic'].default_value = 0.0
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = max(HEIGHT, lo.dimensions.x, lo.dimensions.y) * 1.1  # wide models (bat, rat) fit too
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); scn.collection.objects.link(sun); sun.data.energy = 3
sun.rotation_euler = (math.radians(50), 0, math.radians(30))
world = bpy.data.worlds.new('w'); scn.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[1].default_value = 0.6
scn.cycles.samples = 24; scn.render.resolution_x = 512; scn.render.resolution_y = 640
for name, ang in (('front', 0), ('side', 90), ('back', 180), ('q', 35)):
    a = math.radians(ang)
    # Hunyuan faces -Y after import (Z-up): look from -Y for the front.
    cam.location = (math.sin(a) * 30, -math.cos(a) * 30, HEIGHT / 2)
    cam.rotation_euler = (math.radians(90), 0, a)
    scn.render.filepath = os.path.join(out, f'prev_{name}.png'); bpy.ops.render.render(write_still=True)
cam.data.ortho_scale = HEIGHT * 0.22
cam.location = (0, -30, HEIGHT * 0.9); cam.rotation_euler = (math.radians(90), 0, 0)
scn.render.resolution_x = 512; scn.render.resolution_y = 512
scn.render.filepath = os.path.join(out, 'prev_face.png'); bpy.ops.render.render(write_still=True)
print('DONE', out)
