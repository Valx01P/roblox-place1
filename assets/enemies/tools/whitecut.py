# python whitecut.py <in.png> <out_rgba.png>
# Cut-out for an image on a plain white backdrop: the background is the near-white region reachable
# from the image border (so white teeth and eyes inside the figure stay). Transparent pixels are
# left WHITE, not black, so no dark matte can creep into the shape.
import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
rgb = np.array(Image.open(sys.argv[1]).convert('RGB')).astype(np.float32)
mn, mx = rgb.min(-1), rgb.max(-1)
near_white = (mn > 228) & (mx - mn < 22)
seed = np.zeros_like(near_white)
seed[0, :] = seed[-1, :] = True
seed[:, 0] = seed[:, -1] = True
bg = nd.binary_propagation(seed & near_white, mask=near_white)
solid = ~bg
solid = nd.binary_opening(solid, structure=np.ones((3, 3)))
lab, n = nd.label(solid)
if n > 1:
    sizes = nd.sum(solid, lab, range(1, n + 1))
    keep = np.isin(lab, 1 + np.nonzero(sizes >= sizes.max() * 0.002)[0])
    solid = keep
alpha = nd.gaussian_filter(solid.astype(np.float32), 0.7)
out = rgb * alpha[..., None] + 255 * (1 - alpha[..., None])
Image.fromarray(np.dstack([out, alpha * 255]).clip(0, 255).astype(np.uint8), 'RGBA').save(sys.argv[2])
print('kept px', int(solid.sum()), 'of', solid.size, 'islands', n)
