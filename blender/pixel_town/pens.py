"""V3 world round 12c: a herder's corner for Halden's farm. A post-and-rail corral section, a stock trough fed by a
pipe, a salt lick block on a post, a hay feed rack, a shade tarp on four poles, a hide drying frame, a swing gate,
a stack of fence rails and post-hole tools.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python pens.py -- <cells dir> pen_rails,... --cells      (Grigor's PC)
    python3 blender/pixel_town/pens.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
POST = (0.48, 0.38, 0.28)
RAIL = (0.60, 0.50, 0.38)
METAL = (0.50, 0.50, 0.48)
HAY = (0.80, 0.70, 0.42)
TARP = (0.56, 0.42, 0.30)
HIDE = (0.62, 0.46, 0.32)
SALT = (0.88, 0.82, 0.78)
WATER = (0.26, 0.36, 0.40)


def _post(b, x, y, h=1.3, r=0.07):
    b.cyl((x, y, h / 2), r, h, b.m("post", POST), segs=8)


def k_rails(b):
    """A corral side 8 m long, east-west: five posts, three split rails between each pair, a corner post braced."""
    for k in range(5):
        _post(b, -4.0 + k * 2.0, 0.0)
    m = b.m("rail", RAIL)
    rng = random.Random(601)
    for k in range(4):
        x0 = -4.0 + k * 2.0
        for z in (0.45, 0.8, 1.15):
            b.line((x0, 0.0, z + rng.uniform(-0.03, 0.03)), (x0 + 2.0, 0.0, z + rng.uniform(-0.03, 0.03)), 0.045, m, segs=6)
    b.line((-4.0, 0.0, 1.1), (-3.0, 0.0, 0.0), 0.05, m, segs=6)
    return 1.3, 4.1


def k_trough(b):
    """A stock trough 2.4 m long made from a halved tank, water in it, a feed pipe on a stand dripping into it,
    hoof-churned mud round it."""
    t = b.m("trough", METAL)
    b.box((0, 0, 0.15), (2.4, 0.7, 0.3), t)
    for y in (-0.33, 0.33):
        b.box((0, y, 0.4), (2.4, 0.05, 0.6), t)
    for x in (-1.18, 1.18):
        b.box((x, 0, 0.4), (0.05, 0.7, 0.6), t)
    b.box((0, 0, 0.5), (2.3, 0.6, 0.02), b.m("water", WATER))
    for x in (-1.0, 1.0):
        b.box((x, 0, 0.12), (0.1, 0.8, 0.24), b.m("leg", (0.34, 0.34, 0.32)))
    p = b.m("pipe", (0.40, 0.40, 0.40))
    b.line((1.4, 0.6, 0.0), (1.4, 0.6, 1.0), 0.04, p)
    b.line((1.4, 0.6, 1.0), (1.0, 0.1, 0.9), 0.035, p)
    return 1.0, 1.6


def k_lick(b):
    """A salt lick: a pale block worn into a saddle shape on a short post, licked shiny, crumbs below."""
    _post(b, 0, 0, 0.8, 0.09)
    blk = b.box((0, 0, 0.92), (0.32, 0.32, 0.24), b.m("salt", SALT))
    blk.rotation_euler = (0, 0, 0.3)
    b.box((0, 0, 1.02), (0.34, 0.12, 0.08), b.m("worn", (0.80, 0.74, 0.70)), rot=0.3)
    rng = random.Random(611)
    for k in range(8):
        b.box((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0.02), (0.05, 0.05, 0.04), b.m("salt", SALT), rot=rng.uniform(0, 3))
    return 1.1, 0.5


def k_feedrack(b):
    """A hay feed rack: a V-shaped slatted crib 2.2 m long on legs, stuffed with hay, wisps fallen below."""
    m = b.m("rail", RAIL)
    for x in (-1.1, 1.1):
        b.line((x, -0.5, 1.4), (x, 0.0, 0.5), 0.05, m)
        b.line((x, 0.5, 1.4), (x, 0.0, 0.5), 0.05, m)
        b.line((x, 0.0, 0.0), (x, 0.0, 0.5), 0.05, m)
    for k in range(9):
        x = -1.0 + k * 0.25
        b.line((x, -0.48, 1.38), (x, -0.02, 0.55), 0.02, m, segs=4)
        b.line((x, 0.48, 1.38), (x, 0.02, 0.55), 0.02, m, segs=4)
    h = b.box((0, 0, 1.15), (2.1, 0.8, 0.5), b.m("hay", HAY))
    b.dome((0, 0, 1.35), 0.5, 0.25, b.m("hay", HAY), segs=12).scale = (1.05, 0.4, 0.25)
    rng = random.Random(621)
    for k in range(10):
        b.box((rng.uniform(-1.3, 1.3), rng.uniform(-0.8, -0.3), 0.01), (0.25, 0.04, 0.02), b.m("hay", HAY), rot=rng.uniform(0, 3))
    return 1.5, 1.3


def k_shade(b):
    """A shade tarp 4 m square on four poles, sagging, tied out with guy lines, its shadow the point of it."""
    for sx in (-1.9, 1.9):
        for sy in (-1.9, 1.9):
            _post(b, sx, sy, 2.2 if sy > 0 else 1.9, 0.05)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=8, y_subdivisions=8, size=4.0, location=(0, 0, 0))
    ob = bpy.context.object
    for v in ob.data.vertices:
        x, y = v.co.x, v.co.y
        sag = (1.0 - (x / 2.0) ** 2) * (1.0 - (y / 2.0) ** 2) * 0.25
        v.co.z = 2.05 + y * 0.075 - sag
    ob.data.materials.append(b.m("tarp", TARP))
    C.attach(ob, b.root)
    g = b.m("guy", (0.70, 0.64, 0.52))
    for sx, sy in ((-1.9, -1.9), (1.9, -1.9)):
        b.line((sx, sy, 1.9), (sx * 1.4, sy * 1.4, 0.0), 0.01, g, segs=4)
    return 2.3, 2.6


def k_hiderack(b):
    """A hide drying frame: two A-frame poles with a cross bar, a stretched hide lashed in it, scraps below."""
    m = b.m("post", POST)
    for x in (-1.0, 1.0):
        b.line((x, -0.4, 0.0), (x, 0.0, 1.8), 0.04, m)
        b.line((x, 0.4, 0.0), (x, 0.0, 1.8), 0.04, m)
    b.line((-1.1, 0.0, 1.75), (1.1, 0.0, 1.75), 0.04, m)
    b.line((-1.0, 0.0, 0.35), (1.0, 0.0, 0.35), 0.035, m)
    hide = b.box((0, -0.02, 1.05), (1.6, 0.03, 1.2), b.m("hide", HIDE))
    lash = b.m("lash", (0.80, 0.72, 0.56))
    for k in range(6):
        x = -0.8 + k * 0.32
        b.line((x, -0.02, 1.65), (x, -0.02, 1.75), 0.008, lash, segs=4)
    b.box((0.3, -0.6, 0.02), (0.4, 0.3, 0.02), b.m("hide", HIDE), rot=0.4)
    return 1.85, 1.1


def k_gate(b):
    """A swing gate 3 m wide between two heavy posts, a diagonal brace, a chain latch, hung slightly open."""
    for x in (-1.6, 1.6):
        _post(b, x, 0.0, 1.6, 0.1)
    m = b.m("rail", RAIL)
    g = b.box((-0.05, -0.25, 0.8), (3.0, 0.06, 0.08), m)
    for z in (0.35, 0.8, 1.25):
        o = b.box((-0.05, -0.25, z), (3.0, 0.07, 0.1), m)
        o.rotation_euler = (0, 0, math.radians(-10))
    for x in (-1.45, 1.35):
        o = b.box((x, -0.25 - (x + 1.5) * 0.17, 0.8), (0.1, 0.07, 1.0), m)
        o.rotation_euler = (0, 0, math.radians(-10))
    o = b.box((0.0, -0.25, 0.8), (3.0, 0.05, 0.07), m)
    o.rotation_euler = (0, math.radians(-17), math.radians(-10))
    b.line((1.6, 0.0, 1.0), (1.45, -0.5, 0.95), 0.015, b.m("chain", METAL), segs=4)
    return 1.6, 1.8


def k_railstack(b):
    """A stack of split fence rails on two bearers, a post-hole digger and a mallet leaning on it, a coil of wire."""
    m = b.m("rail", RAIL)
    for x in (-1.2, 1.2):
        b.box((x, 0, 0.06), (0.14, 0.9, 0.12), b.m("post", POST))
    rng = random.Random(641)
    for row in range(3):
        for k in range(4 - row):
            y = -0.3 + k * 0.2 + row * 0.1
            b.line((-1.6, y, 0.17 + row * 0.1), (1.6, y + rng.uniform(-0.05, 0.05), 0.17 + row * 0.1), 0.05, m, segs=6)
    t = b.m("tool", METAL)
    b.line((1.75, -0.4, 0.0), (1.9, 0.1, 1.2), 0.025, b.m("post", POST))
    b.box((1.72, -0.45, 0.12), (0.12, 0.04, 0.25), t)
    b.cyl((-1.9, -0.5, 0.06), 0.28, 0.12, b.m("wire", (0.42, 0.40, 0.38)), segs=14)
    return 0.6, 1.8


PENS = {
    "pen_rails": (k_rails, ["farm", "cover"], 8.4, 0.6),
    "pen_trough": (k_trough, ["farm", "water"], 3.8, 3.8),
    "pen_lick": (k_lick, ["farm", "wild"], 1.0, 1.0),
    "pen_feedrack": (k_feedrack, ["farm", "food"], 2.8, 2.0),
    "pen_shade": (k_shade, ["farm", "camp"], 4.6, 4.6),
    "pen_hiderack": (k_hiderack, ["farm", "craft"], 2.4, 1.4),
    "pen_gate": (k_gate, ["farm"], 3.6, 1.4),
    "pen_railstack": (k_railstack, ["farm", "salvage"], 4.0, 1.4),
}
T.KINDS.update(PENS)


if __name__ == "__main__":
    T.main()
