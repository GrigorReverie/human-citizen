"""The great rocks of the red desert: the Anvil (a fluted mesa on a banded skirt), a stone arch, a balanced rock, a piece of
cliff. One way to make any standing rock: a rough solid (add and take away round shapes), then what rock does everywhere:
beds lie in it, joints stand in it, blocks break off along both. Another world's rock is another solid and other colours;
what it is made of and what lies on it can also be laid on in the game, without a new drawing (PieceLooks.STONES, COVERS).

  python3 blender/pixel_lands/landmarks.py <out dir> [name ...]            cells at the game's dot size
  FINE=1 python3 ...                                                       three times finer (colour only)
  python3 blender/pixel_lands/landmarks.py <out dir> mesa_butte~7          another rock of the same family (any number)
  python3 blender/pixel_lands/landmarks.py pack <cells dir>                puts them in the desert atlas, in their old places
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
GAME = os.path.normpath(os.path.join(HERE, "../../godot-game/game"))


KIN = [0]          # which of the family: 0 = the one in the game


# ---------------------------------------------------------------- numbers that vary smoothly, and cells
def vnoise(x, y, z, seed):
    """smooth noise, -1..1"""
    seed = seed + KIN[0] * 977
    def h(i, j, k):
        n = (i * 374761393 + j * 668265263 + k * 1274126177 + seed * 974711) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float32) / 32767.5 - 1.0
    xi, yi, zi = (np.floor(q).astype(np.int64) for q in (x, y, z))
    fx, fy, fz = ((q - qi).astype(np.float32) for q, qi in ((x, xi), (y, yi), (z, zi)))
    fx, fy, fz = (f * f * (3 - 2 * f) for f in (fx, fy, fz))
    out = 0.0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
                out = out + w * h(xi + a, yi + b, zi + c)
    return out


def rnd(i, seed):
    n = (i.astype(np.int64) * 2654435761 + seed * 97531) & 0xFFFFFFFF
    n = ((n ^ (n >> 15)) * 2246822519) & 0xFFFFFFFF
    return ((n ^ (n >> 13)) & 0xFFFF).astype(np.float32) / 65535.0


def cells(P, size, seed, flat=None):
    """(which block a point is in, how far from the block's edge in m, the block's middle); flat = only two of its coordinates"""
    from scipy.spatial import cKDTree
    Q = P if flat is None else P[:, flat]
    lo, hi = Q.min(0) - size * 2, Q.max(0) + size * 2
    g = np.meshgrid(*[np.arange(a, b, size) for a, b in zip(lo, hi)], indexing="ij")
    c = np.stack([q.ravel() for q in g], 1)
    c = c + np.random.default_rng(seed).uniform(-0.45, 0.45, c.shape) * size
    d, i = cKDTree(c).query(Q, k=2, workers=-1)
    return i[:, 0], ((d[:, 1] - d[:, 0]) * 0.5).astype(np.float32), c[i[:, 0]]


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def ell(x, y, z, c, r):
    q = np.sqrt(((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2)
    return (q - 1.0) * min(r)


def box(x, y, z, c, r, e=0.5):
    """a block with worn edges; c = the middle of its foot"""
    q = [np.abs(x - c[0]) - r[0] + e, np.abs(y - c[1]) - r[1] + e, np.abs(z - c[2] - r[2]) - r[2] + e]
    out = np.sqrt(sum(np.maximum(k, 0) ** 2 for k in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - e
    return out


def skin(P, d, seed, bed, joint, block, crack=0.5, foot=None):
    """rock's own marks on a solid's distance d: beds (m, how far ledges stand out), joints (m apart, how far the columns stand
    in and out), blocks (m, how far); foot = (from, to, share): the columns fade out downwards between two heights"""
    x, y, z = P.T
    w = vnoise(x / 9, y / 9, z / 9, seed + 1)
    zz = z + w * bed[0] * 0.5
    # beds of uneven height, each standing out or falling back by its own share, its lower edge worn under
    e = np.cumsum(np.random.default_rng(seed).uniform(0.45, 1.6, 200)) * bed[0] - 8.0
    k = np.searchsorted(e, zz)
    t = (zz - e[np.clip(k - 1, 0, 199)]) / np.maximum(e[np.clip(k, 0, 199)] - e[np.clip(k - 1, 0, 199)], 1e-3)
    d = d - bed[1] * ((rnd(k, seed) - 0.5) * 1.3 - 0.55 * np.exp(-t * 7.0))
    if joint:
        i, g, _ = cells(P + np.stack([w, vnoise(x / 7, y / 7, z / 11, seed + 2), w], 1) * joint[0] * 0.16, joint[0], seed + 3, [0, 1])
        k = joint[1] * (1.0 if foot is None else foot[2] + (1 - foot[2]) * np.clip((z - foot[0]) / (foot[1] - foot[0]), 0, 1))
        d = d - k * (rnd(i, seed + 4) - 0.5) + k * 1.15 * np.exp(-(g / (0.13 + 0.04 * joint[0])) ** 1.15)
    if block:
        Q = P / np.array([1.0, 1.0, 0.75])
        W = Q + np.stack([vnoise(x / 2.5, y / 2.5, z / 2.5, seed + 5 + q) for q in range(3)], 1) * block[0] * 0.14
        i, g, c = cells(W, block[0], seed + 6)
        # (each block's face is a plane of its own, a little askew)
        for q in range(3):
            d = d - (rnd(i, seed + 20 + q) - 0.5) * (W[:, q] - c[:, q]) * 0.34
        d = d - block[1] * (rnd(i, seed + 7) - 0.5) + block[1] * crack * np.exp(-(g / 0.10))
    d = d + 0.10 * vnoise(x * 1.1, y * 1.1, z * 1.5, seed + 9) + 0.045 * vnoise(x * 2.6, y * 2.6, z * 3.1, seed + 10)
    return d


# ---------------------------------------------------------------- the solids (x = right, y = away, z = up, metres)
def anvil(x, y, z):
    a = np.arctan2(y * 1.35, x)
    r = np.sqrt(x * x + (y * 1.35) ** 2)
    H = 38.0
    wob = vnoise(np.cos(a) * 1.7, np.sin(a) * 1.7, z * 0.03, 5) * 1.3 + vnoise(np.cos(a) * 4, np.sin(a) * 4, z * 0.02, 6) * 0.7
    cliff = np.maximum(r - (12.6 + (H - z) * 0.085 + wob), z - H - 0.9 * vnoise(x / 5, y / 5, 0 * z, 7))
    # the skirt: steep under the cliff, running out flat; gullies in it widen downwards
    t = np.clip(z / 22.0, 0, 1.2)
    R = 14.0 + 13.6 * np.clip(1 - t, 0, 1) ** 1.55
    g = np.abs(vnoise(np.cos(a) * 3.1, np.sin(a) * 3.1, 0 * z + 3.3, 8))
    R = R - (1 - np.clip(g * 4.2, 0, 1)) * 3.0 * np.clip(1 - t, 0, 1) ** 0.6 + wob * 0.8
    skirt = np.maximum((r - R) * 0.72, z - 22.5)
    return np.minimum(cliff, skirt)


def arch(x, y, z):
    # a bent beam, thicker at its feet, on stepped blocks
    a = np.arctan2(z + 1.0, x * 1.02)
    R = np.hypot(x * 1.02, (z + 1.0) * 0.86)
    th = 2.55 + 2.0 * np.abs(np.cos(a)) ** 2.2 + 0.5 * vnoise(a * 2.2, 0 * a, 0 * a, 3)
    dp = 2.7 + 1.9 * np.abs(np.cos(a)) ** 2 + 0.5 * vnoise(a * 1.9, 0 * a + 4, 0 * a, 4)
    d = (np.hypot((R - 14.4) / th, y / dp) - 1.0) * 2.5
    d = np.maximum(d, -z - 3)
    for s, c, r in ((1, (16.6, -1.2, -1), (2.5, 3.0, 3.1)), (1, (13.1, -2.6, -1), (1.9, 1.9, 1.9)), (1, (17.9, 1.8, -1), (1.7, 2.2, 2.2)), (1, (15.2, 1.2, -1), (3.0, 3.0, 4.6)),
                    (1, (-16.2, -0.8, -1), (2.7, 3.2, 3.5)), (1, (-13.3, -2.9, -1), (1.7, 1.7, 1.6)), (1, (-18.2, 1.4, -1), (1.5, 2.1, 1.9)), (1, (-14.9, 1.6, -1), (2.7, 2.8, 4.9))):
        d = smin(d, box(x, y, z, c, r, 0.6), 0.5)
    return d


def balanced(x, y, z):
    tl = z - 0.10 * x                                     # (the head leans a little)
    d = ell(x + 0.5, y, tl, (0, 0, 9.9), (6.7, 4.7, 3.0))
    d = np.maximum(d, tl - 11.9 - 0.3 * vnoise(x / 3, y / 3, 0 * z, 3))
    neck = np.hypot(x - 0.2, y * 1.1) - (2.3 + 0.35 * np.abs(z - 6.6) ** 1.25)
    d = smin(d, np.maximum(neck, z - 8.5), 0.7)
    r = np.hypot(x - 0.1, y * 1.25)
    a = np.arctan2(y, x)
    for zt, R in ((1.5, 8.0), (3.1, 6.3), (4.6, 4.5)):
        d = np.minimum(d, np.maximum(r - R - 1.1 * vnoise(np.cos(a) * 2.2, np.sin(a) * 2.2, 0 * z + zt, 9), z - zt - 0.5 * vnoise(x / 2, y / 2, 0 * z + zt, 11)) * 0.9)
    return d


def cliff(x, y, z):
    d = np.full(x.shape, 1e3, np.float32)
    for c, r in (((-6.8, 2.2, -1), (4.6, 4.6, 9.7)), ((-1.4, 2.8, -1), (4.2, 4.4, 9.4)), ((-9.2, -1.2, -1), (3.2, 3.2, 8.0)), ((3.4, 1.8, -1), (3.4, 4.2, 8.1)),
                 ((-3.9, -2.2, -1), (3.1, 2.8, 7.0)), ((1.4, -2.7, -1), (2.8, 2.5, 5.2)), ((6.8, 0.4, -1), (3.0, 3.8, 6.0)), ((5.0, -3.3, -1), (2.6, 2.4, 3.8)), ((9.5, -1.6, -1), (2.7, 3.1, 3.9)),
                 ((8.4, -4.4, -1), (2.0, 1.9, 2.4)), ((-7.4, -4.4, -1), (2.3, 2.1, 3.6)), ((-1.6, -4.9, -1), (2.1, 1.8, 2.8)), ((11.0, 0.8, -1), (1.7, 2.2, 2.6)), ((-11.2, 1.0, -1), (1.9, 2.9, 5.2))):
        d = np.minimum(d, box(x, y, z, c, r, 0.55))
    return d


CREAM, ORANGE, TAN, RUST, DEEP = (0.74, 0.66, 0.50), (0.69, 0.47, 0.30), (0.72, 0.53, 0.35), (0.62, 0.38, 0.25), (0.54, 0.32, 0.22)
# name: (solid, half sizes of the box x, y and height, step m, marks, loose stones (how many, ring m, size m), colours by height (m, colour)..., bed wobble)
ROCKS = {
    "mesa_butte": (anvil, (31, 24, 41), 0.20, dict(seed=11, bed=(1.5, 0.42), joint=(4.4, 1.7), block=(2.3, 0.35), foot=(6.0, 24.0, 0.22)), (46, 27.5, 1.0),
                   ((0, RUST), (2.2, ORANGE), (4.6, CREAM), (7.6, DEEP), (8.6, ORANGE), (11.4, CREAM), (14.4, RUST), (16.2, CREAM), (17.0, ORANGE), (19.0, CREAM), (21.2, RUST), (26.4, CREAM), (27.0, ORANGE), (28.2, CREAM), (28.7, TAN), (33.5, ORANGE)), 1.5),
    "rock_arch": (arch, (21, 8, 22), 0.11, dict(seed=23, bed=(1.2, 0.26), joint=(3.1, 0.45), block=(2.1, 0.42)), (22, 0, 0.7),
                  ((0, RUST), (1.6, ORANGE), (3.4, CREAM), (3.9, TAN), (6.0, DEEP), (6.5, ORANGE), (9.0, RUST), (10.0, CREAM), (10.4, TAN), (13.0, ORANGE), (15.4, RUST), (16.2, TAN)), 1.2),
    "balanced_rock": (balanced, (9.6, 8, 14), 0.075, dict(seed=31, bed=(0.75, 0.24), joint=(2.3, 0.34), block=(1.25, 0.28)), (20, 8.2, 0.55),
                      ((0, RUST), (1.1, ORANGE), (1.7, DEEP), (2.0, TAN), (3.2, CREAM), (3.5, ORANGE), (5.0, RUST), (7.6, DEEP), (8.1, ORANGE), (9.3, CREAM), (9.6, TAN), (10.9, ORANGE)), 0.5),
    "cliff_chunk": (cliff, (15, 9, 21), 0.11, dict(seed=43, bed=(1.7, 0.16), joint=(2.6, 0.55), block=(1.9, 0.34)), (20, 0, 0.55),
                    ((0, RUST), (1.6, ORANGE), (4.4, CREAM), (4.9, TAN), (7.0, DEEP), (7.6, ORANGE), (11.0, RUST), (11.9, CREAM), (12.3, ORANGE), (15.0, RUST), (15.5, TAN), (17.8, ORANGE)), 1.0),
}


def surface(name):
    from skimage.measure import marching_cubes
    fn, (hx, hy, hz), s, marks, _, _, _ = ROCKS[name]
    ax = [np.arange(-hx, hx, s, np.float32), np.arange(-hy, hy, s, np.float32), np.arange(-0.6, hz, s, np.float32)]
    # the rough solid on a coarse grid first: only what is near its face is worked out finely
    c = 4
    g = np.meshgrid(*[a[::c] for a in ax], indexing="ij")
    D = fn(*[q.ravel() for q in g]).reshape(g[0].shape).astype(np.float32)
    F = np.empty([len(a) for a in ax], np.float32)
    F[:] = np.where(D > 0, 3.0, -3.0).repeat(c, 0).repeat(c, 1).repeat(c, 2)[:F.shape[0], :F.shape[1], :F.shape[2]]
    near = np.abs(D) < 2.3 + s * c * 1.8
    full = near.repeat(c, 0).repeat(c, 1).repeat(c, 2)[:F.shape[0], :F.shape[1], :F.shape[2]]
    I = np.nonzero(full)
    P = np.stack([ax[k][I[k]] for k in range(3)], 1)
    F[I] = skin(P, fn(*P.T).astype(np.float32), **dict(marks, seed=marks["seed"] + KIN[0] * 131))
    from scipy import ndimage
    lab, k = ndimage.label(F < 0)                                     # (crumbs that hang in the air are not rock)
    big = np.argmax(np.bincount(lab.ravel())[1:]) + 1
    F[(lab > 0) & (lab != big)] = 0.5
    v, f, _, _ = marching_cubes(F, 0.0, spacing=(s, s, s))
    v += [ax[0][0], ax[1][0], ax[2][0]]
    return v, f


def build(name):
    import bpy
    import kit
    from kit import paint, rock, random
    fn, half, s, marks, (n, ring, big), cols, wob = ROCKS[name]
    per = half[2] + 6.0
    m = paint(name[:6], ORANGE, beds=(per, [c for _, c in cols], wob / per, [z / per for z, _ in cols]), mottle=0.24, scale=0.8 if half[0] > 12 else 1.1, stretch=(1.5, 1.5, 0.28), ao_m=min(2.6, half[2] * 0.07), ao=0.62, top=((0.76, 0.58, 0.39), 0.30))
    v, f = surface(name)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", v.astype(np.float32).ravel())
    me.loops.add(f.size)
    me.loops.foreach_set("vertex_index", f[:, ::-1].astype(np.int32).ravel())
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, f.size, 3, dtype=np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(f), 3, np.int32))
    me.update(calc_edges=True)
    me.polygons.foreach_set("use_smooth", np.ones(len(f), bool))
    me.materials.append(m)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
    print("SOLID", name, len(v), "points", flush=True)
    # what has fallen off it lies round its foot
    r = random.Random(marks["seed"])
    loose = paint(name[:4] + "l", ORANGE, mottle=0.16, ao_m=0.5, top=((0.76, 0.58, 0.39), 0.45))
    low = v[(v[:, 2] > 0.0) & (v[:, 2] < 0.5)]
    for i in range(n):
        p = low[r.randrange(len(low))]
        c = low[:, :2].mean(0) if ring else np.array([math.copysign(half[0] * 0.7, p[0]), 0]) if name == "rock_arch" else np.zeros(2)
        o = (p[:2] - c) / max(np.hypot(*(p[:2] - c)), 1e-3)
        q = r.random() ** 2.2
        k = big * (0.3 + 1.0 * q)
        d = r.uniform(0.0, 1.0) * (1.9 - q)
        rock((float(p[0] + o[0] * d), float(p[1] + o[1] * d), 0), (k * 1.25, k, k * 0.85), loose, 300 + i, sub=3 if k < 0.8 else 4)


def draw(out, names):
    import bpy
    import lands as L
    os.makedirs(out, exist_ok=True)
    fine = os.environ.get("FINE", "") == "1"
    sc = L.C.reset()
    sc.cycles.transparent_max_bounces = 16
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name in names or ROCKS:
        n, _, kin = name.partition("~")
        KIN[0] = int(kin or 0)
        L.PIECES[n] = ("desert", 0.08, "landmark", 0, None, 0, 1)
        setattr(L, n, lambda n=n: build(n))
        L.draw(n, out, fine)
        if kin:
            os.replace(os.path.join(out, n + ".npz"), os.path.join(out, name + ".npz"))


def pack(src):
    from PIL import Image
    path = os.path.join(GAME, "pixel/atlas/pieces.json")
    book = json.load(open(path))
    sheet = {k: os.path.join(GAME, "pixel/atlas/desert_%s.png" % k) for k in ("col", "nh")}
    im = {k: np.array(Image.open(f).convert("RGBA")) for k, f in sheet.items()}
    old = {n: book["pieces"][n].get("place", book["pieces"][n]["rect"]) for n in ROCKS}
    for n in ROCKS:
        f = os.path.join(src, n + ".npz")
        if not os.path.exists(f):
            continue
        z, e = np.load(f), book["pieces"][n]
        x, y, W, H = old[n]
        h, w = z["col"].shape[:2]
        assert w <= W and h <= H, "%s: %d x %d does not fit its place, %d x %d" % (n, w, h, W, H)
        im["col"][y:y + H, x:x + W] = 0
        im["nh"][y:y + H, x:x + W] = (44, 44, 0, 255)
        im["col"][y:y + h, x:x + w] = z["col"]
        im["nh"][y:y + h, x:x + w] = z["nh"]
        tall, size = round(float(z["h"]), 2), float(z["card_m"])
        Image.fromarray(z["card"]).save(os.path.join(GAME, e["top"]["img"][6:]))
        e.update(size_m=[round(w * 0.08, 2), round(h * 0.08, 2)], height_m=tall, anchor=[float(a) for a in z["anchor"]], source="blender:pixel_lands/landmarks.py", rect=[x, y, w, h], place=[x, y, W, H])
        e["top"].update(range=tall, size=[size, size])
        e.pop("hybrid", None)
        print(n, w, h, "of", W, H, "tall", tall, "anchor", e["anchor"])
    for k, f in sheet.items():
        Image.fromarray(im[k]).save(f)
    json.dump(book, open(path, "w"), indent=1)


if __name__ == "__main__":
    a = [q for q in sys.argv[1:]]
    if a[0] == "pack":
        pack(a[1])
    else:
        draw(a[0], a[1:])
