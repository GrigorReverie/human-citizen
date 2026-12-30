"""V3 world round 11b: desert flora 2, colour and silhouette variety for the dry valley: an ocotillo (whips with red
tips), an agave rosette, a cholla (fuzzy jointed arms), a flowering brittlebush (yellow), desert marigold clumps,
a desert willow (pink blooms, the one soft tree), a yucca tree (spiky crown on a shaggy trunk), a dry-wash stone bed.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python flora.py -- <cells dir> dsr_ocotillo,... --cells      (Grigor's PC)
    python3 blender/pixel_town/flora.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
STEM = (0.46, 0.44, 0.34)
GREEN = (0.40, 0.50, 0.30)
AGAVE = (0.52, 0.62, 0.56)
YELLOW = (0.92, 0.78, 0.22)
PINK = (0.86, 0.56, 0.66)
RED = (0.82, 0.24, 0.16)
STONE = (0.62, 0.56, 0.48)


def k_ocotillo(b):
    """An ocotillo: a dozen long thorny whips fanning from the ground, red flower tips."""
    rng = random.Random(801)
    for k in range(12):
        a = rng.uniform(0, 6.28)
        lean = rng.uniform(0.15, 0.45)
        l = rng.uniform(2.6, 3.6)
        top = (math.cos(a) * math.sin(lean) * l, math.sin(a) * math.sin(lean) * l, math.cos(lean) * l)
        b.line((0, 0, 0), top, 0.03, b.m("whip", STEM), segs=4)
        b.line(top, (top[0] * 1.04, top[1] * 1.04, top[2] + 0.25), 0.04, b.m("tip", RED), segs=4)
    return 3.8, 1.4


def k_agave(b):
    """An agave rosette 1.6 m across: thick blue-green leaves curling out, one flower stalk."""
    rng = random.Random(811)
    for k in range(18):
        a = k / 18 * 6.28 + rng.uniform(-0.1, 0.1)
        l = rng.uniform(0.6, 0.85)
        up = rng.uniform(0.4, 0.9)
        b.line((0, 0, 0.05), (math.cos(a) * l, math.sin(a) * l, up), 0.06, b.m("leaf", AGAVE), segs=4)
    b.line((0, 0, 0.1), (0.1, 0.05, 2.4), 0.04, b.m("stalk", STEM), segs=4)
    for k in range(4):
        z = 1.8 + k * 0.18
        b.dome((0.08, 0.04, z), 0.15, 0.06, b.m("bloom", YELLOW), segs=8)
    return 2.5, 0.9


def k_cholla(b):
    """A cholla: a short trunk of jointed fuzzy arms, pale gold spines catching the light."""
    rng = random.Random(821)
    f = b.m("fuzz", (0.78, 0.74, 0.50))
    b.cyl((0, 0, 0.4), 0.09, 0.8, b.m("trunk", (0.36, 0.32, 0.26)), segs=8)

    def arm(p, d, n):
        if n <= 0:
            return
        e = (p[0] + math.cos(d) * 0.35, p[1] + math.sin(d) * 0.35, p[2] + 0.25)
        b.line(p, e, 0.08, f, segs=6)
        arm(e, d + rng.uniform(-0.9, 0.9), n - 1)
        if rng.random() < 0.5:
            arm(e, d + rng.uniform(1.2, 2.2), n - 2)
    for k in range(4):
        arm((0, 0, 0.8), k * 1.57 + rng.uniform(-0.3, 0.3), 3)
    return 1.9, 0.9


def k_brittle(b):
    """A brittlebush in flower: a grey-green dome with yellow daisy heads standing over it."""
    N._lump(b, (0, 0, 0.35), 0.55, 831, b.m("bush", (0.58, 0.62, 0.52)), sub=2, rough=0.3, squash=(1.1, 1.0, 0.7))
    rng = random.Random(832)
    for k in range(22):
        a, r = rng.uniform(0, 6.28), rng.uniform(0, 0.5)
        x, y = math.cos(a) * r, math.sin(a) * r
        z = 0.7 + rng.uniform(0, 0.25)
        b.line((x * 0.8, y * 0.8, 0.5), (x, y, z), 0.008, b.m("stem", STEM), segs=3)
        b.dome((x, y, z), 0.05, 0.02, b.m("flower", YELLOW), segs=8)
    return 1.0, 0.7


def k_marigold(b):
    """Desert marigold clumps: low silver leaves and a scatter of bright yellow flowers, three tufts."""
    rng = random.Random(841)
    for t in range(3):
        cx, cy = rng.uniform(-0.6, 0.6), rng.uniform(-0.4, 0.4)
        N._lump(b, (cx, cy, 0.08), 0.22, 842 + t, b.m("leaves", (0.66, 0.70, 0.62)), sub=2, rough=0.3, squash=(1.2, 1.0, 0.5))
        for k in range(8):
            a, r = rng.uniform(0, 6.28), rng.uniform(0, 0.25)
            z = 0.25 + rng.uniform(0, 0.15)
            b.line((cx, cy, 0.1), (cx + math.cos(a) * r, cy + math.sin(a) * r, z), 0.006, b.m("stem", STEM), segs=3)
            b.dome((cx + math.cos(a) * r, cy + math.sin(a) * r, z), 0.04, 0.015, b.m("flower", YELLOW), segs=8)
    return 0.45, 0.9


def k_willow(b):
    """A desert willow 5 m tall: a leaning twin trunk, a loose crown of narrow leaves and pink trumpet flowers."""
    bark = b.m("bark", (0.44, 0.38, 0.32))
    b.line((0, 0, 0), (0.5, 0.2, 2.2), 0.14, bark, segs=8)
    b.line((0.1, 0, 0), (-0.4, -0.2, 2.0), 0.11, bark, segs=8)
    rng = random.Random(851)
    clumps = []
    for k in range(9):
        c = (rng.uniform(-1.6, 1.6), rng.uniform(-1.2, 1.2), rng.uniform(2.6, 4.4))
        r = rng.uniform(0.6, 0.9)
        clumps.append((c, r))
        N._lump(b, c, r, 852 + k, b.m("leaf", (0.44, 0.54, 0.32)), sub=2, rough=0.35)
    for k in range(30):
        # blooms sit on the clumps' upper surfaces (random points float in the air)
        c, r = clumps[k % len(clumps)]
        a, e = rng.uniform(0, 6.28), rng.uniform(0.2, 1.2)
        p = (c[0] + math.cos(a) * math.cos(e) * r * 1.25, c[1] + math.sin(a) * math.cos(e) * r * 1.25, c[2] + math.sin(e) * r * 1.25)
        b.dome(p, 0.12, 0.09, b.m("bloom", PINK), segs=8)
    return 5.0, 2.0


def k_yuccatree(b):
    """A yucca tree 4 m tall: a shaggy trunk (dead leaves hanging), two branches, each ending in a spiky crown."""
    shag = b.m("shag", (0.56, 0.48, 0.36))
    b.cyl((0, 0, 1.3), 0.2, 2.6, shag, segs=10)
    rng = random.Random(861)
    tips = [(0.9, 0.2, 3.4), (-0.7, -0.3, 3.8), (0.1, 0.5, 4.1)]
    for t in tips:
        b.line((0, 0, 2.5), t, 0.13, shag, segs=8)
        for k in range(16):
            a = rng.uniform(0, 6.28)
            up = rng.uniform(-0.3, 0.9)
            b.line(t, (t[0] + math.cos(a) * 0.55, t[1] + math.sin(a) * 0.55, t[2] + up * 0.55), 0.025, b.m("spike", GREEN), segs=3)
    return 4.6, 1.6


def k_wash(b):
    """A dry-wash stone bed: rounded cobbles and pale gravel along a shallow runnel 6 m long (water ran here once)."""
    b.box((0, 0, 0.005), (6.0, 1.0, 0.01), b.m("gravel", (0.80, 0.72, 0.58)))
    rng = random.Random(871)
    for k in range(30):
        x, y = rng.uniform(-2.9, 2.9), rng.uniform(-0.6, 0.6)
        s = rng.uniform(0.08, 0.22)
        N._lump(b, (x, y, 0.02), s, 872 + k, b.m("cob%d" % (k % 2), STONE if k % 2 else (0.52, 0.48, 0.44)), sub=1, rough=0.1, squash=(1.2, 1.0, 0.6))
    return 0.25, 3.0


FLORA = {
    "dsr_ocotillo": (k_ocotillo, ["plant", "cover"], 2.6, 2.6),
    "dsr_agave": (k_agave, ["plant", "food"], 1.8, 1.8),
    "dsr_cholla": (k_cholla, ["plant", "spines"], 1.8, 1.8),
    "dsr_brittle": (k_brittle, ["plant", "hide"], 1.4, 1.4),
    "dsr_marigold": (k_marigold, ["plant"], 1.6, 1.2),
    "dsr_willow": (k_willow, ["tree", "shade"], 4.0, 3.2),
    "dsr_yuccatree": (k_yuccatree, ["tree", "landmark"], 2.6, 2.0),
    "dsr_wash": (k_wash, ["ground", "trail"], 6.4, 1.6),
}
T.KINDS.update(FLORA)


if __name__ == "__main__":
    T.main()
