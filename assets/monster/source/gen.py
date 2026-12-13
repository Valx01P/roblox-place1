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
    image = Image.open(img_path).convert('RGB')
    image = BackgroundRemover()(image)
    image.save(f'{out}/input_rgba.png')
    shape = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained('tencent/Hunyuan3D-2.1')
    mesh = shape(image=image, num_inference_steps=50, octree_resolution=octree, num_chunks=200000,
                 generator=torch.manual_seed(seed), output_type='trimesh')[0]
    print('shape', len(mesh.vertices), 'verts', len(mesh.faces), 'faces', round(time.time() - t0, 1), 's', flush=True)
    mesh.export(f'{out}/shape.glb')
    del shape; torch.cuda.empty_cache()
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
