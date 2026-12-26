"""V3 world round 13d: creek life. A fish weir of stakes and woven withies across a shallow, a reed raft pulled up on
the bank, flat washing stones with a basket, a fish drying rack, a bird hide of reeds on the bank, net floats and a
coiled net on a post, a clay water jar half sunk in damp sand, a beaver-style stick dam of driftwood.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python creek2.py -- <cells dir> ck_weir,... --cells      (Grigor's PC)
    python3 blender/pixel_town/creek2.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
STAKE = (0.42, 0.34, 0.26)
WITHY = (0.56, 0.48, 0.34)
REED = (0.66, 0.60, 0.40)
DRIFT = (0.70, 0.64, 0.56)
STONE = (0.56, 0.54, 0.50)
CLAY = (0.66, 0.42, 0.28)
FISH = (0.62, 0.56, 0.50)
NET = (0.40, 0.38, 0.32)
FLOAT = (0.86, 0.50, 0.22)


def k_weir(b):
    """A fish weir: a V of sharpened stakes 4 m across, withies woven between them, a basket trap at the point."""
    s = b.m("stake", STAKE)
    w = b.m("withy", WITHY)
    pts = []
    for k in range(9):
        t = k / 8.0
        x = -2.0 + 4.0 * t
        y = -0.9 * (1.0 - abs(t - 0.5) * 2.0)
        pts.append((x, y))
        b.line((x, y, 0.0), (x, y, 0.75 + 0.1 * (k % 2)), 0.035, s, segs=5)
    for z in (0.25, 0.45, 0.65):
        for i in range(len(pts) - 1):
            b.line((pts[i][0], pts[i][1], z), (pts[i + 1][0], pts[i + 1][1], z + 0.03), 0.015, w, segs=3)
    tr = b.cyl((0.0, -1.25, 0.25), 0.22, 0.6, b.m("trap", WITHY), segs=10, axis="Y")
    return 0.85, 2.1


def k_raft(b):
    """A reed raft 3 m long pulled up on the bank: bundles of reeds lashed in three, a pole lying across it."""
    r = b.m("reed", REED)
    for y in (-0.32, 0.0, 0.32):
        o = b.cyl((0.0, y, 0.15), 0.16, 3.0, r, segs=10, axis="X")
        o.scale = (1.0, 1.0, 1.0)
    lash = b.m("lash", (0.40, 0.32, 0.22))
    for x in (-1.1, -0.2, 0.7):
        b.cyl((x, 0.0, 0.16), 0.52, 0.04, lash, segs=12, axis="X").scale = (1.0, 1.0, 0.36)
    b.line((-1.6, 0.6, 0.3), (1.8, -0.5, 0.32), 0.025, b.m("pole", STAKE), segs=5)
    return 0.35, 1.6


def k_washing(b):
    """Washing stones: three flat stones at the water's edge, a woven basket of cloth, a wooden beater."""
    st = b.m("stone", STONE)
    for k, (x, y, s) in enumerate(((-0.6, 0.0, 0.42), (0.3, -0.2, 0.36), (0.9, 0.3, 0.3))):
        N._lump(b, (x, y, -0.05), s, 1401 + k, st, sub=2, squash=(1.3, 1.0, 0.35), rough=0.1)
    b.cyl((-0.4, 0.75, 0.18), 0.3, 0.36, b.m("basket", WITHY), segs=14)
    b.dome((-0.4, 0.75, 0.36), 0.26, 0.12, b.m("cloth", (0.70, 0.62, 0.52)), segs=12)
    b.box((0.35, -0.2, 0.2), (0.5, 0.08, 0.05), b.m("beater", (0.62, 0.50, 0.36)), rot=0.5)
    return 0.55, 1.3


def k_fishrack(b):
    """A fish drying rack: two forked posts and a cross pole hung with split fish, a smudge fire below."""
    s = b.m("stake", STAKE)
    for x in (-1.0, 1.0):
        b.line((x, 0.0, 0.0), (x, 0.0, 1.5), 0.04, s, segs=5)
    b.line((-1.1, 0.0, 1.5), (1.1, 0.0, 1.5), 0.03, s, segs=5)
    f = b.m("fish", FISH)
    for k in range(7):
        x = -0.8 + k * 0.27
        o = b.box((x, 0.0, 1.25), (0.12, 0.03, 0.4), f)
        o.rotation_euler = (0, math.radians(4 * (k % 2)), 0)
    b.cyl((0.0, -0.3, 0.02), 0.3, 0.04, b.m("ash", (0.30, 0.28, 0.26)), segs=12)
    return 1.55, 1.2


def k_hide(b):
    """A bird hide on the bank: a low dome of bent withies thatched with reeds, a viewing slot facing the water."""
    r = b.m("reed", REED)
    d = b.dome((0, 0, 0), 1.1, 1.3, r, segs=16)
    d.scale = (1.1, 0.95, 1.3)
    b.box((0.0, -0.98, 0.85), (0.6, 0.1, 0.14), b.m("slot", (0.14, 0.12, 0.10)))
    rng = random.Random(1421)
    for k in range(18):
        a = rng.uniform(0, 6.28)
        b.line((math.cos(a) * 1.0, math.sin(a) * 0.85, 0.0), (math.cos(a) * 1.15, math.sin(a) * 1.0, 0.5 + rng.uniform(0, 0.3)), 0.012, r, segs=3)
    return 1.4, 1.2


def k_netpost(b):
    """A net post: a stake with a coiled net hung on it, a string of orange floats, a spare float in the sand."""
    b.line((0, 0, 0), (0, 0, 1.6), 0.05, b.m("stake", STAKE), segs=5)
    n = b.m("net", NET)
    nt = b.cyl((0.0, -0.05, 1.1), 0.22, 0.7, n, segs=12)
    nt.scale = (1.0, 0.6, 1.0)
    fl = b.m("float", FLOAT)
    for k in range(6):
        b.dome((0.15 + k * 0.08, -0.15, 0.8 - k * 0.12), 0.06, 0.06, fl, segs=8)
    b.dome((0.5, -0.5, 0.0), 0.08, 0.08, fl, segs=8)
    return 1.6, 0.6


def k_jar(b):
    """A clay water jar half sunk in damp sand to keep it cool, a flat stone lid, a gourd dipper."""
    j = b.dome((0, 0, -0.1), 0.35, 0.55, b.m("clay", CLAY), segs=16)
    b.cyl((0, 0, 0.47), 0.17, 0.08, b.m("clay", CLAY), segs=14)
    b.cyl((0, 0, 0.53), 0.2, 0.04, b.m("stone", STONE), segs=12)
    dm = b.m("damp", (0.62, 0.48, 0.36))
    for k, (dx, dy, r) in enumerate([(0.3, 0.15, 0.22), (-0.28, 0.2, 0.2), (-0.1, -0.32, 0.24), (0.2, -0.3, 0.16)]):
        N._lump(b, (dx, dy, -0.06), r, 1500 + k, dm, sub=1, squash=(1.6, 1.2, 0.35))
    b.dome((0.45, -0.2, 0.0), 0.1, 0.08, b.m("gourd", (0.72, 0.62, 0.38)), segs=10)
    b.line((0.45, -0.2, 0.06), (0.7, -0.35, 0.1), 0.015, b.m("gourd", (0.72, 0.62, 0.38)), segs=3)
    return 0.6, 0.7


def k_stickdam(b):
    """A tangle of driftwood and sticks jammed across a side channel 4 m long, mud packed in it, a few reeds."""
    rng = random.Random(1441)
    dr = b.m("drift", DRIFT)
    for k in range(24):
        x = rng.uniform(-2.0, 2.0)
        a = rng.uniform(-0.6, 0.6) + (0 if k % 3 else 1.57)
        l = rng.uniform(0.6, 1.6)
        z = rng.uniform(0.05, 0.45)
        b.line((x - math.cos(a) * l / 2, -math.sin(a) * l / 2, z), (x + math.cos(a) * l / 2, math.sin(a) * l / 2, z + rng.uniform(-0.1, 0.1)),
               rng.uniform(0.03, 0.07), dr, segs=5)
    N._lump(b, (0, 0, -0.1), 0.6, 1450, b.m("mud", (0.44, 0.34, 0.26)), sub=2, squash=(3.2, 0.7, 0.5))
    r = b.m("reed", (0.46, 0.54, 0.32))
    for k in range(8):
        x = rng.uniform(-1.6, 1.6)
        b.line((x, 0.5, 0.0), (x + rng.uniform(-0.1, 0.1), 0.55, 0.9), 0.012, r, segs=3)
    return 0.9, 2.1


CREEK2 = {
    "ck_weir": (k_weir, ["food", "water"], 4.4, 3.2),
    "ck_raft": (k_raft, ["travel", "water"], 3.4, 1.8),
    "ck_washing": (k_washing, ["life", "water"], 2.4, 2.2),
    "ck_fishrack": (k_fishrack, ["food", "camp"], 2.4, 1.2),
    "ck_hide": (k_hide, ["cover", "hunt"], 2.6, 2.4),
    "ck_netpost": (k_netpost, ["food"], 1.4, 1.2),
    "ck_jar": (k_jar, ["water"], 1.4, 1.4),
    "ck_stickdam": (k_stickdam, ["water", "fuel"], 4.6, 1.6),
}
T.KINDS.update(CREEK2)


if __name__ == "__main__":
    T.main()
