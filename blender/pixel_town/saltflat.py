"""V3 world round 13e: the west salt flats. Salt cutters work the white crust west of the pad: stacked salt blocks
drying, a hand sled for hauling them, shallow evaporation pans with pink brine, a rake and shovel left on a pile,
a cutter's shade (a sheet on poles), a wind-carved salt pillar, a ring of crust pressure ridges, and a survey pole
with a faded flag that the first wave left.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python saltflat.py -- <cells dir> sf_blocks,... --cells      (Grigor's PC)
    python3 blender/pixel_town/saltflat.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402
import nature as N  # noqa: E402
import ground as G  # noqa: E402

SALT = (0.90, 0.86, 0.80)
SALT_D = (0.80, 0.74, 0.68)
CRUST = (0.86, 0.82, 0.76)
WOOD = (0.52, 0.42, 0.30)
ROPE = (0.66, 0.58, 0.42)
BRINE = (0.78, 0.56, 0.56)
CLOTH = (0.70, 0.62, 0.50)
RUST = (0.52, 0.34, 0.24)


def k_blocks(b):
    """Cut salt blocks (40 x 25 x 20 cm) stacked in a drying wall 2.4 m long, a few loose on the ground, chips."""
    rng = random.Random(1601)
    m1 = b.m("salt", SALT)
    m2 = b.m("salt_d", SALT_D)
    for row in range(4):
        n = 6 - row
        for k in range(n):
            x = -1.0 + k * 0.42 + row * 0.21 + rng.uniform(-0.02, 0.02)
            b.box((x, 0.0, 0.1 + row * 0.205), (0.4, 0.25, 0.2), m1 if (k + row) % 3 else m2, rot=rng.uniform(-0.05, 0.05))
    for (x, y, r) in [(1.5, -0.4, 0.4), (1.2, 0.5, 1.1), (-1.5, -0.5, 0.2)]:
        b.box((x, y, 0.1), (0.4, 0.25, 0.2), m2, rot=r)
    for k in range(10):
        G._plate(b, (rng.uniform(-1.6, 1.8), rng.uniform(-0.8, 0.8), 0.0), rng.uniform(0.04, 0.09), m1, n=5, rng=rng, h=0.03)
    return 0.85, 1.5


def k_sled(b):
    """A salt hauler's hand sled: two curved wooden runners 2 m long, a slat deck, a tow rope, four blocks lashed on."""
    w = b.m("wood", WOOD)
    for y in (-0.35, 0.35):
        b.box((0, y, 0.06), (1.8, 0.06, 0.08), w)
        b.line((0.9, y, 0.06), (1.15, y, 0.28), 0.04, w, segs=5)
    for k in range(7):
        b.box((-0.75 + k * 0.25, 0, 0.13), (0.12, 0.84, 0.03), w)
    s = b.m("salt", SALT)
    for (x, y) in [(-0.45, -0.15), (-0.45, 0.15), (0.0, -0.15), (0.0, 0.15)]:
        b.box((x, y, 0.25), (0.4, 0.25, 0.2), s)
    r = b.m("rope", ROPE)
    b.line((1.15, -0.35, 0.28), (1.6, 0.0, 0.05), 0.015, r, segs=3)
    b.line((1.15, 0.35, 0.28), (1.6, 0.0, 0.05), 0.015, r, segs=3)
    b.line((1.6, 0.0, 0.03), (2.3, 0.3, 0.02), 0.015, r, segs=3)
    b.line((-0.2, -0.42, 0.36), (-0.2, 0.42, 0.36), 0.012, r, segs=3)
    return 0.45, 1.4


def k_pans(b):
    """Three shallow evaporation pans scraped into the crust, 1.6 m across, low salt walls, pink brine drying in two,
    the third a white crystal crust. A plank to walk between them."""
    rng = random.Random(1611)
    wall = b.m("wall", SALT_D)
    for i, (cx, cy, st) in enumerate([(-1.0, 0.3, 0), (0.7, 0.6, 0), (0.0, -0.9, 1)]):
        for k in range(14):
            a = k * 2 * math.pi / 14
            N._lump(b, (cx + math.cos(a) * 0.8, cy + math.sin(a) * 0.62, 0.0), 0.12, 1620 + i * 20 + k, wall, sub=1,
                    squash=(1.5, 1.2, 0.6))
        G._plate(b, (cx, cy, 0.01), 0.78, b.m("brine" if st == 0 else "crys", BRINE if st == 0 else (0.95, 0.93, 0.90)),
                 n=11, rng=rng, h=0.02)
    b.box((-0.15, 0.4, 0.05), (0.9, 0.22, 0.04), b.m("wood", WOOD), rot=0.2)
    return 0.15, 1.9


def k_rake(b):
    """A heap of raked salt crystals, a long wooden rake stuck in it, a flat shovel and a tin bucket beside it."""
    N._lump(b, (0, 0, -0.1), 0.55, 1631, b.m("salt", SALT), sub=2, squash=(1.2, 1.0, 0.8))
    N._lump(b, (0.5, 0.25, -0.05), 0.3, 1632, b.m("salt", SALT), sub=2, squash=(1.1, 1.0, 0.7))
    w = b.m("wood", WOOD)
    b.line((-0.1, 0.0, 0.25), (-0.5, -0.9, 1.7), 0.022, w, segs=5)
    b.box((-0.05, 0.08, 0.2), (0.6, 0.05, 0.08), w, rot=0.4)
    b.line((0.7, -0.5, 0.02), (1.3, -0.2, 0.55), 0.02, w, segs=5)
    b.box((0.62, -0.55, 0.03), (0.3, 0.26, 0.03), b.m("rust", RUST), rot=0.45)
    b.cyl((-0.7, 0.4, 0.13), 0.13, 0.26, b.m("tin", (0.56, 0.56, 0.54)), segs=12)
    return 1.7, 1.2


def k_shade(b):
    """A cutter's shade: a cloth sheet on four leaning poles, guy ropes to stakes, a water jug and a stool under it."""
    w = b.m("wood", WOOD)
    pts = [(-1.2, -1.0), (1.2, -1.0), (1.2, 1.0), (-1.2, 1.0)]
    hs = [1.7, 1.7, 2.1, 2.1]
    for (x, y), h in zip(pts, hs):
        b.line((x * 1.05, y * 1.05, 0.0), (x, y, h), 0.035, w, segs=5)
    me = bpy.data.meshes.new("sheet")
    vs = []
    n = 6
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = i / n, j / n
            x = -1.2 + 2.4 * u
            y = -1.0 + 2.0 * v
            z = 1.7 + 0.4 * v - 0.12 * math.sin(math.pi * u) * math.sin(math.pi * v)
            vs.append((x, y, z))
    faces = [[j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i] for j in range(n) for i in range(n)]
    me.from_pydata(vs, [], faces)
    ob = bpy.data.objects.new("sheet", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(b.m("cloth", CLOTH))
    T.C.attach(ob, b.root)
    r = b.m("rope", ROPE)
    for (x, y), h in zip(pts, hs):
        b.line((x, y, h), (x * 1.6, y * 1.7, 0.0), 0.008, r, segs=3)
    b.cyl((0.3, 0.2, 0.2), 0.14, 0.4, b.m("jug", (0.62, 0.40, 0.28)), segs=12)
    b.cyl((-0.4, -0.1, 0.2), 0.17, 0.04, w, segs=10)
    for a in range(3):
        aa = a * 2.1
        b.line((-0.4 + math.cos(aa) * 0.12, -0.1 + math.sin(aa) * 0.12, 0.0), (-0.4, -0.1, 0.2), 0.015, w, segs=3)
    return 2.2, 1.9


def k_pillar(b):
    """A wind-carved salt pillar 2.6 m tall: a narrow waist, an overhanging cap, layered bands, salt crumbs at its foot."""
    rng = random.Random(1651)
    mats = [b.m("salt", SALT), b.m("salt_d", SALT_D), b.m("crust", CRUST)]
    z = 0.0
    for k, r in enumerate([0.75, 0.62, 0.48, 0.38, 0.34, 0.42, 0.62, 0.72]):
        h = 0.34 if k < 7 else 0.28
        N._lump(b, (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), z + h / 2), r, 1652 + k, mats[k % 3], sub=2,
                squash=(1.0, 0.9, h / r * 0.75))
        z += h * 0.9
    for k in range(7):
        a = rng.uniform(0, 6.3)
        N._lump(b, (math.cos(a) * 0.9, math.sin(a) * 0.8, 0.0), rng.uniform(0.08, 0.16), 1670 + k, mats[0], sub=1)
    return 2.6, 1.0


def k_ridges(b):
    """Pressure ridges in the crust: raised polygon rims about 2-3 m across meeting in a ragged net, low (8-12 cm)."""
    rng = random.Random(1681)
    m = b.m("ridge", SALT)
    pts = [(rng.uniform(-2.2, 2.2), rng.uniform(-1.6, 1.6)) for _ in range(7)]
    done = set()
    for i, a in enumerate(pts):
        near = sorted(range(len(pts)), key=lambda j: (pts[j][0] - a[0]) ** 2 + (pts[j][1] - a[1]) ** 2)[1:4]
        for j in near:
            key = (min(i, j), max(i, j))
            if key in done:
                continue
            done.add(key)
            c = pts[j]
            segs = 5
            for s in range(segs):
                t0, t1 = s / segs, (s + 1) / segs
                p0 = (a[0] + (c[0] - a[0]) * t0, a[1] + (c[1] - a[1]) * t0)
                p1 = (a[0] + (c[0] - a[0]) * t1, a[1] + (c[1] - a[1]) * t1)
                N._lump(b, ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, -0.04),
                        0.12 + rng.uniform(-0.03, 0.03), 1690 + len(done) * 7 + s, m, sub=1, squash=(1.4, 1.4, 0.5))
    return 0.12, 2.8


def k_survey(b):
    """A first-wave survey pole: a 3 m alloy pole leaning a little, a faded orange flag rag, a cairn of salt-crusted
    stones round its foot, a numbered plate."""
    s = b.m("stone", (0.62, 0.56, 0.50))
    for k in range(6):
        a = k * 1.05
        N._lump(b, (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.05), 0.17, 1701 + k, s, sub=1)
    N._lump(b, (0, 0, 0.3), 0.17, 1708, s, sub=1)
    p = b.m("alloy", (0.66, 0.66, 0.64))
    b.line((0, 0, 0.0), (0.18, 0.1, 3.0), 0.03, p, segs=6)
    flag = b.m("flag", (0.82, 0.52, 0.32))
    b.box((0.37, 0.1, 2.72), (0.4, 0.015, 0.26), flag, rot=0.1)
    b.box((0.06, 0.06, 1.2), (0.2, 0.02, 0.14), b.m("plate", (0.40, 0.42, 0.42)))
    return 3.0, 0.6


SALTFLAT = {
    "sf_blocks": (k_blocks, ["trade", "salvage"], 3.8, 2.0),
    "sf_sled": (k_sled, ["travel", "trade"], 3.0, 1.2),
    "sf_pans": (k_pans, ["trade", "water"], 3.6, 3.2),
    "sf_rake": (k_rake, ["trade"], 2.4, 1.8),
    "sf_shade": (k_shade, ["camp", "cover"], 4.0, 3.6),
    "sf_pillar": (k_pillar, ["landmark"], 2.0, 2.0),
    "sf_ridges": (k_ridges, ["ground"], 5.2, 4.0),
    "sf_survey": (k_survey, ["lore", "clue", "landmark"], 1.2, 1.2),
}
T.KINDS.update(SALTFLAT)


if __name__ == "__main__":
    T.main()
