# lights the live body's three pictures the way the game's people are lit, for looking at:  python still.py dir out.png [scale] [cols]
import sys, glob, numpy as np
from PIL import Image
d, out = sys.argv[1:3]; K = int(sys.argv[3]) if len(sys.argv) > 3 else 3; cols = int(sys.argv[4]) if len(sys.argv) > 4 else 8; pat = sys.argv[5] if len(sys.argv) > 5 else '*'
ims = []
for f in sorted(sum((glob.glob('%s/%s.png' % (d, p)) for p in pat.split(',')), [])):
    a = np.array(Image.open(f).convert('RGBA')).astype(float) / 255; S = a.shape[0] // 2; c, n, p = a[:S, :S], a[:S, S:], a[S:, :S]; m = c[..., 3] > .5
    nx, ny = n[..., 0] * 2 - 1, n[..., 1] * 2 - 1; nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1)); l = np.clip(-.5 * nx + .62 * ny + .6 * nz, 0, 1); h = n[..., 2] * 3 - .5
    im = c[..., :3] * (.42 + .78 * np.where(l > .55, 1, np.where(l > .3, .78, .45)))[..., None]; cls = np.round(p[..., 2] * 255).astype(int)
    line = np.zeros_like(m)
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        q = np.roll(h, (dy, dx), (0, 1)); mq = np.roll(m, (dy, dx), (0, 1)); line |= m & ~mq
    im[line] *= .62; bg = np.array([.76, .62, .45]); o = np.where(m[..., None], im, bg); ims.append((np.clip(o, 0, 1) * 255).astype('u1')[int(S * .02):int(S * .92), int(S * .12):int(S * .88)])
r = -(-len(ims) // cols); H, W = ims[0].shape[:2]; sh = np.full((H * r, W * cols, 3), 180, 'u1')
for i, im in enumerate(ims): sh[(i // cols) * H:(i // cols) * H + H, (i % cols) * W:(i % cols) * W + W] = im
Image.fromarray(sh).resize((W * cols * K, H * r * K), 0).save(out); print(len(ims), W * cols * K, H * r * K)
