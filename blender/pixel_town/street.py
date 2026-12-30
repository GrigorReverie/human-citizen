"""V3 world round 11j: Halden street furniture. A slatted bench, a planter of hardy succulents, a public water tap
with a basin, a comms booth (screen glows), a waste bin pair, a rack of bikes under a shade, a sun-faded info kiosk
(glow), a stack of tyres used as a seat.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python street.py -- <cells dir> st_bench,... --cells      (Grigor's PC)
    python3 blender/pixel_town/street.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
STEEL = (0.46, 0.47, 0.46)
DARK = (0.22, 0.23, 0.24)
TIMBER = (0.52, 0.40, 0.28)
CONC = (0.66, 0.64, 0.60)
TEAL = (0.26, 0.46, 0.48)


def k_bench(b):
    """A 2 m bench: steel frame, four timber slats on the seat, two on the back."""
    for x in (-0.85, 0.85):
        b.box((x, 0, 0.22), (0.06, 0.45, 0.44), b.m("frame", DARK))
        b.box((x, 0.2, 0.62), (0.06, 0.05, 0.5), b.m("frame", DARK))
    for k in range(4):
        b.box((0, -0.17 + k * 0.11, 0.46), (2.0, 0.09, 0.04), b.m("slat", TIMBER))
    for z in (0.62, 0.78):
        b.box((0, 0.22, z), (2.0, 0.04, 0.09), b.m("slat", TIMBER))
    return 0.85, 1.0


def k_planter(b):
    """A square concrete planter with gravel and hardy succulents."""
    b.box((0, 0, 0.3), (1.2, 1.2, 0.6), b.m("conc", CONC))
    b.box((0, 0, 0.59), (1.05, 1.05, 0.02), b.m("gravel", (0.58, 0.52, 0.44)))
    rng = random.Random(7021)
    for k in range(7):
        x, y = rng.uniform(-0.38, 0.38), rng.uniform(-0.38, 0.38)
        for j in range(5):
            a = j * 1.256 + k
            ob = b.box((x + math.cos(a) * 0.06, y + math.sin(a) * 0.06, 0.7), (0.04, 0.12, 0.22), b.m("succ%d" % (k % 2), (0.40, 0.58, 0.44) if k % 2 else (0.52, 0.60, 0.40)), rot=a)
            ob.rotation_euler = (0.4 * math.cos(a), 0.4 * math.sin(a), a)
    return 0.9, 0.7


def k_tap(b):
    """A public water tap on a concrete post over a stone basin, a tin cup on a chain, a wet patch."""
    b.box((0, 0.2, 0.55), (0.25, 0.25, 1.1), b.m("post", CONC))
    b.line((0, 0.1, 0.95), (0, -0.1, 0.9), 0.03, b.m("spout", (0.70, 0.62, 0.40)))
    b.box((0, -0.15, 0.25), (0.8, 0.5, 0.5), b.m("basin", (0.60, 0.56, 0.50)))
    b.box((0, -0.15, 0.49), (0.68, 0.38, 0.02), b.m("water", (0.30, 0.48, 0.56)))
    b.cyl((0.18, 0.09, 0.8), 0.04, 0.08, b.m("cup", (0.66, 0.66, 0.64)), segs=8)
    b.cyl((0, -0.6, 0.005), 0.6, 0.01, b.m("wet", (0.48, 0.38, 0.30)), segs=16)
    return 1.1, 0.6


def k_booth(b):
    """A comms booth: a slim kiosk with a sloped hood, a glowing call screen and a handset on a cord."""
    b.box((0, 0, 1.1), (0.7, 0.5, 2.2), b.m("body", TEAL))
    hood = b.box((0, -0.25, 2.25), (0.9, 0.6, 0.06), b.m("hood", DARK))
    hood.rotation_euler = (math.radians(-12), 0, 0)
    b.box((0, -0.26, 1.45), (0.46, 0.02, 0.34), b.m("screen", (0.55, 0.85, 1.0)), glow=True)
    b.box((0.25, -0.28, 1.1), (0.08, 0.06, 0.22), b.m("handset", DARK))
    b.line((0.25, -0.28, 1.0), (0.1, -0.27, 0.95), 0.01, b.m("cord", DARK))
    return 2.3, 0.5


def k_bins(b):
    """Two waste bins with lids, one dented, a bag tied off beside them."""
    for x, col in ((-0.35, (0.30, 0.40, 0.32)), (0.35, (0.36, 0.36, 0.38))):
        b.cyl((x, 0, 0.45), 0.27, 0.9, b.m("bin%d" % (x > 0), col), segs=14)
        b.cyl((x, 0, 0.92), 0.29, 0.05, b.m("lid", DARK), segs=14)
    b.dome((0.85, -0.2, 0.0), 0.22, 0.4, b.m("bag", (0.14, 0.14, 0.14)), segs=10)
    return 0.95, 0.6


def k_bikes(b):
    """A rack of three dusty push bikes under a small shade roof."""
    for x in (-1.3, 1.3):
        b.cyl((x, 0.3, 1.1), 0.04, 2.2, b.m("pole", STEEL), segs=6)
    r = b.box((0, 0, 2.2), (2.8, 1.4, 0.04), b.m("roof", (0.70, 0.66, 0.58)))
    r.rotation_euler = (math.radians(8), 0, 0)
    b.box((0, 0.1, 0.4), (2.4, 0.04, 0.04), b.m("rail", STEEL))
    for k, col in enumerate(((0.62, 0.22, 0.18), (0.26, 0.40, 0.56), (0.50, 0.52, 0.30))):
        x = -0.8 + k * 0.8
        for y in (-0.45, 0.45):
            b.cyl((x, y, 0.33), 0.33, 0.03, b.m("tyre", DARK), segs=16, axis="X")
        b.line((x, -0.45, 0.33), (x, 0.0, 0.6), 0.025, b.m("bf%d" % k, col))
        b.line((x, 0.0, 0.6), (x, 0.45, 0.33), 0.025, b.m("bf%d" % k, col))
        b.line((x, -0.3, 0.8), (x, 0.0, 0.6), 0.02, b.m("bf%d" % k, col))
        b.box((x, -0.3, 0.82), (0.45, 0.04, 0.03), b.m("bar", DARK))
    return 2.3, 1.0


def k_kiosk(b):
    """A sun-faded info kiosk: a two-sided lit map panel on a plinth with a little roof."""
    b.box((0, 0, 0.3), (1.0, 0.5, 0.6), b.m("plinth", CONC))
    b.box((0, 0, 1.3), (1.1, 0.2, 1.4), b.m("frame", DARK))
    b.box((0, -0.11, 1.35), (0.9, 0.02, 1.1), b.m("map", (0.86, 0.80, 0.60)), glow=True)
    b.box((0, -0.115, 1.55), (0.3, 0.01, 0.2), b.m("pin", (0.86, 0.30, 0.22)))
    b.box((0, 0, 2.08), (1.3, 0.5, 0.06), b.m("roof", (0.40, 0.40, 0.40)))
    return 2.1, 0.6


def k_tyres(b):
    """Three big tyres stacked as a seat with a plank across, one more leaning on them."""
    for k in range(3):
        b.cyl((0, 0, 0.14 + k * 0.27), 0.45, 0.26, b.m("tyre", DARK), segs=18)
    b.cyl((0, 0, 0.82), 0.3, 0.02, b.m("hole", (0.08, 0.08, 0.08)), segs=16)
    b.box((0, 0, 0.84), (1.1, 0.3, 0.04), b.m("plank", TIMBER))
    t = b.cyl((0.75, 0.2, 0.45), 0.45, 0.26, b.m("tyre", DARK), segs=18, axis="X")
    t.rotation_euler = (0, math.radians(70), 0.3)
    return 0.9, 0.9


STREET = {
    "st_bench": (k_bench, ["seat", "town"], 2.2, 0.6),
    "st_planter": (k_planter, ["town"], 1.3, 1.3),
    "st_tap": (k_tap, ["water", "town"], 1.0, 1.0),
    "st_booth": (k_booth, ["talk", "town"], 0.9, 0.7),
    "st_bins": (k_bins, ["salvage", "town"], 1.4, 0.7),
    "st_bikes": (k_bikes, ["town"], 3.0, 1.6),
    "st_kiosk": (k_kiosk, ["map", "town"], 1.4, 0.6),
    "st_tyres": (k_tyres, ["seat", "town"], 1.6, 1.2),
}
T.KINDS.update(STREET)


if __name__ == "__main__":
    T.main()
