# Paint + pack captain sprite frames into atlases (runs on the PC inside Blender's python, or in the cloud).
# python sprpack.py <sprdir> <outdir> [moves]
# Per move and direction set (8 = even facings, x16 = odd facings) writes
#   <mv>_<set>_c.png  painted albedo + alpha (unlit: the game lights it)
#   <mv>_<set>_n.png  R,G = facing (camera-space normal x,y), B = height above the feet over -0.5..2.5 m (1.2 cm steps;
#                     not in alpha: browsers premultiply PNG alpha and would wreck packed data)
# and sprites.json (cell size, anchor, frames, fps, playback order, speed).
import sys, os, json, glob
here = os.path.dirname(os.path.abspath(__file__))
for p in (os.path.join(here, 'pylib'),): sys.path.insert(0, p)
import numpy as np, OpenEXR
from PIL import Image, ImageFilter
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
SD, OD = argv[0], argv[1]; os.makedirs(OD, exist_ok=True)
MOVES = argv[2].split('+') if len(argv) > 2 else ['idle', 'walk', 'run', 'jump', 'press']
info = {}
for f in glob.glob(os.path.join(SD, f"spr_info_{os.environ.get('INFO', '*')}_*.json")):
    j = json.load(open(f)); info.setdefault('cams', {}).update(j['cams']); info.update({k: v for k, v in j.items() if k != 'cams'})
LINE = np.array([.17, .11, .08])

def read(path):
    f = OpenEXR.File(path, separate_channels=True); ch = {}
    for p in f.parts:
        for k, v in p.channels.items(): ch[k.split('ViewLayer.')[-1]] = np.asarray(v.pixels, np.float32)
    g = lambda n, c='RGB': np.stack([ch[f'{n}.{x}'] for x in c], -1)
    d = dict(a=ch['Combined.A'], col=g('Diffuse Color'), n=g('Normal', 'XYZ'), p=g('Position', 'XYZ'),
                ao=g('Ambient Occlusion')[..., 0], fs=ch.get('Freestyle.A', np.zeros_like(ch['Combined.A'])))
    if 'capa.R' in ch: d['capa'] = g('capa'); d['capb'] = g('capb')
    return d
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x*12.92, 1.055*x**(1/2.4) - .055)
def sstep(a, b, x): t = np.clip((x - a)/(b - a), 0, 1); return t*t*(3 - 2*t)
def box(a, r):
    p = np.pad(a, ((r + 1, r), (r + 1, r)) + ((0, 0),)*(a.ndim - 2), mode='edge'); c = p.cumsum(0).cumsum(1); k = 2*r + 1
    return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k])/(k*k)
def kuwahara(img, r):
    lum = img @ np.array([.3, .59, .11]); h = r//2 + 1
    m = box(img, h); l2 = box(lum[..., None]**2, h)[..., 0]; lm = box(lum[..., None], h)[..., 0]; var = l2 - lm*lm
    best = bv = None
    for dy in (-h, h):
        for dx in (-h, h):
            mm = np.roll(np.roll(m, dy, 0), dx, 1); vv = np.roll(np.roll(var, dy, 0), dx, 1)
            if best is None: best, bv = mm.copy(), vv.copy()
            else: s = vv < bv; best[s] = mm[s]; bv[s] = vv[s]
    return best
def blur(x, r): return np.asarray(Image.fromarray(np.clip(x*255, 0, 255).astype('uint8')).filter(ImageFilter.GaussianBlur(r))).astype(float)/255

def lines(d, D):
    # the drawn lines, from the passes: outside edge, one part in front of another, sharp folds (stands in for Freestyle)
    a = d['a']; m = a > .5; z = np.where(m, d['p'] @ D / np.maximum(a, 1e-3)*1.0, -9.0)      # metres towards the camera
    out = np.zeros_like(a)
    n = d['n'] / np.maximum(np.linalg.norm(d['n'], axis=-1, keepdims=True), 1e-6)
    for ax, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
        zb = np.roll(z, s_, ax); mb = np.roll(m, s_, ax)
        out = np.maximum(out, (m & ~mb) * 1.0)
        zf = np.roll(z, -s_, ax); jump = (z - zb) - np.clip(zf - z, -.03, .03)                   # not on a steep but smooth side
        out = np.maximum(out, (m & mb) * sstep(.014, .03, jump))
        out = np.maximum(out, (m & mb) * sstep(.28, .62, 1 - (n * np.roll(n, s_, ax)).sum(-1)) * .8)
    return np.clip(blur(out, .55) * 1.55, 0, 1)
def paint(d):
    a = np.clip(d['a'], 0, 1); cov = a > .5
    col = d['col'] / np.maximum(a, 1e-3)[..., None]                 # un-premultiply edge pixels
    ao = np.where(cov, d['ao'] / np.maximum(a, 1e-3), 1)
    ao = blur(np.clip(ao, 0, 1), 1.2)
    c = srgb(col * (.80 + .20*ao)[..., None])
    k = kuwahara(c, 2); c = np.where(cov[..., None], k*.7 + c*.3, c)
    g = c.mean(2, keepdims=True); c = np.clip(g + (c - g)*1.1, 0, 1)
    cs = srgb(col)
    gx = np.abs(np.diff(cs, axis=1, append=cs[:, -1:])).sum(2); gy = np.abs(np.diff(cs, axis=0, append=cs[-1:])).sum(2)
    seam = sstep(.10, .24, np.maximum(gx, gy)) * (a > .95)
    seam = blur(seam, .5)
    fs = np.clip(d['fs'], 0, 1)
    # silhouette line from alpha (Freestyle may be missing in cloud tests)
    sil = np.clip(a - blur(a, 1.0)*0 , 0, 1)
    edge = np.clip(np.maximum(np.abs(np.diff(a, axis=1, append=a[:, -1:])), np.abs(np.diff(a, axis=0, append=a[-1:]))), 0, 1)
    edge = blur(sstep(.2, .7, edge), .5) * (fs.max() < .01)
    ln = np.clip(np.maximum.reduce([fs*.92, seam*.65, edge*.8]), 0, 1)
    c = c*(1 - ln[..., None]) + LINE*ln[..., None]
    alpha = np.clip(np.maximum(a, fs*.9), 0, 1)
    return c, alpha

def down2(x, w=None):
    H, W = x.shape[:2]; x = x[:H//2*2, :W//2*2]
    if w is None: return x.reshape(H//2, 2, W//2, 2, *x.shape[2:]).mean((1, 3))
    w = w[:H//2*2, :W//2*2]; ww = w.reshape(H//2, 2, W//2, 2).sum((1, 3))
    s = (x * (w[..., None] if x.ndim == 3 else w)).reshape(H//2, 2, W//2, 2, *x.shape[2:]).sum((1, 3))
    return s / np.maximum(ww, 1e-6)[(...,) + ((None,) if x.ndim == 3 else ())]

FPS = {'idle': 8, 'walk': 12, 'run': 12, 'jump': 12, 'press': 12, 'kneelin': 16, 'kneel': 5, 'crouch': 12}
for _m in ('idle', 'walk', 'run', 'kneelin', 'kneel', 'crouch', 'press', 'jump'): FPS[_m + '_t'] = FPS[_m]
FPS.update(info.get('fps', {}))
def part_block(capa, capb, w):
    """2x2 -> 1 for the body-surface pass: angle from the averaged (cos, sin), height averaged, ids from the covered sample
    whose id is closest to a whole number (edge pixels mix two ids)."""
    H, W = w.shape; H2, W2 = H//2*2, W//2*2
    ca = capa[:H2, :W2]; cb = capb[:H2, :W2]; ww = w[:H2, :W2]
    def blocks(x): return x.reshape(H2//2, 2, W2//2, 2, *x.shape[2:]).swapaxes(1, 2).reshape(H2//2, W2//2, 4, *x.shape[2:])
    ca4 = blocks(ca); cb4 = blocks(cb); w4 = blocks(ww)
    ws = w4.sum(-1, keepdims=True) + 1e-6
    cs = (ca4[..., :2]*2 - 1)*w4[..., None]
    ang = np.arctan2(cs[..., 1].sum(-1), cs[..., 0].sum(-1))
    z = (ca4[..., 2]*w4).sum(-1)/ws[..., 0]
    pid = cb4[..., 0]*16; cid = cb4[..., 1]*16
    err = np.abs(pid - np.round(pid)) + np.abs(cid - np.round(cid)) + (w4 < .5)*10
    k = err.argmin(-1)[..., None]
    pi_ = np.take_along_axis(np.round(pid), k, -1)[..., 0]; ci_ = np.take_along_axis(np.round(cid), k, -1)[..., 0]
    cov = w4.max(-1) > .5
    R_ = np.where(cov, np.round((ang/(2*np.pi)) % 1.0*255), 0); G_ = np.where(cov, np.clip(np.round(z*255), 0, 255), 0)
    B_ = np.where(cov, np.clip(pi_, 0, 15)*16 + np.clip(ci_, 0, 15), 0)
    return np.stack([R_, G_, B_], -1).astype(np.uint8)
man = json.load(open(os.path.join(OD, 'sprites.json'))) if os.path.exists(os.path.join(OD, 'sprites.json')) else {}
RES0 = info.get('res', [304, 416]); PXM = RES0[1] / info.get('ortho', 2.6)        # render px per metre (160)
for mv in MOVES:
    RES = info.get('res_by_move', {}).get(mv, RES0)
    AX, AY = RES[0] / 2, RES[1] / 2 + 0.75 * PXM                                    # the feet point in the render
    import re
    files = sorted(f for f in glob.glob(os.path.join(SD, f'{mv}_*_*.exr')) if re.fullmatch(re.escape(mv) + r'_\d\d_\d\d\.exr', os.path.basename(f)))
    if not files: continue
    dirs = sorted({int(os.path.basename(f)[len(mv) + 1:len(mv) + 3]) for f in files}); nf = max(int(os.path.basename(f)[len(mv) + 4:len(mv) + 6]) for f in files) + 1
    cells = {}
    for d in dirs:
        cam = info['cams'][str(d)]; Rm = np.array([cam['R'], cam['U'], cam['D']])
        for i in range(nf):
            fn = os.path.join(SD, f'{mv}_{d:02d}_{i:02d}.exr')
            if not os.path.exists(fn): continue
            e = read(fn)
            if e['fs'].max() < .01: e['fs'] = lines(e, Rm[2])
            c, al = paint(e)
            nc = e['n'] @ Rm.T; nc /= np.maximum(np.linalg.norm(nc, axis=-1, keepdims=True), 1e-6)
            h = e['p'][..., 2] + 0.024
            cells[(d, i)] = (c, al, nc, h, np.clip(e['a'], 0, 1)) + ((e['capa'], e['capb']) if 'capa' in e else ())
            print('painted', mv, d, i, flush=True)
    # one crop box for the whole move (all facings), so every frame shares the same anchor
    m = np.zeros(next(iter(cells.values()))[1].shape, bool)
    for v in cells.values(): m |= v[1] > .02
    ys, xs = np.nonzero(m); y0, y1, x0, x1 = ys.min() - 4, ys.max() + 5, xs.min() - 4, xs.max() + 5
    Hh, Ww = m.shape; print('BBOX', mv, ys.min(), ys.max(), xs.min(), xs.max(), 'clipped_top' if ys.min() == 0 else '', flush=True)
    y0, x0 = max(y0, 0), max(x0, 0); y1, x1 = min(y1, Hh), min(x1, Ww)
    y0 -= y0 % 2; x0 -= x0 % 2; y1 -= (y1 - y0) % 2; x1 -= (x1 - x0) % 2
    cw, ch = (x1 - x0)//2, (y1 - y0)//2
    sets = {'8': [d for d in dirs if d % 2 == 0], 'x16': [d for d in dirs if d % 2 == 1]}
    entry = dict(cw=int(cw), ch=int(ch), ax=float((AX - x0)/2), ay=float((AY - y0)/2), n=int(nf), fps=FPS.get(mv, 12), pxm=PXM/2, sets={})
    for sk, ds in sets.items():
        if not ds: continue
        C = np.zeros((ch*len(ds), cw*nf, 4), np.uint8); N = np.zeros((ch*len(ds), cw*nf, 3), np.uint8)
        PP = np.zeros((ch*len(ds), cw*nf, 3), np.uint8); has_p = False
        for r, d in enumerate(ds):
            for i in range(nf):
                if (d, i) not in cells: continue
                cl = [v[y0:y1, x0:x1] for v in cells[(d, i)]]; c, al, nc, h, a0 = cl[:5]
                if len(cl) > 5:
                    PP[r*ch:(r+1)*ch, i*cw:(i+1)*cw] = part_block(cl[5], cl[6], a0); has_p = True
                al2 = down2(al); c2 = down2(c, al + 1e-4); w = (a0 > .5).astype(float)
                n2 = down2(nc, w + 1e-6); h2 = down2(h, w + 1e-6)
                q = np.clip((h2 + .5) / 3.0, 0, 1) * 65535
                C[r*ch:(r+1)*ch, i*cw:(i+1)*cw] = np.concatenate([np.clip(c2*255 + .5, 0, 255), np.clip(al2*255 + .5, 0, 255)[..., None]], -1).astype(np.uint8)
                N[r*ch:(r+1)*ch, i*cw:(i+1)*cw] = np.stack([np.clip(n2[..., 0]*127.5 + 127.5, 0, 255), np.clip(n2[..., 1]*127.5 + 127.5, 0, 255),
                                                             np.clip(np.round(q/257), 0, 255)], -1).astype(np.uint8)
        Image.fromarray(C, 'RGBA').save(os.path.join(OD, f'{mv}_{sk}_c.png'), optimize=True)
        Image.fromarray(N, 'RGB').save(os.path.join(OD, f'{mv}_{sk}_n.png'), optimize=True)
        if has_p: Image.fromarray(PP, 'RGB').save(os.path.join(OD, f'{mv}_{sk}_p.png'), optimize=True)
        entry['sets'][sk] = ds
    old = man.get(mv, {}).get('sets', {}); old.update(entry['sets']); entry['sets'] = old
    man[mv] = entry
    json.dump(man, open(os.path.join(OD, 'sprites.json'), 'w'), indent=1)
    print('PACKED', mv, entry, flush=True)
print('PACK DONE', flush=True)
