# Image -> textured mesh with Hunyuan3D-2.1. usage: python gen.py <image> <outdir> [seed] [octree]
import sys, os, time
sys.path.insert(0, './hy3dshape'); sys.path.insert(0, './hy3dpaint')
from PIL import Image
import torch
try:
    from torchvision_fix import apply_fix; apply_fix()
except Exception as e:
    print('torchvision fix:', e)
from hy3dshape.rembg import BackgroundRemover
from hy3dshape.pipelines import Hunyuan3DDiTFlowMatchingPipeline
img_path, out = sys.argv[1], sys.argv[2]
seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1234
octree = int(sys.argv[4]) if len(sys.argv) > 4 else 512
os.makedirs(out, exist_ok=True)
t0 = time.time()
if not (os.environ.get('REUSE_SHAPE') and os.path.exists(f'{out}/shape.glb')):
    image = Image.open(img_path)
    # PRE_RGBA=1: the input is already cut out (e.g. cleaned by hand); otherwise remove the background.
    if not (os.environ.get('PRE_RGBA') and image.mode == 'RGBA'):
        image = BackgroundRemover()(image.convert('RGB'))
    image.save(f'{out}/input_rgba.png')
    shape = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained('tencent/Hunyuan3D-2.1')
    mesh = shape(image=image, num_inference_steps=50, octree_resolution=octree, num_chunks=200000,
                 generator=torch.manual_seed(seed), output_type='trimesh')[0]
    print('shape', len(mesh.vertices), 'verts', len(mesh.faces), 'faces', round(time.time() - t0, 1), 's', flush=True)
    mesh.export(f'{out}/shape.glb')
    del shape; torch.cuda.empty_cache()
# Ground slab: a soft shadow under the feet in the input can come out as a thin plate at the
# feet that takes most of the painter's triangle budget. Cut it off the shape BEFORE painting
# (low, thin geometry spreading well past the legs' footprint). Y is up here.
import shutil
import numpy as np
import trimesh
def deslab(mesh):
    """A flat plate the generator sometimes adds where the input's ground shadow was: at the feet
    or cutting through the shins. Found as low geometry spreading far past the body's footprint
    (measured at the thighs); inside its height band only what's near the leg columns is kept."""
    from scipy.spatial import cKDTree
    v = mesh.vertices; y = v[:, 1]; y0 = y.min(); H = y.max() - y0
    yn = (y - y0) / H
    body = v[(yn > 0.3) & (yn < 0.45)]
    if len(body) < 20:
        return None, None
    bx0, bx1 = body[:, 0].min(), body[:, 0].max(); bz0, bz1 = body[:, 2].min(), body[:, 2].max()
    px, pz = (bx1 - bx0) * 0.3 + 0.06 * H, (bz1 - bz0) * 0.3 + 0.06 * H
    far = (yn < 0.45) & ((v[:, 0] < bx0 - px) | (v[:, 0] > bx1 + px) | (v[:, 2] < bz0 - pz) | (v[:, 2] > bz1 + pz))
    if far.sum() < 30:
        return None, None
    if max(np.ptp(v[far, 0]), np.ptp(v[far, 2])) < 1.5 * max(bx1 - bx0, bz1 - bz0):
        return None, None
    ys0, ys1 = np.percentile(y[far], 0.5), np.percentile(y[far], 99.5)
    eps = 0.01 * H
    # The legs just above the plate: their cross-section, in x/z.
    cols = v[(y > ys1 + eps) & (y < ys1 + 0.08 * H)]
    tree = cKDTree(cols[:, [0, 2]]) if len(cols) > 10 else None
    fy = y[mesh.faces]
    inband = ((fy >= ys0 - eps) & (fy <= ys1 + eps)).all(axis=1)
    cen = v[mesh.faces].mean(axis=1)
    if tree is not None:
        dist, _ = tree.query(cen[:, [0, 2]], k=1)
        near = dist < 0.025 * H
    else:
        near = np.zeros(len(cen), dtype=bool)
    keep = ~(inband & ~near)
    m2 = trimesh.Trimesh(vertices=v.copy(), faces=mesh.faces[keep], process=False)
    m2.remove_unreferenced_vertices()
    # Drop leftover crumbs: keep pieces with at least 2% of the biggest one's faces.
    parts = m2.split(only_watertight=False)
    if len(parts) > 1:
        big = max(len(p.faces) for p in parts)
        m2 = trimesh.util.concatenate([p for p in parts if len(p.faces) >= 0.02 * big])
    print('slab band y %.3f..%.3f (figure %.3f..%.3f), %d far verts' % (ys0, ys1, y0, y0 + H, int(far.sum())), flush=True)
    return m2, float(ys1)
m0 = trimesh.load(f'{out}/shape.glb', force='mesh')
m1, top = (None, None) if os.environ.get('NODESLAB') else deslab(m0)  # (props lying on their side: no feet, no slab)
if m1 is not None:
    if not os.path.exists(f'{out}/shape_raw.glb'):
        shutil.copy(f'{out}/shape.glb', f'{out}/shape_raw.glb')
    m1.export(f'{out}/shape.glb')
    print('slab removed: faces', len(m0.faces), '->', len(m1.faces), 'top', round(top, 4), flush=True)
else:
    print('no slab', flush=True)
if os.environ.get('SHAPE_ONLY'):
    sys.exit(0)
from textureGenPipeline import Hunyuan3DPaintPipeline, Hunyuan3DPaintConfig
conf = Hunyuan3DPaintConfig(9, 768)
conf.realesrgan_ckpt_path = 'hy3dpaint/ckpt/RealESRGAN_x4plus.pth'
conf.multiview_cfg_path = 'hy3dpaint/cfgs/hunyuan-paint-pbr.yaml'
conf.custom_pipeline = 'hy3dpaint/hunyuanpaintpbr'
paint = Hunyuan3DPaintPipeline(conf)
p = paint(mesh_path=f'{out}/shape.glb', image_path=f'{out}/input_rgba.png', output_mesh_path=f'{out}/textured.obj', save_glb=False)
print('textured', p, round(time.time() - t0, 1), 's', flush=True)
