"""Large and small things for any settlement (Grigor 12-30: buildings, "same as other common large items or small items").
Every item is a plain base (its frame, its works) plus a cover that its place decides: roof, posts, footing, cloth. So one
well is a shingled well in the woods, a clay one with a reed shade in the desert, a stone one under slate in the highlands.

    python3 items.py OUT it_well+forest,it_well+desert --sheet     to look at
    python3 items.py CELLS it_well+forest                          a cell for layers.py --pack (same atlas as the style's buildings)
    python3 items.py --list
Real sizes. x east, y north, the camera looks from the south-west.
"""
import json
import math
import os
import random
import sys

import bpy  # noqa: F401  (before mathutils)
import numpy as np
from mathutils import Vector, noise

import town as T
import layers as L
from layers import Batch, tone, shades, frame

C = T.C
V = Vector
FRESH = (0.74, 0.58, 0.38)        # new-sawn wood
ENDS = (0.80, 0.66, 0.45)
DUST = (0.80, 0.66, 0.44)
IRON = (0.24, 0.23, 0.23)
STEEL = (0.62, 0.63, 0.63)
RUST = (0.52, 0.32, 0.20)
ROPE = (0.70, 0.60, 0.42)
HIDE = (0.62, 0.47, 0.33)
WATER = (0.20, 0.30, 0.33)


class Skin:
    """how a place makes the parts that every item shares"""
    POST = {"forest": L.LOG, "log": tone(L.LOG, 1.1), "stone": (0.40, 0.36, 0.32), "desert": L.POLE, "dune": tone(L.POLE, 1.15), "scrap": tone(L.FRAME, 1.25), "salt": L.BLEACH, "canyon": tone(L.POLE, 1.1), "fell": (0.46, 0.41, 0.36)}
    CLOTH = {"forest": (0.44, 0.38, 0.27), "log": (0.50, 0.24, 0.20), "stone": (0.34, 0.38, 0.46), "desert": L.INDIGO, "dune": L.TEAL, "scrap": (0.70, 0.36, 0.16), "salt": (0.66, 0.42, 0.34), "canyon": L.TURQ, "fell": L.SEA}

    def __init__(self, style, b, k, rng):
        self.s, self.b, self.k, self.rng = style, b, k, rng
        self.post_rgb, self.cloth_rgb = self.POST[style], self.CLOTH[style]

    def post(self, a, c, r=.09):
        q = self.rng
        self.k.rod("post%d" % q.randrange(3), tone(self.post_rgb, q.choice((.88, 1.0, 1.12))), a, c, r * 1.08, r * .92, 7)

    def beam(self, a, c, r=.09):
        self.post(a, c, r)

    def cover(self, x0, x1, ya, yb, za, zb):
        """a roof plane from its high edge (ya, za) down to its low edge (yb, zb)"""
        k, q = self.k, self.rng
        A, down = V((1, 0, 0)), V((0, yb - ya, zb - za))
        sl = down.length
        down.normalize()
        n0 = A.cross(down)
        n0 = n0 if n0.z > 0 else -n0
        p0 = V((x0, ya, za))
        if self.s == "forest":
            L.shingles(k, q, p0, A, down, x1 - x0, sl, n0)
            L.moss_patch(k, q, p0, A, down, n0, x1 - x0, sl, max(1, int((x1 - x0) * sl * .16)))
        elif self.s == "log":
            L.turf_slope(k, q, p0, A, down, n0, x1 - x0, sl)
        elif self.s == "stone":
            L.shingles(k, q, p0, A, down, x1 - x0, sl, n0, .08, "slate", (0.36, 0.38, 0.42), .5, (.4, .8), .1)
        elif self.s == "fell":
            def at(s_, t):
                return p0 + A * (x1 - x0) * (s_ + 1) / 2 + down * sl * (t + 1) / 2 + V((0, 0, .02 + .34 * max(0, 1 - abs(t) ** 2.4) ** .6 * max(0, 1 - abs(s_) ** 8) ** .5))
            L.thatch(k, q, at, x1 - x0, sl, (-.7, -.2, .3, .8), (), 13)
        elif self.s in ("desert", "canyon"):
            n = int((x1 - x0) / .1)
            for i in range(n + 1):
                t = x0 + (x1 - x0) * i / n
                key, c = shades(q, "reed", L.REED, (.72, .86, .98, 1.1))
                k.rod(key, c, V((t, ya, za)) - down * q.uniform(0, .12), V((t + q.uniform(-.04, .04), yb, zb)) + down * q.uniform(-.05, .22), .055, .045, 5)
        elif self.s == "scrap":
            t, W = 0.0, x1 - x0
            while t < W - .05:
                w = min(q.uniform(.8, 1.3), W - t)
                key, c = L.PLATES[q.choices(range(7), (6, 2, 4, 2, 1, 2, 1))[0]]
                o = q.uniform(0, .05)
                f = lambda u, v, t=t, w=w, o=o: p0 + A * (t + w * 1.04 * u) + down * v * (sl + o * 3) + n0 * (.03 + o + .04 * (1 + math.cos(u * w / .19 * math.tau)))
                k.grid(key, c, f, max(8, int(w / .19 * 4)), 1)
                t += w
        else:
            L.cloth(k, "cl_d", L.CANVAS if self.s == "salt" else tone(self.cloth_rgb, 1.0), p0, p0 + A * (x1 - x0), V((x1, yb, zb)), V((x0, yb, zb)), .16, 3.0)
        k.grid("under", tone(self.post_rgb, .7), lambda u, v: p0 + A * u * (x1 - x0) + down * v * sl - n0 * .03, 1, 1, False)
        for t in (0.0, 1.0):
            p = p0 + down * (sl * t) - n0 * .09
            self.beam(p - A * .1, p + A * (x1 - x0 + .1), .075)

    def curb(self, x, y, r, h):
        """a low round wall: a well, a fire, a planter"""
        k, q = self.k, self.rng
        if self.s in ("desert", "dune"):
            c = L.CLAY if self.s == "desert" else L.WHITE
            L.lathe(k, "curb", c, x, y, [(r + .12, 0), (r + .08, h * .5), (r + .05, h - .06), (r - .02, h + .03), (r - .13, h), (r - .16, h * .4)], 22, 1.0, .03)
            return
        if self.s == "scrap":                       # old tyres, filled with earth
            for j in range(max(1, round(h / .24))):
                n = max(1, int(math.tau * r / .75)) if r > .5 else 1
                for i in range(n):
                    a = (i + .5 * (j % 2)) / n * math.tau
                    c = (x + math.cos(a) * r, y + math.sin(a) * r) if n > 1 else (x, y)
                    k.rod("tyre", (0.17, 0.16, 0.16), (*c, j * .24), (*c, j * .24 + .23), .38, .36, 12)
                    k.rod("tyre_in", (0.42, 0.31, 0.23), (*c, j * .24 + .2), (*c, j * .24 + .235), .2, .2, 10)
            return
        if self.s in ("salt", "canyon"):
            rows = max(1, round(h / .3))
            for j in range(rows):
                n = max(4, int(math.tau * r / .52))
                for i in range(n):
                    a = (i + .5 * (j % 2)) / n * math.tau
                    key, c = shades(q, "salt", L.SALT, (.88, .96, 1.0, 1.06)) if self.s == "salt" else L.cliff_stone(q, j * .52)
                    k.box(key, c, (x + math.cos(a) * r, y + math.sin(a) * r, h * (j + .5) / rows), (.3, math.tau * r / n - .03, h / rows - .03), (0, 0, a), .015, q)
            return
        c0 = (0.46, 0.46, 0.43) if self.s != "stone" else (0.52, 0.52, 0.53)
        rows = max(1, int(h / .22))
        for j in range(rows):
            n = int(math.tau * r / .42)
            for i in range(n):
                a = (i + .5 * (j % 2) + q.uniform(-.12, .12)) / n * math.tau
                key, c = shades(q, "rock", c0, (.72, .86, 1.0, 1.12)) if self.s != "fell" else L.fell_stone(q, 0)
                k.blob(key, c, (x + math.cos(a) * r, y + math.sin(a) * r, h * (j + .5) / rows), (.46, .46, h / rows * 1.35), i + j * 31, .14, 7)

    def cloth(self):
        return self.cloth_rgb

    def feet(self, x, y, r, n=5):
        """what gathers at the foot of a thing that has stood there a while"""
        k, q = self.k, self.rng
        for i in range(n):
            a = q.uniform(math.pi * .75, math.pi * 1.85)
            px, py = x + math.cos(a) * r * q.uniform(.9, 1.1), y + math.sin(a) * r * q.uniform(.9, 1.1)
            if self.s in ("forest", "log"):
                if q.random() < .55:
                    L.fern(k, q, px, py, 0, .3)
                else:
                    key, c = shades(q, "moss", L.MOSS, (.8, 1.0, 1.18))
                    k.blob(key, c, (px, py, .06), (.5, .4, .2), i, n=6)
            elif self.s == "salt":
                k.box("crust%d" % (i % 2), tone(L.CRUST, (.92, 1.03)[i % 2]), (px, py, .05), (.2, .2, .2), (q.random() * 3, q.random() * 3, q.random() * 3))
            elif self.s == "scrap":
                key, c = L.PLATES[q.choice((0, 1, 2, 5))]
                k.box(key, c, (px, py, .06), (q.uniform(.2, .5), q.uniform(.12, .3), .05), (q.uniform(-.3, .3), q.uniform(-.3, .3), q.random() * 3))
            elif self.s == "fell":
                key, c = shades(q, "turf", L.TURF, (.85, 1.0, 1.2))
                k.blob(key, c, (px, py, .05), (.6, .45, .2), i, .15, 7)
            elif self.s == "stone":
                key, c = shades(q, "rock", (0.52, 0.52, 0.53), (.76, .9, 1.0))
                k.blob(key, c, (px, py, .08), (.4, .34, .26), i, n=6)
            else:
                k.blob("sand", L.REDSAND if self.s == "canyon" else L.SANDC if self.s == "desert" else tone(L.SANDC, 1.1), (px, py, .03), (.9, .6, .16), i, .1, 8)


def bark_log(k, rng, a, c, r, fresh=True):
    key, col = shades(rng, "bark", (0.37, 0.27, 0.19), (.78, .92, 1.05, 1.2))
    k.rod(key, col, a, c, r, r * rng.uniform(.9, 1.0), 9)
    a, c = V(a), V(c)
    d = (c - a).normalized()
    for e, p in ((-1, a), (1, c)):
        k.rod("end" if fresh else "end_old", ENDS if fresh else tone(ENDS, .72), p, p + d * .015 * e, r * .86, n=9)
        k.rod("core", tone(ENDS, .78 if fresh else .55), p + d * .015 * e, p + d * .022 * e, r * .38, n=7)


def dust_heap(k, x, y, r, h, seed=0):
    k.grid("dust", DUST, lambda u, v: V((x + math.cos(u * math.tau) * r * v * (1 + .16 * math.sin(u * 19 + seed)), y + math.sin(u * math.tau) * r * v * (1 + .12 * math.cos(u * 13)),
                                         max(.012, h * (1 - v) ** 1.35))), 22, 8)


# ---------------------------------------------------------------- large
def sawmill(b, k, s, rng):
    """an open saw shed: a log on its carriage running at a tall blade, planks coming off the far side, dust under it"""
    for x in (-5.0, -1.7, 1.7, 5.0):
        s.post((x, -2.6, 0), (x, -2.6, 3.3), .13)
        s.post((x, 2.6, 0), (x, 2.6, 3.3), .13)
        s.beam((x, -2.9, 3.35), (x, 2.9, 3.35), .1)
        for q in (-1, 1):
            s.beam((x, 2.6 * q, 2.5), (x + (.8 if x < 0 else -.8), 2.6 * q, 3.3), .07)
    for y in (-2.6, 2.6):
        s.beam((-5.5, y, 3.4), (5.5, y, 3.4), .12)
    s.cover(-5.7, 5.7, 0, 3.4, 5.1, 3.2)
    for i in range(6):                                       # the near slope is half open: rafters, covered at the far end only, so the blade shows
        x = -5.3 + i * 2.12
        s.beam((x, 0, 5.05), (x, -3.3, 3.25), .08)
    s.cover(1.5, 5.7, 0, -3.4, 5.1, 3.2)
    s.beam((-5.9, 0, 5.2), (5.9, 0, 5.2), .14)
    # rails and carriage
    for y in (-1.5, -.5):
        k.box("rail", RUST, (0, y, .32), (12.4, .09, .12))
    for i in range(13):
        k.box("tie", tone(L.LOG, .9), (-6 + i, -1.0, .16), (.26, 1.7, .2), (0, 0, rng.uniform(-.04, .04)))
    k.box("carr", tone(L.BOARD, .9), (1.9, -1.0, .52), (4.6, 1.3, .16))
    for x in (.1, 1.9, 3.7):
        k.box("iron", IRON, (x, -.55, .85), (.12, .12, .6))
    bark_log(k, rng, (-.35, -1.0, 1.0), (4.7, -1.0, 1.0), .42)
    k.box("fresh", FRESH, (2.1, -1.35, 1.0), (4.9, .06, .56))
    # the blade: a big disc with teeth, in its frame
    k.rod("steel", STEEL, (-1.0, -1.32, 1.15), (-1.0, -1.28, 1.15), .85, n=26)
    for i in range(26):
        a = i / 26 * math.tau
        k.box("steel", STEEL, (-1.0 + math.cos(a) * .88, -1.3, 1.15 + math.sin(a) * .88), (.12, .04, .08), (0, -a, 0))
    k.rod("iron", IRON, (-1.0, -1.42, 1.15), (-1.0, .6, 1.15), .07, n=8)
    k.box("mot", (0.70, 0.46, 0.18), (-1.0, .95, .75), (1.1, .8, 1.0))
    k.box("iron", IRON, (-1.0, .95, 1.32), (.9, .6, .14))
    k.rod("iron", IRON, (-1.35, 1.15, 1.3), (-1.35, 1.15, 2.2), .07, n=8)
    # planks off the far end
    for i in range(5):
        for j in range(4):
            key, c = shades(rng, "fresh", FRESH, (.86, .95, 1.03, 1.1))
            k.box(key, c, (-4.3 + rng.uniform(-.08, .08), .4 + j * .34, .2 + i * .09), (2.9, .3, .06))
    dust_heap(k, -1.5, -2.4, 1.5, .55, 1)
    dust_heap(k, -2.7, -1.9, 1.0, .3, 3)
    L.lantern(b, k, -1.7, -2.75, 2.5)
    s.feet(-5.2, -2.6, .6, 3)
    s.feet(5.0, -2.6, .5, 3)
    return 5.6, 5.6


def logstack(b, k, s, rng):
    """felled logs stacked between posts, 6 m long"""
    r = .3
    for x in (-2.2, 2.2):
        for y in (-1.9, 1.9):
            s.post((x, y, 0), (x + .02, y * 1.04, 2.0), .1)
        k.rod("bark0", (0.33, 0.24, 0.17), (x, -1.8, .1), (x, 1.8, .1), .12, n=7)
    for j in range(4):
        n = 6 - j
        for i in range(n):
            y = (i - (n - 1) / 2) * r * 2.03
            q = rng.uniform(.84, 1.08)
            o = rng.uniform(-.3, .3)
            bark_log(k, rng, (-3 + o, y, .5 + j * r * 1.74), (3 + o + rng.uniform(-.2, .2), y, .5 + j * r * 1.74), r * q, rng.random() < .6)
    s.feet(-2.6, -1.6, .7, 5)
    return 2.3, 3.0


def planks(b, k, s, rng):
    """sawn boards stacked to dry, laths between the layers, a cover weighted with stones"""
    for px, h, ln in ((-1.0, 9, 3.6), (1.05, 6, 3.6)):
        for y in (-1.3, 0, 1.3):
            k.box("tie", tone(L.LOG, .9), (px, y, .12), (1.7, .2, .24))
        z = .24
        for j in range(h):
            for i in range(5):
                key, c = shades(rng, "fresh", FRESH if j > 2 else tone(FRESH, .86), (.82, .93, 1.0, 1.1))
                k.box(key, c, (px - .66 + i * .33, rng.uniform(-.1, .1), z + .05), (.29, ln, .09))
            z += .1
            for y in (-1.3, 0, 1.3):
                k.box("lath", tone(L.BOARD, .9), (px, y, z + .02), (1.6, .06, .05))
            z += .055
        if h > 7:
            s.cover(px - 1.0, px + 1.0, 2.0, -2.0, z + .5, z + .2)
            for q in range(4):
                key, c = shades(rng, "rock", (0.48, 0.47, 0.45), (.8, 1.0, 1.1))
                k.blob(key, c, (px + rng.uniform(-.8, .8), -1.5 + q * .9, z + .32 + q * .07), (.4, .32, .24), q, n=7)
    for i in range(3):
        k.box("fresh1", FRESH, (2.4 + i * .1, -.4 + i * .1, .6 + i * .02), (.06, 2.8, .28), (.0, -.5, .03 * i))
    s.feet(-1.0, -1.9, .9, 4)
    return 2.4, 2.4


def derrick(b, k, s, rng):
    """a timber derrick: two legs, a boom, a winch, a log in the hooks"""
    top = V((0, .4, 6.4))
    for x in (-1.7, 1.7):
        s.post((x, .6, 0), top + V((x * .06, 0, .2)), .16)
    s.beam((-1.15, .55, 2.2), (1.15, .55, 2.2), .1)
    s.beam((-.62, .5, 4.2), (.62, .5, 4.2), .09)
    s.beam((0, .5, 1.6), (0, -3.6, 5.3), .13)
    for x in (-3.2, 3.2):
        k.rod("rope", ROPE, top, (x, 3.4, 0), .03, n=4)
        s.post((x, 3.4, 0), (x * 1.03, 3.55, .7), .07)
    k.rod("rope", ROPE, top, (0, -3.6, 5.3), .035, n=4)
    k.rod("rope", ROPE, (0, -3.55, 5.25), (0, -3.55, 2.5), .03, n=4)
    k.rod("iron", IRON, (-.12, -3.55, 5.2), (.12, -3.55, 5.2), .2, n=12)
    for q in (-1, 1):
        k.rod("iron", IRON, (0, -3.55, 2.5), (q * .7, -3.55, 1.75), .035, n=4)
    if s.s == "canyon":
        cut_block(k, rng, 0, -3.55, 1.1, 1.5, .8, .65, 1.05)
    else:
        bark_log(k, rng, (-1.9, -3.55, 1.45), (1.9, -3.55, 1.45), .33)
    k.box("mot", (0.70, 0.46, 0.18), (0, 1.0, .55), (1.0, .7, .7))
    k.rod("rope", ROPE, (-.45, .5, .85), (.45, .5, .85), .24, n=12)
    k.rod("iron", IRON, (-.6, .5, .85), (-.5, .5, .85), .34, n=12)
    k.rod("rope", ROPE, (0, .5, 1.0), top, .025, n=4)
    s.feet(-1.7, .4, .4, 3)
    s.feet(1.7, .4, .4, 2)
    return 6.9, 3.6


def well(b, k, s, rng):
    """a well: a curb, a windlass with its bucket, a little roof of whatever the place roofs with"""
    s.curb(0, 0, .85, .85)
    k.rod("water", WATER, (0, 0, .3), (0, 0, .32), .78, n=18)
    for x in (-1.0, 1.0):
        s.post((x, 0, 0), (x, 0, 2.5), .1)
    s.beam((-1.2, 0, 2.5), (1.2, 0, 2.5), .08)
    k.rod("drum", tone(L.BOARD, 1.1), (-.85, 0, 1.5), (.85, 0, 1.5), .13, n=10)
    k.rod("rope", ROPE, (-.3, 0, 1.5), (.3, 0, 1.5), .16, n=10)
    k.rod("rope", ROPE, (.1, -.15, 1.5), (.1, -.15, 1.05), .025, n=4)
    k.rod("bucket", tone(L.BOARD, .9), (.1, -.15, .72), (.1, -.15, 1.05), .14, .18, 10)
    k.rod("iron", IRON, (-1.1, 0, 1.5), (-1.3, 0, 1.5), .03, n=5)
    k.rod("iron", IRON, (-1.3, 0, 1.5), (-1.3, -.25, 1.25), .03, n=5)
    if s.s in ("desert", "dune", "canyon"):
        s.cover(-1.5, 1.5, .9, -.95, 2.75, 2.35)
    else:
        s.cover(-1.45, 1.45, 0, .95, 3.15, 2.4)
        s.cover(-1.45, 1.45, 0, -.95, 3.15, 2.4)
        s.beam((-1.6, 0, 3.22), (1.6, 0, 3.22), .09)
    k.rod("bucket", tone(L.BOARD, 1.0), (-.8, -1.35, 0), (-.8, -1.35, .32), .15, .19, 10)
    k.rod("water", WATER, (-.8, -1.35, .28), (-.8, -1.35, .29), .17, n=10)
    s.feet(0, 0, 1.1, 5)
    return 3.3, 1.2


def shelter(b, k, s, rng):
    """where people sit out of the weather: a roof on posts over two benches and a fire bowl"""
    for x in (-2.4, 2.4):
        s.post((x, -1.7, 0), (x, -1.7, 2.45), .11)
        s.post((x, 1.8, 0), (x, 1.8, 3.1), .11)
        s.beam((x, -1.9, 2.45), (x, 2.0, 3.12), .09)
    s.cover(-2.9, 2.9, 2.4, .1, 3.3, 2.85)
    for y in (-1.7,):
        s.beam((-2.7, y, 2.5), (2.7, y, 2.5), .08)
    for y in (1.2,):
        key, c = shades(rng, "bench", tone(L.BOARD, 1.2))
        k.box(key, c, (0, y, .45), (4.2, .46, .1))
        for x in (-1.7, 0, 1.7):
            k.rod("post1", s.post_rgb, (x, y, 0), (x, y, .42), .13, n=7)
        for x in (-1.2, .8):
            k.box("cush", s.cloth(), (x, y, .54), (.9, .42, .1), (0, 0, .03))
        k.box("back", tone(L.BOARD, 1.0), (0, y + .32, .95), (4.2, .07, .32), (-.12, 0, 0))
    s.curb(0, -.4, .55, .35)
    for i in range(5):
        a = i / 5 * math.tau
        k.rod("char", (0.16, 0.13, 0.12), (math.cos(a) * .4, -.4 + math.sin(a) * .4, .22), (0, -.4, .55), .06, n=5)
    b.box((0, -.4, .36), (.42, .42, .16), b.m("ember", (1.0, .48, .16)), glow=True)
    k.rod("iron", IRON, (-1.9, -.9, 0), (-1.9, -.9, 1.1), .025, n=4)
    k.blob("pot", IRON, (1.1, -1.0, .2), (.42, .42, .36), 1, .02, 9)
    L.lantern(b, k, -2.4, -1.85, 2.0)
    s.feet(-2.4, -1.7, .35, 2)
    s.feet(2.4, -1.7, .35, 2)
    return 3.5, 2.5


def gate(b, k, s, rng):
    """the way in: two posts, a beam over the road wide enough for a hauler, a carved board, lanterns"""
    for y in (-3.6, 3.6):
        s.post((0, y, 0), (0, y, 4.7), .2)
        s.curb(0, y, .42, .5)
        s.beam((0, y * .78, 4.45), (0, y, 3.5), .1)
        L.lantern(b, k, -.32, y, 2.6)
        s.beam((0, y, 3.0), (-.4, y, 3.0), .04)
    s.beam((0, -4.5, 4.55), (0, 4.5, 4.55), .19)
    s.beam((0, -4.1, 4.95), (0, 4.1, 4.95), .12)
    k.box("sign", tone(L.BOARD, 1.25), (-.12, 0, 3.85), (.1, 3.0, .7))
    for y in (-1.2, 1.2):
        k.rod("rope", ROPE, (-.12, y, 4.2), (-.05, y, 4.5), .03, n=4)
    for i in range(7):                                      # carved strokes, no lettering anyone has to read
        k.box("carve", tone(L.BOARD, .5), (-.18, -1.1 + i * .37, 3.85), (.03, .1, rng.uniform(.2, .44)), (rng.choice((0, .5, -.5)), 0, 0))
    if s.s in ("desert", "dune", "canyon"):
        for i in range(4):
            y0 = -3.2 + i * 1.6
            L.cloth(k, "cl%d" % (i % 2), (s.cloth(), L.OCHRE_C)[i % 2], (-.02, y0, 4.5), (-.02, y0 + 1.1, 4.5), (-.1, y0 + 1.0, 4.42), (-.1, y0 + .1, 4.42), .0, i)
    s.feet(0, -3.6, .7, 4)
    s.feet(0, 3.6, .7, 4)
    return 5.3, 3.8


def smokehouse(b, k, s, rng):
    """racks of split fish and meat over a slow fire"""
    for x in (-1.6, 1.6):
        s.post((x, -.8, 0), (x, 0, 2.5), .08)
        s.post((x, .8, 0), (x, 0, 2.5), .08)
    s.beam((-1.9, 0, 2.45), (1.9, 0, 2.45), .07)
    for z, w in ((1.9, .2), (1.35, .4)):
        for q in (-1, 1):
            k.rod("post1", s.post_rgb, (-1.7, w * q, z), (1.7, w * q, z), .035, n=5)
            for i in range(9):
                x = -1.5 + i * .37 + rng.uniform(-.05, .05)
                key, c = shades(rng, "fish", (0.66, 0.36, 0.26), (.8, 1.0, 1.15))
                k.box(key, c, (x, w * q, z - .24), (.15, .04, rng.uniform(.38, .5)), (0, 0, rng.uniform(-.3, .3)))
    s.cover(-2.0, 2.0, 0, .9, 2.75, 2.3)
    s.curb(0, 0, .5, .25)
    b.box((0, 0, .2), (.4, .4, .1), b.m("ember", (1.0, .48, .16)), glow=True)
    s.feet(-1.6, -.8, .4, 4)
    return 2.9, 1.9


def flagpole(b, k, s, rng):
    """a plain pole and a small cloth: whose place it is, nothing more"""
    s.curb(0, 0, .5, .4)
    s.post((0, 0, 0), (0, 0, 6.2), .08)
    k.blob("cap", (0.72, 0.60, 0.36), (0, 0, 6.27), (.2, .2, .2), 0, 0, 8)
    def f(u, v):
        return V((-u * 1.7, -.12 * math.sin(u * 7) * u - u * .25, 6.0 - v * 1.0 - u * u * .22))
    k.grid("flag", s.cloth(), f, 16, 8)
    k.rod("rope", ROPE, (-.1, 0, 1.0), (-.1, 0, 6.1), .015, n=4)
    return 6.4, .6


def dyke(k, rng, pts, h, skip=None):
    """a dry stone wall along these points, leaning in on itself, coping stones set on edge"""
    for p, q in zip(pts, pts[1:]):
        p, q = V((*p, 0)), V((*q, 0))
        d = q - p
        n, yaw = d.length, math.atan2(d.y, d.x)
        d.normalize()
        z = 0.0
        while z < h - .03:
            hh, t = min(rng.uniform(.17, .28), h - z), -.04
            while t < n - .04:
                w = min(rng.uniform(.28, .75), n + .04 - t)
                key, c = L.fell_stone(rng, z)
                k.box(key, c, p + d * (t + w / 2) + V((0, 0, z + hh / 2)), (w - .02, .62 - .24 * z / h, hh - .02), (0, 0, yaw), .025, rng)
                t += w
            z += hh
        t = 0.0
        while t < n:
            w = rng.uniform(.13, .22)
            key, c = L.fell_stone(rng, z)
            k.box(key, c, p + d * (t + w / 2) + V((0, 0, h + .12)), (w, .44, rng.uniform(.24, .36)), (0, rng.uniform(-.2, .1), yaw), .025, rng)
            t += w + .02


def fleece(k, rng, x, y, z, w, d, yaw=0.0):
    """a fleece thrown over something: hangs down both sides"""
    c0 = rng.choice((L.OAT, (0.80, 0.77, 0.70), (0.42, 0.34, 0.28)))
    ca, sa = math.cos(yaw), math.sin(yaw)
    def f(u, v):
        a, t = (u - .5) * w * (1 - .16 * math.sin(v * 9 + x)), (v - .5) * 2
        o = math.copysign(min(abs(t) * 1.6, 1) * d / 2, t)
        return V((x + a * ca - o * sa, y + a * sa + o * ca, z + .05 - max(0, abs(t) - .45) * 1.25 + .03 * noise.noise(V((u * 6, v * 9, x)))))
    k.grid("fleece%d" % int(c0[0] * 100), c0, f, 10, 18)


def fold(b, k, s, rng):
    """a round sheepfold: a dyke with a hurdle in the gap, a hay rack, water, a lee roof in one corner, fleeces airing on the wall"""
    R, n = 4.3, 22
    gap = math.radians(-62)
    ring = [(math.cos(gap + .22 + i / n * (math.tau - .44)) * R, math.sin(gap + .22 + i / n * (math.tau - .44)) * R) for i in range(n + 1)]
    dyke(k, rng, ring, 1.15)
    k.grid("trod", (0.40, 0.33, 0.25), lambda u, v: V((math.cos(u * math.tau) * 4.1 * v, math.sin(u * math.tau) * 4.1 * v, .02)), 30, 3)
    for i in range(70):
        a, q = rng.uniform(0, math.tau), rng.uniform(.2, 3.8)
        key, c = shades(rng, "hay", (0.72, 0.62, 0.38), (.85, 1.0, 1.12))
        k.box(key, c, (math.cos(a) * q, math.sin(a) * q, .04), (.36, .05, .03), (0, 0, rng.random() * 3))
    a0, a1 = V((*ring[0], 0)), V((*ring[-1], 0))              # the hurdle, standing half open
    e = a1 + V((math.cos(gap - 1.1), math.sin(gap - 1.1), 0)) * 1.7
    for z in (.3, .62, .94):
        s.post(a1 + V((0, 0, z)), e + V((0, 0, z)), .04)
    for t in (0, .5, 1):
        p = a1.lerp(e, t)
        s.post(p, p + V((0, 0, 1.15)), .05)
    s.post(a0, a0 + V((0, 0, 1.5)), .08)
    for x in (-3.0, -.3):                                      # the lee roof, against the far wall
        s.post((x, 1.6, 0), (x, 1.6, 1.75), .08)
        s.post((x, 3.5 if x < -1 else 4.0, 0), (x, 3.5 if x < -1 else 4.0, 2.1), .08)
    s.cover(-3.5, .2, 3.9, 1.3, 2.15, 1.75)
    for x in (.9, 2.5):                                        # a rack of hay
        s.post((x, .1, 0), (x, .7, 1.2), .05)
        s.post((x, .7, 0), (x, .1, 1.2), .05)
    s.beam((.8, .4, .62), (2.6, .4, .62), .04)
    for i in range(130):
        key, c = shades(rng, "hay", (0.72, 0.62, 0.38), (.85, 1.0, 1.12))
        k.rod(key, c, (rng.uniform(.95, 2.45), rng.uniform(.2, .6), rng.uniform(.65, .95)), (rng.uniform(.8, 2.6), rng.uniform(-.1, .9), rng.uniform(.95, 1.35)), .022, n=3)
    k.box("post1", s.post_rgb, (-1.4, -1.9, .22), (1.9, .6, .4), (0, 0, .3), .02, rng)
    k.box("water", WATER, (-1.4, -1.9, .43), (1.7, .42, .02), (0, 0, .3))
    for i in (5, 14, 16):
        p, q = ring[i], ring[i + 1]
        fleece(k, rng, (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, 1.42, 1.0, .7, math.atan2(q[1] - p[1], q[0] - p[0]))
    s.feet(0, 0, 4.7, 9)
    return 2.6, 9.4


def ricks(b, k, s, rng):
    """two hay ricks on stone rings, thatched on top and roped down like the houses"""
    for x, y, r, h in ((-1.35, .35, 1.35, 1.7), (1.55, -.35, 1.1, 1.35)):
        for i in range(12):
            a = i / 12 * math.tau
            key, c = L.fell_stone(rng, 0)
            k.blob(key, c, (x + math.cos(a) * r, y + math.sin(a) * r, .12), (.6, .5, .36), i, .14, 7)
        def side(u, v, x=x, y=y, r=r, h=h):
            a = u * math.tau
            q = r * (.88 + .16 * math.sin(v * 2.4)) + .05 * noise.noise(V((math.cos(a) * 3, math.sin(a) * 3, v * 4)))
            return V((x + math.cos(a) * q, y + math.sin(a) * q, .2 + h * v))
        k.grid("hay_b", (0.60, 0.51, 0.31), side, 28, 8)
        for i in range(int(420 * r)):
            u, v = rng.random(), rng.uniform(.02, .98)
            p = side(u, v)
            a = u * math.tau
            key, c = shades(rng, "hay", (0.72, 0.62, 0.38), (.78, .9, 1.0, 1.12))
            k.rod(key, c, p + V((math.cos(a), math.sin(a), 0)) * .02, side(u + rng.uniform(-.03, .03), min(1, max(0, v + rng.uniform(-.2, .05)))) + V((math.cos(a), math.sin(a), 0)) * .05, .022, n=3)
        def at(q, t, x=x, y=y, r=r, h=h):
            a = (q + 1) * math.pi / 2
            return V((x + math.cos(a) * r * 1.22 * t, y + math.sin(a) * r * 1.22 * t, h + .12 + r * 1.05 * max(0, 1 - abs(t) ** 1.5) ** .9))
        L.thatch(k, rng, at, 2 * r, 2.4 * r, [i / 3 - .8 for i in range(6)], (), 13)
        k.rod("post1", s.post_rgb, (x, y, h + r), (x, y, h + r * 1.5), .05, .03, 6)
    s.post((.15, -1.25, .03), (-.35, -.75, 1.75), .035)          # a fork left leaning
    s.feet(-1.3, .3, 1.7, 4)
    s.feet(1.5, -.4, 1.4, 3)
    return 3.1, 3.4


def peatstack(b, k, s, rng):
    """the winter's fire: peat cut from the hill, stacked like a boat upside down with its end open, a barrow, a peat spade"""
    n = 13
    for j in range(n):
        z, half, dep = j * .14, 2.2 - .028 * j * j * .42, .85 - .0045 * j * j
        for side in (-1, 1):
            t = -half
            while t < half:
                w = rng.uniform(.26, .4)
                key, c = shades(rng, "peat", L.PEAT, (.75, .95, 1.15, 1.4))
                k.box(key, c, (t + w / 2 - .3, side * max(.12, dep * .5 * (1 - (j / n) ** 2) ** .5 + .12) + .2, z + .08), (w - .02, .5, .125), (rng.uniform(-.05, .05) - side * .12, 0, rng.uniform(-.09, .09)), .015, rng)
                t += w
    for i in range(16):
        key, c = shades(rng, "peat", L.PEAT, (.75, .95, 1.15, 1.4))
        k.box(key, c, (2.0 + rng.uniform(-.2, .7), .1 + rng.uniform(-.7, .5), .07 + (.12 if i > 11 else 0)), (.34, .16, .13), (rng.uniform(-.2, .2), 0, rng.random() * 3), .015, rng)
    for q in (-1, 1):                                          # the barrow
        s.beam((.4, -1.35 + q * .28, .42), (2.1, -1.35 + q * .18, .3), .035)
        s.post((.95, -1.35 + q * .26, 0), (.95, -1.35 + q * .26, .4), .03)
    k.box("post2", tone(s.post_rgb, 1.12), (1.3, -1.35, .43), (.95, .6, .08))
    k.rod("tyre", (0.17, 0.16, 0.16), (2.15, -1.4, .2), (2.15, -1.3, .2), .2, n=12)
    for i in range(9):
        key, c = shades(rng, "peat", L.PEAT, (.75, .95, 1.15, 1.4))
        k.box(key, c, (1.0 + (i % 5) * .15, -1.35 + rng.uniform(-.15, .15), .54 + .12 * (i // 5)), (.14, .36, .12), (0, 0, rng.uniform(-.2, .2)), .015, rng)
    s.post((-2.75, -.55, .0), (-2.5, -.2, 1.35), .03)
    k.box("iron", IRON, (-2.76, -.57, .14), (.18, .03, .3), (.3, .2, 0))
    s.feet(-.5, -.2, 1.6, 5)
    return 1.95, 3.4


def woolsacks(b, k, s, rng):
    """the clip, ready to go: long sacks of wool with the holding's mark, one split, a spring balance on a tripod"""
    for i, (x, y, z, yaw) in enumerate(((-1.0, .35, .36, .05), (-.9, -.4, .36, -.06), (-.95, 0, .94, .02))):
        d = V((math.cos(yaw), math.sin(yaw), 0))
        L.tube(k, "sack%d" % (i % 2), tone(L.OAT, (.92, 1.02)[i % 2]), [V((x, y, z)) + d * (t * .3 - .95) for t in range(8)], lambda j: (.22, .34, .38, .37, .38, .37, .33, .2)[min(j, 7)], 12, 1.0, .05, i)
        k.rod("mark", L.SEA, V((x, y - .37, z + .06)), V((x, y - .4, z + .06)), .13, n=10)
    for i in range(3):
        a = i / 3 * math.tau + .5
        s.post((1.1 + math.cos(a) * .7, math.sin(a) * .6, 0), (1.1, 0, 2.05), .04)
    k.rod("rope", ROPE, (1.1, 0, 2.0), (1.1, 0, 1.2), .02, n=4)
    k.rod("iron", (0.62, 0.52, 0.28), (1.1, -.04, 1.52), (1.1, .04, 1.52), .13, n=12)
    for q in range(9):
        k.blob("wool%d" % (q % 2), ((0.84, 0.81, 0.74), (0.72, 0.68, 0.60))[q % 2], (1.1 + rng.uniform(-.2, .2), rng.uniform(-.2, .2), .98 + rng.uniform(-.15, .15)), (.4, .4, .32), q, .2, 8)
    for q in range(7):
        k.blob("wool%d" % (q % 2), ((0.84, 0.81, 0.74), (0.72, 0.68, 0.60))[q % 2], (.2 + rng.uniform(-.2, .2), -.75 + rng.uniform(-.15, .15), .1), (.4, .34, .24), q, .2, 8)
    s.feet(-1.1, -.2, .8, 4)
    return 2.2, 2.0


# ---------------------------------------------------------------- small
def fence(b, k, s, rng):
    """4 m of fence, along x"""
    if s.s in ("desert", "dune"):
        c = L.CLAY if s.s == "desert" else L.WHITE
        L.tube(k, "curb", c, [(-2 + i * .4, .04 * math.sin(i), .34) for i in range(11)], lambda i: .3, 10, 1.25, .12, 2.0)
        for x in (-1.9, 0, 1.9):
            s.post((x, 0, 0), (x, 0, 1.25), .07)
        k.rod("rope", ROPE, (-1.9, 0, 1.1), (0, 0, 1.0), .025, n=4)
        k.rod("rope", ROPE, (0, 0, 1.0), (1.9, 0, 1.1), .025, n=4)
    elif s.s == "scrap":
        t = -2.05
        while t < 2.0:
            w = min(rng.uniform(.6, 1.1), 2.05 - t)
            h = rng.uniform(1.1, 1.65)
            L.plate(k, rng, (t + w / 2, rng.uniform(-.03, .03), h / 2), w + .05, h, (0, rng.uniform(-.04, .04), 0), V((0, -1, 0)), rng.random() < .7)
            t += w
        for x in (-1.9, 0, 1.9):
            s.post((x, .1, 0), (x, .1, 1.5), .06)
        s.beam((-2.0, .1, 1.0), (2.0, .1, 1.0), .04)
    elif s.s == "canyon":                                    # a low wall in two bands with a pale cap, stepped at its end
        for j in range(3):
            x = -2.05
            while x < 2.0:
                w = min(rng.uniform(.6, 1.0), 2.05 - x)
                key, c = L.cliff_stone(rng, j * .52 + .2)
                k.box(key, c, (x + w / 2, rng.uniform(-.015, .015), .15 + j * .3), (w - .03, .42, .28), (0, 0, 0), .015, rng)
                x += w
        for i in range(4):
            k.box("red2_l", tone(L.REDS[2], 1.05), (-1.54 + i * 1.025, 0, .95), (1.0, .54, .11), (0, 0, 0), .015, rng)
        k.box("red2_l", tone(L.REDS[2], 1.05), (-1.8, 0, 1.12), (.5, .5, .24), (0, 0, 0), .02, rng)
    elif s.s == "salt":
        for j in range(2):
            for i in range(5):
                key, c = shades(rng, "salt", L.SALT, (.88, .96, 1.0, 1.06))
                x = -1.64 + i * .82 + (.2 if j else 0)
                if x < 1.9:
                    k.box(key, c, (x, rng.uniform(-.03, .03), .2 + j * .4), (.78, .4, .37), (0, 0, 0), .02, rng)
        for x in (-1.9, 0, 1.9):
            s.post((x, 0, 0), (x, 0, 1.45), .055)
        k.rod("rope", ROPE, (-1.9, 0, 1.3), (0, 0, 1.2), .025, n=4)
        k.rod("rope", ROPE, (0, 0, 1.2), (1.9, 0, 1.3), .025, n=4)
    elif s.s == "fell":                                      # a dyke: stones laid flat, a row on edge along the top
        dyke(k, rng, [(-2.05, 0), (2.05, 0)], .95)
    elif s.s == "stone":
        for j in range(3):
            for i in range(9):
                key, c = shades(rng, "rock", (0.52, 0.52, 0.53), (.72, .86, 1.0, 1.12))
                k.blob(key, c, (-1.8 + i * .45 + .2 * (j % 2), rng.uniform(-.05, .05), .16 + j * .26), (.56, .5 - j * .06, .36), i + j * 11, .14, 7)
    else:
        for i, x in enumerate((-1.95, 0, 1.95)):
            s.post((x, 0, 0), (x + rng.uniform(-.04, .04), 0, 1.25), .1)
            for z in (.45, .95):
                if i < 2:
                    key, c = shades(rng, "rail", tone(L.BOARD, 1.05), (.8, .95, 1.1))
                    k.rod(key, c, (x - .15, -.09 * (-1) ** i, z + rng.uniform(-.06, .06)), (x + 2.1, -.09 * (-1) ** i, z + rng.uniform(-.06, .06)), .065, .05, 6)
    s.feet(-1, 0, .3, 2)
    s.feet(1.2, 0, .3, 2)
    return 1.35, 2.0


def fence_y(b, k, s, rng):
    """the same fence running away from the street, along y"""
    r = fence(b, k, s, rng)
    for e in k.d.values():
        e[1][:] = [(-v[1], v[0], v[2]) for v in e[1]]
    return r


def chopblock(b, k, s, rng):
    bark_log(k, rng, (0, 0, 0), (0, 0, .5), .36)
    k.rod("handle", tone(L.BOARD, 1.3), (.05, 0, .58), (.62, -.2, 1.0), .03, n=5)
    k.box("steel", STEEL, (.02, .0, .57), (.1, .06, .26), (0, .8, .3))
    for i in range(9):
        a = rng.uniform(0, math.tau)
        q = rng.uniform(.6, 1.1)
        key, c = shades(rng, "fresh", FRESH, (.84, 1.0, 1.1))
        k.box(key, c, (math.cos(a) * q, math.sin(a) * q, .08), (.42, .14, .13), (rng.uniform(-.3, .3), 0, rng.uniform(0, 3)))
    dust_heap(k, 0, -.1, .85, .04, 2)
    return 1.1, .5


def lanternpost(b, k, s, rng):
    """a crooked post with a hanging lamp: the street lamp of places without lamp posts"""
    s.post((0, 0, 0), (.06, 0, 2.7), .09)
    s.beam((.05, 0, 2.5), (-.75, -.1, 2.75), .05)
    k.rod("rope", ROPE, (-.65, -.1, 2.7), (-.65, -.1, 2.4), .015, n=4)
    L.lantern(b, k, -.65, -.1, 2.2)
    s.curb(0, 0, .26, .22)
    s.feet(0, 0, .4, 2)
    return 2.9, .3


def hides(b, k, s, rng):
    """a hide stretched to dry on a frame"""
    for x in (-.95, .95):
        s.post((x, -.15, 0), (x, .2, 2.1), .06)
    s.beam((-1.15, .18, 2.0), (1.15, .18, 2.0), .05)
    s.beam((-1.1, -.08, .4), (1.1, -.08, .4), .05)
    def f(u, v):
        a, q = u * math.tau, v
        w = 1 + .16 * math.cos(a * 4 + .8)
        z = 1.2 + math.sin(a) * .62 * q * w
        return V((math.cos(a) * .72 * q * w, .02 + (z - 1.2) * .16, z))
    k.grid("hide", HIDE, f, 28, 4)
    for i in range(10):
        a = i / 10 * math.tau
        k.rod("rope", ROPE, f(i / 10, 1.0), (max(-.95, min(.95, math.cos(a) * 1.3)), .02 + math.sin(a) * .13, max(.4, min(2.0, 1.2 + math.sin(a) * 1.1))), .012, n=3)
    return 2.2, 1.0


def hives(b, k, s, rng):
    """three hives on a plank"""
    k.box("bench", tone(L.BOARD, 1.0), (0, 0, .4), (2.6, .6, .08))
    for x in (-1.1, 1.1):
        k.box("post1", s.post_rgb, (x, 0, .19), (.12, .5, .38))
    for i, x in enumerate((-.85, 0, .85)):
        if s.s in ("desert", "dune", "canyon"):
            L.lathe(k, "curb%d" % i, tone(L.CLAY, .95 + .08 * i), x, 0, [(.3, .44), (.36, .7), (.3, .98), (.14, 1.16), (.01, 1.2)], 14, i, .05)
        else:
            for j in range(6):
                r = (.34, .36, .35, .31, .23, .1)[j]
                key, c = shades(rng, "straw", (0.76, 0.61, 0.34), (.86, 1.0, 1.1))
                k.rod(key, c, (x, 0, .44 + j * .12), (x, 0, .56 + j * .12), r, r * .95, 12)
        k.rod("char", (0.16, 0.13, 0.12), (x, -.34, .56), (x, -.38, .56), .06, n=7)
    s.feet(0, 0, .7, 4)
    return 1.3, 1.2


def trough(b, k, s, rng):
    """a water trough hollowed from a trunk (or built of clay or stone)"""
    if s.s in ("forest", "log"):
        bark_log(k, rng, (-1.3, 0, .42), (1.3, 0, .42), .36, False)
        for x in (-.8, .8):
            k.box("tie", tone(L.LOG, .8), (x, 0, .1), (.3, .8, .2))
        k.box("cut", tone(ENDS, .6), (0, 0, .71), (2.2, .52, .1))
        k.box("water", WATER, (0, 0, .755), (2.05, .42, .02))
    else:
        key, c = ("curb", L.CLAY) if s.s == "desert" else ("curb", L.WHITE) if s.s == "dune" else ("salt1", L.SALT) if s.s == "salt" else ("red2_1", L.REDS[2]) if s.s == "canyon" else ("p_teal", L.PLATES[1][1]) if s.s == "scrap" else ("rock1", (0.52, 0.52, 0.53))
        for y in (-.4, .4):
            k.box(key, c, (0, y, .32), (2.6, .2, .64), jag=.02, rng=rng)
        for x in (-1.2, 1.2):
            k.box(key, c, (x, 0, .32), (.2, .9, .64), jag=.02, rng=rng)
        k.box("water", WATER, (0, 0, .52), (2.3, .7, .02))
    k.rod("bucket", tone(L.BOARD, .9), (1.75, -.2, 0), (1.75, -.2, .34), .15, .19, 10)
    s.feet(-.4, 0, .6, 4)
    return .9, 1.3


def baskets(b, k, s, rng):
    """what was gathered today: baskets of mushrooms, roots and herbs, a sack"""
    food = {"forest": ((0.72, 0.50, 0.34), (0.36, 0.46, 0.22)), "log": ((0.60, 0.20, 0.22), (0.76, 0.66, 0.42)), "stone": ((0.80, 0.70, 0.46), (0.44, 0.48, 0.34)),
            "desert": ((0.78, 0.40, 0.22), (0.62, 0.30, 0.34)), "dune": ((0.82, 0.62, 0.28), (0.44, 0.52, 0.36)),
            "scrap": ((0.56, 0.56, 0.54), (0.62, 0.36, 0.20)), "salt": ((0.93, 0.88, 0.84), (0.66, 0.40, 0.34)), "canyon": ((0.62, 0.15, 0.11), (0.86, 0.56, 0.18)), "fell": ((0.30, 0.20, 0.36), (0.72, 0.60, 0.40))}[s.s]
    for i, (x, y, r) in enumerate(((-.5, .1, .34), (.3, .25, .3), (0.02, -.42, .27))):
        for j in range(4):
            key, c = shades(rng, "wick", (0.66, 0.52, 0.32), (.8, .95, 1.1))
            k.rod(key, c, (x, y, j * .09), (x, y, .09 + j * .09), r * (.82 + j * .05), r * (.87 + j * .05), 12)
        for q in range(12):
            a = rng.uniform(0, math.tau)
            d = rng.uniform(0, .7) * r
            k.blob("food%d" % (i % 2), food[i % 2], (x + math.cos(a) * d, y + math.sin(a) * d, .38 + (r - d) * .3), (.17, .17, .13), q, n=6)
    k.blob("sack", (0.70, 0.62, 0.46), (.85, -.2, .3), (.5, .44, .7), 3, .12, 9)
    return .8, .8


def saltheaps(b, k, s, rng):
    """salt raked into cones to drain, a barrow and a rake left between them"""
    for i, (x, y, r) in enumerate(((-1.7, .5, 1.15), (.5, .9, 1.3), (1.9, -.6, .9), (-.5, -1.0, .8))):
        h = r * .95
        k.grid("salt%d" % (i % 2), tone(L.CRUST, (1.03, .96)[i % 2]), lambda u, v: V((x + math.cos(u * math.tau) * r * v * (1 + .06 * math.sin(u * 23 + i)), y + math.sin(u * math.tau) * r * v,
               max(.012, h * (1 - v) ** 1.1))), 26, 8)
        k.grid("wet", (0.66, 0.56, 0.52), lambda u, v: V((x + math.cos(u * math.tau) * (r + .22) * v, y + math.sin(u * math.tau) * (r + .18) * v, .008)), 20, 2)
    k.box("bleach", L.BLEACH, (2.6, .9, .5), (1.1, .7, .08))
    for q in (-1, 1):
        k.box("bleach", tone(L.BLEACH, .9), (2.6, .9 + q * .36, .66), (1.1, .05, .3), (q * .2, 0, 0))
        k.rod("post1", tone(L.BLEACH, .85), (2.1, .9 + q * .28, .45), (3.7, .9 + q * .3, .5), .035, n=5)
    k.rod("tyre", (0.22, 0.20, 0.19), (2.0, .85, .3), (2.0, .95, .3), .3, n=14)
    k.blob("salt1", tone(L.CRUST, 1.0), (2.6, .9, .68), (.9, .6, .5), 3, .1, 8)
    k.rod("post1", tone(L.BLEACH, .85), (-.3, -.3, .5), (-2.2, -1.3, .05), .03, n=5)
    k.box("post1", tone(L.BLEACH, .85), (-2.2, -1.3, .06), (.1, .8, .1), (0, 0, .5))
    return 1.4, 2.8


def saltpans(b, k, s, rng):
    """three drying pans banked with salt, the brine in them at three ages: blue, rose, nearly white"""
    tints = ((0.42, 0.56, 0.58), (0.74, 0.52, 0.50), (0.88, 0.80, 0.76))
    for i, x in enumerate((-3.3, 0, 3.3)):
        k.box("water%d" % i, tints[i], (x, 0, .07), (2.9, 4.2, .02))
        for j in range(5 * i):
            a, q = rng.uniform(-1.3, 1.3), rng.uniform(-1.9, 1.9)
            k.blob("salt1", L.CRUST, (x + a, q, .08), (rng.uniform(.3, .8), rng.uniform(.2, .5), .04), j, .2, 8)
    for x in (-4.95, -1.65, 1.65, 4.95):
        L.tube(k, "salt0", tone(L.SALT, .97), [(x + rng.uniform(-.04, .04), -2.3 + i * .46, .08) for i in range(11)], lambda i: .2, 8, .8, .1, x)
    for y in (-2.25, 2.25):
        L.tube(k, "salt0", tone(L.SALT, .97), [(-4.95 + i * .55, y + rng.uniform(-.04, .04), .08) for i in range(19)], lambda i: .2, 8, .8, .1, y)
    k.box("bleach", L.BLEACH, (-1.65, 0, .26), (.36, 3.2, .06))
    for y in (-2.2, 2.0):
        s.post((4.95, y, 0), (4.95, y, 1.3), .05)
        k.box("cl_f", s.cloth(), (4.75, y, 1.15), (.36, .02, .24))
    return 1.5, 5.2


def scrapheap(b, k, s, rng):
    """hull plates, pipes, tyres and an engine bell nobody has sorted yet"""
    for i in range(46):
        a, d = rng.uniform(0, math.tau), rng.random() ** .6
        x, y = math.cos(a) * d * 2.5, math.sin(a) * d * 1.7
        z = max(.08, 1.5 * (1 - d) ** .8 + rng.uniform(-.1, .1))
        key, c = L.PLATES[rng.choices(range(7), (6, 2, 4, 2, 1.4, 4, 1.4))[0]]
        rot = (rng.uniform(-.7, .7), rng.uniform(-.7, .7), rng.random() * 3)
        if i % 3 == 0:
            m = V((math.cos(rot[2]) * .8, math.sin(rot[2]) * .8, rng.uniform(-.2, .3)))
            k.rod(key, c, V((x, y, z)) - m, V((x, y, z)) + m, rng.uniform(.05, .12), n=8)
        else:
            k.box(key, c, (x, y, z), (rng.uniform(.5, 1.3), rng.uniform(.3, .8), .06), rot)
    k.grid("p_dark", L.PLATES[5][1], lambda u, v: V((1.1 + math.cos(u * math.tau) * (.3 + .45 * v), -.9 - .9 * v * .6, .75 + math.sin(u * math.tau) * (.3 + .45 * v) - .1 * v)), 18, 5)
    for x, y, n in ((-2.4, -.9, 3), (2.5, .6, 2)):
        for j in range(n):
            k.rod("tyre", (0.17, 0.16, 0.16), (x, y, j * .24), (x, y, j * .24 + .23), .38, n=12)
            k.rod("tyre_in", (0.09, 0.08, 0.08), (x, y, j * .24 + .2), (x, y, j * .24 + .235), .2, n=10)
    s.feet(0, 0, 2.6, 7)
    return 2.0, 2.8


def cutter(b, k, s, rng):
    """where hulls come apart: a gantry on rails holding half a wing, gas bottles, a bench"""
    for x in (-2.6, 2.6):
        for y in (-1.0, 1.0):
            s.post((x, y, 0), (x, y * .35, 3.6), .09)
        s.beam((x, -.6, 1.6), (x, .6, 1.6), .06)
        k.box("rail", RUST, (x, 0, .08), (.16, 4.4, .12))
    s.beam((-3.0, 0, 3.65), (3.0, 0, 3.65), .15)
    k.box("mot", (0.70, 0.46, 0.18), (.4, 0, 3.4), (.7, .5, .45))
    for x in (-.8, 1.5):
        k.rod("iron", IRON, (.4, 0, 3.2), (x, 0, 2.2), .03, n=4)
    for i in range(5):                                       # the wing: ribs showing where the skin is gone
        x = -1.5 + i * .85
        k.box("p_dark", L.PLATES[5][1], (x, 0, 1.75), (.07, .34 - i * .03, 1.0 - i * .1))
    k.box("p_cream", L.PLATES[3][1], (-.2, -.2, 1.78), (1.9, .05, .9), (.04, 0, 0))
    k.box("p_red", L.PLATES[4][1], (1.1, -.17, 1.72), (.7, .05, .74), (.04, 0, 0))
    k.box("p_bare", L.PLATES[2][1], (-1.6, -1.6, .8), (1.5, .7, .08))
    for x in (-2.2, -1.0):
        s.post((x, -1.6, 0), (x, -1.6, .78), .05)
    for i, c in enumerate(((0.20, 0.42, 0.30), (0.70, 0.56, 0.20))):
        k.rod("bottle%d" % i, c, (1.4 + i * .34, -1.5, 0), (1.4 + i * .34, -1.5, 1.2), .14, n=10)
        k.rod("iron", IRON, (1.4 + i * .34, -1.5, 1.2), (1.4 + i * .34, -1.5, 1.38), .05, n=6)
    b.box((-1.3, -1.6, .9), (.16, .12, .1), b.m("emberglow", (1.0, .62, .25)), glow=True)
    s.feet(.6, -1.2, .9, 5)
    return 4.0, 3.2


def cut_block(k, rng, x, y, z, w, d, h, band=None, yaw=0.0):
    """one block out of the quarry: a colour of the cliff, the chisel's rows along its edge"""
    key, c = L.cliff_stone(rng, rng.random() * 8 if band is None else band)
    k.box(key, c, (x, y, z + h / 2), (w, d, h), (0, 0, yaw), .015, rng)


def quarryface(b, k, s, rng):
    """where the town's stone comes from: a cliff cut back in tall steps, the bed lines running through all of them, half-cut
    blocks still standing in the rock, a ladder, wedges in a row, water stains"""
    W, X0 = 13.0, -6.5
    steps = ((3.4, 5.4, .3), (1.5, 3.6, 0.0), (-.6, 1.9, -.4))      # front y of a step, its height, how far its left end is cut back
    for i, (y, h, cut) in enumerate(steps):
        x = X0 - cut
        end = X0 + W - (0, 1.1, 3.9)[i]
        while x < end - .1:
            w = min(rng.uniform(1.0, 2.1), end - x)
            hh = h + rng.uniform(-.1, .12)
            z = 0.0
            o = rng.uniform(-.1, .1)
            while z < hh - .05:
                dz = min(.52, hh - z)
                key, c = L.cliff_stone(rng, z + .02)
                j = rng.uniform(-.03, .03)
                k.box(key, c, (x + w / 2, y + 1.2 + o + j, z + dz / 2), (w - .025, 2.6, dz - .012), (0, 0, 0), .012, rng)
                z += dz
            for q in range(int(w / .22)):                       # the long chisel strokes down the face
                if rng.random() < .55:
                    k.box("cut", tone(L.REDS[3], .8), (x + .1 + q * .22, y + 1.2 + o - 1.315, hh * rng.uniform(.4, .75)), (.03, .03, hh * rng.uniform(.3, .6)))
            x += w
    for i in range(5):                                          # blocks marked out on the second step, two already lifted away
        if i not in (1, 3):
            cut_block(k, rng, -4.6 + i * 1.5, 2.5, 3.6, 1.3, .9, .62, 1.05)
    for i in range(4):
        k.rod("iron", IRON, (-3.4 + i * .3, .15, 1.9), (-3.4 + i * .3, .15, 2.08), .035, n=5)
    L.ladder(k, rng, (3.6, -.9, 0), (3.2, .5, 3.7))
    for x, y, w, h, a in ((4.6, -1.5, 1.3, .7, .2), (5.6, -.6, 1.0, .6, -.3), (4.9, -1.4, .9, .5, .5)):
        cut_block(k, rng, x, y, .7 if (x, y) == (4.9, -1.4) else 0, w, w * .7, h, None, a)
    for i in range(26):                                         # chips at the foot of it
        key, c = shades(rng, "red%d_" % rng.choice((0, 1, 4)), L.REDS[rng.choice((0, 1, 4))])
        a = rng.uniform(.1, .34)
        k.blob("chip%d" % (i % 3), tone(L.REDS[(0, 1, 2)[i % 3]], .95), (rng.uniform(-6.2, 6.2), rng.uniform(-2.5, -.9), a * .3), (a * 1.3, a, a * .8), i, .3, 6)
    for i in range(5):
        k.blob("sand", L.REDSAND, (-5.6 + i * 2.6, -1.1, .02), (2.6, 1.3, .5), i, .2, 9)
    for i in range(3):                                          # something green got hold up on the top step
        x = (-4.4, -.8, 4.0)[i]
        for j in range(6):
            a = j / 6 * math.tau
            k.rod("agave", (0.34, 0.47, 0.36), (x, 4.6, 5.4), (x + math.cos(a) * .45, 4.6 + math.sin(a) * .45, 5.95), .07, .012, 4)
    return 6.0, 6.7


def blockstack(b, k, s, rng):
    """cut stone waiting for a truck: stacks on timber, a sledge with one block roped to it"""
    for x, rows, n in ((-1.9, 3, 3), (.7, 2, 3)):
        for y in (-.7, .7):
            s.post((x - 1.1, y, .08), (x + 1.1, y, .08), .08)
        for j in range(rows):
            for i in range(n - (j if x > 0 else j // 2)):
                cut_block(k, rng, x - .72 + i * .74 + .2 * (j % 2), rng.uniform(-.05, .05), .16 + j * .58, .7, 1.5, .56, (.1, 1.1, 2.2, 4.2)[(i + j) % 4], rng.uniform(-.03, .03))
    for y in (-1.75, -1.15):
        s.beam((1.2, y, .14), (3.2, y, .1), .07)
    cut_block(k, rng, 2.2, -1.45, .2, 1.2, .8, .6, 1.05)
    for x in (1.85, 2.55):
        k.box("rope", ROPE, (x, -1.45, .51), (.05, .86, .64))
    k.rod("rope", ROPE, (3.2, -1.45, .14), (3.75, -1.7, .03), .03, n=5)
    s.feet(-1.9, -.4, 1.2, 4)
    return 2.3, 3.4


def carver(b, k, s, rng):
    """the stonecutter's place: a shade, a lintel on trestles with its pattern half cut, a figure nobody has finished, chips"""
    for x in (-2.1, 2.1):
        s.post((x, -1.0, 0), (x, -1.0, 2.3), .09)
        s.post((x, 1.3, 0), (x, 1.3, 2.7), .09)
    s.cover(-2.6, 2.6, 1.6, -1.4, 2.85, 2.35)
    for x in (-1.2, .5):
        cut_block(k, rng, x, -.1, 0, .5, .8, .7, 0.1)
    cut_block(k, rng, -.35, -.1, .7, 2.9, .62, .5, 1.05)
    for i in range(5):
        k.box("cut", tone(L.REDS[3], .9), (-1.5 + i * .42, -.42, .95), (.26, .03, .09))
        k.box("cut", tone(L.REDS[3], .9), (-1.5 + i * .42, -.42, 1.04), (.13, .03, .09))
    for j, (w, h) in enumerate(((.95, .5), (.8, .62), (.55, .4))):      # a long-eared animal, still square
        cut_block(k, rng, 1.75, .35, (0, .5, 1.12)[j], w, .7 - j * .1, h, 2.2)
    for q in (-.14, .14):
        k.box("red1_1", L.REDS[1], (1.75 + q, .35, 1.75), (.12, .14, .5), (0, q, 0), .01, rng)
    k.rod("post0", s.post_rgb, (.35, -.45, 1.23), (.75, -.6, 1.25), .03, n=5)
    k.rod("iron", IRON, (.72, -.68, 1.26), (.76, -.5, 1.26), .055, n=6)
    for i in range(3):
        k.rod("iron", IRON, (-.1 + i * .13, -.3, 1.22), (-.04 + i * .13, .02, 1.22), .02, n=4)
    for i in range(20):
        a = rng.uniform(.06, .18)
        k.blob("chip%d" % (i % 2), tone(L.REDS[(2, 1)[i % 2]], 1.0), (rng.uniform(-2, 1.2), rng.uniform(-1.3, -.5), a * .3), (a * 1.4, a, a * .8), i, .3, 6)
    k.grid("dustr", tone(L.REDS[2], .98), lambda u, v: V((-.4 + math.cos(u * math.tau) * 1.7 * v, -.6 + math.sin(u * math.tau) * .7 * v, max(.012, .07 * (1 - v)))), 20, 4)
    s.feet(-2.1, -1, .3, 2)
    s.feet(2.1, -1, .3, 2)
    return 3.0, 2.8


def kiln(b, k, s, rng):
    """a potter's kiln: a beehive of brick, its fire mouth glowing, pots that came out of it and pots that didn't make it"""
    for j in range(9):
        z = j * .3
        r = (1.45, 1.46, 1.45, 1.4, 1.3, 1.14, .92, .66, .4)[j]
        n = max(6, int(math.tau * r / .44))
        for i in range(n):
            a = (i + .5 * (j % 2)) / n * math.tau
            if j < 3 and abs(((a + math.pi / 2 + math.pi) % math.tau) - math.pi) < .36:
                continue
            key, c = L.cliff_stone(rng, .1 if j % 4 else 2.2)
            k.box(key, tone(c, .82 if j > 6 else 1.0), (math.cos(a) * r, .3 + math.sin(a) * r, z + .15), (.36, math.tau * r / n - .025, .28), (0, 0, a), .02, rng)
    k.blob("soot", (0.16, 0.12, 0.11), (0, .3, 1.2), (2.3, 2.3, 2.6), 1, .02, 14)
    for q in (-1, 1):
        cut_block(k, rng, q * .62, -1.25, 0, .34, .5, .95, 2.2)
    cut_block(k, rng, 0, -1.25, .95, 1.6, .54, .28, 1.05)
    b.box((0, -.98, .38), (.8, .2, .5), b.m("kilnglow", (1.0, .46, .14)), glow=True)
    k.rod("soot", (0.16, 0.12, 0.11), (0, .3, 2.55), (0, .3, 2.72), .3, .26, 12)
    for i, (x, y, r, rgb) in enumerate(((-1.75, -1.2, .3, L.REDS[0]), (-1.2, -1.65, .22, L.TURQ), (-2.05, -.6, .24, L.OAT), (1.75, -1.15, .34, L.REDS[4]), (1.3, -1.75, .2, L.OAT), (2.1, -.5, .22, L.TURQ))):
        k.blob("kj%d" % i, rgb, (x, y, r * 1.05), (r * 2, r * 2, r * 2.3), 1, .02, 10)
        k.rod("kj%d" % i, rgb, (x, y, r * 1.95), (x, y, r * 2.4), r * .5, r * .62, 10)
        k.rod("soot", (0.16, 0.12, 0.11), (x, y, r * 2.4), (x, y, r * 2.42), r * .48, n=10)
    for i in range(9):                                          # shards
        k.box("shard%d" % (i % 2), (L.REDS[0], L.OAT)[i % 2], (rng.uniform(.4, 1.6), rng.uniform(-2.0, -1.5), .04), (.2, .14, .04), (rng.uniform(-.4, .4), rng.uniform(-.4, .4), rng.random() * 3))
    for i in range(6):                                          # the wood it eats
        s.post((-2.3 + rng.uniform(-.05, .05), .2 + (i % 3) * .2, .1 + (i // 3) * .19), (-1.55, .2 + (i % 3) * .2, .1 + (i // 3) * .19), .085)
    s.feet(0, 0, 1.6, 5)
    return 3.2, 2.2


def loom(b, k, s, rng):
    """a standing loom with a rug growing on it, bobbins and a basket of wool"""
    for x in (-1.0, 1.0):
        s.post((x, 0, 0), (x, 0, 2.2), .08)
        s.beam((x, 0, .12), (x, -.6, .05), .05)
    for z in (.32, 2.05):
        s.beam((-1.2, 0, z), (1.2, 0, z), .07)
    cl = (s.cloth(), L.OAT, L.MADDER, L.OAT, L.OCHRE_C, L.OAT, s.cloth())
    for i in range(14):
        c = cl[i % 7]
        k.box("wv%d" % (i % 7), c, (0, -.03, .42 + i * .085), (1.6 + .02 * (i % 2), .05, .083))
    for i in range(4):                                          # a stepped figure across the middle of it
        k.box("wv_f", (0.24, 0.17, 0.16), (-.6 + i * .4, -.06, .85), (.2, .02, .1))
        k.box("wv_f", (0.24, 0.17, 0.16), (-.6 + i * .4, -.06, .95), (.1, .02, .1))
    for i in range(15):
        k.rod("warp", L.OAT, (-.77 + i * .11, 0, 1.6), (-.77 + i * .11, 0, 2.03), .014, n=3)
    s.beam((-1.0, -.12, 1.68), (1.0, -.12, 1.68), .035)
    for i, c in enumerate((s.cloth(), L.MADDER, L.OCHRE_C)):
        k.blob("wool%d" % i, c, (1.35 + (i % 2) * .22, -.4 + i * .16, .32), (.28, .28, .26), i, .05, 8)
    k.rod("wick1", (0.66, 0.52, 0.32), (1.45, -.25, 0), (1.45, -.25, .26), .28, .34, 12)
    k.box("bench", tone(L.BOARD, 1.1), (-.1, -.75, .36), (1.2, .34, .07))
    for x in (-.55, .35):
        k.box("post1", s.post_rgb, (x, -.75, .17), (.08, .28, .34))
    s.feet(-1, 0, .3, 2)
    return 2.35, 1.5


# name: (function, footprint width, depth, kind of thing, styles it makes sense in)
ALL = ("forest", "log", "stone", "desert", "dune", "scrap", "salt", "canyon", "fell")
CUT = ("canyon",)                 # only where the houses are cut stone
ITEMS = {
    "it_sawmill": (sawmill, 12.6, 7.2, "large", ("forest", "log")), "it_logstack": (logstack, 6.6, 4.4, "large", ("forest", "log")),
    "it_planks": (planks, 5.2, 4.4, "large", ("forest", "log", "desert")), "it_derrick": (derrick, 6.6, 7.4, "large", ("forest", "log", "stone", "scrap", "canyon")),
    "it_well": (well, 3.2, 3.2, "large", ALL), "it_shelter": (shelter, 6.0, 5.0, "large", ALL), "it_gate": (gate, 1.6, 9.2, "large", ALL),
    "it_smokerack": (smokehouse, 4.2, 2.4, "large", ALL), "it_flagpole": (flagpole, 3.6, 1.4, "large", ALL),
    "it_fence": (fence, 4.2, .7, "small", ALL), "it_fence_y": (fence_y, .7, 4.2, "small", ALL), "it_chopblock": (chopblock, 2.4, 2.4, "small", ("forest", "log")),
    "it_lanternpost": (lanternpost, 1.8, .9, "small", ALL), "it_hides": (hides, 2.4, .8, "small", ("forest", "log", "stone", "fell")),
    "it_hives": (hives, 2.8, 1.6, "small", ("forest", "log", "desert", "canyon")), "it_trough": (trough, 3.8, 1.6, "small", ALL), "it_baskets": (baskets, 2.4, 1.6, "small", ALL),
    "it_saltheaps": (saltheaps, 6.4, 4.2, "large", ("salt",)), "it_saltpans": (saltpans, 10.4, 5.0, "large", ("salt",)),
    "it_quarryface": (quarryface, 13.6, 7.6, "large", CUT), "it_blockstack": (blockstack, 6.6, 3.8, "large", CUT), "it_carver": (carver, 5.4, 3.4, "large", CUT),
    "it_kiln": (kiln, 5.0, 4.4, "large", ("canyon",)), "it_loom": (loom, 3.0, 1.8, "small", ("canyon", "desert", "dune", "stone", "fell")),
    "it_fold": (fold, 9.6, 9.6, "large", ("fell",)), "it_ricks": (ricks, 5.8, 4.0, "large", ("fell",)), "it_peatstack": (peatstack, 5.8, 3.4, "large", ("fell",)),
    "it_woolsacks": (woolsacks, 4.2, 2.4, "small", ("fell",)),
    "it_scrapheap": (scrapheap, 5.8, 4.2, "large", ("scrap",)), "it_cutter": (cutter, 6.4, 4.6, "large", ("scrap",)),
}


UNDER = ("it_sawmill", "it_shelter", "it_gate", "it_derrick", "it_flagpole", "it_lanternpost", "it_cutter", "it_carver", "it_fold")      # you walk in under these: their solid parts are listed in the game's PlaceParts.WALLS


def make(name, sc, tmp):
    item, style = name.split("+")
    fn, fw, fd, size, _ = ITEMS[item]

    def go(b):
        rng = random.Random(name)
        k = Batch(b)
        r = fn(b, k, Skin(style, b, k, rng), rng)
        k.done()
        return r
    if style in L.WEARS:
        T.WEARS[name] = L.WEARS[style]
    T.KINDS[name] = (go, ["walk_under"] if item in UNDER else [], fw, fd)
    c = T.build_one(name, sc, tmp)
    if "h" not in c:                     # (close.py: colour alone)
        return c
    c.update(style=style, of=item, whole=False, real_h=c["h"], kind="prop", size=size)
    return c


def main():
    args = C.script_args()
    if "--list" in args:
        print(",".join("%s+%s" % (i, s) for i in ITEMS for s in ITEMS[i][4]))
        return
    sheet = "--sheet" in args
    args = [a for a in args if a != "--sheet"]
    os.makedirs(args[0], exist_ok=True)
    C.SS = T.SS
    sc = C.reset()
    tmp = "/tmp/items_%d.exr" % os.getpid()
    for n in args[1].split(","):
        c = make(n, sc, tmp)
        print(n, c["col"].shape, "edge", c["edge"], flush=True)
        if sheet:
            np.savez_compressed(os.path.join(args[0], n + ".sheet.npz"), col=c["col"], nh=c["nh"])
        else:
            np.savez_compressed(os.path.join(args[0], n + ".npz"), col=c.pop("col"), nh=c.pop("nh"), top=c.pop("top"), meta=json.dumps(c))


if __name__ == "__main__":
    main()
