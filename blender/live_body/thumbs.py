# lights and cuts the clothes buttons' pictures:  python thumbs.py rawdir gamedir   (raw ones: godot-game/game/tests/body_thumbs.gd)
import sys, glob, os, numpy as np
from PIL import Image
src, dst = sys.argv[1:3]; os.makedirs(dst, exist_ok=True)
for f in sorted(glob.glob(src + '/*.png')):
    a = np.array(Image.open(f).convert('RGBA')).astype(float) / 255; S = a.shape[0] // 2; c, n = a[:S, :S], a[:S, S:]; m = c[..., 3] > .5
    if not m.any(): print('empty', f); continue
    nx, ny = n[..., 0] * 2 - 1, n[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1)); l = np.clip(-.45 * nx + .6 * ny + .65 * nz, 0, 1)
    im = np.clip(c[..., :3] * (.55 + .85 * np.where(l > .55, 1, np.where(l > .3, .8, .5)))[..., None], 0, 1)
    edge = np.zeros_like(m)
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)): edge |= m & ~np.roll(m, (dy, dx), (0, 1))
    im[edge] *= .7; ys, xs = np.where(m); b = (slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1))
    Image.fromarray((np.dstack([im, m]) * 255).astype('u1')[b]).save(dst + '/' + os.path.basename(f)); print(os.path.basename(f), ys.max() - ys.min(), xs.max() - xs.min())
