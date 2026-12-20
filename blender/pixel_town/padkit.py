"""V3 world round 11i: landing pad services, for the pad where the Brask parks. A hover pallet jack with a crate,
a fuel hose reel on a cart, a ground power unit with its cable, a small jib crane, a mobile stair ladder, a pile of
cargo netting, a rolling tool chest, a pair of pad marker beacons (glow).

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python padkit.py -- <cells dir> pad_jack,... --cells      (Grigor's PC)
    python3 blender/pixel_town/padkit.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
YEL = (0.88, 0.66, 0.18)
GREY = (0.48, 0.50, 0.50)
DARK = (0.22, 0.23, 0.24)
CRATE = (0.42, 0.46, 0.36)


def k_jack(b):
    """A hover pallet jack (no wheels, a soft glow under its skirt) carrying a strapped cargo crate."""
    b.box((0, 0, 0.25), (1.8, 1.1, 0.22), b.m("deck", YEL))
    sk = b.box((0, 0, 0.08), (1.7, 1.0, 0.04), b.m("skirt", (0.55, 0.80, 0.95)), glow=True)
    b.box((-1.05, 0, 0.6), (0.12, 0.6, 0.9), b.m("mast", DARK))
    b.line((-1.05, 0, 1.0), (-1.5, 0, 1.15), 0.03, b.m("bar", DARK))
    b.box((0.1, 0, 0.86), (1.4, 1.0, 1.0), b.m("crate", CRATE))
    for x in (-0.3, 0.5):
        b.box((x, 0, 0.86), (0.06, 1.04, 1.04), b.m("strap", (0.85, 0.55, 0.15)))
    return 1.4, 1.1


def k_reel(b):
    """A fuel hose reel on a two-wheeled cart, hose run out across the deck to a nozzle."""
    b.box((0, 0, 0.35), (1.1, 0.7, 0.1), b.m("frame", (0.62, 0.20, 0.18)))
    for y in (-0.38, 0.38):
        b.cyl((0.35, y, 0.22), 0.22, 0.08, b.m("wheel", DARK), segs=12, axis="Y")
    b.cyl((-0.1, 0, 0.85), 0.45, 0.55, b.m("drum", (0.62, 0.20, 0.18)), segs=20, axis="Y")
    b.cyl((-0.1, 0, 0.85), 0.36, 0.5, b.m("hose", (0.12, 0.12, 0.12)), segs=20, axis="Y")
    pts = [(-0.1, -0.3, 0.5), (0.4, -0.9, 0.03), (1.4, -1.3, 0.03), (2.3, -1.0, 0.03), (2.9, -1.4, 0.06)]
    for k in range(len(pts) - 1):
        b.line(pts[k], pts[k + 1], 0.04, b.m("hose", (0.12, 0.12, 0.12)))
    b.box((3.0, -1.45, 0.08), (0.3, 0.1, 0.12), b.m("nozzle", (0.70, 0.70, 0.66)))
    return 1.3, 1.8


def k_gpu(b):
    """A ground power unit: a boxy wheeled generator with vents, a status light and a thick cable coiled out."""
    b.box((0, 0, 0.65), (2.0, 1.1, 1.0), b.m("body", (0.86, 0.84, 0.78)))
    b.box((0, 0, 1.18), (2.02, 1.12, 0.06), b.m("lid", (0.60, 0.62, 0.62)))
    for k in range(5):
        b.box((-0.6 + k * 0.3, -0.56, 0.75), (0.2, 0.02, 0.5), b.m("vent", DARK))
    for x in (-0.7, 0.7):
        for y in (-0.5, 0.5):
            b.cyl((x, y, 0.15), 0.15, 0.1, b.m("wheel", DARK), segs=10, axis="Y")
    b.box((0.8, -0.57, 1.0), (0.1, 0.02, 0.1), b.m("led", (1.0, 0.55, 0.15)), glow=True)
    b.line((1.0, 0, 0.5), (1.4, -0.4, 0.03), 0.05, b.m("cable", (0.10, 0.10, 0.10)))
    for k in range(3):
        b.cyl((1.8, -0.6, 0.04 + k * 0.08), 0.35 - k * 0.04, 0.07, b.m("cable", (0.10, 0.10, 0.10)), segs=16)
    return 1.25, 1.6


def k_crane(b):
    """A small pad jib crane: a weighted post, a swinging arm, a hook block on a cable over a pallet."""
    b.box((0, 0, 0.3), (1.4, 1.4, 0.6), b.m("base", (0.62, 0.62, 0.58)))
    b.cyl((0, 0, 2.3), 0.16, 4.0, b.m("post", YEL), segs=12)
    b.box((1.6, 0, 4.2), (3.6, 0.25, 0.3), b.m("arm", YEL))
    b.line((0, 0, 3.6), (1.4, 0, 4.05), 0.05, b.m("arm", YEL))
    b.line((3.0, 0, 4.05), (3.0, 0, 1.6), 0.03, b.m("cable", DARK))
    b.box((3.0, 0, 1.5), (0.2, 0.14, 0.25), b.m("hook", DARK))
    b.box((3.0, 0, 0.08), (1.2, 1.0, 0.16), b.m("pallet", (0.50, 0.38, 0.27)))
    b.box((3.0, 0, 0.45), (0.9, 0.8, 0.6), b.m("crate", CRATE))
    return 4.4, 2.4


def k_stairs(b):
    """A mobile boarding stair on castors with handrails, 2.4 m to the top platform."""
    n = 8
    for k in range(n):
        z = 0.3 * (k + 1)
        b.box((-1.2 + k * 0.3, 0, z), (0.3, 0.9, 0.05), b.m("tread", GREY))
    for y in (-0.47, 0.47):
        b.line((-1.35, y, 0.15), (1.0, y, 2.45), 0.04, b.m("stringer", DARK))
        b.line((-1.2, y, 1.15), (1.0, y, 3.4), 0.03, b.m("rail", YEL))
        for t in (0.0, 0.5, 1.0):
            x = -1.2 + 2.2 * t
            b.line((x, y, 0.3 + 2.1 * t), (x, y, 1.15 + 2.25 * t), 0.025, b.m("rail", YEL))
    b.box((1.35, 0, 2.4), (0.8, 0.9, 0.06), b.m("tread", GREY))
    for x, h in ((-1.2, 0.15), (1.6, 2.4)):
        for y in (-0.45, 0.45):
            b.line((x, y, 0.1), (x, y, h), 0.035, b.m("leg", DARK))
            b.cyl((x, y, 0.05), 0.07, 0.06, b.m("castor", DARK), segs=8, axis="Y")
    return 3.4, 1.8


def k_netting(b):
    """A heap of cargo netting and loose straps with two ratchets, dumped beside the ramp."""
    rng = random.Random(6061)
    N._lump(b, (0, 0, 0.0), 0.7, 6062, b.m("net", (0.30, 0.38, 0.30)), sub=2, rough=0.35, squash=(1.4, 1.0, 0.45))
    for k in range(6):
        a = rng.uniform(0, 6.28)
        b.line((math.cos(a) * 0.5, math.sin(a) * 0.4, 0.2), (math.cos(a) * 1.3, math.sin(a) * 1.0, 0.02), 0.025, b.m("strap", (0.85, 0.55, 0.15)))
    for x in (0.9, -0.8):
        b.box((x, -0.6, 0.05), (0.2, 0.08, 0.08), b.m("ratchet", GREY))
    return 0.45, 1.3


def k_toolchest(b):
    """A red rolling tool chest with drawers, a socket rack on top, and a creeper board beside it."""
    b.box((0, 0, 0.55), (0.9, 0.5, 0.9), b.m("chest", (0.70, 0.18, 0.16)))
    for k in range(5):
        b.box((0, -0.26, 0.2 + k * 0.17), (0.82, 0.02, 0.02), b.m("handle", (0.78, 0.78, 0.76)))
    for x in (-0.38, 0.38):
        for y in (-0.2, 0.2):
            b.cyl((x, y, 0.05), 0.05, 0.05, b.m("castor", DARK), segs=8, axis="Y")
    b.box((0, 0, 1.03), (0.7, 0.3, 0.06), b.m("rack", DARK))
    b.box((1.0, 0.1, 0.07), (0.45, 1.0, 0.05), b.m("creeper", DARK))
    return 1.1, 0.8


def k_beacons(b):
    """Two pad edge beacons: squat domes on base plates, amber lenses that glow at night."""
    for x in (-0.9, 0.9):
        b.cyl((x, 0, 0.04), 0.3, 0.08, b.m("plate", (0.40, 0.40, 0.40)), segs=12)
        b.cyl((x, 0, 0.18), 0.14, 0.2, b.m("body", DARK), segs=12)
        d = b.dome((x, 0, 0.28), 0.12, 0.12, b.m("lens", (1.0, 0.70, 0.25)), segs=12)
        b.glow.append(d)
    return 0.4, 1.0


PADKIT = {
    "pad_jack": (k_jack, ["cargo", "pad"], 2.2, 1.4),
    "pad_reel": (k_reel, ["fuel", "pad"], 4.0, 2.2),
    "pad_gpu": (k_gpu, ["power", "cover", "pad"], 3.0, 1.6),
    "pad_crane": (k_crane, ["cargo", "pad"], 5.2, 1.6),
    "pad_stairs": (k_stairs, ["climb", "pad"], 3.6, 1.2),
    "pad_netting": (k_netting, ["cargo", "pad"], 2.6, 2.0),
    "pad_toolchest": (k_toolchest, ["repair", "pad"], 1.6, 1.2),
    "pad_beacons": (k_beacons, ["light", "pad"], 2.2, 0.6),
}
T.KINDS.update(PADKIT)


if __name__ == "__main__":
    T.main()
