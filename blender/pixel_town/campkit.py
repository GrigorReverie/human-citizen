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
        b.line((math.cos(a) * 0.72, math.sin(a) * 0.72, 0), top, 0.028, g, segs=5)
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
    b.line((0, 0, 0), (0, 0, 1.72), 0.034, g, segs=6)
    b.line((0, 0, 1.72), (-0.16, -0.16, 1.84), 0.028, g, segs=5)
    b.line((-0.16, -0.16, 1.84), (-0.26, -0.26, 1.74), 0.022, g, segs=4)
    x = y = -0.26
    b.cyl((x, y, 1.68), 0.10, 0.05, g, segs=10)
    b.cyl((x, y, 1.55), 0.085, 0.22, b.m("glass", AMBER), segs=10, glow=True)
    b.cyl((x, y, 1.42), 0.10, 0.05, g, segs=10)
    for k in range(3):
        a = k / 3 * 6.283 + 0.5
        b.line((0, 0, 0.3), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0), 0.024, g, segs=4)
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
})


def pack(cells, out):
    """One small atlas (camp_col / camp_nh / camp_pieces.json) in a folder of its own."""
    os.makedirs(os.path.join(out, "top"), exist_ok=True)
    cells = sorted(cells, key=lambda c: -c["col"].shape[0])
    W = 512
    x = y = rowh = 0
    pos = {}
    for c in cells:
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
    pieces = {}
    for c in cells:
        h, w = c["col"].shape[:2]
        px, py = pos[c["name"]]
        col[py:py + h, px:px + w] = c["col"]
        nh[py:py + h, px:px + w] = c["nh"]
        d = {"kind": "prop", "biomes": ["any"], "tech": "frontier", "wear": "worn", "mechanics": c["mech"], "sway": 0.0,
             "size_m": [round(w * T.MPP, 2), round(h * T.MPP, 2)], "height_m": T.RANGE, "real_height_m": round(c["h"], 2),
             "footprint_r": c["r"], "footprint_m": [c["fw"], c["fd"]], "tint_slots": ["faction"], "states": {},
             "m_per_px": T.MPP, "glow": True, "anchor": [round(float(c["anchor"][0]), 1), round(float(c["anchor"][1]), 1)],
             "source": "blender 5.3.1: blender/pixel_town/campkit.py", "atlas": "camp", "rect": [px, py, w, h]}
        if not c["name"].startswith("rc_mast") and c["name"] != "rc_bundle":     # (those hang in the air: no ground card)
            Image.fromarray(c["top"]).save(os.path.join(out, "top", c["name"] + "_hb.png"))
            d["top"] = {"img": "res://pixel/camp/top/%s_hb.png" % c["name"], "range": T.RANGE,
                        "size": [round(c["top_n"] * T.TOP_MPP, 3)] * 2}
        pieces[c["name"]] = d
    col, nh = T._atlas_bleed()(col, nh)
    Image.fromarray(col).save(os.path.join(out, "camp_col.png"))
    Image.fromarray(nh).save(os.path.join(out, "camp_nh.png"))
    lib = {"version": 1, "m_per_px": T.MPP, "atlases": {"camp": {"col": "res://pixel/camp/camp_col.png",
           "nh": "res://pixel/camp/camp_nh.png", "size": [W, H]}}, "pieces": dict(sorted(pieces.items()))}
    with open(os.path.join(out, "camp_pieces.json"), "w") as fh:
        json.dump(lib, fh, indent=1)
    print("atlas camp", W, "x", H)


if __name__ == "__main__":
    T.pack = pack
    T.main()
