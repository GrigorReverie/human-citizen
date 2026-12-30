"""V3 world round 11d: cave props for Lowhollow and every cave after it: a violet crystal cluster (glows), a cluster
of pale glow fungus (glows blue-green), a first-wave mine cart on a short run of rail, an old timber scaffold against
the wall, a stalagmite cluster, a big creature's skeleton, a dead first-wave lantern on a stand, a rockfall pile.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python caveprops.py -- <cells dir> cav_crystals,... --cells      (Grigor's PC)
    python3 blender/pixel_town/caveprops.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
ROCK = (0.44, 0.40, 0.38)
VIOLET = (0.62, 0.42, 0.95)
GLOWF = (0.50, 0.95, 0.80)
TIMBER = (0.46, 0.36, 0.26)
ALLOY = (0.46, 0.48, 0.47)
BONE = (0.84, 0.80, 0.70)


def _prism(b, base, d, l, r, m, glow=False):
    """a six-sided crystal from base along direction d (yaw, pitch), pointed tip"""
    yaw, pitch = d
    tip = (base[0] + math.cos(yaw) * math.cos(pitch) * l, base[1] + math.sin(yaw) * math.cos(pitch) * l, base[2] + math.sin(pitch) * l)
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r, radius2=0.0, depth=l, location=((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2, (base[2] + tip[2]) / 2))
    ob = bpy.context.object
    ob.rotation_euler = (0.0, math.pi / 2 - pitch, yaw)
    ob.data.materials.append(m)
    C.attach(ob, b.root)
    if glow:
        b.glow.append(ob)
    return ob


def k_crystals(b):
    """A violet crystal cluster 1.4 m tall growing out of a rock knuckle; the tips glow at night."""
    N._lump(b, (0, 0, 0.15), 0.6, 1001, b.m("rock", ROCK), sub=2, rough=0.2, squash=(1.2, 1.0, 0.5))
    rng = random.Random(1002)
    m = b.m("crystal", VIOLET)
    for k in range(9):
        _prism(b, (rng.uniform(-0.3, 0.3), rng.uniform(-0.2, 0.2), 0.2), (rng.uniform(0, 6.28), rng.uniform(0.9, 1.5)), rng.uniform(0.5, 1.3), rng.uniform(0.07, 0.15), m, glow=(k % 2 == 0))
    return 1.4, 0.8


def k_fungus(b):
    """A cluster of pale cave fungus on thin stems, caps glowing blue-green (they light the passage a little)."""
    rng = random.Random(1011)
    for k in range(14):
        x, y = rng.uniform(-0.6, 0.6), rng.uniform(-0.5, 0.5)
        h = rng.uniform(0.15, 0.6)
        b.cyl((x, y, h / 2), 0.02, h, b.m("stem", (0.80, 0.80, 0.74)), segs=6)
        cap = b.dome((x, y, h), rng.uniform(0.06, 0.16), 0.06, b.m("cap", GLOWF), segs=10)
        if k % 2 == 0:
            b.glow.append(cap)
    return 0.7, 0.7


def k_cart(b):
    """A first-wave mine cart on a 4 m run of rail, tipped half full of ore, a wheel off."""
    for y in (-0.4, 0.4):
        b.box((0, y, 0.06), (4.0, 0.06, 0.08), b.m("rail", (0.40, 0.36, 0.32)))
    for k in range(8):
        b.box((-1.75 + k * 0.5, 0, 0.03), (0.15, 1.1, 0.06), b.m("sleeper", TIMBER))
    ob = b.box((0.2, 0, 0.6), (1.3, 0.9, 0.7), b.m("cart", (0.40, 0.44, 0.40)))
    ob.rotation_euler = (math.radians(8), 0, 0)
    N._lump(b, (0.2, 0, 0.98), 0.45, 1021, b.m("ore", (0.36, 0.30, 0.36)), sub=2, rough=0.3, squash=(1.3, 0.9, 0.4))
    for x in (-0.3, 0.7):
        b.cyl((x, -0.42, 0.18), 0.17, 0.08, b.m("wheel", (0.28, 0.26, 0.24)), segs=12, axis="Y")
    b.cyl((0.9, 0.7, 0.17), 0.17, 0.08, b.m("wheel", (0.28, 0.26, 0.24)), segs=12, axis="Y").rotation_euler = (0.3, 0, 1.2)
    return 1.1, 2.0


def k_scaffold(b):
    """An old timber scaffold 3 m tall against a wall: two bays, planks, a ladder, a rope hanging."""
    t = b.m("timber", TIMBER)
    for x in (-1.2, 0.0, 1.2):
        for y in (-0.4, 0.4):
            b.line((x, y, 0), (x, y, 3.0), 0.06, t, segs=6)
    for z in (1.5, 3.0):
        b.box((0, 0, z), (2.6, 1.0, 0.06), b.m("plank", (0.56, 0.46, 0.34)))
    for x in (-1.2, 0.0):
        b.line((x, -0.4, 0.1), (x + 1.2, -0.4, 1.45), 0.03, t, segs=4)
    for k in range(6):
        b.box((1.5, -0.5, 0.25 + k * 0.5), (0.4, 0.04, 0.04), t)
    b.line((1.3, -0.5, 0.0), (1.3, -0.5, 3.0), 0.03, t, segs=4)
    b.line((1.7, -0.5, 0.0), (1.7, -0.5, 3.0), 0.03, t, segs=4)
    b.line((-0.8, -0.45, 3.0), (-0.85, -0.5, 0.8), 0.015, b.m("rope", (0.62, 0.52, 0.34)), segs=3)
    return 3.1, 1.2


def k_stalag(b):
    """A cluster of stalagmites, the tallest 2.2 m, wet-looking banded stone."""
    rng = random.Random(1031)
    for k in range(6):
        x, y = rng.uniform(-0.8, 0.8), rng.uniform(-0.6, 0.6)
        h = rng.uniform(0.5, 2.2)
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=rng.uniform(0.15, 0.32), radius2=0.03, depth=h, location=(x, y, h / 2))
        ob = bpy.context.object
        ob.data.materials.append(b.m("stal%d" % (k % 2), (0.62, 0.56, 0.48) if k % 2 else (0.54, 0.50, 0.44)))
        bpy.ops.object.shade_smooth()
        C.attach(ob, b.root)
    return 2.2, 1.0


def k_skeleton(b):
    """A big creature's skeleton (3 m long): a skull with a crest, a curve of spine and ribs, scattered leg bones."""
    bone = b.m("bone", BONE)
    N._lump(b, (1.6, 0, 0.3), 0.35, 1041, bone, sub=2, rough=0.15, squash=(1.4, 0.8, 0.7))
    b.line((1.75, 0, 0.55), (2.1, 0.0, 0.95), 0.05, bone, segs=4)
    b.box((1.95, 0.0, 0.18), (0.4, 0.04, 0.05), b.m("jaw", (0.78, 0.74, 0.64)))
    pts = [(1.2, 0, 0.35), (0.6, 0, 0.45), (0.0, 0, 0.42), (-0.6, 0, 0.35), (-1.2, 0, 0.22), (-1.7, 0.1, 0.1)]
    for a, c in zip(pts, pts[1:]):
        b.line(a, c, 0.06, bone, segs=6)
    for k in range(8):
        x = 0.9 - k * 0.25
        for s in (-1, 1):
            b.line((x, 0, 0.42), (x - 0.05, s * 0.45, 0.05), 0.025, bone, segs=4)
    rng = random.Random(1042)
    for k in range(4):
        a = rng.uniform(0, 6.28)
        b.line((rng.uniform(-1, 1), rng.uniform(-1, 1), 0.04), (rng.uniform(-1, 1), rng.uniform(-1.1, 1.1), 0.04), 0.04, bone, segs=4)
    return 1.0, 2.2


def k_lantern(b):
    """A first-wave lantern on a tripod stand, dead for centuries: cracked lens, the violet glyph on its base."""
    a = b.m("alloy", ALLOY)
    for k in range(3):
        ang = k / 3 * 6.28
        b.line((math.cos(ang) * 0.35, math.sin(ang) * 0.35, 0.0), (0, 0, 1.1), 0.025, a, segs=4)
    b.cyl((0, 0, 1.3), 0.16, 0.4, b.m("body", (0.36, 0.44, 0.42)), segs=12)
    b.cyl((0, 0, 1.3), 0.13, 0.42, b.m("lens", (0.30, 0.34, 0.36)), segs=12)
    b.cyl((0, 0, 1.52), 0.18, 0.04, a, segs=12)
    b.box((0, -0.17, 1.14), (0.12, 0.01, 0.06), b.m("glyph", VIOLET), glow=True)
    return 1.6, 0.5


def k_rockfall(b):
    """A rockfall: a slope of broken blocks and gravel spilled from the roof, one big slab on top."""
    rng = random.Random(1051)
    for k in range(10):
        N._lump(b, (rng.uniform(-1.2, 1.2), rng.uniform(-0.8, 0.8), 0.1), rng.uniform(0.25, 0.55), 1052 + k, b.m("rock%d" % (k % 2), ROCK if k % 2 else (0.52, 0.48, 0.44)), sub=1, rough=0.3)
    ob = b.box((0.2, 0.3, 0.75), (1.6, 0.9, 0.25), b.m("slab", (0.48, 0.44, 0.40)))
    ob.rotation_euler = (0.2, -0.3, 0.4)
    b.cyl((0, 0, 0.01), 1.7, 0.02, b.m("gravel", (0.50, 0.46, 0.42)), segs=20)
    return 1.1, 1.8


CAVEPROPS = {
    "cav_crystals": (k_crystals, ["light", "loot", "cave"], 1.6, 1.4),
    "cav_fungus": (k_fungus, ["light", "food", "cave"], 1.4, 1.2),
    "cav_cart": (k_cart, ["cover", "salvage", "cave", "ruin"], 4.2, 1.6),
    "cav_scaffold": (k_scaffold, ["climb", "cave", "ruin"], 3.8, 1.4),
    "cav_stalag": (k_stalag, ["cover", "cave"], 2.0, 1.6),
    "cav_skeleton": (k_skeleton, ["clue", "cave"], 4.2, 2.4),
    "cav_lantern": (k_lantern, ["clue", "ruin", "cave"], 1.0, 1.0),
    "cav_rockfall": (k_rockfall, ["cover", "cave"], 3.4, 2.6),
}
T.KINDS.update(CAVEPROPS)


if __name__ == "__main__":
    T.main()
