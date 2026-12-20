"""V3 world round 11g: signs of the valley's animals, for the scanner and for trackers. A tall clay mound built by
colony insects, a shed carapace from a big burrowing beetle, a grazer's skull with horns, a dust wallow with prints,
a clutch of speckled eggs in a scrape, a den under a rock lip with gnawed bones, a ground-bird nest in a cactus
fork, a cluster of burrow holes.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python wildsigns.py -- <cells dir> sign_mound,... --cells      (Grigor's PC)
    python3 blender/pixel_town/wildsigns.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
CLAY = (0.70, 0.46, 0.30)
SAND = (0.80, 0.62, 0.44)
BONE = (0.86, 0.82, 0.72)
SHELL = (0.30, 0.26, 0.24)
ROCK = (0.56, 0.44, 0.36)


def _cone(b, c, r, h, m, verts=10):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r * 0.15, depth=h, location=(c[0], c[1], c[2] + h / 2))
    ob = bpy.context.object
    ob.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    C.attach(ob, b.root)
    return ob


def k_mound(b):
    """A colony mound 2.4 m tall: knobbly clay spires fused together, vent holes, a ring of spoil at the foot."""
    rng = random.Random(4001)
    m = b.m("clay", CLAY)
    _cone(b, (0, 0, 0), 0.75, 2.4, m)
    for k in range(6):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.35, 0.6)
        _cone(b, (math.cos(a) * r, math.sin(a) * r, 0), rng.uniform(0.3, 0.45), rng.uniform(0.9, 1.8), m)
    for k in range(5):
        a = rng.uniform(3.4, 6.0)
        b.cyl((math.cos(a) * 0.55, math.sin(a) * 0.55, rng.uniform(0.4, 1.4)), 0.05, 0.03, b.m("vent", (0.20, 0.14, 0.10)), segs=8, axis="Y")
    b.cyl((0, 0, 0.02), 1.4, 0.04, b.m("spoil", (0.74, 0.54, 0.36)), segs=20)
    return 2.4, 1.3


def k_carapace(b):
    """The shed back shell of a burrowing beetle as long as a man, upturned and half sunk in sand."""
    sh = b.dome((0, 0, 0.0), 0.9, 0.55, b.m("shell", SHELL), segs=20)
    sh.scale = (0.9, 0.55, 0.45)
    sh.rotation_euler = (math.radians(12), 0, math.radians(20))
    for k in range(5):
        x = -0.6 + k * 0.3
        rib = b.box((x, 0, 0.42 - abs(x) * 0.25), (0.04, 0.9, 0.05), b.m("rib", (0.22, 0.18, 0.16)))
        rib.rotation_euler = (0, 0, math.radians(20))
    b.cyl((0, 0, 0.02), 1.1, 0.04, b.m("sand", SAND), segs=18)
    for k in range(3):
        b.line((1.0, -0.2 + k * 0.2, 0.05), (1.5, -0.4 + k * 0.4, 0.3), 0.03, b.m("leg", (0.26, 0.22, 0.20)))
    return 0.55, 1.2


def k_skull(b):
    """A grazer's skull bleaching on the sand, two curved horns, a jaw a stride away."""
    m = b.m("bone", BONE)
    sk = b.dome((0, 0, 0.0), 0.32, 0.25, m, segs=14)
    sk.scale = (0.5, 0.25, 0.22)
    b.box((0.38, 0, 0.1), (0.4, 0.16, 0.14), m)
    for s in (-1, 1):
        pts = [(-0.05, s * 0.15, 0.2), (-0.25, s * 0.45, 0.35), (-0.55, s * 0.6, 0.4), (-0.8, s * 0.55, 0.3)]
        for k in range(3):
            b.line(pts[k], pts[k + 1], 0.05 - k * 0.012, b.m("horn", (0.40, 0.34, 0.28)))
    b.box((0.9, -0.5, 0.04), (0.5, 0.08, 0.06), m).rotation_euler = (0, 0, 0.5)
    return 0.45, 0.9


def k_wallow(b):
    """A shallow dust wallow 4 m across, darker trampled ring, scattered hoof prints and a tuft of shed hair."""
    b.cyl((0, 0, 0.005), 2.0, 0.01, b.m("dust", (0.74, 0.56, 0.40)), segs=28)
    b.cyl((0, 0, 0.012), 1.4, 0.01, b.m("dip", (0.66, 0.48, 0.34)), segs=24)
    rng = random.Random(4041)
    for k in range(22):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(1.4, 2.3)
        for s in (-1, 1):
            b.cyl((math.cos(a) * r + s * 0.04, math.sin(a) * r, 0.02), 0.035, 0.01, b.m("print", (0.52, 0.38, 0.28)), segs=6)
    b.dome((1.0, 0.6, 0.0), 0.15, 0.06, b.m("hair", (0.56, 0.44, 0.34)), segs=8)
    return 0.1, 2.3


def k_eggs(b):
    """A ground scrape lined with dry grass holding five speckled eggs the size of fists."""
    b.cyl((0, 0, 0.02), 0.5, 0.04, b.m("scrape", (0.66, 0.50, 0.34)), segs=16)
    rng = random.Random(4051)
    for k in range(14):
        a = rng.uniform(0, 6.28)
        b.line((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.05), (math.cos(a + 0.8) * 0.45, math.sin(a + 0.8) * 0.45, 0.07), 0.012, b.m("grass", (0.78, 0.68, 0.42)))
    for k in range(5):
        a = k * 1.26
        e = b.dome((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.02), 0.07, 0.1, b.m("egg", (0.84, 0.80, 0.66)), segs=10)
    return 0.15, 0.5


def k_den(b):
    """A rock lip with a dark hollow under it, gnawed bones and a scuffed apron of sand at the mouth."""
    N._lump(b, (0, 0.3, 0.6), 1.2, 4061, b.m("rock", ROCK), sub=2, rough=0.25, squash=(1.3, 0.9, 0.7))
    hole = b.dome((0, -0.55, 0.0), 0.55, 0.45, b.m("dark", (0.10, 0.08, 0.07)), segs=14)
    hole.scale = (0.55, 0.3, 0.45)
    b.cyl((0, -1.1, 0.01), 0.8, 0.02, b.m("apron", (0.72, 0.54, 0.38)), segs=16)
    rng = random.Random(4062)
    for k in range(5):
        b.box((rng.uniform(-0.6, 0.6), -1.1 + rng.uniform(-0.3, 0.3), 0.03), (0.3, 0.04, 0.04), b.m("bone", BONE), rot=rng.uniform(0, 3))
    return 1.4, 1.5


def k_cactusnest(b):
    """A tall cactus with a stick nest in its fork and white droppings down the stem."""
    m = b.m("cactus", (0.36, 0.48, 0.30))
    b.cyl((0, 0, 1.4), 0.2, 2.8, m, segs=12)
    b.dome((0, 0, 2.8), 0.2, 0.15, m, segs=12)
    b.line((0.15, 0, 1.4), (0.6, 0, 1.6), 0.15, m)
    b.cyl((0.6, 0, 2.1), 0.15, 1.0, m, segs=10)
    b.dome((0.6, 0, 2.6), 0.15, 0.1, m, segs=10)
    rng = random.Random(4071)
    for k in range(18):
        a = rng.uniform(0, 6.28)
        b.line((0.3 + math.cos(a) * 0.3, math.sin(a) * 0.3, 1.75), (0.3 + math.cos(a + 1.2) * 0.32, math.sin(a + 1.2) * 0.32, 1.85), 0.02, b.m("sticks", (0.48, 0.38, 0.26)))
    b.box((0.0, -0.21, 1.2), (0.08, 0.01, 0.5), b.m("drop", (0.90, 0.90, 0.86)))
    return 2.9, 0.8


def k_burrows(b):
    """A patch of burrow holes with kicked-out spoil fans, the kind small diggers leave by the hundred."""
    rng = random.Random(4081)
    for k in range(6):
        x, y = rng.uniform(-1.3, 1.3), rng.uniform(-0.9, 0.9)
        b.dome((x, y - 0.12, 0.0), 0.3, 0.08, b.m("spoil", (0.78, 0.60, 0.42)), segs=10)
        b.cyl((x, y, 0.03), 0.09, 0.02, b.m("hole", (0.12, 0.09, 0.07)), segs=10)
    return 0.15, 1.5


SIGNS = {
    "sign_mound": (k_mound, ["clue", "cover", "wild"], 2.6, 2.6),
    "sign_carapace": (k_carapace, ["clue", "salvage", "wild"], 2.4, 2.0),
    "sign_skull": (k_skull, ["clue", "wild"], 1.8, 1.2),
    "sign_wallow": (k_wallow, ["clue", "wild"], 4.6, 4.6),
    "sign_eggs": (k_eggs, ["clue", "food", "wild"], 1.0, 1.0),
    "sign_den": (k_den, ["clue", "cover", "wild"], 2.8, 3.0),
    "sign_cactusnest": (k_cactusnest, ["clue", "wild"], 1.6, 0.8),
    "sign_burrows": (k_burrows, ["clue", "wild"], 3.0, 2.2),
}
T.KINDS.update(SIGNS)


if __name__ == "__main__":
    T.main()
