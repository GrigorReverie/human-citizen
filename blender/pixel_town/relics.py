"""V3 world round 12b: relics of the lost first wave, scattered across the valley for the captain to find. A colony
pod's hatch half buried in sand, a toppled solar mast, a rusted dew condenser, a row of old grave markers, a broken
rover axle with one wheel, a dead beacon pylon, the arc of a buried habitat ring, a colony marker pillar with a
worn plaque.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north. Old
metal is dull, sand-scoured and rust-streaked; nothing glows (they are dead).

    blender -b --python relics.py -- <cells dir> rel_hatch,... --cells      (Grigor's PC)
    python3 blender/pixel_town/relics.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
OLDWHITE = (0.74, 0.72, 0.66)
RUST = (0.52, 0.30, 0.20)
DULL = (0.46, 0.46, 0.44)
DARKM = (0.26, 0.26, 0.26)
SAND = (0.80, 0.62, 0.44)
STONE = (0.62, 0.56, 0.48)


def _drift(b, c, r, h=0.25):
    ob = b.dome(c, r, h, b.m("drift", (0.72, 0.52, 0.30)), segs=16)
    return ob


def k_hatch(b):
    """A colony pod's top hatch, 2.4 m across, the pod's curved shell half sunk in a sand drift: a round hatch
    rim with a wheel, faded stencil band, rust runs."""
    shell = b.dome((0, 0, -0.5), 1.6, 1.3, b.m("podshell", OLDWHITE), segs=24)
    shell.rotation_euler = (math.radians(-18), 0, 0)
    b.cyl((0, -0.25, 0.72), 0.62, 0.12, b.m("rim", DULL), segs=20).rotation_euler = (math.radians(-18), 0, 0)
    b.cyl((0, -0.27, 0.80), 0.5, 0.05, b.m("lid", (0.62, 0.62, 0.58)), segs=20).rotation_euler = (math.radians(-18), 0, 0)
    w = b.m("wheel", DARKM)
    for k in range(4):
        a = k * math.pi / 4
        o = b.box((0, -0.29, 0.86), (0.6, 0.04, 0.04), w, rot=a)
        o.rotation_euler = (math.radians(-18), 0, a)
    b.box((0.0, -1.2, 0.35), (1.6, 0.04, 0.16), b.m("stencil", (0.70, 0.36, 0.22))).rotation_euler = (math.radians(-55), 0, 0)
    r = b.m("rust", RUST)
    for x in (-0.5, 0.3, 0.6):
        b.box((x, -1.05, 0.25), (0.06, 0.03, 0.45), r).rotation_euler = (math.radians(-50), 0, 0)
    _drift(b, (0.0, 0.9, 0.0), 2.0, 0.5)
    _drift(b, (-1.2, -0.4, 0.0), 1.0, 0.3)
    return 1.3, 1.7


def k_mast(b):
    """A toppled solar mast: a lattice pole 7 m long lying east-west, its panel frame bent, cells cracked and
    sand-dulled, the concrete foot torn out of the ground."""
    m = b.m("lattice", DULL)
    for dy, dz in ((-0.15, 0.15), (0.15, 0.15), (0.0, 0.4)):
        b.line((-3.4, dy, dz), (3.0, dy, dz), 0.04, m)
    for k in range(13):
        x = -3.3 + k * 0.5
        b.line((x, -0.15, 0.15), (x + 0.25, 0.0, 0.4), 0.02, m)
        b.line((x + 0.25, 0.0, 0.4), (x + 0.5, 0.15, 0.15), 0.02, m)
    b.box((-3.7, 0.0, 0.35), (0.7, 0.8, 0.7), b.m("foot", (0.62, 0.60, 0.56))).rotation_euler = (0, math.radians(25), 0)
    frame = b.box((3.4, 0.1, 0.35), (1.3, 2.2, 0.06), b.m("cells", (0.20, 0.24, 0.30)))
    frame.rotation_euler = (math.radians(14), math.radians(-30), 0)
    b.box((3.4, 0.1, 0.38), (1.36, 0.05, 0.08), b.m("frame", DULL)).rotation_euler = (0, math.radians(-30), 0)
    b.box((3.6, -0.7, 0.03), (0.4, 0.3, 0.02), b.m("shard", (0.30, 0.34, 0.40)), rot=0.5)
    _drift(b, (0.5, 0.6, 0.0), 1.2, 0.25)
    return 1.1, 3.6


def k_condenser(b):
    """A dew condenser from the first wave: a rusted cone collector 2 m tall on three legs, a cracked tank under
    it, a hose run into the sand."""
    r = b.m("rust", RUST)
    d = b.m("dull", DULL)
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.4
        b.line((math.cos(a) * 0.9, math.sin(a) * 0.9, 0.0), (math.cos(a) * 0.45, math.sin(a) * 0.45, 1.4), 0.04, d)
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.15, radius2=1.0, depth=0.6, location=(0, 0, 1.75))
    ob = bpy.context.object
    ob.data.materials.append(r)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    C.attach(ob, b.root)
    b.cyl((0, 0, 0.35), 0.45, 0.7, b.m("tank", (0.56, 0.52, 0.46)), segs=16)
    b.box((0.3, -0.4, 0.5), (0.04, 0.02, 0.4), b.m("crack", DARKM), rot=0.4)
    b.line((0.45, 0.0, 0.1), (1.6, -0.4, 0.02), 0.04, b.m("hose", DARKM))
    _drift(b, (-0.4, 0.5, 0.0), 0.8, 0.2)
    return 2.1, 1.1


def k_graves(b):
    """Five old grave markers in a row: two metal crosses cut from hull plate, a stone slab, a cairn, a post with a
    helmet on it; a low border of stones."""
    rng = random.Random(501)
    plate = b.m("plate", DULL)
    st = b.m("gstone", STONE)
    for k, kind in enumerate(("cross", "slab", "cross", "cairn", "post")):
        x = -2.0 + k * 1.0
        lean = rng.uniform(-0.12, 0.12)
        if kind == "cross":
            o = b.box((x, 0.3, 0.5), (0.08, 0.06, 1.0), plate)
            o.rotation_euler = (lean, 0, 0)
            o = b.box((x, 0.3, 0.75), (0.5, 0.06, 0.08), plate)
            o.rotation_euler = (lean, 0, 0)
        elif kind == "slab":
            o = b.box((x, 0.3, 0.35), (0.5, 0.12, 0.7), st)
            o.rotation_euler = (lean, 0, 0)
        elif kind == "cairn":
            for j, s in enumerate((0.26, 0.2, 0.15, 0.1)):
                N._lump(b, (x, 0.3, j * 0.18), s, 510 + j, st, sub=2, squash=(1, 1, 0.7))
        else:
            b.line((x, 0.3, 0.0), (x, 0.3, 1.0), 0.04, b.m("post", (0.50, 0.42, 0.34)))
            b.dome((x, 0.3, 1.0), 0.17, 0.15, b.m("helmet", OLDWHITE), segs=14)
        for j in range(5):
            N._lump(b, (x - 0.25 + j * 0.12, -0.35, 0), 0.07, 520 + k * 5 + j, st, sub=2, squash=(1, 1, 0.7))
        b.box((x, -0.05, 0.02), (0.5, 0.6, 0.04), b.m("mound", (0.72, 0.56, 0.40)))
    return 1.1, 2.6


def k_axle(b):
    """A broken rover axle: a heavy bar with a diff housing, one big mesh wheel still on, the other end snapped,
    half buried."""
    d = b.m("axle", DARKM)
    b.line((-1.4, 0.0, 0.4), (1.1, 0.0, 0.18), 0.07, d)
    b.cyl((-0.1, 0.0, 0.32), 0.22, 0.3, b.m("diff", DULL), segs=12, axis="Y")
    wh = b.cyl((-1.5, 0.0, 0.48), 0.48, 0.3, b.m("tyre", (0.20, 0.20, 0.19)), segs=20, axis="X")
    wh.rotation_euler = (0, math.pi / 2, math.radians(8))
    b.cyl((-1.67, 0.0, 0.48), 0.22, 0.04, b.m("hub", DULL), segs=12, axis="X")
    b.box((1.15, 0.0, 0.17), (0.12, 0.14, 0.14), b.m("snap", (0.62, 0.40, 0.28)), rot=0.4)
    _drift(b, (0.9, 0.2, 0.0), 0.8, 0.22)
    return 1.0, 1.8


def k_pylon(b):
    """A dead beacon pylon 4 m tall: a tapered four-sided mast on a pad, its lamp housing at the top dark and
    broken, a cable hanging loose, wind-scoured paint."""
    m = b.m("pylon", (0.64, 0.60, 0.54))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.line((sx * 0.45, sy * 0.45, 0.2), (sx * 0.12, sy * 0.12, 3.8), 0.035, m)
    for k in range(6):
        z = 0.5 + k * 0.6
        w = 0.45 - (z - 0.2) / 3.6 * 0.33
        for sx, sy, ex, ey in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)):
            b.line((sx * w, sy * w, z), (ex * w, ey * w, z), 0.018, m)
    b.box((0, 0, 0.1), (1.3, 1.3, 0.2), b.m("pad", STONE))
    b.cyl((0, 0, 3.95), 0.2, 0.3, b.m("housing", DARKM), segs=12)
    b.box((0.1, -0.15, 4.0), (0.16, 0.04, 0.12), b.m("glass", (0.36, 0.30, 0.28)), rot=0.3)
    b.line((0.12, 0.12, 3.7), (0.6, -0.4, 1.4), 0.015, b.m("cable", DARKM))
    b.line((0.6, -0.4, 1.4), (0.75, -0.6, 0.02), 0.015, b.m("cable", DARKM))
    _drift(b, (-0.5, 0.6, 0.0), 0.9, 0.25)
    return 4.2, 1.0


def k_ring(b):
    """The arc of a buried habitat ring: a curved ribbed hull section 6 m long breaking out of the sand in a low
    hoop, a doorway frame on its side, sand drifted against it."""
    shell = b.m("ringshell", OLDWHITE)
    rib = b.m("rib", DULL)
    for k in range(13):
        t = k / 12.0
        a = math.pi * (0.12 + 0.76 * t)
        x = math.cos(a) * -3.2
        z = math.sin(a) * 2.2 - 0.6
        if z < 0.05:
            continue
        b.box((x, 0.0, z), (0.8, 1.6, 0.2), shell).rotation_euler = (0, -(a - math.pi / 2), 0)
        if k % 3 == 0:
            b.box((x, -0.82, z), (0.12, 0.06, 0.26), rib).rotation_euler = (0, -(a - math.pi / 2), 0)
    b.box((1.2, -0.82, 0.7), (0.9, 0.06, 1.3), b.m("door", DARKM))
    b.box((1.2, -0.84, 0.7), (1.05, 0.05, 1.45), rib)
    _drift(b, (-2.6, -0.2, 0.0), 1.2, 0.4)
    _drift(b, (2.7, 0.3, 0.0), 1.1, 0.35)
    _drift(b, (0.0, 1.1, 0.0), 1.6, 0.3)
    return 1.7, 3.4


def k_marker(b):
    """A colony marker pillar: a 2.2 m stone pillar on a stepped base, a metal plaque scoured smooth, a ring of
    small stones someone laid round it later."""
    st = b.m("pillar", (0.70, 0.64, 0.56))
    b.box((0, 0, 0.1), (1.2, 1.2, 0.2), st)
    b.box((0, 0, 0.27), (0.9, 0.9, 0.16), st)
    b.box((0, 0, 1.3), (0.5, 0.5, 1.9), st)
    b.box((0, 0, 2.3), (0.6, 0.6, 0.12), st)
    b.box((0, -0.26, 1.45), (0.36, 0.02, 0.5), b.m("plaque", (0.56, 0.50, 0.38)))
    g = b.m("engrave", (0.34, 0.30, 0.24))
    for k in range(5):
        b.box((0, -0.275, 1.6 - k * 0.08), (0.26 - (k % 2) * 0.06, 0.01, 0.02), g)
    for k in range(14):
        a = k * 2 * math.pi / 14
        N._lump(b, (math.cos(a) * 1.0, math.sin(a) * 1.0, 0), 0.08, 560 + k, b.m("ringstone", STONE), sub=2,
                squash=(1, 1, 0.7))
    return 2.4, 1.1


RELICS = {
    "rel_hatch": (k_hatch, ["salvage", "lore", "clue"], 4.0, 3.4),
    "rel_mast": (k_mast, ["salvage", "lore"], 8.4, 2.6),
    "rel_condenser": (k_condenser, ["water", "salvage", "lore"], 2.4, 2.2),
    "rel_graves": (k_graves, ["lore", "clue"], 5.2, 1.6),
    "rel_axle": (k_axle, ["salvage"], 3.6, 1.4),
    "rel_pylon": (k_pylon, ["salvage", "lore", "landmark"], 2.0, 2.0),
    "rel_ring": (k_ring, ["lore", "cover", "landmark"], 7.4, 3.6),
    "rel_marker": (k_marker, ["lore", "clue"], 2.4, 2.4),
}
T.KINDS.update(RELICS)


if __name__ == "__main__":
    T.main()
