"""V3 world round 10e: forest nature 2 (the forest up the creek had trees + undergrowth but few landmarks).
A giant fallen trunk with its root plate torn up, a rock spring with a trickle and a pool, a dead standing snag full
of woodpecker holes, a huge moss-covered erratic boulder, a burrow mound with a scraped run, a big nest on a broken
stump, roots arching over a rock, a bank of big ferns.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python forest2.py -- <cells dir> fn_fallen,... --cells      (Grigor's PC)
    python3 blender/pixel_town/forest2.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
BARK = (0.36, 0.29, 0.22)
WOOD = (0.62, 0.50, 0.36)
MOSS = (0.32, 0.44, 0.22)
MOSS2 = (0.40, 0.52, 0.26)
ROCK = (0.50, 0.50, 0.48)
SOIL = (0.34, 0.26, 0.18)
FERN = (0.30, 0.50, 0.22)
WATER = (0.28, 0.42, 0.50)


def k_fallen(b):
    """A giant fallen trunk 9 m long, 1 m thick, moss along its top, its root plate standing up at the west end
    with the hole it tore out, shelf fungus on the side."""
    bark = b.m("bark", BARK)
    ob = b.cyl((0.6, 0, 0.5), 0.5, 9.0, bark, segs=16, axis="X")
    b.cyl((0.6, 0.05, 0.85), 0.42, 8.6, b.m("moss", MOSS), segs=12, axis="X").scale = (1.0, 0.8, 0.5)
    b.cyl((5.15, 0, 0.5), 0.46, 0.05, b.m("cut", WOOD), segs=16, axis="X")
    # root plate: a disc of soil and roots standing on edge
    ob = b.cyl((-4.0, 0, 1.3), 1.6, 0.4, b.m("soil", SOIL), segs=20, axis="X")
    rng = random.Random(701)
    for k in range(10):
        a = k / 10 * 6.28
        b.line((-4.2, math.cos(a) * 1.2, 1.3 + math.sin(a) * 1.2), (-4.6 - rng.uniform(0, 0.6), math.cos(a) * 2.0, max(0.0, 1.3 + math.sin(a) * 2.0)),
               0.05, b.m("root", (0.40, 0.32, 0.24)), segs=4)
    b.cyl((-3.2, 0, 0.01), 1.3, 0.02, b.m("hole", (0.18, 0.14, 0.10)), segs=18)
    for k in range(4):
        b.box((-1.0 + k * 1.6, -0.48, 0.55 + rng.uniform(-0.1, 0.1)), (0.3, 0.12, 0.04), b.m("fungus", (0.80, 0.66, 0.44)))
    return 2.9, 1.8


def k_spring(b):
    """A rock spring: water runs out of a cleft in a mossy rock into a small round pool ringed with stones and moss."""
    N._lump(b, (0, 0.8, 0.5), 1.1, 711, b.m("rock", ROCK), sub=3, rough=0.2, squash=(1.3, 0.8, 0.9))
    N._lump(b, (0.2, 0.9, 1.62), 0.75, 712, b.m("moss", MOSS2), sub=2, rough=0.25, squash=(1.2, 0.7, 0.4))
    b.box((0.0, 0.05, 0.45), (0.12, 0.05, 0.5), b.m("trickle", (0.60, 0.74, 0.80)))
    b.cyl((0, -0.7, 0.02), 0.85, 0.04, b.m("water", WATER), segs=20)
    rng = random.Random(713)
    for k in range(9):
        a = k / 9 * 6.28
        N._lump(b, (math.cos(a) * 0.95, -0.7 + math.sin(a) * 0.95, 0.05), 0.18, 714 + k, b.m("stone", (0.56, 0.55, 0.52)), sub=1, squash=(1.2, 1.0, 0.6))
    return 1.5, 1.4


def k_snag(b):
    """A dead standing snag 7 m tall, broken top, bark half gone, woodpecker holes, one dead limb."""
    b.cyl((0, 0, 3.5), 0.32, 7.0, b.m("dead", (0.58, 0.52, 0.44)), segs=12)
    ob = b.cyl((0.05, 0.0, 2.0), 0.34, 4.0, b.m("bark", BARK), segs=12)
    rng = random.Random(721)
    for k in range(6):
        z = 2.5 + k * 0.7
        a = rng.uniform(-1.8, -0.6)
        b.cyl((math.cos(a) * 0.3, math.sin(a) * 0.3, z), 0.05, 0.08, b.m("hole", (0.10, 0.08, 0.06)), segs=8, axis="Y")
    b.line((0.1, 0, 4.5), (1.6, 0.3, 5.6), 0.07, b.m("dead", (0.58, 0.52, 0.44)), segs=6)
    for k in range(5):
        b.line((0, 0, 6.9), (math.cos(k) * 0.3, math.sin(k) * 0.3, 7.3 + rng.uniform(0, 0.4)), 0.06, b.m("dead", (0.58, 0.52, 0.44)), segs=4)
    return 7.3, 0.5


def k_erratic(b):
    """A huge erratic boulder 4 m high left by old ice, moss blanket on top, ferns at its foot."""
    N._lump(b, (0, 0, 1.8), 2.3, 731, b.m("rock", ROCK), sub=3, rough=0.16, squash=(1.2, 1.0, 0.9))
    N._lump(b, (0.1, 0.2, 4.05), 1.7, 732, b.m("moss", MOSS), sub=3, rough=0.25, squash=(1.05, 0.9, 0.35))
    rng = random.Random(733)
    for k in range(7):
        a = rng.uniform(3.4, 6.0)
        x, y = math.cos(a) * 2.7, math.sin(a) * 2.3
        for j in range(5):
            d = j / 5 * 6.28
            b.line((x, y, 0), (x + math.cos(d) * 0.5, y + math.sin(d) * 0.5, 0.45), 0.04, b.m("fern", FERN), segs=3)
    return 4.0, 2.8


def k_burrow(b):
    """A burrow mound: a heap of dug soil, a dark entrance facing the camera, a scraped run and scattered stones."""
    N._lump(b, (0, 0.3, 0.0), 1.0, 741, b.m("soil", SOIL), sub=2, rough=0.12, squash=(1.4, 1.1, 0.45))
    b.box((0.0, -0.5, 0.18), (0.42, 0.3, 0.3), b.m("hole", (0.08, 0.06, 0.05)))
    b.box((0.2, -1.4, 0.01), (0.6, 1.4, 0.02), b.m("run", (0.46, 0.36, 0.24)), rot=0.2)
    rng = random.Random(742)
    for k in range(6):
        N._lump(b, (rng.uniform(-1.2, 1.2), rng.uniform(-1.6, 0.6), 0.03), 0.09, 743 + k, b.m("stone", (0.56, 0.55, 0.52)), sub=1)
    return 0.5, 1.4


def k_nest(b):
    """A broken-off stump 3 m tall with a big stick nest on top (something large roosts here)."""
    b.cyl((0, 0, 1.5), 0.45, 3.0, b.m("bark", BARK), segs=14)
    b.cyl((0, 0, 3.02), 0.42, 0.04, b.m("cut", WOOD), segs=14)
    rng = random.Random(751)
    st = b.m("stick", (0.48, 0.40, 0.30))
    for k in range(26):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.3, 0.75)
        b.line((math.cos(a) * r, math.sin(a) * r, 3.05 + rng.uniform(0, 0.25)), (math.cos(a + 1.2) * r, math.sin(a + 1.2) * r, 3.1 + rng.uniform(0, 0.25)), 0.025, st, segs=3)
    b.dome((0, 0, 3.15), 0.35, 0.08, b.m("down", (0.82, 0.78, 0.70)), segs=12)
    for k in range(2):
        b.box((0.1 + k * 0.15, -0.05, 3.2), (0.07, 0.07, 0.05), b.m("egg", (0.86, 0.84, 0.74)))
    return 3.4, 0.9


def k_rootarch(b):
    """A tree grown over a boulder: its roots arch over the rock and down to the ground either side."""
    N._lump(b, (0, 0, 0.7), 0.9, 761, b.m("rock", ROCK), sub=3, rough=0.18, squash=(1.2, 1.0, 0.9))
    bark = b.m("bark", BARK)
    b.cyl((0, 0.1, 3.0), 0.32, 3.0, bark, segs=12)
    for k in range(7):
        a = k / 7 * 6.28
        b.line((0, 0.1, 1.6), (math.cos(a) * 0.8, 0.1 + math.sin(a) * 0.8, 1.2), 0.1, bark, segs=6)
        b.line((math.cos(a) * 0.8, 0.1 + math.sin(a) * 0.8, 1.2), (math.cos(a) * 1.4, 0.1 + math.sin(a) * 1.3, 0.0), 0.08, bark, segs=6)
    for k in range(5):
        N._lump(b, (math.cos(k * 1.3) * 1.1, math.sin(k * 1.3) * 1.0, 4.8 + (k % 2) * 0.5), 1.1, 762 + k, b.m("leaf", (0.24, 0.40, 0.20)), sub=2, rough=0.3)
    return 5.8, 1.8


def k_ferns(b):
    """A bank of big ferns 1 m high, a dense patch for cover (he can crouch in it)."""
    rng = random.Random(771)
    f = [b.m("fern", FERN), b.m("fern2", (0.36, 0.56, 0.26))]
    for k in range(14):
        x, y = rng.uniform(-1.4, 1.4), rng.uniform(-0.9, 0.9)
        for j in range(7):
            d = j / 7 * 6.28 + rng.uniform(-0.2, 0.2)
            l = rng.uniform(0.6, 0.9)
            b.line((x, y, 0), (x + math.cos(d) * l, y + math.sin(d) * l, rng.uniform(0.6, 1.0)), 0.035, f[(k + j) % 2], segs=3)
    return 1.0, 1.7


FOREST2 = {
    "fn_fallen": (k_fallen, ["cover", "climb", "landmark"], 10.0, 4.0),
    "fn_spring": (k_spring, ["water", "use"], 2.6, 2.8),
    "fn_snag": (k_snag, ["landmark"], 3.2, 1.6),
    "fn_erratic": (k_erratic, ["cover", "landmark", "climb"], 5.6, 5.0),
    "fn_burrow": (k_burrow, ["clue", "animal"], 2.4, 3.2),
    "fn_nest": (k_nest, ["clue", "animal"], 1.6, 1.6),
    "fn_rootarch": (k_rootarch, ["landmark", "cover"], 3.6, 3.4),
    "fn_ferns": (k_ferns, ["hide"], 3.6, 2.6),
}
T.KINDS.update(FOREST2)


if __name__ == "__main__":
    T.main()
