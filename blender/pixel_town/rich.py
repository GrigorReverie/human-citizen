"""Halden's buildings drawn again richer (before and after pictures, 2027-01-01): what stands on a working town's roofs and
walls (ducts, cables, tanks, skylights, sand blown into corners), corrugated sheds, solar cells, planked crates.
Same place, size, doors, windows and rules as town.py's, so the game's walls, lamps and ways stay right.
  python3 rich.py coarse <cells dir> office,shed,...     6 cm a dot with normals, heights, glow and shadow card (swap_cells.py)
  SHIP_AO=7 python3 rich.py fine <cells dir> town_office,...   2 cm a dot (zoom/pack_fine.py)
"""
import math
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import close as Q  # noqa: E402  (its doors, windows and walls come with it)
import town as T  # noqa: E402

many, DARK, EDGE = Q.many, Q.DARK, Q.EDGE
PIPE, SANDY, CREAM = (.47, .46, .43), (.80, .58, .37), (.84, .78, .64)


def drift(b, x0, y0, x1, y1, z, w=.5, seed=1):
    """sand blown into a corner: low heaps along a line, never an even strip"""
    rng = random.Random(seed)
    n = max(2, int(math.hypot(x1 - x0, y1 - y0) / .55))
    m = b.m("drift_sand", SANDY)
    for i in range(n):
        if rng.random() < .22:
            continue
        t = (i + rng.random()) / n
        r = w * rng.uniform(.5, 1.25)
        o = b.dome((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z), r, r * .24, m, segs=12)
        o.scale = (r * (1.5 if abs(x1 - x0) > abs(y1 - y0) else .8), r * (.8 if abs(x1 - x0) > abs(y1 - y0) else 1.5), r * .22)


def duct(b, pts, z, s=.34):
    """a square air duct over a roof on little feet, with its joints"""
    m, j = b.m("duct", (.56, .57, .56)), b.m("duct_joint", (.38, .38, .38))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        ln = abs(x1 - x0) + abs(y1 - y0)
        ax = abs(x1 - x0) > abs(y1 - y0)
        c = ((x0 + x1) / 2, (y0 + y1) / 2, z + .16 + s / 2)
        b.box(c, (ln + s, s, s) if ax else (s, ln + s, s), m)
        joints = []
        for t in np.arange(.3, ln, .8):
            p = (min(x0, x1) + t, y0) if ax else (x0, min(y0, y1) + t)
            joints.append(((p[0], p[1], z + .16 + s / 2), (.05, s + .05, s + .05) if ax else (s + .05, .05, s + .05)))
            joints.append(((p[0], p[1], z + .08), (.06, s, .16)))
        many(b, joints, j)


def cable(b, a, c, sag, r=.022, key="cable"):
    m = b.m(key, (.12, .12, .13))
    p = [(a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t, a[2] + (c[2] - a[2]) * t - sag * 4 * t * (1 - t)) for t in np.linspace(0, 1, 9)]
    for u, v in zip(p, p[1:]):
        b.line(u, v, r, m, segs=5)


def skylight(b, x, y, z, w, d):
    b.box((x, y, z + .10), (w, d, .20), b.m("sky_frame", (.40, .40, .39)))
    b.box((x, y, z + .21), (w - .16, d - .16, .03), b.m("glass", T.GLASS), glow=True)
    many(b, [((x - w / 2 + w * i / 3, y, z + .24), (.05, d - .1, .04)) for i in (1, 2)], b.m("sky_frame", (.40, .40, .39)))


def parapet(b, w, d, z, col):
    """a low wall round a flat roof with a pale coping, so the roof reads as a place"""
    m, c = b.m("parapet", tuple(v * .80 for v in col)), b.m("coping", tuple(min(1, v * 1.12) for v in col))
    for x, y, sx, sy in ((0, d / 2, w + .1, .16), (0, -d / 2, w + .1, .16), (w / 2, 0, .16, d), (-w / 2, 0, .16, d)):
        b.box((x, y, z + .14), (sx, sy, .30), m)
        b.box((x, y, z + .31), (sx + .08, sy + .08, .06), c)
    many(b, [((x, s * d / 2, z + .31), (.03, .26, .065)) for s in (-1, 1) for x in np.arange(-w / 2 + 1, w / 2, 1.5)], b.m("coping_gap", tuple(v * .55 for v in col)))


def ac(b, f, u, z):
    """a cooler hung on a wall, its pipe running up"""
    many(b, [f(u, .24, z, .80, .42, .56)], b.m("ac", (.70, .68, .62)))
    many(b, [f(u - .10, .455, z, .46, .02, .44)], b.m("ac_dark", (.17, .18, .19)))
    many(b, [f(u - .10, .47, z - .18 + k * .09, .46, .02, .025) for k in range(5)], b.m("ac_slat", (.50, .50, .47)))
    many(b, [f(u + .30, .06, z + .7, .05, .05, 1.0), f(u - .3, .2, z - .33, .05, .4, .05), f(u + .3, .2, z - .33, .05, .4, .05)], b.m("pipe_dk", (.30, .30, .30)))


FONT = {"A": "757755", "C": "744447", "E": "746447", "F": "746444", "G": "745557", "I": "722227", "L": "444447", "N": "577755", "O": "755557", "R": "756655",
        "S": "747117", "T": "722222", "U": "555557", "W": "555775", "D": "655556", "H": "557555", "0": "755557", "1": "262227", "2": "711747", "7": "711222", "4": "557111"}


def letters(b, f, u, z, word, h=.26, col=(.95, .88, .70), seed=3, glow=False):
    """a word on a sign or a wall, in strokes 3 wide and 6 high"""
    p = h / 6
    bx = []
    w = len(word) * 4 - 1
    side = 1 if f.s else -1            # (along a west wall u runs away from the reader)
    for i, ch in enumerate(word):
        for r, row in enumerate(FONT.get(ch, "000000")):
            for c in range(3):
                if int(row) >> (2 - c) & 1:
                    bx.append(f(u + side * (i * 4 + c - w / 2 + .5) * p, 0, z + (2.5 - r) * p, p * 1.02, .03, p * 1.02))
    o = many(b, bx, b.m("letters%s" % str(col), col))
    if glow:
        b.glow.append(o)


def k_office(b):
    r = T_OLD["office"](b)
    z = 6.36
    parapet(b, 12.0, 6.0, z, T.ALLOY)
    duct(b, [(2.6, 1.0), (-1.2, 1.0), (-1.2, -1.4)], z)
    skylight(b, 1.2, -1.2, z, 2.2, 1.2)
    # a water tank on a frame, a dish, a rail with cables
    for x in (-5.0, -4.0):
        for y in (-1.9, -.9):
            b.line((x, y, z), (x, y, z + .7), .04, b.m("pole", T.STEEL))
    b.cyl((-4.5, -1.4, z + 1.25), .68, 1.1, b.m("rooftank", (.60, .44, .30)), segs=20)
    for k in (.85, 1.25, 1.65):
        b.cyl((-4.5, -1.4, z + k), .70, .05, b.m("band", T.GRAPHITE), segs=20)
    b.dome((-4.5, -1.4, z + 1.8), .68, .2, b.m("rooftank", (.60, .44, .30)), segs=16)
    b.line((4.9, -2.0, z), (4.9, -2.0, z + 1.1), .05, b.m("pole", T.STEEL))
    b.dome((4.9, -2.1, z + 1.1), .55, .2, b.m("dish", T.ALLOY)).rotation_euler = (math.radians(55), 0, 0)
    for k in (0, .12):
        b.line((-5.6, 2.4 - k, z + .06), (3.0, 2.4 - k, z + .06), .025, b.m("cable", (.12, .12, .13)))
    drift(b, -5.6, -2.7, 5.4, -2.7, z, .34, 3)
    drift(b, 5.7, -2.5, 5.7, 2.6, z, .3, 5)
    S, W = Q.Face(0, -3.0, "S"), Q.Face(-6.0, 0, "W")
    ac(b, S, 5.55, 2.35)
    ac(b, W, -2.35, 5.1)
    ac(b, W, .1, 2.2)
    letters(b, Q.Face(0, -3.17, "S"), 1.0, 5.55, "CARGO OFFICE", .32, (.24, .18, .13))
    # a bay number painted on the wall, pipes down to the ground, a lower strip where sand has scoured the paint
    letters(b, Q.Face(-6.0, 0, "W"), 2.27, 2.35, "02", .7, (.72, .30, .18), 8)
    many(b, [S(-5.5, .07, 3.0, .09, .09, 5.9), S(-5.5, .2, .2, .09, .3, .09)] + [S(-5.5, .05, q, .2, .05, .05) for q in (.9, 2.2, 3.5, 4.8)], b.m("downpipe", (.42, .40, .37)))
    drift(b, -5.6, -3.3, -4.6, -3.3, 0, .5, 11)
    drift(b, -2.0, -3.25, 5.8, -3.25, 0, .42, 12)
    drift(b, -6.2, -2.6, -6.2, 2.8, 0, .42, 13)
    return r[0] + 1.6, r[1]


def k_shed(b):
    wall, dk = b.m("shedwall", T.DIRT, grad=((.70, .60, .48), 1.3)), b.m("shedrib", (.50, .42, .34))
    b.box((0, 3.3, 2.25), (10, .4, 4.5), wall)
    for x in (-4.8, 4.8):
        b.box((x, 0, 2.25), (.4, 7, 4.5), wall)
    # corrugated sheets, in two rows that lap, a few swapped for others
    many(b, [((-5.02, y, 2.25), (.05, .07, 4.4)) for y in np.arange(-3.4, 3.5, .22)], b.m("shedrib_l", (.78, .69, .56)))
    many(b, [((-5.03, 0, 2.45), (.05, 7, .05))] + [((-5.05, y, 2.45), (.03, .05, .09)) for y in np.arange(-3.3, 3.4, .44)], dk)
    for y, z, w, h, c in ((-1.9, 3.4, 1.3, 1.9, (.56, .36, .25)), (1.7, 1.3, 1.5, 2.3, (.46, .52, .50))):
        b.box((-5.03, y, z), (.06, w, h), b.m("sheet%.1f" % y, c))
        many(b, [((-5.06, y - w / 2 + k, z), (.05, .06, h)) for k in np.arange(.1, w, .22)], b.m("sheetl%.1f" % y, tuple(min(1, v * 1.25) for v in c)))
    many(b, [((-5.06, 0, .35), (.1, 7.1, .7))], b.m("shedfoot", (.36, .33, .30)))
    # roof: ribs, two clear strips, a turning vent, a patched tarp, sand
    b.box((0, 0, 4.65), (10.6, 7.6, .3), b.m("roof", (.38, .36, .34)))
    many(b, [((x, 0, 4.83), (.09, 7.6, .07)) for x in np.arange(-5.2, 5.3, .34)], b.m("roofrib", (.47, .44, .41)))
    for x in (-2.6, 1.9):
        b.box((x, .2, 4.845), (.95, 5.6, .05), b.m("glass", (.44, .52, .52)), glow=True)
        many(b, [((x + k, .2, 4.875), (.05, 5.6, .03)) for k in (-.34, 0, .34)], b.m("skyrib", (.58, .64, .62)))
    many(b, [((0, y, 4.875), (10.4, .07, .03)) for y in (-2.0, 1.9)], b.m("rooflap", (.26, .25, .25)))
    b.box((-.3, -1.0, 4.9), (1.5, 2.0, .05), b.m("patch_rust", (.56, .34, .23)))
    for x, y in ((3.9, 1.8), (-4.3, -1.6)):
        b.cyl((x, y, 5.02), .26, .34, b.m("pipe", T.STEEL), segs=12)
        b.dome((x, y, 5.18), .36, .3, b.m("turbine", (.62, .62, .60)), segs=12)
    b.box((3.4, -2.2, 4.97), (1.7, 1.1, .2), b.m("tarp_roof", (.30, .44, .46)))
    b.cyl((3.0, -2.2, 5.15), .33, .2, b.m("tyre", (.14, .14, .15)), segs=14)
    drift(b, -4.9, -3.15, 4.6, -3.15, 4.8, .36, 2)
    drift(b, -5.0, -3.0, -5.0, 3.2, 4.8, .3, 4)
    b.box((0, -3.45, 4.35), (8.8, .2, .3), b.m("beam", T.GRAPHITE))
    many(b, [((x, -3.84, 4.63), (.55, .03, .22)) for x in np.arange(-5.0, 5.2, 1.1)], b.m("hazard", (.86, .62, .20)))
    b.box((-.2, -3.9, 4.64), (2.5, .05, .62), b.m("shedsign", (.16, .28, .30)))
    letters(b, Q.Face(0, -3.94, "S"), -.2, 4.64, "GARAGE", .44, (.95, .82, .55), 6)
    # inside: a floor with joints, bench, rack with parts, wheels, drums, a chain hoist
    b.box((0, 0, .03), (9.2, 6.6, .06), b.m("floor", (.38, .36, .33)))
    many(b, [((x, 0, .065), (.03, 6.6, .01)) for x in (-3, 0, 3)] + [((0, y, .065), (9.2, .03, .01)) for y in (-1, 1.5)], b.m("floorgap", (.24, .23, .22)))
    for x, y, r in ((.5, .4, 1.0), (1.3, -.5, .5), (-1.4, -1.2, .6)):
        b.cyl((x, y, .07), r, .01, b.m("stain", (.25, .23, .21)), segs=18)
    b.box((-3.6, 2.6, .45), (2.2, .8, .9), b.m("bench", T.STEEL))
    b.box((3.4, 2.9, 1.2), (2.0, .3, 2.0), b.m("rack", T.RUST))
    rng = random.Random(4)
    for k in range(12):
        b.box((2.6 + (k % 4) * .5, 2.66, .55 + (k // 4) * .6), (.3, .3, rng.uniform(.2, .4)), b.m("bin%d" % (k % 3), ((.30, .44, .46), (.72, .50, .24), (.62, .58, .50))[k % 3]))
    for k in range(3):
        b.cyl((4.2, -.6 + k * .1, .42 + k * .0), .42, .2, b.m("tyre", (.14, .14, .15)), segs=16, axis="X")
    for x, y in ((3.9, 1.3), (3.3, 1.7)):
        b.cyl((x, y, .5), .3, .9, b.m("drum", (.62, .25, .17)), segs=14)
    b.box((0, 2.2, 4.4), (1.4, .3, .1), b.m("lampglow", T.AMBER), glow=True)
    for x in (-2.2, 2.2):
        b.box((x, 3.05, 2.6), (1.6, .05, 1.0), b.m("glass", T.GLASS), glow=True)
    # along the west wall: pallets, cans, a hose reel
    for k in range(4):
        b.box((-5.5, 2.3, .1 + k * .15), (.9, 1.1, .08), b.m("pallet_wood", T.WOOD))
    for k, c in enumerate(((.62, .25, .17), (.34, .42, .30), (.34, .42, .30))):
        b.box((-5.35, .9 - k * .36, .28), (.42, .24, .54), b.m("can%d" % k, c))
    drift(b, -5.35, -3.3, -5.35, .2, 0, .5, 8)
    return 5.4, 3.6


def k_tank(b):
    st = b.m("tank", (.50, .46, .41), grad=((.60, .60, .57), 2.2))
    b.cyl((0, 0, .15), 2.45, .3, b.m("plinth", (.34, .32, .29)), segs=32)
    b.cyl((0, 0, 2.6), 2.2, 4.6, st, segs=40)
    b.dome((0, 0, 4.9), 2.2, .45, st, segs=40)
    for z in (.5, 1.2, 1.9, 2.6, 3.3, 4.0, 4.7):
        b.cyl((0, 0, z), 2.225 if z not in (1.2, 2.6, 4.0) else 2.25, .05 if z not in (1.2, 2.6, 4.0) else .12, b.m("band", (.33, .33, .33)), segs=40)
    seam = b.m("weld", (.42, .41, .39))
    for r_, z0 in enumerate((.3, 1.2, 1.9, 2.6, 3.3, 4.0)):
        for k in range(8):
            a = (k + (r_ % 2) * .5) * math.pi / 4
            b.line((2.205 * math.cos(a), 2.205 * math.sin(a), z0), (2.205 * math.cos(a), 2.205 * math.sin(a), z0 + .7), .014, seam, segs=4)
    # a painted band, a level gauge, rust running from the seams
    b.cyl((0, 0, 3.64), 2.215, .46, b.m("paintband", (.70, .28, .18)), segs=40)
    letters(b, Q.Face(0, -2.24, "S"), 0, 3.64, "WATER", .36, CREAM, 5)
    many(b, [((-1.5, -1.66, 2.3), (.12, .08, 3.2))], b.m("gauge", (.86, .82, .70)))
    many(b, [((-1.52, -1.71, z), (.1, .03, .03)) for z in np.arange(.8, 3.9, .2)], b.m("gauge_d", (.15, .15, .15)))
    rng = random.Random(7)
    for k in range(13):
        a = math.radians(rng.uniform(170, 300))
        ln = rng.uniform(.3, 1.1)
        z = rng.choice((1.2, 2.6, 4.0)) - .06
        b.line((2.212 * math.cos(a), 2.212 * math.sin(a), z), (2.212 * math.cos(a), 2.212 * math.sin(a), z - ln), .035, b.m("rustrun", (.48, .30, .20)), segs=4)
    # rail and hatch on top, ladder with a cage, pipe and valves
    rail = b.m("ladder", (.66, .50, .20))
    pts = [(1.9 * math.cos(k * math.pi / 8), 1.9 * math.sin(k * math.pi / 8)) for k in range(17)]
    for p, q in zip(pts, pts[1:]):
        b.line((p[0], p[1], 5.9), (q[0], q[1], 5.9), .05, rail, segs=5)
        b.line((p[0], p[1], 5.5), (q[0], q[1], 5.5), .035, rail, segs=5)
        b.line((p[0], p[1], 5.0), (p[0], p[1], 5.9), .04, rail, segs=5)
    b.cyl((.4, .3, 5.4), .45, .16, b.m("hatch", (.44, .44, .43)), segs=18)
    for x0 in (-.25, .25):
        b.line((-2.34, x0, .3), (-2.34, x0, 5.9), .03, rail)
    for z in np.arange(.6, 5.8, .3):
        b.line((-2.34, -.25, z), (-2.34, .25, z), .018, rail)
    b.line((.6, -2.2, .5), (.6, -3.0, .5), .12, b.m("pipe", T.STEEL), segs=12)
    b.line((.6, -2.9, .5), (1.9, -2.9, .5), .09, b.m("pipe", T.STEEL), segs=12)
    b.cyl((.6, -3.05, .5), .22, .12, b.m("valve", T.RED), segs=12, axis="Y")
    b.cyl((1.5, -2.9, .74), .16, .05, b.m("valve", T.RED), segs=12)
    drift(b, -2.0, -2.0, 1.6, -2.55, 0, .5, 9)
    return 6.0, 2.4


def k_solar(b):
    """one table of 3 panels: cells, silver lines, the sky lying in the glass, dust along the low edge, cables"""
    st = b.m("pole", T.STEEL)
    ra = math.radians(-24)
    for i, x in enumerate((-7.0, 0.0, 7.0)):
        b.tilt_box((x, 0, 1.0), (6.5, 2.4, .08), b.m("frame", (.62, .64, .66)), rx=ra)

        def at(u, v, o):          # a point on the glass: along, up the slope, off it
            return (x + u, v * math.cos(ra) - o * math.sin(ra), 1.0 + v * math.sin(ra) + o * math.cos(ra))
        cols = [b.m("cell%d" % k, c) for k, c in enumerate(((.13, .18, .32), (.16, .22, .38), (.11, .15, .28), (.20, .29, .46)))]
        rng = random.Random(20 + i)
        for a in range(15):
            for c in range(5):
                u, v = -3.0 + a * .4286, -.9 + c * .45
                k = 3 if (a + c * 2 + i * 3) % 9 in (0, 1) else rng.randrange(3)      # the sky lies across the glass in a slant
                b.tilt_box(at(u, v, .05), (.395, .415, .02), cols[k], rx=ra)
        for u in (-1.07, 1.07):
            b.tilt_box(at(u, 0, .06), (.07, 2.36, .03), b.m("frame", (.62, .64, .66)), rx=ra)
        for c in range(5):
            for o in (-.07, .07):
                b.tilt_box(at(0, -.9 + c * .45 + o, .064), (6.3, .012, .01), b.m("busbar", (.46, .52, .62)), rx=ra)
        for k in range(7):
            b.tilt_box(at(rng.uniform(-3, 3), 1.06, .066), (rng.uniform(.3, 1.0), rng.uniform(.06, .16), .012), b.m("paneldust", (.66, .50, .36)), rx=ra)
        for gx in (-2.6, 2.6):
            b.line((x + gx, -.6, 0), (x + gx, -.6, 1.2), .05, st)
            b.line((x + gx, .6, 0), (x + gx, .6, .7), .05, st)
            b.line((x + gx, -.6, 1.0), (x + gx, .6, .2), .03, st)
            b.box((x + gx, -.6, .06), (.32, .32, .12), b.m("foot_conc", (.56, .52, .46)))
        b.box((x + 2.6, -.75, .55), (.3, .16, .36), b.m("jbox", (.68, .66, .58)))
        if i < 2:
            cable(b, (x + 2.6, -.75, .5), (x + 4.4, -.6, .45), .3)
    return 1.8, 1.5


def k_crates(b):
    rng = random.Random(5)
    woods = ((.60, .47, .31), (.52, .42, .30), (.66, .52, .33))

    def crate(x, y, z, s, k):
        b.box((x, y, z + s / 2), (s - .06, s - .06, s - .04), b.m("crate_in%d" % k, tuple(v * .72 for v in woods[k])))
        n = 6
        pl, fr = [], []
        for i in range(n):
            u = -s / 2 + s * (i + .5) / n
            pl += [((x, y - s / 2 + .02, z + s / 2 + u), (s - .1, .04, s / n - .025)), ((x - s / 2 + .02, y, z + s / 2 + u), (.04, s - .1, s / n - .025)),
                   ((x + u, y, z + s - .02), (s / n - .025, s - .04, .04))]
        for a in (-1, 1):
            fr += [((x + a * (s / 2 - .07), y - s / 2 - .01, z + s / 2), (.14, .05, s)), ((x - s / 2 - .01, y + a * (s / 2 - .07), z + s / 2), (.05, .14, s)),
                   ((x, y - s / 2 - .01, z + s / 2 + a * (s / 2 - .07)), (s, .05, .14)), ((x - s / 2 - .01, y, z + s / 2 + a * (s / 2 - .07)), (.05, s, .14))]
        many(b, pl, b.m("crate%d" % k, woods[k]))
        many(b, fr, b.m("crate_frame%d" % k, tuple(min(1, v * 1.2) for v in woods[k])))
        many(b, [((x + a * (s / 2 - .07), y - s / 2 - .04, z + s / 2 + c * (s / 2 - .07)), (.035, .02, .035)) for a in (-1, 1) for c in (-1, 1)], b.m("nail", (.20, .18, .16)))
    for i in range(4):
        crate(-2.0 + i * 1.35, 0, 0, 1.25, i % 3)
        if rng.random() < .5:
            crate(-1.9 + i * 1.35, .05, 1.25, .8, (i + 1) % 3)
    letters(b, Q.Face(0, -.68, "S"), -2.0, .68, "07", .34, (.20, .16, .12), 2)
    letters(b, Q.Face(0, -.68, "S"), .7, .68, "14", .34, (.62, .22, .15), 9)
    b.box((2.05, 0, 1.28), (1.34, 1.34, .05), b.m("tarp", (.28, .42, .44)))
    b.box((2.05, -.66, 1.0), (1.36, .05, .56), b.m("tarp", (.28, .42, .44)))
    drift(b, -2.5, -.75, 2.5, -.75, 0, .32, 2)
    return 2.1, 2.8


def k_pump(b):
    r = T_OLD["pump"](b)
    # canopy: sheets, a lit edge with the word on it, bolts, sand on top; the island: curb stripes, bollards, a bin
    many(b, [((x, .1, 3.345), (.05, 2.8, .03)) for x in np.arange(-2.5, 2.7, .5)], b.m("canopy_seam", (.52, .50, .46)))
    b.box((-.9, .5, 3.36), (1.1, .8, .05), b.m("canopy_patch", (.60, .48, .36)))
    many(b, [((x, .1, 3.37), (.03, 2.82, .03)) for x in (-2.78, 2.78)] + [((0, 1.49, 3.37), (5.6, .05, .06)), ((0, -1.29, 3.37), (5.6, .05, .06))], b.m("canopy_lip", (.86, .83, .76)))
    letters(b, Q.Face(0, -1.33, "S"), .2, 3.2, "FUEL", .26, (.98, .90, .72), 4, glow=True)
    many(b, [((x, -1.12, .13), (.3, .03, .24)) for x in np.arange(-2.3, 2.5, .6)], b.m("kerb_dark", (.16, .15, .15)))
    for x in (-2.35, 0, 2.35):
        b.cyl((x, -.85, .6), .09, .75, b.m("bollard", (.86, .62, .18)), segs=12)
        b.cyl((x, -.85, .75), .095, .12, b.m("kerb_dark", (.16, .15, .15)), segs=12)
    for x in (-1.2, 1.2):
        many(b, [((x, -.27, .8), (.5, .03, .5))], b.m("pumpface", (.44, .45, .44)))
        many(b, [((x, -.29, .62 + k * .09), (.4, .02, .03)) for k in range(5)], b.m("kerb_dark", (.16, .15, .15)))
        many(b, [((x + .2, -.3, 1.08), (.10, .05, .10))], b.m("pumpbtn", (.90, .62, .20)))
        many(b, [((x - .36, 0, 1.2), (.03, .3, .5))], b.m("pumpstripe", (.70, .22, .16)))
    b.cyl((1.95, .2, .55), .2, .6, b.m("bin", (.34, .42, .36)), segs=12)
    drift(b, -2.4, .9, 2.4, .9, 3.33, .3, 6)
    drift(b, -2.5, -1.3, 2.5, -1.3, 0, .36, 7)
    return r


def k_store(b):
    r = T_OLD["store"](b)
    z = 4.36
    parapet(b, 15.0, 9.0, z, T.OCHRE)
    duct(b, [(-5.0, 2.6), (1.0, 2.6), (1.0, -1.2)], z, .4)
    T.roof_unit(b, 4.6, 2.2, z, 1.2)
    T.vent(b, 6.2, -2.6, z)
    T.vent(b, 5.5, -2.6, z)
    for x in (-5.0, -2.2):
        skylight(b, x, -1.6, z, 1.9, 1.5)
    for k in (0, .14, .28):
        b.line((-7.0, 3.9 - k, z + .06), (4.0, 3.9 - k, z + .06), .025, b.m("cable", (.12, .12, .13)))
    b.box((-6.0, 1.0, z + .25), (1.2, .8, .5), b.m("crate_roof", T.WOOD))
    drift(b, -7.2, -4.2, 7.0, -4.2, z, .36, 3)
    drift(b, 7.2, -4.0, 7.2, 4.0, z, .34, 5)
    S, W = Q.Face(0, -4.5, "S"), Q.Face(-7.5, 0, "W")
    letters(b, Q.Face(0, -4.66, "S"), 5.5, 3.3, "STORE", .34, CREAM, 11)
    ac(b, S, 6.6, 1.7)
    ac(b, W, 1.4, 2.7)
    T.window(b, -7.5, -1.6, 2.2, face="W")
    # the roller door: hazard stripes along its foot, guide rails, a number
    many(b, [S(-4.45 + k * .42, .09, .22, .2, .03, .3) for k in range(10)], b.m("hazard", (.86, .62, .20)))
    many(b, [S(-4.7, .08, 1.65, .14, .14, 3.3), S(-.3, .08, 1.65, .14, .14, 3.3), S(-2.5, .12, 3.3, 4.6, .24, .24)], b.m("rail", (.34, .34, .34)))
    letters(b, Q.Face(0, -4.62, "S"), -2.5, 2.1, "04", 1.0, CREAM, 8)
    drift(b, -.1, -4.8, 2.6, -4.8, 0, .46, 9)
    drift(b, 4.3, -4.8, 7.3, -4.8, 0, .46, 10)
    drift(b, -7.8, -4.0, -7.8, 4.0, 0, .46, 11)
    return r[0] + 1.0, r[1]


NEW = {"office": k_office, "shed": k_shed, "tank": k_tank, "solar": k_solar, "crates": k_crates, "pump": k_pump, "store": k_store}
T_OLD = {}
for _n, _f in NEW.items():
    _k = "town_" + _n
    T_OLD[_n] = T.KINDS[_k][0]
    T.KINDS[_k] = (_f,) + tuple(T.KINDS[_k][1:])

if __name__ == "__main__":
    mode = sys.argv.pop(1)
    if mode == "coarse":
        import bpy
        sys.argv = [sys.argv[0], sys.argv[1], sys.argv[2], "--cells"] if "--" in sys.argv else sys.argv
        T.C.SS = T.SS
        sc = T.C.reset()
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in sys.argv[2].split(","):
            c = T.build_one(n, sc, "/tmp/rich_%d.exr" % os.getpid())
            T.save_cell(c, sys.argv[1])
            print(n, c["col"].shape, "edge", c["edge"], flush=True)
    else:
        Q.main()
