"""V3 world round 12: canyon details for the foot of the north wall and the butte faces (the walls that face the
camera). A rock shelter under an overhang with a sooty roof and a low stone wall, a pecked glyph panel on a flat
face, a seep where water weeps down dark rock into a little fern pool, a fallen slab broken in two, a talus fan of
mixed blocks, a rock window through a thin fin, a raptor's stick nest on a rock pillar, an old pole ladder up a
rock step.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north. Faces
that matter look south / west (towards the camera).

    blender -b --python canyon.py -- <cells dir> cny_shelter,... --cells      (Grigor's PC)
    python3 blender/pixel_town/canyon.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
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
DARK = (0.30, 0.24, 0.20)
SOOT = (0.16, 0.13, 0.12)
WET = (0.34, 0.27, 0.23)
FERN = (0.30, 0.46, 0.28)
MOSS = (0.38, 0.48, 0.30)
WOOD = (0.50, 0.40, 0.30)
STICK = (0.52, 0.44, 0.34)
GLYPH = (0.84, 0.72, 0.56)


def _talus(b, rng, n, x0, x1, y0, y1, seed, smin=0.12, smax=0.4):
    for k in range(n):
        N._lump(b, (rng.uniform(x0, x1), rng.uniform(y0, y1), 0), rng.uniform(smin, smax), seed + k, b.m("talus", SANDST),
                sub=2, squash=(1, 1, 0.7))


def k_shelter(b):
    """A rock shelter 6 m wide: a block of sandstone with a deep overhang open to the south, its roof black with old
    soot, a low dry-stone wall across half the mouth, a ring of hearth stones inside."""
    st = N._strata(b)
    N._lump(b, (0.0, 1.4, 0.0), 1.9, 301, st, squash=(1.6, 0.8, 1.2), rough=0.12)
    roof = N._lump(b, (0.0, 0.2, 2.1), 1.5, 302, st, squash=(2.1, 1.0, 0.45), rough=0.1)
    roof.location.z = 2.15
    b.box((0.0, 0.35, 2.12), (4.6, 1.9, 0.06), b.m("soot", SOOT))
    for x in (-2.7, 2.7):
        N._lump(b, (x, 0.5, 0.0), 0.9, 303 + int(x), st, squash=(0.8, 1.1, 1.25), rough=0.14)
    rng = random.Random(305)
    for k in range(9):
        x = -1.8 + k * 0.28
        N._lump(b, (x, -0.6, 0.0), 0.17, 306 + k, b.m("wallstone", (0.70, 0.58, 0.46)), sub=2, squash=(1.0, 1.1, 0.75))
        N._lump(b, (x + 0.14, -0.6, 0.2), 0.15, 340 + k, b.m("wallstone2", (0.58, 0.48, 0.40)), sub=2, squash=(1.0, 1.1, 0.75))
    for k in range(7):
        a = k * 2 * math.pi / 7
        N._lump(b, (0.9 + math.cos(a) * 0.38, 0.4 + math.sin(a) * 0.38, 0), 0.09, 310 + k, b.m("hearth", (0.44, 0.40, 0.36)),
                sub=2, squash=(1, 1, 0.7))
    b.cyl((0.9, 0.4, 0.01), 0.3, 0.02, b.m("ash", (0.34, 0.32, 0.30)), segs=12)
    _talus(b, rng, 8, -3.2, 3.2, -1.6, -0.9, 320)
    return 3.0, 3.0


def k_panel(b):
    """A glyph panel: a flat smoothed sandstone face 4 m wide, dark desert varnish pecked through to pale rock in
    spirals, figures with raised arms, a long line of dots and a ringed sun."""
    st = N._strata(b)
    face = b.box((0.0, 0.35, 1.3), (4.0, 0.7, 2.5), st)
    face.rotation_euler = (math.radians(-6), 0, 0)
    N._lump(b, (0.0, 1.0, 0.0), 1.6, 333, st, squash=(1.5, 0.7, 1.05), rough=0.12)
    for x, s2, sd in ((-2.3, 0.95, 334), (2.3, 1.05, 335)):
        N._lump(b, (x, 0.5, 0.0), s2, sd, st, squash=(0.7, 0.9, 1.4), rough=0.14)
    N._lump(b, (0.2, 0.6, 2.2), 1.0, 336, st, squash=(2.0, 0.8, 0.5), rough=0.12)
    b.box((0.0, -0.005, 1.25), (3.6, 0.02, 1.9), b.m("varnish", (0.36, 0.26, 0.20)))
    g = b.m("glyph", GLYPH)
    y = -0.03
    for k in range(18):        # a spiral of pecked dots
        a = k * 0.62
        r = 0.05 + k * 0.018
        b.box((-1.1 + math.cos(a) * r, y, 1.55 + math.sin(a) * r), (0.05, 0.02, 0.05), g)
    for fx in (-0.2, 0.25, 0.65):   # figures with raised arms
        b.box((fx, y, 1.15), (0.06, 0.02, 0.42), g)
        b.box((fx, y, 1.42), (0.1, 0.02, 0.1), g)
        b.box((fx - 0.12, y, 1.32), (0.2, 0.02, 0.04), g, rot=0.0).rotation_euler = (0, math.radians(40), 0)
        b.box((fx + 0.12, y, 1.32), (0.2, 0.02, 0.04), g).rotation_euler = (0, math.radians(-40), 0)
        b.box((fx - 0.06, y, 0.88), (0.04, 0.02, 0.18), g)
        b.box((fx + 0.06, y, 0.88), (0.04, 0.02, 0.18), g)
    for k in range(12):
        b.box((-1.5 + k * 0.26, y, 0.55), (0.06, 0.02, 0.06), g)
    for k in range(10):
        a = k * 2 * math.pi / 10
        b.box((1.35 + math.cos(a) * 0.3, y, 1.75 + math.sin(a) * 0.3), (0.07, 0.02, 0.07), g, rot=0.0)
    b.box((1.35, y, 1.75), (0.14, 0.02, 0.14), g)
    rng = random.Random(330)
    _talus(b, rng, 7, -2.2, 2.2, -0.7, -0.2, 331, 0.1, 0.3)
    return 2.7, 2.2


def k_seep(b):
    """A seep: water weeping out of a bedding line on a dark rock step, a wet streak, moss and ferns, a small clear
    pool in a stone basin at its foot."""
    st = N._strata(b)
    N._lump(b, (0.0, 0.9, 0.0), 1.5, 340, st, squash=(1.5, 0.7, 1.2), rough=0.1)
    b.box((0.1, 0.02, 1.1), (0.7, 0.04, 1.9), b.m("wet", WET))
    b.box((0.1, -0.01, 2.0), (1.6, 0.04, 0.12), b.m("moss", MOSS))
    b.cyl((0.1, -0.6, 0.02), 0.85, 0.06, b.m("basin", (0.50, 0.42, 0.36)), segs=18)
    b.cyl((0.1, -0.6, 0.05), 0.7, 0.03, b.m("pool", (0.22, 0.34, 0.38)), segs=18)
    rng = random.Random(341)
    fern = b.m("fern", FERN)
    for k in range(14):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.8, 1.3)
        x, y = 0.1 + math.cos(a) * r, -0.6 + math.sin(a) * r * 0.8
        if y > 0.3:
            continue
        for j in range(4):
            aa = j * 1.57 + rng.uniform(-0.3, 0.3)
            b.line((x, y, 0.0), (x + math.cos(aa) * 0.35, y + math.sin(aa) * 0.35, 0.28), 0.035, fern)
    for k in range(5):
        b.line((-0.8 + k * 0.4, 0.15, 1.95), (-0.85 + k * 0.4, 0.05, 1.6), 0.03, fern)
    _talus(b, rng, 5, -1.8, 1.8, -1.6, -1.0, 350, 0.1, 0.25)
    return 2.4, 2.0


def k_fallslab(b):
    """A slab that fell off the wall and broke in two: two thick tilted pieces with fresh pale faces where they
    split, chips round them."""
    st = N._strata(b)
    a = b.box((-1.2, 0.0, 0.45), (2.4, 1.6, 0.7), st)
    a.rotation_euler = (math.radians(4), math.radians(-14), math.radians(8))
    c = b.box((1.3, -0.2, 0.55), (2.0, 1.5, 0.7), st)
    c.rotation_euler = (math.radians(-6), math.radians(22), math.radians(-12))
    b.box((0.1, -0.1, 0.5), (0.06, 1.4, 0.6), b.m("fresh", (0.86, 0.72, 0.56)), rot=0.1)
    rng = random.Random(360)
    _talus(b, rng, 12, -2.8, 2.8, -1.4, 1.2, 361, 0.08, 0.22)
    return 1.3, 2.6


def k_talusfan(b):
    """A talus fan: a spill of mixed blocks, big at the toe, small near the top where it meets the wall."""
    rng = random.Random(370)
    st = N._strata(b)
    for k in range(26):
        y = rng.uniform(-2.0, 2.0)
        w = 2.6 * (1.0 - (y + 2.0) / 5.0)
        x = rng.uniform(-w, w)
        s = 0.18 + 0.55 * (1.0 - (y + 2.0) / 4.0) * rng.uniform(0.5, 1.0)
        N._lump(b, (x, y, (y + 2.0) * 0.3), s, 371 + k, st if k % 3 == 0 else b.m("talus", SANDST), sub=2,
                squash=(1, 1, 0.75), rough=0.2)
    return 2.2, 2.8


def k_window(b):
    """A thin sandstone fin 5 m long and 3.5 m high, running east-west, with a round window worn through it."""
    st = N._strata(b)
    for k, (x, h) in enumerate(((-2.0, 2.4), (-1.0, 3.2), (1.0, 3.3), (2.0, 2.5))):
        N._lump(b, (x, 0, 0), 0.8, 380 + k, st, squash=(0.9, 0.55, h / 1.6), rough=0.1)
    for k in range(5):
        t = k / 4.0
        N._lump(b, (-0.6 + 1.2 * t, 0, 2.5 + math.sin(t * math.pi) * 0.3), 0.45, 390 + k, st, squash=(1.0, 0.6, 0.8), rough=0.1)
    N._lump(b, (0.0, 0, 0.0), 0.5, 396, st, squash=(1.2, 0.6, 0.9), rough=0.1)
    rng = random.Random(397)
    _talus(b, rng, 6, -2.6, 2.6, -1.0, -0.5, 398, 0.1, 0.3)
    return 3.5, 2.6


def k_nestpillar(b):
    """A 3.5 m rock pillar with a raptor's stick nest on top, white streaks down its south face, a feather and
    pellets at its foot."""
    st = N._strata(b)
    z = 0.0
    for i, (r, h) in enumerate(((0.9, 1.1), (0.72, 1.0), (0.62, 0.9), (0.7, 0.6))):
        N._lump(b, (0.04 * math.sin(i * 2.1), 0.03 * math.cos(i), z), r, 400 + i, st, squash=(1.0, 0.95, h / (r * 1.1)),
                rough=0.1)
        z += h * 0.9
    m = b.m("stick", STICK)
    rng = random.Random(405)
    for k in range(40):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.3, 0.75)
        za = z + rng.uniform(0.0, 0.3)
        b.line((math.cos(a) * r, math.sin(a) * r, za), (math.cos(a + 1.2) * r * 0.8, math.sin(a + 1.2) * r * 0.8, za + 0.05),
               0.025, m, segs=4)
    b.cyl((0, 0, z + 0.28), 0.35, 0.06, b.m("nestcup", (0.40, 0.33, 0.26)), segs=12)
    w = b.m("guano", (0.92, 0.90, 0.86))
    for x in (-0.2, 0.1, 0.3):
        b.box((x, -0.62, z * 0.6), (0.06, 0.04, z * 0.6), w)
    b.box((0.7, -0.8, 0.02), (0.3, 0.04, 0.02), b.m("feather", (0.30, 0.24, 0.20)), rot=0.6)
    for k in range(4):
        b.dome((rng.uniform(-0.9, 0.9), rng.uniform(-1.0, -0.6), 0), 0.05, 0.04, b.m("pellet", (0.46, 0.42, 0.40)), segs=8)
    return z + 0.5, 1.0


def k_ladder(b):
    """A rock step 3.5 m high with an old pole ladder leaning on its south face: two bleached poles, lashed rungs,
    a rope tied off to a stake on top."""
    st = N._strata(b)
    N._lump(b, (0.0, 1.2, 0.0), 1.7, 420, st, squash=(1.5, 0.75, 1.42), rough=0.08)
    w = b.m("pole", WOOD)
    for x in (-0.28, 0.28):
        b.line((x, -0.75, 0.0), (x * 0.9, 0.15, 3.5), 0.05, w)
    for k in range(9):
        t = (k + 1) / 10.0
        y = -0.75 + 0.9 * t
        z = 3.5 * t
        b.line((-0.27, y, z), (0.27, y, z), 0.03, w)
    b.line((0.5, 1.1, 3.4), (0.5, 1.1, 3.95), 0.04, w)
    b.line((0.5, 1.1, 3.9), (0.25, 0.15, 3.45), 0.015, b.m("rope", (0.76, 0.68, 0.50)))
    rng = random.Random(425)
    _talus(b, rng, 6, -2.4, 2.4, -1.4, -0.6, 426, 0.1, 0.3)
    return 4.0, 2.4


CANYON = {
    "cny_shelter": (k_shelter, ["cover", "camp", "clue"], 6.6, 4.0),
    "cny_panel": (k_panel, ["clue", "lore"], 4.6, 1.6),
    "cny_seep": (k_seep, ["water", "clue"], 3.4, 3.2),
    "cny_fallslab": (k_fallslab, ["cover"], 5.8, 3.0),
    "cny_talusfan": (k_talusfan, ["cover"], 5.6, 4.4),
    "cny_window": (k_window, ["landmark"], 5.6, 2.2),
    "cny_nestpillar": (k_nestpillar, ["clue", "wild"], 2.0, 2.0),
    "cny_ladder": (k_ladder, ["climb"], 3.8, 3.0),
}
T.KINDS.update(CANYON)


if __name__ == "__main__":
    T.main()
