"""The snow land's own trees, rocks and small things (12-31, Grigor: "Trees covered in snow and things like that", and new
art for biomes rather than the old pieces).

  python3 blender/pixel_snow/snow_kit.py cells <tmp dir> [name ...]     renders each piece (run a few at once)
  python3 blender/pixel_snow/snow_kit.py pack <tmp dir> <godot-game/game/pixel/snow>

Same camera, passes and colour rules as blender/pixel_trees/trees.py. Snow is real geometry lying on the branches and on
the stones, plus a white top on every face that looks up, so the game's own light shades it. pack writes snow_col.png,
snow_nh.png, snow_pieces.json and top/<id>_hb.png (heights from straight above and below, for the shadow buffer).
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector, noise
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "pixel_critters"))
sys.path.insert(0, os.path.join(HERE, "..", "pixel_trees"))
import critters as C  # noqa: E402
import trees as T  # noqa: E402
import kit as LK  # noqa: E402

FINE = LK.FINE             # FINE=1: three times finer, for the close view (blender/zoom/pack_fine.py)

SS = 2
SNOW = (0.90, 0.93, 0.965)
SNOW_LOW = (0.72, 0.79, 0.90)


GROUND_K = (0.87, 0.92, 0.975)


def snow_mat(name="snow", k=1.0):
    return C.mat(name, tuple(c * k for c in SNOW), belly=tuple(c * k for c in SNOW_LOW))


def lump(name, c, size, m, seed, rot=None, **kw):
    ob = T.lumpy(name, (0, 0, 0), size, m, seed, **kw)
    ob.location = c
    if rot:
        ob.rotation_mode = "ZYX"
        ob.rotation_euler = rot
    return ob


def mound(name, c, rx, ry, h, m, seed, rot=0.0, lee=0.0, rough=0.25):
    """a heap of snow that runs out flat into the ground all round, so no edge shows; lee > 0: its crest lies that far
    towards +x and breaks off steep behind it"""
    bm = bmesh.new()
    nr, na = 14, 48
    top = bm.verts.new((0, 0, 0))
    rows = []
    for j in range(1, nr + 1):
        row = []
        for i in range(na):
            a, r = math.tau * i / na, j / nr
            out = 1.0 + rough * noise.noise(Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, seed * 1.7)))
            row.append(bm.verts.new((math.cos(a) * r * out, math.sin(a) * r * out, 0)))
        rows.append(row)
    for i in range(na):
        bm.faces.new((top, rows[0][i], rows[0][(i + 1) % na]))
        for j in range(nr - 1):
            bm.faces.new((rows[j][i], rows[j + 1][i], rows[j + 1][(i + 1) % na], rows[j][(i + 1) % na]))
    for j, row in enumerate([[top]] + rows):
        k = (1.0 - (j / nr) ** 2) ** 2
        for v in row:
            x, y = v.co.x, v.co.y
            n = noise.noise(Vector((x * 2.2, y * 2.2, seed * 2.3)))
            z = h * k * (1.0 + 0.35 * n)
            if lee:
                e = x - lee - 0.18 * math.sin(y * 3.0 + seed)
                z *= (1.0 - 0.85 * min(max(e / 0.22, 0.0), 1.0)) * (0.35 + 0.65 * min(max((x + 1.0) / (1.0 + lee), 0.0), 1.0)) * 1.6
            v.co = Vector((x * rx, y * ry, z))
    ob = T.link(name, bm, [m])
    ob.location = (c[0], c[1], 0.0)
    ob.rotation_euler = (0, 0, rot)
    return ob


def skirt(r, h, seed, m=None, off=(0.0, 0.0)):
    """the snow banked round a foot"""
    mound("skirt", off, r * 1.25, r * 1.1, h, m or snow_mat("skirt"), seed, rot=seed)


def ground_cut():
    """nothing hangs below the ground: what stands in it is cut off level"""
    bpy.context.view_layer.update()
    for ob in list(bpy.context.scene.objects):
        if ob.type != "MESH":
            continue
        ob.data = ob.data.copy()
        mw = ob.matrix_world.copy()
        ob.parent = None
        ob.data.transform(mw)
        ob.matrix_world.identity()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -0.01), plane_no=(0, 0, 1), clear_inner=True)
        bm.to_mesh(ob.data)
        bm.free()


def tube(bm, pts, radii, segs=6):
    prev = None
    for k, p in enumerate(pts):
        d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
        a = d.orthogonal().normalized()
        b = d.cross(a)
        row = [bm.verts.new(p + (a * math.cos(math.tau * i / segs) + b * math.sin(math.tau * i / segs)) * radii[k]) for i in range(segs)]
        if prev:
            for i in range(segs):
                bm.faces.new((prev[i], prev[(i + 1) % segs], row[(i + 1) % segs], row[i]))
        prev = row


# ------------------------------------------------------------------ trees
def conifer(seed, H, R0, load, z0=1.2, droop=0.5, gap=1.15, tone=1.0):
    """load 0..1: how much snow lies on it (1 = the branches hang, hardly any green shows)"""
    rng = random.Random(seed)
    bark = C.mat("bark", (0.27, 0.22, 0.20))
    T.trunk("trunk", H * 0.92, 0.017 * H, 0.05, bark)
    g = [C.mat("nd%d" % i, tuple(x * tone for x in c), belly=tuple(x * tone for x in b)) for i, (c, b) in enumerate((
        ((0.17, 0.26, 0.25), (0.09, 0.14, 0.16)), ((0.20, 0.29, 0.27), (0.10, 0.16, 0.17)), ((0.15, 0.23, 0.23), (0.08, 0.13, 0.15))))]
    core = C.mat("core", (0.08, 0.12, 0.14))
    sn = [snow_mat("snow%d" % i, k) for i, k in enumerate((1.0, 0.975, 1.02))]
    bm = bmesh.new()
    rings = []
    for k in range(25):
        z = z0 + (H - z0) * k / 24
        rings.append((z, [R0 * 0.45 * (1.0 - (z - z0) / (H - z0)) + 0.08] * 14, (0.0, 0.0)))
    T.lathe(bm, rings, 14)
    T.link("core", bm, [core])
    acc = {c_: [] for c_ in "PDNLk"}
    z, w = z0, 0
    while z < H - 0.05 * H:
        t = (z - z0) / (H - z0)
        R = R0 * (1.0 - t) ** 0.85 + 0.018 * H
        n = max(5, int(round(9 * (1.0 - t) + 5)))
        ph = rng.uniform(0, math.tau)
        for i in range(n):
            a = ph + math.tau * i / n + rng.uniform(-0.25, 0.25)
            L = R * rng.uniform(0.8, 1.12)
            tilt = droop * rng.uniform(0.8, 1.2)
            c = Vector((math.cos(a) * L * 0.58, math.sin(a) * L * 0.58, z - 0.3 * L * tilt / 0.45))
            th = max(0.28 * gap, L * 0.24)
            s = seed * 100 + w * 10 + i
            LK.bough(rng, (0, 0, z + 0.12 * L), (math.cos(a), math.sin(a), 0), L * 1.1, max(0.3, L * 0.55), -tilt * 0.5, tilt * 0.9, g, acc, 0.30 * min(1.0, 0.5 + H / 30), light=rng.uniform(0.0, 0.2))
            if rng.random() < 0.55 + load * 0.5:
                k = rng.uniform(0.75, 1.0) * (0.72 + 0.34 * load)
                up = th * (0.26 + 0.16 * load)
                lump("sn%d_%d" % (w, i), c + Vector((math.cos(a) * L * 0.03, math.sin(a) * L * 0.03, up)), (L * 1.2 * k, L * 0.46 * k, th * (0.5 + 0.35 * load)),
                     sn[rng.randrange(3)], s + 7, (0.0, tilt, a), rough=0.75, freq=2.4, sub=4 if FINE else 3, fine=0.34)
        z += gap * (0.75 + 0.25 * (1.0 - t))
        w += 1
    LK.needles(acc, g)
# the tip: a thin leader with a few short twigs, a little snow caught in them
    u = 0.045 * H
    lump("top", (0, 0, H - 0.03 * H), (0.34 * u, 0.34 * u, 2.5 * u), g[1], seed + 77, rough=0.4, sub=2)
    for i in range(7):
        a = rng.uniform(0, math.tau)
        f = i / 6.0
        r = u * (0.95 - 0.6 * f)
        c = Vector((math.cos(a) * r * 0.5, math.sin(a) * r * 0.5, H - 0.085 * H + 0.095 * H * f))
        lump("tw%d" % i, c, (r * 1.3, r * 0.45, r * 0.38), g[i % 3], seed + 80 + i, (0.0, droop * 0.6, a), rough=0.5, sub=2)
        if i % 2 == 0 or load > 0.6:
            lump("ts%d" % i, c + Vector((0, 0, r * 0.2)), (r * 1.1, r * 0.42, r * 0.34), sn[i % 3], seed + 90 + i, (0.0, droop * 0.6, a), rough=0.5, sub=2)
    skirt(R0 * 0.62, 0.5 + 0.02 * H, seed)
    return H


def ghost(seed, H=9.5):
    """a tree the wind has plastered over: a leaning stack of white pillows, a little green left on the lee side"""
    rng = random.Random(seed)
    sn = [snow_mat("snow%d" % i, k) for i, k in enumerate((1.0, 0.97, 1.02))]
    gr = C.mat("nd", (0.15, 0.23, 0.24), belly=(0.08, 0.13, 0.16))
    lean = rng.uniform(0.6, 1.4)
    z = 0.4
    i = 0
    while z < H:
        t = z / H
        r = 1.75 * (1.0 - t) ** 0.7 * (0.85 + 0.25 * math.sin(i * 2.1 + seed)) + 0.28
        cx = -lean * t * t
        for j in range(3 if t < 0.75 else 1):
            a = math.tau * j / 3 + i * 1.1
            o = r * 0.42 if t < 0.75 else 0.0
            lump("p%d_%d" % (i, j), (cx + math.cos(a) * o, math.sin(a) * o, z), (r * 1.5, r * 1.45, r * 1.25), sn[(i + j) % 3], seed * 50 + i * 4 + j,
                 rough=0.34, freq=1.5, sub=4 if FINE else 3, fine=0.14)
        if t < 0.8 and rng.random() < 0.75:
            a = rng.uniform(-0.9, 0.9)
            lump("g%d" % i, (cx + math.cos(a) * r * 0.75, math.sin(a) * r * 0.75, z - r * 0.35), (r * 0.9, r * 0.8, r * 0.5), gr, seed + i * 9, (0, 0.5, a), rough=0.35, freq=1.6, sub=2, fine=0.12)
        z += r * 0.72
        i += 1
    skirt(2.0, 0.7, seed)
    return H + 0.3


def bare(seed, H=12.0, birch=True):
    """a winter birch: pale trunk, bare branches, snow lying along the top of each"""
    rng = random.Random(seed)
    if birch:
        bark = C.mat("bark", (0.52, 0.49, 0.47), belly=(0.33, 0.31, 0.32))
        twig = C.mat("twig", (0.30, 0.24, 0.23), back=(0.86, 0.90, 0.95))
    else:
        bark = C.mat("bark", (0.33, 0.27, 0.25), belly=(0.20, 0.17, 0.18), back=(0.86, 0.90, 0.95))
        twig = C.mat("twig", (0.28, 0.23, 0.22), back=(0.88, 0.92, 0.97))
    sn = snow_mat("lay")
    b1, b2, b3 = bmesh.new(), bmesh.new(), bmesh.new()

    def grow(p, d, L, r, lv):
        n = 6
        pts, rad = [p.copy()], [r]
        for k in range(n):
            d = (d + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 0.8))) * (0.10 + 0.05 * lv)).normalized()
            p = p + d * (L / n)
            pts.append(p.copy())
            rad.append(max(r * (1.0 - 0.62 * (k + 1) / n), 0.022))
        tube(b1 if lv == 0 else b2, pts, rad, 8 if lv == 0 else 5)
        if lv > 0:                       # snow along the top of it where it lies flat enough
            q = [x + Vector((0, 0, rad[k] * 0.8 + 0.02)) for k, x in enumerate(pts)]
            if abs(d.z) < 0.8:
                tube(b3, q[:-1], [min(x * 0.75 + 0.022, 0.085) for x in rad[:-1]], 5)
        if lv < 3:
            m = (9, 5, 3)[lv]
            for i in range(m):
                k = rng.randrange(2 if lv == 0 else 1, n + 1)
                a = rng.uniform(0, math.tau)
                nd = (d * 0.55 + Vector((math.cos(a), math.sin(a), rng.uniform(0.15, 0.7))) * 0.85).normalized()
                grow(pts[k], nd, L * (0.36 if lv == 0 else 0.55) * rng.uniform(0.7, 1.15), rad[k] * 0.6, lv + 1)
    grow(Vector((0, 0, -0.2)), Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 1.0)), H, 0.019 * H, 0)
    T.link("trunk", b1, [bark])
    T.link("twigs", b2, [twig])
    T.link("lay", b3, [sn])
    skirt(1.0, 0.55, seed)
    return H * 1.12


def snag(seed):
    """a dead trunk broken off, a cap of snow on it"""
    rng = random.Random(seed)
    H = 5.4
    bark = C.mat("bark", (0.36, 0.31, 0.30), belly=(0.22, 0.19, 0.20), back=(0.88, 0.92, 0.97))
    T.trunk("trunk", H, 0.34, 0.2, bark, lean=(0.05, 0.02))
    root = C.empty("root", (0, 0, 0))
    for i, (z, a, L) in enumerate(((2.1, 0.4, 1.5), (3.0, 2.6, 1.9), (3.9, 4.4, 1.1), (4.4, 1.5, 0.8))):
        C.limb("st%d" % i, (0, 0, z), (math.cos(a) * L, math.sin(a) * L, z + 0.5 * L), 0.10, 0.045, bark, root, 6)
        lump("sl%d" % i, (math.cos(a) * L * 0.5, math.sin(a) * L * 0.5, z + 0.25 * L + 0.10), (L * 0.95, 0.24, 0.16), snow_mat("s%d" % i), seed + i, (0.0, -0.46, a), rough=0.2, sub=2)
    lump("cap", (0.27, 0.1, H + 0.05), (0.75, 0.7, 0.55), snow_mat("cap"), seed + 9, rough=0.18, sub=3)
    skirt(1.1, 0.6, seed)
    return H + 0.35


# ------------------------------------------------------------------ stones and ice
def boulder(name, c, size, m, seed, cut=9):
    """an angular stone: an ellipsoid with flat faces cut off it"""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=0.5)
    planes = []
    for i in range(cut):
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 0.8))).normalized()
        planes.append((d, rng.uniform(0.30, 0.43)))
    off = Vector((seed * 3.3, seed * 1.7, seed * 2.9))
    for v in bm.verts:
        for d, k in planes:
            o = v.co.dot(d) - k
            if o > 0:
                v.co -= d * o * 0.96
        v.co *= 1.0 + 0.05 * noise.noise(v.co * 7.0 + off)
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(c)
    if not FINE:
        return T.link(name, bm, [m], smooth=False)
    LK.broken(bm, seed, max(size), 0.0, 0.9)
    ob = T.link(name, bm, [m])
    ob.data.set_sharp_from_angle(angle=math.radians(26))
    return ob


def rock_mat(name="rock", rgb=(0.37, 0.38, 0.42), top=True):
    return LK.paint(name, rgb, belly=tuple(x * 0.62 for x in rgb), mottle=0.16, scale=1.6, ao=0.5, ao_m=0.7)


def laden(obs, thick, seed, lo=0.25, hi=0.75):
    """snow lies on it, in its own shape (the egg-shaped caps of 12-31 are gone)"""
    bpy.context.view_layer.update()
    LK.snow_on(obs, snow_mat("laden%d" % seed), thick, seed, lo, hi)


def cap(c, size, seed, m=None):
    lump("cap%d" % seed, c, size, m or snow_mat("cap%d" % seed), seed, rough=0.2, freq=1.0, sub=3, fine=0.03)


def rock_big(seed):
    m = rock_mat()
    a = boulder("a", (0, 0, 1.2), (4.4, 3.4, 3.8), m, seed, 11)
    b = boulder("b", (1.7, -1.2, 0.6), (2.2, 2.0, 1.9), rock_mat("r2", (0.33, 0.34, 0.39)), seed + 1)
    laden([a, b], 0.42, seed + 2)
    skirt(3.0, 1.0, seed, off=(0.5, 0.4))
    return 3.3


def rock_mid(seed):
    a = boulder("a", (0, 0, 0.45), (1.9, 1.5, 1.6), rock_mat(), seed)
    b = boulder("b", (-0.95, 0.35, 0.2), (0.9, 0.8, 0.8), rock_mat("r2", (0.42, 0.42, 0.45)), seed + 1)
    laden([a, b], 0.24, seed + 2)
    skirt(1.35, 0.5, seed)
    return 1.4


def tor(seed):
    """stacked slabs the wind has cut, each ledge white"""
    rng = random.Random(seed)
    z = 0.0
    x = y = 0.0
    for i in range(6):
        w = 5.2 * (1.0 - i * 0.10) * rng.uniform(0.8, 1.1)
        h = rng.uniform(1.0, 1.6)
        b = boulder("t%d" % i, (x, y, z + h * 0.45), (w, w * 0.8, h * 1.45), rock_mat("t%d" % i, tuple(v * rng.uniform(0.9, 1.1) for v in (0.38, 0.38, 0.42))), seed + i, 7)
        laden(b, 0.26, seed + 20 + i)
        z += h * 0.92
        x += rng.uniform(-0.45, 0.45)
        y += rng.uniform(-0.35, 0.35)
    skirt(3.9, 1.3, seed, off=(0.4, 0.6))
    return z + 0.5


def ice_mat(name="ice", k=1.0):
    return LK.paint(name, (0.47 * k, 0.67 * k, 0.79 * k), belly=(0.24 * k, 0.44 * k, 0.60 * k), mottle=0.07, scale=0.8, stretch=(1, 1, 3.5), beds=(2.6, [(0.47 * k, 0.67 * k, 0.79 * k), (0.52 * k, 0.71 * k, 0.82 * k), (0.44 * k, 0.64 * k, 0.78 * k), (0.56 * k, 0.74 * k, 0.84 * k)], 1.6), ao=0.35, ao_m=0.8)


def shard(name, c, size, rot, m, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    n = rng.choice((5, 6))
    base = [(math.cos(math.tau * i / n + rng.uniform(-0.2, 0.2)) * size[0] * 0.5, math.sin(math.tau * i / n + rng.uniform(-0.2, 0.2)) * size[1] * 0.5) for i in range(n)]
    lo = [bm.verts.new((x, y, -0.3 * size[2])) for x, y in base]
    mi = [bm.verts.new((x * 0.86, y * 0.86, size[2] * rng.uniform(0.55, 0.75))) for x, y in base]
    tip = bm.verts.new((rng.uniform(-0.12, 0.12) * size[0], rng.uniform(-0.12, 0.12) * size[1], size[2]))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], mi[j], mi[i]))
        bm.faces.new((mi[i], mi[j], tip))
    bm.transform(Matrix.Translation(Vector(c)) @ Euler(rot).to_matrix().to_4x4())
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    LK.broken(bm, seed, max(size) * 0.8, 0.0, 0.9)      # old ice: split, with sheer faces, not cut glass
    ob = T.link(name, bm, [m])
    ob.data.set_sharp_from_angle(angle=math.radians(24))
    return ob


def ice_ridge(seed):
    """blocks of old ice pushed up against each other"""
    rng = random.Random(seed)
    obs = []
    for i in range(9):
        x = -2.6 + 5.2 * i / 8 + rng.uniform(-0.3, 0.3)
        s = rng.uniform(0.9, 1.7) * (1.25 - abs(x) * 0.22)
        obs.append(shard("s%d" % i, (x, rng.uniform(-0.6, 0.6), 0.0), (s, s * 0.75, s * rng.uniform(1.1, 1.9)), (rng.uniform(-0.55, 0.55), rng.uniform(-0.6, 0.6), rng.uniform(0, 3)), ice_mat("i%d" % i, rng.uniform(0.9, 1.08)), seed + i))
    laden(obs, 0.20, seed + 30, 0.55, 0.95)
    skirt(3.0, 0.7, seed)
    return 2.9


def serac(seed):
    """one tower of blue ice, a landmark"""
    rng = random.Random(seed)
    for i, (x, y, h, w) in enumerate(((0, 0, 9.0, 3.2), (1.9, 0.6, 6.4, 2.6), (-1.9, 0.3, 5.2, 2.4), (0.8, -1.4, 3.8, 2.0), (-1.0, -1.5, 2.6, 1.7), (3.2, -0.4, 2.8, 1.6))):
        laden(shard("s%d" % i, (x, y, 0), (w, w * 0.85, h), (rng.uniform(-0.1, 0.1), rng.uniform(-0.12, 0.12), rng.uniform(0, 3)), ice_mat("i%d" % i, rng.uniform(0.92, 1.06)), seed + i), 0.26, seed + 40 + i, 0.55, 0.95)
    skirt(4.2, 1.5, seed)
    return 9.2


def drift(seed, L=6.0, h=0.9):
    """a wind drift: a long back that rises slowly and breaks off sharp on the lee side"""
    mound("drift", (0, 0), L * 0.5, L * 0.3, h, snow_mat(), seed, rot=0.35, lee=0.35, rough=0.3)
    return h * 1.5


# ------------------------------------------------------------------ small things
def shrub(seed, H=1.0, leaf=(0.42, 0.22, 0.18)):
    """a bare bush: thin stems through the snow, a pad of it held in the middle, a few red leaves or berries"""
    rng = random.Random(seed)
    bm = bmesh.new()
    for i in range(17):
        a = math.tau * i / 17 + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(a) * rng.uniform(0.3, 0.8), math.sin(a) * rng.uniform(0.3, 0.8), 1.0)).normalized()
        L = H * rng.uniform(0.75, 1.2)
        p = Vector((0, 0, 0.0))
        pts = [p + d * L * k / 4 + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)) * 0.03 * k for k in range(5)]
        tube(bm, pts, [0.022, 0.02, 0.018, 0.015, 0.012], 4)
        if rng.random() < 0.7:
            q = pts[3]
            e = q + Vector((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), 0.18)) * H
            tube(bm, [q, (q + e) / 2, e], [0.014, 0.013, 0.011], 4)
    T.link("stems", bm, [C.mat("stem", (0.30, 0.20, 0.19))])
    lm = C.mat("berry", leaf)
    for i in range(12):
        a, r = rng.uniform(0, math.tau), rng.uniform(0.15, 0.55) * H
        lump("b%d" % i, (math.cos(a) * r, math.sin(a) * r, H * rng.uniform(0.55, 1.05)), (0.07, 0.07, 0.07), lm, i, sub=1)
    for i in range(5):
        a, r = rng.uniform(0, math.tau), rng.uniform(0.05, 0.35) * H
        lump("s%d" % i, (math.cos(a) * r, math.sin(a) * r, H * rng.uniform(0.35, 0.8)), (0.42 * H, 0.36 * H, 0.15 * H), snow_mat("s%d" % i), i + 5, sub=2, rough=0.25)
    skirt(0.55 * H, 0.22, seed)
    return H * 1.2


def straw(seed, H=0.7):
    """dry grass that still stands out of the snow"""
    rng = random.Random(seed)
    m = [C.mat("st%d" % i, c) for i, c in enumerate(((0.66, 0.57, 0.40), (0.56, 0.47, 0.33), (0.74, 0.67, 0.50)))]
    for g in range(3):
        bm = bmesh.new()
        for i in range(15):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(0.0, 0.28)
            p = Vector((math.cos(a) * r, math.sin(a) * r, 0))
            d = Vector((math.cos(a) * 0.35 - 0.25, math.sin(a) * 0.35, 1.0))
            L = H * rng.uniform(0.6, 1.2)
            tube(bm, [p, p + d * L * 0.6, p + d * L + Vector((-0.10, 0, -0.06))], [0.016, 0.014, 0.010], 4)
        T.link("bl%d" % g, bm, [m[g]])
    skirt(0.36, 0.14, seed)
    return H * 1.2


def logs(seed):
    """a fallen trunk, half under the snow"""
    bark = C.mat("bark", (0.31, 0.25, 0.24), belly=(0.18, 0.15, 0.16), back=(0.9, 0.93, 0.97))
    root = C.empty("root", (0, 0, 0))
    C.limb("log", (-2.9, 1.7, 0.42), (2.9, -1.6, 0.26), 0.40, 0.24, bark, root, 12)
    C.limb("st1", (0.6, -0.3, 0.4), (0.9, -1.3, 1.25), 0.09, 0.05, bark, root, 6)
    C.limb("st2", (1.8, -1.0, 0.35), (2.6, -0.6, 1.1), 0.08, 0.04, bark, root, 6)
    C.blob("cut", (-2.92, 1.7, 0.42), (0.08, 0.74, 0.74), C.mat("cut", (0.60, 0.46, 0.33)), root)
    lump("lay", (0.0, 0.0, 0.74), (6.4, 0.62, 0.34), snow_mat("lay"), seed, (0.0, 0.028, -0.517), rough=0.35, freq=2.2, sub=4)
    mound("sk", (0.2, 0.4), 4.0, 1.7, 0.45, snow_mat("sk"), seed + 1, rot=-0.517)
    return 1.3


# id, build, args, kind, metres a pixel, cell (px), anchor from the bottom (px), sway, foot radius, top card (px at 8 cm; 0 = none)
KIT = [
    ("sno_spruce_a", conifer, (3, 17.0, 3.0, 0.75), "tree", 0.08, (130, 250), 34, 0.05, 0.8, 128),
    ("sno_spruce_b", conifer, (8, 13.5, 2.3, 1.0, 0.9, 0.62), "tree", 0.08, (110, 210), 30, 0.04, 0.7, 112),
    ("sno_spruce_c", conifer, (15, 20.0, 2.6, 0.6, 1.6, 0.55, 1.2), "tree", 0.08, (120, 290), 32, 0.05, 0.8, 128),
    ("sno_sapling", conifer, (21, 4.2, 1.15, 0.8, 0.35, 0.5, 0.42), "tree", 0.06, (80, 110), 24, 0.08, 0.4, 48),
    ("sno_ghost_a", ghost, (4,), "tree", 0.08, (100, 160), 34, 0.0, 1.2, 80),
    ("sno_ghost_b", ghost, (11, 6.4), "tree", 0.08, (100, 130), 34, 0.0, 1.0, 80),
    ("sno_birch_a", bare, (5,), "tree", 0.07, (230, 240), 24, 0.10, 0.4, 144),
    ("sno_birch_b", bare, (12, 9.0), "tree", 0.07, (200, 190), 24, 0.10, 0.4, 128),
    ("sno_snag", snag, (6,), "tree", 0.06, (90, 130), 26, 0.0, 0.5, 64),
    ("sno_log", logs, (7,), "rock", 0.06, (160, 90), 34, 0.0, 1.4, 104),
    ("sno_rock_a", rock_big, (3,), "rock", 0.06, (150, 130), 44, 0.0, 2.1, 96),
    ("sno_rock_b", rock_big, (19,), "rock", 0.06, (180, 130), 44, 0.0, 2.1, 96),
    ("sno_stone", rock_mid, (9,), "rock", 0.05, (90, 80), 28, 0.0, 0.9, 48),
    ("sno_tor", tor, (14,), "rock", 0.08, (150, 170), 46, 0.0, 2.7, 128),
    ("sno_ice_ridge", ice_ridge, (5,), "rock", 0.06, (150, 110), 40, 0.0, 1.8, 104),
    ("sno_serac", serac, (2,), "rock", 0.08, (150, 170), 46, 0.0, 3.0, 136),
    ("sno_drift_a", drift, (1.0,), "ground", 0.06, (140, 70), 28, 0.0, 0.0, 0),
    ("sno_drift_b", drift, (4.0, 4.0, 0.6), "ground", 0.06, (110, 60), 24, 0.0, 0.0, 0),
    ("sno_shrub_a", shrub, (3, 1.1), "shrub", 0.045, (70, 60), 16, 0.35, 0.0, 0),
    ("sno_shrub_b", shrub, (13, 0.8, (0.50, 0.33, 0.20)), "shrub", 0.045, (60, 50), 14, 0.35, 0.0, 0),
    ("sno_straw_a", straw, (2,), "grass", 0.04, (50, 44), 12, 0.6, 0.0, 0),
    ("sno_straw_b", straw, (9, 0.5), "grass", 0.04, (44, 36), 10, 0.6, 0.0, 0),
]


class Cell:
    pass


def set_range(h):
    C.HGT[0] = h
    for m in C.MATS:
        for nd in m.node_tree.nodes:
            if nd.type == "MATH" and nd.operation == "DIVIDE" and nd.label != "keep":
                nd.inputs[1].default_value = h


def render(e, tmp):
    name, build, args, kind, mpp, (cw, ch), foot, sway, fr, top = e
    if FINE:
        cw, ch, foot, mpp = cw * 3, ch * 3, foot * 3, mpp / 3
    T.clear_scene()
    C.MATS.clear()
    C.HGT[0] = 1.0
    c = Cell()
    c.cw, c.ch, c.mpp, c.anchor_px = cw, ch, mpp, foot
    C.SS = SS
    sc = bpy.context.scene
    C.camera(c)
    h = float(build(*args))
    ground_cut()
    for m in C.MATS:
        if not any(m.name.startswith(q) for q in ("snow", "laden", "sk", "cap")):
            LK.grain(m, False)
        for nd in m.node_tree.nodes:
            if nd.type == "MATH" and nd.operation == "DIVIDE" and abs(nd.inputs[1].default_value - 1.0) > 1e-6:
                nd.label = "keep"
    set_range(h)
    bpy.context.view_layer.update()
    exr = os.path.join(tmp, name + ".exr")
    a, col, nv, hh = C.render_frame(sc, exr)
    ac = a.reshape(ch, SS, cw, SS).mean(axis=(1, 3))
    cc = C.lin_to_srgb(C.box(col, a))
    nn = C.box(nv, a)
    hb = C.box(hh, a)
    on = ac >= 0.5
    # the heaps of snow run out into the game's own snow: their last centimetres break up into grains
    gr = np.random.default_rng(7).random(on.shape)
    gr = (gr + np.roll(gr, 1, 0) + np.roll(gr, 1, 1) + np.roll(gr, 1, (0, 1))) / 4
    white = (cc.min(axis=2) > 0.66)
    on &= ~(white & (hb * h < 0.05 + 0.16 * gr))
    ys, xs = np.nonzero(on)
    y0, y1, x0, x1 = int(ys.min()), int(ys.max()) + 1, int(xs.min()), int(xs.max()) + 1
    rgba = np.zeros((ch, cw, 4), np.uint8)
    rgba[..., :3] = (cc * 255 + 0.5).astype(np.uint8)
    rgba[..., 3] = np.where(on, 255, 0)
    if FINE:
        np.savez_compressed(os.path.join(tmp, name + ".npz"), col=rgba, anchor=np.array([cw / 2.0, float(ch - foot)]))
        print("FINE", name, flush=True)
        return
    nl = nn[..., :2] / np.maximum(np.linalg.norm(nn, axis=2, keepdims=True)[..., :1], 1e-6)
    nh = np.zeros((ch, cw, 4), np.uint8)
    nh[..., 0] = np.clip((nl[..., 0] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 1] = np.clip((nl[..., 1] * 0.5 + 0.5) * 255 + 0.5, 0, 255)
    nh[..., 2] = np.clip(hb * 255 + 0.5, 0, 255)
    nh[..., 3] = 255
    edge = int(on[0].sum() + on[-1].sum() + on[:, 0].sum() + on[:, -1].sum())
    meta = {"anchor": [cw / 2.0 - x0, ch - foot - y0], "h": h, "edge": edge}
    if top:
        rng_h = h * 1.05
        set_range(rng_h)
        n = top
        planes = []
        for up in (True, False):
            T.top_cam(n, up)
            C.set_mode(2)
            sc.render.filepath = exr
            bpy.ops.render.render(write_still=True)
            px = C.read_exr(exr)
            al = px[..., 3]
            hv = px[..., 0] / np.maximum(al, 1e-6)
            al = al.reshape(n, SS, n, SS).mean(axis=(1, 3))
            hv = hv.reshape(n, SS, n, SS).max(axis=(1, 3)) if up else np.where(px[..., 3] > 0.5, hv, 9.0).reshape(n, SS, n, SS).min(axis=(1, 3))
            if not up:
                hv, al = hv[:, ::-1], al[:, ::-1]
            planes.append((hv, al))
        (ht, at), (hl, alow) = planes
        g = (np.arange(n) + 0.5 - n / 2) * T.TOP_MPP
        X, Z = np.meshgrid(g, g)
        U = X * T.RIGHT[0] + Z * T.RIGHT[1]
        V = X * T.FWD[0] + Z * T.FWD[1]
        bi = np.clip(np.round(U / T.TOP_MPP + n / 2 - 0.5).astype(int), 0, n - 1)
        bj = np.clip(np.round(n / 2 - 0.5 - V / T.TOP_MPP).astype(int), 0, n - 1)
        cov = at[bj, bi] > 0.4
        H = np.where(cov, ht[bj, bi], 0.0)
        L = np.where(cov & (alow[bj, bi] > 0.4), np.minimum(hl[bj, bi], H), 0.0)
        card = np.zeros((n, n, 4), np.uint8)
        card[..., 0] = np.clip(H * 255.0, 0, 255).astype(np.uint8)
        card[..., 1] = np.clip(L * 255.0, 0, 255).astype(np.uint8)
        card[..., 3] = np.where(cov & (H * rng_h > 0.12), 255, 0).astype(np.uint8)
        Image.fromarray(card).save(os.path.join(tmp, name + "_hb.png"))
        meta["top"] = {"img": "res://pixel/snow/top/%s_hb.png" % name, "range": round(rng_h, 2), "size": [round(n * T.TOP_MPP, 2)] * 2}
    np.savez(os.path.join(tmp, name + ".npz"), col=rgba[y0:y1, x0:x1], nh=nh[y0:y1, x0:x1])
    json.dump(meta, open(os.path.join(tmp, name + ".json"), "w"))
    print("PIECE", name, x1 - x0, "x", y1 - y0, "h", round(h, 2), "edge", edge, flush=True)


def pack(tmp, out):
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    cells = []
    for e in KIT:
        z = np.load(os.path.join(tmp, e[0] + ".npz"))
        cells.append((e, z["col"], z["nh"], json.load(open(os.path.join(tmp, e[0] + ".json")))))
        p = os.path.join(tmp, e[0] + "_hb.png")
        if e[9]:
            Image.open(p).save(os.path.join(out, "top", e[0] + "_hb.png"))
    W = 1024
    order = sorted(cells, key=lambda c: -c[1].shape[0])
    x = y = 2
    row = 0
    at = {}
    for e, col, nh, m in order:
        h, w = col.shape[:2]
        if x + w + 2 > W:
            x, y, row = 2, y + row + 4, 0
        at[e[0]] = (x, y)
        x += w + 4
        row = max(row, h)
    H = 1
    while H < y + row + 2:
        H *= 2
    ci = np.zeros((H, W, 4), np.uint8)
    ni = np.zeros((H, W, 4), np.uint8)
    ni[..., 3] = 255
    pieces = {}
    for e, col, nh, m in cells:
        name, _b, _a, kind, mpp, _c, _f, sway, fr, _t = e
        h, w = col.shape[:2]
        x, y = at[name]
        ci[y:y + h, x:x + w] = col
        ni[y:y + h, x:x + w] = nh
        pieces[name] = {"kind": kind, "biomes": ["snow"], "tech": "natural", "wear": "new",
                        "mechanics": ["cover", "shade"] if kind == "tree" else ["cover"] if kind == "rock" else [],
                        "sway": sway, "size_m": [round(w * mpp, 2), round(h * mpp, 2)], "height_m": round(m["h"], 2),
                        "footprint_r": fr, "tint_slots": [], "states": {}, "m_per_px": mpp, "anchor": [round(v, 1) for v in m["anchor"]],
                        "source": "blender 5.3.1 (cloud bpy): blender/pixel_snow/snow_kit.py", "atlas": "snow", "rect": [x, y, w, h]}
        if "top" in m:
            pieces[name]["top"] = m["top"]
    # its snow the same white as the snow it stands in (pixel/snow_ground.gdshaderinc), so a skirt runs on into the ground
    c = ci[..., :3].astype(np.float32) / 255.0
    white = np.clip((c.min(-1) - 0.52) / 0.22, 0, 1) * np.clip((0.22 - (c.max(-1) - c.min(-1))) / 0.10, 0, 1)
    ci[..., :3] = np.clip(c * (1.0 - white[..., None] * (1.0 - np.array(GROUND_K))) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    ci, ni = C._atlas_bleed()(ci, ni)
    Image.fromarray(ci).save(os.path.join(out, "snow_col.png"))
    Image.fromarray(ni).save(os.path.join(out, "snow_nh.png"))
    json.dump({"version": 1, "m_per_px": 0.08, "atlases": {"snow": {"col": "res://pixel/snow/snow_col.png", "nh": "res://pixel/snow/snow_nh.png", "size": [W, H], "pack": "snow_kit"}},
               "pieces": pieces}, open(os.path.join(out, "snow_pieces.json"), "w"), indent=1)
    print("atlas", W, "x", H, len(pieces), "pieces")


if __name__ == "__main__":
    a = C.script_args()
    if a[0] == "pack":
        pack(a[1], a[2])
    else:
        os.makedirs(a[1], exist_ok=True)
        C.reset()
        for e in KIT:
            if len(a) < 3 or e[0] in a[2:]:
                render(e, a[1])
