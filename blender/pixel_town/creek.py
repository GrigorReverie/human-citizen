"""V3 world round 10c: creek and seep-pool kit. Where water is, people work: a plank jetty on posts, stepping stones,
an upturned skiff on trestles, a wicker fish trap, a water intake pipe with a pump head, depth posts, a fish drying
rack, a washed-up driftwood tangle.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python creek.py -- <cells dir> crk_jetty,... --cells      (Grigor's PC)
    python3 blender/pixel_town/creek.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
PLANK = (0.50, 0.40, 0.29)
WET = (0.34, 0.28, 0.21)
POST = (0.38, 0.30, 0.22)
WICKER = (0.62, 0.50, 0.30)
STONE = (0.52, 0.50, 0.46)
DRIFT = (0.66, 0.62, 0.55)


def k_jetty(b):
    """A plank jetty 7 m out over the water on posts, a mooring cleat and a coil of rope at the end; runs north."""
    pl = [b.m("plank", PLANK), b.m("plank2", (0.45, 0.36, 0.26))]
    rng = random.Random(601)
    for k in range(22):
        y = -3.4 + k * 0.32
        b.box((0, y, 0.55), (1.6, 0.28, 0.05), pl[k % 2], rot=rng.uniform(-0.02, 0.02))
    for y in (-3.3, -1.0, 1.3, 3.5):
        for x in (-0.72, 0.72):
            b.cyl((x, y, 0.15), 0.08, 1.0, b.m("post", POST), segs=8)
            b.cyl((x, y, -0.15), 0.085, 0.4, b.m("wet", WET), segs=8)
    for x in (-0.72, 0.72):
        b.box((x, 0.1, 0.47), (0.1, 7.0, 0.12), b.m("beam", POST))
    b.box((0.55, 3.4, 0.62), (0.08, 0.3, 0.08), b.m("cleat", (0.30, 0.30, 0.31)))
    b.cyl((0.3, 3.1, 0.62), 0.18, 0.08, b.m("rope", (0.62, 0.52, 0.34)), segs=12)
    return 0.7, 3.6


def k_stones(b):
    """Stepping stones across a shallow run: six flat-topped stones, wet dark below the water line."""
    rng = random.Random(611)
    for k in range(6):
        y = -3.0 + k * 1.2
        x = rng.uniform(-0.3, 0.3)
        N._lump(b, (x, y, 0.05), 0.42, 612 + k, b.m("stone", STONE), sub=2, rough=0.12, squash=(1.1, 1.0, 0.45))
    return 0.25, 3.2


def k_skiff(b):
    """A small skiff upturned on two trestles to dry, oars leaning on it."""
    hull = b.m("skiff", (0.36, 0.44, 0.42))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0, location=(0, 0, 0.9))
    ob = bpy.context.object
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.05], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    ob.scale = (1.8, 0.62, 0.42)
    ob.data.materials.append(hull)
    bpy.ops.object.shade_smooth()
    C.attach(ob, b.root)
    b.box((0, 0, 0.9), (3.5, 0.06, 0.06), b.m("keel", POST))
    for x in (-1.0, 1.0):
        for y in (-0.4, 0.4):
            b.line((x, y, 0.0), (x, y * 0.3, 0.86), 0.04, b.m("trestle", POST), segs=4)
        b.box((x, 0, 0.86), (0.1, 0.9, 0.08), b.m("trestle", POST))
    for k in range(2):
        b.line((1.9 + k * 0.2, -0.8, 0.0), (1.4 + k * 0.2, -0.4, 1.2), 0.03, b.m("oar", PLANK), segs=4)
    return 1.4, 1.8


def k_trap(b):
    """A wicker fish trap on the bank, a cone basket on its side with a stake and a line."""
    w = b.m("wicker", WICKER)
    ob = b.cyl((0, 0, 0.3), 0.3, 1.1, w, segs=12, axis="X")
    b.cyl((-0.6, 0, 0.3), 0.18, 0.14, w, segs=10, axis="X")
    for k in range(6):
        a = k / 6 * 6.28
        b.line((-0.55, math.cos(a) * 0.3, 0.3 + math.sin(a) * 0.3), (0.55, math.cos(a) * 0.32, 0.3 + math.sin(a) * 0.32), 0.02, b.m("rib", POST), segs=3)
    b.line((0.9, 0.4, 0.0), (0.9, 0.4, 0.8), 0.03, b.m("stake", POST), segs=4)
    b.line((0.9, 0.4, 0.7), (0.5, 0.0, 0.4), 0.008, b.m("line", (0.80, 0.76, 0.66)), segs=3)
    return 0.8, 0.9


def k_intake(b):
    """A water intake: a hand pump head on a plinth and the pipe running down the bank into the water."""
    steel = b.m("steel", (0.44, 0.46, 0.46))
    b.box((0, 0, 0.2), (0.7, 0.7, 0.4), b.m("plinth", (0.56, 0.54, 0.50)))
    b.cyl((0, 0, 0.85), 0.12, 0.9, b.m("pump", (0.30, 0.42, 0.52)), segs=12)
    b.line((0.05, 0, 1.25), (0.55, 0.0, 1.45), 0.03, steel, segs=4)
    b.line((0.0, 0.12, 0.3), (0.0, 2.8, -0.2), 0.07, steel, segs=8)
    b.cyl((0.0, 2.9, -0.15), 0.14, 0.3, b.m("strainer", (0.30, 0.30, 0.30)), segs=10, axis="Y")
    b.box((0.0, -0.4, 0.42), (0.3, 0.05, 0.2), b.m("bucket", (0.62, 0.38, 0.20)))
    return 1.45, 1.4


def k_posts(b):
    """Depth posts: three poles stepping out into the water with painted bands (someone measures the floods)."""
    for k in range(3):
        y = -1.0 + k * 1.4
        h = 1.4 + k * 0.4
        b.cyl((0, y, h / 2 - 0.2), 0.06, h, b.m("pole", POST), segs=8)
        for j in range(int(h / 0.5)):
            b.cyl((0, y, 0.1 + j * 0.5), 0.065, 0.08, b.m("band%d" % (j % 2), (0.80, 0.20, 0.14) if j % 2 else (0.86, 0.84, 0.78)), segs=8)
    return 2.2, 1.6


def k_rack(b):
    """A drying rack: two A-frames and a pole, fish and a net hung to dry."""
    pole = b.m("pole", POST)
    for x in (-1.2, 1.2):
        b.line((x, -0.5, 0.0), (x, 0.0, 1.6), 0.04, pole, segs=4)
        b.line((x, 0.5, 0.0), (x, 0.0, 1.6), 0.04, pole, segs=4)
    b.line((-1.3, 0.0, 1.58), (1.3, 0.0, 1.58), 0.035, pole, segs=4)
    fish = b.m("fish", (0.70, 0.66, 0.56))
    for k in range(6):
        x = -0.9 + k * 0.32
        b.box((x, 0.0, 1.32), (0.07, 0.03, 0.42), fish)
    b.box((0.0, 0.08, 1.0), (0.9, 0.02, 1.1), b.m("net", (0.42, 0.40, 0.34)))
    return 1.7, 1.3


def k_drift(b):
    """A driftwood tangle washed up at a bend: bleached branches and a root ball."""
    rng = random.Random(631)
    dm = b.m("drift", DRIFT)
    for k in range(5):
        a = rng.uniform(0, 3.1)
        l = rng.uniform(1.5, 3.2)
        b.line((-math.cos(a) * l / 2, -math.sin(a) * l / 2, 0.1 + k * 0.08), (math.cos(a) * l / 2, math.sin(a) * l / 2, 0.15 + k * 0.08),
               rng.uniform(0.05, 0.12), dm, segs=6)
    for k in range(6):
        a = k / 6 * 6.28
        b.line((1.2, 0.2, 0.3), (1.2 + math.cos(a) * 0.6, 0.2 + math.sin(a) * 0.6, 0.3 + rng.uniform(-0.2, 0.4)), 0.04, dm, segs=4)
    return 0.8, 1.8


CREEK = {
    "crk_jetty": (k_jetty, ["walk", "water"], 1.8, 7.2),
    "crk_stones": (k_stones, ["walk", "water"], 1.4, 7.0),
    "crk_skiff": (k_skiff, ["cover", "water"], 3.8, 2.0),
    "crk_trap": (k_trap, ["food", "water"], 1.6, 1.2),
    "crk_intake": (k_intake, ["water", "use"], 1.4, 3.4),
    "crk_posts": (k_posts, ["water", "clue"], 0.6, 3.4),
    "crk_rack": (k_rack, ["food"], 2.8, 1.4),
    "crk_drift": (k_drift, ["cover", "fuel"], 3.4, 2.4),
}
T.KINDS.update(CREEK)


if __name__ == "__main__":
    T.main()
