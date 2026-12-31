"""The Brask's inside: her two storeys as cutaway pictures and as ground plans the game walks on, both from brask_plan.py.

  python3 blender/pixel_ships/brask_decks.py <out dir> main|upper|bits|walk|pack

main / upper  the storey with everything above it taken off: far side standing, near side cut low, passages open
bits          what moves in there: ramp, lift platform, hatch leaves
walk          room numbers and floor heights, doors, ladders, lamps -> brask_walk_*.png + brask_inside.json
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from PIL import Image
from shapely import affinity
from shapely.geometry import MultiPoint, Point, Polygon, box as sbox
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import brask as BR  # noqa: E402
import brask_hull as H  # noqa: E402
import brask_plan as PL  # noqa: E402
import critters as C  # noqa: E402
import mule as M  # noqa: E402
import ship_decks as D  # noqa: E402
import ship_shoot as S  # noqa: E402
import town as T  # noqa: E402

UP = 0.4                                # her own frame -> over the ground (H.UP)
Z = {"main": 2.8, "up": 5.8}            # floors over the ground
HIGH = {"av": 3.4, "nose": 3.4, "svcMC": 3.2}
RES = 0.1                               # walking picture, m per dot
X0, Y0, NX, NY = -29.5, -9.2, 585, 184  # game x and z (z = her right side)
LIFT = (16.5, 0.0, 1.1)                 # middle, half its side
STAIR = (-19.3, -15.4, -5.36, -4.44)    # x bottom, x top, plan y
WELL = sbox(-21.6, -4.4, -13.2, 4.4)
# ladders: name, her x, plan y down on the main deck and up on the upper one, radius of the hole (0 = a lid, walked over)
LAD = [("mid", 5.42, -4.70, -4.70, 0.36), ("fore", 21.2, -2.0, -2.0, 0.36), ("side", 3.0, 5.10, 6.35, 0.0)]
COL = dict(cream=(0.76, 0.735, 0.665), cream2=(0.70, 0.68, 0.615), kick=(0.45, 0.45, 0.325), frame=(0.425, 0.45, 0.46), dark=(0.20, 0.215, 0.23),
           cut=(0.135, 0.145, 0.16), floor=(0.40, 0.42, 0.43), floor2=(0.43, 0.445, 0.45), floor3=(0.375, 0.395, 0.41), seam=(0.25, 0.265, 0.275),
           grate=(0.33, 0.345, 0.35), bar=(0.215, 0.225, 0.235), ochre=(0.665, 0.575, 0.40), orange=(0.72, 0.345, 0.165), orange2=(0.53, 0.27, 0.15), hold=(0.36, 0.37, 0.365),
           hold2=(0.385, 0.395, 0.385), yellow=(0.77, 0.59, 0.17), skin=(0.29, 0.305, 0.31), rib=(0.47, 0.49, 0.50), steel=(0.62, 0.635, 0.64),
           tray=(0.30, 0.32, 0.34), pwr=(0.79, 0.57, 0.18), cln=(0.31, 0.65, 0.71), fue=(0.71, 0.28, 0.23), air=(0.83, 0.82, 0.76),
           wtr=(0.25, 0.43, 0.65), dat=(0.49, 0.41, 0.66), seat=(0.33, 0.215, 0.15), cap=(0.56, 0.21, 0.10), con=(0.36, 0.40, 0.43), con2=(0.29, 0.325, 0.35),
           med=(0.66, 0.72, 0.71), med2=(0.62, 0.69, 0.68), wood=(0.50, 0.36, 0.23), rug=(0.40, 0.17, 0.13), white=(0.86, 0.85, 0.81), blue=(0.25, 0.35, 0.44),
           green=(0.33, 0.50, 0.24), soil=(0.24, 0.17, 0.12), pit=(0.07, 0.075, 0.085), screen=(0.16, 0.24, 0.27), mess=(0.44, 0.415, 0.375), mess2=(0.47, 0.44, 0.40))
GLOW = dict(lamp=(1.0, 0.86, 0.62), cyan=(0.45, 0.85, 0.92), amber=(1.0, 0.70, 0.29), greenl=(0.44, 0.88, 0.56), redl=(0.95, 0.30, 0.22), grow=(0.93, 0.62, 0.95),
            cool=(0.80, 0.92, 1.0))


class Paints:
    def __init__(self, b):
        self.b = b

    def __getattr__(self, k):
        b = self.__dict__["b"]
        if k in GLOW:
            m = b.m("g_" + k, GLOW[k])
            m["glow"] = 1
        else:
            wear = {"white": 0.10, "med": 0.12, "med2": 0.12, "cut": 0.0, "pit": 0.0, "screen": 0.0}.get(k, 0.26)
            m = M.paint(b, "d_" + k, COL[k], wear=wear) if wear else b.m("d_" + k, COL[k])
        m["v3"] = 1                                     # ready for the pictures as it is (H.to_modes leaves it alone)
        self.__dict__[k] = m
        return m


def hw(z, x, kind="core"):
    """her half width at a height over the ground (between the measured slices)"""
    zs = sorted(float(k) for k in PL.H if k not in ("x", "top", "bot"))
    s = min(max(z - UP, zs[0]), zs[-1])
    i = max(0, min(len(zs) - 2, next((j for j in range(len(zs) - 1) if zs[j + 1] >= s), len(zs) - 2)))
    a, b = zs[i], zs[i + 1]
    t = (s - a) / (b - a)
    f = lambda q: PL.hw(("%.1f" % q), x, kind)  # noqa: E731
    return f(a) * (1 - t) + f(b) * t


def rooms(deck):
    return {k: (v["kind"], D.flip(v["p"])) for k, v in PL.R.items() if v["deck"] == deck and k not in ("ramp", "fuelP", "fuelS")}


def doors(deck):
    R = rooms(deck)
    return [(a, b, (p[0], -p[1]), t) for a, b, p, t in PL.D if a in R and b in R and (a, b) != ('dock', 'svcMS')]      # (that corner is taken by the hold's own hatch; the port is the docking room's other way out)


def plan(deck, soup):
    fz = {k: HIGH.get(k, Z[deck]) for k in rooms(deck)}
    d = D.Deck(soup, Z[deck], rooms(deck), doors(deck), fz)
    if deck == "main":                       # the wide opening to the ramp
        mouth = sbox(-22.3, -4.15, -21.6, 4.15)
        d.open = d.open.difference(mouth)
        d.mouth = mouth
    return d


# ------------------------------------------------------------------ her real hull, cut open
LIDS = []
KEEP = ("A_", "LEG_", "DOCK_", "ART_patch")
DROP = ("A_fstrut", "A_rstrut", "A_spine", "A_tier", "A_seam")
GLASS = ("A_nose", "A_win", "A_winframes")


def hull(b, deck, p):
    LIDS.clear()
    obs = H.bake(H.build(ramp=0.0, detail=True))
    top = Z[deck] + 0.30
    out = []
    for o in obs:
        n = o.get("part", o.name)
        if H.part_of(n) != "body" or not n.startswith(KEEP) or n.startswith(DROP):
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        far = None
        if deck == "up" and n in GLASS:                 # the far half of the cockpit's glass and its frame stay
            far = bpy.data.objects.new(n + "_far", o.data.copy())
            bpy.context.scene.collection.objects.link(far)
            far.matrix_world = o.matrix_world.copy()
            hi = 8.05 if n == "A_nose" else 8.35
            far = D.clip(far, [((0, 0, top), (0, 0, -1)), ((0, 0, hi), (0, 0, 1)), ((24.35 if n == "A_nose" else 23.6, 0, 0), (-1, 0, 0)), ((0, 0.9 if n == "A_nose" else 0.12, 0), (0, -1, 0))], p.cut)
        house = n.startswith(("A_fspon", "A_rspon"))            # the legs' housings stand up to the cut
        skin = n in ("A_hull", "A_nose") + GLASS
        zc = top if house else top - 0.03 if n.startswith("LEG_") else Z[deck] - 0.07 if skin else Z[deck] - 0.30
        pl = [((0, 0, zc), (0, 0, 1))]
        if house and (deck == "main" or n.startswith("A_rspon")):                                               # ... outside her side only
            sd = 1 if o.matrix_world.translation.y + sum(v.co.y for v in o.data.vertices) / len(o.data.vertices) > 0 else -1
            pl.append(((0, sd * (7.0 if deck == "up" else 5.6), 0), (0, -sd, 0)))
        o = D.clip(o, pl, None if skin or house else p.cut)
        if house and o is not None:                             # closed with one dark lid
            q = MultiPoint([(v.co.x, v.co.y) for v in o.data.vertices if v.co.z > zc - 0.02]).convex_hull
            if q.geom_type == "Polygon":
                LIDS.append((q, zc))
        if n == "A_hull" and o is not None:                    # her outside model has a hollow of its own where the hold is
            bm = bmesh.new()
            bm.from_mesh(o.data)
            gone = [f for f in bm.faces if all(v.co.x < 13.5 and v.co.z > 2.7 and abs(v.co.y) < hw(v.co.z, min(max(v.co.x, -22.0), 13.5)) - 0.45 for v in f.verts)
                    or (abs(f.normal.y) > 0.9 and all(abs(v.co.y) < 4.5 and v.co.x < -12 for v in f.verts))]
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(o.data)
            bm.free()
        out += [q for q in (o, far) if q is not None]
    return out


def outline(deck, dz=0.0):
    """her outer edge at a floor, Blender metres"""
    z = Z[deck] + dz
    f = lambda x: hw(z, x)  # noqa: E731
    if deck == "up":
        q = PL.band(-24.6, 28.5, lambda x: -f(x), f)
        q = q.union(sbox(-13.1, -8.6, 1.2, 8.6))
    else:
        q = PL.band(-22.2, 26.4, lambda x: -max(f(x), 0.4), lambda x: max(f(x), 0.4))
        q = q.union(sbox(-14.6, -8.5, -7.4, 8.5)).union(sbox(-7.45, 5, -4.15, 8.6))
    return D.flip(q)


# ------------------------------------------------------------------ the far side
def lining(s, p, x0, x1, z0, z1, off, bays=1.5, kind="core", closed=True, seed=3, y=None, holes=()):
    """panels on the hull's inside, leaning as she leans; kick plate, two rows of panels, ribs at every bay"""
    rng = random.Random(seed)
    n = max(1, round((x1 - x0) / bays))
    f = (lambda x, z: y) if y is not None else (lambda x, z: hw(z, x, kind) - off)
    rows = [(0.0, 0.34, p.kick), (0.36, 1.30, None), (1.33, 2.02, None), (2.05, z1 - z0, None)]
    for i in range(n):
        a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        for k, (h0, h1, m) in enumerate(rows):
            if any(u - 0.1 < (a + c) / 2 < v + 0.1 for u, v in holes) and k < 3:
                continue
            m = m or (p.skin if not closed else rng.choice((p.cream, p.cream, p.cream2)))
            q = [(a + 0.05, f(a, z0 + h0), z0 + h0), (c - 0.05, f(c, z0 + h0), z0 + h0), (c - 0.05, f(c, z0 + h1), z0 + h1), (a + 0.05, f(a, z0 + h1), z0 + h1)]
            s.slab(*q, 0.05, m)
            if closed and k == 1 and rng.random() < 0.5:             # a catch and a lift-off panel's bright edge
                xm = (a + c) / 2
                s.box(xm - 0.14, xm + 0.14, f(xm, z0 + 0.8) - 0.07, f(xm, z0 + 0.8), z0 + 0.74, z0 + 0.84, p.orange if rng.random() < 0.4 else p.dark)
        rib(s, p, a, z0, z1, f)
    rib(s, p, x1, z0, z1, f)
    # the cut edge, and what is behind it
    for i in range(n):
        a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        s.slab((a, f(a, z1) - 0.05, z1), (c, f(c, z1) - 0.05, z1), (c, f(c, z1) + 0.24, z1), (a, f(a, z1) + 0.24, z1), 0.08, p.cut)


def rib(s, p, x, z0, z1, f, w=0.085):
    zs = [z0, z0 + 0.6, z0 + 1.2, z0 + 1.8, z1]
    for a, c in zip(zs, zs[1:]):
        s.slab((x - w, f(x, a) - 0.13, a), (x + w, f(x, a) - 0.13, a), (x + w, f(x, c) - 0.13, c), (x - w, f(x, c) - 0.13, c), 0.13, p.rib)
        for q in (-w, w):
            s.slab((x + q, f(x, a) - 0.13, a), (x + q, f(x, a) + 0.05, a), (x + q, f(x, c) + 0.05, c), (x + q, f(x, c) - 0.13, c), 0.01, p.rib)
    s.box(x - w, x + w, f(x, z1) - 0.75, f(x, z1) + 0.05, z1 - 0.16, z1, p.rib)


def runs(s, x0, x1, z, off, rows, kind="core", step=1.0, y=None):
    """pipes and cable trays along the hull: rows [(height over the floor, radius, paint)]"""
    n = max(1, round((x1 - x0) / step))
    for h, r, m in rows:
        f = (lambda x: y) if y is not None else (lambda x: hw(z + h, x, kind) - off - r)
        for i in range(n):
            a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            s.rod((a, f(a), z + h), (c, f(c), z + h), r, m)


def lights(s, p, x0, x1, z, off, kind="core", y=None, m=None, step=3.0):
    n = max(1, round((x1 - x0) / step))
    for i in range(n):
        c = x0 + (x1 - x0) * (i + 0.5) / n
        f = (lambda x: y) if y is not None else (lambda x: hw(z, x, kind) - off)
        s.slab((c - 0.55, f(c - 0.55), z), (c + 0.55, f(c + 0.55), z), (c + 0.55, f(c + 0.55), z + 0.10), (c - 0.55, f(c - 0.55), z + 0.10), -0.06, m or p.lamp)


def passage_floor(d, p, ids):
    s = d.s
    for i in ids:
        if i not in d.rooms:
            continue
        q, z = d.rooms[i][1], d.fz[i]
        s.poly(q, z - 0.10, z - 0.03, p.orange2)
        d.lines(q, 0.24, 0.10, z - 0.02, p.orange, "y", h=0.02)


def corridor_floor(d, p, ids, skip=None):
    """open gratings with her pipes under them"""
    s = d.s
    for i in ids:
        q, z = d.rooms[i][1], d.fz[i]
        if skip is not None:
            q = q.difference(skip)
        s.poly(q, z - 0.16, z - 0.09, p.pit)
        x0, y0, x1, y1 = q.bounds
        for k, m in ((0.24, p.pwr), (0.42, p.cln), (0.62, p.dat), (0.80, p.wtr)):
            yy = y0 + (y1 - y0) * k
            s.poly(sbox(x0, yy - 0.05, x1, yy + 0.05).intersection(q), z - 0.09, z - 0.04, m)
        d.lines(q, 0.30, 0.13, z - 0.01, p.grate, "y", h=0.01)
        d.lines(q, 1.2, 0.09, z - 0.005, p.frame, "y", h=0.012)
        s.poly(q.difference(q.buffer(-0.14, join_style=2)), z - 0.03, z + 0.006, p.frame)


def plate_floor(d, p, i, ms, step=1.5, skip=None):
    q, z = d.rooms[i][1], d.fz[i]
    if skip is not None:
        q = q.difference(skip)
    d.s.poly(q, z - 0.08, z - 0.015, p.seam)
    d.tiles(q, step, z, ms, 0.05)


# ------------------------------------------------------------------ furniture that is hers alone
def ladder(s, p, x, y, z0, z1, side=1):
    for k in (-0.24, 0.24):
        s.rod((x + k, y, z0), (x + k, y, z1), 0.035, p.yellow)
    z = z0 + 0.25
    while z < z1:
        s.rod((x - 0.24, y, z), (x + 0.24, y, z), 0.026, p.steel)
        z += 0.3


def hatch_hole(s, p, x, y, z, r=0.42):
    if r == 0.0:                                          # a closed lid in a narrow passage
        q = Point(x, y).buffer(0.34)
        s.poly(q, z - 0.03, z + 0.02, p.yellow)
        s.poly(q.buffer(-0.07), z, z + 0.028, p.frame)
        s.rod((x - 0.10, y, z + 0.05), (x + 0.10, y, z + 0.05), 0.02, p.steel)
        return
    c = [(x + r * 1.0 * math.cos(a), y + r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)]
    q = Polygon(c)
    s.poly(q.buffer(0.10).difference(q), z - 0.04, z + 0.06, p.yellow, p.yellow)
    s.poly(q, z - 0.05, z + 0.012, p.pit)
    ladder(s, p, x, y + 0.30, z - 0.1, z + 1.0)


def stairs(s, p, z0, z1):
    xb, xt, ya, yb = STAIR[0], STAIR[1], -STAIR[3], -STAIR[2]
    n = 13
    for i in range(n):
        x = xb + (xt - xb) * i / n
        z = z0 + (z1 - z0) * (i + 1) / n
        s.box(x, x + (xt - xb) / n + 0.05, ya + 0.04, yb - 0.04, z - 0.07, z, p.floor2)
        s.box(x, x + 0.05, ya + 0.04, yb - 0.04, z - 0.065, z + 0.008, p.yellow)
    for y in (ya, yb):
        s.slab((xb, y, z0), (xt, y, z1 - 0.1), (xt, y, z1 + 0.05), (xb, y, z0 + 0.2), 0.05, p.dark)
        for k in range(4):
            t = k / 3.0
            x, z = xb + (xt - xb) * t, z0 + (z1 - z0) * t
            if y == yb or k in (0, 3):
                s.rod((x, y, z), (x, y, z + 0.95), 0.03, p.yellow)
        if y == yb:
            s.rod((xb, y, z0 + 0.95), (xt, y, z1 + 0.95), 0.035, p.yellow)


def table(s, p, x, y, z, L=2.1, W=0.8, m=None, benches=True):
    s.box(x - L / 2, x + L / 2, y - W / 2, y + W / 2, z + 0.70, z + 0.76, m or p.wood)
    s.box(x - L / 2 - 0.02, x + L / 2 + 0.02, y - W / 2 - 0.02, y + W / 2 + 0.02, z + 0.66, z + 0.71, p.frame)
    for k in (-0.35, 0.35):
        s.box(x + k * L - 0.06, x + k * L + 0.06, y - 0.12, y + 0.12, z, z + 0.68, p.dark)
    q = [sbox(x - L / 2, y - W / 2, x + L / 2, y + W / 2)]
    if benches:
        for sy in (-1, 1):
            yy = y + sy * (W / 2 + 0.30)
            s.box(x - L / 2 + 0.1, x + L / 2 - 0.1, yy - 0.17, yy + 0.17, z + 0.38, z + 0.46, p.cap if False else p.seat)
            for k in (-0.38, 0.38):
                s.box(x + k * L - 0.05, x + k * L + 0.05, yy - 0.06, yy + 0.06, z, z + 0.38, p.dark)
            q.append(sbox(x - L / 2 + 0.1, yy - 0.17, x + L / 2 - 0.1, yy + 0.17))
    return unary_union(q)


def plates(s, p, x, y, z, n, rng):
    for i in range(n):
        a, c = x + rng.uniform(-0.85, 0.85), y + rng.choice((-0.2, 0.2))
        s.rod((a, c, z), (a, c, z + 0.03), 0.11, p.white, 10)
        s.rod((a + 0.16, c, z), (a + 0.16, c, z + 0.10), 0.04, rng.choice((p.orange, p.cln, p.white)), 8)


def bed(s, p, x0, x1, y0, y1, z, cover, head="x1"):
    s.box(x0, x1, y0, y1, z, z + 0.40, p.frame)
    s.box(x0 + 0.03, x1 - 0.03, y0 + 0.03, y1 - 0.03, z + 0.40, z + 0.55, p.white)
    lo, hi = (x0 + 0.03, x1 - 0.62) if head == "x1" else (x0 + 0.62, x1 - 0.03)
    s.box(lo, hi, y0 + 0.01, y1 - 0.01, z + 0.42, z + 0.60, cover)
    a, c = (x1 - 0.50, x1 - 0.12) if head == "x1" else (x0 + 0.12, x0 + 0.50)
    s.box(a, c, y0 + 0.15, y1 - 0.15, z + 0.55, z + 0.67, p.cream)
    return sbox(x0, y0, x1, y1)


def desk_line(s, p, pts, inner, z, h_out=1.0, h_in=0.72, wid=0.6, scr=None, every=0.62, upright=0.0):
    """a console along a bent line: pts the outer edge, inner = a point on the side people sit; sloped top full of screens"""
    rng = random.Random(len(pts))
    out = []
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        a, b = Vector((xa, ya, 0)), Vector((xb, yb, 0))
        d = (b - a).normalized()
        n = Vector((-d.y, d.x, 0))
        if n.dot(Vector((*inner, 0)) - (a + b) / 2) < 0:
            n = -n
        zv = lambda h: Vector((0, 0, z + h))  # noqa: E731
        V = [a + zv(0), b + zv(0), b + zv(h_out), a + zv(h_out), a + n * wid + zv(0), b + n * wid + zv(0), b + n * wid + zv(h_in), a + n * wid + zv(h_in)]
        s.add(p.con, V, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 4, 7, 3), (1, 5, 6, 2)])
        s.quad([V[3], V[2], V[6], V[7]], p.con2)
        s.quad([V[4], V[5], V[6], V[7]], p.con)
        L = (b - a).length
        k = max(1, round(L / every))
        upv = V[3] - V[7]
        nn = d.cross(upv).normalized()
        nn = nn if nn.z > 0 else -nn
        for i in range(k):
            c0 = V[7] + (b - a) * ((i + 0.10) / k) + upv * 0.34 + nn * 0.015
            c1 = V[7] + (b - a) * ((i + 0.90) / k) + upv * 0.34 + nn * 0.015
            s.quad([c0, c1, c1 + upv * 0.56, c0 + upv * 0.56], p.screen)
            s.quad([c0 + (c1 - c0) * 0.08 + upv * 0.05 + nn * 0.01, c0 + (c1 - c0) * 0.92 + upv * 0.05 + nn * 0.01, c0 + (c1 - c0) * 0.92 + upv * 0.50 + nn * 0.01, c0 + (c1 - c0) * 0.08 + upv * 0.50 + nn * 0.01],
                   rng.choice(scr or (p.cyan, p.cyan, p.amber, p.greenl)))
            for j in range(3):
                q = V[7] + (b - a) * ((i + 0.25 + 0.25 * j) / k) + upv * 0.16 + nn * 0.02
                s.box(q.x - 0.035, q.x + 0.035, q.y - 0.035, q.y + 0.035, q.z - 0.02, q.z + 0.02, rng.choice((p.amber, p.steel, p.redl, p.cream)))
        if upright:
            u = Vector((0, 0, 1))
            q0, q1 = a + n * 0.10 + d * 0.08 + zv(h_out + 0.10), b + n * 0.10 - d * 0.08 + zv(h_out + 0.10)
            s.slab(q0, q1, q1 + u * upright, q0 + u * upright, 0.05, p.con2)
            kk = max(1, round(L / 0.8))
            for i in range(kk):
                e0, e1 = q0 + (q1 - q0) * ((i + 0.08) / kk), q0 + (q1 - q0) * ((i + 0.92) / kk)
                off = n * 0.05
                s.quad([e0 + off + u * 0.05, e1 + off + u * 0.05, e1 + off + u * (upright - 0.05), e0 + off + u * (upright - 0.05)], rng.choice((p.cyan, p.greenl, p.cyan, p.amber)))
        out.append(Polygon([(q.x, q.y) for q in (a, b, b + n * wid, a + n * wid)]))
    return unary_union(out)


def seat(s, p, x, y, z, yaw, m, k=1.0):
    c = (x, y, 0)
    for x0, y0, z0, x1, y1, z1, mm in ((-.28, -.29, .40, .32, .29, .55, m), (-.42, -.28, .48, -.24, .28, 1.20, m), (-.40, -.17, 1.22, -.25, .17, 1.46, m), (-.2, -.38, .62, .26, -.29, .70, p.dark),
                                       (-.2, .29, .62, .26, .38, .70, p.dark), (-.12, -.12, 0, .12, .12, .42, p.dark), (-.20, -.17, .55, .24, .17, .57, p.cream2)):
        s.box(x0 * k, x1 * k, y0 * k, y1 * k, z + z0 * k, z + z1 * k, mm, yaw, c)
    return Point(x, y).buffer(0.40 * k)


def lift_ways(s, p, z, hole=True):
    x, y, r = LIFT
    q = sbox(x - r, y - r, x + r, y + r)
    if hole:
        s.poly(q.buffer(0.02, join_style=2), z - 0.55, z - 0.50, p.pit)
        for a, c, e, f in ((x - r - .02, x + r + .02, y + r, y + r + .03), (x + r, x + r + .03, y - r, y + r)):
            s.box(a, c, e, f, z - 0.5, z, p.dark)
    rg = q.buffer(0.22, join_style=2).difference(q.buffer(0.02, join_style=2))
    s.poly(rg, z - 0.02, z + 0.014, p.yellow)
    for i in range(12):                                  # dark dashes on the yellow
        t = -r - 0.2 + i * 0.4
        for sq in (sbox(x + t, y - r - 0.22, x + t + 0.2, y - r - 0.02), sbox(x + t, y + r + 0.02, x + t + 0.2, y + r + 0.22), sbox(x - r - 0.22, y + t, x - r - 0.02, y + t + 0.2), sbox(x + r + 0.02, y + t, x + r + 0.22, y + t + 0.2)):
            s.poly(sq.intersection(rg), z, z + 0.018, p.dark)
    for sx in (-1, 1):                                   # guide posts, far pair tall
        for sy, h in ((1, 2.3), (-1, 0.75)):
            s.box(x + sx * (r + 0.13) - 0.07, x + sx * (r + 0.13) + 0.07, y + sy * (r + 0.13) - 0.07, y + sy * (r + 0.13) + 0.07, z, z + h, p.frame)
            s.box(x + sx * (r + 0.13) - 0.05, x + sx * (r + 0.13) + 0.05, y + sy * (r + 0.13) - 0.05, y + sy * (r + 0.13) + 0.05, z + h, z + h + 0.03, p.cut)
    s.box(x - r - 0.13, x + r + 0.13, y + r + 0.09, y + r + 0.17, z + 2.18, z + 2.3, p.frame)
    s.box(x - 0.16, x + 0.16, y + r + 0.07, y + r + 0.09, z + 2.20, z + 2.28, p.amber)


def put(d, k, n, x, y, side, top=1.25, z=None, sc=(1, 1, 1), solid=True, up=0.0):
    """kit furniture at a plan place (y to her right). side: P left / S right / A stern / F nose wall behind it, or an angle"""
    rot = {"P": 0, "A": 90, "S": 180, "F": -90}.get(side, side)
    q = k.put(n, x, -y, d.z if z is None else z, rot, isinstance(side, str), top, sc, up)
    if q is not None and solid:
        d.blocks.append(q)


# ------------------------------------------------------------------ upper storey
def hold_below(s, p, full):
    """the hold's own floor and far wall (seen from both storeys)"""
    z = Z["main"]
    q = sbox(-22.0, -5.3, -4.5, 5.3)
    rng = random.Random(5)
    s.poly(q, z - 0.10, z - 0.02, p.seam)
    d = D.Deck.__new__(D.Deck)
    d.s, d.rng = s, rng
    d.tiles(q, 1.75, z, [p.hold, p.hold, p.hold2, p.floor3], 0.06)
    for x in np.arange(-20.6, -5.0, 2.6):                 # lashing rings, sunk in
        for y in (-3.6, -1.2, 1.2, 3.6):
            s.box(x - 0.13, x + 0.13, y - 0.13, y + 0.13, z, z + 0.012, p.dark)
            s.box(x - 0.06, x + 0.06, y - 0.06, y + 0.06, z, z + 0.03, p.steel)
    for y in (-4.55, 4.45):
        s.box(-21.8, -4.7, y - 0.05, y + 0.05, z, z + 0.014, p.yellow)
    for i in range(20):                                   # the ramp's edge
        s.box(-21.95, -21.6, -4.0 + i * 0.4, -3.8 + i * 0.4, z, z + 0.016, p.yellow)
    x0, x1, top = -22.0, -4.5, z + (2.95 if not full else 5.2)
    zz = z
    f = lambda x, h: 5.42 + min(max(h - zz, 0.0) * 1.05, 1.42)  # noqa: E731   the wall leans out as the hull does
    n = 10
    for i in range(n):
        a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        for h0, h1, m in ((0.0, 0.42, p.kick), (0.46, 1.30, None), (1.36, 2.75, None)) + (((3.2, 4.2, None), (4.25, 5.1, None)) if full else ()):
            m = m or rng.choice((p.rib, p.skin, p.hold2))
            s.slab((a + .06, f(a, z + h0), z + h0), (c - .06, f(c, z + h0), z + h0), (c - .06, f(c, z + h1), z + h1), (a + .06, f(a, z + h1), z + h1), 0.05, m)
        for h0, h1 in ((-0.1, 1.38), (1.32, top - z)):          # behind the plates: no daylight between them
            s.slab((a, f(a, z + h0) + .09, z + h0), (c, f(c, z + h0) + .09, z + h0), (c, f(c, z + h1) + .09, z + h1), (a, f(a, z + h1) + .09, z + h1), 0.04, p.dark)
        zs = [z, z + 1.35, top]
        for u, v in zip(zs, zs[1:]):
            s.slab((a - .13, f(a, u) - .24, u), (a + .13, f(a, u) - .24, u), (a + .13, f(a, v) - .24, v), (a - .13, f(a, v) - .24, v), 0.12, p.frame)
            s.slab((a + .13, f(a, u) - .24, u), (a + .13, f(a, u) + .02, u), (a + .13, f(a, v) + .02, v), (a + .13, f(a, v) - .24, v), 0.01, p.frame)
        if i % 2 == 0:
            s.box(a + 0.5, c - 0.5, f(a, z + 2.6) - 0.10, f(a, z + 2.6) - 0.02, z + 2.55, z + 2.66, p.cool)
    for h, r, m in ((0.62, 0.07, p.pwr), (0.80, 0.05, p.cln), (2.05, 0.10, p.fue), (2.28, 0.05, p.dat)):
        s.rod((x0, f(0, z + h) - r - 0.04, z + h), (x1, f(0, z + h) - r - 0.04, z + h), r, m)


def catwalk(s, p, z, only_far=False):
    q = D.flip(PL.R["cat"]["p"])
    q = q.difference(sbox(STAIR[0], -STAIR[3] - 0.0, STAIR[1], -STAIR[2]))
    if only_far:
        q = q.intersection(sbox(-23, 4.3, -12, 6.8))
    s.poly(q, z - 0.10, z - 0.03, p.dark)
    dd = D.Deck.__new__(D.Deck)
    dd.s = s
    dd.lines(q, 0.26, 0.11, z - 0.01, p.grate, "y", h=0.01)
    s.poly(q.difference(q.buffer(-0.12, join_style=2)), z - 0.12, z + 0.05, p.yellow, p.yellow)
    # rails round the well (the far one full, the near one too: they are thin)
    L = [((-21.6, 4.4), (-13.2, 4.4)), ((-21.6, -4.4), (-13.2, -4.4)), ((-21.6, -4.4), (-21.6, 4.4)), ((-13.2, -4.4), (-13.2, 4.4)), ((STAIR[0], 5.36), (STAIR[1], 5.36)), ((STAIR[0], 4.44), (STAIR[0], 5.36))]
    for a, c in L:
        if only_far and min(a[1], c[1]) < 4.3:
            continue
        for h in (0.55, 1.0):
            s.rod((*a, z + h), (*c, z + h), 0.032, p.yellow if h == 1.0 else p.frame)
        k = max(1, round(math.dist(a, c) / 1.4))
        for i in range(k + 1):
            t = i / k
            x, y = a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t
            s.rod((x, y, z), (x, y, z + 1.0), 0.03, p.frame)


def upper(b, p, art=True):
    s = D.Soup(b)
    z = Z["up"]
    d = plan("up", s)
    out = outline("up", 0.2)
    if art:
        s.poly(out.buffer(-0.10).difference(sbox(-23.4, -6.9, -12.0, 6.9)), z - 0.24, z - 0.12, p.dark)
        rim = out.difference(out.buffer(-0.20, join_style=2))
        s.poly(rim.intersection(sbox(-30, -12, 24.3, 1.0).union(sbox(24.2, -12, 30, 0.0))).union(rim.intersection(sbox(-30, -12, -22.8, 12))), z - 0.3, z + 0.34, p.ochre, p.cut)
        s.poly(rim.intersection(sbox(24.2, 0, 30, 12)), z - 0.3, z + 0.32, p.ochre, p.cut)
        hold_below(s, p, False)
        catwalk(s, p, z)
        stairs(s, p, Z["main"], z)
        for q, zc in LIDS:
            s.poly(q, zc - 0.05, zc, p.cut)
        st = D.flip(PL.band(-26.0, -23.1, lambda x: -hw(6.0, x), lambda x: hw(6.0, x)))      # over the ramp
        s.poly(st, z - 0.45, z + 0.30, p.ochre, p.cut)
        rim2 = sbox(-23.3, -7.0, -12.05, 7.0).difference(sbox(-23.0, -6.72, -12.0, 6.72))
        s.poly(rim2.intersection(sbox(-24, -8, -12, 1)), z - 0.3, z + 0.34, p.ochre, p.cut)
    ph = {}                                               # floors
    if art:
        corridor_floor(d, p, ["corrU"])
        passage_floor(d, p, ["svcS", "svcP", "fdS", "fdP"])
        L = sbox(LIFT[0] - 1.12, -1.12, LIFT[0] + 1.12, 1.12)
        plate_floor(d, p, "lobby", [p.floor, p.floor2, p.floor3], 1.0, L)
        plate_floor(d, p, "alcove", [p.floor, p.floor3], 1.0)
        plate_floor(d, p, "galley", [p.mess, p.mess2], 1.0)
        plate_floor(d, p, "grow", [p.floor3, p.floor], 0.8)
        plate_floor(d, p, "crew", [p.mess, p.mess2], 1.3)
        plate_floor(d, p, "cap", [p.mess2, p.mess], 1.3)
        plate_floor(d, p, "survey", [p.hold, p.hold2, p.floor3], 1.6)
        plate_floor(d, p, "wash", [p.med2, p.med], 0.6)
        plate_floor(d, p, "trunkU", [p.floor3], 0.8)
        plate_floor(d, p, "arms", [p.floor3, p.hold], 1.0)
        plate_floor(d, p, "fd", [p.floor, p.floor2, p.floor3], 0.9)
        # far side: bare hull with its runs behind the passage; lined where a room reaches the hull
        lining(s, p, 1.2, 24.2, z, z + 2.35, 0.24, closed=False, seed=2)
        runs(s, 1.2, 24.0, z, 0.36, ((0.30, 0.09, p.orange), (0.62, 0.05, p.steel), (0.95, 0.10, p.pwr), (1.28, 0.06, p.cln), (1.58, 0.06, p.dat), (1.92, 0.11, p.frame)))
        lights(s, p, 1.4, 24.0, z + 2.12, 0.36, m=p.lamp)
        lining(s, p, -12.9, 1.1, z, z + 2.45, 0.0, y=8.32, seed=4, holes=((-7.2, -3.8),))
        lights(s, p, -12.0, 1.0, z + 2.1, 0, y=8.18, m=p.cool)
        lining(s, p, -23.0, -13.0, z, z + 2.35, 0.0, y=6.80, closed=False, seed=5)
        runs(s, -23.0, -13.1, z, 0.0, ((1.0, 0.10, p.pwr), (1.35, 0.06, p.cln), (1.8, 0.12, p.frame)), y=6.62)
        lights(s, p, -22.8, -13.1, z + 2.1, 0, y=6.62, m=p.cool)
        s.poly(sbox(-13.15, 6.8, -12.9, 8.45), z - 0.1, z + 2.45, p.skin, p.cut)       # where the bay steps out, and back in
        s.poly(sbox(1.1, 7.0, 1.32, 8.45), z - 0.1, z + 2.45, p.cream2, p.cut)
        # the bay's outer door: two leaves, their rails, a wheel
        for a, c in ((-7.0, -5.52), (-5.48, -4.0)):
            s.box(a, c, 8.25, 8.33, z + 0.05, z + 2.30, p.frame)
            for h in (0.5, 1.2, 1.9):
                s.box(a + 0.12, c - 0.12, 8.22, 8.26, z + h - 0.06, z + h + 0.06, p.dark)
        s.box(-7.25, -3.75, 8.14, 8.24, z + 2.28, z + 2.42, p.yellow)
        for x in (-7.12, -3.88):
            s.box(x - 0.08, x + 0.08, 8.14, 8.30, z, z + 2.3, p.yellow)
        low = unary_union([sbox(3.0, 5.0, 4.4, 7), sbox(10.8, 4.4, 12.6, 6), sbox(17.4, 3.4, 18.7, 5), sbox(20.9, 3, 23.4, 4.2)])
        d.open = d.open.difference(WELL.buffer(0.3, join_style=2))          # rails there, no wall
        d.walls(p.cream, p.cut, low=low)
        d.door_frames(p.frame, p.dark, p.yellow, p.orange)
        # two pressure hatches across the corridor: frames only, open
    k = D.Things(b, p.cut) if art else _Plan()
    furnish_upper(d, s, p, k, z)
    if art:
        lift_ways(s, p, z)
        for _, x, _, y, rr in LAD:
            hatch_hole(s, p, x, -y, z, rr)
        b.lamps[:] = LAMPS["up"]
    if art:
        s.done()
    return d


class _Plan:
    """stands in for the furniture maker when only the ground plan is wanted (sizes were kept from the picture's run)"""
    def __init__(self):
        self.sz = json.load(open(os.path.join(HERE, "brask_kit_sizes.json")))

    def put(self, n, x, y, z, rot, wall=True, top=None, sc=(1, 1, 1), up=0.0):
        lo, hi = self.sz[n]
        w, dp = (hi[0] - lo[0]) * sc[0], (hi[1] - lo[1]) * sc[1]
        q = sbox(-w / 2, -dp if wall else -dp / 2, w / 2, 0 if wall else dp / 2)
        q = affinity.translate(affinity.rotate(q, rot, origin=(0, 0)), x, y)
        return q if lo[2] + up < 1.3 and hi[2] + up > 0.2 else None


def furnish_upper(d, s, p, k, z):
    B = d.blocks
    rng = random.Random(11)
    wP = lambda x: -(hw(z + 0.1, x) - 1.30) + 0.06  # noqa: E731   plan y of the inner wall before the left passage
    # galley: the long counter against the corridor wall, stores by the stern wall, two tables
    for x in (-10.9, -9.5, -8.1):
        put(d, k, "b_galley", x, -2.24, "P", 1.35)
    put(d, k, "B_tankwall", -6.7, -2.24, "P", 1.3)
    put(d, k, "B_shelf", -5.4, -2.24, "P", 1.3)
    for x, y in ((-8.7, 1.7), (-5.0, 1.7)):
        B.append(table(s, p, x, -y, z, 2.3, 0.85))
        plates(s, p, x, -y, z + 0.76, 4, rng)
    B.append(table(s, p, -8.7, -4.9, z, 2.3, 0.85))
    plates(s, p, -8.7, -4.9, z + 0.76, 3, rng)
    put(d, k, "B_lockers", -11.94, 0.2, "A", 1.05)
    put(d, k, "B_lockers", -11.94, 1.45, "A", 1.05)
    s.box(-6.2, -3.0, -6.32, -5.7, z, z + 0.45, p.seat)            # a bench under the near wall
    s.box(-6.2, -3.0, -6.34, -6.16, z + 0.45, z + 0.80, p.seat)
    B.append(sbox(-6.2, -6.4, -3.0, -5.7))
    s.poly(sbox(-6.9, -5.4, -2.9, -3.1), z, z + 0.012, p.rug)
    # grow room: beds of green under violet lamps
    for y, xa, xb in ((2.75, -1.15, 1.02), (4.85, -1.85, 0.0)):
        s.box(xa, xb, -y - 0.42, -y + 0.42, z, z + 0.62, p.white)
        s.box(xa + 0.07, xb - 0.07, -y - 0.35, -y + 0.35, z + 0.62, z + 0.66, p.soil)
        for i in range(20):
            a, c = rng.uniform(xa + 0.15, xb - 0.15), -y + rng.uniform(-0.28, 0.28)
            h = rng.uniform(0.12, 0.42)
            s.box(a - 0.09, a + 0.09, c - 0.09, c + 0.09, z + 0.66, z + 0.66 + h, p.green, rng.uniform(0, 1.5))
        B.append(sbox(xa, -y - 0.42, xb, -y + 0.42))
        s.box(xa + 0.1, xb - 0.1, -y - 0.03, -y + 0.03, z + 1.32, z + 1.37, p.grow)
        for a in (xa + 0.08, xb - 0.08):
            s.rod((a, -y, z + 0.6), (a, -y, z + 1.35), 0.025, p.frame)
    put(d, k, "seedlings", -1.35, -2.24, "P", 1.2)
    # crew quarters: four bunks, lockers, a table to play cards at
    for x0, m in ((1.45, p.rug), (3.85, p.blue)):
        B.append(bed(s, p, x0, x0 + 2.0, 1.32, 2.22, z, m, "x0"))
        s.box(x0 + 2.0, x0 + 2.08, 1.32, 2.22, z, z + 1.15, p.frame)
    yr = lambda x: hw(z + 0.1, x) - 1.30 - 0.06  # noqa: E731
    B.append(bed(s, p, 1.5, 3.5, -yr(3.5) + 0.02, -yr(3.5) + 0.92, z, p.blue))
    B.append(bed(s, p, 4.0, 6.0, -yr(6.0) + 0.02, -yr(6.0) + 0.92, z, p.kick))
    s.box(3.55, 3.95, -yr(4.0) + 0.02, -yr(4.0) + 0.5, z, z + 0.55, p.wood)
    s.rod((3.75, -yr(4.0) + 0.25, z + 0.55), (3.75, -yr(4.0) + 0.25, z + 0.78), 0.07, p.lamp)
    B.append(table(s, p, 4.4, -1.6, z, 1.5, 0.8))
    for i in range(5):
        a = 3.9 + i * 0.22
        s.box(a, a + 0.09, -1.7 + rng.uniform(-0.1, 0.2), -1.58 + rng.uniform(-0.1, 0.2), z + 0.765, z + 0.775, rng.choice((p.white, p.rug)))
    for y in (2.3, 3.55):
        put(d, k, "B_lockers", 8.94, y, "F", 1.3)
    s.poly(sbox(3.2, -2.9, 5.6, -0.3), z, z + 0.012, p.rug)
    # captain: bed, desk by the forward wall, a rug, shelves
    put(d, k, "capbed", 12.6, -2.24, "P", 1.3)
    put(d, k, "capdesk", 13.94, 2.5, "F", 1.3)
    s.poly(sbox(10.2, -2.9, 12.6, -0.2), z, z + 0.012, p.rug)
    put(d, k, "charttable", 11.2, 1.5, 90, 1.2, sc=(0.75, 0.75, 1))
    put(d, k, "B_shelf", 9.06, 2.7, "A", 1.05)
    # drone and survey bay: the drone on its rail, racks along the hull, the scan desk
    s.box(-6.6, -4.4, 4.9, 7.9, z, z + 0.10, p.dark)
    for x in (-6.35, -4.65):
        s.box(x - 0.07, x + 0.07, 4.9, 8.1, z + 0.10, z + 0.20, p.yellow)
    s.box(-6.1, -4.9, 5.7, 6.9, z + 0.20, z + 0.42, p.frame)
    for a, c in ((-0.62, -0.62), (0.62, -0.62), (-0.62, 0.62), (0.62, 0.62)):
        s.rod((-5.5, 6.3, z + 0.62), (-5.5 + a, 6.3 + c, z + 0.66), 0.05, p.dark)
        s.rod((-5.5 + a, 6.3 + c, z + 0.60), (-5.5 + a, 6.3 + c, z + 0.74), 0.30, p.cream2, 14)
        s.rod((-5.5 + a, 6.3 + c, z + 0.74), (-5.5 + a, 6.3 + c, z + 0.76), 0.20, p.dark, 12)
    s.rod((-5.5, 6.3, z + 0.42), (-5.5, 6.3, z + 0.86), 0.34, p.orange, 14)
    s.rod((-5.5, 6.3, z + 0.86), (-5.5, 6.3, z + 0.92), 0.16, p.cyan, 12)
    B.append(sbox(-6.6, 4.9, -4.4, 8.3))
    put(d, k, "scanstation", -10.8, -8.12, "P", 1.9)
    put(d, k, "dronerack", -8.6, -8.12, "P", 1.6)
    put(d, k, "b_workbench", -2.6, -8.12, "P", 2.0)
    put(d, k, "partsrack", -0.6, -8.12, "P", 2.1)
    put(d, k, "samplelocker", 0.95, -4.2, "F", 1.2)
    put(d, k, "B_toolboard", -11.94, -6.9, "A", 1.2, solid=False)
    put(d, k, "crate", -11.3, -4.5, 5, 1.0)
    # washroom
    put(d, k, "K_shower", 1.85, wP(1.9), "P", 2.1)
    put(d, k, "K_shower", 2.75, wP(2.75), "P", 2.1)
    put(d, k, "head", 4.45, wP(4.45), "P", 1.9)
    put(d, k, "sink", 4.94, -4.35, "F", 1.3)
    # armoury
    put(d, k, "weaponrack", 7.9, wP(7.9), "P", 1.8)
    put(d, k, "chargebench", 10.34, -4.2, "F", 1.45, sc=(0.42, 1, 1))
    put(d, k, "toolbox", 7.0, -4.2, 20, 1.0, solid=False)
    # lockers
    put(d, k, "B_lockers", 11.15, wP(11.15), "P", 1.95)
    put(d, k, "B_suitrack", 12.4, wP(12.4), "P", 2.0)
    put(d, k, "B_lockers", 13.4, wP(13.5), "P", 1.95)
    # lift lobby
    put(d, k, "suitlocker", 14.9, wP(14.9), "P", 2.0)
    put(d, k, "rescuesuit", 18.0, wP(18.0), "P", 2.0)
    put(d, k, "B_firepoint", 18.94, -1.7, "F", 1.5)
    put(d, k, "screenwall", 18.94, 2.2, "F", 1.5, sc=(0.8, 1, 1), solid=False)
    s.box(14.7, 16.0, -hw(z, 16.0) + 1.36, -hw(z, 16.0) + 1.80, z, z + 0.46, p.seat)
    B.append(sbox(14.7, -hw(z, 16.0) + 1.3, 16.0, -hw(z, 16.0) + 1.80))
    flight_deck(d, s, p, z)
    B += [Point(x, -y).buffer(rr + 0.05) for _, x, _, y, rr in LAD if rr]


SEATS = {"pilot": (25.25, -0.85), "second": (25.25, 0.85), "captain": (22.2, 0.0), "left": (22.5, -2.30), "right": (22.5, 2.30)}


def flight_deck(d, s, p, z):
    """the deck he passed in grey on 12-31: the dash wraps along the glass, two pilots, the captain raised behind, side desks"""
    I = lambda x: hw(z, x) - 0.24  # noqa: E731
    for sd in (1, -1):
        pts = [(27.0, 0.0), (26.9, sd * 1.10), (26.35, sd * min(2.2, I(26.35))), (25.5, sd * min(2.85, I(25.5) - 0.05)), (24.7, sd * (I(24.7) - 0.10))]
        q = desk_line(s, p, pts, (24.0, 0.0), z, 0.94, 0.68, 0.55)
        d.blocks.append(q)
        a, c = 21.55, 23.95
        w = 0.80
        pts = [(a, sd * (I(a) - w)), ((a + c) / 2, sd * (I((a + c) / 2) - w)), (c, sd * (I(c) - w))]
        q = desk_line(s, p, pts, (22.5, 0.0), z, 1.0, 0.72, 0.58, upright=0.42 if sd > 0 else 0.0)
        d.blocks.append(q)
    s.box(24.95, 26.4, -0.22, 0.22, z, z + 0.60, p.con)                     # throttles between the pilots
    for i in range(5):
        s.box(25.1 + i * 0.25, 25.2 + i * 0.25, -0.13, -0.04, z + 0.60, z + 0.66, p.amber)
        s.box(25.1 + i * 0.25, 25.2 + i * 0.25, 0.04, 0.13, z + 0.60, z + 0.72, p.steel)
    d.blocks.append(sbox(24.95, -0.22, 26.4, 0.22))
    x, y = SEATS["captain"]
    s.poly(Point(x, y).buffer(1.02), z, z + 0.20, p.frame, p.floor2)
    s.poly(Point(x, y).buffer(1.02).difference(Point(x, y).buffer(0.92)), z + 0.20, z + 0.225, p.orange)
    seat(s, p, x, -y, z + 0.20, 0.0, p.cap, 1.12)
    for sd in (1, -1):
        s.box(x + 0.15, x + 0.62, sd * 0.66 - 0.13, sd * 0.66 + 0.13, z + 0.2, z + 0.92, p.con)
        s.box(x + 0.18, x + 0.59, sd * 0.66 - 0.10, sd * 0.66 + 0.10, z + 0.92, z + 0.945, p.cyan)
    d.blocks.append(sbox(x - 0.45, -0.80, x + 0.62, 0.80))
    for n, yaw in (("pilot", 0.0), ("second", 0.0), ("left", math.pi / 2), ("right", -math.pi / 2)):
        x, y = SEATS[n]
        d.blocks.append(seat(s, p, x, -y, z, yaw, p.seat).buffer(-0.06))


LAMPS = {  # x, y (her left +), z over the ground, strength, colour
    "up": [[-20.0, 0.0, 8.4, 1.0, 0.82, 0.92, 1.0], [-14.5, 0.0, 8.4, 0.9, 0.82, 0.92, 1.0], [-9.0, -2.0, 8.0, 1.0, 1.0, 0.82, 0.58], [-4.6, -2.0, 8.0, 0.9, 1.0, 0.82, 0.58],
           [-0.4, -4.0, 7.6, 0.8, 0.95, 0.66, 0.98], [4.6, -1.8, 8.0, 0.95, 1.0, 0.80, 0.56], [11.6, -1.0, 8.0, 0.95, 1.0, 0.78, 0.54], [-9.0, 6.0, 8.0, 0.9, 0.82, 0.92, 1.0],
           [-2.4, 6.0, 8.0, 0.9, 0.82, 0.92, 1.0], [3.0, 4.6, 8.0, 0.7, 0.92, 0.96, 1.0], [8.4, 4.4, 8.0, 0.7, 1.0, 0.80, 0.56], [12.2, 4.2, 8.0, 0.6, 1.0, 0.86, 0.66],
           [16.5, 1.6, 8.0, 1.0, 1.0, 0.86, 0.64], [21.4, 0.0, 8.0, 0.75, 0.62, 0.88, 1.0], [25.2, 0.0, 7.6, 0.8, 0.55, 0.85, 1.0]],
    "main": [[-19.5, 0.0, 6.6, 1.1, 0.82, 0.92, 1.0], [-14.0, 0.0, 6.6, 1.1, 0.82, 0.92, 1.0], [-8.0, 0.0, 6.6, 1.1, 0.82, 0.92, 1.0], [-1.2, -1.4, 5.2, 1.0, 0.86, 0.96, 1.0],
             [4.6, -1.2, 5.0, 0.95, 1.0, 0.82, 0.58], [9.0, -0.8, 5.0, 0.9, 1.0, 0.74, 0.42], [12.7, -0.6, 5.0, 0.8, 0.80, 0.95, 0.98], [0.2, 4.0, 5.0, 0.8, 1.0, 0.82, 0.58],
             [16.6, 1.4, 5.0, 1.0, 1.0, 0.86, 0.64], [22.0, 0.0, 5.4, 0.8, 0.60, 0.90, 0.95], [-5.8, -6.9, 4.8, 0.7, 0.82, 0.92, 1.0]]}


# ------------------------------------------------------------------ main storey
def main_deck(b, p, art=True):
    s = D.Soup(b)
    z = Z["main"]
    d = plan("main", s)
    out = outline("main", 0.2)
    if art:
        s.poly(out.buffer(-0.08), z - 0.22, z - 0.12, p.dark)
        rim = out.difference(out.buffer(-0.16, join_style=2))
        near = rim.intersection(sbox(-21.4, -12, 30, 0.6)).union(rim.intersection(sbox(-21.4, 6.2, -12, 9)) if False else Polygon())
        s.poly(near, z - 0.3, z + 0.34, p.ochre, p.cut)
        for q, zc in LIDS:
            s.poly(q, zc - 0.05, zc, p.cut)
        s.poly(sbox(-14.6, 5.5, -7.4, 8.5), z - 0.2, z + 0.10, p.cut)                    # tops of the fuel bays
        s.poly(sbox(-14.6, -8.5, -7.5, -5.5), z - 0.2, z + 0.10, p.cut)
        for sd in (1, -1):
            for x in (-12.9, -9.4):
                s.rod((x, sd * 7.0, z + 0.05), (x, sd * 7.0, z + 0.22), 0.72, p.fue, 20)
                s.rod((x, sd * 7.0, z + 0.22), (x, sd * 7.0, z + 0.26), 0.30, p.yellow, 14)
        for sd in (1, -1):                                       # the rear legs' housings, cut
            q = Polygon([(-21.4, sd * 5.3), (-15.6, sd * 5.3), (-16.4, sd * 8.2), (-20.6, sd * 8.2)])
            s.poly(q, z - 0.5, z + 0.27, p.ochre, p.cut)
        hold_below(s, p, False)
        catwalk(s, p, Z["up"], True)
        stairs(s, p, z, Z["up"])
        corridor_floor(d, p, ["corrM"])
        passage_floor(d, p, ["svcMS", "svcMP", "svcMC", "nose"])
        plate_floor(d, p, "med", [p.med, p.med2], 0.75)
        plate_floor(d, p, "shop", [p.floor, p.floor3, p.floor2], 1.2)
        plate_floor(d, p, "power", [p.floor3, p.hold], 1.0)
        plate_floor(d, p, "life", [p.floor2, p.floor], 1.0)
        plate_floor(d, p, "store", [p.floor3, p.floor], 1.2)
        plate_floor(d, p, "trunkM", [p.floor3], 0.8)
        plate_floor(d, p, "dock", [p.floor2, p.floor], 0.8)
        L = sbox(LIFT[0] - 1.12, -1.12, LIFT[0] + 1.12, 1.12)
        plate_floor(d, p, "prep", [p.floor, p.floor2, p.floor3], 1.0, L)
        plate_floor(d, p, "av", [p.floor3, p.floor], 0.9)
        zf = Z["main"]
        lining(s, p, -4.4, 19.7, zf, zf + 2.4, 0.20, closed=False, seed=8)
        runs(s, 5.2, 14.0, zf, 0.32, ((0.36, 0.09, p.orange), (0.75, 0.06, p.cln), (1.1, 0.10, p.pwr), (1.5, 0.06, p.dat), (1.9, 0.11, p.frame)))
        runs(s, -4.4, 7.4, zf, 0.40, ((1.45, 0.07, p.wtr), (1.75, 0.05, p.steel), (2.0, 0.10, p.air)))
        lights(s, p, -4.0, 19.4, zf + 2.15, 0.34)
        lining(s, p, 19.8, 24.8, 3.4, 5.35, 0.22, closed=False, seed=9, bays=1.25)
        lights(s, p, 20.0, 24.6, 5.05, 0.36, m=p.cool)
        low = unary_union([sbox(8.6, 2.9, 10.6, 5.2), sbox(-3.4, 5, -1.6, 7)])
        d.walls(p.cream, p.cut, low=low)
        d.door_frames(p.frame, p.dark, p.yellow, p.orange)
        # step up into the avionics room
        for i, x in enumerate((19.35, 19.62)):
            s.box(x, 19.98, -0.5, 0.5, zf, zf + 0.2 * (i + 1), p.floor2)
            s.box(x, x + 0.05, -0.5, 0.5, zf, zf + 0.2 * (i + 1) + 0.01, p.yellow)
        # the docking port seen from inside: its round frame in the right side
        s.box(-7.0, -4.7, -8.52, -8.40, zf, zf + 0.34, p.redl if False else p.orange)
        s.poly(sbox(-6.9, -8.3, -4.7, -7.75), zf, zf + 0.014, p.yellow)
    k = D.Things(b, p.cut) if art else _Plan()
    furnish_main(d, s, p, k, z)
    if art:
        lift_ways(s, p, z)
        ladder(s, p, 5.42, 4.70, z, z + 2.6)
        ladder(s, p, 21.2, 2.0, 3.4, 5.5)
        ladder(s, p, 3.0, -5.10, z, z + 1.6)
        b.lamps[:] = LAMPS["main"]
    if art:
        s.done()
    return d


def furnish_main(d, s, p, k, z):
    B = d.blocks
    rng = random.Random(21)
    B.append(sbox(STAIR[0] + 1.6, 4.35, STAIR[1] + 0.1, 5.5))      # under the stairs' upper half
    # hold: its floor stays empty; all it needs hangs on the walls
    put(d, k, "B_emlocker", -4.56, 3.9, "F", 2.0, solid=False)
    put(d, k, "B_firepoint", -4.56, -.55, "F", 1.6, solid=False)
    for x in (-11.6, -10.3, -9.0):
        put(d, k, "B_jumpseats_up", x, -5.28, "P", 1.5, solid=False)
    put(d, k, "cargonet", -6.6, -5.28, "P", 1.8, solid=False)
    # med bay: two beds along the corridor wall, one table under the lamp in the middle, cupboards on the forward wall
    put(d, k, "medbed", -3.2, -1.64, "P", 1.0)
    put(d, k, "medbed", 1.15, -1.64, "P", 1.0)
    x, y = -1.3, -1.7
    s.box(x - 0.18, x + 0.18, y - 0.18, y + 0.18, z, z + 0.62, p.frame)
    s.box(x - 1.0, x + 1.0, y - 0.36, y + 0.36, z + 0.62, z + 0.76, p.white)
    s.box(x - 0.95, x + 0.60, y - 0.31, y + 0.31, z + 0.76, z + 0.84, p.cln)
    s.box(x + 0.64, x + 0.94, y - 0.24, y + 0.24, z + 0.76, z + 0.88, p.white)
    s.rod((x - 1.35, y + 0.55, z), (x - 1.35, y + 0.55, z + 1.75), 0.05, p.steel)
    s.rod((x - 1.35, y + 0.55, z + 1.75), (x - 0.35, y + 0.10, z + 1.70), 0.04, p.steel)
    s.rod((x - 0.35, y + 0.10, z + 1.56), (x - 0.35, y + 0.10, z + 1.70), 0.27, p.white, 14)
    s.rod((x - 0.35, y + 0.10, z + 1.54), (x - 0.35, y + 0.10, z + 1.56), 0.20, p.cool, 14)
    B.append(sbox(x - 1.0, y - 0.36, x + 1.0, y + 0.36))
    B.append(Point(x - 1.35, y + 0.55).buffer(0.1))
    put(d, k, "b_medlocker", 2.24, 0.4, "F", 1.45)
    put(d, k, "sink", 2.24, 1.7, "F", 1.35)
    put(d, k, "medlocker", 2.24, 2.75, "F", 1.45)
    s.box(-4.3, -3.1, -3.95, -3.4, z, z + 0.50, p.white)             # a cot, folded low, by the near wall
    s.box(-4.25, -3.15, -3.9, -3.45, z + 0.5, z + 0.58, p.cln)
    B.append(sbox(-4.3, -4.0, -3.1, -3.4))
    s.box(-2.0, -1.0, -4.05, -3.75, z, z + 0.62, p.white)
    s.box(-1.62, -1.38, -4.02, -3.78, z + 0.62, z + 0.66, p.redl)
    B.append(sbox(-2.0, -4.1, -1.0, -3.75))
    # workshop: the fabricator, the bench, bins
    put(d, k, "fabricator", 5.55, 1.55, 0, None, sc=(0.85, 0.85, 1))
    put(d, k, "b_workbench", 3.0, -1.64, "P", 1.3)
    put(d, k, "matbins", 2.36, 1.6, "A", 0.95, sc=(0.8, 0.8, 1))
    put(d, k, "hopper", 6.94, -.6, "F", 1.3, sc=(0.6, 0.7, 0.9))
    # power: the plant in the middle, cells on the forward wall, fuses
    put(d, k, "M_powerplant", 9.0, 1.15, 0, None, sc=(0.85, 0.75, 1))
    put(d, k, "M_cellrack", 11.14, -.7, "F", 1.3)
    put(d, k, "fusewall", 7.7, -1.64, "P", 1.3, sc=(0.8, 0.5, 1))
    # life support
    put(d, k, "M_scrubber", 13.45, .45, 90, 1.7, sc=(0.9, 0.9, 1))
    put(d, k, "M_reclaimer", 13.5, 1.75, 90, 1.5, sc=(0.8, 0.9, 1))
    put(d, k, "B_tankwall", 11.26, .8, "A", 1.0)
    # general stores: racks along the hull, crates
    for x in (-3.3, 1.85):
        put(d, k, "partsrack", x, -5.02, "P", 1.6)
    put(d, k, "B_shelf", 3.75, -4.95, "P", 1.6)
    put(d, k, "crate", -1.75, -4.62, 0, 1.0, sc=(0.8, 0.8, 1))
    put(d, k, "toolbox", 4.6, -3.25, 90, 1.0, solid=False)
    # prep room: suits on both sides of the lift
    put(d, k, "suitlocker", 15.75, -3.72, "P", 2.0)
    put(d, k, "gearrack", 17.7, -3.05, "P", 1.8, sc=(0.8, 0.8, 1))
    s.box(15.2, 17.4, -3.10, -2.72, z, z + 0.46, p.seat)
    B.append(sbox(15.2, -3.15, 17.4, -2.72))
    # avionics: racks of blinking boxes against the hull
    for x in (22.75, 23.75):
        yy = -(hw(3.45, x) - 0.46)
        s.box(x - 0.44, x + 0.44, -yy - 0.72, -yy, 3.4, 5.0, p.con2)
        for i in range(6):
            s.box(x - 0.38, x + 0.38, -yy - 0.735, -yy - 0.72, 3.52 + i * 0.24, 3.70 + i * 0.24, p.dark)
            for j in range(5):
                s.box(x - 0.33 + j * 0.14, x - 0.27 + j * 0.14, -yy - 0.75, -yy - 0.735, 3.58 + i * 0.24, 3.63 + i * 0.24, rng.choice((p.greenl, p.cyan, p.amber, p.dark)))
        B.append(sbox(x - 0.44, -yy - 0.72, x + 0.44, -yy))
    for x in (20.9, 22.2, 23.4):
        yy = hw(3.45, x + 0.4) - 0.42
        s.box(x - 0.45, x + 0.45, -yy, -yy + 0.55, 3.4, 4.05, p.con)
        s.box(x - 0.36, x + 0.36, -yy + 0.08, -yy + 0.46, 4.05, 4.07, p.cyan if x < 23 else p.greenl)
        B.append(sbox(x - 0.45, -yy - 0.1, x + 0.45, -yy + 0.55))
    # docking room: a small panel by the port, two hooks with vacuum gear
    s.box(-4.95, -4.60, -7.3, -6.5, z, z + 0.92, p.con)
    s.box(-4.96, -4.94, -7.2, -6.6, z + 0.55, z + 0.86, p.amber)
    B.append(sbox(-4.95, -7.3, -4.5, -6.5))


# ------------------------------------------------------------------ pictures
def start(b=None):
    H.clear()
    C.HGT[0] = BR.RANGE
    H.BASE[0] = 0.0
    b = T.B()
    return b, Paints(b)


def make(deck):
    b, p = start()
    hl = hull(b, deck, p)
    H.ready(b, hl)
    d = (upper if deck == "up" else main_deck)(b, p)
    for o in [o for o in b.root.children_recursive if o.type == "MESH"]:
        for sl in o.material_slots:
            m = sl.material
            if m is not None and not m.name.startswith(("d_", "g_")) and "mode" not in m.node_tree.nodes:
                H.to_modes(m)
    # everything into one mesh: far quicker to draw
    obs = [o for o in b.root.children_recursive if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    b.glow = []
    return b, d


def do_deck(sc, tmp, out, deck):
    import time
    t = time.time()
    b, d = make(deck)
    ob = next(o for o in b.root.children_recursive if o.type == "MESH")
    w, h, up, rt = BR.fit([ob], BR.MPP)
    print('built', deck, len(ob.data.polygons), 'faces', round(time.time() - t), 's', flush=True)
    BR.keep(out, "c_" + deck, S.shoot(b, sc, tmp, w, h, BR.MPP, up, rt, ao=1.1, dark=0.36))
    sz = {n: [[round(float(v), 3) for v in q] for q in (lo, hi)] for n, (_, lo, hi) in _sizes(b).items()}
    if sz:
        fp = os.path.join(HERE, "brask_kit_sizes.json")
        old = json.load(open(fp)) if os.path.exists(fp) else {}
        old.update(sz)
        json.dump(dict(sorted(old.items())), open(fp, "w"), indent=0)


_LAST = [None]


def _sizes(b):
    return _LAST[0].made if _LAST[0] else {}


_T0 = D.Things.__init__


def _ti(self, *a):
    _T0(self, *a)
    _LAST[0] = self


D.Things.__init__ = _ti


# ------------------------------------------------------------------ what moves in there
def do_bits(sc, tmp, out):
    def one(name, fn, ao=0.5, ground=False):
        b, p = start()
        s = D.Soup(b)
        fn(s, p)
        obs = s.done()
        w, h, up, rt = BR.fit(obs, BR.MPP, 3)
        BR.keep(out, "b_" + name, S.shoot(b, sc, tmp, w + w % 2, h + h % 2, BR.MPP, up, rt, ground=ground, ao=ao, dark=0.4))

    def car(s, p):
        r = LIFT[2] - 0.03
        q = sbox(-r, -r, r, r)
        s.poly(q, 0.0, 0.12, p.frame, p.floor2)
        s.poly(q.difference(sbox(-r + 0.12, -r + 0.12, r - 0.12, r - 0.12)), 0.10, 0.135, p.yellow)
        d = D.Deck.__new__(D.Deck)
        d.s = s
        d.lines(sbox(-r + 0.2, -r + 0.2, r - 0.2, r - 0.2), 0.25, 0.05, 0.125, p.seam, "y", h=0.006)
        for sx in (-1, 1):                               # rails on her left side and the two corners he can hold on to
            s.rod((sx * (r - 0.06), r - 0.06, 0.12), (sx * (r - 0.06), r - 0.06, 1.12), 0.04, p.yellow)
        for h in (0.62, 1.10):
            s.rod((-r + 0.06, r - 0.06, h), (r - 0.06, r - 0.06, h), 0.032, p.yellow)
        s.box(r - 0.42, r - 0.12, r - 0.28, r - 0.14, 0.12, 1.02, p.con)       # the lever box
        s.box(r - 0.38, r - 0.16, r - 0.30, r - 0.28, 0.72, 0.94, p.amber)
    one("lift", car)

    for t, w in (("d", D.DOOR_W), ("h", D.HATCH_W)):
        for ax in "xy":
            def leaf(s, p, w=w, ax=ax, t=t):
                f = (lambda a, c, e, g, z0, z1, m: s.box(a, c, e, g, z0, z1, m)) if ax == "x" else (lambda a, c, e, g, z0, z1, m: s.box(e, g, a, c, z0, z1, m))
                k = w / 2 - 0.02
                f(-k, k, -0.03, 0.03, 0.04, D.WALL_H - 0.02, p.frame if t == "d" else p.orange)
                f(-k, k, -0.032, 0.032, D.WALL_H - 0.03, D.WALL_H - 0.01, p.cut)
                for sd in (-1, 1):
                    f(-k + 0.10, k - 0.10, sd * 0.03, sd * 0.042, 0.16, D.WALL_H - 0.16, p.kick if t == "d" else p.orange2)
                    f(-0.12, 0.12, sd * 0.042, sd * 0.06, 0.40, 0.48, p.orange if t == "d" else p.dark)
                    f(-k, k, sd * 0.03, sd * 0.036, 0.06, 0.12, p.yellow)
            one("leaf_%s%s" % (t, ax), leaf, 0.2)

    for deck, top in (("main", Z["main"] + 0.30), ("up", Z["up"] - 0.5)):
        for k, st in ((0, 0.0), (1, 1.0)):
            b, p = start()
            obs = H.bake(H.build(ramp=st, detail=True))
            keep = []
            for o in obs:
                if H.part_of(o.get("part", o.name)) == "ramp":
                    q = D.clip(o, [((0, 0, top), (0, 0, 1))], p.cut)
                    if q is not None:
                        keep.append(q)
                else:
                    bpy.data.objects.remove(o, do_unlink=True)
            H.ready(b, keep)
            w, h, up, rt = BR.fit(keep, BR.MPP)
            r = S.shoot(b, sc, tmp, w, h, BR.MPP, up, rt, ao=1.1, dark=0.36)
            if r:
                BR.keep(out, "b_ramp%d_%s" % (k, deck), r)


# ------------------------------------------------------------------ where he can walk
def walk(out):
    """both storeys as room numbers + floor heights, checked: every room can be reached, every door passed"""
    b = type("B", (), {"root": None, "lamps": [], "glow": []})()
    ids, names = {}, []
    js = {"res": RES, "x0": X0, "z0": Y0, "w": NX, "h": NY, "g_m": 0.04, "decks": {}, "doors": [], "ladders": [], "rooms": names,
          "lift": {"x": LIFT[0], "z": LIFT[1], "r": LIFT[2], "car_h": 0.12, "stops": [["ground", 0.0], ["main", Z["main"]], ["up", Z["up"]]]},
          "seats": {k: [v[0], Z["up"], v[1]] for k, v in SEATS.items()}, "lamps": {("main" if k == "main" else "up"): v for k, v in LAMPS.items()}}
    ims = {}
    P = _Paper()
    for deck in ("main", "up"):
        d = (main_deck if deck == "main" else upper)(b, P, art=False)
        z = Z[deck]
        fr = d.free(0.22)
        car = sbox(LIFT[0] - LIFT[2], -LIFT[2], LIFT[0] + LIFT[2], LIFT[2])
        extra = []
        if deck == "main":
            fr = fr.union(sbox(-22.6, -3.9, -21.4, 3.9))                 # out to the ramp
        st = sbox(STAIR[0] - 0.35, -STAIR[3] + 0.12, STAIR[1] + 0.35, -STAIR[2] - 0.12)
        fr = fr.union(st)
        fr = max(D.geoms(fr), key=lambda g: g.area) if False else fr
        R = np.zeros((NY, NX), np.uint8)
        G = np.zeros((NY, NX), np.float32)
        free = D.raster([(fr, 255)], X0, Y0, NX, NY, RES) > 0
        for k, (kind, q) in d.rooms.items():
            if k not in ids:
                names.append([k, PL.R[k]["name"], kind, deck])
                ids[k] = len(names)
            m = D.raster([(q.buffer(0.45, join_style=2), 255)], X0, Y0, NX, NY, RES) > 0
            near = D.raster([(q, 255)], X0, Y0, NX, NY, RES) > 0
            R[near] = ids[k]
            R[m & (R == 0)] = ids[k]
            G[near] = d.fz[k]
            G[m & (G == 0)] = d.fz[k]
        if deck == "main":
            mm = D.raster([(sbox(-23, -4.2, -21.9, 4.2), 255)], X0, Y0, NX, NY, RES) > 0
            R[mm], G[mm] = ids["hold"], z
        yy, xx = np.mgrid[0:NY, 0:NX]
        wx, wy = X0 + (xx + 0.5) * RES, -(Y0 + (yy + 0.5) * RES)          # Blender metres
        for q in d.doors:                                                # a step up or down: a short slope through the doorway
            fa, fb = d.fz[q["a"]], d.fz[q["b"]]
            if fa != fb:
                n = np.array([-math.sin(q["ang"]), math.cos(q["ang"])])
                pt = np.array(q["p"])
                c = np.array(d.rooms[q["b"]][1].representative_point().coords[0])
                nb = d.rooms[q["b"]][1].distance(Point(*(pt + n * 0.6)))
                na = d.rooms[q["b"]][1].distance(Point(*(pt - n * 0.6)))
                n = n if nb < na else -n
                t = (wx - pt[0]) * n[0] + (wy - pt[1]) * n[1]
                u = np.abs(-(wx - pt[0]) * n[1] + (wy - pt[1]) * n[0])
                L = 0.75
                m = (np.abs(t) < L) & (u < q["w"] / 2 + 0.2)
                G[m] = (fa + (fb - fa) * np.clip((t + L) / (2 * L), 0, 1))[m]
        m = D.raster([(st, 255)], X0, Y0, NX, NY, RES) > 0
        if "stairs" not in ids:
            names.append(["stairs", "", "corr", "main"])
            ids["stairs"] = len(names)
        k = np.clip((wx - STAIR[0]) / (STAIR[1] - STAIR[0]), 0, 1)
        G[m] = (Z["main"] + (Z["up"] - Z["main"]) * k)[m]
        R[m] = ids["stairs"]
        free |= m
        R[~free] = 0
        cm = D.raster([(car, 255)], X0, Y0, NX, NY, RES) > 0
        if "lift" not in ids:
            names.append(["lift", "Lift", "corr", "main"])
            ids["lift"] = len(names)
        R[cm & free] = ids["lift"]
        im = np.zeros((NY, NX, 3), np.uint8)
        im[..., 0] = R
        im[..., 1] = np.clip(np.round(G / js["g_m"]), 0, 255)
        ims[deck] = im
        js["decks"][deck] = {"y": z, "map": "res://pixel/ships/brask_walk_%s.png" % deck, "cut": "brask_%s_cut" % deck, "lamps": LAMPS[deck]}
        for q in d.doors:
            a = -q["ang"]                                                # Blender's y is the game's -z
            js["doors"].append({"deck": deck, "x": round(q["p"][0], 2), "z": round(-q["p"][1], 2), "y": round((d.fz[q["a"]] + d.fz[q["b"]]) / 2 if q["t"] == "h" else q["z"], 2),
                                "t": q["t"], "w": q["w"], "d": [round(math.cos(a), 3), round(math.sin(a), 3)], "a": q["a"], "b": q["b"]})
    js["lift"]["id"], js["stairs"] = ids["lift"], ids["stairs"]
    js["stairs_mid"] = [round((STAIR[0] + STAIR[1]) / 2, 2), round((STAIR[2] + STAIR[3]) / 2, 2)]
    js["hull"] = [[round(x, 1), round(-y, 1)] for x, y in outline("main").simplify(0.15).exterior.coords[:-1]]
    for n, x, ya, yb, _ in LAD:
        js["ladders"].append({"id": n, "x": x, "z0": ya, "z1": yb, "y0": HIGH["av"] if n == "fore" else Z["main"], "y1": Z["up"],
                              "s0": _stand(ims["main"], x, ya, ids), "s1": _stand(ims["up"], x, yb, ids)})
    seen = reach(ims, js, ids)
    for deck, im in ims.items():                                         # what can't be reached is not floor
        im[~seen[deck] & (im[..., 0] != ids["lift"])] = 0
        Image.fromarray(im).save(os.path.join(out, "brask_walk_%s.png" % deck), optimize=True)
    json.dump(js, open(os.path.join(out, "brask_inside.json"), "w"), indent=1)


class _Paper:
    """paints nobody will see"""
    def __getattr__(self, k):
        return type("m", (), {"name": k})()


def _stand(im, x, z, ids):
    yy, xx = np.nonzero(im[..., 0])
    wx, wz = X0 + (xx + 0.5) * RES, Y0 + (yy + 0.5) * RES
    i = int(np.argmin(np.hypot(wx - x, wz - z)))
    return [round(float(wx[i]), 2), round(float(wz[i]), 2)]


def reach(ims, js, ids):
    """walk everywhere from the ramp, on foot only: doors, stairs, ladders (the lift is not needed)"""
    from collections import deque
    cell = lambda x, z: (int((z - Y0) / RES), int((x - X0) / RES))  # noqa: E731
    seen = {k: np.zeros((NY, NX), bool) for k in ims}
    q = deque([("main", *cell(-21.0, 0.0))])
    seen["main"][q[0][1:]] = True
    L = []
    for l in js["ladders"]:
        L.append((("main", *cell(*l["s0"])), ("up", *cell(*l["s1"]))))
    mid = 4.3
    while q:
        k, y, x = q.popleft()
        g = ims[k][y, x, 1] * js["g_m"]
        nb = [(k, y + 1, x), (k, y - 1, x), (k, y, x + 1), (k, y, x - 1)]
        for a, c in L:
            if (k, y, x) == a:
                nb.append(c)
            if (k, y, x) == c:
                nb.append(a)
        if ims[k][y, x, 0] == js["stairs"] and abs(g - mid) < 0.3:
            nb.append(("up" if k == "main" else "main", y, x))
        for n in nb:
            if 0 <= n[1] < NY and 0 <= n[2] < NX and ims[n[0]][n[1], n[2], 0] and not seen[n[0]][n[1:]]:
                if ims[n[0]][n[1], n[2], 0] == js["lift"]["id"]:                 # a hole while the car is elsewhere
                    continue
                if n[0] == k and abs(ims[k][n[1], n[2], 1] * js["g_m"] - g) > 0.30:
                    continue
                seen[n[0]][n[1:]] = True
                q.append(n)
    bad = 0
    inv = {v: k for k, v in ids.items()}
    for k in ims:
        for i in np.unique(ims[k][..., 0]):
            if i == 0 or inv[i] in ("stairs", "lift"):
                continue
            m = ims[k][..., 0] == i
            f = seen[k][m].mean()
            if f < 0.97:
                bad += 1
                print("NOT REACHED", k, inv[i], "%.0f%% of it" % (f * 100))
    for d in js["doors"]:                                                # both sides of every door
        n = (-d["d"][1], d["d"][0])
        for s in (-1, 1):
            ok = any(seen[d["deck"]][cell(d["x"] + n[0] * s * t + d["d"][0] * u, d["z"] + n[1] * s * t + d["d"][1] * u)] for t in (0.35, 0.5, 0.65) for u in (-0.2, 0, 0.2))
            if not ok:
                bad += 1
                print("DOOR BLOCKED", d["deck"], d["a"], d["b"], (d["x"], d["z"]), "side", s)
    print("walk: problems", bad, "| floor to stand on %.0f m2" % (sum(s.sum() for s in seen.values()) * RES * RES))
    sh = []
    for k in ims:
        a = np.zeros((NY, NX, 3), np.uint8)
        a[ims[k][..., 0] > 0] = (170, 70, 60)
        a[seen[k]] = (120, 190, 130)
        for d in js["doors"]:
            if d["deck"] == k:
                a[cell(d["x"], d["z"])] = (255, 255, 0)
        sh.append(a)
    Image.fromarray(np.concatenate(sh)).resize((NX * 2, NY * 4), Image.NEAREST).save("/tmp/brask_walk_look.png")
    return seen


# ------------------------------------------------------------------ into the game's files
def pack(out):
    js = BR.book(out)
    for stem, pre in (("brask_main_cut", "c_main"), ("brask_upper_cut", "c_up"), ("brask_bits_cut", "b_")):
        cs = BR.cells(out, pre)
        W = max(c["col"].shape[1] for c in cs) + 2
        W = max(W + (-W) % 8, 256)
        ci, ni, W, HH = S.pack(cs, W)
        Image.fromarray(BR.grade(ci)).save(os.path.join(out, stem + "_col.png"), optimize=True)
        Image.fromarray(ni).save(os.path.join(out, stem + "_nh.png"), optimize=True)
        js["atlases"][stem] = {"col": "res://pixel/ships/%s_col.png" % stem, "nh": "res://pixel/ships/%s_nh.png" % stem, "size": [W, HH]}
        for c in cs:
            n = {"c_main": "brask_main_cut", "c_up": "brask_up_cut"}.get(c["name"], "brask_" + c["name"][2:])
            js["pieces"][n] = BR.entry(c, stem, "interior")
        print(stem, W, HH)
    BR.write_book(out, js)


def main():
    out, what = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    if what in ("walk", "pack"):
        return walk(out) if what == "walk" else pack(out)
    C.SS = T.SS = S.SS
    sc = C.reset()
    sc.cycles.transparent_max_bounces = 8
    tmp = "/tmp/brask_%d.exr" % os.getpid()
    if what in ("main", "upper"):
        do_deck(sc, tmp, out, "up" if what == "upper" else "main")
    elif what == "bits":
        do_bits(sc, tmp, out)


if __name__ == "__main__":
    main()
