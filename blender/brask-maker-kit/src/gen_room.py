"""Prototype interior generator: composes a room from Brask maker kit sprites (fixed camera, origin-pixel snapping).
python3 gen_room.py <render_dir> <out.png> [spec.json]
Sprite lookup: <render_dir>/<module>__<view>/<module>__<view>_painted.png, else quick.png. Aliases from kit.json."""
import sys, os, json, math
import numpy as np
from PIL import Image

FWD = np.array([-.579, .579, -.574])
FT, SKIN = .1, .34

DEMO = dict(
    name='Cabin against the starboard hull (4F x 3F)', nx=4, ny=3,
    far_right=dict(kind='hull', mods=['H_plain', 'H_porthole', 'H_svc_PWR', 'H_locker']),
    far_left=dict(kind='flat', mods=['F_screen', 'O_pdoor_open', 'F_svc_CLN']),
    near_right=dict(kind='flat', mods=['F_plain', 'O_cabin', 'F_vent', 'F_plain']),
    near_left=dict(kind='flat', mods=['F_plain', 'O_hatch', 'F_plain']),
    floor={'default': 'G_plate', '0,0': 'G_grate', '1,0': 'G_grate', '2,0': 'G_grate', '3,0': 'G_grate', '2,2': 'G_liftout', '0,2': 'G_hatch'},
)

class Kit:
    def __init__(self, d):
        self.d = d; self.cache = {}
        kj = os.path.join(d, 'kit.json')
        self.alias = {}
        if os.path.exists(kj):
            for k, e in json.load(open(kj))['modules'].items():
                for v, tgt in e.get('alias', {}).items(): self.alias[k + '__' + v] = tgt
    def get(self, mod, view):
        n = mod + '__' + view
        n = self.alias.get(n, n)
        if n in self.cache: return self.cache[n]
        dd = os.path.join(self.d, n)
        p = os.path.join(dd, n + '_painted.png')
        if not os.path.exists(p): p = os.path.join(dd, 'quick.png')
        if not os.path.exists(p): p = os.path.join(dd, 'beauty.png')
        info = json.load(open(os.path.join(dd, 'info.json')))
        im = Image.open(p).convert('RGBA')
        self.cache[n] = (im, info); return self.cache[n]

def layout(spec):
    """-> list of (module, view, world origin, sort point). World: room x 0..nx*1.5, y -ny*1.5..0, floor z 0."""
    nx, ny = spec['nx'], spec['ny']; X, Y = nx * 1.5, -ny * 1.5
    items = []
    fl = spec['floor']
    for i in range(nx):
        for j in range(ny):
            mod = fl.get(f'{i},{j}', fl['default']); c = (.75 + 1.5 * i, -.75 - 1.5 * j, 0)
            items.append((0, mod, 'TOP', c, c))
    fr = spec['far_right']
    for i, mod in enumerate(fr['mods']):
        c = (.75 + 1.5 * i, 0, 0); items.append((1, mod, 'FR', c, (c[0], .2, 1.2)))
    for j, mod in enumerate(spec['far_left']['mods']):
        c = (0, -.75 - 1.5 * j, 0); items.append((1, mod, 'FL', c, (-.2, c[1], 1.2)))
    items.append((1, 'C_corner', 'FR', (0, 0, 0), (-.1, .1, 1.3)))
    # close the open ends of the far runs (rib / post on the last seam)
    endr = 'H_rib' if fr['kind'] == 'hull' else 'F_post'
    items.append((1, endr, 'FR', (X, 0, 0), (X, .2, 1.2)))
    endl = 'H_rib' if spec['far_left']['kind'] == 'hull' else 'F_post'
    items.append((1, endl, 'FL', (0, Y, 0), (-.2, Y, 1.2)))
    nr = spec['near_right']
    for i, mod in enumerate(nr['mods']):
        if nr['kind'] == 'flat':
            c = (.75 + 1.5 * i, Y - FT, 0); v = 'FRc'
        else:
            c = (.75 + 1.5 * i, Y, 0); v = 'NRc'
        items.append((2, mod, v, c, (c[0], Y, .5)))
    nl = spec['near_left']
    for j, mod in enumerate(nl['mods']):
        if nl['kind'] == 'flat':
            c = (X + FT, -.75 - 1.5 * j, 0); v = 'FLc'
        else:
            c = (X, -.75 - 1.5 * j, 0); v = 'NLc'
        items.append((2, mod, v, c, (X, c[1], .5)))
    return items

def compose(kit, spec, out, pad=60):
    items = layout(spec)
    im0, info0 = kit.get(items[0][1], items[0][2])
    R = np.array(info0['R']); right, up = R[0], R[1]; ppm = info0['ppm']
    def scr(p): p = np.array(p, float); return np.array([p @ right * ppm, -(p @ up) * ppm])
    placed = []
    for layer, mod, view, c, sp in items:
        im, info = kit.get(mod, view)
        o = scr(c) - np.array(info['origin_px'])
        placed.append((layer, -float(FWD @ np.array(sp)), mod, view, im, o))
    xs = [p[5][0] for p in placed] + [p[5][0] + p[4].width for p in placed]
    ys = [p[5][1] for p in placed] + [p[5][1] + p[4].height for p in placed]
    x0, y0 = min(xs) - pad, min(ys) - pad
    can = Image.new('RGBA', (int(max(xs) - x0 + pad), int(max(ys) - y0 + pad)), (0, 0, 0, 0))
    placed.sort(key=lambda p: (p[0], p[1]))
    for layer, d, mod, view, im, o in placed:
        can.alpha_composite(im, (int(round(o[0] - x0)), int(round(o[1] - y0))))
    bg = Image.new('RGBA', can.size, (38, 36, 44, 255)); bg.alpha_composite(can)
    # trim empty margins
    a = np.array(can)[..., 3]; ys_, xs_ = np.nonzero(a > 8)
    box = (max(0, xs_.min() - pad), max(0, ys_.min() - pad), min(can.width, xs_.max() + pad), min(can.height, ys_.max() + pad))
    bg.crop(box).convert('RGB').save(out, quality=92)
    return [dict(mod=p[2], view=p[3]) for p in placed]

if __name__ == '__main__':
    kit = Kit(sys.argv[1])
    spec = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else DEMO
    used = compose(kit, spec, sys.argv[2])
    print(len(used), 'sprites')
