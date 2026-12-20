"""V3 world round 12d: more geology for the open flats. A mushroom rock on a worn neck, a boulder split clean in two,
a field of wind-cut stones, a honeycombed boulder, a petrified log in pieces, a geode broken open with crystals,
a patch of dark desert pavement. (k_dune is kept but not registered: a heightmap bank read as a flat sheet.)

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python rocks2.py -- <cells dir> geo_mushroom,... --cells      (Grigor's PC)
    python3 blender/pixel_town/rocks2.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
SANDST = N.SANDST
GREY = (0.56, 0.50, 0.44)
DARKST = (0.34, 0.28, 0.24)
WOODST = (0.58, 0.46, 0.38)
CRYST = (0.78, 0.70, 0.86)
DUNE = (0.72, 0.52, 0.30)
GRASS = (0.62, 0.58, 0.36)


def k_mushroom(b):
    """A mushroom rock 3 m tall: a broad hard cap on a neck the wind has worn thin, a skirt of fallen flakes."""
    st = N._strata(b)
    N._lump(b, (0, 0, 0), 0.9, 701, st, squash=(1.0, 1.0, 0.7), rough=0.12)
    N._lump(b, (0, 0, 0.8), 0.45, 702, st, squash=(1.0, 1.0, 2.2), rough=0.1)
    cap = N._lump(b, (0.1, 0, 2.0), 1.3, 703, b.m("caprock", (0.46, 0.36, 0.30)), squash=(1.1, 1.0, 0.45), rough=0.12)
    rng = random.Random(704)
    for k in range(9):
        a = rng.uniform(0, 6.28)
        d = rng.uniform(1.2, 2.0)
        N._lump(b, (math.cos(a) * d, math.sin(a) * d, 0), rng.uniform(0.1, 0.3), 705 + k, b.m("flake", (0.48, 0.38, 0.32)),
                sub=2, squash=(1, 1, 0.5))
    return 3.1, 1.8


def k_split(b):
    """A round granite boulder 2.4 m across split clean in two by frost, the halves leaning apart, a gap you can
    see daylight through, sand drifted in the crack."""
    m = b.m("granite", GREY)
    for sx, sd in ((-1, 711), (1, 712)):
        ob = N._lump(b, (sx * 0.35, 0, 0), 1.1, sd, m, squash=(0.55, 1.0, 0.9), rough=0.1)
        ob.rotation_euler = (0, math.radians(sx * 9), 0)
    b.box((0, 0, 0.05), (0.3, 1.6, 0.1), b.m("drift", DUNE))
    b.box((0.0, 0, 0.9), (0.03, 1.4, 1.4), b.m("fresh", (0.70, 0.66, 0.60)))
    return 1.9, 1.4


def k_ventifacts(b):
    """A field of wind-cut stones: twenty fist-to-knee stones with sharp flat facets all facing the same way, dark
    varnished tops."""
    rng = random.Random(721)
    m = b.m("vent", (0.44, 0.38, 0.34))
    for k in range(20):
        x, y = rng.uniform(-2.2, 2.2), rng.uniform(-1.6, 1.6)
        s = rng.uniform(0.12, 0.35)
        bpy.ops.mesh.primitive_cone_add(vertices=rng.choice([3, 4, 5]), radius1=s, radius2=s * 0.2, depth=s * 1.3,
                                        location=(x, y, s * 0.65))
        ob = bpy.context.object
        ob.rotation_euler = (0, math.radians(rng.uniform(-10, 10)), math.radians(30 + rng.uniform(-8, 8)))
        ob.data.materials.append(m)
        C.attach(ob, b.root)
    return 0.5, 2.4


def k_tafoni(b):
    """A honeycombed boulder 2 m tall: a sandstone lump riddled with hollows and pockets, the biggest a hollow a
    lizard could sleep in."""
    st = N._strata(b)
    N._lump(b, (0, 0, 0), 1.2, 731, st, squash=(1.1, 0.9, 0.9), rough=0.14)
    hole = b.m("hollow", DARKST)
    rng = random.Random(732)
    for k in range(16):
        a = rng.uniform(-2.6, -0.4)
        z = rng.uniform(0.3, 1.6)
        r = 1.15 * math.sqrt(max(0.05, 1 - ((z - 0.9) / 1.1) ** 2))
        s = rng.uniform(0.07, 0.2)
        b.dome((math.cos(a) * r * 1.0, math.sin(a) * r * 0.85, z), s, s * 0.4, hole, segs=10).rotation_euler = (
            math.radians(90), 0, a + math.pi / 2)
    return 2.1, 1.4


def k_petrlog(b):
    """A petrified log 6 m long broken into rounds, stone that still shows bark and rings, reds and greys."""
    rng = random.Random(741)
    for k in range(5):
        x = -2.4 + k * 1.15 + rng.uniform(-0.1, 0.1)
        r = 0.42 - k * 0.03
        ob = b.cyl((x, rng.uniform(-0.1, 0.1), r * 0.9), r, 1.0, b.m("petr%d" % (k % 2), (0.58, 0.40, 0.34) if k % 2 else WOODST),
                   segs=12, axis="X")
        ob.rotation_euler = (0, math.pi / 2, rng.uniform(-0.15, 0.15))
        b.cyl((x + 0.51, 0, r * 0.9), r * 0.8, 0.02, b.m("rings", (0.72, 0.62, 0.52)), segs=12, axis="X").rotation_euler = (
            0, math.pi / 2, 0)
    for k in range(8):
        N._lump(b, (rng.uniform(-3, 3), rng.uniform(-0.9, 0.9), 0), rng.uniform(0.06, 0.15), 745 + k,
                b.m("petr1", (0.58, 0.40, 0.34)), sub=2, squash=(1, 1, 0.7))
    return 0.9, 3.2


def k_geode(b):
    """A geode as big as a barrel, broken open: a rough grey rind, the hollow inside lined with violet crystals
    that catch the light, pieces of the other half lying by."""
    m = b.m("rind", GREY)
    shell = b.dome((0, 0, 0), 0.6, 0.7, m, segs=18)
    shell.scale = (0.6, 0.6, 0.7)
    b.dome((0, -0.05, 0.62), 0.45, 0.06, b.m("cavity", (0.30, 0.26, 0.34)), segs=16)
    c = b.m("crystal", CRYST)
    rng = random.Random(751)
    for k in range(14):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.05, 0.38)
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.04, radius2=0.0, depth=0.12,
                                        location=(math.cos(a) * r, -0.05 + math.sin(a) * r, 0.68))
        ob = bpy.context.object
        ob.data.materials.append(c)
        C.attach(ob, b.root)
    for k in range(3):
        N._lump(b, (0.8 + k * 0.25, -0.4 + k * 0.3, 0), 0.22, 752 + k, m, sub=2, squash=(1, 1, 0.5))
    return 0.8, 1.0


def k_pavement(b):
    """A patch of desert pavement 5 m across: dark varnished pebbles packed tight like a mosaic, a ragged edge."""
    rng = random.Random(761)
    cols = [(0.30, 0.25, 0.22), (0.36, 0.30, 0.26), (0.26, 0.22, 0.20), (0.42, 0.34, 0.28)]
    for k in range(260):
        a = rng.uniform(0, 6.28)
        r = 2.4 * math.sqrt(rng.random())
        if r > 1.6 and rng.random() < (r - 1.6) / 0.8:
            continue
        x, y = math.cos(a) * r * 1.1, math.sin(a) * r * 0.85
        s = rng.uniform(0.05, 0.11)
        b.dome((x, y, 0.0), s, s * 0.35, b.m("pav%d" % (k % 4), cols[k % 4]), segs=6)
    return 0.05, 2.5


def k_dune(b):
    """A low dune bank 6 m long, a sharp slip face to the north-east and wind ripples on its back, one grass tuft
    holding on at its crest."""
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=30, y_subdivisions=16, size=1.0, location=(0, 0, 0))
    ob = bpy.context.object
    for v in ob.data.vertices:
        x = v.co.x * 6.0
        y = v.co.y * 3.2
        v.co.x, v.co.y = x, y
        t = (y + 1.6) / 3.2
        prof = (t / 0.72) if t < 0.72 else max(0.0, 1.0 - (t - 0.72) / 0.18)
        end = max(0.0, 1.0 - (abs(x) / 3.0) ** 2)
        v.co.z = 0.75 * prof * end + 0.015 * math.sin(x * 9.0 + y * 2.0) * (t < 0.7)
    ob.data.materials.append(b.m("dune", DUNE))
    bpy.ops.object.shade_smooth()
    C.attach(ob, b.root)
    g = b.m("grass", GRASS)
    rng = random.Random(771)
    for k in range(12):
        a = rng.uniform(0, 6.28)
        b.line((0.4, 0.7, 0.68), (0.4 + math.cos(a) * 0.35, 0.7 + math.sin(a) * 0.3, 1.05 + rng.uniform(0, 0.2)), 0.012, g, segs=4)
    return 1.1, 3.0


GEO = {
    "geo_mushroom": (k_mushroom, ["landmark", "cover"], 4.0, 4.0),
    "geo_split": (k_split, ["cover", "landmark"], 3.0, 2.8),
    "geo_ventifacts": (k_ventifacts, ["ground"], 5.0, 3.6),
    "geo_tafoni": (k_tafoni, ["cover", "wild"], 2.8, 2.4),
    "geo_petrlog": (k_petrlog, ["lore", "cover"], 6.6, 2.2),
    "geo_geode": (k_geode, ["loot", "clue"], 2.2, 1.8),
    "geo_pavement": (k_pavement, ["ground"], 5.4, 4.4),
}
T.KINDS.update(GEO)


if __name__ == "__main__":
    T.main()
