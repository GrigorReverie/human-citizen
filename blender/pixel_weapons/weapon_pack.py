# Paint, pack and install one look's weapon sheets: people/captain/guns/<weapon>/<look>/
#   g_<move>_8_c/_n(/_p).png  the person with the weapon in hand      h_<move>_8_c/_n.png  the holster layer
#   b_<move> (weaponspr's plain moves) go to people/captain/<look>/ in place of the look's own
#   sprites.json              cells as the other sheets, plus "muzzle": [[right, ahead, up, dir right, ahead, up] per frame]
#   python -I weapon_pack.py <render dir> <look> <weapon> [g|h]
# The painter is the captain's own (sprpack.py from the shared library); only the ink lines come from the depth pass.
import sys, os, json, glob, shutil
import numpy as np
from PIL import Image
SD, LOOK, WEAPON = sys.argv[1:4]
SRC = os.environ.get('SPRPACK', '/tmp/cap/sprpack.py')
G = f'/home/user/human-citizen/godot-game/game/people/captain/guns/{WEAPON}/{LOOK}'
PK = f'/tmp/gunpk/{WEAPON}_{LOOK}'; shutil.rmtree(PK, ignore_errors=True); os.makedirs(PK); os.makedirs(G, exist_ok=True)
import re
moves = sorted({re.sub(r'_\d\d_\d\d\.exr$', '', os.path.basename(f)) for f in glob.glob(SD + '/*.exr')})
if len(sys.argv) > 4 and sys.argv[4] != 'gh': moves = [m for m in moves if m.startswith(sys.argv[4] + '_')]
sys.argv = ['x', '--', SD, PK, '+'.join(moves)]
src = open(SRC).read().replace('os.path.dirname(os.path.abspath(__file__))', "'/tmp/cap'")
a_ = src.index("            e = read(fn); c, al = paint(e)"); b_ = src.index("            print('painted'")
src = src[:a_] + "            cells[(d, i)] = cell(read(fn), Rm)\n" + src[b_:]
def cell(e, Rm, m=14):
    """one frame painted; only the part of the picture the person (or the holster) fills is worked on"""
    H, W = e['a'].shape; ys, xs = np.nonzero(e['a'] > .001)
    full = [np.zeros((H, W, 3)), np.zeros((H, W)), np.zeros((H, W, 3)), np.zeros((H, W)), np.zeros((H, W))] + ([np.zeros((H, W, 3)), np.zeros((H, W, 3))] if 'capa' in e else [])
    if len(ys) == 0: return tuple(full)
    y0, y1, x0, x1 = max(ys.min() - m, 0), min(ys.max() + m, H), max(xs.min() - m, 0), min(xs.max() + m, W)
    q = {k: v[y0:y1, x0:x1] for k, v in e.items()}
    q['fs'] = ink(q, Rm[2], H > 350); c, al = paint(q)
    nc = q['n'] @ Rm.T; nc = nc/np.maximum(np.linalg.norm(nc, axis=-1, keepdims=True), 1e-6)
    part = [c, al, nc, q['p'][..., 2] + 0.024, np.clip(q['a'], 0, 1)] + ([q['capa'], q['capb']] if 'capa' in e else [])
    for f, v in zip(full, part): f[y0:y1, x0:x1] = v
    return tuple(full)
def ink(d, D, big, step=.016):
    """outer edge + depth steps, softened to the width Freestyle drew them"""
    a = np.clip(d['a'], 0, 1); cov = a > .5
    z = np.where(cov, (d['p'] / np.maximum(a, 1e-3)[..., None]) @ D, -9.)
    e = np.zeros(a.shape)
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        bend = np.abs(np.roll(z, (-dy, -dx), (0, 1)) + np.roll(z, (dy, dx), (0, 1)) - 2*z)
        both = cov & np.roll(cov, (-dy, -dx), (0, 1))
        e = np.maximum(e, np.where(both & (bend > step), 1. if dy*dx == 0 else .7, 0))
    e = np.maximum(e, (cov ^ (blur(cov.astype(float), .8) > .75))*1.)
    if big:
        e = np.maximum(e, np.roll(e, 1, 1)*.55); e = np.maximum(e, np.roll(e, 1, 0)*.55)
        return np.clip(blur(e, .6)*1.5, 0, 1)
    return np.clip(blur(e, .6)*1.05, 0, 1)
import io, contextlib
with contextlib.redirect_stdout(io.StringIO()): exec(compile(src, 'sprpack', 'exec'))
IMP = open('/tmp/cap/install.py').read().split("IMP = '''")[1].split("'''")[0]
def half(a, w=None):
    H, W = a.shape[:2]; H2, W2 = (H + 1)//2, (W + 1)//2
    a = np.pad(a, ((0, H2*2 - H), (0, W2*2 - W), (0, 0)), mode='edge').astype(np.float32)
    return a.reshape(H2, 2, W2, 2, -1)
man = json.load(open(PK + '/sprites.json')); muz = {}
for f in glob.glob(SD + '/muzzle_*.json'): muz.update(json.load(open(f)))
def book(d): return json.load(open(d + '/sprites.json')) if os.path.exists(d + '/sprites.json') else {}
old = book(G); BASE = f'/home/user/human-citizen/godot-game/game/people/captain/{LOOK}'; base = book(BASE); GUNS = G
for mv in moves:
    c = half(np.asarray(Image.open(f'{PK}/{mv}_8_c.png'))); a = c[..., 3:4]/255
    a2 = a.mean((1, 3)); rgb = (c[..., :3]*a).mean((1, 3))/np.maximum(a2, 1e-4)
    out = dict(c=Image.fromarray(np.concatenate([np.clip(rgb, 0, 255), np.clip(a2*255, 0, 255)], -1).astype(np.uint8), 'RGBA'))
    n = Image.fromarray(np.clip(np.round(half(np.asarray(Image.open(f'{PK}/{mv}_8_n.png'))).mean((1, 3))), 0, 255).astype(np.uint8), 'RGB')
    n = n.resize(((n.width + 1)//2, (n.height + 1)//2), Image.BILINEAR)                     # phone memory: a quarter, the light reads the same
    out['n'] = n
    if os.path.exists(f'{PK}/{mv}_8_p.png') and mv.startswith('g_') and LOOK == 'captain':          # only his own clothes wear dirt and the raiders' colours
        p = np.ascontiguousarray(np.asarray(Image.open(f'{PK}/{mv}_8_p.png'))[::2, ::2]).copy(); p[..., 0] = (p[..., 0].astype(np.int32) + 128) % 256
        out['p'] = Image.fromarray(p, 'RGB')
    G = BASE if mv.startswith('b_') else GUNS; sub = LOOK if G == BASE else f'guns/{WEAPON}/{LOOK}'; nm = mv[2:] if G == BASE else mv
    for k, im in out.items():
        f = f'{nm}_8_{k}.png'; im.save(f'{G}/{f}', optimize=True)
        t = IMP.replace('res://people/captain/{f}', f'res://people/captain/{sub}/{f}').format(f=f, mode=1 if k == 'c' else 0, q=0.8 if k == 'c' else 0.7, fab='true' if k == 'c' else 'false')
        imp = f'{G}/{f}.import'
        if os.path.exists(imp):
            for line in open(imp).read().splitlines():
                if line.startswith('uid='): t = t.replace('type="CompressedTexture2D"\n', 'type="CompressedTexture2D"\n' + line + '\n')
        open(imp, 'w').write(t)
    e = man[mv]
    if mv.startswith('g_'): e['muzzle'] = [muz[f'{mv}:{i}'] for i in range(e['n']) if f'{mv}:{i}' in muz]
    if G == BASE: base[nm] = e
    else: old[mv] = e
json.dump(old, open(GUNS + '/sprites.json', 'w'), separators=(',', ':'))
if any(m.startswith('h_') for m in moves):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from tighten import tighten
    tighten(GUNS)
if any(m.startswith('b_') for m in moves): json.dump(base, open(BASE + '/sprites.json', 'w'), indent=1)
print('INSTALLED', LOOK, len(moves), 'sheets', round(sum(os.path.getsize(f) for f in glob.glob(GUNS + '/*.png'))/1e6, 2), 'MB', flush=True)
