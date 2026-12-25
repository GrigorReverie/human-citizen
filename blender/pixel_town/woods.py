"""V3 world round 13a: the forest end's working woods. A hunter's blind of poles and cut branches, a big stump with
shelf fungus and axe marks, a pile of felled logs with chocks, a hollow standing trunk you can step into, a shed
antler set in the leaf litter, a bramble patch with dark berries, a sawhorse with a bucksaw and a part-cut log, a
moss carpet over a buried rock.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north. Open
sides face south / west (towards the camera).

    blender -b --python woods.py -- <cells dir> wd_blind,... --cells      (Grigor's PC)
    python3 blender/pixel_town/woods.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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

C = T.C
BARK = (0.36, 0.28, 0.22)
WOOD = (0.62, 0.48, 0.34)
CUT = (0.78, 0.64, 0.46)
LEAF = (0.30, 0.40, 0.24)
DRYLEAF = (0.50, 0.40, 0.26)
MOSS = (0.34, 0.48, 0.26)
FUNGUS = (0.82, 0.66, 0.42)
BONE = (0.84, 0.78, 0.66)
BERRY = (0.24, 0.12, 0.22)
METAL = (0.52, 0.52, 0.50)


def _litter(b, rng, n, rx, ry, seed=0):
    for k in range(n):
        b.box((rng.uniform(-rx, rx), rng.uniform(-ry, ry), 0.01), (0.14, 0.08, 0.015),
              b.m("litter%d" % (k % 2), DRYLEAF if k % 2 else (0.44, 0.36, 0.24)), rot=rng.uniform(0, 3.14))


def k_blind(b):
    """A hunter's blind 2 m across: a ring of leaning poles woven with cut leafy branches, open on the south side
    with a log seat inside and a gap to watch from on the north."""
    rng = random.Random(1001)
    w = b.m("pole", (0.50, 0.40, 0.30))
    lf = b.m("cutbranch", (0.52, 0.50, 0.30))     # cut branches dry out: paler than the living floor
    for k in range(16):
        a = k * 2 * math.pi / 16
        if -2.2 < a - math.pi * 1.5 < 0.6:      # the open south side
            continue
        x, y = math.cos(a) * 1.0, math.sin(a) * 1.0
        b.line((x, y, 0.0), (x * 0.25, y * 0.25, 1.7), 0.035, w, segs=5)
        for j in range(3):
            z = 0.4 + j * 0.45
            t = z / 1.7
            bx, by = x * (1 - 0.75 * t), y * (1 - 0.75 * t)
            ob = b.dome((bx, by, z), 0.28, 0.16, lf, segs=8)
            ob.scale = (0.28, 0.22, 0.16)
    b.cyl((0.0, 0.2, 0.2), 0.14, 0.9, b.m("seat", WOOD), segs=10, axis="X")
    _litter(b, rng, 14, 1.4, 1.4)
    return 1.8, 1.2


def k_stump(b):
    """A big stump 1.2 m across cut at knee height, axe marks round its side, shelf fungus in tiers, roots
    gripping the ground."""
    b.cyl((0, 0, 0.3), 0.6, 0.6, b.m("bark", BARK), segs=16)
    b.cyl((0, 0, 0.605), 0.55, 0.02, b.m("cut", CUT), segs=16)
    for k in range(4):
        b.cyl((0, 0, 0.61), 0.12 + k * 0.12, 0.005, b.m("ring", (0.66, 0.52, 0.36)), segs=16)
    rng = random.Random(1011)
    for k in range(6):
        a = k * 1.05 + rng.uniform(-0.2, 0.2)
        b.line((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.25), (math.cos(a) * 1.0, math.sin(a) * 1.0, 0.0), 0.09, b.m("bark", BARK), segs=6)
    f = b.m("fungus", FUNGUS)
    for k, (a, z) in enumerate(((-1.9, 0.45), (-1.6, 0.32), (-2.2, 0.2), (-1.2, 0.5))):
        sh = b.dome((math.cos(a) * 0.6, math.sin(a) * 0.6, z), 0.16, 0.05, f, segs=10)
        sh.scale = (0.16, 0.12, 0.05)
    for k in range(5):
        a = -0.6 + k * 0.25
        b.box((math.cos(a) * 0.6, math.sin(a) * 0.6, 0.45), (0.12, 0.03, 0.05), b.m("cut", CUT), rot=a + 1.57)
    return 0.65, 1.0


def k_logpile(b):
    """Felled trunks stacked 4 m long on skid poles, chocked at the ends, bark peeling, sawdust round the cut ends."""
    rng = random.Random(1021)
    for x in (-1.3, 1.3):
        b.cyl((x, 0, 0.06), 0.06, 1.6, b.m("skid", WOOD), segs=8, axis="Y")
    rows = ((-0.45, 0.32), (0.0, 0.32), (0.45, 0.32), (-0.22, 0.85), (0.22, 0.85))
    for k, (y, z) in enumerate(rows):
        r = rng.uniform(0.2, 0.26)
        b.cyl((rng.uniform(-0.1, 0.1), y, z - 0.1 + r * 0.5), r, 4.0, b.m("bark", BARK), segs=12, axis="X")
        b.cyl((-2.01, y, z - 0.1 + r * 0.5), r * 0.92, 0.02, b.m("cut", CUT), segs=12, axis="X")
    for y in (-0.75, 0.75):
        b.box((1.3, y, 0.15), (0.12, 0.12, 0.25), b.m("chock", WOOD))
    for k in range(8):
        b.box((-2.3 + rng.uniform(-0.3, 0.3), rng.uniform(-0.6, 0.6), 0.005), (0.1, 0.1, 0.01), b.m("dust", CUT), rot=rng.uniform(0, 3))
    return 1.1, 2.2


def k_hollow(b):
    """A hollow standing trunk 4 m tall, the heart rotted out, a tall split on the south side big enough to step
    into, moss up its north side, a broken top."""
    bk = b.m("bark", BARK)
    rng = random.Random(1031)
    for k in range(14):
        a = k * 2 * math.pi / 14
        if -2.05 < a - math.pi * 1.5 < 0.25:
            h = 0.3
        else:
            h = 3.2 + rng.uniform(-0.6, 0.8)
        b.box((math.cos(a) * 0.75, math.sin(a) * 0.75, h / 2), (0.36, 0.18, h), bk, rot=a + math.pi / 2)
    b.cyl((0, 0, 0.02), 0.6, 0.04, b.m("rot", (0.24, 0.18, 0.14)), segs=14)
    m = b.m("moss", MOSS)
    for k in range(5):
        a = math.pi * 0.5 + (k - 2) * 0.35
        b.box((math.cos(a) * 0.86, math.sin(a) * 0.86, 0.9 + k * 0.2), (0.3, 0.04, 1.4), m, rot=a + math.pi / 2)
    _litter(b, rng, 10, 1.3, 1.3)
    return 4.0, 1.0


def k_antlers(b):
    """A shed antler set lying in the leaf litter: two pale branched beams, a little moss on one, a skull plate."""
    bn = b.m("antler", BONE)
    rng = random.Random(1041)
    for sx, rot in ((-1, 0.4), (1, -0.6)):
        x0, y0 = sx * 0.35, 0.0
        x1, y1 = x0 + sx * 0.5 * math.cos(rot), y0 + 0.6 * math.sin(rot + 1.2)
        b.line((x0, y0, 0.05), (x1, y1, 0.12), 0.045, bn, segs=5)
        for t in (0.35, 0.65, 1.0):
            px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            b.line((px, py, 0.06 + 0.06 * t), (px + sx * 0.12, py + 0.15, 0.25 + 0.1 * t), 0.03, bn, segs=4)
    b.dome((0, 0, 0), 0.14, 0.06, bn, segs=10)
    _litter(b, rng, 12, 0.9, 0.7)
    return 0.35, 0.8


def k_bramble(b):
    """A bramble patch 2.5 m across: arching thorny canes, dark leaves, clusters of near-black berries."""
    rng = random.Random(1051)
    cane = b.m("cane", (0.40, 0.26, 0.24))
    lf = b.m("leaf", (0.26, 0.36, 0.22))
    bb = b.m("berry", BERRY)
    for k in range(22):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.2, 1.1)
        x0, y0 = math.cos(a) * r * 0.4, math.sin(a) * r * 0.4
        x1, y1 = math.cos(a) * (r + 0.3), math.sin(a) * (r + 0.3)
        zt = rng.uniform(0.5, 1.0)
        b.line((x0, y0, 0.0), ((x0 + x1) / 2, (y0 + y1) / 2, zt), 0.012, cane, segs=4)
        b.line(((x0 + x1) / 2, (y0 + y1) / 2, zt), (x1, y1, 0.15), 0.01, cane, segs=4)
        ob = b.dome(((x0 + x1) / 2, (y0 + y1) / 2, zt - 0.08), 0.2, 0.1, lf, segs=8)
        ob.scale = (0.2, 0.16, 0.1)
        if k % 2 == 0:
            for j in range(3):
                b.dome((x1 * 0.8 + j * 0.04, y1 * 0.8, 0.35 + j * 0.03), 0.03, 0.03, bb, segs=6)
    return 1.0, 1.3


def k_sawhorse(b):
    """A sawhorse of crossed poles with a log half cut through, a bucksaw hung on it, rounds and sawdust below."""
    w = b.m("pole", WOOD)
    for x in (-0.5, 0.5):
        b.line((x, -0.4, 0.0), (x, 0.3, 0.95), 0.04, w, segs=5)
        b.line((x, 0.4, 0.0), (x, -0.3, 0.95), 0.04, w, segs=5)
    b.line((-0.7, 0, 0.55), (0.7, 0, 0.55), 0.035, w, segs=5)
    b.cyl((0.2, 0, 0.88), 0.16, 2.2, b.m("bark", BARK), segs=10, axis="X")
    b.cyl((-0.4, 0, 0.88), 0.15, 0.03, b.m("cut", CUT), segs=10, axis="X")
    s = b.m("saw", METAL)
    b.line((0.75, -0.3, 1.1), (0.75, -0.3, 0.45), 0.02, b.m("frame", WOOD), segs=4)
    b.line((0.75, -0.3, 1.1), (1.15, -0.3, 0.75), 0.02, b.m("frame", WOOD), segs=4)
    b.line((0.75, -0.3, 0.45), (1.15, -0.3, 0.75), 0.008, s, segs=3)
    rng = random.Random(1061)
    for k in range(3):
        b.cyl((rng.uniform(-1.0, 1.0), -0.8 + rng.uniform(-0.2, 0.2), 0.13), 0.15, 0.26, b.m("bark", BARK), segs=10)
    for k in range(10):
        b.box((rng.uniform(-0.8, 0.4), rng.uniform(-0.4, 0.4), 0.005), (0.06, 0.06, 0.01), b.m("cut", CUT), rot=rng.uniform(0, 3))
    return 1.1, 1.3


def k_moss(b):
    """A moss carpet over a buried rock: a low green hump 3 m across with paler cushions, a few stones poking
    through, leaf litter round its edge."""
    m = b.m("moss", MOSS)
    N._lump(b, (0, 0, -0.35), 1.4, 1071, m, squash=(1.1, 0.9, 0.35), rough=0.1)
    rng = random.Random(1072)
    for k in range(10):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.2, 1.1)
        ob = b.dome((math.cos(a) * r, math.sin(a) * r * 0.8, 0.1 + 0.15 * (1 - r / 1.2)), 0.2, 0.08, b.m("cushion", (0.46, 0.56, 0.30)), segs=8)
    for k in range(3):
        N._lump(b, (rng.uniform(-0.8, 0.8), rng.uniform(-0.6, 0.6), 0.05), 0.15, 1080 + k, b.m("stone", (0.50, 0.46, 0.42)),
                sub=2, squash=(1, 1, 0.8))
    _litter(b, rng, 16, 1.8, 1.5)
    return 0.4, 1.6


WOODS = {
    "wd_blind": (k_blind, ["cover", "hunt", "camp"], 2.8, 2.8),
    "wd_stump": (k_stump, ["clue", "food"], 2.2, 2.2),
    "wd_logpile": (k_logpile, ["fuel", "cover", "salvage"], 4.8, 2.2),
    "wd_hollow": (k_hollow, ["cover", "wild", "landmark"], 2.0, 2.0),
    "wd_antlers": (k_antlers, ["clue", "loot", "wild"], 1.6, 1.4),
    "wd_bramble": (k_bramble, ["food", "cover"], 2.6, 2.6),
    "wd_sawhorse": (k_sawhorse, ["camp", "fuel"], 2.6, 2.0),
    "wd_moss": (k_moss, ["ground"], 3.6, 3.2),
}
T.KINDS.update(WOODS)


if __name__ == "__main__":
    T.main()
