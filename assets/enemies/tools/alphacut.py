# python alphacut.py <in_rgba.png> <out_rgba.png>
# The source already has a clean transparent background: keep its alpha (thresholded, stray islands
# dropped, edges feathered) and put the transparent area over WHITE instead of black, so no dark
# matte gets into the shape or the paint.
import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
im = np.array(Image.open(sys.argv[1]).convert('RGBA')).astype(np.float32)
rgb, a = im[..., :3], im[..., 3] / 255
solid = a > 0.5
lab, n = nd.label(solid)
if n > 1:
    sizes = nd.sum(solid, lab, range(1, n + 1))
    solid = np.isin(lab, 1 + np.nonzero(sizes >= sizes.max() * 0.002)[0])
alpha = np.minimum(a, nd.gaussian_filter(solid.astype(np.float32), 0.6))
out = rgb * alpha[..., None] + 255 * (1 - alpha[..., None])
Image.fromarray(np.dstack([out, alpha * 255]).clip(0, 255).astype(np.uint8), 'RGBA').save(sys.argv[2])
print('kept px', int(solid.sum()), 'of', solid.size, 'islands', n)
