"""The ore rocks of Version 3 (2027-01-01, Grigor: "implement it after that into the game"): the game's own boulders with ore
in them, drawn into one small atlas with its normal + height pictures. Three grades each: 1 pale crumbly stone, 2 dense
red-brown stone, 3 dark glassy stone with a bright vein. Before it is found a deposit stands there as the plain boulder.
  python3 blender/pixel_ore/ore.py        (writes godot-game/game/pixel/ore/)"""
import json, math, os
import numpy as np
from PIL import Image

P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot-game/game/pixel/')
OUT = P + 'ore/'
MPP = 0.06
LIB = {}
SHEET = {}
for f in ('atlas/pieces.json', 'town/town_pieces.json'):
    d = json.load(open(P + f))
    LIB.update(d['pieces'])
    SHEET.update(d['atlases'])
res = lambda p: P + p.replace('res://pixel/', '')
IMG = {}


def cut(name):
    d = LIB[name]
    a = d['atlas']
    if a not in IMG:
        IMG[a] = (Image.open(res(SHEET[a]['col'])).convert('RGBA'), Image.open(res(SHEET[a]['nh'])).convert('RGBA'))
    x, y, w, h = d['rect']
    return [i.crop((x, y, x + w, y + h)) for i in IMG[a]], d


def epx(a):
    """Scale2x: twice as big with clean steps instead of doubled dots"""
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), 'edge')
    c, u, d, l, r = p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    eq = lambda s, t: (np.abs(s.astype(int) - t.astype(int)).sum(-1) < 30)
    o = np.repeat(np.repeat(a, 2, 0), 2, 1).copy()
    for (i, j, s, t, v, w) in ((0, 0, u, l, d, r), (0, 1, u, r, d, l), (1, 0, d, l, u, r), (1, 1, d, r, u, l)):
        m = eq(s, t) & ~eq(s, v) & ~eq(t, w)
        o[i::2, j::2][m] = s[m]
    return o


def fit(name, width, flip=False):
    """the boulder, so wide (metres) that its opaque part measures width"""
    (col, nh), d = cut(name)
    bb = col.getbbox()
    col, nh = col.crop(bb), nh.crop(bb)
    w = round(width / MPP)
    h = round(w * col.height / col.width)
    c = Image.fromarray(epx(epx(np.asarray(col)))).resize((w, h), Image.NEAREST)
    n = nh.resize((w, h), Image.BILINEAR)
    a = np.asarray(c).copy()
    a[..., 3] = np.where(a[..., 3] > 120, 255, 0)
    k = w / col.width
    ax = (d['anchor'][0] - bb[0]) * k
    ay = (d['anchor'][1] - bb[1]) * k
    b = np.asarray(n).copy()
    if flip:
        a, b = a[:, ::-1].copy(), b[:, ::-1].copy()
        b[..., 0] = 255 - b[..., 0]
        ax = w - ax
    return {'col': a, 'nh': b, 'anchor': [ax, ay], 'd': d, 'k': k * MPP / d['m_per_px'], 'flip': flip}


def specks(r, cols, n, seed, tint):
    a = r['col']
    g = np.random.default_rng(seed)
    H, W = a.shape[:2]
    lum = a[..., :3].mean(-1)
    a[..., :3] = (a[..., :3] * .35 + lum[..., None] * np.array(tint) * .65).clip(0, 255)

    def dot(x, y, c, s):
        for i in range(s):
            for j in range(max(1, s - 1)):
                X, Y = x + i, y + j
                if 0 <= X < W and 0 <= Y < H and a[Y, X, 3] > 0 and lum[Y, X] > 45:
                    a[Y, X, :3] = np.array(c) * (0.72 + .28 * lum[Y, X] / 190)
    for s in range(3):
        y = H * (.3 + .2 * s) + g.uniform(-2, 2)
        ph = g.uniform(0, 6)
        for x in range(W):
            if math.sin(x / 5 + ph) > -.35:
                dot(x, int(y + math.sin(x / 7 + ph) * H * .07 - (x - W / 2) * .12), cols[(x // 4 + s) % len(cols)], 2)
    for _ in range(n):
        dot(int(g.integers(1, W - 1)), int(g.integers(1, H - 1)), cols[g.integers(len(cols))], int(g.integers(2, 5)))
    return r


def crystals(r, seed, n, hmax):
    up = 8
    a = np.pad(r['col'], ((up, 0), (0, 0), (0, 0)))
    b = np.pad(r['nh'], ((up, 0), (0, 0), (0, 0)))
    r['anchor'][1] += up
    g = np.random.default_rng(seed)
    H, W = a.shape[:2]
    for y, x in sorted((H * g.uniform(.45, .8), W * g.uniform(.28, .72)) for _ in range(n)):
        h = int(g.integers(6, hmax))
        ln = g.uniform(-.45, .45)
        for k in range(h):
            w = 2 if k < h - 2 else 1
            for d in range(-w, w + 1):
                X, Y = int(x + ln * k + d), int(y - k)
                if 0 <= X < W and 0 <= Y < H:
                    a[Y, X] = ((232, 200, 250), (196, 146, 232), (150, 92, 200), (104, 60, 150), (104, 60, 150))[min(4, d + w)] + (255,)
                    f = int(y)
                    src = b[min(H - 1, f), min(W - 1, max(0, int(x)))]
                    b[Y, X] = (128 + d * 34, 150, min(255, int(src[2]) + k * 3), 255)
    r['col'], r['nh'] = a, b
    return r


def crust(r):
    """rock salt: the same faces, washed white, its flats brighter than its cracks"""
    a = r['col']
    l = a[..., :3].astype('f4').mean(-1)
    hi = np.percentile(l[a[..., 3] > 0], 92)
    v = (np.clip(l / hi, 0, 1.15) ** .62)[..., None]
    a[..., :3] = (v * np.array((232, 224, 210)) + (1 - np.clip(v, 0, 1)) * np.array((120, 84, 76)) * .7).clip(0, 250)


def grade(r, g, salt):
    a = r['col'].copy()
    c = a[..., :3].astype('f4')
    lum = c.mean(-1, keepdims=True)
    R, G, B = c[..., 0], c[..., 1], c[..., 2]
    vein = ((G > R + 8) | (B > G + 25) | ((R > G * 1.75) & (R > 90))) & (a[..., 3] > 0) & (not salt)
    t = {1: (1.0, .86, .66, .9), 2: (1, .98, .94, 1.0), 3: (.86, .96, 1.1, 1.04)}[g] if salt else {1: (1.16, 1.06, .92, 1.05), 2: (1.0, .86, .78, .84), 3: (.74, .80, 1.0, .62)}[g]
    k = {1: .25, 2: .45, 3: .85}[g]
    o = (c * (1 - k) + lum * k) * np.array(t[:3]) * t[3]
    if g == 3:
        o = np.where(lum > 118, o * 1.38, o * .88)
    v = c * {1: .8, 2: 1.05, 3: 1.45}[g] + (18 if g == 3 else 0)
    if g == 1:
        v = v * .6 + o * .4
    a[..., :3] = np.where(vein[..., None], v, o).clip(0, 255)
    return a


IR = [(150, 58, 38), (190, 84, 48), (120, 44, 34)]
CU = [(70, 168, 134), (104, 196, 158), (52, 128, 108)]
SRC = [('iron', 's', 'rock_cluster', 3.2), ('iron', 'm', 'rock_cluster', 4.6), ('iron', 'b', 'boulder_cracked', 6.2),
       ('copper', 's', 'split_rock', 3.0), ('copper', 'm', 'split_rock', 4.4), ('copper', 'b', 'boulder_cracked', 5.8),
       ('crystal', 's', 'rock_cleft', 3.0), ('crystal', 'm', 'rock_cleft', 4.3),
       ('salt', 's', 'rock_cleft', 2.8), ('salt', 'm', 'rock_cluster', 4.2), ('salt', 'b', 'boulder_cracked', 5.6)]


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = []
    for ore, sz, base, w in SRC:
        r = fit(base, w, ore == 'copper' and sz == 'b' or ore == 'salt' and sz != 's')
        n = {'s': 26, 'm': 52, 'b': 90}[sz]
        if ore == 'iron':
            specks(r, IR, n, 3, (.86, .72, .68))
        elif ore == 'copper':
            specks(r, CU, n, 4, (1.0, .86, .7))
        elif ore == 'salt':
            crust(r)
        elif ore == 'crystal':
            crystals(r, 5, 9 if sz == 's' else 13, 12 if sz == 's' else 17)
        for g in (1, 2, 3):
            rows.append((f'ore_{ore}_{sz}{g}', grade(r, g, ore == 'salt'), r, ore, sz, g, base))
    rows.sort(key=lambda t: -t[1].shape[0])
    W = 512
    x = y = rh = 2
    at = {}
    for t in rows:
        h, w = t[1].shape[:2]
        if x + w + 2 > W:
            x = 2
            y += rh + 2
            rh = 0
        at[t[0]] = (x, y)
        x += w + 2
        rh = max(rh, h)
    H = (y + rh + 2 + 3) // 4 * 4
    col = np.zeros((H, W, 4), 'u1')
    nh = np.zeros((H, W, 4), 'u1')
    nh[...] = (128, 128, 0, 255)
    pieces = {}
    for name, c, r, ore, sz, g, base in rows:
        X, Y = at[name]
        h, w = c.shape[:2]
        col[Y:Y + h, X:X + w] = c
        nh[Y:Y + h, X:X + w] = r['nh']
        d, k = r['d'], r['k']
        real = d.get('real_h', d['height_m'])
        e = {'kind': 'rock', 'biomes': d['biomes'], 'tech': 'natural', 'wear': 'new', 'mechanics': ['cover', 'mine'], 'sway': 0,
             'size_m': [round(w * MPP, 2), round(h * MPP, 2)], 'height_m': round(d['height_m'] * k, 2), 'footprint_r': round(d['footprint_r'] * k, 2),
             'tint_slots': [], 'states': {}, 'm_per_px': MPP, 'anchor': [round(v, 1) for v in r['anchor']], 'source': 'blender/pixel_ore/ore.py',
             'atlas': 'ore', 'rect': [X, Y, w, h], 'body': ['rock', .72, round(min(h * MPP * .7, 2.4), 2)]}
        if 'top' in d:
            tp = json.loads(json.dumps(d['top']))
            tp['range'] = round(tp['range'] * k, 2)
            tp['size'] = [round(s * k, 2) for s in tp['size']]
            e['top'] = tp
        pieces[name] = e
    Image.fromarray(col).save(OUT + 'ore_col.png', optimize=True)
    Image.fromarray(nh).save(OUT + 'ore_nh.png', optimize=True)
    json.dump({'atlases': {'ore': {'col': 'res://pixel/ore/ore_col.png', 'nh': 'res://pixel/ore/ore_nh.png', 'size': [W, H]}}, 'pieces': pieces},
              open(OUT + 'ore.json', 'w'), separators=(',', ':'))
    print(W, H, len(pieces), {k: (v['size_m'], v['height_m'], v['anchor']) for k, v in pieces.items() if k.endswith('1')})


main()
