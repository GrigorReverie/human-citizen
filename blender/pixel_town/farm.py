"""V3 world round 11f: Halden's dry farm on the outskirts. Bean rows under shade cloth, a raised hydro tub of greens,
a wind pump over a well, a small seed silo, a compost bin, a fodder bale stack, a sensor pole that scares birds,
a drip-line tank.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python farm.py -- <cells dir> farm_rows,... --cells      (Grigor's PC)
    python3 blender/pixel_town/farm.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402

C = T.C
POLE = (0.42, 0.40, 0.36)
TIMBER = (0.50, 0.38, 0.27)
SOIL = (0.42, 0.30, 0.22)
LEAF = (0.36, 0.52, 0.26)
LEAF2 = (0.48, 0.60, 0.30)
SHADE = (0.30, 0.40, 0.36)


def _plants(b, x0, x1, y, rng, m, n=10, h=(0.25, 0.45), z=0.12):
    for k in range(n):
        x = x0 + (x1 - x0) * (k + rng.uniform(0.2, 0.8)) / n
        r = rng.uniform(0.12, 0.2)
        b.dome((x, y + rng.uniform(-0.05, 0.05), z), r, rng.uniform(*h), m, segs=10)


def k_rows(b):
    """Four bean rows on hilled soil under a sagging green shade cloth on posts; a drip line along each row."""
    rng = random.Random(3001)
    b.box((0, 0, 0.02), (6.4, 4.4, 0.04), b.m("soil", SOIL))
    for k, y in enumerate((-1.5, -0.5, 0.5, 1.5)):
        b.box((0, y, 0.08), (6.0, 0.5, 0.12), b.m("hill", (0.46, 0.33, 0.24)))
        _plants(b, -2.9, 2.9, y, rng, b.m("leaf%d" % (k % 2), LEAF if k % 2 else LEAF2), n=12)
        b.box((0, y - 0.18, 0.16), (6.0, 0.02, 0.02), b.m("drip", (0.12, 0.12, 0.12)))
    for x in (-3.1, 0.0, 3.1):
        for y in (-2.1, 2.1):
            b.cyl((x, y, 1.0), 0.04, 2.0, b.m("pole", POLE), segs=6)
    cloth = b.box((0, 0, 2.0), (6.3, 4.3, 0.02), b.m("shade", SHADE))
    cloth.rotation_euler = (math.radians(4), 0, 0)
    return 2.1, 3.2


def k_hydro(b):
    """A raised hydroponic tub of salad greens with a little solar pump and a hose."""
    for x in (-1.0, 1.0):
        for y in (-0.35, 0.35):
            b.box((x, y, 0.35), (0.08, 0.08, 0.7), b.m("leg", (0.50, 0.50, 0.48)))
    b.box((0, 0, 0.8), (2.4, 0.9, 0.3), b.m("tub", (0.82, 0.82, 0.78)))
    rng = random.Random(3011)
    for y in (-0.2, 0.2):
        _plants(b, -1.1, 1.1, y, rng, b.m("greens", (0.42, 0.66, 0.30)), n=8, h=(0.12, 0.2), z=0.94)
    b.box((1.5, 0.0, 0.3), (0.4, 0.4, 0.6), b.m("pump", (0.30, 0.34, 0.38)))
    p = b.box((1.5, 0.0, 0.9), (0.5, 0.4, 0.02), b.m("panel", (0.14, 0.20, 0.36)))
    p.rotation_euler = (math.radians(-30), 0, 0)
    b.line((1.4, 0.0, 0.5), (1.0, 0.0, 0.9), 0.02, b.m("hose", (0.15, 0.15, 0.15)))
    return 1.0, 1.4


def k_windpump(b):
    """A lattice wind pump 7 m tall over a stone well head, multi-bladed wheel and tail vane, a trough below."""
    h = 6.6
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.line((sx * 0.9, sy * 0.9, 0), (sx * 0.15, sy * 0.15, h), 0.04, b.m("steel", (0.50, 0.50, 0.48)))
    for z in (1.6, 3.2, 4.8):
        f = 1 - z / h
        r = 0.15 + 0.75 * f
        for (ax, ay, bx, by) in ((-r, -r, r, -r), (r, -r, r, r), (r, r, -r, r), (-r, r, -r, -r)):
            b.line((ax, ay, z), (bx, by, z), 0.025, b.m("steel", (0.50, 0.50, 0.48)))
    b.box((0, 0, h + 0.15), (0.4, 0.4, 0.3), b.m("head", (0.40, 0.40, 0.38)))
    for k in range(14):
        a = k * 2 * math.pi / 14
        ob = b.box((0, -0.35, h + 0.15 + math.sin(a) * 0.8), (0.16, 0.02, 1.2), b.m("blade", (0.78, 0.76, 0.70)))
        ob.location = (math.cos(a) * 0.75, -0.35, h + 0.15 + math.sin(a) * 0.75)
        ob.rotation_euler = (0, -a + math.pi / 2, 0)
    b.box((0, 1.1, h + 0.2), (0.04, 1.6, 0.04), b.m("steel", (0.50, 0.50, 0.48)))
    b.box((0, 1.9, h + 0.25), (0.02, 0.6, 0.5), b.m("vane", (0.70, 0.30, 0.22)))
    b.cyl((0, 0, 0.3), 0.7, 0.6, b.m("well", (0.62, 0.56, 0.48)), segs=16)
    b.box((1.8, -0.6, 0.25), (1.6, 0.6, 0.5), b.m("trough", (0.46, 0.46, 0.44)))
    b.box((1.8, -0.6, 0.46), (1.5, 0.5, 0.02), b.m("water", (0.30, 0.48, 0.56)))
    return h + 1.0, 2.2


def k_silo(b):
    """A small corrugated seed silo on a concrete pad with a side ladder and a hopper chute."""
    b.cyl((0, 0, 0.1), 1.5, 0.2, b.m("pad", (0.62, 0.60, 0.56)), segs=20)
    b.cyl((0, 0, 2.2), 1.2, 4.0, b.m("silo", (0.72, 0.72, 0.70)), segs=24)
    for z in (0.9, 1.8, 2.7, 3.6):
        b.cyl((0, 0, z), 1.22, 0.05, b.m("band", (0.56, 0.56, 0.54)), segs=24)
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=1.25, radius2=0.25, depth=0.8, location=(0, 0, 4.6))
    ob = bpy.context.object
    ob.data.materials.append(b.m("silo", (0.72, 0.72, 0.70)))
    C.attach(ob, b.root)
    for y in (-0.2, 0.2):
        b.box((1.26, y, 2.4), (0.04, 0.04, 4.6), b.m("ladder", (0.40, 0.40, 0.40)))
    for k in range(14):
        b.box((1.26, 0, 0.4 + k * 0.3), (0.04, 0.44, 0.03), b.m("ladder", (0.40, 0.40, 0.40)))
    b.line((-0.8, -0.8, 0.9), (-1.6, -1.4, 0.5), 0.15, b.m("chute", (0.60, 0.58, 0.54)))
    return 5.0, 1.5


def k_compost(b):
    """Three slatted timber compost bays, two heaped, a fork leaning on the wall."""
    for x in (-1.6, -0.5, 0.6, 1.7):
        b.box((x, 0, 0.45), (0.08, 1.1, 0.9), b.m("slat", TIMBER))
    b.box((0.05, 0.55, 0.45), (3.4, 0.08, 0.9), b.m("slat", TIMBER))
    rng = random.Random(3051)
    for k, x in enumerate((-1.05, 0.05)):
        b.dome((x, 0, 0.0), 0.5, 0.7 + rng.uniform(0, 0.15), b.m("heap", (0.34, 0.26, 0.18)), segs=14)
    b.line((1.2, -0.3, 0.0), (1.55, 0.2, 1.4), 0.025, b.m("handle", (0.56, 0.46, 0.32)))
    return 0.95, 1.8


def k_bales(b):
    """A stack of fodder bales, five on the bottom, three on top, under a tied tarp corner."""
    m = b.m("bale", (0.80, 0.68, 0.40))
    for k in range(5):
        b.box((-1.8 + k * 0.9, 0, 0.25), (0.86, 0.5, 0.48), m)
    for k in range(3):
        b.box((-0.9 + k * 0.9, 0.05, 0.74), (0.86, 0.5, 0.48), m)
    for k in range(5):
        for dx in (-0.22, 0.22):
            b.box((-1.8 + k * 0.9 + dx, -0.01, 0.25), (0.03, 0.52, 0.5), b.m("twine", (0.62, 0.48, 0.24)))
    t = b.box((0.9, 0.05, 1.0), (1.0, 0.6, 0.03), b.m("tarp", (0.30, 0.40, 0.55)))
    t.rotation_euler = (0, math.radians(-14), 0)
    return 1.05, 2.3


def k_scare(b):
    """A bird-scarer pole: a tall mast with spinning reflective cups, a little solar box and streamers."""
    b.cyl((0, 0, 1.8), 0.04, 3.6, b.m("pole", POLE), segs=8)
    for k in range(3):
        a = k * 2 * math.pi / 3
        b.line((0, 0, 3.5), (math.cos(a) * 0.45, math.sin(a) * 0.45, 3.5), 0.015, b.m("arm", (0.6, 0.6, 0.6)))
        b.dome((math.cos(a) * 0.45, math.sin(a) * 0.45, 3.45), 0.1, 0.1, b.m("cup", (0.86, 0.88, 0.90)), segs=10)
    b.box((0, -0.1, 1.4), (0.25, 0.12, 0.3), b.m("box", (0.30, 0.32, 0.34)))
    for k, col in enumerate(((0.86, 0.30, 0.22), (0.90, 0.80, 0.30))):
        ob = b.box((0.2 + k * 0.1, -0.05, 2.7), (0.04, 0.01, 0.8), b.m("str%d" % k, col))
        ob.rotation_euler = (0, math.radians(20 + k * 15), 0)
    return 3.7, 0.6


def k_tank(b):
    """A ribbed poly water tank on a stand with a float gauge and a drip manifold of valves."""
    b.box((0, 0, 0.3), (1.8, 1.8, 0.6), b.m("stand", (0.50, 0.40, 0.30)))
    b.cyl((0, 0, 1.6), 0.85, 2.0, b.m("poly", (0.30, 0.36, 0.30)), segs=20)
    for z in (1.0, 1.6, 2.2):
        b.cyl((0, 0, z), 0.87, 0.06, b.m("rib", (0.26, 0.32, 0.26)), segs=20)
    b.box((0, -0.88, 1.6), (0.06, 0.04, 1.6), b.m("gauge", (0.85, 0.80, 0.60)))
    b.box((0.6, -1.1, 0.25), (1.2, 0.08, 0.08), b.m("pipe", (0.15, 0.15, 0.15)))
    for k in range(4):
        b.cyl((0.15 + k * 0.3, -1.1, 0.33), 0.04, 0.08, b.m("valve", (0.80, 0.25, 0.20)), segs=8)
    return 2.7, 1.2


FARM = {
    "farm_rows": (k_rows, ["food", "town"], 6.6, 4.6),
    "farm_hydro": (k_hydro, ["food", "town"], 2.8, 1.0),
    "farm_windpump": (k_windpump, ["water", "town"], 4.2, 4.2),
    "farm_silo": (k_silo, ["storage", "climb", "town"], 3.2, 3.2),
    "farm_compost": (k_compost, ["town"], 3.6, 1.2),
    "farm_bales": (k_bales, ["food", "cover", "town"], 4.6, 1.0),
    "farm_scare": (k_scare, ["town"], 1.0, 1.0),
    "farm_tank": (k_tank, ["water", "town"], 2.0, 2.4),
}
T.KINDS.update(FARM)


if __name__ == "__main__":
    T.main()
