"""V3 world round 12e: Halden backyards. A wash tub on a stand with a washboard, rain barrels under a gutter run,
a small roof dish on a pole, a fowl coop with a wire run, a solar cooker dish, cable spools, a swing frame made
from pipe, a firewood stack under a sheet.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python yards.py -- <cells dir> yd_tub,... --cells      (Grigor's PC)
    python3 blender/pixel_town/yards.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
METAL = (0.54, 0.54, 0.52)
DARKM = (0.28, 0.28, 0.28)
WOOD = (0.56, 0.44, 0.32)
PLANK = (0.64, 0.52, 0.38)
BLUE = (0.30, 0.42, 0.52)
GREEN = (0.36, 0.44, 0.34)
WHITE = (0.84, 0.82, 0.76)
WATER = (0.26, 0.36, 0.40)


def k_tub(b):
    """A wash tub on a pipe stand, a washboard leaning in it, a bucket and a bar of soap on a plank shelf."""
    m = b.m("metal", METAL)
    for sx in (-0.35, 0.35):
        for sy in (-0.3, 0.3):
            b.line((sx, sy, 0.0), (sx * 0.8, sy * 0.8, 0.6), 0.02, b.m("pipe", DARKM), segs=5)
    b.cyl((0, 0, 0.78), 0.42, 0.36, m, segs=18)
    b.cyl((0, 0, 0.9), 0.38, 0.02, b.m("water", WATER), segs=18)
    wb = b.box((0.15, 0.1, 1.0), (0.32, 0.04, 0.5), b.m("board", PLANK))
    wb.rotation_euler = (math.radians(20), 0, 0.3)
    b.cyl((0.7, -0.2, 0.15), 0.14, 0.3, b.m("bucket", BLUE), segs=12)
    b.box((-0.75, 0.0, 0.5), (0.5, 0.25, 0.04), b.m("board", PLANK))
    b.box((-0.75, 0.0, 0.25), (0.04, 0.04, 0.5), b.m("pipe", DARKM))
    b.box((-0.7, 0.0, 0.55), (0.1, 0.06, 0.05), b.m("soap", WHITE))
    return 1.15, 1.0


def k_barrels(b):
    """Rain barrels: three plastic drums on a plank stand under a gutter downpipe, a tap and a puddle stain."""
    for k, c in enumerate((BLUE, (0.40, 0.36, 0.30), BLUE)):
        x = -0.65 + k * 0.65
        b.cyl((x, 0, 0.62), 0.29, 0.9, b.m("drum%d" % k, c), segs=14)
        b.cyl((x, 0, 1.08), 0.25, 0.02, b.m("lid", DARKM), segs=14)
    b.box((0, 0, 0.08), (2.0, 0.7, 0.16), b.m("stand", PLANK))
    g = b.m("gutter", METAL)
    b.line((-1.0, 0.25, 2.2), (1.0, 0.25, 2.2), 0.05, g)
    b.line((0.0, 0.25, 2.2), (0.0, 0.1, 1.15), 0.04, g)
    b.cyl((0.65, -0.3, 0.3), 0.03, 0.1, b.m("tap", DARKM), segs=8, axis="Y")
    b.cyl((0.65, -0.55, 0.005), 0.3, 0.01, b.m("damp", (0.56, 0.44, 0.34)), segs=12)
    return 2.2, 1.1


def k_dish(b):
    """A small comms dish 1 m across on a 3 m pipe pole with guy wires, its feed arm and a junction box."""
    p = b.m("pipe", DARKM)
    b.line((0, 0, 0), (0, 0, 3.0), 0.04, p)
    d = b.dome((0, -0.15, 3.0), 0.5, 0.16, b.m("dish", WHITE), segs=18)
    d.rotation_euler = (math.radians(-40), 0, math.radians(-45))
    b.line((0, -0.15, 3.0), (0.15, -0.55, 3.15), 0.012, p, segs=4)
    b.box((0, -0.06, 1.2), (0.2, 0.08, 0.26), b.m("box", (0.60, 0.60, 0.56)))
    w = b.m("wire", (0.40, 0.40, 0.40))
    for a in (0.5, 2.6, 4.7):
        b.line((0, 0, 2.6), (math.cos(a) * 1.2, math.sin(a) * 1.2, 0), 0.006, w, segs=4)
    return 3.3, 0.8


def k_coop(b):
    """A fowl coop: a raised plank hut with a tin roof and a ramp, a wire run fenced out in front, two hardy
    pale birds pecking in it and a feed tray."""
    pl = b.m("plank", PLANK)
    b.box((0, 0.6, 0.9), (1.4, 0.9, 0.9), pl)
    for sx in (-0.6, 0.6):
        for sy in (0.25, 0.95):
            b.box((sx, sy, 0.22), (0.08, 0.08, 0.44), b.m("leg", WOOD))
    roof = b.box((0, 0.6, 1.45), (1.6, 1.15, 0.04), b.m("tin", METAL))
    roof.rotation_euler = (math.radians(-12), 0, 0)
    b.box((0.1, 0.14, 0.8), (0.3, 0.02, 0.36), b.m("hole", (0.16, 0.12, 0.10)))
    ramp = b.box((0.1, -0.15, 0.35), (0.28, 0.7, 0.03), pl)
    ramp.rotation_euler = (math.radians(42), 0, 0)
    w = b.m("wire", (0.62, 0.62, 0.60))
    for x in (-0.8, 0.8):
        b.line((x, 0.15, 0.0), (x, 0.15, 0.8), 0.02, b.m("leg", WOOD), segs=4)
        b.line((x, -1.4, 0.0), (x, -1.4, 0.8), 0.02, b.m("leg", WOOD), segs=4)
    for z in (0.2, 0.45, 0.7):
        for a, c in (((-0.8, 0.15), (-0.8, -1.4)), ((0.8, 0.15), (0.8, -1.4)), ((-0.8, -1.4), (0.8, -1.4))):
            b.line((a[0], a[1], z), (c[0], c[1], z), 0.006, w, segs=3)
    bird = b.m("bird", (0.88, 0.84, 0.74))
    for bx, by, rz in ((-0.35, -0.7, 0.4), (0.35, -1.0, -0.8)):
        body = b.dome((bx, by, 0.12), 0.14, 0.18, bird, segs=10)
        body.scale = (0.14, 0.09, 0.15)
        b.dome((bx + math.cos(rz) * 0.12, by + math.sin(rz) * 0.12, 0.26), 0.05, 0.06, bird, segs=8)
        b.box((bx + math.cos(rz) * 0.17, by + math.sin(rz) * 0.17, 0.28), (0.03, 0.02, 0.02), b.m("beak", (0.80, 0.56, 0.30)))
        for lx in (-0.03, 0.03):
            b.line((bx + lx, by, 0.0), (bx + lx, by, 0.12), 0.008, b.m("legs", (0.80, 0.56, 0.30)), segs=3)
    b.box((0.0, -0.4, 0.03), (0.4, 0.15, 0.06), b.m("tray", METAL))
    return 1.5, 1.3


def k_cooker(b):
    """A solar cooker: a mirrored dish 1.4 m across tilted to the sun on a frame, a black pot at its focus."""
    d = b.dome((0, 0, 0.75), 0.7, 0.22, b.m("mirror", (0.86, 0.86, 0.84)), segs=20)
    d.rotation_euler = (math.radians(-130), 0, 0)
    f = b.m("frame", DARKM)
    for sx in (-0.45, 0.45):
        b.line((sx, 0.3, 0.0), (sx, 0.0, 0.75), 0.02, f, segs=5)
        b.line((sx, -0.3, 0.0), (sx, 0.0, 0.75), 0.02, f, segs=5)
    b.line((0, 0.1, 0.6), (0, -0.45, 0.95), 0.015, f, segs=4)
    b.cyl((0, -0.45, 0.98), 0.12, 0.16, b.m("pot", (0.12, 0.12, 0.12)), segs=12)
    return 1.3, 0.8


def k_spools(b):
    """Two big wooden cable spools, one on its side as a table with a mug on it, one on edge with cable left."""
    w = b.m("spool", PLANK)
    b.cyl((-0.6, 0, 0.05), 0.6, 0.06, w, segs=16)
    b.cyl((-0.6, 0, 0.35), 0.25, 0.55, b.m("core", WOOD), segs=12)
    b.cyl((-0.6, 0, 0.65), 0.6, 0.06, w, segs=16)
    b.cyl((-0.5, 0.1, 0.73), 0.04, 0.1, b.m("mug", BLUE), segs=8)
    for x in (0.45, 0.95):
        b.cyl((x, 0, 0.5), 0.5, 0.05, w, segs=16, axis="X")
    b.cyl((0.7, 0, 0.5), 0.32, 0.5, b.m("cable", (0.14, 0.14, 0.14)), segs=14, axis="X")
    return 1.1, 1.1


def k_swing(b):
    """A swing frame made from old pipe: an A-frame each end, a cross bar, a tyre swing on chains, scuffed ground."""
    p = b.m("pipe", (0.50, 0.30, 0.22))
    for x in (-1.1, 1.1):
        b.line((x, -0.6, 0.0), (x, 0.0, 2.2), 0.04, p)
        b.line((x, 0.6, 0.0), (x, 0.0, 2.2), 0.04, p)
    b.line((-1.15, 0, 2.2), (1.15, 0, 2.2), 0.045, p)
    ch = b.m("chain", METAL)
    for x in (-0.2, 0.2):
        b.line((x, 0, 2.2), (x * 0.6, 0, 0.62), 0.01, ch, segs=3)
    tyre = b.cyl((0, 0, 0.55), 0.3, 0.16, b.m("tyre", (0.16, 0.16, 0.16)), segs=16, axis="Y")
    b.cyl((0, 0, 0.005), 0.6, 0.01, b.m("scuff", (0.66, 0.52, 0.38)), segs=14)
    return 2.3, 1.3


def k_woodpile(b):
    """A firewood stack 2 m long between end stakes, half covered by a weighted sheet, a chopping block with an
    axe, chips round it."""
    wd = b.m("log", WOOD)
    rng = random.Random(901)
    for row in range(4):
        for k in range(7 - row):
            y = -0.15 + rng.uniform(-0.03, 0.03)
            x = -0.75 + k * 0.25 + row * 0.125
            b.cyl((x, y, 0.1 + row * 0.18), 0.1, 0.6, wd, segs=8, axis="Y")
            b.cyl((x, y - 0.3, 0.1 + row * 0.18), 0.085, 0.01, b.m("end", (0.76, 0.64, 0.48)), segs=8, axis="Y")
    for x in (-1.0, 1.0):
        b.line((x, -0.15, 0.0), (x, -0.15, 0.85), 0.03, b.m("stake", (0.42, 0.34, 0.26)), segs=5)
    sh = b.box((0.2, -0.1, 0.8), (1.3, 0.8, 0.03), b.m("sheet", GREEN))
    sh.rotation_euler = (math.radians(8), math.radians(-6), 0)
    b.cyl((1.2, -0.8, 0.22), 0.2, 0.44, wd, segs=10)
    ax = b.box((1.25, -0.8, 0.6), (0.04, 0.04, 0.5), b.m("handle", PLANK))
    ax.rotation_euler = (0, math.radians(25), 0)
    for k in range(10):
        b.box((1.2 + rng.uniform(-0.6, 0.6), -0.8 + rng.uniform(-0.5, 0.4), 0.01), (0.08, 0.03, 0.02), b.m("end", (0.76, 0.64, 0.48)),
              rot=rng.uniform(0, 3))
    return 0.9, 1.6


YARDS = {
    "yd_tub": (k_tub, ["town", "life"], 2.0, 1.2),
    "yd_barrels": (k_barrels, ["town", "water"], 2.4, 1.6),
    "yd_dish": (k_dish, ["town", "tech"], 2.6, 2.6),
    "yd_coop": (k_coop, ["town", "life", "food"], 2.0, 2.8),
    "yd_cooker": (k_cooker, ["town", "life"], 1.6, 1.6),
    "yd_spools": (k_spools, ["town", "salvage"], 2.4, 1.4),
    "yd_swing": (k_swing, ["town", "life"], 2.6, 1.6),
    "yd_woodpile": (k_woodpile, ["town", "fuel"], 2.8, 2.0),
}
T.KINDS.update(YARDS)


if __name__ == "__main__":
    T.main()
