"""V3 world round 9c: forest life kit for the clearing up the creek (and every forest after it): a plank footbridge
over the stream, a hunter's tree stand, a woodpile, a cut stump with an axe in it, a ring of pale mushrooms, a log
bench round a fire spot, a trail marker post, a lean-to shelter of branches and a tarp.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Fronts face south (the camera).

    blender -b --python forest.py -- <cells dir> for_bridge,... --cells      (Grigor's PC)
    python3 blender/pixel_town/forest.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402
import nature as N  # noqa: E402  (lumps, branches)

C = T.C
PLANK = (0.50, 0.40, 0.29)
LOG = (0.40, 0.31, 0.23)
CUT = (0.80, 0.66, 0.46)
MOSS = (0.34, 0.44, 0.24)
TARP = (0.36, 0.46, 0.40)


def k_bridge(b):
    """A plank footbridge 6 m long over the stream: two log stringers, planks, a rope rail one side on posts."""
    log = b.m("log", LOG)
    for y in (-0.55, 0.55):
        b.line((-3.0, y, 0.25), (3.0, y, 0.35), 0.16, log, segs=8)
    pl = b.m("plank", PLANK)
    pl2 = b.m("plank2", (0.44, 0.35, 0.25))
    for k in range(19):
        x = -2.8 + k * 0.31
        b.box((x, 0, 0.45 + k * 0.004), (0.26, 1.4, 0.05), pl if k % 3 else pl2, rot=random.Random(k).uniform(-0.03, 0.03))
    for x in (-2.8, 0.0, 2.8):
        b.line((x, 0.72, 0.4), (x, 0.72, 1.35), 0.05, log, segs=6)
    b.line((-2.8, 0.72, 1.3), (0.0, 0.72, 1.24), 0.018, b.m("rope", (0.62, 0.52, 0.34)), segs=4)
    b.line((0.0, 0.72, 1.24), (2.8, 0.72, 1.3), 0.018, b.m("rope", (0.62, 0.52, 0.34)), segs=4)
    for x in (-3.2, 3.2):
        N._lump(b, (x, 0, 0), 0.45, 300 + int(x), b.m("bankstone", (0.48, 0.47, 0.44)), sub=2, squash=(1, 1.4, 0.6))
    return 1.5, 3.2


def k_stand(b):
    """A hunter's tree stand: a ladder up a lone trunk to a small platform with a rail, 4 m up."""
    bark = b.m("bark", (0.38, 0.32, 0.26))
    b.line((0, 0.3, 0), (0.05, 0.3, 7.0), 0.22, bark, segs=10)
    wood = b.m("standwood", PLANK)
    b.box((0, 0, 4.0), (1.4, 1.2, 0.08), wood)
    for (x, y) in ((-0.65, -0.55), (0.65, -0.55)):
        b.line((x, y, 4.0), (x, y, 4.9), 0.035, wood, segs=6)
    b.line((-0.65, -0.55, 4.85), (0.65, -0.55, 4.85), 0.03, wood, segs=6)
    b.line((-0.65, -0.55, 3.95), (0.0, 0.3, 2.6), 0.04, wood, segs=6)
    b.line((0.65, -0.55, 3.95), (0.0, 0.3, 2.6), 0.04, wood, segs=6)
    for x in (-0.25, 0.25):
        b.line((x, -1.5, 0), (x, -0.6, 4.0), 0.03, wood, segs=6)
    for k in range(9):
        t = (k + 0.5) / 9.5
        b.line((-0.25, -1.5 + 0.9 * t, 4.0 * t), (0.25, -1.5 + 0.9 * t, 4.0 * t), 0.02, wood, segs=4)
    b.box((0.3, 0.2, 4.25), (0.4, 0.35, 0.4), b.m("seatbox", (0.40, 0.42, 0.34)))
    rng = random.Random(311)
    for k in range(10):
        a = rng.uniform(0, 6.28)
        b.line((0.05, 0.3, rng.uniform(5.0, 6.8)), (math.cos(a) * 1.2, 0.3 + math.sin(a) * 1.2, rng.uniform(5.5, 7.4)), 0.04, bark, segs=4)
        N._lump(b, (math.cos(a) * 1.3, 0.3 + math.sin(a) * 1.3, rng.uniform(5.4, 7.0)), 0.5, 320 + k,
                b.m("needles", (0.22, 0.34, 0.24)), sub=2, rough=0.3, squash=(1, 1, 0.6))
    return 7.6, 1.8


def k_woodpile(b):
    """A woodpile against two stakes: split logs in rows, bark side out, a chopping block in front."""
    log = b.m("splitlog", LOG)
    cut = b.m("logend", CUT)
    for row in range(4):
        for k in range(7 - (row % 2)):
            x = -1.2 + k * 0.38 + (0.19 if row % 2 else 0)
            ob = b.cyl((x, 0, 0.15 + row * 0.27), 0.14, 0.9, log, segs=8, axis="Y")
            b.cyl((x, -0.46, 0.15 + row * 0.27), 0.13, 0.02, cut, segs=8, axis="Y")
    for x in (-1.45, 1.45):
        b.line((x, 0, 0), (x, 0, 1.3), 0.05, log, segs=6)
    b.cyl((0.3, -1.0, 0.25), 0.3, 0.5, log, segs=12)
    b.cyl((0.3, -1.0, 0.505), 0.29, 0.01, cut, segs=12)
    return 1.4, 1.6


def k_stump(b):
    """A big cut stump, rings showing, an axe bitten into it, chips round its foot."""
    log = b.m("bark", (0.38, 0.32, 0.26))
    b.cyl((0, 0, 0.35), 0.55, 0.7, log, segs=16)
    b.cyl((0, 0, 0.705), 0.52, 0.01, b.m("logend", CUT), segs=16)
    for k in range(5):
        a = k * 1.26
        b.line((math.cos(a) * 0.45, math.sin(a) * 0.45, 0.15), (math.cos(a) * 0.9, math.sin(a) * 0.9, 0.0), 0.1, log, segs=6)
    b.line((0.1, -0.1, 0.72), (0.5, -0.6, 1.1), 0.025, b.m("haft", (0.62, 0.48, 0.30)), segs=6)
    b.box((0.08, -0.08, 0.72), (0.18, 0.04, 0.12), b.m("axehead", (0.50, 0.52, 0.54)), rot=-0.8)
    rng = random.Random(331)
    for k in range(14):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.6, 1.3)
        b.box((math.cos(a) * d, math.sin(a) * d, 0.01), (0.08, 0.04, 0.02), b.m("chip", CUT), rot=rng.uniform(0, 3))
    return 1.2, 1.0


def k_shrooms(b):
    """A fairy ring of pale mushrooms in the moss, a few glowing faintly blue (they light at night)."""
    rng = random.Random(341)
    b.cyl((0, 0, 0.005), 1.3, 0.01, b.m("mossring", MOSS), segs=24)
    cap = b.m("shroomcap", (0.86, 0.82, 0.72))
    glow = b.m("shroomglow", (0.55, 0.85, 1.0))
    for k in range(16):
        a = k / 16 * 6.28 + rng.uniform(-0.1, 0.1)
        r = 1.0 + rng.uniform(-0.1, 0.1)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = rng.uniform(0.08, 0.2)
        b.cyl((x, y, h / 2), 0.02, h, b.m("stem", (0.84, 0.80, 0.70)), segs=6)
        ob = b.dome((x, y, h), rng.uniform(0.05, 0.1), 0.05, glow if k % 4 == 0 else cap, segs=10)
        if k % 4 == 0:
            b.glow.append(ob)
    return 0.4, 1.2


def k_logbench(b):
    """Three log benches round a stone fire ring: where the camp sits at night."""
    log = b.m("log", LOG)
    for k in range(3):
        a = k * 2.094 + 0.5
        x, y = math.cos(a) * 1.7, math.sin(a) * 1.7
        ob = b.cyl((x, y, 0.22), 0.22, 1.6, log, segs=10, axis="X")
        ob.rotation_euler = (0, math.pi / 2, a + math.pi / 2)
    for k in range(10):
        a = k * 0.628
        N._lump(b, (math.cos(a) * 0.6, math.sin(a) * 0.6, 0), 0.15, 350 + k, b.m("ringstone", (0.44, 0.42, 0.40)), sub=2,
                squash=(1, 1, 0.7))
    b.cyl((0, 0, 0.02), 0.45, 0.03, b.m("ash", (0.18, 0.17, 0.17)), segs=14)
    return 0.6, 2.2


def k_marker(b):
    """A trail marker post: a squared post with a carved arrow and a painted band, a little roof against the rain."""
    wood = b.m("postwood", PLANK)
    b.box((0, 0, 0.7), (0.16, 0.16, 1.4), wood)
    b.box((0, -0.085, 1.15), (0.14, 0.01, 0.1), b.m("band", (0.86, 0.60, 0.20)))
    b.box((0, -0.085, 0.9), (0.08, 0.01, 0.2), b.m("arrowcut", (0.30, 0.24, 0.18)))
    ob = b.box((0, 0, 1.45), (0.3, 0.3, 0.04), b.m("roof", (0.30, 0.26, 0.22)))
    return 1.5, 0.3


def k_leanto(b):
    """A lean-to: a ridge pole on two forked sticks, branches and a green tarp sloping to the ground behind, a
    bedroll inside and a pack against the pole."""
    log = b.m("log", LOG)
    for x in (-1.3, 1.3):
        b.line((x, -0.6, 0), (x, -0.6, 1.4), 0.05, log, segs=6)
    b.line((-1.5, -0.6, 1.4), (1.5, -0.6, 1.4), 0.06, log, segs=6)
    tarp = b.m("tarp", TARP)
    ob = b.box((0, 0.53, 0.75), (2.8, 2.6, 0.04), tarp)       # 30 deg: steeper reads edge-on from the camera
    ob.rotation_euler = (math.radians(-30), 0, 0)
    rng = random.Random(371)
    for k in range(8):
        x = -1.3 + k * 0.37
        b.line((x, -0.6, 1.42), (x + rng.uniform(-0.1, 0.1), 1.7, 0.05), 0.03, log, segs=4)
    b.box((0, 0.1, 0.06), (1.9, 0.7, 0.1), b.m("bedroll", (0.52, 0.28, 0.20)))
    b.box((1.1, -0.45, 0.3), (0.4, 0.25, 0.55), b.m("pack", (0.40, 0.42, 0.30)))
    return 1.6, 1.8


def k_bridge_ns(b):
    """A 12 m arched plank footbridge running north-south over the creek: its ends sit on the dry banks, the middle
    rides 1 m up over the water. Deck top z = 0.15 + 1.0 * (1 - (s / 6)^2) along the span s (the game walks on it)."""
    L, H = 6.0, 1.0
    arch = lambda x: H * (1.0 - (x / L) ** 2)
    log = b.m("log", LOG)
    n = 12
    for y in (-0.55, 0.55):
        for i in range(n):
            x0, x1 = -L + 2 * L * i / n, -L + 2 * L * (i + 1) / n
            b.line((x0, y, arch(x0)), (x1, y, arch(x1)), 0.13, log, segs=8)
    pl = b.m("plank", PLANK)
    pl2 = b.m("plank2", (0.44, 0.35, 0.25))
    rng = random.Random(7)
    k = 0
    x = -L + 0.15
    while x < L - 0.1:
        z = arch(x) + 0.12
        sl = math.atan(-2 * H * x / (L * L))
        ob = b.box((x, 0, z), (0.26, 1.4, 0.05), pl if k % 3 else pl2)
        ob.rotation_euler = (0, -sl, rng.uniform(-0.03, 0.03))
        x += 0.31
        k += 1
    for x in (-5.6, -2.8, 0.0, 2.8, 5.6):
        b.line((x, 0.72, arch(x)), (x, 0.72, arch(x) + 1.0), 0.05, log, segs=6)
    rope = b.m("rope", (0.62, 0.52, 0.34))
    xs = (-5.6, -2.8, 0.0, 2.8, 5.6)
    for a, c in zip(xs, xs[1:]):
        b.line((a, 0.72, arch(a) + 0.95), (c, 0.72, arch(c) + 0.95), 0.018, rope, segs=4)
    for x in (-L - 0.3, L + 0.3):
        N._lump(b, (x, 0, 0), 0.5, 300 + int(x), b.m("bankstone", (0.48, 0.47, 0.44)), sub=2, squash=(1, 1.5, 0.5))
    b.root.rotation_euler = (0, 0, math.pi / 2)
    return 2.2, 3.2


FOREST = {
    "for_bridge_ns": (k_bridge_ns, ["crossing", "walk"], 1.6, 13.0),
    "for_bridge": (k_bridge, ["crossing", "walk"], 6.8, 1.6),
    "for_stand": (k_stand, ["climb", "lookout"], 2.4, 2.4),
    "for_woodpile": (k_woodpile, ["cover", "fuel"], 3.0, 1.2),
    "for_stump": (k_stump, ["cover"], 1.6, 1.6),
    "for_shrooms": (k_shrooms, ["food", "light"], 2.4, 2.4),
    "for_logbench": (k_logbench, ["rest", "people"], 4.0, 4.0),
    "for_marker": (k_marker, ["trail"], 0.4, 0.4),
    "for_leanto": (k_leanto, ["rest", "shelter"], 3.2, 2.4),
}
T.KINDS.update(FOREST)


if __name__ == "__main__":
    T.main()
