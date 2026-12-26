"""V3 world round 10d: the captain's own camp kit (plan: "build a camp"): what he unpacks from the Brask's hold to
spend a night out. A two-man dome tent, a folding stove with a pot, a hanging lantern on a pole, a folding solar
panel with its battery, a camp chair, a supply case open, a tall signal beacon, a shade tarp on poles.
Field gear look: the neutral device style (graphite, alloy, one amber accent), not Brask paint.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python camp.py -- <cells dir> cmp_tent,... --cells      (Grigor's PC)
    python3 blender/pixel_town/camp.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
GRAPH = (0.24, 0.25, 0.27)
ALLOY = (0.62, 0.63, 0.62)
AMBER = T.AMBER
FABRIC = (0.46, 0.50, 0.44)       # sage field fabric
FABRIC2 = (0.36, 0.40, 0.36)


def k_tent(b):
    """A two-man dome tent 2.2 m across, fly sheet pegged out, door rolled up facing south, a bedroll showing."""
    f = b.m("fly", FABRIC)
    b.dome((0, 0, 0.0), 1.1, 1.15, f, segs=24)
    b.box((0, -0.95, 0.4), (0.7, 0.22, 0.75), b.m("door", (0.12, 0.12, 0.13)))
    b.cyl((0, -1.08, 0.82), 0.08, 0.7, b.m("roll", FABRIC2), segs=8, axis="X")
    b.box((0, -0.8, 0.06), (0.6, 0.5, 0.08), b.m("bedroll", (0.55, 0.30, 0.20)))
    for k in range(4):
        a = k / 4 * 6.28 + 0.785
        b.line((math.cos(a) * 0.9, math.sin(a) * 0.9, 0.7), (math.cos(a) * 1.6, math.sin(a) * 1.6, 0.0), 0.01, b.m("guy", (0.80, 0.70, 0.40)), segs=3)
        b.line((math.cos(a) * 1.05, math.sin(a) * 1.05, 0.0), (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.95), 0.02, b.m("pole", GRAPH), segs=4)
    return 1.2, 1.6


def k_stove(b):
    """A folding stove on three legs, a pot on it, a fuel bottle beside; its flame glows at night."""
    g = b.m("graph", GRAPH)
    for k in range(3):
        a = k / 3 * 6.28
        b.line((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.0), (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.3), 0.015, g, segs=3)
    b.cyl((0, 0, 0.31), 0.16, 0.03, g, segs=12)
    b.cyl((0, 0, 0.3), 0.07, 0.02, b.m("flame", (0.40, 0.60, 1.00)), segs=10, glow=True)
    b.cyl((0, 0, 0.42), 0.14, 0.2, b.m("pot", ALLOY), segs=14)
    b.cyl((0.35, 0.1, 0.13), 0.05, 0.26, b.m("fuel", (0.78, 0.22, 0.16)), segs=10)
    return 0.55, 0.4


def k_lantern(b):
    """A lantern hanging from a shepherd's-crook pole, warm glass (glows at night)."""
    g = b.m("graph", GRAPH)
    b.line((0, 0, 0), (0, 0, 1.9), 0.025, g, segs=6)
    b.line((0, 0, 1.9), (0.35, 0, 2.0), 0.02, g, segs=4)
    b.line((0.35, 0, 2.0), (0.4, 0, 1.85), 0.015, g, segs=3)
    b.cyl((0.4, 0, 1.68), 0.07, 0.2, b.m("glass", AMBER), segs=10, glow=True)
    b.cyl((0.4, 0, 1.8), 0.08, 0.03, g, segs=10)
    b.cyl((0.4, 0, 1.57), 0.08, 0.03, g, segs=10)
    return 2.0, 0.4


def k_solar(b):
    """A folding solar panel on its stand, tilted up to the south-west, cabled to a battery case."""
    ob = b.box((0, 0, 0.55), (1.2, 0.8, 0.03), b.m("cells", (0.14, 0.18, 0.28)))
    ob.rotation_euler = (math.radians(38), 0, math.radians(20))
    b.box((0, 0, 0.55), (0.02, 0.8, 0.035), b.m("hinge", ALLOY), rot=math.radians(20))
    b.line((0.1, 0.25, 0.0), (0.1, 0.25, 0.7), 0.02, b.m("graph", GRAPH), segs=3)
    b.box((0.85, -0.4, 0.12), (0.4, 0.28, 0.24), b.m("battery", GRAPH))
    b.box((0.85, -0.55, 0.2), (0.08, 0.01, 0.05), b.m("led", (0.40, 0.95, 0.55)), glow=True)
    b.line((0.4, -0.1, 0.3), (0.75, -0.35, 0.18), 0.012, b.m("cable", (0.10, 0.10, 0.10)), segs=3)
    return 0.9, 0.9


def k_chair(b):
    """A camp chair, fabric seat on a cross frame, a mug on the ground by it."""
    g = b.m("graph", GRAPH)
    for x in (-0.25, 0.25):
        b.line((x, -0.25, 0), (x, 0.25, 0.45), 0.015, g, segs=3)
        b.line((x, 0.25, 0), (x, -0.25, 0.45), 0.015, g, segs=3)
    ob = b.box((0, 0, 0.42), (0.5, 0.48, 0.02), b.m("seat", FABRIC2))
    ob = b.box((0, 0.28, 0.65), (0.5, 0.02, 0.45), b.m("seat", FABRIC2))
    ob.rotation_euler = (math.radians(-12), 0, 0)
    b.cyl((0.45, -0.2, 0.05), 0.04, 0.1, b.m("mug", AMBER), segs=8)
    return 0.9, 0.5


def k_case(b):
    """A supply case, lid open, ration packs and a med kit inside."""
    b.box((0, 0, 0.18), (0.8, 0.5, 0.36), b.m("case", GRAPH))
    ob = b.box((0, 0.3, 0.55), (0.8, 0.04, 0.45), b.m("lid", GRAPH))
    ob.rotation_euler = (math.radians(-20), 0, 0)
    b.box((0, 0, 0.37), (0.72, 0.42, 0.02), b.m("inside", (0.30, 0.31, 0.32)))
    cols = [(0.72, 0.62, 0.40), (0.62, 0.66, 0.48), (0.86, 0.86, 0.84)]
    for k in range(4):
        b.box((-0.25 + k * 0.17, -0.05, 0.42), (0.14, 0.3, 0.08), b.m("pack%d" % (k % 3), cols[k % 3]))
    b.box((0.2, -0.02, 0.43), (0.14, 0.14, 0.02), b.m("cross", (0.80, 0.18, 0.14)))
    b.box((0, -0.26, 0.3), (0.2, 0.02, 0.06), b.m("stripe", AMBER))
    return 0.7, 0.5


def k_beacon(b):
    """A signal beacon: a telescopic mast on a tripod, an amber strobe on top (glows); marks camp from the air."""
    g = b.m("graph", GRAPH)
    for k in range(3):
        a = k / 3 * 6.28 + 0.5
        b.line((math.cos(a) * 0.6, math.sin(a) * 0.6, 0.0), (0, 0, 0.9), 0.025, g, segs=4)
    b.cyl((0, 0, 2.0), 0.04, 2.2, b.m("mast", ALLOY), segs=8)
    b.cyl((0, 0, 3.15), 0.07, 0.12, b.m("strobe", AMBER), segs=10, glow=True)
    b.cyl((0, 0, 3.24), 0.08, 0.04, g, segs=10)
    b.box((0.08, 0.0, 1.0), (0.1, 0.08, 0.16), b.m("unit", GRAPH))
    return 3.3, 0.7


def k_tarp(b):
    """A shade tarp on two poles and guy lines, pitched low over a sitting spot."""
    g = b.m("graph", GRAPH)
    for x in (-1.4, 1.4):
        b.line((x, -1.0, 0.0), (x, -1.0, 1.7), 0.025, g, segs=4)
        b.line((x, -1.0, 1.7), (x * 1.3, -2.0, 0.0), 0.008, b.m("guy", (0.80, 0.70, 0.40)), segs=3)
    ob = b.box((0, -0.1, 1.25), (3.0, 2.0, 0.02), b.m("tarp", FABRIC))
    ob.rotation_euler = (math.radians(-26), 0, 0)
    for x in (-1.4, 1.4):
        b.line((x, 0.85, 0.82), (x, 1.4, 0.0), 0.008, b.m("guy", (0.80, 0.70, 0.40)), segs=3)
    return 1.7, 1.6


CAMP = {
    "cmp_tent": (k_tent, ["rest", "shelter", "camp"], 3.4, 3.4),
    "cmp_stove": (k_stove, ["food", "light", "camp"], 1.0, 0.8),
    "cmp_lantern": (k_lantern, ["light", "camp"], 0.9, 0.5),
    "cmp_solar": (k_solar, ["power", "camp"], 2.0, 1.6),
    "cmp_chair": (k_chair, ["rest", "camp"], 1.0, 0.8),
    "cmp_case": (k_case, ["loot", "camp"], 1.0, 0.9),
    "cmp_beacon": (k_beacon, ["light", "camp", "signal"], 1.4, 1.4),
    "cmp_tarp": (k_tarp, ["shade", "camp"], 3.6, 3.8),
}
T.KINDS.update(CAMP)


if __name__ == "__main__":
    T.main()
