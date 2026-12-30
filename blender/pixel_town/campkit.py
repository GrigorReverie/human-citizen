"""V3 rover camp kit (Grigor 12-24 / 12-29: "the rover to raise its mast and deploy things so it looks like I've setup
a camp ... solar panels ... basically it's a one-place station to charge like a generator").

What comes off the Burro when the crew makes camp, each thing in the stages it is put up in (bag -> half up -> up), so
nothing pops into being: crew tent, his own small tent, telescoping mast, folding solar wing, charging station, cook
tripod, stools, lantern, supply case, water cans. Brask yard look: tan canvas, graphite frames, worn orange.

Same passes and camera as the town kit (town.py), but 3.5 cm texels like the rover's close-up turns (you stand among
these) and an atlas of its own, so it can ride in its own small phone pack:

    python3 blender/pixel_town/campkit.py godot-game/game/pixel/camp [kind,kind,...]     (cloud bpy, about a minute)

Game axes: x east, y north, z up; the camera looks from the south-west, so south and west faces are seen.
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np  # noqa: F401
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402

C = T.C
T.MPP = 0.035
T.TOP_MPP = 0.06
T.RANGE = 8.0

GRAPH = (0.25, 0.26, 0.28)
DARK = (0.13, 0.13, 0.14)
ALLOY = (0.60, 0.60, 0.57)
CANVAS = (0.66, 0.57, 0.42)
CANVAS_LO = (0.55, 0.46, 0.33)
OLIVE = (0.42, 0.42, 0.32)
ORANGE = (0.80, 0.42, 0.16)
ROPE = (0.80, 0.70, 0.46)
AMBER = T.AMBER
WARM = (1.0, 0.74, 0.42)
CELLS = (0.13, 0.20, 0.36)
CELLS_HI = (0.24, 0.36, 0.56)


def quad(b, pts, m, glow=False, thick=0.03):
    """A flat sheet through 3 or 4 corners (canvas), given a little thickness so both sides draw."""
    me = bpy.data.meshes.new("q")
    me.from_pydata([tuple(p) for p in pts], [], [tuple(range(len(pts)))])
    ob = bpy.data.objects.new("q", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(m)
    mod = ob.modifiers.new("s", "SOLIDIFY")
    mod.thickness = thick
    mod.offset = 0.0
    C.attach(ob, b.root)
    if glow:
        b.glow.append(ob)
    return ob


def sag(b, a, c, d, e, m, drop=0.1, n=8, wr=0.0, seed=1):
    """Canvas between four corners a-c (one edge) and e-d (the other), sagging between them, with wrinkles."""
    rng = random.Random(seed)
    v = []
    f = []
    for j in range(n + 1):
        t = j / n
        for i in range(n + 1):
            s = i / n
            p = [(a[k] * (1 - s) + c[k] * s) * (1 - t) + (e[k] * (1 - s) + d[k] * s) * t for k in range(3)]
            p[2] -= drop * 4 * t * (1 - t) * (0.6 + 0.4 * 4 * s * (1 - s))
            if 0 < j < n and 0 < i < n:
                p[2] += rng.uniform(-wr, wr)
            v.append(p)
    for j in range(n):
        for i in range(n):
            k = j * (n + 1) + i
            f.append((k, k + 1, k + n + 2, k + n + 1))
    me = bpy.data.meshes.new("sag")
    me.from_pydata(v, [], f)
    ob = bpy.data.objects.new("sag", me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(m)
    for p in me.polygons:
        p.use_smooth = wr < 0.03
    mod = ob.modifiers.new("s", "SOLIDIFY")
    mod.thickness = 0.02
    C.attach(ob, b.root)
    return ob


def guy(b, a, c):
    b.line(a, c, 0.014, b.m("guy", ROPE), segs=3)
    b.line((c[0], c[1], 0), (c[0], c[1], 0.14), 0.025, b.m("peg", GRAPH), segs=4)


# ------------------------------------------------------------------ tents
def ridge_tent(b, L, W, H, wall, stage, awn=True):
    """Ridge along x. Door side south (seen), gables west (seen) and east."""
    x0, x1 = -L / 2, L / 2
    y0, y1 = -W / 2, W / 2
    can = b.m("canvas", CANVAS)
    lo = b.m("canvas_lo", CANVAS_LO)
    seam = b.m("seam", tuple(c * 0.72 for c in CANVAS))
    org = b.m("orange", ORANGE)
    pole = b.m("graph", GRAPH)
    if stage == 0:
        # the groundsheet spread, the long bag on it, a bundle of poles
        b.box((0, 0, 0.012), (L, W, 0.02), b.m("sheet", OLIVE))
        b.box((0, y0 + 0.05, 0.03), (L, 0.06, 0.02), b.m("hem", tuple(c * 0.7 for c in OLIVE)))
        r = 0.2 * H / 2.0 + 0.06
        b.cyl((0.1, 0.1, r), r, L * 0.52, can, segs=16, axis="X")
        for sx in (-0.18, 0.18):
            b.cyl((0.1 + sx * L, 0.1, r), r + 0.012, 0.09, org, segs=16, axis="X")
        for k in range(4):
            b.line((x0 + 0.3, y0 + 0.35 + 0.07 * k, 0.05), (x1 - 0.7, y0 + 0.3 + 0.08 * k, 0.05), 0.022, pole, segs=5)
        return
    b.box((0, 0, 0.012), (L + 0.1, W + 0.1, 0.02), b.m("sheet", OLIVE))
    if stage == 1:
        # the west end is up on its pole, the rest still hangs down to the ground in the east
        zw, ze = H, 0.28
    else:
        zw = ze = H
    ew = wall
    ee = wall if stage == 2 else 0.05
    for s in (-1, 1):
        ys = s * W / 2
        sag(b, (x0, 0, zw), (x1, 0, ze), (x1, ys * 1.04, ee), (x0, ys * 1.04, ew), can, drop=0.05 if stage == 2 else 0.22, wr=0.0 if stage == 2 else 0.035, seed=3 + s)
        if wall > 0.1:
            quad(b, [(x0, ys, 0), (x1, ys, 0), (x1, ys, ee), (x0, ys, ew)], lo)
    # west gable, with its flap
    quad(b, [(x0, y0, 0), (x0, y1, 0), (x0, y1, ew), (x0, 0, zw), (x0, y0, ew)], lo)
    if stage == 2:
        quad(b, [(x1, y0, 0), (x1, y1, 0), (x1, y1, ee), (x1, 0, ze), (x1, y0, ee)], lo)
        # the ridge and roof seams, an orange yard panel on the roof
        b.line((x0 - 0.12, 0, H + 0.01), (x1 + 0.12, 0, H + 0.01), 0.03, pole, segs=6)
        for k in range(1, 4):
            x = x0 + L * k / 4
            b.line((x, 0, H + 0.0), (x, y0 * 1.04, wall + 0.0), 0.014, seam, segs=3)
        px0, px1 = x0 + L * 0.27, x0 + L * 0.48
        def on(x, t, up=0.03):
            return (x, y0 * 1.04 * t, H + (wall - H) * t - 0.05 * 4 * t * (1 - t) * 0.8 + up)
        quad(b, [on(px0, 0.12), on(px1, 0.12), on(px1, 0.42), on(px0, 0.42)], org, thick=0.012)
        # the way in, west gable: dark, a warm lamp hanging inside, flaps tied back
        dh = H * 0.80
        dw = W * 0.24
        xw = x0 - 0.03
        quad(b, [(xw, -dw, 0.03), (xw, dw, 0.03), (xw, dw * 0.42, dh), (xw, -dw * 0.42, dh)], b.m("inside", (0.36, 0.25, 0.15)), glow=True)
        for s in (-1, 1):
            quad(b, [(xw - 0.02, s * dw, 0.03), (xw - 0.16, s * (dw + 0.2), 0.05), (xw - 0.10, s * (dw * 0.6 + 0.12), dh * 0.62), (xw - 0.02, s * dw * 0.42, dh)], can)
        b.box((xw - 0.05, 0.05, 0.10), (0.05, dw * 1.3, 0.16), b.m("bedroll", (0.55, 0.30, 0.20)))
        if awn:
            # south side rolled-up window with its glow
            for wx in (0.12, 0.34):
                quad(b, [(L * wx - 0.3, y0 - 0.03, wall * 0.35), (L * wx + 0.3, y0 - 0.03, wall * 0.35), (L * wx + 0.3, y0 - 0.03, wall * 0.85), (L * wx - 0.3, y0 - 0.03, wall * 0.85)], b.m("win", (0.50, 0.38, 0.22)), glow=True)
                b.cyl((L * wx, y0 - 0.06, wall * 0.9), 0.05, 0.66, lo, segs=8, axis="X")
    b.line((x0 - 0.04, 0, 0), (x0 - 0.04, 0, zw + 0.08), 0.035, pole, segs=6)
    for s in (-1, 1):
        guy(b, (x0, s * W / 2, ew + 0.02), (x0 - 0.5, s * (W / 2 + 0.75), 0))
        if stage == 2:
            guy(b, (x1, s * W / 2, ee), (x1 + 0.4, s * (W / 2 + 0.75), 0))
    if stage == 2 and awn:
        guy(b, (0, y0, wall), (0, y0 - 0.8, 0))
    if stage == 1:
        b.line((x1 - 0.9, y0 - 0.25, 0.04), (x1 + 0.3, y0 - 0.1, 0.04), 0.022, pole, segs=5)


def k_tent(stage):
    def fn(b):
        ridge_tent(b, 4.2, 2.8, 2.05, 0.75, stage)
        return 2.2, 1.9
    return fn


def k_bivy(stage):
    def fn(b):
        ridge_tent(b, 2.3, 1.5, 1.2, 0.12, stage, awn=False)
        return 1.4, 1.1
    return fn


# ------------------------------------------------------------------ the rover's mast (stands on her rear deck)
def k_mast(h):
    def fn(b):
        g = b.m("graph", GRAPH)
        al = b.m("alloy", ALLOY)
        n = max(1, int(round(h / 1.25)))
        for i in range(n):
            z0 = h * i / n
            z1 = h * (i + 1) / n
            r = 0.085 - 0.014 * i
            b.cyl((0, 0, (z0 + z1) / 2), r, z1 - z0, al if i % 2 else g, segs=10)
            b.cyl((0, 0, z1 - 0.03), r + 0.025, 0.07, b.m("collar", ORANGE), segs=10)
        # head: a cross bar of four work lamps, a flat scanner drum, a whip
        b.box((0, 0, h + 0.05), (0.10, 0.9, 0.08), g)
        b.box((0, 0, h + 0.05), (0.9, 0.10, 0.08), g)
        for dx, dy in ((-0.42, 0), (0.42, 0), (0, -0.42), (0, 0.42)):
            b.box((dx, dy, h - 0.05), (0.24, 0.24, 0.14), g)
            b.box((dx * 1.22, dy * 1.22, h - 0.07), (0.14 if dy else 0.05, 0.14 if dx else 0.05, 0.10), b.m("lamp", WARM), glow=True)
            b.box((dx, dy, h - 0.13), (0.18, 0.18, 0.04), b.m("lamp", WARM), glow=True)
        b.cyl((0, 0, h + 0.2), 0.17, 0.2, al, segs=14)
        b.cyl((0, 0, h + 0.31), 0.13, 0.04, g, segs=14)
        b.line((0.1, 0.1, h + 0.3), (0.1, 0.1, h + 0.95), 0.018, g, segs=4)
        return h + 1.0, 0.3
    return fn


# ------------------------------------------------------------------ power
def panel(b, c, w, h, tilt, rz=0.0):
    """One solar panel: cells in a grid inside an alloy frame, face up and to the south."""
    def add(off, s, m):
        ob = b.box((0, 0, 0), s, m)
        e = (math.radians(tilt), 0, rz)
        ob.rotation_euler = e
        from mathutils import Euler, Vector
        ob.location = Vector(c) + Euler(e).to_matrix() @ Vector(off)
        return ob
    add((0, 0, 0), (w, h, 0.05), b.m("pframe", ALLOY))
    nx, ny = 3, 4
    cw, ch = (w - 0.10) / nx, (h - 0.10) / ny
    for i in range(nx):
        for j in range(ny):
            hi = (i + j) % 3 == 0
            add((-w / 2 + 0.05 + cw * (i + 0.5), -h / 2 + 0.05 + ch * (j + 0.5), 0.03), (cw - 0.035, ch - 0.035, 0.012),
                b.m("cell_hi" if hi else "cell", CELLS_HI if hi else CELLS))


def k_solar(stage):
    def fn(b):
        g = b.m("graph", GRAPH)
        if stage == 0:
            b.box((0, 0, 0.16), (1.25, 0.42, 0.32), g)
            b.box((0, -0.22, 0.16), (1.1, 0.02, 0.08), b.m("orange", ORANGE))
            for x in (-0.35, 0.35):
                b.box((x, -0.23, 0.3), (0.12, 0.03, 0.06), b.m("alloy", ALLOY))
            return 0.35, 0.6
        xs = (0.0,) if stage == 1 else (-1.27, 0.0, 1.27)
        for x in xs:
            panel(b, (x, 0, 0.72), 1.2, 1.55, 40)
            b.line((x - 0.4, 0.45, 0.0), (x - 0.4, 0.42, 1.08), 0.03, g, segs=5)
            b.line((x + 0.4, 0.45, 0.0), (x + 0.4, 0.42, 1.08), 0.03, g, segs=5)
            b.line((x - 0.4, -0.75, 0.03), (x - 0.4, 0.5, 0.03), 0.03, g, segs=5)
            b.line((x + 0.4, -0.75, 0.03), (x + 0.4, 0.5, 0.03), 0.03, g, segs=5)
        if stage == 1:
            for s in (-1, 1):
                panel(b, (s * 0.62, 0.0, 0.76), 0.10, 1.5, 40)
        b.box((xs[-1] + 0.35, -0.95, 0.1), (0.34, 0.24, 0.2), g)
        b.box((xs[-1] + 0.35, -1.08, 0.13), (0.2, 0.02, 0.05), b.m("led", (0.42, 0.95, 0.55)), glow=True)
        return 1.3, 1.2 if stage == 1 else 1.9
    return fn


def small_lamp(b, x, y, z, lit=True):
    g = b.m("graph", GRAPH)
    b.cyl((x, y, z), 0.075, 0.05, g, segs=8)
    b.cyl((x, y, z + 0.09), 0.06, 0.14, b.m("glass", AMBER), segs=8, glow=lit)
    b.cyl((x, y, z + 0.18), 0.075, 0.04, g, segs=8)


def k_bank(b):
    """The charging station: a battery trunk on skids, its lid a shelf with lamps and cells in their cradles."""
    g = b.m("graph", GRAPH)
    tan = b.m("tan", (0.62, 0.57, 0.47))
    b.box((0, 0, 0.42), (1.25, 0.62, 0.62), tan)
    for y in (-0.24, 0.24):
        b.box((0, y, 0.06), (1.35, 0.10, 0.12), g)
    for x in (-0.6, 0.6):
        b.box((x, 0, 0.42), (0.08, 0.66, 0.66), g)
    b.box((0, 0, 0.76), (1.32, 0.68, 0.06), g)
    # front: a level bar of five lights, two sockets, the orange yard mark
    for k in range(5):
        b.box((-0.38 + k * 0.10, -0.325, 0.58), (0.07, 0.03, 0.09), b.m("led", (0.42, 0.95, 0.55)), glow=k < 4)
    for x in (0.18, 0.38):
        b.cyl((x, -0.33, 0.56), 0.065, 0.04, b.m("dark", DARK), segs=10, axis="Y")
    b.box((0, -0.32, 0.27), (0.95, 0.02, 0.12), b.m("orange", ORANGE))
    b.box((-0.635, 0, 0.5), (0.03, 0.34, 0.26), b.m("vent", DARK))
    # back board, lamps and cells on the shelf
    b.box((0, 0.27, 1.02), (1.25, 0.05, 0.48), g)
    b.box((0, 0.24, 1.06), (1.05, 0.02, 0.28), tan)
    small_lamp(b, -0.42, -0.02, 0.82)
    small_lamp(b, -0.16, -0.02, 0.82)
    for k in range(4):
        b.box((0.12 + k * 0.12, -0.05, 0.86), (0.08, 0.22, 0.14), b.m("cellbox", ALLOY))
        b.box((0.12 + k * 0.12, -0.17, 0.9), (0.05, 0.02, 0.04), b.m("led", (0.42, 0.95, 0.55)), glow=True)
    # the thick lead to the rover
    pts = [(0.62, 0.1, 0.3), (0.95, 0.0, 0.05), (1.25, 0.25, 0.04), (1.15, 0.6, 0.04)]
    for a, c in zip(pts, pts[1:]):
        b.line(a, c, 0.035, b.m("cable", DARK), segs=5)
    return 1.35, 0.8


# ------------------------------------------------------------------ fire side
def k_cook(b):
    """A three-leg cooking tripod with a lidded pot on its chain; it stands over the fire ring."""
    g = b.m("graph", GRAPH)
    top = (0, 0, 1.38)
    for k in range(3):
        a = k / 3 * 6.283 + 0.35
        b.line((math.cos(a) * 0.72, math.sin(a) * 0.72, 0), top, 0.042, g, segs=5)
    b.line(top, (0, 0, 0.95), 0.014, b.m("alloy", ALLOY), segs=3)
    b.cyl((0, 0, 0.68), 0.21, 0.30, b.m("pot", (0.36, 0.36, 0.37)), segs=16)
    b.cyl((0, 0, 0.835), 0.225, 0.04, b.m("alloy", ALLOY), segs=16)
    b.cyl((0, 0, 0.875), 0.04, 0.05, b.m("dark", DARK), segs=8)
    b.box((0, -0.2, 0.70), (0.16, 0.03, 0.05), b.m("orange", ORANGE))
    return 1.45, 0.4


def k_stool(b):
    """A folding stool: canvas seat 0.45 m up on crossed legs."""
    g = b.m("graph", GRAPH)
    for x in (-0.2, 0.2):
        b.line((x, -0.2, 0), (x, 0.2, 0.44), 0.024, g, segs=4)
        b.line((x, 0.2, 0), (x, -0.2, 0.44), 0.024, g, segs=4)
    b.box((0, 0, 0.44), (0.5, 0.44, 0.04), b.m("seat", ORANGE))
    b.box((0, -0.2, 0.42), (0.5, 0.05, 0.07), b.m("hem", tuple(c * 0.7 for c in ORANGE)))
    return 0.5, 0.3


def k_lantern(b):
    """A camp lantern hung from a crook, 1.7 m."""
    g = b.m("graph", GRAPH)
    b.line((0, 0, 0), (0, 0, 1.72), 0.052, g, segs=6)
    b.line((0, 0, 1.72), (-0.16, -0.16, 1.84), 0.04, g, segs=5)
    b.line((-0.16, -0.16, 1.84), (-0.26, -0.26, 1.74), 0.022, g, segs=4)
    x = y = -0.26
    b.cyl((x, y, 1.68), 0.10, 0.05, g, segs=10)
    b.cyl((x, y, 1.55), 0.085, 0.22, b.m("glass", AMBER), segs=10, glow=True)
    b.cyl((x, y, 1.42), 0.10, 0.05, g, segs=10)
    for k in range(3):
        a = k / 3 * 6.283 + 0.5
        b.line((0, 0, 0.3), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0), 0.036, g, segs=4)
    return 1.9, 0.25


def k_case(b):
    """The supply case, lid up: ration packs, a pan, a roll of cloth."""
    c = b.m("case", (0.40, 0.42, 0.36))
    b.box((0, 0, 0.21), (0.95, 0.58, 0.42), c)
    for x in (-0.36, 0.36):
        b.box((x, 0, 0.21), (0.06, 0.61, 0.44), b.m("graph", GRAPH))
    b.box((0, 0.33, 0.66), (0.95, 0.06, 0.50), c).rotation_euler = (math.radians(-14), 0, 0)
    b.box((0, 0.0, 0.43), (0.84, 0.48, 0.02), b.m("dark", DARK))
    cols = [(0.76, 0.66, 0.44), (0.62, 0.68, 0.50), (0.84, 0.82, 0.76), (0.76, 0.66, 0.44)]
    for k in range(4):
        b.box((-0.30 + k * 0.17, -0.04, 0.49), (0.13, 0.34, 0.11), b.m("pack%d" % (k % 3), cols[k]))
    b.cyl((0.33, 0.0, 0.5), 0.09, 0.05, b.m("alloy", ALLOY), segs=12)
    b.box((0, -0.30, 0.25), (0.24, 0.02, 0.10), b.m("orange", ORANGE))
    return 0.95, 0.55


def k_boxes(b):
    """Closed yard cases off the rack and two water cans."""
    g = b.m("graph", GRAPH)
    b.box((0, 0, 0.25), (0.9, 0.6, 0.5), b.m("tan", (0.62, 0.57, 0.47)))
    b.box((0.05, 0.02, 0.66), (0.7, 0.5, 0.32), b.m("case", (0.40, 0.42, 0.36)), rot=0.2)
    b.box((0, -0.305, 0.36), (0.9, 0.02, 0.05), g)
    b.box((0, -0.305, 0.2), (0.26, 0.02, 0.12), b.m("orange", ORANGE))
    for k, x in enumerate((-0.72, -0.98)):
        y = -0.08 - 0.14 * k
        b.box((x, y, 0.23), (0.17, 0.36, 0.44), b.m("water", (0.30, 0.44, 0.54)))
        b.box((x, y, 0.47), (0.06, 0.2, 0.05), g)
        b.cyl((x, y - 0.13, 0.48), 0.035, 0.06, b.m("alloy", ALLOY), segs=8)
    return 0.9, 0.7


def k_bundle(b):
    """The rolled tent on a shoulder (carried from the rover)."""
    b.cyl((0, 0, 0.16), 0.16, 1.25, b.m("canvas", CANVAS), segs=14, axis="X")
    for x in (-0.36, 0.36):
        b.cyl((x, 0, 0.16), 0.172, 0.08, b.m("orange", ORANGE), segs=14, axis="X")
    return 0.35, 0.5


# ------------------------------------------------------------------ the squad tent (12-30: "the camp from the rover should
# be bigger, with large enough tent for the whole squad and for them to do things there too")
SQ = {"L": 8.4, "W": 4.8, "H": 2.9, "wall": 1.8, "door": [0.7, 2.0]}      # door: middle x, width, south side
BLANKETS = [(0.46, 0.50, 0.40), (0.56, 0.34, 0.24), (0.36, 0.46, 0.54), (0.62, 0.52, 0.32), (0.44, 0.38, 0.50), (0.60, 0.42, 0.30)]


def frame_pole(b, x, g, W, H, wall, r=0.035):
    """One rib of the frame: two wall legs, two rafters."""
    for s in (-1, 1):
        b.line((x, s * W / 2, 0), (x, s * W / 2, wall), r, g, segs=6)
        b.line((x, s * W / 2, wall), (x, 0, H), r, g, segs=6)


def k_squad(stage):
    def fn(b):
        L, W, H, wall = SQ["L"], SQ["W"], SQ["H"], SQ["wall"]
        x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
        dx, dw = SQ["door"]
        can = b.m("canvas", CANVAS)
        lo = b.m("canvas_lo", CANVAS_LO)
        seam = b.m("seam", tuple(c * 0.72 for c in CANVAS))
        org = b.m("orange", ORANGE)
        g = b.m("graph", GRAPH)
        b.box((0, 0, 0.012), (L + 0.1, W + 0.1, 0.02), b.m("sheet", OLIVE))
        if stage == 0:
            b.box((0, y0 + 0.05, 0.03), (L, 0.07, 0.02), b.m("hem", tuple(c * 0.7 for c in OLIVE)))
            for k, (cx, cy) in enumerate(((-1.9, 0.5), (1.6, 0.9))):          # two long bags, a stack of ribs
                b.cyl((cx, cy, 0.27), 0.27, 2.7, can, segs=16, axis="X")
                for sx in (-0.85, 0.0, 0.85):
                    b.cyl((cx + sx, cy, 0.27), 0.285, 0.1, org, segs=16, axis="X")
            for k in range(7):
                b.line((-2.6, -0.6 - 0.12 * k, 0.05 + 0.03 * (k % 2)), (1.2, -0.75 - 0.12 * k, 0.05), 0.032, g, segs=5)
            b.box((2.8, -1.1, 0.22), (0.8, 0.5, 0.42), b.m("case", (0.40, 0.42, 0.36)))
            return 0.7, 3.0
        ribs = [x0 + L * k / 4 for k in range(5)]
        if stage == 1:
            for x in ribs:
                frame_pole(b, x, g, W, H, wall)
            for s in (-1, 1):
                b.line((x0, s * W / 2, wall), (x1, s * W / 2, wall), 0.03, g, segs=6)
            b.line((x0, 0, H), (x1, 0, H), 0.035, g, segs=6)
            # the roof is pulled over from the west, its front edge still in folds
            xe = x0 + L * 0.46
            for s in (-1, 1):
                sag(b, (x0, 0, H + 0.04), (xe, 0, H + 0.02), (xe + 0.35 * s, s * W / 2 * 1.03, wall - 0.12), (x0, s * W / 2 * 1.03, wall), can, drop=0.09, wr=0.035, seed=5 + s)
            quad(b, [(x0, y0, 0), (x0, y1, 0), (x0, y1, wall), (x0, 0, H), (x0, y0, wall)], lo)
            b.cyl((2.3, 0.6, 0.27), 0.27, 2.2, can, segs=16, axis="X")
            for s in (-1, 1):
                guy(b, (x0, s * W / 2, wall), (x0 - 0.6, s * (W / 2 + 0.8), 0))
            return H, 3.0
        # up: roof, walls, the wide way in on the south side
        for s in (-1, 1):
            for k in range(4):
                sag(b, (ribs[k], 0, H), (ribs[k + 1], 0, H), (ribs[k + 1], s * W / 2 * 1.05, wall - 0.04), (ribs[k], s * W / 2 * 1.05, wall - 0.04), can, drop=0.07, seed=11 + k)
        for x in ribs:
            b.line((x, 0, H + 0.015), (x, y0 * 1.05, wall - 0.02), 0.02, seam, segs=4)
        b.line((x0 - 0.12, 0, H + 0.02), (x1 + 0.12, 0, H + 0.02), 0.035, g, segs=6)
        quad(b, [(x0, y1, 0), (x1, y1, 0), (x1, y1, wall), (x0, y1, wall)], lo)
        for a, c in ((x0, dx - dw / 2), (dx + dw / 2, x1)):
            quad(b, [(a, y0, 0), (c, y0, 0), (c, y0, wall), (a, y0, wall)], lo)
        for x in (x0, x1):
            quad(b, [(x, y0, 0), (x, y1, 0), (x, y1, wall), (x, 0, H), (x, y0, wall)], lo)
        warm = b.m("inside", (0.38, 0.27, 0.16))
        quad(b, [(dx - dw / 2, y0 + 0.02, 0.03), (dx + dw / 2, y0 + 0.02, 0.03), (dx + dw / 2, y0 + 0.02, wall - 0.05), (dx - dw / 2, y0 + 0.02, wall - 0.05)], warm, glow=True)
        for s in (-1, 1):                                                      # flaps tied back
            xx = dx + s * dw / 2
            quad(b, [(xx - s * 0.02, y0 - 0.05, 0.03), (xx + s * 0.34, y0 - 0.10, 0.03), (xx + s * 0.20, y0 - 0.12, 1.0), (xx - s * 0.26, y0 - 0.07, wall - 0.05)], can)
        # a short stiff porch over the way in
        py = y0 - 0.75
        quad(b, [(dx - dw / 2 - 0.25, y0, wall + 0.05), (dx + dw / 2 + 0.25, y0, wall + 0.05), (dx + dw / 2 + 0.25, py, wall + 0.16), (dx - dw / 2 - 0.25, py, wall + 0.16)], can)
        for s in (-1, 1):
            b.line((dx + s * (dw / 2 + 0.2), py + 0.03, 0), (dx + s * (dw / 2 + 0.2), py + 0.03, wall + 0.16), 0.03, g, segs=6)
        b.box((dx, y0 - 0.4, 0.02), (dw * 0.8, 0.7, 0.03), b.m("mat", (0.45, 0.33, 0.24)))
        for wx in (-3.1, -1.5, 3.0):                                          # rolled-up windows
            quad(b, [(wx - 0.42, y0 - 0.03, 0.85), (wx + 0.42, y0 - 0.03, 0.85), (wx + 0.42, y0 - 0.03, 1.4), (wx - 0.42, y0 - 0.03, 1.4)], b.m("win", (0.50, 0.38, 0.22)), glow=True)
            b.cyl((wx, y0 - 0.07, 1.47), 0.06, 0.92, lo, segs=8, axis="X")
        quad(b, [(x0 - 0.03, -0.42, 0.85), (x0 - 0.03, 0.42, 0.85), (x0 - 0.03, 0.42, 1.4), (x0 - 0.03, -0.42, 1.4)], b.m("win", (0.50, 0.38, 0.22)), glow=True)
        b.cyl((x0 - 0.07, 0, 1.47), 0.06, 0.92, lo, segs=8, axis="Y")

        def on(x, t, up=0.03):
            return (x, y0 * 1.05 * t, H + (wall - H) * t - 0.07 * 4 * t * (1 - t) * 0.8 + up)
        quad(b, [on(ribs[1] + 0.35, 0.18), on(ribs[2] - 0.35, 0.18), on(ribs[2] - 0.35, 0.62), on(ribs[1] + 0.35, 0.62)], org, thick=0.012)
        b.cyl((x1 - 0.9, 0.9, H - 0.1), 0.08, 1.0, b.m("pipe", DARK), segs=10)    # the stove's pipe
        b.cyl((x1 - 0.9, 0.9, H + 0.42), 0.13, 0.05, b.m("pipe", DARK), segs=10)
        for x in (x0, ribs[2], x1):
            guy(b, (x, y0, wall), (x + (-0.5 if x == x0 else 0.5 if x == x1 else -0.9), y0 - 0.95, 0))
            guy(b, (x, y1, wall), (x + (-0.5 if x == x0 else 0.5 if x == x1 else 0), y1 + 0.95, 0))
        return H + 0.5, 3.0
    return fn


def cot(b, x, y, along, col, k):
    """A folding cot, 2 m by 0.72, canvas at 0.42 m, blanket and pillow; the head to the north (or the west)."""
    g = b.m("graph", GRAPH)
    lx, ly = (2.0, 0.72) if along == "X" else (0.72, 2.0)
    b.box((x, y, 0.40), (lx, ly, 0.05), b.m("cotcloth", (0.60, 0.56, 0.45)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.line((x + sx * lx * 0.44, y + sy * ly * 0.44, 0), (x + sx * lx * 0.44, y + sy * ly * 0.44, 0.4), 0.022, g, segs=4)
    m = b.m("blanket%d" % k, col)
    dk = b.m("blanketlo%d" % k, tuple(c * 0.75 for c in col))
    pil = b.m("pillow", (0.80, 0.77, 0.68))
    if along == "X":
        b.box((x + 0.28, y, 0.455), (1.4, 0.70, 0.06), m)
        b.box((x - 0.38, y, 0.47), (0.14, 0.71, 0.06), dk)
        b.box((x - 0.78, y, 0.48), (0.34, 0.5, 0.10), pil)
        b.blocks.append([round(x - 1.0, 2), round(y - 0.36, 2), round(x + 1.0, 2), round(y + 0.36, 2)])
    else:
        b.box((x, y - 0.28, 0.455), (0.70, 1.4, 0.06), m)
        b.box((x, y + 0.38, 0.47), (0.71, 0.14, 0.06), dk)
        b.box((x, y + 0.78, 0.48), (0.5, 0.34, 0.10), pil)
        b.blocks.append([round(x - 0.36, 2), round(y - 1.0, 2), round(x + 0.36, 2), round(y + 1.0, 2)])


def hang_lamp(b, x, y, z):
    g = b.m("graph", GRAPH)
    b.cyl((x, y, z + 0.14), 0.09, 0.04, g, segs=10)
    b.cyl((x, y, z), 0.075, 0.22, b.m("glass", AMBER), segs=10, glow=True)
    b.cyl((x, y, z - 0.13), 0.09, 0.04, g, segs=10)
    b.lamps.append([round(x, 2), round(y - 1.3, 2), round(z + 0.1, 2), 0.85])      # (its light stands out in the room: beside the wall it lit the sand outside)


COTS = [(-3.62, 1.2), (-2.46, 1.2), (-1.30, 1.2), (-0.14, 1.2), (1.02, 1.2)]
COT_W = (-2.9, -1.75)


def in_squad(b, s):
    """Six cots, a map table with its stools, the stove, a shelf of stores and a medical case, two lamps on the ridge."""
    L, W, H, wall = SQ["L"], SQ["W"], SQ["H"], SQ["wall"]
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    dx, dw = SQ["door"]
    g = b.m("graph", GRAPH)
    lo = b.m("canvas_in", tuple(c * 1.08 for c in CANVAS_LO))
    hem = b.m("canvas_lo", CANVAS_LO)
    b.box((0, 0, 0.012), (L, W, 0.024), b.m("sheet", OLIVE))
    for k in range(1, 7):
        b.box((x0 + L * k / 7, 0, 0.026), (0.03, W - 0.1, 0.006), b.m("sheetseam", tuple(c * 0.85 for c in OLIVE)))
    # far walls whole, near walls cut to a low hem
    quad(b, [(x0, y1, 0), (x1, y1, 0), (x1, y1, wall), (x0, y1, wall)], lo)
    quad(b, [(x1, y0, 0), (x1, y1, 0), (x1, y1, wall), (x1, 0, H), (x1, y0, wall)], lo)
    for a, c in ((x0, dx - dw / 2), (dx + dw / 2, x1)):
        b.box(((a + c) / 2, y0, 0.15), (c - a, 0.05, 0.30), hem)
        b.cyl(((a + c) / 2, y0, 0.32), 0.05, c - a, b.m("canvas", CANVAS), segs=8, axis="X")
    b.box((x0, 0, 0.15), (0.05, W, 0.30), hem)
    b.cyl((x0, 0, 0.32), 0.05, W, b.m("canvas", CANVAS), segs=8, axis="Y")
    for k in range(5):
        x = x0 + L * k / 4
        b.line((x, y1 - 0.04, 0), (x, y1 - 0.04, wall), 0.035, g, segs=6)
    for y in (y0, y1):
        b.line((x1 - 0.04, y, 0), (x1 - 0.04, y, wall), 0.035, g, segs=6)
        b.line((x1 - 0.04, y, wall), (x1 - 0.04, 0, H), 0.035, g, segs=6)
    for k, (x, y) in enumerate(COTS):
        cot(b, x, y, "Y", BLANKETS[k], k)
        b.box((x + 0.02, y1 - 0.12, 1.25), (0.34, 0.14, 0.30), b.m("roll%d" % (k % 2), [(0.40, 0.42, 0.36), (0.62, 0.57, 0.47)][k % 2]))    # their bag on the wall
    cot(b, COT_W[0], COT_W[1], "X", BLANKETS[5], 5)
    # the map table
    tx, ty = 2.75, -0.75
    b.box((tx, ty, 0.74), (1.5, 0.85, 0.05), b.m("tabletop", (0.58, 0.48, 0.34)))
    for sx in (-0.65, 0.65):
        for sy in (-0.34, 0.34):
            b.line((tx + sx, ty + sy, 0), (tx + sx, ty + sy, 0.72), 0.028, g, segs=4)
    b.box((tx - 0.12, ty, 0.775), (0.95, 0.62, 0.012), b.m("map", (0.84, 0.78, 0.60)))
    for a, c in (((-0.5, 0.1), (0.0, -0.12)), ((0.0, -0.12), (0.28, 0.2)), ((-0.3, -0.25), (-0.1, 0.24))):
        b.line((tx - 0.12 + a[0] * 0.8, ty + a[1], 0.785), (tx - 0.12 + c[0] * 0.8, ty + c[1], 0.785), 0.012, b.m("mapline", (0.45, 0.36, 0.30)), segs=3)
    b.cyl((tx + 0.55, ty + 0.2, 0.84), 0.05, 0.13, b.m("mug", ORANGE), segs=10)
    small_lamp(b, tx + 0.55, ty - 0.2, 0.79)
    b.lamps.append([round(tx + 0.5, 2), round(ty - 0.4, 2), 1.1, 0.8])
    b.blocks.append([tx - 0.75, ty - 0.42, tx + 0.75, ty + 0.42])
    # the stove in the far corner, its pipe up through the roof
    sx, sy = x1 - 0.9, 0.9
    b.cyl((sx, sy, 0.42), 0.26, 0.62, b.m("stove", (0.24, 0.23, 0.23)), segs=14)
    b.cyl((sx, sy, 0.75), 0.29, 0.05, g, segs=14)
    b.box((sx - 0.16, sy - 0.21, 0.42), (0.2, 0.08, 0.2), b.m("fire", (1.0, 0.55, 0.2)), glow=True, rot=-0.75)
    b.cyl((sx + 0.05, sy + 0.05, 1.5), 0.07, 1.5, b.m("pipe", DARK), segs=10)
    b.blocks.append([round(sx - 0.3, 2), round(sy - 0.3, 2), round(sx + 0.3, 2), round(sy + 0.3, 2)])
    # stores along the north-east wall
    b.box((2.35, y1 - 0.32, 0.25), (0.9, 0.5, 0.5), b.m("tan", (0.62, 0.57, 0.47)))
    b.box((2.4, y1 - 0.32, 0.64), (0.6, 0.42, 0.28), b.m("med", (0.82, 0.82, 0.78)))
    b.box((2.4, y1 - 0.54, 0.64), (0.06, 0.02, 0.18), b.m("cross", (0.75, 0.22, 0.18)))
    b.box((2.4, y1 - 0.54, 0.64), (0.18, 0.02, 0.06), b.m("cross", (0.75, 0.22, 0.18)))
    b.blocks.append([1.85, round(y1 - 0.6, 2), 2.85, y1])
    b.box((-0.35, -0.62, 0.03), (2.2, 1.3, 0.012), b.m("rug", (0.52, 0.26, 0.20)))
    b.box((-0.35, -0.62, 0.037), (1.9, 1.0, 0.012), b.m("rug2", (0.66, 0.42, 0.26)))
    for x in (x0 + L * 0.25, x0 + L * 0.75):          # lamps on an arm from the wall's posts
        b.line((x, y1 - 0.04, 1.72), (x, y1 - 0.34, 1.72), 0.02, g, segs=4)
        hang_lamp(b, x, y1 - 0.34, 1.52)
    s["cots"] = [[x, y, 90] for x, y in COTS] + [[COT_W[0], COT_W[1], 180]]
    s["table"] = [[tx - 0.35, ty + 0.75, -90], [tx - 0.35, ty - 0.75, 90]]


# ------------------------------------------------------------------ things to do round the camp
def k_table(b):
    """A folding table with a hand of cards laid out, two mugs and a small lamp."""
    g = b.m("graph", GRAPH)
    b.box((0, 0, 0.70), (1.35, 0.8, 0.05), b.m("tabletop", (0.58, 0.48, 0.34)))
    b.box((0, -0.40, 0.69), (1.35, 0.02, 0.06), b.m("tabedge", (0.42, 0.34, 0.24)))
    for sx in (-0.55, 0.55):
        b.line((sx, -0.34, 0), (sx, 0.34, 0.68), 0.028, g, segs=4)
        b.line((sx, 0.34, 0), (sx, -0.34, 0.68), 0.028, g, segs=4)
    pale = b.m("card", (0.90, 0.88, 0.80))
    for k, (x, y, r) in enumerate(((-0.38, 0.02, 0.3), (-0.28, 0.05, 0.1), (-0.18, 0.04, -0.2), (0.24, -0.05, 0.2), (0.34, -0.02, -0.1), (0.02, 0.16, 0.5), (0.05, -0.2, 0.0))):
        b.box((x, y, 0.735), (0.08, 0.12, 0.012), pale if k % 3 else b.m("cardred", (0.70, 0.28, 0.22)), rot=r)
    for x, y in ((-0.52, -0.2), (0.5, 0.22)):
        b.cyl((x, y, 0.79), 0.05, 0.12, b.m("mug", (0.50, 0.56, 0.58)), segs=10)
    small_lamp(b, 0.0, 0.28, 0.74)
    return 1.0, 0.7


def k_bench(b):
    """Odile's work bench off the rover: a vice, a stripped pump, tools on a roll, a lamp on an arm."""
    g = b.m("graph", GRAPH)
    al = b.m("alloy", ALLOY)
    b.box((0, 0, 0.84), (1.7, 0.7, 0.07), b.m("benchtop", (0.52, 0.42, 0.30)))
    b.box((0, 0.05, 0.36), (1.45, 0.5, 0.36), b.m("tan", (0.62, 0.57, 0.47)))
    for i in range(3):
        b.box((-0.48 + i * 0.48, -0.21, 0.36), (0.42, 0.03, 0.28), b.m("drawer", (0.50, 0.46, 0.38)))
        b.box((-0.48 + i * 0.48, -0.235, 0.42), (0.16, 0.02, 0.04), g)
    for sx in (-0.78, 0.78):
        for sy in (-0.3, 0.3):
            b.box((sx, sy, 0.41), (0.07, 0.07, 0.82), g)
    b.box((-0.6, -0.14, 0.95), (0.2, 0.26, 0.14), b.m("vice", (0.30, 0.42, 0.50)))
    b.cyl((-0.6, -0.33, 0.95), 0.025, 0.2, al, segs=6, axis="Y")
    b.cyl((0.02, 0.05, 0.98), 0.13, 0.3, al, segs=14, axis="X")
    b.cyl((0.22, 0.05, 0.98), 0.17, 0.06, b.m("orange", ORANGE), segs=14, axis="X")
    b.box((0.55, -0.12, 0.885), (0.44, 0.34, 0.015), b.m("toolroll", (0.40, 0.30, 0.22)))
    for k in range(4):
        b.box((0.41 + k * 0.09, -0.12, 0.90), (0.03, 0.24 - 0.03 * k, 0.02), al)
    b.line((0.78, 0.3, 0.87), (0.62, 0.28, 1.45), 0.02, g, segs=5)
    b.line((0.62, 0.28, 1.45), (0.36, 0.1, 1.40), 0.02, g, segs=5)
    b.cyl((0.34, 0.09, 1.36), 0.09, 0.09, b.m("glass", AMBER), segs=10, glow=True)
    return 1.5, 0.8


def k_line(b):
    """The washing line: two poles, a rope, shirts, a towel and socks."""
    g = b.m("graph", GRAPH)
    rope = b.m("guy", ROPE)
    a, c = -1.6, 1.6
    for x in (a, c):
        b.line((x, 0, 0), (x, 0, 1.75), 0.035, g, segs=6)
        guy(b, (x, 0, 1.7), (x + (-0.6 if x < 0 else 0.6), 0, 0))
    pts = [(a + (c - a) * k / 8, 0, 1.70 - 0.14 * 4 * (k / 8) * (1 - k / 8)) for k in range(9)]
    for p, q in zip(pts, pts[1:]):
        b.line(p, q, 0.012, rope, segs=3)
    for x, w, h, col in ((-1.15, 0.5, 0.62, (0.46, 0.55, 0.60)), (-0.45, 0.42, 0.8, (0.86, 0.80, 0.68)), (0.22, 0.52, 0.62, (0.70, 0.40, 0.24)), (0.82, 0.14, 0.32, (0.80, 0.78, 0.70)), (1.06, 0.14, 0.32, (0.80, 0.78, 0.70))):
        m = b.m("cloth%d" % int(x * 100), col)
        t = (x - a) / (c - a)
        z = 1.70 - 0.14 * 4 * t * (1 - t)
        sag(b, (x - w / 2, 0, z), (x + w / 2, 0, z), (x + w / 2 * 0.94, -0.05, z - h), (x - w / 2 * 0.94, -0.03, z - h), m, drop=0.02, wr=0.015, seed=int(x * 50) + 90)
        if w > 0.45:                      # sleeves
            for s in (-1, 1):
                quad(b, [(x + s * w / 2, 0, z), (x + s * (w / 2 + 0.17), 0, z - 0.34), (x + s * (w / 2 + 0.04), 0, z - 0.38), (x + s * w / 2, 0, z - 0.2)], m)
    return 1.8, 0.4


def k_scope(b):
    """A brass-ringed telescope on its tripod, pointed at the sky."""
    g = b.m("graph", GRAPH)
    for k in range(3):
        a = k / 3 * 6.283 + 0.3
        b.line((math.cos(a) * 0.42, math.sin(a) * 0.42, 0), (0, 0, 1.12), 0.032, g, segs=5)
    from mathutils import Vector
    d = Vector((0.75, -0.1, 0.5)).normalized()
    m = Vector((0, 0, 1.2))
    b.line(m - d * 0.42, m + d * 0.5, 0.075, b.m("tube", (0.78, 0.76, 0.70)), segs=12)
    b.line(m + d * 0.42, m + d * 0.56, 0.095, b.m("brass", (0.76, 0.56, 0.26)), segs=12)
    b.line(m - d * 0.56, m - d * 0.40, 0.04, b.m("dark", DARK), segs=10)
    return 1.7, 0.45


SLEEPERS = [((0.78, 0.56, 0.42), (0.30, 0.19, 0.12)), ((0.84, 0.62, 0.48), (0.46, 0.22, 0.12)), ((0.70, 0.48, 0.34), (0.16, 0.11, 0.09)),
            ((0.34, 0.22, 0.15), (0.07, 0.06, 0.06)), ((0.80, 0.60, 0.46), (0.10, 0.09, 0.10))]      # Rook, Mira, Odile, Sefu, Kaia


def k_sleep(k):
    """Somebody asleep on their cot, tucked in under its blanket: the hump of them, a head on the pillow, one arm out."""
    def fn(b):
        skin, hair = SLEEPERS[k]
        m = b.m("blanket", BLANKETS[k])
        rng = random.Random(40 + k)
        side = -1 if k % 2 else 1
        v, f = [], []
        nx, ny = 10, 22
        for j in range(ny + 1):
            t = j / ny
            y = -0.99 + 1.50 * t                       # feet to chin
            wide = 0.16 + 0.12 * math.sin(min(1.0, t * 1.15) * math.pi * 0.75) + (0.05 if t < 0.1 else 0)
            tall = (0.17 if t < 0.12 else 0.12 + 0.13 * t ** 0.8) * (1.0 if t < 0.97 else 0.8)
            mid = side * 0.05 * math.sin(t * 3.4)
            for i in range(nx + 1):
                x = -0.365 + 0.73 * i / nx
                d = (x - mid) / wide
                z = 0.492 + tall * math.exp(-d * d * 1.1) + rng.uniform(-0.007, 0.007)
                if i in (0, nx):
                    z = 0.40
                v.append((x, y, z))
        for j in range(ny):
            for i in range(nx):
                q = j * (nx + 1) + i
                f.append((q, q + 1, q + nx + 2, q + nx + 1))
        me = bpy.data.meshes.new("hump")
        me.from_pydata(v, [], f)
        for p in me.polygons:
            p.use_smooth = True
        ob = bpy.data.objects.new("hump", me)
        bpy.context.collection.objects.link(ob)
        ob.data.materials.append(m)
        b.box((0.0, 0.78, 0.48), (0.51, 0.35, 0.11), b.m("pillow", (0.80, 0.77, 0.68)))
        hx = side * 0.05

        def ball(c, r, mm):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=c)
            o = bpy.context.object
            o.scale = r
            o.data.materials.append(mm)
            for p in o.data.polygons:
                p.use_smooth = True
        ball((hx, 0.70, 0.60), (0.085, 0.115, 0.10), b.m("skin", skin))
        ball((hx - side * 0.01, 0.755, 0.615), (0.10, 0.10, 0.10), b.m("hair", hair))
        b.line((side * 0.22, 0.46, 0.60), (side * 0.27, 0.24, 0.58), 0.045, b.m("sleeve", tuple(c * 0.6 + 0.2 for c in BLANKETS[k])), segs=8)
        b.line((side * 0.27, 0.24, 0.58), (side * 0.12, 0.12, 0.66), 0.04, b.m("skin", skin), segs=8)
        return 0.8, 0.5
    return fn


T.KINDS.clear()
T.INSIDE.clear()
T.KINDS.update({
    "rc_tent0": (k_tent(0), ["camp", "shelter"], 4.4, 3.0),
    "rc_tent1": (k_tent(1), ["camp", "shelter"], 5.4, 4.6),
    "rc_tent2": (k_tent(2), ["camp", "shelter", "rest"], 5.4, 4.6),
    "rc_bivy0": (k_bivy(0), ["camp", "shelter"], 2.5, 1.7),
    "rc_bivy1": (k_bivy(1), ["camp", "shelter"], 3.6, 3.2),
    "rc_bivy2": (k_bivy(2), ["camp", "shelter", "rest"], 3.6, 3.2),
    "rc_mast1": (k_mast(1.3), ["camp", "light", "scan"], 1.2, 1.2),
    "rc_mast2": (k_mast(2.4), ["camp", "light", "scan"], 1.2, 1.2),
    "rc_mast3": (k_mast(3.5), ["camp", "light", "scan"], 1.2, 1.2),
    "rc_mast4": (k_mast(4.6), ["camp", "light", "scan"], 1.2, 1.2),
    "rc_solar0": (k_solar(0), ["camp", "power"], 1.4, 0.8),
    "rc_solar1": (k_solar(1), ["camp", "power"], 1.7, 2.4),
    "rc_solar2": (k_solar(2), ["camp", "power"], 4.0, 2.4),
    "rc_bank": (k_bank, ["camp", "power", "light"], 2.6, 1.6),
    "rc_cook": (k_cook, ["camp", "food"], 1.6, 1.6),
    "rc_stool": (k_stool, ["camp", "rest"], 0.8, 0.8),
    "rc_lantern": (k_lantern, ["camp", "light"], 0.8, 0.8),
    "rc_case": (k_case, ["camp", "loot"], 1.2, 1.2),
    "rc_boxes": (k_boxes, ["camp", "loot"], 2.0, 1.2),
    "rc_bundle": (k_bundle, ["camp"], 1.5, 0.6),
    "rc_squad0": (k_squad(0), ["camp", "shelter"], 8.6, 5.0),
    "rc_squad1": (k_squad(1), ["camp", "shelter"], 9.8, 6.6),
    "rc_squad2": (k_squad(2), ["camp", "shelter", "rest"], 9.8, 6.8),
    "rc_table": (k_table, ["camp", "rest"], 1.6, 1.0),
    "rc_bench": (k_bench, ["camp", "repair", "light"], 1.9, 0.9),
    "rc_line": (k_line, ["camp"], 4.6, 0.6),
    "rc_scope": (k_scope, ["camp", "scan"], 1.2, 1.2),
    **{"rc_sleep%d" % k: (k_sleep(k), ["camp", "rest"], 0.8, 2.1) for k in range(5)},
})
_l, _w = SQ["L"] / 2, SQ["W"] / 2
T.INSIDE.update({
    "rc_squad2": {"replace": True, "inner": [-_l + 0.1, -_w + 0.1, _l - 0.1, _w - 0.1], "walls": [-_l, -_w, _l, _w], "floor": 0.024,
                  "back": SQ["wall"], "doors": [SQ["door"]], "fn": in_squad},
})


def _sheet(cells, W):
    x = y = rowh = 0
    pos = {}
    for c in sorted(cells, key=lambda c: -c["col"].shape[0]):
        h, w = c["col"].shape[:2]
        if x + w > W:
            x, y, rowh = 0, y + rowh + 2, 0
        pos[c["name"]] = (x, y)
        x += w + 2
        rowh = max(rowh, h)
    H = int(math.ceil((y + rowh) / 8.0)) * 8
    col = np.zeros((H, W, 4), np.uint8)
    nh = np.zeros((H, W, 4), np.uint8)
    nh[..., 3] = 255
    for c in cells:
        h, w = c["col"].shape[:2]
        px, py = pos[c["name"]]
        col[py:py + h, px:px + w] = c["col"]
        nh[py:py + h, px:px + w] = c["nh"]
    col, nh = T._atlas_bleed()(col, nh)
    return pos, col, nh, H


def _indoor(c):
    return "base" in c or c["name"].startswith("rc_sleep")


def pack(cells, out):
    """Two small atlases in a folder of their own: camp (all the pieces) and camp_cut (the squad tent's inside, only
    loaded once he steps in), camp_pieces.json."""
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    pieces = {}
    atlases = {}
    for at, group, W in (("camp", [c for c in cells if not _indoor(c)], 1024), ("camp_cut", [c for c in cells if _indoor(c)], 0)):
        W = W or int(math.ceil(max(c["col"].shape[1] for c in group) / 8.0)) * 8
        pos, col, nh, H = _sheet(group, W)
        Image.fromarray(col).save(os.path.join(out, at + "_col.png"))
        Image.fromarray(nh).save(os.path.join(out, at + "_nh.png"))
        atlases[at] = {"col": "res://pixel/camp/%s_col.png" % at, "nh": "res://pixel/camp/%s_nh.png" % at, "size": [W, H]}
        print("atlas", at, W, "x", H)
        for c in group:
            h, w = c["col"].shape[:2]
            px, py = pos[c["name"]]
            d = {"kind": "interior" if "base" in c else "prop", "biomes": ["any"], "tech": "frontier", "wear": "worn", "mechanics": c["mech"], "sway": 0.0,
                 "size_m": [round(w * T.MPP, 2), round(h * T.MPP, 2)], "height_m": T.RANGE, "real_height_m": round(c["h"], 2),
                 "footprint_r": c["r"], "footprint_m": [c["fw"], c["fd"]], "tint_slots": ["faction"], "states": {},
                 "m_per_px": T.MPP, "glow": True, "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
                 "source": "blender 5.3.1: blender/pixel_town/campkit.py", "atlas": at, "rect": [px, py, w, h]}
            if c["top"] is not None and not _indoor(c) and not c["name"].startswith("rc_mast") and c["name"] != "rc_bundle":     # (those hang in the air: no ground card)
                Image.fromarray(c["top"]).save(os.path.join(out, "top", c["name"] + "_hb.png"))
                d["top"] = {"img": "res://pixel/camp/top/%s_hb.png" % c["name"], "range": T.RANGE,
                            "size": [round(c["top_n"] * T.TOP_MPP, 3)] * 2}
            pieces[c["name"]] = d
    for c in cells:
        if "spec" in c:
            pieces[c["base"]]["inside"] = dict(c["spec"], cut=c["name"])
    lib = {"version": 2, "m_per_px": T.MPP, "atlases": atlases, "pieces": dict(sorted(pieces.items()))}
    with open(os.path.join(out, "camp_pieces.json"), "w") as fh:
        json.dump(lib, fh, indent=1)


if __name__ == "__main__":
    T.pack = pack
    T.main()
