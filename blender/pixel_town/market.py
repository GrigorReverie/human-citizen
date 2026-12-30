"""V3 world round 11e: Halden market variety. A shade awning stall, a food cart with a parasol, a water-barrel
rack, a laundry line between two posts, a string of market lanterns on poles (glow), a notice board, a tarped crate
stack, a cooking grill with stools.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python market.py -- <cells dir> mkt_awning,... --cells      (Grigor's PC)
    python3 blender/pixel_town/market.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
CLOTH_A = (0.78, 0.46, 0.26)    # rust orange
CLOTH_B = (0.30, 0.48, 0.55)    # faded teal
CLOTH_C = (0.82, 0.76, 0.60)    # sand canvas
LAMP = (1.00, 0.80, 0.45)


def _sag(b, a, c, r, m, sag=0.25, n=8):
    """a rope from a to c hanging in a shallow curve"""
    pts = []
    for k in range(n + 1):
        t = k / n
        pts.append((a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t, a[2] + (c[2] - a[2]) * t - sag * 4 * t * (1 - t)))
    for k in range(n):
        b.line(pts[k], pts[k + 1], r, m, segs=5)
    return pts


def k_awning(b):
    """A trader's shade stall: four poles, a sagging cloth roof sloping to the south, a plank counter with goods."""
    for x in (-1.4, 1.4):
        for y, h in ((-1.0, 2.3), (1.0, 2.7)):
            b.cyl((x, y, h / 2), 0.05, h, b.m("pole", POLE), segs=8)
    roof = b.box((0, 0, 2.5), (3.1, 2.3, 0.03), b.m("cloth", CLOTH_A))
    roof.rotation_euler = (math.radians(-10), 0, 0)
    b.box((0, -1.18, 2.22), (3.1, 0.03, 0.22), b.m("valance", CLOTH_C))
    b.box((0, -0.55, 0.95), (2.6, 0.6, 0.06), b.m("plank", TIMBER))
    for x in (-1.1, 1.1):
        b.box((x, -0.55, 0.46), (0.08, 0.5, 0.92), b.m("plank", TIMBER))
    rng = random.Random(2001)
    for k in range(7):
        col = (rng.uniform(0.5, 0.9), rng.uniform(0.4, 0.7), rng.uniform(0.2, 0.5))
        b.box((-1.0 + k * 0.33, -0.55 + rng.uniform(-0.1, 0.1), 1.04), (0.24, 0.24, 0.12 + rng.uniform(0, 0.12)), b.m("good%d" % k, col))
    b.box((0.6, 0.6, 0.35), (0.6, 0.5, 0.7), b.m("crate", (0.56, 0.44, 0.30)))
    return 2.7, 1.8


def k_foodcart(b):
    """A two-wheeled food cart with a steel hob, a stovepipe and a striped parasol."""
    b.box((0, 0, 0.75), (1.8, 0.9, 0.7), b.m("body", (0.62, 0.30, 0.22)))
    b.box((0, 0, 1.12), (1.9, 1.0, 0.05), b.m("top", (0.58, 0.58, 0.56)))
    for x in (-0.6, 0.0):
        b.cyl((x, 0.1, 1.18), 0.14, 0.06, b.m("pot", (0.30, 0.30, 0.30)), segs=12)
    b.cyl((0.7, 0.3, 1.5), 0.05, 0.8, b.m("pipe", (0.25, 0.24, 0.23)), segs=8)
    for y in (-0.48, 0.48):
        b.cyl((0.35, y, 0.36), 0.36, 0.06, b.m("wheel", (0.24, 0.22, 0.20)), segs=14, axis="Y")
    b.line((-0.9, 0, 0.6), (-1.6, 0, 0.45), 0.03, b.m("pole", POLE))
    b.cyl((-0.55, -0.3, 1.7), 0.025, 1.2, b.m("pole", POLE), segs=6)
    for k in range(8):
        a = k * math.pi / 4
        m = b.m("para%d" % (k % 2), CLOTH_C if k % 2 else CLOTH_B)
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.95, radius2=0.0, depth=0.32, location=(-0.55, -0.3, 2.3))
        ob = bpy.context.object
        ob.rotation_euler = (0, 0, a)
        ob.scale = (1.0, 0.42, 1.0)
        ob.data.materials.append(m)
        C.attach(ob, b.root)
    return 2.5, 1.2


def k_barrels(b):
    """A rack of five blue water drums on a timber skid, one tapped with a spigot, a wet patch below."""
    b.box((0, 0, 0.08), (2.6, 1.0, 0.16), b.m("skid", TIMBER))
    for k, x in enumerate((-1.0, -0.5, 0.0, 0.5, 1.0)):
        col = (0.22, 0.40, 0.62) if k != 3 else (0.30, 0.52, 0.40)
        b.cyl((x, 0, 0.6), 0.24, 0.88, b.m("drum%d" % (k == 3), col), segs=16)
        b.cyl((x, 0, 1.05), 0.245, 0.03, b.m("rim", (0.28, 0.30, 0.32)), segs=16)
    b.cyl((0.0, -0.3, 0.4), 0.03, 0.12, b.m("tap", (0.70, 0.60, 0.35)), segs=6, axis="Y")
    b.cyl((0.0, -0.75, 0.005), 0.45, 0.01, b.m("wet", (0.30, 0.28, 0.26)), segs=16)
    return 1.1, 1.4


def k_laundry(b):
    """A washing line between two T posts: shirts, a blanket and work trousers drying in the wind."""
    for x in (-2.4, 2.4):
        b.cyl((x, 0, 1.0), 0.05, 2.0, b.m("post", TIMBER), segs=8)
        b.box((x, 0, 1.95), (0.08, 0.7, 0.08), b.m("post", TIMBER))
    rope = b.m("rope", (0.80, 0.76, 0.66))
    for y in (-0.3, 0.3):
        _sag(b, (-2.4, y, 1.95), (2.4, y, 1.95), 0.01, rope, sag=0.2)
    rng = random.Random(2031)
    items = [(-1.7, -0.3, 0.5, 0.65, CLOTH_B), (-0.9, -0.3, 0.55, 0.75, (0.88, 0.86, 0.80)), (0.0, -0.3, 1.2, 0.9, CLOTH_A),
             (1.2, -0.3, 0.45, 0.95, (0.30, 0.32, 0.36)), (-1.2, 0.3, 1.4, 1.0, CLOTH_C), (0.8, 0.3, 0.6, 0.7, (0.60, 0.30, 0.32))]
    for k, (x, y, w, h, col) in enumerate(items):
        t = (x + 2.4) / 4.8
        top = 1.95 - 0.2 * 4 * t * (1 - t)
        ob = b.box((x, y, top - h / 2), (w, 0.02, h), b.m("wash%d" % k, col))
        ob.rotation_euler = (rng.uniform(-0.25, -0.1), 0, 0)
    return 2.0, 2.6


def k_lanterns(b):
    """A string of market lanterns between three poles over a walkway; the paper shades glow at night."""
    xs = (-4.0, 0.0, 4.0)
    for x in xs:
        b.cyl((x, 0, 1.6), 0.05, 3.2, b.m("pole", POLE), segs=8)
    wire = b.m("wire", (0.20, 0.20, 0.20))
    for a, c in ((xs[0], xs[1]), (xs[1], xs[2])):
        pts = _sag(b, (a, 0, 3.1), (c, 0, 3.1), 0.022, wire, sag=0.35)
        for p in pts[2:-1:2]:
            b.line(p, (p[0], p[1], p[2] - 0.18), 0.014, wire)
            ob = b.cyl((p[0], p[1], p[2] - 0.36), 0.12, 0.3, b.m("shade", LAMP), segs=12)
            b.glow.append(ob)
    return 3.2, 4.0


def k_notice(b):
    """A roofed notice board on two legs: job slips, a faded map, a wanted sheet."""
    for x in (-0.8, 0.8):
        b.box((x, 0, 1.05), (0.1, 0.1, 2.1), b.m("leg", TIMBER))
    b.box((0, 0, 1.45), (1.8, 0.06, 1.0), b.m("board", (0.46, 0.34, 0.24)))
    roof = b.box((0, -0.08, 2.15), (2.0, 0.45, 0.04), b.m("roof", (0.40, 0.38, 0.34)))
    roof.rotation_euler = (math.radians(-18), 0, 0)
    rng = random.Random(2051)
    for k in range(9):
        w, h = rng.uniform(0.15, 0.3), rng.uniform(0.2, 0.32)
        col = (0.90, 0.86, 0.74) if k % 3 else (0.86, 0.70, 0.50)
        b.box((rng.uniform(-0.7, 0.7), -0.04, rng.uniform(1.1, 1.8)), (w, 0.01, h), b.m("slip%d" % (k % 3 != 0), col))
    b.box((0.35, -0.045, 1.5), (0.5, 0.01, 0.4), b.m("map", (0.62, 0.70, 0.60)))
    return 2.2, 1.0


def k_tarpstack(b):
    """Crates stacked two high under a tied-down sand tarp, a pallet and loose strapping."""
    b.box((0, 0, 0.07), (2.4, 1.4, 0.14), b.m("pallet", TIMBER))
    for x in (-0.6, 0.6):
        b.box((x, 0, 0.55), (1.1, 1.2, 0.82), b.m("crate", (0.54, 0.42, 0.28)))
    b.box((-0.2, 0, 1.35), (1.4, 1.1, 0.78), b.m("crate", (0.54, 0.42, 0.28)))
    t = b.box((-0.15, 0, 1.4), (1.55, 1.25, 0.86), b.m("tarp", CLOTH_C))
    t.rotation_euler = (0, math.radians(3), 0)
    for x in (-0.6, 0.3):
        b.box((x, 0, 1.0), (0.05, 1.32, 2.0), b.m("strap", (0.86, 0.56, 0.18)))
    return 1.85, 1.4


def k_grill(b):
    """A street cooking pit: a cut-drum grill on legs, a kettle, three stools and a cool box."""
    b.cyl((0, 0, 0.75), 0.4, 0.5, b.m("drum", (0.30, 0.28, 0.27)), segs=16, axis="X")
    b.box((0, 0, 0.98), (0.85, 0.7, 0.02), b.m("grate", (0.20, 0.20, 0.20)))
    ob = b.box((0, 0, 0.99), (0.6, 0.45, 0.01), b.m("coal", (1.0, 0.45, 0.15)))
    b.glow.append(ob)
    for x in (-0.3, 0.3):
        for y in (-0.25, 0.25):
            b.line((x, y, 0.0), (x * 0.8, y * 0.8, 0.55), 0.02, b.m("leg", (0.22, 0.22, 0.22)))
    b.cyl((0.25, 0.15, 1.08), 0.09, 0.16, b.m("kettle", (0.62, 0.60, 0.56)), segs=10)
    for a in (0.6, 2.2, 3.8):
        x, y = math.cos(a) * 1.2, math.sin(a) * 1.2
        b.cyl((x, y, 0.22), 0.17, 0.44, b.m("stool", (0.44, 0.40, 0.36)), segs=10)
    b.box((1.0, -0.8, 0.22), (0.6, 0.4, 0.44), b.m("cool", (0.86, 0.84, 0.80)))
    return 1.2, 1.6


MARKET = {
    "mkt_awning": (k_awning, ["trade", "shade", "town"], 3.4, 2.6),
    "mkt_foodcart": (k_foodcart, ["food", "town"], 3.2, 2.2),
    "mkt_barrels": (k_barrels, ["water", "cover", "town"], 2.8, 1.8),
    "mkt_laundry": (k_laundry, ["life", "town"], 5.2, 1.6),
    "mkt_lanterns": (k_lanterns, ["light", "town"], 8.4, 1.2),
    "mkt_notice": (k_notice, ["jobs", "clue", "town"], 2.2, 1.0),
    "mkt_tarpstack": (k_tarpstack, ["cover", "salvage", "town"], 2.6, 1.6),
    "mkt_grill": (k_grill, ["food", "light", "town"], 3.0, 3.0),
}
T.KINDS.update(MARKET)


if __name__ == "__main__":
    T.main()
