"""Height-toward-camera map for each deck cutaway (no new render): from dep.png (View Z depth / 100) and info.json
(camera axes R, ppm, origin_px; camera 60 m out along its back axis, deck floor z 0) work out, per pixel, how far the
painted surface stands in front of the deck floor along the view line (metres). The game writes this into the depth
buffer, so knee walls, lockers and bunks hide the captain (and his ghost shows through).
blender -b --factory-startup -P deck_height.py -- <_r3 dir> [deckU,deckM]
Writes <deck>/<deck>_hgt.png: 16 bits split over R (high byte) and G (low byte), value = t / 8 m * 65535, half
resolution, 2x2 mean (planes stay planes, so the game's ink-line pass sees smooth walls; sample it LINEAR: the
filter commutes with r * 256 + g)."""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__))
for pl in (HERE, os.path.join(HERE, '..', 'brask-kit', 'pylib')):
    if os.path.isdir(pl) and pl not in sys.path: sys.path.insert(0, pl)
import numpy as np
from PIL import Image
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
root = argv[0]
names = argv[1].split(',') if len(argv) > 1 else ['deckU', 'deckM']
TMAX = 8.0

def load16(p):
    import png
    r = png.Reader(filename=p); w, h, rows, meta = r.asDirect()
    a = np.vstack([np.asarray(row, np.float32) for row in rows]).reshape(h, w, meta['planes'])
    return a[..., 0] / (2 ** meta['bitdepth'] - 1)

for nm in names:
    d = os.path.join(root, nm)
    info = json.load(open(os.path.join(d, 'info.json')))
    rt, up, bk = [np.array(c, np.float64) for c in info['R']]
    ppm = float(info['ppm']); ox, oy = info['origin_px']
    D = load16(os.path.join(d, 'dep.png')).astype(np.float64) * 100.0
    H, W = D.shape
    u = ((np.arange(W) + .5) - ox) / ppm
    v = (oy - (np.arange(H) + .5)) / ppm
    U, V = np.meshgrid(u, v)
    s = -(rt[2] * U + up[2] * V) / bk[2]          # floor point F = rt*u + up*v + bk*s with F.z = 0
    t = (60.0 - s) - D                             # how far the surface stands in front of the floor (m)
    t[D <= 1e-4] = 0.0                             # nothing drawn there
    t = np.clip(t, 0.0, TMAX)
    H2, W2 = H // 2, W // 2
    t2 = t[:H2 * 2, :W2 * 2].reshape(H2, 2, W2, 2).mean(axis=(1, 3))
    v = np.round(t2 / TMAX * 65535).astype(np.uint32)
    rgb = np.dstack([(v >> 8).astype(np.uint8), (v & 255).astype(np.uint8), np.zeros_like(v, np.uint8)])
    Image.fromarray(rgb, 'RGB').save(os.path.join(d, nm + '_hgt.png'))
    print('HGT', nm, W2, H2, 'floor px %.2f' % float((t < .05).mean()), 'max %.2f' % float(t.max()), flush=True)
print('HGT DONE')
